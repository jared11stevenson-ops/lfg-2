// Enemy, ally and civilian behaviour. Melee attackers share a small pool of turns so a crowd reads as a crowd, not a blender.
import { sub, norm, mul, mad, add, dirYaw, yawDir, wrapPi, clamp, dampAngle } from '../math.js';
import { AIM, COWER, STAND, ARMSX, HIPS, LEAN } from '../clips.js';
import { CL } from '../combatclips.js';
import { flat, MOVES } from './actor.js';
import { GUARDS } from './moves.js';
const rnd = (a, b) => a + Math.random() * (b - a), pick = a => a[Math.random() * a.length | 0];
const KIT = { breaker: ['ePunch', 'eHook', 'ePipe', 'ePipe', 'eQuick'], hook: ['ePipe', 'eYank', 'eHook', 'eQuick'], brute: ['eOver', 'eCharge', 'eSwat', 'eSwat'], shield: ['eBash', 'ePunch', 'eQuick'], gunner: ['ePunch'] };
const TAUNT = ['Come on, then.', 'That all of it?', 'Look at him. He is tired.', 'Go round. Go round him.', 'Somebody hold his arms.', 'He bleeds. See that?'];
// Called when the player swings at this one. Experience, and being hit the same way twice, gets a guard up.
export function guardUp(m, same) {
  const a = this, G = a.G; if (!a.fighting || a.scripted || a.armor || a.ai?.st === 'swing') return; const kn = G.know?.(G.catOf(m)) || 0;
  // Something they have been told about: they are not there when it lands.
  if (kn > 0 && m.w >= 1 && Math.random() < kn * .7) { const P = G.player, v = norm([a.pos[0] - P.pos[0], 0, a.pos[2] - P.pos[2]]), s = Math.random() < .5 ? 1 : -1; a.goal = null; a.want = null; a.kv = mul(norm([v[0] * .7 + v[2] * s, 0, v[2] * .7 - v[0] * s]), 9.5); a.an.play(CL[s > 0 ? 'stepL' : 'stepR'], { fade: .04, rate: 1.1 }); a.inv = .34; if (a.ai) a.ai.cd = Math.min(a.ai.cd, rnd(.25, .5)); G.stats.read = (G.stats.read || 0) + 1; G.tip('read', 'He knew that was coming. They talk to each other. Do something you have not been doing.'); return; }
  if (m.brk >= 1) return; const p = (GUARDS[a.id] || 0) * (.55 + G.skill * .9) + same * .16 + kn * .55 - (a.stag > a.pm * .6 ? .15 : 0); if (Math.random() < p) { a.goal = null; a.want = null; a.blkN = 0; a.set('guard'); a.guardT = .75 + Math.random() * .5; const P = G.player; a.yaw = dirYaw(sub(P.pos, a.pos)); a.face = P; } }
