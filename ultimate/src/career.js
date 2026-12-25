// Club career. Seven league games, a semi-final and a final each season. Between matches you set the
// week's work, take a sponsor's goal, train, sign, rest tired legs and build up the ground.
// Everything here is plain JSON and free of side effects.
import { TEAMS, TRAITS, FIRST, LAST, SKIN, HAIR, makeLook, roster } from './sim/teams.js';
import { makeRng, clamp } from './util.js';

export const SKILLS = [['speed', 'Speed'], ['throwing', 'Throwing'], ['catching', 'Catching'], ['jump', 'Jump'], ['defense', 'Defence'], ['stamina', 'Stamina']];
export const MAX_SQUAD = 12, LEAGUE = 7;
/** What the squad does between matches. */
export const PLANS = {
  throws: { name: 'Throwing', note: 'Better passes and hands', up: ['throwing', 'catching'], fit: 0 },
  legs: { name: 'Sprints', note: 'Faster, but tiring', up: ['speed', 'jump'], fit: -.05 },
  lock: { name: 'Defence', note: 'Tighter marking', up: ['defense', 'stamina'], fit: -.02 },
  rest: { name: 'Recovery', note: 'Fresh legs, no gains', up: [], fit: .16 },
};
/** The ground. Three levels each. */
export const BUILDS = {
  gym: { name: 'Gym', note: ['Bigger gains from training', '+20% training', '+40% training', '+60% training'] },
  pitch: { name: 'Practice pitch', note: ['Extra training points each week', '+1 point a week', '+2 points a week', '+3 points a week'] },
  physio: { name: 'Physio', note: ['Quicker recovery, fewer injuries', 'Legs recover faster', 'Injuries halved', 'Injuries are rare'] },
  scout: { name: 'Scouts', note: ['Better free agents', 'Sharper eyes', 'Six names a week', 'The best in the league'] },
  stand: { name: 'Stand', note: ['More coins from every match', '+25 a match', '+50 a match', '+75 a match'] },
};
export const COST = [140, 300, 560];
const isObj = o => o && typeof o === 'object';

export const overall = p => Math.round((p.speed * 1.2 + p.throwing * 1.2 + p.catching + p.jump * .7 + p.defense * 1.1 + p.stamina * .8) / 6 * 100);
export const potential = p => Math.max(overall(p), Math.round((p.pot ?? .9) * 100));
export const price = p => Math.round((40 + Math.pow(Math.max(0, overall(p) - 58), 1.75) * 1.5 + (p.trait ? 60 : 0) + Math.max(0, potential(p) - overall(p)) * (p.age && p.age < 24 ? 5 : 1.5)) * (p.age > 31 ? .7 : 1) / 10) * 10;
/** Half of anyone's sharpness is in the legs: tired or flat players bring less of their game. */
export const edge = p => clamp(.90 + (p.fit ?? 1) * .10 + (p.form ?? 0) * .006, .85, 1.02);

function makePlayer(r, id, lo, hi, used, age) {
  const fem = r.chance(.5), handler = r.chance(.45), v = up => clamp(r.range(lo, hi) + up, .3, .98); let num; do num = 1 + ((r() * 98) | 0); while (used.has(num)); used.add(num);
  let last; for (let i = 0; i < 9; i++) { last = r.pick(LAST); if (!used.has(last)) break; } used.add(last);
  const p = { id, name: r.pick(FIRST), last, num, star: false, handler, fem, trait: r.chance(.22) ? r.pick(Object.keys(TRAITS)) : null, speed: v(handler ? -.05 : .04), throwing: v(handler ? .07 : -.05), catching: v(.05), jump: v(0), defense: v(0), stamina: v(.05),
    look: makeLook(r, fem, { skin: r.pick(SKIN), hair: r.pick(HAIR), height: (fem ? .955 : 1.02) + r.range(-.05, .06), band: r.chance(.3), sleeve: r.chance(.2), glove: false }) };
  return flesh(p, r, age);
}
/** Age, ceiling, legs and mood. Also brings players from older saves up to date. */
function flesh(p, r, age) { p.age ??= age ?? 19 + ((r() * 13) | 0); p.pot ??= clamp(overall(p) / 100 + (p.age < 23 ? r.range(.10, .24) : p.age < 28 ? r.range(.05, .16) : r.range(.01, .07)), .5, .97); p.fit ??= 1; p.form ??= 0; p.out ??= 0; p.st ??= { n: 0, g: 0, a: 0, b: 0 }; p.all ??= { n: 0, g: 0, a: 0, b: 0 }; return p; }

