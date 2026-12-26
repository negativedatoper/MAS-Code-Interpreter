const { execFileSync } = require("child_process");
const fs = require("fs");
const out = execFileSync(process.env.TEMP + "\\luau-tools\\luau-ast.exe", ["mas-code-interpreter-latest.lua"], { maxBuffer: 1 << 29 });
const ast = JSON.parse(out.toString());
const body = ast.root.body;
const start = l => l.split(",")[0].split(":").map(Number);

// find the largest enclosing function for each top-level statement
const funcs = body.filter(s => /Function$/.test(s.type)).map(s => {
  const [sl, sc] = start(s.location.split(" - ")[0]);
  const [el, ec] = start(s.location.split(" - ")[1]);
  return { name: s.type === "AstStatLocalFunction" ? s.name.name : (s.name.name || s.name.index), sl, el };
});
function enclosing(line) {
  let best = null;
  for (const f of funcs) if (line > f.sl && line <= f.el && (!best || (f.el - f.sl) < (best.el - best.sl))) best = f;
  return best;
}
const counts = {};
for (const f of funcs) counts[f.name] = 0;
for (const s of body) {
  if (/Function$/.test(s.type)) continue;
  const line = start(s.location.split(" - ")[0])[0] + 1;
  const e = enclosing(line + 1);
  if (e) counts[e.name]++;
}
const sorted = Object.entries(counts).sort((a, b) => b[1] - a[1]);
console.log("top-level statements executed inside each function (register payload):");
for (const [n, c] of sorted.slice(0, 15)) console.log(" ", c, n);
const top = body.filter(s => !/Function$/.test(s.type)).length;
console.log("top-level non-function statements:", top);
console.log("functions:", funcs.length);