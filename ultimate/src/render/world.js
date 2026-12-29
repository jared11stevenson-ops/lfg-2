// Photographs the venues are built from: skies, horizons, grass, sand, brick, scanned trees and a crowd made of the game's own people.
import * as THREE from 'three';
import { KEY, KEY_GLSL } from './light.js';

// A vertex whose normals cancel out would shade to "not a number", and the blur passes would smear that one pixel into a blob.
{ const K = THREE.ShaderChunk, fix = (k, a, b) => { if (!K[k].includes(a)) throw new Error('shader chunk changed: ' + k); K[k] = K[k].replace(a, b); };
  fix('normal_fragment_begin', 'vec3 normal = normalize( vNormal );', 'vec3 normal = dot( vNormal, vNormal ) > 1e-12 ? normalize( vNormal ) : normalize( vViewPosition );');
  K.opaque_fragment = 'if ( ! ( dot( abs( outgoingLight ), vec3( 1. ) ) < 1e4 ) ) outgoingLight = max( diffuseColor.rgb, 0. ) * .3;\noutgoingLight = max( outgoingLight, 0. );\n' + K.opaque_fragment; }

const DIR = new URL('../../assets/world/', import.meta.url).href;
const FILES = { 'sky-day': 'jpg', 'sky-golden': 'jpg', 'sky-rain': 'jpg', 'sky-dusk': 'jpg', 'horizon-park': 'webp', 'horizon-campus': 'webp', 'horizon-beach': 'webp', trees: 'webp', crowd: 'webp', 'crowd-shirt': 'jpg', turf: 'jpg', grain: 'jpg', brick: 'jpg' };
const TILED = new Set(['turf', 'grain', 'brick']), PLAIN = new Set(['crowd-shirt', 'grain', 'sky-day', 'sky-golden', 'sky-rain', 'sky-dusk']);
export const W = {};
export async function loadWorld(tick = () => {}) {
  const L = new THREE.TextureLoader(), names = Object.keys(FILES); let done = 0;
  await Promise.all(names.map(async n => {
    let t; for (let k = 0; ; k++) try { t = await L.loadAsync(`${DIR}${n}.${FILES[n]}`); break; } catch (e) { if (k > 1) throw new Error(`Could not load ${n}`); await new Promise(r => setTimeout(r, 400 * (k + 1))); }
    t.colorSpace = PLAIN.has(n) ? THREE.NoColorSpace : THREE.SRGBColorSpace; t.anisotropy = TILED.has(n) ? 8 : 2; if (TILED.has(n)) t.wrapS = t.wrapT = THREE.RepeatWrapping; if (n.startsWith('sky')) { t.generateMipmaps = false; t.minFilter = THREE.LinearFilter; t.wrapS = THREE.RepeatWrapping; } if (n.startsWith('horizon')) t.wrapS = THREE.RepeatWrapping;
    W[n] = t; tick(++done / names.length);
  }));
}

/** Where each horizon sits: which part of the strip faces -z, how often it repeats round the circle, and the angles it spans. */
export const HORIZON = {
  stadium: { map: 'horizon-campus', at: .655, rep: 1, lo: -1.2, hi: 14, haze: .30, lamps: 1 },
  campus: { map: 'horizon-campus', at: .115, rep: 1, lo: -1.2, hi: 14, haze: .20, lamps: 1 },
  beach: { map: 'horizon-beach', at: .649, rep: 1, lo: -1, hi: 15, haze: .14, lamps: 1 },
  park: { map: 'horizon-park', at: .02, rep: 2, lo: -1.5, hi: 26, haze: .07, lamps: 0 },
};

