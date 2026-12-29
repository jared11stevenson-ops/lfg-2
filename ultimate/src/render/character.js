// Athletes: real human sculpts with draped kit, photographed skin, hair cards, and per-player team colours.
import * as THREE from 'three';
import { BONES, NB, B, ARM_DIR, UPPER, FORE } from './rig.js';
import { META, DATA } from '../../assets/characters.js';
import { SKIN } from '../sim/teams.js';

const raw = Uint8Array.from(atob(DATA), c => c.charCodeAt(0)).buffer, A = META.A, KIND = { uint16: Uint16Array, uint8: Uint8Array, int8: Int8Array };
const arr = n => { const a = A[n]; return new KIND[a.t](raw, a.o, a.n); }, att = (n, norm = true) => new THREE.BufferAttribute(arr(n), A[n].c, norm), once = {}, keep = (k, f) => once[k] ??= f();
const points = n => { const q = arr(n), p = new Float32Array(q.length), { lo, hi } = META; for (let i = 0; i < p.length; i++) p[i] = lo[i % 3] + q[i] / 65535 * (hi[i % 3] - lo[i % 3]); return new THREE.BufferAttribute(p, 3); };
const normals = n => { const q = arr(n), k = q.length / 2, o = new Int8Array(k * 4); for (let i = 0; i < k; i++) { let x = q[i * 2] / 127, y = q[i * 2 + 1] / 127; const z = 1 - Math.abs(x) - Math.abs(y); if (z < 0) { const t = x; x = (1 - Math.abs(y)) * (x < 0 ? -1 : 1); y = (1 - Math.abs(t)) * (y < 0 ? -1 : 1); } const l = 127 / (Math.hypot(x, y, z) || 1); o[i * 4] = x * l; o[i * 4 + 1] = y * l; o[i * 4 + 2] = z * l; } return new THREE.BufferAttribute(o, 4, true); };
const SPHERE = new THREE.Sphere(new THREE.Vector3(0, .9, 0), 1.6);
const geo = (attrs, index) => { const g = new THREE.BufferGeometry(); for (const k in attrs) g.setAttribute(k, attrs[k]); g.setIndex(index); g.boundingSphere = SPHERE; return g; };
/** Three distance versions of one person. Everything but shape is shared between people of a sex. */
function bodyOf(id) {
  return keep('b' + id, () => { const x = META.people[id].sex ? 'female' : 'male', sh = keep(x, () => ({ uv: att(x + '.uv'), skinIndex: att(x + '.si', false), skinWeight: att(x + '.sw'), info: att(x + '.rg'), aBlink: att(x + '.blink'), aOpen: att(x + '.open'), aSmile: att(x + '.smile'), i: ['.i', '.i1', '.i2'].map(k => att(x + k, false)) })), { i, ...rest } = sh, a = { position: points(`p${id}.p`), normal: normals(`p${id}.n`), ...rest }; return i.map(ix => geo(a, ix)); });
}
function hairOf(id, k) {
  const x = META.people[id].sex ? 'female' : 'male', t = x + 'h' + k; if (!A[t + '.i']) return null;
  return keep('h' + id + k, () => { const sh = keep(t, () => ({ uv: att(t + '.uv'), skinIndex: att(t + '.si', false), skinWeight: att(t + '.sw'), info: att(t + '.ao'), aBlink: att(t + '.bl'), i: ['.i', '.i1', '.i2'].map(q => att(t + (A[t + q] ? q : '.i'), false)) })), { i, ...rest } = sh, a = { position: points(`p${id}h${k}.p`), normal: normals(`p${id}h${k}.n`), ...rest }; return i.map(ix => geo(a, ix)); });
}
/** Brows and lashes in one small mesh. */
function browOf(id) {
  return keep('w' + id, () => {
    const x = META.people[id].sex ? 'female' : 'male', p = `p${id}hbrow`, l = x + 'hlash', n = A[p + '.si'].n / 4, join = (a, b, C) => { const o = new C(a.length + b.length); o.set(a); o.set(b, a.length); return o; }, flags = new Uint8Array(n * 4); for (let i = 0; i < n; i++) { flags[i * 4] = 255; flags[i * 4 + 1] = 100; }
    const P = join(points(p + '.p').array, points(`p${id}hlash.p`).array, Float32Array), N = join(normals(p + '.n').array, normals(`p${id}hlash.n`).array, Int8Array), i2 = Uint16Array.from(arr(l + '.i'), v => v + n), mk = (a, c, norm) => new THREE.BufferAttribute(a, c, norm);
    return geo({ position: mk(P, 3), normal: mk(N, 4, true), uv: mk(join(arr(p + '.uv'), arr(l + '.uv'), Uint16Array), 2, true), skinIndex: mk(join(arr(p + '.si'), arr(l + '.si'), Uint8Array), 4), skinWeight: mk(join(arr(p + '.sw'), arr(l + '.sw'), Uint8Array), 4, true), info: mk(join(flags, arr(l + '.ao'), Uint8Array), 4, true), aBlink: mk(join(new Int8Array(n * 4), arr(l + '.bl'), Int8Array), 4, true) }, mk(join(arr(p + '.i'), i2, Uint16Array), 1));
  });
}

