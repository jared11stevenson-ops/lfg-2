// Loads a packed character (src/cast/*.js, written by tools/pack.mjs) and hands it to the GPU.
import { uploadSkinned } from './renderer.js';
const cache = new Map();
export function loadChar(name) { if (!cache.has(name)) cache.set(name, import(`./cast/${name}.js`).then(unpack).catch(e => { cache.delete(name); throw new Error(`character ${name}: ${e.message}`); })); return cache.get(name); }
async function unpack({ meta, data }) {
  const s = atob(data), z = new Uint8Array(s.length); for (let i = 0; i < s.length; i++) z[i] = s.charCodeAt(i);
  const b = new Uint8Array(await new Response(new Blob([z]).stream().pipeThrough(new DecompressionStream('deflate-raw'))).arrayBuffer()), m = []; let o = 0;
  for (const l of meta.lods) {
    const vb = new ArrayBuffer(l.v * 32), f = new Float32Array(vb), u = new Uint8Array(vb), ib = new Uint16Array(l.i), word = (n, put) => { let p = 0; for (let i = 0; i < n; i++) { const e = b[o + i] | b[o + n + i] << 8; p = p + ((e >> 1) ^ -(e & 1)) & 65535; put(i, p); } o += n * 2; };
    for (let a = 0; a < 3; a++) word(l.v, (i, p) => { f[i * 8 + a] = l.mn[a] + p / 65535 * l.sz[a]; });
    for (let k = 12; k < 32; k++) { let p = 0; for (let i = 0; i < l.v; i++) u[i * 32 + k] = p = p + b[o + i] & 255; o += l.v; } word(l.i, (i, p) => { ib[i] = p; }); m.push(uploadSkinned(u, ib));
  }
  m[0].lod = m[1]; return { mesh: m[0], meta };
}
