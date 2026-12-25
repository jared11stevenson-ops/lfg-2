// Club career. Seven league games, a semi-final and a final each season; train, sign and
// pick your seven in between. Everything here is plain JSON and free of side effects.
import { TEAMS, TRAITS, FIRST, LAST, SKIN, HAIR, makeLook, roster } from './sim/teams.js';
import { makeRng, clamp } from './util.js';

export const SKILLS = [['speed', 'Speed'], ['throwing', 'Throwing'], ['catching', 'Catching'], ['jump', 'Jump'], ['defense', 'Defence'], ['stamina', 'Stamina']];
export const overall = p => Math.round((p.speed * 1.2 + p.throwing * 1.2 + p.catching + p.jump * .7 + p.defense * 1.1 + p.stamina * .8) / 6 * 100);
export const price = p => Math.round((40 + Math.pow(Math.max(0, overall(p) - 58), 1.75) * 1.5 + (p.trait ? 60 : 0)) / 10) * 10;
const LEAGUE = 7;

function makePlayer(r, id, lo, hi, used) {
  const fem = r.chance(.5), handler = r.chance(.45), v = up => clamp(r.range(lo, hi) + up, .3, .98); let num; do num = 1 + ((r() * 98) | 0); while (used.has(num)); used.add(num);
  return { id, name: r.pick(FIRST), last: r.pick(LAST), num, star: false, handler, fem, trait: r.chance(.22) ? r.pick(Object.keys(TRAITS)) : null, speed: v(handler ? -.05 : .04), throwing: v(handler ? .07 : -.05), catching: v(.05), jump: v(0), defense: v(0), stamina: v(.05),
    look: makeLook(r, fem, { skin: r.pick(SKIN), hair: r.pick(HAIR), height: (fem ? .955 : 1.02) + r.range(-.05, .06), band: r.chance(.3), sleeve: r.chance(.2), glove: false }) };
}
export function create({ name = 'Harbour', kit = 0 } = {}, seed = (Math.random() * 1e6) | 0) {
  const r = makeRng(seed), used = new Set(), squad = Array.from({ length: 9 }, (_, i) => makePlayer(r, i + 1, .60, .76, used)); squad.sort((a, b) => b.handler - a.handler || b.throwing - a.throwing); squad[0].trait ||= 'surgeon'; squad[0].star = true;
  const c = { v: 1, seed, name: name.trim().slice(0, 14) || 'Harbour', kit, season: 1, week: 0, coins: 150, points: 3, nextId: 10, squad, market: [], table: {}, fixtures: [], stage: 'league', last: null, titles: 0, history: [] }; return newSeason(c, r);
}
const rivals = c => TEAMS.map((_, i) => i).filter(i => i !== c.kit);
function newSeason(c, r) { const f = rivals(c); for (let i = f.length - 1; i > 0; i--) { const j = (r() * (i + 1)) | 0;[f[i], f[j]] = [f[j], f[i]]; } const top = f.indexOf(7); if (top >= 0 && top < 4) [f[top], f[LEAGUE - 1]] = [f[LEAGUE - 1], f[top]]; c.fixtures = f; c.table = { me: [0, 0, 0] }; for (const i of f) c.table[i] = [0, 0, 0]; c.week = 0; c.stage = 'league'; scout(c, r); return c; }
function scout(c, r) { const used = new Set(c.squad.map(p => p.num)), up = Math.min(.16, (c.season - 1) * .05 + c.week * .008); c.market = Array.from({ length: 4 }, () => makePlayer(r, c.nextId++, .64 + up, .84 + up, used)); }

