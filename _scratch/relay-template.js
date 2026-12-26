// MAS Code Interpreter MCP relay (Freebuff Sites Worker, Cloudflare D1).
//
// Public, zero-install MCP endpoint. The Roblox script connects out to it with
// the executor request function; any MCP client points at /r/<room>/mcp. The
// room key in the path is the shared secret. Tool definitions and Lua wrapping
// come from mcp-server.js through _scratch/build-relay.mjs, so the relay and the
// local server expose the same MAS tools.

const SERVER_NAME = "mas-code-interpreter-mcp";
const SERVER_VERSION = "9.0.0";
const MCP_PROTOCOL_VERSION = "2025-06-18";
const MAS_MARKER = "MASMCP:";
const MAX_BODY_BYTES = 512 * 1024;
const POLL_WAIT_MS = 2500;
const POLL_STEP_MS = 400;
const RESULT_STEP_MS = 400;
const COMMAND_TIMEOUT_MS = 15000;
const COMMAND_TTL_MS = 10 * 60 * 1000;
const CLIENT_TTL_MS = 30 * 1000;

function json(payload, status) {
    return new Response(JSON.stringify(payload), {
        status: status || 200,
        headers: { "Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store" },
    });
}

function nowMs() {
    return Date.now();
}

function sleep(ms) {
    return new Promise((resolve) => setTimeout(resolve, ms));
}

async function readJson(request) {
    const raw = await request.text();
    if (raw.length > MAX_BODY_BYTES) {
        throw new Error("Request body is too large.");
    }
    return JSON.parse(raw);
}

// ---------------------------------------------------------------------------
// D1 storage: command queue + connected script clients
// ---------------------------------------------------------------------------

const SCHEMA = [
    "CREATE TABLE IF NOT EXISTS commands (id TEXT PRIMARY KEY, room TEXT NOT NULL, code TEXT NOT NULL, created_at INTEGER NOT NULL, claimed_at INTEGER, done INTEGER NOT NULL DEFAULT 0, ok INTEGER, text TEXT, error TEXT)",
    "CREATE INDEX IF NOT EXISTS commands_queue ON commands (room, claimed_at, done, created_at)",
    "CREATE TABLE IF NOT EXISTS clients (room TEXT NOT NULL, client_id TEXT NOT NULL, version TEXT, name TEXT, place_id TEXT, job_id TEXT, last_seen INTEGER NOT NULL, PRIMARY KEY (room, client_id))",
];
let schemaPromise = null;
function ensureSchema(env) {
    if (!schemaPromise) {
        schemaPromise = (async () => {
            for (const statement of SCHEMA) {
                await env.DB.prepare(statement).run();
            }
        })().catch((error) => {
            schemaPromise = null;
            throw error;
        });
    }
    return schemaPromise;
}

async function enqueueCommand(env, room, code) {
    const id = crypto.randomUUID();
    const now = nowMs();
    await env.DB.prepare("INSERT INTO commands (id, room, code, created_at) VALUES (?1, ?2, ?3, ?4)")
        .bind(id, room, code, now)
        .run();
    await env.DB.prepare("DELETE FROM commands WHERE created_at < ?1").bind(now - COMMAND_TTL_MS).run();
    return id;
}

async function claimNextCommand(env, room) {
    const row = await env.DB.prepare(
        "SELECT id, code FROM commands WHERE room = ?1 AND claimed_at IS NULL AND done = 0 ORDER BY created_at LIMIT 1"
    ).bind(room).first();
    if (!row) {
        return null;
    }
    const claim = await env.DB.prepare("UPDATE commands SET claimed_at = ?1 WHERE id = ?2 AND claimed_at IS NULL")
        .bind(nowMs(), row.id)
        .run();
    if (!claim.meta || !claim.meta.changes) {
        return null;
    }
    return { id: row.id, code: row.code };
}

async function waitForResult(env, room, id) {
    const deadline = nowMs() + COMMAND_TIMEOUT_MS;
    while (nowMs() < deadline) {
        const row = await env.DB.prepare("SELECT done, ok, text, error FROM commands WHERE id = ?1 AND room = ?2")
            .bind(id, room)
            .first();
        if (row && row.done) {
            return row;
        }
        await sleep(RESULT_STEP_MS);
    }
    return null;
}

