// Athlete meshes: unpacking, per-player team materials, bone palette upload.
import * as THREE from 'three';
import { BONES, NB, B, ARM_DIR, UPPER, FORE } from './rig.js';
import { META, DATA } from '../../assets/characters.js';

const raw = Uint8Array.from(atob(DATA), c => c.charCodeAt(0)).buffer;
function unpack(m) {
  const P = new Uint16Array(raw, m.p, m.n * 3), p = new Float32Array(m.n * 3);
  for (let i = 0; i < p.length; i++) p[i] = m.lo[i % 3] + P[i] / 65535 * (m.hi[i % 3] - m.lo[i % 3]);
  const attrs = { position: new THREE.BufferAttribute(p, 3), normal: new THREE.BufferAttribute(new Int8Array(raw, m.nr, m.n * 3), 3, true),
    skinIndex: new THREE.BufferAttribute(new Uint8Array(raw, m.si, m.n * 4), 4), skinWeight: new THREE.BufferAttribute(new Uint8Array(raw, m.sw, m.n * 4), 4, true),
    region: new THREE.BufferAttribute(Float32Array.from(new Uint8Array(raw, m.r, m.n)), 1), ao: new THREE.BufferAttribute(new Uint8Array(raw, m.ao, m.n), 1, true) };
  return [[m.i0, m.c0], [m.i1, m.c1]].map(([o, c]) => { const g = new THREE.BufferGeometry(); for (const k in attrs) g.setAttribute(k, attrs[k]); g.setIndex(new THREE.BufferAttribute(new Uint16Array(raw, o, c), 1)); g.boundingSphere = new THREE.Sphere(new THREE.Vector3(0, .9, 0), 1.6); return g; });
}
let bodies, hairs;
export function geometry() { bodies ??= META.bodies.map(unpack); hairs ??= META.hair.map(unpack); return { bodies, hairs }; }

const lum = c => c.r * .3 + c.g * .59 + c.b * .11;
/** Jersey print: big back number and name, small front number and crest. */
function jerseyPrint(team, info) {
  const c = document.createElement('canvas'); c.width = 512; c.height = 256; const g = c.getContext('2d');
  g.clearRect(0, 0, 512, 256); g.textAlign = 'center'; g.fillStyle = '#fff'; g.textBaseline = 'middle';
  g.font = '800 34px Archivo, Arial, sans-serif'; g.fillText(info.last.toUpperCase(), 128, 32, 210);
  g.font = 'italic 900 170px Archivo, Arial, sans-serif'; g.fillText(info.num, 128, 146, 190);
  g.font = '800 30px Archivo, Arial, sans-serif'; g.fillText(team.name.toUpperCase(), 384, 70, 190);
  g.font = 'italic 900 88px Archivo, Arial, sans-serif'; g.fillText(info.num, 384, 140, 150);
  const t = new THREE.CanvasTexture(c); t.anisotropy = 4; t.generateMipmaps = true; return t;
}