// ---- pictures
const TEX = {}, NAMES = { cm: 'skin-cm.jpg', cm2: 'skin-cm2.jpg', am: 'skin-am.jpg', sm: 'skin-sm.jpg', cf: 'skin-cf.jpg', cf2: 'skin-cf2.jpg', af: 'skin-af.jpg', sf: 'skin-sf.jpg', hair: 'hair.webp', kit0: 'kit-male.jpg', kit1: 'kit-female.jpg' };
export function loadPeople() {
  const L = new THREE.TextureLoader(), base = new URL('../../assets/people/', import.meta.url).href;
  return Promise.all(Object.entries(NAMES).map(async ([k, f]) => { const t = await L.loadAsync(base + f); t.flipY = false; t.anisotropy = 8; t.colorSpace = k === 'hair' || k.startsWith('kit') ? THREE.NoColorSpace : THREE.SRGBColorSpace; TEX[k] = t; }));
}
// Linear skin colours, light to dark, that each photographed skin is graded towards.
const TONES = [[.68, .42, .30], [.60, .35, .235], [.50, .275, .17], [.36, .185, .105], [.250, .122, .068], [.168, .076, .042], [.108, .047, .027]];
const CAST = [[[0, 4], [0, 2, 4], [2, 4, 3], [3, 2, 5], [3, 5], [5, 1], [1, 5]], [[6, 10], [6, 8, 10], [8, 10, 9], [9, 8, 11], [9, 11], [11, 7], [7, 11]]];
const LOOKS = { 0: 'cm', 2: 'sm', 4: 'cm2', 6: 'cf', 8: 'sf', 10: 'cf2' };
/** Who plays this player: a sculpt, a skin picture and its grade, and a haircut that suits. */
export function casting(info) {
  const l = info.look, f = info.fem ? 1 : 0, t = Math.max(0, SKIN.indexOf(l.skin)), pool = CAST[f][t], id = pool[Math.floor(((Math.abs((l.face || [0])[0]) * 97.3) % 1) * pool.length)];
  const tex = t >= 5 ? (f ? 'af' : 'am') : LOOKS[id] || (f ? 'cf' : 'cm'), tone = META.tone[tex], tint = TONES[t].map((v, i) => v / tone[i]); let style = l.style;
  if (f) style = { 8: 5, 0: 10, 1: 3, 9: 4, 6: 4 }[style] ?? style; else style = { 3: 9, 4: 1, 5: 8, 10: 1, 6: t >= 5 ? -1 : 0 }[style] ?? style;
  if (style === 2 && t < 3) style = f ? 10 : 1; if (t >= 4 && style === 10) style = 2; if (t >= 5 && !f && (style === 1 || style === 9)) style = t % 2 ? 0 : -1;
  const hair = t >= 4 ? ['#0d0b0a', '#14100e', '#1d1512', '#2a1a12'][id % 4] : t >= 3 && lum(new THREE.Color(l.hair)) > .1 ? '#2b1c14' : l.hair;
  return { id, tex, tint, style, hair };
}

