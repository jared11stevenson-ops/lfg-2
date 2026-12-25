// NURBS / CAD kernel: rational B-spline surfaces for everything that is hard and exact in nature or in a workshop:
// horns, tusks, hooves, claws, beaks, axe heads, baskets. Circles are true circles (weights of 1 and sqrt(1/2)).
import * as THREE from '../../vendor/three.module.min.js';
const V = (...a) => new THREE.Vector3(...a);
export function basis(p, U, u) { // span and the p+1 non-zero basis functions (Cox - de Boor)
  const n = U.length - p - 2; let k = p; while (k < n && u >= U[k + 1]) k++; const N = [1], L = [], R = [];
  for (let j = 1; j <= p; j++) { L[j] = u - U[k + 1 - j]; R[j] = U[k + j] - u; let s = 0; for (let r = 0; r < j; r++) { const t = N[r] / (R[r + 1] + L[j - r]); N[r] = s + R[r + 1] * t; s = L[j - r] * t; } N[j] = s; } return [k, N];
}
export const clamped = (n, p) => [...Array(p + 1).fill(0), ...Array.from({ length: n - p - 1 }, (_, i) => (i + 1) / (n - p)), ...Array(p + 1).fill(1)];
// grid[i][j] = [x,y,z,w]
export function surface(grid, pu, pv, U, W, u, v) { const [a, A] = basis(pu, U, u), [b, B] = basis(pv, W, v); let x = 0, y = 0, z = 0, w = 0; for (let i = 0; i <= pu; i++) for (let j = 0; j <= pv; j++) { const q = grid[a - pu + i][b - pv + j], t = A[i] * B[j] * q[3]; x += q[0] * t; y += q[1] * t; z += q[2] * t; w += t; } return [x / w, y / w, z / w]; }
const RC = Math.SQRT1_2, CIR = [[1, 0, 1], [1, 1, RC], [0, 1, 1], [-1, 1, RC], [-1, 0, 1], [-1, -1, RC], [0, -1, 1], [1, -1, RC], [1, 0, 1]], KC = [0, 0, 0, .25, .25, .5, .5, .75, .75, 1, 1, 1];
// Skin a closed surface over elliptical sections: each is { c: centre, x: half-axis vector, y: half-axis vector }.
export function skin(sec, { nu = 12, nv = 10, cap = true, color = null } = {}) {
  const p = Math.min(3, sec.length - 1), U = clamped(sec.length, p), grid = sec.map(s => CIR.map(([a, b, w]) => [s.c[0] + s.x[0] * a + s.y[0] * b, s.c[1] + s.x[1] * a + s.y[1] * b, s.c[2] + s.x[2] * a + s.y[2] * b, w])), P = [], I = [], K = [];
  for (let i = 0; i <= nu; i++) for (let j = 0; j < nv; j++) { P.push(...surface(grid, p, 2, U, KC, Math.min(i / nu, 1 - 1e-9), Math.min(j / nv, 1 - 1e-9))); if (color) K.push(...color(i / nu, j / nv)); }
  for (let i = 0; i < nu; i++) for (let j = 0; j < nv; j++) { const a = i * nv + j, b = i * nv + (j + 1) % nv, c = a + nv, d = b + nv; I.push(a, b, d, a, d, c); }
  if (cap) for (const [e, i] of [[0, 0], [1, nu]]) { const m = P.length / 3, s = sec[e ? sec.length - 1 : 0]; P.push(...s.c); if (color) K.push(...color(e, 0)); for (let j = 0; j < nv; j++) { const a = i * nv + j, b = i * nv + (j + 1) % nv; e ? I.push(a, b, m) : I.push(b, a, m); } }
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); if (color) g.setAttribute('color', new THREE.Float32BufferAttribute(K, 3)); g.setIndex(I); orient(g); g.computeVertexNormals(); return g;
}
function orient(g) { // make sure the solid is not inside out
  const P = g.attributes.position, I = g.index.array; let v = 0; const a = V(), b = V(), c = V(); for (let i = 0; i < I.length; i += 3) { a.fromBufferAttribute(P, I[i]); b.fromBufferAttribute(P, I[i + 1]); c.fromBufferAttribute(P, I[i + 2]); v += a.dot(b.cross(c)); } if (v < 0) for (let i = 0; i < I.length; i += 3) { const t = I[i]; I[i] = I[i + 1]; I[i + 1] = t; }
}
// Sweep an ellipse along a cubic curve: r(t) gives [across, along-up] radii. Used for horns, tusks, claws, beaks, handles.
export function sweep(pts, r, { n = 9, up = [0, 1, .01], ...o } = {}) {
  const Q = pts.map(p => [...p, 1]), p = Math.min(3, pts.length - 1), U = clamped(pts.length, p), at = t => { const [k, N] = basis(p, U, Math.min(t, 1 - 1e-9)); const v = [0, 0, 0]; N.forEach((b, i) => { for (let a = 0; a < 3; a++) v[a] += b * Q[k - p + i][a]; }); return V(...v); };
  let u = V(...up); const sec = []; for (let i = 0; i < n; i++) { const t = i / (n - 1), c = at(t), d = at(Math.min(1, t + .01)).sub(at(Math.max(0, t - .01))).normalize(), x = V().crossVectors(u, d).normalize(), y = V().crossVectors(d, x); u = y.clone(); const v = typeof r === 'function' ? r(t) : r, [a, b] = Array.isArray(v) ? v : [v, v]; sec.push({ c: c.toArray(), x: x.multiplyScalar(a).toArray(), y: y.multiplyScalar(b).toArray() }); } return skin(sec, o);
}
// Surface of revolution about the y axis through c. prof = [[radius, y], ...]
export const revolve = (c, prof, o = {}) => skin(prof.map(([r, y]) => ({ c: [c[0], c[1] + y, c[2]], x: [r, 0, 0], y: [0, 0, r * (o.sz || 1)] })), o);
