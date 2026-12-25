// Eight-team knockout. State is plain JSON so it survives in localStorage.
import { TEAMS } from './sim/teams.js';
import { makeRng } from './util.js';
export const ROUNDS = [
  { name: 'Quarter-final', target: 3, diff: 'rookie', time: 'day', wind: 'light', venue: 'campus' },
  { name: 'Semi-final', target: 5, diff: 'club', time: 'golden', wind: 'light', venue: 'beach' },
  { name: 'Final', target: 7, diff: 'elite', time: 'night', wind: 'calm', venue: 'stadium' },
];
export function create(me, seed = (Math.random() * 1e6) | 0) {
  const r = makeRng(seed), o = TEAMS.map((_, i) => i).filter(i => i !== me); for (let i = o.length - 1; i > 0; i--) { const j = (r() * (i + 1)) | 0;[o[i], o[j]] = [o[j], o[i]]; }
  // The champions wait on the far side of the draw.
  const k = o.indexOf(7); if (k >= 0 && k < 3) [o[k], o[5]] = [o[5], o[k]];
  const s = [me, ...o]; return { me, seed, round: 0, done: false, won: false, ties: [[0, 2, 4, 6].map(i => ({ a: s[i], b: s[i + 1] })), [], []] };
}
export const myTie = c => c.ties[c.round].find(t => t.a === c.me || t.b === c.me);
export const opponent = c => { const t = myTie(c); return t.a === c.me ? t.b : t.a; };
const power = t => t.speed + t.throwing + t.defense;
/** Record the user's result [mine, theirs], play out the other ties, advance. */
export function record(c, score) {
  if (!c || c.done) return c; const n = structuredClone(c), r = makeRng(n.seed + n.round * 17 + 5), T = ROUNDS[n.round].target;
  for (const t of n.ties[n.round]) { if (t.a === n.me) t.s = [score[0], score[1]]; else if (t.b === n.me) t.s = [score[1], score[0]]; else { const p = 1 / (1 + Math.exp(-(power(TEAMS[t.a]) - power(TEAMS[t.b])) * 5)), l = (r() * T) | 0; t.s = r() < p ? [T, l] : [l, T]; } }
  if (score[0] <= score[1]) { n.done = true; return n; } if (n.round === 2) { n.done = n.won = true; return n; }
  const w = n.ties[n.round].map(t => (t.s[0] > t.s[1] ? t.a : t.b)); n.round++; for (let i = 0; i < w.length; i += 2) n.ties[n.round].push({ a: w[i], b: w[i + 1] }); return n;
}
