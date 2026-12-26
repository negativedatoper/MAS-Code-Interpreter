// Builds relay/worker.js (Freebuff Sites Worker, Cloudflare D1) from the MAS
// tool code in mcp-server.js and the relay template, so both stay in sync.
// Run: node _scratch/build-relay.mjs
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const source = fs.readFileSync(path.join(root, "mcp-server.js"), "utf8");
const template = fs.readFileSync(path.join(root, "_scratch", "relay-template.js"), "utf8");

function slice(startMarker, endMarker) {
    const start = source.indexOf(startMarker);
    const end = source.indexOf(endMarker, start);
    if (start === -1 || end === -1) {
        throw new Error("marker missing: " + startMarker + " / " + endMarker);
    }
    return source.slice(start, end);
}

// Lua wrapping + marker decoding (luaString .. formatResult).
const helpers = slice("function luaString(value) {", "// ---------------------------------------------------------------------------\n// roblox-executor-mcp Streamable HTTP client").trimEnd();

// Argument validation, playerNameArg, schema and the tools array.
let toolsPart = slice("function requireString(args, key) {", "const toolsByName = new Map").trimEnd();

// The Worker has its own queue-backed runMas; drop mcp-server's local one.
const runMasStart = toolsPart.indexOf("async function runMas(body, args) {");
const runMasEnd = toolsPart.indexOf("function playerNameArg(args) {", runMasStart);
if (runMasStart === -1 || runMasEnd === -1) {
    throw new Error("runMas markers missing");
}
toolsPart = toolsPart.slice(0, runMasStart) + toolsPart.slice(runMasEnd);

// Drop the roblox_* proxy tools: they need a local roblox-executor-mcp.
const robloxToolAt = toolsPart.indexOf('name: "roblox_list_clients"');
if (robloxToolAt === -1) {
    throw new Error("roblox tools marker missing");
}
const robloxEntryAt = toolsPart.lastIndexOf("    {\n", robloxToolAt);
toolsPart = toolsPart.slice(0, robloxEntryAt) + "];\n";

if (!helpers.includes("function decodeMarker") || !helpers.includes("function wrapLua")) {
    throw new Error("helpers slice is incomplete");
}
if (!toolsPart.includes("const tools = [") || !toolsPart.includes("name: \"mas_code_eval\"") || toolsPart.includes("roblox_list_clients")) {
    throw new Error("tools slice is incomplete");
}

const worker = template
    .replace("/*__HELPERS__*/", () => helpers)
    .replace("/*__TOOLS__*/", () => toolsPart);
fs.writeFileSync(path.join(root, "relay", "worker.js"), worker, "utf8");
console.log("wrote relay/worker.js", worker.split("\n").length, "lines");
