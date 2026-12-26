const { execFileSync } = require("child_process");
const fs = require("fs");
const out = execFileSync(process.env.TEMP + "\\luau-tools\\luau-ast.exe", ["mas-code-interpreter-latest.lua"], { maxBuffer: 1 << 29 });
const ast = JSON.parse(out.toString());
const loc = (n) => Number(n.location.split(",")[0]) + 1;
const names = new Set();
function walk(stmts){ for (const s of stmts) {
  if (s.type === "AstStatLocal") s.vars.forEach(v => names.add(v.name));
  else if (s.type === "AstStatLocalFunction") names.add(s.name.name);
  else if (s.type === "AstStatIf") { walk([s.thenbody]); if (s.elsebody) walk(s.elsebody.type === "AstStatBlock" ? [s.elsebody] : [s.elsebody]); }
  else if (s.type === "AstStatBlock") walk(s.body);
  else if (s.type === "AstStatFor" || s.type === "AstStatForIn" || s.type === "AstStatWhile" || s.type === "AstStatRepeat") walk([s.body]);
  else if (s.type === "AstStatDo") walk(s.body.body);
} }
walk(ast.root.body);
let topLevel = 0;
for (const s of ast.root.body) { if (s.type === "AstStatLocal") topLevel += s.vars.length; else if (s.type === "AstStatLocalFunction") topLevel++; }
console.log("chunk local declarations (all scopes):", names.size);
console.log("top-level locals:", topLevel);
// dangling NS references that do not resolve to a function defined on NS
const defined = new Set();
for (const s of ast.root.body) if (s.type === "AstStatFunction" && s.name.type === "AstExprIndexName" && s.name.index === "x") {}
const text = fs.readFileSync("mas-code-interpreter-latest.lua", "utf8");
const definedOnNS = new Set([...text.matchAll(/function NS\.([A-Za-z_]\w*)/g)].map(m => m[1]));
// Some methods are attached with a plain assignment inside a setup function
// (NS.consolePush = function ...) so they are reachable from the chunk.
for (const m of text.matchAll(/^\s*NS\.([A-Za-z_]\w*)\s*=/gm)) definedOnNS.add(m[1]);
const usedOnNS = new Set([...text.matchAll(/NS\.([A-Za-z_]\w*)/g)].map(m => m[1]));
const missing = [...usedOnNS].filter(n => !definedOnNS.has(n));
console.log("NS methods defined:", definedOnNS.size, "| NS names referenced:", usedOnNS.size);
console.log("referenced but never defined on NS:", missing.join(", ") || "(none)");