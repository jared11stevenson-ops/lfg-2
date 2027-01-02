// The rules of a fight, added to the Game: contact, guarding, clinch, finishers, terrain, dropped weapons, target choice.
import { clamp, lerp, sub, add, mul, mad, norm, len, dot, cross, yawDir, dirYaw, wrapPi, quat, smooth } from '../math.js';
import { CL } from '../combatclips.js';
import { MOVES, FREEZE } from './moves.js';
const flat = (a, b) => Math.hypot(a[0] - b[0], a[2] - b[2]), rnd = (a, b) => a + Math.random() * (b - a), pick = a => a[Math.random() * a.length | 0];
const IDLE = { t: [9, 9], lunge: 0, id: 'idle' }, ARMS = { gun: ['rivet gun', 9], pipe: ['pipe', 7], hook: ['cargo hook', 6], club: ['club', 5] };
export const combat = {
  guards: true,
  // ---- feel ----
  freeze(a, t, jit = .55) { a.frz = Math.max(a.frz, t); a.jit = jit; },
  kick(d, k) { if (this.shakeOff) return; const c = Math.cos(this.camYaw), s = Math.sin(this.camYaw); this.kv2 = [(this.kv2?.[0] || 0) + (d[0] * -c + d[2] * s) * k, (this.kv2?.[1] || 0) - k * .35]; },
  // Smear of ink behind a fist or a pipe while it can hurt.
  trail(a, m) { if (!m.w && !m.arm) return; const h = m.clip === 'kick' ? 'footR' : m.clip === 'hook' || m.clip === 'bash' ? 'handL' : 'handR'; let p = a.at(h); if (m.arm && a.prop) { const x = a.prop.d.m; p = [x[12] + x[8] * .75, x[13] + x[9] * .75, x[14] + x[10] * .75]; } const q = a.trP && a.trM === a.hits ? a.trP : p; a.trP = p; a.trM = a.hits; const L = len(sub(p, q)), n = Math.min(6, Math.ceil(L / .07)), c = a.isPlayer ? [.5, .42, .36] : m.heavy ? [.75, .2, .12] : [.2, .19, .18]; for (let i = 0; i < n; i++) this.fx.put({ p: mad(q, sub(p, q), (i + 1) / n), life: .13, s0: .05 + m.w * .014, s1: .012, c, a: .3, drag: 0 }); },
  // ---- contact ----
  strike(a) {
    a.hits ||= new Set(); if (!a.move?.dmg) return; if (a.isPlayer && this.breaks?.length) this.smash(a, a.move); const P = a.isPlayer, gs = this.gs || {}, rd = P && this.red > 0, m = P && (gs.pz > 1 || rd) ? { ...a.move, pz: (a.move.pz || 1) * (gs.pz || 1) * (rd ? 1.6 : 1), brk: rd ? 1 : a.move.brk } : a.move, B = this.boss;
    if (P && B?.active && !a.hits.has(B)) { const p = mad(a.pos, a.dir, .8); if (B.near(p, m.range * .62)) { a.hits.add(B); a.landed = true; B.hurt(m.dmg * this.force * (a.dmgK || 1) * (gs.dmg || 1), a.pos, m); this.freeze(a, FREEZE[m.w]); this.shake(.2 + m.w * .12); this.kick(a.dir, .012 + m.w * .008); this.gainNerve(3); this.rallyBack(a, m.dmg); this.wear(a); } }
    for (const b of this.actors) {
      if (a.state !== 'attack') return; if (b === a || a.hits.has(b) || !b.fighting || b.state === 'held') continue; const hostile = (a.team === 'foe') !== (b.team === 'foe') && b.team !== 'civ' && a.team !== 'civ'; if (!hostile) continue;
      const d = flat(a.pos, b.pos); if (d > m.range + b.r - .1 || Math.abs(a.pos[1] - b.pos[1]) > 1.4) continue; if (d > .7 && !this.sight(add(a.pos, [0, 1.3, 0]), add(b.pos, [0, 1.3, 0]))) continue; const an = Math.abs(wrapPi(dirYaw(sub(b.pos, a.pos)) - a.yaw)); if (an > (m.aoe || 1.05) && d > .8) continue; if (b.state === 'down' && !m.low && !(m.aoe && a.hits.size) && b !== a.tgt) continue;
      a.hits.add(b); if (b.isPlayer && this.clinch?.P === b && this.behind(b, a.pos)) { const T = this.clinch.T; T.hp -= m.dmg; T.an.play(CL.cHurt, { fade: .03 }); this.fx.hit(T.at('chest'), mul(b.dir, -1), m.dmg); this.audio?.hit(T.pos, m.dmg, 'body', 1); this.freeze(T, .08); this.freeze(a, .08); this.tip('shieldman', 'Keep somebody between you and the rest of them.'); if (T.hp <= 0) { this.letGo(); T.byPlayer = true; T.ko(b.dir, m); } continue; }
      const dmg = m.dmg * (P ? this.force * (a.dmgK || 1) * (gs.dmg || 1) * (rd ? 1.5 : 1) : b.isPlayer ? (this.easy ? .55 : 1) * (gs.def || 1) : .6), r = b.hurt(dmg, a.pos, m, a); if (r === 'miss') continue; a.landed = true; const dir = norm([b.pos[0] - a.pos[0], 0, b.pos[2] - a.pos[2]]), w = m.w ?? 1;
      if (P) {
        if (rd && r !== 'block') a.hp = Math.min(a.maxhp, a.hp + 3); if (r !== 'block') this.heat(r === 'ko' ? 0 : 1.2); this.noise(a.pos, 9);
        const f = r === 'ko' ? .15 : r === 'block' ? .05 : r === 'stag' ? .13 : FREEZE[w]; this.freeze(a, f * .85, 0); this.freeze(b, f); this.shake(r === 'block' ? .12 : .14 + w * .12); this.kick(dir, .01 + w * .009); if (w >= 2 && r !== 'block') this.fx.burst(mad(b.at(m.at === 'gut' ? 'chest' : 'head'), sub(this.cam.pos, b.pos), .06), .3 + w * .13); this.gainNerve(r === 'block' ? 1 : 3 + w); if (r !== 'block') { this.rallyBack(a, dmg); this.wear(a); } if (r === 'block') this.tip('block', b.id === 'shield' ? 'Shield up front. HEAVY breaks it. So does a grab.' : `He is guarding. ${this.input.label('heavy')} breaks it, ${this.input.label('grab')} goes round it.`);
      } else if (b.isPlayer && r !== 'parry' && r !== 'block') { this.hurtV = 1; this.freeze(b, .07); this.freeze(a, .06, 0); this.shake(.35 + dmg * .012); this.kick(dir, .03); this.learn(m.name); if (b.rally > 6) this.tip('rally', 'Hit back quickly and you win some of that back.'); }
    }
  },
  rallyBack(P, dmg) { if (!P.isPlayer || !(P.rally > 0)) return; const g = Math.min(P.rally, dmg * .3 * (this.gs?.rally || 1)); P.hp = Math.min(P.maxhp, P.hp + g); P.rally -= g; },
  onSwing(P, T, m) { // the man he is swinging at may get his guard up; a repeated opening is easier to read
    this.lastTgt = T || this.lastTgt; if (!T?.guardUp || T.state !== 'free') return; P.same = P.lastOpen === m.id ? (P.same || 0) + 1 : 0; P.lastOpen = m.id; T.guardUp(m, P.same);
  },
  onOpen(a) { if (a.team !== 'foe') return; this.audio?.crack(a.pos); this.fx.ring(add(a.pos, [0, .06, 0]), .7, [2.2, 1.8, 1], .5, .8); this.tip('open', `His hands are down. ${this.input.label('heavy')} up close to finish it.`); },
  // ---- the player's guard ----
  guarded(P, dmg, d, m, src, at) {
    if (m.heavy) { this.tip('heavy', 'Spiked mark: you cannot guard that. Get out of the way.'); return null; }
    if (P.parryT > 0) { P.parryT = 0; this.input.rumble(.3, 1, 130); P.counter = 1.25; P.inv = .25; this.stats.parries = (this.stats.parries || 0) + 1; this.gainNerve(16); this.heat(6); this.style('catch', 80, 'Caught it'); this.slow(.2, .3); P.an.play(CL.parry, { fade: .02 }); this.fx.spark(at, d, 16); this.fx.burst(mad(at, d, -.25), .42, [2.6, 2.3, 1.7]); this.fx.ring(P.at('chest'), .4, [2.4, 2, 1.2], .3); this.audio?.parry(P.pos); this.shake(.3); if (src?.parried) { src.parried(mul(d, -1)); this.freeze(src, .12); if (m.push < 0) { src.kv = mul(d, 9); } this.tokens.delete(src); } this.comic?.beat('catch', { a: P, b: src }); P.set('free'); this.tip('riposte', 'Caught it. Hit him now, either button.'); return 'parry'; }
    P.kv = mul(d, 2.4 + dmg * .08); P.hp = Math.max(1, P.hp - dmg * .12 * (this.gs?.chip || 1)); this.nerve = Math.max(0, this.nerve - dmg * .8 * (this.gs?.chip || 1)); P.an.play(CL.blockHit, { fade: .02 }); this.fx.spark(at, mul(d, -1), 6); this.audio?.hit(P.pos, dmg, 'block', 1); this.freeze(P, .05, 0); this.shake(.18); this.learn(m.name); if (this.nerve <= 0) { P.set('hit'); P.hitT = .6; P.an.play(CL.gut, { fade: .04 }); this.tip('gbreak', 'No Nerve left to hold a guard with.'); } return 'block';
  },
  // ---- clinch ----
  behind(P, from) { return Math.cos(wrapPi(dirYaw(sub(from, P.pos)) - P.yaw)) > .55; },
  startClinch(P, T) { T.set('held'); T.want = null; T.goal = null; T.kv = [0, 0, 0]; T.an.stop(.1); this.tokens.delete(T); P.set('clinch'); P.an.stop(.08); P.queued = null; P.turn = 4.5; this.clinch = { P, T, t: 0, n: 0, act: null }; this.audio?.hit(P.pos, 4, 'block', 0); this.shake(.12); if (T.ai?.un) { T.ai.un = false; T.brain = T.fight || T.brain; T.scripted = false; T.combat = true; T.ai = null; T.keepIdle = false; this.style('grab', 120, 'From nowhere'); } this.tip('clinch', `Got him. ${this.input.label('use')} ask him something, ${this.input.label('light')} knee, ${this.input.label('heavy')} headbutt, ${this.input.label('grab')} throw him where you are pushing.`); },
  letGo(st = 'free') { const C = this.clinch; if (!C) return; if (this.ask) this.endAsk(); this.clinch = null; C.P.turn = 11; if (C.T.state === 'held') C.T.set(st); if (C.P.state === 'clinch') C.P.set('free'); },
  tickClinch(dt, I, w, ml, f) {
    const C = this.clinch, { P, T } = C; C.t += dt; if (P.state !== 'clinch' || !T.alive || T.gone) { this.letGo(); return; } if (this.ask) { this.tickAsk(dt, I); return; } P.want = ml > .2 ? norm(w) : null; P.wantSpeed = 1.5; P.face = { pos: add(P.pos, ml > .2 ? norm(w) : P.dir) };
    const to = mad(P.pos, P.dir, .68 + T.r - .3), v = mul(sub(to, T.pos), clamp(dt * 16)); T.pos = this.phys.move(T.pos, T.r * .8, T.h, [v[0], -.01, v[2]]).p; T.yaw = P.yaw + Math.PI;
    const A = C.act; if (A) {
      A.t += dt; if (!A.done && A.t >= A.hit) {
        A.done = true; const at = T.at(A.k === 'knee' ? 'chest' : 'head'); this.freeze(P, .06, 0); this.freeze(T, .08); this.kick(P.dir, .02); this.shake(.26); this.fx.hit(at, P.dir, 14); this.audio?.hit(T.pos, 16, A.k === 'knee' ? 'body' : 'head', 2); this.gainNerve(4); this.rallyBack(P, 12);
        if (A.k === 'knee') { C.n++; T.hp -= 12 * this.force; T.r3.flash = 1; T.an.play(CL.cHurt, { fade: .03 }); if (T.hp <= 0 || C.n >= 3) { const D = P.dir; this.letGo(); T.byPlayer = true; if (T.hp <= 0) T.ko(D, { hit: 'crumple', at: 'gut' }); else T.hurt(8 * this.force, P.pos, { hit: 'crumple', at: 'gut', w: 2, brk: 1 }, P); P.set('free'); return; } }
        else { this.fx.burst(at, .5); this.letGo(); P.set('attack'); P.move = IDLE; P.mn = null; const r = T.hurt(15 * this.force, P.pos, { hit: 'gut', at: 'head', w: 2, push: 3, brk: 1, pz: 1 }, P); if (r !== 'ko' && r !== 'miss') T.open(2.5); return; }
      } if (A.t >= A.end) C.act = null; return;
    }
    if (I.take('use')) { if (T.talked) this.release(); else this.startAsk(); return; }
    if (this.gunned && this.riv > 0 && (I.is('light') || I.hit.has('light'))) { const V = this.actors.filter(b => b !== T && b.team === 'foe' && b.fighting && !b.ai?.un && b.state !== 'down' && flat(b.pos, P.pos) < 20 && dot(norm(sub(b.pos, P.pos)), P.dir) > .2 && this.sight(add(P.at('chest'), [0, .15, 0]), b.at('chest'))).sort((a, b) => flat(a.pos, P.pos) - flat(b.pos, P.pos))[0]; if (V) { I.take('light'); if (this.gunT <= 0) { const y = P.yaw; this.fire(P, V); P.yaw = y; this.tip('over', 'Anybody shooting back has to go through his friend first.'); } return; } }
    if (I.take('light')) { C.act = { k: 'knee', t: 0, hit: .13, end: .3 }; P.an.play(CL.cKnee, { fade: .04, rate: 1.3 }); this.audio?.whoosh(P.pos, .8); return; } if (I.take('heavy')) { C.act = { k: 'butt', t: 0, hit: .16, end: .4 }; P.an.play(CL.cButt, { fade: .05, rate: 1.25 }); this.audio?.effort(P.pos); return; }
    if (I.take('grab') || I.take('dodge')) { this.throwHeld(ml > .2 ? norm(w) : f); return; }
    if (C.t > (T.talked ? 12 : 2.7 + (1 - clamp(T.hp / T.maxhp)) * 6 + (this.gunned ? 3 : 0))) { this.letGo(); T.an.play(CL.shove, { fade: .06 }); T.set('hit'); T.hitT = .3; P.kv = mul(P.dir, -5); P.set('hit'); P.hitT = .35; P.an.play(CL.hitF, { fade: .05 }); }
  },
  throwHeld(dir) {
    const { P, T } = this.clinch; let D = dir, bs = .8; for (const b of this.actors) if (b !== T && b.team === 'foe' && b.fighting && flat(b.pos, P.pos) < 6.5) { const v = norm([b.pos[0] - P.pos[0], 0, b.pos[2] - P.pos[2]]), c = dot(v, dir); if (c > bs) { bs = c; D = v; } }
    this.clinch = null; P.turn = 11; P.inv = .45; P.yaw = dirYaw(D); P.set('attack'); P.move = IDLE; P.mn = null; P.an.play(CL.throwIt, { fade: .06, rate: 1.25 }); this.audio?.effort(P.pos); T.pos = mad(P.pos, D, .72);
    this.later(.19, () => { if (T.gone || !T.alive) return; this.comic?.beat('throw', { a: P, b: T }); T.set('free'); T.stag = 0; T.hurt(13 * this.force, mad(T.pos, D, -1), { hit: 'fall', push: 15, brk: 1, w: 2, at: 'gut' }, P); T.missile = .55; this.shake(.4); this.kick(D, .03); this.freeze(P, .06, 0); this.gainNerve(6); });
  },
  disarm(P, T) { const n = T.prop.n; T.unhold(); this.letGo(); T.parried(norm(sub(T.pos, P.pos))); this.tokens.delete(T); P.inv = .35; P.counter = 1; this.takeArm(P, n); this.comic?.beat('disarm', { a: P, b: T, soon: .05 }); P.set('free'); P.an.play(CL.parry, { fade: .03 }); this.slow(.25, .3); this.audio?.parry(P.pos); this.fx.spark(P.at('handR'), T.dir, 12); this.gainNerve(14); this.stats.disarms = (this.stats.disarms || 0) + 1; this.tip('disarm', 'You took it off him. It will bend before he does.'); },
  // ---- weapons off the floor ----
  takeArm(P, n, rv) { if (n === 'gun') { this.takeGun(P, rv); return; } P.hold(n); P.dur = ARMS[n]?.[1] || 5; this.audio?.click(P.pos); },
  wear(P) { if (!P.isPlayer || !P.prop || !P.move?.arm) return; if (--P.dur <= 0) { this.audio?.clang(P.pos); this.fx.spark(P.at('handR'), P.dir, 14); P.unhold(); this.tip('bent', 'Bent double. Back to hands.'); } },
  dropArm(p, n, rv) { if (!ARMS[n] || !this.combatOK) return; const old = this.uses.filter(u => u.arm); if (old.length >= 5) this.lose(old[0]); const g = this.phys.ground(p[0], p[1], p[2], .6, 2) ?? p[1], q = quat.mul(quat.axis([0, 1, 0], Math.random() * 6.28), quat.axis([0, 0, 1], 1.4)); const d = this.prop(n, [p[0] + rnd(-.4, .4), g + .045, p[2] + rnd(-.4, .4)], 0, { q }); const u = this.use(d.pos, `Pick up the ${ARMS[n][0]}`, () => { this.lose(u); const P = this.player; P.an.play(CL.pickup, { rate: 2.4, fade: .06 }); this.takeArm(P, n, rv); }, { r: 1.35, low: true, arm: true, d, die: this.time + 45, need: () => { const P = this.player; return P?.id === 'nobody' && (!P.prop || (n === 'gun' && P.prop.n === 'gun' && this.riv < 24)) && P.state === 'free'; } }); },
  lose(u) { this.unuse(u); this.drop(u.d); },
  // ---- finishing somebody who is open ----
  finish(P, T) {
    const D = norm([T.pos[0] - P.pos[0], 0, T.pos[2] - P.pos[2]]); let wall = null; for (const a of [0, .4, -.4, .8, -.8]) { const v = yawDir(dirYaw(D) + a), h = this.phys.ray(add(T.pos, [0, 1.15, 0]), v, 2.4); if (h && Math.abs(h.n[1]) < .3 && (!wall || h.t < wall.t)) wall = { ...h, v }; }
    this.letGo(); P.queued = null; P.set('finish'); P.inv = 2.4; P.yaw = dirYaw(D); T.set('held'); T.goal = T.want = null; T.kv = [0, 0, 0]; T.an.stop(.08); this.tokens.delete(T); this.fcam = { t: 0, d: 1.15, side: Math.random() < .5 ? 1 : -1 }; this.stats.finishers = (this.stats.finishers || 0) + 1; this.audio?.effort(P.pos); this.heat(8);
    const k = wall ? 'wall' : P.prop && P.prop.n !== 'gun' ? 'arm' : (this.finN = (this.finN || 0) + 1) % 2 ? 'dump' : 'hay', p0 = [...P.pos], t0 = [...T.pos]; let hitAt, end, m, tw = null;
    if (k === 'wall') { const n = norm([wall.n[0], 0, wall.n[2]]), W = mad([wall.p[0], T.pos[1], wall.p[2]], n, T.r + .06), Q = mad(W, n, .74); P.an.play(CL.drive, { fade: .07 }); hitAt = .43; end = .85; m = { hit: 'crumple', at: 'head' }; tw = u => { const e = u * u; const go = (a, f, to) => { a.pos = this.phys.move(a.pos, a.r * .9, a.h, [lerp(f[0], to[0], e) - a.pos[0], -.01, lerp(f[2], to[2], e) - a.pos[2]]).p; }; go(T, t0, W); go(P, p0, Q); T.yaw = dirYaw(n); P.yaw = dirYaw(mul(n, -1)); }; }
    else if (k === 'arm') { P.an.play(CL.over, { fade: .07, rate: 1.35 }); hitAt = .43; end = .75; m = { hit: 'crumple', at: 'head' }; }
    else if (k === 'dump') { P.an.play(CL.dump, { fade: .07 }); hitAt = .43; end = .9; m = { hit: 'crumple', at: 'head' }; }
    else { P.an.play(CL.hay, { fade: .07, rate: 1.05 }); hitAt = .43; end = .85; m = { hit: 'spin', at: 'head', push: 10 }; }
    this.style('fin-' + k, 200, { wall: 'Into the wall', arm: 'Put down with a pipe', dump: 'Dropped on his head', hay: 'Lights out' }[k]);
    if (!tw) { const g = mad(T.pos, D, -(k === 'arm' ? 1.3 : k === 'dump' ? .72 : .98)); tw = u => { const e = smooth(0, .7, u); P.pos = this.phys.move(P.pos, P.r, P.h, [lerp(p0[0], g[0], e) - P.pos[0], -.01, lerp(p0[2], g[2], e) - P.pos[2]]).p; T.yaw = P.yaw + Math.PI; }; }
    (this.tweens ||= []).push({ t: 0, d: hitAt, fn: tw }); this.later(hitAt, () => {
      if (T.gone) return; T.set('stag'); T.inv = 0; T.byPlayer = true; const at = T.at('head'); this.fx.burst(at, .85, [2, 1.7, 1.2]); if (k === 'wall') { this.fx.dust(T.pos, 10); this.audio?.thud(T.pos, 1); } T.hurt((T.armor ? 62 : 50) * Math.max(.7, this.force), P.pos, { push: 3, w: 3, brk: 1, pz: 1, ...m }, P); this.comic?.beat('finish', { a: P, b: T }); if (k === 'arm') { P.move = MOVES.wOver; P.dur--; this.wear(P); } this.freeze(P, .1, 0); this.freeze(T, .16); this.slow(.24, .34); this.shake(.75); this.kick(D, .045); this.gainNerve(12); this.rallyBack(P, 60); this.dread(T.pos);
    }); this.later(end, () => { if (P.state === 'finish') { P.set('free'); P.inv = .25; P.combo = 0; } });
  },
  // The rest of them just watched that.
  dread(p) { for (const b of this.actors) if (b.team === 'foe' && b.fighting && b.ai && b.state === 'free' && flat(b.pos, p) < 7) { b.ai.cd = Math.max(b.ai.cd, rnd(.7, 1.5)); b.ai.back = rnd(.5, 1.1); this.tokens.delete(b); if (b.ai.st === 'go') b.ai.st = 'wait'; } },
  finishBeast(P) { const B = this.boss; B.fin = true; P.set('finish'); P.inv = 2.6; P.queued = null; this.fcam = { t: 0, d: 1.5, side: 1, far: 1 }; const h = B.at('head'), D = norm([h[0] - P.pos[0], 0, h[2] - P.pos[2]]); P.yaw = dirYaw(D); this.stats.finishers = (this.stats.finishers || 0) + 1; for (const [t, c, r, d] of [[0, 'body', 1.3, 16], [.38, 'hook', 1.2, 16], [.74, 'hay', 1.15, 40]]) { this.later(t + .001, () => P.an.play(CL[c], { fade: .05, rate: r })); this.later(t + (c === 'hay' ? .38 : .2), () => { if (this.boss !== B) return; B.hurt(d * this.force, P.pos, { brk: 0, w: c === 'hay' ? 3 : 2 }); this.freeze(P, c === 'hay' ? .14 : .08, 0); this.shake(c === 'hay' ? .8 : .4); this.kick(D, .03); this.fx.burst(mad(h, D, -.6), c === 'hay' ? .9 : .5); if (c === 'hay') { this.slow(.25, .35); this.gainNerve(15); this.rallyBack(P, 80); } }); } this.later(1.4, () => { if (P.state === 'finish') { P.set('free'); P.inv = .4; } }); },
  // ---- who he means ----
  chooseTarget(P, wish, ml) {
    if (this.lock && (!this.lock.fighting || this.lock.gone || flat(this.lock.pos, P.pos) > 16)) this.lock = this.lock.gone || !this.lock.fighting ? this.nextLock(null) : null; if (this.lock) return this.lock;
    let T = null, ts = 1e9; const cam = yawDir(this.camYaw); for (const a of this.actors) { if (a.team !== 'foe' || !a.fighting || a.state === 'held') continue; const d = flat(a.pos, P.pos); if (d > (this.gunned ? 20 : 7.5) || (!this.gunned && Math.abs(a.pos[1] - P.pos[1]) > 2.4)) continue; if ((d > 7.5 || this.world?.rooms) && d > 1.1 && !this.sight(P.at('chest'), a.at('chest'))) continue; const v = norm([a.pos[0] - P.pos[0], 0, a.pos[2] - P.pos[2]]), s = d * .85 + (ml > .2 ? Math.acos(clamp(dot(v, wish), -1, 1)) * 1.9 : Math.acos(clamp(dot(v, cam), -1, 1)) * .8 - (a === this.lastTgt && d < 3 ? .7 : 0)) + (a.state === 'down' ? 3.2 : a.state === 'stag' ? -.8 : 0); if (s < ts) { ts = s; T = a; } } return T;
  },
  nextLock(cur, side = 0) { const P = this.player, L = this.actors.filter(a => a.team === 'foe' && a.fighting && a !== cur && flat(a.pos, P.pos) < 14); if (!L.length) return null; const y = a => wrapPi(dirYaw(sub(a.pos, P.pos)) - this.camYaw); if (side) { const c = L.filter(a => -y(a) * side > 0); if (c.length) return c.sort((a, b) => Math.abs(y(a)) - Math.abs(y(b)))[0]; return cur; } return L.sort((a, b) => Math.abs(y(a)) * 3 + flat(a.pos, P.pos) * .4 - Math.abs(y(b)) * 3 - flat(b.pos, P.pos) * .4)[0]; },
  // Who is about to hit him: used by the HUD and by fairness rules.
  offscreen(a) { const v = sub(a.pos, this.cam.pos); return Math.abs(wrapPi(dirYaw(v) - this.camYaw)) > .72; },
  get attackers() { return this.actors.filter(a => a.team === 'foe' && a.fighting && ((a.state === 'attack' && a.move?.dmg && (!a.move.t || (a.an.act && a.an.act.t < a.move.t[1]))) || a.ai?.st === 'aim')); },
  tickCombat(raw, dt) {
    if (this.tweens?.length) { for (const w of this.tweens) { w.t += dt; w.fn(clamp(w.t / w.d)); } this.tweens = this.tweens.filter(w => w.t < w.d); } if (this.fcam && (this.fcam.t += raw) > this.fcam.d) this.fcam = null; if (this.kv2) { this.kv2 = this.kv2.map(v => v * Math.exp(-raw * 11)); if (Math.abs(this.kv2[0]) + Math.abs(this.kv2[1]) < 1e-4) this.kv2 = null; } for (const u of this.uses.filter(u => u.arm && u.die < this.time)) this.lose(u);
  },
};
void cross; void pick;
