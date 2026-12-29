// Match state, rules and player physics. Renders nothing; runs headless in the tests.
import { clamp, sat, lerp, remap, makeRng, wrapPi, dampAngle, dist2, segDist } from '../util.js';
import { FIELD, DT, DIFFICULTY, TEAMMATE, SURFACE, inBounds, inEndzone } from './config.js';
import { makeDisc, stepDisc, launch, solveThrow, predict } from './disc.js';
import { roster } from './teams.js';
import * as AI from './ai.js';

const HIST = 48;
let uid = 0;

export class Player {
  constructor(info, team, idx) {
    Object.assign(this, { id: uid++ % 14, info, team, idx, x: 0, y: 0, z: 0, vx: 0, vy: 0, vz: 0, face: 0, faceTo: null, mx: 0, mz: 0, sprint: false,
      stamina: 1, act: null, actT: 0, actDur: 0, actData: null, role: idx < 3 ? 'H' : 'C', cut: null, cutCool: 0, match: null, tried: 0, bite: 0, biteDir: 0,
      hist: new Float32Array(HIST * 4), marking: false, throwSide: 'backhand', reachT: 0, ran: 0, assigned: null, shade: 1, mood: 0, shuffle: 0,
      plantT: 0, plantDir: 0, burst: 0, stepX: 0, stepZ: 0, diveAt: 0, guard: false, read: 0, jumpT: 0, grabAt: -9, fresh: 0, zslot: '' });
    this.stats = { goals: 0, assists: 0, blocks: 0, turns: 0, catches: 0, throws: 0, comps: 0, metres: 0, layouts: 0 };
  }
  get speed() { return Math.hypot(this.vx, this.vz); }
  /** Fully committed: cannot steer or make a new play. */
  get busy() { const a = this.act; return a === 'layout' || a === 'slide' || a === 'getup' || a === 'jump'; }
  is(trait) { return this.info.trait === trait; }
  do(act, dur, data = null) { this.act = act; this.actT = 0; this.actDur = dur; this.actData = data; }
}

/** Where the disc leaves the hand, relative to a thrower facing `yaw`. */
export function releasePoint(p, yaw, type) {
  const fx = Math.sin(yaw), fz = Math.cos(yaw), rx = -fz, rz = fx, h = p.info.look.height;
  const [r, f, y] = type === 'backhand' ? [-.72, .42, 1.0] : type === 'forehand' ? [.86, .30, .92] : [.30, .22, 2.12];
  return { x: p.x + p.stepX * .7 + rx * r + fx * f, y: y * h, z: p.z + p.stepZ * .7 + rz * r + fz * f };
}

/** One human: the team they run, the player they steer right now and what their hands are doing. */
const seat = team => ({ team, ctl: null, manualT: 0, input: { mx: 0, mz: 0, sprint: false, aim: null, guard: false } });
const NOBODY = seat(-1);

export class Match {
  constructor({ teams, userTeam = 0, difficulty = 'club', target = 5, wind = { x: 0, z: 0 }, gust = 0, rain = false, solo = false, drill = false, versus = false, surface = 'turf', limit = 0, start = null, calls = {}, seed = (Math.random() * 1e9) | 0, assist = true }) {
    this.seats = userTeam < 0 ? [] : versus ? [seat(userTeam), seat(1 - userTeam)] : [seat(userTeam)]; this.drill = drill; this.ground = SURFACE[surface] || SURFACE.turf; this.limit = limit;
    this.calls = [{ o: 'auto', d: 'man' }, { o: 'auto', d: 'man' }]; if (userTeam >= 0) Object.assign(this.calls[userTeam], calls); this.zoneOn = [false, false]; this.spirit = [10, 10]; this.foul = null; this.call = null;
    this.teams = teams; this.userTeam = userTeam; this.diff = DIFFICULTY[difficulty]; this.target = target;
    this.baseWind = wind; this.wind = { ...wind }; this.gust = gust; this.rain = rain; this.solo = solo; this.rng = makeRng(seed); this.assist = assist;
    this.players = []; this.squads = teams.map((t, ti) => roster(t).map((info, i) => { const p = new Player(info, ti, i); this.players.push(p); return p; }));
    this.score = [0, 0]; this.dir = [1, -1]; this.offense = 0; this.pullTeam = this.rng.chance(.5) ? 0 : 1;
    this.disc = Object.assign(makeDisc(), { state: 'dead', holder: null, path: null, pathT: 0, throwInfo: null, spot: null, lastIn: null, tipped: 0, roll: 0 });
    this.phase = 'lineup'; this.phaseT = 0; this.time = 0; this.clock = 0; this.stall = 0; this.stallOn = false; this.force = 1; this.half = false;
    this.queue = []; this.listeners = []; this.point = 0; this.chain = []; this.pending = null; this.winner = -1; this.idleT = 0; this.log = [];
    this.poss = [0, 0]; this.passes = 0;
    if (start?.score) this.score = [...start.score];
    this.setupPoint(); if (start?.poss != null) this.openPlay(start.poss, start.x || 0, start.z || 0);
  }
  // The first seat is "the player" everywhere that only one human matters.
  get ctl() { return this.seats[0]?.ctl ?? null; } set ctl(p) { if (this.seats[0]) this.seats[0].ctl = p; }
  get input() { return (this.seats[0] || NOBODY).input; } get manualT() { return (this.seats[0] || NOBODY).manualT; }
  seatOf(team) { return this.seats.find(s => s.team === team); }
  hand(team, p) { const s = this.seatOf(team); if (s) s.ctl = p; }
  on(f) { this.listeners.push(f); return this; }
  emit(type, data = {}) { data.type = type; data.time = this.time; for (const f of this.listeners) f(data); }
  setPhase(p) { this.phase = p; this.phaseT = 0; }
  /** Skill profile for a team: opponents follow the difficulty setting, teammates do not. */
  skill(team) { return this.seatOf(team) ? TEAMMATE : this.diff; }
  isUser(p) { return !!p && this.seats.some(s => s.ctl === p); }
  mates(p) { return this.squads[p.team]; }
  foes(p) { return this.squads[1 - p.team]; }

