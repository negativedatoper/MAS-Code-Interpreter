#!/usr/bin/env node
// MAS Code Interpreter MCP server v9.
//
// Speaks MCP (Streamable HTTP, JSON-RPC 2.0) to local MCP clients and runs the
// MAS API calls inside the Roblox client through roblox-executor-mcp, which
// listens on http://localhost:16384/mcp by default. The MAS APIs are the plain
// globals installed by the Editor tab of mas-code-interpreter-latest.lua:
// getVersion, isMAS, getJoinCode, getPlaceInfo, getPlayers, getPresence,
// getRank, isRanked, isAdmin, ExecuteCommand, LocalRequire,
// MAS_StopClientReading and getgenv().MASCodeEditor.
//
// The server is stateless: each POST to /mcp is handled on its own. It keeps
// one roblox-executor-mcp session open and re-initializes it when it expires.

import http from "node:http";
import process from "node:process";

const SERVER_NAME = "mas-code-interpreter-mcp";
const SERVER_VERSION = "9.0.0";
const MCP_PROTOCOL_VERSION = "2025-06-18";
const MAS_MARKER = "MASMCP:";
const MAX_BODY_BYTES = 2 * 1024 * 1024;
const DEFAULT_PORT = 16385;

const USAGE = `MAS Code Interpreter MCP server v${SERVER_VERSION}

Usage: node mcp-server.js [options]

Options:
  --port <number>           Localhost port to listen on (default ${DEFAULT_PORT}, env MAS_MCP_PORT)
  --roblox-url <url>        roblox-executor-mcp Streamable HTTP URL
                            (default http://localhost:16384/mcp, env MAS_ROBLOX_MCP_URL)
  --client-id <id>          Default roblox-executor-mcp clientId (env MAS_ROBLOX_CLIENT_ID)
  --thread-context <n>      Roblox thread identity for code execution (default 8, env MAS_ROBLOX_THREAD_CONTEXT)
  --timeout <ms>            Timeout for one roblox-executor-mcp request (default 60000, env MAS_ROBLOX_TIMEOUT_MS)
  --poll-wait <ms>          How long /client/poll waits for a command (default 10000, env MAS_MCP_POLL_WAIT_MS)
  --command-timeout <ms>    How long a tool call waits for the MAS script to answer (default 30000, env MAS_MCP_COMMAND_TIMEOUT_MS)
  --stdio                   Speak MCP over stdin/stdout (for MCP clients that start the server themselves).
                            Still listens on the port for the script bridge when it is free; if the
                            port is taken it keeps serving and uses the roblox-executor-mcp fallback.
  --help                    Show this help

Endpoints:
  POST /mcp                 MCP Streamable HTTP endpoint
  POST /client/poll         In-script MAS bridge: wait for the next tool call
  POST /client/result       In-script MAS bridge: post a tool call result
  GET  /health              Server and bridge configuration
  GET  /                    Same as /health

Point an MCP client at http://127.0.0.1:<port>/mcp (it binds to 127.0.0.1 only).
The MAS script v9 connects to /client/poll itself when its Settings MCP bridge is on.
If no script client is connected, MAS tools fall back to roblox-executor-mcp.`;

function parseArgs(argv) {
    const options = {};
    for (let index = 2; index < argv.length; index++) {
        const arg = argv[index];
        if (arg === "--help" || arg === "-h") {
            options.help = true;
        } else if (arg === "--port") {
            options.port = argv[++index];
        } else if (arg.startsWith("--port=")) {
            options.port = arg.slice("--port=".length);
        } else if (arg === "--roblox-url") {
            options.robloxUrl = argv[++index];
        } else if (arg.startsWith("--roblox-url=")) {
            options.robloxUrl = arg.slice("--roblox-url=".length);
        } else if (arg === "--client-id") {
            options.clientId = argv[++index];
        } else if (arg.startsWith("--client-id=")) {
            options.clientId = arg.slice("--client-id=".length);
        } else if (arg === "--thread-context") {
            options.threadContext = argv[++index];
        } else if (arg.startsWith("--thread-context=")) {
            options.threadContext = arg.slice("--thread-context=".length);
        } else if (arg === "--timeout") {
            options.timeout = argv[++index];
        } else if (arg.startsWith("--timeout=")) {
            options.timeout = arg.slice("--timeout=".length);
        } else if (arg === "--poll-wait") {
            options.pollWait = argv[++index];
        } else if (arg.startsWith("--poll-wait=")) {
            options.pollWait = arg.slice("--poll-wait=".length);
        } else if (arg === "--command-timeout") {
            options.commandTimeout = argv[++index];
        } else if (arg.startsWith("--command-timeout=")) {
            options.commandTimeout = arg.slice("--command-timeout=".length);
        } else if (arg === "--stdio") {
            options.stdio = true;
        } else {
            throw new Error(`Unknown option: ${arg}\n\n${USAGE}`);
        }
    }
    return options;
}

function toInteger(value, fallback, min, max, label) {
    if (value === undefined || value === null || value === "") {
        return fallback;
    }
    const number = Number(value);
    if (!Number.isInteger(number) || number < min || number > max) {
        throw new Error(`${label} must be an integer from ${min} to ${max}.`);
    }
    return number;
}

let cli;
try {
    cli = parseArgs(process.argv);
} catch (error) {
    console.error(String(error.message || error));
    process.exit(2);
}
if (cli.help) {
    console.log(USAGE);
    process.exit(0);
}

let config;
try {
    config = {
        port: toInteger(cli.port ?? process.env.MAS_MCP_PORT, DEFAULT_PORT, 1, 65535, "port"),
        robloxUrl: String(cli.robloxUrl ?? process.env.MAS_ROBLOX_MCP_URL ?? "http://localhost:16384/mcp").trim(),
        clientId: String(cli.clientId ?? process.env.MAS_ROBLOX_CLIENT_ID ?? "").trim(),
        threadContext: toInteger(cli.threadContext ?? process.env.MAS_ROBLOX_THREAD_CONTEXT, 8, 1, 99, "thread-context"),
        timeoutMs: toInteger(cli.timeout ?? process.env.MAS_ROBLOX_TIMEOUT_MS, 60000, 1000, 600000, "timeout"),
        pollWaitMs: toInteger(cli.pollWait ?? process.env.MAS_MCP_POLL_WAIT_MS, 10000, 1000, 60000, "poll-wait"),
        commandTimeoutMs: toInteger(cli.commandTimeout ?? process.env.MAS_MCP_COMMAND_TIMEOUT_MS, 30000, 1000, 600000, "command-timeout"),
        stdio: cli.stdio === true,
    };
} catch (error) {
    console.error(`[mas-mcp] ${error.message || error}`);
    process.exit(2);
}
if (!/^https?:\/\//i.test(config.robloxUrl)) {
    console.error("[mas-mcp] --roblox-url must start with http:// or https://");
    process.exit(2);
}

