// Effector-driven skeleton: poses describe hips, spine, hand and foot targets; limbs are solved with two-bone IK.
import { quat, add, sub, mul, mad, norm, cross, dot, len, clamp, lerp, damp, smooth, PI, TAU } from './math.js';
const SL = { hip: 0, hipR: 3, spR: 6, chR: 9, hdR: 12, hL: 15, hR: 18, eL: 21, eR: 24, wL: 27, wR: 30, fL: 33, fR: 36, fLr: 39, fRr: 42, cL: 45, cR: 46, jaw: 47 };
export const PN = 48;
export const BASE = new Float32Array(PN); BASE.set([.14, -.93, .06], SL.hL); BASE.set([.14, -.93, .06], SL.hR); BASE.set([.35, -.3, -1], SL.eL); BASE.set([.35, -.3, -1], SL.eR); BASE[SL.cL] = BASE[SL.cR] = .25;
export const pose = (o, b = BASE) => { const p = new Float32Array(b); for (const k in o) { const v = o[k]; if (typeof v === 'number') p[SL[k]] = v; else p.set(v, SL[k]); } return p; };
export const mirror = p => { const q = new Float32Array(p); const sw = (a, b, n) => { for (let i = 0; i < n; i++) { q[SL[a] + i] = p[SL[b] + i]; q[SL[b] + i] = p[SL[a] + i]; } }; sw('hL', 'hR', 3); sw('eL', 'eR', 3); sw('wL', 'wR', 3); sw('fL', 'fR', 3); sw('fLr', 'fRr', 3); sw('cL', 'cR', 1); q[SL.hip] = -p[SL.hip]; for (const k of ['hipR', 'spR', 'chR', 'hdR']) { q[SL[k] + 1] = -p[SL[k] + 1]; q[SL[k] + 2] = -p[SL[k] + 2]; } return q; };
export const mixPose = (a, b, t, o = new Float32Array(PN)) => { for (let i = 0; i < PN; i++) o[i] = a[i] + (b[i] - a[i]) * t; return o; };
export { SL };
const UP = [15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 45, 46, 47, 6, 7, 8, 9, 10, 11, 12, 13, 14]; // slots owned by the upper body

const basis = (d, p) => { const z = norm(d); let x = cross(p, z); if (len(x) < 1e-4) x = cross([.01, 1, .02], z); x = norm(x); return [x, cross(z, x), z]; };
const fromBasis = (b) => { const [x, y, z] = b, m00 = x[0], m11 = y[1], m22 = z[2], t = m00 + m11 + m22; let q; if (t > 0) { const s = .5 / Math.sqrt(t + 1); q = [(y[2] - z[1]) * s, (z[0] - x[2]) * s, (x[1] - y[0]) * s, .25 / s]; } else if (m00 > m11 && m00 > m22) { const s = 2 * Math.sqrt(1 + m00 - m11 - m22); q = [.25 * s, (y[0] + x[1]) / s, (z[0] + x[2]) / s, (y[2] - z[1]) / s]; } else if (m11 > m22) { const s = 2 * Math.sqrt(1 + m11 - m00 - m22); q = [(y[0] + x[1]) / s, .25 * s, (z[1] + y[2]) / s, (z[0] - x[2]) / s]; } else { const s = 2 * Math.sqrt(1 + m22 - m00 - m11); q = [(z[0] + x[2]) / s, (z[1] + y[2]) / s, .25 * s, (x[1] - y[0]) / s]; } return quat.norm(q); };

