// Ties the simulation to the renderer and to the player's hands.
import { Booth } from './commentary.js';
import * as THREE from 'three';
import { Match } from './sim/match.js';
import { FIELD, PULL } from './sim/config.js';
import { solutionPath, THROW_NAME, clampAim } from './sim/disc.js';
import { future, rate, landing, intercept } from './sim/ai.js';
import { TEAMS } from './sim/teams.js';
import { NB } from './render/rig.js';
import { Athlete } from './render/character.js';
import { Animator } from './render/anim.js';
import { Venue, TIMES, VENUES } from './render/env.js';
import { Bench } from './bench.js';
import { prop } from './render/props.js';
import { Lesson } from './lesson.js';
import { Post } from './render/post.js';
import { Fx } from './render/fx.js';
import { Director } from './render/camera.js';
import { Range } from './range.js';
import { clamp, damp, lerp, sat, dist2, wrapPi } from './util.js';

export const QUALITY = {
  low:    { shadow: 1024, grass: 0,   crowd: .7, msaa: 0, dpr: 1.25, lod: 1, ao: 0, bench: 0, lite: 1 },
  medium: { shadow: 2048, grass: .8, crowd: 1, msaa: 4, dpr: 2, lod: 0, ao: 1, bench: 1 },
  high:   { shadow: 4096, grass: 1,   crowd: 1,   msaa: 4, dpr: 2,    lod: 0, ao: 1, bench: 1, hero: 1 },
};
const FR = 420, PF = 14 * NB * 7, DF = 8;
const OPEN = ['#ff5a36', '#ffc233', '#c4ff4a'];

export class Game {
  constructor(canvas, ui, audio, input, settings) {
    Object.assign(this, { canvas, ui, audio, input, settings }); this.state = 'boot'; this.athletes = []; this.anims = []; this.ts = 1; this.slow = 0; this.aiming = false; this.aim = { x: 0, z: 0 }; this.bend = 0; this.loft = .25; this.open = new Map(); this.openT = 0; this.steps = 0; this.lowFps = 0; this.scale = 1; this.fpsT = 0; this.fpsN = 0; this.t = 0; this.discP = new THREE.Vector3(); this.discN = new THREE.Vector3(0, 1, 0); this.spin = 0; this.fade = 1; this.fadeTo = 0;
    const r = this.r = new THREE.WebGLRenderer({ canvas, antialias: false, powerPreference: 'high-performance', stencil: false }); r.toneMapping = THREE.NoToneMapping; r.outputColorSpace = THREE.LinearSRGBColorSpace; r.shadowMap.enabled = true; r.shadowMap.type = THREE.PCFSoftShadowMap; r.info.autoReset = false;
    this.scene = new THREE.Scene(); this.dir = new Director(); this.post = new Post(r); this.fx = new Fx(this.scene); this.ray = new THREE.Raycaster(); this.plane = new THREE.Plane(new THREE.Vector3(0, 1, 0), 0);
    this.booth = new Booth(audio); this.rec = { pose: new Float32Array(FR * PF), disc: new Float32Array(FR * DF), t: new Float64Array(FR), n: 0 };
  }
  build() { this.tier = this.settings.quality === 'auto' ? this.guessTier() : this.settings.quality; this.venue = new Venue(this.r, this.scene, QUALITY[this.tier]); this.resize(); addEventListener('resize', () => this.resize()); }
  guessTier() { try { const k = localStorage.getItem('layout.autoTier'); if (QUALITY[k]) return k; } catch { /* private mode */ } const coarse = matchMedia('(pointer: coarse)').matches; let gpu = ''; try { const g = this.r.getContext(), e = g.getExtension('WEBGL_debug_renderer_info'); gpu = e ? g.getParameter(e.UNMASKED_RENDERER_WEBGL) : ''; } catch { /* privacy settings hide it */ } if (/swiftshader|llvmpipe|software/i.test(gpu)) return 'low'; return coarse ? 'medium' : /intel|mali|adreno [1-5]/i.test(gpu) ? 'medium' : 'high'; }
  setQuality(k) { if (k === 'auto') try { localStorage.removeItem('layout.autoTier'); } catch { /* private mode */ } this.settings.quality = k; this.tier = k === 'auto' ? this.guessTier() : k; this.scale = 1; this.venue.setQuality(QUALITY[this.tier]); this.resize(); }
  resize() {
    const w = Math.max(2, this.canvas.clientWidth || innerWidth), h = Math.max(2, this.canvas.clientHeight || innerHeight), q = QUALITY[this.tier]; let pr = Math.min(devicePixelRatio || 1, q.dpr) * this.scale; const max = this.tier === 'high' ? 2560 * 1440 : 1920 * 1080; if (w * h * pr * pr > max) pr = Math.sqrt(max / (w * h));
    this.r.setPixelRatio(pr); this.r.setSize(w, h, false); this.post.resize(Math.round(w * pr), Math.round(h * pr), q.msaa); this.dir.resize(w / h); this.ph = h * pr;
  }
  /** Hold the frame rate by trading pixels first, then effects. */
  governor(raw) {
    if (this.settings.quality !== 'auto' || document.hidden || raw > .3) return; this.fpsT += raw; this.fpsN++; if (this.fpsT < 1.6) return; const ft = this.fpsT / this.fpsN; this.fpsT = this.fpsN = 0; if (this.state === 'boot' || this.t < 4) return;
    if (ft > 1 / 46) { const bad = ft > 1 / 30; if (bad) this.lowFps = 2; if (++this.lowFps >= 2) { this.lowFps = 0; if (this.tier !== 'low' && this.scale > .72) { this.scale -= bad ? .28 : .14; this.resize(); } else if (this.tier !== 'low') { this.tier = this.tier === 'high' ? 'medium' : 'low'; this.scale = .9; this.venue.setQuality(QUALITY[this.tier]); this.resize(); try { localStorage.setItem('layout.autoTier', this.tier); } catch { /* private mode */ } } else if (this.scale > .72) { this.scale = Math.max(.7, this.scale - .1); this.resize(); } } } else this.lowFps = 0;
  }

