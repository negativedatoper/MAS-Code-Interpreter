const { execFileSync } = require("child_process");
const fs = require("fs");
const src = fs.readFileSync("mas-code-interpreter-latest.lua", "utf8").split(/\r?\n/);
const out = execFileSync(process.env.TEMP + "\\luau-tools\\luau-ast.exe", ["mas-code-interpreter-latest.lua"], { maxBuffer: 1 << 29 });
const ast = JSON.parse(out.toString());
const loc = (n) => Number(n.location.split(",")[0]) + 1;

// collect chunk-level local declarations, ignoring nested functions
const decls = [];
function walk(stmts) {
  for (const s of stmts) {
    if (s.type === "AstStatLocal") for (const v of s.vars) decls.push({ name: v.name, line: loc(s) });
    else if (s.type === "AstStatLocalFunction") decls.push({ name: s.name.name, line: loc(s) });
    else if (s.type === "AstStatIf") { walk([s.thenbody]); if (s.elsebody) walk(s.elsebody.type === "AstStatBlock" ? [s.elsebody] : [s.elsebody]); }
    else if (s.type === "AstStatBlock") walk(s.body);
    else if (s.type === "AstStatDo") walk(s.body.body);
    // loops count for chunk locals too, but their bodies are blocks
    else if (s.type === "AstStatWhile" || s.type === "AstStatRepeat") walk([s.body]);
    else if (s.type === "AstStatFor" || s.type === "AstStatForIn") decls.push({ name: "(loop)", line: loc(s) }), walk([s.body]);
  }
}
walk(ast.root.body);
console.log("chunk-level local declarations:", decls.length);
const sorted = decls.sort((a,b)=>a.line-b.line);
console.log("crossing 195 at line", sorted[194] && sorted[194].line, "name", sorted[194] && sorted[194].name);
console.log("decls after 6728:", sorted.filter(d=>d.line>6728).length);
fs.writeFileSync("tools/_decls.json", JSON.stringify(sorted));