// Venue: turf, stands, crowd, sky and lighting presets.
import * as THREE from 'three';
import { makeRng, clamp, lerp } from '../util.js';
import { BUILD } from './sets.js';
import { FIELD } from '../sim/config.js';
import { W, HORIZON, skyMaterial, woods, blots, crowdMaterial, crowdGeometry } from './world.js';
import { prop } from './props.js';
import { KEY, SOFT, keyed, keyAt } from './light.js';
import { buildBowl, plan, ring, seat } from './stadium.js';
import { Soup } from './soup.js';
export { VENUES } from './sets.js';

export const TIMES = {
  day:    { name: 'Day', sky: 'sky-day', gain: [1.25, 1.30, 1.36], lit: [1.22, 1.20, 1.10], sun: [.62, .66, .34], sunCol: '#ffeccc', sunI: 5.6, rim: 1.5, rimCol: '#d8ecff', hemi: ['#a9cdfb', '#6f7d4c', .62], env: .58, top: '#1f66bd', mid: '#8fc3ea', low: '#dcebef', glow: '#fff6e0', cloud: .52, fog: ['#c3dbe6', 70, 430], exp: 1.42, clouds: .8, through: .42, night: 0, tint: [1.015, 1.0, .97], sat: 1.08, bloom: .32 },
  golden: { name: 'Sunset', sky: 'sky-golden', gain: [2.5, 1.95, 1.75], lit: [1.40, 1.02, .76], sun: [-.74, .46, -.44], sunCol: '#ffb878', sunI: 6.2, rim: 2.6, rimCol: '#ffc58a', hemi: ['#9db4ee', '#8a7450', 1.05], env: .72, top: '#34548f', mid: '#e79a6a', low: '#ffd08e', glow: '#ffdf9e', cloud: .60, fog: ['#eab487', 70, 420], exp: 1.6, clouds: .35, through: .55, night: .15, tint: [1.03, .995, .95], sat: 1.10, bloom: .34 },
  night:  { name: 'Night', sky: 'sky-dusk', gain: [.030, .042, .085], lit: [.34, .38, .46], sun: [.585, .50, -.62], sunCol: '#eef3ff', sunI: 5.0, rim: 3.0, rimCol: '#cfe0ff', multi: 1, hemi: ['#6a7da6', '#3f4c38', 1.35], env: .5, top: '#060a1a', mid: '#101c3a', low: '#2a3357', glow: '#223', cloud: .35, fog: ['#141d36', 90, 520], exp: 1.6, night: 1, tint: [.97, 1.0, 1.05], sat: 1.08, bloom: .62 },
  rain:   { name: 'Rain', sky: 'sky-rain', gain: [.92, .98, 1.04], lit: [.56, .61, .66], sun: [.30, .85, .25], sunCol: '#cfdbe6', sunI: 1.7, rim: 1.3, rimCol: '#dfeaf4', multi: .35, hemi: ['#a7b6c2', '#464e38', 1.12], env: .74, top: '#5c6b78', mid: '#8b99a3', low: '#aab4b8', glow: '#cdd6da', cloud: .95, fog: ['#97a4ab', 45, 330], exp: 1.85, night: .45, tint: [.97, 1.0, 1.03], sat: .94, bloom: .42 },
};

const NOISE = `
float h21(vec2 p){ vec3 q = fract(vec3(p.xyx) * .1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float n2(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.-2.*f); return mix(mix(h21(i), h21(i+vec2(1,0)), f.x), mix(h21(i+vec2(0,1)), h21(i+vec2(1,1)), f.x), f.y); }
float fbm(vec2 p){ float a = .5, s = 0.; for (int i = 0; i < 5; i++) { s += a * n2(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p; a *= .5; } return s; }`;

