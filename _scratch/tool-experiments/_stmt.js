// Report top-level statements that CALL something (candidate register users).
const { execFileSync } = require("child_process");
const out = execFileSync(process.env.TEMP + "\\luau-tools\\luau-ast.exe", ["mas-code-interpreter-latest.lua"], { maxBuffer: 1 << 29 });
const ast = JSON.parse(out.toString());
const body = ast.root.body;
const callers = [];
for (const s of body) {
  if (/Function$/.test(s.type) || s.type === "AstStatLocal") continue;
  const l = Number(s.location.split(" - ")[0].split(",")[0]) + 1;
  const t = s.type.replace("AstStat", "");
  if (/Expr$|Assign$/.test(t)) continue;
  callers.push(`${l}\t${t}`);
}
console.log(callers.join("\n"));
console.log("total:", callers.length);