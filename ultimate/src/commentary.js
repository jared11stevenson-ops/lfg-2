// Two voices in the booth. They only talk when something is worth saying, and a big moment cuts across a small one.
const PLAY = { deep: 1, hammer: 1, catch: 0, snag: 2, toe: 2, dive: 2, block: 2, pick: 2, drop: 1, throwaway: 1, ob: 1, stall: 2, high: 0, foul: 1, pull: 1, open: 3, half: 3, goal: 3, goalbig: 3, callahan: 3, win: 3, cup: 3, time: 3 };
export class Booth {
  constructor(audio) { this.a = audio; this.reset(); }
  reset() { this.line = []; this.wait = 0; this.rank = -1; this.quiet = 0; this.used ??= {}; this.passes = 0; this.run = 0; this.on = false; }
  /** Pick the variant heard longest ago. */
  pick(key) { const L = this.a.voices?.[key]; if (!L) return null; const u = this.used[key] ??= L.map(() => Math.random()); let k = 0; u.forEach((v, i) => { if (v < u[k]) k = i; }); u[k] = Math.max(...u) + 1 + Math.random() * .4; return L[k]; }
  /** Say keys one after another. rank decides who may interrupt whom. */
  say(keys, rank = PLAY[keys[0].slice(2)] ?? 1, gap = .12) { if (!this.a.voices || (this.wait > 0 && rank <= this.rank)) return false; const l = keys.map(k => k.includes('#') ? this.a.voices[k.split('#')[0]]?.[+k.split('#')[1]] : this.pick(k)).filter(Boolean); if (!l.length) return false; let t = 0; this.a.hush(); for (const c of l) { this.a.speak(c, t); t += c[1] + gap; } this.wait = t; this.rank = rank; this.quiet = 0; return true; }
  start(cfg) { this.reset(); if (cfg.solo) return; this.on = true; this.cfg = cfg; this.say(['a.open#' + ({ day: 0, golden: 0, night: 1, rain: 2 }[cfg.time] ?? 0), 't.' + cfg.teams[0].name, 't.' + cfg.teams[1].name], 3, .22); }
  update(dt, live) { if (!this.on) return; if (this.wait > 0) { this.wait -= dt; if (this.wait <= 0) this.rank = -1; } else this.quiet += dt; if (live && this.quiet > 16) { this.say([this.passes > 8 ? 'b.long' : 'b.filler'], 0); this.quiet = Math.random() * 5; } }
  event(e, m) {
    if (!this.on) return; const n = p => 'n.' + p.info.last, some = k => Math.random() < k;
    switch (e.type) {
      case 'pull': this.passes = 0; if (some(.8)) this.say(['a.pull']); break;
      case 'throw': if (e.dist > 32) this.say(['a.deep']); else if (e.throwType === 'hammer' && some(.7)) this.say(['a.hammer']); break;
      case 'catch': if (e.pull) break; this.passes++; if (e.layout) this.say(['a.dive', n(e.p)]); else if (e.toe) this.say(['a.toe']); else if (e.snag && e.grab === 'perfect') this.say(['a.snag', n(e.p)]); else if (e.gain > 22) this.say([n(e.p), 'a.catch'], 1); else if (some(.30)) this.say(some(.6) ? [n(e.p)] : ['a.catch'], 0); break;
      case 'block': if (!e.callahan) this.say(e.layout ? ['a.block', n(e.p), 'b.block'] : ['a.block', n(e.p)]); break;
      case 'intercept': if (!e.callahan) this.say(['a.pick', n(e.p), ...(e.layout ? ['b.block'] : [])]); break;
      case 'turnover': this.passes = 0; if (e.kind === 'drop') this.say(['a.drop', ...(some(.4) ? ['b.turn'] : [])]); else if (e.kind === 'throwaway') this.say(['a.throwaway', ...(some(.4) ? ['b.turn'] : [])]); else if (e.kind === 'out of bounds') this.say(['a.ob']); break;
      case 'stall': if (e.n === 7 && some(.6)) this.say(['a.high']); break;
      case 'stalled': this.say(['a.stall']); break;
      case 'foul': this.say(['a.foul', ...(some(.5) ? ['b.foul'] : [])], 2); break;
      case 'half': this.say(['a.half'], 3); break;
      case 'goal': {
        const [a, b] = m.score, big = e.layout || e.sky || (e.dist || 0) > 30; this.run = e.team === this.last ? this.run + 1 : 1; this.last = e.team; const l = [e.callahan ? 'a.callahan' : big ? 'a.goalbig' : 'a.goal', n(e.p)];
        if (e.winner >= 0) l.push(this.cfg.trophy && e.winner === m.userTeam ? 'a.cup' : 'a.win', 't.' + m.teams[e.winner].name); else if (a === b) l.push('a.level', ...(a > 1 ? ['b.close'] : [])); else if (Math.max(a, b) === m.target - 1) l.push('a.point'); else if (this.run > 3) l.push('b.ahead'); else l.push(big ? some(.5) && !e.layout ? 'b.goaldeep' : e.layout ? 'b.dive' : 'b.goal' : 'b.goal'); this.say(l, 4, .20); break; }
    }
  }
}