const HW = FIELD.halfW, glf = v => v.toFixed(3);
const FIELD_GLSL = NOISE + `
#ifdef BLADE // one blade samples one point, so it reads the average of the ground round it
#define TX(t, u) textureLod(t, u, 6.)
#else
#define TX(t, u) texture2D(t, u)
#endif
uniform sampler2D uArt, tTurf, tGrain; uniform vec3 uZoneA, uZoneB; uniform sampler2D uScar; uniform float uWetness, uKind, uMow, uMulti;
float ln(float d, float w){ float a = fwidth(d) + 1e-4; return 1. - smoothstep(w - a, w + a, abs(d)); }
vec3 sand(vec2 p, out float paint){
  vec2 a = abs(p); float inside = step(a.x, ${glf(HW)}) * step(a.y, 50.), px = length(fwidth(p)); float big = fbm(p * .16);
  vec3 c = mix(vec3(.330, .240, .135), vec3(.445, .335, .200), big); float rip = sin(p.x * 3.1 + fbm(p * .5) * 9. + p.y * .7); c *= 1. + rip * .045 * (1. - smoothstep(.1, .5, px)) * (1. - inside * .6);
  vec3 gr = texture2D(tGrain, p / 7.).rgb, g2 = texture2D(tGrain, mat2(.6, .8, -.8, .6) * p / 2.3).rgb; c *= mix(1., gr.g * 2., .85) * mix(1., g2.g * 2., .30) * mix(1., g2.b * 2., .25);
  float wetS = smoothstep(31.5, 39.5, p.x + 2.5 * sin(p.y * .045)); c = mix(c, c * vec3(.55, .52, .50), wetS); vec3 zc = p.y > 0. ? uZoneA : uZoneB; c = mix(c, zc * (.55 + big * .5) + .035, step(32., a.y) * inside * .50);
  float yl = step(a.x, ${glf(HW + .05)}), xl = step(a.y, 50.05); paint = max(ln(a.x - ${glf(HW)}, .07) * xl, max(ln(a.y - 50., .07) * yl, ln(a.y - 32., .07) * yl));
  vec4 art = texture2D(uArt, vec2(.5 - p.x / ${glf(HW * 2)}, .5 - p.y / 100.)); art.a *= inside; c = mix(c, art.rgb * .8, art.a * .50 * (.5 + .7 * n2(p * 5.))); c = mix(c, vec3(.05, .20, .55), paint); return c * mix(1., .66, uWetness);
}
vec3 turf(vec2 p, out float paint){
  if (uKind > .5 && uKind < 1.5) return sand(p, paint);
  float stripe = smoothstep(-.12, .12, sin(p.y * 3.14159 / 6.4)); vec2 a = abs(p);
  float inside = step(a.x, ${glf(HW)}) * step(a.y, 50.);
  if (uMow > .5 && uKind < .5) { float w = .12; vec2 q = uMow < 1.5 ? p : uMow < 2.5 ? mat2(.7071, .7071, -.7071, .7071) * p : vec2(length(p) * 1.0, 0.); float s2 = smoothstep(-w, w, sin(q.x * 3.14159 / 5.3)); stripe = uMow > 2.5 ? s2 : mix(stripe, s2, .5); }
  if (uKind > 1.5) stripe = mix(.45, stripe, .22 * inside);
  vec3 c = mix(vec3(.050, .126, .025), vec3(.076, .172, .036), stripe);
  // Mown grass leans away from the mower: each stripe catches the light differently as you move round it.
  vec2 vd = normalize(p - cameraPosition.xz + 1e-3); c *= 1. + (stripe * 2. - 1.) * vd.y * .10;
  float big = fbm(p * .11), mid = n2(p * .9); c *= .72 + .54 * big; c = mix(c, vec3(.128, .150, .045), smoothstep(.50, .85, fbm(p * .23 + 7.)) * .26);
  c *= .90 + .20 * mid;
  vec3 near = TX(tTurf, p / 1.6).rgb, far = TX(tTurf, mat2(.8, .6, -.6, .8) * p / 5.3).rgb; c *= mix(vec3(1.), near / .36, .80 * FINE) * mix(vec3(1.), far / .36, .38);
#ifndef LITE
  // Layers on top of the lawn: a second, coarser grass that has crept in; clover; pale clippings; and thatch showing through.
  vec3 g0 = TX(tGrain, mat2(.8, -.6, .6, .8) * p / 3.7).rgb; float creep = smoothstep(.48, .66, fbm(p * .42 + 21.) + (g0.g - .5) * .5); c = mix(c, c * vec3(.80, 1.06, .62) + vec3(.004, .010, 0.), creep * .55);
  float clv = smoothstep(.66, .74, fbm(p * 1.3 + 40.)) * smoothstep(.45, .6, n2(p * .33 + 9.)); c = mix(c, vec3(.045, .120, .040) * (.7 + g0.r * .7), clv * .55 * FINE);
  float clip = smoothstep(.74, .90, TX(tGrain, mat2(.6, .8, -.8, .6) * p / 1.1).b) * smoothstep(.35, .7, n2(p * .6 + 3.)); c += vec3(.085, .095, .030) * clip * .45 * FINE; c = mix(c, vec3(.150, .125, .055), smoothstep(.60, .82, g0.r) * smoothstep(.45, .8, n2(p * .8 + 60.)) * .28);
#else
  vec3 g0 = near;
#endif
  // End zones are tinted turf, not flat paint.
  float ez = step(32., a.y) * inside; vec3 zc = p.y > 0. ? uZoneA : uZoneB; c = mix(c, zc * (.70 + .10 * mid + .16 * stripe) * .66 * mix(vec3(1.), near / .36, .45 * FINE) * mix(vec3(1.), far / .36, .20), ez * .80);
  float wear = (uKind > 1.5 ? 1.9 : 1.) * smoothstep(.55, .85, fbm(p * .5 + 3.) + .22 * exp(-abs(a.y - 32.) * .35)) * inside; c = mix(c, vec3(.17, .14, .07), wear * .28 * (1. - .7 * ez));
  vec4 sc = texture2D(uScar, vec2(.5 + p.x / 46., .5 + p.y / 104.)) * step(a.x, 22.9) * step(a.y, 51.9); float torn = sc.r * smoothstep(.12, .55, sc.r * .7 + g0.g * .55); c = mix(c, mix(vec3(.105, .078, .042), vec3(.150, .115, .065), g0.r) * mix(1., .6, uWetness), clamp(torn, 0., .88)); c = mix(c, c * 1.22 + vec3(.012, .014, .004), sc.g * .55);
  paint = 0.;
  float yl = step(a.x, ${glf(HW + .05)}), xl = step(a.y, 50.05);
  paint = max(paint, ln(a.x - ${glf(HW)}, .05) * xl); paint = max(paint, ln(a.y - 50., .05) * yl); paint = max(paint, ln(a.y - 32., .05) * yl);
  float bx = max(ln(p.x - (a.y - 14.) , .05) , ln(p.x + (a.y - 14.), .05)) * step(length(vec2(p.x, a.y - 14.)), .55); paint = max(paint, bx);
  paint *= .80 + .3 * n2(p * 9.);
  vec4 art = texture2D(uArt, vec2(.5 - p.x / ${glf(HW * 2)}, .5 - p.y / 100.)); art.a *= inside; c = mix(c, art.rgb * (.65 + .5 * mid), art.a * .74 * (.72 + .4 * n2(p * 7.)));
  c = mix(c, vec3(.80, .82, .78), clamp(paint, 0., 1.) * .92);
  if (inside < .5) c *= .82;
  return c * mix(1., .72, uWetness);
}`;

// Under floodlights every player drops a shadow away from each mast. One mast is the real light; these are the other three.
const MULTI_GLSL = `
float floods(vec2 p){ float o = 1.; vec2 M[3]; M[0] = vec2(-50., -52.); M[1] = vec2(-52., 62.); M[2] = vec2(52., 62.);
  for (int k = 0; k < 3; k++) { float dark = 1.; for (int i = 0; i < 14; i++) { vec2 d = uP[i].xy - M[k], q = p - uP[i].xy; float L = length(d), c = L / 41.; d /= L; q -= d * uP[i].z * c; float t = clamp(dot(q, d), 0., 1.72 * c), h = t / c; float r = length(q - d * t), w = mix(.13, .20, smoothstep(.1, .9, h)) * mix(1., .55, smoothstep(1.42, 1.52, h)); dark = min(dark, smoothstep(w - .06 - h * .05, w + .07 + h * .08, r)); } o *= mix(1. - .24 * uMulti, 1., dark); } return o; }`;