export function create({ name = 'Harbour', kit = 0 } = {}, seed = (Math.random() * 1e6) | 0) {
  const r = makeRng(seed), used = new Set(), squad = Array.from({ length: 9 }, (_, i) => makePlayer(r, i + 1, .60, .76, used)); squad.sort((a, b) => b.handler - a.handler || b.throwing - a.throwing); squad[0].trait ||= 'surgeon'; squad[0].star = true;
  const c = { v: 2, seed, name: name.trim().slice(0, 14) || 'Harbour', kit, season: 1, week: 0, coins: 180, points: 3, nextId: 10, squad, market: [], table: {}, fixtures: [], stage: 'league', last: null, titles: 0, history: [], build: { gym: 0, pitch: 0, physio: 0, scout: 0, stand: 0 }, plan: 'throws', goal: 0, fans: 120, road: [], news: [], cabinet: [] };
  newSeason(c, r); say(c, 'career', `Welcome to ${c.name}. The top four reach the semi-finals.`); return c;
}
/** Bring a save from the first version of career mode along. */
export function migrate(c0) {
  if (!isObj(c0) || !Array.isArray(c0.squad) || c0.v === 2) return c0; const c = structuredClone(c0), r = makeRng((c.seed || 1) + 99); c.v = 2; for (const p of [...c.squad, ...c.market]) flesh(p, r);
  c.build = { gym: 0, pitch: 0, physio: 0, scout: 0, stand: 0 }; c.plan = 'throws'; c.goal = 0; c.fans = 120 + (c.season - 1) * 200 + c.titles * 300; c.road = []; c.news = []; c.cabinet = (c.history || []).filter(h => /Champions/.test(h.how)).map(h => ({ season: h.season, kind: 'title' })); say(c, 'gym', 'New this week: build up the ground, set the week’s work and take a sponsor’s goal.'); return c;
}
const say = (c, icon, text) => { c.news.unshift({ icon, text }); c.news.length = Math.min(c.news.length, 6); };
const rivals = c => TEAMS.map((_, i) => i).filter(i => i !== c.kit);
function newSeason(c, r) { const f = rivals(c); for (let i = f.length - 1; i > 0; i--) { const j = (r() * (i + 1)) | 0;[f[i], f[j]] = [f[j], f[i]]; } const top = f.indexOf(7); if (top >= 0 && top < 4) [f[top], f[LEAGUE - 1]] = [f[LEAGUE - 1], f[top]]; c.fixtures = f; c.table = { me: [0, 0, 0] }; for (const i of f) c.table[i] = [0, 0, 0]; c.week = 0; c.stage = 'league'; c.road = []; c.goal = 0; scout(c, r); return c; }
function scout(c, r) {
  const used = new Set(c.squad.flatMap(p => [p.num, p.last])), S = c.build?.scout || 0, up = Math.min(.16, (c.season - 1) * .05 + c.week * .008) + S * .018; c.market = Array.from({ length: S > 1 ? 6 : 4 }, () => makePlayer(r, c.nextId++, .62 + up, .82 + up, used));
  const y = c.market[c.market.length - 1]; y.age = 18 + ((r() * 3) | 0); for (const [k] of SKILLS) y[k] = clamp(y[k] - .08, .3, .98); y.pot = clamp(r.range(.82, .95), overall(y) / 100, .97); // always one for the future
}

/** The club as the match engine wants it. */
export const team = c => {
  const t = TEAMS[c.kit], s = c.squad.slice(0, 7), av = k => s.reduce((a, p) => a + p[k], 0) / 7; return { ...t, id: 'career', city: 'Your club', name: c.name, abbr: c.name.replace(/[^a-z]/gi, '').slice(0, 3).toUpperCase() || 'YOU', style: 'Your club', speed: av('speed'), throwing: av('throwing'), defense: av('defense'), squad: s.map((p, i) => ({ ...p, handler: i < 3, ...Object.fromEntries(SKILLS.map(([k]) => [k, clamp(p[k] * edge(p), .3, 1)])) })) };
};
const boost = (t, k) => ({ ...t, squad: roster(t).map(p => ({ ...p, ...Object.fromEntries(SKILLS.map(([s]) => [s, clamp(p[s] + k, .3, .98)])) })) });
const power = t => t.speed + t.throwing + t.defense;
export const standings = c => Object.entries(c.table).map(([k, [w, l, d]]) => ({ k, me: k === 'me', name: k === 'me' ? c.name : TEAMS[k].name, w, l, d })).sort((a, b) => b.w - a.w || b.d - a.d || (b.me - a.me));
/** Who, where and how hard: the next match on the calendar. */
export function next(c) {
  const st = c.stage, opp = st === 'league' ? c.fixtures[c.week] : c.tie, r = makeRng(c.seed + c.season * 101 + c.week * 17 + (st === 'final' ? 7 : 0)), rank = power(TEAMS[opp]) - 2.25, lvl = c.season + (st === 'league' ? (rank > .12 ? 1 : 0) : 1), venue = st === 'league' ? r.pick(['park', 'campus', 'beach', 'stadium', 'campus']) : 'stadium', time = st === 'final' ? 'night' : r.pick(['day', 'golden', 'day', 'night', venue === 'beach' ? 'day' : 'rain']);
  return { opp, stage: st, name: st === 'league' ? `League, game ${c.week + 1} of ${LEAGUE}` : st === 'semi' ? 'Semi-final' : 'Final', difficulty: lvl <= 1 ? 'rookie' : lvl <= 3 ? 'club' : 'elite', target: st === 'league' ? 3 : 5, venue, time, wind: r.pick(['calm', 'light', 'light', 'strong']), teams: [team(c), boost(TEAMS[opp], Math.min(.12, (c.season - 1) * .035))] };
}