// ---------------------------------------------------------------------------
// Lua helpers
// ---------------------------------------------------------------------------

// Luau string literal. Control bytes use decimal escapes; UTF-8 bytes pass
// through unchanged so Roblox strings stay UTF-8.
function luaString(value) {
    let out = '"';
    for (const char of String(value)) {
        const code = char.codePointAt(0);
        if (char === "\\") {
            out += "\\\\";
        } else if (char === '"') {
            out += '\\"';
        } else if (char === "\n") {
            out += "\\n";
        } else if (char === "\r") {
            out += "\\r";
        } else if (char === "\t") {
            out += "\\t";
        } else if (code < 32 || code === 127) {
            out += "\\" + String(code).padStart(3, "0");
        } else {
            out += char;
        }
    }
    return out + '"';
}

// Wraps a Lua body in a pcall and returns a marked JSON line. All MAS tool
// calls go through this, so a Luau error becomes {ok:false,error:...} instead
// of a lost Roblox MCP response.
function wrapLua(body) {
    return [
        'local __mcpEnv = (type(getgenv) == "function" and getgenv()) or _G',
        "local function __mcpEmit(ok, value)",
        '    local http = game:GetService("HttpService")',
        "    local payload",
        "    if ok then",
        "        if value == nil then",
        '            payload = \'{"ok":true,"value":null}\'',
        "        else",
        "            local encoded, text = pcall(function() return http:JSONEncode(value) end)",
        '            if encoded and type(text) == "string" then',
        '                payload = \'{"ok":true,"value":\' .. text .. \'}\'',
        "            else",
        "                local okText, fallback = pcall(function()",
        "                    return http:JSONEncode({ ok = true, value = tostring(value) })",
        "                end)",
        '                if okText and type(fallback) == "string" then',
        "                    payload = fallback",
        "                else",
        "                    payload = '{\"ok\":true,\"value\":null}'",
        "                end",
        "            end",
        "        end",
        "    else",
        '        local okErr, fallback = pcall(function()',
        "            return http:JSONEncode({ ok = false, error = tostring(value) })",
        "        end)",
        '        if okErr and type(fallback) == "string" then',
        "            payload = fallback",
        "        else",
        "            payload = '{\"ok\":false,\"error\":\"Lua error (not serializable)\"}'",
        "        end",
        "    end",
        "    return 'MASMCP:' .. payload",
        "end",
        "local __mcpOk, __mcpValue = pcall(function()",
        body,
        "end)",
        "return __mcpEmit(__mcpOk, __mcpValue)",
    ].join("\n");
}

function apiBody(apiName, callArgs) {
    return [
        "local env = __mcpEnv",
        `local fn = env.${apiName} or ${apiName}`,
        'if type(fn) ~= "function" then',
        `    error("MAS API ${apiName} is not installed. Run MAS Code Interpreter v9 in the Roblox client.")`,
        "end",
        `return fn(${callArgs || ""})`,
    ].join("\n");
}

function editorBody(callCode) {
    return [
        "local env = __mcpEnv",
        "local editor = env.MASCodeEditor",
        'if type(editor) ~= "table" then',
        '    error("MASCodeEditor is not available. Run MAS Code Interpreter v9 in the Roblox client.")',
        "end",
        callCode,
    ].join("\n");
}

// Decodes the MASMCP marker out of whatever roblox-executor-mcp returned. The
// bridge normally returns the marker directly, but some executors JSON-quote
// returned strings or wrap them in a result object.
function extractJsonObject(text, fromIndex) {
    const start = text.indexOf("{", fromIndex);
    if (start === -1) {
        return null;
    }
    let depth = 0;
    let inString = false;
    let escaped = false;
    for (let index = start; index < text.length; index++) {
        const char = text[index];
        if (inString) {
            if (escaped) {
                escaped = false;
            } else if (char === "\\") {
                escaped = true;
            } else if (char === '"') {
                inString = false;
            }
            continue;
        }
        if (char === '"') {
            inString = true;
        } else if (char === "{") {
            depth++;
        } else if (char === "}") {
            depth--;
            if (depth === 0) {
                return text.slice(start, index + 1);
            }
        }
    }
    return null;
}

// roblox-executor-mcp prefixes a [client=...] line and can wrap the raw Luau
// return value in a JSON string inside an object, like
// {"MASMCP:{\"ok\":true,\"value\":9}",n=1}. Pull the first quoted string out
// so the marker decoder sees the marker text directly.
function unquoteFirstJsonString(text) {
    const start = text.indexOf('"');
    if (start === -1) {
        return null;
    }
    let escaped = false;
    for (let index = start + 1; index < text.length; index++) {
        const char = text[index];
        if (escaped) {
            escaped = false;
        } else if (char === "\\") {
            escaped = true;
        } else if (char === '"') {
            try {
                const value = JSON.parse(text.slice(start, index + 1));
                return typeof value === "string" ? value : null;
            } catch {
                return null;
            }
        }
    }
    return null;
}

function decodeMarker(raw) {
    if (typeof raw !== "string") {
        return { ok: false, error: "Roblox MCP returned no text." };
    }
    let text = raw.trim();
    const embedded = unquoteFirstJsonString(text);
    if (embedded && embedded.includes(MAS_MARKER)) {
        text = embedded.trim();
    }
    if (text.startsWith('"') && text.endsWith('"')) {
        try {
            const unquoted = JSON.parse(text);
            if (typeof unquoted === "string") {
                text = unquoted;
            }
        } catch {
            // Not a JSON string wrapper; keep the raw text.
        }
    }
    const markerAt = text.indexOf(MAS_MARKER);
    if (markerAt === -1) {
        return { ok: false, error: text || "Empty response from Roblox MCP." };
    }
    const jsonText = extractJsonObject(text, markerAt + MAS_MARKER.length);
    if (!jsonText) {
        return { ok: false, error: "MAS response is missing its JSON body: " + text.slice(0, 240) };
    }
    try {
        return JSON.parse(jsonText);
    } catch (error) {
        return { ok: false, error: "Could not decode MAS response: " + String(error.message || error) };
    }
}

