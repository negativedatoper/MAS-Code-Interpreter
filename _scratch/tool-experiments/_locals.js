const { execFileSync } = require("child_process");
const out = execFileSync(process.env.TEMP + "\\luau-tools\\luau-ast.exe", ["mas-code-interpreter-latest.lua"], { maxBuffer: 1 << 29 });
const ast = JSON.parse(out.toString());
const loc = (n) => Number(n.location.split(",")[0]) + 1;
let count = 0; const marks = [];
for (const s of ast.root.body) {
  const l = loc(s);
  if (s.type === "AstStatLocal") count += s.vars.length;
  else if (s.type === "AstStatLocalFunction") count += 1;
  if (count >= 185) marks.push([l, count]);
}
console.log("total top-level local slots:", count);
console.log("first crossings:", JSON.stringify(marks.slice(0, 8)));
const before6728 = marks.filter(m => m[0] <= 6728).pop();
console.log("live-ish count at 6728:", JSON.stringify(before6728));