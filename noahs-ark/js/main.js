import { Game } from './game/game.js';
import { Input } from './game/input.js';
import { Audio } from './audio.js';
import { UI, saved } from './ui/ui.js';
import { PLACES } from './world/terrain.js';

const $ = s => document.querySelector(s), qs = new URLSearchParams(location.search);
const phone = matchMedia('(pointer:coarse)').matches, mem = navigator.deviceMemory || 4, cores = navigator.hardwareConcurrency || 4;
const quality = qs.has('q') ? +qs.get('q') : saved.get('.q') ?? (phone ? (mem <= 3 || cores <= 4 ? 0 : 1) : 2);
const canvas = $('#gl'), ui = new UI(), audio = new Audio(), input = new Input(canvas, $('#stick')), game = new Game(canvas, ui, audio, input, quality);
$('#title').classList.add('boot');
const fail = m => { $('#load').hidden = false; $('#load span').textContent = m; };
canvas.addEventListener('webglcontextlost', e => { e.preventDefault(); game.autosave?.(true); fail('The picture was lost. Reloading'); setTimeout(() => location.reload(), 1200); });
(async () => {
  try {
    await game.load((p, t) => ui.progress(p, t));
    ui.build(); let a = .5; game.titleCam = () => { game.focus = { x: 0, y: 6, z: -4 }; game.at.t = .79; game.cut = dt => { a += dt * .035; const R = innerHeight > innerWidth ? 66 : 54; game.shot = null; const x = Math.sin(a) * R, z = -10 + Math.cos(a) * R * .92; game.shotTo([x, Math.max(game.terrain.y(x, z) + 3, 13 + Math.sin(a * 1.7) * 3), z], [PLACES.ark[0], 9, PLACES.ark[1] + 4], 1, { from: [x, Math.max(game.terrain.y(x, z) + 3, 13 + Math.sin(a * 1.7) * 3), z], lookFrom: [PLACES.ark[0], 9, PLACES.ark[1] + 4] }); }; game.sim.s.ark.stage = 7; game.ark.shown = 7; };
    ui.titleMenu(); game.start(); self.__game = game;
    document.addEventListener('visibilitychange', () => { audio.suspend(document.hidden); if (document.hidden && game.mode === 'play') { game.autosave(true); if (!ui.sheet && $('#big').hidden) ui.open('menu'); } });
    self.claude?.hot?.snapshot?.(() => ({}));
    if ('serviceWorker' in navigator && location.protocol === 'https:' && self.top === self) navigator.serviceWorker.register('sw.js').catch(() => {});
  } catch (e) { console.error(e); fail('This device could not start the 3D world. Try a current browser with WebGL 2.'); }
})();
