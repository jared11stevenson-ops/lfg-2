// Shared maths, noise, global shader uniforms and the material patch helper.
import * as THREE from 'three';

export const V = (x = 0, y = 0, z = 0) => new THREE.Vector3(x, y, z);
export const clamp = (v, a = 0, b = 1) => v < a ? a : v > b ? b : v;
export const lerp = (a, b, t) => a + (b - a) * t;
export const smooth = (a, b, v) => { const t = clamp((v - a) / (b - a)); return t * t * (3 - 2 * t); };
export const damp = (a, b, l, dt) => lerp(a, b, 1 - Math.exp(-l * dt));
export const angDiff = (a, b) => { let d = (b - a) % (Math.PI * 2); if (d > Math.PI) d -= Math.PI * 2; if (d < -Math.PI) d += Math.PI * 2; return d; };
export const dampAng = (a, b, l, dt) => a + angDiff(a, b) * (1 - Math.exp(-l * dt));
export const dist2 = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);
export const yawTo = (a, b) => Math.atan2(b.x - a.x, b.z - a.z);
export const pick = a => a[Math.random() * a.length | 0];
export const rand = (a = 1, b) => b === undefined ? Math.random() * a : a + Math.random() * (b - a);
export function rng(seed) {
  let s = seed >>> 0;
  return () => { s = s + 0x6D2B79F5 | 0; let t = Math.imul(s ^ s >>> 15, 1 | s); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
}

const P = new Uint8Array(512); { const r = rng(77), p = [...Array(256).keys()]; for (let i = 255; i > 0; i--) { const j = r() * (i + 1) | 0;[p[i], p[j]] = [p[j], p[i]]; } for (let i = 0; i < 512; i++) P[i] = p[i & 255]; }
const GX = [1, -1, 1, -1, 1.4, -1.4, 0, 0], GY = [1, 1, -1, -1, 0, 0, 1.4, -1.4];
/** 2D gradient noise in about [-1, 1]. `per` makes it tile. */
export function noise(x, y, per = 256) {
  const xi = Math.floor(x), yi = Math.floor(y), xf = x - xi, yf = y - yi;
  const m = a => ((a % per) + per) % per & 255;
  const x0 = m(xi), x1 = m(xi + 1), y0 = m(yi), y1 = m(yi + 1);
  const u = xf * xf * xf * (xf * (xf * 6 - 15) + 10), v = yf * yf * yf * (yf * (yf * 6 - 15) + 10);
  const g = (a, b, dx, dy) => { const h = P[P[a] + b] & 7; return GX[h] * dx + GY[h] * dy; };
  return lerp(lerp(g(x0, y0, xf, yf), g(x1, y0, xf - 1, yf), u), lerp(g(x0, y1, xf, yf - 1), g(x1, y1, xf - 1, yf - 1), u), v);
}
export function fbm(x, y, o = 4, per = 256) { let a = .5, s = 0; for (let i = 0; i < o; i++) { s += a * noise(x, y, per); x = x * 2; y = y * 2; per *= 2; a *= .5; } return s; }

/** Uniforms shared by reference with every material in the game. */
export const G = {
  uTime: { value: 0 }, uSunDir: { value: V(.4, .6, .3).normalize() }, uSunCol: { value: new THREE.Color(1, .9, .7) },
  uFogSun: { value: new THREE.Color(1, .8, .5) }, uFogH: { value: new THREE.Vector2(.045, 6) }, uNoise: { value: null },
  uWet: { value: 0 }, uWind: { value: 1 }, uFocus: { value: V() }, uNight: { value: 0 },
};
export const GLSL_G = `
uniform float uTime,uWet,uWind,uNight; uniform vec3 uSunDir,uSunCol,uFogSun,uFocus; uniform vec2 uFogH; uniform sampler2D uNoise;
`;
// Height fog with sun in-scatter. rel = world position relative to the camera.
const FOGFN = `
vec3 mistFog(vec3 col, vec3 rel, vec3 fogCol, float dens){
  float d=length(rel); vec3 rd=rel/max(d,.001);
  float k=uFogH.x*rd.y; float od=dens*exp(-max(cameraPosition.y-uFogH.y,-20.)*uFogH.x)*(abs(k)>1e-4?(1.-exp(-clamp(d*k,-40.,40.)))/k:d);
  od+=dens*.12*d;
  float s=max(dot(rd,uSunDir),0.);
  vec3 c=fogCol+uFogSun*(pow(s,5.)*.45+pow(s,40.)*.8);
  return mix(col,c,clamp(1.-exp(-od),0.,1.));
}`;
export const FOG = FOGFN;
const SC = THREE.ShaderChunk;
SC.fog_pars_vertex = `#ifdef USE_FOG\n varying vec3 vFogW;\n#endif`;
SC.fog_vertex = `#ifdef USE_FOG\n vFogW=transpose(mat3(viewMatrix))*mvPosition.xyz;\n#endif`;
SC.fog_pars_fragment = `#ifdef USE_FOG\n uniform vec3 fogColor; uniform float fogDensity; varying vec3 vFogW;\n${FOGFN}\n#endif`;
SC.fog_fragment = `#ifdef USE_FOG\n gl_FragColor.rgb=mistFog(gl_FragColor.rgb,vFogW,fogColor,fogDensity);\n#endif`;

export const GLSL_BUMP = `
vec3 bumpN(vec3 n, vec3 vp, float h, float s){ vec3 dx=dFdx(vp),dy=dFdy(vp); vec3 r1=cross(dy,n), r2=cross(n,dx); float det=dot(dx,r1);
 vec3 g=sign(det)*(dFdx(h)*s*r1+dFdy(h)*s*r2); return normalize(abs(det)*n-g); }`;

let keyN = 0;
/** Patch a built-in material: vp/fp = declarations, vb = after begin_vertex, col/rough/nor/emi = fragment hooks. */
export function patch(mat, o = {}) {
  const key = 'sb' + (keyN++);
  mat.onBeforeCompile = s => {
    Object.assign(s.uniforms, G, o.uniforms || {});
    let v = s.vertexShader, f = s.fragmentShader;
    v = v.replace('#include <common>', '#include <common>\n' + GLSL_G + (o.vp || ''));
    if (o.vn) v = v.replace('#include <beginnormal_vertex>', '#include <beginnormal_vertex>\n' + o.vn);
    if (o.vb) v = v.replace('#include <begin_vertex>', '#include <begin_vertex>\n' + o.vb);
    f = f.replace('#include <common>', '#include <common>\n' + GLSL_G + GLSL_BUMP + (o.fp || ''));
    if (o.col) f = f.replace('#include <color_fragment>', '#include <color_fragment>\n' + o.col);
    if (o.rough) f = f.replace('#include <roughnessmap_fragment>', '#include <roughnessmap_fragment>\n' + o.rough);
    if (o.nor) f = f.replace('#include <normal_fragment_maps>', '#include <normal_fragment_maps>\n' + o.nor);
    if (o.emi) f = f.replace('#include <emissivemap_fragment>', '#include <emissivemap_fragment>\n' + o.emi);
    s.vertexShader = v; s.fragmentShader = f;
  };
  mat.customProgramCacheKey = () => key;
  return mat;
}

/** Tiling RGBA noise: R soft fbm, G fine grain, B cells, A streaks. */
export function makeNoiseTexture(n = 256) {
  const d = new Uint8Array(n * n * 4), r = rng(5), cells = 18, pts = [];
  for (let i = 0; i < cells * cells; i++) pts.push([r(), r()]);
  for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
    const u = x / n, v = y / n, i = (y * n + x) * 4;
    d[i] = clamp(.5 + fbm(u * 6, v * 6, 5, 6) * .85) * 255;
    d[i + 1] = clamp(.5 + fbm(u * 32, v * 32, 3, 32) * .95) * 255;
    let m = 9, cx = u * cells, cy = v * cells, ix = cx | 0, iy = cy | 0;
    for (let a = -1; a < 2; a++) for (let b = -1; b < 2; b++) { const p = pts[((iy + b + cells) % cells) * cells + (ix + a + cells) % cells]; m = Math.min(m, Math.hypot(ix + a + p[0] - cx, iy + b + p[1] - cy)); }
    d[i + 2] = clamp(m) * 255;
    d[i + 3] = clamp(.5 + fbm(u * 40, v * 5, 3, 40) * .9) * 255;
  }
  const t = new THREE.DataTexture(d, n, n); t.wrapS = t.wrapT = THREE.RepeatWrapping; t.magFilter = THREE.LinearFilter; t.minFilter = THREE.LinearMipmapLinearFilter; t.generateMipmaps = true; t.anisotropy = 4; t.needsUpdate = true;
  return t;
}

