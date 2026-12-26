// Calls a MAS MCP tool on a relay URL.
// Usage: node _scratch/relay-call.mjs <relayBaseUrl> <tool> '<json args>'
const base = (process.argv[2] || "").replace(/\/+$/, "");
const tool = process.argv[3];
const args = process.argv[4] ? JSON.parse(process.argv[4]) : {};
if (!base || !tool) {
    console.error("usage: node relay-call.mjs <relayBaseUrl> <tool> '<json args>'");
    process.exit(2);
}
let nextId = 1;
async function rpc(method, params) {
    const res = await fetch(base + "/mcp", {
        method: "POST",
        headers: { "Content-Type": "application/json", Accept: "application/json" },
        body: JSON.stringify({ jsonrpc: "2.0", id: nextId++, method, params: params || {} }),
    });
    return res.json();
}
await rpc("initialize", { protocolVersion: "2025-06-18", capabilities: {}, clientInfo: { name: "relay-call", version: "1" } });
const result = await rpc("tools/call", { name: tool, arguments: args });
if (result.error) {
    console.error("ERROR", JSON.stringify(result.error));
    process.exit(1);
}
for (const item of result.result?.content || []) {
    if (item.type === "text") console.log(item.text);
}
if (result.result?.isError) process.exit(1);