function formatResult(result) {
    if (!result || typeof result !== "object") {
        return "null";
    }
    if (result.ok !== true) {
        return "Error: " + String(result.error ?? "unknown MAS error");
    }
    const value = result.value;
    if (value === undefined || value === null) {
        return "null";
    }
    if (typeof value === "string") {
        return value;
    }
    return JSON.stringify(value, null, 2);
}

// ---------------------------------------------------------------------------
// roblox-executor-mcp Streamable HTTP client
// ---------------------------------------------------------------------------

async function parseRpcMessages(response) {
    const contentType = response.headers.get("content-type") || "";
    const text = await response.text();
    if (!text.trim()) {
        return [];
    }
    const trimmed = text.trimStart();
    const looksLikeSse = contentType.includes("text/event-stream")
        || trimmed.startsWith("event:")
        || trimmed.startsWith("data:");
    if (looksLikeSse) {
        const messages = [];
        for (const block of text.split(/\r?\n\r?\n/)) {
            const dataLines = block
                .split(/\r?\n/)
                .filter((line) => line.startsWith("data:"))
                .map((line) => line.slice("data:".length).trim());
            if (dataLines.length === 0) {
                continue;
            }
            const payload = dataLines.join("\n").trim();
            if (!payload || payload === "[DONE]") {
                continue;
            }
            try {
                messages.push(JSON.parse(payload));
            } catch {
                // Ignore a keepalive or partial SSE frame.
            }
        }
        return messages;
    }
    let parsed;
    try {
        parsed = JSON.parse(text);
    } catch {
        throw new Error("roblox-executor-mcp returned non-JSON: " + text.slice(0, 240));
    }
    return Array.isArray(parsed) ? parsed : [parsed];
}

class RobloxMcpBridge {
    constructor(options) {
        this.url = options.robloxUrl;
        this.defaultClientId = options.clientId || "";
        this.threadContext = options.threadContext;
        this.timeoutMs = options.timeoutMs;
        this.sessionId = null;
        this.initialized = false;
        this.initializing = null;
        this.nextId = 1;
    }

    async post(message, includeSession) {
        const headers = {
            "Content-Type": "application/json",
            "Accept": "application/json, text/event-stream",
        };
        if (includeSession && this.sessionId) {
            headers["mcp-session-id"] = this.sessionId;
        }
        try {
            return await fetch(this.url, {
                method: "POST",
                headers,
                body: JSON.stringify(message),
                signal: AbortSignal.timeout(this.timeoutMs),
            });
        } catch (error) {
            const reason = error && error.name === "TimeoutError"
                ? `timed out after ${this.timeoutMs} ms`
                : String(error.message || error);
            throw new Error(`roblox-executor-mcp at ${this.url} is not reachable (${reason}). Start roblox-executor-mcp on localhost:16384 first.`);
        }
    }

    async ensureSession() {
        if (this.initialized) {
            return this.sessionId;
        }
        if (!this.initializing) {
            this.initializing = (async () => {
                const initId = this.nextId++;
                const response = await this.post({
                    jsonrpc: "2.0",
                    id: initId,
                    method: "initialize",
                    params: {
                        protocolVersion: MCP_PROTOCOL_VERSION,
                        capabilities: {},
                        clientInfo: { name: SERVER_NAME, version: SERVER_VERSION },
                    },
                }, false);
                if (!response.ok) {
                    const text = await response.text().catch(() => "");
                    throw new Error(`roblox-executor-mcp initialize failed with HTTP ${response.status}: ${text.slice(0, 240)}`);
                }
                const sessionId = response.headers.get("mcp-session-id") || "";
                const messages = await parseRpcMessages(response);
                const initResult = messages.find((item) => item && item.id === initId);
                if (initResult && initResult.error) {
                    throw new Error(`roblox-executor-mcp initialize error: ${initResult.error.message || JSON.stringify(initResult.error)}`);
                }
                this.sessionId = sessionId || "";
                const notify = await this.post({
                    jsonrpc: "2.0",
                    method: "notifications/initialized",
                }, true);
                await notify.text().catch(() => "");
                this.initialized = true;
                return this.sessionId;
            })().finally(() => {
                this.initializing = null;
            });
        }
        return this.initializing;
    }

    async rpc(method, params) {
        let lastError = null;
        for (let attempt = 0; attempt < 2; attempt++) {
            await this.ensureSession();
            const id = this.nextId++;
            const response = await this.post({
                jsonrpc: "2.0",
                id,
                method,
                params,
            }, true);
            if (!response.ok) {
                const text = await response.text().catch(() => "");
                lastError = new Error(`roblox-executor-mcp ${method} failed with HTTP ${response.status}: ${text.slice(0, 240)}`);
                if (attempt === 0 && (response.status === 400 || response.status === 404)) {
                    // Session expired or was never valid; re-initialize once.
                    this.sessionId = null;
                    this.initialized = false;
                    continue;
                }
                throw lastError;
            }
            const messages = await parseRpcMessages(response);
            const hit = messages.find((item) => item && item.id === id)
                || messages.find((item) => item && (item.result !== undefined || item.error !== undefined))
                || null;
            if (!hit) {
                lastError = new Error(`roblox-executor-mcp returned no response for ${method}.`);
                if (attempt === 0) {
                    this.sessionId = null;
                    this.initialized = false;
                    continue;
                }
                throw lastError;
            }
            if (hit.error) {
                const error = new Error(`roblox-executor-mcp ${method} error: ${hit.error.message || JSON.stringify(hit.error)}`);
                error.rpcError = hit.error;
                throw error;
            }
            return hit.result;
        }
        throw lastError || new Error(`roblox-executor-mcp ${method} failed.`);
    }

    async callTool(name, args) {
        const result = await this.rpc("tools/call", { name, arguments: args || {} });
        const content = Array.isArray(result && result.content) ? result.content : [];
        const text = content
            .filter((item) => item && item.type === "text" && typeof item.text === "string")
            .map((item) => item.text)
            .join("\n");
        if (result && result.isError) {
            throw new Error(text || `roblox-executor-mcp tool ${name} failed.`);
        }
        return { text, raw: result };
    }

