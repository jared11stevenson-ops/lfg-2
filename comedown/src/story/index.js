// The book. Issue 01 is written. After that an issue is whatever he did in it; a few of them, the ones nobody gets to walk past,
// are about something that happens to everybody.
import { issue1 } from './issue1.js';
import { issue2 } from './issue2.js';
import { issue3 } from './issue3.js';
import { issue4 } from './issue4.js';
import { issue5 } from './issue5.js';
import { issue6 } from './issue6.js';
import { day, leave, tuesday, bringBack } from './home.js';
import { raid } from './raid.js';
import { there, severed, ink } from './there.js';
import { T30, T42, T55, T70, T85, T100 } from './turns.js';
import { truth, truthDue, offer, wayOpen, FIN } from './ending.js';
import { mine } from './mine.js';
import { first, firstDue } from './first.js';
const FIRST = { t: 'What the Box Weighed', k: 'scene', r: 'won', home: 1, line: 'He found out who wore it first.' };
import { close, story, titleOf, castOf, LAST, year, tell } from './book.js';
import { due, years, words, num, clock, dayName } from './clock.js';
function* two(D) { yield* there(D, { n: 2, silent: 1 }); yield* ink(D); }
function* porch(D) { yield* tuesday(D); D.G.world = D.G.world || {}; yield* leave(D, 12); }
// Where the written ones go.
const at = (I, n, pre = []) => ({ ...I, n, pre });
export const TURN = { 1: issue1, 4: at(issue2, 4), 7: at(issue3, 7), 12: at(issue4, 12, [porch, two]), 16: at(issue5, 16), 19: at(issue6, 19), 30: T30, 42: T42, 55: T55, 70: T70, 85: T85, 100: T100 };
export const ISSUES = Object.fromEntries(Object.entries(TURN));
export const issueTitle = (S, n) => TURN[n]?.title || (S.issue === n ? S.bk.cur?.lead && titleOf(S, S.bk.cur.lead) : S.bk.past.find(p => p.n === n)?.t) || '';
export const LOOPS = { n: 0, title: 'Between issues', scenes: [function* day_(D) { yield* day(D, D.G.save.issue || 2); }, function* there_(D) { yield* there(D, { n: 2 }); }, ...[0, 1, 2].map(i => function* raid_(D) { D.G.save.flags.sexton = true; yield* raid(D, i); })] };
// What the last page says. It is only ever what happened.
function closing(S, c, gone) {
  // "Title<tab>what came of it". Every line of it is something that happened.
  const L = [`Bellwether: ${dayName(S.h)}, ${clock(S.h)} Alter Earth: year ${words(year(S))}.`], HOW = { won: ['He got there, and it was enough.', 'It held. He checked twice.', 'They walked home on their own feet.', 'Nobody thanked him. Nobody was hurt, either.'], some: ['Most of it. He thinks about the rest.', 'He saved what he could carry.'], lost: ['Not the way he wanted.', 'He was there. It was not enough.'], wrong: ['He got it wrong. He knows he did.'], seen: ['He saw it, and he kept walking.'] }, how = d => { const H = HOW[d.r] || HOW.won; return H[[...d.t].reduce((a, x) => (a * 31 + x.charCodeAt(0)) >>> 0, 7) % H.length]; };
  if (c.way === 'now') L.push(`Straight back\t${S.ruin > 2 ? 'There is hardly anything left at home to go back to.' : 'He did not stop to take his shoes off.'}`); else if (c.way && S.steady >= 4) L.push(`Put straight\t${words(S.steady)[0].toUpperCase() + words(S.steady).slice(1)} things out of five, before he went.`);
  for (const d of c.done) L.push(`${d.t}\t${d.line || how(d)}`); for (const m of (c.mean || []).slice(-2)) { const [a, ...b] = m.split('. '); L.push(`${a}\t${b.join('. ')}`); }
  for (const [t, l] of gone.slice(0, 2)) L.push(`He never went to "${t}"\t${l}`); const wait = S.bk.offers.filter(x => x.ign === 2); if (wait.length) L.push(`"${titleOf(S, wait[0])}" will not wait much longer.`); if (S.flags.leon && !S.flags.shut && wayOpen(S)) L.push('SEXTON has all of it now. It is waiting to be asked.'); L.push(`End of Issue ${num(S.issue)}.`); return L;
}
function* freeIssue(D) {
  const { G } = D, S = G.save, B = S.bk, n = S.issue, c = B.cur ||= { done: [], stage: 'home', n, y: year(S) }; if (c.stage === 'home') { S.h = Math.max(S.h, due(n)); G.comic?.issue(n); G.ui.blackNow(true); yield* D.card(`Issue ${num(n)}`, `${dayName(S.h)}, ${clock(S.h)}`, 2.2); if (truthDue(S)) { G.comic?.begin({ t: '', d: 'Bellwether', cap: '', scene: 1, home: 1 }); yield* truth(D); G.comic?.end({}); yield* ink(D); c.done.push({ t: 'The Man in the Lot', k: 'scene', r: 'won', home: 1, line: 'He found out why it was him.' }); G.saveNow?.(); } else if (firstDue(S)) { G.comic?.begin({ t: '', d: 'Bellwether', cap: '', scene: 1, home: 1 }); yield* first(D); G.comic?.end({}); yield* ink(D); c.done.push({ ...FIRST }); G.saveNow?.(); } yield* day(D, n); c.stage = 'there'; c.y = year(S); G.saveNow?.(); }
  if (c.stage === 'there') { yield* there(D, { silent: c.done.some(d => !d.home) }); c.stage = 'out'; yield* severed(D); }
  const t = issueTitle(S, n) || 'Untitled', o = c.lead, gone = close(S); B.past.push({ n, t, y: year(S), k: o?.k, id: o?.id, tag: c.tags?.at(-1), m: c.done.map(d => d.t) }); const E = closing(S, c, gone); G.ui.blackNow(true); G.audio.mood = 'none'; G.audio.sting?.('page'); yield* D.issue(n, t, E); D.log.push(['issue', `${n}|${t}|${o?.k}:${o?.id}|${c.done.length}|${c.done.map(d => d.k + ':' + d.r).join(',')}`]); S.pages = []; B.cur = null; S.issue++; S.scene = 0; G.saveNow?.();
}
function* written(D, I) {
  const { G } = D, S = G.save, n = S.issue, c = S.bk.cur ||= { done: [], n, y: year(S), tags: [] }, L = [...(I.pre || []), ...I.scenes]; yield* bringBack(D); for (; S.scene < L.length;) { G.saveNow?.(); if (S.scene === 0) { S.pages = []; G.comic?.issue(n); G.ui.blackNow(true); yield* D.card(`Issue ${num(n)}`, I.title, 3); } const was = c.done.length, tx = D.log.length; G.comic?.begin({ t: '', d: '', cap: '', scene: 1 }); yield* L[S.scene](D); G.comic?.end({}); S.scene++; if (c.done.length === was && L[S.scene - 1] !== porch) c.done.push({ t: D.log.slice(tx).find(l => l[0] === 'mission')?.[1] || I.title, k: 'scene', r: 'won', main: 1 }); D.objective(null); G.modeTick = null; yield* ink(D); G.audio.cut(); }
  const E = typeof I.end === 'function' ? I.end(S) : I.end; G.ui.blackNow(true); G.audio.mood = 'sad'; yield* D.issue(n, I.title, E.map(t => /^End of Issue/.test(t) ? `End of Issue ${num(n)}.` : t)); D.log.push(['issue', `${n}|${I.title}|written|${c.done.length}|`]); S.bk.past.push({ n, t: I.title, y: year(S), k: 'turn', m: c.done.map(d => d.t) }); if (!S.done.includes(n)) S.done.push(n); S.pages = []; S.bk.cur = null; S.issue++; S.scene = 0; S.flags.between = false; G.saveNow?.();
}
// How a book can stop: S.flags.over. 'nobody' and 'eddie' are deaths, and ending.js sees to those the moment they happen.
function* finish(D) { const { G } = D, S = G.save; if (!S.flags.first && S.scene === 0) { G.comic?.issue(S.issue); G.comic?.begin({ t: '', d: 'Bellwether', cap: '', scene: 1, home: 1 }); yield* first(D); G.comic?.end({}); yield* ink(D); (S.bk.cur ||= { done: [], n: S.issue, y: year(S), tags: [] }).done.push({ ...FIRST }); S.flags.firstIn = S.issue; G.saveNow?.(); } yield* written(D, FIN); if (S.flags.end === 'mine') return yield* mine(D); S.flags.over = S.flags.end; G.saveNow?.(); return 'over'; }
export function* campaign(D) {
  const { G } = D, S = G.save; if (S.flags.mine) return yield* mine(D); if (S.flags.fin === S.issue) return yield* finish(D);
  for (; S.issue <= LAST;) { const I = TURN[S.issue], c = S.bk.cur; if (!c || (c.stage === 'home' && !c.done.length)) { G.mark?.(); if (wayOpen(S) && (!I || S.issue === LAST) && !D.noFin) { yield* offer(D); if (S.flags.fin === S.issue) { S.bk.cur = null; S.scene = 0; G.saveNow?.(); return yield* finish(D); } } } if (I) yield* written(D, I); else yield* freeIssue(D); }
  if (S.flags.end === 'stay') { S.flags.over = 'stay'; G.saveNow?.(); return 'over'; }
  for (; ;) { const open = wayOpen(S), c = yield* D.choose('The book is closed. It is still on the shelf.', [{ t: 'One more night over there', s: 'Nothing else has to happen', v: 1 }, ...(open ? [{ t: 'Finish it', s: 'Read it out, in front of the Assembly', v: 2 }] : []), { t: 'Put it down', v: 0 }]); if (!c) break; if (c === 2) { G.mark?.(); S.flags.fin = S.issue; S.scene = 0; S.bk.cur = null; return yield* finish(D); } S.bk.cur = { done: [], n: 101, tags: [] }; yield* there(D, { n: 3 }); yield* severed(D); S.bk.cur = null; G.saveNow?.(); }
  return 'end';
}
export function* once(D, n) { const S = D.G.save; D.G.trial = true; S.h = due(n); yield* written(D, TURN[n]); }
export { years };
