import { issue1 } from './issue1.js';
import { issue2 } from './issue2.js';
import { issue3 } from './issue3.js';
import { issue4 } from './issue4.js';
import { issue5 } from './issue5.js';
import { issue6 } from './issue6.js';
import { interval, day, patrol } from './loops.js';
import { raid } from './raid.js';
export const ISSUES = [issue1, issue2, issue3, issue4, issue5, issue6];
export const LOOPS = { n: 0, title: 'Between issues', scenes: [function* day_(D) { yield* day(D, D.G.save.issue || 2); }, function* patrol_(D) { yield* patrol(D, D.G.save.issue || 2); }, ...[0, 1, 2].map(i => function* raid_(D) { D.G.save.flags.sexton = true; yield* raid(D, i); })] };
export function* campaign(D) {
  const S = D.G.save; for (; ;) {
    const I = ISSUES[S.issue - 1]; if (!I) { yield* interval(D, 7); D.G.saveNow?.(); const c = yield* D.choose('The book stays open.', [{ t: 'Another few hours', v: 1 }, { t: 'Put it down', v: 0 }]); if (c) continue; break; } if (S.flags.between) { yield* interval(D, S.issue); S.flags.between = false; D.G.saveNow?.(); }
    for (; S.scene < I.scenes.length;) { D.G.saveNow?.(); if (S.scene === 0) { S.pages = []; D.G.ui.blackNow(true); yield* D.card(`Issue 0${I.n}`, I.title, 3); } yield* I.scenes[S.scene](D); S.scene++; D.G.ui.objective(null); D.G.modeTick = null; }
    const E = typeof I.end === 'function' ? I.end(S) : I.end; D.G.ui.blackNow(true); D.G.audio.mood = 'sad'; yield* D.page(`Issue 0${I.n}`, I.title, E, { btn: S.issue < ISSUES.length ? 'Turn the page' : 'Close the book' }); if (!S.done.includes(I.n)) S.done.push(I.n); S.issue++; S.scene = 0; S.flags.between = true; D.G.saveNow?.();
  } return 'end';
}
