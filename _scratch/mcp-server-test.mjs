// Functional check for mcp-server.js against a mock roblox-executor-mcp.
import http from "node:http";
import { spawn } from "node:child_process";
import assert from "node:assert";

const robloxPort = 19384;
const mcpPort = 19385;
const sessionId = "test-session-1";
let initCount = 0;
const seen = [];

const mock = http.createServer(async (req, res) => {
    if (req.method !== "POST") {
        res.writeHead(405);
        res.end();
        return;
    }
    let body = "";
    for await (const chunk of req) {
        body += chunk;
    }
    const msg = JSON.parse(body);
    if (msg.method === "initialize") {
        initCount++;
        res.writeHead(200, { "content-type": "application/json", "mcp-session-id": sessionId });
        res.end(JSON.stringify({
            jsonrpc: "2.0",
            id: msg.id,
            result: {
                protocolVersion: msg.params.protocolVersion,
                capabilities: { tools: {} },
                serverInfo: { name: "mock-roblox-mcp", version: "0" },
            },
        }));
        return;
    }
    if (msg.method === "notifications/initialized") {
        res.writeHead(202);
        res.end();
        return;
    }
    if (msg.method === "tools/call") {
        seen.push({ name: msg.params.name, args: msg.params.arguments });
        const tool = msg.params.name;
        let text = "";
        if (tool === "get-data-by-code") {
            const code = msg.params.arguments.code;
            if (code.includes('local source = "error(')) {
                text = JSON.stringify("MASMCP:" + JSON.stringify({ ok: false, error: "simulated error" }));
            } else {
                let value = "MOCK";
                if (code.includes("getVersion")) {
                    value = "9";
                } else if (code.includes("getPlayers")) {
                    value = [{ name: "Alice", rankId: 5 }];
                } else if (code.includes("ExecuteCommand")) {
                    value = { ok: true, message: "Sent ;speed me 50." };
                } else if (code.includes("MASCodeEditor")) {
                    value = "print('hi')";
                }
                text = JSON.stringify("MASMCP:" + JSON.stringify({ ok: true, value }));
            }
        } else if (tool === "execute") {
            text = "done";
        } else if (tool === "list-clients") {
            text = "client-1";
        }
        res.writeHead(200, { "content-type": "application/json" });
        res.end(JSON.stringify({ jsonrpc: "2.0", id: msg.id, result: { content: [{ type: "text", text }] } }));
        return;
    }
    res.writeHead(200, { "content-type": "application/json" });
    res.end(JSON.stringify({ jsonrpc: "2.0", id: msg.id, result: {} }));
});

await new Promise((resolve) => mock.listen(robloxPort, "127.0.0.1", resolve));

const child = spawn(process.execPath, [
    "mcp-server.js",
    "--port", String(mcpPort),
    "--roblox-url", `http://127.0.0.1:${robloxPort}/mcp`,
], { cwd: process.cwd(), stdio: ["ignore", "pipe", "pipe"] });

let stderr = "";
child.stderr.on("data", (chunk) => {
    stderr += chunk.toString();
});

