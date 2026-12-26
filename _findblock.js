const p = require('luau-parser');
const fs = require('fs');
const src = fs.readFileSync(process.argv[2], 'utf8');
const toks = p.tokenize(src);
const stack = [];
for (let i = 0; i < toks.length; i++) {
  const t = toks[i];
  if (t.type === 'Name' && ['function', 'if', 'for', 'while'].includes(t.value)) {
    // function/if/for/while open a block
    stack.push(t.line);
  } else if (t.type === 'Name' && t.value === 'do') {
    stack.push(t.line);
  } else if (t.type === 'Name' && t.value === 'repeat') {
    stack.push(t.line);
  } else if (t.type === 'Name' && t.value === 'end') {
    if (stack.length === 0) {
      console.log('EXTRA end at line ' + t.line + ' token: ' + JSON.stringify(t.value));
      process.exit(0);
    }
    stack.pop();
  }
}
console.log('unclosed blocks: ' + stack.join(','));