  // ---------------------------------------------------------------- starting things
  load(cfg) {
    if (this.cup) { this.scene.remove(this.cup); this.cup = null; }
    for (const a of this.athletes) { this.scene.remove(a.group); a.dispose(); }
    if (this.range) { this.range.dispose(); this.range = null; } this.lesson = null; this.bench?.dispose(); this.bench = null; const place = VENUES[cfg.venue] ? cfg.venue : 'stadium';
    const m = this.m = new Match({ ...cfg, surface: VENUES[place].surface }); this.task = cfg.task ? cfg.task.watch(m) : null; this.pullAt = this.pulled = null; this.clips = []; this.clipQ = []; this.input.split = this.dir.versus = m.seats.length > 1; this.fixed = this.shape = this.dirT = null; this.cfg = cfg; const c0 = new THREE.Color(cfg.teams[0].primary), c1 = new THREE.Color(cfg.teams[1].primary); const near = Math.hypot(c0.r - c1.r, c0.g - c1.g, c0.b - c1.b) < .42; this.kit = [cfg.teams[0].primary, near ? cfg.teams[1].secondary : cfg.teams[1].primary];
    this.athletes = m.players.map(p => { const a = new Athlete(cfg.teams[p.team], p.info, { away: p.team === 1 && near }); a.mat.userData.u.uWet.value = cfg.time === 'rain' ? .8 : 0; a.setLod(QUALITY[this.tier].lod); this.scene.add(a.group); return a; }); this.anims = m.players.map(p => new Animator(p)); this.byP = new Map(m.players.map((p, i) => [p, i]));
    if (QUALITY[this.tier].bench && !cfg.solo) this.bench = new Bench(this, cfg.teams, near); this.venue.setVenue(place); this.audio.place = place; this.fx.sand = place === 'beach'; if (this.venue.key !== cfg.time) this.venue.setTime(cfg.time); this.venue.setTeams(cfg.teams); this.fx.rain.visible = cfg.time === 'rain'; this.fx.paintDisc(cfg.teams[0].primary, cfg.teams[1].primary); this.fx.discMat.emissiveIntensity = this.venue.preset.night > .4 ? .28 : .10; this.fx.trailU.col.value.set(cfg.time === 'day' ? '#ffffff' : '#ffe2a8');
    m.on(e => this.event(e)); this.rec.n = 0; this.aiming = false; this.quick = null; this.slow = 0; this.fx.resetTrail(); this.fx.hideGuides(); for (const p of this.fx.parts) p.life = 0; this.t = 0;
  }
  attract() { this.booth.reset(); if (this.audio.ctx) this.audio.hush(); const a = (Math.random() * 8) | 0, b = (a + 1 + ((Math.random() * 7) | 0)) % 8; this.load({ teams: [TEAMS[a], TEAMS[b]], userTeam: -1, difficulty: 'elite', target: 15, time: 'golden', venue: ['stadium', 'beach', 'campus', 'park'][this.show = ((this.show ?? -1) + 1) % 4], wind: { x: 1, z: .5 } }); this.m.phaseT = 1.5; this.state = 'menu'; this.dir.shotT = 0; this.cutIn(); this.audio.musicOn = true; }
  start(cfg) { this.audio.musicOn = false; this.load(cfg); if (this.audio.ctx) this.booth.start(cfg); this.state = 'intro'; this.introT = 0; this.introK = -1; this.dir.dir = this.m.dir[cfg.userTeam]; this.dir.fl = false; this.cutIn(); this.audio.whistle(true); this.venue.cheer(.8, 1); }
  startRange(time = 'golden') { this.booth.reset(); this.audio.musicOn = false; this.load({ teams: [TEAMS[0], TEAMS[6]], userTeam: 0, difficulty: 'rookie', time, wind: { x: 0, z: 0 }, solo: true, target: 99 }); this.range = new Range(this); this.state = 'range'; this.dir.dir = 1; this.cutIn(); }
  startLesson() { this.booth.reset(); this.audio.musicOn = false; this.load({ teams: [TEAMS[0], TEAMS[1]], userTeam: 0, difficulty: 'rookie', time: 'day', venue: 'campus', wind: { x: 0, z: 0 }, solo: true, drill: true, target: 99 }); this.state = 'play'; this.dir.dir = 1; this.lesson = new Lesson(this); this.cutIn(); this.behind(); }
  /** Drop straight into play: used by the daily scenarios. */
  jump(cfg) { this.audio.musicOn = false; this.load(cfg); if (this.audio.ctx) { this.booth.reset(); this.booth.on = true; this.booth.cfg = cfg; } this.state = 'play'; this.cutIn(); this.behind(); this.audio.whistle(true); }
  /** A short tap on the phone or the pad for things that happen to you. */
  buzz(ms) { if (!this.settings.haptics) return; try { if (this.input.device === 'touch') navigator.vibrate?.(ms); const t = [].concat(ms)[0]; for (const p of this.input.pads || []) p.vibrationActuator?.playEffect?.('dual-rumble', { duration: Math.max(60, t * 3), strongMagnitude: Math.min(1, t / 45), weakMagnitude: .5 })?.catch?.(() => {}); } catch { /* not supported here */ } }
  cutIn() { this.fade = 1; this.fadeTo = 0; }
  quit() { this.fx.hideGuides(); this.attract(); }
  get user() { return this.m.userTeam; }
  get canAim() { const m = this.m, h = m.disc.holder; return h && m.isUser(h) && !h.busy && h.act !== 'throw' && !h.pivot && !m.queue.length && (m.phase === 'live' || (m.phase === 'lineup' && m.phaseT > .6)) && (this.state === 'play' || this.state === 'range'); }

  // ---------------------------------------------------------------- frame
  frame(raw) {
    const dt = Math.min(raw, 1 / 15); this.t += dt; this.governor(raw); const ev = this.input.poll(); const m = this.m; if (!m) return; if (this.input.device === 'pad' && ev.includes('pause')) this.ui.pause(!this.ui.paused); const paused = this.ui.paused;
    if (!paused) {
      if (this.slow > 0) this.slow -= dt; const focus = this.aiming && this.aimT < 1.7 ? this.focusScale() : 1; const want = this.slow > 0 ? .32 : focus; this.ts = damp(this.ts, want, this.slow > 0 ? 30 : 9, dt);
      const st = dt * this.ts;
      if (this.state === 'menu') { this.sim(st); if (m.phase === 'goal' && m.phaseT > 4) { m.nextPoint(); this.afterPoint(); } this.dir.attract(m, dt); }
      else if (this.state === 'intro') { this.introT += dt; m.phaseT = 0; this.stars(dt); if (this.introT > 9.1 || (this.introT > .6 && (ev.includes('any') || ev.includes('bid') || ev.includes('skip')))) { this.state = 'play'; m.players.forEach(p => { if (p.act === 'cross' || p.act === 'celebrate') p.act = null; }); this.ui.star(null); this.dir.dof = 0; this.cutIn(); this.behind(); this.ui.playStart(this); } }
      else if (this.state === 'play') this.play(ev, dt, st);
      else if (this.state === 'range') { this.controls(ev, dt); this.sim(st); this.range.update(dt); this.dir.play(m, dt, this.aim, this.aiming); }
      else if (this.state === 'replay' || this.state === 'reel') this.playback(dt, ev);
      else if (this.state === 'post') { m.phase = 'goal'; this.sim(dt); this.dir.celebrate(m.disc.holder || m.players[0], dt, Math.min(3, this.t * .1)); }
    }
    this.fade = damp(this.fade, this.fadeTo, 7, dt); const d = this.dir; d.apply(paused ? 0 : dt, this.settings.reduceMotion); const focus = this.focusPoint(); this.venue.update(paused ? 0 : dt, focus, d.cam, m.wind, this.state === 'replay' || this.state === 'reel' ? null : m.players); this.fx.update(paused ? 0 : dt, this.ph / (2 * Math.tan(d.cam.fov * Math.PI / 360)), m.wind);
    this.audio.crowd(clamp(this.venue.excite.value + this.tension(), 0, 1.2) * (this.state === 'menu' ? .35 : this.state === 'range' ? .2 : 1), dt, paused, { menu: this.state === 'menu', rain: m.rain }); { const E = this.audio.ear ??= {}, b = d.basis(); E.x = d.pos.x; E.z = d.pos.z; E.rx = -b.fz; E.rz = b.fx; } if (!paused) this.booth.update(dt, this.state === 'play' && m.phase === 'live');
    const T = this.venue.preset, P = this.pp ??= { tint: new THREE.Vector3(), cool: new THREE.Vector3(), warm: new THREE.Vector3(), sunP: new THREE.Vector3() }; Object.assign(P, { ao: QUALITY[this.tier].ao, exp: T.exp, sat: T.sat, bloom: T.bloom, dof: this.tier === 'low' ? 0 : d.dof, focus: d.focusD, rush: this.settings.reduceMotion ? 0 : d.rush, fade: this.fade, time: this.t % 10 }); P.tint.set(...T.tint); P.exp *= this.venue.adapt ?? 1; P.cool.set(...(T.cool || [.94, .99, 1.08])); P.warm.set(...(T.warm || [1.02, 1, .97])); { const S = _v.copy(this.venue.sunDir).multiplyScalar(300).add(d.cam.position).project(d.cam), on = T.night < .3 && _n3.set(0, 0, -1).applyQuaternion(d.cam.quaternion).dot(this.venue.sunDir) > .1 && this.tier !== 'low'; P.sunP.set(S.x * .5 + .5, S.y * .5 + .5, on ? sat(1.7 - Math.max(Math.abs(S.x), Math.abs(S.y))) * (T.rays ?? 1) : 0); }
    this.r.info.reset(); this.post.render(this.scene, d.cam, P);
  }
  focusScale() { return this.range ? 1 : { rookie: .55, club: .75, elite: 1 }[this.cfg.difficulty] ?? 1; }
  focusPoint() { const f = this._f ??= new THREE.Vector3(), d = this.dir; const x = d.look.x - d.pos.x, z = d.look.z - d.pos.z; f.set(d.look.x, 0, d.look.z); const l = Math.hypot(x, z) || 1; if (l > 22) { f.x = d.pos.x + x / l * 20; f.z = d.pos.z + z / l * 20; } return f; }
  tension() { const m = this.m, d = m.disc; if (d.state !== 'air' || !d.throwInfo) return .1; return .12 + sat((d.throwInfo.dist - 18) / 30) * .5; }

