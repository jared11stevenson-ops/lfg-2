// Venue: turf, stands, crowd, sky and lighting presets.
import * as THREE from 'three';
import { makeRng, clamp, lerp } from '../util.js';
import { BUILD } from './sets.js';
import { FIELD } from '../sim/config.js';
export { VENUES } from './sets.js';

export const TIMES = {
  day:    { name: 'Day', sun: [.45, .78, .32], sunCol: '#fff3e0', sunI: 4.3, hemi: ['#bcdcff', '#7f8a5c', 1.0], env: .70, top: '#1f66bd', mid: '#8fc3ea', low: '#dcebef', glow: '#fff6e0', cloud: .52, fog: ['#c3dbe6', 70, 430], exp: 1.42, night: 0, tint: [1.015, 1.0, .97], sat: 1.08, bloom: .32 },
  golden: { name: 'Sunset', sun: [-.74, .46, -.44], sunCol: '#ffb878', sunI: 4.6, hemi: ['#b4c2ea', '#a08458', 1.55], env: .9, top: '#34548f', mid: '#e79a6a', low: '#ffd08e', glow: '#ffdf9e', cloud: .60, fog: ['#eab487', 70, 420], exp: 1.6, night: .15, tint: [1.03, .995, .95], sat: 1.10, bloom: .34 },
  night:  { name: 'Night', sun: [.42, .82, -.30], sunCol: '#eef3ff', sunI: 3.3, hemi: ['#4a5f8c', '#3d4a33', 1.1], env: .5, top: '#060a1a', mid: '#101c3a', low: '#2a3357', glow: '#223', cloud: .35, fog: ['#141d36', 90, 520], exp: 1.6, night: 1, tint: [.97, 1.0, 1.05], sat: 1.08, bloom: .62 },
  rain:   { name: 'Rain', sun: [.30, .85, .25], sunCol: '#cfdbe6', sunI: 1.5, hemi: ['#a7b6c2', '#50583f', 1.25], env: .80, top: '#5c6b78', mid: '#8b99a3', low: '#aab4b8', glow: '#cdd6da', cloud: .95, fog: ['#97a4ab', 45, 330], exp: 1.85, night: .45, tint: [.97, 1.0, 1.03], sat: .94, bloom: .42 },
};

const NOISE = `
float h21(vec2 p){ vec3 q = fract(vec3(p.xyx) * .1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float n2(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.-2.*f); return mix(mix(h21(i), h21(i+vec2(1,0)), f.x), mix(h21(i+vec2(0,1)), h21(i+vec2(1,1)), f.x), f.y); }
float fbm(vec2 p){ float a = .5, s = 0.; for (int i = 0; i < 5; i++) { s += a * n2(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p; a *= .5; } return s; }`;

