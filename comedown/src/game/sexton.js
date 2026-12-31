// SEXTON: the voice in the mask. It listens to the city's bells and tells him where the trouble is. It has been doing this longer than he has.
import { add } from '../math.js';
const flat = (a, b) => Math.hypot(a[0] - b[0], a[2] - b[2]), pick = a => a[Math.random() * a.length | 0];
export function speak(G, text, dur) { G.ui.sexton?.(text, dur || 2 + text.length * .052); G.audio?.tone?.(null, { f: 740, f2: 560, g: .035, d: .09, type: 'triangle' }); G.director?.log.push(['SEXTON', text]); }
// A pulse outward. People worth hitting, things worth picking up and calls nobody rang a bell for.
export function scan(G) {
  if (G.scanCd > 0) return false; const P = G.player; G.scanCd = 3; G.scanT = 6; G.stats.scans = (G.stats.scans || 0) + 1; for (const [r, t] of [[1, .5], [4, .7], [9, .9], [16, 1.1]]) G.fx.ring(add(P.pos, [0, .15, 0]), r, [.5, 1.9, 1.8], t, .7); G.audio?.tone?.(null, { f: 980, f2: 420, g: .06, d: .5 }); G.onScan?.(); if (P.combat) { const L = G.actors.filter(a => a.team === 'foe' && a.fighting && flat(a.pos, P.pos) < 24), g = L.filter(a => a.id === 'gunner').length, b = L.filter(a => a.armor).length; speak(G, L.length ? `${L.length === 1 ? 'One' : L.length} of them.${g ? ` ${g === 1 ? 'One has' : g + ' have'} a rivet gun.` : ''}${b ? ' The big one does not fall over until he is made to.' : ''}` : 'Nobody close.'); } return true;
}
export function tick(G, raw) {
  G.scanCd = Math.max(0, (G.scanCd || 0) - raw); G.gadCd = Math.max(0, (G.gadCd || 0) - raw); const P = G.player; if (P?.id === 'eddie' && G.mode === 'day') G.save.h += raw / 3600; if (!P || P.id !== 'nobody') return; const live = G.control && !G.cine;
  if ((G.scanT = Math.max(0, (G.scanT || 0) - raw)) > 0) { const a = Math.min(1, G.scanT); for (const f of G.actors) if (f.team === 'foe' && f.fighting && flat(f.pos, P.pos) < 34) { const q = f.at('head'); G.fx.out.push({ d: [q[0], q[1] + .42, q[2], .13, 1.6, .5, .3, a, 0, 0, 0, 5] }); } for (const d of G.dynamics) if (d.pick && flat(d.pos, P.pos) < 24) G.fx.out.push({ d: [d.pos[0], d.pos[1] + .3, d.pos[2], .22, .5, 1.8, 1.7, a * .8, 0, 0, 0, 3] }); }
  if (!live || !P.combat || G.mode === 'practice' || !G.save.flags.sexton) return; if ((G.sxT = (G.sxT || 0) - raw) > 0) return;
  if (P.hp < 30 && !G.sxLow) { G.sxLow = true; G.sxT = 20; speak(G, pick(['You are bleeding on my good side.', 'One more like that and I will be talking to the floor.', 'I would step back now. I would have stepped back a while ago.'])); } else if (P.hp > 60) G.sxLow = false;
  const gun = G.actors.find(a => a.id === 'gunner' && a.fighting && a.ai?.st === 'aim' && !G.r.project?.(a.at('chest'))?.every?.((v, i) => i === 2 ? v > 0 : v > 0 && v < 1)); if (gun) { G.sxT = 8; speak(G, pick(['Rivet gun. Not where you are looking.', 'Someone is aiming at your back.'])); }
}