  /** Flyover, then a close-up of each side's star. */
  stars(dt) {
    const t = this.introT, m = this.m; if (t < 3.5) { this.poses(dt); this.dir.flyover(t, dt); return; } const k = Math.floor((t - 3.5) / 2.8), f = ((t - 3.5) % 2.8) / 2.8, team = k === 0 ? 1 : 0, p = m.squads[team][3], first = this.introK !== k; if (first) { this.introK = k; p.do('cross', 99, {}); this.cutIn(); this.ui.star(this, p); } if (f > .55 && p.act === 'cross' && k === 1) p.do('celebrate', 99, { k: 5 }); this.poses(dt); this.dir.portrait(p, f, dt, first);
  }
  sim(st) { const m = this.m, n = Math.max(1, Math.ceil(st * 60 - .01)); for (let i = 0; i < n; i++) m.step(st / n); this.poses(st); this.record(); }
  poses(dt) {
    const m = this.m, near = this.state === 'play' && m.phase !== 'goal'; this.anims.forEach((a, i) => { const p = m.players[i]; if (!this.athletes[i].group.visible) return; a.update(dt, m); this.athletes[i].live(dt, a, p, p.act === 'celebrate'); this.athletes[i].apply(a.pose, a.scale); this.athletes[i].ghost(near && p !== m.ctl && p !== m.disc.holder ? sat((Math.hypot(p.x - this.dir.pos.x, p.z - this.dir.pos.z, this.dir.pos.y - 1) - 4.6) / 2.4) : 1); const far = Math.hypot(p.x - this.dir.pos.x, p.z - this.dir.pos.z); { const Q = QUALITY[this.tier], A = this.athletes[i], L = A.lod; A.setLod(far > 24 ? 1 : Q.hero && (far < 6.5 || (L < 0 && far < 7.5)) ? -1 : far < 21 ? Q.lod : L); } if (a.stepped && !p.busy) { const near = dist2(p.x, p.z, this.dir.look.x, this.dir.look.z) < 14; if (near && p.speed > 4.5) { if (Math.random() < .45) this.fx.turf(p.x, p.z, 2, 1.3, [-p.vx * .3, -p.vz * .3]); if (this.state !== 'menu') this.audio.step(sat(p.speed / 8) * (m.isUser(p) ? 1 : .55), p); } } if (a.planted && !this.fx.sand) { a.planted = false; this.venue.mark(p.x, p.z, p.face, .25 + Math.random() * .3, .30 + Math.random() * .3, .5); } if (p.act === 'slide' && p.actT < .25) this.fx.turf(p.x + Math.sin(p.face) * .5, p.z + Math.cos(p.face) * .5, 2, 2.4, [p.vx, p.vz]); });
    this.bench?.update(dt, m); const d = m.disc; if (d.state === 'held' && d.holder) { const a = this.anims[this.byP.get(d.holder)]; this.discP.copy(a.discPos); this.discN.copy(a.discN); this.rel = 1; }
    else { this.rel = Math.max(0, (this.rel ?? 0) - dt * 11); _v.set(d.x, d.y, d.z); this.rel > 0 ? this.discP.lerp(_v, 1 - this.rel * .85) : this.discP.copy(_v); _v.set(d.nx, d.ny, d.nz); this.discN.lerp(_v, .5).normalize(); if (d.state === 'air') this.spin += d.s * dt * 34; else this.spin += Math.hypot(d.vx, d.vz) * dt * 4; }
    this.fx.poseDisc(this.discP, this.discN, this.spin, d.state === 'held' ? 1 : clamp(this.dir.pos.distanceTo(this.discP) / 15, 1, 2.6)); this.fx.updateTrail(d, d.state === 'air', dt);
  }
  record() { const R = this.rec, t = this.m.time; if (R.n && t - R.t[(R.n - 1) % FR] < 1 / 62) return; const k = R.n % FR; this.anims.forEach((a, i) => R.pose.set(a.pose, k * PF + i * NB * 7)); const o = k * DF, P = this.discP, N = this.discN; R.disc.set([P.x, P.y, P.z, N.x, N.y, N.z, this.spin, this.m.disc.state === 'air' ? 1 : 0], o); R.t[k] = t; R.n++; }