export function skyMaterial(U, noise) {
  return new THREE.ShaderMaterial({ uniforms: U, side: THREE.BackSide, depthWrite: false, fog: false,
    vertexShader: 'varying vec3 vD; void main(){ vD = position; vec4 p = projectionMatrix * vec4(mat3(modelViewMatrix) * position, 1.); gl_Position = p.xyww; }',
    fragmentShader: `varying vec3 vD; uniform sampler2D tSky, tHor; uniform vec3 uLow, uGain, uSun, uHorLit, uHaze, uFogC; uniform vec4 uHor; uniform float uNight, uTime, uHazeK, uHazeS, uLamps; ${noise}
    void main(){ vec3 d = normalize(vD); float a = atan(d.x, -d.z), el = asin(clamp(d.y, -1., 1.)) * 57.29578;
      vec2 u = vec2(.5 + (a - atan(uSun.x, -uSun.z)) / 6.2831853, (max(el, -4.) + 5.4) / 95.4); vec3 c = textureLod(tSky, u, 0.).rgb; c = c * c * 6. * uGain;
      if (uNight > .9) { vec2 g = d.xz / (d.y + .4) * 130., id = floor(g); c += step(.990, h21(id)) * smoothstep(.45, 0., length(fract(g) - .5)) * vec3(.8, .9, 1.) * smoothstep(.12, .4, d.y) * (.5 + .5 * sin(uTime * 2. + h21(id) * 40.)); }
      { float sd = max(dot(d, uSun), 0.), up = step(uNight, .3); c += up * vec3(1., .82, .58) * (smoothstep(.99955, .99985, sd) * 26. + pow(sd, 900.) * 3. + pow(sd, 60.) * .35); }
      c = mix(c, uHaze, exp(-max(el, 0.) * .13) * uHazeS * step(uNight, .9));
      float hu = uHor.x + a / 6.2831853 * uHor.y; vec2 h = vec2(hu, clamp((el - uHor.z) / (uHor.w - uHor.z), .004, .999)); vec2 dx = dFdx(h), dy = dFdy(h); dx.x -= floor(dx.x + .5); dy.x -= floor(dy.x + .5);
      if (el < uHor.w) { vec4 s = textureGrad(tHor, h, dx, dy); vec3 q = s.rgb * uHorLit; q = mix(q, uHaze, uHazeK); q = mix(q, uFogC, smoothstep(uHor.z + 1.1, uHor.z - .1, el)); /* the photograph ends here: below it, only distance */
        if (uLamps * uNight > .4) { vec2 w = h * vec2(4096. / 6., 173. / 5.), id = floor(w), f = abs(fract(w) - .5); q += step(.66, h21(id)) * smoothstep(.10, .34, dot(s.rgb, vec3(.33))) * step(max(f.x, f.y), .34) * mix(vec3(1., .66, .32), vec3(.8, .9, 1.), step(.8, h21(id + 9.))) * uNight * uNight * 1.1; }
        c = mix(c, q, s.a * (1. - smoothstep(uHor.w - (uHor.w - uHor.z) * (uHor.y > 1.5 ? .16 : .03), uHor.w, el))); }
      gl_FragColor = vec4(c, 1.); }` });
}

const FOG_V = 'varying float vFog;', FOG_F = 'uniform vec3 fogColor; uniform float fogNear, fogFar; varying float vFog;', fogged = 'mix(c, fogColor, smoothstep(fogNear, fogFar, vFog))';
const card = () => { const g = new THREE.InstancedBufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute([-.5, 0, 0, .5, 0, 0, .5, 1, 0, -.5, 1, 0], 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute([0, 0, 1, 0, 1, 1, 0, 1], 2)); g.setIndex([0, 1, 2, 0, 2, 3]); return g; };
const U0 = o => ({ ...THREE.UniformsUtils.clone(THREE.UniformsLib.fog), ...o });

/** Soft dark patches that sit things on the ground. list: [x, z, radius, y?] */
export function blots(list, dark) {
  const g = card(), P = new Float32Array(list.length * 4); list.forEach((q, i) => P.set([q[0], q[1], q[2], q[3] ?? .03], i * 4)); g.setAttribute('aP', new THREE.InstancedBufferAttribute(P, 4));
  const m = new THREE.Mesh(g, new THREE.ShaderMaterial({ uniforms: { dark }, transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2, vertexShader: 'attribute vec4 aP; varying vec2 vU; void main(){ vU = uv * 2. - 1.; gl_Position = projectionMatrix * modelViewMatrix * vec4(aP.x + vU.x * aP.z, aP.w, aP.y - vU.y * aP.z, 1.); }', fragmentShader: 'uniform float dark; varying vec2 vU; void main(){ float r = length(vU); gl_FragColor = vec4(.01, .015, .02, dark * smoothstep(1., .1, r)); }' })); m.frustumCulled = false; m.renderOrder = 1; return m;
}

