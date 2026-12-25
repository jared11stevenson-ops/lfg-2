// Playable tutorial: seven short drills on an empty pitch. Each step sets the scene, watches
// for the one thing it is teaching, and moves on by itself.
import { intercept, goTo } from './sim/ai.js';
import { dist2 } from './util.js';

const T = (mouse, pad, touch) => ({ mouse, pad, touch });
const STEPS = [
  { name: 'Pass', need: 2, say: T('Hold left click on a teammate, then let go.', 'Aim with the right stick. Hold A, then let go.', 'Tap a teammate to pass.'),
    set(L) { L.own([0, -24], [-6, -13], [6, -11], [0, -3]); }, on(L, e) { if (e.type === 'catch') L.point(); } },
  { name: 'Bend it', need: 1, say: T('Someone is in the way. Hold left click, add A or D to curve it round them, then let go.', 'Someone is in the way. Hold A, push the left stick sideways to curve it, then let go.', 'Someone is in the way. Swipe towards your teammate in a curve, like drawing a bracket.'),
    set(L) { L.own([0, -24], [0, -4]); L.foe([0, -14]); }, on(L, e) { if (e.type === 'throw') L.bent = Math.abs(e.bend) > .2; if (e.type === 'catch' && L.bent) L.point(); else if (e.type === 'catch') L.note('That was straight. Try it with a curve.'); } },
  { name: 'Go long', need: 1, say: T('Your cutter is running deep. Hold left click on them, W to float it, and let go.', 'Your cutter is running deep. Hold A on them, push the left stick up to float it, let go.', 'Your cutter is running deep. Swipe hard up the pitch, or tap them.'),
    set(L) { L.own([0, -28], [5, -20]); L.run = 0; }, tick(L, dt) { const c = L.mates[0]; if (L.m.disc.state === 'held') { L.run += dt; goTo(c, 6, 28, true, .5); if (c.z > 21) { c.z = -20; c.x = 5; } } },
    on(L, e) { if (e.type === 'catch' && e.dist > 20) L.point(); else if (e.type === 'catch') L.note('Let them get further, then throw.'); } },
  { name: 'Time the catch', need: 2, say: T('It is coming to you. Press Space as the ring closes on you.', 'It is coming to you. Press B as the ring closes on you.', 'It is coming to you. Press Catch as the ring closes on you.'),
    set(L) { L.own([0, 6], [0, -14]); L.m.ctl = L.mates[0]; L.swap = true; L.feed = 1.2; }, tick(L, dt) { const h = L.me, r = L.mates[0], d = L.m.disc; if (d.state === 'held' && d.holder === h && h.act !== 'throw' && !L.m.queue.length) { L.m.ctl = r; L.feed -= dt; if (L.feed < 0) { L.feed = 1.6; L.m.throwDisc(h, { target: { x: r.x, z: r.z }, type: 'backhand', bend: .1, loft: .3, receiver: r, noise: .2 }); } } },
    on(L, e) { if (e.type === 'catch') { if (e.grab) L.point(); else L.note('Caught, but not timed. Wait for the ring.'); L.later(.8); } } },
  { name: 'Read the thrower', need: 1, say: T('Now you defend. Hold Space to stand guard until your ring fills.', 'Now you defend. Hold B to stand guard until your ring fills.', 'Now you defend. Hold Block / Dive to stand guard until your ring fills.'),
    set(L) { L.def([3, -6], [0, -18], [4, -4]); }, tick(L) { const c = L.m.ctl; c.assigned = L.opps[1]; if (c.read > .95) L.point(); }, on() {} },
  { name: 'Block', need: 1, say: T('Run up to the thrower and press Space beside them.', 'Run up to the thrower and press B beside them.', 'Run up to the thrower and press Block when it lights up.'),
    set(L) { L.def([0, -8], [0, -18], [0, 4]); }, tick(L) { L.opps[0].faceTo = Math.atan2(L.m.ctl.x - L.opps[0].x, L.m.ctl.z - L.opps[0].z); },
    on(L, e) { const m = L.m, h = L.opps[0]; if (e.type === 'swipe' && dist2(m.ctl.x, m.ctl.z, h.x, h.z) < 2.4) { L.sw = m.ctl; m.throwDisc(h, { target: { x: L.opps[1].x, z: L.opps[1].z }, type: 'backhand', receiver: L.opps[1] }); } if (e.type === 'throw' && L.sw) { m.pending = { m: L.sw, at: m.time + .05 }; L.sw = null; } if (e.type === 'block') L.point(); if (e.type === 'swipe' && !L.sw) L.note('Closer. Get right beside them.'); } },
  { name: 'Lay out', need: 1, say: T('Leave your feet. Run at the pass and press Space to dive.', 'Leave your feet. Run at the pass and press B to dive.', 'Leave your feet. Run at the pass and press Dive.'),
    set(L) { L.def([4, -9], [-12, -5], [12, -5]); L.feed = 2; }, tick(L, dt) { const m = L.m, [h, r] = L.opps; if (m.disc.state === 'held' && m.disc.holder === h && !m.queue.length && h.act !== 'throw') { L.feed -= dt; if (L.feed < .5 && h.act !== 'windup') h.do('windup', 9, { type: 'backhand' }); if (L.feed < 0) { L.feed = 2.2; m.throwDisc(h, { target: { x: r.x, z: r.z }, type: 'backhand', loft: .45, receiver: r, noise: .1 }); } } },
    on(L, e) { const d = L.m.disc; if (e.type === 'block' || e.type === 'intercept' || (e.type === 'layout' && dist2(e.p.x, e.p.z, d.x, d.z) < 6)) { L.dove = true; } if (e.type === 'land' && L.dove) L.point(); else if (e.type === 'catch') { L.note('Start your run earlier, then dive.'); L.later(1); } } },
];
export const LESSONS = STEPS.length;

