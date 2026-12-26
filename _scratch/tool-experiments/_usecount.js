const { execFileSync } = require("child_process");
const fs = require("fs");
const src = fs.readFileSync("mas-code-interpreter-latest.lua", "utf8").split(/\r?\n/);
const out = execFileSync(process.env.TEMP + "\\luau-tools\\luau-ast.exe", ["mas-code-interpreter-latest.lua"], { maxBuffer: 1 << 29 });
const ast = JSON.parse(out.toString());
const loc = (n) => Number(n.location.split(",")[0]) + 1;
const rows = [];
for (const s of ast.root.body) {
  let names = [];
  if (s.type === "AstStatLocal") names = s.vars.map(v => v.name);
  else if (s.type === "AstStatLocalFunction") names = [s.name.name];
  if (names.length) rows.push({ line: loc(s), names });
}
const uses = {};
for (const r of rows) {
  for (const n of r.names) {
    const re = new RegExp("(^|[^A-Za-z0-9_.:])" + n + "([^A-Za-z0-9_]|$)", "g");
    let first = Infinity, last = -1, total = 0;
    src.forEach((line2, i) => {
      if (i + 1 === r.line) return;
      if (re.test(line2)) { total++; first = Math.min(first, i + 1); last = Math.max(last, i + 1); }
      re.lastIndex = 0;
    });
    uses[n] = { decl: r.line, first, last, total };
  }
}
const orphans = rows.filter(r => r.names.every(n => uses[n].total === 0));
console.log("locals with no use after declaration:", orphans.length);
const dead = rows.filter(r => r.names.every(n => uses[n].total <= 2));
console.log("locals used <=2 times:", dead.map(r => r.line + " " + r.names.join(",")).join(" | "));