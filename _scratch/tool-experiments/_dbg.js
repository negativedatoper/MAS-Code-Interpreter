const { structuralEnd } = require("./_balance.js");
const fs = require("fs");
const lines = fs.readFileSync("mas-code-interpreter-latest.lua", "utf8").split(/\r?\n/);
for (const pat of [/^\s*local function applyUiStyle\(name\)$/, /^\s*local function shadeColor\(/, /^\s*function Library\.UpdateTheme\(/]) {
  const i = lines.findIndex(l => pat.test(l));
  const e = structuralEnd(lines, i);
  console.log(pat, "start line", i + 1, "-> end line", e + 1, JSON.stringify(lines[e]));
}