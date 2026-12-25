// Modelling kernel, a hybrid of three methods. SubD: `cage` takes rings of eight control points and evaluates the
// Catmull-Clark limit of that cage (a bicubic B-spline, since the cage is all quads). NURBS: `horn`, `hoof` and
// `solid` place exact rational surfaces from nurbs.js. Sculpting: cages are joined with clay shapes that can also be carved (nostrils, ears,
// mouths), painted (blazes, socks) and draped (robes). It is polygonised with naive surface nets; every vertex is
// then pushed onto the true surface and takes its normal, occlusion and creases from the field itself.
// tools/bake.mjs runs this at high detail ahead of time. The game loads the result, and falls back to a coarse
// build in the browser only if that file is missing.
import * as THREE from '../../vendor/three.module.min.js';
import { sweep, skin } from './nurbs.js';
const C = new THREE.Color(), { hypot, min, max, sqrt, abs, exp, sin, cos, atan2 } = Math, cl = (v, a = 0, b = 1) => min(b, max(a, v)), sm = t => { t = cl(t); return t * t * (3 - 2 * t); };
const rgb = c => { C.set(c); return [C.r, C.g, C.b]; };
export class Sculpt {
  constructor() { this.P = []; this.hard = []; this.piv = {}; this.cur = { fur: 0, gl: 0, vis: 0, mode: 0, sq: 1, ly: 0 }; this.soft = .012; }
  // everything added inside f() takes these settings: fur (m), gl (gloss), vis (0 all, 1 male, 11+ tools), sq (width/height), mode 1 carve, 2 paint,
  // ly: layer. Layers are meshed apart, so cloth stays crisp over skin and hollowing a sleeve leaves the arm whole
  with(o, f) { const c = this.cur; this.cur = { ...c, ...o }; f(); this.cur = c; return this; }
  carve(f, o = {}) { return this.with({ mode: 1, fur: 0, ...o }, f); }
  paint(f, o = {}) { return this.with({ mode: 2, ...o }, f); }
  put(p, col, part, k) { this.P.push({ ...this.cur, ...p, c: rgb(col), part, k }); return this; }
  cap(a, b, r1, r2, col, part = 0, k = .06) { const d = [b[0] - a[0], b[1] - a[1], b[2] - a[2]]; return this.put({ t: 0, a, b, r1, r2: r2 ?? r1, d, l: 1 / max(1e-9, d[0] ** 2 + d[1] ** 2 + d[2] ** 2) }, col, part, k); }
  ell(a, r, col, part = 0, k = .06, rot = null) { let m = null; if (rot) { const e = new THREE.Matrix4().makeRotationFromEuler(new THREE.Euler(...rot)).elements; m = [e[0], e[1], e[2], e[4], e[5], e[6], e[8], e[9], e[10]]; } return this.put({ t: 1, a, r, m, R: max(...r), mr: min(...r) }, col, part, k); }
  // cloth: a tapering tube about the y axis, with folds that deepen toward the hem. prof = [[y, radius], ...] from top to bottom
  robe(c, prof, sz, folds, amp, col, part = 0, k = .04, ph = 0) { return this.put({ t: 2, a: c, prof, sz, folds, amp, ph, R: max(...prof.map(p => p[1])) * (1 + amp) }, col, part, k); }
  chain(pts, rs, col, part = 0, k = .03) { for (let i = 0; i < pts.length - 1; i++) this.cap(pts[i], pts[i + 1], rs[i], rs[i + 1], col, part, k); return this; }
  both(f) { f(1); f(-1); return this; }
  pivot(part, p, len = 1) { this.piv[part] = { p, len }; return this; }

