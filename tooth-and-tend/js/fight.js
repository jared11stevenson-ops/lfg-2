// Combat. Everything runs on a fixed 60 Hz step; distances are metres, times are frames.
// s: startup, a: active, r: total length, reach: gap covered beyond both bodies.
const MOVES = {
  l1: { clip: 'l1', s: 6, a: 4, r: 22, dmg: 5, reach: .72, hs: 17, bs: 11, kb: 1.6, lunge: [3, 8, 3], limb: 'fl', chain: ['l2', 'l3', 'heavy', 'launch', 'sweep', 'pounce', 'special', 'ult', 'grab'] },
  l2: { clip: 'l2', s: 6, a: 4, r: 22, dmg: 5, reach: .76, hs: 18, bs: 11, kb: 1.6, lunge: [2, 8, 3.6], limb: 'fr', chain: ['l3', 'heavy', 'launch', 'sweep', 'pounce', 'special', 'ult', 'grab'] },
  l3: { clip: 'l3', s: 9, a: 4, r: 33, dmg: 9, reach: .82, hs: 26, bs: 14, kb: 6, lunge: [6, 11, 5], limb: 'mouth', snap: 1, chain: ['special', 'ult'] },
  heavy: { clip: 'heavy', s: 18, a: 5, r: 43, dmg: 16, reach: .85, hs: 34, bs: 18, kb: 7, guard: 34, kd: 1, lunge: [14, 20, 4.5], limb: 'fl', big: 1, cost: 12, chain: ['special', 'ult'] },
  launch: { clip: 'launch', s: 10, a: 4, r: 37, dmg: 9, reach: .7, hs: 40, bs: 14, kb: 1.4, up: 8.4, guard: 16, lunge: [7, 12, 3.6], limb: 'mouth', big: .7, cost: 10, chain: ['jump', 'special', 'ult'] },
  sweep: { clip: 'sweep', s: 9, a: 4, r: 28, dmg: 6, reach: .85, hs: 30, bs: 12, kb: 2, trip: 1, guard: 14, lunge: [5, 10, 3], limb: 'fl', chain: ['special', 'ult'] },
  pounce: { clip: 'pounce', s: 14, a: 12, r: 45, dmg: 12, reach: .45, hs: 30, bs: 17, kb: 7, kd: 1, guard: 18, lunge: [13, 27, 9], hop: 3.4, limb: 'fl', big: .8, cost: 14, chain: ['special', 'ult'] },
  air: { clip: 'air', s: 6, a: 20, r: 60, dmg: 9, reach: .5, hs: 24, bs: 14, kb: 4, limb: 'fl', airborne: 1, chain: [] },
  grab: { clip: 'grab', s: 8, a: 3, r: 30, dmg: 15, reach: .5, throw: 1, lunge: [4, 9, 4], limb: 'fl', chain: [] },
  rush: { clip: 'l3', s: 7, a: 40, r: 62, dmg: 7, reach: .6, hs: 22, bs: 9, kb: 3, lunge: [5, 36, 9.5], multi: 9, hits: 4, last: { kd: 1, kb: 8, dmg: 11 }, limb: 'mouth', chain: ['ult'], loopClip: 26 },
  shadow: { clip: 'launch', s: 24, a: 6, r: 52, dmg: 17, reach: .95, hs: 40, bs: 16, kb: 2, up: 8.8, blink: 14, limb: 'mouth', big: 1, chain: ['ult', 'jump'] },
  quake: { clip: 'heavy', s: 18, a: 5, r: 48, dmg: 12, reach: .8, hs: 34, bs: 18, kb: 6, kd: 1, shot: 'quake', limb: 'fl', big: 1.2, armor: 1, chain: ['ult'] },
  roar: { clip: 'roar', s: 15, a: 2, r: 50, dmg: 0, reach: 0, shot: 'roar', shots: [15, 21, 27], limb: 'mouth', chain: ['ult'] },
  jugger: { clip: 'charge', s: 16, a: 46, r: 88, dmg: 20, reach: .35, hs: 40, bs: 24, kb: 12, kd: 1, guard: 45, lunge: [15, 60, 10], armor: 1, limb: 'mouth', big: 1.3, chain: ['ult'], stopOnHit: 1 },
  boulder: { clip: 'hurl', s: 28, a: 1, r: 52, dmg: 0, reach: 0, shot: 'boulder', limb: 'fl', chain: ['ult'] }
};
const SPECIAL = { wolf: 'rush', tiger: 'shadow', bear: 'quake', lion: 'roar', rhino: 'jugger', gorilla: 'boulder' };
const FURY_COST = 34, WALL = 8.6, G_ = 24, DT = 1 / 60;
const AURA = { wolf: '#9fd8ff', tiger: '#ff9a3a', bear: '#e8b070', lion: '#ffd050', rhino: '#d8e0c0', gorilla: '#c8d0ff' };

class Pad {
  constructor() { this.l = this.r = this.u = this.d = this.g = false; this.buf = {}; this.tap = { l: -99, r: -99 }; this.f = 0; }
  press(n) { this.buf[n] = 9; } take(n) { if (this.buf[n] > 0) { this.buf[n] = 0; return true; } return false; }
  dir(n, on) { if (on && !this[n] && (n === 'l' || n === 'r')) { if (this.f - this.tap[n] < 15) { this.press('dash'); this.dashDir = n === 'l' ? -1 : 1; } this.tap[n] = this.f; } if (on && !this[n] && n === 'u') this.press('jump'); this[n] = on; }
  tick() { this.f++; for (const k in this.buf) if (this.buf[k] > 0) this.buf[k]--; } clear() { this.l = this.r = this.u = this.d = this.g = false; this.buf = {}; }
}