/** Small geometry accumulator used by props and plants. */
export class Geo {
  constructor() { this.p = []; this.n = []; this.u = []; this.c = []; this.i = []; }
  v(p, n, u, c) { this.p.push(p.x, p.y, p.z); this.n.push(n.x, n.y, n.z); this.u.push(u[0], u[1]); this.c.push(c[0], c[1], c[2]); return this.p.length / 3 - 1; }
  tube(pts, rad, seg = 8, col = [1, 1, 1], o = {}) {
    let up = V(0, 0, 1), base = this.p.length / 3, len = 0;
    for (let k = 0; k < pts.length; k++) {
      const t = (pts[k + 1] || pts[k]).clone().sub(pts[k - 1] || pts[k]).normalize();
      const x = up.clone().cross(t); if (x.lengthSq() < .01) x.set(1, 0, 0).cross(t); x.normalize(); up = t.clone().cross(x);
      if (k) len += pts[k].distanceTo(pts[k - 1]);
      const c = typeof col === 'function' ? col(k / (pts.length - 1)) : col;
      for (let s = 0; s <= seg; s++) {
        const a = s / seg * Math.PI * 2, r = (Array.isArray(rad) ? rad[k] : rad) * (o.wob ? o.wob(a, k / (pts.length - 1)) : 1), n = x.clone().multiplyScalar(Math.cos(a)).addScaledVector(up, Math.sin(a));
        this.v(pts[k].clone().addScaledVector(n, r), n, [s / seg * (o.ur || 1), len * (o.vr || .3)], c);
      }
      if (k) for (let s = 0; s < seg; s++) { const a = base + (k - 1) * (seg + 1) + s, b = a + seg + 1; this.i.push(a, b, a + 1, b, b + 1, a + 1); }
    }
    return this;
  }
  quad(c, x, y, n, uv = [0, 0, 1, 1], col = [1, 1, 1], nf) {
    const b = this.p.length / 3, q = [[-1, -1], [1, -1], [1, 1], [-1, 1]];
    for (const [a, d] of q) { const p = c.clone().addScaledVector(x, a).addScaledVector(y, d); this.v(p, nf ? nf(p) : n, [a < 0 ? uv[0] : uv[2], d < 0 ? uv[1] : uv[3]], col); }
    this.i.push(b, b + 1, b + 2, b, b + 2, b + 3); return this;
  }
  add(g, m, col) { // merge a three geometry
    g = g.clone(); if (m) g.applyMatrix4(m); const b = this.p.length / 3, P = g.attributes.position, N = g.attributes.normal, U = g.attributes.uv, C = g.attributes.color;
    for (let i = 0; i < P.count; i++) { this.p.push(P.getX(i), P.getY(i), P.getZ(i)); this.n.push(N.getX(i), N.getY(i), N.getZ(i)); this.u.push(U ? U.getX(i) : 0, U ? U.getY(i) : 0); C && !col ? this.c.push(C.getX(i), C.getY(i), C.getZ(i)) : this.c.push(...(col || [1, 1, 1])); }
    if (g.index) for (let i = 0; i < g.index.count; i++) this.i.push(b + g.index.getX(i)); else for (let i = 0; i < P.count; i++) this.i.push(b + i);
    return this;
  }
  box(x, y, z, w, h, d, col, ry = 0, rx = 0, rz = 0) { return this.add(new THREE.BoxGeometry(w, h, d), new THREE.Matrix4().compose(V(x, y, z), new THREE.Quaternion().setFromEuler(new THREE.Euler(rx, ry, rz)), V(1, 1, 1)), col); }
  done() {
    const g = new THREE.BufferGeometry(), f = (a, n) => new THREE.Float32BufferAttribute(a, n);
    g.setAttribute('position', f(this.p, 3)); g.setAttribute('normal', f(this.n, 3)); g.setAttribute('uv', f(this.u, 2)); g.setAttribute('color', f(this.c, 3)); g.setIndex(this.i); return g;
  }
}