const VERT_HEAD = `attribute float region; attribute float ao; varying vec3 vRest; varying float vRegion; varying float vAo;
uniform vec4 uFace; uniform float uBulk, uFlut, uCloth, uMouth; uniform vec3 uSway;\n#include <common>`;
// Everyone shares two sculpts; faces, frames and moving cloth are shaped here, before skinning.
const VERT_SHAPE = `#include <begin_vertex>
vRest = position; vRegion = region; vAo = ao;
{ float rg = floor(region + .5); vec3 p = position; float ax = abs(p.x); bool hd = p.y > 1.505 && ax < .2;
  if (hd) {
    float hy = (p.y - 1.558) / 1.13 + 1.60, hz = (p.z - .004) / 1.13, hx = p.x / 1.13, front = smoothstep(-.01, .05, hz);
    transformed.x *= 1. + uFace.w * .5 * smoothstep(1.56, 1.62, hy);
    if (rg < 6.5) {
      float jaw = smoothstep(1.675, 1.605, hy) * smoothstep(1.545, 1.585, hy); transformed.x *= 1. + uFace.x * jaw;
      transformed.y -= uFace.y * smoothstep(1.64, 1.585, hy) * smoothstep(1.55, 1.58, hy) * front;
      float nose = smoothstep(.026, .012, abs(hx)) * smoothstep(.080, .100, hz) * smoothstep(1.632, 1.648, hy) * smoothstep(1.70, 1.675, hy);
      transformed.x *= 1. + uFace.z * nose; transformed.z += uFace.z * .010 * nose;
      transformed.y -= uMouth * .017 * smoothstep(1.6135, 1.6095, hy) * smoothstep(1.55, 1.585, hy) * front;
    } else if (rg < 7.5) { float tail = smoothstep(1.70, 1.52, p.y) * smoothstep(-.02, -.12, p.z); transformed += (uSway * 2.6 + vec3(sin(uCloth * 9. + p.y * 9.) * uFlut * 2., 0., 0.)) * tail; }
  } else {
    float arm = (ax - .172) * .6428 - (p.y - 1.412) * .766, limb = rg < .5 ? .55 * (1. - smoothstep(.42, .52, arm) * step(.25, ax)) * smoothstep(1.50, 1.44, p.y) : rg < 1.5 ? 1. : rg < 2.5 ? .85 : rg < 3.5 ? .45 : 0.;
    transformed += normal * uBulk * limb;
    float k = rg > .5 && rg < 1.5 ? smoothstep(1.14, .86, p.y) * step(ax, .26) : rg > 1.5 && rg < 2.5 ? smoothstep(.80, .57, p.y) * .8 : 0.;
    if (k > 0.) { float l = length(uSway) + 1e-4, away = max(0., dot(normal, uSway / l)); transformed += uSway * k * (.18 + .82 * away) + normal * k * uFlut * (sin(uCloth * 19. + p.y * 31. + p.x * 17.) * .6 + .5); }
    else if (rg > .5 && rg < 1.5) transformed += normal * uFlut * .35 * smoothstep(.10, .17, arm) * (sin(uCloth * 23. + p.z * 40.) * .5 + .5);
  } }`;
