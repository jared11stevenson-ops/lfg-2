// Capsule and ray queries against oriented boxes, cylinders and spheres in a uniform grid.
import { quat, sub, add, mul, mad, dot, len, clamp, norm } from './math.js';
const G = 5;
export class Physics {
  constructor(cols) { this.grid = new Map(); this.all = []; cols.forEach(c => this.add(c)); this.stamp = 0; }
  add(c) {
    c.iq = quat.conj(c.q); const ax = [[1, 0, 0], [0, 1, 0], [0, 0, 1]].map(a => quat.rot(c.q, a)), h = c.type === 2 ? [c.h[0], c.h[0], c.h[0]] : c.h; c.ext = [0, 1, 2].map(i => c.type === 2 ? c.h[0] : Math.abs(ax[0][i]) * h[0] + Math.abs(ax[1][i]) * h[1] + Math.abs(ax[2][i]) * h[2]); c.st = 0; c.keys = [];
    for (let x = Math.floor((c.c[0] - c.ext[0]) / G); x <= Math.floor((c.c[0] + c.ext[0]) / G); x++) for (let z = Math.floor((c.c[2] - c.ext[2]) / G); z <= Math.floor((c.c[2] + c.ext[2]) / G); z++) { const k = x * 4096 + z; c.keys.push(k); let l = this.grid.get(k); if (!l) this.grid.set(k, l = []); l.push(c); } this.all.push(c); return c;
  }
  remove(c) { for (const k of c.keys || []) { const l = this.grid.get(k), i = l.indexOf(c); if (i >= 0) l.splice(i, 1); } const i = this.all.indexOf(c); if (i >= 0) this.all.splice(i, 1); }
  near(x, z, r) { const s = ++this.stamp, o = []; for (let i = Math.floor((x - r) / G); i <= Math.floor((x + r) / G); i++) for (let j = Math.floor((z - r) / G); j <= Math.floor((z + r) / G); j++) { const l = this.grid.get(i * 4096 + j); if (l) for (const c of l) if (c.st !== s && !c.off) { c.st = s; o.push(c); } } return o; }
  // Closest point on collider c to p (world), returned with distance; inside gives negative distance and an exit normal.
  closest(c, p) {
    const l = quat.rot(c.iq, sub(p, c.c)), h = c.h; let q, n, d;
    if (c.type === 0) { q = [clamp(l[0], -h[0], h[0]), clamp(l[1], -h[1], h[1]), clamp(l[2], -h[2], h[2])]; const v = sub(l, q); d = len(v); if (d > 1e-6) n = mul(v, 1 / d); else { let b = 1e9, a = 0; for (let i = 0; i < 3; i++) { const e = h[i] - Math.abs(l[i]); if (e < b) { b = e; a = i; } } n = [0, 0, 0]; n[a] = Math.sign(l[a]) || 1; d = -b; } }
    else if (c.type === 1) { const r = Math.hypot(l[0], l[2]), s = r > 1e-6 ? 1 / r : 0, er = r - h[0], ey = Math.abs(l[1]) - h[1]; if (er <= 0 && ey <= 0) { if (er > ey) { n = [l[0] * s, 0, l[2] * s]; d = er; } else { n = [0, Math.sign(l[1]) || 1, 0]; d = ey; } } else { q = [l[0] * (er > 0 ? h[0] * s : 1), clamp(l[1], -h[1], h[1]), l[2] * (er > 0 ? h[0] * s : 1)]; const v = sub(l, q); d = len(v); n = d > 1e-6 ? mul(v, 1 / d) : [0, 1, 0]; } }
    else { d = len(l); n = d > 1e-6 ? mul(l, 1 / d) : [0, 1, 0]; d -= h[0]; }
    return [d, quat.rot(c.q, n)];
  }
  ground(x, y, z, up = .55, down = 1.2) { const h = this.ray([x, y + up, z], [0, -1, 0], up + down); return h ? h.p[1] : null; }
  // Move a capsule (feet at pos). Returns ground contact and wall normal.
  move(pos, r, ht, d, o = {}) {
    const steps = Math.max(1, Math.ceil(Math.hypot(d[0], d[1], d[2]) / (r * .8))), res = { wall: null, ground: false, hit: null }; const sy = o.step ?? .42; let p = pos;
    for (let s = 0; s < steps; s++) {
      p = [p[0] + d[0] / steps, p[1] + d[1] / steps, p[2] + d[2] / steps]; const cs = this.near(p[0], p[2], r + 1);
      for (let it = 0; it < 3; it++) { let any = false; for (const c of cs) { if (p[1] > c.c[1] + c.ext[1] + .1 || p[1] + ht < c.c[1] - c.ext[1] - .1) continue; if (c.only && !o[c.only]) continue; for (const yy of [sy + r * .5, ht * .55, ht - r]) { const [e, n] = this.closest(c, [p[0], p[1] + yy, p[2]]); if (e < r && Math.abs(n[1]) < .72) { const l = Math.hypot(n[0], n[2]) || 1, k = (r - e); p = [p[0] + n[0] / l * k, p[1], p[2] + n[2] / l * k]; res.wall = [n[0] / l, 0, n[2] / l]; res.hit = c; any = true; } else if (e < r && n[1] < -.72 && yy > ht * .6 && d[1] > 0) { p[1] -= r - e; res.ceil = true; } } } if (!any) break; }
    }
    if (!o.fly) { const drop = o.airborne ? 0 : .5, cs = this.near(p[0], p[2], r); let best = -1e9, bc = null; for (const [ox, oz] of [[0, 0], [r * .6, 0], [-r * .6, 0], [0, r * .6], [0, -r * .6]]) { const h = this.ray([p[0] + ox, p[1] + sy + .25, p[2] + oz], [0, -1, 0], sy + .3 + drop + Math.max(0, -d[1]), cs); if (h && h.p[1] > best && h.p[1] <= p[1] + sy + .02 && h.n[1] > .5) { best = h.p[1]; bc = h.c; } } if (best > -1e8 && (d[1] <= 0.001) && best >= p[1] - drop - Math.max(0, -d[1])) { p[1] = best; res.ground = true; res.floor = bc; } }
    res.p = p; return res;
  }
  ray(o, d, max, list) {
    let best = null, bt = max; const test = c => {
      if (c.noRay) return; const lo = quat.rot(c.iq, sub(o, c.c)), ld = quat.rot(c.iq, d), h = c.h; let t0 = 0, t1 = bt, na = 0, ns = 0;
      if (c.type === 0) { for (let i = 0; i < 3; i++) { if (Math.abs(ld[i]) < 1e-8) { if (Math.abs(lo[i]) > h[i]) return; continue; } let a = (-h[i] - lo[i]) / ld[i], b = (h[i] - lo[i]) / ld[i], s = -1; if (a > b) { [a, b] = [b, a]; s = 1; } if (a > t0) { t0 = a; na = i; ns = s; } if (b < t1) t1 = b; if (t0 > t1) return; } if (ns === 0) return; if (t0 < bt) { const n = [0, 0, 0]; n[na] = ns; bt = t0; best = { t: t0, n: quat.rot(c.q, n), c }; } }
      else if (c.type === 1) { const a = ld[0] * ld[0] + ld[2] * ld[2], b = lo[0] * ld[0] + lo[2] * ld[2], k = lo[0] * lo[0] + lo[2] * lo[2] - h[0] * h[0]; const D = b * b - a * k; if (a > 1e-8 && D >= 0) { const t = (-b - Math.sqrt(D)) / a, y = lo[1] + ld[1] * t; if (t > 0 && t < bt && Math.abs(y) <= h[1]) { bt = t; const n = norm([lo[0] + ld[0] * t, 0, lo[2] + ld[2] * t]); best = { t, n: quat.rot(c.q, n), c }; } } if (Math.abs(ld[1]) > 1e-8) { const s = ld[1] > 0 ? -1 : 1, t = (s * h[1] - lo[1]) / ld[1], x = lo[0] + ld[0] * t, z = lo[2] + ld[2] * t; if (t > 0 && t < bt && x * x + z * z <= h[0] * h[0]) { bt = t; best = { t, n: quat.rot(c.q, [0, s, 0]), c }; } } }
      else { const b = dot(lo, ld), k = dot(lo, lo) - h[0] * h[0], D = b * b - k; if (D < 0) return; const t = -b - Math.sqrt(D); if (t > 0 && t < bt) { bt = t; best = { t, n: quat.rot(c.q, norm(mad(lo, ld, t))), c }; } }
    };
    if (list) list.forEach(test); else { // walk the grid along the ray
      const s = ++this.stamp, L = Math.hypot(d[0], d[2]) * max, n = Math.max(1, Math.ceil(L / (G * .45))); let lk = null; for (let i = 0; i <= n; i++) { const t = max * i / n; if (t > bt + G * 1.5) break; const x = Math.floor((o[0] + d[0] * t) / G), z = Math.floor((o[2] + d[2] * t) / G); for (const [a, b] of n > 1 ? [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]] : [[0, 0]]) { const k = (x + a) * 4096 + z + b; if (k === lk) continue; const l = this.grid.get(k); if (l) for (const c of l) if (c.st !== s && !c.off) { c.st = s; test(c); } } }
    }
    if (best) best.p = mad(o, d, best.t); return best;
  }
}
