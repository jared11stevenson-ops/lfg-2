// Measures fights. ?duel=mash|dodge|skill|mix&n=6&foes=breaker,breaker,hook&issue=3 : repeats one fight and reports how it went.
import { flat } from '../src/game/actor.js';
const wait = ms => new Promise(r => setTimeout(r, ms));
export async function runDuel({ G }, q) {
  G.nodraw = true; const style = q.get('duel'), n = +(q.get('n') || 6), ids = (q.get('foes') || 'breaker,breaker,hook').split(','), out = window.res = []; G.save.issue = +(q.get('issue') || 3);
  await G.preload(['nobody', ...new Set(ids)]); await G.load('basin', { stage: 3, env: 'day' }); const I = G.input, dt = 1 / 60;
  for (let k = 0; k < n; k++) {
    for (const a of [...G.actors]) a.remove(); G.actors = []; G.fightDowns = 0; G.aggro = 1; G.tokens.clear(); G.timers = null; G.clinch = null; G.seq = null; G.uses = []; G.save.learned = {}; const P = G.hero('nobody', [0, 0, 24], 0); G.control = true; G.combatOK = true; G.foesActive = true; G.nerve = 50; G.scrap = 0; G.noYield = false; I.down.clear();
    const F = G.foes(ids.map((id, i) => [id, [Math.sin(i * 2.1) * 4.5, 0, 24 + Math.cos(i * 2.1) * 4.5]])); let at = 0; const seenA = new Map(); let t = 0, next = 0, hurt = 0, hp = P.hp, wins = false, mv = {};
    while (t < 90) {
      const foes = F.filter(f => f.fighting); if (!foes.length) { wins = true; break; } if (P.hp <= 0) break; if (P.hp < hp) hurt += hp - P.hp; hp = P.hp;
      const near = foes.sort((a, b) => flat(a.pos, P.pos) - flat(b.pos, P.pos))[0], d = flat(near.pos, P.pos), dx = (near.pos[0] - P.pos[0]) / d, dz = (near.pos[2] - P.pos[2]) / d; G.camYaw = Math.atan2(dx, dz); I.move = d > 1.6 ? [0, 1] : [0, 0];
      const danger = F.filter(f => f.state === 'attack' && f.move.t && f.an.act && flat(f.pos, P.pos) < 4.6 && f.an.act.t < f.move.t[0]).sort((a, b) => (a.move.t[0] - a.an.act.t) / a.rate - (b.move.t[0] - b.an.act.t) / b.rate)[0], eta = danger ? (danger.move.t[0] - danger.an.act.t) / danger.rate : 9; next -= dt;
      if (style === 'skill') policy(G, P, near, d, danger, eta, k * 7.13 + t, I); else { if (style === 'dodge' && danger && eta < .2 && next < .3) { I.hit.add('dodge'); next = .35; } if (next <= 0 && d < 2.6) { next = .17; I.hit.add(style === 'mix' && Math.random() < .25 ? 'heavy' : style === 'mix' && Math.random() < .1 ? 'grab' : 'light'); } }
      G.rawDt = dt; const m = I.move; G.input.poll(0); I.move = m; G.step(dt); I.end(); for (const f of F) { const on = f.state === 'attack' && f.move?.dmg ? f.hits : null; if (on && seenA.get(f) !== on) at++; seenA.set(f, on); } if (P.state === 'attack' && P.mn !== mv.l) { mv.l = P.mn; mv[P.mn] = (mv[P.mn] || 0) + 1; } if (P.state !== 'attack') mv.l = null; t += dt; if ((t * 60 | 0) % 240 === 0) await wait(0);
    }
    delete mv.l; out.push({ at, win: wins, t: +t.toFixed(1), hurt: Math.round(hurt), hp: Math.round(P.hp), mv });
  }
  const w = out.filter(o => o.win); window.lines = 0; const all = {}; out.forEach(o => Object.entries(o.mv).forEach(([a, b]) => all[a] = (all[a] || 0) + b)); window.res = [{ scene: `duel ${style} vs ${ids}`, ok: true, wins: `${w.length}/${n}`, time: +(out.reduce((s, o) => s + o.t, 0) / n).toFixed(1), hurt: Math.round(out.reduce((s, o) => s + o.hurt, 0) / n), swungAt: +(out.reduce((s, o) => s + o.at, 0) / n).toFixed(1), moves: JSON.stringify(all), stats: JSON.stringify(G.stats), dbg: q.get('dbg') ? (G.dbg || []).join(' | ') : undefined }]; window.done = 1;
}
// A person who has learned the fight: guards late, dodges what cannot be guarded, finishes what is open. Reaction and mistakes included.
let press = 0, slipFor = null, slipped = false; function policy(G, P, T, d, danger, eta, s, I) {
  press -= 1 / 60; if (danger && danger.hits !== slipFor) { slipFor = danger.hits; slipped = Math.random() < .15; } const slip = slipped && !!danger; if (!G.guards) { if (danger && eta < .22 && press <= 0) { I.hit.add('dodge'); press = .3; } else if (press <= 0 && d < 2.6) { I.hit.add(P.counter > 0 ? 'heavy' : 'light'); press = .17; } return; }
  if (danger && eta < .32 && !slip) { if (danger.move.heavy) { if (eta < .2 && press <= .2) { I.hit.add('dodge'); I.move = [1, 0]; press = .35; } } else if (eta < .13) { if (!I.down.has('guard')) { I.press('guard'); (G.dbg ||= []).push([P.state + (P.mn && P.state === 'attack' ? ':' + P.mn + ' ' + (P.an.act?.t.toFixed(2)) : ''), danger.mn, +eta.toFixed(2), +(P.guardCd || 0).toFixed(2)].join(' ')); } press = .12; } return; } I.down.delete('guard');
  if (press > 0) return; if (P.counter > 0 && d < 3) { I.hit.add('heavy'); press = .4; return; } if (T.state === 'stag' && d < 2.4) { I.hit.add('heavy'); press = .5; return; } if (G.clinch) { I.hit.add(G.clinch.n < 1 ? 'light' : 'heavy'); press = .35; return; } if (T.state === 'guard' && d < 2.2) { I.hit.add(Math.random() < .5 ? 'grab' : 'heavy'); press = .4; return; } if (d < 3) { const c = P.state === 'attack' ? P.mn : ''; I.hit.add(c === 'hook' || (c === 'cross' && Math.random() < .3) ? 'heavy' : 'light'); press = .2; }
}