/** The club as the match engine wants it. */
export const team = c => { const t = TEAMS[c.kit], s = c.squad.slice(0, 7), av = k => s.reduce((a, p) => a + p[k], 0) / 7; return { ...t, id: 'career', city: 'Your club', name: c.name, abbr: c.name.replace(/[^a-z]/gi, '').slice(0, 3).toUpperCase() || 'YOU', style: 'Your club', speed: av('speed'), throwing: av('throwing'), defense: av('defense'), squad: s.map((p, i) => ({ ...p, handler: i < 3 })) }; };
const boost = (t, k) => ({ ...t, squad: roster(t).map(p => ({ ...p, ...Object.fromEntries(SKILLS.map(([s]) => [s, clamp(p[s] + k, .3, .98)])) })) });
const power = t => t.speed + t.throwing + t.defense;
export const standings = c => Object.entries(c.table).map(([k, [w, l, d]]) => ({ k, me: k === 'me', name: k === 'me' ? c.name : TEAMS[k].name, w, l, d })).sort((a, b) => b.w - a.w || b.d - a.d || (b.me - a.me));
/** Who, where and how hard: the next match on the calendar. */
export function next(c) {
  const st = c.stage, opp = st === 'league' ? c.fixtures[c.week] : c.tie, r = makeRng(c.seed + c.season * 101 + c.week * 17 + (st === 'final' ? 7 : 0)), rank = power(TEAMS[opp]) - 2.25, lvl = c.season + (st === 'league' ? (rank > .12 ? 1 : 0) : 1), venue = st === 'league' ? r.pick(['park', 'campus', 'beach', 'stadium', 'campus']) : 'stadium', time = st === 'final' ? 'night' : r.pick(['day', 'golden', 'day', 'night', venue === 'beach' ? 'day' : 'rain']);
  return { opp, stage: st, name: st === 'league' ? `League, game ${c.week + 1} of ${LEAGUE}` : st === 'semi' ? 'Semi-final' : 'Final', difficulty: lvl <= 1 ? 'rookie' : lvl <= 3 ? 'club' : 'elite', target: st === 'league' ? 3 : 5, venue, time, wind: r.pick(['calm', 'light', 'light', 'strong']), teams: [team(c), boost(TEAMS[opp], Math.min(.12, (c.season - 1) * .035))] };
}
/** Fold a finished match [mine, theirs] back into the career. Returns a new state with `last` describing what changed. */
export function record(c0, score, spirit = 10) {
  const c = structuredClone(c0), r = makeRng(c.seed + c.season * 211 + c.week * 37 + score[0] * 5 + score[1] + (c.stage === 'final' ? 3 : 0)), n = next(c), won = score[0] > score[1], fair = Math.max(0, spirit - 10) * 6, coins = 40 + score[0] * 8 + (won ? 60 : 0) + fair + (c.stage === 'final' && won ? 250 : 0), pts = won ? 3 : 2;
  c.coins += coins; c.points += pts; c.last = { won, score, opp: n.opp, stage: c.stage, coins, points: pts, fair, spirit };
  if (c.stage === 'league') {
    const T = c.table, add = (k, w, d) => { T[k][w ? 0 : 1]++; T[k][2] += d; }, d = score[0] - score[1]; add('me', won, d); add(n.opp, !won, -d);
    const rest = c.fixtures.filter(i => i !== n.opp); for (let i = rest.length - 1; i > 0; i--) { const j = (r() * (i + 1)) | 0;[rest[i], rest[j]] = [rest[j], rest[i]]; } for (let i = 0; i + 1 < rest.length; i += 2) { const [a, b] = [rest[i], rest[i + 1]], p = 1 / (1 + Math.exp(-(power(TEAMS[a]) - power(TEAMS[b])) * 4)), aw = r() < p, m = 1 + ((r() * 3) | 0); add(a, aw, aw ? m : -m); add(b, !aw, aw ? -m : m); }
    c.week++; if (c.week >= LEAGUE) { const s = standings(c), pos = s.findIndex(q => q.me); if (pos < 4) { c.stage = 'semi'; c.tie = +s[3 - pos].k; c.other = s.filter((_, i) => i < 4 && i !== pos && i !== 3 - pos).map(q => +q.k); } else endSeason(c, r, `Finished ${pos + 1}th`); }
  } else if (c.stage === 'semi') { if (won) { c.stage = 'final'; const [a, b] = c.other; c.tie = r() < 1 / (1 + Math.exp(-(power(TEAMS[a]) - power(TEAMS[b])) * 4)) ? a : b; } else endSeason(c, r, 'Lost the semi-final'); }
  else { if (won) c.titles++; endSeason(c, r, won ? 'Champions' : 'Runners-up'); }
  if (c.stage === 'league' && c.week > 0) scout(c, r); return c;
}
function endSeason(c, r, how) { c.history.push({ season: c.season, how }); c.last.season = how; c.season++; c.points += 3; for (const p of c.squad) for (const [k] of SKILLS) p[k] = clamp(p[k] + r.range(0, .012), .3, .98); newSeason(c, r); }
export const canTrain = (c, p, k) => c.points > 0 && p[k] < .98;
export function train(c0, id, k) { const c = structuredClone(c0), p = c.squad.find(q => q.id === id); if (!p || !canTrain(c, p, k)) return c0; p[k] = Math.min(.98, p[k] + .04); c.points--; return c; }
export function sign(c0, id) { const c = structuredClone(c0), i = c.market.findIndex(q => q.id === id), p = c.market[i]; if (!p || c.coins < price(p) || c.squad.length >= 12) return c0; c.coins -= price(p); c.market.splice(i, 1); while (c.squad.some(q => q.num === p.num)) p.num = p.num % 98 + 1; c.squad.push(p); return c; }
export function release(c0, id) { if (c0.squad.length <= 7) return c0; const c = structuredClone(c0), i = c.squad.findIndex(q => q.id === id); if (i < 0) return c0; c.coins += Math.round(price(c.squad[i]) * .4 / 10) * 10; c.squad.splice(i, 1); return c; }
export function swap(c0, a, b) { const c = structuredClone(c0), s = c.squad;[s[a], s[b]] = [s[b], s[a]]; return c; }
