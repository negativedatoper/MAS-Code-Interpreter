// Dumps the raw content text that roblox-executor-mcp returns for a tool call.
const BASE = 'http://127.0.0.1:16384/mcp';
let sessionId = null;
async function post(body) {
  const headers = { 'Content-Type': 'application/json', 'Accept': 'application/json, text/event-stream' };
  if (sessionId) headers['Mcp-Session-Id'] = sessionId;
  const res = await fetch(BASE, { method: 'POST', headers, body: JSON.stringify(body) });
  const sid = res.headers.get('mcp-session-id');
  if (sid) sessionId = sid;
  const text = await res.text();
  if (text.includes('data:')) {
    const out = [];
    for (const line of text.split(/\r?\n/)) if (line.startsWith('data:')) { const p = line.slice(5).trim(); if (p && p !== '[DONE]') out.push(JSON.parse(p)); }
    return out;
  }
  return text.trim() ? [JSON.parse(text)] : [];
}
await post({ jsonrpc: '2.0', id: 1, method: 'initialize', params: { protocolVersion: '2024-11-05', capabilities: {}, clientInfo: { name: 'raw', version: '1' } } });
await fetch(BASE, { method: 'POST', headers: { 'Content-Type': 'application/json', 'Accept': 'application/json, text/event-stream', 'Mcp-Session-Id': sessionId }, body: JSON.stringify({ jsonrpc: '2.0', method: 'notifications/initialized' }) }).catch(() => {});
const r = await post({ jsonrpc: '2.0', id: 2, method: 'tools/call', params: { name: process.argv[2] || 'get-data-by-code', arguments: { code: process.argv[3] || 'return 1' } } });
for (const m of r) {
  if (m.result?.content) for (const c of m.result.content) console.log(JSON.stringify(c));
}
