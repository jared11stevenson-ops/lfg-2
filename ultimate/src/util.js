// Small math helpers shared by the simulation and the renderer. No dependencies.
export const TAU = Math.PI * 2;
export const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
export const sat = v => (v < 0 ? 0 : v > 1 ? 1 : v);
export const lerp = (a, b, t) => a + (b - a) * t;
export const smooth = t => { t = sat(t); return t * t * (3 - 2 * t); };
export const remap = (v, a, b, c, d) => c + (d - c) * sat((v - a) / (b - a));
/** Frame-rate independent exponential approach. */
export const damp = (a, b, rate, dt) => b + (a - b) * Math.exp(-rate * dt);
export const wrapPi = a => { a = (a + Math.PI) % TAU; if (a < 0) a += TAU; return a - Math.PI; };
export const dampAngle = (a, b, rate, dt) => a + wrapPi(b - a) * (1 - Math.exp(-rate * dt));
export const dist2 = (ax, az, bx, bz) => Math.hypot(ax - bx, az - bz);
/** Distance from point to segment, plus the parameter along it. */
export function segDist(px, pz, ax, az, bx, bz) {
  const dx = bx - ax, dz = bz - az, l2 = dx * dx + dz * dz || 1e-6;
  const t = sat(((px - ax) * dx + (pz - az) * dz) / l2);
  return { d: Math.hypot(px - ax - dx * t, pz - az - dz * t), t };
}
/** Deterministic RNG so headless tests are reproducible. */
export function makeRng(seed = 1) {
  let s = seed >>> 0;
  const r = () => { s = (s + 0x6d2b79f5) | 0; let t = Math.imul(s ^ (s >>> 15), 1 | s);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
  r.range = (a, b) => a + (b - a) * r();
  r.pick = a => a[(r() * a.length) | 0];
  r.chance = p => r() < p;
  r.gauss = () => (r() + r() + r() + r() - 2) * 1.0;
  return r;
}
