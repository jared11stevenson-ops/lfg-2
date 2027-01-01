// Issue 01 as a comic that is the same for everybody. This plays one of its scenes and stops at every shot somebody composed for it, stages
// that moment for the comic, inks it, and hands it over. bake.cjs saves them; src/story/print01.js chooses from them and letters them.
// ?bake=1&scene=0&q=high  (&from=10&to=30 to take only some of them again)
import { Bot } from './bot.js';
export async function runBake({ G, D, ISSUES }, q) {
  const C = G.comic, s = ISSUES[1].scenes[+(q.get('scene') || 0)], bot = new Bot(G, { pick: q.get('pick') || 0 }), from = +(q.get('from') || 0), to = +(q.get('to') || 999), A = +(q.get('a') || 1.6), want = q.get('only')?.split(',').map(Number); bot.read = true; G.save.issue = 1; G.save.scene = 1; G.r.resize(innerWidth, innerHeight); C.size = [innerWidth, innerHeight]; C.big = +(q.get('w') || 1000); C.cur = null; C.beat = (k, o) => wantIt(k, o, k === 'talk' ? .5 : .05); window.pics = [];
  const Q = []; let n = 0, last = null; const cam0 = C.camera.bind(C); C.camera = (b, a, c) => b.fixed || cam0(b, a, c);
  const wantIt = (k, o = {}, d = 0) => { const text = o.text || ''; G.later(d, () => { if (!G.mesh || G.loading) return; const i = n++; if (i < from || i > to || want && !want.includes(i)) return; const b = { k: k === 'cap' || k === 'shot' ? 'look' : k, was: k, text, note: o.note || '' }; try { C.freeze(b, o); } catch { return; } if (!b.sc || !b.a) return; if (G.cine) b.fixed = { pos: [...G.cam.pos], fwd: [...G.cam.fwd], fov: G.cam.fov, up: [0, 1, 0] }; Q.push([i, b]); }); };
  const cap = D.cap.bind(D); D.cap = function* (t, o) { wantIt('cap', { a: G.player, text: t }, .7); yield* cap(t, o); }; const shot = D.shot.bind(D); D.shot = (p, t, o = {}) => { shot(p, t, o); const c = G.cine; if (c === last) return; last = c; for (const f of [.5, (o.dur || 4) * .6]) G.later(f, () => { if (G.cine === c) wantIt('shot', { a: G.player }); }); };
  let done = false, t = 0; D.run(s(D), () => done = true); G.ui.show(true); const nap = ms => new Promise(r => setTimeout(r, ms));
  while (!done && !window.err && t < 700) {
    if (G.loading || D.w?.pend || !G.player || !G.mesh) { G.nodraw = true; await nap(4); D.tick(.016); continue; }
    G.nodraw = true; G.rawDt = 1 / 30; G.input.poll(1 / 30); bot.tick(1 / 30); G.step(1 / 30); G.input.end(); t += 1 / 30; if ((t * 30 | 0) % 60 === 0) await nap(0);
    while (Q.length) { const [i, b] = Q.shift(), T0 = performance.now(), it = C.take(b, A, 1000, false); let r = null; for (; ;) { const x = it.next(); if (x.done) { r = x.value; break; } if (x.value?.then) await x.value; else await nap(0); } if (r) { const u = await new Promise(ok => { const f = new FileReader(); f.onload = () => ok(f.result); f.readAsDataURL(r.blob); }); window.pics.push({ i, k: b.was, t: +t.toFixed(1), who: b.a.name, text: b.text || b.note, h: r.h, m: +r.m.toFixed(3), ms: Math.round(performance.now() - T0), u }); } b.sc = null; G.r.reset = true; }
  }
  window.done = 1;
}
