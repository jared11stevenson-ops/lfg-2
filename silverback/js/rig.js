// Skeleton with a procedural spine and four analytic two-bone IK limbs.
// Poses are flat Float32Arrays in character space (facing +Z, left = +X), so every clip is authored as positions, not joint angles.
import * as THREE from 'three';
import { V, clamp, lerp, smooth } from './core.js';

export const CH = {}; let nCh = 0; const ch = (k, n) => { CH[k] = nCh; nCh += n; };
ch('p', 3); ch('pr', 3); ch('s', 3); ch('c', 3); ch('h', 3); ch('jaw', 1);
for (const a of ['l', 'r']) { ch(a, 3); ch(a + 'r', 3); ch(a + 'a', 1); ch(a + 'f', 1); }
for (const a of ['L', 'R']) { ch(a, 3); ch(a + 'r', 3); }
export const NCH = nCh;
const CHN = Object.fromEntries(Object.keys(CH).map((k, i, a) => [k, (CH[a[i + 1]] ?? NCH) - CH[k]]));

export function makePose(o, base) {
  const p = new Float32Array(base || NCH);
  for (const k in o) { const v = o[k]; if (CHN[k] === 1) p[CH[k]] = v; else for (let i = 0; i < 3; i++) p[CH[k] + i] = v[i]; }
  return p;
}
export function mirror(a) {
  const o = new Float32Array(a); const sw = (x, y, n) => { for (let i = 0; i < n; i++) { o[CH[x] + i] = a[CH[y] + i]; o[CH[y] + i] = a[CH[x] + i]; } };
  sw('l', 'r', 3); sw('lr', 'rr', 3); sw('la', 'ra', 1); sw('lf', 'rf', 1); sw('L', 'R', 3); sw('Lr', 'Rr', 3);
  for (const k of ['p', 'l', 'r', 'L', 'R']) o[CH[k]] *= -1;
  for (const k of ['pr', 's', 'c', 'h', 'lr', 'rr', 'Lr', 'Rr']) { o[CH[k] + 1] *= -1; o[CH[k] + 2] *= -1; }
  return o;
}
export const mix = (out, a, b, t) => { for (let i = 0; i < NCH; i++) out[i] = a[i] + (b[i] - a[i]) * t; return out; };

const eu = new THREE.Euler(0, 0, 0, 'YXZ'), _q = new THREE.Quaternion(), _q2 = new THREE.Quaternion(), _m = new THREE.Matrix4(), _x = V(), _y = V(), _z = V(), _t = V(), _d = V(), _e = V(), _w = V(), _pp = V();
const E = (q, p, k, s = 1) => q.setFromEuler(eu.set(p[CH[k]] * s, p[CH[k] + 1] * s, p[CH[k] + 2] * s, 'YXZ'));
const frame = (q, dir, pole) => { _x.copy(dir); _y.copy(pole).addScaledVector(_x, -pole.dot(_x)).normalize(); _z.crossVectors(_x, _y); return q.setFromRotationMatrix(_m.makeBasis(_x, _y, _z)); };

