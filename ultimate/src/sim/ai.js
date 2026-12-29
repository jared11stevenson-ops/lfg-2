// Team AI. Every player, user-controlled ones included, gets a sensible intention
// here each tick; the match then lets human input override it.
import { clamp, sat, lerp, remap, dist2, segDist } from '../util.js';
import { FIELD, inBounds, inEndzone, PULL } from './config.js';
import { releasePoint } from './match.js';

const S = { x: 0, z: 0, vx: 0, vz: 0 };

export function goTo(p, x, z, sprint = false, slow = 1.2) {
  const dx = x - p.x, dz = z - p.z, d = Math.hypot(dx, dz);
  if (d < .12) { p.mx = p.mz = 0; p.sprint = false; return d; }
  const m = Math.min(1, d / slow); p.mx = dx / d * m; p.mz = dz / d * m; p.sprint = sprint && d > slow; return d;
}

// ---------------------------------------------------------------- roles
export function assignRoles(m, team) {
  const d = m.disc.spot || m.disc;
  const s = [...m.squads[team]].sort((a, b) => (dist2(a.x, a.z, d.x, d.z) - a.info.throwing * 5) - (dist2(b.x, b.z, d.x, d.z) - b.info.throwing * 5));
  s.forEach((p, i) => (p.role = i < 3 ? 'H' : 'C'));
}
export function assignMatchups(m, defTeam, byIndex = false) {
  const D = [...m.squads[defTeam]], O = [...m.squads[1 - defTeam]];
  if (byIndex) D.forEach((p, i) => { p.assigned = O[i]; p.shade = m.rng.chance(.5) ? 1 : -1; });
  else {
    // Greedy nearest pairs: what a live turnover scramble looks like.
    const pairs = []; for (const a of D) for (const b of O) pairs.push([dist2(a.x, a.z, b.x, b.z), a, b]);
    pairs.sort((x, y) => x[0] - y[0]); const ua = new Set(), ub = new Set();
    for (const [, a, b] of pairs) if (!ua.has(a) && !ub.has(b)) { ua.add(a); ub.add(b); a.assigned = b; a.shade = m.rng.chance(.5) ? 1 : -1; }
  }
}
/** AI teams choose a look for the point: their habit, with the odd surprise. */
export function pickCalls(m, t) {
  const id = m.teams[t].id, r = m.rng, c = m.calls[t]; c.d = r.chance(id === 'polar' ? .34 : m.rain ? .3 : .13) ? 'zone' : r.chance(.15) ? 'help' : 'man';
  c.o = r.chance(id === 'volt' || id === 'kiln' ? .3 : .08) ? 'deep' : r.chance(id === 'fern' || id === 'tide' ? .3 : .08) ? 'weave' : 'auto';
}
const topSpeed = p => (6.7 + p.info.speed * 1.75) * (p.info.trait === 'burner' ? 1.045 : 1);
/** Seconds for a player to cover ground, counting the time to turn around. */
export function timeTo(p, x, z) {
  const dx = x - p.x, dz = z - p.z, d = Math.hypot(dx, dz); if (d < .5) return 0;
  const along = (p.vx * dx + p.vz * dz) / d, v = topSpeed(p) * .95;
  return Math.max(0, d - .7) / v + (v - clamp(along, -4, v)) / 13 * sat(d / 3) + (p.busy ? .8 : 0);
}