  // ---------------------------------------------------------------- points
  setupPoint() {
    const d = this.disc; this.point++;
    this.offense = 1 - this.pullTeam; this.force = this.rng.chance(.5) ? 1 : -1;
    for (let t = 0; t < 2; t++) {
      const z = -this.dir[t] * (FIELD.goal + .6);
      // Handlers in the middle, cutters wide.
      const slots = [0, -5.6, 5.6, -11.8, 11.8, -17.6, 17.6];
      this.squads[t].forEach((p, i) => {
        Object.assign(p, { x: slots[i], z: z - this.dir[t] * (i ? this.rng.range(0, .5) : 0), y: 0, vx: 0, vz: 0, vy: 0, mx: 0, mz: 0, act: null, plantT: 0, burst: 0, stepX: 0, stepZ: 0, diveAt: 0, guard: false, read: 0, jumpT: 0, grabAt: -9, fresh: 0, cut: null, cutCool: this.rng.range(0, 1.5), face: this.dir[t] > 0 ? 0 : Math.PI, faceTo: null, role: i < 3 ? 'H' : 'C', marking: false, tried: 0, bite: 0, mood: 0 });
        p.stamina = Math.min(1, p.stamina + .45);
        p.hist.fill(0); for (let k = 0; k < HIST; k++) { p.hist[k * 4] = p.x; p.hist[k * 4 + 1] = p.z; }
      });
    }
    AI.assignMatchups(this, 1 - this.offense, true);
    const puller = this.squads[this.pullTeam][0];
    Object.assign(d, { state: 'held', holder: puller, path: null, throwInfo: null, spot: null, tipped: 0 });
    this.stall = 0; this.stallOn = false; this.chain = []; this.pending = null; this.passes = 0; this.foul = this.call = null;
    for (const s of this.seats) s.ctl = this.pullTeam === s.team ? puller : this.squads[s.team][0];
    for (let t = 0; t < 2; t++) { this.zoneOn[t] = false; if (!this.seatOf(t)) AI.pickCalls(this, t); }
    this.setPhase('lineup'); this.emit('lineup', { pullTeam: this.pullTeam });
  }
  /** Start in the middle of a possession instead of from a pull. */
  openPlay(team, x, z) {
    this.pullTeam = 1 - team; this.setupPoint(); const dir = this.dir[team], O = this.squads[team], D = this.squads[1 - team];
    const at = [[0, 0], [-6, -3], [8, -1], [0, 11], [1, 15], [0, 19], [-1, 23]];
    O.forEach((p, i) => { p.x = clamp(x + at[i][0], -FIELD.halfW + 1.5, FIELD.halfW - 1.5); p.z = clamp(z + dir * at[i][1], -48, 48); p.face = dir > 0 ? 0 : Math.PI; const q = D[i]; q.x = clamp(p.x + this.rng.range(-1, 1), -FIELD.halfW + .5, FIELD.halfW - .5); q.z = p.z + dir * (i ? 1.6 : 1.3); q.face = dir > 0 ? Math.PI : 0; for (const r of [p, q]) for (let k = 0; k < HIST; k++) { r.hist[k * 4] = r.x; r.hist[k * 4 + 1] = r.z; } });
    this.flip(team); this.give(O[0]); this.setPhase('live'); const s = this.seatOf(1 - team); if (s) s.ctl = D[0];
  }
  setCall(team, kind, v) { this.calls[team][kind] = v; }
  nextPoint() {
    if (this.winner >= 0) { this.setPhase('end'); this.emit('end', { winner: this.winner }); return; }
    const halfAt = Math.ceil(this.target / 2);
    if (!this.half && this.target >= 5 && Math.max(...this.score) >= halfAt) { this.half = true; this.squads.flat().forEach(p => (p.stamina = 1)); this.emit('half', {}); }
    this.setupPoint();
  }

  // ---------------------------------------------------------------- throwing
  /** Accuracy spread in metres at the target. Shared by user reticle and AI. */
  spread(p, dist, type, hold = .5, noise = 1) {
    const marker = this.markerOf(p), press = marker && dist2(marker.x, marker.z, p.x, p.z) < 2 ? 1.18 : 1;
    const settle = hold < .22 ? 1.55 : hold > 3 ? 1.3 : 1;
    const run = 1 + clamp(p.speed - 1, 0, 5) * .12, calm = p.is('surgeon') || p.fresh > this.time;
    const gift = p.is('cannon') && dist > 24 ? .62 : p.is('surgeon') && dist < 22 ? .72 : 1;
    return (.10 + dist * .017 + Math.max(0, dist - 28) * .022) * (1.55 - p.info.throwing * .85) * (type === 'hammer' && !p.is('hammer') ? 1.45 : 1) * press * (calm ? 1 : settle) * run * (this.rain ? 1.2 : 1) * (this.stall > 8 && !calm ? 1.25 : 1) * gift * noise;
  }
  markerOf(h) {
    let best = null, bd = 3.3;
    for (const q of this.foes(h)) { const d = dist2(q.x, q.z, h.x, h.z); if (d < bd && !q.busy) { bd = d; best = q; } }
    return best;
  }
  /** Which side gives the cleaner release past the mark? */
  bestSide(p, target, bend = 0) {
    const yaw = Math.atan2(target.x - p.x, target.z - p.z), m = this.markerOf(p);
    if (Math.abs(bend) > .35) return bend > 0 ? 'forehand' : 'backhand';
    if (!m) return p.throwSide === 'hammer' ? 'backhand' : p.throwSide;
    const clear = ty => { const r = releasePoint(p, yaw, ty), L = 3; return segDist(m.x, m.z, r.x, r.z, r.x + Math.sin(yaw) * L, r.z + Math.cos(yaw) * L).d; };
    const b = clear('backhand') + (p.throwSide === 'backhand' ? .15 : 0), f = clear('forehand') + (p.throwSide === 'forehand' ? .15 : 0);
    return b >= f ? 'backhand' : 'forehand';
  }
  solve(p, target, type, bend, loft, catchH) {
    const yaw = Math.atan2(target.x - p.x, target.z - p.z);
    return solveThrow({ from: releasePoint(p, yaw, type), to: target, type, bend, loft, wind: this.wind, catchH });
  }
  /** The grip for a throw-off: a backhand, unless the wind would roll it over. */
  pullSide(p) { return this.wind.x * this.dir[p.team] > 1.4 ? 'forehand' : 'backhand'; }
  /** Commit to a throw. The disc leaves the hand a few frames later. */
  throwDisc(p, { target, type, bend = 0, loft = .3, hold = .5, receiver = null, pull = false, noise = 1, catchH }) {
    if (this.disc.holder !== p || this.queue.length || p.act === 'throw') return false;
    const dist = dist2(target.x, target.z, p.x, p.z), s = this.spread(p, dist, type, hold, noise) * (pull ? .8 : 1);
    const aim = { x: target.x + this.rng.gauss() * s, z: target.z + this.rng.gauss() * s };
    const yaw = Math.atan2(target.x - p.x, target.z - p.z);
    p.face = yaw; p.faceTo = null; p.throwSide = type;
    p.do('throw', .55, { type, bend });
    this.queue.push({ p, at: this.time + .13, aim, type, bend, loft, receiver, pull, catchH });
    return true;
  }
  fake(p, dirX = 0) {
    if (this.disc.holder !== p || p.act === 'throw' || p.act === 'fake') return;
    p.do('fake', .42, { type: p.throwSide });
    const m = this.markerOf(p);
    if (m && this.rng.chance(this.isUser(m) ? 0 : .75 - m.info.defense * .3)) { m.bite = .55; m.biteDir = p.throwSide === 'backhand' ? -1 : 1; if (this.rng.chance(.28)) this.trip(m); else m.do('block', .4); }
    this.emit('fake', { p });
  }
  release(q) {
    const { p, aim, type, bend, loft } = q, d = this.disc;
    if (d.holder !== p) return;
    const sol = this.solve(p, aim, type, bend, loft, q.catchH);
    launch(sol.from, sol.yaw, sol.pitch, sol.speed, sol.bend, type, loft, d);
    const holderZ = p.z;
    Object.assign(d, { state: 'air', holder: null, path: predict(d, this.wind), pathT: 0, tipped: 0, lastIn: { x: p.x, z: p.z }, roll: 0, blocker: null, dropper: null });
    d.throwInfo = { by: p, type, bend, dist: sol.dist, at: this.time, from: { x: p.x, z: holderZ }, pull: q.pull, receiver: q.receiver, aim, speed: sol.speed, maxY: 0, user: this.isUser(p) };
    this.stall = 0; this.stallOn = false;
    this.foul = null; for (const o of this.players) { o.tried = 0; o.marking = false; o.grabAt = -9; }
    if (!q.pull) {
      p.stats.throws++;
      const m = this.markerOf(p);
      if (m) {
        // Point block: does the first stretch of flight pass through the mark's hands?
        const L = 2.6, sd = segDist(m.x, m.z, d.x, d.z, d.x + Math.sin(sol.yaw) * L, d.z + Math.cos(sol.yaw) * L);
        const lunge = m.act === 'block' ? (this.isUser(m) ? .45 : .32) : 0, high = type === 'hammer' ? .22 : loft > .7 ? .7 : 1;
        const chance = remap(sd.d, .3, .82 + lunge, .8, 0) * (.45 + m.info.defense * .5) * high * (this.isUser(m) ? 1.25 : this.skill(m.team).block) * (m.bite > 0 ? .3 : 1);
        if (this.rng.chance(chance)) this.pending = { m, at: this.time + clamp(sd.t * L / sol.speed, .03, .2) };
        else if (sd.d < 1.3 && !this.isUser(m)) m.do('block', .4);
        // Arms that swing through the thrower instead of the disc.
        if (!this.pending && !this.solo && m.act === 'block' && dist2(m.x, m.z, p.x, p.z) < 1.45 && this.rng.chance(.16)) this.foul = { k: 'throw', on: p, by: m, sev: this.rng.range(.15, 1), x: p.x, z: p.z, thrower: p, from: { x: p.x, z: p.z } };
      }
      if (!d.throwInfo.receiver && !this.solo) d.throwInfo.receiver = AI.bestReceiver(this, p);
    }
    if (this.solo && !this.drill) this.ctl = p;
    else this.hand(p.team, q.pull ? this.squads[p.team][0] : d.throwInfo.receiver || p);
    if (q.pull) for (const s of this.seats) if (s.team !== p.team) s.ctl = this.closest(s.team, d.path[d.path.length - 1]); // whoever is under the throw-off takes it
    if (!q.pull) for (const s of this.seats) if (s.team !== p.team && s.ctl) this.cashRead(s.ctl, sol, aim);
    this.setPhase('live');
    this.emit(q.pull ? 'pull' : 'throw', { p, throwType: type, dist: sol.dist, speed: sol.speed, bend });
  }