  // ---------------------------------------------------------------- playing
  play(ev, dt, st) {
    const m = this.m; this.controls(ev, dt); this.sim(st); if (this.lesson) { this.lesson.update(dt); this.dir.play(m, dt, this.aim, this.aiming); this.guides(dt); this.ui.hud(this); return; } if (this.clipQ.length && m.time > this.clipQ[0].at) this.saveClip(this.clipQ.shift());
    if (this.task && this.task.won !== null && m.phase !== 'goal') { this.over(this.task.won); return; }
    if (m.phase === 'goal') {
      if (!this.goalCam && m.phaseT > .55) { this.goalCam = true; this.dir.a0 = Math.atan2(this.dir.pos.x - m.disc.holder.x, this.dir.pos.z - m.disc.holder.z); m.celebrateFrom = this.dir.a0 + .5; }
      this.goalCam ? this.dir.celebrate(m.disc.holder, dt, m.phaseT) : this.dir.play(m, dt, null, false); const skip = m.phaseT > 1 && (ev.includes('press') || ev.includes('bid') || ev.includes('skip') || ev.includes('any'));
      if (m.phaseT > 3.8 || skip) { this.goalCam = false; for (const c of this.clipQ.splice(0)) this.saveClip(c); if (this.task && this.task.won !== null) { this.over(this.task.won); return; } if (this.settings.replays && this.rec.n > 90) this.startReplay(); else this.next(); }
    } else this.follow(dt);
    this.guides(dt); this.ui.hud(this);
  }
  /** Which camera this moment wants: throw-offs get their own, everything else is ordinary play. */
  follow(dt) {
    const m = this.m, h = m.disc.holder, D = this.dir; this.input.wide = m.phase === 'lineup' && !!h && m.isUser(h);
    if (!D.versus && D.mode !== 'broadcast') { if (m.phase === 'lineup' && m.pullTeam === m.userTeam) return D.pull(m, dt, 'aim', this.aim, this.shot); if (m.phase === 'live' && m.disc.throwInfo?.pull) return D.pull(m, dt, m.disc.throwInfo.by.team === m.userTeam ? 'chase' : 'catch', landing(m)); }
    D.play(m, dt, this.aim, this.aiming);
  }
  next() { const m = this.m; m.nextPoint(); if (m.phase === 'end') { if (this.settings.replays && this.clips.length > 1) this.startReel(); else this.finish(); return; } this.state = 'play'; this.afterPoint(); this.cutIn(); this.behind(); }
  /** A daily scenario has been won or lost. */
  over(won) { this.state = 'post'; this.t = 0; this.fx.hideGuides(); this.aiming = false; const m = this.m, c = m.ctl; m.disc.holder ||= c; this.dir.a0 = Math.atan2(this.dir.pos.x - m.disc.holder.x, this.dir.pos.z - m.disc.holder.z); if (this.booth.on && !won) this.booth.say(['a.time'], 4); if (won) { this.fx.confetti([this.kit[0], '#ffffff', '#ffc233'], m.disc.holder.x * .5, m.disc.holder.z, 400); this.venue.cheer(1, 4); } this.audio.sting(won); this.buzz(won ? [30, 40, 60] : 40); this.ui.taskOver(this, won); }
  afterPoint() { this.pullAt = this.pulled = null; this.rec.n = 0; this.fx.resetTrail(); this.anims.forEach(a => a.reset()); }
  /** Point the camera the way the user's team is attacking and jump there. */
  behind() { const m = this.m, s = this.dir.dir = m.dir[m.userTeam < 0 ? 0 : m.userTeam]; this.aim = { x: 0, z: (m.ctl?.z ?? 0) + s * 24 }; this.pullAt = null; this.dir.dof = 0; if (m.phase === 'lineup' && m.pullTeam === m.userTeam) this.aim.z = m.disc.holder.z + s * PULL.plain; this.follow(0); this.dir.cut(); }
  finish() { const m = this.m, w = m.winner; this.state = 'post'; this.t = 0; const star = [...m.squads[w]].sort((a, b) => score(b) - score(a))[0]; m.players.forEach(p => { p.act = null; p.vx = p.vz = 0; p.y = 0; }); m.disc.holder = star; m.disc.state = 'held'; m.celebrateFrom = Math.PI + .5; star.x = 0; star.z = 0; m.squads[w].forEach((p, i) => { if (p !== star) { p.x = (i - 3) * 1.1; p.z = 1.8 + (i % 2) * .7; } }); m.phaseT = 0; this.anims.forEach(a => a.reset()); this.dir.a0 = Math.PI; this.dir.celebrate(star, 0, 0); this.dir.cut(); this.cutIn(); this.fx.hideGuides(); if (this.cfg?.trophy && w === m.userTeam) { this.cup = new THREE.Group(); prop(this.cup, 'trophy', [[.62, -.35, .3, 1.15, new THREE.Color(2.4, 1.9, .9), .74]]); const st = new THREE.Mesh(new THREE.CylinderGeometry(.24, .30, .74, 24), new THREE.MeshStandardMaterial({ color: '#16201b', roughness: .35 })); st.position.set(.62, .37, -.35); st.castShadow = st.receiveShadow = true; this.cup.add(st); this.scene.add(this.cup); } this.fx.confetti([this.kit[w], m.teams[w].accent, '#ffffff'], 0, 0, 700); this.venue.cheer(1, 6); this.audio.horn(); w === m.userTeam ? this.audio.fanfare() : this.audio.sting(false); this.ui.results(this, star); }