// ---------------------------------------------------------------- reading the flight
export function landing(m) { const P = m.disc.path; return P ? P[P.length - 1] : m.disc; }
/** Earliest playable point on the disc's path this player can get to. */
export function intercept(m, p, reachY = 2.25) {
  const d = m.disc, P = d.path; let last = P[P.length - 1], bestLate = 1e9, late = last;
  for (let i = 0; i < P.length; i += 2) {
    const q = P[i], t = q.t - d.pathT; if (t < 0 || q.y > reachY || q.y < .25) continue;
    if (!inBounds(q.x, q.z, .3)) break;
    const need = timeTo(p, q.x, q.z);
    if (need <= t) return { x: q.x, y: q.y, z: q.z, t, slack: t - need };
    if (need - t < bestLate) { bestLate = need - t; late = q; }
  }
  return { x: late.x, y: late.y, z: late.z, t: late.t - d.pathT, slack: -bestLate };
}
export function bestReceiver(m, by) {
  let best = null, bs = -1e9;
  for (const p of m.squads[by.team]) if (p !== by) { const i = intercept(m, p), s = i.slack * 2 - i.t; if (s > bs) { bs = s; best = p; } }
  return best;
}

// ---------------------------------------------------------------- main tick
export function think(m, dt) {
  const ph = m.phase;
  if (ph === 'lineup') return lineup(m);
  if (ph === 'goal') return celebrate(m);
  if (ph !== 'live') { for (const p of m.players) p.mx = p.mz = 0; return; }
  const air = m.disc.state === 'air';
  offense(m, dt, air); defense(m, dt, air);
  if (air) chase(m, dt);
  elbowRoom(m, air ? 1.3 : 2.1);
}
/** Nobody runs in a huddle: people drift apart unless one is covering the other or has the disc to deal with. */
function elbowRoom(m, R) {
  const h = m.disc.holder;
  for (const p of m.players) {
    if (p === h || p.busy || p.marking || m.isUser(p) || (m.disc.state !== 'held' && dist2(p.x, p.z, m.disc.x, m.disc.z) < 2)) continue; let x = 0, z = 0;
    for (const q of m.players) { if (q === p || q === p.assigned || q.assigned === p) continue; const dx = p.x - q.x, dz = p.z - q.z, d = Math.hypot(dx, dz); if (d < R && d > .01) { const k = (1 - d / R) * 1.5 / d; x += dx * k; z += dz * k; } }
    const l = Math.hypot(x, z); if (l > .02) { const k = Math.min(1, .8 / l); p.mx += x * k; p.mz += z * k; }
  }
}

function lineup(m) {
  const h = m.disc.holder;
  for (const p of m.players) { p.mx = p.mz = 0; p.faceTo = m.dir[p.team] > 0 ? 0 : Math.PI; }
  if (h && !m.isUser(h) && m.phaseT > (m.seats.length ? 4 : 2.4) && h.act !== 'throw' && !m.queue.length) {
    if (h.act !== 'windup') { h.throwSide = m.pullSide(h); h.do('windup', 1.2, { type: h.throwSide }); }
    else if (h.actT > .7) {
      const dir = m.dir[h.team], cross = m.rng.range(-13, 13);
      m.throwDisc(h, { target: { x: cross, z: dir * m.rng.range(32, 45) }, type: h.throwSide, bend: PULL.bend * (h.throwSide === 'forehand' ? -1 : 1), loft: PULL.loft, catchH: PULL.catchH, pull: true, noise: m.skill(h.team).noise });
    }
  }
}
function celebrate(m) {
  const s = m.disc.holder;
  for (const p of m.players) {
    p.faceTo = null;
    if (s && p.team === s.team) {
      if (p === s) { p.mx = p.mz = 0; if (!p.busy && p.act !== 'celebrate' && m.phaseT > .35) p.do('celebrate', 9, { k: (p.id + m.point * 5) % 6 }); p.faceTo = p.face; }
      else { const a = (m.celebrateFrom ?? 0) + Math.PI + (p.idx - (p.idx > s.idx ? 3.5 : 2.5)) * .58, d = goTo(p, s.x + Math.sin(a) * 1.7, s.z + Math.cos(a) * 1.7, true, 2.5); p.faceTo = Math.atan2(s.x - p.x, s.z - p.z); if (d < 2.2 && !p.busy && p.act !== 'celebrate') p.do('celebrate', 9, { k: [4, 0, 1, 4, 5, 2][(p.id + m.point) % 6] }); }
    } else { p.mx = p.mz = 0; if (!p.busy && p.act !== 'sad' && m.phaseT > .5 + p.idx * .12) p.do('sad', 9, { k: (p.idx + m.point) % 4 }); }
  }
}

