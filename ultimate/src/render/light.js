// The key light. The sun is one directional light, but what it reaches is worked out here: the shadow a stadium roof
// throws across the pitch, and cloud drifting over. Every lit material picks this up through three.js's own light loop.
import * as THREE from 'three';
import { FIELD } from '../sim/config.js';
import { clamp } from '../util.js';

/** The bowl's plan: half width, half length, corner radius, where the open end begins, roof height, and how far back its lip sits. */
export const BOWL = { hx: FIELD.halfW + 7, hz: 57, r: 15, open: -46, roof: 22.2, lip: 6 };
export const KEY = { uKeyA: { value: new THREE.Vector4(0, 1, 0, 0) }, uKeyB: { value: new THREE.Vector4(0, 0, 0, 1) } };
/** A big soft lamp beside the lens for close-ups, the way a portrait is lit. In view space, and only people feel it. */
export const SOFT = { uSoftDir: { value: new THREE.Vector3(.5, .4, .7) }, uSoftCol: { value: new THREE.Color(0, 0, 0) } };
const f = v => v.toFixed(2);
export const KEY_GLSL = `
uniform vec4 uKeyA, uKeyB; // direction to the sun, roof on or off | cloud drift, cloud amount, how much light clouds let through
float kh(vec2 p){ vec3 q = fract(vec3(p.xyx) * .1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float kn(vec2 p){ vec2 i = floor(p), g = fract(p); g = g*g*(3.-2.*g); return mix(mix(kh(i), kh(i+vec2(1,0)), g.x), mix(kh(i+vec2(0,1)), kh(i+vec2(1,1)), g.x), g.y); }
float keyShade(vec3 w){
  float s = 1.; vec2 run = uKeyA.xz / max(uKeyA.y, .15);
  if (uKeyA.w > .5 && w.y < ${f(BOWL.roof)}) { vec2 p = w.xz + run * (${f(BOWL.roof)} - w.y); vec2 q = vec2(abs(p.x) - ${f(BOWL.hx - BOWL.r)}, max(p.y, 0.) - ${f(BOWL.hz - BOWL.r)}); float d = length(max(q, 0.)) + min(max(q.x, q.y), 0.) - ${f(BOWL.r)}; float pen = .35 + (${f(BOWL.roof)} - w.y) * .035;
    float roof = smoothstep(${f(BOWL.lip)} - pen, ${f(BOWL.lip)} + pen, d) * smoothstep(${f(BOWL.open)} - pen, ${f(BOWL.open)} + pen, p.y); float glass = smoothstep(11.2, 10.4, d) * (.30 + .10 * step(.12, fract(d * .5))); s *= 1. - roof * (1. - glass); }
  if (uKeyA.w < -.5) s *= 1. - .94 * smoothstep(46., 84., length(w.xz * vec2(1.25, .85))); // away from the stadium, floodlights only reach so far
  if (uKeyB.z > .01) { vec2 p = (w.xz + run * (60. - w.y)) * .013 + uKeyB.xy; float c = kn(p) * .62 + kn(p * 2.3 + 4.) * .28 + kn(p * 5.1) * .10; s *= mix(1., uKeyB.w, smoothstep(.46, .66, c) * uKeyB.z); }
  return s;
}`;
{ // teach the built-in light loop about it
  const C = THREE.ShaderChunk, find = 'getDirectionalLightInfo( directionalLight, directLight );'; if (!C.lights_fragment_begin.includes(find)) throw new Error('three.js light loop has changed');
  C.lights_pars_begin = KEY_GLSL + '\n#ifndef RIM_K\n#define RIM_K 0.\n#endif\n' + C.lights_pars_begin;
  C.lights_fragment_begin = 'float keyK = keyShade(cameraPosition - vViewPosition * mat3(viewMatrix));\n' + C.lights_fragment_begin.replace(find, find + '\n\t\tdirectLight.color *= UNROLLED_LOOP_INDEX == 0 ? keyK : RIM_K;');
}
/** Call from any onBeforeCompile; materials without one get it for free. */
export const keyed = s => Object.assign(s.uniforms, KEY);
THREE.Material.prototype.onBeforeCompile = function (s) { keyed(s); };

const hash = (x, y) => { const F = v => v - Math.floor(v); let a = F(x * .1031), b = F(y * .1031), c = F(x * .1031); const d = a * (b + 33.33) + b * (c + 33.33) + c * (a + 33.33); a += d; b += d; c += d; return F((a + b) * c); };
const noise = (x, y) => { const i = Math.floor(x), j = Math.floor(y); let u = x - i, v = y - j; u = u * u * (3 - 2 * u); v = v * v * (3 - 2 * v); const a = hash(i, j), b = hash(i + 1, j), c = hash(i, j + 1), d = hash(i + 1, j + 1); return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v; };
const step = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
/** The same answer on this side of the fence, so the camera can open up when play moves into shade. */
export function keyAt(x, y, z) {
  const A = KEY.uKeyA.value, D = KEY.uKeyB.value, k = 1 / Math.max(A.y, .15); let s = 1;
  if (A.w > .5) { const px = x + A.x * k * (BOWL.roof - y), pz = z + A.z * k * (BOWL.roof - y), qx = Math.abs(px) - BOWL.hx + BOWL.r, qz = Math.max(pz, 0) - BOWL.hz + BOWL.r, d = Math.hypot(Math.max(qx, 0), Math.max(qz, 0)) + Math.min(Math.max(qx, qz), 0) - BOWL.r; s *= 1 - step(BOWL.lip - 1, BOWL.lip + 1, d) * step(BOWL.open - 1, BOWL.open + 1, pz); }
  if (D.z > .01) { const px = (x + A.x * k * (60 - y)) * .013 + D.x, pz = (z + A.z * k * (60 - y)) * .013 + D.y, c = noise(px, pz) * .62 + noise(px * 2.3 + 4, pz * 2.3 + 4) * .28 + noise(px * 5.1, pz * 5.1) * .1; s *= 1 + (D.w - 1) * step(.46, .66, c) * D.z; }
  return s;
}