    async getDataByCode(code, options = {}) {
        const args = {
            code,
            threadContext: this.threadContext,
        };
        const clientId = options.clientId || this.defaultClientId;
        if (clientId) {
            args.clientId = clientId;
        }
        if (options.timeout !== undefined) {
            args.timeout = options.timeout;
        }
        const result = await this.callTool("get-data-by-code", args);
        return result.text;
    }

    async execute(code, options = {}) {
        const args = {
            code,
            threadContext: this.threadContext,
        };
        const clientId = options.clientId || this.defaultClientId;
        if (clientId) {
            args.clientId = clientId;
        }
        return this.callTool("execute", args);
    }

    async listClients() {
        return this.callTool("list-clients", {});
    }

    async setActiveClient(clientId) {
        return this.callTool("set-active-client", { clientId });
    }

    async consoleOutput(args) {
        return this.callTool("get-console-output", args);
    }
}

const bridge = new RobloxMcpBridge(config);

// ---------------------------------------------------------------------------
// In-script MAS bridge: the v9 script polls /client/poll and answers through
// /client/result, so the MAS tools work without roblox-executor-mcp running.
// ---------------------------------------------------------------------------

class ScriptClient {
    constructor(clientId) {
        this.clientId = clientId;
        this.version = "";
        this.name = "";
        this.placeId = 0;
        this.jobId = "";
        this.lastSeen = 0;
        this.queue = [];
        this.pendingPoll = null;
    }
}

class ScriptBridge {
    constructor(options) {
        this.clients = new Map();
        this.nextCommandId = 1;
        this.pollWaitMs = options.pollWaitMs;
        this.commandTimeoutMs = options.commandTimeoutMs;
        this.maxAgeMs = Math.max(this.pollWaitMs * 2 + 5000, 30000);
        this.resultWaiters = new Map();
    }

    touch(clientId, meta) {
        let client = this.clients.get(clientId);
        if (!client) {
            client = new ScriptClient(clientId);
            this.clients.set(clientId, client);
        }
        client.lastSeen = Date.now();
        if (meta && typeof meta === "object") {
            if (meta.version !== undefined) {
                client.version = String(meta.version);
            }
            if (meta.name !== undefined) {
                client.name = String(meta.name);
            }
            if (meta.placeId !== undefined) {
                client.placeId = meta.placeId;
            }
            if (meta.jobId !== undefined) {
                client.jobId = String(meta.jobId);
            }
        }
        return client;
    }

    liveClients() {
        const now = Date.now();
        const live = [];
        for (const client of this.clients.values()) {
            if (now - client.lastSeen <= this.maxAgeMs) {
                live.push(client);
            } else if (!client.pendingPoll && client.queue.length === 0) {
                this.clients.delete(client.clientId);
            }
        }
        return live;
    }

    pick(targetClientId) {
        const live = this.liveClients();
        if (live.length === 0) {
            return null;
        }
        if (targetClientId) {
            const target = live.find((client) => client.clientId === targetClientId);
            if (target) {
                return target;
            }
        }
        if (config.clientId) {
            const preferred = live.find((client) => client.clientId === config.clientId);
            if (preferred) {
                return preferred;
            }
        }
        if (live.length === 1) {
            return live[0];
        }
        throw new Error("Multiple MAS script clients are connected (" + live.map((client) => client.clientId).join(", ") + "). Pass clientId to pick one.");
    }

    poll(clientId, meta) {
        const client = this.touch(clientId, meta);
        if (client.queue.length > 0) {
            return Promise.resolve({ ok: true, command: client.queue.shift(), waitMs: this.pollWaitMs });
        }
        if (client.pendingPoll) {
            const previous = client.pendingPoll;
            client.pendingPoll = null;
            previous({ ok: true, command: null, waitMs: this.pollWaitMs });
        }
        return new Promise((resolve) => {
            let settled = false;
            let timer = null;
            const finish = (payload) => {
                if (settled) {
                    return;
                }
                settled = true;
                if (timer) {
                    clearTimeout(timer);
                }
                if (client.pendingPoll === finish) {
                    client.pendingPoll = null;
                }
                resolve(payload);
            };
            timer = setTimeout(() => finish({ ok: true, command: null, waitMs: this.pollWaitMs }), this.pollWaitMs);
            client.pendingPoll = finish;
        });
    }

    sendCommand(client, code) {
        return new Promise((resolve, reject) => {
            const id = this.nextCommandId++;
            const key = client.clientId + ":" + id;
            const timer = setTimeout(() => {
                this.resultWaiters.delete(key);
                client.queue = client.queue.filter((item) => item.id !== id);
                reject(new Error(`Timed out after ${this.commandTimeoutMs} ms waiting for the MAS script client (${client.clientId}) to answer.`));
            }, this.commandTimeoutMs);
            this.resultWaiters.set(key, { resolve, reject, timer });
            const command = { id, code };
            if (client.pendingPoll) {
                const deliver = client.pendingPoll;
                client.pendingPoll = null;
                deliver({ ok: true, command, waitMs: this.pollWaitMs });
            } else {
                client.queue.push(command);
            }
        });
    }

    submitResult(clientId, id, payload) {
        const key = clientId + ":" + id;
        const waiter = this.resultWaiters.get(key);
        if (!waiter) {
            return false;
        }
        this.resultWaiters.delete(key);
        clearTimeout(waiter.timer);
        if (payload && payload.ok === false) {
            waiter.reject(new Error(String(payload.error || "MAS script execution failed.")));
        } else {
            waiter.resolve(payload && typeof payload.text === "string" ? payload.text : "");
        }
        return true;
    }
}

const scriptBridge = new ScriptBridge(config);

// ---------------------------------------------------------------------------
// Argument validation
// ---------------------------------------------------------------------------

function requireString(args, key) {
    if (typeof args[key] !== "string") {
        throw new Error(`${key} must be a string.`);
    }
    return args[key];
}

function optionalString(args, key) {
    const value = args[key];
    if (value === undefined || value === null) {
        return undefined;
    }
    if (typeof value !== "string") {
        throw new Error(`${key} must be a string.`);
    }
    return value;
}