  /** Reading the thrower pays off here: a defender who was set gets a head start on this throw. */
  cashRead(p, sol, aim) {
    const d = this.disc, near = segDist(p.x, p.z, d.x, d.z, aim.x, aim.z).d; if (p.read > .3 && near < 8) { p.jumpT = .45 + p.read * .9; this.emit('read', { p, k: p.read }); } p.read = 0; p.guard = false;
  }
  trip(p) { if (p.busy || p.act === 'stumble') return; p.do('stumble', .62); p.plantT = 0; this.emit('stumble', { p }); }

  // ---------------------------------------------------------------- possession
  give(p, how = null) {
    const d = this.disc; d.state = 'held'; d.holder = p; d.path = null; d.spot = null; d.tipped = 0;
    p.cut = null; p.marking = false;
    if (this.offense !== p.team) this.flip(p.team);
    this.hand(p.team, p);
    this.stall = p.fresh > this.time ? -1 : 0; this.stallOn = false; p.holdT = 0;
    if (p.act !== 'layout' && p.act !== 'slide' && p.act !== 'getup' && p.act !== 'jump') p.do('catch', how ? .36 : .3, how);
    p.pivot = null;
    // Caught or picked up out of position: walk it to the line first.
    const own = this.dir[p.team];
    if (p.z * own > FIELD.goal) p.pivot = { x: p.x, z: own * FIELD.goal };
  }
  flip(team) {
    this.offense = team; this.poss[team]++; this.passes = 0; this.chain = [];
    this.stall = 0; this.stallOn = false; this.force = this.rng.chance(.5) ? 1 : -1;
    for (const p of this.players) { p.cut = null; p.cutCool = this.rng.range(.2, 1.6); p.marking = false; }
    AI.assignRoles(this, team); AI.assignMatchups(this, 1 - team);
  }
  turnover(kind, blame, spot = null) {
    const team = 1 - this.offense, d = this.disc;
    if (this.foul && !this.call && !this.solo) { this.raise(kind, blame, spot); return; }
    this.foul = this.call = null;
    if (blame) blame.stats.turns++;
    this.flip(team); d.throwInfo = null; this.pending = null;
    if (d.holder) { d.holder = null; d.state = 'ground'; d.x += Math.sin(this.time) * .4; d.y = .03; d.vx = d.vy = d.vz = 0; }
    if (spot) d.spot = { ...spot, at: this.time + .9 };
    for (const s of this.seats) s.ctl = this.closest(s.team, d.spot || d);
    this.emit('turnover', { kind, team, blame });
  }
  closest(team, pt) { let b = null, bd = 1e9; for (const p of this.squads[team]) { const q = dist2(p.x, p.z, pt.x, pt.z) + (p.busy ? 3 : 0); if (q < bd) { bd = q; b = p; } } return b; }

