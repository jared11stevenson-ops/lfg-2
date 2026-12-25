// Sculpting kernel. Bodies are smooth unions of capsules and ellipsoids, polygonised with naive surface
// nets, then every vertex is pushed onto the true surface and takes its normal from the field gradient.
import * as THREE from '../../vendor/three.module.min.js';
const C = new THREE.Color();
export class Sculpt {
  constructor() { this.P = []; this.hard = []; this.piv = {}; }
  cap(a, b, r1, r2, col, part = 0, k = .06) { C.set(col); this.P.push({ t: 0, a, b, r1, r2: r2 ?? r1, k, part, c: [C.r, C.g, C.b], d: [b[0] - a[0], b[1] - a[1], b[2] - a[2]], l: 1 / Math.max(1e-6, (b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2 + (b[2] - a[2]) ** 2) }); return this; }
  ell(a, r, col, part = 0, k = .06, rot = null) { C.set(col); let m = null; if (rot) { const e = new THREE.Matrix4().makeRotationFromEuler(new THREE.Euler(...rot)).transpose().elements; m = [e[0], e[4], e[8], e[1], e[5], e[9], e[2], e[6], e[10]]; } this.P.push({ t: 1, a, r, m, k, part, c: [C.r, C.g, C.b], R: Math.max(...r) }); return this; }
  both(f) { f(1); f(-1); return this; }
  pivot(part, p, len = 1) { this.piv[part] = { p, len }; return this; }
  // hard geometry: eyes, horns, tusks, tools
  mesh(g, col, part = 5, vis = 0, w = 1) { this.hard.push({ g, col, part, vis, w }); return this; }
  ball(p, r, col, part = 5, vis = 0, s = [1, 1, 1]) { const g = new THREE.SphereGeometry(r, 8, 6); g.scale(...s); g.translate(...p); return this.mesh(g, col, part, vis); }
  horn(pts, r0, r1, col, part = 5, vis = 0, seg = 10) { const c = new THREE.CatmullRomCurve3(pts.map(p => new THREE.Vector3(...p))), g = new THREE.TubeGeometry(c, seg, 1, 6, false), P = g.attributes.position, q = new THREE.Vector3(); for (let i = 0; i <= seg; i++) { c.getPointAt(i / seg, q); const r = r0 + (r1 - r0) * i / seg; for (let j = 0; j <= 6; j++) { const n = i * 7 + j; P.setXYZ(n, q.x + (P.getX(n) - q.x) * r, q.y + (P.getY(n) - q.y) * r, q.z + (P.getZ(n) - q.z) * r); } } return this.mesh(g, col, part, vis); }
  dist(s, x, y, z) {
    if (s.t === 0) { const px = x - s.a[0], py = y - s.a[1], pz = z - s.a[2], h = Math.min(1, Math.max(0, (px * s.d[0] + py * s.d[1] + pz * s.d[2]) * s.l)), ex = px - s.d[0] * h, ey = py - s.d[1] * h, ez = pz - s.d[2] * h; return Math.sqrt(ex * ex + ey * ey + ez * ez) - (s.r1 + (s.r2 - s.r1) * h); }
    let px = x - s.a[0], py = y - s.a[1], pz = z - s.a[2]; if (s.m) { const m = s.m, a = m[0] * px + m[1] * py + m[2] * pz, b = m[3] * px + m[4] * py + m[5] * pz; pz = m[6] * px + m[7] * py + m[8] * pz; px = a; py = b; }
    const r = s.r, ax = px / r[0], ay = py / r[1], az = pz / r[2], k0 = Math.sqrt(ax * ax + ay * ay + az * az), bx = ax / r[0], by = ay / r[1], bz = az / r[2], k1 = Math.sqrt(bx * bx + by * by + bz * bz); return k1 < 1e-9 ? -Math.min(...r) : k0 * (k0 - 1) / k1;
  }
  f(L, x, y, z) { let d = 1e3; for (let i = 0; i < L.length; i++) { const s = L[i], e = this.dist(s, x, y, z), k = s.k; if (e - d > k) continue; if (d - e > k) { d = e; continue; } const h = .5 + .5 * (d - e) / k; d = d + (e - d) * h - k * h * (1 - h); } return d; }
  bounds() { const lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9]; for (const s of this.P) for (let i = 0; i < 3; i++) { if (s.t) { const r = s.m ? s.R : s.r[i]; lo[i] = Math.min(lo[i], s.a[i] - r); hi[i] = Math.max(hi[i], s.a[i] + r); } else { lo[i] = Math.min(lo[i], s.a[i] - s.r1, s.b[i] - s.r2); hi[i] = Math.max(hi[i], s.a[i] + s.r1, s.b[i] + s.r2); } } return [lo, hi]; }
  build(cells = 60, floor = null) {
    const out = { p: [], n: [], c: [], a: [], v: [], i: [] };
    const groups = {}; for (const s of this.P) (groups[s.vis || 0] = groups[s.vis || 0] || []).push(s);
    for (const g in groups) this.net(groups[g], +g, cells, out);
    if (cells > 30 || true) for (const h of this.hard) { const b = out.p.length / 3, P = h.g.attributes.position, N = h.g.attributes.normal, pv = this.piv[h.part]?.p || [0, 0, 0]; C.set(h.col); for (let i = 0; i < P.count; i++) { out.p.push(P.getX(i), P.getY(i), P.getZ(i)); out.n.push(N.getX(i), N.getY(i), N.getZ(i)); out.c.push(C.r, C.g, C.b); out.a.push(h.part, h.w === 1 ? this.w(h.part, P.getX(i), P.getY(i), P.getZ(i)) : h.w, h.vis, 1); out.v.push(...pv); } const I = h.g.index; if (I) for (let i = 0; i < I.count; i++) out.i.push(b + I.getX(i)); else for (let i = 0; i < P.count; i++) out.i.push(b + i); }
    const G = new THREE.BufferGeometry(), F = (n, k) => new THREE.Float32BufferAttribute(n, k); G.setAttribute('position', F(out.p, 3)); G.setAttribute('normal', F(out.n, 3)); G.setAttribute('color', F(out.c, 3)); G.setAttribute('aP', F(out.a, 4)); G.setAttribute('aPv', F(out.v, 3)); G.setIndex(out.i); G.computeBoundingBox(); G.computeBoundingSphere(); return G;
  }
  w(part, x, y, z) { // skin weight for this part at this point
    const q = this.piv[part]; if (!q) return 0; const sm = t => { t = Math.min(1, Math.max(0, t)); return t * t * (3 - 2 * t); };
    if (part >= 1 && part <= 4) return sm((q.p[1] - y) / (q.len * .3)); if (part === 7 || part === 8) return sm((Math.abs(x) - Math.abs(q.p[0])) / (q.len * .22));
    return sm(Math.hypot(x - q.p[0], y - q.p[1], z - q.p[2]) / q.len);
  }
  net(L, vis, cells, out) {
    const save = this.P; this.P = L; const [lo, hi] = this.bounds(); this.P = save; const ext = Math.max(hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2]), h = ext / cells, B = 4, n = [0, 1, 2].map(i => (Math.ceil((hi[i] - lo[i]) / h / B) + 1) * B), o = lo.map((v, i) => v - (n[i] * h - (hi[i] - v)) / 2), S = n.map(v => v + 1);
    const val = new Float32Array(S[0] * S[1] * S[2]).fill(9), at = (i, j, k) => (k * S[1] + j) * S[0] + i, R = h * B * .87 * 1.15 + .02 * ext, seen = new Uint8Array(val.length);
    for (let k = 0; k < n[2]; k += B) for (let j = 0; j < n[1]; j += B) for (let i = 0; i < n[0]; i += B) { const d = this.f(L, o[0] + (i + B / 2) * h, o[1] + (j + B / 2) * h, o[2] + (k + B / 2) * h); if (Math.abs(d) > R) { if (d < 0) for (let c = k; c <= k + B; c++) for (let b = j; b <= j + B; b++) for (let a = i; a <= i + B; a++) { const q = at(a, b, c); if (!seen[q]) val[q] = -1; } continue; } for (let c = k; c <= k + B; c++) for (let b = j; b <= j + B; b++) for (let a = i; a <= i + B; a++) { const q = at(a, b, c); if (!seen[q]) { seen[q] = 1; val[q] = this.f(L, o[0] + a * h, o[1] + b * h, o[2] + c * h); } } }
    const vid = new Int32Array(val.length).fill(-1), base = out.p.length / 3, cnt = { n: base }, e = h * .25, pt = [0, 0, 0];
    const E = [[0, 0, 0, 1, 0, 0], [0, 1, 0, 1, 1, 0], [0, 0, 1, 1, 0, 1], [0, 1, 1, 1, 1, 1], [0, 0, 0, 0, 1, 0], [1, 0, 0, 1, 1, 0], [0, 0, 1, 0, 1, 1], [1, 0, 1, 1, 1, 1], [0, 0, 0, 0, 0, 1], [1, 0, 0, 1, 0, 1], [0, 1, 0, 0, 1, 1], [1, 1, 0, 1, 1, 1]];
    for (let k = 0; k < n[2]; k++) for (let j = 0; j < n[1]; j++) for (let i = 0; i < n[0]; i++) {
      let neg = 0; for (let q = 0; q < 8; q++) if (val[at(i + (q & 1), j + ((q >> 1) & 1), k + (q >> 2))] < 0) neg++; if (neg === 0 || neg === 8) continue;
      let sx = 0, sy = 0, sz = 0, m = 0; for (const q of E) { const a = val[at(i + q[0], j + q[1], k + q[2])], b = val[at(i + q[3], j + q[4], k + q[5])]; if ((a < 0) !== (b < 0)) { const t = a / (a - b); sx += q[0] + (q[3] - q[0]) * t; sy += q[1] + (q[4] - q[1]) * t; sz += q[2] + (q[5] - q[2]) * t; m++; } }
      let x = o[0] + (i + sx / m) * h, y = o[1] + (j + sy / m) * h, z = o[2] + (k + sz / m) * h, gx = 0, gy = 0, gz = 0;
      for (let it = 0; it < 2; it++) { const a = this.f(L, x + e, y - e, z - e), b = this.f(L, x - e, y - e, z + e), c = this.f(L, x - e, y + e, z - e), d = this.f(L, x + e, y + e, z + e); gx = a - b - c + d; gy = -a - b + c + d; gz = -a + b - c + d; const l = Math.hypot(gx, gy, gz) || 1; gx /= l; gy /= l; gz /= l; if (!it) { const D = Math.max(-h * .6, Math.min(h * .6, this.f(L, x, y, z))); x -= gx * D; y -= gy * D; z -= gz * D; } }
      let mn = 1e9, part = 0; const ds = L.map(s => { const d = this.dist(s, x, y, z); if (d < mn) { mn = d; part = s.part; } return d; }); let W = 0, r = 0, g = 0, b = 0; const sh = 1 / (h * (this.soft || .7)); L.forEach((s, q) => { const w = Math.exp(-(ds[q] - mn) * sh); if (w > .004) { W += w; r += s.c[0] * w; g += s.c[1] * w; b += s.c[2] * w; } });
      const ao = Math.min(1, Math.max(.0, .5 + this.f(save, x + gx * h * 3.2, y + gy * h * 3.2, z + gz * h * 3.2) / (h * 6.4)));   // baked occlusion from the field itself
      const s = (.55 + .45 * ao) / W; vid[at(i, j, k)] = cnt.n++; out.p.push(x, y, z); out.n.push(gx, gy, gz); out.c.push(r * s, g * s, b * s); out.a.push(part, this.w(part, x, y, z), vis, 0); out.v.push(...(this.piv[part]?.p || [0, 0, 0]));
    }
    const quad = (a, b, c, d, f) => { if (a < 0 || b < 0 || c < 0 || d < 0) return; if (f) out.i.push(a, b, c, a, c, d); else out.i.push(a, c, b, a, d, c); };
    for (let k = 1; k < n[2]; k++) for (let j = 1; j < n[1]; j++) for (let i = 1; i < n[0]; i++) { const a = val[at(i, j, k)] < 0; if (a !== (val[at(i + 1, j, k)] < 0)) quad(vid[at(i, j - 1, k - 1)], vid[at(i, j, k - 1)], vid[at(i, j, k)], vid[at(i, j - 1, k)], a); if (a !== (val[at(i, j + 1, k)] < 0)) quad(vid[at(i - 1, j, k - 1)], vid[at(i - 1, j, k)], vid[at(i, j, k)], vid[at(i, j, k - 1)], a); if (a !== (val[at(i, j, k + 1)] < 0)) quad(vid[at(i - 1, j - 1, k)], vid[at(i, j - 1, k)], vid[at(i, j, k)], vid[at(i - 1, j, k)], a); }
  }
}