  // ---- hard geometry: eyes, horns, claws, feathers, tools
  mesh(g, col, part = 5, o = {}) { this.hard.push({ g, col, part, vis: o.vis ?? this.cur.vis, w: o.w ?? 1, gl: o.gl ?? .5 }); return this; }
  ball(p, r, col, part = 5, o) { const g = new THREE.SphereGeometry(r, 8, 6); g.translate(...p); return this.mesh(g, col, part, o); }
  // NURBS sweep that tapers from r0 to r1; o.ring adds growth ridges, o.tip a second colour, o.flat squashes it
  horn(pts, r0, r1, col, part = 5, o = {}) {
    const A = rgb(col), B = rgb(o.tip || col), nu = o.seg || 16, R = t => { const r = (r0 + (r1 - r0) * Math.pow(t, o.pow || 1)); return [r * (o.flat || 1), r]; };
    const g = sweep(pts, R, { n: max(6, pts.length * 2), nu, nv: o.sides || 8, color: t => { const m = sm((t - .5) / .5), sh = o.ring && Math.round(t * nu) % 2 === 0 ? .66 : 1; return A.map((v, x) => (v + (B[x] - v) * m) * sh); } });
    if (o.ring) { const P = g.attributes.position, nv = o.sides || 8; for (let i = 1; i < nu; i++) { const c = [0, 0, 0]; for (let j = 0; j < nv; j++) for (let a = 0; a < 3; a++) c[a] += P.array[(i * nv + j) * 3 + a] / nv; const k = 1 + (i % 2 ? o.ring : -o.ring) * (1 - i / nu * .8); for (let j = 0; j < nv; j++) for (let a = 0; a < 3; a++) { const q = (i * nv + j) * 3 + a; P.array[q] = c[a] + (P.array[q] - c[a]) * k; } } g.computeVertexNormals(); }
    return this.mesh(g, col, part, o);
  }
  // NURBS hoof: elliptical sections from the coronet to a wider, forward-sloping sole
  hoof(x, z, y, w, len, col, part, o = {}) { const S = (t, a, b, f) => ({ c: [x + (o.out || 0) * (1 - t) * w, y * t, z + f], x: [a, 0, 0], y: [0, (o.slope ?? .16) * b * (t > .3 ? -1 : 0), b] }), c = rgb(col); return this.mesh(skin([S(0, w * .98, len * 1.02, len * .22), S(.12, w * 1.03, len * 1.05, len * .2), S(.6, w * .92, len * .88, len * .08), S(1, w * .8, len * .72, -len * .02), S(1.12, w * .66, len * .58, -len * .05)], { nu: 7, nv: 12, color: t => c.map(v => v * (.8 + .35 * t)) }), col, part, { gl: .35, ...o }); }
  solid(sec, col, part, o = {}) { return this.mesh(skin(sec, o), col, part, o); }

