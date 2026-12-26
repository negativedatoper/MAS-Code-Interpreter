const { execFileSync } = require("child_process");
const fs = require("fs");
const src = fs.readFileSync("mas-code-interpreter-latest.lua", "utf8");
const lines = src.split(/\r?\n/);
const cands = [6175, 6500, 6800, 6973, 9000, 10400, 10800, 12000, 13000, 14000];
// Build variants: wrap lines 1..end inside do ... end block? No: test whether
// adding a scope boundary at the END of the chunk at line N is legal.
for (const n of cands) {
  const code = lines.slice(0, n).join("\n") + "\ndo local __end = 1 end\n" + lines.slice(n).join("\n");
  fs.writeFileSync("tools/_scopeprobe.lua", code);
  let ok = true;
  try { execFileSync(process.env.TEMP + "\\luau-tools\\luau-compile.exe", ["--binary", "tools/_scopeprobe.lua"], { stdio: "ignore" }); } catch { ok = false; }
  console.log(n, ok ? "scope-boundary OK" : "not a boundary");
}