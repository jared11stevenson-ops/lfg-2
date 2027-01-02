// The book of people. Everybody he saves, fails, beats or walks past is written down with a name, a birth year and a reason.
// They get older while he is at home. Some of them come back, and say why.
import { year, years, words, Words } from './clock.js';
const F = 'Ilse Oda Bryn Hester Maren Tove Agnes Petra Linnet Ysolde Corin Dagny Edda Fenna Greta Hilde Imke Jorun Katla Lotte Merrin Nessa Orla Perpetua Runa Sefa Thea Una Vesna Wilhelmina Alma Birdie Cosima Dorrit Elspeth'.split(' '),
  M = 'Abel Anselm Bertil Caspar Dietmar Emrys Fenwick Garrick Halvard Ivo Jasper Konrad Leopold Mathis Nils Osric Piers Quill Ruben Silas Tobias Ulf Viktor Wendel Yorick Ambrose Barnaby Cuthbert Dunstan Ezra Felix Gideon Horace Isidor Jory'.split(' '),
  L = 'Ackerby Brandt Calloway Drum Eastlake Farrow Gantry Hallam Inkpen Jessop Kettle Lathe Marsh Nettle Oakum Pell Quay Rudder Saltash Tarn Underhill Vane-Holt Wick Yarrow Bellows Cinder Dray Ferris Gimlet Hob Keel Loom Mortar Needham Ormsby Pinchbeck Ratchet Slake Thimble Weir'.split(' ');
const pick = a => a[Math.random() * a.length | 0], hash = s => { let h = 7; for (const c of String(s)) h = h * 31 + c.charCodeAt(0) >>> 0; return h; };
export const freshBook = () => ({ folk: [], id: 1, tales: {}, past: [], cur: null, offers: [], sides: {}, home: {}, seen: {}, recent: [] });
export const PRO = { f: ['she', 'her', 'her'], m: ['he', 'him', 'his'], n: ['they', 'them', 'their'] };
export const age = (S, p) => year(S) - p.b, first = p => p.n.split(' ')[0], last = p => p.n.split(' ').pop(), alive = (S, p) => !p.gone && age(S, p) < p.end;
// w: how he knows them. saved, failed, beat, freed, asked, left, helped. how: what happened, as they would say it, starting "you ..."
export function meet(S, o = {}) {
  const B = S.bk, g = o.g || pick(['f', 'm', 'f', 'm', 'n']), a = o.age ?? 18 + (Math.random() * 40 | 0); let n = o.n; for (let i = 0; !n || i < 9 && B.folk.some(f => f.n === n); i++) n = `${pick(g === 'f' ? F : g === 'm' ? M : [...F, ...M])} ${o.last || pick(L)}`;
  const p = { id: o.id || B.id++, n, g, b: year(S) - a, d: o.d || 'grates', r: o.r || pick(['a baker', 'a roofer', 'a seamstress', 'a ferry hand', 'a clerk', 'a mender', 'a cook', 'a lamp boy once', 'a mason', 'a tram driver']), w: o.w || 'saved', how: o.how || '', y: year(S), i: S.issue, end: o.end || 68 + (Math.random() * 22 | 0) }; if (o.m) p.m = o.m; if (o.kin) p.kin = o.kin; B.folk.push(p);
  // The book keeps the ones with a story in them. Strangers he has not seen for a long life fall off the back of it.
  if (B.folk.length > 90) { const i = B.folk.findIndex(f => typeof f.id === 'number' && !f.hot && (f.u || !alive(S, f))); if (i >= 0) B.folk.splice(i, 1); } return p;
}
export function nameFor(S, g, l) { let n; for (let i = 0; !n || i < 9 && (S.bk.folk.some(f => f.n === n) || (S.rivals || []).some(r => r.n === n)); i++) n = `${pick(g === 'f' ? F : g === 'm' ? M : [...F, ...M])} ${l || pick(L)}`; return n; }
export const who = (S, id) => S.bk.folk.find(f => f.id === id);
export function modelOf(S, p) { if (p.m && (typeof p.m === 'string')) return p.m; const a = age(S, p), h = hash(p.n); if (p.w === 'beat' && p.fm && a < 62) return p.fm; if (p.g === 'f') return a < 32 ? 'civC' : a < 52 ? 'civB' : h % 3 ? 'aunt' : 'civA'; if (p.g === 'm') return a < 30 ? 'civC' : a < 52 ? ['watch', 'civB', 'dov'][h % 3] : ['civA', 'pawn', 'foreman'][h % 3]; return a < 40 ? 'civC' : ['glim', 'heron', 'civA'][h % 3]; }
export const TINTS = [[1, 1, 1, 1], [.86, .94, 1.08, 1], [1.1, .95, .8, 1], [.82, .9, .8, 1], [1.12, .84, .82, 1], [.78, .78, .9, 1], [1.08, 1.04, .9, 1]];
export function lookOf(S, p) { const h = hash(p.n); return { tint: TINTS[h % TINTS.length], title: p.n.toUpperCase(), size: 1 + ((h >> 4) % 9 - 4) * .012 }; }
// People he knows who could be in tonight's story. Each is used once every so often, and never twice running.
export function known(S, w, o = {}) { const y = year(S), ws = [].concat(w || []); return S.bk.folk.filter(f => (!ws.length || ws.includes(f.w)) && !f.hot && alive(S, f) && y - f.y >= (o.gap ?? 5) && y - f.y <= (o.max ?? 60) && (f.u || 0) < (o.uses ?? 2) && S.issue - (f.li || 0) > 4 && typeof f.id === 'number' && age(S, f) >= 16); }
// ---- Words ----
// {a} is a person's name, {a1} the first name, {a.age}, {a.they}, {a.them}, {a.their}, {a.ago}, {a.how}. {y} is the year, {n} his word for it.
export function tell(S, t, cast = {}) { if (t == null) return t; if (typeof t === 'function') t = t(S, cast); return String(t).replace(/\{(\w+)(?:\.(\w+))?\}/g, (m, k, f) => { let one = false; if (!(k in cast) && /1$/.test(k) && cast[k.slice(0, -1)]) { k = k.slice(0, -1); one = true; } const p = cast[k]; if (k === 'year') return words(year(S)); if (k === 'Year') return Words(year(S)); if (k === 'd' && typeof p === 'string') return p; if (p === undefined) return m; if (typeof p !== 'object') return String(p); const P = PRO[p.g] || PRO.n; switch (f) { case undefined: return one ? first(p) : p.n; case 'last': return last(p); case 'age': return words(Math.max(0, age(S, p))); case 'they': return P[0]; case 'They': return P[0][0].toUpperCase() + P[0].slice(1); case 'them': return P[1]; case 'their': return P[2]; case 'Their': return P[2][0].toUpperCase() + P[2].slice(1); case 'ago': return years(Math.max(1, year(S) - p.y)); case 'then': return words(Math.max(0, p.y)); case 'how': return p.how; case 'How': return p.how[0].toUpperCase() + p.how.slice(1); case 'r': return p.r; default: return p[f] ?? m; } }); }
// Who died while he was away, out of the ones he would have asked after.
export function passing(S) { const o = []; for (const p of S.bk.folk) if (!p.gone && age(S, p) >= p.end) { p.gone = 1; if ((p.u || 0) > 0 || typeof p.id === 'string' && !p.quiet) o.push(p); } return o; }
