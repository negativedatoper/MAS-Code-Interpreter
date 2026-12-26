const fs=require("fs");
const s=fs.readFileSync(process.env.TEMP+"/_oop_input.lua","utf8");
const idx=562516;
console.log(JSON.stringify(s.slice(idx-120, idx+80)));
const line=s.slice(0,idx).split("\n").length;
console.log("line",line);