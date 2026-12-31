// Plays scenes with the bot at many times real speed. ?test=1&issue=1&scene=0&pick=0|last|rand
import { Bot } from './bot.js';
import { LOOPS } from '../src/story/index.js';
const issueOf = (I, q) => q.get('issue') === '0' ? LOOPS : I[+(q.get('issue') || 1) - 1];
export async function runTest({ G, D, ISSUES }, q) {
  G.nodraw = true; const I = issueOf(ISSUES, q), bot = new Bot(G, { pick: q.get('pick') === null ? 0 : isNaN(q.get('pick')) ? q.get('pick') : +q.get('pick') }), one = q.get('scene'), scenes = one === null ? I.scenes : one.split(',').map(i => I.scenes[+i]); const res = window.res = []; if (q.get('save')) Object.assign(G.save, JSON.parse(q.get('save'))); const lim = +(q.get('lim') || 900); G.save.issue = I.n || +(q.get('next') || 2);
  for (const s of scenes) { let done = false, t = 0; const w0 = performance.now(); D.run(s(D), () => done = true); let n = 0, wait = 0; while (!done && !window.err && t < lim) { const load = G.loading || D.w?.pend || !G.player; if (load) { await new Promise(r => setTimeout(r, 4)); D.tick(.016); if (++wait > 6000) break; continue; } G.rawDt = 1 / 30; G.input.poll(1 / 30); bot.tick(1 / 30); G.step(1 / 30); G.input.end(); t += 1 / 30; if (++n % 90 === 0) await new Promise(r => setTimeout(r, 0)); const P = G.player; if (P && P.pos.some(v => !isFinite(v))) { window.err = 'NaN player position in ' + s.name; } if (P && P.rig.out.some(v => !isFinite(v))) window.err = 'NaN bones in ' + s.name; }
    res.push({ scene: s.name, ok: done, sim: Math.round(t), wall: Math.round(performance.now() - w0), downs: G.stats.downs, obj: done ? '' : G.ui.ot, pos: done ? '' : G.player?.pos.map(v => +v.toFixed(1)).join(','), task: done ? '' : bot.task?.k, near: done ? '' : bot.task?.f?.filter(f => f.fighting).map(f => f.id + ':' + f.state + ':' + f.pos.map(v => v.toFixed(0))).join(' ') }); if (!done) break; }
  window.save = G.save; window.lines = D.log.length; window.done = 1;
}
// Fast-forwards a scene with dialogue on screen and draws frames at chosen moments. ?shots=1&issue=1&scene=0&at=4,9,20
export async function runShots({ G, D, ISSUES }, q) {
  const I = issueOf(ISSUES, q), bot = new Bot(G, { pick: q.get('pick') || 0 }); bot.read = true; const s = I.scenes[+(q.get('scene') || 0)], at = (q.get('at') || '5').split(',').map(Number), nf = +(q.get('nf') || 7); if (q.get('save')) Object.assign(G.save, JSON.parse(q.get('save'))); G.save.issue = I.n || +(q.get('next') || 2); let done = false, t = 0; D.run(s(D), () => done = true); G.r.resize(innerWidth, innerHeight); G.ui.show(true);
  const step = dt => { G.rawDt = dt; G.input.poll(dt); bot.tick(dt); G.step(dt); G.input.end(); };
  for (const T of at) { while (t < T && !done && !window.err) { if (G.loading || D.w?.pend || !G.player || !G.mesh) { G.nodraw = true; await new Promise(r => setTimeout(r, 4)); D.tick(.016); continue; } G.nodraw = true; step(1 / 30); t += 1 / 30; if ((t * 30 | 0) % 60 === 0) await new Promise(r => setTimeout(r, 0)); } if (window.err) break; G.nodraw = false; while (!G.r.gi.ready) { G.rawDt = .004; G.draw(.016); await new Promise(r => setTimeout(r, 200)); } G.r.reset = true; for (let i = 0; i < nf; i++) { G.rawDt = .004; G.draw(.016); G.ui.frame(G); await new Promise(r => requestAnimationFrame(r)); } window.shot = T; await new Promise(r => { window.next = r; }); if (done) break; }
  window.done = 1;
}