const FRAG_HEAD = `
varying vec3 vRest; varying float vRegion; varying float vAo;
uniform vec3 uPrimary, uSecondary, uShorts, uAccent, uSkin, uHair, uShoe, uInk; uniform sampler2D uPrint; uniform float uGhost, uPattern, uSleeve, uWet, uMud, uBeard, uBlink, uMouth;
float h31(vec3 p){ p = fract(p * .1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float vn(vec3 p){ vec3 i = floor(p), f = fract(p); f = f*f*(3.-2.*f);
  return mix(mix(mix(h31(i),h31(i+vec3(1,0,0)),f.x),mix(h31(i+vec3(0,1,0)),h31(i+vec3(1,1,0)),f.x),f.y),mix(mix(h31(i+vec3(0,0,1)),h31(i+vec3(1,0,1)),f.x),mix(h31(i+vec3(0,1,1)),h31(i+vec3(1,1,1)),f.x),f.y),f.z); }
float edge(float d){ float w = fwidth(d) * .75 + 1e-5; return smoothstep(-w, w, d); }
vec3 jerseyColor(vec3 r, float arm){
  vec3 c = uPrimary; float sl = edge(arm - .148) * step(.2, abs(r.x));
  float t = r.y; float ax = abs(r.x);
  if (uPattern < 1.5) c = mix(c, uSecondary, edge(.018 - abs(t - 1.155)) + edge(.007 - abs(t - 1.118)));
  else if (uPattern < 2.5) c = mix(c, uSecondary, edge(ax - .118 - (1.3 - t) * .10) * step(1.2, t));
  else if (uPattern < 3.5) c = mix(c, uSecondary, edge(t - 1.392 + ax * .12));
  else if (uPattern < 4.5) c = mix(c, uSecondary, edge(.028 - abs(t - 1.17 - r.x * .62)) + edge(.009 - abs(t - 1.105 - r.x * .62)));
  else c = mix(c, uSecondary, smoothstep(1.22, .90, t) * step(.5, fract((r.x + t * .5) * 26. + .25) ) * .85);
  c = mix(c, uAccent, sl);
  float neck = length(vec3(r.x, (r.y - 1.468) * 1.2, r.z - .01)); c = mix(c, uAccent, edge(.086 - neck));
  return c;
}
vec4 surf; 
vec4 athlete(){
  vec3 r = vRest; float reg = floor(vRegion + .5); float ax = abs(r.x);
  float arm = dot(vec3(ax - .172, r.y - 1.412, 0.), vec3(${ARM_DIR[0]}, ${ARM_DIR[1]}, 0.));
  vec3 c; float rough = .7; bool onHead = r.y > 1.50;
  if (onHead && ax < .16) { r = vec3(r.x / 1.13, (r.y - 1.60 - (-.042)) / 1.13 + 1.60, (r.z - .004) / 1.13); ax = abs(r.x); }
  if (reg < .5) {
    c = uSkin; rough = .52;
    if (onHead) {
      float lips = smoothstep(.0225, .017, length(vec2(ax, (r.y - 1.613) * 2.0))) * smoothstep(.078, .088, r.z);
      c = mix(c, c * vec3(.80, .56, .53) + vec3(.02, .0, .0), lips * .7);
      float blush = smoothstep(.034, .008, length(vec3(ax - .040, r.y - 1.650, r.z - .075))) + smoothstep(.022, .006, length(r - vec3(0., 1.653, .112))) + smoothstep(.03, .01, abs(ax - .083)) * .7;
      c *= mix(vec3(1.), vec3(1.04, .90, .86), clamp(blush, 0., 1.) * .4);
      float line = smoothstep(.0032, .001, abs(length(vec2(ax - .0305, r.y - 1.681)) - .0175)) * step(1.681, r.y) * step(.07, r.z); c *= 1. - line * .55;
      float jawl = smoothstep(1.652, 1.628, r.y + max(0., .05 - ax) * .10) * smoothstep(1.555, 1.585, r.y) * smoothstep(-.012, .02, r.z) * (1. - smoothstep(.024, .019, length(vec2(ax, (r.y - 1.6125) * 2.1))));
      jawl = max(jawl, smoothstep(.0045, .002, abs(r.y - 1.6285 + ax * .10)) * smoothstep(.030, .024, ax) * step(.07, r.z)); c = mix(c, uHair * (.55 + .5 * vn(r * vec3(330., 130., 330.))), clamp(jawl, 0., 1.) * uBeard);
      float gape = smoothstep(.0052, .003, abs(r.y - 1.6122)) * smoothstep(.024, .018, ax) * step(.07, r.z) * smoothstep(.15, .5, uMouth); c = mix(c, mix(vec3(.10, .015, .015), vec3(.78, .75, .70), step(1.6126, r.y)), gape);
    } else {
      float slv = edge(arm - .14) * (1. - edge(arm - ${(UPPER + FORE - .01).toFixed(3)})) * step(.5, uSleeve) * step(0., r.x) * step(.2, ax);
      c = mix(c, uSecondary * .9, slv); rough = mix(rough, .75, slv);
      float knuck = smoothstep(${(UPPER + FORE + .05).toFixed(3)}, ${(UPPER + FORE + .16).toFixed(3)}, arm); c *= mix(vec3(1.), vec3(1.03, .90, .86), knuck);
    }
    c *= .96 + .08 * vn(r * 60.);
  } else if (reg < 1.5) {
    c = jerseyColor(r, arm); rough = .82;
    vec2 uv = vec2(r.z < 0. ? .25 - r.x / .60 : .75 + r.x / .60, (r.y - 1.075) / .31);
    if (ax < .149 && uv.y > 0. && uv.y < 1.) { bool ok = r.z < 0. ? (uv.x > .01 && uv.x < .49) : (uv.x > .51 && uv.x < .99); if (ok) { float a = texture2D(uPrint, uv).a; c = mix(c, uInk, a * smoothstep(.0, .03, abs(r.z))); } }
    float weave = vn(r * vec3(420., 420., 420.)); c *= .94 + .10 * weave;
  } else if (reg < 2.5) { if (r.y > .892) discard; c = uShorts; float s = edge(.013 - abs(r.z + .004)) * step(.12, ax); c = mix(c, uAccent, s); c = mix(c, uPrimary, edge(.592 - r.y)); c *= .94 + .1 * vn(r * 380.); rough = .85; }
  else if (reg < 3.5) { c = mix(vec3(.93), uPrimary, edge(.012 - abs(r.y - .262)) + edge(.005 - abs(r.y - .240))); c *= .9 + .12 * vn(r * vec3(300., 500., 300.)); rough = .95; }
  else if (reg < 4.5) {
    c = uShoe; float sole = 1. - edge(r.y - .024); c = mix(c, vec3(.93), sole);
    c = mix(c, uAccent, edge(.010 - abs(r.y - .052 - r.z * .16 + .012)) * (1. - sole) * step(.018, ax - .09 + .03) );
    c = mix(c, vec3(.92), step(.082, r.y - max(0., r.z) * -.40) * step(.02, r.z) * step(abs(ax - .1), .017) * .8); rough = .55;
  } else if (reg < 5.5) {
    vec2 e = vec2(ax - .0300, r.y - 1.6806); float d = length(e); c = vec3(.80, .79, .77) * (1. - .35 * smoothstep(.0, .012, e.y));
    c = mix(c, mix(vec3(.23, .13, .07), vec3(.30, .20, .11), smoothstep(.006, .003, d)), smoothstep(.0094, .0086, d)); c = mix(c, vec3(.015), smoothstep(.0046, .0040, d));
    c = mix(c, vec3(1.), smoothstep(.0022, .0014, length(e - vec2(.0022, .0026)))); rough = .12;
    float lid = edge(e.y - mix(.0085, -.0125, uBlink)); c = mix(c, uSkin * .88, lid); rough = mix(rough, .5, lid);
  } else if (reg < 6.5) { c = uHair * .8; rough = .9; }
  else if (reg < 7.5) { c = uHair * (.72 + .5 * vn(r * vec3(210., 40., 210.))); rough = .62; }
  else { c = uAccent; rough = .8; }
  // Grass stain and dirt build up on whoever has been laying out.
  float mud = uMud * smoothstep(.42, .75, vn(r * 13.) * .7 + vn(r * 41.) * .4) * step(.0, 1.52 - r.y); c = mix(c, vec3(.16, .15, .07), mud * .55);
  rough = mix(rough, .28, uWet * .7); c *= mix(1., .80, uWet);
  return vec4(c, rough);
}
#include <common>`;

