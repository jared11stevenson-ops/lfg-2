// Offline SDF sculpting: groups of signed-distance primitives -> surface nets -> skinned, simplified mesh.
import { MeshoptSimplifier } from 'meshoptimizer';
import { quat, add, sub, dot, norm, len, noise3, fbm3, clamp } from '../src/math.js';
const inv = quat.conj;
export const B = Object.fromEntries('root spine chest neck head jaw clavL armL foreL handL fingL thumL clavR armR foreR handR fingR thumR thighL shinL footL toeL thighR shinR footR toeR coatL coatR coatB lids prop extra'.split(' ').map((n, i) => [n, i]));
// Primitive evaluators return distance. p is [x,y,z].
const T = {
  cone(q, x, y, z) { // round cone a->b
    const { ax, ay, az, bx, by, bz, l2, ra, rb, rr, a2, il } = q; const px = x - ax, py = y - ay, pz = z - az, yy = px * bx + py * by + pz * bz, zz = yy - l2, vx = px * l2 - bx * yy, vy = py * l2 - by * yy, vz = pz * l2 - bz * yy, x2 = vx * vx + vy * vy + vz * vz, y2 = yy * yy * l2, z2 = zz * zz * l2, k = Math.sign(rr) * rr * rr * x2;
    if (Math.sign(zz) * a2 * z2 > k) return Math.sqrt(x2 + z2) * il - rb; if (Math.sign(yy) * a2 * y2 < k) return Math.sqrt(x2 + y2) * il - ra; return (Math.sqrt(x2 * a2 * il) + yy * rr) * il - ra;
  },
  ell(q, x, y, z) { x -= q.x; y -= q.y; z -= q.z; if (q.q) [x, y, z] = quat.rot(q.q, [x, y, z]); const a = x / q.r[0], b = y / q.r[1], c = z / q.r[2], k0 = Math.sqrt(a * a + b * b + c * c), d = a / q.r[0], e = b / q.r[1], f = c / q.r[2], k1 = Math.sqrt(d * d + e * e + f * f); return k1 < 1e-9 ? -Math.min(...q.r) : k0 * (k0 - 1) / k1; },
  box(q, x, y, z) { x -= q.x; y -= q.y; z -= q.z; if (q.q) [x, y, z] = quat.rot(q.q, [x, y, z]); const a = Math.abs(x) - q.r[0] + q.e, b = Math.abs(y) - q.r[1] + q.e, c = Math.abs(z) - q.r[2] + q.e; return Math.hypot(Math.max(a, 0), Math.max(b, 0), Math.max(c, 0)) + Math.min(Math.max(a, b, c), 0) - q.e; },
  tor(q, x, y, z) { x -= q.x; y -= q.y; z -= q.z; if (q.q) [x, y, z] = quat.rot(q.q, [x, y, z]); x /= q.sx || 1; z /= q.sz || 1; const h = Math.hypot(x, z) - q.R; return Math.hypot(h, y / (q.sy || 1)) * Math.min(q.sx || 1, q.sz || 1) - q.r; },
  fn(q, x, y, z) { return q.f(x, y, z); },
};
export class Group {
  constructor(name, o) { this.name = name; this.k = .02; this.adds = []; this.subs = []; this.cuts = []; Object.assign(this, { col: [.5, .5, .5], L: 14, rough: .8, metal: 0, id: 0, wr: .055 }, o); }
  bound(p) { // centre + radius for cheap rejection; custom evaluators are never rejected
    if (p.br !== undefined) return p.br; let c = null, r = 0; if (p.R !== undefined) { c = [p.x, p.y, p.z]; r = p.R * Math.max(p.sx || 1, p.sz || 1) + p.r * Math.max(1, p.sy || 1); } else if (p.r && p.r.length) { c = [p.x, p.y, p.z]; r = Math.hypot(...p.r); } else if (p.ax !== undefined) { const s = p.sq || [1, 1, 1]; c = [(p.ax + p.bx / 2) * s[0], (p.ay + p.by / 2) * s[1], (p.az + p.bz / 2) * s[2]]; r = (Math.sqrt(p.l2) / 2 + Math.max(p.ra, p.rb)) * Math.max(...s); }
    if (c) { [p.bx0, p.by0, p.bz0] = c; } return p.br = c ? r : -1;
  }
  add(p, b, o) { p.b = B[b] ?? b; Object.assign(p, o); (p.sub ? this.subs : p.cut ? this.cuts : this.adds).push(p); return this; }
  cone(a, b, ra, rb, bone, o = {}) {
    const s = o.sq || [1, 1, 1], A = a.map((v, i) => v / s[i]), Bv = b.map((v, i) => v / s[i] - A[i]), l2 = Math.max(dot(Bv, Bv), 1e-9), rr = ra - rb, m = Math.min(...s);
    return this.add({ t: o.sq ? (q, x, y, z) => T.cone(q, x / s[0], y / s[1], z / s[2]) * m : T.cone, ax: A[0], ay: A[1], az: A[2], bx: Bv[0], by: Bv[1], bz: Bv[2], l2, ra, rb, rr, a2: l2 - rr * rr, il: 1 / l2 }, bone, o);
  }
  ell(c, r, bone, o = {}) { return this.add({ t: T.ell, x: c[0], y: c[1], z: c[2], r, q: o.rot ? inv(quat.euler(...o.rot)) : null }, bone, o); }
  box(c, r, bone, o = {}) { return this.add({ t: T.box, x: c[0], y: c[1], z: c[2], r, e: o.round ?? Math.min(...r) * .4, q: o.rot ? inv(quat.euler(...o.rot)) : null }, bone, o); }
  tor(c, R, r, bone, o = {}) { return this.add({ t: T.tor, x: c[0], y: c[1], z: c[2], R, r, q: o.rot ? inv(quat.euler(...o.rot)) : null, sx: o.sx, sy: o.sy, sz: o.sz }, bone, o); }
  fn(f, bone, o = {}) { return this.add({ t: T.fn, f }, bone, o); }
  // Mirror helper: calls fn with side sign and suffix.
  static lr(fn) { fn(1, 'L'); fn(-1, 'R'); }
  dist(x, y, z, disp = true) {
    let d = 1e3; const A = this.adds; for (let i = 0; i < A.length; i++) { const p = A[i], k = p.k ?? this.k; if (d < 1e2) { const br = p.br ?? this.bound(p); if (br >= 0) { const X = x - p.bx0, Y = y - p.by0, Z = z - p.bz0, q = d + k + br; if (q > 0 && X * X + Y * Y + Z * Z > q * q) continue; } } const e = p.t(p, x, y, z); if (k > 0) { const h = Math.max(k - Math.abs(d - e), 0) / k; d = Math.min(d, e) - h * h * k * .25; } else if (e < d) d = e; }
    if (disp && this.disp && Math.abs(d) < .06) d -= this.disp(x, y, z);
    for (const p of this.subs) { const e = -p.t(p, x, y, z), k = p.k ?? .008, h = Math.max(k - Math.abs(d - e), 0) / k; d = Math.max(d, e) + h * h * k * .25; }
    for (const p of this.cuts) { const e = p.t(p, x, y, z); if (e > d) d = e; }
    return d;
  }
  bonesAt(x, y, z) { const m = new Map(); for (const p of this.adds) { const e = p.t(p, x, y, z), bs = Array.isArray(p.b) ? p.b : [p.b]; for (const b of bs) if (!m.has(b) || e < m.get(b)) m.set(b, e); } const dm = Math.min(...m.values()), o = []; for (const [b, e] of m) { const w = Math.max(0, 1 - (e - dm) / this.wr) ** 2; if (w > .01) o.push([b, w]); } o.sort((a, b) => b[1] - a[1]); o.length = Math.min(4, o.length); const s = o.reduce((a, b) => a + b[1], 0); return o.map(([b, w]) => [b, w / s]); }
}
function mesh(groups, cell, mn, mx) {
  const N = [0, 1, 2].map(a => Math.ceil((mx[a] - mn[a]) / cell) + 1), [X, Y, Z] = N, F = new Float32Array(X * Y * Z).fill(1), G = new Uint8Array(X * Y * Z), at = (i, j, k) => i + X * (j + Y * k), S = 4;
  const ev = (x, y, z) => { let d = 1e3, g = 0; for (let i = 0; i < groups.length; i++) { const bb = groups[i].bb; if (bb) { const a = Math.max(bb[0] - x, x - bb[3], 0), b = Math.max(bb[1] - y, y - bb[4], 0), c = Math.max(bb[2] - z, z - bb[5], 0), h = Math.sqrt(a * a + b * b + c * c); if (h > .012) { if (h < d) { d = h; g = i; } continue; } } const e = groups[i].dist(x, y, z); if (e < d) { d = e; g = i; } } ev.g = g; return d; };
  for (let k = 0; k < Z; k += S) for (let j = 0; j < Y; j += S) for (let i = 0; i < X; i += S) {
    const c = ev(mn[0] + (i + 1.5) * cell, mn[1] + (j + 1.5) * cell, mn[2] + (k + 1.5) * cell), far = Math.abs(c) > cell * S * 1.9;
    for (let c2 = k; c2 < Math.min(k + S, Z); c2++) for (let b = j; b < Math.min(j + S, Y); b++) for (let a = i; a < Math.min(i + S, X); a++) { const n = at(a, b, c2); if (far) F[n] = c; else { F[n] = ev(mn[0] + a * cell, mn[1] + b * cell, mn[2] + c2 * cell); G[n] = ev.g; } }
  }
  const id = new Int32Array(X * Y * Z).fill(-1), P = [], I = [], E = [[0, 1], [0, 2], [0, 4], [1, 3], [1, 5], [2, 3], [2, 6], [3, 7], [4, 5], [4, 6], [5, 7], [6, 7]];
  for (let k = 0; k < Z - 1; k++) for (let j = 0; j < Y - 1; j++) for (let i = 0; i < X - 1; i++) {
    const v = []; let m = 0; for (let c = 0; c < 8; c++) { const d = F[at(i + (c & 1), j + (c >> 1 & 1), k + (c >> 2))]; v.push(d); if (d < 0) m |= 1 << c; } if (m === 0 || m === 255) continue;
    let sx = 0, sy = 0, sz = 0, n = 0; for (const [a, b] of E) { if ((m >> a & 1) === (m >> b & 1)) continue; const t = v[a] / (v[a] - v[b]), L = (s) => ((a >> s & 1) * (1 - t) + (b >> s & 1) * t); sx += L(0); sy += L(1); sz += L(2); n++; }
    id[at(i, j, k)] = P.length / 3; P.push(mn[0] + (i + sx / n) * cell, mn[1] + (j + sy / n) * cell, mn[2] + (k + sz / n) * cell);
  }
  for (let k = 1; k < Z - 1; k++) for (let j = 1; j < Y - 1; j++) for (let i = 1; i < X - 1; i++) {
    const a = F[at(i, j, k)] < 0; const q = (o, p, r, s, f) => { if (o < 0 || p < 0 || r < 0 || s < 0) return; f ? I.push(o, p, r, o, r, s) : I.push(o, r, p, o, s, r); };
    if (a !== F[at(i + 1, j, k)] < 0) q(id[at(i, j - 1, k - 1)], id[at(i, j, k - 1)], id[at(i, j, k)], id[at(i, j - 1, k)], a);
    if (a !== F[at(i, j + 1, k)] < 0) q(id[at(i - 1, j, k - 1)], id[at(i - 1, j, k)], id[at(i, j, k)], id[at(i, j, k - 1)], a);
    if (a !== F[at(i, j, k + 1)] < 0) q(id[at(i - 1, j - 1, k)], id[at(i, j - 1, k)], id[at(i, j, k)], id[at(i - 1, j, k)], a);
  }
  // Project onto the surface, then attributes from the analytic field.
  const nv = P.length / 3, V = []; for (let v = 0; v < nv; v++) {
    let x = P[v * 3], y = P[v * 3 + 1], z = P[v * 3 + 2]; const e = cell * .45; let g = null, d0;
    for (let it = 0; it < 2; it++) { d0 = ev(x, y, z); const gi = ev.g; g = [ev(x + e, y, z) - ev(x - e, y, z), ev(x, y + e, z) - ev(x, y - e, z), ev(x, y, z + e) - ev(x, y, z - e)]; const l = len(g) || 1; g = g.map(c => c / l); if (it < 1) { const m = clamp(d0, -cell, cell) * .8; x -= g[0] * m; y -= g[1] * m; z -= g[2] * m; } ev.g = gi; }
    ev(x, y, z); const gr = groups[ev.g];
    const pt = gr.paint ? gr.paint(x, y, z, g) : null; const c = pt?.c || gr.col, pr = pt || gr;
    V.push({ p: [x, y, z], n: g, c, L: pr.L ?? gr.L, r: pr.rough ?? gr.rough, m: gr.seam && (pr.id ?? gr.id) === 2 ? clamp(1 - gr.seam(x, y, z) / .02) : pr.metal ?? gr.metal, id: pr.id ?? gr.id, gr, g: ev.g });
  }
  // Shade and weights, only for the vertices that are kept.
  const late = v => { if (v.w) return v; const [x, y, z] = v.p, g = v.n, gr = v.gr; let ao = 1; for (const [h, w] of [[.012, .9], [.035, .7], [.08, .45]]) ao -= Math.max(0, h - ev(x + g[0] * h, y + g[1] * h, z + g[2] * h)) / h * w * .5; v.ao = gr.noAO ? 1 : clamp(ao, gr.id === 1 ? .5 : .2, 1); v.w = gr.bonesAt(x, y, z); delete v.gr; return v; };
  return { V, I, late };
}
export async function build(parts) {
  await MeshoptSimplifier.ready; MeshoptSimplifier.useExperimentalFeatures = true; const out = [0, 1].map(() => ({ V: [], I: [] }));
  for (const pt of parts) {
    if (pt.cards) { const o = out[0], b = o.V.length; for (const v of pt.cards.V) o.V.push(v); for (const i of pt.cards.I) o.I.push(i + b); pt.stat = `${pt.cards.I.length / 3} card`; continue; }
    const m = mesh(pt.groups, pt.cell, pt.mn, pt.mx), n = m.V.length, pos = new Float32Array(n * 3), att = new Float32Array(n * 6);
    m.V.forEach((v, i) => { pos.set(v.p, i * 3); att.set([...v.n, v.g * 2, Math.sqrt(lum(v.c)) * 2.2, v.id === 2 ? v.m * 3 : 0], i * 6); });
    [pt.tris, pt.lod].forEach((t, L) => { if (!t) return; t = Math.min(t, m.I.length / 3 | 0); const [ix] = MeshoptSimplifier.simplifyWithAttributes(new Uint32Array(m.I), pos, 3, att, 6, [.35, .35, .35, 1, 1, 1], !L && pt.keep ? Uint8Array.from(m.V, v => pt.keep(v.p) ? 1 : 0) : null, Math.min(t * 3, m.I.length), L ? .12 : pt.err || .012, pt.slab ? ['LockBorder'] : []); const map = new Map(), o = out[L]; for (const i of ix) { if (!map.has(i)) { map.set(i, o.V.length); o.V.push(m.late(m.V[i])); } o.I.push(map.get(i)); } });
    pt.stat = `${m.I.length / 3 | 0} raw`;
  }
  return out;
}
const lum = c => c[0] * .3 + c[1] * .6 + c[2] * .1;
// Binary: u32 magic, u32 jsonLen, json, pad, then for each lod vb (32B/vertex) and ib (u16).
export function pack(lods, meta) {
  const bufs = []; const info = lods.map(({ V, I }) => {
    if (V.length > 65535) throw new Error('too many vertices ' + V.length); const b = new ArrayBuffer(V.length * 32), f = new Float32Array(b), s = new Int8Array(b), u = new Uint8Array(b);
    V.forEach((v, i) => { const o = i * 32; f.set(v.p, o / 4); v.n.forEach((c, a) => s[o + 12 + a] = Math.round(c * 127)); v.c.forEach((c, a) => u[o + 16 + a] = Math.round(Math.sqrt(clamp(c)) * 255)); u[o + 19] = v.ao * 255; u[o + 20] = v.L; u[o + 21] = clamp(v.r) * 255; u[o + 22] = clamp(v.m) * 255; u[o + 23] = v.id; let left = 255; v.w.forEach(([bn, w], k) => { u[o + 24 + k] = bn; const q = k === v.w.length - 1 ? left : Math.min(left, Math.round(w * 255)); u[o + 28 + k] = q; left -= q; }); });
    bufs.push(new Uint8Array(b), new Uint8Array(new Uint16Array(I).buffer)); return { v: V.length, i: I.length };
  });
  let j = JSON.stringify({ ...meta, lods: info }); while ((j.length + 8) % 4) j += ' '; const head = new TextEncoder().encode(j), pad = bufs.map(b => (4 - b.length % 4) % 4), tot = 8 + head.length + bufs.reduce((a, b, i) => a + b.length + pad[i], 0), out = new Uint8Array(tot), dv = new DataView(out.buffer);
  dv.setUint32(0, 0x434f4d45, true); dv.setUint32(4, head.length, true); out.set(head, 8); let o = 8 + head.length; bufs.forEach((b, i) => { out.set(b, o); o += b.length + pad[i]; }); return out;
}