const lum = c => c.r * .3 + c.g * .59 + c.b * .11;
/** Jersey print: big back number and name, small front number and crest. */
function jerseyPrint(team, info) {
  const c = document.createElement('canvas'); c.width = 512; c.height = 256; const g = c.getContext('2d');
  g.clearRect(0, 0, 512, 256); g.textAlign = 'center'; g.fillStyle = '#fff'; g.textBaseline = 'middle';
  g.font = '800 34px Archivo, Arial, sans-serif'; g.fillText(info.last.toUpperCase(), 128, 32, 210);
  g.font = 'italic 900 170px Archivo, Arial, sans-serif'; g.fillText(info.num, 128, 146, 190);
  g.font = '800 30px Archivo, Arial, sans-serif'; g.fillText(team.name.toUpperCase(), 384, 70, 158);
  g.font = 'italic 900 88px Archivo, Arial, sans-serif'; g.fillText(info.num, 384, 140, 150);
  const t = new THREE.CanvasTexture(c); t.anisotropy = 4; t.generateMipmaps = true; return t;
}


const VERT_HEAD = `attribute vec4 info; attribute vec4 aBlink; varying vec3 vRest; varying vec4 vInfo; varying vec2 vUvA;
uniform vec4 uFace; uniform float uBulk, uFlut, uCloth, uMouth, uBlink, uSmile; uniform vec3 uSway;
#ifndef HAIR
attribute vec4 aOpen, aSmile;
#endif
#include <common>`;
// Expressions, frame and moving cloth are shaped here, before skinning.
const VERT_SHAPE = `#include <begin_vertex>
vRest = position; vInfo = info; vUvA = uv;
{ vec3 p = position; float ax = abs(p.x); transformed += aBlink.xyz * (uBlink * ${META.ex});
#ifdef HAIR
  float tail = smoothstep(1.62, 1.48, p.y) * smoothstep(-.05, -.13, p.z); transformed += (uSway * 2.6 + vec3(sin(uCloth * 9. + p.y * 9.) * uFlut * 2., 0., 0.)) * tail;
  if (ax < .2) transformed.x *= 1. + uFace.w * .45;
#else
  float rg = floor(info.x * 12.75 + .5); transformed += aOpen.xyz * (uMouth * ${META.ex}) + aSmile.xyz * (uSmile * ${META.ex});
  if (p.y > 1.52 && ax < .2) { transformed.x *= 1. + uFace.w * .45 * smoothstep(1.52, 1.62, p.y) + uFace.x * .5 * smoothstep(1.64, 1.58, p.y) * smoothstep(1.52, 1.56, p.y); }
  else {
    float arm = (ax - .172) * .6428 - (p.y - 1.412) * .766;
    if (rg < .5) transformed += normal * uBulk * .5 * smoothstep(.42, .30, arm) * step(.25, ax) ;
    if (rg > .5 && rg < 2.5) {
      transformed += normal * (max(uBulk, 0.) * .8 - (rg > 1.5 ? .012 * smoothstep(.785, .825, p.y) : 0.));
      float k = rg < 1.5 ? smoothstep(1.20, .84, p.y) * step(ax, .28) : smoothstep(.86, .60, p.y) * .8;
      float l = length(uSway) + 1e-4, away = max(0., dot(normal, uSway / l)); transformed += uSway * k * (.12 + .88 * away) + normal * k * uFlut * (sin(uCloth * 19. + p.y * 31. + p.x * 17.) * .6 + .5);
      if (rg < 1.5) transformed += normal * uFlut * .45 * smoothstep(.08, .18, arm) * step(.2, ax) * (sin(uCloth * 23. + p.z * 40.) * .5 + .5);
    }
  }
#endif
}`;
const NOISE = `float h31(vec3 p){ p = fract(p * .1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float vn(vec3 p){ vec3 i = floor(p), f = fract(p); f = f*f*(3.-2.*f);
  return mix(mix(mix(h31(i),h31(i+vec3(1,0,0)),f.x),mix(h31(i+vec3(0,1,0)),h31(i+vec3(1,1,0)),f.x),f.y),mix(mix(h31(i+vec3(0,0,1)),h31(i+vec3(1,0,1)),f.x),mix(h31(i+vec3(0,1,1)),h31(i+vec3(1,1,1)),f.x),f.y),f.z); }
float edge(float d){ float w = fwidth(d) * .75 + 1e-5; return smoothstep(-w, w, d); }
float headband(vec3 r){ return step(1.5, r.y) * edge(.0125 - abs(r.y - uBand.x - (r.z - .06) * .22)) * uBand.y; }
const float DITHER = 52.9829189;`;
const FRAG_HEAD = `
varying vec3 vRest; varying vec4 vInfo; varying vec2 vUvA;
uniform vec3 uPrimary, uSecondary, uShorts, uAccent, uSkin, uHair, uShoe, uInk; uniform vec2 uBand; uniform sampler2D uPrint, uAtlas, uKit; uniform float uGhost, uPattern, uSleeve, uWet, uMud, uBeard;
${NOISE}
vec3 jerseyColor(vec3 r, float arm){
  vec3 c = uPrimary; float sl = edge(arm - .163) * step(.19, abs(r.x));
  float t = r.y; float ax = abs(r.x);
  if (uPattern < 1.5) c = mix(c, uSecondary, edge(.018 - abs(t - 1.135)) + edge(.007 - abs(t - 1.098)));
  else if (uPattern < 2.5) c = mix(c, uSecondary, edge(ax - .118 - (1.3 - t) * .10) * step(1.2, t));
  else if (uPattern < 3.5) c = mix(c, uSecondary, edge(t - 1.392 + ax * .12));
  else if (uPattern < 4.5) c = mix(c, uSecondary, edge(.028 - abs(t - 1.17 - r.x * .62)) + edge(.009 - abs(t - 1.105 - r.x * .62)));
  else c = mix(c, uSecondary, smoothstep(1.20, .86, t) * step(.5, fract((r.x + t * .5) * 26. + .25) ) * .85);
  c = mix(c, uAccent, sl);
  float neck = length((r - vec3(0., 1.503, .004)) / vec3(.100, .092, .104)); c = mix(c, uAccent, edge(1.17 - neck) * step(1.36, t));
  float stitch = min(min(abs(arm - .160), abs(t - .815)), abs(neck - 1.20) * .09); if (t > 1.36 || t < .85 || ax > .2) c *= 1. - .16 * smoothstep(.0016, .0006, stitch);
  return c;
}
vec4 athlete(){
  vec3 r = vRest; float reg = floor(vInfo.x * 12.75 + .5); float ax = abs(r.x);
  float arm = dot(vec3(ax - .172, r.y - 1.412, 0.), vec3(${ARM_DIR[0]}, ${ARM_DIR[1]}, 0.));
  vec3 tx = texture2D(uAtlas, vUvA).rgb, c; float rough = .7;
  if (reg < .5) {
    float l0 = dot(tx, vec3(.3, .59, .11)); c = tx * uSkin; float lum1 = dot(c, vec3(.3, .59, .11)); c = mix(vec3(lum1), c, .94);
    rough = .50 + .10 * vn(r * 240.);
    float bd = smoothstep(.05, .85, vInfo.z) * uBeard * smoothstep(.004, -.012, r.y - uBand.x + .064 + .049 + .031 * smoothstep(.017, .040, abs(r.x)) - .062 * smoothstep(.050, .069, abs(r.x))); if (bd > .01) { float g = mix(.5, vn(r * vec3(700., 330., 700.)), smoothstep(.0035, .0010, length(fwidth(r)))); c = mix(c, uHair * .45 + c * .16, clamp(bd * (.66 + .30 * g), 0., .90)); rough = mix(rough, .78, bd); }
    float slv = edge(arm - .14) * (1. - edge(arm - ${(UPPER + FORE - .01).toFixed(3)})) * step(.5, uSleeve) * step(0., r.x) * step(.2, ax);
    c = mix(c, uSecondary * .9, slv); rough = mix(rough, .75, slv);
    float bnd = headband(r); c = mix(c, uAccent * (.9 + .16 * vn(r * vec3(500., 900., 500.))), bnd); rough = mix(rough, .85, bnd);
  } else if (reg < 1.5) {
    c = jerseyColor(r, arm); rough = .74;
    vec2 uv = vec2(r.z < 0. ? .25 - r.x / .60 : .75 + r.x / .60, (r.y - 1.055) / .31);
    if (ax < .149 && uv.y > 0. && uv.y < 1.) { bool ok = r.z < 0. ? (uv.x > .01 && uv.x < .49) : (uv.x > .51 && uv.x < .99); if (ok) { float a = texture2D(uPrint, uv).a; c = mix(c, uInk, a * smoothstep(.0, .03, abs(r.z))); rough = mix(rough, .5, a); } }
    float mesh = sin(r.y * 2100.) * sin((r.x + r.z) * 2100.); c *= .97 + .05 * mesh * smoothstep(.0016, .0004, fwidth(r.y));
  } else if (reg < 2.5) { if (r.y > .90) discard; c = uShorts; float s = edge(.013 - abs(r.z + .004)) * step(.12, ax); c = mix(c, uAccent, s); c = mix(c, uPrimary, edge(.612 - r.y)); rough = .78; }
  else if (reg < 4.5) {
    float g = dot(tx, vec3(.3, .59, .11)), logo = smoothstep(.10, .3, tx.b - tx.r); c = vec3(g); rough = .55;
    if (r.y > .125) { c = mix(c * 1.05, uPrimary * (.5 + .6 * g), edge(.013 - abs(r.y - .236)) + edge(.005 - abs(r.y - .212))); c *= .92 + .1 * vn(r * vec3(500., 200., 500.)); rough = .95; }
    else { float sole = 1. - edge(r.y - .026); c = mix(c * uShoe, c, sole); c = mix(c, uAccent * (.4 + .6 * g), logo); }
  } else if (reg < 5.5) { c = tx * vec3(.88, .86, .84); rough = .08; }
  else { float t = abs(fract(vUvA.x * 33. * .42 * (vUvA.x > .5 ? 1. : 1.)) - .5); c = mix(vec3(.82, .78, .70), vec3(.55, .16, .14), smoothstep(.62, .72, vUvA.y)) * mix(.55, 1., smoothstep(.0, .10, t)); rough = .22; }
  // Grass stain and dirt build up on whoever has been laying out.
  float mud = uMud * smoothstep(.42, .75, vn(r * 13.) * .7 + vn(r * 41.) * .4) * step(.0, 1.52 - r.y); c = mix(c, vec3(.16, .15, .07), mud * .55);
  rough = mix(rough, .28, uWet * .7); c *= mix(1., .80, uWet);
  return vec4(c, rough);
}
#include <common>`;
const GHOST = 'if (uGhost < .999 && fract(DITHER * fract(dot(gl_FragCoord.xy, vec2(.06711056, .00583715)))) >= uGhost) discard;';

