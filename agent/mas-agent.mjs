#!/usr/bin/env node
// MAS agent runner: an LLM tool loop over the MAS MCP relay.
// The user's own API key is entered once at the terminal (hidden) and saved to
// agent/keys.local.json (mode 0600, gitignored). Env vars override the file.
//
// Usage:
//   node agent/mas-agent.mjs --setup
//   node agent/mas-agent.mjs "list the players in this server"
//   node agent/mas-agent.mjs --provider openai --model gpt-4o-mini "get the join code"
import fs from "node:fs";
import path from "node:path";
import readline from "node:readline";
import { fileURLToPath } from "node:url";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const KEYS_FILE = process.env.MAS_AGENT_KEYS || path.join(HERE, "keys.local.json");
const DEFAULT_RELAY_BASE = "https://mas-mcp-relay-26elnb.freebuff.site";
const RELAY_ROOM_URL = "https://mas-mcp-relay-26elnb.freebuff.site/r/<room>"; // shown as a hint only
const MAX_TOOL_RESULT_CHARS = 16000;
const DEFAULT_MAX_STEPS = 12;

const PROVIDERS = {
    anthropic: {
        label: "Anthropic",
        api: "anthropic",
        baseUrl: "https://api.anthropic.com/v1",
        model: "claude-sonnet-4-5",
        keyEnv: "ANTHROPIC_API_KEY",
        keyHint: "sk-ant-...",
        keyOptional: false,
    },
    openai: {
        label: "OpenAI",
        api: "openai",
        baseUrl: "https://api.openai.com/v1",
        model: "gpt-4o-mini",
        keyEnv: "OPENAI_API_KEY",
        keyHint: "sk-...",
        keyOptional: false,
    },
    openrouter: {
        label: "OpenRouter",
        api: "openai",
        baseUrl: "https://openrouter.ai/api/v1",
        model: "anthropic/claude-sonnet-4",
        keyEnv: "OPENROUTER_API_KEY",
        keyHint: "sk-or-...",
        keyOptional: false,
    },
    groq: {
        label: "Groq",
        api: "openai",
        baseUrl: "https://api.groq.com/openai/v1",
        model: "llama-3.3-70b-versatile",
        keyEnv: "GROQ_API_KEY",
        keyHint: "gsk_...",
        keyOptional: false,
    },
    deepseek: {
        label: "DeepSeek",
        api: "openai",
        baseUrl: "https://api.deepseek.com/v1",
        model: "deepseek-chat",
        keyEnv: "DEEPSEEK_API_KEY",
        keyHint: "sk-...",
        keyOptional: false,
    },
    ollama: {
        label: "Ollama (local, no key)",
        api: "openai",
        baseUrl: "http://127.0.0.1:11434/v1",
        model: "llama3.1",
        keyEnv: "",
        keyHint: "",
        keyOptional: true,
    },
    custom: {
        label: "Other OpenAI-compatible API",
        api: "openai",
        baseUrl: "",
        model: "",
        keyEnv: "MAS_AGENT_API_KEY",
        keyHint: "your key",
        keyOptional: true,
    },
};

const HELP = `MAS agent runner

Usage:
  node agent/mas-agent.mjs --setup
  node agent/mas-agent.mjs [options] "<goal>"

Options:
  --setup              Ask for provider, API key, model and relay URL. Saves agent/keys.local.json.
  --provider <name>    ${Object.keys(PROVIDERS).join(", ")}
  --model <name>       Model name for the provider.
  --base-url <url>     Provider API base URL (required for "custom").
  --key <value>        API key for this run only. Prefer --setup or the env var.
  --relay <value>      Full relay URL (https://host/r/<room>) or just the room key.
  --room <key>         Relay room key (default base: ${DEFAULT_RELAY_BASE}).
  --max-steps <n>      Model turns before the agent stops (default ${DEFAULT_MAX_STEPS}).
  --yes                Skip the confirmation prompt before mas_code_eval (safe mode is on by default).
  --help               Print this text.

Environment overrides: MAS_AGENT_PROVIDER, MAS_AGENT_API_KEY, MAS_AGENT_MODEL,
MAS_AGENT_BASE_URL, MAS_RELAY_URL, MAS_MCP_ROOM, MAS_AGENT_KEYS (keys file path),
and each provider's own key variable (${Object.values(PROVIDERS).map((p) => p.keyEnv).filter(Boolean).join(", ")}).
`;

