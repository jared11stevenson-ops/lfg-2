// Animation. Running and throwing come from motion capture, re-timed to the actual velocity
// so feet plant instead of skating. Everything else is target poses solved with two-bone IK,
// and changes of action crossfade from wherever the body happens to be.
import * as THREE from 'three';
import { BONES, NB, B, ARM_DIR, UPPER, FORE, THIGH, SHIN } from './rig.js';
import { clamp, sat, lerp, smooth, damp, dist2, wrapPi, TAU } from '../util.js';
import { releasePoint } from '../sim/match.js';
import { GAITS, THROWS } from '../../assets/motion.js';

const V = () => new THREE.Vector3(), Q = () => new THREE.Quaternion();
const REST = BONES.map(b => new THREE.Vector3(...b[2])), PAR = BONES.map(b => b[1]);
const OFF = REST.map((r, i) => PAR[i] < 0 ? r.clone() : r.clone().sub(REST[PAR[i]]));
const X = new THREE.Vector3(1, 0, 0), Y = new THREE.Vector3(0, 1, 0), Z = new THREE.Vector3(0, 0, 1);

// Pose vector layout
const HIP = 0, HR = 3, SP = 6, LH = 9, RH = 12, LP = 15, RP = 18, LF = 21, RF = 26, BP = 31, BR = 32, WR = 33, N = 36;
const set3 = (a, o, x, y, z) => { a[o] = x; a[o + 1] = y; a[o + 2] = z; };
const mix3 = (a, o, x, y, z, w) => { a[o] += (x - a[o]) * w; a[o + 1] += (y - a[o + 1]) * w; a[o + 2] += (z - a[o + 2]) * w; };

const GK = GAITS[0].k.length / N, CAP = new Float32Array(N), TF = THROWS.backhand.length / N;
for (const g of GAITS) g.k = Float32Array.from(g.k, v => v / 1000); for (const k of ['backhand', 'forehand']) THROWS[k] = Float32Array.from(THROWS[k], v => v / 1000);
/** Read a captured stride at phase u (0 = left foot lands), smoothly between frames. */
function stride(g, u, w, out) { const f = (u % 1) * GK, i = f | 0, k = f - i, a = i * N, b = (i + 1) % GK * N, q = g.k; for (let j = 0; j < N; j++) out[j] += (q[a + j] + (q[b + j] - q[a + j]) * k) * w; }
/** Read a captured throw `t` seconds from release. */
function thrown(type, t, out) { const q = THROWS[type], f = clamp((t - THROWS.t0) / (THROWS.t1 - THROWS.t0), 0, .9999) * (TF - 1), i = f | 0, k = f - i, a = i * N, b = a + N; for (let j = 0; j < N; j++) out[j] = q[a + j] + (q[b + j] - q[a + j]) * k; return out; }
/** Stride rate at a speed: captured up to a hard run, then climbing the way sprinters do. */
function cadence(sp) { const G = GAITS; if (sp <= G[0].speed) return lerp(.62, G[0].freq, sp / G[0].speed); for (let i = 1; i < G.length; i++) if (sp <= G[i].speed) return lerp(G[i - 1].freq, G[i].freq, (sp - G[i - 1].speed) / (G[i].speed - G[i - 1].speed)); return Math.min(1.95, G[2].freq + (sp - G[2].speed) * .115); }

const _x = V(), _y = V(), _z = V(), _m = new THREE.Matrix4();
function frame(d, pole, out) { _x.copy(d).normalize(); _y.copy(pole).addScaledVector(_x, -pole.dot(_x)); if (_y.lengthSq() < 1e-6) _y.set(0, 0, 1).addScaledVector(_x, -_x.z); _y.normalize(); _z.crossVectors(_x, _y); _m.makeBasis(_x, _y, _z); return out.setFromRotationMatrix(_m); }
const inv = (a, b, p) => frame(REST[b].clone().sub(REST[a]), p, Q()).invert();
const back = new THREE.Vector3(0, 0, -1);
const IQ = { uL: inv(B.uarmL, B.farmL, back), fL: inv(B.farmL, B.handL, back), uR: inv(B.uarmR, B.farmR, back), fR: inv(B.farmR, B.handR, back), tL: inv(B.thighL, B.shinL, Z), sL: inv(B.shinL, B.footL, Z), tR: inv(B.thighR, B.shinR, Z), sR: inv(B.shinR, B.footR, Z) };
const E = new THREE.Euler();
const a1 = V(), a2 = V(), a3 = V(), q1 = Q(), q2 = Q(), d = V();

export class Animator {
  constructor(p) {
    this.p = p; this.P = new Float32Array(N); this.T = new Float32Array(N); this.S = new Float32Array(N); this.fade = 1; this.fresh = 2; this.fadeDur = .14; this.key = ''; this.phi = Math.random(); this.scale = p.info.look.height;
    this.pose = new Float32Array(NB * 7); this.wp = REST.map(V); this.wq = REST.map(Q); this.spd = 0; this.ax = 0; this.az = 0; this.pvx = 0; this.pvz = 0; this.lookY = 0; this.lookP = 0; this.reachL = this.reachR = this.rl = this.rr = 0; this.arm = [0, 1].map(() => ({ p: V(), v: V(), h: V(), e: V(), n: 0 })); this.t = Math.random() * 10; this.run = 0; this.plant = this.plant0 = this.side = this.cx = this.cz = 0; this.surge = 0; this.V = new Float32Array(N);
    this.stance = 0; this.handR = V(); this.discPos = V(); this.discN = new THREE.Vector3(0, 1, 0); this.dx = 0; this.dz = 1; this.tgt = V(); this.step = 0; this.stepped = false; this.yaw = p.face;
  }
  reset() { this.plant = this.plant0 = this.side = this.surge = 0; this.V.fill(0); this.fresh = 2; this.yaw = this.p.face; this.fade = 1; this.spd = 0; this.pvx = this.pvz = 0; this.ax = this.az = 0; this.reachL = this.reachR = this.rl = this.rr = 0; for (const a of this.arm) a.n = 0; }