const light = c => { const q = new THREE.Color(c); return Math.sqrt(q.r * .3 + q.g * .59 + q.b * .11); };
export class Venue {
  constructor(renderer, scene, q) {
    this.r = renderer; this.scene = scene; this.q = q; this.root = new THREE.Group(); scene.add(this.root);
    this.time = { value: 0 }; this.excite = { value: 0 }; this.exciteT = 0; this.wind = { value: new THREE.Vector2(1, 0) }; this.focus = new THREE.Vector3(); this.rng = makeRng(4242);
    this.uP = { value: Array.from({ length: 14 }, () => new THREE.Vector3(0, 0, 99)) };
    this.sun = new THREE.DirectionalLight('#fff', 3); this.sun.castShadow = true; this.sun.shadow.normalBias = .025; this.sun.shadow.bias = -.0002; this.sun.shadow.radius = 2.2; scene.add(this.sun, this.sun.target);
    this.hemi = new THREE.HemisphereLight('#fff', '#444', 1); scene.add(this.hemi);
    this.fill = new THREE.DirectionalLight('#9fb8ff', 0); scene.add(this.fill, this.fill.target);
    this.lit = { value: new THREE.Vector3(1, 1, 1) }; this.blotK = { value: .5 }; this.crowds = []; this.noise = NOISE; this.crowdU = { uTime: this.time, uEx: this.excite, uA: { value: new THREE.Color('#fff') }, uB: { value: new THREE.Color('#fff') }, uSide: { value: 0 } };
    this.buildSky(); this.buildField(); const all = this.root; this.sets = { stadium: this.root = new THREE.Group() }; all.add(this.root); this.buildStands(); this.buildSurrounds(); this.root = all; all.add(this.cones, ...this.tents); this.place = 'stadium';
    this.buildBeams(); this.buildGrass(); this.setQuality(q);
  }

  // ------------------------------------------------------------- sky
  buildSky() {
    const U = this.skyU = { uTop: { value: new THREE.Color() }, uMid: { value: new THREE.Color() }, uLow: { value: new THREE.Color() }, uGlow: { value: new THREE.Color() }, uSun: { value: new THREE.Vector3(0, 1, 0) }, uCloud: { value: .5 }, uNight: { value: 0 }, uTime: this.time };
    Object.assign(U, { tSky: { value: W['sky-day'] }, tHor: { value: W['horizon-campus'] }, uGain: { value: new THREE.Vector3(1, 1, 1) }, uHorLit: { value: new THREE.Vector3(1, 1, 1) }, uHaze: { value: new THREE.Color() }, uFogC: { value: new THREE.Color() }, uHor: { value: new THREE.Vector4() }, uHazeK: { value: .2 }, uHazeS: { value: .4 }, uLamps: { value: 1 } });
    this.skyMat = skyMaterial(U, NOISE);
    this.sky = new THREE.Mesh(new THREE.SphereGeometry(400, 32, 20), this.skyMat); this.sky.frustumCulled = false; this.sky.renderOrder = -10; this.root.add(this.sky);
  }

  // ------------------------------------------------------------- turf
  buildField() {
    this.artCanvas = document.createElement('canvas'); this.artCanvas.width = 1024; this.artCanvas.height = 2438; this.art = new THREE.CanvasTexture(this.artCanvas); this.art.anisotropy = 8; this.art.flipY = false; this.art.colorSpace = THREE.SRGBColorSpace;
    this.fieldU = { uArt: { value: this.art }, tTurf: { value: W.turf }, tGrain: { value: W.grain }, uZoneA: { value: new THREE.Color('#234') }, uZoneB: { value: new THREE.Color('#432') }, uMulti: { value: 0 }, uMow: { value: 0 }, uScar: { value: this.makeScars() }, uWetness: { value: 0 }, uKind: { value: 0 }, uP: this.uP };
    const m = this.fieldMat = new THREE.MeshStandardMaterial({ roughness: .94, metalness: 0 });
    m.onBeforeCompile = s => {
      keyed(s); Object.assign(s.uniforms, this.fieldU);
      s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vW;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvW = (modelMatrix * vec4(position, 1.)).xyz;');
      s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec3 vW; uniform vec3 uP[14];\n#define FINE 1.\n' + FIELD_GLSL + MULTI_GLSL)
        .replace('#include <color_fragment>', `float paint; diffuseColor.rgb = turf(vW.xz, paint); float occ = 1.;
          for (int i = 0; i < 14; i++) { vec2 q = vW.xz - uP[i].xy; float dq = dot(q, q); occ *= 1. - (.42 * exp(-dq * 9.) + .16 * exp(-dq * 2.2)) * exp(-uP[i].z * 1.6); } diffuseColor.rgb *= occ; if (uMulti > .01) diffuseColor.rgb *= floods(vW.xz);`)
        .replace('#include <lights_physical_fragment>', '#include <lights_physical_fragment>\nmaterial.specularColor *= mix(.28, 1., uWetness);') // dry grass has no sheen: seen low against the light it went mint green
        .replace('#include <roughnessmap_fragment>', 'float pud = uWetness * smoothstep(.54, .74, fbm(vW.xz * .32 + 11.)) * .8; float roughnessFactor = mix(roughness - uWetness * .18, .34, pud);')
        .replace('#include <normal_fragment_maps>', `{ vec2 p = vW.xz; float k = 1. - smoothstep(.02, .10, length(fwidth(p))); vec2 q = p / 7.; if (uKind > .5 && uKind < 1.5) { float e = 1. / 512., a = texture2D(tGrain, q).g, b = texture2D(tGrain, q + vec2(e, 0.)).g, c = texture2D(tGrain, q + vec2(0., e)).g; normal = normalize(normal + (viewMatrix * vec4(a - b, 0., a - c, 0.)).xyz * 2.6); } else { q = p / 1.6; float e = 1. / 512., a = texture2D(tTurf, q).g, b = texture2D(tTurf, q + vec2(e, 0.)).g, c = texture2D(tTurf, q + vec2(0., e)).g; normal = normalize(normal + (viewMatrix * vec4(a - b, 0., a - c, 0.)).xyz * .5 * k * (1. - pud)); } }`);
    };
    const g = new THREE.PlaneGeometry(82, 140, 1, 1).rotateX(-Math.PI / 2); this.field = new THREE.Mesh(g, m); this.field.receiveShadow = true; this.root.add(this.field);
  }
  /** The pitch remembers: divots and skid marks are drawn into this and stay for the match. */
  makeScars() { const c = document.createElement('canvas'); c.width = 460; c.height = 1040; this.scarG = c.getContext('2d', { willReadFrequently: false }); const t = this.scar = new THREE.CanvasTexture(c); t.flipY = false; t.generateMipmaps = false; t.minFilter = THREE.LinearFilter; this.healed(); return t; }
  healed(seed = 5) { const g = this.scarG, r = makeRng(seed); g.globalCompositeOperation = 'source-over'; g.fillStyle = '#000'; g.fillRect(0, 0, 460, 1040); g.globalCompositeOperation = 'lighter'; for (let i = 0; i < 70; i++) this.mark(r.range(-17, 17), (r.chance(.5) ? 1 : -1) * r.range(6, 40), r() * 6.28, r.range(.2, 1.1), r.range(.08, .3), 0); this.scar.needsUpdate = true; }
  /** x, z, heading, length in metres, how deep it cut, how much grass it flattened. */
  mark(x, z, a, len, cut, press = .4) { const g = this.scarG, n = Math.max(1, Math.round(len * 5)), dx = Math.sin(a), dz = Math.cos(a); for (let i = 0; i < n; i++) { const t = n > 1 ? i / (n - 1) : .5, e = Math.sin(Math.PI * (.12 + t * .8)), X = (x + dx * len * t + (Math.random() - .5) * .10) * 10 + 230, Y = (z + dz * len * t + (Math.random() - .5) * .10) * 10 + 520, R = 1.1 + e * 1.6 + press * 1.3, q = g.createRadialGradient(X, Y, 0, X, Y, R); q.addColorStop(0, `rgba(${Math.round(255 * cut * e)},${Math.round(200 * press * e)},0,.7)`); q.addColorStop(1, 'rgba(0,0,0,0)'); g.fillStyle = q; g.fillRect(X - R, Y - R, R * 2, R * 2); } this.scarred = true; }
  /** Paint club names into the end zones and a crest at midfield. */
  paint(teams, dirs = [1, -1]) {
    const c = this.artCanvas, g = c.getContext('2d'), W = c.width, H = c.height; g.clearRect(0, 0, W, H); g.textAlign = 'center'; g.textBaseline = 'middle';
    const zone = (team, y, rot) => { g.save(); g.translate(W / 2, y); g.rotate(rot); g.fillStyle = light(team.primary) > .62 ? '#1d2a22' : '#f4f6f2'; g.globalAlpha = .9; let fs = 230; g.font = `italic 900 ${fs}px Archivo, Arial, sans-serif`; const w = g.measureText(team.name.toUpperCase()).width; fs *= Math.min(1, W * .82 / w); g.font = `italic 900 ${fs}px Archivo, Arial, sans-serif`; g.fillText(team.name.toUpperCase(), 0, 0); g.restore(); };
    const zy = z => (0.5 - z / 100) * H; // +z is the top of the canvas
    zone(teams[0], zy(41), 0); zone(teams[1], zy(-41), Math.PI);
    this.fieldU.uZoneA.value.set(teams[0].primary); this.fieldU.uZoneB.value.set(teams[1].primary);
    g.save(); g.translate(W / 2, H / 2); g.strokeStyle = '#f4f6f2'; g.lineWidth = 13; g.globalAlpha = .85; g.beginPath(); g.arc(0, 0, 165, 0, 7); g.stroke(); g.lineWidth = 6; g.beginPath(); g.arc(0, 0, 138, 0, 7); g.stroke(); g.fillStyle = '#f4f6f2'; g.font = 'italic 900 74px Archivo, Arial, sans-serif'; { const k = Math.min(1, 228 / g.measureText('LAYOUT').width); g.scale(k, k); } g.fillText('LAYOUT', 0, 4); g.restore();
    this.art.needsUpdate = true;
  }