function optionalNumber(args, key, min, max) {
    const value = args[key];
    if (value === undefined || value === null) {
        return undefined;
    }
    if (typeof value !== "number" || !Number.isFinite(value) || value < min || value > max) {
        throw new Error(`${key} must be a number from ${min} to ${max}.`);
    }
    return value;
}

function clientIdFrom(args) {
    return optionalString(args, "clientId");
}

async function runMas(body, args) {
    const code = wrapLua(body);
    const requestedClientId = clientIdFrom(args);
    const scriptClient = scriptBridge.pick(requestedClientId);
    if (scriptClient) {
        const raw = await scriptBridge.sendCommand(scriptClient, code);
        return formatResult(decodeMarker(raw));
    }
    if (scriptBridge.liveClients().length > 0) {
        throw new Error("No MAS script client matches the requested clientId.");
    }
    const raw = await bridge.getDataByCode(code, { clientId: requestedClientId });
    return formatResult(decodeMarker(raw));
}

function playerNameArg(args) {
    const name = optionalString(args, "playerName");
    return name === undefined || name === "" ? "nil" : luaString(name);
}

// ---------------------------------------------------------------------------
// Tool definitions
// ---------------------------------------------------------------------------

const clientIdProperty = {
    type: "string",
    description: "Optional roblox-executor-mcp clientId. Targets one client when several are connected.",
};

function schema(properties, required) {
    const result = {
        type: "object",
        properties: Object.assign({}, properties || {}, { clientId: clientIdProperty }),
        additionalProperties: false,
    };
    if (required && required.length > 0) {
        result.required = required;
    }
    return result;
}

