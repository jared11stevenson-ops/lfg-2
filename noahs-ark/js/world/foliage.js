// Trees, rocks, reeds and grass. Grass is one draw call: blades wrap around the camera in the vertex
// shader and read height and colour from textures. Trees are culled and LOD-picked per instance.
import * as THREE from '../../vendor/three.module.min.js';
import { G, patch } from './atmos.js';
import { Geo } from './geo.js';
import { mulberry } from '../sim/sim.js';
import { hash, vnoise } from './noise.js';
import { MAP, PLACES, PATHS, EDGE, WATER_Y } from './terrain.js';

const DU = new THREE.Matrix4(), V = THREE.Vector3;
function leafAtlas() {                                        // 4 cells: broadleaf cluster, needles, palm frond, solid
  const S = 512, c = document.createElement('canvas'); c.width = c.height = S; const x = c.getContext('2d'), r = mulberry(4), H = S / 2;
  const leaf = (cx, cy, a, l, w, sh) => { x.save(); x.translate(cx, cy); x.rotate(a); x.fillStyle = `rgb(${sh},${sh},${sh})`; x.beginPath(); x.moveTo(0, 0); x.quadraticCurveTo(l * .5, -w, l, 0); x.quadraticCurveTo(l * .5, w, 0, 0); x.fill(); x.restore(); };
  for (let i = 0; i < 95; i++) { const a = r() * 6.28, d = Math.sqrt(r()) * H * .33; leaf(H / 2 + Math.cos(a) * d, H / 2 + Math.sin(a) * d, a + (r() - .5) * 1.4, 26 + r() * 20, 9 + r() * 5, 130 + r() * 125 | 0); }
  for (let i = 0; i < 260; i++) { const t = r(), px = H + 14 + t * (H - 34), s = r() < .5 ? -1 : 1, l = (1 - t * .65) * 88 * (.6 + r() * .5); leaf(px, H / 2, s * (.75 + r() * .5), l, 3.6, 120 + r() * 135 | 0); } leaf(H + 8, H / 2, 0, H - 20, 4, 120);
  for (let i = 0; i < 62; i++) { const t = i / 62, s = i % 2 ? -1 : 1, px = 14 + t * (H - 36); leaf(px, H * 1.5, s * (1.0 - t * .45), Math.sin(.35 + t * 2.6) * 92, 7, 140 + r() * 110 | 0); } leaf(8, H * 1.5, 0, H - 18, 5, 150);
  x.fillStyle = '#fff'; x.fillRect(H, H, H, H);
  const im = x.getImageData(0, 0, S, S), d = im.data; for (let i = 0; i < d.length; i += 4) if (d[i + 3] < 8) d[i] = d[i + 1] = d[i + 2] = 150; // no dark fringe in mips
  const t = new THREE.DataTexture(new Uint8Array(d.buffer), S, S); t.flipY = false; t.magFilter = THREE.LinearFilter; t.minFilter = THREE.LinearMipmapLinearFilter; t.generateMipmaps = true; t.anisotropy = 4; t.needsUpdate = true; return t;
}
const SOLID = [.75, .75], CELL = { broad: [0, 0], needle: [.5, 0], palm: [0, .5] };
class Tree extends Geo {
  // a leaf card with "puffy" normals that point away from the crown centre
  card(pos, size, dir, cell, cen, col, w = 1) {
    const p = new V(...pos), f = new V(...dir).normalize(), up = Math.abs(f.y) > .9 ? new V(1, 0, 0) : new V(0, 1, 0), s = new V().crossVectors(f, up).normalize().multiplyScalar(size * w * .5), t = f.clone().multiplyScalar(size), k = this.verts, c = new THREE.Color(col), [u, v] = CELL[cell];
    const nn = p.clone().sub(new V(...cen)).normalize().add(new V(0, .35, 0)).normalize(); const o = cell === 'broad' ? t.clone().multiplyScalar(-.5) : new V();
    [[-1, 0], [1, 0], [1, 1], [-1, 1]].forEach(([a, b]) => { this.p.push(p.x + o.x + s.x * a + t.x * b, p.y + o.y + s.y * a + t.y * b, p.z + o.z + s.z * a + t.z * b); this.n.push(nn.x, nn.y, nn.z); const j = .82 + .3 * Math.max(0, nn.y); this.c.push(c.r * j, c.g * j, c.b * j); this.u.push(u + .004 + b * .492, v + .004 + (a * .5 + .5) * .492); });
    this.i.push(k, k + 1, k + 2, k, k + 2, k + 3);
  }
  bark(a, b, r1, r2, col, seg = 7) { return this.between(a, b, r1, r2, { color: col, uv: SOLID, jitter: .14 }, seg); }
}
const TYPES = {
  gopher(t, r, n) {                                            // tall, straight, dense: a cypress, the usual guess for gopher
    t.bark([0, -.4, 0], [0, 4, 0], .42, .3, '#8a5a3a', 8); t.bark([0, 4, 0], [0, 11, 0], .3, .05, '#8a5a3a', 6);
    for (let i = 0; i < 46 * n; i++) { const h = 2 + Math.pow(i / (46 * n), .9) * 10, R = Math.sin(Math.min(1, (h - 1.6) / 3.2) * 1.57) * (1 - (h - 2) / 10.8) * 1.9 + .15, a = i * 2.4 + r(); t.card([Math.cos(a) * R * .55, h, Math.sin(a) * R * .55], (1.9 + r() * .7) / Math.sqrt(n), [Math.cos(a) * .55, .85, Math.sin(a) * .55], 'needle', [0, h - 1.2, 0], i % 3 ? '#3f6b34' : '#588240', .95); }
  },
  oak(t, r, n) {
    t.bark([0, -.4, 0], [.2, 2.6, .1], .42, .28, '#6d5138', 8); const cs = [[0, 4.6, 0, 2.1], [1.5, 3.9, .6, 1.5], [-1.3, 4, -.7, 1.6], [.2, 3.9, -1.5, 1.4], [-.4, 3.7, 1.5, 1.4]];
    cs.forEach(c => { t.bark([.2, 2.4, .1], [c[0] * .7, c[1] - .3, c[2] * .7], .16, .05, '#6d5138', 5); const m = Math.round(15 * n * c[3] / 1.5); for (let i = 0; i < m; i++) { const u = r() * 2 - .85, a = r() * 6.28, q = Math.sqrt(Math.max(0, 1 - u * u)); t.card([c[0] + Math.cos(a) * q * c[3] * .72, c[1] + u * c[3] * .66, c[2] + Math.sin(a) * q * c[3] * .72], (1.8 + r() * .6) / Math.sqrt(n), [r() - .5, r() - .2, r() - .5], 'broad', [0, 3.2, 0], r() < .35 ? '#8fae46' : '#6d9a3a', 1); } });
  },
  olive(t, r, n) { t.bark([0, -.3, 0], [.25, 1.1, 0], .34, .24, '#7d6c56', 7); t.bark([.25, 1, 0], [-.4, 2.2, .3], .2, .08, '#7d6c56', 5); t.bark([.25, 1, 0], [.9, 2.1, -.3], .18, .08, '#7d6c56', 5); for (let i = 0; i < 42 * n; i++) { const a = r() * 6.28, u = r() * 1.7 - .7, q = Math.sqrt(Math.max(0, 1 - u * u)) * 1.25; t.card([.2 + Math.cos(a) * q, 2.6 + u * .8, Math.sin(a) * q], (1.3 + r() * .4) / Math.sqrt(n), [r() - .5, r(), r() - .5], 'broad', [.2, 1.8, 0], r() < .5 ? '#93a476' : '#788c5a', 1); } },
  acacia(t, r, n) {
    t.bark([0, -.3, 0], [.3, 2.2, 0], .3, .2, '#6b5540', 7); for (let k = 0; k < 6; k++) { const a = k * 1.05 + r(), R = 1.6 + r(), e = [.3 + Math.cos(a) * R, 4 + r() * .4, Math.sin(a) * R]; t.bark([.3, 2.1, 0], e, .13, .04, '#6b5540', 5); }
    for (let i = 0; i < 60 * n; i++) { const a = r() * 6.28, R = Math.sqrt(r()) * 3.1; t.card([.3 + Math.cos(a) * R, 4.55 + r() * .5 - R * .06, Math.sin(a) * R], (1.7 + r() * .4) / Math.sqrt(n), [Math.cos(a), .12, Math.sin(a)], 'broad', [.3, 1.5, 0], r() < .4 ? '#a5a94c' : '#849640', 1); }
  },
  palm(t, r, n) { let p = [0, -.3, 0]; for (let k = 1; k <= 6; k++) { const q = [Math.pow(k / 6, 2) * 1.1, k * 1.05, 0]; t.bark(p, q, .25 - k * .018, .23 - k * .018, k % 2 ? '#8f7350' : '#7d6344', 7); p = q; } const m = Math.max(7, 15 * n); for (let i = 0; i < m; i++) { const a = i / m * 6.28 + r() * .3, d = .5 - (i % 3) * .55; t.card([p[0], p[1], 0], 3.3, [Math.cos(a), d, Math.sin(a)], 'palm', [p[0], p[1] - 1.6, 0], i % 2 ? '#6f9a3c' : '#86ad48', .8); } },
  jungle(t, r, n) {
    t.bark([0, -.5, 0], [.2, 6, 0], .6, .34, '#7a6a54', 9); for (let k = 0; k < 4; k++) { const a = k * 1.57 + .4; t.bark([Math.cos(a) * 1.2, -.4, Math.sin(a) * 1.2], [0, 1.9, 0], .16, .26, '#7a6a54', 5); }
    for (const c of [[0, 8, 0, 2.6], [2, 6.8, .7, 1.8], [-1.9, 7, -.8, 1.9], [.3, 6.6, -2, 1.7], [-.4, 6.5, 2, 1.7]]) { t.bark([.2, 5.4, 0], [c[0] * .7, c[1] - .3, c[2] * .7], .2, .06, '#7a6a54', 5); for (let i = 0; i < 15 * n * c[3] / 1.6; i++) { const u = r() * 1.9 - .75, a = r() * 6.28, q = Math.sqrt(Math.max(0, 1 - u * u)); t.card([c[0] + Math.cos(a) * q * c[3] * .75, c[1] + u * c[3] * .6, c[2] + Math.sin(a) * q * c[3] * .75], (2.2 + r() * .8) / Math.sqrt(n), [r() - .5, r() - .2, r() - .5], 'broad', [0, 6, 0], r() < .3 ? '#5fa042' : '#3a7c36', 1); } }
  },
  pine(t, r, n) { t.bark([0, -.4, 0], [0, 7.6, 0], .28, .04, '#5d4632', 7); const L = Math.max(4, Math.round(8 * n)); for (let l = 0; l < L; l++) { const h = 1.4 + l * 6 / L, R = (1 - l / (L + 1)) * 2.6, m = Math.max(5, Math.round(8 * (1 - l / L * .5))); for (let k = 0; k < m; k++) { const a = k / m * 6.28 + l; t.card([0, h, 0], R, [Math.cos(a), -.22, Math.sin(a)], 'needle', [0, h - 1.5, 0], (k + l) % 4 ? '#3c6348' : '#e9f0f2', .75); } } t.card([0, 6.6, 0], 1.5, [0, 1, .01], 'needle', [0, 5, 0], '#e9f0f2', .6); },
  bush(t, r, n) { for (let i = 0; i < 18 * n; i++) { const a = r() * 6.28, u = r(), q = Math.sqrt(1 - u * u) * .75; t.card([Math.cos(a) * q, .3 + u * .6, Math.sin(a) * q], 1 / Math.sqrt(n), [r() - .5, r(), r() - .5], 'broad', [0, 0, 0], r() < .3 ? '#8cab48' : '#5f8a3a', 1); } },
  fern(t, r, n) { const m = Math.max(5, 9 * n); for (let i = 0; i < m; i++) { const a = i / m * 6.28; t.card([0, .1, 0], 1.6, [Math.cos(a), .75, Math.sin(a)], 'palm', [0, -.8, 0], i % 2 ? '#4f9440' : '#67a84a', .6); } },
  dead(t, r) { t.bark([0, -.3, 0], [.2, 1.8, .1], .2, .12, '#a08f78', 6); t.bark([.2, 1.7, .1], [.9, 3, .3], .1, .03, '#a08f78', 5); t.bark([.2, 1.5, .1], [-.7, 2.5, -.2], .09, .03, '#a08f78', 5); t.bark([.5, 2.2, .2], [.4, 3.1, -.3], .05, .02, '#a08f78', 4); },
  reed(t, r) { for (let i = 0; i < 11; i++) { const a = r() * 6.28, R = r() * .5, h = 1.3 + r() * .9; t.bark([Math.cos(a) * R, -.2, Math.sin(a) * R], [Math.cos(a) * R * 1.4, h, Math.sin(a) * R * 1.4], .025, .012, '#93a552', 3); if (i % 2) t.bark([Math.cos(a) * R * 1.4, h - .1, Math.sin(a) * R * 1.4], [Math.cos(a) * R * 1.45, h + .25, Math.sin(a) * R * 1.45], .05, .04, '#7a5230', 5); } },
  flax(t, r) { for (let i = 0; i < 15; i++) { const a = r() * 6.28, R = r() * .55, h = .8 + r() * .5; t.bark([Math.cos(a) * R, -.1, Math.sin(a) * R], [Math.cos(a) * R * 1.3, h, Math.sin(a) * R * 1.3], .02, .012, '#8ca650', 3); t.ball(.065, { at: [Math.cos(a) * R * 1.3, h, Math.sin(a) * R * 1.3], color: '#6f9be8', uv: SOLID }, 0); } },
  rock(t, r) { const g = new THREE.IcosahedronGeometry(1, 2), p = g.attributes.position; for (let i = 0; i < p.count; i++) { const x = p.getX(i), y = p.getY(i), z = p.getZ(i), k = .72 + vnoise(x * 1.6 + 9, y * 1.6 + z * 2.1, 5) * .55; p.setXYZ(i, x * k * 1.15, Math.max(-.35, y * k * .8), z * k); } const nm = g.attributes.normal; for (let i = 0; i < p.count; i++) { const v = new V(p.getX(i) / 1.3, p.getY(i) / .64, p.getZ(i)), w = vnoise(v.x * 3 + 5, v.y * 3 + v.z * 4, 8) - .5; v.normalize(); nm.setXYZ(i, v.x + w * .7, v.y + w * .4, v.z - w * .7); } t.add(g, { color: '#7b7468', color2: '#a89f90', uv: SOLID }); },
  stump(t) { t.bark([0, -.3, 0], [0, .55, 0], .46, .38, '#8a5a3a', 9); t.cyl(.36, .36, .04, { at: [0, .56, 0], color: '#d9b07c', uv: SOLID }, 9); },
};
const RAD = { gopher: 7, oak: 5, olive: 3, acacia: 5, palm: 6, jungle: 8, pine: 6, bush: 1.2, fern: 1.6, dead: 3, reed: 1.6, flax: 1.2, rock: 1.6, stump: 1 };
const SOLIDR = { gopher: .55, oak: .5, olive: .45, acacia: .4, palm: .35, jungle: .8, pine: .4, dead: .3, rock: .95 };

