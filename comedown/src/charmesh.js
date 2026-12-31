import { uploadSkinned } from './renderer.js';
const cache = new Map();
export function loadChar(name) { if (!cache.has(name)) cache.set(name, fetch(new URL(`../assets/chars/${name}.bin`, import.meta.url)).then(r => { if (!r.ok) throw new Error('missing character ' + name); return r.arrayBuffer(); }).then(parse)); return cache.get(name); }
function parse(buf) {
  const d = new DataView(buf), n = d.getUint32(4, true), meta = JSON.parse(new TextDecoder().decode(new Uint8Array(buf, 8, n))); let o = 8 + n; const m = [];
  for (const l of meta.lods) { const vb = new Uint8Array(buf, o, l.v * 32); o += l.v * 32; const ib = new Uint16Array(buf, o, l.i); o += l.i * 2 + (4 - l.i * 2 % 4) % 4; m.push(uploadSkinned(vb, ib)); }
  m[0].lod = m[1]; return { mesh: m[0], meta };
}
