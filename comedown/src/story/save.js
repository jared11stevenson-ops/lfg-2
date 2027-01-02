// Saves from every version of the game, brought up to this one.
import { freshSave } from '../game/game.js';
import { freshBag } from '../game/loot.js';
import { freshBook } from './folk.js';
import { due } from './clock.js';
const V2 = { 1: 0, 2: 11, 3: 20.4, 4: 25, 5: 33.8, 6: 39.6 }, MOVED = { 1: 1, 2: 4, 3: 7, 4: 12, 5: 16, 6: 19, 7: 20 };
export function upgrade(s) {
  if ((s.v || 1) < 2) s = { ...s, v: 2, ...(s.issue === 1 ? { scene: 0 } : {}) };
  if (s.v < 3) s = { ...s, v: 3, h: V2[s.issue] ?? (s.issue > 6 ? 48 : 0), flags: { ...s.flags, sexton: s.issue > 1 } };
  // The six written issues are now numbers 1, 4, 7, 12, 16 and 19 of a hundred. Nothing he has already done is asked of him twice.
  if (s.v < 4) { const n = MOVED[s.issue] || 20; s = { ...s, v: 4, issue: n, done: (s.done || []).map(i => MOVED[i] || i), flags: { ...s.flags, between: false, benched: undefined }, bk: null, mid: undefined }; if (n === 12 && s.scene) s.scene += 2; if (n > 1) s.h = Math.max(s.h || 0, due(n) - .5); }
  // Who wore it first has changed. Anybody who had already been told gets told again, and the hints that gave the wrong answer go back.
  if (s.v < 5) { const f = { ...s.flags }; for (const k of ['first', 'key', 'sxKnows', 'sxMsg', 'firstIn']) delete f[k]; if (f.cl) f.cl = f.cl.filter(k => ['hum', 'notice'].includes(k)); s = { ...s, v: 5, flags: f, promises: (s.promises || []).filter(p => p.id !== 'first') }; }
  if (s.v < 6) s = { ...s, v: 6 };
  const F = freshSave(), o = { ...F, ...s, flags: { ...s.flags }, ready: { ...F.ready, ...s.ready }, gear: { ...F.gear, ...s.gear, own: [...new Set([...(s.gear?.own || ['hands', 'coat', 'none']), 'bare'])] }, loot: { ...freshBag(), ...s.loot }, hearts: { ...s.hearts }, sty: { ...F.sty, ...s.sty, xp: { ...F.sty.xp, ...s.sty?.xp } }, hurt: { ...F.hurt, ...s.hurt }, habit: { n: {}, told: {}, ...s.habit }, bk: { ...freshBook(), ...s.bk } }; if (!o.bk.past.length) for (const [i, t] of [[1, 'Five Dollars Short'], [4, 'Overtime'], [7, 'Public Nuisance'], [12, 'The Man in the Lantern'], [16, 'Missing Persons'], [19, 'Patron Saint']]) if (i < o.issue) o.bk.past.push({ n: i, t, y: Math.round(due(i)), k: 'turn', m: [] }); return o;
}
