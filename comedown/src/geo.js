// Mesh, collider and GI-proxy authoring. One call to box()/cyl()/etc can feed all three.
import { mat4, quat, v3, add, sub, mul, mad, norm, cross, dot, len, lerp, TAU, clamp } from './math.js';
import { MAT } from './materials.js';
import { uploadStatic } from './renderer.js';

// Material handle: layer, linear tint, emissive (0..32), wet mask, flag (1 metal, 2 thin sheet, 3 glazed, 4 cloth)
export const mt = (layer, c = [1, 1, 1], o = {}) => ({ L: typeof layer === 'string' ? MAT[layer] : layer, c, e: o.e || 0, w: o.w ?? 1, f: o.f || 0, a: o.a ?? 1, sway: o.sway || 0, rough: o.rough });
const qI = [0, 0, 0, 1];

export class Geo {
  constructor({ chunk = 26, dynamic = false } = {}) { this.chunk = chunk; this.dynamic = dynamic; this.parts = new Map(); this.stack = [{ t: [0, 0, 0], q: qI }]; this.col = []; this.gi = []; this.detail = false; this.solid = true; this.lights = []; this.tag = null; }
  get x() { return this.stack[this.stack.length - 1]; }
  push(t, yaw = 0, q = null) { const p = this.x, lq = q || quat.axis([0, 1, 0], yaw); this.stack.push({ t: add(p.t, quat.rot(p.q, t)), q: quat.mul(p.q, lq) }); return this; }
  pop() { this.stack.pop(); return this; }
  with(t, yaw, fn) { this.push(t, yaw); fn(this); return this.pop(); }
  det(fn) { const d = this.detail, s = this.solid; this.detail = true; this.solid = false; fn(this); this.detail = d; this.solid = s; return this; }
  world(p) { return add(this.x.t, quat.rot(this.x.q, p)); }
  part(p) { const k = this.dynamic ? 'd' : Math.floor(p[0] / this.chunk) + ',' + Math.floor(p[2] / this.chunk); let c = this.parts.get(k); if (!c) this.parts.set(k, c = { v: [], i: [[], []], mn: [1e9, 1e9, 1e9], mx: [-1e9, -1e9, -1e9], n: 0 }); return c; }
  // Raw triangle soup in current local space. verts: [{p,n,u}], idx
  emit(verts, idx, m, anchor) {
    const X = this.x, wa = this.world(anchor || verts[0].p), P = this.part(wa), base = P.n, e = Math.sqrt(clamp(m.e / 32)) * 0 + clamp(m.e / 32);
    const A = m.L === MAT.window ? m.a : m.sway ? m.sway : 1, cr = Math.round(clamp(m.c[0]) * 255), cg = Math.round(clamp(m.c[1]) * 255), cb = Math.round(clamp(m.c[2]) * 255), W = m.L === MAT.flat ? (m.rough ?? .7) : m.w;
    for (const v of verts) {
      const p = add(X.t, quat.rot(X.q, v.p)), n = quat.rot(X.q, v.n); for (let a = 0; a < 3; a++) { if (p[a] < P.mn[a]) P.mn[a] = p[a]; if (p[a] > P.mx[a]) P.mx[a] = p[a]; }
      P.v.push(p[0], p[1], p[2], n[0], n[1], n[2], v.u[0], v.u[1], cr, cg, cb, (v.a ?? A) * 255, m.L, e * 255, W * 255, m.f);
    }
    const I = P.i[this.detail ? 1 : 0]; for (const i of idx) I.push(base + i); P.n += verts.length;
  }
  proxy(type, c, h, q, m, solid = this.solid, gi = this.solid) {
    const X = this.x, wq = quat.mul(X.q, q), wc = this.world(c); if (solid) this.col.push({ type, c: wc, h: [...h], q: wq, tag: this.tag, soft: m?.L });
    if (gi) this.gi.push({ type, c: wc, h: [...h], q: wq, col: avgCol(m), e: m.L === MAT.window ? m.e * .3 : m.e });
  }
  box(c, h, m, { q = qI, bevel, solid, gi, faces = 63, uvo } = {}) {
    const mn = Math.min(...h), b = bevel === undefined ? (mn > .04 ? Math.min(.035, mn * .3) : 0) : bevel, V = [], I = [], wc = uvo || this.world(c);
    const ax = [[0, 1, 2], [1, 2, 0], [2, 0, 1]], P = p => add(c, quat.rot(q, p)), N = n => quat.rot(q, n);
    let bit = 0; const corner = {};
    for (const [a, u, v] of ax) for (const s of [1, -1]) {
      const on = faces >> bit++ & 1; if (!on) continue; const base = V.length, n = [0, 0, 0]; n[a] = s;
      for (const [su, sv] of [[-1, -1], [1, -1], [1, 1], [-1, 1]]) {
        const p = [0, 0, 0]; p[a] = s * h[a]; p[u] = su * (h[u] - b); p[v] = sv * (h[v] - b); const U = a === 1 ? [p[0] + wc[0], p[2] + wc[2]] : a === 0 ? [(p[2] + wc[2]) * s, p[1] + wc[1]] : [(p[0] + wc[0]) * s, p[1] + wc[1]];
        const sg = [0, 0, 0]; sg[a] = s; sg[u] = su; sg[v] = sv; corner[a + ':' + sg.join()] = V.length; V.push({ p: P(p), n: N(n), u: U });
      } I.push(...(s > 0 ? [0, 1, 2, 0, 2, 3] : [0, 2, 1, 0, 3, 2]).map(i => base + i));
    }
    if (b > 0 && faces === 63) { // chamfer strips reuse face normals, which reads as a rounded, light-catching edge
      for (const [a, u, v] of ax) for (const su of [1, -1]) for (const sv of [1, -1]) {
        const g = (f, k) => { const s = [0, 0, 0]; s[a] = k; s[u] = su; s[v] = sv; return corner[f + ':' + s.join()]; }; const A = g(u, -1), B = g(u, 1), C = g(v, 1), D = g(v, -1); I.push(...(su * sv > 0 ? [A, C, B, A, D, C] : [A, B, C, A, C, D]));
      }
      for (const x of [1, -1]) for (const y of [1, -1]) for (const z of [1, -1]) { const k = [x, y, z].join(), A = corner['0:' + k], B = corner['1:' + k], C = corner['2:' + k]; I.push(...(x * y * z > 0 ? [A, B, C] : [A, C, B])); }
    }
    this.emit(V, I, m, c); this.proxy(0, c, h, q, m, solid ?? this.solid, gi ?? solid ?? this.solid); return this;
  }
  // Axis-aligned convenience: min corner and size.
  slab(x, y, z, w, h, d, m, o) { return this.box([x + w / 2, y + h / 2, z + d / 2], [w / 2, h / 2, d / 2], m, o); }
  cyl(c, r, hh, m, { r2 = r, q = qI, seg = 14, caps = true, solid, gi, smooth = true } = {}) {
    const V = [], I = [], P = p => add(c, quat.rot(q, p)), N = n => quat.rot(q, n), sl = (r - r2) / (2 * hh), wc = this.world(c);
    for (let i = 0; i <= seg; i++) { const a = i / seg * TAU, x = Math.sin(a), z = Math.cos(a), n = norm([x, sl, z]); V.push({ p: P([x * r, -hh, z * r]), n: N(n), u: [a * r, -hh + wc[1]] }, { p: P([x * r2, hh, z * r2]), n: N(n), u: [a * r, hh + wc[1]] }); if (i < seg) { const b = i * 2; I.push(b, b + 2, b + 3, b, b + 3, b + 1); } }
    if (caps) for (const s of [1, -1]) { const R = s > 0 ? r2 : r; if (R < .005) continue; const b = V.length; V.push({ p: P([0, s * hh, 0]), n: N([0, s, 0]), u: [wc[0], wc[2]] }); for (let i = 0; i <= seg; i++) { const a = i / seg * TAU, x = Math.sin(a) * R, z = Math.cos(a) * R; V.push({ p: P([x, s * hh, z]), n: N([0, s, 0]), u: [x + wc[0], z + wc[2]] }); if (i < seg) I.push(...(s > 0 ? [b, b + 1 + i, b + 2 + i] : [b, b + 2 + i, b + 1 + i])); } }
    this.emit(V, I, m, c); this.proxy(1, c, [Math.max(r, r2), hh, Math.max(r, r2)], q, m, solid ?? this.solid, gi ?? solid ?? this.solid); return this;
  }
  // Cylinder between two points.
  rod(a, b, r, m, o = {}) { const d = sub(b, a), l = len(d); if (l < 1e-4) return this; return this.cyl(mad(a, d, .5), r, l / 2, m, { q: quat.between([0, 1, 0], d), seg: 8, caps: false, ...o }); }
  tube(pts, r, m, o = {}) { for (let i = 0; i < pts.length - 1; i++) { this.rod(pts[i], pts[i + 1], r, m, o); if (i && !o.noJoint) this.sphere(pts[i], r * 1.02, m, { seg: 6, solid: false }); } return this; }
  // Hanging cable.
  cable(a, b, sag, r, m, n = 8) { const p = []; for (let i = 0; i <= n; i++) { const t = i / n, q = [lerp(a[0], b[0], t), lerp(a[1], b[1], t) - Math.sin(t * Math.PI) * sag, lerp(a[2], b[2], t)]; p.push(q); } return this.tube(p, r, m, { seg: 5, noJoint: true, solid: false }); }
  sphere(c, r, m, { seg = 12, sc = [1, 1, 1], solid, gi } = {}) {
    const V = [], I = [], R = seg >> 1; for (let j = 0; j <= R; j++) for (let i = 0; i <= seg; i++) { const t = j / R * Math.PI, a = i / seg * TAU, n = [Math.sin(t) * Math.sin(a), Math.cos(t), Math.sin(t) * Math.cos(a)]; V.push({ p: [c[0] + n[0] * r * sc[0], c[1] + n[1] * r * sc[1], c[2] + n[2] * r * sc[2]], n: norm([n[0] / sc[0], n[1] / sc[1], n[2] / sc[2]]), u: [a * r, -t * r] }); if (j < R && i < seg) { const b = j * (seg + 1) + i; I.push(b, b + seg + 1, b + 1, b + 1, b + seg + 1, b + seg + 2); } }
    this.emit(V, I, m, c); this.proxy(2, c, [r * Math.max(...sc), r, r], qI, m, solid ?? this.solid, gi ?? solid ?? this.solid); return this;
  }
  // Stuffed shape: a superellipsoid. k 2 is an egg, 8 is nearly a box. slump presses the top in, pipe adds a welt round the seam.
  cushion(c, h, m, { q = qI, k = 4.5, n = 7, slump = 0, pipe = 0, solid = false, gi } = {}) {
    const V = [], I = [], A = [[0, 1, 2], [1, 2, 0], [2, 0, 1]], wc = this.world(c); for (const [a, u, v] of A) for (const s of [1, -1]) {
      const b = V.length; for (let j = 0; j <= n; j++) for (let i = 0; i <= n; i++) { const d = [0, 0, 0]; d[a] = s; d[u] = Math.tan((i / n * 2 - 1) * .7854); d[v] = Math.tan((j / n * 2 - 1) * .7854); const r = (Math.abs(d[0]) ** k + Math.abs(d[1]) ** k + Math.abs(d[2]) ** k) ** (-1 / k), e = d.map(x => x * r), p = e.map((x, o) => x * h[o]); let N = norm(e.map((x, o) => Math.sign(x) * Math.abs(x) ** (k - 1) / h[o])); if (slump && p[1] > 0) { const g = Math.max(0, 1 - e[0] * e[0] * 1.3 - e[2] * e[2] * 1.3); p[1] -= slump * g * e[1]; N = norm([N[0] - e[0] * slump * 2.4 / h[0] * e[1], N[1], N[2] - e[2] * slump * 2.4 / h[2] * e[1]]); } V.push({ p: add(c, quat.rot(q, p)), n: quat.rot(q, N), u: a === 1 ? [p[0] + wc[0], p[2] + wc[2]] : a === 0 ? [p[2] + wc[2], p[1] + wc[1]] : [p[0] + wc[0], p[1] + wc[1]] }); }
      for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) { const o = b + j * (n + 1) + i; I.push(...(s > 0 ? [o, o + 1, o + n + 2, o, o + n + 2, o + n + 1] : [o, o + n + 2, o + 1, o, o + n + 1, o + n + 2])); }
    } this.emit(V, I, m, c); if (pipe) { const P = []; for (let i = 0; i <= 28; i++) { const t = i / 28 * TAU, x = Math.cos(t), z = Math.sin(t), r = (Math.abs(x) ** k + Math.abs(z) ** k) ** (-1 / k); P.push(add(c, quat.rot(q, [x * r * h[0], 0, z * r * h[2]]))); } this.tube(P, pipe, m, { seg: 5, noJoint: true, solid: false }); } if (solid || gi) this.proxy(0, c, h, q, m, solid, gi ?? solid); return this;
  }
  // Smooth hose through the points.
  curve(pts, r, m, { n = 6, seg = 6 } = {}) { const P = [], g = i => pts[clamp(i, 0, pts.length - 1)]; for (let i = 0; i < pts.length - 1; i++) for (let k = 0; k < n; k++) { const t = k / n, a = g(i - 1), b = g(i), c = g(i + 1), d = g(i + 2); P.push([0, 1, 2].map(o => .5 * (2 * b[o] + (c[o] - a[o]) * t + (2 * a[o] - 5 * b[o] + 4 * c[o] - d[o]) * t * t + (3 * b[o] - a[o] - 3 * c[o] + d[o]) * t * t * t))); } P.push(pts[pts.length - 1]); return this.tube(P, r, m, { seg, noJoint: true, solid: false }); }
  // Hanging pleated cloth in the local XY plane, x centre, top y, width, drop.
  drape(x, y, z, w, d, m, { pleats = 6, depth = .035, tie = 0, seed = 0 } = {}) { const V = [], I = [], nx = pleats * 6, ny = 8, f = (i, j) => { const s = i / nx, t = j / ny, pin = tie ? 1 - tie * Math.sin(Math.min(1, t * 1.15) * Math.PI) * .6 : 1, a = s * pleats * TAU + seed + Math.sin(t * 2.3 + s * 5 + seed) * .7; return [x + (s - .5) * w * pin, y - t * d, z + Math.sin(a) * depth * (.35 + .65 * t)]; }; for (let j = 0; j <= ny; j++) for (let i = 0; i <= nx; i++) { const a = f(Math.max(0, i - 1), j), b = f(Math.min(nx, i + 1), j), c = f(i, Math.max(0, j - 1)), e = f(i, Math.min(ny, j + 1)); V.push({ p: f(i, j), n: norm(cross(sub(b, a), sub(c, e))), u: [i / nx * w * 1.6, j / ny * d] }); if (i < nx && j < ny) { const o = j * (nx + 1) + i; I.push(o, o + nx + 1, o + nx + 2, o, o + nx + 2, o + 1); } } this.emit(V, I, m, [x, y, z]); this.emit(V.map(v => ({ ...v, n: mul(v.n, -1) })), I.map((_, i) => I[i - i % 3 + [0, 2, 1][i % 3]]), m, [x, y, z]); return this; }
  // Surface of revolution. profile: [[radius, y], ...] bottom to top.
  lathe(c, prof, m, { seg = 14, solid = false, q = qI } = {}) {
    const V = [], I = [], P = p => add(c, quat.rot(q, p)), k = prof.length; for (let j = 0; j < k; j++) { const a = prof[Math.max(0, j - 1)], b = prof[Math.min(k - 1, j + 1)], t = norm([b[1] - a[1], -(b[0] - a[0]), 0]); for (let i = 0; i <= seg; i++) { const g = i / seg * TAU, x = Math.sin(g), z = Math.cos(g); V.push({ p: P([x * prof[j][0], prof[j][1], z * prof[j][0]]), n: quat.rot(q, [x * t[0], t[1], z * t[0]]), u: [g * Math.max(prof[j][0], .1), prof[j][1]] }); if (j < k - 1 && i < seg) { const o = j * (seg + 1) + i; I.push(o, o + 1, o + seg + 2, o, o + seg + 2, o + seg + 1); } } }
    this.emit(V, I, m, c); if (solid) { const r = Math.max(...prof.map(p => p[0])), y0 = prof[0][1], y1 = prof[k - 1][1]; this.proxy(1, add(c, [0, (y0 + y1) / 2, 0]), [r, (y1 - y0) / 2, r], q, m); } return this;
  }
  // Arbitrary quad, optionally two-sided, with a grid for cloth sag.
  sheet(a, b, c, d, m, { nx = 1, ny = 1, sag = 0, two = true, uv, sway } = {}) {
    const V = [], I = [], pt = (s, t) => { const p = [0, 1, 2].map(k => lerp(lerp(a[k], b[k], s), lerp(d[k], c[k], s), t)); p[1] -= sag * 4 * s * (1 - s) * (.4 + .6 * t); return p; }, W = len(sub(b, a)), H = len(sub(d, a)), S = nx + 1;
    for (let j = 0; j <= ny; j++) for (let i = 0; i <= nx; i++) { const s = i / nx, t = j / ny, e = .02, n = norm(cross(sub(pt(Math.min(1, s + e), t), pt(Math.max(0, s - e), t)), sub(pt(s, Math.min(1, t + e)), pt(s, Math.max(0, t - e))))); V.push({ p: pt(s, t), n, u: uv ? [lerp(uv[0], uv[2], s), lerp(uv[1], uv[3], t)] : [s * W, t * H], a: sway ? t : undefined }); if (j < ny && i < nx) { const o = j * S + i; I.push(o, o + 1, o + S + 1, o, o + S + 1, o + S); } }
    this.emit(V, I, m, a); if (two) this.emit(V.map(v => ({ ...v, n: mul(v.n, -1) })), I.map((_, i) => I[i - i % 3 + [0, 2, 1][i % 3]]), m, a); return this;
  }
  // Atlas decal facing +Z locally, size w x h, centre c. r = [u0,v0,u1,v1]
  decal(c, w, h, r, { tint = [1, 1, 1], e = 0, two = false, f = 0, q = qI } = {}) { const p = (x, y) => add(c, quat.rot(q, [x * w / 2, y * h / 2, 0])); return this.sheet(p(-1, -1), p(1, -1), p(1, 1), p(-1, 1), { L: MAT.atlas, c: tint, e, w: .6, f, a: 1 }, { two, uv: [r[0], r[3], r[2], r[1]] }); }
  // Vertical arch opening in a wall: extruded ring segment.
  arch(c, r, thick, depth, m, { seg = 10, a0 = 0, a1 = Math.PI } = {}) { const V = [], I = []; const add4 = (P, n) => { const b = V.length; P.forEach(p => V.push({ p: add(c, p), n, u: [p[0] + p[2], p[1]] })); I.push(b, b + 1, b + 2, b, b + 2, b + 3); }; for (let i = 0; i < seg; i++) { const A = lerp(a0, a1, i / seg), B = lerp(a0, a1, (i + 1) / seg), p = (a, R, z) => [Math.cos(a) * R, Math.sin(a) * R, z], M = (A + B) / 2, o = r + thick, z = depth / 2; add4([p(A, r, z), p(A, o, z), p(B, o, z), p(B, r, z)], [0, 0, 1]); add4([p(B, r, -z), p(B, o, -z), p(A, o, -z), p(A, r, -z)], [0, 0, -1]); add4([p(A, o, z), p(A, o, -z), p(B, o, -z), p(B, o, z)], [Math.cos(M), Math.sin(M), 0]); add4([p(A, r, -z), p(A, r, z), p(B, r, z), p(B, r, -z)], [-Math.cos(M), -Math.sin(M), 0]); } this.emit(V, I, m, c); return this; }
  light(p, col, r, o = {}) { const l = { pos: this.world(p), col, r, ...o }; if (o.dir) l.dir = quat.rot(this.x.q, o.dir); this.lights.push(l); return l; }

  // Split at 4M indices is unnecessary; one buffer per world.
  finish() {
    let nv = 0, ni = 0; const ps = [...this.parts.values()]; for (const p of ps) { nv += p.n; ni += p.i[0].length + p.i[1].length; }
    const B = new ArrayBuffer(nv * 32), f = new Float32Array(B), b = new Int8Array(B), u = new Uint8Array(B), I = nv < 65536 ? new Uint16Array(ni) : new Uint32Array(ni), chunks = []; let vo = 0, io = 0;
    for (const p of ps) {
      const v = p.v; for (let k = 0; k < p.n; k++) { const s = k * 16, o = (vo + k) * 32; f[o / 4] = v[s]; f[o / 4 + 1] = v[s + 1]; f[o / 4 + 2] = v[s + 2]; for (let a = 0; a < 3; a++) b[o + 12 + a] = Math.round(v[s + 3 + a] * 127); f[o / 4 + 4] = v[s + 6]; f[o / 4 + 5] = v[s + 7]; for (let a = 0; a < 8; a++) u[o + 24 + a] = v[s + 8 + a]; }
      const c = { mn: p.mn, mx: p.mx, o0: io, n0: p.i[0].length, o1: io + p.i[0].length, n1: p.i[1].length }; for (const L of p.i) for (let k = 0; k < L.length; k++) I[io++] = L[k] + vo; vo += p.n; chunks.push(c);
    }
    const mesh = uploadStatic(new Uint8Array(B), I); this.parts.clear(); return { ...mesh, chunks, verts: nv, tris: ni / 3 };
  }
  giPrims() { const o = new Float32Array(this.gi.length * 20); this.gi.forEach((g, i) => o.set(primRow(g), i * 20)); return o; }
}
export function primRow(g) { const m = mat4.trs([0, 0, 0], g.q); return [g.type, ...g.c, ...g.h, m[0], m[1], m[2], m[4], m[5], m[6], m[8], m[9], m[10], ...g.col.map(x => Math.sqrt(clamp(x))), g.e]; }
const BASE = { brick: [.3, .16, .12], concrete: [.26, .25, .23], corrugated: [.22, .16, .12], plate: [.2, .14, .11], cobble: [.2, .19, .18], asphalt: [.09, .09, .09], planks: [.28, .2, .14], plaster: [.42, .39, .34], paint: [.45, .45, .45], slate: [.15, .15, .16], bone: [.5, .43, .33], fungus: [.3, .22, .18], wallpaper: [.45, .41, .3], lino: [.27, .26, .21], fabric: [.4, .4, .4], soil: [.09, .08, .05], ashlar: [.27, .24, .21], tile: [.5, .47, .42], mesh: [.1, .1, .1], leather: [.25, .25, .25] };
const LN = Object.fromEntries(Object.entries(MAT).map(([k, v]) => [v, k]));
export function avgCol(m) { const b = BASE[LN[m.L]] || [.69, .69, .69]; return m.L === MAT.window ? (m.e > 0 ? [.7, .45, .22] : [.03, .03, .04]) : m.L === MAT.flat || m.L === MAT.water ? m.c : m.c.map((c, i) => clamp(c * b[i] * 1.45)); }
