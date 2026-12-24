// Island-valley heightfield, splat masks and the ground material.
import * as THREE from 'three';
import { V, G, patch, clamp, lerp, smooth, noise, fbm } from './core.js';

export const SIZE = 480, CELL = 1.5, N = SIZE / CELL + 1, WATER = 1.6, HALF = SIZE / 2;
export const SITES = {
  camp: { x: 0, z: 0, r: 25, h: 8 }, ring: { x: -88, z: -78, r: 19, h: 14 }, poach: { x: -112, z: 98, r: 30, h: 9 },
  grove: { x: -8, z: -92, r: 16, h: 9.5, soft: 1 }, bamboo: { x: -122, z: 10, r: 30, h: 10, soft: 1 }, falls: { x: 32, z: -136, r: 9, h: 3.4 }, fire: { x: 50, z: 66, r: 20, h: 7, soft: 1 }, overlook: { x: 4, z: 158, r: 10, h: 27 },
};
export const riverX = z => 70 + 24 * Math.sin(z * .021 + .6) + 9 * Math.sin(z * .053);
const RZ0 = -163, LAKE = { x: riverX(118), z: 118, r: 38 };
const segs = [];
{ const S = SITES, P = (a, b, w = 1.7) => segs.push([a.x, a.z, b.x, b.z, w]); P(S.camp, S.ring); P(S.camp, S.poach); P(S.camp, S.grove); P(S.grove, S.falls); P(S.camp, S.bamboo); P(S.camp, S.fire); P(S.fire, S.overlook); P(S.fire, { x: 78, z: 72 }); }
export function pathDist(x, z) { let m = 99; for (const [ax, az, bx, bz, w] of segs) { const dx = bx - ax, dz = bz - az, t = clamp(((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz)), wob = noise(x * .07, z * .07) * 4 * Math.sin(t * Math.PI); m = Math.min(m, Math.abs(Math.hypot(x - ax - dx * t, z - az - dz * t) + wob) - w); } return m; }

function raw(x, z) {
  const r = Math.hypot(x, z), n = fbm(x * .013 + 9, z * .013 + 4, 4);
  let h = 9 + n * 17 + fbm(x * .06, z * .06, 3) * 2.2; h = Math.max(h, 4 + n * 2);
  const rim = smooth(168, 246, r + n * 34); h += rim * rim * 92 + rim * Math.abs(fbm(x * .025, z * .025, 4)) * 60;
  h += smooth(40, 14, Math.hypot(x - 4, z - 158)) * 20;
  const rx = riverX(z), rd = Math.abs(x - rx), cl = smooth(RZ0 + 4, RZ0 - 4, z) * (1 - smooth(26, 62, rd)); h += cl * 26;
  const bed = z > RZ0 ? 1 : 0, wob = noise(x * .12, z * .12) * 2.2;
  const lk = Math.hypot(x - LAKE.x, z - LAKE.z) - LAKE.r + 6 + wob * 2, pool = Math.hypot(x - riverX(-154), z + 153) - 7;
  const d = Math.min(bed && z < LAKE.z ? rd + wob : 99, lk + 6, pool + 6);
  h = lerp(h, Math.min(h, 3), 1 - smooth(7, 26, d)); h = lerp(h, -1.4, 1 - smooth(3.5, 10, d));
  const pd = pathDist(x, z); h -= .16 * (1 - smooth(-.5, 1.6, pd));
  for (const k in SITES) { const s = SITES[k], D = Math.hypot(x - s.x, z - s.z), t = (1 - smooth(s.r, s.r * 1.9, D)); if (t > 0 && D < s.r * 2) h = lerp(h, s.h + (s.soft ? n * 2.4 : fbm(x * .1, z * .1, 2) * .5), t); }
  return h;
}
const HG = new Float32Array(N * N);
export function H(x, z) {
  const gx = clamp((x + HALF) / CELL, 0, N - 1.001), gz = clamp((z + HALF) / CELL, 0, N - 1.001), i = gx | 0, j = gz | 0, u = gx - i, v = gz - j, k = j * N + i;
  const a = HG[k], b = HG[k + 1], c = HG[k + N], d = HG[k + N + 1]; return u + v < 1 ? a + (b - a) * u + (c - a) * v : d + (c - d) * (1 - u) + (b - d) * (1 - v);
}
export function normalAt(x, z, o = V()) { const e = 1; return o.set(H(x - e, z) - H(x + e, z), 2 * e, H(x, z - e) - H(x, z + e)).normalize(); }
export const slopeAt = (x, z) => Math.hypot(H(x + 1, z) - H(x - 1, z), H(x, z + 1) - H(x, z - 1)) / 2;

export function* buildTerrain(scene) {
  for (let j = 0; j < N; j++) { for (let i = 0; i < N; i++) HG[j * N + i] = raw(i * CELL - HALF, j * CELL - HALF); if (j % 40 === 0) yield; }
  const nor = new Float32Array(N * N * 3), mask = new Float32Array(N * N * 3), half = new Uint16Array(N * N * 4), hf = THREE.DataUtils.toHalfFloat, t = V();
  for (let j = 0; j < N; j++) {
    for (let i = 0; i < N; i++) {
      const k = j * N + i, x = i * CELL - HALF, z = j * CELL - HALF; normalAt(x, z, t); nor.set([t.x, t.y, t.z], k * 3); const sl = 1 - t.y, h = HG[k];
      let path = 1 - smooth(-.4, 1.9, pathDist(x, z) + noise(x * .4, z * .4) * .8), litter = smooth(-.05, .35, noise(x * .035 + 50, z * .035)), bam = 1 - smooth(22, 38, Math.hypot(x - SITES.bamboo.x, z - SITES.bamboo.z));
      for (const s of ['camp', 'ring', 'poach']) { const S = SITES[s]; path = Math.max(path, (1 - smooth(S.r * .55, S.r * 1.05, Math.hypot(x - S.x, z - S.z) + noise(x * .15, z * .15) * 7)) * (s === 'camp' ? .72 : .92)); }
      litter = Math.max(litter * .8, bam); mask.set([path, litter, clamp(sl * 3)], k * 3);
      const gr = clamp(1 - path * 1.35) * (1 - smooth(.1, .3, sl)) * smooth(WATER + .4, WATER + 1.3, h) * (1 - bam * .75) * (.45 + .55 * smooth(-.4, .2, noise(x * .05, z * .05 + 90))) * (1 - smooth(200, 225, Math.hypot(x, z)));
      half[k * 4] = hf(h); half[k * 4 + 1] = hf(gr); half[k * 4 + 2] = hf(litter); half[k * 4 + 3] = hf(1);
    } if (j % 60 === 0) yield;
  }
  const hm = new THREE.DataTexture(half, N, N, THREE.RGBAFormat, THREE.HalfFloatType); hm.magFilter = hm.minFilter = THREE.LinearFilter; hm.needsUpdate = true; G.uHM = { value: hm };
  const mat = patch(new THREE.MeshStandardMaterial({ roughness: .95 }), {
    vp: 'attribute vec3 aMask; varying vec3 vM,vW,vWN;', vb: 'vM=aMask; vW=position; vWN=normal;', fp: 'varying vec3 vM,vW,vWN; float gH,gR;',
    col: `vec4 n1=texture2D(uNoise,vW.xz*.021), n2=texture2D(uNoise,vW.xz*.11), n3=texture2D(uNoise,vW.xz*.47), nf=texture2D(uNoise,vW.xz*1.7);
      vec3 grass=mix(vec3(.052,.082,.018),vec3(.105,.125,.03),n1.r)*(.55+.9*n3.r); grass=mix(grass,vec3(.12,.1,.035),smoothstep(.55,.8,n2.r)*.5);
      vec3 dirt=mix(vec3(.052,.036,.021),vec3(.12,.082,.047),n2.r*.6+n1.g*.5)*(.55+.8*n3.r); dirt=mix(dirt,vec3(.045,.062,.018),smoothstep(.52,.72,n1.r*.6+n2.g*.5)*.7); dirt=mix(dirt,vec3(.12,.07,.028)*(.5+nf.a),smoothstep(.56,.7,n3.a)*.55);
      vec3 lit=mix(vec3(.085,.05,.022),vec3(.17,.1,.04),n3.a)*(.55+.9*nf.b); lit=mix(lit,vec3(.05,.07,.02),smoothstep(.5,.7,n2.g)*.6);
      vec3 rx=texture2D(uNoise,vW.zy*vec2(.05,.09)).rgb*abs(vWN.x)+texture2D(uNoise,vW.xy*vec2(.05,.09)).rgb*abs(vWN.z)+n2.rgb*vWN.y; vec3 rock=mix(vec3(.06,.06,.058),vec3(.2,.185,.165),rx.r)*(.55+.8*rx.g); rock=mix(rock,vec3(.06,.085,.022),smoothstep(.45,.7,n2.r+vWN.y*.25-.1)*.8);
      float e=(n3.r-.5)*.7; vec3 c=grass; gH=n3.r*.5+nf.r*.25; c=mix(c,lit,smoothstep(.3,.7,vM.y+e)); float pw=smoothstep(.3,.7,vM.x+e); c=mix(c,dirt,pw); gH=mix(gH,n3.r*.45+nf.g*.12,pw);
      float rw=smoothstep(.3,.62,vM.z+e*.5); c=mix(c,rock,rw); gH=mix(gH,rx.r*1.4+rx.b*.5,rw);
      float sh=1.-smoothstep(1.9,3.1,vW.y+e); vec3 sand=mix(vec3(.12,.092,.06),vec3(.2,.165,.11),n3.r)*(.6+.6*nf.g); c=mix(c,sand,sh); float w=max(uWet*.75,1.-smoothstep(1.55,2.05,vW.y+e*.3)); c*=mix(1.,.5,w); c*=smoothstep(-2.5,1.6,vW.y)*.7+.3;
      float pud=uWet*smoothstep(.55,.4,n2.r)*vWN.y*step(.96,vWN.y); gR=mix(mix(.97,.8,rw),.42,w); gR=mix(gR,.06,pud); gH*=1.-pud; c*=1.-pud*.45; diffuseColor.rgb=c;`,
    rough: 'roughnessFactor=gR;', nor: 'float bf=exp(-length(vViewPosition)*.035); normal=bumpN(normal,-vViewPosition,gH,.11*bf);',
  });
  const C = 32, nc = (N - 1) / C, gp = new THREE.Group();
  for (let cz = 0; cz < nc; cz++) for (let cx = 0; cx < nc; cx++) {
    const P = [], Nn = [], M = [], I = [];
    for (let j = 0; j <= C; j++) for (let i = 0; i <= C; i++) { const gi = cx * C + i, gj = cz * C + j, k = gj * N + gi; P.push(gi * CELL - HALF, HG[k], gj * CELL - HALF); Nn.push(nor[k * 3], nor[k * 3 + 1], nor[k * 3 + 2]); M.push(mask[k * 3], mask[k * 3 + 1], mask[k * 3 + 2]); }
    for (let j = 0; j < C; j++) for (let i = 0; i < C; i++) { const a = j * (C + 1) + i; I.push(a, a + C + 1, a + 1, a + 1, a + C + 1, a + C + 2); }
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); g.setAttribute('normal', new THREE.Float32BufferAttribute(Nn, 3)); g.setAttribute('aMask', new THREE.Float32BufferAttribute(M, 3)); g.setIndex(I);
    const m = new THREE.Mesh(g, mat); m.receiveShadow = true; m.castShadow = false; m.matrixAutoUpdate = false; gp.add(m);
  }
  scene.add(gp);
}
