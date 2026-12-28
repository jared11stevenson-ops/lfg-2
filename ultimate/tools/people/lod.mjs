// Distance versions by index only, so every athlete of a sex shares them.
import fs from 'fs'; import { MeshoptSimplifier as M } from 'meshoptimizer/meshopt_simplifier.js';
await M.ready; const D = 'out/pack/', { meta, A } = JSON.parse(fs.readFileSync(D + 'raw.json')), raw = fs.readFileSync(D + 'raw.bin'); let out = [raw], len = raw.length; const T = { uint16: Uint16Array, uint8: Uint8Array, int8: Int8Array };
const get = n => { const a = A[n]; return new T[a.t](raw.buffer.slice(raw.byteOffset + a.o, raw.byteOffset + a.o + a.n * T[a.t].BYTES_PER_ELEMENT)); };
const put = (n, a) => { const p = (4 - len % 4) % 4; out.push(Buffer.alloc(p)); len += p; A[n] = { t: 'uint16', o: len, n: a.length, c: 1 }; out.push(Buffer.from(a.buffer, a.byteOffset, a.byteLength)); len += a.byteLength; };
const pos = n => { const q = get(n), p = new Float32Array(q.length); for (let i = 0; i < p.length; i++) p[i] = meta.lo[i % 3] + q[i] / 65535 * (meta.hi[i % 3] - meta.lo[i % 3]); return p; };
for (const [x, id] of [['male', 0], ['female', 6]]) {
  const p = pos(`p${id}.p`), I = new Uint32Array(get(x + '.i')), rg = get(x + '.rg'), n = p.length / 3, uv = get(x + '.uv'), at = new Float32Array(n * 2); for (let i = 0; i < n * 2; i++) at[i] = uv[i] / 65535;
  const w = p.slice(); for (let i = 0; i < n; i++) { const r = rg[i * 4] / 20; if (r < .5 && p[i * 3 + 1] > 1.55) for (let k = 0; k < 3; k++) w[i * 3 + k] = (p[i * 3 + k] - (k === 1 ? 1.6 : 0)) * 2.2 + (k === 1 ? 6 : 0); else if (r > 3.5 && r < 4.5) for (let k = 0; k < 3; k++) w[i * 3 + k] *= .75; }
  for (const [l, t] of [[1, 9500], [2, 3300]]) { const [q, e] = M.simplifyWithAttributes(I, w, 3, at, 2, [.6, .6], null, t * 3, .08, []); console.log(x, 'lod', l, q.length / 3, e.toFixed(4)); put(`${x}.i${l}`, new Uint16Array(q)); }
  for (const k of Object.keys(A).filter(k => k.startsWith(x + 'h') && k.endsWith('.i'))) { if (/lash/.test(k)) continue; const b = k.slice(x.length, -2), hp = pos(`p${id}${b}.p`), hi = new Uint32Array(get(k)); for (const [l, f] of [[1, .5], [2, .22]]) { const [q] = M.simplify(hi, hp, 3, Math.floor(hi.length / 3 * f) * 3, .05, []); console.log(k, l, hi.length / 3, q.length / 3); put(k + l, new Uint16Array(q)); } }
}
const buf = Buffer.concat(out); fs.writeFileSync('assets/characters.js', `// Athlete meshes built by tools/people (MakeHuman CC0 base mesh, tailored and draped kit). Quantised and base64 packed.\nexport const META = ${JSON.stringify({ ...meta, A })};\nexport const DATA = '${buf.toString('base64')}';\n`); console.log((buf.length * 4 / 3 / 1e6).toFixed(2), 'MB of text');
