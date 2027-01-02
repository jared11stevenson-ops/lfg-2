// Hair as ribbons. Each lock follows a guide that leaves the scalp, falls, and will not go through the head;
// the strands of a lock start apart and close up towards the tip, the way unwashed hair does.
import { B } from './sculpt.mjs';
import { add, sub, mad, norm, cross, dot, lerp, smooth, clamp, rng } from '../src/math.js';
const C = [0, .034, -.014], ER = [.0745, .083, .094], BH = B.head;
const fk = q => Math.hypot(q[0] / .056, (q[1] - .05) / .04, (q[2] - .045) / .036);
export const skull = q => Math.min((Math.hypot((q[0] - C[0]) / ER[0], (q[1] - C[1]) / ER[1], (q[2] - C[2]) / ER[2]) - 1) * .078, (fk(q) - 1) * .038 - .0045, Math.hypot(q[0] / 1.02, (q[1] + .045) * .55, q[2] + .012) - .052);
const grad = q => { const e = .002; return norm([skull([q[0] + e, q[1], q[2]]) - skull([q[0] - e, q[1], q[2]]), skull([q[0], q[1] + e, q[2]]) - skull([q[0], q[1] - e, q[2]]), skull([q[0], q[1], q[2] + e]) - skull([q[0], q[1], q[2] - e])]); };
export function strands(out, { O, hs, line, col, locks = 130, per = 8, seg = 4, seed = 1, len = .05, lift = .012, wild = .5, front = .3, back = 0, part = 0, side = 1, fall = .5, w = .0026, clump = .8, spread = .0075, tone = .35, sides = 1, grey = 0, curl = 0, rise = 0, lay = .0035 }) {
  const R = rng(seed * 7 + 3), W = p => [O[0] + p[0] * hs, O[1] + p[1] * hs, O[2] + p[2] * hs];
  for (let i = 0; i < locks; i++) {
    const u = (i + .5) / locks, th = i * 2.39996 + R.range(-.1, .1), cy = 1 - u * 1.22, sr = Math.sqrt(Math.max(0, 1 - cy * cy)), d = [sr * Math.sin(th), cy, sr * Math.cos(th)], p = [C[0] + d[0] * ER[0], C[1] + d[1] * ER[1], C[2] + d[2] * ER[2]];
    for (let j = 0; j < 14 && fk(p) < 1; j++) for (let q = 0; q < 3; q++) p[q] += d[q] * .0015; if (p[1] < line(p[0], p[2]) + .002) continue;
    const n0 = grad(p), fw = d[2] > .35 ? front : -back, top = smooth(.2, .8, d[1]), edge = smooth(.03, .0, p[1] - line(p[0], p[2]));
    let t = norm([d[0] * .7 + (d[0] > part ? .5 : -.5) * side + R.range(-wild, wild), -.35 - fall * (1 - cy) + R.range(-wild, wild) * .5 + (d[2] > .4 ? .15 : 0), d[2] * .5 + fw + R.range(-wild, wild)]); t = norm(mad(t, n0, -dot(t, n0)));
    const L = len * lerp(sides, 1, top) * R.range(.72, 1.22) * (1 - .25 * edge), ds = L / seg, G = [], up = clamp(lift / .016, 0, 2), ph = R.range(0, 6.28), lay0 = lay * R.range(.5, 1.7) * (.35 + .65 * (1 - edge));
    let q = [...p], v = norm(add(mad(t, n0, (.1 + .42 * up) * (1 - .6 * edge)), [0, rise, 0]));
    for (let k = 0; k <= seg; k++) { const n = grad(q); G.push({ p: [...q], n, v: [...v] }); const f = (k + 1) / seg; v = norm(add(add(v, [-n[0] * .16 * f, -fall * (.3 + .5 * f) * (1 - .35 * top) - n[1] * .1 * f, -n[2] * .16 * f]), [Math.sin(ph + f * 5) * curl, Math.cos(ph * 1.7 + f * 4) * curl, Math.cos(ph + f * 5) * curl])); q = mad(q, v, ds); const e = skull(q), m = lay0 * (.5 + f); if (e < m) { q = mad(q, grad(q), m - e); v = norm(sub(q, G[k].p)); } }
    const lt = 1 + R.range(-tone, tone), side0 = norm(cross(n0, t)), gr = grey && R.range(0, 1) < grey;
    for (let s = 0; s < per; s++) {
      const a = R.range(0, 6.28), rr = spread * Math.sqrt(R.range(0, 1)), ox = Math.cos(a) * rr, oy = Math.sin(a) * rr, sl = R.range(.72, 1.1), wv = w * R.range(.65, 1.25), cl = clump * R.range(.6, 1.1), fly = R.range(0, 1) > .9 ? R.range(.004, .012) : .0015, fa = R.range(0, 6.28), tn = lt * (1 + R.range(-.16, .16)), deep = R.range(0, 1), b = out.V.length;
      for (let k = 0; k <= seg; k++) {
        const f = k / seg, x = Math.min(seg - .001, f * sl * seg), i0 = x | 0, fr = x - i0, A = G[i0], Bq = G[i0 + 1], sp = 1 - cl * smooth(.05, .95, f); let c = A.p.map((e, j) => lerp(e, Bq.p[j], fr)); const n = norm(A.n.map((e, j) => lerp(e, Bq.n[j], fr))), tv = norm(sub(Bq.p, A.p));
        let sd = cross(tv, n); sd = Math.hypot(...sd) > .05 ? norm(sd) : side0; const o = norm(cross(sd, tv)), on = dot(o, n) < 0 ? o.map(e => -e) : o;
        c = mad(mad(c, sd, ox * sp + Math.sin(fa + f * 4) * fly * f), tv, oy * sp * (1 - f)); c = mad(c, on, (deep - .5) * .003 * (1 - f * .4) + Math.cos(fa) * fly * f * .7); const e = skull(c); if (e < .0036) c = mad(c, grad(c), .0036 - e);
        const hw = wv * .5 * (k === seg ? .12 : 1 - .6 * f * f) * (k ? 1 : .8), ao = clamp(lerp(.34, 1, smooth(0, .55, f)) * lerp(.62, 1, deep)), base = gr ? [.52, .5, .46] : col, cc = base.map(e => e * tn * lerp(.6, 1.12, f));
        for (const z of [-1, 1]) { const N = norm(mad(mad(on, n, .55), sd, z * .55)); out.V.push({ p: W(mad(c, sd, hw * z)), n: N, c: cc, L: 30, r: .25, m: 0, id: 7, ao, w: [[BH, 1]], g: 0 }); }
        if (k) { const a0 = b + k * 2 - 2, a1 = a0 + 1, b0 = a0 + 2, b1 = a0 + 3; out.I.push(a0, a1, b0, a1, b1, b0, a0, b0, a1, a1, b0, b1); }
      }
    }
  }
}
