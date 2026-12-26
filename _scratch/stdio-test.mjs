// Spawns mcp-server.js --stdio and runs a JSON-RPC handshake + one MAS tool call.
import { spawn } from "node:child_process";
import path from "node:path";
import { fileURLToPath } from "node:url";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const child = spawn(process.execPath, [path.join(root, "mcp-server.js"), "--stdio"], {
    cwd: root,
    stdio: ["pipe", "pipe", "pipe"],
});

let buffer = "";
const waiting = new Map();
child.stdout.setEncoding("utf8");
child.stdout.on("data", (chunk) => {
    buffer += chunk;
    let i;
    while ((i = buffer.indexOf("\n")) >= 0) {
        const line = buffer.slice(0, i).trim();
        buffer = buffer.slice(i + 1);
        if (!line) continue;
        const msg = JSON.parse(line);
        const resolver = waiting.get(msg.id);
        if (resolver) {
            waiting.delete(msg.id);
            resolver(msg);
        }
    }
});
child.stderr.setEncoding("utf8");
child.stderr.on("data", (chunk) => process.stderr.write("[server] " + chunk));

let nextId = 1;
function request(method, params) {
    const id = nextId++;
    return new Promise((resolve, reject) => {
        const timer = setTimeout(() => reject(new Error(`timeout waiting for ${method}`)), 40000);
        waiting.set(id, (msg) => {
            clearTimeout(timer);
            resolve(msg);
        });
        child.stdin.write(JSON.stringify({ jsonrpc: "2.0", id, method, params: params || {} }) + "\n");
    });
}

try {
    const init = await request("initialize", { protocolVersion: "2025-06-18", capabilities: {}, clientInfo: { name: "stdio-test", version: "1" } });
    console.log("initialize:", init.result?.serverInfo?.name, init.result?.serverInfo?.version);
    child.stdin.write(JSON.stringify({ jsonrpc: "2.0", method: "notifications/initialized" }) + "\n");

    await new Promise((r) => setTimeout(r, 6000));
    const list = await request("tools/list");
    console.log("tools:", list.result?.tools?.length);

    const call = await request("tools/call", { name: "mas_get_version", arguments: {} });
    console.log("mas_get_version:", JSON.stringify(call.result?.content?.[0]?.text), "isError:", call.result?.isError === true);

    const bad = await request("tools/call", { name: "no_such_tool", arguments: {} });
    console.log("unknown tool error:", bad.error?.code);
} finally {
    child.stdin.end();
    await new Promise((resolve) => {
        child.once("exit", resolve);
        setTimeout(() => { child.kill(); resolve(); }, 3000);
    });
}