  // ------------------------------------------------------------- grass blades near the action
  buildGrass() {
    const g = new THREE.InstancedBufferGeometry(), P = [], I = [];
    for (let b = 0; b < 3; b++) { const a = b * 2.1, dx = Math.cos(a), dz = Math.sin(a), o = P.length / 3, ox = Math.cos(a * 1.7) * .035, oz = Math.sin(a * 1.7) * .035; P.push(ox - dx * .008, 0, oz - dz * .008, ox + dx * .008, 0, oz + dz * .008, ox + dz * .012, 1, oz - dx * .012); I.push(o, o + 1, o + 2); }
    g.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); g.setIndex(I);
    const n = this.grassMax = 90000, a = new Float32Array(n * 4), S = 30; for (let i = 0; i < n; i++) { a[i * 4] = this.rng() * S; a[i * 4 + 1] = this.rng() * S; a[i * 4 + 2] = this.rng() * 6.28; a[i * 4 + 3] = .5 + this.rng() * .7; }
    g.setAttribute('aI', new THREE.InstancedBufferAttribute(a, 4)); g.instanceCount = n;
    const m = new THREE.MeshStandardMaterial({ side: THREE.DoubleSide, roughness: .94, metalness: 0 }); this.grassU = { uFocus: { value: new THREE.Vector3() }, uTime: this.time, uWind: this.wind };
    m.onBeforeCompile = s => {
      keyed(s); Object.assign(s.uniforms, this.fieldU, this.grassU);
      s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nattribute vec4 aI; uniform vec3 uFocus; uniform float uTime; uniform vec2 uWind; uniform vec3 uP[14]; varying vec3 vB; varying float vT;')
        .replace('#include <beginnormal_vertex>', 'vec3 objectNormal = vec3(0., 1., 0.);')
        .replace('#include <begin_vertex>', `const float S = 30.; vec2 base = aI.xy + floor((uFocus.xz - aI.xy) / S + .5) * S; float dist = distance(base, uFocus.xz); float fade = 1. - smoothstep(9., 14.8, dist);
          float outside = step(${glf(HW - .1)}, abs(base.x)) * .35; float hgt = (.058 + outside * .05) * aI.w * fade; float cs = cos(aI.z), sn = sin(aI.z); vec3 lp = position; lp.xz = mat2(cs, sn, -sn, cs) * lp.xz * 1.25; vT = lp.y;
          vec2 push = vec2(0.); for (int i = 0; i < 14; i++) { vec2 q = base - uP[i].xy; float e = exp(-dot(q, q) * 14.) * step(uP[i].z, .2); push += normalize(q + 1e-3) * e * .05; hgt *= 1. - e * .6; }
          float sway = sin(uTime * 2.6 + base.x * .7 + base.y * .5) * .5 + sin(uTime * 5.1 + base.x * 2.1) * .25; lp.y *= hgt; lp.xz += (uWind * .004 * (1. + sway) + push) * vT; vec3 transformed = vec3(base.x + lp.x, lp.y, base.y + lp.z); vB = vec3(base.x, 0., base.y);`);
      s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec3 vB; varying float vT;\n#define FINE .3\n#define BLADE\n' + FIELD_GLSL).replace('#include <color_fragment>', 'float paint; diffuseColor.rgb = turf(vB.xz, paint) * mix(.86, 1.16, clamp(vT, 0., 1.));').replace('#include <lights_physical_fragment>', '#include <lights_physical_fragment>\nmaterial.specularColor *= .28;').replace('#include <normal_fragment_begin>', 'float faceDirection = 1.; vec3 normal = normalize(vNormal); vec3 nonPerturbedNormal = normal;');
    };
    m.depthWrite = false; /* blades are too fine for the depth passes: contact shading would read each one as a wall */ this.grass = new THREE.Mesh(g, m); this.grass.renderOrder = 5; this.grass.frustumCulled = false; this.grass.receiveShadow = true; this.root.add(this.grass);
  }

  // ------------------------------------------------------------- stands
  buildStands() {
    this.ribbon = new THREE.Mesh(new THREE.BufferGeometry(), this.ledMaterial(26)); this.lampStrip = new THREE.Mesh(new THREE.BufferGeometry(), new THREE.MeshBasicMaterial({ color: '#fff', side: THREE.DoubleSide, toneMapped: false }));
    const bpts = ring(-2.1), bg = new THREE.BufferGeometry(), P = [], U = [], I = []; let len = 0; bpts.forEach((p, i) => { if (i) len += Math.hypot(p[0] - bpts[i - 1][0], p[1] - bpts[i - 1][1]); P.push(p[0], .04, p[1], p[0], 1.02, p[1]); U.push(len, 0, len, 1); if (i) { const a = i * 2; I.push(a - 2, a - 1, a, a - 1, a + 1, a); } });
    bg.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); bg.setAttribute('uv', new THREE.Float32BufferAttribute(U, 2)); bg.setIndex(I); this.boards = new THREE.Mesh(bg, this.ledMaterial(20)); this.root.add(this.boards); this.buildScreen();
  }
  /** Put up the home club's ground. Only rebuilt when the home club changes. */
  raise(home, away) {
    const k = plan(home).key; if (this.bowl?.userData.key === k) return; const was = this.bowl; this.bowl = buildBowl(this, home, away); if (was) { this.sets.stadium.remove(was); was.userData.free(); } this.sets.stadium.add(this.bowl); if (this.preset) this.lamps();
  }
  /** The costlier shadow work, trimmed on slow machines. */
  shades() { const t = this.preset, l = this.q?.lite; this.fieldU.uMulti.value = l || this.place === 'park' || this.place === 'beach' ? 0 : t.multi || 0; KEY.uKeyB.value.z = l ? 0 : t.clouds ?? 0; }
  keyMode() { return this.preset.night < .4 ? (this.place === 'stadium' ? 1 : 0) : this.preset.night > .9 && this.place !== 'stadium' ? -1 : 0; }
  lamps() { const n = this.preset.night > .4; this.bowlKit.lamp.color.setScalar(n ? 5 : 1.1); this.lampStrip.material.color.setScalar(n ? 5 : 1.1); this.bowlKit.lamp2.color.setScalar(n ? 9 : 1.0); }
  ledMaterial(tile) {
    if (!this.led) { this.ledCanvas = document.createElement('canvas'); this.ledCanvas.width = 2048; this.ledCanvas.height = 96; this.led = new THREE.CanvasTexture(this.ledCanvas); this.led.wrapS = THREE.RepeatWrapping; this.led.colorSpace = THREE.SRGBColorSpace; this.led.anisotropy = 8; this.ledGain = { value: 1 }; }
    return new THREE.ShaderMaterial({ uniforms: { t: { value: this.led }, uTime: this.time, g: this.ledGain, tile: { value: tile }, ex: this.excite }, side: THREE.DoubleSide,
      vertexShader: 'varying vec2 vU; void main(){ vU = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.); }',
      fragmentShader: 'uniform sampler2D t; uniform float uTime, g, tile, ex; varying vec2 vU; void main(){ vec3 c = texture2D(t, vec2(-vU.x / tile + uTime * .035, vU.y)).rgb; vec2 px = fract(vec2(vU.x * 26., vU.y * 26.)); float d = 1. - smoothstep(.02, .10, fwidth(vU.x) * 6.); c *= mix(1., smoothstep(.55, .25, length(px - .5)) * 1.7, d); c *= 1. + ex * .8 * step(.5, fract(uTime * 3. + vU.x * .05)); if (!gl_FrontFacing) c = vec3(.10, .115, .125) * (.7 + .3 * step(.06, fract(vU.x * .5))) / g; gl_FragColor = vec4(c * g, 1.); }' });
  }
  setBoards(teams) {
    const c = this.ledCanvas, g = c.getContext('2d'); const seg = [[teams[0].primary, teams[0].secondary, teams[0].name], ['#f4f5f3', '#16201b', 'SPIRIT OF THE GAME'], [teams[1].primary, teams[1].secondary, teams[1].name], ['#16201b', '#ffffff', 'LAYOUT']];
    const w = c.width / 4; seg.forEach(([bg, fg, s], i) => { g.fillStyle = bg; g.fillRect(i * w, 0, w + 1, 96); g.fillStyle = fg; g.textAlign = 'center'; g.textBaseline = 'middle'; let fs = 66; g.font = `italic 900 ${fs}px Archivo, Arial, sans-serif`; fs *= Math.min(1, w * .86 / g.measureText(s.toUpperCase()).width); g.font = `italic 900 ${fs}px Archivo, Arial, sans-serif`; g.fillText(s.toUpperCase(), (i + .5) * w, 51); }); this.led.needsUpdate = true;
  }
  buildScreen() {
    this.scr = document.createElement('canvas'); this.scr.width = 1024; this.scr.height = 416; this.scrTex = new THREE.CanvasTexture(this.scr); this.scrTex.colorSpace = THREE.SRGBColorSpace; this.scrTex.anisotropy = 4;
    this.scrMat = new THREE.MeshBasicMaterial({ map: this.scrTex, toneMapped: false }); const s = new THREE.Mesh(new THREE.PlaneGeometry(24, 9.75), this.scrMat); s.position.set(0, 27.6, 67.2); s.rotation.set(.12, Math.PI, 0, 'YXZ'); this.root.add(s);
    const b = new THREE.Mesh(new THREE.BoxGeometry(25.4, 11, 1.2), new THREE.MeshStandardMaterial({ color: '#1b2126', roughness: .6 })); b.position.set(0, 27.6, 68); b.rotation.x = -.12; this.root.add(b);
  }
  scoreboard(teams, score, line = '') {
    const g = this.scr.getContext('2d'), W = 1024, H = 416; for (let i = 0; i < 2; i++) { g.fillStyle = teams[i].primary; g.fillRect(i * W / 2, 0, W / 2, H - 92); g.fillStyle = teams[i].secondary; g.textAlign = 'center'; g.textBaseline = 'middle'; g.font = 'italic 900 210px Archivo, Arial, sans-serif'; g.fillText(score[i], W * (.25 + i * .5), 205); g.font = '800 54px Archivo, Arial, sans-serif'; g.fillText(teams[i].name.toUpperCase(), W * (.25 + i * .5), 56, 460); }
    g.fillStyle = '#fff'; g.fillRect(0, H - 92, W, 92); g.fillStyle = '#141a16'; g.font = 'italic 900 58px Archivo, Arial, sans-serif'; g.fillText(line.toUpperCase(), W / 2, H - 42, 960); this.scrTex.needsUpdate = true;
  }

  // ------------------------------------------------------------- crowd
  /** seats: [x, y, z, facing, upper tier, height or brightness] */
  crowdMesh(root, seats) {
    for (let i = seats.length - 1; i > 0; i--) { const j = (this.rng() * (i + 1)) | 0;[seats[i], seats[j]] = [seats[j], seats[i]]; }
    const g = crowdGeometry(seats, () => this.rng()), m = this.crowdMat ??= crowdMaterial(this, this.crowdU), stood = seats.filter(s => s[5] > 1); if (stood.length) root.add(blots(stood.map(s => [s[0], s[2], .52]), this.blotK));
    const mesh = new THREE.Mesh(g, m); mesh.frustumCulled = false; root.add(mesh); this.crowds.push({ mesh, n: seats.length }); if (this.q) g.instanceCount = Math.floor(seats.length * this.q.crowd); return mesh;
  }

  // ------------------------------------------------------------- beyond the stands
  buildSurrounds() {
    const rng = this.rng;
    const gnd = new THREE.Mesh(new THREE.RingGeometry(30, 460, 64, 6).rotateX(-Math.PI / 2), this.fieldMat); gnd.position.y = -.06; this.root.add(gnd);
    const L = []; for (let i = 0; i < 150; i++) { const front = i < 100; L.push([front ? rng.range(-85, 85) : (rng.chance(.5) ? 1 : -1) * rng.range(58, 120), front ? rng.range(-118, -66) : rng.range(-90, -50), rng.range(6.5, 12.5), rng.int?.(0, 5) ?? Math.floor(rng() * 6)]); } this.root.add(woods(this, L, () => rng()), blots(L.map(t => [t[0], t[1], t[2] * .42, -.03]), this.blotK));
    const M = new THREE.Matrix4();
    // Cones, team tents, benches
    const cone = new THREE.InstancedMesh(new THREE.LatheGeometry([[0, .30], [.022, .30], [.028, .292], [.052, .19], [.056, .186], [.084, .07], [.092, .045], [.17, .035], [.178, .025], [.178, 0]].map(q => new THREE.Vector2(q[0], q[1] - .17)), 28), new THREE.MeshStandardMaterial({ color: '#ff5a1f', roughness: .6 }), 8); let c = 0; for (const x of [-HW, HW]) for (const z of [-50, -32, 32, 50]) { M.makeTranslation(x + Math.sign(x) * .12, .17, z); cone.setMatrixAt(c++, M); } cone.castShadow = true; this.cones = cone;
    this.tents = [0, 1].map(i => { const g = new THREE.Group(), z = i ? -13 : 13, mat = new THREE.MeshStandardMaterial({ color: '#fff', roughness: .8, side: THREE.DoubleSide }); { // a pop-up canopy: cloth sagging between two peaks, a scalloped skirt, and a folding frame
        const A = 2.15, L = 4.6, P = [], I = [], nx = 20, nz = 40, lift = (u, v) => { const pk = Math.max(0, 1 - Math.hypot(u, (Math.abs(v) - .5) * 2.0) * .95), edge = Math.max(Math.abs(u), Math.abs(v)); return 2.55 + 1.05 * Math.pow(pk, 1.25) + .22 * (1 - edge * edge) + .05 * Math.cos(u * 18) * edge * edge; }; for (let k = 0; k <= nz; k++) for (let q = 0; q <= nx; q++) { const u = q / nx * 2 - 1, v = k / nz * 2 - 1; P.push(u * A, lift(u, v), v * L); } for (let k = 0; k < nz; k++) for (let q = 0; q < nx; q++) { const a = k * (nx + 1) + q; I.push(a, a + nx + 1, a + 1, a + 1, a + nx + 1, a + nx + 2); }
        const rim = [], N = 88; for (let k = 0; k <= N; k++) { const t = k / N * 4, e = Math.floor(t) % 4, f = (t % 1) * 2 - 1; rim.push(e === 0 ? [f, -1] : e === 1 ? [1, f] : e === 2 ? [-f, 1] : [-1, -f]); } const o = P.length / 3; rim.forEach(([u, v], k) => { P.push(u * A, lift(u, v), v * L, u * A * 1.01, lift(u, v) - .26 - .09 * Math.abs(Math.sin(k * Math.PI / 4)), v * L * 1.005); if (k) { const a = o + k * 2; I.push(a - 2, a - 1, a, a - 1, a + 1, a); } }); const geo = new THREE.BufferGeometry(); geo.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); geo.setIndex(I); geo.computeVertexNormals(); g.add(new THREE.Mesh(geo, mat));
        const F = new Soup(), al = [.62, .64, .66]; for (const a of [-1, 1]) for (const b of [-1, 0, 1]) { const px = a * 2.05, pz = b * 4.45; F.box(px, 1.28, pz, .06, 2.56, .06, 0, 1, al); F.box(px, .03, pz, .18, .05, .18, 0, 1, [.2, .2, .2]); } for (const a of [-1, 1]) for (let k = 0; k < 8; k++) { const z0 = -4.45 + k * 1.1125, z1 = z0 + 1.1125; F.tube([a * 2.05, k % 2 ? 2.2 : 2.5, z0], [a * 2.05, k % 2 ? 2.5 : 2.2, z1], .018, al, 5); F.tube([a * 2.05, k % 2 ? 2.5 : 2.2, z0], [a * 2.05, k % 2 ? 2.2 : 2.5, z1], .018, al, 5); } for (const b of [-1, 0, 1]) for (let k = 0; k < 4; k++) { const x0 = -2.05 + k * 1.025; F.tube([x0, k % 2 ? 2.2 : 2.5, b * 4.45], [x0 + 1.025, k % 2 ? 2.5 : 2.2, b * 4.45], .018, al, 5); F.tube([x0, k % 2 ? 2.5 : 2.2, b * 4.45], [x0 + 1.025, k % 2 ? 2.2 : 2.5, b * 4.45], .018, al, 5); }
        for (let k = 0; k < 4; k++) F.box(.0, .30, -2.6 + k * 1.75, .06, .44, .5, 0, 1, [.3, .32, .34]); g.add(F.mesh(new THREE.MeshStandardMaterial({ vertexColors: true, roughness: .4, metalness: .5, side: THREE.DoubleSide }))); }
      const bench = new THREE.Mesh(new THREE.BoxGeometry(.42, .07, 6.5), new THREE.MeshStandardMaterial({ color: '#e8eaea', roughness: .6 })); bench.position.y = .48; g.add(bench); g.position.set(-HW - 3.5, 0, z); g.traverse(o => (o.castShadow = o.receiveShadow = true)); g.userData.mat = mat; prop(g, 'bag', [[-.9, -2.4, .3], [-1.1, -.6, 1.9, .92], [-.8, 1.5, -.4, 1.05]]); prop(g, 'cooler', [[.1, 3.75, 1.4]]); prop(g, 'chair', [[-1.2, 3.2, 1.3], [-1.3, -3.6, 1.8], [-1.25, 2.4, 1.6]]); return g; });
    // Floodlight masts with additive glow cards
    this.glows = []; const lampM = this.lampMat = new THREE.MeshBasicMaterial({ color: '#fff', toneMapped: false }); const gc = document.createElement('canvas'); gc.width = gc.height = 128; const gx = gc.getContext('2d'), gr = gx.createRadialGradient(64, 64, 0, 64, 64, 64); gr.addColorStop(0, 'rgba(255,255,255,1)'); gr.addColorStop(.12, 'rgba(235,242,255,.55)'); gr.addColorStop(.4, 'rgba(200,218,255,.12)'); gr.addColorStop(1, 'rgba(200,218,255,0)'); gx.fillStyle = gr; gx.fillRect(0, 0, 128, 128); const gt = new THREE.CanvasTexture(gc);
    for (const [x, z] of [[-50, -52], [50, -52], [-52, 62], [52, 62]]) { const mast = new THREE.Mesh(new THREE.CylinderGeometry(.35, .7, 40, 8), new THREE.MeshStandardMaterial({ color: '#8c959b', roughness: .5 })); mast.position.set(x, 20, z); this.root.add(mast); const pan = new THREE.Mesh(new THREE.BoxGeometry(8, 5, .4), new THREE.MeshStandardMaterial({ color: '#3a4147' })); pan.position.set(x, 41, z); pan.lookAt(0, 0, 0); this.root.add(pan); const L = new THREE.InstancedMesh(new THREE.CircleGeometry(.52, 14), lampM, 24); for (let i = 0; i < 24; i++) { M.makeTranslation((i % 6 - 2.5) * 1.25, (Math.floor(i / 6) - 1.5) * 1.15, .22); L.setMatrixAt(i, M); } L.position.copy(pan.position); L.quaternion.copy(pan.quaternion); this.root.add(L); const sp = new THREE.Sprite(new THREE.SpriteMaterial({ map: gt, blending: THREE.AdditiveBlending, depthWrite: false, transparent: true, fog: false })); sp.scale.setScalar(34); sp.position.copy(pan.position).multiplyScalar(.985); this.root.add(sp); this.glows.push(sp); }
  }

  /** Shafts of light in the damp air below each mast. */
  buildBeams() {
    this.beamK = { value: .06 }; const m = new THREE.ShaderMaterial({ uniforms: { k: this.beamK, uTime: this.time }, transparent: true, depthWrite: false, side: THREE.DoubleSide, blending: THREE.AdditiveBlending, fog: false, vertexShader: 'varying vec3 vN, vV; varying vec2 vU; varying float vD; void main(){ vU = uv; vec4 e = modelViewMatrix * vec4(position, 1.); vN = normalMatrix * normal; vV = -e.xyz; vD = -e.z; gl_Position = projectionMatrix * e; }', fragmentShader: `uniform float k, uTime; varying vec3 vN, vV; varying vec2 vU; varying float vD; ${NOISE} void main(){ float f = abs(dot(normalize(vN), normalize(vV))); float a = pow(f, 2.2) * pow(vU.y, 1.7) * k * smoothstep(2., 22., vD); a *= .75 + .5 * n2(vec2(vU.x * 26. + uTime * .05, vU.y * 5. - uTime * .1)); gl_FragColor = vec4(vec3(.74, .85, 1.) * a * 2.4, 1.); }` });
    this.beams = [[-50, -52], [50, -52], [-52, 62], [52, 62]].map(([x, z]) => { const L = 64, g = new THREE.CylinderGeometry(3.2, 17, L, 28, 1, true).translate(0, -L / 2, 0), b = new THREE.Mesh(g, m); b.position.set(x, 41, z); b.quaternion.setFromUnitVectors(new THREE.Vector3(0, -1, 0), new THREE.Vector3(-x * .8, -41, -z * .8).normalize()); b.renderOrder = 7; b.frustumCulled = false; this.sets.stadium.add(b); return b; });
  }
  // ------------------------------------------------------------- state
  /** Swap the whole setting. Sets are kept once built. */
  setVenue(key = 'stadium') {
    if (!this.sets[key]) this.root.add(this.sets[key] = BUILD[key](this)); for (const k in this.sets) this.sets[k].visible = k === key; this.place = key; if (key === 'stadium' && this.homeTeams) this.raise(...this.homeTeams); if (this.preset) KEY.uKeyA.value.w = this.keyMode();
    if (this.preset) this.shades(); this.fieldU.uKind.value = { stadium: 0, beach: 1, park: 2, campus: 0 }[key]; this.grass.visible = this.q.grass > 0 && key !== 'beach';
    const H = HORIZON[key], S = this.skyU; S.tHor.value = W[H.map]; S.uHor.value.set(H.at, H.rep, H.lo / H.rep, H.hi / H.rep); S.uHazeK.value = H.haze; S.uLamps.value = H.lamps; if (this.key) this.bakeLight();
  }
  /** Light everything from the sky that is actually up there. */
  bakeLight() {
    if (this.envRT) this.envRT.dispose(); const t = this.preset, pm = new THREE.PMREMGenerator(this.r), es = new THREE.Scene(), sk = new THREE.Mesh(this.sky.geometry, this.skyMat); const g = new THREE.Mesh(new THREE.CircleGeometry(300, 24).rotateX(-Math.PI / 2), new THREE.MeshBasicMaterial({ color: new THREE.Color(t.hemi[1]).multiplyScalar(.5) })); g.position.y = -6; es.add(sk, g); this.envRT = pm.fromScene(es, .02, .1, 900); pm.dispose(); this.scene.environment = this.envRT.texture; this.scene.environmentIntensity = t.env;
  }
  setTime(key) {
    const t = this.preset = TIMES[key], S = this.skyU, s = this.scene; this.key = key;
    S.uTop.value.set(t.top); S.uMid.value.set(t.mid); S.uLow.value.set(t.low); S.uGlow.value.set(t.glow); S.uSun.value.set(...t.sun).normalize(); S.uCloud.value = t.cloud; S.uNight.value = t.night;
    this.sun.color.set(t.sunCol); this.sun.intensity = t.sunI; this.sunDir = new THREE.Vector3(...t.sun).normalize(); KEY.uKeyA.value.set(this.sunDir.x, this.sunDir.y, this.sunDir.z, this.keyMode()); KEY.uKeyB.value.w = t.through ?? .4; this.hemi.color.set(t.hemi[0]); this.hemi.groundColor.set(t.hemi[1]); this.hemi.intensity = t.hemi[2];
    this.fill.color.set(t.rimCol); this.shades(); for (const b of this.beams) b.visible = t.night > .4; this.beamK.value = t.night > .9 ? .060 : .035; s.fog = new THREE.Fog(t.fog[0], t.fog[1], t.fog[2]); this.fieldU.uWetness.value = key === 'rain' ? 1 : 0; this.ledGain.value = t.night > .4 ? 1.5 : 1.05; this.scrMat.color.setScalar(t.night > .4 ? 1.5 : 1.0);
    if (this.bowlKit) this.lamps(); this.lampMat.color.setScalar(t.night > .4 ? 7 : .8); for (const g of this.glows) g.material.opacity = t.night > .9 ? .9 : t.night > .4 ? .5 : 0;
S.tSky.value = W[t.sky]; S.uGain.value.set(...t.gain); S.uHorLit.value.set(...t.lit).multiplyScalar(t.night > .9 ? .12 : 1); S.uHaze.value.set(t.fog[0]); S.uFogC.value.set(t.fog[0]).multiplyScalar(t.night > .9 ? .22 : 1); S.uHazeS.value = key === 'golden' ? .22 : .42; this.lit.value.set(...t.lit); this.blotK.value = t.night > .9 ? .35 : key === 'rain' ? .3 : .5; this.bakeLight();
  }
  setTeams(teams) { const id = plan(teams[0]); this.fieldU.uMow.value = id.pattern; this.healed(id.seed); this.paint(teams); this.setBoards(teams); this.crowdU.uA.value.set(teams[0].primary); this.crowdU.uB.value.set(teams[1].primary); if (this.place === 'stadium') this.raise(teams[0], teams[1]); this.homeTeams = teams; this.tents.forEach((t, i) => t.userData.mat.color.set(teams[i].primary)); this.scoreboard(teams, [0, 0], 'Welcome'); }
  setQuality(q) {
    this.q = q; const sh = this.sun.shadow; sh.mapSize.set(q.shadow, q.shadow); if (sh.map) { sh.map.dispose(); sh.map = null; } const e = this.ext = q.shadow >= 4096 ? 27 : 23; Object.assign(sh.camera, { left: -e, right: e, top: e, bottom: -e, near: 1, far: 160 }); sh.camera.updateProjectionMatrix();
    if (this.liteOn !== !!q.lite) { this.liteOn = !!q.lite; const D = this.fieldMat.defines ??= {}; if (q.lite) D.LITE = 1; else delete D.LITE; this.fieldMat.needsUpdate = true; } if (this.preset) this.shades();
    this.grass.visible = q.grass > 0 && this.place !== 'beach'; this.grass.geometry.instanceCount = Math.floor(this.grassMax * q.grass); if (this.seatIM) this.seatIM.geometry = seat(q.hero); for (const c of this.crowds) c.mesh.geometry.instanceCount = Math.floor(c.n * q.crowd);
  }
  cheer(v, hold = 1) { this.exciteT = Math.max(this.exciteT, v * (1 + hold)); }
  update(dt, focus, cam, wind, players) {
    this.time.value += dt; KEY.uKeyB.value.x += dt * (.004 + wind.x * .0012); KEY.uKeyB.value.y += dt * wind.z * .0012; this.exciteT = Math.max(0, this.exciteT - dt * .42); const ex = clamp(this.exciteT, 0, 1); this.excite.value += (ex - this.excite.value) * Math.min(1, dt * 5); this.wind.value.set(wind.x, wind.z); this.sky.position.copy(cam.position);
    // Snap the shadow frustum to texels so edges do not crawl as it follows play.
    const tx = this.ext * 2 / this.q.shadow * 8; const fx = Math.round(focus.x / tx) * tx, fz = Math.round(focus.z / tx) * tx; this.sun.target.position.set(fx, 0, fz); this.sun.position.set(fx, 0, fz).addScaledVector(this.sunDir, 80); this.sun.target.updateMatrixWorld();
    this.grassU.uFocus.value.copy(focus); if (this.scarred) { this.scarred = false; this.scar.needsUpdate = true; }
    // The rim: a light that always sits beyond the players, on the opposite side to the sun, so they lift off the background.
    const F = this.fill, f = _f.set(0, 0, -1).applyQuaternion(cam.quaternion); f.y = 0; f.normalize(); const rx = -f.z, rz = f.x, side = this.sunDir.x * rx + this.sunDir.z * rz > 0 ? -1 : 1, near = clamp(1.5 - cam.position.distanceTo(focus) / 14, 0, 1); this.rimS = (this.rimS ?? side) + (side - (this.rimS ?? side)) * Math.min(1, dt * 2.5); F.target.position.copy(focus); F.position.set(focus.x + (f.x * .75 + rx * this.rimS * .62) * 40, 24 + near * 6, focus.z + (f.z * .75 + rz * this.rimS * .62) * 40); F.target.updateMatrixWorld(); F.intensity = this.preset.rim * (1 + near * .35); { const s2 = -this.rimS; SOFT.uSoftDir.value.set(s2 * .55, .42, .72).normalize(); SOFT.uSoftCol.value.copy(this.sun.color).lerp(_c.set('#fff2e4'), .6).multiplyScalar(near * (this.preset.soft ?? 1.1)); }
    const k = keyAt(focus.x, .5, focus.z); this.adapt = (this.adapt ?? 1) + (1 + (1 - k) * .20 - (this.adapt ?? 1)) * Math.min(1, dt * 1.6); if (players) players.forEach((p, i) => this.uP.value[i].set(p.x, p.z, p.y));
  }
}
const _f = new THREE.Vector3(), _c = new THREE.Color();