let cfg = null; // resolved config; redact() reads it

function redact(text) {
    let out = String(text == null ? "" : text);
    const secrets = [];
    if (cfg && cfg.apiKey) secrets.push(cfg.apiKey);
    if (cfg && cfg.relayUrl) secrets.push(cfg.relayUrl);
    for (const s of secrets) {
        if (s && s.length >= 4) out = out.split(s).join("[redacted]");
    }
    return out;
}

function fail(message) {
    console.error(redact(message));
    process.exit(1);
}

function parseArgs(argv) {
    const opts = { positional: [], maxSteps: DEFAULT_MAX_STEPS };
    const takesValue = new Set(["--provider", "--model", "--base-url", "--key", "--relay", "--room", "--max-steps"]);
    for (let i = 0; i < argv.length; i++) {
        const a = argv[i];
        if (a === "--help" || a === "-h") opts.help = true;
        else if (a === "--setup") opts.setup = true;
        else if (a === "--yes" || a === "-y") opts.yes = true;
        else if (takesValue.has(a)) {
            const v = argv[i + 1];
            if (v === undefined) fail(`missing value for ${a}`);
            i++;
            if (a === "--max-steps") opts.maxSteps = Math.max(1, parseInt(v, 10) || DEFAULT_MAX_STEPS);
            else opts[a.replace(/^--/, "").replace(/-([a-z])/g, (_, c) => c.toUpperCase())] = v;
        } else if (a.startsWith("--")) fail(`unknown option ${a} (try --help)`);
        else opts.positional.push(a);
    }
    return opts;
}

function readKeysFile() {
    try {
        return JSON.parse(fs.readFileSync(KEYS_FILE, "utf8"));
    } catch {
        return {};
    }
}

function saveKeysFile(data) {
    fs.writeFileSync(KEYS_FILE, JSON.stringify(data, null, 2) + "\n", { mode: 0o600 });
    try {
        fs.chmodSync(KEYS_FILE, 0o600);
    } catch {
        // Windows ignores the mode; the file is still kept out of git.
    }
}