export class Rig {
  /** def.joints: {name:[parent,x,y,z]} ; def.scale?: {bone: s} */
  constructor(def, scales = {}) {
    this.def = def; this.J = {}; this.bones = []; this.B = {}; this.idx = {}; this.Q = {}; this.W = {};
    for (const n in def.joints) {
      const [par, x, y, z] = def.joints[n], b = new THREE.Bone(); b.name = n; this.J[n] = V(x, y, z);
      if (par) { b.position.copy(this.J[n]).sub(this.J[par]); this.B[par].add(b); } else b.position.copy(this.J[n]);
      this.idx[n] = this.bones.length; this.bones.push(b); this.B[n] = b; this.Q[n] = new THREE.Quaternion(); this.W[n] = this.J[n].clone();
      if (scales[n]) b.userData.s = scales[n];
    }
    this.root = this.bones[0]; this.limbs = {};
    const limb = (key, a, b, c, par) => {
      const S = this.J[a], K = this.J[b], T = this.J[c], ab = K.clone().sub(S), bc = T.clone().sub(K), st = T.clone().sub(S).normalize(), pole = ab.clone().addScaledVector(st, -ab.dot(st)).normalize();
      this.limbs[key] = { a, b, c, par, la: ab.length(), lb: bc.length(), pole, off: S.clone().sub(this.J[par]), qa: frame(new THREE.Quaternion(), ab.normalize(), pole).invert(), qb: frame(new THREE.Quaternion(), bc.normalize(), pole).invert() };
    };
    limb('l', 'armL', 'elbL', 'handL', 'chest'); limb('r', 'armR', 'elbR', 'handR', 'chest'); limb('L', 'legL', 'kneL', 'footL', 'pelvis'); limb('R', 'legR', 'kneR', 'footR', 'pelvis');
    const rest = {}; for (const k of 'lrLR') rest[k] = this.J[this.limbs[k].c].toArray();
    this.rest = makePose(rest); this.look = { yaw: 0, pitch: 0 }; this.ground = { l: 0, r: 0, L: 0, R: 0 }; this.two = 0; this.twoOff = V(0, -.32, 0);
  }
  pose(o) { return makePose(o, this.rest); }
  chain(n, par, q) { const Q = this.Q[n].copy(this.Q[par]).multiply(q); this.B[n].quaternion.copy(q); this.W[n].copy(this.J[n]).sub(this.J[par]).applyQuaternion(this.Q[par]).add(this.W[par]); return Q; }
  solve(p) {
    const { B, Q, W, J } = this;
    W.pelvis.copy(J.pelvis); W.pelvis.x += p[0]; W.pelvis.y += p[1]; W.pelvis.z += p[2]; B.pelvis.position.copy(W.pelvis); E(Q.pelvis, p, 'pr'); B.pelvis.quaternion.copy(Q.pelvis);
    this.chain('spine', 'pelvis', E(_q, p, 's')); this.chain('chest', 'spine', E(_q, p, 'c'));
    const L = this.look; eu.set(p[CH.h] * .45 + L.pitch * .4, p[CH.h + 1] * .45 + L.yaw * .4, p[CH.h + 2] * .4, 'YXZ'); this.chain('neck', 'chest', _q.setFromEuler(eu));
    eu.set(p[CH.h] * .55 + L.pitch * .6, p[CH.h + 1] * .55 + L.yaw * .6, p[CH.h + 2] * .6, 'YXZ'); this.chain('head', 'neck', _q.setFromEuler(eu));
    if (B.jaw) B.jaw.quaternion.setFromEuler(eu.set((this.def.jawRest || 0) + p[CH.jaw], 0, 0));
    this.limb('r', p); this.limb('l', p); this.limb('L', p); this.limb('R', p);
    if (this.bones.some) for (const b of this.bones) if (b.userData.s) b.scale.setScalar(b.userData.s);
  }
  limb(k, p) {
    const L = this.limbs[k], { B, Q, W, J } = this, i = CH[k], arm = k === 'l' || k === 'r';
    const S = W[L.a].copy(L.off).applyQuaternion(Q[L.par]).add(W[L.par]);
    _t.set(p[i], p[i + 1], p[i + 2]);
    if (arm) { const a = p[CH[k + 'a']]; if (a > 0) { _w.copy(_t).sub(J.chest).applyQuaternion(Q.chest).add(W.chest); _t.lerp(_w, a); } if (k === 'l' && this.two > 0) { _w.copy(this.twoOff).applyQuaternion(Q.handR).add(W.handR); _t.lerp(_w, this.two); } }
    _t.y += this.ground[k];
    _d.copy(_t).sub(S); const D = clamp(_d.length(), Math.abs(L.la - L.lb) + .01, (L.la + L.lb) * .998); _d.normalize();
    _pp.copy(L.pole).applyQuaternion(Q[L.par]); _e.copy(_pp).addScaledVector(_d, -_pp.dot(_d)).normalize();
    const ca = clamp((L.la * L.la + D * D - L.lb * L.lb) / (2 * L.la * D), -1, 1), sa = Math.sqrt(1 - ca * ca);
    const K = W[L.b].copy(S).addScaledVector(_d, L.la * ca).addScaledVector(_e, L.la * sa), T = W[L.c].copy(S).addScaledVector(_d, D), pole = _w.copy(_e);
    frame(Q[L.a], _t.copy(K).sub(S).normalize(), pole).multiply(L.qa); frame(Q[L.b], _t.copy(T).sub(K).normalize(), pole).multiply(L.qb);
    E(_q, p, k + 'r'); const QE = Q[L.c].copy(_q);
    if (arm) { const f = p[CH[k + 'f']]; if (f > 0) { _q2.copy(Q[L.b]).multiply(_q); QE.slerp(_q2, f); } }
    B[L.a].quaternion.copy(_q.copy(Q[L.par]).invert()).multiply(Q[L.a]); B[L.b].quaternion.copy(_q.copy(Q[L.a]).invert()).multiply(Q[L.b]); B[L.c].quaternion.copy(_q.copy(Q[L.b]).invert()).multiply(QE);
  }
}

/** Plays locomotion plus one action clip, cross-fading by snapshot. */
export class Animator {
  constructor(rig, loco) { this.rig = rig; this.loco = loco; this.cur = new Float32Array(rig.rest); this.snap = new Float32Array(rig.rest); this.tgt = new Float32Array(NCH); this.fade = 1; this.fadeT = .001; this.clip = null; this.t = 0; this.phase = Math.random(); this.speed = 1; }
  play(clip, fade = .12, speed = 1) { this.snap.set(this.cur); this.fade = 0; this.fadeT = fade; this.clip = clip; this.t = 0; this.speed = speed; }
  stop(fade = .22) { if (this.clip) this.play(null, fade); }
  update(dt, st) {
    this.t += dt * this.speed; const c = this.clip, o = this.tgt;
    if (c && !c.loop && !c.hold && this.t >= c.len) { this.stop(c.out || .25); }
    this.loco(this, dt, st, o);
    if (this.clip) {
      const K = this.clip.keys, t = this.clip.loop ? this.t % this.clip.len : Math.min(this.t, this.clip.len); let i = 0; while (i < K.length - 1 && K[i + 1][0] <= t) i++;
      const a = K[i], b = K[Math.min(i + 1, K.length - 1)], u = b === a ? 0 : (t - a[0]) / (b[0] - a[0]), ez = b[2] || 'io', w = ez === 'in' ? u * u * u : ez === 'out' ? 1 - (1 - u) ** 3 : ez === 'lin' ? u : u * u * (3 - 2 * u);
      const up = this.clip.upper;
      for (let k = 0; k < NCH; k++) { if (up && (k < 6 || k >= CH.L)) continue; o[k] = lerp(a[1][k], b[1][k], w); }
      if (this.clip.fn) this.clip.fn(o, this.t);
    }
    this.fade = Math.min(1, this.fade + dt / this.fadeT); const f = smooth(0, 1, this.fade);
    for (let k = 0; k < NCH; k++) this.cur[k] = lerp(this.snap[k], o[k], f);
    this.rig.solve(this.cur);
  }
}