  // -------------------------------------------------------------- locomotion
  foot(T, o, u, h, duty, run, fwd, side, width) {
    const dx = this.dx, dz = this.dz; let x, y, pitch;
    if (u < duty) { const k = u / duty; x = lerp(h, -h, k) - .06 * run; y = .085 + smooth((k - .5) / .5) * .11 * (.4 + run); pitch = lerp(-.18, 0, sat(k / .2)) + smooth((k - .5) / .5) * lerp(.35, .85, run); }
    else {
      const k = (u - duty) / (1 - duty), e = smooth(k * 1.06); x = lerp(-h, h * 1.04, e) - .06 * run + Math.sin(k * Math.PI) * .10 * run;
      const kick = Math.pow(Math.sin(Math.PI * Math.pow(k, .72)), 1.15); y = .085 + kick * lerp(.09, lerp(.20, .47, fwd), run) + (1 - k) * .11 * (.4 + run) * (1 - smooth(k * 2));
      pitch = lerp(lerp(.35, .85, run), -.18, smooth(k * 1.1)) + kick * lerp(.1, .75 * fwd, run);
    }
    T[o] = side * width + dx * x; T[o + 1] = y; T[o + 2] = dz * x; T[o + 3] = pitch * Math.max(.25, Math.abs(dz)) * (dz < -.3 ? -.3 : 1); T[o + 4] = side * .06;
  }
  locomotion(dt, m) {
    const p = this.p, T = this.T, s = p.speed, c = Math.cos(this.yaw), sn = Math.sin(this.yaw);
    this.spd = damp(this.spd, s, 14, dt); const sp = this.spd;
    const lx = p.vx * c - p.vz * sn, lz = p.vx * sn + p.vz * c;
    if (s > .35) { const k = 1 - Math.exp(-14 * dt), l = Math.hypot(lx, lz); this.dx += (lx / l - this.dx) * k; this.dz += (lz / l - this.dz) * k; const q = Math.hypot(this.dx, this.dz) || 1; this.dx /= q; this.dz /= q; }
    if (dt > 0) { const k = 1 - Math.exp(-9 * dt), gx = clamp((p.vx - this.pvx) / dt, -14, 14), gz = clamp((p.vz - this.pvz) / dt, -14, 14); this.ax += (gx - this.ax) * k; this.az += (gz - this.az) * k; }
    this.pvx = p.vx; this.pvz = p.vz;
    const af = this.ax * sn + this.az * c, al = this.ax * c - this.az * sn;
    const run = this.run = sat((sp - 1.2) / 5.2), go = sat(sp / 1.1), fwd = sat(this.dz * 1.3), lat = Math.abs(this.dx);
    const cap = this.capW = damp(this.capW ?? 0, smooth((this.dz - .35) / .45) * sat((sp - .5) / .7), 9, dt), freq = lerp(.78 + sp * .142 + lat * .5 * (1 - run), cadence(sp), cap), duty = lerp(.62, .235, sat(sp / 7.6)); const h = Math.min(.52, sp * duty / freq * .5);
    const before = this.phi; this.phi = (this.phi + dt * freq * go) % 1; this.stepped = (before < .02 !== this.phi < .02 || (before < .5) !== (this.phi < .5)) && sp > 2;
    const ph = this.phi, w = lerp(.115, .075, run) + lat * .06;
    this.foot(T, LF, ph, h, duty, run, fwd, 1, w); this.foot(T, RF, (ph + .5) % 1, h, duty, run, fwd, -1, w);
    if (go < 1) { // settle into a standing base
      const k = 1 - go, wd = this.stance > .5 ? .27 : .15;
      for (const [o, sd] of [[LF, 1], [RF, -1]]) { mix3(T, o, sd * wd, .085, sd * .05, k); T[o + 3] *= go; T[o + 4] = lerp(T[o + 4], sd * .28, k); }
    }
    const cyc = Math.cos(ph * TAU), bob = -Math.cos(2 * TAU * (ph - duty / 2)) * lerp(.012, .036, run) * go, br = Math.sin(this.t * lerp(3.4, 1.7, p.stamina)) * (1 - go);
    const ready = m.phase === 'live' ? 1 : .25;
    set3(T, HIP, Math.sin(ph * TAU) * -.018 * go * (1 - run * .5), -.035 - run * .035 + bob - (1 - go) * .055 * ready + br * .004, 0);
    this.surge = damp(this.surge, p.burst > 0 ? 1 : 0, p.burst > 0 ? 14 : 4, dt);
    const lean = clamp(af * .026, -.30, .26) + (run * .36 + this.surge * .16) * fwd - run * .10 * sat(-this.dz);
    set3(T, HR, lean * .72 + .03 + (1 - go) * .10 * ready, -.20 * cyc * run * this.dz, clamp(-al * .040, -.42, .42) + Math.sin(ph * TAU) * .035 * go);
    set3(T, SP, lean * .42 + .05 + (1 - go) * .10 * ready + br * .012, .42 * cyc * run * this.dz + .10 * cyc * go * (1 - run), clamp(al * .008, -.1, .1));
    const drive = run * fwd;
    for (const [o, po, sd] of [[LH, LP, 1], [RH, RP, -1]]) {
      const a = -cyc * sd, f = a * .5 + .5; // arm opposes the same-side leg
      const ix = .215 + .02 * br, iy = lerp(.93, 1.05, ready), iz = lerp(.08, .27, ready);
      let x = lerp(ix, .245, go), y = lerp(iy, .99, go), z = lerp(iz, .10 + a * .16 * go, go);
      const rx = lerp(.265, .115, f * f), ry = lerp(1.03, 1.335, f * f) - Math.sin(f * Math.PI) * .05, rz = lerp(-.17, .37, f);
      x = lerp(x, rx, drive); y = lerp(y, ry, drive); z = lerp(z, rz, drive);
      const nd = run * (1 - fwd); x = lerp(x, .33, nd); y = lerp(y, 1.12, nd); z = lerp(z, .20 + a * .1, nd);
      set3(T, o, x * sd, y, z); set3(T, po, sd * lerp(.75, .45, drive), -.35, -1);
    }
    T[BP] = 0; T[BR] = 0; T[WR] = 0; if (cap > .01) this.captured(sp, freq, cap, lean, al); this.cut(dt, c, sn);
  }
  /** Lay the captured stride over the generated one. Past a hard run the difference between jog and run is pushed further. */
  captured(sp, freq, w, lean, al) {
    const G = GAITS, C = CAP.fill(0), T = this.T, u = this.phi, dx = this.dx, dz = this.dz; let len;
    if (sp <= G[1].speed) { const k = sat((sp - G[0].speed) / (G[1].speed - G[0].speed)); stride(G[0], u, 1 - k, C); stride(G[1], u, k, C); len = lerp(G[0].speed / G[0].freq, G[1].speed / G[1].freq, k); }
    else { const k = Math.min(1.75, (sp - G[1].speed) / (G[2].speed - G[1].speed)); stride(G[1], u, 1 - k, C); stride(G[2], u, k, C); len = lerp(G[1].speed / G[1].freq, G[2].speed / G[2].freq, k); }
    const reach = clamp(sp / freq / len, .4, 1.5), fast = sat((sp - 4.5) / 3), arms = w * lerp(.92, .45, fast);
    for (const o of [LF, RF]) { const z = C[o + 2] * reach, x = C[o] * .85 + dx * z, y = Math.max(.085, C[o + 1] + .93 + C[HIP + 1] + (C[o + 1] + .93 + C[HIP + 1] - .085) * fast * .25); T[o] += (x - T[o]) * w; T[o + 1] += (y - T[o + 1]) * w; T[o + 2] += (dz * z - T[o + 2]) * w; T[o + 3] += (clamp(C[o + 3], -.32, 1.25) - T[o + 3]) * w; T[o + 4] += (clamp(C[o + 4], -.3, .3) * .6 - T[o + 4]) * w; }
    T[HIP] += (C[HIP] - T[HIP]) * w; T[HIP + 1] += (C[HIP + 1] - .02 * fast - T[HIP + 1]) * w;
    T[HR] += (lean * .72 + .03 + (C[HR] - .12) - T[HR]) * w; T[HR + 1] += (C[HR + 1] * (1 + fast * .5) - T[HR + 1]) * w; T[HR + 2] += (clamp(-al * .040, -.42, .42) + C[HR + 2] - T[HR + 2]) * w;
    T[SP] += (lean * .42 + .05 + (C[SP] - .09) - T[SP]) * w; T[SP + 1] += (C[SP + 1] * (1 + fast * .5) - T[SP + 1]) * w; T[SP + 2] += (C[SP + 2] - T[SP + 2]) * w;
    for (const o of [LH, RH]) mix3(T, o, C[o], C[o + 1], C[o + 2], arms); for (const o of [LP, RP]) mix3(T, o, C[o], C[o + 1], C[o + 2], arms);
  }
  /** Change of direction: outside foot jammed into the turf, hips low, body already falling the new way. */
  cut(dt, c, sn) {
    const p = this.p, T = this.T; this.plant0 = damp(this.plant0, p.plantT > 0 ? 1 : 0, p.plantT > 0 ? 30 : 12, dt); this.plant = damp(this.plant, this.plant0, 34, dt); const w = this.plant; if (w < .01) { this.side = 0; return; }
    const nx = Math.sin(p.plantDir), nz = Math.cos(p.plantDir), gx = nx * c - nz * sn, gz = nx * sn + nz * c; if (!this.side) { this.side = gx < 0 ? 1 : -1; this.cx = gx; this.cz = gz; } // the planted foot stays planted, however the body turns over it
    this.cx = damp(this.cx, gx * this.side > 0 ? 0 : gx, 14, dt); this.cz = damp(this.cz, gz, 14, dt); const lx = this.cx, lz = this.cz, left = this.side > 0, sd = left ? 1 : -1;
    const out = left ? LF : RF, inn = left ? RF : LF; this.phi = damp(this.phi, left ? .55 : .05, 6 * w, dt); // drive off the planted side
    mix3(T, out, sd * .14 - lx * .40, .085, -lz * .40, w); T[out + 3] *= 1 - w; T[out + 4] = lerp(T[out + 4], sd * .35, w);
    mix3(T, inn, -sd * .10 + lx * .12, .13, lz * .16, w); T[inn + 3] = lerp(T[inn + 3], .35, w);
    T[HIP + 1] -= .15 * w; T[HIP] += lx * .05 * w; T[HR] += (lz * .26 + .10) * w; T[HR + 2] += -lx * .34 * w; T[SP] += .16 * w; T[SP + 1] += clamp(Math.atan2(lx, lz), -.8, .8) * .45 * w;
    mix3(T, left ? LH : RH, sd * .50, 1.10, .16, w * .8); mix3(T, left ? RH : LH, -sd * .30, 1.02, .30, w * .6);
  }