// ---------------------------------------------------------------- offence
function offense(m, dt, air) {
  const T = m.offense, dir = m.dir[T], d = m.disc, h = d.holder, sq = m.squads[T];
  const D = h || d.spot || (air ? landing(m) : d);
  let runner = null;
  if (d.state === 'ground') runner = m.closest(T, D);
  // Pull in the air: someone settles under it.
  if (air && d.throwInfo?.pull) { runner = m.closest(T, landing(m)); }
  const cutters = sq.filter(p => p !== h && p !== runner && p.role === 'C'), handlers = sq.filter(p => p !== h && p !== runner && p.role === 'H');
  const redzone = FIELD.goal - D.z * dir < 14;
  scheduleCuts(m, dt, cutters, D, dir, redzone);
  // Vertical stack, or a wide horizontal stack for teams that like space.
  const call = m.calls[T].o, ho = (call === 'ho' || (call === 'auto' && m.teams[T].ho > .55)) && !redzone;
  cutters.sort((a, b) => ho ? a.x - b.x : (a.z - b.z) * dir);
  cutters.forEach((p, i) => {
    p.faceTo = null;
    if (p.cut && runCut(m, p, dt, D, dir)) return;
    const n = cutters.length;
    let x, z;
    if (ho) { x = lerp(-15.8, 15.8, n > 1 ? i / (n - 1) : .5); z = D.z + dir * (13 + (i % 2) * 2); }
    else { x = clamp(D.x * .25, -5, 5) - m.force * 1.5; z = D.z + dir * ((call === 'deep' ? 8 : call === 'weave' ? 15 : 11) + i * 3.4); }
    z = dir * Math.min(z * dir, FIELD.goal + (ho ? 8 : 5 + i * 3));
    const far = goTo(p, x, z, dist2(p.x, p.z, x, z) > 9, 2);
    if (far < 1.6) p.faceTo = Math.atan2(D.x - p.x, D.z - p.z);
  });
  // Resets: one behind the disc, one wide on the break side.
  handlers.sort((a, b) => Math.abs(a.x - D.x) - Math.abs(b.x - D.x));
  handlers.forEach((p, i) => {
    const urgent = m.stall > (call === 'weave' ? 2.4 : 4.5) - p.info.speed, wob = Math.sin(m.time * 2.1 + p.idx * 2.2);
    const side = i === 0 ? (D.x > 0 ? -1 : 1) : (D.x > 0 ? -1 : 1) * (Math.abs(D.x) > 9 ? 1 : -1);
    let x = D.x + side * (i === 0 ? 6.5 : Math.abs(D.x) > 9 ? 15 : 9.5), z = D.z - dir * (i === 0 ? 3.5 : .5);
    if (i > 1) { x = D.x * .3; z = D.z - dir * 7; }
    if (urgent && i < 2) { z += dir * wob * 5.5; x += side * Math.cos(m.time * 1.6) * 2; }
    x = clamp(x, -FIELD.halfW + 2.2, FIELD.halfW - 2.2); z = clamp(z, -FIELD.halfL + 2, FIELD.halfL - 2);
    const far = goTo(p, x, z, urgent || dist2(p.x, p.z, x, z) > 7, 1.6);
    p.faceTo = far < 5 ? Math.atan2(D.x - p.x, D.z - p.z) : null;
  });
  if (runner) {
    const t = air ? intercept(m, runner, 1.7) : D;
    goTo(runner, t.x, t.z, true, air ? .6 : .3); runner.faceTo = air && dist2(runner.x, runner.z, d.x, d.z) < 14 ? Math.atan2(d.x - runner.x, d.z - runner.z) : null;
  }
  // Give the thrower room: anyone standing on top of the disc clears out to their own side.
  if (h || air) for (const p of sq) {
    if (p === h || p === runner || p.busy) continue; const dx = p.x - D.x, dz = p.z - D.z, l = Math.hypot(dx, dz); if (l > 5) continue;
    const w = sat((5 - l) / 2.2), sx = Math.abs(D.x) > 15 ? -Math.sign(D.x) : dx || (p.idx % 2 ? 1 : -1), k = Math.hypot(sx, dz * .6) || 1;
    p.mx = lerp(p.mx, sx / k, w); p.mz = lerp(p.mz, dz * .6 / k, w); p.sprint ||= w > .6; if (w > .5) p.faceTo = null;
  }
  if (h) holder(m, h, dt, dir, sq);
}

