// Minimal MCP client for the local Roblox MCP server on 127.0.0.1:16385.
// Usage: node rmcp.mjs <tool> '<json args>'
const BASE = 'http://127.0.0.1:16385/mcp';
let sessionId = null;

async function post(body) {
  const headers = {
    'Content-Type': 'application/json',
    'Accept': 'application/json, text/event-stream',
  };
  if (sessionId) headers['Mcp-Session-Id'] = sessionId;
  const res = await fetch(BASE, { method: 'POST', headers, body: JSON.stringify(body) });
  const sid = res.headers.get('mcp-session-id');
  if (sid) sessionId = sid;
  const text = await res.text();
  if (text.startsWith('event:') || text.includes('data:')) {
    const out = [];
    for (const line of text.split(/\r?\n/)) {
      if (line.startsWith('data:')) {
        const payload = line.slice(5).trim();
        if (payload && payload !== '[DONE]') out.push(JSON.parse(payload));
      }
    }
    return out;
  }
  if (!text.trim()) return [];
  return [JSON.parse(text)];
}

const tool = process.argv[2];
const args = process.argv[3] ? JSON.parse(process.argv[3]) : {};

await post({ jsonrpc: '2.0', id: 1, method: 'initialize', params: { protocolVersion: '2024-11-05', capabilities: {}, clientInfo: { name: 'freebuff', version: '1' } } });
await fetch(BASE, { method: 'POST', headers: { 'Content-Type': 'application/json', 'Accept': 'application/json, text/event-stream', 'Mcp-Session-Id': sessionId }, body: JSON.stringify({ jsonrpc: '2.0', method: 'notifications/initialized' }) }).catch(() => {});

if (tool === '--list') {
  const r = await post({ jsonrpc: '2.0', id: 2, method: 'tools/list' });
  for (const m of r) {
    if (m.result?.tools) for (const t of m.result.tools) console.log(t.name);
  }
  process.exit(0);
}

const r = await post({ jsonrpc: '2.0', id: 3, method: 'tools/call', params: { name: tool, arguments: args } });
for (const m of r) {
  if (m.error) { console.error('ERROR', JSON.stringify(m.error)); process.exit(1); }
  if (m.result?.content) {
    for (const c of m.result.content) {
      if (c.type === 'text') console.log(c.text);
      else console.log(JSON.stringify(c));
    }
    if (m.result.isError) process.exit(1);
  } else {
    console.log(JSON.stringify(m));
  }
}
