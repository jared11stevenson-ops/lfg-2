// Three substitutes a side by the team tents. They watch, wince and celebrate.
import { Player } from './sim/match.js';
import { FIELD } from './sim/config.js';
import { FIRST, LAST, SKIN, HAIR, makeLook } from './sim/teams.js';
import { Athlete } from './render/character.js';
import { Animator } from './render/anim.js';
import { makeRng } from './util.js';

export class Bench {
  constructor(game, teams, near) {
    this.g = game; this.who = []; this.k = 0; const r = makeRng(teams[0].name.length * 97 + teams[1].name.length * 13 + 5);
    teams.forEach((t, ti) => { for (let i = 0; i < 3; i++) {
      const fem = (i + ti) % 2 === 0, info = { name: r.pick(FIRST), last: r.pick(LAST), num: 40 + i * 13 + ti * 7, fem, look: makeLook(r, fem, { skin: r.pick(SKIN), hair: r.pick(HAIR), height: (fem ? .955 : 1.02) + r.range(-.03, .04), band: r.chance(.3) }) };
      const p = new Player(info, ti, i); Object.assign(p, { x: -FIELD.halfW - 2.2 + r.range(-.2, .3), z: (ti ? -13 : 13) + (i - 1) * 1.7, face: Math.PI / 2 }); const a = new Athlete(t, info, { away: ti === 1 && near }); a.setLod(1); a.mesh.castShadow = false; game.scene.add(a.group); this.who.push({ p, a, an: new Animator(p), rest: ['cross', null, 'sad'][i] }); } });
  }
  /** team that something good happened to, and how long it is worth shouting about */
  react(team, secs) { for (const { p } of this.who) { const up = p.team === team; if (up || secs > 2) p.do(up ? 'celebrate' : 'sad', secs + p.idx * .25, { k: up ? [0, 5, 1][p.idx] : [0, 2, 1][p.idx] }); } }
  set visible(v) { for (const w of this.who) w.a.group.visible = v; }
  update(dt, m) {
    this.k ^= 1; this.who.forEach((w, i) => { const { p, a, an } = w; p.actT += dt; if (p.act && p.actT > p.actDur) p.act = null; if (!p.act && w.rest) p.do(w.rest, 1e9, { k: 1 }); w.t = (w.t || 0) + dt; if ((i & 1) !== this.k) return; an.update(w.t, m); a.live(w.t, an, p, p.act === 'celebrate'); w.t = 0; a.apply(an.pose, an.scale); });
  }
  dispose() { for (const w of this.who) { this.g.scene.remove(w.a.group); w.a.dispose(); } }
}