function scheduleCuts(m, dt, cutters, D, dir, redzone) {
  for (const p of cutters) p.cutCool -= dt;
  const active = cutters.filter(p => p.cut).length;
  const call = m.calls[m.offense].o; if (active >= 2 || (active === 1 && m.rng() > dt * .9)) return;
  const free = cutters.filter(p => !p.cut && p.cutCool <= 0 && !p.busy); if (!free.length) return;
  const p = m.rng.pick(free), F = m.force, r = m.rng, up = p.z * dir - D.z * dir;
  let type = redzone ? r.pick(['cone', 'cone', 'break', 'under']) : r.pick(up > 17 ? ['under', 'under', 'break', 'deep'] : ['deep', 'deep', 'under', 'break']);
  if (call === 'deep' && !redzone && r.chance(.75)) type = 'deep';
  const side = type === 'break' ? -F : type === 'deep' ? (r.chance(.6) ? F : -F) : F;
  const cap = (x, z) => ({ x: clamp(x, -FIELD.halfW + 1.8, FIELD.halfW - 1.8), z: clamp(z, -FIELD.halfL + 2.5, FIELD.halfL - 2.5) });
  let wps;
  if (type === 'deep') wps = [cap(p.x - side * 1.5, p.z - dir * 3.2), cap(p.x + side * r.range(4, 9), Math.min((D.z + dir * 24) * dir, 46) * dir), cap(p.x + side * r.range(6, 11), Math.min((D.z + dir * 42) * dir, 47) * dir)];
  else if (type === 'cone') { const s = r.chance(.6) ? F : -F; wps = [cap(p.x - s * 3, p.z + dir * r.range(-2, 2)), cap(s * r.range(12, 18.5), dir * (FIELD.goal + r.range(2.5, 10)))]; }
  else wps = [cap(p.x - side * .8, p.z + dir * 3.4), cap(D.x + side * r.range(7, 14.5), D.z + dir * r.range(6, 12))];
  p.cut = { type, wps, i: 0, t: 0 };
}
function runCut(m, p, dt, D, dir) {
  const c = p.cut, w = c.wps[c.i]; c.t += dt;
  const d = goTo(p, w.x, w.z, c.i > 0, c.i > 0 ? .6 : 1);
  if (d < 1 || (c.i === 0 && c.t > .85)) c.i++;
  if (c.i >= c.wps.length || c.t > (c.type === 'deep' ? 6 : 4) || p.busy) { p.cut = null; p.cutCool = m.rng.range(1.2, 3); return false; }
  if (c.i > 0 && d < 6) p.faceTo = null;
  return true;
}
/** Where a teammate will be in T seconds if they keep running their route. */
export function future(p, T) {
  if (p.cut && p.cut.i > 0) {
    let x = p.x, z = p.z, left = topSpeed(p) * .93 * T - Math.max(0, topSpeed(p) - p.speed) * .35;
    for (let i = p.cut.i; i < p.cut.wps.length && left > 0; i++) {
      const w = p.cut.wps[i], d = dist2(x, z, w.x, w.z) || 1e-3, k = Math.min(1, left / d);
      x += (w.x - x) * k; z += (w.z - z) * k; left -= d;
    }
    return { x, z };
  }
  const k = Math.min(T, .8); return { x: p.x + p.vx * k, z: p.z + p.vz * k };
}