  /** Lining up a throw-off: the landing spot starts deep down the middle and is nudged from there, never dropped short. */
  aimPull(dt, i, I, h) {
    const m = this.m, s = m.dir[h.team], P = this.pullAt ??= { x: 0, d: PULL.plain, x0: 0, d0: PULL.plain }, W = this.canvas.clientWidth, H = this.canvas.clientHeight;
    if (i.aimSrc === 'touch') { if (i.down && i.drag) { P.x = P.x0 - s * (i.raw.x - i.t0.x) / W * 58; P.d = P.d0 - (i.raw.y - i.t0.y) / H * 80; } else if (!i.down) { P.x0 = P.x; P.d0 = P.d; } }
    else if (i.aimSrc === 'pad') { P.x -= s * i.pad.x * 22 * dt; P.d += i.pad.y * 26 * dt; }
    else if (i.aimSrc === 'dir') { P.x += I.mx * 18 * dt; P.d += I.mz * s * 20 * dt; }
    else if (i.device === 'mouse') { _n.set(i.ptr.x / W * 2 - 1, -(i.ptr.y / H * 2 - 1)); this.ray.setFromCamera(_n, this.dir.cam); const q = this.ray.ray.intersectPlane(this.plane, _v); P.d = q ? (q.z - h.z) * s : PULL.far; if (q) P.x = q.x; }
    P.x = clamp(P.x, -PULL.side, PULL.side); P.d = clamp(P.d, PULL.near, PULL.far); this.aim.x = P.x; this.aim.z = h.z + s * P.d;
  }
  pullSolve(h) { const t = this.m.pullSide(h); return this.m.solve(h, this.aim, t, PULL.bend * (t === 'forehand' ? -1 : 1), PULL.loft, PULL.catchH); }
  /** Tell the thrower how their throw-off turned out. */
  pullLands(at, caught) {
    const q = this.pulled, m = this.m; this.pulled = null; if (!q || this.state !== 'play' || this.lesson) return; const L = Math.round(Math.abs(at.z - q.z)), deep = at.z * m.dir[q.by]; if (!m.seatOf(q.by) || Math.abs(at.x) > FIELD.halfW || deep > FIELD.halfL) return;
    if (deep > 41) this.ui.banner('Huge pull', L + ' metres', this.kit[q.by], 1.2); else if (deep > FIELD.goal) this.ui.banner('Pinned deep', L + ' metres', this.kit[q.by], 1.2); else this.ui.say(`${L} metre pull`);
  }
  /** Cursor or stick to a point on the turf. */
  aimPoint(dt, i = this.input, I = this.m.input) {
    const m = this.m, h = m.disc.holder; if (this.fixed) return; if (m.phase === 'lineup' && h) return this.aimPull(dt, i, I, h);
    if (i.aimSrc === 'dir') { // no pointer: the stick picks a teammate
      let b = null, bs = -1e9; const l = Math.hypot(I.mx, I.mz); for (const r of m.squads[h.team]) if (r !== h && !r.busy) { const d = dist2(r.x, r.z, h.x, h.z) || 1, s = l > .2 ? ((r.x - h.x) * I.mx + (r.z - h.z) * I.mz) / d / l * 2 - d * .02 : (this.dirT === r ? 1 : 0) + (this.open.get(r) ?? 0) - d * .02; if (s > bs) { bs = s; b = r; } } this.dirT = b; if (b) { this.aim.x = b.x; this.aim.z = b.z; } return; }
    this.dirT = null; if (i.aimSrc === 'pad') { const { fx, fz } = this.dir.basis(), v = 26 * dt; this.aim.x += (-fz * i.pad.x + fx * i.pad.y) * v; this.aim.z += (fx * i.pad.x + fz * i.pad.y) * v; }
    else { const w = this.canvas.clientWidth, hh = this.canvas.clientHeight; _n.set(i.ptr.x / w * 2 - 1, -(i.ptr.y / hh * 2 - 1)); this.ray.setFromCamera(_n, this.dir.cam); const p = this.ray.ray.intersectPlane(this.plane, _v), o = this.ray.ray; if (p && p.distanceTo(o.origin) < 140) { this.aim.x = p.x; this.aim.z = p.z; } else { const l = Math.hypot(o.direction.x, o.direction.z) || 1; this.aim.x = o.origin.x + o.direction.x / l * 90; this.aim.z = o.origin.z + o.direction.z / l * 90; } }
    const c = clampAim(this.aim); this.aim.x = c.x; this.aim.z = c.z; if (h) { const d = dist2(c.x, c.z, h.x, h.z), mx = 64; if (d > mx) { this.aim.x = h.x + (c.x - h.x) / d * mx; this.aim.z = h.z + (c.z - h.z) / d * mx; } }
  }
  /** Bend the raw aim toward a runner's future position. */
  assist() {
    const m = this.m, h = m.disc.holder, raw = this.aim; this.tgtP = null; this.catchH = m.phase === 'lineup' ? PULL.catchH : undefined; if (this.fixed) return this.fixed; if (this.range) return this.range.assist(raw); if (m.phase === 'lineup') return raw; const k = { full: 1, light: .5, off: 0 }[this.settings.assist]; let best = null, bs = 1e9, bf = null;
    for (const r of m.squads[h.team]) { if (r === h || r.busy || (this.quick && r !== this.quick)) continue; let T = .3, f; for (let i = 0; i < 3; i++) { f = future(r, T); T = .16 + (.7 + this.loft * .6) * dist2(h.x, h.z, f.x, f.z) / 11.5; } const lim = this.quick ? 1e6 : 3.6 + dist2(h.x, h.z, r.x, r.z) * .045, s = Math.min(dist2(raw.x, raw.z, r.x, r.z), dist2(raw.x, raw.z, f.x, f.z)) - (r === this.lastT ? .5 : 0); if (s < lim && s < bs) { bs = s; best = r; bf = f; } }
    this.lastT = best; if (!best) return raw; this.tgtP = best; if (!k && !this.quick) return raw; const kk = this.quick ? 1 : k; return { x: clamp(lerp(raw.x, bf.x, kk), -FIELD.halfW + .6, FIELD.halfW - .6), z: clamp(lerp(raw.z, bf.z, kk), -FIELD.halfL + .6, FIELD.halfL - .6) };
  }
  /** Throw a lead pass straight to one teammate: used by the edge markers and by taps. */
  passTo(r) { if (this.canAim && this.m.phase === 'live' && !r.busy) this.quick = r; }
  /** Teammate closest to the last touch, if one is near enough to have been meant. */
  under() { const h = this.m.disc.holder; let b = null, bd = 3.2; for (const r of this.m.squads[h.team]) if (r !== h) { const d = dist2(r.x, r.z, this.aim.x, this.aim.z); if (d < bd) { bd = d; b = r; } } return b; }
  startAim() { this.aiming = true; this.aimT = 0; this.bend = 0; this.loft = .25; this.side = null; this.sideT = 0; }
  /** A quick stroke: find who it was meant for, or throw into the space it points at. */
  flickThrow(f, h) {
    if (this.m.phase === 'lineup') { // a stroke up the screen: harder is deeper
      const s = this.m.dir[h.team]; if (f.dy > -.25) return; const d = clamp(56 + sat((f.speed - .4) / 2.0) * 23, PULL.near, PULL.far), bow = Math.abs(f.curve) < .055 ? 0 : clamp(-f.curve * 3, -.7, .7);
      this.shape = { bend: bow, loft: PULL.loft }; this.fixed = { x: clamp(h.x - s * f.dx / Math.max(.45, -f.dy) * d * .42, -PULL.side, PULL.side), z: h.z + s * d }; return;
    }
    const m = this.m, { fx, fz } = this.dir.basis(), dx = -fz * f.dx - fx * f.dy, dz = fx * f.dx - fz * f.dy, a = Math.atan2(dx, dz), pow = sat((f.speed - .35) / 2.4), want = 7 + pow * 45; let best = null, bs = 1;
    if (!this.range) for (const r of m.squads[h.team]) { if (r === h || r.busy || r.x > 90) continue; let T = .5, q; for (let i = 0; i < 3; i++) { q = future(r, T); T = .3 + dist2(h.x, h.z, q.x, q.z) / 13; } const L = dist2(h.x, h.z, q.x, q.z), e = Math.abs(wrapPi(Math.atan2(q.x - h.x, q.z - h.z) - a)); if (e > .42) continue; const s = e * 1.9 + Math.abs(L - want) / (22 + L * .6) * .6; if (s < bs) { bs = s; best = r; } }
    const bend = Math.abs(f.curve) < .055 ? 0 : clamp(-f.curve * 4.2, -1, 1); this.shape = { bend, loft: pow > .72 ? .72 : pow > .4 ? .42 : .25 };
    if (best) this.quick = best; else this.fixed = clampAim({ x: h.x + Math.sin(a) * want, z: h.z + Math.cos(a) * want });
  }
  controls(ev, dt) { const m = this.m; this.fired = false; if (m.seats[0]) this.hands(m.seats[0], this.input, ev, dt); if (m.seats[1]) this.hands(m.seats[1], this.input.p2, this.input.ev2 || [], dt); if (this.aiming && !this.canAim && !this.fired) this.aiming = false; }
  /** One human's inputs for this frame. Aiming state is shared because only one person can hold the disc. */
  hands(seat, i, ev, dt) {
    const m = this.m, I = seat.input, { fx, fz } = this.dir.basis(), h = m.disc.holder, mine = !!h && seat.ctl === h, air = m.disc.state === 'air'; I.mx = -fz * i.mx + fx * i.my; I.mz = fx * i.mx + fz * i.my; I.sprint = i.sprint; I.shaping = mine && this.aiming; I.guard = i.guard && !mine;
    if (m.phase === 'call') { if (m.judge === seat.team) for (const e of ev) { const k = e === 'n1' || e === 'pass' ? 0 : e === 'n2' || (e === 'bid' && i !== this.input) ? 1 : -1; if (k >= 0) { this.ui.judge(k); break; } } return; }
    if (m.phase === 'lineup') for (const e of ev) { if (e === 'prev' || e === 'next' || (e === 'switch' && i !== this.input)) this.ui.cycleCall(seat.team, e === 'prev' ? -1 : 1); if (e[0] === 'n' && i === this.input && i.device !== 'pad') this.ui.pickCall(+e[1] - 1); }
    if (mine) { this.aimPoint(dt, i, I); I.aim = this.aim; } else I.aim = null;
    const can = mine && this.canAim; let fire = false;
    for (const e of ev) {
      if (e === 'press' && !mine && m.phase === 'live') { if (i.aimSrc !== 'touch') { if (seat.team !== m.offense || air) m.bid(seat.ctl); } else if (air && seat.team === m.offense && m.verb(seat.ctl) === 'catch') m.bid(seat.ctl); }
      if (e === 'bid' && m.phase === 'lineup') { if (can && i.device === 'touch') this.fixed = { x: this.aim.x, z: this.aim.z }; continue; }
      if (e === 'bid') { if (mine) { if (!this.aiming) m.fake(h); } else m.bid(seat.ctl); }
      if (e === 'switch') m.switchPlayer(seat); if (e === 'fake' && mine && !this.aiming) { m.fake(h); this.audio.hiss(900, 1500, .12, .2); } if (e === 'camera') this.dir.mode = this.dir.mode === 'behind' ? 'broadcast' : 'behind';
      if (e === 'tap' && can && !this.aiming) { this.aimPoint(0, i, I); const r = this.under(); if (r) this.passTo(r); } // tapped a teammate standing behind the stick
      if (e === 'pass' && can) { if (m.phase === 'lineup') this.fixed = { x: this.aim.x, z: this.aim.z }; else if (this.dirT) this.passTo(this.dirT); }
      if (e === 'press' && can && !this.aiming) this.startAim(); // a quick tap can press and release inside one frame
      if (e === 'flick' && can && i.flick) { if (!this.aiming) this.startAim(); this.flickThrow(i.flick, h); i.flick = null; }
      if (e === 'cancel' && mine && this.aiming) { this.aiming = false; if (h) h.act = null; } if (e === 'release' && mine && this.aiming) fire = true;
    }
    if (!mine) return; if (i.down && can && !this.aiming) this.startAim();
    if (this.quick || this.fixed) { if (can && (m.phase === 'live' || this.fixed)) { if (!this.aiming) this.startAim(); fire = true; } else this.quick = this.fixed = this.shape = null; }
    if (!this.aiming || (!can && !fire)) return;
    this.fired = fire; this.aimT += dt; const pull = m.phase === 'lineup'; if (this.shape) { this.bend = this.shape.bend; this.loft = pull ? PULL.loft : this.shape.loft; } else { this.bend = damp(this.bend, i.mx, 7, dt); this.loft = damp(this.loft, pull ? PULL.loft : i.my > 0 ? .25 + i.my * .75 : .25 + i.my * .25, 7, dt); } if (Math.abs(this.bend) < .02) this.bend = 0;
    const tgt = this.shot = this.assist(), want = i.hammer && !pull ? 'hammer' : pull ? m.pullSide(h) : m.bestSide(h, tgt, this.bend); if (want !== this.side) { this.sideT += dt; if (!this.side || want === 'hammer' || this.sideT > .22) { this.side = want; this.sideT = 0; } } else this.sideT = 0; h.throwSide = this.side; if (h.act !== 'windup' || h.actData?.type !== this.side) h.do('windup', 1e9, { type: this.side });
    const yaw = Math.atan2(tgt.x - h.x, tgt.z - h.z); I.aim = tgt; h.faceTo = yaw; const b = pull && Math.abs(this.bend) < .1 ? PULL.bend * (this.side === 'forehand' ? -1 : 1) : this.bend; this.sol = m.solve(h, tgt, this.side, b, this.loft, this.catchH); this.path = solutionPath(this.sol, m.wind); this.dist = dist2(h.x, h.z, tgt.x, tgt.z);
    if (fire) { m.throwDisc(h, { target: tgt, type: this.side, bend: b, loft: this.loft, hold: Math.max(this.aimT, .23), receiver: this.tgtP, pull, catchH: this.catchH, noise: this.range ? .3 : this.settings.assist === 'full' ? .8 : 1 }); this.aiming = false; this.quick = this.fixed = this.shape = null; }
  }
  guides(dt) {
    const m = this.m, f = this.fx, d = m.disc, c = m.ctl, h = d.holder, live = m.phase === 'live' || m.phase === 'lineup'; f.hideGuides(); if (!live) return; const col = this.kit[this.user], lum = new THREE.Color(col), tint = lum.r + lum.g + lum.b < .35 ? '#ffffff' : col; if (c && c.y < .5) f.mark(f.ctl, c.x, c.z, .66, c.guard ? '#c4ff4a' : tint, .8, c.guard ? Math.max(.04, c.read) : 1);
    const c2 = m.seats[1]?.ctl; if (c2 && c2.y < .5) { f.mark(f.ctl2, c2.x, c2.z, .66, this.kit[m.seats[1].team], .9, c2.guard ? Math.max(.04, c2.read) : 1); f.ctl2.rotation.y = f.ctl.rotation.y; }
    // Closing ring: press as it meets the inner one.
    if (d.state === 'air' && d.throwInfo && !d.throwInfo.pull) for (const s of m.seats) if (s.team === m.offense && s.ctl) { const tt = m.standing(s.ctl, .95); if (tt >= 0) f.mark(f.ring, s.ctl.x, s.ctl.z, .72 + Math.max(0, tt - .04) * 2.3, tt < .22 ? '#c4ff4a' : '#ffffff', m.time - s.ctl.grabAt < .5 ? .25 : .95); }
    if (f.ctl.visible) { const { fx, fz } = this.dir.basis(); f.ctl.rotation.y = Math.atan2(-fx, -fz) + Math.PI; }
    if (h && m.isUser(h) && m.phase === 'live') {
      this.openT -= dt; if (this.openT <= 0) { this.openT = .12; for (const r of m.squads[h.team]) if (r !== h) { const a = rate(m, h, r, null, .28); this.open.set(r, a ? a.P : 0); } }
      let k = 0; for (const r of m.squads[h.team]) if (r !== h) { const P = this.open.get(r) ?? 0, lv = P > .62 ? 2 : P > .34 ? 1 : 0, on = (this.tgtP === r && this.aiming) || this.dirT === r; f.mark(f.open[k++], r.x, r.z, on ? .95 : lerp(.42, .66, lv / 2), OPEN[lv], on ? 1 : .35 + lv * .25); }
    }
    if (this.aiming && this.path) { const s = m.spread(h, this.dist, this.side, this.aimT, this.settings.assist === 'full' ? .8 : 1); const pl = m.phase === 'lineup'; f.setArc(this.path, pl ? 99 : this.sol.time, this.tgtP ? OPEN[(this.open.get(this.tgtP) ?? 1) > .62 ? 2 : (this.open.get(this.tgtP) ?? 1) > .34 ? 1 : 0] : '#ffffff', this.dir.cam); const e = pl ? this.path[this.path.length - 1] : this.shot; f.mark(f.reticle, e.x, e.z, pl ? 2.6 : clamp(s * 1.6 + .45, .6, 4), pl ? '#c4ff4a' : '#ffffff', .95); }
    if (m.phase === 'lineup' && h && m.isUser(h) && this.canAim && !this.aiming) { this.pv ??= {}; if (this.pv.h !== h || Math.abs(this.pv.x - this.aim.x) + Math.abs(this.pv.z - this.aim.z) > .25 || !(m.phaseT - this.pv.t < .6)) Object.assign(this.pv, { x: this.aim.x, z: this.aim.z, h, t: m.phaseT, path: solutionPath(this.pullSolve(h), m.wind) }); const e = this.pv.path[this.pv.path.length - 1]; f.setArc(this.pv.path, 99, '#ffffff', this.dir.cam); f.mark(f.reticle, e.x, e.z, 2.6, '#c4ff4a', .95); }
    if (d.state === 'air' && d.throwInfo?.pull) { const q = landing(m); f.mark(f.land, q.x, q.z, 2.4, '#ffffff', .9); }
    else if (d.state === 'air' && d.path) { const ti = d.throwInfo, r = ti?.receiver, q = r && !d.tipped && !ti.pull ? intercept(m, r) : landing(m); f.mark(f.land, q.x, q.z, .85, '#ffffff', .8); }
    if (d.state === 'ground') { const q = d.spot || d; f.mark(f.land, q.x, q.z, .7, '#ffffff', .9); }
  }

