// Particles and small dynamics. Impacts are drawn as ink, dust and sparks.
import { add, mul, mad, norm, lerp } from '../math.js';
const R = (a, b) => a + Math.random() * (b - a);
export class FX {
  constructor() { this.p = []; this.out = []; }
  put(o) { if (this.p.length < 700) this.p.push({ t: 0, life: .5, v: [0, 0, 0], g: 0, drag: 2, s0: .1, s1: .1, c: [1, 1, 1], a: 1, k: 0, ...o }); }
  burst(p, r = .5, c = [1.8, 1.5, 1]) { this.put({ p: [...p], life: .11, s0: r * .55, s1: r, c, a: 1, k: 4, drag: 0 }); }
  gather(p, k) { this.put({ p: add(p, [R(-.35, .35), R(-.3, .3), R(-.35, .35)]), life: .16, s0: .02 + k * .03, s1: .004, c: [2.2, 1.7, 1], a: .7, k: 0 }); }
  hit(p, d, dmg, onPlayer, w = 1) { const n = 4 + dmg * .25 + w * 3, c = onPlayer ? [.35, .05, .04] : [.02, .018, .017]; for (let i = 0; i < n; i++) this.put({ p: [...p], v: add(mul(d, R(1, 7)), [R(-2.4, 2.4), R(-1, 3.6), R(-2.4, 2.4)]), g: 9, life: R(.18, .5), s0: R(.03, .11), s1: .01, c, a: .95, k: 2 }); for (let i = 0; i < 3; i++) this.put({ p: [...p], v: add(mul(d, R(4, 10)), [R(-3, 3), R(-2, 3), R(-3, 3)]), life: .16, s0: .022, s1: .004, c: [6, 4.4, 2.6], k: 1 }); this.put({ p: [...p], life: .13, s0: .12 + dmg * .006, s1: .34 + dmg * .012, c: [2.4, 1.9, 1.3], a: .55, k: 0 }); }
  spark(p, d, n = 9) { for (let i = 0; i < n; i++) this.put({ p: [...p], v: add(mul(d, R(-1, 5)), [R(-3, 3), R(-1, 5), R(-3, 3)]), g: 12, life: R(.15, .5), s0: .016, s1: .004, c: [9, 5, 1.8], k: 1 }); }
  dust(p, n = 3, low) { for (let i = 0; i < n; i++) this.put({ p: [p[0] + R(-.2, .2), p[1] + .08, p[2] + R(-.2, .2)], v: [R(-.6, .6) * (low ? .5 : 2), R(.1, .7), R(-.6, .6) * (low ? .5 : 2)], life: R(.5, 1.2), s0: R(.08, .2), s1: low ? .4 : 1.1, c: [.34, .28, .24], a: low ? .12 : .3, k: 0 }); }
  splash(p, s = 1) { for (let i = 0; i < 18 * s; i++) this.put({ p: [p[0] + R(-.6, .6) * s, p[1], p[2] + R(-.6, .6) * s], v: [R(-2, 2) * s, R(2, 6) * s, R(-2, 2) * s], g: 11, life: R(.4, 1), s0: .045 * s, s1: .02, c: [.4, .42, .42], a: .22, k: 0 }); }
  ring(p, r, c = [1.6, 1.35, .9], life = .3, a = .8) { this.put({ p: [...p], life, s0: r, s1: r * 1.5, c, a, k: 3 }); }
  mote(p, c = [1.8, 1.1, .5]) { this.put({ p: [p[0] + R(-1.5, 1.5), p[1] + R(0, 2), p[2] + R(-1.5, 1.5)], v: [R(-.15, .15), R(.02, .2), R(-.15, .15)], life: R(2, 4), s0: .014, s1: .01, c, a: .8, k: 0, drag: 0 }); }
  line(a, b, c, w = .008, al = .7) { const d = [b[0] - a[0], b[1] - a[1], b[2] - a[2]], n = Math.min(26, Math.ceil(Math.hypot(...d) / .8)); for (let i = 0; i < n; i++) { const t = (i + .5) / n; this.out.push({ d: [a[0] + d[0] * t, a[1] + d[1] * t, a[2] + d[2] * t, w * 2, ...c, al, 0, 0, 0, 0] }); } }
  update(dt) { for (const q of this.p) { q.t += dt; q.v[1] -= q.g * dt; const k = Math.exp(-q.drag * dt); q.v = mul(q.v, k); q.p = mad(q.p, q.v, dt); if (q.g && q.p[1] < .02) { q.p[1] = .02; q.v = [q.v[0] * .4, 0, q.v[2] * .4]; } } this.p = this.p.filter(q => q.t < q.life); }
  build() { const o = this.out; for (const q of this.p) { const u = q.t / q.life; o.push({ d: [...q.p, lerp(q.s0, q.s1, u), ...q.c, q.a * (1 - u * u), ...q.v, q.k] }); } this.out = []; return o; }
}
void norm;
