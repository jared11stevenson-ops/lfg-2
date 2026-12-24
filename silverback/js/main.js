import { Game } from './game.js';
const L = document.getElementById('load'), b = document.getElementById('lbar'), t = document.getElementById('ltx'), g = new Game();
window.__sb = g;
try {
  await g.load((p, s) => { b.style.transform = `scaleX(${p})`; t.textContent = s; });
  g.start(); L.classList.add('done'); setTimeout(() => L.remove(), 900); g.title();
} catch (e) {
  console.error(e); L.classList.add('err'); t.textContent = /webgl/i.test(e.message) ? 'This game needs WebGL 2. Turn on hardware acceleration in your browser settings, or try another browser.' : 'The valley failed to load: ' + e.message;
}
// Leaving the tab or app pauses play and stops the sound clock.
document.addEventListener('visibilitychange', () => {
  if (document.hidden) { if (g.state === 'play') g.pause(); g.audio?.c?.suspend(); } else g.audio?.c?.resume();
});
// The Android back button: step out of a menu, pause, or answer "exit" on the title screen.
window.__back = () => {
  const s = ['panel', 'pause'].map(i => document.getElementById(i)).find(e => e.classList.contains('show'));
  if (s) { s.querySelector('[data-v=b],[data-v=r],[data-v=n]')?.click(); return ''; }
  if (g.state === 'play') { g.pause(); return ''; } return 'exit';
};