export class Rig {
  constructor(meta) {
    this.meta = meta; const b = this.b = {}; meta.bones.forEach((x, i) => b[x.n] = i); this.bind = meta.bones.map(x => x.p); this.par = meta.bones.map(x => x.parent); this.n = this.bind.length;
    const J = n => this.bind[b[n]]; this.J = J; this.armLen = len(sub(J('foreL'), J('armL'))) + len(sub(J('handL'), J('foreL'))); this.lim = {};
    for (const s of ['L', 'R']) for (const [k, a, m, e, pole] of [['arm', 'arm', 'fore', 'hand', [0, 0, -1]], ['leg', 'thigh', 'shin', 'foot', [0, 0, 1]]]) { const A = J(a + s), M = J(m + s), E = J(e + s); this.lim[k + s] = { l1: len(sub(M, A)), l2: len(sub(E, M)), i1: quat.conj(fromBasis(basis(sub(M, A), pole))), i2: quat.conj(fromBasis(basis(sub(E, M), pole))) }; }
    this.W = Array.from({ length: 32 }, () => [0, 0, 0, 1]); this.P = Array.from({ length: 32 }, () => [0, 0, 0]); this.out = new Float32Array(32 * 12); this.sc = J('root')[1] / .97; this.coat = [0, 0, 0, 0, 0, 0];
  }
  ik(k, A, T, pole) { // returns [q1, q2, mid, end]
    const L = this.lim[k], d = sub(T, A); let D = len(d); const mx = (L.l1 + L.l2) * .998, mn = Math.abs(L.l1 - L.l2) + .03; const n = D > 1e-5 ? mul(d, 1 / D) : [0, -1, 0]; D = clamp(D, mn, mx); const c = clamp((L.l1 * L.l1 + D * D - L.l2 * L.l2) / (2 * L.l1 * D), -1, 1), s = Math.sqrt(1 - c * c); let p = sub(pole, mul(n, dot(pole, n))); p = norm(p); const M = add(A, add(mul(n, L.l1 * c), mul(p, L.l1 * s))), E = mad(A, n, D);
    return [quat.mul(fromBasis(basis(sub(M, A), p)), L.i1), quat.mul(fromBasis(basis(sub(E, M), p)), L.i2), M, E];
  }
  // p: pose; pos/yaw: world placement; ex: {look:[yaw,pitch], blink, footY:[l,r], vel:[x,z] local, dt, tilt}
  solve(p, pos, yaw, ex = {}) {
    const b = this.b, B = this.bind, W = this.W, P = this.P, g = (k, i = 0) => p[SL[k] + i], e3 = (k, m = 1) => quat.euler(g(k) * m, g(k, 1) * m, g(k, 2) * m), sc = this.sc; let Q = quat.axis([0, 1, 0], yaw); if (ex.tilt) Q = quat.mul(ex.tilt, Q);
    const w = v => add(pos, quat.rot(Q, v)), set = (n, q, ps) => { const i = b[n], pa = this.par[i]; W[i] = quat.mul(W[pa], q); P[i] = ps || add(P[pa], quat.rot(W[pa], sub(B[i], B[pa]))); };
    const fy = ex.footY || [0, 0], drop = Math.min(0, fy[0], fy[1]); const rt = B[b.root]; W[b.root] = quat.mul(Q, e3('hipR')); P[b.root] = w([rt[0] + g('hip') * sc, rt[1] + g('hip', 1) * sc + drop, rt[2] + g('hip', 2) * sc]);
    set('spine', e3('spR')); set('chest', e3('chR')); const lk = ex.look || [0, 0]; const hr = e3('hdR', .5), lq = quat.euler(lk[1] * .5, lk[0] * .5, 0); set('neck', quat.mul(hr, lq)); set('head', quat.mul(hr, lq)); set('jaw', quat.euler(g('jaw') * .32, 0, 0)); set('lids', quat.euler((ex.blink || 0) * .95, 0, 0)); set('extra', quat.euler(-(ex.sway || 0) * .5, 0, (ex.sway || 0) * .4));
    const cq = W[b.chest]; for (const [s, S] of [[1, 'L'], [-1, 'R']]) {
      const hx = g('h' + S), hy = g('h' + S, 1), hz = g('h' + S, 2), shr = clamp((hy + .3) * .35, -.05, .5), fwd = clamp(hz * .28, -.2, .35); set('clav' + S, quat.euler(0, -fwd * s, shr * s)); const cl = b['clav' + S], A = add(P[cl], quat.rot(W[cl], sub(B[b['arm' + S]], B[cl]))); P[b['arm' + S]] = A;
      const T = ex['hand' + S] || add(A, quat.rot(cq, [hx * s * this.armLen, hy * this.armLen, hz * this.armLen])), pole = quat.rot(cq, [g('e' + S) * s, g('e' + S, 1), g('e' + S, 2)]); const [q1, q2, M, E] = this.ik('arm' + S, A, T, pole); W[b['arm' + S]] = q1; W[b['fore' + S]] = q2; P[b['fore' + S]] = M; P[b['hand' + S]] = E; W[b['hand' + S]] = quat.mul(q2, quat.euler(g('w' + S), g('w' + S, 1) * s, g('w' + S, 2) * s)); const c = g('c' + S); const axis = norm([0, 0, -1]); set('fing' + S, quat.axis(axis, (c * 1.5 - .35) * s)); set('thum' + S, quat.euler(0, -c * .5 * s, -c * .35 * s));
      const F0 = B[b['foot' + S]], ft = w([F0[0] + g('f' + S) * s * sc, F0[1] + g('f' + S, 1) * sc + fy[s > 0 ? 0 : 1], F0[2] + g('f' + S, 2) * sc]); const th = b['thigh' + S]; P[th] = add(P[b.root], quat.rot(W[b.root], sub(B[th], rt))); const yawF = g('f' + S + 'r', 1) * s, kp = quat.rot(Q, [Math.sin(yawF * .7) + .12 * s, 0, 1]); const [k1, k2, KM, KE] = this.ik('leg' + S, P[th], ex['foot' + S] || ft, kp); W[th] = k1; W[b['shin' + S]] = k2; P[b['shin' + S]] = KM; P[b['foot' + S]] = KE; const pit = g('f' + S + 'r'); W[b['foot' + S]] = quat.mul(Q, quat.euler(pit, yawF, g('f' + S + 'r', 2) * s)); set('toe' + S, quat.euler(pit > 0 ? -pit * .8 : 0, 0, 0));
    }
    // Coat panels: driven by the thighs, lagged by a damped spring.
    const dt = ex.dt || 0, v = ex.vel || [0, 0], inv = quat.conj(W[b.root]); const thA = S => { const d = quat.rot(inv, sub(P[b['shin' + S]], P[b['thigh' + S]])); return Math.atan2(d[2], -d[1]); }; const tl = thA('L'), tr = thA('R'), tg = [-Math.max(tl, .05) * .85 + v[1] * .03, -Math.max(tr, .05) * .85 + v[1] * .03, Math.max(0, -Math.min(tl, tr)) * .9 + clamp(v[1] * .055, -.1, .42)], C = this.coat; for (let i = 0; i < 3; i++) { const a = (tg[i] - C[i]) * 130 - C[i + 3] * 11; const h = Math.min(dt, .033); C[i + 3] += a * h; C[i] = clamp(C[i] + C[i + 3] * h, -1.7, 1.3); if (!dt) C[i] = tg[i]; }
    set('coatL', quat.euler(C[0], 0, .02 - v[0] * .02)); set('coatR', quat.euler(C[1], 0, -.02 - v[0] * .02)); set('coatB', quat.euler(C[2], 0, -v[0] * .02)); set('prop', [0, 0, 0, 1]);
    const o = this.out; for (let i = 0; i < this.n; i++) { const q = W[i], c = P[i], r = B[i], [x, y, z, ww] = q, m = i * 12; const a = 1 - 2 * (y * y + z * z), d = 2 * (x * y - z * ww), e = 2 * (x * z + y * ww), f = 2 * (x * y + z * ww), g2 = 1 - 2 * (x * x + z * z), h = 2 * (y * z - x * ww), k = 2 * (x * z - y * ww), l = 2 * (y * z + x * ww), n = 1 - 2 * (x * x + y * y); o[m] = a; o[m + 1] = d; o[m + 2] = e; o[m + 3] = c[0] - a * r[0] - d * r[1] - e * r[2]; o[m + 4] = f; o[m + 5] = g2; o[m + 6] = h; o[m + 7] = c[1] - f * r[0] - g2 * r[1] - h * r[2]; o[m + 8] = k; o[m + 9] = l; o[m + 10] = n; o[m + 11] = c[2] - k * r[0] - l * r[1] - n * r[2]; } return o;
  }
  at(n) { return this.P[this.b[n]]; }
  rot(n) { return this.W[this.b[n]]; }
  caps(full) { const c = [], a = (x, y, r) => { const p = this.at(x), q = this.at(y); c.push(p[0], p[1], p[2], r, q[0], q[1], q[2], r); }; a('root', 'neck', .15); a('thighL', 'footL', .075); a('thighR', 'footR', .075); if (full) { a('head', 'jaw', .1); a('armL', 'handL', .055); a('armR', 'handR', .055); } return c; }
}

