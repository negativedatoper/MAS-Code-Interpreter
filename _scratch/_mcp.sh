#!/usr/bin/env bash
SID=$(cat /tmp/mcp_sid.txt)
name="$1"; args="$2"
printf '{"jsonrpc":"2.0","id":9,"method":"tools/call","params":{"name":"%s","arguments":%s}}' "$name" "$args" > ./_scratch/_body.json
curl -s -m 120 -o ./_scratch/_mcp_out.json -w "%{http_code}\n" -X POST "http://localhost:16384/mcp" -H "Content-Type: application/json" -H "Accept: application/json, text/event-stream" -H "mcp-session-id: $SID" --data-binary @./_scratch/_body.json
python - <<'PY'
import json
d=json.load(open('./_scratch/_mcp_out.json',encoding='utf-8'))
if 'error' in d: print('ERROR:', json.dumps(d['error'])[:800])
for c in d.get('result',{}).get('content',[]):
    if c.get('type')=='text': print(c['text'])
PY