// ------------------------------------------------------------------ sponsors
const GOALS = [
  { k: 'margin', icon: 'goal', pay: 90, text: () => 'Win by two or more', ok: s => s.won && s.score[0] - s.score[1] >= 2 },
  { k: 'tight', icon: 'defense', pay: 100, text: () => 'Concede one at most', ok: s => s.score[1] <= 1 },
  { k: 'blocks', icon: 'block', pay: 80, text: () => 'Make three blocks', ok: s => s.blocks >= 3 },
  { k: 'fair', icon: 'heart', pay: 80, text: () => 'Finish on 12 for spirit', ok: s => s.spirit >= 12 },
  { k: 'long', icon: 'cannon', pay: 90, text: () => 'Score from 20 metres', ok: s => s.long >= 20 },
  { k: 'who', icon: 'star', pay: 80, text: (c, g) => `${c.squad.find(p => p.id === g.id)?.last ?? 'Your star'} scores`, ok: (s, g) => (s.by?.[g.id]?.g || 0) > 0 },
];
/** Three sponsor goals for the next match; one of them is yours. */
export function goals(c) {
  const r = makeRng(c.seed * 3 + c.season * 71 + c.week * 13 + (c.stage === 'final' ? 5 : c.stage === 'semi' ? 3 : 0)); for (let i = 0; i < 4; i++) r(); const pool = [...GOALS], out = [], cut = c.squad.slice(3, 7);
  for (let i = 0; i < 3; i++) { const g = pool.splice((r() * pool.length) | 0, 1)[0], id = g.k === 'who' ? cut[(r() * cut.length) | 0]?.id : 0, q = { k: g.k, icon: g.icon, pay: g.pay + (c.season - 1) * 20, id }; q.text = g.text(c, q); out.push(q); } return out;
}
export const pickGoal = (c, i) => ({ ...c, goal: i });
export const setPlan = (c, k) => (PLANS[k] ? { ...c, plan: k } : c);

/**
 * Fold a finished match [mine, theirs] back into the career. `sum` is { by: { playerId: { g, a, b } }, long }.
 * Returns a new state with `last` describing what changed.
 */
