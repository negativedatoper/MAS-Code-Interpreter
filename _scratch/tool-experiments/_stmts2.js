const { execFileSync } = require("child_process");
const out = execFileSync(process.env.TEMP + "\\luau-tools\\luau-ast.exe", ["mas-code-interpreter-latest.lua"], { maxBuffer: 1 << 29 });
const ast = JSON.parse(out.toString());
const body = ast.root.body;
for (const s of body) {
  const l = Number(s.location.split(" - ")[0].split(",")[0]) + 1;
  if (l < 320) console.log(l, s.type);
}