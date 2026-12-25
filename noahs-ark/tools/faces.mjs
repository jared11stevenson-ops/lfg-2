// Run after changing any model: writes models/pack/index.json, then paints the menu portraits with the game's own renderer and saves models/pack/faces.webp. Needs `node tools/serve.mjs` running and Playwright.
import { createRequire } from 'module'; import fs from 'fs'; const { chromium } = createRequire(process.env.PW || '/')('playwright');
const out = new URL('../models/pack/faces.webp', import.meta.url); fs.rmSync(out, { force: true });
const dir = new URL('../models/pack/', import.meta.url), I = {};
for (const f of fs.readdirSync(dir).filter(f => f.endsWith('.bin')).sort()) {
  const b = fs.readFileSync(new URL(f, dir)), n = b.readUInt32LE(0), J = JSON.parse(b.subarray(4, 4 + n)), p = J.lods[0], lo = [9, 9, 9], hi = [-9, -9, -9], r = v => +v.toFixed(3);
  for (let i = 0; i < p.n; i++) { const o = 4 + n + p.pos[0] + i * 8; if (b.readUInt16LE(o + 6) < 2) for (let k = 0; k < 3; k++) { const v = b.readUInt16LE(o + k * 2) / 65535 * J.e + J.lo[k]; lo[k] = Math.min(lo[k], v); hi[k] = Math.max(hi[k], v); } }
  I[f.slice(0, -4)] = { lo: lo.map(r), hi: hi.map(r), leg: r(J.meta.leg), walk: r(J.meta.walk), run: r(J.meta.run) };
}
fs.writeFileSync(new URL('index.json', dir), JSON.stringify(I));
const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] }), p = await b.newPage({ viewport: { width: 400, height: 300 } });
await p.goto((process.argv[2] || 'http://localhost:8080/') + '?q=2'); await p.waitForFunction(() => self.__game?.faces, null, { timeout: 60000 });
fs.writeFileSync(out, Buffer.from((await p.evaluate(() => __game.faces.toDataURL('image/webp', .86))).split(',')[1], 'base64')); console.log(fs.statSync(out).size >> 10, 'KB'); await b.close();