const HW = FIELD.halfW, glf = v => v.toFixed(3);
const FIELD_GLSL = NOISE + `
uniform sampler2D uArt; uniform vec3 uZoneA, uZoneB; uniform float uWetness, uKind;
float ln(float d, float w){ float a = fwidth(d) + 1e-4; return 1. - smoothstep(w - a, w + a, abs(d)); }
vec3 sand(vec2 p, out float paint){
  vec2 a = abs(p); float inside = step(a.x, ${glf(HW)}) * step(a.y, 50.), px = length(fwidth(p)); float big = fbm(p * .16);
  vec3 c = mix(vec3(.330, .240, .135), vec3(.445, .335, .200), big); float rip = sin(p.x * 3.1 + fbm(p * .5) * 9. + p.y * .7); c *= 1. + rip * .045 * (1. - smoothstep(.1, .5, px)) * (1. - inside * .6);
  float scuff = fbm(p * 1.1) * .7 + n2(p * 6.7 + 4.) * .3; c *= 1. - smoothstep(.40, .80, scuff) * .13 * inside * (1. - smoothstep(.06, .4, px)); c *= 1. + (1. - smoothstep(.01, .06, px)) * .5 * (n2(p * 90.) - .5) + (1. - smoothstep(.04, .22, px)) * .22 * (n2(p * 26.) - .5);
  float wetS = smoothstep(31.5, 39.5, p.x + 2.5 * sin(p.y * .045)); c = mix(c, c * vec3(.55, .52, .50), wetS); vec3 zc = p.y > 0. ? uZoneA : uZoneB; c = mix(c, zc * (.55 + big * .5) + .035, step(32., a.y) * inside * .50);
  float yl = step(a.x, ${glf(HW + .05)}), xl = step(a.y, 50.05); paint = max(ln(a.x - ${glf(HW)}, .07) * xl, max(ln(a.y - 50., .07) * yl, ln(a.y - 32., .07) * yl));
  vec4 art = texture2D(uArt, vec2(.5 - p.x / ${glf(HW * 2)}, .5 - p.y / 100.)); art.a *= inside; c = mix(c, art.rgb * .8, art.a * .50 * (.5 + .7 * n2(p * 5.))); c = mix(c, vec3(.05, .20, .55), paint); return c * mix(1., .66, uWetness);
}
vec3 turf(vec2 p, out float paint){
  if (uKind > .5 && uKind < 1.5) return sand(p, paint);
  float stripe = smoothstep(-.12, .12, sin(p.y * 3.14159 / 6.4)); vec2 a = abs(p);
  float inside = step(a.x, ${glf(HW)}) * step(a.y, 50.);
  if (uKind > 1.5) stripe = mix(.45, stripe, .22 * inside);
  vec3 c = mix(vec3(.050, .126, .025), vec3(.076, .172, .036), stripe);
  // Mown grass leans away from the mower: each stripe catches the light differently as you move round it.
  vec2 vd = normalize(p - cameraPosition.xz + 1e-3); c *= 1. + (stripe * 2. - 1.) * vd.y * .10;
  float big = fbm(p * .11), mid = n2(p * .9); c *= .72 + .54 * big; c = mix(c, vec3(.128, .150, .045), smoothstep(.50, .85, fbm(p * .23 + 7.)) * .26);
  c *= .90 + .20 * mid;
  float px = length(fwidth(p)); float fine = (1. - smoothstep(.02, .12, px)) * FINE;
  c *= 1. + (1. - smoothstep(.08, .5, px)) * (.30 * (n2(p * vec2(9., 6.)) - .5) + .22 * (n2(p * 3.1 + 5.) - .5)) + (1. - smoothstep(.05, .28, px)) * .34 * FINE * (n2(p * vec2(22., 15.)) - .5);
  c *= 1. + fine * (.55 * (n2(p * vec2(46., 30.)) - .5) + .40 * (n2(p * vec2(120., 90.)) - .5));
  // End zones are tinted turf, not flat paint.
  float ez = step(32., a.y) * inside; vec3 zc = p.y > 0. ? uZoneA : uZoneB; c = mix(c, zc * (.62 + .22 * mid + .30 * stripe) * .62, ez * .58);
  float wear = (uKind > 1.5 ? 1.9 : 1.) * smoothstep(.55, .85, fbm(p * .5 + 3.) + .22 * exp(-abs(a.y - 32.) * .35)) * inside; c = mix(c, vec3(.17, .14, .07), wear * .28);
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

const light = c => { const q = new THREE.Color(c); return Math.sqrt(q.r * .3 + q.g * .59 + q.b * .11); };
export class Venue {
  constructor(renderer, scene, q) {
    this.r = renderer; this.scene = scene; this.q = q; this.root = new THREE.Group(); scene.add(this.root);
    this.time = { value: 0 }; this.excite = { value: 0 }; this.exciteT = 0; this.wind = { value: new THREE.Vector2(1, 0) }; this.focus = new THREE.Vector3(); this.rng = makeRng(4242);
    this.uP = { value: Array.from({ length: 14 }, () => new THREE.Vector3(0, 0, 99)) };
    this.sun = new THREE.DirectionalLight('#fff', 3); this.sun.castShadow = true; this.sun.shadow.normalBias = .025; this.sun.shadow.bias = -.0002; this.sun.shadow.radius = 2.2; scene.add(this.sun, this.sun.target);
    this.hemi = new THREE.HemisphereLight('#fff', '#444', 1); scene.add(this.hemi);
    this.fill = new THREE.DirectionalLight('#9fb8ff', 0); this.fill.position.set(-30, 25, 30); scene.add(this.fill);
    this.crowds = []; this.noise = NOISE; this.crowdU = { uTime: this.time, uEx: this.excite, uA: { value: new THREE.Color('#fff') }, uB: { value: new THREE.Color('#fff') }, uSide: { value: 0 } };
    this.buildSky(); this.buildField(); const all = this.root; this.sets = { stadium: this.root = new THREE.Group() }; all.add(this.root); this.buildStands(); this.buildSurrounds(); this.root = all; all.add(this.cones, ...this.tents); this.place = 'stadium';
    this.buildGrass(); this.setQuality(q);
  }

  // ------------------------------------------------------------- sky
  buildSky() {
    const U = this.skyU = { uTop: { value: new THREE.Color() }, uMid: { value: new THREE.Color() }, uLow: { value: new THREE.Color() }, uGlow: { value: new THREE.Color() }, uSun: { value: new THREE.Vector3(0, 1, 0) }, uCloud: { value: .5 }, uNight: { value: 0 }, uTime: this.time };
    this.skyMat = new THREE.ShaderMaterial({ uniforms: U, side: THREE.BackSide, depthWrite: false, fog: false,
      vertexShader: 'varying vec3 vD; void main(){ vD = position; vec4 p = projectionMatrix * vec4(mat3(modelViewMatrix) * position, 1.); gl_Position = p.xyww; }',
      fragmentShader: `varying vec3 vD; uniform vec3 uTop, uMid, uLow, uGlow, uSun; uniform float uCloud, uNight, uTime; ${NOISE}
      void main(){ vec3 d = normalize(vD); float h = max(d.y, 0.); vec3 c = mix(uLow, uMid, smoothstep(0., .16, h)); c = mix(c, uTop, smoothstep(.10, .72, h));
        float s = max(dot(d, normalize(uSun)), 0.); float day = 1. - step(.9, uNight);
        c += uGlow * (pow(s, 9.) * .28 + pow(s, 90.) * .7) * day; c += uGlow * smoothstep(.99955, .9998, s) * 22. * day * (1. - smoothstep(.7, .95, uCloud));
        if (d.y > .015) { vec2 q = d.xz / (d.y + .13) * .85 + uTime * .004; float f = fbm(q * 1.25 + fbm(q * 2.1) * .55); float cov = smoothstep(1. - uCloud * .82, 1.28 - uCloud * .45, f + .16); float under = fbm(q * 1.25 + vec2(.07, .05) + normalize(uSun.xz + 1e-3) * .10);
          vec3 lit = mix(uLow * .72 + uTop * .10, vec3(1.) * mix(vec3(1.), uGlow, .55) * (1. - uNight * .92) + uMid * .12, clamp((f - under) * 3.2 + .62, 0., 1.)); lit += uGlow * pow(s, 5.) * .30 * day;
          c = mix(c, lit, cov * smoothstep(.015, .16, d.y) * .90); }
        if (uNight > .9) { vec2 g = d.xz / (d.y + .4) * 130.; vec2 id = floor(g); float st = step(.992, h21(id)) * smoothstep(.45, .0, length(fract(g) - .5)); c += st * vec3(.8, .9, 1.) * smoothstep(.12, .4, d.y) * (.5 + .5 * sin(uTime * 2. + h21(id) * 40.)); }
        gl_FragColor = vec4(c, 1.); }` });
    this.sky = new THREE.Mesh(new THREE.SphereGeometry(400, 32, 20), this.skyMat); this.sky.frustumCulled = false; this.sky.renderOrder = -10; this.root.add(this.sky);
  }

  // ------------------------------------------------------------- turf
  buildField() {
    this.artCanvas = document.createElement('canvas'); this.artCanvas.width = 1024; this.artCanvas.height = 2438; this.art = new THREE.CanvasTexture(this.artCanvas); this.art.anisotropy = 8; this.art.flipY = false; this.art.colorSpace = THREE.SRGBColorSpace;
    this.fieldU = { uArt: { value: this.art }, uZoneA: { value: new THREE.Color('#234') }, uZoneB: { value: new THREE.Color('#432') }, uWetness: { value: 0 }, uKind: { value: 0 }, uP: this.uP };
    const m = this.fieldMat = new THREE.MeshStandardMaterial({ roughness: .94, metalness: 0 });
    m.onBeforeCompile = s => {
      Object.assign(s.uniforms, this.fieldU);
      s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vW;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvW = (modelMatrix * vec4(position, 1.)).xyz;');
      s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec3 vW; uniform vec3 uP[14];\n#define FINE 1.\n' + FIELD_GLSL)
        .replace('#include <color_fragment>', `float paint; diffuseColor.rgb = turf(vW.xz, paint); float occ = 1.;
          for (int i = 0; i < 14; i++) { vec2 q = vW.xz - uP[i].xy; float dq = dot(q, q); occ *= 1. - (.42 * exp(-dq * 9.) + .16 * exp(-dq * 2.2)) * exp(-uP[i].z * 1.6); } diffuseColor.rgb *= occ;`)
        .replace('#include <roughnessmap_fragment>', 'float pud = uWetness * smoothstep(.54, .74, fbm(vW.xz * .32 + 11.)) * .8; float roughnessFactor = mix(roughness - uWetness * .18, .34, pud);')
        .replace('#include <normal_fragment_maps>', `{ vec2 p = vW.xz; float k = 1. - smoothstep(.02, .10, length(fwidth(p))); float fq = uKind > .5 && uKind < 1.5 ? 5. : 38.; float a = n2(p * fq), b = n2(p * fq + vec2(.9, 0.)), c = n2(p * fq + vec2(0., .9)); normal = normalize(normal + (viewMatrix * vec4(a - b, 0., a - c, 0.)).xyz * .55 * mix(k, 1. - smoothstep(.1, .5, length(fwidth(p))), step(fq, 6.)) * (1. - pud)); }`);
    };
    const g = new THREE.PlaneGeometry(82, 140, 1, 1).rotateX(-Math.PI / 2); this.field = new THREE.Mesh(g, m); this.field.receiveShadow = true; this.root.add(this.field);
  }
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
    const m = new THREE.MeshLambertMaterial({ side: THREE.DoubleSide }); this.grassU = { uFocus: { value: new THREE.Vector3() }, uTime: this.time, uWind: this.wind };
    m.onBeforeCompile = s => {
      Object.assign(s.uniforms, this.fieldU, this.grassU);
      s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nattribute vec4 aI; uniform vec3 uFocus; uniform float uTime; uniform vec2 uWind; uniform vec3 uP[14]; varying vec3 vB; varying float vT;')
        .replace('#include <beginnormal_vertex>', 'vec3 objectNormal = vec3(0., 1., 0.);')
        .replace('#include <begin_vertex>', `const float S = 30.; vec2 base = aI.xy + floor((uFocus.xz - aI.xy) / S + .5) * S; float dist = distance(base, uFocus.xz); float fade = 1. - smoothstep(9., 14.8, dist);
          float outside = step(${glf(HW - .1)}, abs(base.x)) * .35; float hgt = (.058 + outside * .05) * aI.w * fade; float cs = cos(aI.z), sn = sin(aI.z); vec3 lp = position; lp.xz = mat2(cs, sn, -sn, cs) * lp.xz * 1.25; vT = lp.y;
          vec2 push = vec2(0.); for (int i = 0; i < 14; i++) { vec2 q = base - uP[i].xy; float e = exp(-dot(q, q) * 14.) * step(uP[i].z, .2); push += normalize(q + 1e-3) * e * .05; hgt *= 1. - e * .6; }
          float sway = sin(uTime * 2.6 + base.x * .7 + base.y * .5) * .5 + sin(uTime * 5.1 + base.x * 2.1) * .25; lp.y *= hgt; lp.xz += (uWind * .004 * (1. + sway) + push) * vT; vec3 transformed = vec3(base.x + lp.x, lp.y, base.y + lp.z); vB = vec3(base.x, 0., base.y);`);
      s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec3 vB; varying float vT;\n#define FINE .3\n' + FIELD_GLSL).replace('#include <color_fragment>', 'float paint; diffuseColor.rgb = turf(vB.xz, paint) * mix(.84, 1.42, clamp(vT, 0., 1.));').replace('#include <normal_fragment_begin>', 'float faceDirection = 1.; vec3 normal = normalize(vNormal); vec3 nonPerturbedNormal = normal;');
    };
    this.grass = new THREE.Mesh(g, m); this.grass.frustumCulled = false; this.grass.receiveShadow = true; this.root.add(this.grass);
  }

  // ------------------------------------------------------------- stands
  path(d, open) {
    // Rounded U around the pitch, offset outward by d. Returns points with outward normals.
    const hx = HW + 7, hz = 57, r = 15, out = []; const R = r + d; const push = (x, z, nx, nz) => out.push([x + nx * d, z + nz * d, nx, nz]);
    const zEnd = -46; for (let i = 0; i <= 16; i++) push(-hx, lerp(zEnd, hz - r, i / 16), -1, 0);
    for (let i = 1; i <= 8; i++) { const a = i / 8 * Math.PI / 2; out.push([-hx + r - Math.cos(a) * R, hz - r + Math.sin(a) * R, -Math.cos(a), Math.sin(a)]); }
    for (let i = 1; i <= 6; i++) push(lerp(-hx + r, hx - r, i / 6), hz, 0, 1);
    for (let i = 1; i <= 8; i++) { const a = i / 8 * Math.PI / 2; out.push([hx - r + Math.sin(a) * R, hz - r + Math.cos(a) * R, Math.sin(a), Math.cos(a)]); }
    for (let i = 1; i <= 16; i++) push(hx, lerp(hz - r, zEnd, i / 16), 1, 0);
    return out;
  }
  sweep(profile, mat, shade = () => 1) {
    // profile: [[distance outward, height], ...]
    const rows = profile.map(p => this.path(p[0])), n = rows[0].length, P = [], C = [], U = [], I = [];
    for (let j = 0; j < profile.length - 1; j++) {
      const o = P.length / 3; let len = 0;
      for (let i = 0; i < n; i++) { if (i) len += Math.hypot(rows[j][i][0] - rows[j][i - 1][0], rows[j][i][1] - rows[j][i - 1][1]); for (const k of [j, j + 1]) { const p = rows[k][i], s = shade(profile[k][0], profile[k][1], j); P.push(p[0], profile[k][1], p[1]); C.push(s, s, s); U.push(len, k); } }
      for (let i = 0; i < n - 1; i++) { const a = o + i * 2; I.push(a, a + 1, a + 2, a + 1, a + 3, a + 2); }
    }
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); g.setAttribute('color', new THREE.Float32BufferAttribute(C, 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute(U, 2)); g.setIndex(I); g.computeVertexNormals();
    const m = new THREE.Mesh(g, mat); this.root.add(m); return m;
  }
  buildStands() {
    const std = (c, r = .85, o = {}) => new THREE.MeshStandardMaterial({ color: c, roughness: r, side: THREE.DoubleSide, vertexColors: true, ...o });
    const rows = []; const tier = (d0, h0, n, dd, dh) => { const p = [[d0, h0 - dh]]; for (let i = 0; i < n; i++) { const d = d0 + i * dd, h = h0 + i * dh; p.push([d, h]); p.push([d + dd, h]); rows.push([d + dd * .55, h, h0 > 6]); } return p; };
    const lower = tier(0, 1.5, 13, .92, .44), upper = tier(11.4, 10.2, 11, .90, .62);
    const seat = std('#5a6672', .8); this.seatMat = seat; seat.onBeforeCompile = s => { s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec2 vS;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvS = uv;'); s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec2 vS;').replace('#include <color_fragment>', '#include <color_fragment>\nfloat sx = fract(vS.x / .58); float aisle = step(fract(vS.x / 14.), .085); diffuseColor.rgb *= mix(.55 + .6 * smoothstep(.0, .12, sx) * smoothstep(1., .88, sx), 1.55, aisle);'); };
    this.sweep(lower, seat, (d, h) => .75 + .25 * clamp(1 - d / 14, 0, 1)); this.sweep(upper, seat, (d, h) => .72);
    this.sweep([[0, 0], [0, 1.06]], std('#d9dde0', .6));
    this.sweep([[12.0, 6.8], [12.0, 8.8], [11.2, 8.9], [11.2, 9.6]], std('#2a3138', .7), (d, h) => h < 8.8 ? .35 : 1);
    this.ribbon = this.sweep([[11.12, 8.95], [11.12, 9.55]], this.ledMaterial(26, 1));
    this.sweep([[21.4, 16.4], [21.6, 24.5]], std('#8d979f', .7), () => .55);
    this.sweep([[22.2, 25.2], [6.0, 22.4], [6.0, 21.9], [22.2, 24.3]], std('#eef1f2', .55), (d, h, j) => j === 2 ? .52 : 1);
    this.lampStrip = this.sweep([[7.2, 21.95], [8.0, 22.05]], new THREE.MeshBasicMaterial({ color: '#fff', side: THREE.DoubleSide, toneMapped: false }));
    this.sweep([[21.7, 0], [21.7, 24.5]], std('#a9b1b6', .8));
    // Raking roof trusses
    const tr = new THREE.InstancedMesh(new THREE.BoxGeometry(.32, .5, 17), std('#c5ccd1', .5, { vertexColors: false }), 60); let k = 0; const mtx = new THREE.Matrix4(), q = new THREE.Quaternion(), e = new THREE.Euler();
    const mid = this.path(14); for (let i = 0; i < mid.length && k < 60; i++) { const [x, z, nx, nz] = mid[i]; e.set(-.165, Math.atan2(nx, nz), 0, 'YXZ'); q.setFromEuler(e); mtx.compose(new THREE.Vector3(x, 24.2, z), q, new THREE.Vector3(1, 1, 1)); tr.setMatrixAt(k++, mtx); } tr.count = k; this.root.add(tr);
    // Pitch-side boards
    const bpts = this.path(-2.1), bg = new THREE.BufferGeometry(), P = [], U = [], I = []; let len = 0; bpts.forEach((p, i) => { if (i) len += Math.hypot(p[0] - bpts[i - 1][0], p[1] - bpts[i - 1][1]); P.push(p[0], .04, p[1], p[0], 1.0, p[1]); U.push(len, 0, len, 1); if (i) { const a = i * 2; I.push(a - 2, a - 1, a, a - 1, a + 1, a); } });
    bg.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); bg.setAttribute('uv', new THREE.Float32BufferAttribute(U, 2)); bg.setIndex(I); this.boards = new THREE.Mesh(bg, this.ledMaterial(20, 1)); this.root.add(this.boards);
    this.buildCrowd(rows); this.buildScreen();
  }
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
  buildCrowd(rows) {
    const seats = []; for (const [d, h, up] of rows) { const pt = this.path(d); let acc = 0; for (let i = 1; i < pt.length; i++) { const [x0, z0, nx, nz] = pt[i - 1], [x1, z1] = pt[i], L = Math.hypot(x1 - x0, z1 - z0); for (; acc < L; acc += .60) { const t = acc / L; if (this.rng() < (up ? .74 : .92)) seats.push([lerp(x0, x1, t), h, lerp(z0, z1, t), Math.atan2(-nx, -nz) + this.rng.range(-.25, .25), up]); } acc -= L; } }
    this.crowdMesh(this.root, seats);
  }
  /** seats: [x, y, z, facing, upper tier, height or brightness] */
  crowdMesh(root, seats) {
    const parts = [], add = (g, part, off) => { g = g.index ? g.toNonIndexed() : g; const n = g.attributes.position.count, a = new Float32Array(n).fill(part); g.translate(...off); g.deleteAttribute('uv'); parts.push([g, a]); };
    add(new THREE.CylinderGeometry(.13, .19, .52, 6, 1), 0, [0, .30, 0]); add(new THREE.OctahedronGeometry(.12, 1), 1, [0, .70, 0]); add(new THREE.BoxGeometry(.075, .46, .075), 2, [-.215, .30, .02]); add(new THREE.BoxGeometry(.075, .46, .075), 3, [.215, .30, .02]);
    let n = 0; for (const [g] of parts) n += g.attributes.position.count; const P = new Float32Array(n * 3), N = new Float32Array(n * 3), A = new Float32Array(n); let o = 0; for (const [g, a] of parts) { P.set(g.attributes.position.array, o * 3); N.set(g.attributes.normal.array, o * 3); A.set(a, o); o += a.length; }
    const g = new THREE.InstancedBufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(P, 3)); g.setAttribute('normal', new THREE.BufferAttribute(N, 3)); g.setAttribute('part', new THREE.BufferAttribute(A, 1));
    for (let i = seats.length - 1; i > 0; i--) { const j = (this.rng() * (i + 1)) | 0;[seats[i], seats[j]] = [seats[j], seats[i]]; }
    const I = new Float32Array(seats.length * 4), J = new Float32Array(seats.length * 4);
    seats.forEach((s, i) => { I.set([s[0], s[1], s[2], s[3]], i * 4); J.set([this.rng(), this.rng(), s[4] ? .62 : s[5] ? Math.min(1, s[5]) : .92, s[5] > 1 ? s[5] : 1], i * 4); });
    g.setAttribute('iP', new THREE.InstancedBufferAttribute(I, 4)); g.setAttribute('iR', new THREE.InstancedBufferAttribute(J, 4));
    const m = new THREE.MeshLambertMaterial(); m.onBeforeCompile = s => {
      Object.assign(s.uniforms, this.crowdU);
      s.vertexShader = s.vertexShader.replace('#include <common>', `#include <common>\nattribute float part; attribute vec4 iP; attribute vec4 iR; uniform float uTime, uEx, uSide; uniform vec3 uA, uB; varying vec3 vC; float hh(float x){ return fract(sin(x * 91.7) * 4373.5); }`)
        .replace('#include <beginnormal_vertex>', 'float cs = cos(iP.w), sn = sin(iP.w); mat2 rot = mat2(cs, -sn, sn, cs); vec3 objectNormal = normal; objectNormal.xz = rot * objectNormal.xz; objectNormal = normalize(objectNormal + vec3(0., .35, 0.));')
        .replace('#include <begin_vertex>', `vec3 transformed = position; float r = iR.x, r2 = iR.y; float fan = step(0., iP.x) ; float mood = clamp(uEx * (1.25 + r * .6) - r2 * .45, 0., 1.);
          float up = step(1.5, part) * smoothstep(.15, .6, mood) * step(.25, r2); if (up > 0.) { transformed.y = .53 + (.53 - transformed.y) * .95 + .02; transformed.x += sign(transformed.x) * .05 * sin(uTime * 9. + r * 30.); }
          float beat = uTime * (6.5 + r * 2.5) + r * 40.; transformed.y += mood * abs(sin(beat)) * .22 + step(.35, mood) * .20; transformed.x += sin(uTime * (.7 + r) + r2 * 30.) * .025 * transformed.y;
          transformed *= .94 + r2 * .16; transformed.y *= iR.w; transformed.xz = rot * transformed.xz; transformed += iP.xyz;
          vec3 fc = fan > .5 ? uA : uB; float pick = hh(r + r2 * 3.1); vec3 other = .14 + .72 * vec3(hh(r * 7.), hh(r2 * 5.), hh(r + r2)); vec3 shirt = pick < .50 ? fc : mix(other, vec3(dot(other, vec3(.333))), .45); vec3 skin = mix(vec3(.24, .13, .08), vec3(.80, .55, .40), hh(r2 * 13.)); vec3 hair = mix(vec3(.03, .02, .015), vec3(.35, .22, .1), hh(r * 17.) * hh(r2 * 9.));
          vC = part < .5 ? shirt : part < 1.5 ? (position.y > .725 || position.z < -.03 ? hair : skin) : (position.y > .30 ? shirt : skin); vC *= iR.z * (.55 + .45 * smoothstep(0., .5, position.y)); `);
      s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec3 vC;').replace('#include <color_fragment>', 'diffuseColor.rgb = vC;');
    };
    const mesh = new THREE.Mesh(g, m); mesh.frustumCulled = false; root.add(mesh); this.crowds.push({ mesh, n: seats.length }); if (this.q) g.instanceCount = Math.floor(seats.length * this.q.crowd); return mesh;
  }

  // ------------------------------------------------------------- beyond the stands
  leafMaterial() {
    const m = new THREE.MeshLambertMaterial({ color: '#fff' }); m.onBeforeCompile = s => {
      s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vQ;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvQ = (instanceMatrix * vec4(position, 1.)).xyz;');
      s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec3 vQ;\n' + NOISE).replace('#include <color_fragment>', `#include <color_fragment>
        vec2 a = vQ.xy * 2.1 + vQ.z * 1.3; float lf = n2(a * 2.2) * .5 + n2(a * 5.1 + 3.) * .32 + n2(a * 11. + 9.) * .18; float edgeN = 1. - abs(dot(normalize(vNormal), normalize(vViewPosition)));
        if (edgeN > .62 && n2(a * 6. + 2.) > 1.62 - edgeN) discard; diffuseColor.rgb *= mix(vec3(.34, .42, .38), vec3(1.5, 1.42, 1.05), smoothstep(.28, .72, lf));`);
    }; return m;
  }
  buildSurrounds() {
    const rng = this.rng, C = c => new THREE.Color(c);
    const gnd = new THREE.Mesh(new THREE.RingGeometry(30, 460, 64, 6).rotateX(-Math.PI / 2), new THREE.MeshLambertMaterial({ color: '#46603a' })); gnd.position.y = -.06; this.root.add(gnd);
    // Hills
    const hg = new THREE.PlaneGeometry(1, 1, 120, 10), hp = hg.attributes.position; for (let i = 0; i < hp.count; i++) { const a = (hp.getX(i) + .5) * Math.PI * 2, v = hp.getY(i) + .5, r = lerp(210, 390, v); const n = Math.sin(a * 3.1) * .4 + Math.sin(a * 7.3 + 1) * .25 + Math.sin(a * 17 + 2) * .12 + .7; hp.setXYZ(i, Math.cos(a) * r, -1 + Math.pow(v, 1.4) * 46 * n, Math.sin(a) * r); } hg.computeVertexNormals();
    this.hills = new THREE.Mesh(hg, new THREE.MeshLambertMaterial({ color: '#4f6b4c', side: THREE.DoubleSide })); this.root.add(this.hills);
    // City beyond the open end
    const n = 130, bm = new THREE.MeshLambertMaterial({ color: '#dfe5ea' }); this.cityU = { uNight: this.skyU.uNight }; bm.onBeforeCompile = s => { Object.assign(s.uniforms, this.cityU); s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vP; varying vec3 vNn;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvP = (modelMatrix * instanceMatrix * vec4(position, 1.)).xyz; vNn = normal;'); s.fragmentShader = s.fragmentShader.replace('#include <common>', `#include <common>\nvarying vec3 vP; varying vec3 vNn; uniform float uNight; ${NOISE}`).replace('#include <color_fragment>', `#include <color_fragment>\nvec2 w = vec2(abs(vNn.x) > .5 ? vP.z : vP.x, vP.y) / vec2(2.6, 3.1); vec2 f = fract(w); float win = step(.22, f.x) * step(f.x, .80) * step(.25, f.y) * step(f.y, .78) * step(abs(vNn.y), .5); float lit = step(.70, h21(floor(w) + floor(vP.xz * .02))) * (.35 + .65 * h21(floor(w) * 1.7)); diffuseColor.rgb = mix(diffuseColor.rgb, diffuseColor.rgb * .55, win); vec3 glowW = vec3(1., .78, .48) * win * lit * smoothstep(.3, 1., uNight) * 1.5;`).replace('#include <emissivemap_fragment>', 'totalEmissiveRadiance += glowW;'); };
    const city = new THREE.InstancedMesh(new THREE.BoxGeometry(1, 1, 1), bm, n), M = new THREE.Matrix4(), Qn = new THREE.Quaternion(); for (let i = 0; i < n; i++) { const x = rng.gauss() * 105, z = -215 - rng() * 100, k = Math.exp(-Math.pow(x / 62, 2)), h = 10 + rng() * 22 + k * rng() * 74; M.compose(new THREE.Vector3(x, h / 2 - 1, z), Qn, new THREE.Vector3(8 + rng() * 10, h, 8 + rng() * 10)); city.setMatrixAt(i, M); city.setColorAt(i, C('#b9c4cd').offsetHSL(rng.range(-.04, .06), rng.range(-.05, .08), rng.range(-.16, .12))); } this.root.add(city); this.towerMat = bm;
    // Trees at the open end and behind the stands
    const leaf = new THREE.IcosahedronGeometry(1, 2), lp = leaf.attributes.position; for (let i = 0; i < lp.count; i++) { const x = lp.getX(i), y = lp.getY(i), z = lp.getZ(i), k = 1 + .22 * Math.sin(x * 5 + 1) * Math.sin(y * 6) * Math.sin(z * 5 + 2) + .08 * Math.sin(x * 13 + z * 11); lp.setXYZ(i, x * k, y * k, z * k); } { const nn = leaf.attributes.normal; for (let i = 0; i < lp.count; i++) { const v = new THREE.Vector3().fromBufferAttribute(lp, i); v.y += .25; v.normalize(); nn.setXYZ(i, v.x, v.y, v.z); } }
    this.leafGeo = leaf; this.leafMat = this.leafMaterial(); const tn = 170, trees = new THREE.InstancedMesh(leaf, this.leafMat, tn * 5), trunk = new THREE.InstancedMesh(new THREE.CylinderGeometry(.16, .28, 1, 6), new THREE.MeshLambertMaterial({ color: '#5a4632' }), tn); let k = 0; const e = new THREE.Euler();
    for (let i = 0; i < tn; i++) { const front = i < 105, x = front ? rng.range(-85, 85) : (rng.chance(.5) ? 1 : -1) * rng.range(56, 120), z = front ? rng.range(-120, -68) : rng.range(-90, 120), h = rng.range(5, 9.5); M.compose(new THREE.Vector3(x, h * .25, z), Qn, new THREE.Vector3(h * .13, h * .6, h * .13)); trunk.setMatrixAt(i, M); const base = C('#4c7a35').offsetHSL(rng.range(-.045, .03), rng.range(-.1, .08), rng.range(-.07, .05)); for (let j = 0; j < 5; j++) { const s = h * rng.range(.17, .31); e.set(rng() * 6, rng() * 6, 0); M.compose(new THREE.Vector3(x + rng.range(-.26, .26) * h, h * (.52 + j * .105), z + rng.range(-.26, .26) * h), new THREE.Quaternion().setFromEuler(e), new THREE.Vector3(s, s * .86, s)); trees.setMatrixAt(k, M); trees.setColorAt(k++, base); } }
    this.root.add(trees, trunk);
    // Cones, team tents, benches
    const cone = new THREE.InstancedMesh(new THREE.ConeGeometry(.13, .34, 14), new THREE.MeshStandardMaterial({ color: '#ff5a1f', roughness: .6 }), 8); let c = 0; for (const x of [-HW, HW]) for (const z of [-50, -32, 32, 50]) { M.makeTranslation(x + Math.sign(x) * .12, .17, z); cone.setMatrixAt(c++, M); } cone.castShadow = true; this.cones = cone;
    this.tents = [0, 1].map(i => { const g = new THREE.Group(), z = i ? -13 : 13, mat = new THREE.MeshStandardMaterial({ color: '#fff', roughness: .8, side: THREE.DoubleSide }); const roof = new THREE.Mesh(new THREE.ConeGeometry(4.6, 1.3, 4, 1, true), mat); roof.rotation.y = Math.PI / 4; roof.scale.set(.62, 1, 1.35); roof.position.y = 3.1; g.add(roof); for (const a of [-1, 1]) for (const b of [-1, 1]) { const p = new THREE.Mesh(new THREE.CylinderGeometry(.04, .04, 2.5), new THREE.MeshStandardMaterial({ color: '#ccc' })); p.position.set(a * 1.9, 1.25, b * 4.2); g.add(p); } const bench = new THREE.Mesh(new THREE.BoxGeometry(.5, .45, 6.5), new THREE.MeshStandardMaterial({ color: '#e8eaea', roughness: .6 })); bench.position.y = .24; g.add(bench); g.position.set(-HW - 3.5, 0, z); g.traverse(o => (o.castShadow = o.receiveShadow = true)); g.userData.mat = mat; return g; });
    // Floodlight masts with additive glow cards
    this.glows = []; const lampM = this.lampMat = new THREE.MeshBasicMaterial({ color: '#fff', toneMapped: false }); const gc = document.createElement('canvas'); gc.width = gc.height = 128; const gx = gc.getContext('2d'), gr = gx.createRadialGradient(64, 64, 0, 64, 64, 64); gr.addColorStop(0, 'rgba(255,255,255,1)'); gr.addColorStop(.12, 'rgba(235,242,255,.55)'); gr.addColorStop(.4, 'rgba(200,218,255,.12)'); gr.addColorStop(1, 'rgba(200,218,255,0)'); gx.fillStyle = gr; gx.fillRect(0, 0, 128, 128); const gt = new THREE.CanvasTexture(gc);
    for (const [x, z] of [[-50, -52], [50, -52], [-52, 62], [52, 62]]) { const mast = new THREE.Mesh(new THREE.CylinderGeometry(.35, .7, 40, 8), new THREE.MeshStandardMaterial({ color: '#8c959b', roughness: .5 })); mast.position.set(x, 20, z); this.root.add(mast); const pan = new THREE.Mesh(new THREE.BoxGeometry(8, 5, .4), new THREE.MeshStandardMaterial({ color: '#3a4147' })); pan.position.set(x, 41, z); pan.lookAt(0, 0, 0); this.root.add(pan); const L = new THREE.InstancedMesh(new THREE.CircleGeometry(.52, 14), lampM, 24); for (let i = 0; i < 24; i++) { M.makeTranslation((i % 6 - 2.5) * 1.25, (Math.floor(i / 6) - 1.5) * 1.15, .22); L.setMatrixAt(i, M); } L.position.copy(pan.position); L.quaternion.copy(pan.quaternion); this.root.add(L); const sp = new THREE.Sprite(new THREE.SpriteMaterial({ map: gt, blending: THREE.AdditiveBlending, depthWrite: false, transparent: true, fog: false })); sp.scale.setScalar(34); sp.position.copy(pan.position).multiplyScalar(.985); this.root.add(sp); this.glows.push(sp); }
  }

  // ------------------------------------------------------------- state
  /** Swap the whole setting. Sets are kept once built. */
  setVenue(key = 'stadium') {
    if (!this.sets[key]) this.root.add(this.sets[key] = BUILD[key](this)); for (const k in this.sets) this.sets[k].visible = k === key; this.place = key;
    this.fieldU.uKind.value = { stadium: 0, beach: 1, park: 2, campus: 0 }[key]; this.grass.visible = this.q.grass > 0 && key !== 'beach';
  }
  setTime(key) {
    const t = this.preset = TIMES[key], S = this.skyU, s = this.scene; this.key = key;
    S.uTop.value.set(t.top); S.uMid.value.set(t.mid); S.uLow.value.set(t.low); S.uGlow.value.set(t.glow); S.uSun.value.set(...t.sun).normalize(); S.uCloud.value = t.cloud; S.uNight.value = t.night;
    this.sun.color.set(t.sunCol); this.sun.intensity = t.sunI; this.sunDir = new THREE.Vector3(...t.sun).normalize(); this.hemi.color.set(t.hemi[0]); this.hemi.groundColor.set(t.hemi[1]); this.hemi.intensity = t.hemi[2];
    this.fill.intensity = t.night > .9 ? 1.1 : 0; s.fog = new THREE.Fog(t.fog[0], t.fog[1], t.fog[2]); this.fieldU.uWetness.value = key === 'rain' ? 1 : 0; this.ledGain.value = t.night > .4 ? 1.5 : 1.05; this.scrMat.color.setScalar(t.night > .4 ? 1.5 : 1.0);
    this.lampStrip.material.color.setScalar(t.night > .4 ? 5 : 1.1); this.lampMat.color.setScalar(t.night > .4 ? 7 : .8); for (const g of this.glows) g.material.opacity = t.night > .9 ? .9 : t.night > .4 ? .5 : 0;
    if (this.envRT) this.envRT.dispose(); const pm = new THREE.PMREMGenerator(this.r), es = new THREE.Scene(), sk = new THREE.Mesh(this.sky.geometry, this.skyMat); const g = new THREE.Mesh(new THREE.CircleGeometry(300, 24).rotateX(-Math.PI / 2), new THREE.MeshBasicMaterial({ color: new THREE.Color(t.hemi[1]).multiplyScalar(.5) })); g.position.y = -6; es.add(sk, g); this.envRT = pm.fromScene(es, .02, .1, 900); pm.dispose(); s.environment = this.envRT.texture; s.environmentIntensity = t.env;
  }
  setTeams(teams) { this.paint(teams); this.setBoards(teams); this.crowdU.uA.value.set(teams[0].primary); this.crowdU.uB.value.set(teams[1].primary); this.seatMat.color.set(teams[0].primary).lerp(new THREE.Color('#5f6b76'), .72); this.tents.forEach((t, i) => t.userData.mat.color.set(teams[i].primary)); this.scoreboard(teams, [0, 0], 'Welcome'); }
  setQuality(q) {
    this.q = q; const sh = this.sun.shadow; sh.mapSize.set(q.shadow, q.shadow); if (sh.map) { sh.map.dispose(); sh.map = null; } const e = this.ext = q.shadow >= 4096 ? 27 : 23; Object.assign(sh.camera, { left: -e, right: e, top: e, bottom: -e, near: 1, far: 160 }); sh.camera.updateProjectionMatrix();
    this.grass.visible = q.grass > 0 && this.place !== 'beach'; this.grass.geometry.instanceCount = Math.floor(this.grassMax * q.grass); for (const c of this.crowds) c.mesh.geometry.instanceCount = Math.floor(c.n * q.crowd);
  }
  cheer(v, hold = 1) { this.exciteT = Math.max(this.exciteT, v * (1 + hold)); }
  update(dt, focus, cam, wind, players) {
    this.time.value += dt; this.exciteT = Math.max(0, this.exciteT - dt * .42); const ex = clamp(this.exciteT, 0, 1); this.excite.value += (ex - this.excite.value) * Math.min(1, dt * 5); this.wind.value.set(wind.x, wind.z); this.sky.position.copy(cam.position);
    // Snap the shadow frustum to texels so edges do not crawl as it follows play.
    const tx = this.ext * 2 / this.q.shadow * 8; const fx = Math.round(focus.x / tx) * tx, fz = Math.round(focus.z / tx) * tx; this.sun.target.position.set(fx, 0, fz); this.sun.position.set(fx, 0, fz).addScaledVector(this.sunDir, 80); this.sun.target.updateMatrixWorld();
    this.grassU.uFocus.value.copy(focus); if (players) players.forEach((p, i) => this.uP.value[i].set(p.x, p.z, p.y));
  }
}
