import { Input } from './input.js';
import { Audio } from './audio.js';
import { UI, store } from './ui.js';
import { Game } from './game.js';
import { loadPeople } from './render/character.js';
import { loadWorld } from './render/world.js';

const defaults = { quality: 'auto', assist: 'full', camera: 'behind', replays: true, haptics: true, reduceMotion: matchMedia('(prefers-reduced-motion: reduce)').matches, vol: { master: .8, crowd: .7, sfx: .9, music: .5, voice: .9 } };
const saved = store.get('settings', {}), settings = { ...defaults, ...saved, vol: { ...defaults.vol, ...saved.vol } };
const canvas = document.getElementById('gl'), input = new Input(canvas), audio = new Audio(), ui = new UI(settings, input);
const paint = () => new Promise(r => { requestAnimationFrame(() => setTimeout(r, 0)); setTimeout(r, 120); });

try {
  ui.progress(.15, 'Chalking the lines');
  await Promise.race([Promise.all([document.fonts.load('italic 900 40px Archivo'), document.fonts.load('800 40px Archivo')]), new Promise(r => setTimeout(r, 4000))]);
  ui.progress(.2, 'Calling the players'); await Promise.all([loadPeople(), loadWorld(k => ui.progress(.2 + k * .15, 'Calling the players'))]);
  await paint(); const game = new Game(canvas, ui, audio, input, settings); ui.bind(game, audio); window.__game = game;
  ui.progress(.4, 'Filling the stands'); await paint(); game.build(); game.dir.mode = settings.camera;
  ui.progress(.75, 'Warming up'); await paint(); game.attract(); game.frame(1 / 60);
  ui.progress(1, 'Disc in'); await paint(); ui.show('menu');
  let last = performance.now(), dead = false;
  const loop = t => { if (dead) return; requestAnimationFrame(loop); const dt = Math.max(0, (t - last) / 1000); last = t; try { if (!window.__hold) game.frame(dt); } catch (e) { dead = true; console.error(e); ui.fatal(e); } };
  requestAnimationFrame(loop);
  addEventListener('keydown', e => { if ((e.code === 'Escape' || e.code === 'KeyP') && !e.repeat) { if (document.body.dataset.screen === 'game') ui.pause(!ui.paused); else if (e.code === 'Escape' && !ui.mode && document.body.dataset.screen !== 'menu') ui.show('menu'); } });
  canvas.addEventListener('webglcontextlost', e => { e.preventDefault(); ui.fatal('The graphics context was lost. Reload to continue'); });
} catch (e) { console.error(e); ui.fatal(e); }
