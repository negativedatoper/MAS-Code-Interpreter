param([string]$Tool, [string]$Arguments = '{}')
$ErrorActionPreference = 'SilentlyContinue'
$tmp = $env:TEMP
$sid = (Get-Content "$tmp\mcp_sid.txt" -Raw).Trim()
$body = '{"jsonrpc":"2.0","id":9,"method":"tools/call","params":{"name":"' + $Tool + '","arguments":' + $Arguments + '}}'
[System.IO.File]::WriteAllText("$tmp\call_body.json", $body)
$code = curl.exe -s -m 120 -o "$tmp\mcp_out.json" -w "%{http_code}" -X POST "http://localhost:16384/mcp" `
  -H "Content-Type: application/json" -H "Accept: application/json, text/event-stream" `
  -H "mcp-session-id: $sid" --data-binary "@$tmp\call_body.json"
if ($code -ne '200') { Write-Output "HTTP $code"; Get-Content "$tmp\mcp_out.json" -Raw; exit 1 }
$j = Get-Content "$tmp\mcp_out.json" -Raw | ConvertFrom-Json
if ($j.error) { Write-Output ("ERROR: " + ($j.error | ConvertTo-Json -Depth 6 -Compress)); exit 1 }
foreach ($c in $j.result.content) { if ($c.type -eq 'text') { Write-Output $c.text } }