  // -------------------------------------------------------------- actions
  act(m) {
    const p = this.p, T = this.T, a = p.act, t = p.actT, has = m.disc.holder === p; let key = a || '';
    if (has && a === 'catch' && p.actData?.y && m.phase !== 'goal') key = this.snare(p, t, T);
    else if (has && (!a || a === 'catch' || a === 'pickup') && m.phase !== 'goal') {
      const calm = 1 - sat(p.speed / 4), b = Math.sin(this.t * 2.2) * .012;
      if (calm > 0) { T[HIP + 1] -= .05 * calm; T[SP] += .10 * calm; mix3(T, LF, .21, .085, .02, calm); mix3(T, RF, -.20, .085, .14, calm); }
      set3(T, RH, -.11, 1.13 + b, .34); set3(T, LH, .13, 1.15 + b, .33); key = 'hold';
      if (a === 'pickup') { const k = Math.sin(Math.PI * sat(t / .5)); T[HIP + 1] -= .33 * k; T[SP] += .75 * k; T[HR] += .35 * k; mix3(T, RH, -.12, .62, .42, k); key = 'pickup'; }
    } else if (a === 'windup' || a === 'throw' || a === 'fake') {
      const type = p.actData?.type || p.throwSide; key = 'th' + type;
      let w = 1, r = 0, f = 0;
      if (a === 'windup') w = 1; else if (a === 'fake') { const k = sat(t / .42); r = Math.sin(k * Math.PI) * .45; }
      else { r = Math.pow(sat(t / .13), 1.6); f = smooth((t - .13) / .24); }
      const rec = a === 'throw' ? 1 - smooth((t - .36) / .19) : 1, tw = Math.sin(this.t * 5) * .008;
      if (type === 'backhand') {
        T[HIP] = lerp(.20, .30, r) * rec; T[HIP + 1] = -.17 * rec; T[HIP + 2] = lerp(.05, .20, r) * rec;
        set3(T, HR, .10, lerp(.55, .28, r) * rec, 0); set3(T, SP, .16, lerp(lerp(.72, .05, r), -.38, f) * rec, -.10 * rec);
        set3(T, RH, lerp(lerp(.27, -.12, r), -.58, f), lerp(lerp(1.10, 1.10, r), 1.24, f) + tw, lerp(lerp(.27, .60, r), .33, f)); set3(T, RP, -.7, -.15, -.45);
        set3(T, LH, lerp(.30, .40, r), lerp(1.06, 1.0, r), lerp(.10, -.20, r));
        set3(T, LF, .14, .085, -.12); set3(T, RF, lerp(.02, .50, rec), .085, lerp(.1, .46, rec)); T[RF + 4] = .75 * rec; T[LF + 4] = .3; T[RF + 3] = T[LF + 3] = 0; T[LF + 3] = .25 * r;
      } else if (type === 'forehand') {
        T[HIP] = lerp(-.16, -.26, r) * rec; T[HIP + 1] = -.17 * rec; T[HIP + 2] = lerp(.02, .12, r) * rec;
        set3(T, HR, .10, lerp(-.40, -.12, r) * rec, 0); set3(T, SP, .14, lerp(lerp(-.42, .10, r), .28, f) * rec, lerp(.10, .20, r) * rec);
        set3(T, RH, lerp(lerp(-.50, -.60, r), -.28, f), lerp(lerp(1.03, 1.0, r), 1.16, f) + tw, lerp(lerp(-.20, .30, r), .52, f)); set3(T, RP, -.35, -.5, lerp(-1, -.4, r));
        set3(T, LH, .28, 1.10, lerp(.28, .10, r));
        set3(T, LF, .16, .085, -.05); set3(T, RF, lerp(-.1, -.56, rec), .085, lerp(.1, .26, rec)); T[RF + 4] = -.55 * rec; T[LF + 4] = .1; T[RF + 3] = 0; T[LF + 3] = .25 * r;
      } else {
        T[HIP] = -.06; T[HIP + 1] = -.07; T[HIP + 2] = lerp(-.06, .16, r) * rec;
        set3(T, HR, lerp(-.06, .12, r), lerp(-.30, .05, r) * rec, 0); set3(T, SP, lerp(lerp(-.16, .10, r), .30, f), lerp(lerp(-.55, .05, r), .30, f) * rec, .14 * rec);
        set3(T, RH, lerp(lerp(-.30, -.22, r), .02, f), lerp(lerp(1.72, 1.96, r), 1.28, f) + tw, lerp(lerp(-.16, .24, r), .48, f)); set3(T, RP, -1, .1, lerp(-.2, .1, r));
        set3(T, LH, .26, lerp(1.36, 1.0, r), lerp(.40, .05, r));
        set3(T, LF, .10, .085, .30 * rec); set3(T, RF, -.17, .085, -.24); T[LF + 4] = .1; T[RF + 4] = -.5; T[LF + 3] = 0; T[RF + 3] = .3 * r;
      }
      if (type !== 'hammer') { // upper body from a real backhand or flick; the feet keep the game's longer pivot step
        const u = a === 'windup' ? -.26 + Math.sin(this.t * 5) * .012 : a === 'fake' ? -.26 + Math.sin(sat(t / .42) * Math.PI) * .20 : t < .13 ? lerp(-.26, .02, Math.pow(t / .13, 1.5)) : lerp(.02, .48, sat((t - .13) / .34)), C = thrown(type, u, CAP), k = .85 * rec;
        T[HR] += (C[HR] - T[HR]) * k; T[HR + 1] += (C[HR + 1] * .75 - T[HR + 1]) * k; T[HR + 2] += (C[HR + 2] - T[HR + 2]) * k; for (let j = SP; j < LF; j++) T[j] += (C[j] - T[j]) * k;
      }
    } else if (a === 'block') {
      // Lunge to the side the disc is on: one arm and one leg thrown out, the other arm for balance.
      if (this.key !== 'block' || t < .02) { const h = m.disc.holder, q = h && h !== p ? releasePoint(h, h.face, h.throwSide) : m.disc, c = Math.cos(this.yaw), sn = Math.sin(this.yaw); this.bs = (q.x - p.x) * c - (q.z - p.z) * sn >= 0 ? 1 : -1; this.bh = h?.throwSide === 'hammer' ? 1 : 0; }
      const u = sat(t / p.actDur), k = smooth(u / .22) * (1 - smooth((u - .62) / .38)), sd = this.bs, L = sd > 0; key = 'block';
      T[HIP] += sd * .26 * k; T[HIP + 1] -= (this.bh ? .02 : .24) * k; T[HR + 2] -= sd * .30 * k; T[SP] += .16 * k; T[SP + 2] -= sd * .16 * k; T[SP + 1] += sd * .22 * k;
      const y = this.bh ? 1.86 : .98; mix3(T, L ? LH : RH, sd * (this.bh ? .42 : .74), y, .34, k); mix3(T, L ? RH : LH, -sd * .52, 1.42, -.06, k); mix3(T, L ? LP : RP, sd * .4, -.4, -1, k);
      mix3(T, L ? LF : RF, sd * .70, .085, .16, k); mix3(T, L ? RF : LF, -sd * .24, .085, -.08, k); T[L ? LF + 4 : RF + 4] = sd * .5 * k;
    } else if (a === 'jump') {
      const k = sat(t / .16), up = sat(p.vy / 4 + .5); key = 'jump';
      const side = p.id % 3 === 0; set3(T, RH, -.14, lerp(1.4, 2.04, k), .20); set3(T, LH, .20, lerp(1.3, side ? 1.98 : 1.35, k), side ? .20 : .32); set3(T, RP, -1, .2, -.1); set3(T, LP, 1, side ? .2 : -.5, -.2);
      set3(T, LF, .11, lerp(.05, .22, up), lerp(-.05, -.22, up)); set3(T, RF, -.10, lerp(.0, .42, k * up), lerp(.05, -.02, up)); T[LF + 3] = .75; T[RF + 3] = .55; set3(T, HR, -.02, .1, 0); set3(T, SP, -.12, -.12, .08); T[HIP + 1] = 0;
    } else if (a === 'layout' || a === 'slide') {
      const k = a === 'slide' ? 1 : smooth(t / .26); key = 'lay'; T[BP] = 1.46 * k; T[HIP + 1] = lerp(-.12, a === 'slide' ? -.80 : -.66, k); T[HIP + 2] = .1 * k;
      const arch = a === 'slide' ? -.38 : -.22; set3(T, HR, 0, 0, .06); set3(T, SP, arch * k, 0, 0);
      set3(T, RH, -.12, lerp(1.4, 2.0, k), .10); set3(T, LH, .16, lerp(1.3, a === 'slide' ? 1.86 : 1.92, k), .12); set3(T, RP, -1, .3, -.2); set3(T, LP, 1, .3, -.2);
      const kick = a === 'slide' ? .22 * Math.exp(-t * 5) + .05 : .1; const hy = T[HIP + 1] * k; set3(T, LF, .12, hy + lerp(.1, .11, k), lerp(-.1, .02 - kick, k)); set3(T, RF, -.13, hy + lerp(.1, .15, k), lerp(-.35, -.02 - kick * .4, k)); T[LF + 3] = T[RF + 3] = 1.1 * k;
    } else if (a === 'getup') {
      const k = sat(t / p.actDur), e = smooth(k); key = 'getup'; T[BP] = lerp(1.40, 0, smooth(k * 1.25)); T[HIP + 1] = lerp(-.78, -.06, e) - Math.sin(k * Math.PI) * .04; T[SP] = lerp(-.2, .15, e) + Math.sin(k * Math.PI) * .35;
      set3(T, RH, -.24, lerp(1.35, 1.0, e), lerp(.38, .22, e)); set3(T, LH, .24, lerp(1.35, 1.0, e), lerp(.38, .22, e));
      const tuck = Math.sin(k * Math.PI), hy = -.70 * (1 - smooth(k * 1.6)); set3(T, LF, .14, hy + .085 + tuck * .30, lerp(-.05, 0, e) + tuck * .30); set3(T, RF, -.14, hy + .085 + tuck * .10, -.12 * tuck); T[LF + 3] = .5 * (1 - e); T[RF + 3] = 1.0 * (1 - e);
    } else if (a === 'celebrate') {
      const k = p.actData?.k ?? 0, c = this.t * (k === 1 ? 7.5 : 8.6), j = Math.max(0, Math.sin(c)); key = 'cel' + k;
      if (k === 0) { const u = j * .30; T[HIP + 1] = u - .08 * (1 - j); set3(T, RH, -.32, 1.92, .10); set3(T, LH, .32, 1.92, .10); set3(T, LF, .16, .085 + u, -.05 * j); set3(T, RF, -.16, .085 + u, -.12 * j); T[LF + 3] = T[RF + 3] = .6 * j; T[SP] = -.14; }
      else if (k === 1) { const q = Math.sin(c) * .5 + .5; T[HIP + 1] = -.12 * q; T[SP] = .10 + .22 * q; set3(T, RH, -.26, lerp(1.62, 1.18, q), .34); set3(T, LH, .24, 1.08, .20); set3(T, LF, .25, .085, .12); set3(T, RF, -.22, .085, -.10); T[SP + 1] = .25 * q; }
      else if (k === 3) { // spike: rear back, slam it, stare it down
        const w = smooth(t / .34), h = smooth((t - .40) / .13), e = smooth((t - .85) / .5); T[HIP + 1] = -.05 * w - .16 * h * (1 - e); T[SP] = lerp(lerp(0, -.30, w), .62, h) * (1 - e * .8); T[SP + 1] = lerp(-.45 * w, .35, h) * (1 - e); set3(T, RH, lerp(-.34, -.12, h), lerp(lerp(1.2, 1.98, w), .72, h) + e * .72, lerp(lerp(.2, -.16, w), .52, h) - e * .30); set3(T, LH, .42, lerp(1.35, 1.0, h) + e * .5, .15); set3(T, LF, .16, .085, .26 * w); set3(T, RF, -.17, .085, -.16); if (e > .9) { const q = Math.sin(this.t * 8) * .5 + .5; T[SP] += q * .10; } }
      else if (k === 4) { // high fives all round
        const q = Math.pow(Math.max(0, Math.sin(this.t * 5.2 + p.id * .4)), 3); T[HIP + 1] = -.05 + q * .05; T[HR] = .06 + q * .12; T[SP + 1] = .15 + q * .22; set3(T, RH, lerp(-.30, -.12, q), lerp(1.42, 1.86, q), lerp(.12, .50, q)); set3(T, LH, .24, 1.12, .16); set3(T, LF, .13, .085, -.10); set3(T, RF, -.14, .085, .20 * q + .04); }
      else if (k === 5) { const q = Math.sin(this.t * 2.4) * .5 + .5, s = smooth(t / .3); T[SP] = -.10 - .06 * q; T[HIP + 1] = -.10 * s; set3(T, RH, lerp(-.3, -.52, s), lerp(1.2, 1.62 + q * .04, s), .16); set3(T, LH, lerp(.3, .52, s), lerp(1.2, 1.62 + q * .04, s), .16); set3(T, RP, -1, -.7, 0); set3(T, LP, 1, -.7, 0); set3(T, LF, .27, .085, .04); set3(T, RF, -.27, .085, .04); }
      else { const q = Math.sin(this.t * 3); set3(T, RH, -.78, 1.46 + q * .1, .06); set3(T, LH, .78, 1.46 - q * .1, .06); T[SP + 2] = q * .14; T[SP] = -.12; T[HIP] = q * .05; set3(T, LF, .2, .085, 0); set3(T, RF, -.2, .085, 0); }
    } else if (a === 'sad') {
      const k = p.actData?.k ?? 0; key = 'sad' + k; const b = Math.sin(this.t * 2.6) * .012;
      if (k === 0) { set3(T, RH, -.10, 1.70, -.02); set3(T, LH, .10, 1.70, -.02); set3(T, RP, -1, .1, .25); set3(T, LP, 1, .1, .25); T[SP] = -.05 + b; }
      else if (k === 1) { set3(T, RH, -.185, 1.03, .04); set3(T, LH, .185, 1.03, .04); set3(T, RP, -1, 0, -.35); set3(T, LP, 1, 0, -.35); T[SP] = .16 + b; }
      else if (k === 3) { const q = Math.abs(Math.sin(this.t * 6.2)); set3(T, RH, -.05 - .10 * q, 1.18, .34); set3(T, LH, .05 + .10 * q, 1.18, .34); T[SP] = .06; T[HIP] = Math.sin(this.t * 1.6) * .03; }
      else { T[HIP + 1] = -.10; T[HIP + 2] = -.13; T[HR] = .55; T[SP] = .62 + b; set3(T, RH, -.14, .84, .43); set3(T, LH, .14, .84, .43); set3(T, RP, -1, 0, -.2); set3(T, LP, 1, 0, -.2); }
    } else if (a === 'stumble') {
      const u = sat(t / p.actDur), k = Math.sin(Math.PI * Math.min(1, u * 1.25)), f = Math.sin(t * 26) * .16 * k; key = 'stumble'; T[HIP + 1] -= .20 * k; T[HR] += .42 * k; T[SP] += .40 * k; T[HR + 2] += f * .6; mix3(T, LH, .52, .98 + f, .46, k); mix3(T, RH, -.50, .90 - f, .50, k); T[LF + 2] += .18 * k; T[RF + 1] += .10 * k * Math.max(0, f * 6);
    } else if (a === 'cross') {
      key = 'cross'; const b = Math.sin(this.t * 1.9) * .006; T[SP] = -.07; T[SP + 1] = .10; set3(T, RH, .10, 1.24 + b, .21); set3(T, LH, -.10, 1.18 + b, .25); set3(T, RP, -.55, -1, .05); set3(T, LP, .55, -1, .05); set3(T, LF, .17, .085, .02); set3(T, RF, -.17, .085, -.02);
    } else if (p.guard) {
      key = 'guard'; const b = Math.sin(this.t * 8 + p.id) * .015; T[HIP + 1] -= .13 - b; T[HR] += .16; T[SP] += .12; set3(T, LH, .40, 1.02, .34); set3(T, RH, -.40, 1.02, .34); set3(T, LP, .6, -.7, -1); set3(T, RP, -.6, -.7, -1); T[LF] += .09; T[RF] -= .09;
    } else if (p.marking) {
      key = 'mark'; const b = Math.sin(this.t * 9) * .02, s = Math.sin(this.t * 3.1 + p.id) * .10;
      T[HIP + 1] -= .15 - b; T[HR] += .12; T[SP] += .16; set3(T, LH, .66, 1.12 + s, .30); set3(T, RH, -.66, 1.12 - s, .30); T[LF] += .13; T[RF] -= .13; set3(T, LP, .5, -.6, -1); set3(T, RP, -.5, -.6, -1);
    }
    const st = Math.hypot(p.stepX, p.stepZ);
    if (has && st > .02 && (key === 'hold' || key.startsWith('th'))) {
      const c = Math.cos(this.yaw), sn = Math.sin(this.yaw), lx = p.stepX * c - p.stepZ * sn, lz = p.stepX * sn + p.stepZ * c, f = lx > 0 ? LF : RF, throwing = key !== 'hold';
      T[HIP] += lx * .62; T[HIP + 2] += lz * .62; T[HIP + 1] -= .13 * st; T[HR + 2] -= lx * .16; T[HR] += lz * .12;
      if (!throwing) { T[f] += lx * 1.05; T[f + 2] += lz * 1.05; T[f + 4] += clamp(lx, -.5, .5) * .6; } else { T[RF] += lx * .6; T[RF + 2] += lz * .6; }
    }
    this.stance = key === 'mark' || key === 'block' ? 1 : 0;
    return key;
  }