/** Score one passing option. Returns completion odds and expected value. */
export function rate(m, h, r, type = null, react = m.skill(1 - h.team).react) {
  const dir = m.dir[h.team]; let T = .35, f = r;
  for (let i = 0; i < 3; i++) { f = future(r, T); const L = dist2(h.x, h.z, f.x, f.z); T = .3 + L / lerp(11, 17, sat(L / 45)); }
  f = { x: clamp(f.x, -FIELD.halfW + 1, FIELD.halfW - 1), z: clamp(f.z, -FIELD.halfL + 1.2, FIELD.halfL - 1.2) };
  const L = dist2(h.x, h.z, f.x, f.z); if (L < 3.5 || L > 62) return null;
  let margin = 3; const mark = m.markerOf(h);
  for (const q of m.foes(h)) {
    if (q === mark) continue;
    for (const s of [.35, .55, .75, .9, 1]) {
      if (type === 'hammer' && s < .75) continue;
      const x = lerp(h.x, f.x, s), z = lerp(h.z, f.z, s);
      const tq = timeTo(q, x, z) + (react * .75 + (q.guard ? .10 + q.read * .10 : 0)) * (q.info.trait === 'lock' ? .8 : 1) - .10, // a defender sitting off looks further away than they are
         td = .15 + (T - .15) * s;
      margin = Math.min(margin, tq - td);
    }
  }
  let P = 1 / (1 + Math.exp(-(margin + .22) * 5.0));
  P *= 1 - remap(L, 24, 60, 0, h.info.trait === 'cannon' ? .16 : .34) * (1.35 - h.info.throwing * .6);
  let blocked = 0;
  if (mark && type !== 'hammer') { const s = segDist(mark.x, mark.z, h.x, h.z, h.x + (f.x - h.x) / L * 3, h.z + (f.z - h.z) / L * 3).d; blocked = remap(s, .25, .95, .5, 0); P *= 1 - blocked; }
  if (type === 'hammer') P *= h.info.trait === 'hammer' ? .95 : .8;
  const gain = (f.z - h.z) * dir, ez = inEndzone(f.x, f.z, dir) && Math.abs(f.x) < FIELD.halfW - .8;
  const ev = P * (ez ? 1.95 : .55 + clamp(gain, -12, 45) / 34 + (m.calls[h.team].o === 'deep' ? (gain > 18 ? .62 : -.10) : 0)) - (1 - P) * .95;
  return { r, f, L, T, P, margin, gain, ez, ev, blocked };
}

