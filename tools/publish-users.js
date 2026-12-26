// Updates the shared "All documented users" MantleDB entry.
//
// The script only reads that entry; its write key is not in the script. This
// tool is the only writer. It reads the current cloud entry and the public
// relay history, cleans and merges both, keeps the newest 400 users and
// overwrites the entry with the owner's key.
//
// Run:  node tools/publish-users.js
// Key:  MANTLE_KEY env var, else the "API key:" line in MANTLEDB-KEY.txt.
const fs = require('fs');
const path = require('path');

const NAMESPACE = 'mas-code-interpreter-doc-6b1e4d9a';
const CLOUD_URL = `https://mantledb.sh/v2/${NAMESPACE}/users`;
const RELAY_URL = 'https://ntfy.sh/mas-code-interpreter-users-6b1e4d9a/json?poll=1&since=all';
const MAX_USERS = 400;
const MIN_TIME = 946684800; // 2000-01-01

function readKey() {
    if (process.env.MANTLE_KEY) return process.env.MANTLE_KEY.trim();
    const file = path.join(__dirname, '..', 'MANTLEDB-KEY.txt');
    const raw = fs.readFileSync(file, 'utf8');
    const match = raw.match(/API key:\s*([a-f0-9]+)/i);
    if (!match) throw new Error('API key not found in MANTLEDB-KEY.txt; set MANTLE_KEY.');
    return match[1];
}

function text(value, max) {
    if (value === undefined || value === null) return '';
    return String(value)
        .replace(/[\u0000-\u001f\u007f]/g, ' ')
        .replace(/\s+/g, ' ')
        .trim()
        .slice(0, max);
}

function time(value, now) {
    let stamp = Number(value);
    if (!Number.isFinite(stamp)) return null;
    stamp = Math.floor(stamp);
    if (stamp < MIN_TIME) return null;
    if (stamp > now + 300) stamp = now;
    return stamp;
}

// Same rules as NS.documentedMerge in the Lua script.
function clean(entry, now) {
    if (!entry || typeof entry !== 'object') return null;
    const id = Number(entry.user ?? entry.u);
    if (!Number.isFinite(id) || !Number.isInteger(id) || id <= 0 || id > 1e13) return null;
    let place = Number(entry.place ?? entry.p);
    if (!Number.isFinite(place) || place < 0 || place > 1e14 || !Number.isInteger(place)) place = 0;
    const stamp = time(entry.time, now) ?? time(entry.last, now) ?? now;
    const last = Math.max(stamp, time(entry.last, now) ?? stamp);
    const first = Math.min(last, time(entry.first, now) ?? stamp);
    const name = text(entry.name ?? entry.n, 40) || text(entry.userName ?? entry.a, 40) || `user ${id}`;
    return {
        u: id,
        n: name,
        a: text(entry.userName ?? entry.a, 40),
        p: place,
        g: text(entry.placeName ?? entry.g, 80),
        j: text(entry.job ?? entry.j, 64),
        v: text(entry.version ?? entry.v, 16),
        first,
        last,
    };
}

function merge(map, rec) {
    if (!rec) return;
    const prev = map.get(rec.u);
    if (!prev) {
        map.set(rec.u, rec);
        return;
    }
    map.set(rec.u, {
        u: rec.u,
        n: rec.n || prev.n,
        a: rec.a || prev.a,
        p: rec.p || prev.p,
        g: rec.g || prev.g,
        j: rec.j || prev.j,
        v: rec.v || prev.v,
        first: Math.min(prev.first, rec.first),
        last: Math.max(prev.last, rec.last),
    });
}

async function readCloud() {
    const res = await fetch(CLOUD_URL);
    if (!res.ok) throw new Error(`cloud read failed: HTTP ${res.status}`);
    const data = await res.json();
    return Array.isArray(data?.users) ? data.users : (Array.isArray(data) ? data : []);
}

async function readRelay() {
    const res = await fetch(RELAY_URL);
    if (!res.ok) throw new Error(`relay read failed: HTTP ${res.status}`);
    const body = await res.text();
    const events = [];
    for (const line of body.split(/\r?\n/)) {
        if (!line.trim()) continue;
        let event;
        try { event = JSON.parse(line); } catch { continue; }
        if (event.event && event.event !== 'message') continue;
        let data;
        try { data = JSON.parse(event.message ?? ''); } catch { continue; }
        if (!data || typeof data !== 'object') continue;
        if (data.x === true || data.x === 1 || data.x === '1') continue;
        events.push({
            user: data.u,
            name: data.n,
            userName: data.a,
            place: data.p,
            placeName: data.g,
            job: data.j,
            version: data.v,
            time: event.time ?? data.t,
        });
    }
    return events;
}

async function main() {
    const key = readKey();
    const now = Math.floor(Date.now() / 1000);
    const map = new Map();
    let cloudCount = 0;
    let relayCount = 0;

    for (const item of await readCloud()) {
        const rec = clean(item, now);
        if (rec) { merge(map, rec); cloudCount++; }
    }
    for (const item of await readRelay()) {
        const rec = clean(item, now);
        if (rec) { merge(map, rec); relayCount++; }
    }

    const all = [...map.values()].sort((a, b) => (b.last - a.last) || String(a.u).localeCompare(String(b.u)));
    const users = all.slice(0, MAX_USERS);
    const body = JSON.stringify({ users });

    if (Buffer.byteLength(body, 'utf8') > 64 * 1024) {
        throw new Error('payload is over the 64 KB MantleDB entry limit');
    }

    const res = await fetch(CLOUD_URL, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', 'X-Mantle-Key': key },
        body,
    });
    if (!res.ok) {
        const detail = await res.text().catch(() => '');
        throw new Error(`cloud write failed: HTTP ${res.status} ${detail}`.trim());
    }
    console.log(`cloud entries read: ${cloudCount}, relay events read: ${relayCount}`);
    console.log(`users written: ${users.length}${all.length > users.length ? ` (dropped ${all.length - users.length} oldest)` : ''}`);
}

main().catch((err) => {
    console.error(String(err && err.message || err));
    process.exit(1);
});
