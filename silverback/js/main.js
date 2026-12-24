import { Game } from './game.js';
const L = document.getElementById('load'), b = document.getElementById('lbar'), t = document.getElementById('ltx'), g = new Game();
window.__sb = g;
try {
  await g.load((p, s) => { b.style.transform = `scaleX(${p})`; t.textContent = s; });
  g.start(); L.classList.add('done'); setTimeout(() => L.remove(), 900); g.title();
} catch (e) {
  console.error(e); L.classList.add('err'); t.textContent = /webgl/i.test(e.message) ? 'This game needs WebGL 2. Turn on hardware acceleration in your browser settings, or try another browser.' : 'The valley failed to load: ' + e.message;
}