function holder(m, h, dt, dir, sq) {
  const K = m.skill(h.team);
  const user = m.isUser(h); h.mx = h.mz = 0;
  if (h.pivot) { goTo(h, h.pivot.x, h.pivot.z, false, .8); h.faceTo = null; return; }
  if (user) return;
  if (h.busy || h.act === 'throw' || m.queue.length) return;
  h.faceTo = h.plan ? h.faceTo : dir > 0 ? 0 : Math.PI;
  if (h.act === 'windup') {
    const pl = h.plan; if (!pl) { h.act = null; return; }
    h.faceTo = Math.atan2(pl.f.x - h.x, pl.f.z - h.z);
    if (h.actT < pl.wind) return;
    // Look again before letting go: the window may have closed.
    const again = rate(m, h, pl.r, pl.type); h.plan = null;
    if (!again || (again.P < pl.P * .55 && m.stall < 8)) { h.act = null; h.decideT = .15; return; }
    const loft = again.L > 30 ? .75 : pl.type === 'hammer' ? .3 : again.ez && again.margin < .4 ? .4 : .12;
    const curve = pl.bend * m.rng.range(.7, 1.1);
    m.throwDisc(h, { target: again.f, type: pl.type, bend: curve, loft, hold: .5, receiver: pl.r, noise: K.noise });
    return;
  }
  h.decideT = (h.holdT < .05 ? .4 * K.decide : h.decideT ?? .3) - dt;
  if (h.decideT > 0 || h.speed > 2.5) return;
  h.decideT = .14 * K.decide;
  let best = null;
  for (const r of sq) {
    if (r === h || r.busy) continue;
    const a = rate(m, h, r); if (!a) continue;
    a.type = null; a.score = a.ev + m.rng.range(-.08, .08) * K.noise;
    if (!best || a.score > best.score) best = a;
    if (a.L > 11 && a.L < 30 && (a.blocked > .15 || a.margin < .2)) {
      const b = rate(m, h, r, 'hammer'); if (b) { b.type = 'hammer'; b.score = b.ev - .12 + (m.teams[h.team].id === 'plum' || h.info.trait === 'hammer' ? .12 : 0); if (b.score > best.score) best = b; }
    }
  }
  // Be choosy early in the count, and take what is there late.
  const need = lerp(.62, -.3, sat((m.stall - .5) / 8)) - (best?.ez ? .1 : 0) - K.risk + (m.calls[h.team].o === 'weave' ? .12 : 0);
  if (best && best.score > need) {
    const side = m.bestSide(h, best.f), type = best.type || side;
    const bend = type === 'hammer' ? 0 : best.blocked > .1 ? (side === 'forehand' ? .7 : -.7) : (side === 'forehand' ? .15 : -.15);
    h.plan = { ...best, type, bend, wind: best.L > 28 ? .42 : .26 }; h.throwSide = type; h.do('windup', 2, { type });
  } else if (m.stall > 2.5 && m.rng.chance(.09)) { h.throwSide = m.rng.chance(.5) ? 'forehand' : 'backhand'; m.fake(h); }
}