export function record(c0, score, spirit = 10, sum = {}) {
  const c = structuredClone(migrate(c0)), r = makeRng(c.seed + c.season * 211 + c.week * 37 + score[0] * 5 + score[1] + (c.stage === 'final' ? 3 : 0)), n = next(c), won = score[0] > score[1], by = sum.by || {}, blocks = Object.values(by).reduce((a, s) => a + (s.b || 0), 0), B = c.build;
  const g = goals(c)[c.goal] || goals(c)[0], hit = !!GOALS.find(q => q.k === g.k).ok({ won, score, spirit, by, blocks, long: sum.long || 0 }, g), fair = Math.max(0, spirit - 10) * 6, gate = Math.round(c.fans * .05) + B.stand * 25, coins = 40 + score[0] * 8 + (won ? 60 : 0) + fair + gate + (hit ? g.pay : 0) + (c.stage === 'final' && won ? 250 : 0), pts = (won ? 3 : 2) + B.pitch;
  const was = c.fans; c.fans = Math.max(60, Math.round(c.fans * (won ? 1.05 : .99) + (won ? 25 : 0) + (spirit - 10) * 4 + score[0] * 3)); c.coins += coins; c.points += pts; c.last = { won, score, opp: n.opp, stage: c.stage, coins, points: pts, fair, gate, spirit, goal: { ...g, hit }, fans: c.fans - was, ups: [] };
  c.road.push({ opp: n.opp, won, score, stage: c.stage }); c.news = []; week(c, r, by);
  say(c, hit ? 'coin' : 'goal', hit ? `Sponsor goal met: ${g.text.toLowerCase()}. ${g.pay} coins.` : `Sponsor goal missed: ${g.text.toLowerCase()}.`);
  if (c.stage === 'league') {
    const T = c.table, add = (k, w, d) => { T[k][w ? 0 : 1]++; T[k][2] += d; }, d = score[0] - score[1]; add('me', won, d); add(n.opp, !won, -d);
    const rest = c.fixtures.filter(i => i !== n.opp); for (let i = rest.length - 1; i > 0; i--) { const j = (r() * (i + 1)) | 0;[rest[i], rest[j]] = [rest[j], rest[i]]; } for (let i = 0; i + 1 < rest.length; i += 2) { const [a, b] = [rest[i], rest[i + 1]], p = 1 / (1 + Math.exp(-(power(TEAMS[a]) - power(TEAMS[b])) * 4)), aw = r() < p, m = 1 + ((r() * 3) | 0); add(a, aw, aw ? m : -m); add(b, !aw, aw ? -m : m); }
    c.week++; c.goal = 0; if (c.week >= LEAGUE) { const s = standings(c), pos = s.findIndex(q => q.me); if (pos < 4) { c.stage = 'semi'; c.tie = +s[3 - pos].k; c.other = s.filter((_, i) => i < 4 && i !== pos && i !== 3 - pos).map(q => +q.k); say(c, 'cup', `Finished ${ord(pos + 1)}. A semi-final against ${TEAMS[c.tie].name}.`); } else endSeason(c, r, `Finished ${ord(pos + 1)}`); }
  } else if (c.stage === 'semi') { if (won) { c.stage = 'final'; c.goal = 0; const [a, b] = c.other; c.tie = r() < 1 / (1 + Math.exp(-(power(TEAMS[a]) - power(TEAMS[b])) * 4)) ? a : b; say(c, 'cup', `Into the final against ${TEAMS[c.tie].name}.`); } else endSeason(c, r, 'Lost the semi-final'); }
  else { if (won) { c.titles++; c.cabinet.push({ season: c.season, kind: 'title' }); } endSeason(c, r, won ? 'Champions' : 'Runners-up'); }
  if (c.stage === 'league' && c.week > 0) scout(c, r); return c;
}
const ord = n => n + (['th', 'st', 'nd', 'rd'][n] || 'th');

/** Legs, moods, knocks and the week's practice. */
function week(c, r, by) {
  const plan = PLANS[c.plan] || PLANS.throws, B = c.build, gain = .006 * (1 + B.gym * .2);
  c.squad.forEach((p, i) => {
    flesh(p, r); const s = by[p.id] || {}, played = i < 7 && !p.out; if (p.out) { p.out--; if (!p.out) say(c, 'physio', `${p.last} is fit again.`); }
    if (played) { p.fit -= .19 - p.stamina * .08; for (const t of [p.st, p.all]) { t.n++; t.g += s.g || 0; t.a += s.a || 0; t.b += s.b || 0; } const v = (s.g || 0) + (s.a || 0) + (s.b || 0) - (s.t || 0) * .7; p.form = clamp(p.form * .6 + (v >= 2 ? 1.2 : v >= 1 ? .5 : -.4) + (c.last.won ? .3 : -.3), -3, 3); } else { p.fit += .22; p.form *= .7; }
    p.fit = clamp(p.fit + .11 + B.physio * .025 + plan.fit, .15, 1); if (!p.out) for (const k of plan.up) p[k] = Math.max(p[k], Math.min(p[k] + gain * (p.age < 23 ? 1.7 : p.age > 30 ? .5 : 1), .98, p.pot + .06));
  });
  const risk = [.10, .08, .04, .015][B.physio], hurt = c.squad.filter(p => p.out).length; if (hurt < c.squad.length - 7) for (const p of c.squad.slice(0, 7)) if (!p.out && r.chance(risk * (p.fit < .45 ? 1.6 : p.fit < .7 ? .6 : .2))) { p.out = 1 + ((r() * 2) | 0); say(c, 'physio', `${p.last} picked up a knock and misses ${p.out === 1 ? 'a match' : 'two matches'}.`); break; }
  c.last.ups = plan.up; benchHurt(c); const hot = [...c.squad].sort((a, b) => b.form - a.form)[0]; if (hot.form > 1.6) say(c, 'fire', `${hot.last} is on fire. Everything sticks.`);
}
/** Anyone injured gives up a starting place to the best healthy substitute. */
function benchHurt(c) { for (let i = 0; i < 7; i++) if (c.squad[i].out) { let b = -1; for (let j = 7; j < c.squad.length; j++) if (!c.squad[j].out && (b < 0 || overall(c.squad[j]) * edge(c.squad[j]) > overall(c.squad[b]) * edge(c.squad[b]))) b = j; if (b > 0) [c.squad[i], c.squad[b]] = [c.squad[b], c.squad[i]]; } }