  // ---------------------------------------------------------------- spirit of the game
  /** Ultimate has no referees. Whoever was hit may call it; whoever did it may contest. */
  raise(kind, blame, spot) {
    this.call = { ...this.foul, kind, blame, spot, step: 'call', t: 0 }; const d = this.disc; d.vx = d.vy = d.vz = 0; if (d.state === 'air') { d.state = 'ground'; d.y = .03; }
    d.throwInfo = null; this.pending = null; this.setPhase('call'); this.emit('foul', { ...this.call });
  }
  /** Whose decision is it? */
  get judge() { const c = this.call; return c ? (c.step === 'call' ? c.on.team : c.by.team) : -1; }
  /** 'call' or 'play' from the player who was hit, then 'accept' or 'contest' from the other side. */
  decide(v) {
    const c = this.call; if (!c) return; const S = this.spirit, t = this.judge, add = n => { S[t] = clamp(S[t] + n, 0, 20); };
    if (c.step === 'call') {
      if (v === 'play') { add(c.sev > .55 ? 2 : c.sev > .3 ? 1 : 0); this.emit('ruling', { v, c, team: t }); this.setPhase('live'); this.turnover(c.kind, c.blame, c.spot); return; }
      if (c.sev < .35) add(-1); c.step = 'answer'; c.t = 0; this.emit('ruling', { v, c, team: t }); return;
    }
    add(v === 'accept' ? (c.sev > .45 ? 1 : 2) : c.sev > .6 ? -3 : c.sev > .4 ? -1 : 0);
    const back = v === 'contest' || c.k === 'throw' ? c.thrower : c.on, at = back === c.thrower ? c.from : c; this.emit('ruling', { v, c, team: t });
    if (c.kind === 'block' && c.by.stats.blocks > 0) c.by.stats.blocks--;
    this.foul = this.call = null; const st = this.stall; this.setPhase('live'); if (back.busy) back.act = null; this.give(back); if (!back.pivot) back.pivot = this.lineSpot(at); this.stall = v === 'contest' ? Math.min(st, 6) : 0;
  }
  runCall(dt) {
    const c = this.call; if (!c) { this.setPhase('live'); return; } c.t += dt; if (this.seatOf(this.judge)) { if (c.t > 12) this.decide(c.step === 'call' ? 'play' : 'accept'); return; } if (c.t < 1.1) return; const r = this.rng, me = this.judge;
    if (c.step === 'call') this.decide(r.chance(.12 + c.sev * .85) ? 'call' : 'play');
    else this.decide(r.chance(clamp(.80 - c.sev * .85 - (this.spirit[1 - me] - 10) * .03, .04, .9)) ? 'contest' : 'accept');
  }
  /** Did a defender go through the receiver to get to the disc? */
  contact(on, by) {
    if (this.solo || this.foul || !by) return; const l = dist2(on.x, on.z, by.x, by.z), v = Math.hypot(on.vx - by.vx, on.vz - by.vz);
    if (l < 1.15 && v > 2.2 && this.rng.chance(.55)) { const ti = this.disc.throwInfo; this.foul = { k: 'catch', on, by, sev: clamp(1.15 - l * .6 + (v - 5) * .06 + this.rng.range(-.3, .25), .1, 1), x: on.x, z: on.z, thrower: ti.by, from: { ...ti.from } }; }
  }

