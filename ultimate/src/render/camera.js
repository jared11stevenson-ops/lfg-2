// Camera director: play, broadcast, celebration, replay and menu shots.
import * as THREE from 'three';
import { clamp, damp, lerp, smooth } from '../util.js';

export class Director {
  constructor() { this.cam = new THREE.PerspectiveCamera(46, 1.6, .15, 900); this.pos = new THREE.Vector3(0, 8, -40); this.look = new THREE.Vector3(); this.tp = new THREE.Vector3(); this.tl = new THREE.Vector3(); this.fov = 46; this.tf = 46; this.dir = 1; this.shake = 0; this.t = 0; this.mode = 'behind'; this.dof = 0; this.rush = 0; this.aspect = 1.6; this.shot = 0; this.shotT = 0; }
  resize(a) { this.aspect = a; this.cam.aspect = a; }
  /** Portrait screens need a taller lens to keep the same width of field in view. */
  lens(f) { return this.aspect >= 1.25 ? f : clamp(2 * Math.atan(Math.tan(f * Math.PI / 360) * 1.25 / this.aspect) * 180 / Math.PI, f, 58 + (f - 34) * .6); }
  kick(v) { this.shake = Math.min(1, this.shake + v); }
  cut() { this.pos.copy(this.tp); this.look.copy(this.tl); this.fov = this.tf; }
  play(m, dt, aim, aiming) {
    const d = m.disc, c = m.ctl || d.holder || d, s = this.dir, air = d.state === 'air', tall = this.aspect < 1;
    if (this.mode === 'broadcast' || this.versus) { if (m.phase === 'lineup' && this.aspect > 1.2) { this.tp.set(43, 19, 0); this.tl.set(-3, 0, 0); this.tf = this.lens(48); return this.follow(dt, 4, 5); } const fx = lerp(d.x, c.x, .35), fz = clamp(lerp(d.z, c.z, .35), -42, 42); this.tp.set(36, 14, fz * .82); this.tl.set(fx * .7, .4, fz); this.tf = this.lens(34); return this.follow(dt, 4, 5); }
    const zc = c.z * s, zd = d.z * s, lo = Math.min(zc, zd), hi = Math.max(zc, zd), sp = Math.min(34, hi - lo); const own = d.holder === c;
    const v = own ? 0 : Math.hypot(c.vx || 0, c.vz || 0); let back = own ? 8.6 : 8.8 + sp * .24, h = own ? 4.5 : 4.7 + sp * .20 + (air ? .5 : 0); if (tall) { back += .7; h += 1.1; }
    let z = lo - back; const wall = s > 0 ? -58 : -62; z = Math.max(z, wall); const fx = own ? c.x * (tall ? .97 : .86) + (aim ? clamp(aim.x - c.x, -14, 14) * .10 : 0) : lerp(c.x, d.x, tall ? .22 : .40) * (tall ? .96 : .86) + (c.vx || 0) * .22;
    this.tp.set(fx, h, z * s); const ahead = own ? 9.5 : 4 + sp * .5; let lx = fx * .92, lz = (lo + ahead) * s; if (aiming && aim) { lx = lerp(lx, aim.x, .16); lz = lerp(lz, aim.z, .14); } this.tl.set(lx, own ? .9 : .7, lz);
    this.tf = this.lens(aiming ? 43 : 46 + clamp(v - 5, 0, 4) * 1.5); this.dof = damp(this.dof, 0, 6, dt); this.follow(dt, air ? 3.4 : 3.8, air ? 4.5 : 5);
  }
  /** Throw-offs. 'aim' looks over the thrower to the far end, 'chase' flies behind the disc, 'catch' waits where it comes down. */
  pull(m, dt, how, at) {
    const d = m.disc, s = this.dir, tall = this.aspect < 1; this.dof = damp(this.dof, 0, 6, dt);
    if (how === 'aim') { const h = d.holder || d; this.tp.set(lerp(h.x, at.x, .12), tall ? 10.5 : 7.6, h.z - s * (tall ? 13 : 12)); this.tl.set(at.x * (tall ? .22 : .45), 0, h.z + s * (tall ? 31 : 36)); this.tf = this.lens(tall ? 33 : 42); return this.follow(dt, 4, 5); }
    if (how === 'chase') { this.tp.set(d.x + d.vx * .12, d.y + (tall ? 4.4 : 3.2), d.z - s * (tall ? 9.5 : 8.5)); this.tl.set(lerp(d.x, at.x, tall ? .14 : .3) + d.vx * .12, d.y * .55, lerp(d.z, at.z, .35) + s * 2); this.tf = this.lens(44); return this.follow(dt, 6, 8); }
    const z = at.z * s; this.tp.set(at.x * .92, tall ? 8.4 : 5.6, Math.max(z - (tall ? 15 : 12.5), s > 0 ? -60 : -63) * s); this.tl.set(lerp(at.x, d.x, .22), clamp(d.y * .4, .5, 3), at.z + s * lerp(4, 11, clamp(Math.abs(d.z - at.z) / 40, 0, 1))); this.tf = this.lens(44); this.follow(dt, 3, 4.5);
  }
  celebrate(p, dt, k) { this.t += dt; const a = this.a0 + k * .32; this.tp.set(p.x + Math.sin(a) * 4.6, 1.25 + k * .25, p.z + Math.cos(a) * 4.6); this.tl.set(p.x, 1.15 + p.y * .6, p.z); this.tf = this.lens(38); this.dof = damp(this.dof, .85, 3, dt); this.follow(dt, 3.4, 6); }
  /** Head and shoulders of one player, drifting past. */
  portrait(p, k, dt, first) { const a = p.face + .55 - k * .28, r = 2.7 * (this.aspect < 1 ? 1.25 : 1); this.tp.set(p.x + Math.sin(a) * r, 1.28 * p.info.look.height + .1, p.z + Math.cos(a) * r); this.tl.set(p.x + Math.cos(p.face) * (this.aspect < 1 ? 0 : -.35), 1.33 * p.info.look.height, p.z); this.tf = this.lens(34); this.dof = .9; if (first) this.cut(); this.follow(dt, 5, 6); }
  /** Replay angles. f = {disc, focus, k} with k running 0..1 through the clip. */
  replay(angle, f, dt, first) {
    const p = f.focus, d = f.disc, s = f.dir;
    if (angle === 0) { const side = p.x > 0 ? -1 : 1; this.tp.set(p.x + side * 5.4, 1.0, p.z + s * 5.2); this.tl.set(lerp(d.x, p.x, .5), clamp(lerp(d.y, 1.1, .5), .5, 3.4), lerp(d.z, p.z, .55)); this.tf = this.lens(33); this.dof = .55; }
    else if (angle === 1) { this.tp.set(d.x * .9 + 1.6, Math.max(1.4, d.y + 1.0), d.z - s * 6.5); this.tl.set(d.x, d.y, d.z + s * 2); this.tf = this.lens(44); this.dof = .28; }
    else if (angle === 3) { this.t += dt; const a = 2.4 + this.t * .35; this.tp.set(p.x + Math.sin(a) * 5.2, 1.5, p.z + Math.cos(a) * 5.2); this.tl.set(lerp(p.x, d.x, .35), clamp(d.y, .8, 2.6), lerp(p.z, d.z, .35)); this.tf = this.lens(36); this.dof = .5; }
    else if (angle === 4) { this.tp.set(lerp(p.x, d.x, .5) * .8, 15, lerp(p.z, d.z, .5) - s * 11); this.tl.set(lerp(p.x, d.x, .5), 0, lerp(p.z, d.z, .5) + s * 2); this.tf = this.lens(40); this.dof = 0; }
    else if (angle === 5) { this.tp.set(d.x * .6 - 2.2, .42, d.z + s * 8.5); this.tl.set(d.x, clamp(d.y, .6, 4), d.z); this.tf = this.lens(36); this.dof = .4; }
    else { this.tp.set(clamp(p.x + 13, -23.5, 25.5), 3.4, p.z - s * 2); this.tl.set(lerp(p.x, d.x, .5), 1.2, lerp(p.z, d.z, .5)); this.tf = this.lens(30); this.dof = .5; }
    if (first) this.cut(); this.follow(dt, 5, 8);
  }
  flyover(t, dt) { const k = t / 7; if (k < .5) { const e = smooth(k * 2); this.tp.set(lerp(26, -13, e), lerp(44, 17, e), lerp(-112, -66, e)); this.tl.set(0, 3, lerp(20, 6, e)); this.tf = this.lens(48); } else { const j = smooth((k - .5) * 2); this.tp.set(lerp(-15, 11, j), lerp(1.5, 2.1, j), lerp(-9, -5, j) * this.dir); this.tl.set(lerp(-4, 3, j), 1.3, -31 * this.dir); this.tf = this.lens(30); } this.dof = 0; if (t < .05 || (k > .5 && !this.fl)) { this.cut(); this.fl = k > .5; } this.follow(dt, 6, 6); }
  /** Slow cinematic coverage behind the menu. */
  attract(m, dt) {
    this.shotT -= dt; const d = m.disc, c = d.holder || m.closest(m.offense, d), cut = this.shotT <= 0; if (cut) { this.shot = (this.shot + 1) % 4; this.shotT = [9, 8, 10, 8][this.shot]; this.side = Math.random() < .5 ? 1 : -1; } this.t += dt; const fx = c.x, fz = c.z, s = m.dir[m.offense];
    if (this.shot === 0) { this.tp.set(fx * .6 + this.side * 8.5, 1.9, fz - s * 7.5); this.tl.set(fx, 1.5, fz + s * 3); this.tf = this.lens(38); this.dof = .22; } else if (this.shot === 1) { this.tp.set(-22.9, 2.0, fz + Math.sin(this.t * .2) * 5); this.tl.set(fx, 1.3, fz); this.tf = this.lens(27); this.dof = .35; } else if (this.shot === 2) { this.tp.set(Math.sin(this.t * .10) * 27, 12.5, -56); this.tl.set(0, 3.5, 6); this.tf = this.lens(48); this.dof = 0; } else { this.tp.set(fx + this.side * 4, 1.15, fz + s * 8.5); this.tl.set(fx, 1.35, fz); this.tf = this.lens(30); this.dof = .4; }
    if (cut) this.cut(); this.follow(dt, 1.6, 2.2);
  }
  follow(dt, kp, kl) {
    this.pos.x = damp(this.pos.x, this.tp.x, kp, dt); this.pos.y = damp(this.pos.y, this.tp.y, kp * .8, dt); this.pos.z = damp(this.pos.z, this.tp.z, kp, dt); this.look.x = damp(this.look.x, this.tl.x, kl, dt); this.look.y = damp(this.look.y, this.tl.y, kl, dt); this.look.z = damp(this.look.z, this.tl.z, kl, dt); this.fov = damp(this.fov, this.tf, 4, dt);
  }
  apply(dt, reduce) {
    this.shake = Math.max(0, this.shake - dt * 2.4); this.rush = damp(this.rush, 0, 3, dt); const c = this.cam, s = reduce ? 0 : this.shake * this.shake * .22, t = performance.now() * .001; c.position.copy(this.pos); c.position.x += Math.sin(t * 47) * s; c.position.y += Math.sin(t * 53 + 1) * s; c.position.y = Math.max(.35, c.position.y); c.lookAt(this.look); if (Math.abs(c.fov - this.fov) > .01 || this.la !== this.aspect) { c.fov = this.fov; this.la = this.aspect; c.updateProjectionMatrix(); } c.updateMatrixWorld();
    this.focusD = this.pos.distanceTo(this.look);
  }
  basis() { const x = this.look.x - this.pos.x, z = this.look.z - this.pos.z, l = Math.hypot(x, z) || 1; return { fx: x / l, fz: z / l }; }
}