try {
    await new Promise((resolve, reject) => {
        const timer = setTimeout(() => reject(new Error("server did not start: " + stderr)), 4000);
        const check = () => {
            if (stderr.includes("listening on")) {
                clearTimeout(timer);
                resolve();
            }
        };
        child.stderr.on("data", check);
        check();
    });

    async function rpc(method, params, id) {
        const response = await fetch(`http://127.0.0.1:${mcpPort}/mcp`, {
            method: "POST",
            headers: { "content-type": "application/json", accept: "application/json, text/event-stream" },
            body: JSON.stringify({ jsonrpc: "2.0", id, method, params }),
        });
        const text = await response.text();
        return { status: response.status, body: text ? JSON.parse(text) : null };
    }

    const init = await rpc("initialize", {
        protocolVersion: "2025-06-18",
        capabilities: {},
        clientInfo: { name: "test", version: "1" },
    }, 1);
    assert.equal(init.status, 200);
    assert.equal(init.body.result.serverInfo.name, "mas-code-interpreter-mcp");

    const notif = await fetch(`http://127.0.0.1:${mcpPort}/mcp`, {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify({ jsonrpc: "2.0", method: "notifications/initialized" }),
    });
    assert.equal(notif.status, 202);

    const list = await rpc("tools/list", {}, 2);
    const names = list.body.result.tools.map((tool) => tool.name);
    for (const expected of [
        "mas_get_version", "mas_get_rank", "mas_execute_command", "mas_code_eval",
        "mas_editor_get_text", "mas_editor_set_text", "mas_local_require",
        "roblox_list_clients", "roblox_get_data", "roblox_execute",
    ]) {
        assert(names.includes(expected), "missing tool " + expected);
    }

    const version = await rpc("tools/call", { name: "mas_get_version", arguments: {} }, 3);
    assert.equal(version.body.result.content[0].text, "9");

    const players = await rpc("tools/call", { name: "mas_get_players", arguments: {} }, 4);
    assert.deepEqual(JSON.parse(players.body.result.content[0].text), [{ name: "Alice", rankId: 5 }]);

    const command = await rpc("tools/call", {
        name: "mas_execute_command",
        arguments: { command: 'speed me 50 "quoted"' },
    }, 5);
    assert.deepEqual(JSON.parse(command.body.result.content[0].text), { ok: true, message: "Sent ;speed me 50." });
    const sentCommand = seen.find((call) => call.name === "get-data-by-code" && call.args.code.includes("ExecuteCommand"));
    assert(sentCommand.args.code.includes('speed me 50 \\"quoted\\"'), "Lua string escaping failed");
    assert.equal(sentCommand.args.threadContext, 8);

    const editorText = await rpc("tools/call", { name: "mas_editor_get_text", arguments: {} }, 6);
    assert.equal(editorText.body.result.content[0].text, "print('hi')");

    const failed = await rpc("tools/call", { name: "mas_code_eval", arguments: { code: "error('boom')" } }, 7);
    assert(failed.body.result.content[0].text.startsWith("Error: simulated error"));

    const unknown = await rpc("tools/call", { name: "nope", arguments: {} }, 8);
    assert(unknown.body.error && unknown.body.error.code === -32602);

    const clients = await rpc("tools/call", { name: "roblox_list_clients", arguments: {} }, 9);
    assert.equal(clients.body.result.content[0].text, "client-1");

    const missingArg = await rpc("tools/call", { name: "mas_execute_command", arguments: {} }, 10);
    assert(missingArg.body.result.isError === true);
    assert(missingArg.body.result.content[0].text.includes("command must be a string"));

    const health = await fetch(`http://127.0.0.1:${mcpPort}/health`).then((response) => response.json());
    assert.equal(health.ok, true);
    assert.equal(health.toolCount, names.length);

    const sse = await fetch(`http://127.0.0.1:${mcpPort}/mcp`, {
        method: "POST",
        headers: { "content-type": "application/json", accept: "text/event-stream" },
        body: JSON.stringify({ jsonrpc: "2.0", id: 11, method: "ping" }),
    });
    const sseText = await sse.text();
    assert(sseText.includes("event: message"));

    const badJson = await fetch(`http://127.0.0.1:${mcpPort}/mcp`, {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: "{",
    });
    assert.equal(badJson.status, 400);

    assert.equal(initCount, 1, "bridge should initialize one roblox MCP session");

    // In-script bridge path: a polling script client answers a MAS tool call.
    const pollPromise = fetch(`http://127.0.0.1:${mcpPort}/client/poll`, {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify({ clientId: "mas-test-1", version: "9", name: "Tester", placeId: 1, jobId: "job" }),
    }).then((response) => response.json());
    await new Promise((resolve) => setTimeout(resolve, 150));
    const callCountBefore = seen.length;
    const bridgedCall = rpc("tools/call", { name: "mas_get_version", arguments: {} }, 12);
    const polled = await pollPromise;
    assert.equal(polled.ok, true);
    assert(polled.command && polled.command.code.includes("getVersion"), "script poll did not receive the MAS command");
    const resultResponse = await fetch(`http://127.0.0.1:${mcpPort}/client/result`, {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify({
            clientId: "mas-test-1",
            id: polled.command.id,
            ok: true,
            text: "MASMCP:" + JSON.stringify({ ok: true, value: "9-from-script" }),
        }),
    }).then((response) => response.json());
    assert.equal(resultResponse.accepted, true);
    const bridged = await bridgedCall;
    assert.equal(bridged.body.result.content[0].text, "9-from-script");
    assert.equal(seen.length, callCountBefore, "script bridge call must not hit the roblox MCP fallback");
    const healthWithScript = await fetch(`http://127.0.0.1:${mcpPort}/health`).then((response) => response.json());
    assert(healthWithScript.scriptClients.some((client) => client.clientId === "mas-test-1" && client.version === "9"));

    console.log(`PASS mcp-server test (${names.length} tools, ${seen.length} fallback calls, script bridge OK)`);
} finally {
    child.kill();
    mock.close();
}
