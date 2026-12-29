// Throwing range: 75 seconds, hoops at every distance, walls that make you curve it.
import * as THREE from 'three';
import { FIELD } from './sim/config.js';
import { dist2, lerp } from './util.js';
export class Range {
  constructor(game) {
    this.g = game; const m = this.m = game.m; this.root = new THREE.Group(); game.scene.add(this.root); this.time = 75; this.score = 0; this.combo = 0; this.hits = 0; this.throws = 0; this.over = false; this.wait = 0; this.live = false; this.t = 0; this.p = m.squads[0][0]; Object.assign(this.p, { x: 0, z: -30, face: 0 });
    m.players.forEach((p, i) => { if (p !== this.p) { p.x = 300 + i; p.z = 300; game.athletes[i].group.visible = false; } }); m.offense = 0; m.setPhase('live'); this.reset(); this.rings = []; this.mat = c => new THREE.MeshStandardMaterial({ color: c, emissive: c, emissiveIntensity: .55, roughness: .4 }); this.wall = this.banner(m.teams[0]); this.root.add(this.wall); this.placeWall(); for (let i = 0; i < 4; i++) this.spawn(i); this.last = { x: 0, y: 0, z: 0 }; game.behind();
  }
  /** The obstacle: printed cloth laced into a tube frame, with weighted feet. Same size as the hit box, 5 by 3.4. */
  banner(team) {
    const c = document.createElement('canvas'); c.width = 1024; c.height = 696; const g = c.getContext('2d'); g.fillStyle = team.primary; g.fillRect(0, 0, 1024, 696); g.save(); g.transform(1, 0, -.35, 1, 0, 0); g.fillStyle = team.accent; g.globalAlpha = .9; g.fillRect(900, 0, 60, 696); g.globalAlpha = .45; g.fillRect(990, 0, 26, 696); g.globalAlpha = .12; g.fillStyle = '#000'; for (let i = 0; i < 9; i++) g.fillRect(100 + i * 70, 0, 30, 696); g.restore();
    g.strokeStyle = '#fff'; g.lineWidth = 26; g.lineCap = 'round'; g.beginPath(); g.moveTo(250, 520); g.bezierCurveTo(60, 380, 120, 120, 420, 130); g.stroke(); g.beginPath(); g.moveTo(360, 70); g.lineTo(430, 130); g.lineTo(366, 196); g.stroke(); g.fillStyle = '#fff'; g.font = 'italic 900 118px Archivo, sans-serif'; g.fillText('BEND IT', 330, 400); g.font = 'italic 800 62px Archivo, sans-serif'; g.fillText('round or over', 338, 476);
    const map = new THREE.CanvasTexture(c); map.colorSpace = THREE.SRGBColorSpace; map.anisotropy = 8; const cloth = new THREE.PlaneGeometry(4.72, 3.0, 40, 26), P = cloth.attributes.position; for (let i = 0; i < P.count; i++) { const x = P.getX(i) / 2.36, y = P.getY(i) / 1.5, pull = 1 - Math.max(Math.abs(x), Math.abs(y)) ** 6; P.setZ(i, pull * (.05 * Math.sin(x * 5 + y * 2.2) + .035 * Math.sin(y * 7 - x * 3)) - .02); } cloth.computeVertexNormals();
    const out = new THREE.Group(), steel = new THREE.MeshStandardMaterial({ color: '#dfe4e8', metalness: .7, roughness: .32 }), rub = new THREE.MeshStandardMaterial({ color: '#1a1d20', roughness: .85 }), rod = (l, x, y, z, rx, rz, m = steel, r = .05) => { const q = new THREE.Mesh(new THREE.CylinderGeometry(r, r, l, 14), m); q.position.set(x, y, z); q.rotation.set(rx, 0, rz); out.add(q); };
    out.add(new THREE.Mesh(cloth, new THREE.MeshStandardMaterial({ map, roughness: .82, side: THREE.DoubleSide }))); for (const s of [-1, 1]) { rod(3.4, s * 2.45, 0, 0, 0, 0); rod(4.9, 0, s * 1.62, 0, 0, Math.PI / 2); rod(1.7, s * 2.45, -1.64, 0, Math.PI / 2, 0); rod(1.35, s * 2.45, -1.12, -.42, .72, 0, steel, .03); for (const z of [-.62, .62]) rod(.5, s * 2.2, -1.6, z, 0, Math.PI / 2, rub, .11); }
    for (let i = 0; i < 9; i++) for (const s of [-1, 1]) rod(.14, -2.2 + i * .55, s * 1.56, 0, .5, 0, rub, .012);
    out.rotation.y = Math.PI; out.traverse(o => (o.castShadow = o.receiveShadow = true)); return out;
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
