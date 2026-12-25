// Flying disc aerodynamics.
//
// Lift, drag and pitching moment coefficients are functions of angle of attack.
// The disc is a gyroscope: a pitching moment does not pitch it, it rolls it. That one
// fact produces the behaviour every thrower knows: high-speed turn, then low-speed
// fade, in opposite directions for a backhand and a forehand.
import { clamp, sat, lerp } from '../util.js';
import { CATCH_H, FIELD } from './config.js';

const RHO = 1.2, AREA = 0.0568, MASS = 0.175, G = 9.81;
const K = 0.5 * RHO * AREA / MASS;
const CL0 = 0.28, CLA = 1.75, CD0 = 0.075, CDA = 0.80, A0 = -0.07;
const CM0 = -0.020, CMA = 0.155, GYRO = 0.26;

export const SPIN = { backhand: -1, forehand: 1, hammer: 1 };
export const THROW_NAME = { backhand: 'Backhand', forehand: 'Forehand', hammer: 'Hammer' };

export function makeDisc() {
  return { x: 0, y: 1, z: 0, vx: 0, vy: 0, vz: 0, nx: 0, ny: 1, nz: 0, s: -1, spin: 60 };
}

/** Advance the disc by dt seconds. `w` is wind {x,z} in m/s. */
export function stepDisc(d, dt, w) {
  const ax = d.vx - w.x, ay = d.vy, az = d.vz - w.z;
  const sp = Math.hypot(ax, ay, az) || 1e-6;
  const ux = ax / sp, uy = ay / sp, uz = az / sp;
  const vn = ux * d.nx + uy * d.ny + uz * d.nz;
  const alpha = clamp(-Math.asin(clamp(vn, -1, 1)), -1.45, 1.45);
  const a = clamp(alpha, -.5, .5);
  const stall = 1 - sat((Math.abs(alpha) - .5) / .8);
  const CL = (CL0 + CLA * a) * stall;
  const CD = CD0 + CDA * (alpha - A0) * (alpha - A0);
  // Lift acts along the part of the disc normal perpendicular to the airflow.
  let lx = d.nx - vn * ux, ly = d.ny - vn * uy, lz = d.nz - vn * uz;
  const ll = Math.hypot(lx, ly, lz) || 1e-6; lx /= ll; ly /= ll; lz /= ll;
  const q = K * sp * sp;
  d.vx += (q * (CL * lx - CD * ux)) * dt;
  d.vy += (q * (CL * ly - CD * uy) - G) * dt;
  d.vz += (q * (CL * lz - CD * uz)) * dt;
  // Gyroscopic precession: nose-up moment tips the normal sideways.
  const M = q * MASS * (CM0 + CMA * a) * GYRO * d.s * 4;
  const cx = uy * d.nz - uz * d.ny, cy = uz * d.nx - ux * d.nz, cz = ux * d.ny - uy * d.nx;
  d.nx += cx * M * dt; d.ny += cy * M * dt; d.nz += cz * M * dt;
  const nl = Math.hypot(d.nx, d.ny, d.nz) || 1; d.nx /= nl; d.ny /= nl; d.nz /= nl;
  d.x += d.vx * dt; d.y += d.vy * dt; d.z += d.vz * dt;
  return sp;
}

/**
 * Launch state for a throw.
 * yaw: heading, pitch: climb angle, bend: -1..1 initial roll (positive curves right).
 */
export function launch(from, yaw, pitch, speed, bend, type, loft = .3, out = makeDisc()) {
  const sx = Math.sin(yaw), cz = Math.cos(yaw);
  out.x = from.x; out.y = from.y; out.z = from.z;
  const cp = Math.cos(pitch);
  out.vx = sx * cp * speed; out.vy = Math.sin(pitch) * speed; out.vz = cz * cp * speed;
  // right = forward x up = (-cos, 0, sin) for forward (sin,0,cos)
  const rx = -cz, rz = sx;
  const hammer = type === 'hammer';
  const nose = hammer ? .1 : pitch + lerp(.01, .06, loft);
  const roll = hammer ? Math.PI - .75 + bend * .45 : bend * .92;
  // Start with the normal pitched back by `nose`, then roll it to the right.
  const px = -sx * Math.sin(nose), py = Math.cos(nose), pz = -cz * Math.sin(nose);
  const cr = Math.cos(roll), sr = Math.sin(roll);
  out.nx = px * cr + rx * sr; out.ny = py * cr; out.nz = pz * cr + rz * sr;
  out.s = SPIN[type]; out.spin = 55 + speed * 1.6;
  return out;
}

const NO_WIND = { x: 0, z: 0 };
const SDT = 1 / 40;
const tmp = makeDisc();

/** Fly until the disc passes `dist` metres downrange, or drops. */
function probe(from, yaw, pitch, speed, bend, type, loft, dirx, dirz, dist, wind) {
  const d = launch(from, yaw, pitch, speed, bend, type, loft, tmp);
  let t = 0, px = d.x, py = d.y, pz = d.z, pr = 0;
  for (let i = 0; i < 360; i++) {
    px = d.x; py = d.y; pz = d.z;
    stepDisc(d, SDT, wind); t += SDT;
    const r = (d.x - from.x) * dirx + (d.z - from.z) * dirz;
    if (r >= dist) {
      const f = (dist - pr) / Math.max(1e-5, r - pr);
      const x = lerp(px, d.x, f), y = lerp(py, d.y, f), z = lerp(pz, d.z, f);
      return { r: dist, y, lat: (x - from.x) * dirz - (z - from.z) * dirx, t: t - SDT * (1 - f), hit: true, vy: d.vy };
    }
    if (d.y < -3) break;
    pr = r;
  }
  return { r: pr, y: d.y, lat: (d.x - from.x) * dirz - (d.z - from.z) * dirx, t, hit: false, vy: d.vy };
}