export class Lesson {
  constructor(g) { this.g = g; this.m = g.m; this.i = -1; this.wait = 0; this.again = 0; g.m.offense = 0; g.m.setPhase('live'); g.m.on(e => { if (this.step && this.wait <= 0) this.step.on(this, e); if (e.type === 'ground') this.later(.9); }); this.next(); }
  get step() { return STEPS[this.i]; }
  next() { this.i++; this.got = 0; if (!this.step) { this.done = true; this.g.ui.lessonOver(); return; } this.reset(); this.g.behind(); this.g.ui.coach(this); }
  /** Put everyone away, then let the step place who it needs. */
  reset() { const m = this.m; m.players.forEach((p, i) => { Object.assign(p, { x: 300 + i * 3, z: 300, y: 0, vx: 0, vz: 0, vy: 0, mx: 0, mz: 0, act: null, faceTo: null, sprint: false, stamina: 1, pivot: null, cut: null, marking: false, read: 0, diveAt: 0, guard: false, plantT: 0, stepX: 0, stepZ: 0, grabAt: -9, fresh: 0 }); this.g.athletes[i].group.visible = false; }); this.mates = []; this.opps = []; this.dove = this.swap = this.bent = false; this.sw = null; m.queue.length = 0; m.pending = null; m.foul = null; this.again = 0; m.disc.tipped = 0; this.g.aiming = false; this.step.set(this); this.g.poses(0); this.g.anims.forEach(a => a.reset()); this.g.fx.resetTrail(); }
  put(p, [x, z], face) { p.x = x; p.z = z; p.face = face; this.g.athletes[this.m.players.indexOf(p)].group.visible = true; return p; }
  hold(p) { const d = this.m.disc; d.state = 'held'; d.holder = p; d.path = null; d.throwInfo = null; d.spot = null; this.m.stall = 0; }
  own(a, ...rest) { const s = this.m.squads[0]; this.m.offense = 0; this.me = this.put(s[0], a, 0); this.mates = rest.map((q, i) => this.put(s[i + 1], q, Math.PI)); this.m.ctl = this.me; this.hold(this.me); }
  foe(q) { this.opps.push(this.put(this.m.squads[1][0], q, Math.PI)); }
  def(a, ...rest) { this.m.offense = 1; this.me = this.put(this.m.squads[0][0], a, Math.PI); this.opps = rest.map((q, i) => this.put(this.m.squads[1][i], q, i ? Math.PI : 0)); this.m.ctl = this.me; this.hold(this.opps[0]); this.opps[0].faceTo = Math.atan2(this.opps[1].x - this.opps[0].x, this.opps[1].z - this.opps[0].z); }
  point() { if (this.wait > 0) return; this.got++; this.g.audio.sting(true); this.g.buzz(20); this.g.ui.coach(this); if (this.got >= this.step.need) { this.wait = 1.5; this.g.ui.coach(this, 'Got it.'); } else this.later(1.1); }
  note(t) { this.g.ui.coach(this, t); }
  later(s) { if (this.wait <= 0 && !this.again) this.again = s; }
  update(dt) {
    if (this.done) return; const m = this.m, d = m.disc; if (this.wait > 0) { this.wait -= dt; if (this.wait <= 0) this.next(); return; }
    if (this.again > 0) { this.again -= dt; if (this.again <= 0) { this.reset(); return; } }
    if (this.step.tick) this.step.tick(this, dt); m.stall = 0;
    for (const p of m.players) if (p.x < 90 && p !== m.ctl && !(d.state === 'air' && d.throwInfo?.receiver === p) && !(this.i === 2 && p === this.mates[0])) p.mx = p.mz = 0;
    const r = d.throwInfo?.receiver; if (d.state === 'air' && r && !r.busy && d.path) { const i = intercept(m, r); goTo(r, i.x, i.z, true, .5); r.faceTo = Math.atan2(d.x - r.x, d.z - r.z); }
    if (d.state === 'ground') this.later(.9); // a miss: set it up again
    if (d.state === 'held' && this.i < 3 && d.holder !== this.me && !this.again) this.later(.9);
  }
}