export function athleteMaterial(team, info, { away = false } = {}) {
  const col = s => new THREE.Color(s), m = new THREE.MeshStandardMaterial({ roughness: .8, metalness: 0 });
  let pri = col(team.primary), sec = col(team.secondary), acc = col(team.accent);
  if (away) { const p = pri; pri = lum(sec) > lum(p) ? sec : col('#f1f1ee'); sec = p; if (lum(sec) > .75) sec = col('#2a2d33'); if (Math.abs(lum(acc) - lum(pri)) < .15) acc = p.clone(); }
  const ink = Math.abs(lum(pri) - lum(sec)) > .34 ? sec.clone() : col(lum(pri) > .4 ? '#16181c' : '#ffffff');
  const U = m.userData.u = { uPrimary: { value: pri }, uSecondary: { value: sec }, uAccent: { value: acc }, uShorts: { value: team.pattern === 3 && !away ? pri.clone().multiplyScalar(.42) : sec }, uInk: { value: ink }, uSkin: { value: col(info.look.skin) }, uHair: { value: col(info.look.hair) },
    uShoe: { value: col(['#f4f4f2', '#1c1d21', team.accent, '#ff5a36', '#e9f04a'][info.num % 5]) }, uPrint: { value: jerseyPrint(team, info) }, uPattern: { value: team.pattern }, uSleeve: { value: info.look.sleeve ? 1 : 0 }, uWet: { value: 0 }, uMud: { value: 0 },
    uBeard: { value: info.look.beard || 0 }, uBlink: { value: 0 }, uMouth: { value: 0 }, uFace: { value: new THREE.Vector4(...(info.look.face || [0, 0, 0, 0])) }, uBulk: { value: info.look.bulk || 0 }, uSway: { value: new THREE.Vector3() }, uGhost: { value: 1 }, uFlut: { value: 0 }, uCloth: { value: 0 } };
  m.onBeforeCompile = s => {
    Object.assign(s.uniforms, U);
    s.vertexShader = s.vertexShader.replace('#include <common>', VERT_HEAD).replace('#include <begin_vertex>', VERT_SHAPE);
    s.fragmentShader = s.fragmentShader.replace('#include <common>', FRAG_HEAD)
      .replace('#include <color_fragment>', 'if (uGhost < .999 && fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(.06711056, .00583715)))) >= uGhost) discard; vec4 ath = athlete(); diffuseColor.rgb = ath.rgb * mix(.55, 1., vAo);')
      .replace('#include <roughnessmap_fragment>', 'float roughnessFactor = ath.a;')
      .replace('#include <normal_fragment_maps>', `
        { float rg = floor(vRegion + .5); if (rg > .5 && rg < 2.5) { // cloth folds
            vec3 q = vRest * vec3(17., 9., 17.); float e = .12;
            float n0 = vn(q) + .5 * vn(q * 2.3), nx = vn(q + vec3(e,0,0)) + .5 * vn((q + vec3(e,0,0)) * 2.3), ny = vn(q + vec3(0,e,0)) + .5 * vn((q + vec3(0,e,0)) * 2.3);
            normal = normalize(normal + (viewMatrix * vec4((n0 - nx) * 1.7, (n0 - ny) * 1.1, 0., 0.)).xyz); }
          else if (rg > 6.5 && rg < 7.5) { float n = vn(vRest * vec3(260., 36., 260.)) - .5; normal = normalize(normal + vec3(n, n * .4, 0.) * .55); } }`)
      .replace('#include <aomap_fragment>', `
        reflectedLight.indirectDiffuse *= vAo; reflectedLight.indirectSpecular *= vAo * vAo;
        { vec3 V = normalize(vViewPosition); float fr = pow(1. - saturate(dot(normal, V)), 3.); float rg = floor(vRegion + .5);
          float sk = 1. - step(.5, rg); // light bleeding through skin at the terminator, and a cool sky rim on everything
          reflectedLight.indirectDiffuse += diffuseColor.rgb * (sk * vec3(.09, .035, .022) * vAo + fr * .34 * (.4 + ambientLightColor)); }`);
  };
  m.customProgramCacheKey = () => 'athlete-8';
  return m;
}