/** Scanned trees on cards that turn to the camera. list: [x, z, height, kind 0-7, tint colour?] */
const FULL = [.982, .982, .981, .981, .783, .91, .981, .981];
export function woods(v, list, rnd) {
  const n = list.length, g = card(), A = new Float32Array(n * 4), B = new Float32Array(n * 4), col = new THREE.Color(); list.forEach((q, i) => { A.set([q[0], q[1], q[2] / FULL[q[3]], q[3]], i * 4); col.set(q[4] || '#fff'); const k = .82 + rnd() * .36; B.set([col.r * k, col.g * k, col.b * k, rnd()], i * 4); });
  g.setAttribute('aP', new THREE.InstancedBufferAttribute(A, 4)); g.setAttribute('aC', new THREE.InstancedBufferAttribute(B, 4));
  const m = new THREE.ShaderMaterial({ uniforms: { ...U0({ tMap: { value: W.trees }, uLit: v.lit, uTime: v.time, uWind: v.wind }), ...KEY }, fog: true, side: THREE.DoubleSide, alphaToCoverage: true,
    vertexShader: `attribute vec4 aP, aC; uniform float uTime; uniform vec2 uWind; varying vec2 vU; varying vec4 vC; varying float vH; ${FOG_V} ${KEY_GLSL}
      void main(){ vec3 b = vec3(aP.x, -.06, aP.y); vec2 t = cameraPosition.xz - b.xz; t /= max(length(t), .01); float s = aC.w > .5 ? 1. : -1.; vec3 p = b + vec3(t.y, 0., -t.x) * position.x * aP.z; p.y += position.y * aP.z; float sw = position.y * position.y * aP.z; p.x += (sin(uTime * 1.3 + aP.x) * .010 + uWind.x * .0022) * sw; p.z += (sin(uTime * 1.1 + aP.y) * .008 + uWind.y * .0022) * sw;
        vec2 q = uv; if (s < 0.) q.x = 1. - q.x; vU = (vec2(mod(aP.w, 4.), aP.w < 3.5 ? 1. : 0.) + mix(vec2(.006), vec2(.994), q)) / vec2(4., 2.); vC = aC; vC.rgb *= mix(.62, 1.10, keyShade(b)); vH = position.y; vec4 e = viewMatrix * vec4(p, 1.); vFog = -e.z; gl_Position = projectionMatrix * e; }`,
    fragmentShader: `uniform sampler2D tMap; uniform vec3 uLit; varying vec2 vU; varying vec4 vC; varying float vH; ${FOG_F}
      void main(){ vec4 t = texture2D(tMap, vU); float a = (t.a - .38) / max(fwidth(t.a), .001) + .5; if (a < .4) discard; vec3 c = t.rgb * vC.rgb * uLit * mix(.72, 1.12, vH); gl_FragColor = vec4(${fogged}, min(a, 1.)); }` });
  const mesh = new THREE.Mesh(g, m); mesh.frustumCulled = false; return mesh;
}