let currentRunMas = null;
function runMas(body) {
    if (!currentRunMas) {
        throw new Error("MAS relay runner is not set.");
    }
    return currentRunMas(body);
}

function makeRunner(env, room) {
    return async function runner(body) {
        const code = wrapLua(body);
        const id = await enqueueCommand(env, room, code);
        const row = await waitForResult(env, room, id);
        if (!row) {
            throw new Error("Timed out waiting for the Roblox script. Run MAS Code Interpreter v9 in the game client with this relay URL set.");
        }
        if (!row.ok) {
            throw new Error(String(row.error || "MAS script execution failed."));
        }
        return formatResult(decodeMarker(row.text || ""));
    };
}

/*__HELPERS__*/

// ---------------------------------------------------------------------------
// Tool definitions (MAS tools only; the roblox_* proxies need a local server)
// ---------------------------------------------------------------------------

/*__TOOLS__*/
const toolsByName = new Map(tools.map((tool) => [tool.name, tool]));

// ---------------------------------------------------------------------------
// MCP JSON-RPC
// ---------------------------------------------------------------------------

function rpcError(id, code, message) {
    return {
        jsonrpc: "2.0",
        id: id === undefined ? null : id,
        error: { code, message },
    };
}

async function handleRpc(message, runner) {
    if (!message || typeof message !== "object" || message.jsonrpc !== "2.0" || typeof message.method !== "string") {
        return rpcError(message && message.id, -32600, "Invalid Request");
    }
    const hasId = Object.prototype.hasOwnProperty.call(message, "id");
    if (!hasId) {
        // Notifications (notifications/initialized, ...) need no response.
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
                        instructions: "MAS Code Interpreter APIs from a running Roblox client, through the public MCP relay. Run MAS Code Interpreter v9 in the client and set the same relay URL in its MCP tab. Use mas_code_eval for raw Luau and mas_editor_* for the Editor buffer.",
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
                    return rpcError(id, -32602, "Unknown tool: " + String(name));
                }
                const args = params.arguments && typeof params.arguments === "object" && !Array.isArray(params.arguments)
                    ? params.arguments
                    : {};
                try {
                    currentRunMas = runner;
                    const text = await tool.run(args);
                    currentRunMas = null;
                    return {
                        jsonrpc: "2.0",
                        id,
                        result: { content: [{ type: "text", text: String(text) }] },
                    };
                } catch (error) {
                    currentRunMas = null;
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
                return rpcError(id, -32601, "Method not found: " + message.method);
        }
    } catch (error) {
        return rpcError(id, -32603, String(error && error.message ? error.message : error));
    }
}

// ---------------------------------------------------------------------------
// Routes
// ---------------------------------------------------------------------------

async function handleClientPoll(env, room, request) {
    let body;
    try {
        body = await readJson(request);
    } catch {
        return json({ ok: false, error: "Invalid JSON body." }, 400);
    }
    const clientId = typeof body.clientId === "string" && body.clientId ? body.clientId : "";
    if (!clientId) {
        return json({ ok: false, error: "clientId is required." }, 400);
    }
    await env.DB.prepare(
        "INSERT INTO clients (room, client_id, version, name, place_id, job_id, last_seen) VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7) "
        + "ON CONFLICT(room, client_id) DO UPDATE SET version = excluded.version, name = excluded.name, place_id = excluded.place_id, job_id = excluded.job_id, last_seen = excluded.last_seen"
    ).bind(room, clientId, String(body.version ?? ""), String(body.name ?? ""), String(body.placeId ?? ""), String(body.jobId ?? ""), nowMs()).run();
    const deadline = nowMs() + POLL_WAIT_MS;
    for (;;) {
        const command = await claimNextCommand(env, room);
        if (command) {
            return json({ ok: true, command, waitMs: POLL_WAIT_MS });
        }
        if (nowMs() >= deadline) {
            return json({ ok: true, command: null, waitMs: POLL_WAIT_MS });
        }
        await sleep(POLL_STEP_MS);
    }
}

