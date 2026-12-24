// Digital clay: blends signed-distance volumes, polygonises them with surface nets
// and derives colour, fur length, ambient occlusion and skin weights per vertex.
import * as THREE from 'three';
import { clamp } from './core.js';

function compile(list) {
  const out = [];
  for (const s of list) {
    out.push(s);
    if (s.m) out.push({ ...s, a: s.a && [-s.a[0], s.a[1], s.a[2]], b: s.b && [-s.b[0], s.b[1], s.b[2]], e: s.e && [s.e[0], -s.e[1], -s.e[2]], bone: s.bone.replace(/L$/, 'R') });
  }
  return out.map(s => {
    const p = { ...s, k: s.k ?? .06, op: s.op || 'u', fur: s.fur ?? 0, sil: s.sil ?? 0, hf: s.op !== 'paint' || s.fur !== undefined, hs: s.op !== 'paint' || s.sil !== undefined };
    if (s.b) { p.d = [s.b[0] - s.a[0], s.b[1] - s.a[1], s.b[2] - s.a[2]]; p.dd = p.d[0] ** 2 + p.d[1] ** 2 + p.d[2] ** 2 || 1e-6; p.r2 = s.r2 ?? s.r; }
    else if (s.e) { const m = new THREE.Matrix4().makeRotationFromEuler(new THREE.Euler(...s.e)).transpose().elements; p.M = [m[0], m[4], m[8], m[1], m[5], m[9], m[2], m[6], m[10]]; }
    return p;
  });
}
function sd(p, x, y, z) {
  x -= p.a[0]; y -= p.a[1]; z -= p.a[2];
  if (p.d) { const d = p.d, h = clamp((x * d[0] + y * d[1] + z * d[2]) / p.dd); return Math.hypot(x - d[0] * h, y - d[1] * h, z - d[2] * h) - (p.r + (p.r2 - p.r) * h); }
  if (p.M) { const m = p.M, X = m[0] * x + m[1] * y + m[2] * z, Y = m[3] * x + m[4] * y + m[5] * z; z = m[6] * x + m[7] * y + m[8] * z; x = X; y = Y; }
  const R = p.R; if (!R) return Math.hypot(x, y, z) - p.r;
  const a = x / R[0], b = y / R[1], c = z / R[2], k0 = Math.hypot(a, b, c), k1 = Math.hypot(a / R[0], b / R[1], c / R[2]);
  return k0 < 1e-5 ? -Math.min(R[0], R[1], R[2]) : k0 * (k0 - 1) / k1;
}
function field(ps, x, y, z) {
  let f = 10;
  for (const p of ps) {
    if (p.op === 'paint') continue;
    const d = sd(p, x, y, z), k = p.k;
    if (p.op === 'u') { if (d - f > k) continue; const h = clamp(.5 + .5 * (f - d) / k); f = f + (d - f) * h - k * h * (1 - h); }
    else { const h = clamp(.5 - .5 * (f + d) / k); f = f + (-d - f) * h + k * h * (1 - h); }
  }
  return f;
}
/** list: volumes; boneIndex: name -> index. Returns raw vertex arrays. */
export function sculpt(list, boneIndex, cell) {
  const ps = compile(list), lo = [9, 9, 9], hi = [-9, -9, -9];
  for (const p of ps) if (p.op === 'u') for (let i = 0; i < 3; i++) for (const q of [p.a, p.b]) if (q) { const r = p.R ? Math.max(...p.R) : Math.max(p.r, p.r2 || 0); lo[i] = Math.min(lo[i], q[i] - r); hi[i] = Math.max(hi[i], q[i] + r); }
  const pad = cell * 3 + .03, N = [0, 1, 2].map(i => Math.ceil((hi[i] - lo[i] + pad * 2) / cell / 6) * 6 + 1), O = lo.map(v => v - pad), [nx, ny, nz] = N;
  const F = new Float32Array(nx * ny * nz).fill(1), id = (x, y, z) => x + nx * (y + ny * z), B = 6;
  const near = B * cell * .87 * 1.7 + .02;
  for (let bz = 0; bz < nz - 1; bz += B) for (let by = 0; by < ny - 1; by += B) for (let bx = 0; bx < nx - 1; bx += B) {
    const d = field(ps, O[0] + (bx + 3) * cell, O[1] + (by + 3) * cell, O[2] + (bz + 3) * cell), far = Math.abs(d) > near;
    for (let z = bz; z <= bz + B; z++) for (let y = by; y <= by + B; y++) for (let x = bx; x <= bx + B; x++) {
      if (far) { if (d < 0) F[id(x, y, z)] = -1; } else F[id(x, y, z)] = field(ps, O[0] + x * cell, O[1] + y * cell, O[2] + z * cell);
    }
  }
  const vi = new Int32Array(nx * ny * nz).fill(-1), pos = [], idx = [];
  const C = [[0, 0, 0], [1, 0, 0], [0, 1, 0], [1, 1, 0], [0, 0, 1], [1, 0, 1], [0, 1, 1], [1, 1, 1]], E = [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]], g = new Float32Array(8);
  for (let z = 0; z < nz - 1; z++) for (let y = 0; y < ny - 1; y++) for (let x = 0; x < nx - 1; x++) {
    let mask = 0; const i0 = id(x, y, z);
    for (let c = 0; c < 8; c++) { g[c] = F[i0 + C[c][0] + nx * (C[c][1] + ny * C[c][2])]; if (g[c] < 0) mask |= 1 << c; }
    if (mask === 0 || mask === 255) continue;
    let n = 0, sx = 0, sy = 0, sz = 0;
    for (const [a, b] of E) if ((g[a] < 0) !== (g[b] < 0)) { const t = g[a] / (g[a] - g[b]); sx += C[a][0] + (C[b][0] - C[a][0]) * t; sy += C[a][1] + (C[b][1] - C[a][1]) * t; sz += C[a][2] + (C[b][2] - C[a][2]) * t; n++; }
    vi[i0] = pos.length / 3; pos.push(O[0] + (x + sx / n) * cell, O[1] + (y + sy / n) * cell, O[2] + (z + sz / n) * cell);
  }
  const q = (a, b, c, d, flip) => { if (a < 0 || b < 0 || c < 0 || d < 0) return; flip ? idx.push(a, c, b, a, d, c) : idx.push(a, b, c, a, c, d); };
  for (let z = 1; z < nz - 1; z++) for (let y = 1; y < ny - 1; y++) for (let x = 1; x < nx - 1; x++) {
    const i = id(x, y, z), s = F[i] < 0;
    if (s !== F[i + 1] < 0) q(vi[i - nx - nx * ny], vi[i - nx * ny], vi[i], vi[i - nx], !s);
    if (s !== F[i + nx] < 0) q(vi[i - 1 - nx * ny], vi[i - nx * ny], vi[i], vi[i - 1], s);
    if (s !== F[i + nx * ny] < 0) q(vi[i - 1 - nx], vi[i - nx], vi[i], vi[i - 1], !s);
  }
  const n = pos.length / 3, nor = new Float32Array(n * 3), col = new Float32Array(n * 3), fur = new Float32Array(n * 2), si = new Uint16Array(n * 4), sw = new Float32Array(n * 4), e = cell * .55, nb = Object.keys(boneIndex).length, W = new Float32Array(nb);
  for (let i = 0; i < n; i++) {
    let x = pos[i * 3], y = pos[i * 3 + 1], z = pos[i * 3 + 2], gx, gy, gz;
    for (let it = 0; it < 2; it++) {
      gx = field(ps, x + e, y, z) - field(ps, x - e, y, z); gy = field(ps, x, y + e, z) - field(ps, x, y - e, z); gz = field(ps, x, y, z + e) - field(ps, x, y, z - e);
      const l = Math.hypot(gx, gy, gz) || 1; gx /= l; gy /= l; gz /= l;
      if (!it) { const f = clamp(field(ps, x, y, z), -cell * .5, cell * .5); x -= gx * f; y -= gy * f; z -= gz * f; }
    }
    pos[i * 3] = x; pos[i * 3 + 1] = y; pos[i * 3 + 2] = z; nor[i * 3] = gx; nor[i * 3 + 1] = gy; nor[i * 3 + 2] = gz;
    const ao = .28 + .72 * clamp(.5 * field(ps, x + gx * .05, y + gy * .05, z + gz * .05) / .05 + .5 * field(ps, x + gx * .16, y + gy * .16, z + gz * .16) / .16);
    let f = 10, r = 0, gg = 0, b = 0, fl = 0, sl = 0, dm = 10; W.fill(0); const D = [];
    for (const p of ps) {
      const d = sd(p, x, y, z), k = p.k; let h;
      if (p.op === 'u') { h = clamp(.5 + .5 * (f - d) / k); f = f + (d - f) * h - k * h * (1 - h); D.push(d); dm = Math.min(dm, d); }
      else if (p.op === 'paint') { h = clamp(.5 - d / k) * (p.amt ?? 1); }
      else { h = clamp(.5 - .5 * (f + d) / k); f = f + (-d - f) * h + k * h * (1 - h); }
      if (p.c) { r += (p.c[0] - r) * h; gg += (p.c[1] - gg) * h; b += (p.c[2] - b) * h; }
      if (p.op !== 'sub') { if (p.hf) fl += (p.fur - fl) * h; if (p.hs) sl += (p.sil - sl) * h; } else fl *= 1 - h;
    }
    col[i * 3] = r * ao; col[i * 3 + 1] = gg * ao; col[i * 3 + 2] = b * ao; fur[i * 2] = fl; fur[i * 2 + 1] = sl;
    let j = 0; for (const p of ps) if (p.op === 'u') { const d = D[j++] - dm; if (d < .22) W[boneIndex[p.bone]] += Math.exp(-d / (p.ws || .03)); }
    let tot = 0; for (let k = 0; k < 4; k++) { let bi = 0; for (let q = 1; q < nb; q++) if (W[q] > W[bi]) bi = q; si[i * 4 + k] = bi; sw[i * 4 + k] = W[bi]; tot += W[bi]; W[bi] = 0; }
    for (let k = 0; k < 4; k++) sw[i * 4 + k] /= tot;
  }
  return { pos: new Float32Array(pos), nor, col, fur, si, sw, idx };
}
/** Merge sculpted parts into one geometry. */
export function toGeometry(parts) {
  const tot = parts.reduce((s, p) => s + p.pos.length / 3, 0), g = new THREE.BufferGeometry(), I = [];
  const mk = (T, k, n) => { const a = new T(tot * n); let o = 0; for (const p of parts) { a.set(p[k], o); o += p[k].length; } return new THREE.BufferAttribute(a, n); };
  g.setAttribute('position', mk(Float32Array, 'pos', 3)); g.setAttribute('normal', mk(Float32Array, 'nor', 3)); g.setAttribute('color', mk(Float32Array, 'col', 3)); g.setAttribute('aFur', mk(Float32Array, 'fur', 2));
  g.setAttribute('skinIndex', mk(Uint16Array, 'si', 4)); g.setAttribute('skinWeight', mk(Float32Array, 'sw', 4));
  let o = 0; for (const p of parts) { for (const i of p.idx) I.push(i + o); o += p.pos.length / 3; }
  g.setIndex(I); return g;
}