  // ---------------------------------------------------------------- replay
  /** Keep the last few seconds as a highlight, at half rate. */
  saveClip({ score, label, who, team, secs, focus, dir }) {
    const R = this.rec, n0 = Math.max(0, R.n - Math.min(FR, Math.round(secs * 60))), n = Math.floor((R.n - n0) / 2); if (n < 40) return; const c = { pose: new Float32Array(n * PF), disc: new Float32Array(n * DF), t: new Float64Array(n), n, cap: n, score, label, who, team, focus, dir };
    for (let i = 0; i < n; i++) { const k = (n0 + i * 2) % FR; c.pose.set(R.pose.subarray(k * PF, (k + 1) * PF), i * PF); c.disc.set(R.disc.subarray(k * DF, (k + 1) * DF), i * DF); c.t[i] = R.t[k]; }
    this.clips.push(c); if (this.clips.length > 5) this.clips.splice(this.clips.indexOf(this.clips.reduce((a, b) => (b.score < a.score ? b : a))), 1);
  }
  clip(score, label, p, secs = 3.6, wait = 1.1) { if (this.state !== 'play' || this.lesson || this.task) return; this.clipQ.push({ at: this.m.time + wait, score, label, who: p.info.name + ' ' + p.info.last, team: p.team, secs, focus: { x: p.x, z: p.z }, dir: p.z >= 0 ? -1 : 1 }); }
  startReel() { this.state = 'reel'; this.reelI = -1; this.fx.hideGuides(); this.fx.trailU.op.value = 0; this.nextClip(); }
  nextClip() { const c = this.clips[++this.reelI]; if (!c) { this.ui.replay(false); this.clips = []; this.finish(); return; } this.rp = { src: c, t: c.t[0], start: c.t[0], end: c.t[c.n - 1], angle: [0, 3, 5, 2, 4][this.reelI % 5], first: true, focus: c.focus, dir: c.dir }; this.fx.resetTrail(); this.cutIn(); this.ui.replay(true, c, `${this.reelI + 1} of ${this.clips.length}`); this.audio.hiss(300, 2600, .25, .35); }
  startReplay() {
    const R = this.rec, m = this.m, last = m.log[m.log.length - 1]; this.state = 'replay'; const end = R.t[(R.n - 1) % FR] - Math.max(0, m.phaseT - 1.1); let start = Math.max(R.t[Math.max(0, R.n - FR) % FR], end - 6.2); const tg = this.lastThrowT; if (tg) start = clamp(tg - .8, start, end - 2.4); this.rp = { t: start, start, end, angle: (this.rpA = ((this.rpA ?? -1) + 1) % 6), first: true, focus: { x: last.scorer.x, z: last.scorer.z }, dir: -m.dir[last.team] }; this.fx.hideGuides(); this.cutIn(); this.ui.replay(true); this.fx.resetTrail(); this.fx.trailU.op.value = 0;
  }
  playback(dt, ev) {
    const r = this.rp, R = r.src || this.rec, FR = R.cap || 420; const nearEnd = r.end - r.t < 1.7; r.t += dt * (nearEnd ? .42 : .85); const lo = Math.max(0, R.n - FR); let k = lo; while (k < R.n - 2 && R.t[(k + 1) % FR] < r.t) k++; const a = k % FR, b = (k + 1) % FR, f = sat((r.t - R.t[a]) / Math.max(1e-4, R.t[b] - R.t[a])), ps = this.rpP ??= new Float32Array(NB * 7);
    for (let i = 0; i < 14; i++) { const oa = a * PF + i * NB * 7, ob = b * PF + i * NB * 7; for (let j = 0; j < NB; j++) { const s = R.pose[oa + j * 7 + 3] * R.pose[ob + j * 7 + 3] + R.pose[oa + j * 7 + 4] * R.pose[ob + j * 7 + 4] + R.pose[oa + j * 7 + 5] * R.pose[ob + j * 7 + 5] + R.pose[oa + j * 7 + 6] * R.pose[ob + j * 7 + 6] < 0 ? -1 : 1; for (let c = 0; c < 7; c++) { const u = R.pose[oa + j * 7 + c], v = R.pose[ob + j * 7 + c] * (c > 2 ? s : 1); ps[j * 7 + c] = u + (v - u) * f; } const q = j * 7 + 3, l = Math.hypot(ps[q], ps[q + 1], ps[q + 2], ps[q + 3]) || 1; for (let c = 0; c < 4; c++) ps[q + c] /= l; } this.athletes[i].apply(ps, this.anims[i].scale); this.venue.uP.value[i].set(ps[0], ps[2], Math.max(0, ps[1] - 1)); }
    const D = [0, 1, 2, 3, 4, 5, 6].map(c => lerp(R.disc[a * DF + c], R.disc[b * DF + c], f)); this.discP.set(D[0], D[1], D[2]); this.discN.set(D[3], D[4], D[5]).normalize(); this.fx.poseDisc(this.discP, this.discN, D[6]); const c = 1 / Math.max(1e-3, R.t[b] - R.t[a]); this.fx.updateTrail({ x: D[0], y: D[1], z: D[2], nx: D[3], ny: D[4], nz: D[5], vx: (R.disc[b * DF] - R.disc[a * DF]) * c, vz: (R.disc[b * DF + 2] - R.disc[a * DF + 2]) * c }, R.disc[a * DF + 7] > .5, dt);
    this.dir.replay(r.angle, { focus: r.focus, disc: this.discP, dir: r.dir }, dt, r.first); r.first = false; if (r.t >= r.end || (r.t > r.start + .4 && (ev.includes('press') || ev.includes('bid') || ev.includes('skip') || ev.includes('any')))) { if (this.state === 'reel') { if (r.t < r.end) this.reelI = 99; this.nextClip(); return; } this.ui.replay(false); this.next(); }
  }