const REST = BONES.map(b => b[2]);
export class Athlete {
  constructor(team, info, opts = {}) {
    const { bodies, hairs } = geometry(); this.info = info; this.team = team;
    this.mat = athleteMaterial(team, info, opts); this.pal = new Float32Array(NB * 16);
    const bones = REST.map(() => { const b = new THREE.Bone(); b.matrixAutoUpdate = b.matrixWorldAutoUpdate = false; return b; });
    this.skel = new THREE.Skeleton(bones, REST.map(r => new THREE.Matrix4().makeTranslation(-r[0], -r[1], -r[2])));
    this.group = new THREE.Group(); this.lods = bodies[info.fem ? 1 : 0];
    this.mesh = new THREE.SkinnedMesh(this.lods[0], this.mat); this.mesh.bindMode = THREE.DetachedBindMode; this.mesh.bind(this.skel, new THREE.Matrix4());
    this.mesh.frustumCulled = false; this.mesh.castShadow = this.mesh.receiveShadow = true; this.group.add(this.mesh);
    // Hair and headwear share the skeleton so replays need no extra bookkeeping.
    this.hair = []; const add = i => { const h = new THREE.SkinnedMesh(hairs[i][0], this.mat); h.bindMode = THREE.DetachedBindMode; h.bind(this.skel, new THREE.Matrix4()); h.frustumCulled = false; h.castShadow = true; h.receiveShadow = true; h.userData.i = i; this.group.add(h); this.hair.push(h); };
    add(info.look.style); if (info.look.band && info.look.style !== 6 && info.look.style !== 2) add(7);
    this.lod = 0;
  }
  setLod(l) { if (l === this.lod) return; this.lod = l; this.mesh.geometry = this.lods[l]; const { hairs } = geometry(); for (const h of this.hair) h.geometry = hairs[h.userData.i][l]; }
  /** pose: Float32Array(NB*7) of world position + quaternion per bone; scale: uniform body scale. */
  apply(pose, scale) {
    const e = _m.elements, bones = this.skel.bones;
    for (let i = 0; i < NB; i++) {
      const o = i * 7; _p.set(pose[o], pose[o + 1], pose[o + 2]); _q.set(pose[o + 3], pose[o + 4], pose[o + 5], pose[o + 6]); _s.setScalar(i === B.head ? scale * .91 : scale);
      bones[i].matrixWorld.compose(_p, _q, _s);
    }
  }
  /** Thin out someone standing between the lens and the play. */
  ghost(k) { this.mat.userData.u.uGhost.value = k; }
  /** Cloth lag, blinking and expression. `a` is the Animator, `happy` opens the mouth. */
  live(dt, a, p, happy) {
    const u = this.mat.userData.u, c = Math.cos(a.yaw), s = Math.sin(a.yaw), lx = p.vx * c - p.vz * s, lz = p.vx * s + p.vz * c, al = a.ax * c - a.az * s, af = a.ax * s + a.az * c, sp = Math.hypot(lx, lz), k = 1 - Math.exp(-9 * dt), w = u.uSway.value;
    _p.set(-lx * .0036 - al * .0016, Math.min(.03, Math.max(0, -p.vy) * .006 + sp * .0010) + Math.sin(a.phi * 12.566) * .0012 * Math.min(1, sp / 4), -lz * .0044 - af * .0016); w.lerp(_p, k); const l = w.length(); if (l > .055) w.multiplyScalar(.055 / l);
    u.uFlut.value = .0009 + Math.min(1, sp / 8) * .0065; u.uCloth.value = (u.uCloth.value + dt * (.35 + sp * .16)) % 62.83;
    this.bl = (this.bl ?? Math.random() * 4) - dt; if (this.bl < 0) this.bl = 1.6 + Math.random() * 3.6; u.uBlink.value = this.bl < .13 ? Math.sin(this.bl / .13 * Math.PI) : p.act === 'layout' ? .35 : 0;
    const eff = happy ? 1 : p.act === 'layout' || p.act === 'jump' ? .8 : sp > 6.5 ? .35 : p.stamina < .3 ? .4 : 0; u.uMouth.value += (eff - u.uMouth.value) * k;
  }
  dispose() { this.mat.userData.u.uPrint.value.dispose(); this.mat.dispose(); this.skel.dispose(); }
}
const _m = new THREE.Matrix4(), _p = new THREE.Vector3(), _q = new THREE.Quaternion(), _s = new THREE.Vector3();
