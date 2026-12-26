const { execFileSync } = require("child_process");
const fs = require("fs");
const out = execFileSync(process.env.TEMP + "\\luau-tools\\luau-ast.exe", ["mas-code-interpreter-latest.lua"], { maxBuffer: 1 << 29 });
const ast = JSON.parse(out.toString());
const loc = (n) => Number(n.location.split(",")[0]) + 1;
const topNames = new Set();
for (const s of ast.root.body) {
  if (s.type === "AstStatLocal") s.vars.forEach(v => topNames.add(v.name));
  else if (s.type === "AstStatLocalFunction") topNames.add(s.name.name);
}
// find shadowing declarations anywhere deeper (locals, params, for-vars)
const shadows = new Map();
function walk(node, isRoot) {
  if (!node || typeof node !== "object") return;
  if (Array.isArray(node)) { node.forEach(n => walk(n, false)); return; }
  const t = node.type;
  if (!isRoot && (t === "AstStatLocal" || t === "AstStatLocalFunction" || t === "AstFunctionExpression")) {
    const names = [];
    if (t === "AstStatLocal") node.vars.forEach(v => names.push(v.name));
    if (t === "AstStatLocalFunction") names.push(node.name.name);
    if (t === "AstFunctionExpression" && node.args) node.args.forEach(a => names.push(a.name));
    for (const n of names) if (topNames.has(n)) {
      if (!shadows.has(n)) shadows.set(n, []);
      shadows.get(n).push(loc(node));
    }
  }
  for (const k of Object.keys(node)) if (k !== "location") walk(node[k], false);
}
for (const s of ast.root.body) walk(s, false);
console.log("top-level names:", topNames.size);
console.log("shadowed names:", shadows.size);
console.log([...shadows.keys()].join(", "));
fs.writeFileSync("tools/_topnames.json", JSON.stringify([...topNames]));