  // ---------------------------------------------------------------- reactions
  event(e) {
    const m = this.m, A = this.audio, F = this.fx, V = this.venue, ui = this.ui, me = this.user, on = this.state === 'play'; const menu = this.state === 'menu'; const wet = m.rain; if (on) this.booth.event(e, m);
    switch (e.type) {
      case 'throw': case 'pull': this.lastThrowT = m.time; F.resetTrail(); if (!menu) A.throw(sat(e.speed / 30), e.p); if (e.type === 'pull') this.pulled = { by: e.p.team, x: e.p.x, z: e.p.z }; if (e.dist > 32 && on) { if (e.type === 'throw') { this.dir.rush = .55; V.cheer(.35, .6); ui.say(`${e.p.info.last} puts it up deep`); } } if (on && e.type === 'pull') A.whistle(); break;
      case 'catch': if (e.pull) this.pullLands(e.p, true); if (!menu) A.catch(e.grab !== 'good', e.p); if (on && m.isUser(e.p)) this.buzz(e.grab === 'perfect' ? [12, 30, 22] : 14); if (on && !e.pull) { const nm = e.p.info.name + ' ' + e.p.info.last; if (e.toe) { this.slow = .22; V.cheer(.6, .6); ui.banner('Toes in', nm, this.kit[e.p.team]); this.clip(5, 'Toe drag', e.p); } else if (e.grab === 'perfect' && e.snag) { V.cheer(.55, .5); ui.banner('Snagged', nm, this.kit[e.p.team]); this.clip(4, 'Snag in traffic', e.p); } else if (e.layout) { this.slow = .30; this.dir.kick(.4); V.cheer(.75, .8); ui.banner('Layout grab', nm, this.kit[e.p.team]); this.clip(6, 'Layout grab', e.p); this.bench?.react(e.p.team, 1.6); } else if (e.sky) { V.cheer(.6, .5); ui.banner('Skyed', nm, this.kit[e.p.team]); this.clip(4, 'Skyed', e.p); } else if (e.gain > 22) { V.cheer(.4, .5); ui.say(`${Math.round(e.gain)} metres, ${e.by.info.last} to ${e.p.info.last}`); } else if (e.grab === 'perfect' && m.isUser(e.p)) ui.say('Perfect hands'); else if (e.contested) ui.say(`${e.p.info.last} holds on in traffic`); } break;
      case 'block': case 'intercept': if (!menu) A.block(e.p); if (on) { this.dir.kick(.55); this.slow = e.layout ? .42 : .2; V.cheer(.8, .6); this.buzz(m.isUser(e.p) ? [40, 30, 40] : 20); if (!e.callahan) { this.clip(e.layout ? 7 : e.point ? 6 : 3, e.type === 'intercept' ? 'Interception' : e.point ? 'Hand block' : e.layout ? 'Layout D' : 'Block', e.p); if (e.layout || e.point) this.bench?.react(e.p.team, 1.8); }
          if (!e.callahan) ui.banner(e.type === 'intercept' ? 'Intercepted' : e.point ? 'Hand block' : e.layout ? 'Layout D' : 'Block', e.p.info.name + ' ' + e.p.info.last, this.kit[e.p.team]); } break;
      case 'drop': if (!menu) A.drop(); break;
      case 'turnover': if (on && !this.lesson) { if (['drop', 'throwaway', 'out of bounds'].includes(e.kind)) ui.banner({ drop: 'Dropped', throwaway: 'Turnover', 'out of bounds': 'Out of bounds' }[e.kind], e.team === me && m.seats.length < 2 ? 'Your disc' : m.teams[e.team].name + ' disc', this.kit[e.team]); A.sting(e.team === me); if (e.team !== me) A.groan(.8); else A.ooh(.5); } break;
      case 'stall': if (on && !this.lesson && m.isUser(m.disc.holder)) { if (e.n >= 5) A.tick(e.n >= 8); if (e.n >= 7) A.heartbeat(); } break;
      case 'stalled': if (on) { A.whistle(); ui.banner('Stalled out', 'Ten seconds is all you get', this.kit[1 - e.team]); } break;
      case 'land': if (e.layout) { if (!F.sand) V.mark(e.p.x + Math.sin(e.p.face) * .3, e.p.z + Math.cos(e.p.face) * .3, Math.atan2(e.p.vx, e.p.vz) || e.p.face, 1.5 + Math.hypot(e.p.vx, e.p.vz) * .22, .8, 1); if (!menu) A.thud(1, e.p); F.turf(e.p.x + Math.sin(e.p.face) * .7, e.p.z + Math.cos(e.p.face) * .7, 26, 3, [e.p.vx, e.p.vz]); F.dust(e.p.x, e.p.z, wet ? 16 : 7, wet); const a = this.athletes[this.byP.get(e.p)]; if (a) { const u = a.mat.userData.u.uMud; u.value = Math.min(1, u.value + (wet ? .5 : .32)); } if (on) this.dir.kick(m.isUser(e.p) ? .35 : .15); } else { F.turf(e.p.x, e.p.z, 6, 1.6); if (!menu) A.land(e.p); } if (on && m.isUser(e.p)) this.buzz(e.layout ? 45 : 15); break;
      case 'read': if (on && m.isUser(e.p)) { ui.say('Read it'); this.buzz(18); } break;
      case 'stumble': F.turf(e.p.x, e.p.z, 5, 1.4); if (on && m.isUser(m.disc.holder)) ui.say(`${e.p.info.last} bites and stumbles`); break;
      case 'foul': if (on) { A.whistle(); ui.call(this, e); } break;
      case 'ruling': if (on) ui.ruling(this, e); break;
      case 'plant': if (Math.hypot(e.p.x - this.dir.look.x, e.p.z - this.dir.look.z) < 16) { F.turf(e.p.x, e.p.z, m.isUser(e.p) ? 12 : 6, 1.9, [e.p.vx * .7, e.p.vz * .7]); if (on && m.isUser(e.p)) A.hiss(500, 1100, .10, .16); } break;
      case 'ground': if (e.pull) this.pullLands(e, false); if (!menu) A.drop(); F.turf(m.disc.x, m.disc.z, 4, 1.2); if (this.range) this.range.miss(); break;
      case 'swipe': case 'fake': break;
      case 'ob': if (on) A.whistle(); break;
      case 'brick': if (on) ui.say('Pull lands out. Brick.'); break;
      case 'goal': { V.cheer(1, e.team === me ? 2.4 : 1); if (on) { A.whistle(true); A.horn(); this.slow = .5; this.dir.kick(.3); this.goalCam = false; this.buzz([25, 40, 25, 40, 70]); this.bench?.react(e.team, 5); this.clip((e.callahan ? 10 : e.layout || e.sky ? 8 : 4 + Math.min(3, (e.dist || 0) / 14)) + (e.winner >= 0 ? 3 : 0), e.callahan ? 'Callahan' : e.winner >= 0 ? 'The winner' : 'Goal', e.p, 4.8, 1.5); const sc = m.score; ui.goal(this, e); V.scoreboard(m.teams, sc, e.callahan ? 'Callahan!' : 'Goal ' + e.p.info.last); F.confetti([this.kit[e.team], m.teams[e.team].accent, '#fff'], e.p.x * .5, e.p.z, 260); } else if (menu) V.scoreboard(m.teams, m.score, 'Goal ' + e.p.info.last); break; }
      case 'half': if (on) ui.say('Half time. Legs are fresh again.'); break;
      case 'lineup': if (on || menu) V.scoreboard(m.teams, m.score, menu ? 'Showcase' : 'Game to ' + m.target); break;
      case 'pickup': case 'spot': break;
    }
  }
}
const score = p => p.stats.goals * 3 + p.stats.assists * 3 + p.stats.blocks * 3 + p.stats.metres * .02 - p.stats.turns * 1.5;
export { score as impact, TIMES, THROW_NAME };
const _n3 = new THREE.Vector3(), _v = new THREE.Vector3(), _n = new THREE.Vector2();
