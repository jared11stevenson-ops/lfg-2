// Head-and-shoulders pictures of the real 3D players, taken with the game's own renderer and kept for reuse.
import * as THREE from 'three';
import { KEY, SOFT } from './render/light.js';
import { Athlete } from './render/character.js';
import { Animator } from './render/anim.js';
import { B } from './render/rig.js';
import { Player } from './sim/match.js';

const HEAD = B.head, W = 192, H = 216, cache = new Map(), queue = [];
let rt, scene, cam, buf, busy = false;
function studio() {
  rt = new THREE.WebGLRenderTarget(W * 2, H * 2, { samples: 4, type: THREE.UnsignedByteType }); scene = new THREE.Scene(); cam = new THREE.PerspectiveCamera(13.2, W / H, .1, 20); buf = new Uint8Array(W * H * 16);
  const key = new THREE.DirectionalLight('#fff1dc', 2.5), rim = new THREE.DirectionalLight('#cfe4ff', 2.2); key.position.set(2.4, 2.0, 2.2); rim.position.set(-2.4, 1.8, -2); scene.add(key, rim, new THREE.HemisphereLight('#dfeaf5', '#6d5c4a', .62));
}
const FAKE = { phase: 'intro', disc: { state: 'ground', x: 0, z: 50, y: 0, holder: null }, players: [], squads: [[], []], time: 0, isUser: () => false };
function pose(r, team, info, mood) {
  if (!rt) studio(); const p = new Player(info, 0, 0); Object.assign(p, { x: 0, z: 0, vx: 0, vz: 0, y: 0, face: .22 }); const a = new Athlete(team, info), an = new Animator(p); if (mood) p.do(mood, 99, { k: 0 }); an.t = 1; for (let i = 0; i < 14; i++) { p.actT += .05; an.update(.05, FAKE); } a.live(.01, an, p, mood === 'celebrate'); a.mat.userData.u.uBlink.value = 0; a.apply(an.pose, an.scale); scene.add(a.group);
  const h = HEAD * 7, hx = an.pose[h], hy = an.pose[h + 1] + .035 * an.scale, hz = an.pose[h + 2]; cam.position.set(hx + .10, hy + .06, hz + 2.2); cam.lookAt(hx, hy - .022, hz); cam.updateMatrixWorld();
  const was = r.getRenderTarget(), tm = r.toneMapping, cs = r.outputColorSpace, sh = r.shadowMap.enabled, ca = r.getClearAlpha(), cc = r.getClearColor(new THREE.Color()); r.shadowMap.enabled = false; r.setClearColor(0, 0); r.setRenderTarget(rt); r.clear(); r.render(scene, cam); r.readRenderTargetPixels(rt, 0, 0, W * 2, H * 2, buf); r.setRenderTarget(was); r.setClearColor(cc, ca); r.shadowMap.enabled = sh; r.toneMapping = tm; r.outputColorSpace = cs; scene.remove(a.group); a.dispose();
  const c = document.createElement('canvas'), g = c.getContext('2d'); c.width = W * 2; c.height = H * 2; const im = g.createImageData(W * 2, H * 2), o = im.data, w = W * 8; for (let y = 0; y < H * 2; y++) for (let x = 0; x < W * 2; x++) { const s = (H * 2 - 1 - y) * w + x * 4, d = y * w + x * 4, al = buf[s + 3]; for (let k = 0; k < 3; k++) { let v = al ? buf[s + k] / al * 1.08 : 0; v = v * (2.51 * v + .03) / (v * (2.43 * v + .59) + .14) * 1.12; o[d + k] = Math.pow(Math.min(1, v), 1 / 2.2) * 255; } o[d + 3] = al; } g.putImageData(im, 0, 0);
  const s = document.createElement('canvas'); s.width = W; s.height = H; const q = s.getContext('2d'); q.imageSmoothingQuality = 'high'; q.drawImage(c, 0, 0, W, H); return s.toDataURL('image/webp', .86);
}
/** The studio has its own lights: no stadium roof, no cloud, and a soft lamp by the lens. */
function shoot(...a) {
  const A = KEY.uKeyA.value, B = KEY.uKeyB.value, w = A.w, z = B.z, c = SOFT.uSoftCol.value.clone(), d = SOFT.uSoftDir.value.clone(); A.w = 0; B.z = 0; SOFT.uSoftCol.value.set('#fff2e4').multiplyScalar(.45); SOFT.uSoftDir.value.set(-.5, .35, .75).normalize();
  try { return pose(...a); } finally { A.w = w; B.z = z; SOFT.uSoftCol.value.copy(c); SOFT.uSoftDir.value.copy(d); }
}
/** An <img> that fills in as soon as the studio gets to it. One picture a frame keeps menus smooth. */
export function portrait(r, team, info, mood = '') {
  const key = [team.primary, team.secondary, team.accent, team.pattern, info.name, info.last, info.num, info.fem, mood].join(), im = new Image(); im.alt = ''; im.className = 'face'; im.draggable = false; const got = cache.get(key); if (got) { im.src = got; return im; }
  queue.push({ key, im, r, team, info, mood }); if (!busy) { busy = true; requestAnimationFrame(next); } return im;
}
function next() {
  const t = performance.now(); while (queue.length && performance.now() - t < 10) { const q = queue.shift(); if (!q.im.isConnected && queue.length) { if (q.seen) continue; q.seen = 1; queue.push(q); continue; } let u = cache.get(q.key); try { if (!u) { u = shoot(q.r, q.team, q.info, q.mood); cache.set(q.key, u); if (cache.size > 160) cache.delete(cache.keys().next().value); } q.im.src = u; } catch (e) { console.warn('No portrait', e); } }
  if (queue.length) requestAnimationFrame(next); else busy = false;
}
