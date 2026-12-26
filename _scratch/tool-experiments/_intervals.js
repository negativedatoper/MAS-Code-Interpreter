const fs = require("fs");
const src = fs.readFileSync("mas-code-interpreter-latest.lua", "utf8").split(/\r?\n/);
const decls = JSON.parse(fs.readFileSync("tools/_decls.json", "utf8"));
const names = [...new Set(decls.map(d => d.name).filter(n => n !== "(loop)"))];
const info = [];
for (const n of names) {
  const d = decls.filter(x => x.name === n).pop();
  const re = new RegExp("(^|[^A-Za-z0-9_.:])" + n + "([^A-Za-z0-9_]|$)");
  let last = d.line;
  for (let i = d.line; i < src.length; i++) if (re.test(src[i])) last = i + 1;
  info.push({ name: n, decl: d.line, last });
}
info.sort((a, b) => a.decl - b.decl);
// greedy: from earliest top-level local, extend while max(last) stays before candidate end
let i = 0, wraps = [];
while (i < info.length) {
  let far = info[i].last, j = i, best = null;
  while (j + 1 < info.length && info[j + 1].decl <= far) { j++; far = Math.max(far, info[j].last); best = { from: info[i].decl, to: far, count: j - i + 1 }; }
  if (best && best.count >= 4) wraps.push(best);
  i = j + 1;
}
console.log("candidate wraps:", JSON.stringify(wraps));
console.log("total locals:", info.length);