  // ---- SubD cage. rows = [along, top, bottom, half-width, fullness above, fullness below]; fr maps (along, up, side) to the world
  cage(rows, fr, col, part = 0, k = .05, o = {}) {
    const n = rows.length, K = [], bs = t => { const a = 1 - t, b = t * t, c = b * t; return [a * a * a / 6, (3 * c - 6 * b + 4) / 6, (-3 * c + 3 * b + 3 * t + 1) / 6, c / 6]; };
    const ring = rows.map(([a, t, b, w, ft = 1, fb = 1]) => { const h = (t - b) / 2, d = 1 / Math.sqrt(.5 / (h * h) + .5 / (w * w)); return { c: fr(a, (t + b) / 2, 0), r: [h, d * ft, w, d * fb, h] }; });
    const G = i => ring[i < 0 ? 0 : i >= n ? n - 1 : i], M = 5; // phantom rings mirror the ends so the surface reaches them
    const val = (i, f) => { if (i < 0) { const a = f(G(0)), b = f(G(1)); return a.map((v, q) => 2 * v - b[q]); } if (i >= n) { const a = f(G(n - 1)), b = f(G(n - 2)); return a.map((v, q) => 2 * v - b[q]); } return f(G(i)); };
    for (let i = 0; i < n - 1; i++) for (let m = 0; m < M + (i === n - 2 ? 1 : 0); m++) { const w = bs(m / M), mix = f => { const o = []; for (let q = 0; q < 4; q++) val(i - 1 + q, f).forEach((v, x) => { o[x] = (o[x] || 0) + v * w[q]; }); return o; }; K.push({ c: mix(g => g.c), r: mix(g => g.r).map(v => max(v, .002)) }); }
    const O = fr(0, 0, 0), up = fr(0, 1, 0).map((v, i) => v - O[i]), sd = fr(0, 0, 1).map((v, i) => v - O[i]), N = K.length, X = new Float32Array(N * 8); let R = 0; const lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9];
    K.forEach((q, i) => { X.set([...q.c, ...q.r], i * 8); const m = max(...q.r); R = max(R, m); for (let a = 0; a < 3; a++) { lo[a] = min(lo[a], q.c[a] - m); hi[a] = max(hi[a], q.c[a] + m); } });
    return this.put({ t: 3, a: [0, 0, 0], X, N, up, sd, lo, hi, e: o.end || [.9, .9], R, mid: lo.map((v, i) => (v + hi[i]) / 2), rad: hypot(...lo.map((v, i) => hi[i] - v)) / 2 }, col, part, k);
  }
  // eyeball with a dark rim, an iris and a pupil, looking along dir
  eye(p, r, dir, iris = '#3a2415', part = 5, o = {}) {
    const rows = [0, .2, .4, .44, .7, .92, 1, 1.5, 2.2], N = 12, z = new THREE.Vector3(...dir).normalize(), x = new THREE.Vector3(0, 1, 0).cross(z).normalize(), y = z.clone().cross(x), P = [], Nn = [], K = [], I = [], ir = rgb(iris), pu = rgb('#050403'), ri = rgb(o.white || '#1a100a'), sl = o.slit || 1, hx = -.34, hy = .4;
    rows.forEach((a0, i) => { const a = i < 6 ? a0 * (o.k || 1) : a0; for (let j = 0; j < N; j++) { const b = j / N * 6.2832, s = sin(a) * (i > 0 && i < 4 ? (abs(cos(b)) * sl + abs(sin(b))) / (abs(cos(b)) + abs(sin(b))) : 1), v = new THREE.Vector3().addScaledVector(x, cos(b) * s).addScaledVector(y, sin(b) * s).addScaledVector(z, sqrt(max(0, 1 - s * s)) * (a > 1.571 ? -1 : 1)).normalize(); P.push(p[0] + v.x * r, p[1] + v.y * r, p[2] + v.z * r); Nn.push(v.x, v.y, v.z); K.push(...(i < 3 ? pu : i < 6 ? ir.map(c => c * (i === 5 ? .55 : i === 3 ? 1.5 : 1)) : ri)); if (i) { const A = (i - 1) * N + j, B = (i - 1) * N + (j + 1) % N, D = i * N + j, E = i * N + (j + 1) % N; I.push(A, D, E, A, E, B); } } });
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); g.setAttribute('normal', new THREE.Float32BufferAttribute(Nn, 3)); g.setAttribute('color', new THREE.Float32BufferAttribute(K, 3)); g.setIndex(I); this.mesh(g, iris, part, { gl: 1, ...o });
    const h = new THREE.Vector3().addScaledVector(x, hx * -dir[0] / (abs(dir[0]) || 1)).addScaledVector(y, hy).addScaledVector(z, .87).normalize(); return this.mesh(new THREE.SphereGeometry(r * .17, 6, 4).translate(p[0] + h.x * r * .93, p[1] + h.y * r * .93, p[2] + h.z * r * .93), '#ffffff', part, { gl: 1, ...o });
  }
  // one feather: a thin, slightly cupped blade from a, along dir, lying in the plane whose normal is up
  blade(a, dir, up, len, w, c1, c2, part, o = {}) {
    const d = new THREE.Vector3(...dir).normalize(), u = new THREE.Vector3(...up).normalize(), s = new THREE.Vector3().crossVectors(d, u).normalize(), n = new THREE.Vector3().crossVectors(s, d).normalize(), R = o.rows || 5, P = [], N = [], K = [], I = [], A = rgb(c1), B = rgb(c2 || c1), t0 = o.t ?? w * .09, bar = o.bar ? rgb(o.bar) : null;
    for (const f of [1, -1]) for (let i = 0; i <= R; i++) { const t = i / R, ww = w * (o.shape === 1 ? sin(min(1, t * 1.12 + .12) * 2.75) : Math.pow(sin(min(1, t * .86 + .16) * 3.0), .6)) * .5, dr = (o.droop || 0) * t * t * len, m = sm((t - (o.at ?? .5)) / .3); for (const e of [-1, 0, 1]) { const q = new THREE.Vector3(...a).addScaledVector(d, t * len).addScaledVector(s, e * ww).addScaledVector(n, f * (t0 * (e ? .1 : 1) * (1 - t * .8)) - abs(e) * w * .06 - dr); P.push(q.x, q.y, q.z); const nn = n.clone().multiplyScalar(f).addScaledVector(s, e * .35 * f); nn.normalize(); N.push(nn.x, nn.y, nn.z); const c = bar && i % 2 ? bar : A.map((v, x) => v + (B[x] - v) * m); K.push(...c.map(v => v * (e ? 1 : .72) * (f > 0 ? 1 : .8))); } }
    const V = (R + 1) * 3; for (let f = 0; f < 2; f++) for (let i = 0; i < R; i++) for (let e = 0; e < 2; e++) { const q = f * V + i * 3 + e; if (f) I.push(q, q + 1, q + 4, q, q + 4, q + 3); else I.push(q, q + 4, q + 1, q, q + 3, q + 4); }
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); g.setAttribute('normal', new THREE.Float32BufferAttribute(N, 3)); g.setAttribute('color', new THREE.Float32BufferAttribute(K, 3)); g.setIndex(I); return this.mesh(g, c1, part, { gl: .12, ...o });
  }

  // ---- the field
  dist(s, x, y, z) {
    if (s.t === 3) { // nearest station on the spine, then the limit ring there
      const far = hypot(x - s.mid[0], y - s.mid[1], z - s.mid[2]) - s.rad; if (far > .25 * s.rad + .05) return far + s.rad * .1;
      const X = s.X, N = s.N; let bi = 0, bh = 0, bd = 1e9; for (let i = 0; i < N - 1; i++) { const q = i * 8, dx = X[q + 8] - X[q], dy = X[q + 9] - X[q + 1], dz = X[q + 10] - X[q + 2], ax = x - X[q], ay = y - X[q + 1], az = z - X[q + 2], h = cl((ax * dx + ay * dy + az * dz) / (dx * dx + dy * dy + dz * dz + 1e-12)), ex = ax - dx * h, ey = ay - dy * h, ez = az - dz * h, d = ex * ex + ey * ey + ez * ez; if (d < bd) { bd = d; bi = i; bh = h; } }
      const q = bi * 8, w = q + 8, g = 1 - bh, ex = x - X[q] * g - X[w] * bh, ey = y - X[q + 1] * g - X[w + 1] * bh, ez = z - X[q + 2] * g - X[w + 2] * bh, tx0 = X[w] - X[q], ty0 = X[w + 1] - X[q + 1], tz0 = X[w + 2] - X[q + 2], tl = hypot(tx0, ty0, tz0) || 1, ax = (ex * tx0 + ey * ty0 + ez * tz0) / tl;
      const rx = ex - ax * tx0 / tl, ry = ey - ax * ty0 / tl, rz = ez - ax * tz0 / tl, rad = hypot(rx, ry, rz), S = abs(ex * s.sd[0] + ey * s.sd[1] + ez * s.sd[2]), u2 = (rx * s.up[0] + ry * s.up[1] + rz * s.up[2]), th = atan2(S, u2) / .7853982, i0 = min(3, th | 0), t = th - i0, a1 = 1 - t, t2 = t * t, t3 = t2 * t, b0 = a1 * a1 * a1 / 6, b1 = (3 * t3 - 6 * t2 + 4) / 6, b2 = (-3 * t3 + 3 * t2 + 3 * t + 1) / 6, b3 = t3 / 6, id = i => i < 0 ? -i : i > 4 ? 8 - i : i;
      const Rr = i => X[q + 3 + id(i)] * g + X[w + 3 + id(i)] * bh, r = Rr(i0 - 1) * b0 + Rr(i0) * b1 + Rr(i0 + 1) * b2 + Rr(i0 + 2) * b3;
      if ((bi === 0 && bh === 0) || (bi === N - 2 && bh === 1)) { const e = s.e[bi === 0 && bh === 0 ? 0 : 1] * r; return (hypot(rad / r, ax / e) - 1) * min(r, e); } return (rad - r) * .92;
    }
    let px = x - s.a[0], py = y - s.a[1], pz = z - s.a[2];
    if (s.t === 0) { const q = s.sq; if (q !== 1) px /= q; const dx = s.d[0] / q, h = cl((px * dx + py * s.d[1] + pz * s.d[2]) * (q === 1 ? s.l : 1 / max(1e-9, dx * dx + s.d[1] ** 2 + s.d[2] ** 2))), ex = px - dx * h, ey = py - s.d[1] * h, ez = pz - s.d[2] * h; return (sqrt(ex * ex + ey * ey + ez * ez) - (s.r1 + (s.r2 - s.r1) * h)) * (q < 1 ? .5 + .5 * q : 1); }
    if (s.t === 2) { const pr = s.prof, n = pr.length - 1; let i = 0; while (i < n - 1 && py < pr[i + 1][0]) i++; const t = sm((pr[i][0] - py) / (pr[i][0] - pr[i + 1][0])), r = pr[i][1] + (pr[i + 1][1] - pr[i][1]) * t, dn = cl((pr[0][0] - py) / (pr[0][0] - pr[n][0])), a = atan2(px, pz), f = cos(a * s.folds + s.ph + sin(a * 2 + s.ph) * .9 + dn * .7) * .62 + cos(a * (s.folds * 1.7 | 0) + 1.3 + s.ph) * .38, R = r * (1 + s.amp * dn * (f - .25)); return max((hypot(px, pz / s.sz) - R) * .72, py - pr[0][0], pr[n][0] - py + (cos(a * s.folds + s.ph) * .012)); }
    if (s.m) { const m = s.m, a = m[0] * px + m[1] * py + m[2] * pz, b = m[3] * px + m[4] * py + m[5] * pz; pz = m[6] * px + m[7] * py + m[8] * pz; px = a; py = b; }
    const r = s.r, ax = px / r[0], ay = py / r[1], az = pz / r[2], k0 = sqrt(ax * ax + ay * ay + az * az), bx = ax / r[0], by = ay / r[1], bz = az / r[2], k1 = sqrt(bx * bx + by * by + bz * bz); return k1 < 1e-9 ? -s.mr : k0 * (k0 - 1) / k1;
  }
  f(L, x, y, z) {
    let d = 1e3; const n = L.length; for (let i = 0; i < n; i++) { const s = L[i]; if (s.mode) continue; const e = this.dist(s, x, y, z), k = s.k; if (e - d > k) continue; if (d - e > k) { d = e; continue; } const h = .5 + .5 * (d - e) / k; d = d + (e - d) * h - k * h * (1 - h); }
    if (L.sub) for (let i = 0; i < n; i++) { const s = L[i]; if (s.mode !== 1) continue; const e = -this.dist(s, x, y, z), k = s.k; if (d - e > k) continue; if (e - d > k) { d = e; continue; } const h = .5 - .5 * (d - e) / k; d = d + (e - d) * h + k * h * (1 - h); }
    if (this.disp) d -= this.disp(x, y, z); return this.floor ? max(d, .002 - y) : d;
  }
  cull(L, x, y, z, R) { // only the shapes that can matter within R of this point
    let m = 1e9; const D = L.map(s => { const d = this.dist(s, x, y, z); if (!s.mode && d < m) m = d; return d; }), o = L.filter((s, i) => s.mode ? D[i] < R * 2.4 + s.k + .02 : D[i] < m + R * 2.8 + s.k * 1.5 + .01); o.sub = o.some(s => s.mode === 1); return o;
  }
  bounds(L) { const lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9], g = (i, a, b) => { lo[i] = min(lo[i], a); hi[i] = max(hi[i], b); }; for (const s of L) if (!s.mode) for (let i = 0; i < 3; i++) { if (s.t === 3) g(i, s.lo[i], s.hi[i]); else if (s.t === 1) { const r = s.m ? hypot(s.m[i] * s.r[0], s.m[3 + i] * s.r[1], s.m[6 + i] * s.r[2]) : s.r[i]; g(i, s.a[i] - r, s.a[i] + r); } else if (s.t === 2) i === 1 ? g(1, s.a[1] + s.prof.at(-1)[0], s.a[1] + s.prof[0][0]) : g(i, s.a[i] - s.R, s.a[i] + s.R); else { const q = i ? 1 : s.sq; g(i, min(s.a[i] - s.r1 * q, s.b[i] - s.r2 * q), max(s.a[i] + s.r1 * q, s.b[i] + s.r2 * q)); } } return [lo, hi]; }

  raw(cells = 60, fine = false) { // plain arrays: soft surface first, then hard parts from index `hs`
    const out = { p: [], n: [], c: [], a: [], f: [], i: [] }, groups = {}; for (const s of this.P) if (!s.mode) (groups[s.vis + s.ly * 100] = groups[s.vis + s.ly * 100] || []).push(s);
    for (const g in groups) { for (const s of this.P) if (s.mode && s.ly === (g / 100 | 0) && (s.vis === g % 100 || !s.vis)) groups[g].push(s); groups[g].sub = groups[g].some(s => s.mode === 1); }
    for (const g in groups) this.net(groups[g], g % 100, cells, out, fine); out.hs = out.i.length; out.hv = out.p.length / 3;
    for (const h of this.hard) { const b = out.p.length / 3, P = h.g.attributes.position, N = h.g.attributes.normal, K = h.g.attributes.color, c = rgb(h.col), I = h.g.index; for (let i = 0; i < P.count; i++) { const x = P.getX(i), y = P.getY(i), z = P.getZ(i); out.p.push(x, y, z); out.n.push(N.getX(i), N.getY(i), N.getZ(i)); if (K) out.c.push(K.getX(i), K.getY(i), K.getZ(i)); else out.c.push(...c); out.a.push(h.part, h.w === 1 ? this.w(h.part, x, y, z) : h.w, h.vis, 1); out.f.push(0, h.gl); } if (I) for (let i = 0; i < I.count; i++) out.i.push(b + I.getX(i)); else for (let i = 0; i < P.count; i++) out.i.push(b + i); }
    return out;
  }
  // compact buffers shared by the baked file and the in-browser fallback
  static pack(o) { const n = o.p.length / 3, q = { p: new Float32Array(o.p), n: new Int8Array(n * 4), c: new Uint8Array(n * 4), a: new Uint8Array(n * 4), f: new Uint8Array(n * 4) }; for (let i = 0; i < n; i++) { for (let a = 0; a < 3; a++) { q.n[i * 4 + a] = Math.round(o.n[i * 3 + a] * 127); q.c[i * 4 + a] = Math.round(sqrt(cl(o.c[i * 3 + a])) * 255); } q.c[i * 4 + 3] = 255; q.a.set([o.a[i * 4], Math.round(o.a[i * 4 + 1] * 255), o.a[i * 4 + 2], o.a[i * 4 + 3]], i * 4); q.f.set([min(255, Math.round(o.f[i * 2] * 2000)), Math.round(cl(o.f[i * 2 + 1]) * 255)], i * 4); } return q; }
  build(cells) { const o = this.raw(cells); return { ...Sculpt.pack(o), idx: [o.i], piv: this.piv }; }
  w(part, x, y, z) { // skin weight for this part at this point
    const q = this.piv[part]; if (!q) return 0;
    if (part >= 1 && part <= 4) return sm((q.p[1] - y) / (q.len * .3)); if (part === 7 || part === 8) return sm((abs(x) - abs(q.p[0])) / (q.len * .16));
    return sm(hypot(x - q.p[0], y - q.p[1], z - q.p[2]) / q.len);
  }
  net(L, vis, cells, out, fine) {
    const [lo, hi] = this.bounds(L), full = max(hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2]); if (this.clip) for (let i = 0; i < 3; i++) { lo[i] = max(lo[i], this.clip[0][i]); hi[i] = min(hi[i], this.clip[1][i]); } // clip: mesh one region at its own resolution
    const ext = this.clip ? max(hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2]) : full, h = ext / cells, B = 4, pad = 2 * h, n = [0, 1, 2].map(i => (Math.ceil((hi[i] - lo[i] + pad * 2) / h / B)) * B), o = lo.map((v, i) => v - (n[i] * h - (hi[i] - v)) / 2), S = n.map(v => v + 1);
    const val = new Float32Array(S[0] * S[1] * S[2]).fill(9), at = (i, j, k) => (k * S[1] + j) * S[0] + i, R = h * B * .87, seen = new Uint8Array(val.length), nb = n.map(v => v / B), BL = new Array(nb[0] * nb[1] * nb[2]);
    for (let k = 0; k < n[2]; k += B) for (let j = 0; j < n[1]; j += B) for (let i = 0; i < n[0]; i += B) {
      const x = o[0] + (i + B / 2) * h, y = o[1] + (j + B / 2) * h, z = o[2] + (k + B / 2) * h, Q = this.cull(L, x, y, z, R), d = this.f(Q, x, y, z); BL[((k / B) * nb[1] + j / B) * nb[0] + i / B] = Q;
      if (abs(d) > R * 1.7 + .012 * full) { if (d < 0) for (let c = k; c <= k + B; c++) for (let b = j; b <= j + B; b++) for (let a = i; a <= i + B; a++) { const q = at(a, b, c); if (!seen[q]) val[q] = -1; } continue; }
      for (let c = k; c <= k + B; c++) for (let b = j; b <= j + B; b++) for (let a = i; a <= i + B; a++) { const q = at(a, b, c); if (!seen[q]) { seen[q] = 1; val[q] = this.f(Q, o[0] + a * h, o[1] + b * h, o[2] + c * h); } }
    }
    const vid = new Int32Array(val.length).fill(-1), e = h * .3, aoL = vis ? this.P : this.P.filter(s => !s.vis), sh = 1 / this.soft; let cnt = out.p.length / 3;
    const E = [[0, 0, 0, 1, 0, 0], [0, 1, 0, 1, 1, 0], [0, 0, 1, 1, 0, 1], [0, 1, 1, 1, 1, 1], [0, 0, 0, 0, 1, 0], [1, 0, 0, 1, 1, 0], [0, 0, 1, 0, 1, 1], [1, 0, 1, 1, 1, 1], [0, 0, 0, 0, 0, 1], [1, 0, 0, 1, 0, 1], [0, 1, 0, 0, 1, 1], [1, 1, 0, 1, 1, 1]];
    for (let k = 0; k < n[2]; k++) for (let j = 0; j < n[1]; j++) for (let i = 0; i < n[0]; i++) {
      let neg = 0; for (let q = 0; q < 8; q++) if (val[at(i + (q & 1), j + ((q >> 1) & 1), k + (q >> 2))] < 0) neg++; if (neg === 0 || neg === 8) continue;
      let sx = 0, sy = 0, sz = 0, m = 0; for (const q of E) { const a = val[at(i + q[0], j + q[1], k + q[2])], b = val[at(i + q[3], j + q[4], k + q[5])]; if ((a < 0) !== (b < 0)) { const t = a / (a - b); sx += q[0] + (q[3] - q[0]) * t; sy += q[1] + (q[4] - q[1]) * t; sz += q[2] + (q[5] - q[2]) * t; m++; } }
      let x = o[0] + (i + sx / m) * h, y = o[1] + (j + sy / m) * h, z = o[2] + (k + sz / m) * h, gx = 0, gy = 0, gz = 0; const Q = BL[((k >> 2) * nb[1] + (j >> 2)) * nb[0] + (i >> 2)];
      for (let it = 0; it < 2; it++) { const a = this.f(Q, x + e, y - e, z - e), b = this.f(Q, x - e, y - e, z + e), c = this.f(Q, x - e, y + e, z - e), d = this.f(Q, x + e, y + e, z + e); gx = a - b - c + d; gy = -a - b + c + d; gz = -a + b - c + d; const l = hypot(gx, gy, gz) || 1, gm = max(.3, l / (4 * e)); gx /= l; gy /= l; gz /= l; if (!it) { const D = cl((a + b + c + d) / 4 / gm, -h * .6, h * .6); x -= gx * D; y -= gy * D; z -= gz * D; } }
      let mn = 1e9, part = 0; const ds = Q.map(s => { const d = this.dist(s, x, y, z); if (!s.mode && d < mn) { mn = d; part = s.part; } return d; });
      let W = 0, r = 0, g = 0, b = 0, fu = 0, gl = 0; Q.forEach((s, q) => { if (s.mode) return; const w = exp(-(ds[q] - mn) * sh); if (w > .004) { W += w; r += s.c[0] * w; g += s.c[1] * w; b += s.c[2] * w; fu += s.fur * w; gl += s.gl * w; } }); r /= W; g /= W; b /= W; fu /= W; gl /= W;
      Q.forEach((s, q) => { if (!s.mode) return; const t = s.mode === 1 ? cl(1.35 - abs(ds[q]) / min(h * .8 + .003, s.k * .8 + .0016)) : sm(.5 - ds[q] / (2 * max(.002, s.k))); if (t <= 0) return; r += (s.c[0] - r) * t; g += (s.c[1] - g) * t; b += (s.c[2] - b) * t; fu += (s.fur - fu) * t; gl += (s.gl - gl) * t; });
      let ao; if (fine) { const M = this.cull(aoL, x, y, z, full * .09); ao = 0; let wt = 0; for (const [q, w] of [[.012, .3], [.03, .35], [.075, .35]]) { const t = q * full; ao += w * cl(this.f(M, x + gx * t, y + gy * t, z + gz * t) / t); wt += w; } ao = ao / wt; const t = min(full * .011, h * 5), ax = abs(gy) < .9 ? [gz, 0, -gx] : [0, -gz, gy], al = hypot(...ax) || 1, u = ax.map(v => v / al), v = [gy * u[2] - gz * u[1], gz * u[0] - gx * u[2], gx * u[1] - gy * u[0]]; let cv = 0; for (const [d, q] of [[u, 1], [u, -1], [v, 1], [v, -1]]) cv += this.f(M, x + d[0] * q * t, y + d[1] * q * t, z + d[2] * q * t); ao = (.42 + .58 * ao) * (1 + cl(cv / t * .55, -.3, .16)); }
      else ao = .55 + .45 * cl(.5 + this.f(Q, x + gx * h * 2, y + gy * h * 2, z + gz * h * 2) / (h * 4));
      if (this.band && !part && !vis && y > this.band.y[0] && y < this.band.y[1]) [r, g, b] = rgb(this.band.c);
      vid[at(i, j, k)] = cnt++; out.p.push(x, y, z); out.n.push(gx, gy, gz); out.c.push(r * ao, g * ao, b * ao); out.a.push(part, this.w(part, x, y, z), vis, 0); out.f.push(fu, gl);
    }
    const quad = (a, b, c, d, f) => { if (a < 0 || b < 0 || c < 0 || d < 0) return; if (f) out.i.push(a, b, c, a, c, d); else out.i.push(a, c, b, a, d, c); };
    for (let k = 1; k < n[2]; k++) for (let j = 1; j < n[1]; j++) for (let i = 1; i < n[0]; i++) { const a = val[at(i, j, k)] < 0; if (a !== (val[at(i + 1, j, k)] < 0)) quad(vid[at(i, j - 1, k - 1)], vid[at(i, j, k - 1)], vid[at(i, j, k)], vid[at(i, j - 1, k)], a); if (a !== (val[at(i, j + 1, k)] < 0)) quad(vid[at(i - 1, j, k - 1)], vid[at(i - 1, j, k)], vid[at(i, j, k)], vid[at(i, j, k - 1)], a); if (a !== (val[at(i, j, k + 1)] < 0)) quad(vid[at(i - 1, j - 1, k)], vid[at(i, j - 1, k)], vid[at(i, j, k)], vid[at(i - 1, j, k)], a); }
  }
}