  /** Taking the disc in: overhead snatch, pancake at the chest, or a scoop off the grass; toes down near the line. */
  snare(p, t, T) {
    const D = p.actData, k = smooth(t / p.actDur), y = D.y / this.scale; let key = 'snare'; const hold = (o, x, yy, z, w) => mix3(T, o, x, yy, z, w);
    if (y > 1.72) { key += 'hi'; set3(T, RH, lerp(-.16, -.11, k), lerp(1.98, 1.16, k), lerp(.26, .34, k)); set3(T, LH, lerp(.34, .13, k), lerp(1.28, 1.15, k), lerp(.10, .33, k)); T[SP] = lerp(-.12, .06, k); set3(T, RP, -1, lerp(.2, -.35, k), -.4); }
    else if (y < .62) { key += 'lo'; const q = 1 - k; T[HIP + 1] -= .42 * q; T[SP] += .62 * q; T[HR] += .28 * q; set3(T, RH, lerp(-.10, -.11, k), lerp(.52, 1.12, k), lerp(.50, .34, k)); set3(T, LH, lerp(.10, .13, k), lerp(.50, 1.15, k), lerp(.52, .33, k)); }
    else { key += 'mid'; const q = 1 - smooth(t / (p.actDur * .7)), h = clamp(y, .85, 1.55); set3(T, RH, lerp(-.11, -.02, q), lerp(1.13, h - .055, q), lerp(.34, .50, q)); set3(T, LH, lerp(.13, .02, q), lerp(1.15, h + .075, q), lerp(.33, .48, q)); T[SP] += .16 * q; T[HIP + 1] -= .06 * q; }
    if (D.one && y <= 1.72) { hold(LH, .55, 1.42, -.10, 1 - k); T[SP + 1] += .3 * (1 - k); }
    if (D.toe) { key += 'toe'; const s = p.x > 0 ? 1 : -1, c = Math.cos(this.yaw), sn = Math.sin(this.yaw), ox = s * c, oz = s * sn, w = 1 - smooth((t - p.actDur * .6) / (p.actDur * .4)); T[HIP] += ox * .20 * w; T[HIP + 2] += oz * .20 * w; T[HR + 2] -= ox * .42 * w; T[HR] += oz * .42 * w; for (const [o, sd] of [[LF, 1], [RF, -1]]) { T[o] = sd * .10 - ox * .30 * w; T[o + 1] = .10; T[o + 2] = -oz * .30 * w + sd * .06; T[o + 3] = .9 * w; } }
    return key;
  }