  // ---------------------------------------------------------------- plays on the disc
  /** Hand reach volume. Returns distance (0..1 of reach) or -1 when out of range. */
  reach(p, x, y, z) {
    const h = p.info.look.height, fx = Math.sin(p.face), fz = Math.cos(p.face);
    let cx = p.x + fx * .22, cz = p.z + fz * .22, R = .98, lo = .04, hi = 2.28 * h;
    if (p.act === 'layout' || (p.act === 'slide' && p.actT < .12)) { cx = p.x + fx * 1.05; cz = p.z + fz * 1.05; const u = this.isUser(p); R = u ? 1.05 : .92; lo = 0; hi = (u ? 1.35 : 1.25) + p.y; } // a person at the controls gets the benefit of the doubt
    else if (p.act === 'jump') { hi = 2.34 * h + p.y; lo = .5 + p.y; R = .95; }
    else if (p.busy) return -1;
    if (y < lo || y > hi) return -1;
    const q = dist2(cx, cz, x, z); return q > R ? -1 : q / R;
  }
  contest() {
    const d = this.disc, ti = d.throwInfo; if (!ti) return;
    const age = this.time - ti.at, nx = d.x + d.vx * DT, ny = d.y + d.vy * DT, nz = d.z + d.vz * DT, cands = [];
    for (const p of this.players) {
      if (p.tried > this.time || (p === ti.by && !d.tipped) || (age < .22 && p.team !== ti.by.team)) continue;
      if (ti.pull && (p.team === ti.by.team || age < 1)) continue;
      const r = this.reach(p, d.x, d.y, d.z); if (r < 0) continue;
      const n = this.reach(p, nx, ny, nz);
      if (n >= 0 && n < r && r > .28) continue; // still getting closer
      cands.push({ p, r: r + this.rng() * .22 - (p.info.jump - .5 + (p.is('sky') ? .35 : 0)) * (p.act === 'jump' ? .3 : 0) - (this.time - p.grabAt < .3 ? .15 : 0) });
    }
    if (!cands.length) return;
    cands.sort((a, b) => a.r - b.r);
    for (const { p, r } of cands) { p.tried = this.time + .45; if (this.touch(p, r)) return; }
  }
  touch(p, r) {
    const d = this.disc, ti = d.throwInfo, sp = Math.hypot(d.vx, d.vy, d.vz), off = p.team === ti.by.team || ti.pull;
    const layout = p.act === 'layout' || p.act === 'slide', user = this.isUser(p);
    let contested = 0;
    for (const q of this.foes(p)) if (dist2(q.x, q.z, d.x, d.z) < 1.4 && !(q.act === 'getup')) contested++;
    if (off) {
      let c = 1.0 - remap(sp, 13, 25, 0, .10) - sat(r - .45) * .12 - Math.min(contested, 2) * (p.is('hands') ? .10 : .20) - (layout ? .09 : 0) - (p.act === 'jump' ? .04 : 0) - (this.rain ? .035 : 0) - (1 - p.info.catching) * .09 - (ti.type === 'hammer' ? .03 : 0) - (d.tipped ? .38 : 0) + (user ? .015 : 0);
      if (ti.pull) c = .99;
      // Hands closed at the right instant beat almost everything.
      const early = this.time - p.grabAt, grab = early < .13 ? 'perfect' : early < .30 ? 'good' : null;
      if (grab === 'perfect') c = Math.max(c, contested ? .97 : 1); else if (grab) c += .10;
      if (this.rng.chance(c)) { this.caught(p, { contested: contested > 0, layout, sky: p.act === 'jump', grab, snag: r > .5 && contested > 0 }); return true; }
      if (contested) this.contact(p, this.foes(p).filter(q => !q.busy || q.act === 'layout' || q.act === 'jump').sort((a, b) => dist2(a.x, a.z, p.x, p.z) - dist2(b.x, b.z, p.x, p.z))[0]);
      this.tip(p, .35); p.stats.turns += 0; this.emit('drop', { p, contested: contested > 0 }); d.dropper = p; return true;
    }
    const mult = user ? 1.12 : this.skill(p.team).block * .6 + .45;
    const get = clamp((.78 + (p.is('lock') ? .06 : 0) + p.info.defense * .3 - sat(r - .4) * .35 - remap(sp, 14, 26, 0, .22)) * mult, 0, .96);
    if (!this.rng.chance(get)) return false; // swing and miss
    const intercept = !layout && this.rng.chance(.34 + p.info.catching * .2 - remap(sp, 12, 22, 0, .25));
    if (intercept) { this.caught(p, { intercept: true, contested: true, layout, sky: p.act === 'jump' }); return true; }
    const hit = ti.receiver && ti.receiver.team !== p.team ? ti.receiver : null; if (hit) this.contact(hit, p);
    this.tip(p, .5); p.stats.blocks++; d.blocker = p; this.emit('block', { p, layout, thrower: ti.by }); return true;
  }
  tip(p, keep) {
    const d = this.disc; d.tipped++;
    d.vx = d.vx * keep * .5 + this.rng.range(-1.6, 1.6); d.vz = d.vz * keep * .5 + this.rng.range(-1.6, 1.6); d.vy = this.rng.range(-2.2, 1.7);
    d.nx += this.rng.range(-.5, .5); d.nz += this.rng.range(-.5, .5); const l = Math.hypot(d.nx, d.ny, d.nz); d.nx /= l; d.ny /= l; d.nz /= l;
    d.path = predict(d, this.wind); d.pathT = 0; d.y = Math.max(d.y, .15);
    for (const q of this.players) if (q !== p) q.tried = Math.min(q.tried, this.time + .12);
  }
  caught(p, how) {
    const d = this.disc, ti = d.throwInfo, by = ti.by;
    d.throwInfo = null; d.blocker = d.dropper = null; this.pending = null;
    if (!how.intercept && !ti.pull) {
      // A timed catch keeps the toes down: drag them and the line is a little further away.
      const room = how.grab === 'perfect' ? .95 : how.grab ? .55 : .15, over = Math.max(Math.abs(p.x) - FIELD.halfW, Math.abs(p.z) - FIELD.halfL), out = Math.abs(p.x) > FIELD.halfW - .5 && p.vx * Math.sign(p.x) > .8;
      if (over < room && (over > 0 || out)) { how.toe = !!how.grab; p.x = clamp(p.x, -FIELD.halfW + .05, FIELD.halfW - .05); p.z = clamp(p.z, -FIELD.halfL + .05, FIELD.halfL - .05); if (how.toe) { p.vx *= .25; } }
      if (how.grab === 'perfect') p.fresh = this.time + 1.6;
    }
    if (!inBounds(p.x, p.z, .15)) { // momentum or position out of bounds
      d.holder = null; const spot = this.lineSpot(d.lastIn || p);
      if (ti.pull) { this.give(p); p.pivot = spot; this.emit('catch', { p, by, pull: true }); return; }
      if (how.intercept) { p.stats.blocks++; this.emit('block', { p, thrower: by }); }
      d.state = 'ground'; d.x = p.x; d.z = p.z; d.y = .05; d.vx = d.vy = d.vz = 0;
      this.emit('ob', { p }); this.turnover('out of bounds', by, spot); return;
    }
    if (ti.pull) { this.give(p); this.emit('catch', { p, by, pull: true }); return; }
    if (how.intercept) {
      p.stats.blocks++; by.stats.turns++; this.flip(p.team);
      const goal = inEndzone(p.x, p.z, this.dir[p.team]);
      this.emit('intercept', { p, by, ...how, callahan: goal });
      if (goal) { this.goal(p, null, { ...how, callahan: true }); return; }
      this.give(p, { y: d.y, one: true }); return;
    }
    this.foul = null; const gain = (p.z - ti.from.z) * this.dir[p.team];
    p.stats.catches++; by.stats.comps++; by.stats.metres += Math.max(0, Math.round(gain)); this.passes++; this.chain.push(by);
    const info = { p, by, gain, ...how, throwType: ti.type, dist: dist2(p.x, p.z, ti.from.x, ti.from.z), user: ti.user };
    this.emit('catch', info); const at = { y: d.y, toe: !!how.toe, one: !!how.snag };
    if (!this.solo && inEndzone(p.x, p.z, this.dir[p.team])) { this.goal(p, by, info); return; }
    this.give(p, at);
  }
  goal(p, by, how) {
    const d = this.disc, t = p.team; d.state = 'held'; d.holder = p; d.path = null;
    p.stats.goals++; if (by) by.stats.assists++;
    this.score[t]++; this.hand(t, p); this.foul = null;
    this.log.push({ team: t, scorer: p, by, callahan: !!how.callahan, dist: how.dist || 0, passes: this.passes, clock: this.clock, score: [...this.score] });
    if (this.score[t] >= this.target) this.winner = t;
    for (const q of this.players) { q.mood = q.team === t ? 1 : -1; q.cut = null; q.marking = false; }
    // Scorers stay on this end and pull; everyone else walks.
    this.dir[t] = -this.dir[t]; this.dir[1 - t] = -this.dir[1 - t]; this.pullTeam = t;
    this.setPhase('goal'); this.emit('goal', { p, by, team: t, ...how, winner: this.winner });
  }
  lineSpot(pt) {
    const z = clamp(pt.z, -FIELD.goal, FIELD.goal);
    return { x: clamp(pt.x, -FIELD.halfW, FIELD.halfW), z };
  }

