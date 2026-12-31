// Automated player used by the playthrough tests. Presses the same inputs a person would.
import { flat } from '../src/game/actor.js';
export class Bot {
  constructor(G, o = {}) { this.G = G; this.t = 0; this.pick = o.pick || 0; this.trace = []; G.director.bot = this; }
  goto(p, r) { this.task = { k: 'go', p, r }; } useAt(u) { this.task = { k: 'use', u }; } fight(f) { this.task = { k: 'fight', f }; }
  choose(q, o) { const i = this.pick === 'last' ? o.length - 1 : this.pick === 'rand' ? Math.random() * o.length | 0 : 0; return i; } pickAny(l) { return this.pick === 'last' ? l.length - 1 : this.pick === 'rand' ? Math.random() * l.length | 0 : 0; }
  tick(dt) { const G = this.G, P = G.player, I = G.input, T = this.task; this.t += dt; if (!P || !T) return; if (!G.control || G.cine) return; if (P.hp < 45 && P.id === 'nobody' && T.k !== 'fight') P.hp = Math.min(100, P.hp + dt * 4);
    if (T.k === 'go') { const p = T.p.pos || T.p; if (flat(P.pos, p) > T.r * .7) { if (!P.goal && ['free', 'carry'].includes(P.state)) P.goTo(T.p, P.state === 'carry' ? 2 : P.run, T.r * .6); } }
    else if (T.k === 'use') { const p = T.u.pos.pos || T.u.pos; if (!G.uses.includes(T.u)) { this.task = null; I.down.delete('use'); return; } if (flat(P.pos, p) > (T.u.r || 1.7) * .6) { if (!P.goal && ['free', 'carry'].includes(P.state)) P.goTo(p, P.run, .3); } if (G.near === T.u) { if (T.u.hold) I.down.add('use'); else if (this.t > .3) { this.t = 0; I.hit.add('use'); } } }
    else if (T.k === 'fight') { const L = T.f.filter(f => f.fighting || f.hp > 0 && f.id === 'belljaw' && !f.beaten); let b = null, bd = 1e9; for (const f of L) { const q = f.id === 'belljaw' ? ['head', 'handL', 'handR', 'foreL', 'foreR'].map(n => f.at(n)).sort((x, y) => flat(P.pos, x) - flat(P.pos, y))[0] : f.pos, d = flat(P.pos, q); if (d < bd) { bd = d; b = { f, q }; } } if (!b) { this.task = null; return; } if (bd > 1.5) { if (P.state === 'free') P.goTo([b.q[0], 0, b.q[2]], P.run, 1.2); } else { P.goal = null; if (this.t > .16) { this.t = 0; I.hit.add(Math.random() < .2 ? 'heavy' : 'light'); } } if (Math.random() < dt * .8) I.hit.add('dodge'); if (Math.random() < dt * .15) I.hit.add('grab'); }
  }
}
