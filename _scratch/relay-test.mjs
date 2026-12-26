// End-to-end relay check: fake Roblox script poller + MCP client calls.
// Usage: node _scratch/relay-test.mjs <relayBaseUrl>
const base = (process.argv[2] || "").replace(/\/+$/, "");
if (!base) {
    console.error("usage: node relay-test.mjs <relayBaseUrl>");
    process.exit(2);
}
const clientId = "relay-test-" + Date.now();
let stop = false;
let handled = 0;

async function scriptLoop() {
    while (!stop) {
        try {
            const res = await fetch(base + "/client/poll", {
                method: "POST",
                headers: { "Content-Type": "application/json" },
                body: JSON.stringify({ clientId, version: "9", name: "relay-test", placeId: 1, jobId: "job" }),
            });
            const data = await res.json();
            if (data.command) {
                handled++;
                const source = data.command.code;
                // Fake the wrapped Lua return for the two tools the test calls.
                let value = "9";
                if (source.includes("loadstring(source")) {
                    const m = source.match(/local source = "((?:[^"\\]|\\.)*)"/);
                    const inner = m ? JSON.parse('"' + m[1] + '"') : "";
                    if (inner.includes("return 40 + 2")) value = "42";
                    else value = "eval-ok";
                }
                const text = "MASMCP:" + JSON.stringify({ ok: true, value });
                await fetch(base + "/client/result", {
                    method: "POST",
                    headers: { "Content-Type": "application/json" },
                    body: JSON.stringify({ clientId, id: data.command.id, ok: true, text }),
                });
            }
        } catch (error) {
            console.error("script loop error:", error.message);
            await new Promise((r) => setTimeout(r, 500));
        }
    }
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

const poller = scriptLoop();
await new Promise((r) => setTimeout(r, 800));

try {
    const root = await (await fetch(base.replace(/\/r\/[^/]+$/, ""))).json();
    console.log("root:", root.name, root.relay === true);

    const healthBefore = await (await fetch(base + "/health")).json();
    console.log("health before poll:", healthBefore.ok, "clients:", (healthBefore.scriptClients || []).length, "tools:", healthBefore.toolCount);

    await new Promise((r) => setTimeout(r, 1500));
    const health = await (await fetch(base + "/health")).json();
    console.log("health with poller: clients:", (health.scriptClients || []).map((c) => c.clientId === clientId || c.clientId.startsWith("relay-test")).join(","));

    const init = await rpc("initialize", { protocolVersion: "2025-06-18", capabilities: {}, clientInfo: { name: "relay-test", version: "1" } });
    console.log("initialize:", init.result?.serverInfo?.name, init.result?.serverInfo?.version);

    const list = await rpc("tools/list");
    const names = (list.result?.tools || []).map((t) => t.name);
    console.log("tools:", names.length, "has code_eval:", names.includes("mas_code_eval"), "has roblox_:", names.some((n) => n.startsWith("roblox_")));

    const started = Date.now();
    const version = await rpc("tools/call", { name: "mas_get_version", arguments: {} });
    console.log("mas_get_version:", JSON.stringify(version.result?.content?.[0]?.text), "ms:", Date.now() - started);

    const evalCall = await rpc("tools/call", { name: "mas_code_eval", arguments: { code: "return 40 + 2" } });
    console.log("mas_code_eval:", JSON.stringify(evalCall.result?.content?.[0]?.text));

    const unknown = await rpc("tools/call", { name: "nope", arguments: {} });
    console.log("unknown tool error code:", unknown.error?.code);
    console.log("commands handled by fake script:", handled);
} finally {
    stop = true;
    await poller.catch(() => {});
}