  // ---------------------------------------------------------------- user verbs
  switchPlayer(s = this.seats[0]) {
    if (!s || this.disc.holder?.team === s.team) return;
    const d = this.disc, pt = d.state === 'air' && d.path ? AI.landing(this) : d;
    const opts = this.squads[s.team].filter(p => p !== s.ctl && !p.busy).sort((a, b) => dist2(a.x, a.z, pt.x, pt.z) - dist2(b.x, b.z, pt.x, pt.z));
    s.ctl = opts[0] || s.ctl; this.emit('switch', { p: s.ctl });
  }
  /** What the block / dive button would do for this player right now, or null when nothing is on. */
  verb(p) {
    const d = this.disc, h = d.holder; if (!p || p.busy || this.phase !== 'live' || h === p) return null;
    if (h) return h.team !== p.team && dist2(h.x, h.z, p.x, p.z) < 3.2 ? 'block' : null;
    if (d.state !== 'air' || (d.throwInfo?.pull)) return null;
    if (p.team === this.offense && this.standing(p) >= 0) return 'catch';
    const b = this.play(p); return b && b.k < 2.4 && b.dt < .75 ? (b.q.y > 2 ? 'jump' : 'dive') : null;
  }
  /** Seconds until the disc comes to hand without leaving the ground, or -1. */
  standing(p, within = .6) {
    const d = this.disc, h = p.info.look.height; let best = -1, bd = 1.05;
    for (const q of d.path || []) { const dt = q.t - d.pathT; if (dt < 0) continue; if (dt > within) break; if (q.y < .12 || q.y > 2.2 * h) continue; const l = dist2(q.x, q.z, p.x + p.vx * dt * .95, p.z + p.vz * dt * .95); if (l < bd) { bd = l; best = dt; } }
    return best;
  }
  /** Best meeting point with the disc over the next moments if the player leaves their feet. */
  play(p) {
    const d = this.disc; let best = null;
    for (const q of d.path || []) { const dt = q.t - d.pathT; if (dt < .05 || dt > 1.25) continue; const k = dist2(q.x, q.z, p.x + p.vx * dt * .85, p.z + p.vz * dt * .85) + Math.max(0, .3 - dt) * 1.2 + Math.max(0, dt - .3) * .5; if (!best || k < best.k) best = { q, k, dt }; }
    return best;
  }
  /** One button, right move: hand block, jump or dive depending on the disc. Pressed a touch early, it waits for the disc. */
  bid(p, wait = true) {
    if (!p || p.busy || this.disc.holder === p || this.phase !== 'live' || this.disc.throwInfo?.pull) return; // nobody dives at a throw-off
    const d = this.disc, h = d.holder;
    if (h && h.team !== p.team && dist2(h.x, h.z, p.x, p.z) < 3.2) {
      if (p.act === 'block') return;
      p.do('block', this.isUser(p) ? .58 : .45); const l = dist2(h.x, h.z, p.x, p.z);
      if (l > 1.2) { p.vx += (h.x - p.x) / l * 1.8; p.vz += (h.z - p.z) / l * 1.8; }
      this.emit('swipe', { p }); return;
    }
    if (h && h.team !== p.team && this.isUser(p)) return; // too far to block: the same button, held, is the guard stance
    if (wait && d.state === 'air' && p.team === this.offense && !d.throwInfo?.pull && this.standing(p) >= 0) { if (this.time - p.grabAt > .45) { p.grabAt = this.time; this.emit('grab', { p }); } return; }
    let dx = p.mx, dz = p.mz;
    if (d.state === 'air') {
      const b = this.play(p), best = b?.q;
      if (b && b.k < 5) {
        const f = this.isUser(p) && best.y <= 2 ? this.diveFit(p) : null;
        if (wait && b.k < 2.8 && b.dt > .22 && (best.y > 2 || !this.isUser(p) ? b.dt > .48 : !f || f.err > .12)) { p.diveAt = this.time + (this.isUser(p) && best.y <= 2 ? b.dt - .12 : b.dt - .41); p.diveE = 9; return; }
        if (f && f.err < 1.4) return this.layout(p, f.q.x - p.x, f.q.z - p.z);
        if (best.y > 2.0 && dist2(best.x, best.z, p.x, p.z) < 3) return this.jump(p);
        const a = Math.atan2(best.x - p.x, best.z - p.z);
        dx = Math.sin(a); dz = Math.cos(a);
      }
    }
    if (Math.hypot(dx, dz) < .1) { dx = Math.sin(p.face); dz = Math.cos(p.face); }
    this.layout(p, dx, dz);
  }
  /** Point on the disc's path that outstretched hands would meet if the dive started now, and by how far it misses. */
  diveFit(p) {
    const d = this.disc, v = Math.max(p.speed, 4.6) + 1.7; let best = null;
    for (const q of d.path || []) { const dt = q.t - d.pathT; if (dt < .08) continue; if (dt > .5) break; const y = Math.max(0, 2 * dt - 4.9 * dt * dt); if (q.y > 1.30 + y) continue; const D = dist2(q.x, q.z, p.x, p.z), err = Math.abs(D - 1.05 - v * dt); if (!best || err < best.err) best = { q, err, dt }; }
    return best;
  }
  jump(p) { p.do('jump', 1.2); p.vy = 3.75 + p.info.jump * 1.1 + (p.is('sky') ? .38 : 0); p.stamina = Math.max(0, p.stamina - .05); this.emit('jump', { p }); }
  layout(p, dx, dz) {
    const l = Math.hypot(dx, dz) || 1, v = Math.max(p.speed, 4.6) + 1.7;
    p.vx = dx / l * v; p.vz = dz / l * v; p.vy = 2.0; p.plantT = 0; p.face = Math.atan2(dx, dz); p.faceTo = null;
    p.do('layout', 2); p.stats.layouts++; p.stamina = Math.max(0, p.stamina - .1); this.emit('layout', { p });
  }