// ---------------------------------------------------------------- defence
function defense(m, dt, air) {
  const T = 1 - m.offense, K = m.skill(T), dir = m.dir[m.offense], d = m.disc, h = d.holder, sq = m.squads[T], F = m.force;
  const D = h || d.spot || (air ? landing(m) : d);
  const zone = m.calls[T].d === 'zone' && FIELD.goal - D.z * dir > 11 && !air; if (m.zoneOn[T] && !zone && !air) assignMatchups(m, T); if (!air) m.zoneOn[T] = zone; if (zone) return cup(m, sq, D, h, dir, F, dt, K);
  const help = m.calls[T].d === 'help'; let deepest = null, dz = -1e9; for (const p of sq) { const k = p.z * dir; if (k > dz && p.assigned !== h) { dz = k; deepest = p; } }
  for (const p of sq) {
    const r = p.assigned; if (!r) continue;
    p.marking = false; p.faceTo = null;
    if (r === h && h) { mark(m, p, h, dir, F, dt); continue; }
    m.seen(r, m.isUser(p) ? .12 : K.react, S);
    const lead = K.react * .55, rx = S.x + S.vx * lead, rz = S.z + S.vz * lead;
    const dx = D.x - rx, dzz = D.z - rz, dl = Math.hypot(dx, dzz) || 1;
    // Take away the open side underneath or the deep space, by matchup.
    const far = sat((dl - 6) / 10), cushion = help ? -2.4 : p.shade > 0 ? 1.7 : -1.5, k = lerp(1.1, cushion, far);
    let x = rx + dx / dl * k + F * .8, z = rz + dzz / dl * k;
    if (p === deepest && dl > 14) z += dir * (help ? 4.5 : 1.6);
    if (r.cut && r.cut.i > 0) { x = rx + dx / dl * .7; z = rz + dzz / dl * .7; }
    x = clamp(x, -FIELD.halfW + .5, FIELD.halfW - .5);
    const need = dist2(p.x, p.z, x, z), moving = Math.hypot(S.vx, S.vz) > 4.6;
    goTo(p, x, z, need > 2.2 || moving, .8);
    const c = K.cover; p.mx *= c; p.mz *= c;
    if (need < 2.5 && !moving) p.faceTo = Math.atan2(D.x + (r.x - D.x) * .5 - p.x, D.z + (r.z - D.z) * .5 - p.z);
  }
}
/** Zone: mark and two more form a cup round the disc, three patrol the lanes behind it, one stays deepest. */
function cup(m, sq, D, h, dir, F, dt, K) {
  const O = m.squads[m.offense].filter(p => p !== h), deepZ = Math.max(...O.map(p => p.z * dir)), W = FIELD.halfW, dl = O.reduce((a, b) => (b.z * dir > a.z * dir ? b : a));
  const slots = [['mark', D.x - F, D.z + dir * 1.3], ['cupL', clamp(D.x - 3.6, -W + .5, W), D.z + dir * 2.6], ['cupR', clamp(D.x + 3.6, -W, W - .5), D.z + dir * 2.6], ['mid', D.x * .55, D.z + dir * 9.5], ['wingL', clamp(D.x * .3 - 11.8, -W + 2, W), D.z + dir * 8], ['wingR', clamp(D.x * .3 + 11.8, -W, W - 2), D.z + dir * 8], ['deep', lerp(D.x * .3, dl.x, .55), dir * Math.min(FIELD.halfL - 2, Math.max(deepZ + 2, D.z * dir + 19))]];
  const free = new Set(sq);
  for (const [name, x0, z0] of slots) {
    let p = null, bd = 1e9; for (const q of free) { const k = dist2(q.x, q.z, x0, z0) - (q.zslot === name ? 4 : 0); if (k < bd) { bd = k; p = q; } } free.delete(p); p.zslot = name; p.marking = false; p.faceTo = null;
    if (name === 'mark' && h) { p.assigned = h; mark(m, p, h, dir, F, dt); continue; }
    let x = x0, z = z0, near = null, nd = name === 'deep' ? 9 : 7.5; for (const o of O) { const k = dist2(o.x, o.z, x0, z0); if (k < nd) { nd = k; near = o; } }
    if (near && !name.startsWith('cup')) { p.assigned = near; const w = name === 'deep' ? .5 : .72; x = lerp(x, near.x + (D.x - near.x) * .07, w); z = lerp(z, near.z + (D.z - near.z) * .07, w); }
    const need = goTo(p, x, z, dist2(p.x, p.z, x, z) > 3, .8); p.mx *= K.cover; p.mz *= K.cover; if (need < 4) p.faceTo = Math.atan2(D.x - p.x, D.z - p.z);
  }
}
function mark(m, p, h, dir, F, dt) {
  // Stand on the break side and make the thrower go where the help is.
  const base = Math.atan2(-F * .85, dir), aim = h.faceTo ?? h.face;
  let a = base + clamp(Math.atan2(Math.sin(aim - base), Math.cos(aim - base)), -.75, .75) * (.35 + p.info.defense * .3);
  if (p.bite > 0) a += p.biteDir * .7 * dir;
  p.shuffle += (a - p.shuffle) * Math.min(1, dt * (p.bite > 0 ? 9 : 4.5));
  if (Math.abs(p.shuffle - a) > 2) p.shuffle = a;
  const x = h.x + Math.sin(p.shuffle) * 1.3, z = h.z + Math.cos(p.shuffle) * 1.3;
  const d = goTo(p, x, z, dist2(p.x, p.z, x, z) > 3.5, .7);
  p.marking = d < 2.2; if (d < 3) p.faceTo = Math.atan2(h.x - p.x, h.z - p.z);
}

