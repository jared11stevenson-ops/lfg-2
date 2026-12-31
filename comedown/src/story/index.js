import { issue1 } from './issue1.js';
export const ISSUES = [issue1];
let interval = null; export const setInterval_ = f => interval = f;
export function* campaign(D) {
  const S = D.G.save; for (; ;) {
    const I = ISSUES[S.issue - 1]; if (!I) break; if (S.flags.between && interval) { yield* interval(D, S.issue); S.flags.between = false; D.G.saveNow?.(); }
    for (; S.scene < I.scenes.length;) { D.G.saveNow?.(); if (S.scene === 0) { S.pages = []; D.G.ui.blackNow(true); yield* D.card(`Issue 0${I.n}`, I.title, 3); } yield* I.scenes[S.scene](D); S.scene++; D.G.ui.objective(null); D.G.modeTick = null; }
    const E = typeof I.end === 'function' ? I.end(S) : I.end; D.G.ui.blackNow(true); D.G.audio.mood = 'sad'; yield* D.page(`Issue 0${I.n}`, I.title, E, { btn: S.issue < ISSUES.length ? 'Turn the page' : 'Close the book' }); if (!S.done.includes(I.n)) S.done.push(I.n); S.issue++; S.scene = 0; S.flags.between = true; D.G.saveNow?.();
  } return 'end';
}