/** People. Each card shows one of eight fans, in one of three moods, from whichever of four sides faces the camera. */
export function crowdMaterial(v, U) {
  return new THREE.ShaderMaterial({ uniforms: Object.assign(U0({ tMap: { value: W.crowd }, tShirt: { value: W['crowd-shirt'] }, uLit: v.lit }), { ...KEY, ...U }), fog: true, side: THREE.DoubleSide, alphaToCoverage: true,
    vertexShader: `attribute vec4 iP, iR; attribute float iS; uniform float uTime, uEx; uniform vec3 uA, uB; varying vec2 vU; varying vec3 vShirt; varying float vK; ${FOG_V} ${KEY_GLSL}
      float hh(float x){ return fract(sin(x * 91.7) * 4373.5); }
      void main(){ float r = iR.x, r2 = iR.y, mood = clamp(uEx * (1.25 + r * .6) - r2 * .45, 0., 1.), stand = step(.90, hh(r2 * 3.7 + r)), up = smoothstep(.28, .42, mood), beat = uTime * (3.2 + r * 1.6) + r * 40.;
        vec3 p = iP.xyz; vec2 t = cameraPosition.xz - p.xz; float ang = atan(t.x, t.y), rel = ang - iP.w; rel -= 6.2831853 * floor(rel / 6.2831853 + .5); t /= max(length(t), .01);
        float side = abs(rel) < .5 ? 0. : abs(rel) < 1.52 ? 1. : abs(rel) < 2.6 ? 2. : 3., pose = up < .5 ? 0. : 1. + step(0., sin(beat)); float person = floor(hh(r * 3.1 + r2) * 7.999);
        float size = .93 + r2 * .13; p.xz += (vec2(hh(r * 9.1), hh(r2 * 4.3)) - .5) * .22; p.y += -iS * (.40 + .14 * hh(r * 2.7)) * (1. - max(up, stand)) + mood * abs(sin(beat * 1.0)) * .16; vec2 q = uv; if (rel > 0. && side > .5 && side < 2.5) q.x = 1. - q.x; if (side < .5 && hh(r2 * 7.) > .5) q.x = 1. - q.x;
        p += vec3(t.y, 0., -t.x) * (position.x * 1.567 * size + sin(uTime * (.6 + r) + r2 * 30.) * .018 * position.y); p.y += position.y * 2.36 * size;
        vU = vec2((pose * 4. + side + q.x) / 12., 1. - (person + 1. - q.y) / 8.);
        vec3 fc = iP.x > 0. ? uA : uB; float pick = hh(r + r2 * 3.1); vec3 other = .02 + .55 * pow(vec3(hh(r * 7.), hh(r2 * 5.), hh(r + r2)), vec3(2.2)); other = mix(other, vec3(dot(other, vec3(.333))), .35); vShirt = pick < .50 ? fc * (.75 + .5 * hh(r * 5.3)) : pick < .58 ? vec3(.62) : other; vK = iR.z * (.68 + .50 * hh(r2 * 11.)) * mix(.52, 1.12, keyShade(p + vec3(0., 1.2, 0.)));
        vec4 e = viewMatrix * vec4(p, 1.); vFog = -e.z; gl_Position = projectionMatrix * e; }`,
    fragmentShader: `uniform sampler2D tMap, tShirt; uniform vec3 uLit; varying vec2 vU; varying vec3 vShirt; varying float vK; ${FOG_F}
      void main(){ vec4 t = texture2D(tMap, vU); float a = (t.a - .36) / max(fwidth(t.a), .001) + .5; if (a < .4) discard; float m = texture2D(tShirt, vU).r; vec3 c = t.rgb * mix(vec3(1.), vShirt * 1.15, m) * uLit * vK * 1.05; gl_FragColor = vec4(${fogged}, min(a, 1.)); }` });
}
export const crowdGeometry = (seats, rng) => {
  const g = card(), n = seats.length, I = new Float32Array(n * 4), J = new Float32Array(n * 4), S = new Float32Array(n);
  seats.forEach((s, i) => { I.set([s[0], s[1], s[2], s[3]], i * 4); J.set([rng(), rng(), s[4] ? .62 : s[5] ? Math.min(1, s[5]) : .92, 1], i * 4); S[i] = s[5] > 1 ? 0 : 1; });
  g.setAttribute('iP', new THREE.InstancedBufferAttribute(I, 4)); g.setAttribute('iR', new THREE.InstancedBufferAttribute(J, 4)); g.setAttribute('iS', new THREE.InstancedBufferAttribute(S, 1)); return g;
};