  // ---------------------------------------------------------------- stepping
  step(dt = DT) {
    this.time += dt; this.phaseT += dt;
    const w = this.gust * (Math.sin(this.time * .37) * .6 + Math.sin(this.time * 1.13 + 2) * .4);
    this.wind.x = this.baseWind.x * (1 + w); this.wind.z = this.baseWind.z * (1 + w);
    const live = this.phase === 'live';
    if (live) this.clock += dt;
    if (this.queue.length && this.time >= this.queue[0].at) this.release(this.queue.shift());
    if (!this.solo) AI.think(this, dt);
    this.applyUser(dt);
    for (const p of this.players) this.move(p, dt);
    if (!this.solo || this.drill) this.separate(); if (this.phase === 'call') this.runCall(dt);
    if (live) { this.moveDisc(dt); if (this.phase === 'live' && !this.solo) { this.runStall(dt); this.pickup(); this.watchdog(dt); } }
    if (this.limit && this.phase === 'live' && this.clock >= this.limit && this.disc.state !== 'air') { this.setPhase('time'); this.emit('time', {}); }
    const hi = (Math.round(this.time * 60) % HIST) * 4;
    for (const p of this.players) { p.hist[hi] = p.x; p.hist[hi + 1] = p.z; p.hist[hi + 2] = p.vx; p.hist[hi + 3] = p.vz; }
  }
  /** Player state as it was `delay` seconds ago: what a defender has actually seen. */
  seen(p, delay, out) {
    const k = ((Math.round((this.time - delay) * 60) % HIST) + HIST) % HIST * 4;
    out.x = p.hist[k]; out.z = p.hist[k + 1]; out.vx = p.hist[k + 2]; out.vz = p.hist[k + 3]; return out;
  }
  applyUser(dt) { if (this.phase !== 'call' && this.phase !== 'time') for (const s of this.seats) this.applySeat(s, dt); }
  applySeat(s, dt) {
    const p = s.ctl, i = s.input; if (!p) return;
    if (p.diveAt) { // pressed early: leave the ground at the moment that fits best
      const f = this.disc.state === 'air' && !p.busy ? this.diveFit(p) : null, e = f ? f.err : 9;
      if (this.disc.state !== 'air' || p.busy) p.diveAt = 0; else if (e < .12 || (p.diveE < .75 && e > p.diveE) || this.time >= p.diveAt) { p.diveAt = 0; this.bid(p, false); } p.diveE = e;
    }
    const moving = Math.hypot(i.mx, i.mz) > .12;
    if (this.disc.holder === p && this.phase === 'live' && !p.pivot && !i.shaping && p.act !== 'throw' && p.speed < 1.5) {
      // One foot stays down; the other steps out to get round the mark.
      const k = 1 - Math.exp(-10 * dt); p.stepX += (i.mx * .85 - p.stepX) * k; p.stepZ += (i.mz * .85 - p.stepZ) * k;
    }
    if (this.disc.holder === p || this.phase === 'goal' || this.phase === 'lineup') { s.manualT = 0; if (i.aim && this.disc.holder === p && this.phase !== 'goal' && p.act !== 'throw') p.faceTo = Math.atan2(i.aim.x - p.x, i.aim.z - p.z); return; }
    this.guard(p, i, dt);
    if (moving) s.manualT = .25; else s.manualT = Math.max(0, s.manualT - dt);
    // Let go of the stick and the player keeps running a sensible line; touch it and it is yours.
    if (moving || s.manualT > 0 || !this.assist) {
      p.mx = i.mx; p.mz = i.mz; p.sprint = i.sprint || (this.disc.state === 'air' && this.assist);
      if (!p.marking && !p.guard) p.faceTo = null;
    }
  }
  /** Guard stance: slower, side-on, eyes on the thrower. Stay near your player and the read builds. */
  guard(p, i, dt) {
    const h = this.disc.holder, r = p.assigned; p.guard = !!i.guard && !!h && h.team !== p.team && !p.busy && !p.marking && p.act !== 'block';
    if (p.guard) { p.faceTo = Math.atan2(h.x - p.x, h.z - p.z); const near = r && r !== h ? sat((7.5 - dist2(p.x, p.z, r.x, r.z)) / 3) : .5; p.read = Math.min(1, p.read + dt * .85 * near * (p.is('lock') ? 1.4 : 1)); } else p.read = Math.max(0, p.read - dt * .7);
  }
  move(p, dt) {
    p.actT += dt; if (p.bite > 0) p.bite -= dt; if (p.jumpT > 0) p.jumpT -= dt;
    const a = p.act;
    if (a && !p.busy && p.actT >= p.actDur && a !== 'windup') p.act = null;
    if (a === 'layout' || a === 'jump') {
      p.vy -= 9.81 * dt; p.y += p.vy * dt;
      if (p.y <= 0 && p.vy < 0) { p.y = 0; p.vy = 0; if (a === 'layout') { p.do('slide', .42); this.emit('land', { p, layout: true }); } else { p.act = null; p.vx *= .6; p.vz *= .6; this.emit('land', { p }); } }
    } else if (a === 'slide') {
      const k = Math.exp(-4.6 * dt); p.vx *= k; p.vz *= k; if (p.actT > p.actDur) p.do('getup', this.phase === 'goal' ? .9 : .62);
    } else if (a === 'getup') { p.vx *= .85; p.vz *= .85; if (p.actT > p.actDur) p.act = null; }
    else {
      const held = this.disc.holder === p && this.phase !== 'lineup';
      let mx = p.mx, mz = p.mz, m = Math.hypot(mx, mz); if (m > 1) { mx /= m; mz /= m; m = 1; }
      if (held && !p.pivot && this.phase !== 'goal') { mx = mz = m = 0; }
      const tired = lerp(.86, 1, sat(p.stamina / .35)), ai = this.skill(p.team).speed;
      const top = (p.sprint && !held ? 6.7 + p.info.speed * 1.75 : 5.1 + p.info.speed * .5) * tired * ai * this.ground.top * (p.is('burner') ? 1.045 : 1) * (p.jumpT > 0 ? 1.09 : 1) * (p.act === 'stumble' ? .38 : 1) * (p.marking || p.guard ? .8 : 1), user = this.isUser(p);
      if (this.disc.holder !== p) { const k = Math.exp(-9 * dt); p.stepX *= k; p.stepZ *= k; }
      const wx = mx * top, wz = mz * top, sp = p.speed;
      this.drive(p, wx, wz, sp, m * top, user, dt);
      if (p.sprint && sp > 5) p.stamina = Math.max(0, p.stamina - dt * (.052 - p.info.stamina * .018) * (p.is('engine') ? .4 : 1) * this.ground.tire); else p.stamina = Math.min(1, p.stamina + dt * .045);
      const target = p.faceTo !== null ? p.faceTo : p.plantT > 0 || (p.burst > 0 && sp < 3) ? p.plantDir : sp > .8 ? Math.atan2(p.vx, p.vz) : p.face;
      const was = p.face, turn = wrapPi(dampAngle(was, target, held || p.plantT > 0 ? 9 : 12, dt) - was), cap = 11 * dt; p.face = wrapPi(was + clamp(turn, -cap, cap));
      if (held && p.pivot && dist2(p.x, p.z, p.pivot.x, p.pivot.z) < .35) p.pivot = null;
    }
    p.x += p.vx * dt; p.z += p.vz * dt; p.ran += p.speed * dt;
    p.x = clamp(p.x, -FIELD.halfW - 4, FIELD.halfW + 4); p.z = clamp(p.z, -FIELD.halfL - 4, FIELD.halfL + 4);
  }
  /**
   * Running. Speed and direction are handled apart, the way a runner does it: gentle turns are
   * carved within the grip of the boots, sharp ones need a planted foot and a fresh first step.
   */
  drive(p, wx, wz, sp, want, user, dt) {
    if (p.burst > 0) p.burst -= dt;
    if (p.plantT > 0) {
      p.plantT -= dt; const k = Math.exp(-7 * dt); p.vx *= k; p.vz *= k;
      if (want > 1) p.plantDir = Math.atan2(wx, wz);
      if (p.plantT <= 0) p.burst = .5; return;
    }
    const quick = .84 + p.info.speed * .27, push = lerp(12.5, 3.3, sat(sp / 8.2)) * quick * (p.burst > 0 ? 1.18 : 1) * (p.jumpT > 0 ? 1.4 : 1) * (user ? 1.08 : 1) * this.ground.push;
    if (sp < 1.4) { const ex = wx - p.vx, ez = wz - p.vz, el = Math.hypot(ex, ez), lim = Math.min(el, 15 * quick * dt); if (el > 1e-5) { p.vx += ex / el * lim; p.vz += ez / el * lim; } return; }
    const ux = p.vx / sp, uz = p.vz / sp, along = wx * ux + wz * uz;
    if (sp > 4 && want > 2.6 && along < want * .22) { p.plantT = .11 + sp * .012; p.plantDir = Math.atan2(wx, wz); this.emit('plant', { p, speed: sp }); if (p.stamina < .10 && this.rng.chance(.22)) this.trip(p); return; }
    const da = along - sp, a = clamp(da, -13.5 * dt, push * dt), lx = wx - ux * along, lz = wz - uz * along, ll = Math.hypot(lx, lz), g = Math.min(ll, (user ? 17 : 15) * this.ground.grip * dt);
    p.vx += ux * a; p.vz += uz * a; if (ll > 1e-5) { p.vx += lx / ll * g; p.vz += lz / ll * g; }
    const ns = p.speed, cap = Math.max(sp, want); if (ns > cap && ns > 0) { p.vx *= cap / ns; p.vz *= cap / ns; }
  }
  separate() {
    const P = this.players;
    for (let i = 0; i < P.length; i++) for (let j = i + 1; j < P.length; j++) {
      const a = P[i], b = P[j], dx = b.x - a.x, dz = b.z - a.z, d = Math.hypot(dx, dz), h = this.disc.holder;
      const fa = a.act === 'layout' || a.act === 'slide' || a.act === 'getup', fb = b.act === 'layout' || b.act === 'slide' || b.act === 'getup';
      if (fa !== fb) { this.sidestep(fa ? a : b, fa ? b : a); continue; } if (fa) { this.untangle(a, b); continue; }
      const min = (a === h || b === h) && a.team !== b.team ? 1.06 : .72;
      if (d > min || d < 1e-4 || Math.abs(a.y - b.y) > .8) continue;
      const push = (min - d) / d, ka = a === h ? 0 : b === h ? 1 : .5;
      a.x -= dx * push * ka; a.z -= dz * push * ka; b.x += dx * push * (1 - ka); b.z += dz * push * (1 - ka);
    }
  }
  /** Two people laid out roll apart: their nearest points from hands to feet are kept a body's width from each other. */
  untangle(a, b) {
    if (Math.abs(a.y - b.y) > .8 || dist2(a.x, a.z, b.x, b.z) > 2.6) return; const as = Math.sin(a.face), ac = Math.cos(a.face), bs = Math.sin(b.face), bc = Math.cos(b.face); let D = 9, ox = 0, oz = 0;
    for (const u of [-.8, -.3, .2, .7]) for (const v of [-.8, -.3, .2, .7]) { const x = b.x + bs * v - a.x - as * u, z = b.z + bc * v - a.z - ac * u, d = Math.hypot(x, z); if (d < D) { D = d; ox = x; oz = z; } }
    if (D >= .5) return; if (D < 1e-3) { ox = b.x - a.x || .01; oz = b.z - a.z; D = Math.hypot(ox, oz); } const k = Math.min(.03, (.5 - Math.min(D, .5)) / 2) / D; a.x -= ox * k; a.z -= oz * k; b.x += ox * k; b.z += oz * k;
  }
  /** Someone on their feet steps clear of someone laid out: the whole length of the body, not just the hips. */
  sidestep(down, up) {
    if (up === this.disc.holder || Math.abs(up.y - down.y) > .8) return; const fx = Math.sin(down.face), fz = Math.cos(down.face), dx = up.x - down.x, dz = up.z - down.z, t = clamp(dx * fx + dz * fz, -.85, .95); let ox = dx - fx * t, oz = dz - fz * t, d = Math.hypot(ox, oz);
    if (d >= .5) return; if (d < 1e-3) { ox = fz; oz = -fx; d = 1; } const k = Math.min(.055, .5 - (d === 1 ? 0 : d)) / d; up.x += ox * k; up.z += oz * k;
  }
  moveDisc(dt) {
    const d = this.disc;
    if (d.state === 'held') { const h = d.holder; d.x = h.x; d.z = h.z; d.y = 1.1 + h.y; return; }
    if (d.state === 'air') {
      stepDisc(d, dt / 2, this.wind); stepDisc(d, dt / 2, this.wind); d.pathT += dt; d.roll += dt;
      const ti = d.throwInfo; if (ti) ti.maxY = Math.max(ti.maxY, d.y);
      if (this.pending && this.time >= this.pending.at) {
        const m = this.pending.m; this.pending = null; m.do('block', .5); m.stats.blocks++; this.tip(m, .3); d.blocker = m;
        this.emit('block', { p: m, point: true, thrower: ti.by });
      }
      if (inBounds(d.x, d.z)) d.lastIn = { x: d.x, z: d.z };
      if (ti) this.contest();
      if (d.state === 'air' && d.y <= .04) this.landed();
      return;
    }
    if (d.state === 'ground') {
      if (d.spot && this.time > d.spot.at) { d.x = d.spot.x; d.z = d.spot.z; d.vx = d.vz = 0; d.y = .03; d.spot = null; this.emit('spot', {}); }
      const k = Math.exp(-3.2 * dt); d.vx *= k; d.vz *= k; d.x += d.vx * dt; d.z += d.vz * dt; d.y = .03;
      d.nx *= .9; d.nz *= .9; d.ny = Math.sqrt(Math.max(.1, 1 - d.nx * d.nx - d.nz * d.nz));
      if (!inBounds(d.x, d.z, 0) && !d.spot) { d.vx = d.vz = 0; const s = this.lineSpot(d); d.x = s.x; if (Math.abs(d.z) > FIELD.halfL) d.z = s.z; }
    }
  }
  landed() {
    const d = this.disc, ti = d.throwInfo; d.state = 'ground'; d.y = .03; d.path = null; d.vx *= .45; d.vz *= .45; d.vy = 0; this.pending = null;
    this.emit('ground', { pull: ti?.pull, x: d.x, z: d.z });
    if (this.solo) { d.throwInfo = null; return; }
    const out = !inBounds(d.x, d.z);
    if (ti?.pull) {
      d.throwInfo = null;
      if (out) { const own = this.dir[this.offense]; const side = this.lineSpot(d.lastIn || d); d.spot = { x: 0, z: -own * (FIELD.goal - FIELD.brick), at: this.time + .7 }; if (side.z * own > d.spot.z * own) d.spot = { ...side, at: d.spot.at }; this.emit('brick', {}); }
      this.hand(this.offense, this.closest(this.offense, d.spot || d));
      return;
    }
    if (!ti) return;
    if (d.blocker || d.dropper) { const k = d.blocker ? 'block' : 'drop', who = d.blocker ? ti.by : d.dropper; d.blocker = d.dropper = null; this.turnover(k, who, out ? this.lineSpot(d.lastIn) : null); return; }
    if (out) this.emit('ob', {});
    this.turnover(out ? 'out of bounds' : 'throwaway', ti.by, out ? this.lineSpot(d.lastIn || d) : null);
  }
  pickup() {
    const d = this.disc; if (d.state !== 'ground' || d.spot || Math.hypot(d.vx, d.vz) > 1.8) return;
    for (const p of this.squads[this.offense]) if (!p.busy && dist2(p.x, p.z, d.x, d.z) < .75) {
      this.give(p); p.do('pickup', .5); this.emit('pickup', { p }); return;
    }
  }
  runStall(dt) {
    const h = this.disc.holder; if (!h) return;
    h.holdT = (h.holdT || 0) + dt;
    if (h.pivot || h.busy || h.act === 'throw') return;
    if (this.markerOf(h)) this.stallOn = true;
    if (!this.stallOn) return;
    const before = Math.floor(this.stall); this.stall += dt * (this.markerOf(h) ? 1 : .35);
    if (Math.floor(this.stall) > before) this.emit('stall', { n: Math.floor(this.stall) });
    if (this.stall >= 10) { this.emit('stalled', { p: h, team: h.team }); this.turnover('stall', h); }
  }
  /** Nothing in the rules allows a 25 s pause; if one happens, restart the point. */
  watchdog(dt) {
    const moving = this.disc.state === 'air' || (this.disc.holder && this.stallOn);
    this.idleT = moving ? 0 : this.idleT + dt;
    if (this.idleT > 25) { this.idleT = 0; this.emit('reset', {}); this.setupPoint(); }
  }
}