// ---------------------------------------------------------------- disc in flight
function chase(m, dt) {
  const d = m.disc, ti = d.throwInfo; if (!ti || ti.pull) return;
  const off = m.squads[m.offense], def = m.squads[1 - m.offense];
  const tgt = ti.receiver, age = m.time - ti.at;
  if (d.tipped) { // loose disc: anyone close goes for it
    for (const sq of [off, def]) for (const p of sq.filter(p => !p.busy && dist2(p.x, p.z, d.x, d.z) < 4).sort((a, b) => dist2(a.x, a.z, d.x, d.z) - dist2(b.x, b.z, d.x, d.z)).slice(0, 2)) { const i = intercept(m, p); goTo(p, i.x, i.z, true, .3); play(m, p, i, dt, true); }
    return;
  }
  const ri = tgt ? intercept(m, tgt) : null;
  if (tgt && !tgt.busy) { goTo(tgt, ri.x, ri.z, true, .5); watch(tgt, d); play(m, tgt, ri, dt, true); tgt.cut = null; }
  // A second teammate only helps when the first cannot make it.
  if (ri && ri.slack < -.25) { let b = null, bs = ri.slack; for (const p of off) if (p !== tgt && p !== ti.by && !p.busy) { const i = intercept(m, p); if (i.slack > bs) { bs = i.slack; b = [p, i]; } } if (b) { goTo(b[0], b[1].x, b[1].z, true, .5); watch(b[0], d); play(m, b[0], b[1], dt, true); if (bs > 0) ti.receiver = b[0]; } }
  const opts = [];
  for (const p of def) {
    if (p.busy) continue;
    const react = m.isUser(p) ? .1 : m.skill(p.team).react * (p.info.trait === 'lock' ? .75 : 1) * (p.assigned === tgt ? .7 : 1.25); if (age < react) continue;
    const i = intercept(m, p, 2.35); opts.push({ p, i, s: i.slack + (p.assigned === tgt ? .35 : 0) });
  }
  opts.sort((a, b) => b.s - a.s);
  opts.slice(0, 3).forEach(({ p, i, s }, k) => { if (s > -.55 || p.assigned === tgt) { goTo(p, i.x, i.z, true, .4); watch(p, d); play(m, p, i, dt, k < 2); } });
}
const watch = (p, d) => { p.faceTo = dist2(p.x, p.z, d.x, d.z) < 7 ? Math.atan2(d.x - p.x, d.z - p.z) : null; };
/** Decide whether this is the moment to leave your feet. */
function play(m, p, i, dt, eager) {
  if (m.isUser(p) && (m.seatOf(p.team).manualT > 0 || p.team !== m.offense)) return; // the human makes their own bids
  const d = m.disc, off = p.team === m.offense; if (p.busy || p.stamina < .06) return;
  const at = t => { const k = Math.min(d.path.length - 1, Math.max(0, Math.round((d.pathT + t) * 30))); return d.path[k]; };
  const j = at(.36), jd = dist2(j.x, j.z, p.x + p.vx * .33, p.z + p.vz * .33);
  if (j.y > 2.3 && j.y < 2.95 + p.info.jump * .3 && jd < .95) {
    const rival = m.foes(p).some(q => dist2(q.x, q.z, j.x, j.z) < 2.8), later = at(.8).y;
    if ((rival || later > 2.1) && m.rng.chance(eager ? .5 : .25)) return m.jump(p);
  }
  if (i.slack > -.04) return;
  let mates = 0, near = 0; for (const q of m.players) if (q !== p && (q.act === 'layout' || q.act === 'slide') && dist2(q.x, q.z, p.x, p.z) < 7) { near++; if (q.team === p.team) mates++; } if (mates || near > 1) return; /* one from each side goes for it; anyone else would only land on the pile */
  const l = at(.30), ld = dist2(l.x, l.z, p.x, p.z);
  if (l.y < 1.35 && ld > 1.7 && ld < 3.9 + p.speed * .06) {
    const a = Math.atan2(l.x - p.x, l.z - p.z), fwd = Math.cos(a - Math.atan2(p.vx, p.vz));
    if (fwd > .3 && m.rng.chance((off ? .55 : .85) * m.skill(p.team).bid * (eager ? 1 : .4) * dt * 28)) m.layout(p, l.x - p.x, l.z - p.z);
  }
}