function endSeason(c, r, how) {
  c.history.push({ season: c.season, how }); c.last.season = how; const best = [...c.squad].sort((a, b) => (b.st.g + b.st.a + b.st.b) - (a.st.g + a.st.a + a.st.b))[0]; c.last.mvp = { id: best.id, last: best.last, ...best.st }; if (c.table.me[1] === 0 && c.table.me[0] === LEAGUE) c.cabinet.push({ season: c.season, kind: 'unbeaten' }); if (/Runners/.test(how)) c.cabinet.push({ season: c.season, kind: 'runner' });
  c.season++; c.points += 3; const gone = [];
  for (const p of c.squad) { p.age++; p.fit = 1; p.out = 0; p.st = { n: 0, g: 0, a: 0, b: 0 }; for (const [k] of SKILLS) p[k] = clamp(p[k] + (p.age > 31 ? r.range(-.022, .002) : p.age < 24 ? r.range(.004, .024) : r.range(0, .012)), .3, .98); }
  for (const p of [...c.squad]) if (p.age > 35 && c.squad.length > 7 && !p.star) { c.squad.splice(c.squad.indexOf(p), 1); gone.push(p.last); }
  newSeason(c, r); if (gone.length) say(c, 'career', `${gone.join(' and ')} retired. Thank you for everything.`); say(c, 'star', `Player of the season: ${best.name} ${best.last}.`); say(c, /Champ/.test(how) ? 'cup' : 'calendar', `${how}. Season ${c.season} starts now.`);
}

// ------------------------------------------------------------------ between matches
export const trainCost = (p, k) => (p[k] > .86 ? 2 : 1);
export const canTrain = (c, p, k) => c.points >= trainCost(p, k) && p[k] < Math.min(.98, (p.pot ?? .9) + .08);
export function train(c0, id, k) { const c = structuredClone(c0), p = c.squad.find(q => q.id === id); if (!p || !canTrain(c, p, k)) return c0; c.points -= trainCost(p, k); p[k] = Math.min(.98, p[k] + .034 * (1 + (c.build?.gym || 0) * .2)); return c; }
export function sign(c0, id) { const c = structuredClone(c0), i = c.market.findIndex(q => q.id === id), p = c.market[i]; if (!p || c.coins < price(p) || c.squad.length >= MAX_SQUAD) return c0; c.coins -= price(p); c.market.splice(i, 1); while (c.squad.some(q => q.num === p.num)) p.num = p.num % 98 + 1; c.squad.push(p); return c; }
export const refund = p => Math.round(price(p) * .4 / 10) * 10;
export function release(c0, id) { if (c0.squad.length <= 7) return c0; const c = structuredClone(c0), i = c.squad.findIndex(q => q.id === id); if (i < 0 || c.squad.filter(p => !p.out && p.id !== id).length < 7) return c0; c.coins += refund(c.squad[i]); c.squad.splice(i, 1); benchHurt(c); return c; }
export function swap(c0, a, b) { const c = structuredClone(c0), s = c.squad; if ((a < 7 && s[b].out) || (b < 7 && s[a].out)) return c0; [s[a], s[b]] = [s[b], s[a]]; return c; }
/** Freshest strong seven: best throwers handle, the rest cut. */
export function autoPick(c0) { const c = structuredClone(c0), v = p => (p.out ? -999 : 0) + overall(p) * edge(p) + (p.fit < .4 ? -8 : 0), s = [...c.squad].sort((a, b) => v(b) - v(a)), top = s.slice(0, 7).sort((a, b) => b.throwing - a.throwing), h = top.slice(0, 3), rest = top.slice(3); c.squad = [...h, ...rest, ...s.slice(7)]; return c; }
export const canBuild = (c, k) => c.build[k] < 3 && c.coins >= COST[c.build[k]];
export function build(c0, k) { if (!BUILDS[k] || !canBuild(c0, k)) return c0; const c = structuredClone(c0); c.coins -= COST[c.build[k]]; c.build[k]++; return c; }
