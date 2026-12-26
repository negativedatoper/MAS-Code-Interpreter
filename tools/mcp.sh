#!/usr/bin/env bash
# Minimal MCP-over-Streamable-HTTP client for roblox-executor-mcp.
# Usage:  ./mcp.sh <toolName> '<jsonArgs>'
#         ./mcp.sh --init        (refresh session id)
set -u
URL="http://localhost:16384/mcp"
SIDFILE="/tmp/mcp_sid.txt"

init_session() {
  local body='{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"probe","version":"1.0"}}}'
  local hdrs
  hdrs=$(curl -s -m 10 -D - -o /tmp/mcp_init.json -X POST "$URL" \
    -H "Content-Type: application/json" -H "Accept: application/json, text/event-stream" \
    --data-binary "$body" | tr -d '\r')
  echo "$hdrs" | awk 'tolower($1)=="mcp-session-id:"{print $2}' > "$SIDFILE"
  curl -s -m 10 -o /dev/null -X POST "$URL" \
    -H "Content-Type: application/json" -H "Accept: application/json, text/event-stream" \
    -H "mcp-session-id: $(cat "$SIDFILE")" \
    --data-binary '{"jsonrpc":"2.0","method":"notifications/initialized"}'
  cat "$SIDFILE"
}

if [ "${1:-}" = "--init" ]; then init_session; exit 0; fi

SID=$(cat "$SIDFILE" 2>/dev/null || true)
[ -z "${SID:-}" ] && SID=$(init_session)

call_tool() {
  local name="$1" args="$2" sid="$3"
  local body
  body=$(printf '{"jsonrpc":"2.0","id":9,"method":"tools/call","params":{"name":"%s","arguments":%s}}' "$name" "$args")
  curl -s -m 60 -o /tmp/mcp_out.json -w "%{http_code}" -X POST "$URL" \
    -H "Content-Type: application/json" -H "Accept: application/json, text/event-stream" \
    -H "mcp-session-id: $sid" --data-binary "$body"
}

code=$(call_tool "$1" "${2:-{\}}" "$SID")
if [ "$code" != "200" ]; then
  SID=$(init_session)
  code=$(call_tool "$1" "${2:-{\}}" "$SID")
fi
echo "$code" >&2
python -c "
import json,sys
d=json.load(open('/tmp/mcp_out.json'))
if 'error' in d: print('ERROR:', json.dumps(d['error'])[:600]); sys.exit(0)
r=d.get('result',{})
for c in r.get('content',[]):
    if c.get('type')=='text': print(c['text'])
"