class Fighter {
  constructor(o, side) {
    const s = SPECIES[o.key], lv = o.lv || 1, st = o.st || {}, c = o.cond || { atk: 1, def: 1, spd: 1, start: 1, fury: 1 };
    this.o = o; this.key = o.key; this.name = o.name; this.side = side; this.pad = new Pad(); this.beast = new Beast(o.key, o.coat, { size: o.size || 1 }); this.beast.anger = 1; this.beast.stiff = 16; this.beast.U.uDirt.value = o.dirt || 0; this.beast.U.uWound.value = o.wound || 0;
    this.max = 112 * s.stats.hp * (1 + .06 * (lv - 1)) * (o.boss ? 1.12 : 1); this.start = this.max * c.start; this.atk = s.stats.atk * (1 + .045 * (lv - 1) + .03 * (st.pow || 0)) * c.atk; this.def = (1 + .02 * (lv - 1) + .03 * (st.grd || 0)) * c.def; this.spd = s.stats.spd * (1 + .012 * (st.spd || 0)) * c.spd; this.furyGain = c.fury * (1 + .03 * (st.hrt || 0));
    this.half = s.half * s.scale * (o.size || 1) * 1.02; this.wins = 0; this.fury = o.fury || 0; this.wind = !!o.wind; this.aura = AURA[o.key]; this.reset(side ? 1 : -1);
  }
  reset(s) { Object.assign(this, { x: s * 2.7, y: 0, vx: 0, vy: 0, dir: -s, yaw: -s * (Math.PI / 2 - .24), state: 'idle', t: 0, hp: this.start, lag: this.start, grd: 100, mv: null, stun: 0, comboN: 0, comboD: 0, inv: 0, armor: 0, jug: 0, hitN: 0, stop: 0, flashT: 0, moveId: 0, shown: 0 }); this.beast.stop(); this.beast.dead = false; this.beast.eyesShut = 0; this.beast.U.uFade.value = 0; }
  set(s, t = 0) { this.state = s; this.t = t; if (s !== 'atk') this.mv = null; }
  get free() { return this.state === 'idle' || this.state === 'guard'; } get air() { return this.y > .02; }
  start_(name, F) {
    let m = MOVES[name]; if (name === 'special') { if (this.fury < FURY_COST) return false; this.fury -= FURY_COST; m = MOVES[SPECIAL[this.key]]; F.fx.wave(this.beast.bonePos(CHEST), this.aura, 3); Snd.voice(this.beast.s.voice, .5, .4); F.pop(this.beast.s.special, this.side); }
    if (name === 'ult') { if (this.fury < 100 || F.cine) return false; F.startUlt(this); return true; }
    if (m.cost) { if (this.grd < m.cost * .5) return false; this.grd = Math.max(1, this.grd - m.cost); }
    this.set('atk'); this.mv = m; this.mname = name; this.done = 0; this.hitN = 0; this.moveId++; this.nextHit = 0; if (m.hop) this.vy = 0; Snd.play('whoosh'); return true;
  }
  read(F) { // inputs to a move name
    const p = this.pad, fwd = this.dir > 0 ? p.r : p.l; if (p.take('ult')) return 'ult'; if (p.take('special')) return 'special'; if (p.take('grab')) return 'grab'; if (p.take('heavy')) return p.u ? 'launch' : p.d ? 'launch' : fwd ? 'pounce' : 'heavy'; if (p.take('light')) return p.d ? 'sweep' : 'light'; return null;
  }
  step(F) {
    const o = F.other(this), p = this.pad; p.tick(); if (this.stop > 0) { this.stop--; return; } this.t++; if (this.inv > 0) this.inv--; const m = this.mv;
    if (this.free && !this.air) this.dir = o.x > this.x ? 1 : -1;
    if (this.state !== 'guard' && this.state !== 'blockstun') this.grd = Math.min(100, this.grd + .32); this.guardT = p.g ? (this.guardT || 0) + 1 : 0; let target = 0;
    switch (this.state) {
      case 'idle': case 'guard': {
        const wasGuard = this.state === 'guard'; if (p.g && !this.air) { if (!wasGuard) this.set('guard'); } else if (wasGuard) this.set('idle');
        const a = this.read(F); if (a) { if (this.start_(a === 'light' ? 'l1' : a, F)) break; if (a === 'ult' || a === 'special') F.nope(this); }
        if (p.take('dash')) { const d = p.dashDir || (p.l ? -1 : p.r ? 1 : -this.dir); p.dashDir = 0; if (this.grd > 14) { this.grd -= 14; this.set('dash'); this.dd = d; this.vx = d * 11.5 * this.spd; this.inv = 9; Snd.play('whoosh'); F.fx.dust(V3(this.x, .1, 0), 6); break; } }
        if (p.take('jump')) { this.set('jump'); this.vy = 9.2; this.vx = (p.r ? 1 : p.l ? -1 : 0) * 5 * this.spd; F.fx.dust(V3(this.x, .1, 0), 6); break; }
        if (this.state === 'idle') target = ((p.r ? 1 : 0) - (p.l ? 1 : 0)) * ((p.r ? 1 : -1) === this.dir ? 4.3 : 3.2) * this.spd; this.vx = damp(this.vx, target, 16, DT); break;
      }
      case 'dash': this.vx *= .935; if (this.t > 12 && this.dd === this.dir) { const a = this.read(F); if (a && this.start_(a === 'light' ? 'l1' : a, F)) break; } if (this.t > 19) this.set('idle'); break;
      case 'jump': { const a = this.read(F); if (a === 'special' || a === 'ult' || a === 'grab') p.press(a); else if (a) { const v = this.vx; this.start_('air', F); this.vx = v; } break; }
      case 'atk': {
        const t = this.t; let vx = this.vx * .86; if (m.lunge && t >= m.lunge[0] && t <= m.lunge[1] && !(m.stopOnHit && this.done)) vx = this.dir * m.lunge[2] * (.6 + .4 * this.spd); if (!m.airborne) this.vx = vx; if (m.hop && t === m.s - 1) this.vy = m.hop;
        if (m.blink) { this.beast.U.uFade.value = sstep(0, 1, t < m.blink ? t / 10 : (24 - t) / 9); if (t === 4 || t === m.blink) for (let i = 0; i < 26; i++) F.fx.parts.add({ x: this.x + rand(-.8, .8), y: rand(.2, 1.3), z: rand(-.4, .4), vx: rand(-1, 1), vy: rand(.2, 1.6), drag: 2, size: .5, grow: .8, life: .7, glow: 0, r: .03, gr: .025, b: .04, al: .7 }); if (t === m.blink) { const nx = clamp(o.x + this.dir * (this.half + o.half + .25), -WALL, WALL); this.x = nx; this.dir = o.x > this.x ? 1 : -1; this.yaw = this.face(); } }
        if (m.shot && (m.shots ? m.shots.includes(t) : t === m.s)) F.shoot(this, m.shot); const on = m.dmg > 0 && t >= m.s && t < m.s + m.a; if (on && (!this.done || (m.multi && this.hitN < m.hits && t >= this.nextHit))) F.tryHit(this, o, m);
        if (t === m.s && m.big && !this.air && !m.up) { F.fx.dust(V3(this.x + this.dir * 1.1, .08, 0), 8); }
        if (t === m.s && (!m.shot || m.shot === 'quake')) { const at = this.limb(m); at.x = this.x + this.dir * (this.half + .25); at.z = .55; if (m.limb !== 'mouth') F.fx.slash(at, this.aura, this.dir, m.big ? -1.1 * this.dir : m.clip === 'l2' ? .4 : -.3, m.big ? 3 : 2.3); }
        if ((this.done && t >= m.s + 2) || t > m.s + m.a + 7) { let a = this.peek(); if (a === 'light') a = m.clip === 'l1' ? 'l2' : m.clip === 'l2' ? 'l3' : null; if (a && m.chain.includes(a)) { this.read(F); if (a !== 'ult' || this.fury >= 100) { if (this.start_(a, F)) break; } } if (this.done && m.chain.includes('jump') && p.take('jump')) { this.set('jump'); this.vy = 9.4; this.vx = this.dir * 3.5; break; } }
        if (t >= m.r && !(m.airborne && this.air)) this.set('idle'); if (m.stopOnHit && this.done && t < 60) this.t = 60; break;
      }
      case 'hit': case 'blockstun': this.vx *= .90; if (this.t >= this.stun) { this.set('idle'); this.free_(); } break;
      case 'stun': this.vx *= .85; if (this.t >= this.stun) { this.set('idle'); this.grd = 60; this.free_(); } break;
      case 'float': if (!this.air && this.vy <= 0 && this.t > 3) { if (this.bounce) { this.bounce = 0; this.vy = 4.2; } else { this.set(this.hp <= 0 ? 'ko' : 'down'); Snd.play('land'); F.fx.dust(V3(this.x, .1, 0), 12); F.fx.shake += .12; } } this.vx *= .985; break;
      case 'down': this.vx *= .84; this.inv = 2; if (this.t > 26) { this.set('getup'); this.free_(); } break;
      case 'getup': this.inv = 4; if (p.g) this.guardT = 9; if (this.t > 17) this.set('idle'); break;
      case 'ko': this.vx *= .88; this.inv = 99; break;
      case 'win': case 'intro': case 'held': this.vx *= .8; break;
    }
    if (this.air || this.vy > 0) { const g = this.state === 'float' ? G_ * .8 * (1 + this.jug * .09) : G_; this.vy -= g * DT; this.y += this.vy * DT; if (this.y <= 0) { this.y = 0; this.vy = 0; if (this.state === 'jump' || (this.mv && this.mv.airborne)) { this.set('idle'); Snd.play('land'); F.fx.dust(V3(this.x, .1, 0), 7); } } }
    this.x += this.vx * DT; if (Math.abs(this.x) > WALL) { if (this.state === 'float' && Math.abs(this.vx) > 6) { this.vx *= -.5; this.vy = 5; F.fx.hit(V3(this.x, this.y + .8, 0), '#fff0d0', 1.1); F.fx.shake += .3; Snd.play('heavy'); this.hurtBy(4, F); } this.x = clamp(this.x, -WALL, WALL); }
  }
  peek() { const b = this.pad.buf, p = this.pad, fwd = this.dir > 0 ? p.r : p.l; return b.ult > 0 ? 'ult' : b.special > 0 ? 'special' : b.grab > 0 ? 'grab' : b.heavy > 0 ? (p.u || p.d ? 'launch' : fwd ? 'pounce' : 'heavy') : b.light > 0 ? (p.d ? 'sweep' : 'light') : null; }
  free_() { this.comboN = 0; this.comboD = 0; this.jug = 0; }
  hurtBy(d, F) { if (this.hp <= 0) return; this.hp -= d; if (this.hp <= 0) { if (this.wind) { this.wind = false; this.hp = this.max * .12; F.pop('Second wind', this.side); F.fx.parry(this.beast.bonePos(CHEST)); this.fury = Math.min(100, this.fury + 40); } else { this.hp = 0; F.ko(this); } } }
  limb(m) { return m.limb === 'mouth' ? this.beast.mouth() : this.beast.bonePos(m.limb === 'fr' ? FR + 2 : FL + 2); } face() { return this.dir * (Math.PI / 2 - .24); }
  pose(dt) {
    const b = this.beast, m = this.mv, s = this.state; b.speed = 0; b.lean = 0; let base = BASE.fight; const play = (c, f) => { b.clip = CLIP[c]; b.cf = Math.min(f, clipLen(b.clip) - .01); };
    if (s === 'atk') { let f = this.t; if (m.loopClip && f > 6 && f < m.s + m.a) f = 6 + ((f - 6) % m.multi) / m.multi * 13; if (m.blink) f = Math.max(0, f - 14); play(m.clip, f); if (m.airborne) base = BASE.air; } else if (s !== 'intro' && s !== 'win' && s !== 'cine') b.clip = null;
    if (s === 'idle' || s === 'dash') b.speed = this.vx * this.dir; if (s === 'guard' || s === 'blockstun') base = BASE.guard; if (s === 'jump') base = BASE.air; if (s === 'hit') base = this.hard ? BASE.hurtHi : BASE.hurt; if (s === 'stun') { base = BASE.stun; b.lean = Math.sin(this.t * .12) * .15; } if (s === 'held') base = BASE.hurtHi; if (s === 'float') base = BASE.float; if (s === 'down' || s === 'ko') base = BASE.down;
    b.dead = s === 'ko'; b.eyesShut = s === 'ko' || s === 'down' ? 1 : s === 'stun' ? .5 : 0; if (this.custom) base = this.custom; b.base = base; if (this.stop > 0) { b.shiver = s === 'hit' || s === 'float' ? 1 : 0; } else b.shiver = 0;
    this.yaw += angDiff(this.yaw, this.face()) * (1 - Math.exp(-12 * dt)); b.g.position.set(this.x + (this.stop > 0 && (s === 'hit' || s === 'float') ? Math.sin(performance.now() * .12) * .035 : 0), this.y, 0); b.g.rotation.y = this.yaw; b.update(this.stop > 0 ? dt * .05 : dt, s === 'intro' || s === 'win' || s === 'cine'); this.lag = this.hp < this.lag && this.comboN === 0 ? damp(this.lag, this.hp, 4, dt) : Math.max(this.lag, this.hp);
  }
}