export function speedFor(dist, loft, type) {
  if (type === 'hammer') return clamp(10.2 + dist * .40, 11, 24);
  const flat = 11.5 + dist * .29, soft = 7.6 + dist * .225;
  return clamp(lerp(flat, soft, loft), 7.5, 31);
}

/**
 * Find a launch that puts the disc at `to` at catching height, wind and curve included.
 * Two unknowns (yaw, pitch) against two errors (lateral, height), solved by damped
 * secant steps on the real flight model, so the aim preview is exactly what flies.
 */
export function solveThrow({ from, to, type = 'backhand', bend = 0, loft = .3, wind = NO_WIND, catchH = CATCH_H }) {
  const dx = to.x - from.x, dz = to.z - from.z;
  const dist = Math.max(1.5, Math.hypot(dx, dz)), dirx = dx / dist, dirz = dz / dist;
  const base = Math.atan2(dx, dz);
  let speed = speedFor(dist, loft, type), yaw = base; const v0 = speed, long = type !== 'hammer' && dist > 38;
  const hammer = type === 'hammer';
  // Long throws need some hyzer or they turn over; a trained thrower adds it unasked.
  if (!hammer) bend = clamp(bend + SPIN[type] * sat((dist - 26) / 42) * .75, -1, 1);
  const b0 = bend;
  let pitch = hammer ? .62 : lerp(.03, .22, loft), best = null;
  for (let attempt = 0; attempt < 5; attempt++) {
    let slope = dist * (hammer ? .9 : 1.7), lastP = null, lastY = 0;
    for (let i = 0; i < 9; i++) {
      const r = probe(from, yaw, pitch, speed, bend, type, loft, dirx, dirz, dist, wind);
      const ey = (r.hit ? r.y : r.y - (dist - r.r) * .8) - catchH, el = r.lat;
      const err = Math.abs(ey) + Math.abs(el) + (r.hit ? 0 : 4);
      if (!best || err < best.err) best = { err, yaw, pitch, speed, bend, t: r.t };
      if (err < .12) break;
      if (lastP !== null && Math.abs(pitch - lastP) > 1e-4) {
        const s = (ey - lastY) / (pitch - lastP);
        if (s > dist * .25 && s < dist * 6) slope = s;
      }
      lastP = pitch; lastY = ey;
      pitch = clamp(pitch - clamp(ey / slope, -.14, .14), -.25, hammer ? 1.15 : .75);
      yaw -= clamp(el / dist, -.3, .3) * .95;
    }
    if (best.err < .5) break;
    if (!long) { speed = Math.min(36, speed * 1.12); pitch = hammer ? .62 : .2; yaw = best.yaw; continue; }
    // Long and out of reach that way: look over the other shapes this arm has, then home in on the nearest.
    if (attempt > 1) break; let g = null;
    for (const v of attempt ? [.93, 1.04, 1.24] : [.98, 1.14]) for (const h of [0, .2, .45]) for (const q of [.04, .12, .22, .34]) {
      const vv = Math.min(36, v0 * v), bb = clamp(b0 + SPIN[type] * h, -1, 1), r = probe(from, base, q, vv, bb, type, loft, dirx, dirz, dist, wind), e = Math.abs((r.hit ? r.y : r.y - (dist - r.r) * .8) - catchH) + (r.hit ? 0 : 4) + Math.abs(r.lat) * .15; if (!g || e < g.e) g = { e, vv, bb, q, lat: r.lat };
    }
    speed = g.vv; bend = g.bb; pitch = g.q; yaw = base - clamp(g.lat / dist, -.4, .4);
  }
  return { from: { ...from }, type, bend: best.bend, loft, yaw: best.yaw, pitch: best.pitch, speed: best.speed, time: best.t, err: best.err, dist };
}

/** Predicted flight as a flat list of samples {x,y,z,t}. Stops at the ground. */
export function predict(d0, wind, dt = 1 / 30, max = 260) {
  const d = { ...d0 }, out = [{ x: d.x, y: d.y, z: d.z, t: 0 }];
  for (let i = 1; i < max; i++) {
    stepDisc(d, dt / 2, wind); stepDisc(d, dt / 2, wind);
    out.push({ x: d.x, y: Math.max(.03, d.y), z: d.z, t: i * dt });
    if (d.y <= .03) break;
  }
  return out;
}

export function solutionPath(sol, wind) {
  return predict(launch(sol.from, sol.yaw, sol.pitch, sol.speed, sol.bend, sol.type, sol.loft), wind);
}
export const clampAim = p => ({ x: clamp(p.x, -FIELD.halfW, FIELD.halfW), z: clamp(p.z, -FIELD.halfL, FIELD.halfL) });
