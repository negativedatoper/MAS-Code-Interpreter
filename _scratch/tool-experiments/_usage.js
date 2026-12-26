const { execFileSync } = require("child_process");
const out = execFileSync(process.env.TEMP + "\\luau-tools\\luau-ast.exe", ["mas-code-interpreter-latest.lua"], { maxBuffer: 1 << 29 });
const ast = JSON.parse(out.toString());
const body = ast.root.body;

// collect top-level function declarations by name
const funcs = [];
for (const s of body) {
  if (s.type === "AstStatLocalFunction" || s.type === "AstStatFunction") {
    const node = s.type === "AstStatLocalFunction" ? s.name : s.name;
    funcs.push({ name: node.name || (node.index ? node.index : "?"), node: s });
  }
}
console.log("top-level function decls:", funcs.length);

function walk(n, cb) {
  if (!n || typeof n !== "object") return;
  if (Array.isArray(n)) { for (const c of n) walk(c, cb); return; }
  cb(n);
  for (const k of Object.keys(n)) {
    if (k === "location" || k === "luauType") continue;
    const v = n[k];
    if (v && typeof v === "object") walk(v, cb);
  }
}
// raw expression token length as a proxy for compiled complexity
function weight(node) {
  let n = 0;
  walk(node, () => n++);
  return n;
}
const sorted = funcs.map(f => ({ name: f.name, line: f.node.location, w: weight(f.node) })).sort((a, b) => b.w - a.w);
console.log("heaviest top-level functions by AST node count:");
for (const f of sorted.slice(0, 25)) console.log(" ", f.w, f.line, f.name);