// ---------- locomotion ----------
export function locomotion(o, t, sp, dir, st, k = 1) { // dir: local [x,z]; st: style {run, low, hurt}
  const p = new Float32Array(st.base || BASE); const S = clamp(sp / 1.6), R = smooth(2.6, 4.6, sp), duty = lerp(.62, .36, R), L = o.stride, amp = L * duty * .5 / o.sc, hgt = lerp(.075, .2, R) * S; const back = dir[1] < -.3 ? -1 : 1;
  for (const [s, off, F, Fr] of [[1, 0, SL.fL, SL.fLr], [-1, .5, SL.fR, SL.fRr]]) { const f = (t + off) % 1; let z, y = 0, r = 0; if (f < duty) { const u = f / duty; z = lerp(1, -1, u); r = u < .18 ? lerp(-.32, 0, u / .18) * S * back : u > .68 ? smooth(.68, 1, u) * lerp(.45, .75, R) * S * back : 0; y = r > 0 ? Math.sin(r) * .1 : 0; } else { const u = (f - duty) / (1 - duty); z = lerp(-1, 1, u * u * (3 - 2 * u)); y = Math.sin(PI * Math.pow(u, .75)) * hgt + .03 * (1 - u) * S; r = lerp(lerp(.45, 1.1, R), -.32, smooth(0, .85, u)) * S * back; } const w = S * k; p[F] = lerp(p[F], .01 + dir[0] * z * amp * s, w); p[F + 1] = y * w; p[F + 2] = lerp(p[F + 2], dir[1] * z * amp + (st.lean || 0), w); p[Fr] = r * w; p[Fr + 1] = lerp(p[Fr + 1], .08, w); }
  const a = t * TAU, bob = Math.cos(a * 2 + (R ? 2.6 : 0)), w = S * k; p[SL.hip + 1] += (-.012 - .035 * R + bob * lerp(.014, .032, R)) * w; p[SL.hip] += Math.sin(a) * .018 * (1 - R) * w; p[SL.hipR + 1] += -Math.cos(a) * lerp(.1, .22, R) * w * dir[1]; p[SL.hipR + 2] += Math.sin(a) * .045 * w; p[SL.hipR] += lerp(.03, .17, R) * w * dir[1]; p[SL.hipR + 2] -= (dir[0] * .12 * R + (st.bank || 0)) * w; p[SL.hipR] += (st.push || 0) * w; p[SL.chR + 1] += Math.cos(a) * lerp(.17, .4, R) * w * dir[1]; p[SL.spR] += .04 * R * w; p[SL.hdR + 1] -= Math.cos(a) * lerp(.04, .1, R) * w; p[SL.hdR] -= .12 * R * w; p[SL.chR + 2] -= Math.sin(a) * .03 * w;
  if (!st.armsBusy) { const c = Math.cos(a) * dir[1]; const arm = (H, E, s) => { const sw = -c * s; const wk = [.16, -.9 + .05 * Math.abs(sw), .08 + sw * .34], rn = [.02 - .12 * Math.max(0, sw), -.38 + sw * .22, .3 + sw * .52]; for (let i = 0; i < 3; i++) p[H + i] = lerp(p[H + i], lerp(wk[i], rn[i], R), w * (st.arm ?? 1)); if (R > .3) p[E + 1] = -.3; }; arm(SL.hL, SL.eL, 1); arm(SL.hR, SL.eR, -1); p[SL.cL] = lerp(p[SL.cL], .7, R); p[SL.cR] = lerp(p[SL.cR], .7, R); } return p;
}