export class Foliage {
  constructor(scene, terrain, q) {
    this.t = terrain; this.items = []; this.q = q; this.far = [70, 105, 150][q]; this.near = [16, 26, 38][q];
    const map = leafAtlas(); this.mat = patch(new THREE.MeshLambertMaterial({ map, alphaTest: .42, vertexColors: true, side: THREE.DoubleSide }), {
      vPos: `#ifdef USE_INSTANCING
        vec3 ip=instanceMatrix[3].xyz; float sw=max(0.,position.y-.6)*.018*uWind; transformed.x+=sin(uTime*1.3+ip.x*.3+position.y*.35)*sw; transformed.z+=cos(uTime*1.1+ip.z*.3+position.x*.6)*sw*.8;
        transformed.y+=sin(uTime*4.+position.x*3.+ip.z)*.02*uWind*step(.1,sw);
        #endif`,
      fNorm: 'normal=normalize(vNormal);', // sun glow through thin leaves
      fLit: 'outgoingLight+=diffuseColor.rgb*uSunCol*.16;',
    });
    this.kinds = {}; const r = mulberry(11);
    for (const k in TYPES) {
      const mk = n => { const t = new Tree(); TYPES[k](t, r, n); return t.done(); };
      const cap = { gopher: 220, rock: 200, bush: 260, fern: 160, flax: 60, reed: 120 }[k] || 150, L = [mk(q ? 1 : .6), mk(k === 'gopher' ? .62 : .32)].map((g, i) => { const m = new THREE.InstancedMesh(g, this.mat, cap); m.count = 0; m.castShadow = i === 0 && !['reed', 'fern', 'flax'].includes(k); m.receiveShadow = true; m.frustumCulled = false; m.instanceMatrix.setUsage(THREE.DynamicDrawUsage); scene.add(m); return m; });
      this.kinds[k] = { L, cap, items: [] };
    }
    this.scatter(); this.fr = new THREE.Frustum(); this.sph = new THREE.Sphere(); this.pm = new THREE.Matrix4(); this.dirty = 0;
  }
  put(kind, x, z, s, o = {}) { const it = { kind, x, z, y: this.t.y(x, z) - .05, s, ry: hash(x * 99, z * 99) * 6.28, r: (SOLIDR[kind] || 0) * s, fall: 0, fa: 0, grow: 1, hp: 5, ...o }; this.kinds[kind].items.push(it); this.items.push(it); return it; }
  scatter() {
    const t = this.t, r = mulberry(77), pd = (x, z) => { let m = 1e9; for (const L of PATHS) for (let i = 0; i < L.length - 1; i++) { const [ax, az] = L[i], [bx, bz] = L[i + 1], dx = bx - ax, dz = bz - az, u = Math.min(1, Math.max(0, ((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz))); m = Math.min(m, Math.hypot(x - ax - dx * u, z - az - dz * u)); } return m; };
    const clear = [['jabal', 13], ['tubal', 12], ['pits', 13], ['flax', 11], ['caravan', 7], ['altar', 6]], taken = [];
    const MIX = { meadow: [[.045, 'oak'], [.07, 'olive'], [.12, 'bush'], [.135, 'rock']], forest: [[.3, 'gopher'], [.33, 'oak'], [.4, 'bush'], [.43, 'rock']], savannah: [[.06, 'acacia'], [.1, 'bush'], [.125, 'rock']], desert: [[.02, 'palm'], [.04, 'dead'], [.09, 'rock']], jungle: [[.13, 'jungle'], [.22, 'palm'], [.36, 'fern'], [.42, 'bush'], [.44, 'rock']], wetland: [[.16, 'reed'], [.19, 'palm'], [.22, 'bush']], mountain: [[.1, 'pine'], [.2, 'rock']] };
    for (let gz = -HX; gz < HX; gz += 4.4) for (let gx = -HX; gx < HX; gx += 4.4) {
      const x = gx + (r() - .5) * 4, z = gz + (r() - .5) * 4, R = Math.hypot(x, z), roll = r(), sz = r(); if (R > EDGE + 12 || R < 50) continue;
      if (pd(x, z) < 3.4 || clear.some(([p, d]) => Math.hypot(x - PLACES[p][0], z - PLACES[p][1]) < d)) continue; if (Math.hypot((x - PLACES.ararat[0]) * .5, z - PLACES.ararat[1]) < 14) continue;
      const y = t.y(x, z), b = t.biome(x, z); if (y < WATER_Y + (b === 'wetland' ? -.7 : .5)) continue; if (t.slope(x, z) > (b === 'mountain' ? 1.1 : .8)) continue;
      const k = MIX[b].find(m => roll < m[0]); if (!k) continue; if (y < WATER_Y + .5 && k[1] !== 'reed') continue;
      this.put(k[1], x, z, (k[1] === 'rock' ? .5 + sz * sz * 2.2 : .75 + sz * .55) * (R > EDGE ? 1.15 : 1));
    }
    for (let i = 0; i < 26; i++) { const a = i * 2.4, R = 2 + Math.sqrt(i) * 1.7; this.put('flax', PLACES.flax[0] + Math.cos(a) * R, PLACES.flax[1] + Math.sin(a) * R, 1 + r() * .3); }
    for (const sx of [-1, 1]) for (let i = 0; i < 30; i++) { const x = sx * (43 + (i % 5) * 4.3 + r() * 2), z = -45 + Math.floor(i / 5) * 5 + r() * 2.4; if (pd(x, z) > 3 && Math.hypot(x, z) > 45) this.put('gopher', x, z, .8 + r() * .35); } // two groves by the yard, so the first years are not all walking
    for (const [x, z, k, s] of [[-52, -8, 'oak', 1.3], [52, -4, 'olive', 1.4], [47, 11, 'olive', 1.2], [-50, 16, 'olive', 1.2], [-27, 2, 'olive', 1.1]]) this.put(k, x, z, s);
  }
  // Pick the visible ones each frame, near ones in full detail. Cheap: about 1,500 sphere tests.
  update(cam, dt, years) {
    for (const it of this.items) { if (it.fall > 0 && it.fall < 1) { it.fall = Math.min(1, it.fall + dt * (.35 + it.fall * 3)); if (it.fall === 1) { it.gone = years; it.grow = 0; } } else if (it.gone !== undefined && years - it.gone > 7) { it.grow = Math.min(1, it.grow + dt * .12); it.fall = 0; if (it.grow === 1) { it.gone = undefined; it.hp = 5; } } if (it.shake) it.shake = Math.max(0, it.shake - dt * 3); }
    this.fr.setFromProjectionMatrix(this.pm.multiplyMatrices(cam.projectionMatrix, cam.matrixWorldInverse)); const cp = cam.position, F2 = this.far * this.far, N2 = this.near * this.near;
    for (const k in this.kinds) {
      const K = this.kinds[k], c = [0, 0], small = k === 'bush' || k === 'fern' || k === 'reed' || k === 'flax' ? .4 : 1, rad = RAD[k]; if (k === 'stump') continue;
      for (const it of K.items) {
        const d2 = (it.x - cp.x) ** 2 + (it.z - cp.z) ** 2; if (d2 > F2 * small || it.grow <= 0 || d2 < (this.clear || 0)) continue;
        this.sph.center.set(it.x, it.y + rad * .5 * it.s, it.z); this.sph.radius = rad * it.s; if (d2 > 500 && !this.fr.intersectsSphere(this.sph)) continue;
        const l = d2 < N2 ? 0 : 1; if (c[l] >= K.cap) continue; const s = it.s * it.grow * (1 - Math.max(0, d2 / (F2 * small) - .85) * 5); this.place(it, s); K.L[l].setMatrixAt(c[l]++, DU);
      }
      K.L.forEach((m, i) => { m.count = c[i]; m.visible = c[i] > 0; if (c[i]) { m.instanceMatrix.clearUpdateRanges(); m.instanceMatrix.addUpdateRange(0, c[i] * 16); m.instanceMatrix.needsUpdate = true; } });
    }
    const st = this.kinds.stump; let n = 0; for (const it of this.kinds.gopher.items) if (it.gone !== undefined && n < st.cap && (it.x - cp.x) ** 2 + (it.z - cp.z) ** 2 < 3600) { DU.makeScale(it.s, it.s, it.s).setPosition(it.x, it.y, it.z); st.L[0].setMatrixAt(n++, DU); } st.L[0].count = n; st.L[0].visible = n > 0; st.L[0].instanceMatrix.needsUpdate = n > 0; st.L[1].visible = false;
  }
  place(it, s) { E.set(0, it.ry, 0); Qa.setFromEuler(E); if (it.fall || it.shake) { const a = it.fall ? it.fall * it.fall * 1.5 : Math.sin(it.shake * 22) * .02 * it.shake; Qb.setFromAxisAngle(Ax.set(Math.sin(it.fa), 0, -Math.cos(it.fa)), -a); Qa.premultiply(Qb); } DU.compose(P.set(it.x, it.y, it.z), Qa, Sc.set(s, s, s)); }
}
const E = new THREE.Euler(), Qa = new THREE.Quaternion(), Qb = new THREE.Quaternion(), Ax = new V(), P = new V(), Sc = new V(), HX = MAP / 2;

export function makeGrass(q) {
  const N = [5200, 13000, 24000][q], L = [34, 46, 58][q], g = new THREE.InstancedBufferGeometry(), pos = [], idx = [], r = mulberry(5); let k = 0;
  for (let b = 0; b < 4; b++) { const a = b * 1.7 + .3, ox = (r() - .5) * .34, oz = (r() - .5) * .34, h = .55 + r() * .5, w = .035 + r() * .014, lean = .12 + r() * .2, c = Math.cos(a), s = Math.sin(a); for (const [y, ww] of [[0, 1], [.5, .8], [1, .06]]) for (const e of (y === 1 ? [0] : [-1, 1])) pos.push(ox + c * w * ww * e + s * lean * y * y, y * h, oz - s * w * ww * e + c * lean * y * y); idx.push(k, k + 1, k + 2, k + 1, k + 3, k + 2, k + 2, k + 3, k + 4); k += 5; }
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); g.setAttribute('normal', new THREE.Float32BufferAttribute(pos.map((_, i) => i % 3 === 1 ? 1 : 0), 3)); g.setIndex(idx);
  const off = new Float32Array(N * 4); for (let i = 0; i < N; i++) { off[i * 4] = r() * L; off[i * 4 + 1] = r() * L; off[i * 4 + 2] = r(); off[i * 4 + 3] = r(); } g.setAttribute('aO', new THREE.InstancedBufferAttribute(off, 4)); g.instanceCount = N;
  const push = { value: Array.from({ length: 6 }, () => new V(0, -99, 0)) };
  const m = patch(new THREE.MeshLambertMaterial({ side: THREE.DoubleSide }), {
    uniforms: { uL: { value: L }, uPush: push },
    vPars: `attribute vec4 aO; uniform sampler2D uHgt,uCol,uNoise; uniform float uMap,uL; uniform vec3 uFocus; uniform vec3 uPush[6]; varying vec4 vG;`,
    vPos: /* glsl */`
      vec2 c0=aO.xy+floor((uFocus.xz-aO.xy)/uL+.5)*uL; vec2 uv0=c0/uMap+.5+.5/257.; vec4 tc=texture2D(uCol,uv0); float gy=texture2D(uHgt,uv0).r;
      float d=distance(c0,uFocus.xz)/(uL*.5); float vis=step(aO.z,tc.a*1.15)*step(.22,tc.a)*(1.-smoothstep(.7,1.,d)); float an=aO.w*6.283; mat2 R=mat2(cos(an),sin(an),-sin(an),cos(an));
      float patchy=texture2D(uNoise,c0*.03).r; float hh=(.3+aO.w*.36+patchy*.42)*vis; vec3 q=position; q.xz=R*q.xz*(.8+vis*.6); float t=q.y; q.y*=hh;
      float gust=texture2D(uNoise,c0*.012+uTime*vec2(.03,.017)*uWind).r; vec2 bend=vec2(.9,.45)*(gust-.35)*.95*uWind+vec2(sin(uTime*3.+c0.x*2.),cos(uTime*2.6+c0.y*2.))*.05*uWind;
      for(int i=0;i<6;i++){ vec2 e=c0-uPush[i].xz; float l=length(e); bend+=e/max(l,.05)*smoothstep(1.35,.1,l)*1.5*step(-50.,uPush[i].y); q.y*=1.-.55*t*smoothstep(1.1,.0,l)*step(-50.,uPush[i].y); }
      q.xz+=bend*t*t*hh; transformed=vec3(c0.x+q.x,gy+q.y-.03,c0.y+q.z); vec3 gc=tc.rgb*tc.rgb; vG=vec4(gc*mix(.7,1.5,min(t,1.))*(.85+patchy*.35),t); if(aO.w>.93&&t>.8) vG.rgb=mix(vG.rgb,vec3(.95,.86,.55),.45);`,
    fPars: 'varying vec4 vG;', fCol: 'diffuseColor.rgb=vG.rgb;', fNorm: 'normal=normalize(vNormal);', fLit: 'outgoingLight+=vG.rgb*uSunCol*.22*vG.a;',
  });
  const o = new THREE.Mesh(g, m); o.frustumCulled = false; o.receiveShadow = true; o.push = push.value; return o;
}
