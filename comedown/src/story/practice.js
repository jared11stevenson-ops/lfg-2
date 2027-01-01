// Fight practice: the fights without the story. Opened from the title screen; nothing here touches the ledger.
import { RAIDS, raid, medalName, streetSpots } from './raid.js';
const A = [0, 0, 24];
const SETS = [
  { t: 'Hands', s: 'One man, no weapon. Learn the strings and the guard.', w: [[['breaker', 0]], [['breaker', 0], ['breaker', 0]]] },
  { t: 'Asking questions', s: 'Take hold of a man and ask. Keep the needle in the band.', w: [['breaker', 'breaker'], ['breaker', 'gunner', 'hook']] },
  { t: 'A crowd', s: 'Pipes and hooks, three to five of them.', w: [['breaker', 'breaker', 'hook'], ['breaker', 'hook', 'hook', 'breaker'], ['breaker', 'breaker', 'hook', 'hook', 'gunner']] },
  { t: 'Shields', s: 'They cover up. Break it, go round it, or take hold.', w: [['shield', 'shield'], ['shield', 'shield', 'breaker']] },
  { t: 'Carrow', s: 'The big one, and friends.', w: [['brute'], ['brute', 'breaker', 'hook']] },
  { t: 'All of it', s: 'Waves until you go down or walk away.', w: null },
];
const endless = n => { const o = [], k = Math.min(6, 2 + Math.floor(n * .7)); for (let i = 0; i < k; i++) o.push(['breaker', 'hook', 'breaker', 'shield', 'gunner', 'breaker'][(i * 2 + n) % 6]); if (n % 3 === 2) o[0] = 'brute'; return o; };
export function* practice(D) {
  const { G } = D; const yard = function* () { yield* D.load('basin', { stage: 3, env: 'day' }, ['nobody', 'breaker', 'hook', 'gunner', 'brute', 'shield']); G.mode = 'practice'; G.save.issue = 3; G.hero('nobody', A, 0); G.scrap = 2; G.nerve = 60; G.audio.mood = 'basin'; G.noYield = true; D.free(G.player); G.ui.show(true); G.ui.blackNow(false); G.dropArm([2.4, 0, 25.5], 'pipe'); G.dropArm([-2.4, 0, 25.5], 'gun'); G.newStyle(); G.spots = streetSpots(G); for (const s of G.spots) s.done = false; return G.player; }; let P = yield* yard();
  const spawn = l => G.foes(l.map((e, i) => { const id = Array.isArray(e) ? e[0] : e, a = P.yaw + (i - (l.length - 1) / 2) * .7; return [id, [P.pos[0] + Math.sin(a) * 7, 0, P.pos[2] + Math.cos(a) * 7], a + Math.PI]; })).map((f, i) => { if (Array.isArray(l[i])) f.unhold(); return f; });
  for (; ;) {
    const i = yield* D.choose('Fight practice', [...SETS.map((s, v) => ({ t: s.t, s: s.s, v })), ...RAIDS.map((r, v) => ({ t: r.t, s: `The whole building. ${medalName(r.k) || 'No medal yet'}.`, v: 20 + v })), { t: 'Back to the title', v: -1 }]); if (i < 0) break; if (i >= 20) { G.ui.blackNow(true); yield* raid(D, i - 20, { replay: true, lv: 4 }); G.skillV = .5; G.ui.blackNow(true); P = yield* yard(); if (D.bot) break; continue; } const S = SETS[i], st = G.stats, p0 = [st.parries || 0, st.finishers || 0, st.downs]; let n = 0;
    for (; ;) { const l = S.w ? S.w[n] : endless(n); if (!l) break; G.skillV = Math.min(.95, .3 + n * (S.w ? .15 : .08)); const f = spawn(l); G.audio.mood = 'fight'; yield* D.fight(f, S.w ? `${S.t}: ${n + 1} of ${S.w.length}` : `Wave ${n + 1}`); if (G.stats.downs > p0[2] && !S.w) break; n++; for (const a of [...G.actors]) if (a.team === 'foe') a.remove(); P.hp = Math.min(100, P.hp + (S.w ? 100 : 25)); P.rally = 0; if (G.scrap < 2) G.scrap++; yield .8; }
    for (const a of [...G.actors]) if (a.team === 'foe') a.remove(); yield 1; P.hp = 100; G.audio.mood = 'basin'; G.ui.toast(`${S.w ? 'Done' : `Reached wave ${n + 1}`}. Caught ${(st.parries || 0) - p0[0]}, finished ${(st.finishers || 0) - p0[1]}, went down ${st.downs - p0[2]}.`, 6); if (D.bot) break;
  }
  G.skillV = undefined; G.noYield = false; G.mode = null; G.ui.blackNow(true);
}
