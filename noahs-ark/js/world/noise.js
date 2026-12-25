import * as THREE from '../../vendor/three.module.min.js';
const h2 = (x, y, s) => { let n = Math.imul(x, 374761393) + Math.imul(y, 668265263) + Math.imul(s, 1274126177) | 0; n = Math.imul(n ^ (n >>> 13), 1274126177); return ((n ^ (n >>> 16)) >>> 0) / 4294967296; };
export const hash = (x, y = 0, s = 0) => h2(x | 0, y | 0, s | 0);
export function vnoise(x, y, s = 0, per = 0) {
  const xi = Math.floor(x), yi = Math.floor(y), fx = x - xi, fy = y - yi, u = fx * fx * fx * (fx * (fx * 6 - 15) + 10), v = fy * fy * fy * (fy * (fy * 6 - 15) + 10);
  const w = per ? n => ((n % per) + per) % per : n => n, a = h2(w(xi), w(yi), s), b = h2(w(xi + 1), w(yi), s), c = h2(w(xi), w(yi + 1), s), d = h2(w(xi + 1), w(yi + 1), s);
  return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v;
}
export function fbm(x, y, o = 4, s = 0, per = 0) { let a = .5, t = 0, n = 0; for (let i = 0; i < o; i++) { t += vnoise(x, y, s + i, per) * a; n += a; x *= 2; y *= 2; if (per) per *= 2; a *= .5; } return t / n; }
export const smooth = (a, b, x) => { x = Math.min(1, Math.max(0, (x - a) / (b - a))); return x * x * (3 - 2 * x); };
export const lerp = (a, b, t) => a + (b - a) * t;
export function noiseTexture(N = 256) {                   // tiling: R soft fbm, G fine fbm, B ridged, A white
  const d = new Uint8Array(N * N * 4);
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
    const i = (y * N + x) * 4, u = x / N, v = y / N;
    d[i] = Math.min(255, Math.max(0, (fbm(u * 5, v * 5, 5, 1, 5) - .5) * 1.9 + .5) * 255); d[i + 1] = fbm(u * 14, v * 14, 4, 9, 14) * 255;
    d[i + 2] = (1 - Math.abs(fbm(u * 8, v * 8, 4, 20, 8) * 2 - 1)) * 255; d[i + 3] = hash(x, y, 3) * 255;
  }
  const t = new THREE.DataTexture(d, N, N); t.wrapS = t.wrapT = THREE.RepeatWrapping; t.magFilter = THREE.LinearFilter; t.minFilter = THREE.LinearMipmapLinearFilter; t.generateMipmaps = true; t.anisotropy = 4; t.needsUpdate = true; return t;
}