function prepare(m, U, hair) {
  m.defines = { ...m.defines, ...(hair ? { HAIR: 1 } : {}) };
  m.onBeforeCompile = s => {
    Object.assign(s.uniforms, U);
    s.vertexShader = s.vertexShader.replace('#include <common>', VERT_HEAD).replace('#include <begin_vertex>', VERT_SHAPE).replace('#include <project_vertex>', `#include <project_vertex>
      #ifndef HAIR // whatever the shirt covers is drawn a little further back, so shorts and skin never show through a bend
        { float rgp = floor(info.x * 12.75 + .5), under = rgp > 1.5 && rgp < 2.5 ? .15 * smoothstep(.70, .79, position.y) : rgp < .5 ? (position.y > 1.2 ? .05 * smoothstep(1.52, 1.46, position.y) * step(abs(position.x), .17) : .055 * smoothstep(.622, .650, position.y) * step(abs(position.x), .25)) : 0.; if (under > 0.) { vec4 q = projectionMatrix * vec4(mvPosition.xy, mvPosition.z - under, 1.); gl_Position.z = q.z / q.w * gl_Position.w; } }
      #endif`);
    if (hair) s.fragmentShader = s.fragmentShader.replace('#include <common>', `varying vec3 vRest; varying vec4 vInfo; varying vec2 vUvA; uniform vec3 uHair, uAccent; uniform vec2 uBand; uniform float uGhost, uWet;\n${NOISE}\n#include <common>`)
      .replace('#include <map_fragment>', `${GHOST} vec4 hx = texture2D(map, vMapUv); float kind = floor(vInfo.y * 2.55 + .5), strand = hx.r * 2.;
        diffuseColor.rgb = kind > 1.5 ? vec3(.012) : kind > .5 ? uHair * .55 : uHair * mix(.35, 1.5, clamp(strand * .62, 0., 1.)) * mix(.35, 1., vInfo.x); diffuseColor.a = min(1., hx.a * (kind > .5 && kind < 1.5 ? 2.4 : kind > 1.5 ? 1.6 : 1.));
        float bnd = kind < .5 ? headband(vRest) : 0.; diffuseColor.rgb = mix(diffuseColor.rgb, uAccent, bnd); diffuseColor.a = max(diffuseColor.a, bnd); diffuseColor.rgb *= mix(1., .7, uWet);`)
      .replace('#include <roughnessmap_fragment>', 'float roughnessFactor = mix(mix(.62, .5, strand * .5), .32, uWet);')
      .replace('#include <normal_fragment_begin>', '#include <normal_fragment_begin>\nnormal = normalize(vNormal) ; { float n = strand - 1.; normal = normalize(normal + vec3(n, n * .4, 0.) * .16); }')
      .replace('#include <aomap_fragment>', `{ // stretched highlight running across the strands
          vec3 V = normalize(vViewPosition), dp = dFdx(vViewPosition), dq = dFdy(vViewPosition); vec2 a = dFdx(vUvA), b = dFdy(vUvA); vec3 T = normalize(dp * b.x - dq * a.x + 1e-6);
          reflectedLight.indirectDiffuse *= mix(.45, 1., vInfo.x); reflectedLight.indirectSpecular *= .35 * vInfo.x;
          #if NUM_DIR_LIGHTS > 0
            vec3 H = normalize(V + directionalLights[0].direction); float th = dot(T, H), s1 = pow(sqrt(max(0., 1. - th * th)), 60.) * max(0., dot(normal, directionalLights[0].direction)); if (kind < .5) reflectedLight.directSpecular += directionalLights[0].color * (uHair * .5 + .02) * s1 * .10 * strand * vInfo.x * (1. - bnd);
          #endif
        }`);
    else s.fragmentShader = s.fragmentShader.replace('#include <common>', FRAG_HEAD)
      .replace('#include <color_fragment>', `${GHOST} vec4 ath = athlete(); diffuseColor.rgb = ath.rgb * mix(.6, 1., vInfo.y);`)
      .replace('#include <roughnessmap_fragment>', 'float roughnessFactor = ath.a;')
      .replace('#include <normal_fragment_maps>', `
        { float rg = floor(vInfo.x * 12.75 + .5); if (rg > .5 && rg < 2.5) { // folds draped in a cloth simulation
            vec2 ku = vec2(vUvA.x, 1. - vUvA.y); vec3 q0 = dFdx(-vViewPosition), q1 = dFdy(-vViewPosition); vec2 s0 = dFdx(ku), s1 = dFdy(ku); vec3 p1 = cross(q1, normal), p0 = cross(normal, q0), T = p1 * s0.x + p0 * s1.x, Bt = p1 * s0.y + p0 * s1.y; float dt = max(dot(T, T), dot(Bt, Bt)), sc = dt == 0. ? 0. : inversesqrt(dt);
            vec3 k = texture2D(uKit, vUvA).xyz * 2. - 1.; k.xy *= 1.35; normal = normalize(T * sc * k.x + Bt * sc * k.y + normal * k.z); }
          else if (rg < .5) { float d = dot(texture2D(uAtlas, vUvA).rgb, vec3(.33)); vec3 q0 = dFdx(-vViewPosition), q1 = dFdy(-vViewPosition), r1 = cross(q1, normal), r2 = cross(normal, q0); float det = dot(q0, r1); vec3 gr = sign(det) * (dFdx(d) * r1 + dFdy(d) * r2); normal = normalize(abs(det) * normal - gr * .0022 * smoothstep(.0012, .0003, length(q0))); } }`)
      .replace('#include <lights_physical_fragment>', `#include <lights_physical_fragment>\n{ float rg = floor(vInfo.x * 12.75 + .5); if (rg > .5 && rg < 2.5) material.specularColor *= .5; else if (rg < .5) material.specularColor *= .75; }`)
      .replace('#include <aomap_fragment>', `
        float vAo = vInfo.y; reflectedLight.indirectDiffuse *= vAo; reflectedLight.indirectSpecular *= vAo * vAo;
        { vec3 V = normalize(vViewPosition); float fr = pow(1. - saturate(dot(normal, V)), 3.), sk = 1. - step(.5, floor(vInfo.x * 12.75 + .5));
          #if NUM_DIR_LIGHTS > 0
            float nl = dot(normal, directionalLights[0].direction); // light bleeding through skin past the shadow line
            reflectedLight.directDiffuse += sk * diffuseColor.rgb * directionalLights[0].color * vec3(.115, .034, .018) * smoothstep(-.45, .1, nl) * smoothstep(.55, .0, nl) * vAo;
          #endif
          reflectedLight.indirectDiffuse += diffuseColor.rgb * (sk * vec3(.05, .018, .010) * vAo + fr * .22 * (.4 + ambientLightColor) * vAo); }`);
  };
  m.customProgramCacheKey = () => hair ? 'mane-1' : 'athlete-15'; return m;
}
export function athleteMaterial(team, info, { away = false } = {}, cast = casting(info)) {
  const col = s => new THREE.Color(s), m = new THREE.MeshStandardMaterial({ roughness: .8, metalness: 0, side: THREE.DoubleSide, shadowSide: THREE.FrontSide }), who = META.people[cast.id];
  let pri = col(team.primary), sec = col(team.secondary), acc = col(team.accent);
  if (away) { const p = pri; pri = lum(sec) > lum(p) ? sec : col('#f1f1ee'); sec = p; if (lum(sec) > .75) sec = col('#2a2d33'); if (Math.abs(lum(acc) - lum(pri)) < .15) acc = p.clone(); }
  const ink = Math.abs(lum(pri) - lum(sec)) > .34 ? sec.clone() : col(lum(pri) > .4 ? '#16181c' : '#ffffff');
  const U = m.userData.u = { uPrimary: { value: pri }, uSecondary: { value: sec }, uAccent: { value: acc }, uShorts: { value: team.pattern === 3 && !away ? pri.clone().multiplyScalar(.42) : sec }, uInk: { value: ink }, uSkin: { value: new THREE.Vector3(...cast.tint) }, uHair: { value: col(cast.hair) },
    uShoe: { value: col(['#f4f4f2', '#1c1d21', team.accent, '#ff5a36', '#e9f04a'][info.num % 5]) }, uPrint: { value: jerseyPrint(team, info) }, uAtlas: { value: TEX[cast.tex] }, uKit: { value: TEX['kit' + who.sex] }, uPattern: { value: team.pattern }, uSleeve: { value: info.look.sleeve ? 1 : 0 }, uWet: { value: 0 }, uMud: { value: 0 },
    uBeard: { value: info.look.beard || 0 }, uBlink: { value: 0 }, uMouth: { value: 0 }, uSmile: { value: 0 }, uFace: { value: new THREE.Vector4(...(info.look.face || [0, 0, 0, 0])) }, uBulk: { value: info.look.bulk || 0 }, uSway: { value: new THREE.Vector3() }, uGhost: { value: 1 }, uFlut: { value: 0 }, uCloth: { value: 0 }, uBand: { value: new THREE.Vector2(who.eyeY + .064, info.look.band && cast.style !== 2 ? 1 : 0) } };
  return prepare(m, U, false);
}