export function foe(a, dt) {
  const G = a.G, A = a.ai ||= { st: 'wait', t: 0, cd: rnd(.6, 2), side: Math.random() < .5 ? 1 : -1, back: 0, say: rnd(3, 9) }; a.guardUp ||= guardUp; A.t += dt; A.cd -= dt * (G.aggro || 1); A.back -= dt; a.blk = a.id === 'shield' && A.st !== 'swing' ? 1 : 0; if (!a.fighting || a.state === 'held') { G.tokens.delete(a); return; }
  const T = G.foeTarget(a); if (!T || !G.foesActive) { a.want = null; a.combat = false; return; } a.combat = true; a.lookAt = T; const d = flat(a.pos, T.pos), to = norm([T.pos[0] - a.pos[0], 0, T.pos[2] - a.pos[2]]);
  if (a.state !== 'free' && a.state !== 'attack') { if (a.state === 'guard') a.want = null; if (A.st === 'swing' || A.st === 'aim' || A.st === 'go') { A.st = 'wait'; A.cd = rnd(.5, 1.2); A.lock = null; a.keepIdle = false; } G.tokens.delete(a); return; } if (a.state === 'attack') return;
  if (a.via) { G.tokens.delete(a); if (flat(a.pos, a.via) > .5) { if (!a.goal || a.goal.p !== a.via) a.goTo(a.via, a.run || 4.4, .4); } else a.want = null; return; } // a shut door is in the way
  // He is above them. They get out from underneath, they throw what they have, and if he keeps still up there they lose him.
  if (T.isPlayer && G.overhead(a) && !a.chief && !a.storied) { a.fight = a.brain; a.brain = sentry; a.ai = { un: 1, see: 0, i: 0, w: 1 }; a.post = [...a.pos]; a.postYaw = rnd(0, 6.28); a.combat = false; a.goal = null; a.want = null; a.face = null; G.tokens.delete(a); if (G.time - (G.lastBark || -9) > 4) { G.lastBark = G.time; G.bark(a, pick(['Where did he go?', 'He was RIGHT there.', 'Did he go up? Nobody goes UP.', 'He has gone. ...Has he gone?'])); } return; }
  if (T.isPlayer && T.pos[1] - a.pos[1] > 2.3 && a.id !== 'gunner') { G.tokens.delete(a); A.st = 'wait'; a.goal = null; a.face = T; if (d < 6.5) { a.want = mul(to, -1); a.wantSpeed = 2.9; } else a.want = null; if (A.cd < 0 && d < 17 && T.pos[1] - a.pos[1] < 15 && G.sight(a.at('head'), T.at('chest')) && G.takeToken(a, 'gun')) { A.cd = rnd(2.6, 4.6); G.lob(a, T); } return; }
  // Hurt badly and angry: the big one stops being careful.
  if (a.id === 'brute' && !A.rage && a.hp < a.maxhp * .45) { A.rage = 1; A.cd = .5; a.run = 4.6; G.audio?.effort(a.pos, .5); G.shake(.3); }
  const pace = (G.pace || 1) * (A.rage ? 1.18 : 1) * (.96 + G.skill * .16);
  if (A.st === 'swing') { // follow up while he is still in reach
    const nx = MOVES[a.mn]?.next; if (nx && (A.str = (A.str || 0) + 1) < 3 && !['down', 'rise', 'finish', 'ko'].includes(T.state) && d < 2.7 + a.r && Math.random() < .28 + G.skill * .5 + (T.isPlayer ? (G.know?.('dodge') || 0) * .3 : 0)) { a.attack(nx, T, pace); return; } A.str = 0; G.tokens.delete(a); A.st = 'wait'; A.cd = rnd(.7, 1.9) * (1.12 - G.skill * .45); A.side *= -1; A.back = rnd(.25, .8);
  }
  if (a.id === 'gunner') {
    if (A.st === 'aim') { a.want = null; a.yaw = dampAngle(a.yaw, dirYaw(to), 9, dt); const p0 = add(a.at('handR'), mul(yawDir(a.yaw), .5)), p1 = T.at('chest'); const los = G.sight(p0, p1); A.aim = A.t; if (!A.lock && A.t > .75) { A.lock = add(p1, [0, .02, 0]); G.audio?.click(a.pos); } const tgt = A.lock || p1; G.fx.line(p0, tgt, A.lock ? [5, .9, .5] : [1.6, .3, .2], .006, A.lock ? .9 : .35); if (!los && A.t > .5 && !A.lock) { A.st = 'wait'; A.cd = .8; a.keepIdle = false; G.tokens.delete(a); return; } if (A.t > 1.15) { a.an.play(CL.shoot, { fade: .03 }); G.shoot(a, p0, tgt); A.st = 'wait'; A.cd = rnd(1.6, 3); A.lock = null; a.keepIdle = false; G.tokens.delete(a); } return; }
    a.face = T; if (d < 1.7 && A.cd < .6) { a.attack('ePunch', T, pace); A.st = 'swing'; return; } if (d < 5.5) { a.path = null; a.goal = null; a.want = mul(to, -1); a.wantSpeed = 2.6; } else if (d > 15 || !G.sight(a.at('chest'), T.at('chest'))) a.goTo(T, 3.2, 9); else { a.goal = null; a.want = [to[2] * A.side, 0, -to[0] * A.side]; a.wantSpeed = 1; if (A.t > 3) { A.t = 0; A.side *= -1; } } if (A.cd < 0 && d > 3 && d < 20 && G.takeToken(a, 'gun') && G.sight(a.at('chest'), T.at('chest'))) { A.st = 'aim'; A.t = 0; A.lock = null; a.want = null; a.goal = null; a.keepIdle = true; a.an.setIdle(AIM, .3); } return;
  }
  if (A.st === 'go' && T.isPlayer && ['down', 'rise', 'finish', 'ko'].includes(T.state)) { A.st = 'wait'; A.cd = rnd(.35, .9); A.back = .5; a.goal = null; G.tokens.delete(a); return; }
  if (A.st === 'go') {
    a.face = null; const m = A.m, reach = m === 'eCharge' ? 7 : m === 'eYank' ? 4 : (MOVES[m].reach || 1.1) + .55 + a.r - .3; if (d < reach) { a.goal = null; a.want = null; if (T.isPlayer && G.lastSwing && G.time - G.lastSwing < .28) return; if (a.attack(m, T, pace)) { G.lastSwing = G.time; A.st = 'swing'; A.str = 0; G.audio?.tell(a.pos, MOVES[m].heavy); if (m === 'eCharge') a.hitWall = false; } } else { a.goTo(T, a.run, reach * .8); if (A.t > 5) { A.st = 'wait'; A.cd = 1; G.tokens.delete(a); } } return;
  }
  // Waiting: hold a distance, keep moving, and spread out so he cannot face everyone at once.
  a.face = T; const R = 2.7 + (a.uid % 3) * .55 + (a.id === 'brute' ? .8 : 0) + (a.hp < a.maxhp * .35 ? .9 : 0);
  if (d > R + 1.6) { a.goTo(T, d > 8 ? a.run : 2.7, R); a.face = d > 8 ? null : T; }
  else {
    a.goal = null; let gap = 9, sg = A.side; for (const b of G.actors) if (b !== a && b.team === 'foe' && b.fighting && b.combat && b.state !== 'down' && flat(b.pos, T.pos) < 7) { const q = wrapPi(dirYaw(sub(a.pos, T.pos)) - dirYaw(sub(b.pos, T.pos))); if (Math.abs(q) < gap) { gap = Math.abs(q); sg = q >= 0 ? 1 : -1; } } const crowd = gap < 1.15, s = crowd ? -sg : A.side; const back = A.back > 0 ? -1 : d < R - .5 ? -.9 : d > R + .5 ? .7 : 0; a.want = norm([to[2] * s * .8 + to[0] * back, 0, -to[0] * s * .8 + to[2] * back]); a.wantSpeed = crowd || A.back > 0 ? 2 : 1.2; if (!crowd && A.t > rnd(2, 6)) { A.t = 0; A.side *= -1; }
    if ((A.say -= dt) < 0) { A.say = rnd(9, 20); if (T.isPlayer && a.id !== 'shield' && G.time - (G.lastBark || -9) > 5 && !a.an.playing) { G.lastBark = G.time; a.an.play(CL.taunt, { fade: .15 }); G.bark(a, pick(TAUNT)); } }
  }
  // Fairness: nobody swings from outside the picture while somebody in it is already swinging.
  if (A.cd < 0 && T.isPlayer && G.offscreen(a) && (G.attackers.length || A.off === undefined)) { A.off = 1; A.cd = .35; return; }
  if (A.cd < 0 && T.isPlayer && ['down', 'rise', 'finish'].includes(T.state)) { A.cd = rnd(.3, .7); return; }
  if (A.cd < 0 && G.takeToken(a, 'melee')) { A.off = undefined; A.st = 'go'; A.t = 0; A.m = pick(KIT[a.id] || KIT.breaker); if (T.isPlayer && !a.armor && a.prop?.n === 'pipe' && Math.random() < (G.know?.('catch') || 0) * .6) A.m = 'eOver'; if (!a.prop && /Pipe|Yank|Over|Swat/.test(A.m)) A.m = 'eHook'; if (A.m === 'eCharge' && d < 4) A.m = 'eSwat'; }
}
// Somebody at work who has not seen him. Eyes in front, ears all round, and a beat to walk.
export function sentry(a, dt) {
  const G = a.G, A = a.ai ||= { un: 1, see: 0, i: 0, w: rnd(0, 3) }; A.un = 1; a.combat = false; if (!a.fighting || a.state === 'held' || a.state !== 'free') return; const P = G.player; if (!P?.alive || !P.vis || P.state === 'script' || !G.foesActive) { a.want = null; return; }
  const d = flat(a.pos, P.pos) * (A.blind ? 3 : 1), e = a.at('head'), to = sub(P.pos, a.pos), ang = Math.abs(wrapPi(dirYaw(to) - a.yaw)), sp = P.an.speed, los = d < 15 && Math.abs(to[1]) < 2.5 && G.sight(e, P.at('chest'));
  const eyes = los && ang < 1.05 ? clamp(1.7 - d / 9.5, .12, 1.6) * (d < 3 ? 3 : 1) * (sp < 1.9 ? .7 : 1) * (G.easy ? .6 : .8 + G.skill * .4) : 0, rad = sp > 4.6 ? 7 : sp > 2.1 ? 2.7 : .7, ears = !A.deaf && Math.abs(to[1]) < 3 && d < rad * (los ? 1 : .45) ? .9 : 0;
  A.see = clamp((A.see || 0) + (eyes + ears ? (eyes + ears) * dt : -dt * .22)); if (ears || eyes > .2) { A.hear = [...P.pos]; A.hearT = 3; }
  for (const b of G.actors) if (b !== a && b.team === 'foe' && (!b.alive || b.pinned) && !b.silentSeen && flat(a.pos, b.pos) < 8 && Math.abs(wrapPi(dirYaw(sub(b.pos, a.pos)) - a.yaw)) < 1 && G.sight(e, add(b.pos, [0, .6, 0]))) { A.see = Math.min(1, A.see + dt * .9); A.hear = [...b.pos]; A.hearT = 3; if (!A.spot) { A.spot = 1; G.bark(a, pick(['Osk? ...Osk, get up.', 'Why is he on the floor?', 'Hello? Is that blood or soup?'])); } }
  if (A.see >= 1) { G.alarm(a); return; }
  if (A.see > .12) { const q = a.at('head'); G.fx.out.push({ d: [q[0], q[1] + .4, q[2], .1 + A.see * .13, 2.1, 1.7 - A.see * 1.3, 1 - A.see * .8, .9, 0, 0, 0, A.see > .55 ? 5 : 3] }); }
  if ((A.hearT = (A.hearT || 0) - dt) > 0 && A.see > .18) { a.goal = null; a.want = null; a.face = { pos: A.hear }; a.keepIdle = false; if (A.see > .3 && A.hearT < 2.2) { a.want = norm(sub(A.hear, a.pos)); a.wantSpeed = 1; if (flat(A.hear, a.pos) < 1.4) a.want = null; } if (!A.huh && A.see > .3) { A.huh = 1; G.bark(a, pick(['Who is there?', 'Hello?', 'Is that you, Pim?', 'I heard that.'])); } return; }
  a.face = null; const B = a.beat; if (!B?.length) { a.want = null; if (a.post) { if (flat(a.pos, a.post) > .7) a.goTo([a.post[0], a.pos[1], a.post[2]], 1.4, .4); else { a.goal = null; a.yaw = dampAngle(a.yaw, a.postYaw + Math.sin(G.time * .31 + a.uid) * .35, 2, dt); if (a.poseP) { a.keepIdle = true; a.an.setIdle(a.poseP, .5); } } } return; }
  if ((A.w -= dt) > 0) { a.yaw = dampAngle(a.yaw, (B[A.i][2] ?? a.yaw) + Math.sin(G.time * .5 + a.uid) * .4, 2, dt); return; } if (!a.goal) { A.i = (A.i + 1) % B.length; const q = B[A.i]; if (flat(a.pos, [q[0], 0, q[1]]) > .8) a.goTo([q[0], a.pos[1], q[1]], 1.35, .5); A.go = 1; } else if (A.go && flat(a.pos, [B[A.i][0], 0, B[A.i][1]]) < .8) { a.goal = null; a.want = null; A.w = rnd(2, 4.5); }
}
export function ally(a, dt) { // Mara fights to open a path, never to win alone
  const G = a.G, A = a.ai ||= { cd: 1, t: 0 }; A.cd -= dt; if (!a.alive || a.state !== 'free' || a.scripted) return; const P = G.player; let b = null, bd = 9; for (const f of G.actors) if (f.team === 'foe' && f.fighting && f.combat) { const d = flat(a.pos, f.pos); if (d < bd) { bd = d; b = f; } } a.combat = !!b;
  if (b) { a.lookAt = b; if (bd < 1.9) { a.goal = null; a.want = null; a.face = b; if (A.cd < 0) { a.attack(pick(['ePunch', 'eHook', 'kick']), b, .95); A.cd = rnd(1, 2); } } else { a.face = null; a.goTo(b, 4.4, 1.5); } } else { a.face = null; a.lookAt = P; if (a.follow !== false) { const d = flat(a.pos, P.pos); if (d > 4.2) a.goTo(P, d > 8 ? 5.4 : Math.max(1.6, P.an.speed), 2.6); } }
}
export function citizen(a, dt) { // walks the district graph, pauses, looks, and gets out of the way of a fight
  const G = a.G, A = a.ai ||= { t: rnd(0, 6), n: -1 }; A.t -= dt; if (!a.alive || a.scripted) return; const P = G.player, fear = G.danger(a.pos); if (fear) { if (!A.fear) { A.fear = 1; a.combat = false; const away = norm(sub(a.pos, fear)); const k = G.nav?.snap(a.pos[0] + away[0] * 14, a.pos[2] + away[2] * 14, 10); a.keepIdle = false; if (k >= 0) a.goTo(G.nav.pos(k), 4.3, 1); A.t = 5; } if (!a.goal) { a.keepIdle = true; a.an.setIdle(COWER, .3); a.face = fear; } return; } if (A.fear && A.t < 0) { A.fear = 0; a.keepIdle = false; a.idleP = STAND; }
  if (P && flat(a.pos, P.pos) < 4.5) a.lookAt = P; else a.lookAt = null; if (a.goal) return; if (A.t > 0) return; const W = G.world; if (!W?.nav) return; const near = A.n < 0 ? W.nav.map((n, i) => [i, Math.hypot(n[0] - a.pos[0], n[1] - a.pos[2])]).sort((x, y) => x[1] - y[1])[0][0] : A.n; const L = W.link.filter(l => l[0] === near || l[1] === near).map(l => l[0] === near ? l[1] : l[0]); if (!L.length) { A.t = 5; return; } A.n = pick(L); const n = W.nav[A.n]; a.goTo([n[0] + rnd(-1.3, 1.3), 0, n[1] + rnd(-1.3, 1.3)], a.walk * rnd(.85, 1.15), .8); A.t = Math.random() < .45 ? rnd(4, 14) : 0; a.idleP = pick([STAND, STAND, ARMSX, HIPS]);
}
export function shieldPatrol(a, dt) { // Civic Shields: they want an answer, not a fight
  const G = a.G, P = G.player, A = a.ai ||= { t: 0, see: 0 }; if (G.noticeMode === 'fight') return foe(a, dt); if (!a.fighting || a.state !== 'free') return; const d = flat(a.pos, P.pos), sees = d < (G.dark && flat(P.pos, G.dark.p) < G.dark.r ? 4 : 21) && Math.abs(P.pos[1] - a.pos[1]) < 3.2 && P.vis && G.sight(a.at('head'), P.at('chest')) && (d < 6 || Math.cos(wrapPi(dirYaw(sub(P.pos, a.pos)) - a.yaw)) > .15); if (sees) { G.seen = 2.5; A.last = [...P.pos]; A.t = 0; } else A.t += dt; a.lookAt = sees ? P : null; a.combat = false;
  if (sees || (A.last && (G.seen > 0 || A.t < 6))) { a.face = null; if (d < 1.7 && sees) { a.goal = null; a.want = null; G.held = Math.min(1, (G.held || 0) + dt * .55); } else a.goTo(sees ? P : { pos: A.last }, G.notice > 2.5 ? 5.3 : 4.1, 1.2); if (sees && G.notice > 2 && d < 6 && (A.call = (A.call || 0) - dt) < 0) { A.call = 5; G.bark(a, pick(['Stop. Assembly business.', 'Mask. Stand still. Please.', 'We only want the statement you owe.', 'Nobody is above a summons. Including you.'])); } } else citizen(a, dt);
}
export { rnd, pick };
void clamp; void mad; void LEAN;