// ---------- animator ----------
const EASE = [u => u, u => u * u * (3 - 2 * u), u => 1 - (1 - u) ** 3, u => u * u * u, u => 1 - (1 - u) ** 5];
export function sample(clip, t) { const K = clip.k; if (clip.loop) t %= clip.d; if (t <= K[0].t) return K[0].p; for (let i = 1; i < K.length; i++) if (t < K[i].t) { const a = K[i - 1], b = K[i]; return mixPose(a.p, b.p, EASE[b.e ?? 1]((t - a.t) / (b.t - a.t))); } return K[K.length - 1].p; }
export class Animator {
  constructor(meta) { this.rig = new Rig(meta); this.phase = Math.random(); this.speed = 0; this.dir = [0, 1]; this.idle = BASE; this.act = null; this.cur = new Float32Array(BASE); this.from = null; this.fade = 0; this.fadeD = .15; this.look = [0, 0]; this.lookT = null; this.blinkT = 2 * Math.random(); this.blink = 0; this.time = Math.random() * 20; this.talk = 0; this.sc = this.rig.sc; this.style = {}; this.breath = 1; this.hold = null; this.lid = 0; }
  play(clip, o = {}) { this.from = new Float32Array(this.cur); this.fade = this.fadeD = o.fade ?? .1; this.act = { clip, t: o.at || 0, rate: o.rate || 1, upper: !!(o.upper ?? clip.upper), hold: o.hold ?? clip.hold, id: (this.pid = (this.pid || 0) + 1) }; return this.act; }
  stop(fade = .2) { if (this.act) { this.from = new Float32Array(this.cur); this.fade = this.fadeD = fade; this.act = null; } }
  setIdle(p, fade = .35) { if (this.idle !== p) { this.from = new Float32Array(this.cur); this.fade = this.fadeD = fade; this.idle = p; } }
  get playing() { return !!this.act; }
  update(dt, o = {}) {
    this.time += dt; const sp = this.speed; let base; this.stride = this.sc * lerp(1.45, 3.1, smooth(1.2, 5, sp)); if (sp > .12) { this.phase = (this.phase + sp * dt / this.stride) % 1; base = locomotion(this, this.phase, sp, this.dir, { base: this.idle, ...this.style }, smooth(.1, .5, sp)); } else base = new Float32Array(this.idle);
    const br = Math.sin(this.time * 1.7) * this.breath; base[SL.chR] += br * .012; base[SL.hL + 1] += br * .006; base[SL.hR + 1] += br * .006; base[SL.hip] += Math.sin(this.time * .43) * .006; base[SL.hdR + 1] += Math.sin(this.time * .31 + 1) * .03;
    let p = base; const A = this.act; if (A) { A.t += dt * A.rate; const a = sample(A.clip, A.t); if (A.upper) { for (const i of UP) p[i] = a[i]; } else p = new Float32Array(a); if (!A.hold && !A.clip.loop && A.t >= A.clip.d) { this.from = new Float32Array(this.cur); this.fade = this.fadeD = A.clip.out ?? .22; this.act = null; } }
    if (this.hold) for (const i of UP) if (i < 33 && i > 14 || i > 44) p[i] = this.hold[i];
    if (this.talk > 0) { this.talk -= dt; p[SL.jaw] = Math.max(p[SL.jaw], this.mouth !== undefined ? this.mouth * .5 : (Math.sin(this.time * 19) * .5 + .5) * (Math.sin(this.time * 7.3) * .35 + .65) * .75 * clamp(this.talk * 4)); p[SL.hdR] += Math.sin(this.time * 5.1) * .035; p[SL.hdR + 2] += Math.sin(this.time * 3.3) * .03; if (!A) { p[SL.hR + 2] += Math.max(0, Math.sin(this.time * 2.3)) * .22; p[SL.hR + 1] += Math.max(0, Math.sin(this.time * 2.3)) * .3; } }
    if (this.fade > 0) { this.fade -= dt; const k = clamp(1 - this.fade / this.fadeD); p = mixPose(this.from, p, k * k * (3 - 2 * k)); } this.cur = p;
    this.blinkT -= dt; if (this.blinkT < 0) this.blinkT = 1.6 + Math.random() * 3.6; this.blink = Math.max(this.lid, this.blinkT < .14 ? Math.sin(this.blinkT / .14 * PI) : 0, this.squint || 0);
    const lt = this.lookT || [0, 0]; this.look[0] = damp(this.look[0], clamp(lt[0], -1.15, 1.15), 7, dt); this.look[1] = damp(this.look[1], clamp(lt[1], -.6, .6), 7, dt);
    return this.rig.solve(p, o.pos, o.yaw, { ...o, look: this.look, blink: this.blink, vel: [this.dir[0] * sp, this.dir[1] * sp], dt, sway: Math.sin(this.time * 2.1) * .3 });
  }
}
