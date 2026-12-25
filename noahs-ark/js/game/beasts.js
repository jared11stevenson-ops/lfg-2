// Wild herds, the ones on your rope, the ones in your folds.
import { SPECIES, SP, THROWS } from '../sim/data.js';
import { BIOME, EDGE, PLACES } from '../world/terrain.js';
import { PEN, penAt } from '../world/props.js';
const TAU = Math.PI * 2, turn = (a, b, m) => { let d = ((b - a + Math.PI) % TAU + TAU) % TAU - Math.PI; return a + Math.max(-m, Math.min(m, d)); };
const SCALE = { hare: 1.5, dove: 1.6, raven: 1.35, fox: 1.2, tortoise: 1.5, serpent: 1.35, peacock: 1.15, eagle: 1.2, crocodile: 1.1 };
export class Beasts {
  constructor(g) {
    this.g = g; this.wild = []; this.lead = []; this.penned = []; this.sig = '';
    for (const sp of SPECIES) for (const x of [1, 0]) this.spawn(sp, x); for (const sp of SPECIES.filter(s => s.tier <= 2)) this.spawn(sp, Math.random() < .5 ? 1 : 0);
  }
  place(biome, away = 0) {
    const T = this.g.terrain, spots = BIOME.filter((b, i) => b[0] === biome && i > 0), n = this.g.me; for (let k = 0; k < 90; k++) { const b = spots[Math.random() * spots.length | 0], a = Math.random() * TAU, R = Math.sqrt(Math.random()) * b[3] * .72, x = b[1] + Math.cos(a) * R, z = b[2] + Math.sin(a) * R, y = T.y(x, z); if (Math.hypot(x, z) > EDGE - 8 || Math.hypot(x, z) < 60 || y < 1.5 || T.slope(x, z) > .75) continue; if (away && Math.hypot(x - n.x, z - n.z) < away) continue; if (Object.entries(PLACES).some(([id, p]) => id !== 'flax' && Math.hypot(x - p[0], z - p[1]) < 12)) continue; return [x, z]; } const b = spots[0]; return [b[1], b[2]];
  }
  spawn(sp, sex, at = null, away = 0) { const [x, z] = at || this.place(sp.biome, away); const e = this.g.creatures.add({ body: sp.id, id: sp.id, sp, sex, x, z, s: (SCALE[sp.id] || 1) * (sex ? 1 : .93) * (.96 + Math.random() * .08), st: 'graze', t: Math.random() * 4, alert: 0, hits: 0, hx: x, hz: z, tx: x, tz: z, v: 0 }); e.y = this.g.terrain.y(x, z); this.wild.push(e); return e; }
  drop(e, list) { const i = list.indexOf(e); if (i >= 0) list.splice(i, 1); }
  move(e, dir, speed, dt, rate = 4) {
    const T = this.g.terrain; e.ry = turn(e.ry, dir, rate * dt); e.v += (speed - e.v) * Math.min(1, dt * 5); let nx = e.x + Math.sin(e.ry) * e.v * dt, nz = e.z + Math.cos(e.ry) * e.v * dt; const wet = e.id === 'hippo' || e.id === 'crocodile' ? .4 : 1.7;
    if (e.st !== 'lead' && (T.y(nx, nz) < wet || Math.hypot(nx, nz) > EDGE - 3 || (Math.abs(nx) < 44 && nz < 52 && nz > -34))) { e.ry += Math.PI * .6 * dt * 6; e.v *= .8; nx = e.x; nz = e.z; } e.x = nx; e.z = nz; this.g.creatures.stride(e, e.v, dt);
    const y = T.y(e.x, e.z); e.y += (y - e.y) * Math.min(1, dt * 14); e.tilt = Math.atan2(T.y(e.x - Math.sin(e.ry) * .8, e.z - Math.cos(e.ry) * .8) - T.y(e.x + Math.sin(e.ry) * .8, e.z + Math.cos(e.ry) * .8), 1.6) * (e.sp?.bird ? 0 : .8);
  }
  update(dt) {
    const g = this.g, me = g.me, vio = 1 + g.sim.violence * .25;
    for (const e of [...this.wild]) {
      const dx = me.x - e.x, dz = me.z - e.z, d = Math.hypot(dx, dz), sp = e.sp; e.t -= dt; e.d = d; if (e.inv) e.inv -= dt;
      if (d > 85) { if (Math.random() < dt * .3) { e.v = 0; e.gait = 0; } continue; }
      const toMe = Math.atan2(dx, dz), facing = Math.cos(toMe - e.ry); const base = { calm: 5.5, shy: 12, fierce: 11 }[sp.temper] * vio * (me.v < .2 ? .55 : g.input.sneak ? .42 : 1.1) * (facing < -.2 ? .6 : 1) * (e.id === 'tortoise' ? .3 : 1);
      if (e.st === 'graze' || e.st === 'alert') { if (d < base && !g.busy) e.alert = Math.min(1, e.alert + dt * (.55 + 1.5 * (1 - d / base))); else e.alert = Math.max(0, e.alert - dt * .35); }
      if (e.calm > 0) { e.calm -= dt; e.alert = 0; e.st = 'graze'; }
      switch (e.st) {
        case 'graze': {
          const td = Math.hypot(e.tx - e.x, e.tz - e.z); if (e.alert > .45) { e.st = 'alert'; break; } if (td > 1.2 && e.t < 3) { this.move(e, Math.atan2(e.tx - e.x, e.tz - e.z), Math.min(1.5, sp.speed * .22), dt, 2); e.head += (0 - e.head) * dt * 3; } else { this.move(e, e.ry, 0, dt); const lo = sp.bird || sp.id === 'serpent' ? .5 : sp.id === 'giraffe' ? -.1 : .75; e.head += ((Math.sin(e.t * .7 + e.ph) > -.2 && sp.temper !== 'fierce' ? lo : 0) - e.head) * dt * 2; } if (e.t < 0) { e.t = 4 + Math.random() * 6; const a = Math.random() * TAU, R = 4 + Math.random() * 9; e.tx = e.hx + Math.cos(a) * R; e.tz = e.hz + Math.sin(a) * R; } break; }
        case 'alert': e.head += (-.22 - e.head) * dt * 8; this.move(e, toMe, 0, dt, 3); if (e.alert >= 1) this.spook(e); else if (e.alert < .2) { e.st = 'graze'; e.t = 1; } break;
        case 'flee': e.head += (0 - e.head) * dt * 5; e.wing += ((sp.bird ? 1 : 0) - e.wing) * dt * 8; e.off += ((sp.bird ? 2.4 : 0) - e.off) * dt * 3; this.move(e, toMe + Math.PI + Math.sin(e.t * 2.5) * .5, sp.temper === 'calm' ? sp.speed * .8 : sp.speed, dt, 5); if (e.t < 0) { e.st = 'graze'; e.alert = .3; e.t = 2; e.hx = e.tx = e.x; e.hz = e.tz = e.z; } break;
        case 'charge': e.head += (.3 - e.head) * dt * 5; this.move(e, toMe, sp.speed * 1.22, dt, 1.7); if (d < 1.5 + g.creatures.K[e.id].r * .45 && !me.down) { g.knock(e); e.st = 'flee'; e.t = 2.4; e.alert = 0; } else if (e.t < 0) { e.st = 'graze'; e.alert = .2; e.t = 2; e.hx = e.x; e.hz = e.z; } break;
        case 'net': e.gait = .55 + Math.sin(g.time * 17) * .25; e.ph += dt * 14; e.off += (0 - e.off) * dt * 8; e.wing *= .9; e.roll = Math.sin(g.time * 14 + e.ph) * .06; if (e.t < 0) { e.roll = 0; e.alert = 1; this.spook(e); } break;
      }
      if (e.st !== 'flee') { e.off += (0 - e.off) * dt * 2.5; e.wing += ((e.off > .25 ? 1 : 0) - e.wing) * dt * 6; }
    }
    this.leads(dt); this.pens(dt);
    if ((this.rt = (this.rt || 0) - dt) < 0) { this.rt = 3; for (const sp of SPECIES) for (const x of [1, 0]) if (!this.wild.some(e => e.id === sp.id && e.sex === x)) { this.spawn(sp, x, null, 50); break; } }
  }
  spook(e) { const f = e.sp.temper === 'fierce'; if (f && e.d < 17 && !this.g.busy) { e.st = 'charge'; e.t = 3.6; this.g.audio.voice(e.id); this.g.warnCharge(e); } else { e.st = 'flee'; e.t = 2.4 + Math.random() * 1.8; if (e.d < 25) this.g.audio.voice(e.id, .7); } e.alert = 0; }
  netted(e, perfect) { e.hits += perfect ? 2 : 1; e.st = 'net'; e.t = 2.6; e.v = 0; const need = THROWS[e.sp.tier]; if (e.hits >= need) { e.roll = 0; this.follow(e); return true; } return false; }
  follow(e) { this.drop(e, this.wild); e.st = 'lead'; e.alert = 0; e.wing = 0; this.lead.push(e); this.g.caught(e); }
  release(e) { this.drop(e, this.lead); e.st = 'flee'; e.t = 3; e.hits = 0; e.hx = e.x; e.hz = e.z; this.wild.push(e); }
  leads(dt) { const g = this.g, me = g.me; let px = me.x, pz = me.z, pr = .5; for (const e of this.lead) { const r = Math.min(1.7, g.creatures.K[e.id].r * e.s * .75), gap = pr + r + .7, dx = px - e.x, dz = pz - e.z, d = Math.hypot(dx, dz); if (d > 26) { e.x = me.x - Math.sin(me.ry) * 4; e.z = me.z - Math.cos(me.ry) * 4; } const sp = d > gap ? Math.min(g.sim.walkSpeed * 1.25, (d - gap) * 3.2) : 0; e.off += (0 - e.off) * dt * 5; e.head += (0 - e.head) * dt * 4; this.move(e, d > gap * .8 ? Math.atan2(dx, dz) : e.ry, sp, dt, 7); px = e.x; pz = e.z; pr = r; } }
  // ---- folds
  penIndex(id) { const P = this.g.sim.s.pens = this.g.sim.s.pens || []; let i = P.indexOf(id); if (i < 0) { i = P.findIndex(q => !this.g.sim.count(q)); if (i < 0) { P.push(id); i = P.length - 1; } else P[i] = id; } return i; }
  syncPens() { const sim = this.g.sim, want = []; for (const sp of SPECIES) { const h = sim.herd(sp.id); if (!h.length) continue; const i = this.penIndex(sp.id), m = h.filter(a => a.x === 1), f = h.filter(a => a.x === 0), n = Math.max(m.length, f.length), show = []; for (let k = 0; k < n; k++) { if (m[k]) show.push(m[k]); if (f[k]) show.push(f[k]); } for (const a of show.slice(0, ['elephant', 'giraffe', 'hippo', 'rhino'].includes(sp.id) ? 2 : 3)) want.push({ a, sp, i }); }
    const sig = want.map(w => w.a.i + ':' + w.i).join(); if (sig === this.sig) return; this.sig = sig; const have = new Map(this.penned.map(e => [e.aid, e])); this.penned = want.map(({ a, sp, i }) => { const old = have.get(a.i); if (old) { have.delete(a.i); return old; } const [cx, cz] = penAt(i), e = this.g.creatures.add({ body: sp.id, id: sp.id, sp, aid: a.i, sex: a.x, x: cx + (Math.random() - .5) * 3, z: cz + (Math.random() - .5) * 2, st: 'pen', t: Math.random() * 3, v: 0, cx, cz, born: a.b }); e.y = this.g.terrain.y(e.x, e.z); return e; }); for (const e of have.values()) this.g.creatures.remove(e); }
  pens(dt) { const yr = this.g.sim.year; for (const e of this.penned) { if (e.st !== 'pen') continue; const age = (yr - e.born) / e.sp.life; e.s = (SCALE[e.id] || 1) * (e.sex ? 1 : .93) * Math.min(1, .45 + age * 4); e.t -= dt; if (e.t < 0) { e.t = 2 + Math.random() * 5; e.tx = e.cx + (Math.random() - .5) * 4; e.tz = e.cz + (Math.random() - .5) * 2.6; e.go = Math.random() < .6; } const d = Math.hypot((e.tx ?? e.x) - e.x, (e.tz ?? e.z) - e.z); if (e.go && d > .5) { this.pmove(e, Math.atan2(e.tx - e.x, e.tz - e.z), Math.min(1.1, e.sp.speed * .2), dt); e.head += (0 - e.head) * dt * 3; } else { this.g.creatures.stride(e, 0, dt); e.head += ((e.sp.id === 'giraffe' ? .2 : e.sp.temper === 'fierce' ? .1 : .7) - e.head) * dt * 1.5; } } }
  pmove(e, dir, sp, dt) { e.ry = turn(e.ry, dir, 2.5 * dt); e.x += Math.sin(e.ry) * sp * dt; e.z += Math.cos(e.ry) * sp * dt; this.g.creatures.stride(e, sp, dt); e.y = this.g.terrain.y(e.x, e.z); }
}
export { turn, SCALE };
