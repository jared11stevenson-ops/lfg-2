// Throwing range: 75 seconds, hoops at every distance, walls that make you curve it.
import * as THREE from 'three';
import { FIELD } from './sim/config.js';
import { dist2, lerp } from './util.js';
export class Range {
  constructor(game) {
    this.g = game; const m = this.m = game.m; this.root = new THREE.Group(); game.scene.add(this.root); this.time = 75; this.score = 0; this.combo = 0; this.hits = 0; this.throws = 0; this.over = false; this.wait = 0; this.live = false; this.t = 0; this.p = m.squads[0][0]; Object.assign(this.p, { x: 0, z: -30, face: 0 });
    m.players.forEach((p, i) => { if (p !== this.p) { p.x = 300 + i; p.z = 300; game.athletes[i].group.visible = false; } }); m.offense = 0; m.setPhase('live'); this.reset(); this.rings = []; this.mat = c => new THREE.MeshStandardMaterial({ color: c, emissive: c, emissiveIntensity: .55, roughness: .4 }); this.wall = new THREE.Mesh(new THREE.BoxGeometry(5, 3.4, .5), new THREE.MeshStandardMaterial({ color: '#0f7fb8', roughness: .7 })); this.wall.castShadow = this.wall.receiveShadow = true; this.root.add(this.wall); this.placeWall(); for (let i = 0; i < 4; i++) this.spawn(i); this.last = { x: 0, y: 0, z: 0 }; game.behind();
  }
  reset() { const m = this.m, d = m.disc; d.state = 'held'; d.holder = this.p; d.path = null; d.throwInfo = null; m.ctl = this.p; m.stall = 0; if (this.p.act !== 'throw') this.p.act = null; }
  placeWall() { this.wall.position.set((Math.random() - .5) * 9, 1.7, -16 + Math.random() * 4); }
  spawn(i) {
    const far = [12, 22, 34, 48][i], r = [1.0, 1.15, 1.35, 1.6][i], z = -30 + far + (Math.random() - .5) * 5, x = (Math.random() - .5) * Math.min(28, far * 1.3), y = [1.5, 1.7, 2.0, 2.4][i] + Math.random() * .6; const old = this.rings[i]; if (old) this.root.remove(old.g); const col = ['#ffffff', '#ffc233', '#ff7a2f', '#ff3d6e'][i]; const g = new THREE.Group(), t = new THREE.Mesh(new THREE.TorusGeometry(r, .07, 12, 48), this.mat(col)); t.castShadow = true; g.add(t); const pole = new THREE.Mesh(new THREE.CylinderGeometry(.04, .05, y - r), this.mat('#dfe5e8')); pole.position.y = -(y - r) / 2 - r; g.add(pole); g.position.set(x, y, z); g.lookAt(this.p.x, y, this.p.z); this.root.add(g); this.rings[i] = { g, t, x, y, z, r, pts: [50, 100, 200, 350][i], mv: Math.random() < .35 ? 1.6 : 0, ph: Math.random() * 6, pop: 0, x0: x };
  }
  assist(raw) { const g = this.g; g.catchH = undefined; let b = null, bd = 3.4; for (const r of this.rings) { const d = dist2(raw.x, raw.z, r.x, r.z); if (d < bd) { bd = d; b = r; } } if (!b) return raw; g.catchH = b.y; const T = dist2(b.x, b.z, this.p.x, this.p.z) / 14 + .15; return { x: b.mv ? b.x0 + Math.sin((this.t + T) * .9 + b.ph) * b.mv : b.x, z: b.z }; }
  miss() { if (this.live) { this.combo = 0; this.live = false; this.wait = .35; this.g.ui.rangeHit(0, 0); } }
  update(dt) {
    this.t += dt; const g = this.g, m = this.m, d = m.disc; if (this.over) return; this.time -= dt; if (this.time <= 0) { this.over = true; g.aiming = false; g.fx.hideGuides(); g.ui.rangeOver(this); return; }
    for (const r of this.rings) { if (r.mv) { r.x = r.x0 + Math.sin(this.t * .9 + r.ph) * r.mv; r.g.position.x = r.x; } r.pop = Math.max(0, r.pop - dt * 3); r.t.scale.setScalar(1 + r.pop * .35); }
    if (d.state === 'air') {
      if (!this.live) { this.live = true; this.throws++; this.last = { x: d.x, y: d.y, z: d.z }; } const L = this.last;
      for (let i = 0; i < 4; i++) { const r = this.rings[i], nx = this.p.x - r.x, nz = this.p.z - r.z, n = Math.hypot(nx, nz), a = ((L.x - r.x) * nx + (L.z - r.z) * nz) / n, b = ((d.x - r.x) * nx + (d.z - r.z) * nz) / n; if (a > 0 && b <= 0) { const t = a / (a - b), hx = lerp(L.x, d.x, t) - r.x, hy = lerp(L.y, d.y, t) - r.y, hz = lerp(L.z, d.z, t) - r.z; if (Math.hypot(hx, hy, hz) < r.r) { this.combo++; this.hits++; const pts = r.pts * Math.min(5, this.combo); this.score += pts; this.live = false; this.wait = .3; g.fx.confetti(['#ffffff', '#ffc233', '#ff5a36'], r.x, r.z, 40); g.audio.sting(true); g.venue.cheer(.4, .3); g.ui.rangeHit(pts, this.combo); this.spawn(i); if (Math.random() < .4) this.placeWall(); d.throwInfo = d.throwInfo || {}; break; } } }
      const w = this.wall.position; if (this.live && Math.abs(d.x - w.x) < 2.6 && d.y < 3.4 && (L.z - w.z) * (d.z - w.z) <= 0) { d.vz *= -.25; d.vx *= .3; d.z = w.z - .3; d.path = null; g.audio.block(); this.miss(); this.wait = .5; }
      this.last = { x: d.x, y: d.y, z: d.z }; if (Math.abs(d.x) > FIELD.halfW + 7 || d.z > FIELD.halfL + 8) this.miss();
    }
    if (!this.live && d.state !== 'held') { this.wait -= dt; if (this.wait <= 0) this.reset(); }
    // Guides
    const f = g.fx; f.hideGuides(); f.mark(f.ctl, this.p.x, this.p.z, .78, '#ffffff', .9, 1); if (g.aiming && g.path) { f.setArc(g.path, g.sol.time, '#ffffff', g.dir.cam); f.mark(f.reticle, g.shot.x, g.shot.z, .8, '#ffffff', .95); } g.ui.rangeHud(this);
  }
  dispose() { this.g.scene.remove(this.root); this.g.athletes.forEach(a => (a.group.visible = true)); }
}
