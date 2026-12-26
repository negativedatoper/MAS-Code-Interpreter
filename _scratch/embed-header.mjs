// Embeds mas-api-header.lua into the "Copy MAS API definitions" button.
import fs from "node:fs";
const lib = fs.readFileSync("mas-api-header.lua", "utf8").replace(/\r\n/g, "\n");
const p = "mas-code-interpreter-latest.lua";
let s = fs.readFileSync(p, "utf8").replace(/\r\n/g, "\n");
const start = s.indexOf("        local header = table.concat({");
if (start < 0) throw new Error("start marker not found");
const endMarker = '        }, "\\n")';
const end = s.indexOf(endMarker, start);
if (end < 0) throw new Error("end marker not found");
if (lib.includes("]==]")) throw new Error("long bracket clash");
s = s.slice(0, start) + "        local header = [==[\n" + lib.replace(/\n$/, "") + "\n]==]" + s.slice(end + endMarker.length);
fs.writeFileSync(p, s.replace(/\n/g, "\r\n"));
console.log("embedded", lib.length, "bytes at", start);