const tools = [
    {
        name: "mas_get_version",
        description: "Read the MAS Code Interpreter version running in the Roblox client (getVersion()).",
        inputSchema: schema(),
        run: (args) => runMas(apiBody("getVersion", ""), args),
    },
    {
        name: "mas_is_mas",
        description: "Return true when the Roblox game is Make a Server! (isMAS()).",
        inputSchema: schema(),
        run: (args) => runMas(apiBody("isMAS", ""), args),
    },
    {
        name: "mas_get_join_code",
        description: "Return the Make a Server! server join code, or an empty string elsewhere (getJoinCode()).",
        inputSchema: schema(),
        run: (args) => runMas(apiBody("getJoinCode", ""), args),
    },
    {
        name: "mas_get_place_info",
        description: "Return placeId, gameId, jobId, isMAS, version, players, maxPlayers and joinCode (getPlaceInfo()).",
        inputSchema: schema(),
        run: (args) => runMas(apiBody("getPlaceInfo", ""), args),
    },
    {
        name: "mas_get_players",
        description: "List every player in the server with name, displayName, userId, localPlayer, rankId, rankName and ranked (getPlayers()).",
        inputSchema: schema(),
        run: (args) => runMas(apiBody("getPlayers", ""), args),
    },
    {
        name: "mas_get_presence",
        description: "List the users tab entries: copies of the MAS script running right now (getPresence()).",
        inputSchema: schema(),
        run: (args) => runMas(apiBody("getPresence", ""), args),
    },
    {
        name: "mas_get_rank",
        description: "Read HD Admin rank data (getRank). With playerName it returns that player's rank entry. Without it returns { player, server } where player is your own rank and server is the full snapshot.",
        inputSchema: schema({
            playerName: { type: "string", description: "Player name. Omit to read your own rank and the server snapshot." },
        }),
        run: (args) => {
            const body = [
                "local env = __mcpEnv",
                "local fn = env.getRank or getRank",
                'if type(fn) ~= "function" then',
                '    error("MAS API getRank is not installed. Run MAS Code Interpreter v9 in the Roblox client.")',
                "end",
                `local wanted = ${playerNameArg(args)}`,
                "if wanted == nil then",
                "    local own, snapshot = fn()",
                "    return { player = own, server = snapshot }",
                "end",
                "return fn(wanted)",
            ].join("\n");
            return runMas(body, args);
        },
    },
    {
        name: "mas_is_ranked",
        description: "Return true when the server ranks the player above 0 (isRanked). Omit playerName to check your own rank.",
        inputSchema: schema({
            playerName: { type: "string", description: "Player name. Omit to check your own rank." },
        }),
        run: (args) => runMas(apiBody("isRanked", playerNameArg(args)), args),
    },
    {
        name: "mas_is_admin",
        description: "Return true when the player is Admin or higher on the server (isAdmin). Omit playerName to check your own rank.",
        inputSchema: schema({
            playerName: { type: "string", description: "Player name. Omit to check your own rank." },
        }),
        run: (args) => runMas(apiBody("isAdmin", playerNameArg(args)), args),
    },
    {
        name: "mas_execute_command",
        description: "Send an HD Admin command through ExecuteCommand(command). Adds the ; prefix when missing and refuses without sending when you have no rank. Returns ok and message.",
        inputSchema: schema({
            command: { type: "string", description: "HD Admin command, with or without the ; prefix." },
        }, ["command"]),
        run: (args) => {
            const command = requireString(args, "command");
            const body = [
                "local env = __mcpEnv",
                "local fn = env.ExecuteCommand or ExecuteCommand",
                'if type(fn) ~= "function" then',
                '    error("MAS API ExecuteCommand is not installed. Run MAS Code Interpreter v9 in the Roblox client.")',
                "end",
                `local ok, message = fn(${luaString(command)})`,
                "return { ok = ok, message = message }",
            ].join("\n");
            return runMas(body, args);
        },
    },
    {
        name: "mas_stop_client_reading",
        description: "Stop every generated logic graph script started in this session and return how many stopped (MAS_StopClientReading()).",
        inputSchema: schema(),
        run: (args) => runMas(apiBody("MAS_StopClientReading", ""), args),
    },
    {
        name: "mas_local_require",
        description: "Load a Luau module from MAS_Code and return what it returns (LocalRequire(path)). Relative paths resolve next to the running file; others from the MAS_Code root.",
        inputSchema: schema({
            path: { type: "string", description: "Module path, for example ./util or lib/util." },
        }, ["path"]),
        run: (args) => runMas(apiBody("LocalRequire", luaString(requireString(args, "path"))), args),
    },
    {
        name: "mas_code_eval",
        description: "Run Luau in the Roblox client and return its value as JSON. MAS API globals are available. Errors are returned as text, not thrown.",
        inputSchema: schema({
            code: { type: "string", description: "Luau source. Use return to send a value back." },
        }, ["code"]),
        run: (args) => {
            const code = requireString(args, "code");
            const body = [
                `local source = ${luaString(code)}`,
                'local chunk, compileError = loadstring(source, "@mas-mcp-eval")',
                "if not chunk then",
                '    error("Compile error: " .. tostring(compileError))',
                "end",
                "return chunk()",
            ].join("\n");
            return runMas(body, args);
        },
    },
    {
        name: "mas_editor_get_text",
        description: "Read the active Editor buffer text (MASCodeEditor.getText()).",
        inputSchema: schema(),
        run: (args) => runMas(editorBody('if type(editor.getText) ~= "function" then error("MASCodeEditor.getText is missing.") end\nreturn editor.getText()'), args),
    },
    {
        name: "mas_editor_set_text",
        description: "Replace the active Editor buffer text (MASCodeEditor.setText(text)).",
        inputSchema: schema({
            text: { type: "string", description: "New full buffer text." },
        }, ["text"]),
        run: (args) => {
            const text = requireString(args, "text");
            return runMas(editorBody(`if type(editor.setText) ~= "function" then error("MASCodeEditor.setText is missing.") end\neditor.setText(${luaString(text)})\nreturn { updated = true }`), args);
        },
    },
    {
        name: "mas_editor_select",
        description: "Set the Editor selection (MASCodeEditor.select(anchor, cursor)). Positions are 1-based character offsets; omit either to use the existing default of 1.",
        inputSchema: schema({
            anchor: { type: "number", description: "Selection anchor, 1-based." },
            cursor: { type: "number", description: "Caret position, 1-based." },
        }),
        run: (args) => {
            const anchor = optionalNumber(args, "anchor", 1, 10000000);
            const cursor = optionalNumber(args, "cursor", 1, 10000000);
            const body = editorBody([
                'if type(editor.select) ~= "function" then error("MASCodeEditor.select is missing.") end',
                `editor.select(${anchor === undefined ? "nil" : anchor}, ${cursor === undefined ? "nil" : cursor})`,
                "return { selected = true }",
            ].join("\n"));
            return runMas(body, args);
        },
    },
    {
        name: "mas_editor_run",
        description: "Run the whole active Editor buffer in the Roblox client (MASCodeEditor.run()).",
        inputSchema: schema(),
        run: (args) => runMas(editorBody('if type(editor.run) ~= "function" then error("MASCodeEditor.run is missing.") end\neditor.run()\nreturn { started = true }'), args),
    },
    {
        name: "mas_editor_exec",
        description: "Run the Editor selection, or the whole buffer when nothing is selected (MASCodeEditor.exec()).",
        inputSchema: schema(),
        run: (args) => runMas(editorBody('if type(editor.exec) ~= "function" then error("MASCodeEditor.exec is missing.") end\neditor.exec()\nreturn { started = true }'), args),
    },
    {
        name: "mas_editor_focus",
        description: "Give keyboard focus to the Editor code pane (MASCodeEditor.focus()).",
        inputSchema: schema(),
        run: (args) => runMas(editorBody('if type(editor.focus) ~= "function" then error("MASCodeEditor.focus is missing.") end\neditor.focus()\nreturn true'), args),
    },
    {
        name: "mas_editor_blur",
        description: "Remove keyboard focus from the Editor code pane (MASCodeEditor.blur()).",
        inputSchema: schema(),
        run: (args) => runMas(editorBody('if type(editor.blur) ~= "function" then error("MASCodeEditor.blur is missing.") end\neditor.blur()\nreturn true'), args),
    },
    {
        name: "mas_editor_refresh",
        description: "Refresh Editor chrome, selection and caret after edits (MASCodeEditor.refresh()).",
        inputSchema: schema(),
        run: (args) => runMas(editorBody('if type(editor.refresh) ~= "function" then error("MASCodeEditor.refresh is missing.") end\neditor.refresh()\nreturn true'), args),
    },
    {
        name: "roblox_list_clients",
        description: "List the Roblox clients roblox-executor-mcp can reach, with clientId and session metadata (proxy for its list-clients tool).",
        inputSchema: schema(),
        run: async () => {
            const result = await bridge.listClients();
            return result.text || "(no client list text)";
        },
    },
    {
        name: "roblox_set_active_client",
        description: "Set the default Roblox client for the roblox-executor-mcp session (proxy for set-active-client).",
        inputSchema: schema({
            clientId: { type: "string", description: "The clientId from roblox_list_clients." },
        }, ["clientId"]),
        run: async (args) => {
            const clientId = requireString(args, "clientId");
            const result = await bridge.setActiveClient(clientId);
            return result.text || "Active client set.";
        },
    },
    {
        name: "roblox_get_data",
        description: "Run Luau through roblox-executor-mcp get-data-by-code and return its raw text result. Use mas_code_eval for the wrapped MAS serialization.",
        inputSchema: schema({
            code: { type: "string", description: "Luau code to run in the Roblox client." },
            timeout: { type: "number", description: "Optional get-data-by-code timeout value." },
        }, ["code"]),
        run: async (args) => {
            const code = requireString(args, "code");
            const request = { code };
            const timeout = optionalNumber(args, "timeout", 0, 600000);
            if (timeout !== undefined) {
                request.timeout = timeout;
            }
            const clientId = clientIdFrom(args);
            if (clientId) {
                request.clientId = clientId;
            }
            const result = await bridge.callTool("get-data-by-code", request);
            return result.text || "(no data)";
        },
    },
    {
        name: "roblox_execute",
        description: "Execute Luau in the Roblox client through roblox-executor-mcp execute (no return value).",
        inputSchema: schema({
            code: { type: "string", description: "Luau code to execute." },
        }, ["code"]),
        run: async (args) => {
            const code = requireString(args, "code");
            const result = await bridge.execute(code, { clientId: clientIdFrom(args) });
            return result.text || "Executed.";
        },
    },
    {
        name: "roblox_console_output",
        description: "Read recent console output through roblox-executor-mcp get-console-output.",
        inputSchema: schema({
            limit: { type: "number", description: "Maximum number of log entries to return." },
        }),
        run: async (args) => {
            const request = {};
            const limit = optionalNumber(args, "limit", 1, 1000);
            if (limit !== undefined) {
                request.limit = limit;
            }
            const clientId = clientIdFrom(args);
            if (clientId) {
                request.clientId = clientId;
            }
            const result = await bridge.consoleOutput(request);
            return result.text || "(no console output)";
        },
    },
];

