const fs = require('fs');
const src = fs.readFileSync(process.argv[2], 'utf8');
const lines = src.split('\n');
const stack = [];
const openRe = /^\s*(function|if|for|while|do)\b/;
const endRe = /^\s*end\b/;
for (let i = 0; i < lines.length; i++) {
  const l = lines[i];
  if (endRe.test(l)) {
    if (stack.length === 0) {
      console.log('EXTRA end at line ' + (i + 1) + ': ' + JSON.stringify(l));
      break;
    }
    stack.pop();
  } else if (openRe.test(l)) {
    // count opens on the line
    const m = l.match(/^\s*(function|if|for|while|do)\b/);
    let opens = 0;
    // crude: count 'function'/'if'/'for'/'while' occurrences as openers, 'then'/'do' opens a block for if/for/while
    const rest = l.slice(m[1].length);
    if (/\bthen\b/.test(rest)) opens++;
    if (/\bdo\b/.test(rest)) opens++;
    for (let k = 0; k < opens; k++) stack.push(i + 1);
  }
}
console.log('remaining open blocks (should be empty): ' + stack.join(','));
