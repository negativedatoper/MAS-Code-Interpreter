const { execFileSync } = require("child_process");
const out = execFileSync(process.env.TEMP + "\\luau-tools\\luau-ast.exe", ["mas-code-interpreter-latest.lua"], { maxBuffer: 1024 * 1024 * 512 });
const ast = JSON.parse(out.toString());
const body = ast.root.body;
console.log("statements:", body.length);
for (let i = 0; i < body.length; i++) {
  const s = body[i];
  if (["AstStatIf","AstStatFor","AstStatForIn","AstStatWhile","AstStatRepeat","AstStatDo","AstStatFunction","AstStatLocalFunction"].includes(s.type)) {
    console.log(i, s.type, s.location);
  }
}