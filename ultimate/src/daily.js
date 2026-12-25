// One scenario a day, the same for everyone. Pure: a date string in, a spec out.
import { TEAMS } from './sim/teams.js';
import { makeRng } from './util.js';

const KINDS = [
  { id: 'point', name: 'Universe point', text: (o) => `Four all against ${o.name}. Next goal wins.`, goal: 'Win the point', cfg: { target: 5, start: { score: [4, 4] } }, new: () => ({ on(e, s) { if (e.type === 'goal') s.end = e.team === 0; } }) },
  { id: 'clock', name: 'Down one', text: (o) => `${o.name} lead by one. You have the disc on your own goal line and 60 seconds.`, goal: 'Score before time runs out', cfg: { target: 99, limit: 60, start: { score: [3, 4], poss: 0, z: -30 } }, new: () => ({ on(e, s) { if (e.type === 'goal') s.end = e.team === 0; if (e.type === 'time') s.end = false; } }) },
  { id: 'hold', name: 'Hold the lead', text: (o) => `You lead by one. ${o.name} have the disc at midfield with 50 seconds left.`, goal: 'Do not concede', cfg: { target: 99, limit: 50, start: { score: [5, 4], poss: 1, z: 6 } }, new: () => ({ on(e, s) { if (e.type === 'goal') s.end = e.team === 0; if (e.type === 'time') s.end = true; } }) },
  { id: 'wind', name: 'Into the teeth', text: (o) => `A gale on the beach. First to two against ${o.name}.`, goal: 'Win to two', cfg: { target: 2, venue: 'beach', gale: 7.5 }, new: () => ({ on(e, s) { if (e.type === 'goal' && e.winner >= 0) s.end = e.winner === 0; } }) },
  { id: 'steal', name: 'Pickpocket', text: (o) => `Take the disc off ${o.name} three times before they score twice.`, goal: 'Force three turnovers', cfg: { target: 99 }, count: 3, new: () => ({ on(e, s) { if ((e.type === 'turnover' && e.team === 0) || (e.type === 'intercept' && e.p.team === 0)) { if (++s.n >= 3) s.end = true; } if (e.type === 'goal' && e.team === 1 && ++s.bad >= 2) s.end = false; } }) },
  { id: 'huck', name: 'Air mail', text: (o) => `Score with a throw of 25 metres or more before ${o.name} score twice.`, goal: 'Score from 25 metres', cfg: { target: 99 }, new: () => ({ on(e, s) { if (e.type === 'goal') { if (e.team === 0 && e.dist >= 25) s.end = true; else if (e.team === 1 && ++s.bad >= 2) s.end = false; } } }) },
  { id: 'clean', name: 'No drops', text: (o) => `Score without turning it over. You start on your own goal line against ${o.name}.`, goal: 'Score on this possession', cfg: { target: 99, start: { score: [2, 2], poss: 0, z: -30 } }, new: () => ({ on(e, s) { if (e.type === 'goal') s.end = e.team === 0; if ((e.type === 'turnover' && e.team === 1) || (e.type === 'intercept' && e.p.team === 1)) s.end = false; } }) },
];
export const today = (d = new Date()) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
export const dayNumber = key => Math.round(Date.UTC(...key.split('-').map((v, i) => +v - (i === 1 ? 1 : 0))) / 864e5);

/** The spec for a date: scenario, clubs, place and weather. */
export function daily(key) {
  const n = dayNumber(key), r = makeRng(n * 7919 + 13), k = KINDS[((n % KINDS.length) + KINDS.length) % KINDS.length]; for (let i = 0; i < 5; i++) r();
  const a = (r() * 8) | 0, b = (a + 1 + ((r() * 7) | 0)) % 8, opp = TEAMS[b], ang = r() * 6.283, w = r.range(1, 4), cfg = structuredClone(k.cfg), venue = cfg.venue || r.pick(['stadium', 'beach', 'park', 'campus']), time = r.pick(['day', 'golden', 'night', 'day', venue === 'beach' ? 'golden' : 'rain']); const wind = cfg.gale ? { x: 1.5, z: -cfg.gale } : { x: Math.sin(ang) * w, z: Math.cos(ang) * w }; delete cfg.gale;
  return { key, id: k.id, name: k.name, goal: k.goal, count: k.count || 0, text: k.text(opp), me: a, opp: b, cfg: { teams: [TEAMS[a], opp], userTeam: 0, difficulty: r.pick(['rookie', 'club', 'club']), seed: n, venue, time, rain: time === 'rain', wind, gust: .2, ...cfg } };
}
/** Watches one attempt. `won` stays null until it is decided. */
export class Task {
  constructor(spec) { this.spec = spec; this.s = { end: null, n: 0, bad: 0 }; this.k = KINDS.find(k => k.id === spec.id).new(); }
  watch(m) { m.on(e => { if (this.s.end === null) this.k.on(e, this.s); }); return this; }
  get won() { return this.s.end; }
}
/** Results by date, as plain JSON. */
export function log(rec, key, won) { const r = { ...(rec || {}) }, d = r[key] || { tries: 0, won: false }; r[key] = { tries: d.won ? d.tries : d.tries + 1, won: d.won || won }; return r; }
export function streak(rec, key) { let n = dayNumber(key), c = 0; const has = q => Object.keys(rec || {}).some(k => rec[k].won && dayNumber(k) === q); if (!has(n)) n--; while (has(n)) { c++; n--; } return c; }
