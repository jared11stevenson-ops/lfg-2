// Disc, trail, aim guides, player markers, particles, rain.
import * as THREE from 'three';
import { keyed } from './light.js';
import { clamp, lerp, sat } from '../util.js';

export class Fx {
  constructor(scene) {
    this.scene = scene; this.time = { value: 0 };
    this.makeDisc(); this.makeTrail(); this.makeArc(); this.makeMarkers(); this.makeParticles(); this.makeRain();
  }
  // ---------------------------------------------------------------- disc
  makeDisc() {
    const k = [[0, .0172], [.030, .0172], [.060, .0170], [.082, .0165], [.100, .0154], [.1135, .0134], [.1235, .0098], [.1305, .0044], [.1348, -.0020], [.1366, -.0080], [.1352, -.0122], [.1315, -.0140], [.1278, -.0126], [.1262, -.0080], [.1254, -.0010], [.1215, .0050], [.110, .0092], [.090, .0118], [.060, .0130], [0, .0132]].map(a => new THREE.Vector3(a[0], a[1], 0)), n = 72, curve = new THREE.CatmullRomCurve3(k, false, 'centripetal'); // moulded profile, with the raised flight rings on the shoulder
    const p = Array.from({ length: n + 1 }, (_, i) => { const q = curve.getPoint(i / n), x = Math.max(0, q.x), top = q.y > .004 && i < n * .5; return new THREE.Vector2(x, q.y + (top && x > .088 && x < .122 ? .00045 * Math.max(0, Math.sin((x - .088) / .034 * Math.PI * 12)) : 0)); }); const g = new THREE.LatheGeometry(p, 128); const c = this.dc = document.createElement('canvas'); c.width = c.height = 512; this.discTex = new THREE.CanvasTexture(c); this.discTex.colorSpace = THREE.SRGBColorSpace; this.discTex.anisotropy = 8;
    const m = this.discMat = new THREE.MeshPhysicalMaterial({ color: '#fff', roughness: .38, clearcoat: .5, clearcoatRoughness: .3, emissive: '#fff', emissiveIntensity: .10 });
    m.defines = { ...m.defines, RIM_K: '1.' }; m.onBeforeCompile = s => { keyed(s); s.uniforms.uTop = { value: this.discTex }; s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vL;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvL = position;'); s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec3 vL; uniform sampler2D uTop;').replace('#include <color_fragment>', '#include <color_fragment>\ndiffuseColor.rgb = texture2D(uTop, vL.xz / .28 + .5).rgb; if (vL.y < .0) diffuseColor.rgb *= .85;'); };
    this.disc = new THREE.Mesh(g, m); this.disc.castShadow = true; this.disc.scale.setScalar(1.22); this.scene.add(this.disc); this.spinA = 0;
  }
  paintDisc(a, b) {
    const g = this.dc.getContext('2d'); g.fillStyle = '#fbfbf8'; g.fillRect(0, 0, 512, 512); g.save(); g.translate(256, 256); g.strokeStyle = a; g.lineWidth = 20; g.beginPath(); g.arc(0, 0, 198, 0, 7); g.stroke(); g.lineWidth = 6; g.strokeStyle = b; g.beginPath(); g.arc(0, 0, 176, 0, 7); g.stroke();
    g.fillStyle = a; for (let i = 0; i < 3; i++) { g.rotate(Math.PI * 2 / 3); g.beginPath(); g.moveTo(30, -26); g.quadraticCurveTo(120, -80, 160, 8); g.quadraticCurveTo(100, -20, 40, 26); g.fill(); } g.restore(); this.discTex.needsUpdate = true;
  }
  poseDisc(pos, n, spin, big = 1) { this.disc.scale.setScalar(1.22 * big); this.disc.position.copy(pos); _q.setFromUnitVectors(_up, n); this.disc.quaternion.copy(_q).multiply(_q2.setFromAxisAngle(_up, spin)); }

  // ---------------------------------------------------------------- ribbons
  ribbon(n, mat) { const g = new THREE.BufferGeometry(), P = new Float32Array(n * 6), A = new Float32Array(n * 4), I = []; for (let i = 0; i < n; i++) { A[i * 4] = i / (n - 1); A[i * 4 + 1] = 0; A[i * 4 + 2] = i / (n - 1); A[i * 4 + 3] = 1; if (i) { const a = i * 2; I.push(a - 2, a - 1, a, a - 1, a + 1, a); } } g.setAttribute('position', new THREE.BufferAttribute(P, 3)); g.setAttribute('uv', new THREE.BufferAttribute(A, 2)); g.setIndex(I); const m = new THREE.Mesh(g, mat); m.frustumCulled = false; m.renderOrder = 5; this.scene.add(m); return m; }
  makeTrail() {
    this.trailN = 36; this.trailU = { col: { value: new THREE.Color('#fff') }, op: { value: 0 } };
    this.trail = this.ribbon(this.trailN, new THREE.ShaderMaterial({ uniforms: this.trailU, transparent: true, depthWrite: false, side: THREE.DoubleSide, vertexShader: V, fragmentShader: 'varying vec2 vU; uniform vec3 col; uniform float op; void main(){ float e = smoothstep(0., .25, vU.y) * smoothstep(1., .75, vU.y); float rim = smoothstep(.30, .0, vU.y) + smoothstep(.7, 1., vU.y); float a = pow(vU.x, 2.2) * op * (.30 * e + .55 * rim * e) * smoothstep(6., 15., 1. / gl_FragCoord.w); gl_FragColor = vec4(mix(col, vec3(1.), .5 * vU.x) * 1.4, a); }' }));
    this.tp = []; 
  }
  resetTrail() { this.tp.length = 0; }
  updateTrail(d, active, dt) {
    if (active) { const vx = d.vx, vz = d.vz, l = Math.hypot(vx, vz) || 1; let rx = -vz / l, rz = vx / l, ry = -(d.nx * rx + d.nz * rz) / Math.max(.25, Math.abs(d.ny)) * Math.sign(d.ny || 1); const k = .15 / Math.hypot(rx, ry, rz); this.tp.push([d.x, d.y, d.z, rx * k, ry * k, rz * k]); if (this.tp.length > this.trailN) this.tp.shift(); { const want = .85 * Math.min(1, Math.max(0, l - 4) / 8); this.trailU.op.value += Math.sign(want - this.trailU.op.value) * Math.min(Math.abs(want - this.trailU.op.value), dt * 6); } }
    else { this.trailU.op.value = Math.max(0, this.trailU.op.value - dt * 6.); if (this.trailU.op.value === 0) this.tp.length = 0; }
    this.trail.visible = this.tp.length > 2; if (!this.trail.visible) return;
    const P = this.trail.geometry.attributes.position, n = this.trailN; for (let i = 0; i < n; i++) { const t = this.tp[Math.max(0, this.tp.length - n + i)]; P.setXYZ(i * 2, t[0] - t[3], t[1] - t[4], t[2] - t[5]); P.setXYZ(i * 2 + 1, t[0] + t[3], t[1] + t[4], t[2] + t[5]); } P.needsUpdate = true;
  }
  makeArc() {
    this.arcN = 64; this.arcU = { col: { value: new THREE.Color('#fff') }, op: { value: 0 }, uTime: this.time };
    this.arc = this.ribbon(this.arcN, new THREE.ShaderMaterial({ uniforms: this.arcU, transparent: true, depthWrite: false, depthTest: true, side: THREE.DoubleSide, vertexShader: V, fragmentShader: 'varying vec2 vU; uniform vec3 col; uniform float op, uTime; void main(){ float d = smoothstep(.0, .18, vU.y) * smoothstep(1., .82, vU.y); float dash = .55 + .45 * smoothstep(.35, .55, abs(fract(vU.x * 14. - uTime * 2.2) - .5) * 2.); gl_FragColor = vec4(col * 1.7, op * d * dash * smoothstep(0., .06, vU.x)); }' })); this.arc.visible = false;
  }
  /** Draw the predicted flight, `upto` seconds long. */
  setArc(path, upto, color, cam) {
    if (!path) { this.arc.visible = false; return; } this.arc.visible = true; this.arcU.op.value = .92; this.arcU.col.value.set(color); const P = this.arc.geometry.attributes.position, n = this.arcN, k = Math.min(path.length - 1, upto * 30);
    for (let i = 0; i < n; i++) { const f = i / (n - 1) * k, a = Math.floor(f), b = Math.min(path.length - 1, a + 1), t = f - a, p = path[a], q = path[b]; _a.set(lerp(p.x, q.x, t), lerp(p.y, q.y, t), lerp(p.z, q.z, t)); const o = path[Math.max(0, a - 1)]; _b.set(q.x - o.x, q.y - o.y, q.z - o.z); _c.copy(cam.position).sub(_a); const w = clamp(_c.length() * .0034, .03, .16); _b.cross(_c).normalize().multiplyScalar(w); P.setXYZ(i * 2, _a.x - _b.x, _a.y - _b.y, _a.z - _b.z); P.setXYZ(i * 2 + 1, _a.x + _b.x, _a.y + _b.y, _a.z + _b.z); } P.needsUpdate = true;
  }

  // ---------------------------------------------------------------- ground markers
  makeMarkers() {
    const g = new THREE.PlaneGeometry(2, 2).rotateX(-Math.PI / 2); this.marks = []; const mk = kind => { const u = { col: { value: new THREE.Color('#fff') }, op: { value: 1 }, k: { value: 0 }, uTime: this.time, kind: { value: kind } }; const m = new THREE.Mesh(g, new THREE.ShaderMaterial({ uniforms: u, transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -4, polygonOffsetUnits: -4, vertexShader: V, fragmentShader: `varying vec2 vU; uniform vec3 col; uniform float op, k, uTime, kind; 
        void main(){ vec2 p = vU * 2. - 1.; float r = length(p), a = atan(p.y, p.x), w = fwidth(r) * 1.2, A = 0.;
          if (kind < .5) { A = smoothstep(.75 - w, .75, r) * smoothstep(.86 + w, .86, r); A = max(A, smoothstep(.75, .3, r) * .08); float tip = smoothstep(.12, .10, abs(p.x) * 1.0 + (p.y + .88) * -.9) * step(p.y, -.80) * step(-1., p.y); A = max(A, tip); A *= mix(.35, 1., step(a / 6.28318 + .5, k)); }
          else if (kind < 1.5) { float s = step(.32, abs(fract(a / 6.28318 * 4. + uTime * .35) - .5) * 2.); A = smoothstep(.86 - w, .86, r) * smoothstep(.98 + w, .98, r) * s; A = max(A, smoothstep(.09 + w, .09, r)); A = max(A, .13 * smoothstep(1., .3, r)); }
          else { A = smoothstep(.78 - w, .78, r) * smoothstep(.94 + w, .94, r) * .95 + .16 * smoothstep(.94, .1, r); }
          gl_FragColor = vec4(col * 1.35, A * op); }` })); m.renderOrder = 4; m.visible = false; this.scene.add(m); return m; };
    this.ctl = mk(0); this.reticle = mk(1); this.land = mk(1); this.ctl2 = mk(0); this.ring = mk(2); this.open = Array.from({ length: 7 }, () => mk(2));
  }
  mark(m, x, z, r, color, op = 1, k = 1) { m.visible = op > .01; m.position.set(x, .035, z); m.scale.setScalar(r); m.material.uniforms.col.value.set(color); m.material.uniforms.op.value = op; m.material.uniforms.k.value = k; }

  // ---------------------------------------------------------------- particles
  makeParticles() {
    const n = this.pn = 900, g = new THREE.BufferGeometry(); this.pp = new Float32Array(n * 3); this.pc = new Float32Array(n * 4); this.ps = new Float32Array(n); this.parts = Array.from({ length: n }, () => ({ life: 0 })); this.pi = 0;
    g.setAttribute('position', new THREE.BufferAttribute(this.pp, 3)); g.setAttribute('col', new THREE.BufferAttribute(this.pc, 4)); g.setAttribute('size', new THREE.BufferAttribute(this.ps, 1)); this.pU = { h: { value: 800 } };
    this.points = new THREE.Points(g, new THREE.ShaderMaterial({ uniforms: this.pU, transparent: true, depthWrite: false, vertexShader: 'attribute vec4 col; attribute float size; varying vec4 vC; uniform float h; void main(){ vC = col; vec4 p = modelViewMatrix * vec4(position, 1.); gl_Position = projectionMatrix * p; gl_PointSize = abs(size) * h / -p.z * smoothstep(.9, 3., -p.z); }', fragmentShader: 'varying vec4 vC; void main(){ vec2 p = gl_PointCoord * 2. - 1.; float a = smoothstep(1., .45, length(p)); if (vC.a > 1.) a = step(max(abs(p.x), abs(p.y)), .8); gl_FragColor = vec4(vC.rgb, min(vC.a, 1.) * a); }' }));
    this.points.frustumCulled = false; this.points.renderOrder = 6; this.scene.add(this.points);
  }
  emit(o) { const p = this.parts[this.pi = (this.pi + 1) % this.pn]; Object.assign(p, { life: 1, max: 1, g: 9, drag: .5, size: .05, r: 1, gg: 1, b: 1, a: .8, conf: false }, o); p.life = p.max; }
  turf(x, z, n, v = 2, dir = [0, 0]) { for (let i = 0; i < n; i++) { const a = Math.random() * 6.28, s = Math.random() * v, green = Math.random() < .6; this.emit({ x: x + Math.cos(a) * .12, y: .04, z: z + Math.sin(a) * .12, vx: Math.cos(a) * s * .6 + dir[0] * .35, vy: 1 + Math.random() * v * .9, vz: Math.sin(a) * s * .6 + dir[1] * .35, max: .35 + Math.random() * .4, size: .018 + Math.random() * .03, r: this.sand ? .52 : green ? .07 : .10, gg: this.sand ? .40 : green ? .17 : .07, b: this.sand ? .25 : .03, a: .95 }); } }
  dust(x, z, n, wet) { for (let i = 0; i < n; i++) this.emit({ x: x + (Math.random() - .5) * .8, y: .08, z: z + (Math.random() - .5) * .8, vx: (Math.random() - .5) * 1.6, vy: .4 + Math.random() * .9, vz: (Math.random() - .5) * 1.6, max: .5 + Math.random() * .5, size: wet ? .05 : .30 + Math.random() * .3, g: wet ? 6 : -.1, drag: 2.5, r: wet ? .7 : .42, gg: wet ? .76 : .42, b: wet ? .8 : .28, a: wet ? .5 : .10 }); }
  confetti(cols, cx = 0, cz = 0, n = 420) { for (let i = 0; i < n; i++) { const c = new THREE.Color(cols[i % cols.length]); this.emit({ x: cx + (Math.random() - .5) * 34, y: 9 + Math.random() * 9, z: cz + (Math.random() - .5) * 30, vx: (Math.random() - .5) * 2, vy: -Math.random(), vz: (Math.random() - .5) * 2, max: 5 + Math.random() * 4, size: .07 + Math.random() * .05, g: 1.1, drag: .9, r: c.r, gg: c.g, b: c.b, a: 2, conf: true }); } }
  makeRain() {
    const n = 2600, g = new THREE.InstancedBufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute([-.005, 0, 0, .005, 0, 0, .005, 1, 0, -.005, 1, 0], 3)); g.setIndex([0, 1, 2, 0, 2, 3]); const a = new Float32Array(n * 4); for (let i = 0; i < a.length; i++) a[i] = Math.random(); g.setAttribute('s', new THREE.InstancedBufferAttribute(a, 4));
    this.rainU = { uTime: this.time, wind: { value: new THREE.Vector2() } }; this.rain = new THREE.Mesh(g, new THREE.ShaderMaterial({ uniforms: this.rainU, transparent: true, depthWrite: false, side: THREE.DoubleSide, vertexShader: 'attribute vec4 s; uniform float uTime; uniform vec2 wind; varying float vA; void main(){ vec3 b = vec3(26., 14., 26.); vec3 v = vec3(wind.x * .8, -13. - s.w * 4., wind.y * .8); vec3 o = s.xyz * b + v * uTime; vec3 p = mod(o - cameraPosition + b * .5, b) - b * .5 + cameraPosition; vec3 side = normalize(cross(normalize(v), cameraPosition - p)); float ds = distance(p, cameraPosition); p += side * position.x * (.35 + ds * .07) - normalize(v) * position.y * .42; vA = .22 * smoothstep(13., 4., distance(p, cameraPosition)) * smoothstep(2.5, 7., ds); gl_Position = projectionMatrix * viewMatrix * vec4(p, 1.); }', fragmentShader: 'varying float vA; void main(){ gl_FragColor = vec4(.80, .87, .92, vA); }' })); this.rain.frustumCulled = false; this.rain.visible = false; this.scene.add(this.rain);
  }
  update(dt, h, wind) {
    this.time.value += dt; this.pU.h.value = h; if (wind) this.rainU.wind.value.set(wind.x, wind.z); let any = false;
    for (let i = 0; i < this.pn; i++) { const p = this.parts[i]; if (p.life <= 0) { this.ps[i] = 0; this.pc[i * 4 + 3] = 0; continue; } any = true; p.life -= dt; const k = Math.exp(-p.drag * dt); p.vx *= k; p.vz *= k; if (p.conf) { p.vy = lerp(p.vy, -1.5, dt * 2); p.vx += Math.sin(p.life * 6 + i) * dt * 5; } else p.vy -= p.g * dt; p.x += p.vx * dt; p.y += p.vy * dt; p.z += p.vz * dt; if (p.y < .02) { p.y = .02; p.vx *= .8; p.vz *= .8; p.vy = 0; }
      this.pp[i * 3] = p.x; this.pp[i * 3 + 1] = p.y; this.pp[i * 3 + 2] = p.z; const f = p.conf ? .55 + .45 * Math.abs(Math.sin(p.life * 9 + i)) : 1; this.pc[i * 4] = p.r * f; this.pc[i * 4 + 1] = p.gg * f; this.pc[i * 4 + 2] = p.b * f; this.pc[i * 4 + 3] = p.conf ? (p.life < .5 ? p.life * 2 : 2) : p.a * sat(p.life / p.max * 2); this.ps[i] = p.size * (p.conf ? .6 + .4 * Math.abs(Math.cos(p.life * 7 + i)) : 1); }
    this.points.visible = any; for (const k of ['position', 'col', 'size']) this.points.geometry.attributes[k].needsUpdate = any;
  }
  hideGuides() { this.ctl2.visible = this.ring.visible = this.ctl.visible = this.reticle.visible = this.land.visible = this.arc.visible = false; for (const o of this.open) o.visible = false; }
}
const V = 'varying vec2 vU; void main(){ vU = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.); }';
const _q = new THREE.Quaternion(), _q2 = new THREE.Quaternion(), _up = new THREE.Vector3(0, 1, 0), _a = new THREE.Vector3(), _b = new THREE.Vector3(), _c = new THREE.Vector3();
