// A person in the world: body, health, reactions. Movement and combat are shared by the player, enemies and civilians.
import { clamp, lerp, damp, dampAngle, wrapPi, sub, add, mul, mad, norm, len, yawDir, dirYaw, quat, mat4, smooth } from '../math.js';
import { Animator } from '../skeleton.js';
import { GUARD, STAND, LIE, SURRENDER, HEAVY, COWER } from '../clips.js';
import { CL, BLOCK, DIZZY, HELDV, CLINCH } from '../combatclips.js';
import { MOVES, POSTURE, FREEZE } from './moves.js';
export { MOVES };
import { props } from './props.js';
import { follow, strip } from './gear.js';
export const flat = (a, b) => Math.hypot(a[0] - b[0], a[2] - b[2]);
const KIND = {
  nobody: { hp: 100, r: .36, walk: 2.1, run: 6.1, idle: HEAVY, col: [.42, .06, .05] }, eddie: { hp: 100, r: .32, walk: 1.65, run: 3.6 }, breaker: { hp: 86, prop: 'pipe', guard: GUARD }, hook: { hp: 74, prop: 'hook', guard: GUARD, run: 4.9 }, gunner: { hp: 52, prop: 'gun', guard: GUARD }, brute: { hp: 230, r: .55, prop: 'club', guard: HEAVY, run: 3.4, walk: 1.3, armor: .55, h: 2.1 }, shield: { hp: 96, prop: 'shield', propL: 1, guard: GUARD }, mara: { hp: 90, guard: GUARD, prop: 'tool' }, danny: { hp: 30, h: 1.45, r: .27, walk: 1.5, run: 3.9 }, heron: { h: 2.2 },
};
let uid = 0;
export class Actor {
  constructor(G, id, ch, pos, yaw = 0, o = {}) {
    const k = o.kind || KIND[id] || {}; Object.assign(this, { G, id, uid: ++uid, mesh: ch.mesh, pos: [...pos], yaw, hp: k.hp || 40, maxhp: k.hp || 40, r: k.r || .31, h: k.h || 1.75, walk: k.walk || 1.45, run: k.run || 4.4, team: 'civ', state: 'free', t: 0, vel: [0, 0, 0], want: null, wantSpeed: 0, kv: [0, 0, 0], armor: k.armor || 0, tags: {}, guardP: k.guard || GUARD, idleP: k.idle || STAND, turn: 11, vis: true, face: null, brain: null, blk: 0, stag: 0, inv: 0, moveT: 0, frz: 0, rally: 0, rallyT: 0, blkN: 0, pm: POSTURE[id] || 50 }, o);
    this.an = new Animator(ch.meta); this.an.idle = this.idleP; this.an.cur = new Float32Array(this.idleP); this.rig = this.an.rig; this.big = this.h > 2; if (o.hp) this.maxhp = o.hp; this.prev = new Float32Array(32 * 12); this.lateQ = []; this.prop = null; if (o.prop !== null && (o.prop || (k.prop && this.team === 'foe'))) this.hold(o.prop || k.prop);
    this.r3 = { mesh: this.mesh, bones: this.rig.out, prev: this.prev, center: [...pos], rad: 2.2, emblem: id === 'nobody', dirt: o.dirt ?? .25, caps: null, tint: o.tint, fade: 1 }; this.stepPh = 0; this.anim(1 / 60); this.prev.set(this.rig.out);
  }
  hold(n, left) { this.unhold(); if (!n) return; const m = mat4.id(); this.prop = { n, left: left ?? n === 'shield', d: { mesh: props()[n], m, pm: mat4.id(), rad: 3 } }; this.G.dynamics.push(this.prop.d); }
  unhold() { if (this.prop) { const i = this.G.dynamics.indexOf(this.prop.d); if (i >= 0) this.G.dynamics.splice(i, 1); this.prop = null; } }
  get alive() { return this.state !== 'ko' && !this.gone; }
  get fighting() { return this.alive && this.state !== 'yield'; }
  get dir() { return yawDir(this.yaw); }
  busy() { return this.state !== 'free'; }
  set(st, t = 0) { this.state = st; this.t = t; }
  at(b = 'chest') { return this.rig.at(b); }
  goTo(p, sp, stop = .3) { this.path = null; this.goal = p ? { p, sp: sp || this.walk, stop } : null; }
  // Attack with a named move; closes on the target during the wind-up.
  attack(n, tgt, rate = 1) {
    const m = MOVES[n]; if (this.state !== 'free' || !m) return false; this.move = m; this.mn = n; this.rate = rate * (m.rate || 1); this.hits = new Set(); this.chg = 0; this.landed = false; this.set('attack');
    this.an.play(CL[m.clip], { fade: this.isPlayer ? .05 : .09, rate: this.rate, hold: false }); this.tgt = tgt; if (tgt) this.yaw = this.isPlayer ? this.yaw : dirYaw(sub(tgt.pos, this.pos)); this.G.audio?.whoosh(this.pos, m.big ? .7 : 1.1); if (this.isPlayer) this.G.onSwing?.(this, tgt, m); return true;
  }
  // Take a blow. Returns miss | block | parry | armor | stag | down | hit | ko.
  hurt(dmg, from, m, src) {
    if (!this.alive || this.inv > 0) return 'miss'; const G = this.G, d = norm([this.pos[0] - from[0], 0, this.pos[2] - from[2]]), front = Math.cos(wrapPi(dirYaw(mul(d, -1)) - this.yaw)), at = add(mad(this.pos, d, -.22), [0, this.h * (m.at === 'gut' ? .6 : .86), 0]);
    if (this.state === 'guard' && front > -.05 && !m.shot) { const r = this.isPlayer ? G.guarded(this, dmg, d, m, src, at) : this.guarded(dmg, d, m, src, at); if (r) return r; }
    if (this.id === 'shield' && this.state === 'free' && this.blk > 0 && front > .3 && !(m.brk >= 1)) return this.guarded(dmg, d, m, src, at);
    const low = this.state === 'down' || (this.state === 'rise' && !this.isPlayer), open = this.state === 'stag', K = m.w ?? 1, mine = src?.isPlayer;
    let k = this.armor && !open ? 1 - this.armor : open ? 1.25 : 1; if (low && !m.low) k *= .55; this.hp -= dmg * k; this.r3.flash = 1; this.lastHit = src; this.hitAgo = 0;
    this.kv = mul(d, (m.push || 2) * (this.armor && !open ? .3 : 1)); this.walled = false; this.byPlayer = !!mine; if (!this.scripted) this.stag += dmg * (m.pz || 1) * (this.armor && !open ? .75 : 1);
    if (this.isPlayer) { this.rally = Math.min(this.maxhp - this.hp, this.rally * .5 + dmg * .55); this.rallyT = 2.6; }
    G.fx.hit(at, d, dmg, this.id === 'nobody', K); G.audio?.hit(this.pos, dmg, this.armor && !open ? 'armor' : m.at === 'gut' ? 'body' : 'head', K); if (this.team === 'foe' && Math.random() < .5) G.audio?.grunt(this.pos, this.big ? .7 : 1);
    if (this.hp <= 0) { if (this.essential) { this.hp = 1; } else { this.ko(d, m); return 'ko'; } }
    if (low) { if (this.state === 'down' && (this.lowN = (this.lowN || 0) + 1) < 3) this.downT = Math.max(this.downT, this.t + .45); return 'hit'; }
    if (this.armor && !open) { if (this.stag >= this.pm) { this.open(2.6); return 'stag'; } return 'armor'; }
    if (m.hit === 'fall' || m.hit === 'spin' || m.hit === 'crumple') { this.knock(d, m); return 'down'; }
    if (this.stag >= this.pm) { if (this.team === 'foe') { this.open(2.3); return 'stag'; } this.knock(d, m); return 'down'; }
    if (open) { this.an.play(CL[m.hit] || CL.hitF, { fade: .04 }); this.stT = Math.max(this.stT, this.t + .5); return 'hit'; }
    this.set('hit'); this.hitT = this.isPlayer ? .26 : .34 + K * .07; this.an.play(CL[m.hit] || CL.hitF, { fade: .03, rate: this.isPlayer ? 1.2 : 1 }); return 'hit';
  }
  // Posture gone: hands down, open to anything.
  open(t = 2) { this.stag = 0; this.set('stag'); this.stT = t; this.an.play(CL.gut, { rate: .8, fade: .06 }); this.keepIdle = false; this.G.onOpen?.(this); }
  knock(d, m) { this.stag = 0; const back = Math.cos(wrapPi(dirYaw(mul(d, -1)) - this.yaw)) < -.2, n = m.hit === 'crumple' ? 'crumple' : m.hit === 'spin' ? 'spin' : back ? 'fallF' : 'fall'; this.prone = n !== 'fall'; if (n === 'fall') this.yaw = dirYaw(mul(d, -1)); else if (n === 'fallF' || n === 'spin') this.yaw = dirYaw(d); this.set('down'); this.lowN = 0; this.downT = (this.isPlayer ? .8 : 1.25) + Math.random() * .5; this.an.play(CL[n], { fade: .05, hold: true }); if ((m.push || 0) >= 8 && this.byPlayer) this.missile = .4; }
  // A raised guard, for anyone but the player. Two blocked blows and he answers.
  guarded(dmg, d, m, src, at) {
    const G = this.G; if ((m.brk || 0) >= 1) { if (this.state === 'guard' || this.id === 'shield') { this.kv = mul(d, 3.5); this.hp = Math.max(1, this.hp - dmg * .35); G.fx.burst(at, .5, [1.5, 1.2, .8]); G.audio?.clang(this.pos); this.guardT = 0; this.open(1.7); if (src?.isPlayer) G.tip('gb', 'Guard broken. He is open: HEAVY to finish it.'); return 'stag'; } }
    this.kv = mul(d, 1.8); this.blkN++; this.an.play(CL.blockHit, { fade: .02 }); G.fx.spark(at, mul(d, -1), 7); if (this.prop) G.audio?.clang(this.pos, .7); else G.audio?.hit(this.pos, 5, 'block', 0); if (this.id !== 'shield' && this.blkN >= 2) { this.blkN = 0; this.riposteT = .16; } else if (this.id === 'shield') this.blkN = 0; return 'block';
  }
  // His blow was caught.
  parried(d) { this.stag += 46; this.kv = mul(d, 2.6); this.r3.flash = .8; if (this.armor && this.stag < this.pm) { this.set('hit'); this.hitT = .75; this.an.play(CL.parried, { fade: .04, rate: 1.2 }); return; } const full = this.stag >= this.pm; if (full) this.stag = 0; this.set('stag'); this.stT = full ? 2.5 : 1.35; this.an.play(CL.parried, { fade: .04 }); if (full) this.G.onOpen?.(this); }
  // Thrown or knocked into something that does not move.
  slam(n, sp) {
    const G = this.G; this.walled = true; this.kv = [0, 0, 0]; this.missile = 0; const p = add(mad(this.pos, n, -this.r * .8), [0, this.h * .62, 0]); G.fx.burst(p, .75, [1.7, 1.4, 1]); G.fx.dust(this.pos, 8); G.audio?.thud(this.pos, 1); G.audio?.hit(this.pos, 26, 'wall', 2); G.shake(.45); if (this.byPlayer) { G.freeze(this, .11); G.gainNerve(6); G.stats.walls = (G.stats.walls || 0) + 1; }
    this.hp -= (this.isPlayer ? 3 : 7) + sp * (this.isPlayer ? .5 : 1.35); if (this.hp <= 0) { if (this.essential) this.hp = 1; else { this.ko(mul(n, 1), { hit: 'crumple' }); return; } } if (this.isPlayer) { this.set('hit'); this.hitT = .5; this.an.play(CL.wallhit, { fade: .03, rate: 1.6 }); return; } this.yaw = dirYaw(n); this.stag = 0; this.set('stag'); this.stT = 1.9; this.an.play(CL.wallhit, { fade: .03 }); G.onOpen?.(this);
  }
  ko(d, m = {}) {
    this.hp = 0; const back = d && Math.cos(wrapPi(dirYaw(mul(d, -1)) - this.yaw)) < -.2, was = this.state === 'down'; this.set('ko'); const n = m.hit === 'spin' ? 'spin' : back ? 'fallF' : m.at === 'gut' || m.hit === 'crumple' ? 'crumple' : 'fall'; if (!was) { if (d) this.yaw = n === 'fallF' || n === 'spin' ? dirYaw(d) : dirYaw(mul(d, -1)); this.prone = n !== 'fall'; this.an.play(CL[n], { fade: .06, hold: true }); } this.an.lid = .9; if ((m.push || 0) >= 8 && this.byPlayer) this.missile = .4; this.G.onKO?.(this);
    if (this.prop && this.prop.n !== 'shield') { const n = this.prop.n; this.unhold(); this.G.dropArm?.(this.pos, n); if (Math.random() < .5) this.G.dropScrap?.(this.pos); }
  }
  yieldUp() { this.set('yield'); this.want = null; this.goal = null; this.unhold(); this.an.setIdle(SURRENDER, .5); this.an.stop(.2); this.G.onYield?.(this); }
  revive(hp = 30) { this.hp = hp; this.rally = 0; this.stag = 0; this.an.lid = 0; this.set('rise'); this.an.play(this.prone ? CL.getupF : CL.getup, { fade: .1 }); }
  update(dt) {
    const G = this.G; if (this.frz > 0) { this.frz -= G.raw || dt; dt *= .03; } this.t += dt; this.hitAgo = (this.hitAgo ?? 9) + dt; this.prev.set(this.rig.out); if (this.isPlayer && this.rally > 0 && (this.rallyT -= dt) < 0) this.rally = Math.max(0, this.rally - dt * 16); if (this.riposteT > 0 && (this.riposteT -= dt) <= 0 && this.state === 'guard') { this.set('free'); this.guardT = 0; const T = G.foeTarget?.(this); if (T && flat(T.pos, this.pos) < 2.4) { this.attack(this.prop && this.prop.n !== 'gun' ? 'eBack' : 'eHook2', T, 1.05); if (this.ai) this.ai.st = 'swing'; } } this.inv = Math.max(0, this.inv - dt); this.r3.flash = Math.max(0, (this.r3.flash || 0) - (this.G.raw || dt) * 8); if (this.hitAgo > 1.3) this.stag = Math.max(0, this.stag - dt * 16); if (!this.scripted) this.brain?.(this, dt); else if (this.G.tokens.has(this)) this.G.tokens.delete(this);
    if (this.goal) { // follow path to goal
      const g = this.goal, tp = Array.isArray(g.p) ? g.p : g.p.pos; if (flat(this.pos, tp) < g.stop) { this.goal = null; this.want = null; this.arrived = true; } else { this.arrived = false; if (!this.path || (this.rp = (this.rp || 0) - dt) < 0) { this.rp = 1.6 + Math.random() * .8; const nv = G.nav; this.path = !nv || nv.clear(this.pos, tp) ? [this.pos, tp] : nv.path(this.pos, tp) || [this.pos, tp]; this.pi = 1; } while (this.pi < this.path.length - 1 && flat(this.pos, this.path[this.pi]) < .55) this.pi++; const q = this.pi >= this.path.length - 1 ? tp : this.path[this.pi], d = [q[0] - this.pos[0], 0, q[2] - this.pos[2]]; this.want = norm(d); this.wantSpeed = g.sp; if (flat(this.pos, this.lp || [1e9, 0, 0]) > .25) { this.lp = [...this.pos]; this.stuck = 0; } else if ((this.stuck = (this.stuck || 0) + dt) > 1.1) { this.stuck = 0; this.path = null; this.rp = 0; { const k = G.nav?.snap(this.pos[0] + (Math.random() - .5) * 2, this.pos[2] + (Math.random() - .5) * 2, 3); if (k >= 0 && k !== undefined) { const P = G.nav.pos(k); this.kv = mul(norm(sub(P, this.pos)), 3); } } } } }
    let sp = 0, mv = [0, 0, 0]; const S = this.state;
    if (S === 'free' || S === 'carry' || S === 'guard' || S === 'clinch') { if (S === 'guard' && !this.isPlayer && (this.guardT -= dt) <= 0 && !(this.riposteT > 0)) this.set('free'); if (this.want && this.wantSpeed > 0) { this.cs = damp(this.cs || 0, this.wantSpeed, 9, dt); mv = mul(this.want, this.cs); if (this.face) this.yaw = dampAngle(this.yaw, dirYaw(sub(this.face.pos || this.face, this.pos)), this.turn, dt); else this.yaw = dampAngle(this.yaw, dirYaw(this.want), this.turn, dt); } else { this.cs = damp(this.cs || 0, 0, 12, dt); if (this.cs > .05 && this.lw) mv = mul(this.lw, this.cs); if (this.face) this.yaw = dampAngle(this.yaw, dirYaw(sub(this.face.pos || this.face, this.pos)), 7, dt); } if (this.want) this.lw = this.want; }
    else if (S === 'attack') { const m = this.move, T = (this.an.act?.t ?? 9), [a, b] = m.t || [0, 9]; if (this.tgt && T < a) this.yaw = dampAngle(this.yaw, dirYaw(sub(this.tgt.pos, this.pos)), this.isPlayer ? 20 : 6, dt); if (m === MOVES.eCharge) { mv = mul(this.dir, 7.5); if (this.t > 1.5 || this.hitWall) { if (this.hitWall) { this.hitWall = false; this.stag = 0; this.set('stag'); this.stT = 2.2; this.an.play(CL.gut, { rate: .3 }); G.shake(.5); G.audio?.thud(this.pos); G.fx.dust(this.pos, 8); } else { this.set('free'); this.an.stop(); } } else G.strike(this); } else {
      if (this.isPlayer && m.charge && T >= m.charge && this.chg < .75 && G.input?.is('heavy') && !G.nohold) { this.chg += dt; this.an.act.t -= dt * this.an.act.rate; if (this.chg > .1) G.fx.gather(this.at('handR'), this.chg); if (this.chg >= .75 || (this.chg > .4 && !G.input.is('heavy'))) { /* released below */ } }
      else if (this.isPlayer && m.charge && this.chg > .3 && T < a) { const c = this.chg; this.set('free'); this.an.act = null; this.attack('hay', this.tgt, 1.35); if (this.an.act) this.an.act.t = .22; this.dmgK = .8 + c * .7; this.chg = 9; G.audio?.effort(this.pos); }
      if (T < a && T > a * .2) { if (this.tgt && m.reach) { const gone = flat(this.pos, this.tgt.pos) - m.reach - Math.max(0, (this.tgt.r || .3) - .3), left = Math.max(.03, (a - T) / this.rate); mv = mul(norm([this.tgt.pos[0] - this.pos[0], 0, this.tgt.pos[2] - this.pos[2]]), clamp(gone / left, -1.5, this.isPlayer ? 11.5 : m.lunge || 3)); } else mv = mul(this.dir, m.lunge || 2.4); } else if (T >= a && T < b && m.lunge > 6) mv = mul(this.dir, m.lunge);
      if (m === MOVES.clear && T < b) this.yaw += dt * this.rate * 12.6;
      if (T >= a - .05 && T <= b) G.trail?.(this, m); if (T >= a && T <= b) G.strike(this); if (!this.an.act || (this.isPlayer && T > b + (this.landed ? .015 : .07) && this.queued)) { this.set('free'); if (this.an.act && !this.queued) this.an.stop(); } } }
    else if (S === 'dodge') { const L = this.dodgeL || .4; mv = mul(this.dd, lerp(this.dodgeV || 9.2, 1.6, smooth(0, L, this.t))); if (this.t > L || (this.t > L * .62 && this.queued)) this.set('free'); } else if (S === 'hit') { if (this.t > this.hitT) this.set('free'); } else if (S === 'stag') { this.an.setIdle(DIZZY, .15); if (this.t > this.stT) { this.set('free'); this.an.stop(); } } else if (S === 'down') { if (this.t > this.downT) { this.set('rise'); this.an.play(this.prone ? CL.getupF : CL.getup, { fade: .12, rate: this.isPlayer ? 1.7 : 1.15 }); this.inv = this.isPlayer ? .7 : .35; } } else if (S === 'rise') { if (!this.an.act) this.set('free'); }
    const kl = len(this.kv); if (kl > .05) { mv = add(mv, this.kv); this.kv = mul(this.kv, Math.exp(-dt * (S === 'down' || S === 'ko' ? 4.4 : 7))); }
    if (S !== 'held' && S !== 'script' && S !== 'finish') { this.vy = this.ground === false ? (this.vy || 0) - 18 * dt : -1; const hs = Math.hypot(mv[0], mv[2]); if (hs > .01 || this.ground !== true || (this.idleT = (this.idleT || 0) + dt) > .5) { this.idleT = 0; const near = G.cam && flat(this.pos, G.cam.pos) < 60; if (near || this.isPlayer) { const r = G.phys.move(this.pos, this.r, this.h, [mv[0] * dt, this.vy * dt, mv[2] * dt], { airborne: this.vy < -2 }); if (this.move === MOVES.eCharge && S === 'attack' && r.wall && r.wall[0] * this.dir[0] + r.wall[2] * this.dir[2] < -.6) this.hitWall = true; sp = Math.hypot(r.p[0] - this.pos[0], r.p[2] - this.pos[2]) / Math.max(dt, 1e-4); if (r.wall && kl > 3.2 && !this.walled && (this.team === 'foe' || this.isPlayer) && ['hit', 'down', 'stag'].includes(this.state) && (this.kv[0] * r.wall[0] + this.kv[2] * r.wall[2]) / kl < -.5) { this.pos = r.p; this.slam(r.wall, kl); r.p = this.pos; } this.pos = r.p; this.ground = r.ground; if (this.pos[1] < -1.6) G.onFall?.(this); if (this.pos[1] < -9) { this.pos[1] = 0; } } else { this.pos = [this.pos[0] + mv[0] * dt, this.pos[1], this.pos[2] + mv[2] * dt]; sp = hs; } }
      // Soft separation between bodies.
      if (S !== 'ko' && S !== 'down') for (const b of G.actors) { if (b === this || !b.alive || b.state === 'down' || b.state === 'held' || b.ghost || this.ghost) continue; const d = flat(this.pos, b.pos), m = this.r + b.r + .08; if (d < m && d > 1e-3 && Math.abs(b.pos[1] - this.pos[1]) < 1.5) { const k = (m - d) * (this.isPlayer ? .35 : .5); this.pos[0] += (this.pos[0] - b.pos[0]) / d * k; this.pos[2] += (this.pos[2] - b.pos[2]) / d * k; } } }
    const an = this.an; an.speed = S === 'free' || S === 'carry' || S === 'guard' || S === 'clinch' ? damp(an.speed, Math.min(sp, 8), 14, dt) : S === 'script' ? an.speed : damp(an.speed, 0, 20, dt); if (sp > .1 && (S === 'free' || S === 'carry' || S === 'guard' || S === 'clinch')) { const a = wrapPi(dirYaw(mv) - this.yaw); an.dir = [Math.sin(a), Math.cos(a)]; } else if (S !== 'script') an.dir = [0, 1];
    if (S === 'guard') an.setIdle(BLOCK, .07); else if (S === 'clinch') an.setIdle(CLINCH, .1); else if (S === 'held') an.setIdle(HELDV, .1); an.style.arm = S === 'guard' || S === 'clinch' ? 0 : this.combat && an.speed < 4.4 ? .25 : 1;
    if (S === 'free' && !this.keepIdle && this.state !== 'yield') { const foe = this.combat && this.fighting; an.setIdle(foe ? this.guardP : this.idleP, .3); }
    this.anim(dt); const ph = Math.floor(an.phase * 2); if (an.speed > .5 && ph !== this.stepPh) { this.stepPh = ph; if (this.isPlayer || (G.cam && flat(this.pos, G.cam.pos) < 12)) G.audio?.step(this.pos, an.speed, G.world?.footstep, this.isPlayer || this.big ? 1 : .45); if (this.id === 'nobody' && an.speed > 4) G.fx.dust(this.pos, 1, true); }
  }
  anim(dt) {
    if (this.lookAt) { const p = this.lookAt.pos ? this.lookAt.at('head') : this.lookAt, d = sub(p, this.at('head')), y = wrapPi(dirYaw(d) - this.yaw); this.an.lookT = Math.abs(y) < 1.9 ? [clamp(y, -1.1, 1.1), clamp(-Math.atan2(d[1], Math.hypot(d[0], d[2])), -.5, .5)] : null; } else this.an.lookT = null;
    let fy = [0, 0]; if (this.ground && this.G.phys && this.isPlayer && this.an.speed < 1.2 && this.state === 'free') { for (const [i, S] of [[0, 'footL'], [1, 'footR']]) { const f = this.at(S), g = this.G.phys.ground(f[0], this.pos[1], f[2], .45, .5); fy[i] = g === null ? 0 : clamp(g - this.pos[1], -.22, .3); } } this.fy = [damp(this.fy?.[0] || 0, fy[0], 12, dt), damp(this.fy?.[1] || 0, fy[1], 12, dt)];
    const jt = this.frz > 0 && this.jit ? Math.sin(this.G.time * 160) * this.jit * this.frz : 0; this.an.update(dt, { pos: add(this.pos, [jt, this.lift || 0, jt * .6]), yaw: this.yaw, footY: this.fy, ...(this.ik || {}) }); const r = this.r3; r.center = [this.pos[0], this.pos[1] + 1, this.pos[2]]; r.caps = this.rig.caps(this.isPlayer); r.hidden = !this.vis;
    const G = this.G; if (G.dimLate > 0) { this.lateQ.push(new Float32Array(this.rig.out)); if (this.lateQ.length > 14) this.lateQ.shift(); r.late = this.lateQ[0]; r.lateShadow = true; } else if (this.lateQ.length) { this.lateQ.length = 0; r.lateShadow = false; r.late = null; }
    if (this.att) follow(this);
    if (this.prop) { const P = this.prop, h = P.left ? 'handL' : 'handR', q = this.rig.rot(h), p = this.rig.at(h), s = P.left ? 1 : -1; P.d.pm.set(P.d.m); let Q, o; if (P.n === 'shield') { Q = quat.mul(quat.axis([0, 1, 0], this.yaw), quat.euler(.05, .15, 0)); o = add(p, quat.rot(Q, [0, .05, .1])); } else { const down = quat.rot(q, [.59 * s, -.81, 0]); o = mad(p, down, .075); const fwd = P.n === 'gun' ? quat.rot(q, [.59 * s, -.81, .15]) : quat.rot(q, [0, .1, 1]); Q = quat.between([0, 0, 1], fwd); } mat4.trs(o, Q, 1, P.d.m); P.d.hidden = !this.vis; }
  }
  remove() { this.gone = true; this.unhold(); if (this.att) strip(this.G, this); const i = this.G.actors.indexOf(this); if (i >= 0) this.G.actors.splice(i, 1); }
}
void FREEZE; void COWER; void LIE;
