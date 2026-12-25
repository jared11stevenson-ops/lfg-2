// Paints the menu portraits with the game's own renderer and saves models/pack/faces.webp. Needs `node tools/serve.mjs` running and Playwright.
import { createRequire } from 'module'; import fs from 'fs'; const { chromium } = createRequire(process.env.PW || '/')('playwright');
const out = new URL('../models/pack/faces.webp', import.meta.url); fs.rmSync(out, { force: true });
const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] }), p = await b.newPage({ viewport: { width: 400, height: 300 } });
await p.goto((process.argv[2] || 'http://localhost:8080/') + '?q=2'); await p.waitForFunction(() => self.__game?.faces, null, { timeout: 60000 });
fs.writeFileSync(out, Buffer.from((await p.evaluate(() => __game.faces.toDataURL('image/webp', .86))).split(',')[1], 'base64')); console.log(fs.statSync(out).size >> 10, 'KB'); await b.close();