class Fight {
  // opt: {place, scene, a, b, cpu:[bool,bool], skill, best, onEnd, hud}
  constructor(opt) {
    Object.assign(this, opt); this.fx = new FX(opt.scene); this.f = [new Fighter(opt.a, 0), new Fighter(opt.b, 1)]; for (const f of this.f) { opt.scene.add(f.beast.g); f.beast.U.uRim.value.set(opt.place.c.rim).multiplyScalar(1.15); }
    this.shots = []; this.round = 1; this.phase = 'intro'; this.t = 0; this.slow = 1; this.acc = 0; this.time = 60; this.cine = null; this.camP = V3(0, 1.6, 9); this.camL = V3(0, 1, 0); this.brains = this.f.map((_, i) => opt.cpu[i] ? { t: 0, seen: -1, hold: 0 } : null); this.zoom = 0; this.stats = { maxCombo: 0, parries: 0 }; this.f.forEach(f => { f.set('intro'); });
  }
  other(f) { return this.f[1 - f.side]; }
  pop(t, side) { this.hud.pop(t, side); } nope(f) { if (!this.cpu[f.side]) this.hud.nope(f.side); }
  update(dt) {
    const sdt = dt * this.slow; this.acc += sdt; let n = 0; while (this.acc >= DT && n++ < 5) { this.acc -= DT; this.step(); } if (n > 5) this.acc = 0;
    for (const f of this.f) f.pose(this.cine && this.cine.freeze && f !== this.cine.f ? sdt * .02 : sdt); this.fx.update(sdt); this.camera(dt); this.hud.update(this);
    Snd.heat = clamp(1 - Math.min(this.f[0].hp / this.f[0].max, this.f[1].hp / this.f[1].max) + (this.phase === 'fight' ? .3 : 0));
  }
  step() {
    this.t++; const [a, b] = this.f; if (this.cine) return this.stepUlt();
    if (this.phase === 'intro') { if (this.t === 1) this.hud.card(this, 0); const T = this.round === 1 ? 118 : 10; if (this.round === 1) { if (this.t === 12) { a.beast.play('roar'); Snd.voice(a.beast.s.voice, .9, .6, a.key === 'wolf' ? 'howl' : 'growl'); } if (this.t === 62) { this.hud.card(this, 1); b.beast.play('roar'); Snd.voice(b.beast.s.voice * .9, .9, .6); } }
      if (this.t === T) { this.hud.big(this.round === 3 ? 'Final round' : 'Round ' + this.round, ''); Snd.play('gong'); } if (this.t === T + 62) { this.hud.big('Fight', 'go'); Snd.play('bell'); this.phase = 'fight'; this.t = 0; a.set('idle'); b.set('idle'); a.pad.clear(); b.pad.clear(); } for (const f of this.f) f.t++; return; }
    if (this.phase === 'fight') { if (this.t % 60 === 0 && this.time > 0 && !this.endless) { this.time--; if (this.time === 0) this.timeUp(); } this.brains.forEach((br, i) => br && this.think(this.f[i], br)); }
    a.step(this); b.step(this); this.push(); this.stepShots();
    if (this.phase === 'ko') { if (this.t === 1) this.slow = .22; if (this.t === 22) this.slow = 1; const W = this.winner; if (this.t > 60 && this.t < 70 && W && W.state === 'idle') { W.set('win'); W.beast.play(W.key === 'gorilla' ? 'drum' : 'roar', W.key === 'gorilla' ? 1 : .8, W.key === 'gorilla'); Snd.voice(W.beast.s.voice, 1.2, .7, W.key === 'wolf' ? 'howl' : 'growl'); }
      if (this.t === 190) { const need = Math.ceil((this.best || 3) / 2); if (W && W.wins >= need) { this.phase = 'end'; this.onEnd(W.side, this); } else this.nextRound(); } }
  }
  nextRound() { this.round++; const lost = this.f.map(f => f.hp); this.f.forEach((f, i) => { f.reset(i ? 1 : -1); f.set('intro'); }); this.shots.forEach(s => s.m?.removeFromParent()); this.shots = []; this.phase = 'intro'; this.t = 0; this.time = 60; this.hud.clear(); this.winner = null; }
  push() { const [a, b] = this.f; if ([a, b].some(f => f.state === 'ko' || f.state === 'down' || (f.mv && f.mv.blink && f.t < 20))) return; if (Math.abs(a.y - b.y) > 1.25) return; const min = a.half + b.half - .12, d = b.x - a.x, o = min - Math.abs(d); if (o > 0) { const s = d >= 0 ? 1 : -1, wa = Math.abs(a.x) >= WALL ? 0 : 1, wb = Math.abs(b.x) >= WALL ? 0 : 1, w = wa + wb || 1; a.x = clamp(a.x - s * o * wa / w * .5, -WALL, WALL); b.x = clamp(b.x + s * o * wb / w * .5, -WALL, WALL); } }
  gap(a, b) { return Math.abs(a.x - b.x) - a.half - b.half; }
  tryHit(a, d, m) {
    if (d.inv > 0 || d.state === 'ko' || d.state === 'down') return; const front = (d.x - a.x) * a.dir; if (front < -.4 || this.gap(a, d) > m.reach || Math.abs(a.y - d.y) > (m.up ? 2.4 : 1.7)) return; if (m.throw) { if (d.air || d.state === 'hit' || d.state === 'float') return; a.done = 1; return this.throw_(a, d); }
    a.done = 1; a.hitN++; a.nextHit = a.t + (m.multi || 0); if (m.multi && a.hitN === m.hits) { m = { ...m, ...m.last }; a.t = Math.max(a.t, m.s + m.a - 8); } this.hit(a, d, m, this.point(a, d, m));
  }
  point(a, d, m) { const p = a.limb(m); p.x = d.x - a.dir * d.half * .78; p.y = clamp(p.y, d.y + .3, d.y + 1.5); p.z = .5; return p; }
  hit(a, d, m, at, shot) {
    const big = m.big || 0; let stop = big ? 11 : 6;
    if (d.state === 'guard' || d.state === 'blockstun') {
      if (d.state === 'guard' && d.guardT <= 8 && !shot) { this.fx.parry(at); Snd.play('parry'); a.set('stun'); a.stun = 46; a.vx = -a.dir * 3; a.stop = d.stop = 14; d.fury = Math.min(100, d.fury + 16 * d.furyGain); d.set('idle'); this.pop('Parry', d.side); if (!d.side) this.stats.parries++; this.zoom = .5; return; }
      d.grd -= m.guard || m.dmg * 1.1; d.vx = a.dir * (m.kb * .7 + 1); if (!shot) a.vx = -a.dir * 1.6; d.hurtBy(Math.min(d.hp - .5, m.dmg * .1 * a.atk), this); d.fury = Math.min(100, d.fury + 2); a.stop = d.stop = stop * .7 | 0; this.fx.block(at); Snd.play('block'); if (d.grd <= 0) { d.grd = 0; d.set('stun'); d.stun = 80; this.pop('Guard broken', a.side); Snd.play('heavy'); this.fx.shake += .3; } else { d.set('blockstun'); d.stun = m.bs || 12; } return;
    }
    const counter = d.state === 'atk' && d.t < d.mv.s, arm = d.state === 'atk' && ((d.mv.armor && d.t < d.mv.s + d.mv.a) || (d.beast.s.armor && d.mname === 'heavy' && d.t < d.mv.s && !big)); d.comboN++; const scale = Math.max(.3, Math.pow(.88, d.comboN - 1)) * (counter ? 1.25 : 1) * (arm ? .6 : 1), dmg = m.dmg * a.atk / d.def * scale; d.comboD += dmg; a.fury = Math.min(100, a.fury + dmg * .95 * a.furyGain); d.fury = Math.min(100, d.fury + dmg * .7 * d.furyGain); if (!a.side) this.stats.maxCombo = Math.max(this.stats.maxCombo, d.comboN);
    if (counter) { this.pop('Counter', a.side); stop += 5; } a.stop = shot ? 0 : stop; d.stop = stop + 2; d.beast.U.uFlash.value = big ? .75 : .45; d.beast.U.uWound.value = clamp(1.1 - d.hp / d.max * 1.1); this.fx.hit(at, a.aura, big ? 1.5 : .95, a.dir); this.fx.shake += big ? .42 : .13; this.fx.ca += big ? .9 : .25; if (big) { this.fx.flash += .12; this.zoom = .55; } Snd.play(big || m.snap ? 'heavy' : 'light'); if (big || Math.random() < .3) Snd.voice(d.beast.s.voice * 1.25, .28, .35);
    if (m.stun) { d.set('stun'); d.stun = m.stun; d.vx = a.dir * m.kb; } else if (!arm) {
      if (m.up || d.air || d.state === 'float') { d.set('float'); d.jug++; d.vy = m.up ? m.up : Math.max(3.2, 5.6 - d.jug * .5); d.y = Math.max(d.y, .05); d.vx = a.dir * (m.up ? m.kb : m.kb * .55 + .8); if (m.airborne || m.kd) { d.vy = m.airborne ? -7 : 4; d.vx = a.dir * m.kb; d.bounce = 1; } }
      else if (m.kd || m.trip) { d.set('float'); d.vy = m.trip ? 2.6 : 4.8; d.y = .05; d.vx = a.dir * m.kb * .9; }
      else { d.hard = big || m.snap; d.set('hit'); d.stun = m.hs + (counter ? 8 : 0); d.vx = a.dir * m.kb; }
    }
    if (d.comboN > 1) this.hud.combo(a.side, d.comboN, d.comboD); d.hurtBy(dmg, this);
  }
  throw_(a, d) { a.set('cine'); a.beast.clip = CLIP.toss; a.beast.cf = 0; a.beast.rate = 1; d.set('held'); d.vx = 0; d.comboN = 1; this.tossing = { a, d, t: 0 }; Snd.voice(a.beast.s.voice, .5, .5); }
  stepToss() { const T = this.tossing; if (!T) return; const { a, d } = T; T.t++; if (T.t < 17) { d.x = clamp(a.x + a.dir * (a.half + d.half - .35), -WALL, WALL); d.y = sstep(4, 14, T.t) * .7; } if (T.t === 17) { this.hit(a, d, { dmg: MOVES.grab.dmg, kd: 1, kb: 9, big: 1.1 }, V3((a.x + d.x) / 2, 1.1, .5)); d.y = Math.max(d.y, .5); } if (T.t > 36) { if (a.state === 'cine') a.set('idle'); this.tossing = null; } }
  shoot(a, kind) {
    const s = { kind, a, x: a.x + a.dir * (a.half + .3), y: 1, dir: a.dir, t: 0 }; if (kind === 'quake') { s.vx = 9; s.life = 62; this.fx.ring(V3(a.x + a.dir, 0, 0), a.aura, 8); this.fx.shake += .5; Snd.play('quake'); } if (kind === 'roar') { s.vx = 11; s.life = 32; Snd.voice(a.beast.s.voice, .6, .6); this.fx.shake += .1; }
    if (kind === 'boulder') { s.vx = 10.5; s.vy = .8; s.y = 1.7; s.life = 80; s.m = new THREE.Mesh(rockGeo(5, '#5a5548', '#a8a08a'), vcMat({ flatShading: true })); s.m.scale.setScalar(.36); s.m.castShadow = true; this.scene.add(s.m); Snd.play('whoosh'); } this.shots.push(s);
  }
  stepShots() {
    this.stepToss(); for (let i = this.shots.length; i--;) { const s = this.shots[i], d = this.other(s.a); s.t++; s.x += s.dir * s.vx * DT; let dead = s.t > s.life || Math.abs(s.x) > WALL + 2;
      if (s.kind === 'quake' && s.t % 3 === 0) { this.fx.parts.burst(V3(s.x, .05, rand(-.4, .4)), 5, { color: '#8a6a4a', speed: 4.5, size: .16, life: .6, glow: 0, g: 12 }); this.fx.dust(V3(s.x, .1, 0), 3, '#a8907a', 1.4); this.fx.quad(V3(s.x, .5, .2), 'a=smoothstep(.5,.0,abs(v.x)+.25*(v.y+1.))*(1.-t)*smoothstep(-1.,-.6,v.y);', .22, 1.5, s.a.aura, { hdr: 1.4 }); }
      if (s.kind === 'roar' && s.t % 3 === 0) this.fx.quad(V3(s.x, 1.05, .1), 'float q=.35+t*.5;a=smoothstep(.10,.0,abs(length(v*vec2(2.2,1.))-q))*(1.-t);', .24, 2 + s.t * .05, s.a.aura, { hdr: 2 });
      if (s.kind === 'boulder') { s.vy -= 7 * DT; s.y += s.vy * DT; s.m.position.set(s.x, s.y, .1); s.m.rotation.z -= s.dir * .16; if (s.y < .3) dead = true; }
      const near = Math.abs(s.x - d.x) < d.half + (s.kind === 'boulder' ? .4 : .2), y = s.kind === 'quake' ? d.y < .45 : s.kind === 'roar' ? d.y < 1.6 : Math.abs(d.y + .7 - s.y) < 1.1;
      if (!dead && near && y && !(d.inv > 0) && d.state !== 'ko' && d.state !== 'down') { this.hit(s.a, d, s.kind === 'quake' ? { dmg: 11, up: 7, kb: 3, guard: 26, bs: 16 } : s.kind === 'roar' ? { dmg: 5, kb: 3.4, guard: 16, bs: 14, stun: 34 } : { dmg: 17, kd: 1, kb: 7, guard: 30, bs: 18, big: 1.1 }, V3(d.x - s.dir * .5, s.kind === 'quake' ? .5 : Math.max(.5, s.y), .5), true); dead = true; }
      if (dead) { if (s.m) { this.fx.parts.burst(V3(s.x, s.y, 0), 22, { color: '#8a8270', speed: 6, size: .15, life: .7, glow: 0, g: 14 }); this.fx.dust(V3(s.x, .2, 0), 8, '#a8a08a'); s.m.geometry.dispose(); s.m.removeFromParent(); Snd.play('land'); } this.shots.splice(i, 1); } }
  }
  // ---------- Ultimate ----------
  startUlt(f) { f.fury = 0; f.set('cine'); f.vx = 0; this.cine = { f, d: this.other(f), t: 0, freeze: true, n: 0 }; f.beast.play('roar', .8); Snd.play('charge'); Snd.voice(f.beast.s.voice, 1.3, .8, f.key === 'wolf' ? 'howl' : 'growl'); this.hud.ult(f); }
  stepUlt() {
    const c = this.cine, { f, d } = c, t = ++c.t, T0 = 58; if (t < T0) { if (t % 3 === 0) { const p = f.beast.bonePos(CHEST); this.fx.parts.burst(p, 4, { color: f.aura, speed: 3.5, size: .07, life: .8, g: -5, hdr: 3 }); } if (t === 14) { this.fx.wave(f.beast.mouth(), f.aura, 6, .8); this.fx.shake += .4; } return; }
    if (t === T0) { c.freeze = false; f.dir = d.x > f.x ? 1 : -1; c.ok = this.gap(f, d) < 5.5 && d.y < 1.5 && d.state !== 'down' && !(d.inv > 0 && d.state === 'dash'); c.block = d.state === 'guard' || d.state === 'blockstun'; c.x0 = f.x; Snd.play('whoosh'); }
    if (t <= T0 + 12) { const k = sstep(0, 12, t - T0), to = c.ok ? d.x - f.dir * (f.half + d.half - .15) : clamp(f.x + f.dir * .5, -WALL, WALL); f.x = c.ok ? lerp(c.x0, to, k) : to; f.beast.clip = CLIP.pounce; f.beast.rate = 0; f.beast.cf = lerp(8, 18, k); f.y = Math.sin(k * Math.PI) * .5; this.fx.dust(V3(f.x, .1, 0), 2); return; }
    f.y = 0; f.beast.rate = 1; if (!c.ok) { this.cine = null; f.set('stun'); f.stun = 44; f.beast.clip = null; this.pop('Missed', f.side); return; } const u = t - T0 - 13, total = 46 * (c.block ? .45 : 1) * f.atk / d.def; if (u === 0) { d.set('held'); d.mv = null; d.comboN = Math.max(1, d.comboN); }
    if (u < 72) { if (u % 8 === 0) { const w = ['l1', 'l2', 'l3'][c.n % 3]; f.beast.clip = CLIP[w]; f.beast.cf = 4; f.beast.rate = 1.2; } if (u % 8 === 4) { c.n++; const at = V3(d.x - f.dir * rand(.1, .7), rand(.5, 1.4), .6); d.comboN++; d.comboD += total * .075; d.custom = c.n % 2 ? BASE.hurt : BASE.hurtHi; d.beast.U.uFlash.value = .5; this.fx.hit(at, f.aura, 1, f.dir); this.fx.slash(at, f.aura, f.dir, rand(-1, 1), 3.4); this.fx.shake += .2; this.fx.ca += .3; Snd.play('light'); this.hud.combo(f.side, d.comboN, d.comboD); d.hp = Math.max(1, d.hp - total * .075); } return; }
    if (u === 72) { f.beast.clip = CLIP.heavy; f.beast.cf = 4; f.beast.rate = .9; d.custom = BASE.stun; Snd.voice(f.beast.s.voice, .7, .7); }
    if (u === 90) { const at = V3(d.x, .9, .5); d.custom = null; this.cine = null; f.set('cine'); this.after = 26; for (let i = 0; i < 3; i++) this.fx.ring(V3(d.x, 0, 0), f.aura, 8 + i * 4, .5 + i * .2); this.fx.parts.burst(at, 90, { color: f.aura, speed: 13, size: .10, life: 1, hdr: 4 }); this.fx.dust(at, 26, '#c0a88a', 6); this.fx.flash = .7; this.fx.shake += 1.1; this.fx.ca = 2.4; Snd.play('quake'); d.set('held'); this.hit(f, d, { dmg: total * .4 / f.atk * d.def / Math.max(.3, Math.pow(.88, d.comboN)), kd: 1, kb: 11, big: 1.6 }, at); f.set('atk'); f.mv = { ...MOVES.heavy, s: -9, a: 0, chain: [] }; f.t = 22; f.done = 1; }
  }
  timeUp() { const [a, b] = this.f, ra = a.hp / a.max, rb = b.hp / b.max, L = ra < rb ? a : b; this.hud.big('Time', ''); L.set('ko'); this.ko(L, true); }
  ko(d, time) { if (this.phase !== 'fight') return; this.phase = 'ko'; this.t = 0; this.winner = this.other(d); this.winner.wins++; if (!time) { this.hud.big('Knockout', 'ko'); Snd.play('ko'); this.fx.shake += .7; this.fx.ca = 2; this.fx.flash = .4; if (d.state !== 'float') { d.set('float'); d.vy = 4.6; d.y = .05; d.vx = this.winner.dir * 6; } } }
  // ---------- Camera ----------
  camera(dt) {
    const [a, b] = this.f, cam = this.cam, asp = Math.max(1, 1.3 / cam.aspect), mid = (a.x + b.x) / 2, gap = Math.abs(a.x - b.x), t = performance.now() * .001; let P, L, k = 6; this.zoom = damp(this.zoom, 0, 3, dt); let dark = 0;
    if (this.cine) { const c = this.cine, f = c.f; if (c.t < 58) { const h = f.beast.bonePos(HEAD), q = c.t / 58; P = V3(h.x + f.dir * (2.5 - q * .5), h.y - .15 + q * .2, 2.5 - q * .8); L = h.clone().add(V3(f.dir * .1, -.05, 0)); k = c.t < 3 ? 60 : 9; dark = 1; } else { const u = (c.t - 58) / 100, an = lerp(-.7, .7, u) * f.dir; P = V3(c.d.x - f.dir * 1 + Math.sin(an) * 5.6 * asp, 1.0 + u * .9, Math.cos(an) * 5.4 * asp); L = V3((f.x + c.d.x) / 2, .95, 0); k = 10; dark = .6; } }
    else if (this.phase === 'intro' && this.round === 1 && this.t < 118) { const f = this.t < 60 ? a : b, q = (this.t % 60) / 60, h = f.beast.bonePos(HEAD); P = V3(f.x + f.dir * (3.0 - q * .5), .8 + q * .3, 3.0 * Math.sqrt(asp)); L = V3(h.x - f.dir * .35, h.y - .15, 0); k = this.t % 60 < 3 ? 80 : 6; }
    else if (this.phase === 'ko' && this.t > 45 || this.phase === 'end') { const w = this.winner || a, q = Math.min(1, (this.t - 45) / 150); P = V3(w.x + w.dir * (2.7 - q * .3), 1.0, 4.2 * asp - q * .6); L = V3(w.x + w.dir * .2, 1.05, 0); k = 3; }
    else { const z = clamp(4.5 + gap * .60, 6.0, 10.2) * asp - this.zoom * 1.6, hy = Math.max(a.y, b.y); P = V3(clamp(mid, -6.4, 6.4) + Math.sin(t * .23) * .35, 1.55 + gap * .05 + hy * .35 + (asp - 1) * .7, z); L = V3(clamp(mid, -6.6, 6.6), 1.02 + hy * .34 + (asp - 1) * .3, 0); k = this.phase === 'ko' ? 2.5 : 7; }
    this.camP.lerp(P, 1 - Math.exp(-k * dt)); this.camL.lerp(L, 1 - Math.exp(-k * dt)); cam.position.copy(this.camP); const s = Math.min(this.fx.shake, 1.2) * .16; cam.position.x += Math.sin(t * 71) * s; cam.position.y += Math.sin(t * 83 + 1) * s; cam.lookAt(this.camL); cam.rotation.z += Math.sin(t * 59) * s * .12; this.dark = damp(this.dark || 0, dark, 9, dt);
  }
  // ---------- Rival brain ----------
  think(f, b) {
    const p = f.pad, o = this.other(f), S = this.skill, gap = this.gap(f, o), move = (d) => { p.l = d < 0; p.r = d > 0; }, chance = q => Math.random() < q; if (f.state === 'cine') return;
    const threat = (o.state === 'atk' && o.t < o.mv.s + o.mv.a && gap < o.mv.reach + 1.1 + (o.mv.lunge ? (o.mv.lunge[1] - o.mv.lunge[0]) * DT * o.mv.lunge[2] * .7 : 0)) ? o.moveId : this.shots.some(s => s.a !== f && Math.abs(s.x - f.x) < 3.4) ? -7 - this.shots.length : -1;
    if (threat !== -1 && b.seen !== threat) { b.seen = threat; if (f.free) { if (o.mv && o.mv.throw ? chance(.1 + S * .4) : chance(.12 + S * .68)) { if (threat < -1 && chance(.6)) p.press('jump'); else if (o.mv?.throw) p.press('jump'); else if (o.mv?.guard > 25 && chance(.45)) { p.dashDir = -f.dir; p.press('dash'); } else { b.hold = 14 + rand(16) | 0; move(0); p.g = true; } } } }
    if (b.hold > 0) { b.hold--; p.g = true; if (b.hold === 0) { p.g = false; b.t = 0; if (chance(.3 + S * .6) && gap < .8) p.press(chance(.5) ? 'light' : 'grab'); } return; } p.g = false;
    if (f.state === 'atk' && f.done && f.mv.chain.length && f.t === f.mv.s + 4) { if (chance(.35 + S * .6)) { const c = f.mv.chain; if (f.fury >= 100 && chance(.5)) p.press('ult'); else if (c.includes('jump')) { p.press('jump'); b.airT = 12; } else if (f.fury >= FURY_COST && c.includes('special') && chance(.14 + S * .3)) p.press('special'); else if (c.includes('l2') || c.includes('l3')) { p.d = false; if (f.mv.clip === 'l2' && chance(S * .6)) { p.d = true; p.press('heavy'); } else p.press('light'); } } }
    if (b.airT > 0 && --b.airT === 0) p.press('light'); if (--b.t > 0) return; b.t = lerp(24, 7, S) * rand(.6, 1.4) | 0; p.d = false; p.u = false; move(0); if (!f.free) return; const vuln = o.state === 'stun' || (o.state === 'atk' && o.t > o.mv.s + o.mv.a);
    if (f.fury >= 100 && gap < 4.4 && (vuln || chance(.08 + S * .22)) && !['down', 'getup', 'float'].includes(o.state)) return p.press('ult'); if (vuln && gap < 1) { p.press(chance(.5) ? 'light' : 'heavy'); if (chance(S)) p.d = true; return; }
    if (o.state === 'down') { move(gap > .9 ? f.dir : 0); return; }
    if (gap > 3.2) { if (f.fury >= FURY_COST && ['bear', 'lion', 'gorilla', 'rhino', 'tiger'].includes(f.key) && chance(.10 + S * .35)) return p.press('special'); move(f.dir); if (chance(.12 + S * .1)) { p.dashDir = f.dir; p.press('dash'); } }
    else if (gap > .75) { const r = Math.random(); if (r < .52) move(f.dir); else if (r < .62 + S * .08) { move(f.dir); p.press('heavy'); } else if (r < .74) { p.press('jump'); move(f.dir); b.airT = 16; } else if (r < .84) move(-f.dir); else if (r < .92 && f.fury >= FURY_COST) p.press('special'); }
    else { const r = Math.random(); if (o.state === 'guard') { if (r < .28 + S * .35) p.press('grab'); else if (r < .7) p.press('heavy'); else { p.d = true; p.press('light'); } } else if (r < .42 + S * .12) p.press('light'); else if (r < .62) { p.d = true; p.press('heavy'); } else if (r < .72) p.press('heavy'); else if (r < .80) { p.d = true; p.press('light'); } else if (r < .87) p.press('grab'); else move(-f.dir); }
  }
  dispose() { this.fx.clear(); this.fx.parts.m.removeFromParent(); this.fx.parts.geo.dispose(); for (const f of this.f) f.beast.dispose(); this.shots.forEach(s => s.m?.removeFromParent()); }
}
