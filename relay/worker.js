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
// Tool definitions (MAS tools only; the roblox_* proxies need a local server)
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
];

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