const REST = BONES.map(b => b[2]);
export class Athlete {
  constructor(team, info, opts = {}) {
    const cast = casting(info); this.info = info; this.team = team;
    this.mat = athleteMaterial(team, info, opts, cast); this.mane = prepare(new THREE.MeshStandardMaterial({ map: TEX.hair, alphaTest: .42, side: THREE.DoubleSide, roughness: .6, alphaToCoverage: !!opts.fine }), this.mat.userData.u, true);
    const bones = REST.map(() => { const b = new THREE.Bone(); b.matrixAutoUpdate = b.matrixWorldAutoUpdate = false; return b; });
    this.skel = new THREE.Skeleton(bones, REST.map(r => new THREE.Matrix4().makeTranslation(-r[0], -r[1], -r[2])));
    this.group = new THREE.Group(); this.lods = bodyOf(cast.id); this.cast = cast;
    const add = (g, mat) => { const h = new THREE.SkinnedMesh(g, mat); h.bindMode = THREE.DetachedBindMode; h.bind(this.skel, new THREE.Matrix4()); h.frustumCulled = false; h.castShadow = h.receiveShadow = true; this.group.add(h); return h; };
    // Everything a player wears shares the skeleton, so replays need no extra bookkeeping.
    this.mesh = add(this.lods[0], this.mat); this.hairLods = cast.style < 0 ? null : hairOf(cast.id, cast.style); this.hair = this.hairLods ? [add(this.hairLods[0], this.mane)] : []; this.brows = add(browOf(cast.id), this.mane); this.brows.castShadow = false;
    this.lod = 0;
  }
  setLod(l) { l = Math.min(2, l); if (l === this.lod) return; this.lod = l; this.mesh.geometry = this.lods[l]; if (this.hairLods) this.hair[0].geometry = this.hairLods[l]; this.brows.visible = l < 2; }
  /** pose: Float32Array(NB*7) of world position + quaternion per bone; scale: uniform body scale. */
  apply(pose, scale) {
    const e = _m.elements, bones = this.skel.bones;
    for (let i = 0; i < NB; i++) {
      const o = i * 7; _p.set(pose[o], pose[o + 1], pose[o + 2]); _q.set(pose[o + 3], pose[o + 4], pose[o + 5], pose[o + 6]); _s.setScalar(scale);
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
    const eff = happy ? 1 : p.act === 'layout' || p.act === 'jump' ? .8 : sp > 6.5 ? .35 : p.stamina < .3 ? .4 : 0; u.uMouth.value += ((happy ? .38 : eff * .6) - u.uMouth.value) * k; u.uSmile.value += ((happy ? .85 : 0) - u.uSmile.value) * k;
  }
  dispose() { this.mat.userData.u.uPrint.value.dispose(); this.mat.dispose(); this.mane.dispose(); this.skel.dispose(); }
}
const _m = new THREE.Matrix4(), _p = new THREE.Vector3(), _q = new THREE.Quaternion(), _s = new THREE.Vector3();