function normalizeRelay(value) {
    let v = String(value || "").trim();
    if (!v) return "";
    if (!/^https?:\/\//i.test(v)) return `${DEFAULT_RELAY_BASE}/r/${v}`;
    v = v.replace(/\/+$/, "");
    if (v.endsWith("/mcp")) v = v.slice(0, -4);
    return v;
}

function relayFromRoom(room) {
    return room ? normalizeRelay(room) : "";
}

function ask(question, fallback) {
    return new Promise((resolve) => {
        const rl = readline.createInterface({ input: process.stdin, output: process.stdout });
        rl.question(question, (answer) => {
            rl.close();
            const v = answer.trim();
            resolve(v || fallback || "");
        });
    });
}

function askHidden(question) {
    return new Promise((resolve) => {
        if (!process.stdin.isTTY) {
            resolve("");
            return;
        }
        const stdin = process.stdin;
        const stdout = process.stdout;
        let value = "";
        stdout.write(question);
        stdin.setRawMode(true);
        stdin.resume();
        stdin.setEncoding("utf8");
        const finish = (result) => {
            stdin.setRawMode(false);
            stdin.pause();
            stdin.removeListener("data", onData);
            stdout.write("\n");
            resolve(String(result).trim());
        };
        const onData = (chunk) => {
            for (const ch of chunk) {
                if (ch === "\r" || ch === "\n") return finish(value);
                if (ch === "\u0003") {
                    stdin.setRawMode(false);
                    stdout.write("\n");
                    process.exit(130);
                }
                if (ch === "\u007f" || ch === "\b") value = value.slice(0, -1);
                else if (ch >= " ") value += ch;
            }
        };
        stdin.on("data", onData);
    });
}

function resolveConfig(opts, saved) {
    const providerName = opts.provider || process.env.MAS_AGENT_PROVIDER || saved.provider || "anthropic";
    const provider = PROVIDERS[providerName];
    if (!provider) fail(`unknown provider "${providerName}" (choices: ${Object.keys(PROVIDERS).join(", ")})`);
    const baseUrl = (opts.baseUrl || process.env.MAS_AGENT_BASE_URL || (saved.provider === providerName ? saved.baseUrl : "") || provider.baseUrl || "").replace(/\/+$/, "");
    const model = opts.model || process.env.MAS_AGENT_MODEL || (saved.provider === providerName ? saved.model : "") || provider.model || "";
    let apiKey = opts.key || process.env.MAS_AGENT_API_KEY || (provider.keyEnv ? process.env[provider.keyEnv] : "") || (saved.provider === providerName ? saved.apiKey : "") || "";
    const relayUrl =
        normalizeRelay(opts.relay || opts.room || process.env.MAS_RELAY_URL || process.env.MAS_MCP_ROOM || relayFromRoom(saved.room) || saved.relayUrl || "");
    return { provider: providerName, providerInfo: provider, baseUrl, model, apiKey, relayUrl };
}

function missingFields(c) {
    const missing = [];
    if (c.providerInfo.api === "openai" && !c.baseUrl) missing.push("base URL");
    if (!c.model) missing.push("model");
    if (!c.apiKey && !c.providerInfo.keyOptional) missing.push("API key");
    if (!c.relayUrl) missing.push("relay URL or room key");
    return missing;
}

async function runSetup(existing) {
    const names = Object.keys(PROVIDERS);
    console.log("MAS agent setup. The API key is typed hidden and saved only on this PC.");
    console.log(`  Providers: ${names.map((n) => `${n} (${PROVIDERS[n].label})`).join(", ")}`);
    const providerName = (await ask(`Provider [${existing.provider || "anthropic"}]: `, existing.provider || "anthropic")).toLowerCase();
    const provider = PROVIDERS[providerName];
    if (!provider) fail(`unknown provider "${providerName}"`);

    const sameProvider = existing.provider === providerName;
    let baseUrl = provider.baseUrl;
    if (provider.api === "openai" && providerName === "custom") {
        baseUrl = await ask(`API base URL [${sameProvider ? existing.baseUrl || "" : ""}]: `, sameProvider ? existing.baseUrl : "");
        if (!baseUrl) fail("custom provider needs an API base URL");
    }
    baseUrl = baseUrl.replace(/\/+$/, "");
    const model = await ask(`Model [${sameProvider && existing.model ? existing.model : provider.model}]: `, sameProvider && existing.model ? existing.model : provider.model);

    const keyPrompt = provider.keyOptional
        ? `${provider.keyHint || "API key"} (optional, press Enter for none) [press Enter to keep saved key]: `
        : `${provider.keyHint || "API key"} (hidden, press Enter to keep saved key): `;
    const typedKey = await askHidden(keyPrompt);
    let apiKey;
    if (typedKey) apiKey = typedKey;
    else if (sameProvider && existing.apiKey) apiKey = existing.apiKey;
    else apiKey = "";
    if (!apiKey && !provider.keyOptional) fail("no API key entered");

    console.log(`  Relay: paste the full client URL (${RELAY_ROOM_URL}) or just the room key.`);
    const currentRelay = sameProvider && existing.relayUrl ? existing.relayUrl : existing.relayUrl || "";
    const relayAnswer = await ask(`Relay URL or room key [${currentRelay ? "keep saved" : "required"}]: `, "");
    const relayUrl = relayAnswer ? normalizeRelay(relayAnswer) : currentRelay;
    if (!relayUrl) fail("no relay URL or room key entered");

    const data = { provider: providerName, model, apiKey, baseUrl, relayUrl };
    saveKeysFile(data);
    console.log(`Saved to ${KEYS_FILE} (key hidden, file is not tracked by git).`);
    console.log(`Provider: ${provider.label}  Model: ${model}  Relay: ${new URL(relayUrl).host}`);
    if (!apiKey && provider.keyOptional) console.log("No API key saved for this provider.");
    return data;
}

// ---- MCP relay client -----------------------------------------------------

function parseSseOrJson(text, contentType) {
    if (contentType && contentType.includes("text/event-stream")) {
        const messages = [];
        for (const line of text.split(/\r?\n/)) {
            if (line.startsWith("data:")) {
                const data = line.slice(5).trim();
                if (data && data !== "[DONE]") {
                    try {
                        messages.push(JSON.parse(data));
                    } catch {
                        // skip malformed event lines
                    }
                }
            }
        }
        return messages[messages.length - 1] || null;
    }
    return JSON.parse(text);
}

class McpClient {
    constructor(baseUrl) {
        this.url = baseUrl.replace(/\/+$/, "") + "/mcp";
        this.nextId = 1;
        this.tools = [];
    }
    async rpc(method, params) {
        const res = await fetch(this.url, {
            method: "POST",
            headers: { "Content-Type": "application/json", Accept: "application/json, text/event-stream" },
            body: JSON.stringify({ jsonrpc: "2.0", id: this.nextId++, method, params: params || {} }),
        });
        const body = await res.text();
        if (!res.ok) throw new Error(`relay ${method} failed: HTTP ${res.status} ${body.slice(0, 200)}`);
        let data;
        try {
            data = parseSseOrJson(body, res.headers.get("content-type"));
        } catch {
            throw new Error(`relay ${method} returned non-JSON: ${body.slice(0, 200)}`);
        }
        if (!data) throw new Error(`relay ${method} returned an empty response`);
        if (data.error) throw new Error(`relay ${method} error ${data.error.code}: ${data.error.message || ""}`);
        return data.result;
    }
    async connect() {
        const info = await this.rpc("initialize", {
            protocolVersion: "2025-06-18",
            capabilities: {},
            clientInfo: { name: "mas-agent", version: "1.0.0" },
        });
        const list = await this.rpc("tools/list");
        this.tools = (list && list.tools) || [];
        return info;
    }
    async callTool(name, args) {
        const result = await this.rpc("tools/call", { name, arguments: args || {} });
        const text = ((result && result.content) || [])
            .filter((item) => item && item.type === "text")
            .map((item) => item.text)
            .join("\n");
        return { text, isError: Boolean(result && result.isError) };
    }
}

// ---- model calls ----------------------------------------------------------

function sleep(ms) {
    return new Promise((resolve) => setTimeout(resolve, ms));
}

async function postJson(url, headers, body) {
    let lastError = null;
    for (let attempt = 0; attempt <= 2; attempt++) {
        let res;
        try {
            res = await fetch(url, { method: "POST", headers, body: JSON.stringify(body) });
        } catch (error) {
            throw new Error(`request to ${new URL(url).host} failed: ${error.message}`);
        }
        const text = await res.text();
        if (res.ok) {
            try {
                return JSON.parse(text);
            } catch {
                throw new Error(`model API returned non-JSON: ${text.slice(0, 200)}`);
            }
        }
        const retryable = res.status === 429 || res.status === 500 || res.status === 502 || res.status === 503 || res.status === 529;
        let detail = text.slice(0, 500);
        try {
            const parsed = JSON.parse(text);
            detail = (parsed.error && (parsed.error.message || parsed.error)) || detail;
        } catch {
            // keep raw snippet
        }
        lastError = new Error(`model API HTTP ${res.status}: ${detail}`);
        if (!retryable || attempt === 2) break;
        const wait = res.status === 429 ? 4000 : 1500;
        await sleep(wait * (attempt + 1));
    }
    throw lastError;
}

function makeAnthropic(c) {
    const headers = {
        "content-type": "application/json",
        "x-api-key": c.apiKey,
        "anthropic-version": "2023-06-01",
    };
    const tools = () =>
        c.tools.map((t) => ({
            name: t.name,
            description: t.description || "",
            input_schema: t.inputSchema || { type: "object", properties: {} },
        }));
    const history = [];
    return {
        async turn(system, userText) {
            if (history.length === 0) history.push({ role: "user", content: userText });
            const data = await postJson(`${c.baseUrl}/messages`, headers, {
                model: c.model,
                max_tokens: 2048,
                system,
                tools: tools(),
                messages: history,
            });
            const content = data.content || [];
            history.push({ role: "assistant", content });
            const text = content.filter((b) => b.type === "text").map((b) => b.text).join("");
            const calls = content
                .filter((b) => b.type === "tool_use")
                .map((b) => ({ id: b.id, name: b.name, args: b.input || {} }));
            return { text, calls };
        },
        async addToolResults(results) {
            history.push({
                role: "user",
                content: results.map((r) => ({
                    type: "tool_result",
                    tool_use_id: r.id,
                    content: r.isError ? `ERROR: ${r.text}` : r.text,
                    is_error: r.isError,
                })),
            });
        },
    };
}

function makeOpenAi(c) {
    const headers = { "content-type": "application/json" };
    if (c.apiKey) headers.authorization = `Bearer ${c.apiKey}`;
    const tools = () =>
        c.tools.map((t) => ({
            type: "function",
            function: {
                name: t.name,
                description: t.description || "",
                parameters: t.inputSchema || { type: "object", properties: {} },
            },
        }));
    const history = [];
    return {
        async turn(system, userText) {
            if (history.length === 0) {
                history.push({ role: "system", content: system });
                history.push({ role: "user", content: userText });
            }
            const data = await postJson(`${c.baseUrl}/chat/completions`, headers, {
                model: c.model,
                messages: history,
                tools: tools(),
                tool_choice: "auto",
            });
            const message = (data.choices && data.choices[0] && data.choices[0].message) || {};
            const text = message.content || "";
            const rawCalls = message.tool_calls || [];
            history.push({
                role: "assistant",
                content: text || null,
                ...(rawCalls.length ? { tool_calls: rawCalls } : {}),
            });
            const calls = rawCalls.map((call) => {
                let args = {};
                try {
                    args = JSON.parse((call.function && call.function.arguments) || "{}");
                } catch {
                    args = {};
                }
                return { id: call.id, name: call.function && call.function.name, args };
            });
            return { text, calls };
        },
        async addToolResults(results) {
            for (const r of results) {
                history.push({
                    role: "tool",
                    tool_call_id: r.id,
                    content: r.isError ? `ERROR: ${r.text}` : r.text,
                });
            }
        },
    };
}

// ---- main -----------------------------------------------------------------

function shorten(text, max) {
    const s = String(text == null ? "" : text);
    return s.length > max ? s.slice(0, max) + `\n[truncated ${s.length - max} chars]` : s;
}

async function runGoal(goal, maxSteps, yes) {
    if (!goal) fail('no goal given. Example: node agent/mas-agent.mjs "list the players"');
    const mcp = new McpClient(cfg.relayUrl);
    let info;
    try {
        info = await mcp.connect();
    } catch (error) {
        fail(`cannot reach the relay: ${error.message}\nCheck that MAS Code Interpreter is running in Roblox and the room key is right.`);
    }
    const server = (info && info.serverInfo) || {};
    if (!mcp.tools.length) fail("the relay offered no tools");
    console.error(`relay: ${new URL(cfg.relayUrl).host}  server: ${server.name || "?"} ${server.version || ""}  tools: ${mcp.tools.length}`);

    const toolsByName = new Map(mcp.tools.map((t) => [t.name, t]));
    const system = [
        "You control a Roblox client through the MAS Code Interpreter MCP relay.",
        "Use the provided tools to inspect and act. mas_code_eval runs Luau in the client.",
        "Do only what the goal asks. Do not run destructive code unless the goal says so.",
        "Tool results are returned to you verbatim. If a tool returns an error, read it and adjust.",
        "When the goal is done, reply with a short plain-text summary and no tool calls.",
    ].join(" ");
    const driver = cfg.providerInfo.api === "anthropic" ? makeAnthropic({ ...cfg, tools: mcp.tools }) : makeOpenAi({ ...cfg, tools: mcp.tools });

    for (let step = 1; step <= maxSteps; step++) {
        let reply;
        try {
            reply = await driver.turn(system, goal);
        } catch (error) {
            fail(error.message);
        }
        if (reply.text && reply.calls.length) console.error(redact(reply.text.trim()));
        if (!reply.calls.length) {
            if (!reply.text) fail("the model returned an empty reply");
            console.log(redact(reply.text.trim()));
            return;
        }
        const results = [];
        for (const call of reply.calls) {
            if (!toolsByName.has(call.name)) {
                console.error(`-> ${call.name} (unknown tool)`);
                results.push({ id: call.id, text: `Unknown tool "${call.name}". Available: ${[...toolsByName.keys()].join(", ")}`, isError: true });
                continue;
            }
            console.error(`-> ${call.name} ${shorten(JSON.stringify(call.args), 200)}`);
            if (call.name === "mas_code_eval" && !yes) {
                const code = (call.args && (call.args.code || call.args.luau || call.args.script)) || "";
                console.error("safe mode: mas_code_eval needs your yes. Code:");
                console.error(redact(String(code)));
                const answer = await ask("Run this code? [y/N] ", "");
                if (!/^y(es)?$/i.test(answer.trim())) {
                    console.error("   skipped: you did not confirm");
                    results.push({ id: call.id, text: "Skipped: you did not confirm running mas_code_eval. Re-run with --yes to skip this prompt.", isError: true });
                    continue;
                }
            }
            try {
                const out = await mcp.callTool(call.name, call.args);
                const shown = out.text.length > 500 ? out.text.slice(0, 500) + "…" : out.text;
                console.error(`   ${out.isError ? "error" : "ok"}: ${redact(shown).replace(/\n/g, " ")}`);
                results.push({ id: call.id, text: shorten(out.text, MAX_TOOL_RESULT_CHARS), isError: out.isError });
            } catch (error) {
                const message = error.message;
                console.error(`   error: ${redact(message)}`);
                results.push({ id: call.id, text: message, isError: true });
            }
        }
        await driver.addToolResults(results);
    }
    fail(`stopped after ${maxSteps} model turns without a final answer (raise --max-steps if needed)`);
}

async function main() {
    const opts = parseArgs(process.argv.slice(2));
    if (opts.help) {
        console.log(HELP);
        return;
    }
    const saved = readKeysFile();
    if (opts.setup) {
        cfg = resolveConfig(opts, saved);
        await runSetup({ ...saved, ...(opts.provider ? { provider: opts.provider } : {}) });
        return;
    }
    cfg = resolveConfig(opts, saved);
    const missing = missingFields(cfg);
    if (missing.length) {
        if (process.stdin.isTTY) {
            console.error(`setup needed (missing: ${missing.join(", ")})`);
            const data = await runSetup({ ...saved, ...cfg, provider: saved.provider || cfg.provider });
            cfg = resolveConfig(opts, data);
            const still = missingFields(cfg);
            if (still.length) fail(`still missing: ${still.join(", ")}`);
        } else {
            fail(`missing: ${missing.join(", ")}\nRun "node agent/mas-agent.mjs --setup" in a terminal, or set the env vars (see --help).`);
        }
    }
    const goal = opts.positional.join(" ").trim() || (process.stdin.isTTY ? await ask("Goal: ", "") : "");
    await runGoal(goal, opts.maxSteps, Boolean(opts.yes));
}

main().catch((error) => fail(error && error.message ? error.message : String(error)));