  // -------------------------------------------------------------- update
  update(dt, m) {
    const p = this.p, cap = 15 * dt; this.t += dt; this.yaw = wrapPi(this.yaw + clamp(wrapPi(p.face - this.yaw), -cap, cap)); // bodies turn, they never snap
    this.locomotion(dt, m); const key = this.act(m);
    if (key !== this.key) { this.S.set(this.P); this.fade = 0; this.fadeDur = key[0] === 't' || key === 'lay' || key === 'jump' || key === 'block' ? .10 : key.startsWith('cel') || key.startsWith('sad') ? .30 : .17; this.key = key; }
    this.fade = Math.min(1, this.fade + dt / this.fadeDur); const w = smooth(this.fade), P = this.P, T = this.T, S = this.S;
    for (let i = 0; i < N; i++) P[i] = S[i] + (T[i] - S[i]) * w;
    this.settle(dt);
    // Hands go to the disc just before it arrives.
    const D = m.disc; let wl = 0, wr = 0;
    if (D.state === 'air' && m.phase === 'live' && p.act !== 'throw') {
      const ex = D.x + D.vx * .16, ez = D.z + D.vz * .16, r = Math.min(dist2(D.x, D.z, p.x, p.z), dist2(ex, ez, p.x, p.z));
      const lim = p.act === 'layout' ? 2.3 : 1.75; if (r < lim && p.act !== 'getup' && p.act !== 'slide' && m.time - (D.throwInfo?.at ?? 0) > .2) {
        const k = smooth((lim - r) / .8), c = Math.cos(this.yaw), s = Math.sin(this.yaw), lx = (D.x - p.x) * c - (D.z - p.z) * s;
        const two = Math.abs(lx) < .5 && D.y < 1.75 && p.act !== 'layout'; wl = two || lx > 0 ? k : 0; wr = two || lx <= 0 ? k : 0; this.tgt.set(D.x, D.y, D.z); this.two = two;
      }
    } else if (D.holder === p && (p.act === 'catch' || p.act === 'layout' || p.act === 'slide') && this.reachR + this.reachL > .1) { wr = p.act === 'catch' ? 0 : this.reachR; wl = 0; }
    this.rl = damp(this.rl, wl, wl ? 36 : 12, dt); this.rr = damp(this.rr, wr, wr ? 36 : 12, dt); this.reachL = damp(this.reachL, this.rl, 36, dt); this.reachR = damp(this.reachR, this.rr, 36, dt);
    this.solve(dt, m);
  }
  /** Weight on the pose: where a joint target would leap further than a body can, the leap is carried as an offset that dies away. */
  settle(dt) {
    const P = this.P, V = this.V, H = this.H ??= new Float32Array(N), R = this.R ??= new Float32Array(N), k = Math.exp(-13 * dt); if (this.fresh > 0 || dt <= 0) { if (dt > 0) this.fresh--; H.fill(0); V.fill(0); R.set(P); return; }
    for (let i = 0; i < BP; i++) { const step = P[i] - R[i], lim = i < LH ? .035 : i >= LP && i < LF ? .20 : i >= LF && (i - LF) % 5 > 2 ? .30 : .075, off = step - V[i]; R[i] = P[i]; H[i] *= k; if (Math.abs(off) > lim) { H[i] -= off - Math.sign(off) * lim; } V[i] = step; P[i] += H[i]; }
  }
  euler(o, k, q) { E.set(this.P[o] * k, this.P[o + 1] * k, this.P[o + 2] * k, 'YXZ'); return q.setFromEuler(E); }
  child(i) { const q = PAR[i]; return this.wp[i].copy(OFF[i]).multiplyScalar(this.scale).applyQuaternion(this.wq[q]).add(this.wp[q]); }
  limb(a, b, c, tgt, pole, l1, l2, iu, il) {
    const s = this.scale, A = this.wp[a]; l1 *= s; l2 *= s; d.copy(tgt).sub(A); let L = d.length(); const mx = (l1 + l2) * .9985; if (L > mx) L = mx; L = Math.max(L, Math.abs(l1 - l2) + .02); d.normalize();
    a1.copy(pole).addScaledVector(d, -pole.dot(d)); if (a1.lengthSq() < 1e-6) a1.set(0, 0, 1); a1.normalize();
    const ca = clamp((l1 * l1 + L * L - l2 * l2) / (2 * l1 * L), -1, 1), sa = Math.sqrt(1 - ca * ca);
    a2.copy(d).multiplyScalar(ca).addScaledVector(a1, sa); this.wp[b].copy(A).addScaledVector(a2, l1); this.wp[c].copy(A).addScaledVector(d, L); a3.copy(this.wp[c]).sub(this.wp[b]);
    // Keep the twist reference tied to the bend plane so knees and elbows never flip.
    this.wq[a].copy(frame(a2, a1, q1)).multiply(iu); this.wq[b].copy(frame(a3, a1, q1)).multiply(il);
  }
  solve(dt, m) {
    const P = this.P, p = this.p, s = this.scale, wp = this.wp, wq = this.wq, root = _r.set(p.x, p.y, p.z);
    qy.setFromAxisAngle(Y, this.yaw); E.set(P[BP], 0, P[BR], 'YXZ'); qb.copy(qy).multiply(q2.setFromEuler(E));
    hipC.set(P[HIP], .97 + P[HIP + 1], P[HIP + 2]); wp[0].copy(hipC).multiplyScalar(s).applyQuaternion(qy).add(root);
    wq[0].copy(qb).multiply(this.euler(HR, 1, q1));
    this.child(B.spine); wq[B.spine].copy(wq[0]).multiply(this.euler(SP, .45, q1)); this.child(B.chest); wq[B.chest].copy(wq[B.spine]).multiply(this.euler(SP, .55, q1));
    const Qc = wq[B.chest], Pc = wp[B.chest];
    // Head tracks the play.
    const D = m.disc, H = D.holder; let tx = D.x, ty = D.y, tz = D.z; if (H === p) { const f = 12; tx = p.x + Math.sin(this.yaw) * f; tz = p.z + Math.cos(this.yaw) * f; ty = 1.4; }
    if (m.phase === 'goal' && H) { tx = H.x; tz = H.z; ty = 1.6; if (H === p || p.team !== H.team) { tx = p.x + Math.sin(this.yaw) * 5; tz = p.z + Math.cos(this.yaw) * 5; ty = p.team === H.team ? 2.0 : .2; } }
    this.child(B.neck); a1.set(tx, ty, tz).sub(wp[B.neck]); const hy = wrapPi(Math.atan2(a1.x, a1.z) - this.yaw), over = Math.abs(hy) > 2.1 ? .25 : 1, yw = this.yaw + clamp(hy, -1.3, 1.3) * over, el = clamp(Math.atan2(a1.y, Math.hypot(a1.x, a1.z)) * over, -.22, .75);
    a1.set(Math.sin(yw) * Math.cos(el), Math.sin(el), Math.cos(yw) * Math.cos(el)).applyQuaternion(q1.copy(Qc).invert()); let ly = clamp(Math.atan2(a1.x, a1.z), -1.3, 1.3), lp = clamp(-Math.atan2(a1.y, Math.hypot(a1.x, a1.z)), -.95, .55);
    if (P[BP] > .7) lp = clamp(lp, -1, -.35);
    this.lookY = damp(this.lookY, ly, 9, dt); this.lookP = damp(this.lookP, lp, 9, dt);
    E.set(this.lookP * .4, this.lookY * .42, 0, 'YXZ'); wq[B.neck].copy(Qc).multiply(q1.setFromEuler(E)); this.child(B.head); E.set(this.lookP * .6, this.lookY * .58, 0, 'YXZ'); wq[B.head].copy(wq[B.neck]).multiply(q1.setFromEuler(E));
    // Arms
    for (let i = 0; i < 2; i++) {
      const L = i === 0, o = L ? LH : RH, c = L ? B.clavL : B.clavR, u = c + 1, sd = L ? 1 : -1, w = L ? this.reachL : this.reachR;
      hand.set(P[o], P[o + 1], P[o + 2]).sub(REST[B.chest]).multiplyScalar(s).applyQuaternion(Qc).add(Pc);
      if (w > .001) { a1.copy(this.tgt); if (this.two) { a1.y += L ? .035 : -.045; } a2.copy(Pc).sub(a1).normalize(); a1.addScaledVector(a2, .13); hand.lerp(a1, w); }
      if (dt > 0) { const A = this.arm[i]; a1.copy(hand).sub(Pc); if (A.n > 1) { a2.copy(a1).sub(A.p); a3.copy(a2).sub(A.v); const j = a3.length(), lim = .11; A.h.multiplyScalar(Math.exp(-15 * dt)); if (j > lim) A.h.addScaledVector(a3, lim / j - 1); A.v.copy(a2); } else { if (A.n) A.v.copy(a1).sub(A.p); A.h.set(0, 0, 0); A.n++; } A.p.copy(a1); hand.add(A.h); }
      a1.copy(hand).sub(Pc).applyQuaternion(q1.copy(Qc).invert()); const lift = sat((a1.y - .10) / .55), fw = clamp(a1.z / .6, -.5, 1);
      this.child(c); E.set(0, -sd * fw * .22, sd * lift * .42, 'YXZ'); wq[c].copy(Qc).multiply(q1.setFromEuler(E)); this.child(u);
      pole.set(P[L ? LP : RP], P[(L ? LP : RP) + 1], P[(L ? LP : RP) + 2]);
      { const e = this.arm[i].e; if (e.lengthSq() < .01 || this.arm[i].n < 2) e.copy(pole); else if (dt > 0) { a1.copy(hand).sub(wp[u]).applyQuaternion(q1.copy(Qc).invert()).normalize(); pole.addScaledVector(a1, -pole.dot(a1)); if (pole.lengthSq() > .02) e.lerp(pole.normalize(), 1 - Math.exp(-16 * dt)); } pole.copy(e); } // elbows swing round, they never flip
      pole.applyQuaternion(Qc);
      this.limb(u, u + 1, u + 2, hand, pole, UPPER, FORE, L ? IQ.uL : IQ.uR, L ? IQ.fL : IQ.fR); wq[u + 2].copy(wq[u + 1]);
    }
    // Legs
    for (let i = 0; i < 2; i++) {
      const L = i === 0, o = L ? LF : RF, t = L ? B.thighL : B.thighR, sd = L ? 1 : -1; this.child(t);
      hand.set(P[o], P[o + 1], P[o + 2]).sub(hipC).multiplyScalar(s).applyQuaternion(qb).add(wp[0]);
      if (P[BP] < .4 && p.y <= 0) hand.y = Math.max(hand.y, .075 * s);
      E.set(0, P[o + 4] + P[HR + 1] * .5, 0, 'YXZ'); q2.copy(qb).multiply(q1.setFromEuler(E)); pole.set(sd * .10, 0, 1).applyQuaternion(q2);
      this.limb(t, t + 1, t + 2, hand, pole, THIGH, SHIN, L ? IQ.tL : IQ.tR, L ? IQ.sL : IQ.sR);
      wq[t + 2].copy(q2).multiply(q1.setFromAxisAngle(X, P[o + 3])); this.child(t + 3); wq[t + 3].copy(wq[t + 2]).multiply(q1.setFromAxisAngle(X, -Math.max(0, P[o + 3]) * (P[o + 1] < .24 ? .85 : .2)));
    }
    // Never let the body sink into the turf during dives.
    const floor = .10; if (P[BP] > .4) { let lo = 9; for (const b of [B.chest, B.head, B.hips]) lo = Math.min(lo, wp[b].y - (b === B.head ? .05 : .11)); if (lo < floor - .10) for (const v of wp) v.y += floor - .10 - lo; }
    // Disc in the right hand
    const f = wq[B.farmR]; a1.set(-ARM_DIR[0], ARM_DIR[1], 0).applyQuaternion(f); this.handR.copy(wp[B.handR]).addScaledVector(a1, .09 * s);
    const type = p.actData?.type || p.throwSide, hammer = this.key === 'thhammer'; this.discPos.copy(wp[B.handR]).addScaledVector(a1, .20 * s);
    if (this.key === 'cel3' && p.actT > .5) { // the spiked disc lies where it was thrown
      const k = sat((p.actT - .5) / .10); a2.set(p.x + Math.sin(this.yaw) * .75 + Math.cos(this.yaw) * -.2, .03, p.z + Math.cos(this.yaw) * .75 + Math.sin(this.yaw) * .2); this.discPos.lerp(a2, k); this.discN.lerp(Y, k).normalize(); return this.write(); }
    a2.set(0, 1, 0); if (hammer) a2.set(-.9, .1, 0).applyQuaternion(qy); else if (type === 'backhand' && this.key.startsWith('th')) a2.set(-.1, 1, 0).applyQuaternion(qy);
    a2.addScaledVector(a1, -a2.dot(a1)).normalize(); this.discN.lerp(a2, 1 - Math.exp(-20 * dt)).normalize(); this.write();
  }
  write() {
    const wp = this.wp, wq = this.wq;
    for (let i = 0, o = 0; i < NB; i++, o += 7) { const v = wp[i], q = wq[i], A = this.pose; A[o] = v.x; A[o + 1] = v.y; A[o + 2] = v.z; A[o + 3] = q.x; A[o + 4] = q.y; A[o + 5] = q.z; A[o + 6] = q.w; }
  }
}
const _r = V(), qy = Q(), qb = Q(), hipC = V(), hand = V(), pole = V();
