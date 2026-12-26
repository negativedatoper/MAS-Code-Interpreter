const { execFileSync } = require("child_process");
const out = execFileSync(process.env.TEMP + "\\luau-tools\\luau-ast.exe", ["mas-code-interpreter-latest.lua"], { maxBuffer: 1 << 29 });
const ast = JSON.parse(out.toString());
const found = [];
(function walk(n){ if(!n||typeof n!=="object")return; if(Array.isArray(n)){n.forEach(walk);return;}
  if(n.type==="AstExprLocal") found.push(n);
  for(const k of Object.keys(n)) if(k!=="location") walk(n[k]); })(ast.root);
console.log("AstExprLocal nodes:", found.length);
console.log(JSON.stringify(found[3], null, 1).slice(0, 500));