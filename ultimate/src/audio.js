// Sound: recorded-quality samples made with an open sound model, two commentators, and a synthesised version of
// everything that plays until the samples arrive or if they cannot be loaded.
import { clamp } from './util.js';
import { FX, VOICE } from '../assets/audio/index.js';
const HOME = new URL('../assets/audio/', import.meta.url).href, PLACE = { stadium: [1, 1], campus: [.42, .5], park: [.20, .3], beach: [.24, .35] };
export class Audio {
  constructor() { this.vol = { master: .8, crowd: .7, sfx: .9, music: .55, voice: .9 }; this.place = 'stadium'; this.ear = null; this.last = {}; this.beds = {}; this.nextSong = 14; this.peak = 0; this.ctx = null; this.ex = .15; this.musicOn = false; }
  start() {
    if (this.ctx) { if (this.ctx.state === 'suspended') this.ctx.resume(); return; } const AC = window.AudioContext || window.webkitAudioContext; if (!AC) return; let c; try { c = this.ctx = new AC(); } catch { return; }
    const comp = c.createDynamicsCompressor(); comp.threshold.value = -14; comp.ratio.value = 5; comp.connect(c.destination); this.master = c.createGain(); this.master.connect(comp); this.bus = {}; for (const b of ['crowd', 'sfx', 'music', 'voice']) { this.bus[b] = c.createGain(); this.bus[b].connect(this.master); }
    const len = c.sampleRate * 4, buf = this.noise = c.createBuffer(2, len, c.sampleRate); for (let ch = 0; ch < 2; ch++) { const d = buf.getChannelData(ch); let b0 = 0, b1 = 0, b2 = 0; for (let i = 0; i < len; i++) { const w = Math.random() * 2 - 1; b0 = .997 * b0 + w * .03; b1 = .96 * b1 + w * .10; b2 = .6 * b2 + w * .3; d[i] = (b0 * 1.6 + b1 + b2 * .5) * .55; } for (let i = 0; i < 4000; i++) { const k = i / 4000; d[i] = d[i] * k + d[len - 4000 + i] * (1 - k); } }
    // Hall reverb for whistles, slaps and cheers.
    const ir = c.createBuffer(2, c.sampleRate * 1.8, c.sampleRate); for (let ch = 0; ch < 2; ch++) { const d = ir.getChannelData(ch); for (let i = 0; i < d.length; i++) d[i] = (Math.random() * 2 - 1) * Math.pow(1 - i / d.length, 3.2); } this.rev = c.createConvolver(); this.rev.buffer = ir; const rg = c.createGain(); rg.gain.value = .22; this.rev.connect(rg); rg.connect(this.bus.sfx);
    this.layers = [[420, .8, .30], [950, 1.1, .20], [2100, 1.4, .07]].map(([f, q, g], i) => { const s = c.createBufferSource(); s.buffer = buf; s.loop = true; s.playbackRate.value = 1 + i * .13; const bp = c.createBiquadFilter(); bp.type = 'bandpass'; bp.frequency.value = f; bp.Q.value = q; const gn = c.createGain(); gn.gain.value = 0; s.connect(bp); bp.connect(gn); gn.connect(this.bus.crowd); s.start(0, i * .9); return { gn, bp, g, f }; }); this.duck = c.createGain(); this.duck.connect(this.bus.crowd);
    // The booth: a little presence, no rumble, and a compressor so whispers and shouts both carry.
    { const hp = c.createBiquadFilter(); hp.type = 'highpass'; hp.frequency.value = 110; const pk = c.createBiquadFilter(); pk.type = 'peaking'; pk.frequency.value = 3200; pk.gain.value = 3; pk.Q.value = .8; const k = c.createDynamicsCompressor(); k.threshold.value = -22; k.ratio.value = 4; this.mic = hp; hp.connect(pk); pk.connect(k); k.connect(this.bus.voice); }
    this.setVolumes(); this.fetch();
  }
  /** Bring the samples in quietly while the menu is up. */
  async fetch() {
    const get = async f => { const r = await fetch(HOME + f); if (!r.ok) throw new Error(f); const b = await r.arrayBuffer(); return new Promise((ok, no) => this.ctx.decodeAudioData(b, ok, no)); };
    try { this.fx = await get('fx.mp3'); } catch { this.fx = null; } try { this.speech = await get('voice.mp3'); this.voices = VOICE; } catch { this.voices = null; }
  }
  /** Play one sample. Takes are never repeated back to back, and each is nudged in pitch. */
  play(key, vol = 1, { bus = 'sfx', wet = 0, rate = 1, vary = .05, at, delay = 0 } = {}) {
    const L = FX[key]; if (!this.fx || !L) return null; const c = this.ctx, t = c.currentTime + delay; let k = (Math.random() * L.length) | 0; if (L.length > 1 && k === this.last[key]) k = (k + 1) % L.length; this.last[key] = k; const s = c.createBufferSource(); s.buffer = this.fx; s.playbackRate.value = rate * (1 + (Math.random() - .5) * 2 * vary); const g = c.createGain(); let v = vol, out = g;
    if (at && this.ear) { const E = this.ear, dx = at.x - E.x, dz = at.z - E.z, d = Math.hypot(dx, dz); v *= clamp(1.25 - d / 48, .10, 1); if (c.createStereoPanner) { const p = c.createStereoPanner(); p.pan.value = clamp((dx * E.rx + dz * E.rz) / Math.max(6, d) * .75, -.8, .8); g.connect(p); out = p; } }
    g.gain.value = v; s.connect(g); out.connect(bus === 'crowd' ? this.duck : this.bus[bus]); if (wet) { const w = c.createGain(); w.gain.value = wet; out.connect(w); w.connect(this.rev); } s.start(t, L[k][0], L[k][1]); return s;
  }
  /** A looping layer whose level follows play. The clips are cut so their ends meet. */
  bed(key, vol, dt) {
    let b = this.beds[key]; if (!b) { if (vol <= .001 || !this.fx || !FX[key]) return; const c = this.ctx, s = c.createBufferSource(), g = c.createGain(), [o, l] = FX[key][0]; s.buffer = this.fx; s.loop = true; s.loopStart = o; s.loopEnd = o + l; g.gain.value = 0; s.connect(g); g.connect(this.duck); s.start(0, o + Math.random() * l); b = this.beds[key] = { g }; }
    b.g.gain.setTargetAtTime(vol, this.ctx.currentTime, .18);
  }
  speak([o, l], delay) { const c = this.ctx, s = c.createBufferSource(), g = c.createGain(), t = c.currentTime + delay; s.buffer = this.speech; g.gain.value = 1; s.connect(g); g.connect(this.mic); s.start(t, o, l + .04); (this.talk ??= []).push({ s, g, end: t + l }); this.duck.gain.setTargetAtTime(.62, c.currentTime + Math.max(0, delay - .05), .08); this.duckEnd = Math.max(this.duckEnd || 0, t + l); }
  hush() { const t = this.ctx.currentTime; for (const q of this.talk || []) if (q.end > t) { q.g.gain.setTargetAtTime(0, t, .025); try { q.s.stop(t + .15); } catch { /* not started yet */ } } this.talk = []; this.duckEnd = 0; }
  groan(v = 1) { this.play('groan', .9 * v * (PLACE[this.place]?.[0] ?? 1), { bus: 'crowd' }); } ooh(v = 1) { this.play('ooh', .8 * v * (PLACE[this.place]?.[0] ?? 1), { bus: 'crowd' }); }
  setVolumes(v) { if (v) Object.assign(this.vol, v); if (!this.ctx) return; const t = this.ctx.currentTime; this.master.gain.setTargetAtTime(this.vol.master, t, .05); this.bus.crowd.gain.setTargetAtTime(this.vol.crowd, t, .05); this.bus.sfx.gain.setTargetAtTime(this.vol.sfx, t, .05); this.bus.music.gain.setTargetAtTime(this.vol.music, t, .05); this.bus.voice.gain.setTargetAtTime(this.vol.voice ?? .9, t, .05); }
  crowd(ex, dt, muted, { menu = false, rain = false } = {}) {
    if (!this.ctx) return; const c = this.ctx, t = c.currentTime, was = this.ex; this.ex += (ex - this.ex) * Math.min(1, dt * (ex > this.ex ? 7 : 1.1)); const real = !!this.fx, sw = .85 + .15 * Math.sin(t * .7) + .08 * Math.sin(t * 2.3), [big, many] = PLACE[this.place] || PLACE.stadium, on = muted ? 0 : 1, k = this.ex; if (this.duckEnd && t > this.duckEnd) { this.duckEnd = 0; this.duck.gain.setTargetAtTime(1, t, .35); }
    this.layers.forEach((l, i) => { l.gn.gain.setTargetAtTime(on * (real ? .22 * big * k : 1) * l.g * (.22 + k * (1.5 + i * .9)) * sw, t, .08); l.bp.frequency.setTargetAtTime(l.f * (1 + k * .35), t, .1); });
    if (real) { this.bed('murmur', on * big * (.34 + k * .5) * sw, dt); this.bed('murmur2', on * many * (menu ? .10 : .20 + k * .75), dt); this.bed('rain', on * (rain ? .55 : 0), dt); this.bed('sea', on * (this.place === 'beach' ? .5 : 0), dt); this.bed('park', on * (this.place === 'park' ? .6 : this.place === 'campus' ? .28 : 0) * (rain ? .15 : 1), dt);
      this.calm = (this.calm ?? 9) + dt; if (on && !menu && ex > .68 && ex > was + .12 && this.calm > 2.2) { this.calm = 0; this.play(ex > .92 ? 'cheer' : 'cheer2', (.55 + ex * .45) * (big * .75 + .25), { bus: 'crowd' }); }
      else if (on && !menu && this.place === 'stadium' && (this.nextSong -= dt) < 0) { this.nextSong = 22 + Math.random() * 22; const q = ['drums', 'chant', 'clap'][(this.song = ((this.song ?? Math.random() * 3 | 0) + 1) % 3)]; this.play(q, .34, { bus: 'crowd', vary: 0 }); } }
    this.music(dt);
  }
  env(node, t, a, peak, d) { node.gain.setValueAtTime(0.0001, t); node.gain.exponentialRampToValueAtTime(peak, t + a); node.gain.exponentialRampToValueAtTime(.0001, t + a + d); }
  hiss(f0, f1, dur, vol, q = 1, type = 'bandpass', wet = 0, a = .008) { const c = this.ctx; if (!c) return; const t = c.currentTime, s = c.createBufferSource(); s.buffer = this.noise; s.playbackRate.value = 1.4; const f = c.createBiquadFilter(); f.type = type; f.Q.value = q; f.frequency.setValueAtTime(f0, t); f.frequency.exponentialRampToValueAtTime(f1, t + dur); const g = c.createGain(); this.env(g, t, a, vol, dur); s.connect(f); f.connect(g); g.connect(this.bus.sfx); if (wet) { const w = c.createGain(); w.gain.value = wet; g.connect(w); w.connect(this.rev); } s.start(t, Math.random() * 3); s.stop(t + dur + a + .1); }
  tone(f0, f1, dur, vol, type = 'sine', wet = 0, delay = 0, bus = 'sfx', a = .005) { const c = this.ctx; if (!c) return; const t = c.currentTime + delay, o = c.createOscillator(); o.type = type; o.frequency.setValueAtTime(f0, t); o.frequency.exponentialRampToValueAtTime(Math.max(20, f1), t + dur); const g = c.createGain(); this.env(g, t, a, vol, dur); o.connect(g); g.connect(this.bus[bus]); if (wet) { const w = c.createGain(); w.gain.value = wet; g.connect(w); w.connect(this.rev); } o.start(t); o.stop(t + dur + a + .05); }
  throw(power, at) { if (this.play('throw', .45 + power * .5, { rate: .9 + power * .35, at })) return; this.hiss(700 + power * 500, 2600 + power * 1600, .22 + power * .12, .5, 1.2); this.tone(230, 120, .06, .2, 'triangle'); }
  catch(clean = true, at) { if (this.play('catch', clean ? 1 : .75, { wet: .4, vary: .09, at })) return; this.hiss(1500, 420, .055, 1.5, .7, 'lowpass', .5, .002); this.tone(clean ? 260 : 190, 90, .07, .7, 'triangle', .3); }
  block(at) { if (this.play('block', 1.1, { wet: .8, at })) { this.tone(120, 46, .16, .5, 'sine', .2); return; } this.hiss(2600, 500, .09, 1.9, .8, 'lowpass', .7, .002); this.tone(180, 60, .16, .9, 'sine', .4); }
  drop(at) { if (this.play('drop', .8, { at })) return; this.tone(150, 70, .10, .6); this.hiss(900, 300, .10, .6, .8, 'lowpass'); }
  thud(v = 1, at) { if (this.play('slide', .9 * v, { at })) { this.tone(80, 38, .16, .6 * v); return; } this.tone(105, 42, .17, .9 * v); this.hiss(700, 180, .24, .7 * v, .6, 'lowpass'); }
  land(at) { if (!this.play('thud', .45, { at })) this.tone(100, 50, .08, .3); }
  step(v, at) { if (this.play('step', .10 + .22 * v, { vary: .12, at })) return; this.hiss(420, 150, .05, .16 * v, .7, 'lowpass'); }
  whistle(long) { if (this.play(long ? 'whistle2' : 'whistle', .55, { wet: .5, vary: .01 })) return; for (const [d, l] of long ? [[0, .22], [.3, .75]] : [[0, .38]]) { const c = this.ctx; if (!c) return; const t = c.currentTime + d, o = c.createOscillator(), lfo = c.createOscillator(), lg = c.createGain(), g = c.createGain(); o.type = 'square'; o.frequency.value = 2850; lfo.frequency.value = 38; lg.gain.value = 130; lfo.connect(lg); lg.connect(o.frequency); this.env(g, t, .012, .075, l); const f = c.createBiquadFilter(); f.type = 'bandpass'; f.frequency.value = 2900; f.Q.value = 3; o.connect(f); f.connect(g); g.connect(this.bus.sfx); g.connect(this.rev); o.start(t); lfo.start(t); o.stop(t + l + .1); lfo.stop(t + l + .1); } }
  horn() { if (this.place !== 'stadium' && this.fx) return; if (this.play('horn', .42, { wet: .8, vary: .01 })) return; for (const f of [233, 294, 349, 466]) { this.tone(f, f * .995, 1.3, .13, 'sawtooth', .7, 0, 'sfx', .04); } }
  fanfare() { if (!this.play('fanfare', .8, { bus: 'sfx', vary: 0, delay: .4 })) this.sting(true); }
  swoosh() { this.play('swish', .35); }
  tick(hi) { this.tone(hi ? 1150 : 760, hi ? 1100 : 740, .05, hi ? .22 : .12, 'square'); }
  ui(k = 0) { this.tone([520, 700, 380][k], [680, 1050, 300][k], .07, .16, 'triangle'); }
  heartbeat() { this.tone(62, 40, .13, .7); this.tone(58, 38, .13, .45, 'sine', 0, .19); }
  sting(good) { (good ? [392, 494, 587, 784] : [330, 294, 247, 196]).forEach((f, i) => this.tone(f, f, .34, .20, 'triangle', .6, i * .085)); }
  /** Menu groove: scheduled a beat ahead from the frame loop. */
  music(dt) {
    const c = this.ctx; if (!c || !this.musicOn) { this.nt = 0; return; } const bpm = 104, s16 = 60 / bpm / 4; if (!this.nt || this.nt < c.currentTime - .2) { this.nt = c.currentTime + .05; this.st = 0; }
    while (this.nt < c.currentTime + .15) { const i = this.st % 64, d = this.nt - c.currentTime, bar = Math.floor(i / 16), root = [110, 87.31, 130.81, 98][bar], j = i % 16; if (j % 8 === 0) this.tone(130, 44, .16, .75, 'sine', 0, d, 'music'); if (j === 4 || j === 12) this.tick2(d, .22, 1800); if (j % 2 === 0) this.tick2(d, j % 4 === 2 ? .10 : .045, 7000); if ([0, 3, 6, 10, 13].includes(j)) this.tone(root / 2, root / 2, .20, .30, 'triangle', 0, d, 'music'); if (j === 0) for (const k of [2, 2.5, 3, 4.5]) this.tone(root * k * (bar === 1 || bar === 3 ? 1 : k === 2.5 ? .9524 : 1), root * k * (bar === 1 || bar === 3 ? 1 : k === 2.5 ? .9524 : 1), 1.9, .038, 'sawtooth', .5, d, 'music', .25); const arp = [4, 6, 8, 6, 9, 8, 6, 4]; if (i >= 32 && j % 2 === 1) this.tone(root * arp[(i >> 1) % 8], root * arp[(i >> 1) % 8], .14, .045, 'square', .5, d, 'music'); this.nt += s16; this.st++; }
  }
  tick2(d, v, f) { const c = this.ctx, t = c.currentTime + d, s = c.createBufferSource(); s.buffer = this.noise; s.playbackRate.value = 3; const b = c.createBiquadFilter(); b.type = 'highpass'; b.frequency.value = f; const g = c.createGain(); this.env(g, t, .002, clamp(v, .001, 1), f > 5000 ? .04 : .13); s.connect(b); b.connect(g); g.connect(this.bus.music); s.start(t, Math.random() * 3); s.stop(t + .2); }
}
