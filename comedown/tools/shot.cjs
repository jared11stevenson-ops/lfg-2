// node tools/shot.cjs <url> <out.png> [w] [h] [waitExpr] [timeoutSec]
const { chromium } = require('playwright'); (async () => { const [, , url, out, w = 960, h = 540, ex = 'window.done||window.err', to = 240] = process.argv;
  const b = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] }); const p = await b.newPage({ viewport: { width: +w, height: +h } }); const t = Date.now();
  const seen = new Map(); p.on('console', m => { if (m.type() === 'log' && !process.env.V) return; const t = m.text().replace(/WebGL-0x\w+/, '').slice(0, 900); if (/GPU stall/.test(t)) return; const n = (seen.get(t) || 0) + 1; seen.set(t, n); if (n === 1 && seen.size < 12) console.log(m.type(), t); }); p.on('pageerror', e => console.log('PAGEERR', e.message));
  await p.goto(url); try { await p.waitForFunction(ex, null, { timeout: to * 1000, polling: 300 }); } catch (e) { console.log('timeout', await p.evaluate(() => window.prog + ' ' + window.frames)); }
  const err = await p.evaluate(() => window.err); if (err) console.log(err.slice(0, 4000)); console.log('ms', Date.now() - t); await p.screenshot({ path: out }); await b.close(); })();