async function handleClientResult(env, room, request) {
    let body;
    try {
        body = await readJson(request);
    } catch {
        return json({ ok: false, error: "Invalid JSON body." }, 400);
    }
    const id = typeof body.id === "string" ? body.id : "";
    if (!id) {
        return json({ ok: false, error: "id is required." }, 400);
    }
    const result = await env.DB.prepare("UPDATE commands SET done = 1, ok = ?1, text = ?2, error = ?3 WHERE id = ?4 AND room = ?5")
        .bind(body.ok ? 1 : 0, typeof body.text === "string" ? body.text : null, typeof body.error === "string" ? body.error : null, id, room)
        .run();
    return json({ ok: true, accepted: !!(result.meta && result.meta.changes) });
}

async function handleHealth(env, room, origin) {
    const rows = await env.DB.prepare("SELECT client_id, version, name, place_id, job_id, last_seen FROM clients WHERE room = ?1").bind(room).all();
    const now = nowMs();
    const live = (rows.results || [])
        .filter((client) => now - client.last_seen <= CLIENT_TTL_MS)
        .map((client) => ({
            clientId: client.client_id,
            version: client.version,
            name: client.name,
            placeId: client.place_id,
            jobId: client.job_id,
            lastSeenMsAgo: now - client.last_seen,
        }));
    return json({
        ok: true,
        relay: true,
        name: SERVER_NAME,
        version: SERVER_VERSION,
        endpoint: origin + "/r/" + room + "/mcp",
        scriptClients: live,
        toolCount: tools.length,
    });
}

async function handleMcpPost(env, room, request) {
    let parsed;
    try {
        parsed = await readJson(request);
    } catch (error) {
        return json(rpcError(null, -32700, "Parse error: " + String(error && error.message ? error.message : error)), 400);
    }
    const batch = Array.isArray(parsed);
    const messages = batch ? parsed : [parsed];
    if (messages.length === 0) {
        return json(rpcError(null, -32600, "Invalid Request: empty batch."), 400);
    }
    const runner = makeRunner(env, room);
    const responses = [];
    for (const message of messages) {
        const response = await handleRpc(message, runner);
        if (response) {
            responses.push(response);
        }
    }
    return json(batch ? responses : responses[0]);
}

const ROOT_INFO = {
    name: SERVER_NAME,
    version: SERVER_VERSION,
    relay: true,
    note: "MAS Code Interpreter MCP relay. An MCP client uses https://<host>/r/<room>/mcp. The Roblox script (MCP tab -> Public relay URL) connects to https://<host>/r/<room> and polls /client/poll.",
};

export default {
    async fetch(request, env) {
        const url = new URL(request.url);
        const parts = url.pathname.split("/").filter(Boolean);
        if (parts.length === 0) {
            return json(ROOT_INFO);
        }
        if (parts[0] !== "r" || parts.length < 3) {
            return json({ error: "Use /r/<room>/mcp, /r/<room>/client/poll, /r/<room>/client/result or /r/<room>/health." }, 404);
        }
        const room = parts[1];
        const action = parts.slice(2).join("/");
        if (!/^[a-f0-9]{16,64}$/i.test(room)) {
            return json({ error: "Invalid room." }, 400);
        }
        try {
            await ensureSchema(env);
            if (action === "mcp") {
                if (request.method === "POST") {
                    return await handleMcpPost(env, room, request);
                }
                if (request.method === "GET") {
                    return json(rpcError(null, -32000, "SSE stream is not offered; POST JSON-RPC to /mcp."), 405);
                }
                if (request.method === "DELETE") {
                    return new Response(null, { status: 204 });
                }
                return json({ error: "Method not allowed." }, 405);
            }
            if (action === "client/poll" && request.method === "POST") {
                return await handleClientPoll(env, room, request);
            }
            if (action === "client/result" && request.method === "POST") {
                return await handleClientResult(env, room, request);
            }
            if (action === "health" && request.method === "GET") {
                return await handleHealth(env, room, url.origin);
            }
            return json({ error: "Not found." }, 404);
        } catch (error) {
            return json({ ok: false, error: String(error && error.message ? error.message : error) }, 500);
        }
    },
};