const toolsByName = new Map(tools.map((tool) => [tool.name, tool]));

// ---------------------------------------------------------------------------
// MCP JSON-RPC handling
// ---------------------------------------------------------------------------

function rpcError(id, code, message) {
    return {
        jsonrpc: "2.0",
        id: id === undefined ? null : id,
        error: { code, message },
    };
}

async function handleRpc(message) {
    if (!message || typeof message !== "object" || message.jsonrpc !== "2.0" || typeof message.method !== "string") {
        return rpcError(message && message.id, -32600, "Invalid Request");
    }
    const hasId = Object.prototype.hasOwnProperty.call(message, "id");
    if (!hasId) {
        // Notifications (notifications/initialized, notifications/cancelled, ...)
        // need no response. Unknown notifications are ignored.
        return null;
    }
    const id = message.id;
    try {
        switch (message.method) {
            case "initialize": {
                const requested = message.params && typeof message.params.protocolVersion === "string"
                    ? message.params.protocolVersion
                    : MCP_PROTOCOL_VERSION;
                return {
                    jsonrpc: "2.0",
                    id,
                    result: {
                        protocolVersion: requested,
                        capabilities: { tools: { listChanged: false } },
                        serverInfo: { name: SERVER_NAME, version: SERVER_VERSION },
                        instructions: "MAS Code Interpreter APIs from a running Roblox client. Requires MAS Code Interpreter v9 in the client and roblox-executor-mcp on localhost:16384 (or --roblox-url). Use mas_code_eval for raw Luau, mas_editor_* for the Editor buffer, and roblox_* to talk to roblox-executor-mcp directly.",
                    },
                };
            }
            case "ping":
                return { jsonrpc: "2.0", id, result: {} };
            case "tools/list":
                return {
                    jsonrpc: "2.0",
                    id,
                    result: {
                        tools: tools.map((tool) => ({
                            name: tool.name,
                            description: tool.description,
                            inputSchema: tool.inputSchema,
                        })),
                    },
                };
            case "tools/call": {
                const params = message.params || {};
                const name = params.name;
                const tool = typeof name === "string" ? toolsByName.get(name) : undefined;
                if (!tool) {
                    return rpcError(id, -32602, `Unknown tool: ${String(name)}`);
                }
                const args = params.arguments && typeof params.arguments === "object" && !Array.isArray(params.arguments)
                    ? params.arguments
                    : {};
                try {
                    const text = await tool.run(args);
                    return {
                        jsonrpc: "2.0",
                        id,
                        result: { content: [{ type: "text", text: String(text) }] },
                    };
                } catch (error) {
                    return {
                        jsonrpc: "2.0",
                        id,
                        result: {
                            content: [{ type: "text", text: "Error: " + String(error && error.message ? error.message : error) }],
                            isError: true,
                        },
                    };
                }
            }
            default:
                return rpcError(id, -32601, `Method not found: ${message.method}`);
        }
    } catch (error) {
        return rpcError(id, -32603, String(error && error.message ? error.message : error));
    }
}

function readBody(req) {
    return new Promise((resolve, reject) => {
        const chunks = [];
        let size = 0;
        req.on("data", (chunk) => {
            size += chunk.length;
            if (size > MAX_BODY_BYTES) {
                const error = new Error("Request body is too large.");
                error.statusCode = 413;
                reject(error);
                req.destroy();
                return;
            }
            chunks.push(chunk);
        });
        req.on("end", () => resolve(Buffer.concat(chunks).toString("utf8")));
        req.on("error", reject);
    });
}

function sendJson(res, statusCode, payload, extraHeaders) {
    const body = JSON.stringify(payload);
    res.writeHead(statusCode, Object.assign({
        "Content-Type": "application/json; charset=utf-8",
        "Content-Length": Buffer.byteLength(body),
    }, extraHeaders || {}));
    res.end(body);
}

function wantsSse(req) {
    const accept = String(req.headers.accept || "").toLowerCase();
    return accept.includes("text/event-stream") && !accept.includes("application/json");
}

function sendRpcResponse(req, res, payload) {
    if (wantsSse(req)) {
        const body = "event: message\ndata: " + JSON.stringify(payload) + "\n\n";
        res.writeHead(200, {
            "Content-Type": "text/event-stream; charset=utf-8",
            "Content-Length": Buffer.byteLength(body),
            "Cache-Control": "no-cache",
        });
        res.end(body);
        return;
    }
    sendJson(res, 200, payload);
}

async function handleMcpPost(req, res) {
    let raw;
    try {
        raw = await readBody(req);
    } catch (error) {
        sendJson(res, error.statusCode || 400, rpcError(null, -32600, String(error.message || error)));
        return;
    }
    let parsed;
    try {
        parsed = JSON.parse(raw);
    } catch {
        sendJson(res, 400, rpcError(null, -32700, "Parse error: request body is not valid JSON."));
        return;
    }
    const batch = Array.isArray(parsed);
    const messages = batch ? parsed : [parsed];
    if (messages.length === 0) {
        sendJson(res, 400, rpcError(null, -32600, "Invalid Request: empty batch."));
        return;
    }
    const responses = [];
    for (const message of messages) {
        const response = await handleRpc(message);
        if (response) {
            responses.push(response);
        }
    }
    if (responses.length === 0) {
        res.writeHead(202);
        res.end();
        return;
    }
    sendRpcResponse(req, res, batch ? responses : responses[0]);
}

async function readJsonBody(req) {
    const raw = await readBody(req);
    try {
        return JSON.parse(raw);
    } catch {
        const error = new Error("Request body is not valid JSON.");
        error.statusCode = 400;
        throw error;
    }
}

async function handleClientPoll(req, res) {
    try {
        const body = await readJsonBody(req);
        const clientId = typeof body.clientId === "string" && body.clientId ? body.clientId : "";
        if (!clientId) {
            sendJson(res, 400, { ok: false, error: "clientId is required." });
            return;
        }
        const result = await scriptBridge.poll(clientId, body);
        sendJson(res, 200, result);
    } catch (error) {
        sendJson(res, error.statusCode || 400, { ok: false, error: String(error.message || error) });
    }
}

