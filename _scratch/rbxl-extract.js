// Pulls every Script Source out of the HD Admin .rbxl without decoding the
// property binary properly. A Script's Source is stored as
//   u32 classId | u32 nameLen "Source" | u8 typeId(0x01) | u32 len | bytes
// so scanning for the literal name plus a sane length recovers all of them.
const fs = require('fs');
const zlib = require('zlib');

const SRC = process.argv[2];
const OUT = process.argv[3] || '_scratch/rbxl-scripts';
const buf = fs.readFileSync(SRC);
if (buf.toString('latin1', 0, 8) !== '<roblox!') throw new Error('not a roblox binary file');

const KNOWN = ['SSTR', 'INST', 'PROP', 'PRNT', 'META', 'SIGN'];
const bodies = [];
let p = 32;
while (p + 16 <= buf.length) {
    const name = buf.toString('latin1', p, p + 4);
    if (!KNOWN.includes(name) && name !== 'END\0') break;
    const compLen = buf.readUInt32LE(p + 4);
    const uncompLen = buf.readUInt32LE(p + 8);
    p += 16;
    bodies.push([name, compLen === 0
        ? buf.subarray(p, p + uncompLen)
        : zlib.zstdDecompressSync(buf.subarray(p, p + compLen))]);
    p += compLen === 0 ? uncompLen : compLen;
    if (name === 'END\0') break;
}

const prop = Buffer.concat(bodies.filter(([n]) => n === 'PROP').map(([, b]) => b));
const needle = Buffer.from('Source', 'utf8');
const sources = [];
let at = 0;
while ((at = prop.indexOf(needle, at)) >= 0) {
    const nameLenAt = at - 4;
    const typeAt = at + needle.length;
    if (nameLenAt >= 0 && prop.readUInt32LE(nameLenAt) === 6) {
        const typeId = prop.readUInt8(typeAt);
        if (typeId === 1) {
            const lenAt = typeAt + 1;
            const len = prop.readUInt32LE(lenAt);
            const start = lenAt + 4;
            if (len > 0 && len < 4 << 20 && start + len <= prop.length) {
                sources.push(prop.toString('utf8', start, start + len));
            }
        }
    }
    at += needle.length;
}

fs.mkdirSync(OUT, { recursive: true });
sources.forEach((src, i) => fs.writeFileSync(`${OUT}/s${i + 1}.luau`, src));
const total = sources.reduce((a, s) => a + s.length, 0);
console.log(JSON.stringify({ chunks: bodies.map(([n]) => n).length, sources: sources.length, bytes: total }));
