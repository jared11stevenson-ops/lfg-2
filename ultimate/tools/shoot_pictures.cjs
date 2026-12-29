// Takes the menu pictures from the game itself: node tools/shoot_pictures.cjs [name ...]
// Needs Playwright with Chromium. Writes assets/pics/<name>.jpg.
const { chromium } = require('playwright'), http = require('http'), fs = require('fs'), path = require('path');
const root = path.join(__dirname, '..'), out = path.join(root, 'assets/pics'), mt = { '.js': 'text/javascript', '.html': 'text/html', '.css': 'text/css', '.woff2': 'font/woff2' };
// who: [team, index, x, z, face, act, actTime, extra]; cam: [x, y, z, look x, y, z, fov]
const S = {
  quick: { venue: 'stadium', time: 'golden', a: 0, b: 1, who: [[0, 3, 0, 0, -1.35, 'layout', .34], [1, 4, 1.9, .5, -1.5, 'run', 7]], disc: [-1.55, 1.0, -.32], cam: [-1.2, .6, -3.9, -.3, 1.25, 0, 42] },
  career: { venue: 'campus', time: 'day', a: 6, b: 0, who: [[0, 0, -1.7, .2, .25, 'cross', 1], [0, 3, -.8, -.3, .1, null, 1], [0, 1, 0, .35, 0, 'cross', 1], [0, 4, .85, -.3, -.1, null, 1], [0, 5, 1.7, .2, -.25, 'cross', 1]], cam: [0, 1.0, 3.7, 0, 1.22, 0, 38] },
  cup: { venue: 'stadium', time: 'night', a: 7, b: 0, who: [[0, 3, 0, 0, 3.24, 'celebrate', 1.0, 0], [0, 1, 1.25, .4, 3.54, 'celebrate', .9, 1], [0, 5, -1.25, .45, 2.74, 'celebrate', 1.2, 5]], held: 0, cam: [-.4, .7, -3.9, 0, 1.6, 0, 44] },
  daily: { venue: 'beach', time: 'golden', a: 3, b: 5, who: [[0, 0, 0, 0, .9, 'windup', .45], [1, 3, 1.9, 1.4, -2.2, 'guard', 1]], held: 0, cam: [2.4, 1.2, 3.0, .45, 1.15, .3, 38] },
  versus: { venue: 'park', time: 'day', a: 4, b: 5, who: [[0, 3, -.42, 0, 1.2, 'jump', .30], [1, 3, .48, .1, -1.2, 'jump', .33]], disc: [.05, 2.95, .1], cam: [.3, .8, 4.0, .03, 1.95, 0, 42] },
  lesson: { venue: 'park', time: 'day', a: 2, b: 1, who: [[0, 0, -1.7, .4, 1.3, 'throw', .2], [0, 3, 2.3, -.7, -1.35, null, 1]], disc: [.4, 1.35, .05], cam: [.4, 1.35, 4.0, .3, 1.1, 0, 42] },
  range: { range: 1, cam: [3, 3.0, -31, -.5, 3.4, 0, 48] },
  stadium: { venue: 'stadium', time: 'golden', a: 0, b: 1, far: 1, still: 1, cam: [-15, 7, -30, 5, 7, 30, 56] },
  beach: { venue: 'beach', time: 'day', a: 3, b: 5, far: 1, cam: [-5, 2.8, -12, 3, 2.2, 6, 50] },
  park: { venue: 'park', time: 'golden', a: 2, b: 6, far: 1, cam: [4, 2.8, -12, -2, 3.0, 8, 50] },
  campus: { venue: 'campus', time: 'day', a: 4, b: 1, far: 1, cam: [-5, 3.0, -13, 5, 2.8, 8, 50] },
};
(async () => {
  const srv = http.createServer((q, r) => { const u = decodeURIComponent(q.url.split(/[?#]/)[0]); fs.readFile(path.join(root, u === '/' ? 'index.html' : u), (e, b) => { if (e) { r.writeHead(404); return r.end(); } r.writeHead(200, { 'content-type': mt[path.extname(u)] || (u === '/' ? 'text/html' : 'application/octet-stream') }); r.end(b); }); }); await new Promise(r => srv.listen(0, r));
  const names = process.argv.slice(2).length ? process.argv.slice(2) : Object.keys(S), b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const p = await b.newPage({ viewport: { width: 960, height: 640 } }); p.on('pageerror', e => console.log('ERR', e.message)); fs.mkdirSync(out, { recursive: true });
  await p.addInitScript(() => { let sd = 7; Math.random = () => { sd = (sd * 16807) % 2147483647; return sd / 2147483647; }; localStorage.setItem('layout.settings', JSON.stringify({ quality: 'high', replays: false })); });
  await p.goto(`http://localhost:${srv.address().port}/`); await p.waitForFunction("document.body.dataset.screen==='menu'", null, { timeout: 90000 });
  for (const n of names) {
    await p.evaluate(async s => {
      window.__hold = 1; const { TEAMS } = await import('/src/sim/teams.js'), g = __game, R = g.post.render, still = () => { }; g.post.render = still; for (const e of document.querySelectorAll('body > *:not(canvas)')) e.style.display = 'none';
      if (s.range) { g.startRange(); for (let i = 0; i < 90; i++) g.frame(1 / 60); g.fx.hideGuides(); g.dir.play = () => { }; g.controls = () => { }; { const c = s.cam, D = g.dir; D.pos.set(c[0], c[1], c[2]); D.look.set(c[3], c[4], c[5]); D.fov = c[6]; } g.post.render = R; g.frame(1 / 960); return; }
      g.load({ teams: [TEAMS[s.a], TEAMS[s.b]], userTeam: 0, difficulty: 'elite', target: 5, time: s.time, venue: s.venue, wind: { x: 2, z: 1 } }); g.athletes.forEach(a => (a.ghost = still)); g.state = 'play'; g.controls = still; g.guides = still; g.dir.play = still; g.dir.celebrate = still; g.ui = new Proxy({}, { get: (_, k) => k === 'paused' ? false : () => { } });
      const m = g.m; if (s.far) { m.phase = 'live'; for (let i = 0; i < 1500 && !(m.phase === 'live' && m.disc.state === 'air' && i > 700 && m.players.filter(q => Math.abs(q.z - m.disc.z) < 14).length > 9); i++) g.frame(1 / 60); g.fx.hideGuides(); }
      else {
        m.step = still; m.phase = 'live'; if (g.bench) g.bench.visible = false; m.players.forEach((q, i) => Object.assign(q, { x: 300 + i * 3, z: 300, act: null, y: 0, vx: 0, vz: 0 })); const L = s.who.map(([t, i, x, z, f, act, tm, k]) => { const q = m.squads[t][i]; Object.assign(q, { x, z, face: f, faceTo: null }); if (act === 'run') { q.vx = Math.sin(f) * tm; q.vz = Math.cos(f) * tm; } else if (act === 'guard') q.guard = true; else if (act) { q.do(act, act === 'layout' ? .62 : 5, act === 'windup' || act === 'throw' ? { type: 'backhand' } : { k: k || 0 }); } q.y = act === 'jump' ? .42 : act === 'layout' ? .22 : 0; return [q, tm, act]; });
        const d = m.disc; d.state = s.held != null ? 'held' : 'air'; d.holder = s.held != null ? L[s.held][0] : null; if (s.disc) [d.x, d.y, d.z] = s.disc; else if (s.held == null) d.x = 400; d.vx = 3; d.vy = d.vz = 0; d.nx = .12; d.ny = .97; d.nz = .2; g.path = null; g.anims.forEach(a => a.reset()); g.fx.trail && (g.fx.trail.visible = false);
        for (let u = 0; u < 45; u++) { L.forEach(([q, tm, act]) => { q.actT = act && act !== 'run' ? Math.min(tm, u / 44 * tm) : 0; if (act === 'run') { q.x = L[0][0].x - 1.9; } }); if (s.disc) [d.x, d.y, d.z] = s.disc; g.frame(1 / 60); }
      }
      const c = [...s.cam], D = g.dir; if (s.far && !s.still) { const L = [...m.players].filter(q => q.team === 0 || 1), cx = L.reduce((a, q) => a + q.x, 0) / 14 * .6, cz = L.reduce((a, q) => a + q.z, 0) / 14; c[0] += cx; c[3] += cx; c[2] += cz; c[5] += cz; } D.pos.set(c[0], c[1], c[2]); D.look.set(c[3], c[4], c[5]); D.fov = c[6]; D.dof = s.far ? 0 : 0; g.fx.hideGuides(); g.post.render = R; g.frame(1 / 960);
    }, S[n]);
    await p.waitForTimeout(80); await p.screenshot({ path: path.join(out, n + '.jpg'), type: 'jpeg', quality: 78 }); console.log(n, fs.statSync(path.join(out, n + '.jpg')).size); await p.evaluate(() => 0);
  }
  await b.close(); srv.close();
})().catch(e => { console.log(e.stack); process.exit(1); });