async function handleClientResult(req, res) {
    try {
        const body = await readJsonBody(req);
        const clientId = typeof body.clientId === "string" ? body.clientId : "";
        const id = Number(body.id);
        if (!clientId || !Number.isFinite(id)) {
            sendJson(res, 400, { ok: false, error: "clientId and numeric id are required." });
            return;
        }
        scriptBridge.touch(clientId, null);
        const accepted = scriptBridge.submitResult(clientId, id, body);
        sendJson(res, 200, { ok: true, accepted });
    } catch (error) {
        sendJson(res, error.statusCode || 400, { ok: false, error: String(error.message || error) });
    }
}

const server = http.createServer((req, res) => {
    const requestUrl = new URL(req.url || "/", "http://127.0.0.1");
    const pathname = requestUrl.pathname;

    if (pathname === "/client/poll" && req.method === "POST") {
        handleClientPoll(req, res);
        return;
    }
    if (pathname === "/client/result" && req.method === "POST") {
        handleClientResult(req, res);
        return;
    }

    if (pathname === "/mcp") {
        if (req.method === "POST") {
            handleMcpPost(req, res).catch((error) => {
                if (!res.headersSent) {
                    sendJson(res, 500, rpcError(null, -32603, String(error && error.message ? error.message : error)));
                } else {
                    res.end();
                }
            });
            return;
        }
        if (req.method === "GET") {
            // This stateless server offers no server-initiated SSE stream.
            // The MCP Streamable HTTP spec uses 405 for that case.
            sendJson(res, 405, rpcError(null, -32000, "SSE stream is not offered; POST JSON-RPC to /mcp."), { Allow: "POST" });
            return;
        }
        if (req.method === "DELETE") {
            res.writeHead(204);
            res.end();
            return;
        }
        sendJson(res, 405, rpcError(null, -32000, "Method not allowed."), { Allow: "POST, GET, DELETE" });
        return;
    }

    if (req.method === "GET" && (pathname === "/" || pathname === "/health")) {
        sendJson(res, 200, {
            ok: true,
            name: SERVER_NAME,
            version: SERVER_VERSION,
            endpoint: `http://127.0.0.1:${config.port}/mcp`,
            robloxMcpUrl: config.robloxUrl,
            clientId: config.clientId || null,
            threadContext: config.threadContext,
            pollWaitMs: config.pollWaitMs,
            commandTimeoutMs: config.commandTimeoutMs,
            scriptClients: scriptBridge.liveClients().map((client) => ({
                clientId: client.clientId,
                version: client.version,
                name: client.name,
                placeId: client.placeId,
                jobId: client.jobId,
                lastSeenMsAgo: Date.now() - client.lastSeen,
            })),
            toolCount: tools.length,
        });
        return;
    }

    sendJson(res, 404, { error: "Not found. Use POST /mcp for MCP JSON-RPC, POST /client/poll for the script bridge or GET /health." });
});

server.on("error", (error) => {
    if (error && error.code === "EADDRINUSE") {
        if (config.stdio) {
            console.error(`[mas-mcp] port ${config.port} is already in use; stdio mode keeps serving and uses the roblox-executor-mcp fallback.`);
            return;
        }
        console.error(`[mas-mcp] port ${config.port} is already in use. Pick another with --port <number> or MAS_MCP_PORT.`);
    } else if (config.stdio) {
        console.error("[mas-mcp] bridge listener error: " + String(error && error.message ? error.message : error));
        return;
    } else {
        console.error("[mas-mcp] server error: " + String(error && error.message ? error.message : error));
    }
    process.exit(1);
});

// MCP stdio transport: one JSON-RPC message per line on stdin/stdout. The
// stdout stream carries protocol messages only, so every log line goes to
// stderr. Used by clients (Codex, Gemini CLI, Copilot, ...) that start the
// server themselves, which is the zero-install path: no port and nothing to
// launch by hand.
function startStdio() {
    let buffer = "";
    const send = (payload) => process.stdout.write(JSON.stringify(payload) + "\n");
    const handleLine = async (line) => {
        const trimmed = line.trim();
        if (!trimmed) {
            return;
        }
        let parsed;
        try {
            parsed = JSON.parse(trimmed);
        } catch {
            send(rpcError(null, -32700, "Parse error: message is not valid JSON."));
            return;
        }
        const batch = Array.isArray(parsed);
        const messages = batch ? parsed : [parsed];
        const responses = [];
        for (const message of messages) {
            const response = await handleRpc(message);
            if (response) {
                responses.push(response);
            }
        }
        if (responses.length === 0) {
            return;
        }
        send(batch ? responses : responses[0]);
    };
    const onLine = (line) => {
        handleLine(line).catch((error) => {
            send(rpcError(null, -32603, String(error && error.message ? error.message : error)));
        });
    };
    process.stdin.setEncoding("utf8");
    process.stdin.on("data", (chunk) => {
        buffer += chunk;
        let index;
        while ((index = buffer.indexOf("\n")) >= 0) {
            const line = buffer.slice(0, index);
            buffer = buffer.slice(index + 1);
            onLine(line);
        }
    });
    process.stdin.on("end", () => {
        if (buffer.trim()) {
            onLine(buffer);
            buffer = "";
        }
        shutdown();
    });
    process.stdin.on("error", () => shutdown());
    console.error(`[mas-mcp] ${SERVER_NAME} v${SERVER_VERSION} speaking MCP over stdio`);
}

server.listen(config.port, "127.0.0.1", () => {
    console.error(`[mas-mcp] ${SERVER_NAME} v${SERVER_VERSION} listening on http://127.0.0.1:${config.port}/mcp`);
    console.error(`[mas-mcp] script bridge: POST http://127.0.0.1:${config.port}/client/poll (poll wait ${config.pollWaitMs} ms)`);
    console.error(`[mas-mcp] fallback: roblox-executor-mcp at ${config.robloxUrl} (threadContext ${config.threadContext}${config.clientId ? ", clientId " + config.clientId : ""})`);
});
if (config.stdio) {
    startStdio();
}

function shutdown() {
    server.close(() => process.exit(0));
    setTimeout(() => process.exit(0), 500).unref();
}
process.on("SIGINT", shutdown);
process.on("SIGTERM", shutdown);
