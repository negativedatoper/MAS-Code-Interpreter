// Local mock check for agent/mas-agent.mjs (no real API calls).
// Usage: node _scratch/agent-test.mjs
import http from "node:http";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { spawn } from "node:child_process";

const AGENT = path.resolve("agent/mas-agent.mjs");
const KEY = "test-key-do-not-leak-123456";
const seen = { auth: [], paths: [] };

function readBody(req) {
    return new Promise((resolve) => {
        let data = "";
        req.on("data", (chunk) => (data += chunk));
        req.on("end", () => resolve(data ? JSON.parse(data) : {}));
    });
}

let turnCount = { openai: 0, anthropic: 0 };

const server = http.createServer(async (req, res) => {
    const body = await readBody(req);
    seen.paths.push(req.url);
    const send = (code, data, type = "application/json") => {
        res.writeHead(code, { "content-type": type });
        res.end(typeof data === "string" ? data : JSON.stringify(data));
    };
    if (req.url === "/r/room123/mcp") {
        if (body.method === "initialize") return send(200, { jsonrpc: "2.0", id: body.id, result: { serverInfo: { name: "mas-code-interpreter-mcp", version: "9.0.0" } } });
        if (body.method === "tools/list")
            return send(200, {
                jsonrpc: "2.0",
                id: body.id,
                result: {
                    tools: [
                        {
                            name: "mas_get_version",
                            description: "Return the MAS version.",
                            inputSchema: { type: "object", properties: {} },
                        },
                    ],
                },
            });
        if (body.method === "tools/call") {
            if (body.params.name !== "mas_get_version") return send(200, { jsonrpc: "2.0", id: body.id, error: { code: -32602, message: "unknown tool" } });
            return send(200, { jsonrpc: "2.0", id: body.id, result: { content: [{ type: "text", text: "\"9\"" }] } });
        }
        return send(400, { jsonrpc: "2.0", id: body.id, error: { code: -32600, message: "bad request" } });
    }
    if (req.url === "/openai/v1/chat/completions") {
        seen.auth.push(req.headers.authorization || "");
        turnCount.openai++;
        if (turnCount.openai === 1) {
            return send(200, {
                choices: [
                    {
                        message: {
                            role: "assistant",
                            content: null,
                            tool_calls: [{ id: "call_1", type: "function", function: { name: "mas_get_version", arguments: "{}" } }],
                        },
                    },
                ],
            });
        }
        const toolMsg = (body.messages || []).find((m) => m.role === "tool");
        return send(200, { choices: [{ message: { role: "assistant", content: `OpenAI saw version ${toolMsg ? toolMsg.content : "missing"}` } }] });
    }
    if (req.url === "/anthropic/v1/messages") {
        seen.auth.push(req.headers["x-api-key"] || "");
        turnCount.anthropic++;
        if (turnCount.anthropic === 1) {
            return send(200, {
                content: [
                    { type: "text", text: "Checking." },
                    { type: "tool_use", id: "toolu_1", name: "mas_get_version", input: {} },
                ],
            });
        }
        const last = (body.messages || []).slice(-1)[0];
        const block = last && last.content && last.content[0];
        return send(200, { content: [{ type: "text", text: `Anthropic saw version ${block ? block.content : "missing"}` }] });
    }
    return send(404, { error: { message: "not found " + req.url } });
});

function runAgent(args, env) {
    return new Promise((resolve) => {
        const child = spawn(process.execPath, [AGENT, ...args], { env: { ...process.env, ...env } });
        let stdout = "";
        let stderr = "";
        child.stdout.on("data", (d) => (stdout += d));
        child.stderr.on("data", (d) => (stderr += d));
        child.on("close", (code) => resolve({ code, stdout, stderr }));
    });
}

await new Promise((r) => server.listen(0, "127.0.0.1", r));
const port = server.address().port;
const tmpKeys = path.join(os.tmpdir(), `mas-agent-test-${Date.now()}.json`);
const baseEnv = { MAS_AGENT_KEYS: tmpKeys, MAS_AGENT_API_KEY: KEY, MAS_RELAY_URL: `http://127.0.0.1:${port}/r/room123` };
let failed = 0;
function check(name, ok, extra) {
    console.log(`${ok ? "PASS" : "FAIL"} ${name}${extra ? " — " + extra : ""}`);
    if (!ok) failed++;
}

try {
    const o = await runAgent(["--provider", "custom", "--model", "mock", "--base-url", `http://127.0.0.1:${port}/openai/v1`, "what version"], baseEnv);
    check("openai loop: exit 0", o.code === 0, `code=${o.code} ${o.stderr.slice(-200)}`);
    check("openai loop: final answer", o.stdout.includes("OpenAI saw version \"9\""), o.stdout.trim());
    check("openai loop: tool call shown", o.stderr.includes("-> mas_get_version"));
    check("openai loop: Bearer key sent", seen.auth.includes(`Bearer ${KEY}`));
    check("openai loop: key never printed", !(o.stdout + o.stderr).includes(KEY));

    const a = await runAgent(["--provider", "anthropic", "--model", "mock", "--base-url", `http://127.0.0.1:${port}/anthropic/v1`, "what version"], baseEnv);
    check("anthropic loop: exit 0", a.code === 0, `code=${a.code} ${a.stderr.slice(-200)}`);
    check("anthropic loop: final answer", a.stdout.includes("Anthropic saw version \"9\""), a.stdout.trim());
    check("anthropic loop: x-api-key sent", seen.auth.includes(KEY));
    check("anthropic loop: key never printed", !(a.stdout + a.stderr).includes(KEY));

    const bad = await runAgent(["--provider", "openai", "--model", "mock", "--base-url", `http://127.0.0.1:${port}/nope`, "hi"], baseEnv);
    check("api error: clean failure", bad.code === 1 && bad.stderr.includes("HTTP 404") && !(bad.stdout + bad.stderr).includes(KEY), bad.stderr.trim().slice(0, 160));

    const help = await runAgent(["--help"], { MAS_AGENT_KEYS: tmpKeys });
    check("help text", help.code === 0 && help.stdout.includes("--setup"));
} finally {
    server.close();
    fs.rmSync(tmpKeys, { force: true });
}
process.exit(failed ? 1 : 0);
