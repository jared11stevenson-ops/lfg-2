// Turns baked characters (tools/baked/*.bin) into compact script modules (src/cast/*.js). Usage: node pack.mjs [names...]
// Positions become 16-bit, everything is split into byte planes, delta coded, deflated and written as base64.
import { readFileSync, writeFileSync, readdirSync, mkdirSync } from 'node:fs';
import { deflateRawSync } from 'node:zlib';
const here = new URL('.', import.meta.url).pathname, src = here + 'baked/', dst = here + '../src/cast/'; mkdirSync(dst, { recursive: true });
const names = process.argv.slice(2).length ? process.argv.slice(2) : readdirSync(src).filter(f => f.endsWith('.bin')).map(f => f.slice(0, -4)); let A = 0, Z = 0;
for (const n of names) {
  const buf = readFileSync(src + n + '.bin'), b = buf.buffer.slice(buf.byteOffset, buf.byteOffset + buf.length), d = new DataView(b), jl = d.getUint32(4, true), meta = JSON.parse(new TextDecoder().decode(new Uint8Array(b, 8, jl))); let o = 8 + jl; const planes = [];
  for (const l of meta.lods) {
    const f = new Float32Array(b, o, l.v * 8), u = new Uint8Array(b, o, l.v * 32); o += l.v * 32; const ix = new Uint16Array(b, o, l.i); o += l.i * 2 + (4 - l.i * 2 % 4) % 4;
    l.mn = [1e9, 1e9, 1e9]; const mx = [-1e9, -1e9, -1e9]; for (let i = 0; i < l.v; i++) for (let a = 0; a < 3; a++) { const x = f[i * 8 + a]; if (x < l.mn[a]) l.mn[a] = x; if (x > mx[a]) mx[a] = x; } l.sz = mx.map((x, a) => Math.max(x - l.mn[a], 1e-6));
    for (let a = 0; a < 3; a++) { const lo = new Uint8Array(l.v), hi = new Uint8Array(l.v); let p = 0; for (let i = 0; i < l.v; i++) { const q = Math.round((f[i * 8 + a] - l.mn[a]) / l.sz[a] * 65535), e = (q - p) & 65535, z = ((e << 1) ^ (e & 32768 ? 65535 : 0)) & 65535; p = q; lo[i] = z & 255; hi[i] = z >> 8; } planes.push(lo, hi); }
    for (let k = 12; k < 32; k++) { const r = new Uint8Array(l.v); let p = 0; for (let i = 0; i < l.v; i++) { const x = u[i * 32 + k]; r[i] = x - p & 255; p = x; } planes.push(r); }
    const lo = new Uint8Array(l.i), hi = new Uint8Array(l.i); let p = 0; for (let i = 0; i < l.i; i++) { const e = (ix[i] - p) & 65535, z = ((e << 1) ^ (e & 32768 ? 65535 : 0)) & 65535; p = ix[i]; lo[i] = z & 255; hi[i] = z >> 8; } planes.push(lo, hi);
  }
  const z = deflateRawSync(Buffer.concat(planes.map(p => Buffer.from(p))), { level: 9 }); writeFileSync(dst + n + '.js', `// Baked by tools/cast.mjs, packed by tools/pack.mjs.\nexport const meta=${JSON.stringify(meta)};\nexport const data='${z.toString('base64')}';\n`); A += buf.length; Z += z.length * 4 / 3;
}
console.log(names.length, 'characters', (A / 1048576).toFixed(1), 'MB ->', (Z / 1048576).toFixed(1), 'MB');
