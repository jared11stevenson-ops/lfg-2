// All creatures and people. Each kind is a pack from tools/pipeline: a sculpted mesh at three levels of detail, one texture set and its clips.
// The CPU blends clips into bone matrices for what is in view; one float texture carries them all; instances are skinned in the vertex shader.
import * as THREE from '../../vendor/three.module.min.js';
import { G, patch } from './atmos.js';
import { SP } from '../sim/data.js';
import { toolGeo } from './handtools.js';

export const FOLK = ['noah', 'wife', 'lamech', 'japheth', 'shem', 'ham', 'japhethw', 'shemw', 'hamw', 'jabal', 'tubal', 'jubal', 'raider', 'giant'];
const TW = 1024, TH = 20, MAXB = 40, SLOT = MAXB * 3, PER = Math.floor(TW / SLOT), TAU = Math.PI * 2, clamp = (v, a = 0, b = 1) => Math.max(a, Math.min(b, v));
const bones = new Float32Array(TW * TH * 4), boneTex = new THREE.DataTexture(bones, TW, TH, THREE.RGBAFormat, THREE.FloatType); boneTex.needsUpdate = true;
const U = { uBones: { value: boneTex } };
const PARS = /* glsl */`
uniform highp sampler2D uBones; uniform vec3 uLo; uniform float uE; attribute vec4 aJ,aW; attribute float aG; attribute vec3 iS;
mat4 bone(float j){ int k=int(iS.x+j*3.+.5); ivec2 c=ivec2(k%${TW},k/${TW}); vec4 a=texelFetch(uBones,c,0),b=texelFetch(uBones,c+ivec2(1,0),0),d=texelFetch(uBones,c+ivec2(2,0),0); return mat4(a.x,b.x,d.x,0.,a.y,b.y,d.y,0.,a.z,b.z,d.z,0.,a.w,b.w,d.w,1.); }
mat4 skinM(){ return bone(aJ.x)*aW.x+bone(aJ.y)*aW.y+bone(aJ.z)*aW.z+bone(aJ.w)*aW.w; }
vec3 rest(){ return position*uE+uLo; }
bool gone(){ return (aG>.5&&aG<1.5&&iS.y<.5)||(aG>1.5&&iS.z<.5); }`;
const NORM = 'vec3 on=vec3(normal.xy,1.-abs(normal.x)-abs(normal.y)); if(on.z<0.) on.xy=(1.-abs(on.yx))*vec2(on.x>=0.?1.:-1.,on.y>=0.?1.:-1.); mat4 SM=skinM(); objectNormal=normalize(mat3(SM)*on);';
const POS = 'transformed=gone()?vec3(0.,-60.,0.):(SM*vec4(rest(),1.)).xyz;';
function depthMat(u) { const m = new THREE.MeshDepthMaterial({ depthPacking: THREE.RGBADepthPacking }); m.onBeforeCompile = sh => { Object.assign(sh.uniforms, U, u); sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\n' + PARS).replace('#include <begin_vertex>', '#include <begin_vertex>\nmat4 SM=skinM();' + POS); }; m.customProgramCacheKey = () => 'beastdepth'; return m; }
function skinned(q, o, u, hair) {
  const M = q ? THREE.MeshStandardMaterial : THREE.MeshLambertMaterial, m = patch(new M({ ...o, ...(q ? { roughness: hair ? .92 : .84, metalness: 0 } : {}) }), {
    uniforms: { ...U, ...u }, vPars: PARS + 'attribute vec3 aC; varying vec3 vC; varying float vS;', vNorm: NORM, vPos: POS + ' vC=pow(aC,vec3(2.2)); vS=iS.y;',
    fPars: 'varying vec3 vC; varying float vS; uniform vec3 uTint;', fCol: 'diffuseColor.rgb*=vC*mix(uTint,vec3(1.),vS);' });
  const base = m.onBeforeCompile; m.onBeforeCompile = (sh, r) => { base(sh, r); if (hair) sh.fragmentShader = sh.fragmentShader.replace('#include <normal_fragment_begin>', THREE.ShaderChunk.normal_fragment_begin.replace('normal *= faceDirection;', '')); }; m.customProgramCacheKey = () => 'beast' + (hair ? 'h' : 'b') + q; return m;
}
const D = new THREE.Object3D(), sph = new THREE.Sphere(), fr = new THREE.Frustum(), pm = new THREE.Matrix4(), HM = new THREE.Matrix4(), TM = new THREE.Matrix4();
// scratch pose: quaternions per bone, root offset; then world rotation and position
const Q = new Float32Array(MAXB * 4), W = new Float32Array(MAXB * 4), X = new Float32Array(MAXB * 3), T0 = [0, 0, 0];
const mulInto = (o, i, ax, ay, az, aw, bx, by, bz, bw) => { o[i] = aw * bx + ax * bw + ay * bz - az * by; o[i + 1] = aw * by - ax * bz + ay * bw + az * bx; o[i + 2] = aw * bz + ax * by - ay * bx + az * bw; o[i + 3] = aw * bw - ax * bx - ay * by - az * bz; };
function addClip(K, name, u, w) { // u: 0..1 through the loop
  const c = K.clips[name] || K.clips.idle; if (w < .002) return; const f = (u - Math.floor(u)) * c.f, a = Math.floor(f) % c.f, b = (a + 1) % c.f, k = f - Math.floor(f), n = K.nb * 4, q = c.q, A = a * n, B = b * n, wa = w * (1 - k) / 32767, wb = w * k / 32767;
  for (let i = 0; i < n; i += 4) { const x = q[A + i] * wa + q[B + i] * wb, y = q[A + i + 1] * wa + q[B + i + 1] * wb, z = q[A + i + 2] * wa + q[B + i + 2] * wb, v = q[A + i + 3] * wa + q[B + i + 3] * wb, s = Q[i] * x + Q[i + 1] * y + Q[i + 2] * z + Q[i + 3] * v < 0 ? -1 : 1; Q[i] += x * s; Q[i + 1] += y * s; Q[i + 2] += z * s; Q[i + 3] += v * s; }
  for (let i = 0; i < 3; i++) T0[i] += w * (c.t[a * 3 + i] * (1 - k) + c.t[b * 3 + i] * k);
}
function lean(i, a) { if (i === undefined) return; const s = Math.sin(a / 2), c = Math.cos(a / 2), j = i * 4; mulInto(Q, j, s, 0, 0, c, Q[j], Q[j + 1], Q[j + 2], Q[j + 3]); } // turn a joint about the left-right axis
function toward(i, x, y, z, w, k) { if (i === undefined) return; const j = i * 4, s = Q[j] * x + Q[j + 1] * y + Q[j + 2] * z + Q[j + 3] * w < 0 ? -1 : 1; Q[j] += (x * s - Q[j]) * k; Q[j + 1] += (y * s - Q[j + 1]) * k; Q[j + 2] += (z * s - Q[j + 2]) * k; Q[j + 3] += (w * s - Q[j + 3]) * k; }

export class Creatures {
  constructor(scene, q) { this.scene = scene; this.K = {}; this.q = q; this.far = [55, 75, 105][q]; this.near = [8, 13, 20][q]; this.list = []; this.tick = 0; this.tools = {}; const mat = new THREE.MeshLambertMaterial({ vertexColors: true }); for (const k of [1, 2, 3, 5, 6]) { const m = this.tools[k] = new THREE.InstancedMesh(toolGeo(k), mat, 24); m.count = 0; m.frustumCulled = false; m.castShadow = true; scene.add(m); } }
  // the index gives every kind's size and pace, so the game can start with Noah alone; the rest arrive while it is played
  async load(progress = () => {}) {
    const I = await this.get('index.json').then(r => r.json()); for (const id in I) { const m = I[id], box = new THREE.Box3(new THREE.Vector3(...m.lo), new THREE.Vector3(...m.hi)); this.K[id] = { id, L: null, H: null, kind: FOLK.includes(id) ? 1 : SP[id]?.bird ? 2 : 0, leg: m.leg, walk: m.walk, run: m.run, box, h: box.max.y, r: box.getSize(new THREE.Vector3()).length() / 2, n: [0, 0, 0], state: 0, seen: 0 }; }
    progress(.3); await this.wake(this.K.noah); progress(1);
  }
  async get(f) { for (let k = 0; ; k++) try { const r = await fetch('models/pack/' + f); if (!r.ok) throw new Error(r.status); return r; } catch (e) { if (k > 3) throw new Error('Could not load ' + f); await new Promise(r => setTimeout(r, 500 * 2 ** k)); } }
  mesh(K) { return K.job ||= this.get(K.id + '.bin').then(r => r.arrayBuffer()).then(b => this.unpack(K.id, b)).catch(e => { K.job = null; K.state = 0; K.late = this.tick + 600; throw e; }); }
  async fill() { const L = [...FOLK, ...Object.keys(SP), 'lioness'].map(k => this.K[k]), one = async () => { while (L.length) await this.mesh(L.shift()).catch(() => {}); }; await Promise.all([one(), one()]); } // everything else, two at a time, in the background
  unpack(id, buf) {
    const n = new DataView(buf).getUint32(0, true), J = JSON.parse(new TextDecoder().decode(new Uint8Array(buf, 4, n))), o = 4 + n, V = (C, [a, l]) => new C(buf, o + a, l / C.BYTES_PER_ELEMENT), folk = FOLK.includes(id), cap = folk ? 14 : 26, u = { uLo: { value: new THREE.Vector3(...J.lo) }, uE: { value: J.e }, uTint: { value: new THREE.Vector3(...(J.meta.ftint || [1, 1, 1])) } };
    const geo = p => { const g = new THREE.BufferGeometry(), at = (k, a, s, nrm) => g.setAttribute(k, new THREE.BufferAttribute(a, s, nrm)), P = V(Uint16Array, p.pos), F = new Uint8Array(p.n); for (let i = 0; i < p.n; i++) F[i] = P[i * 4 + 3]; at('position', P, 4, true); at('aG', F, 1); at('normal', V(Int8Array, p.nrm), 4, true); at('uv', V(Uint16Array, p.uv), 2, true); at('aJ', V(Uint8Array, p.jnt), 4); at('aW', V(Uint8Array, p.wgt), 4, true); at('aC', p.col ? V(Uint8Array, p.col) : new Uint8Array(p.n * 4).fill(255), 4, true); g.setIndex(new THREE.BufferAttribute(V(p.n < 65536 ? Uint16Array : Uint32Array, p.idx), 1)); const s = new THREE.InstancedBufferAttribute(new Float32Array(cap * 3), 3); s.setUsage(THREE.DynamicDrawUsage); g.setAttribute('iS', s); g.boundingSphere = new THREE.Sphere(new THREE.Vector3(), 1e4); return g; };
    const T = srgb => { const t = new THREE.Texture(); if (srgb) t.colorSpace = THREE.SRGBColorSpace; t.flipY = false; t.anisotropy = 4; return t; }, map = T(1), nm = T(0), sheet = J.sheet ? T(1) : (this.sheet ||= T(1));
    const body = skinned(this.q, { map, normalMap: nm, side: folk || J.meta.ds ? THREE.DoubleSide : THREE.FrontSide }, u), hair = J.hair.length ? skinned(this.q, { map: sheet, alphaTest: .36, side: THREE.DoubleSide }, u, true) : null, dm = depthMat(u);
    const mk = (g, m, sh) => { const k = new THREE.InstancedMesh(g, m, cap); k.count = 0; k.visible = false; k.frustumCulled = false; k.castShadow = sh; k.receiveShadow = true; k.customDepthMaterial = dm; this.scene.add(k); return k; };
    const L = J.lods.map((p, i) => mk(geo(p), body, i < 2 || this.q > 0)), Hh = J.hair.map(p => mk(geo(p), hair, false));
    const clips = {}; for (const k in J.clips) { const c = J.clips[k]; clips[k] = { f: c.f, d: c.d, q: V(Int16Array, c.q), t: V(Float32Array, c.t) }; }
    const ix = Object.fromEntries(J.bones.map((b, i) => [b, i]));
    Object.assign(this.K[id], { L, H: Hh, cap, nb: J.bones.length, par: J.par, head: Float32Array.from(J.head.flat()), clips, ix, neck: J.bones.map((b, i) => /^neck/.test(b) ? i : -1).filter(i => i >= 0), tris: J.lods[0].i / 3, tex: [[map, V(Uint8Array, J.col)], [nm, V(Uint8Array, J.nm)], ...(hair ? [[sheet, J.sheet ? V(Uint8Array, J.sheet) : null]] : [])] });
  }
  make(id) { if (!this.K[id]) throw new Error('No model for ' + id); return this.K[id]; }
  // pictures are decoded when a kind comes near and dropped again when it has been away for a while
  async wake(K) {
    if (K.state) return K.wait; K.state = 1; return K.wait = (async () => { await this.mesh(K); const o = { premultiplyAlpha: 'none', colorSpaceConversion: 'none' }; await Promise.all(K.tex.map(async ([t, b]) => { if (!b && t.image) return; const bl = b ? new Blob([b], { type: 'image/webp' }) : await (this.hairSheet ||= fetch('models/pack/hair.webp').then(r => r.blob())); let im = await createImageBitmap(bl, o); if (b && !this.q) { const h = await createImageBitmap(im, { ...o, resizeWidth: im.width >> 1, resizeHeight: im.height >> 1, resizeQuality: 'medium' }); im.close(); im = h; } if (!b && t.image) return im.close(); t.image = im; t.needsUpdate = true; if (b) t.onUpdate = () => { im.close(); t.onUpdate = null; }; })); K.state = 2; })();
  }
  sleep(K) { K.state = 0; for (const [t, b] of K.tex) if (b) { t.dispose(); t.onUpdate = null; t.image = null; } }
  add(e) { if (e.body === 'lion' && !e.sex) e.body = 'lioness'; this.make(e.body); Object.assign(e, { ph: Math.random() * 6, gait: 0, head: 0, ry: e.ry ?? Math.random() * 6.28, y: 0, swing: 0, raise: 0, wing: 0, off: 0, tool: e.tool || 0, sex: e.sex || 0, s: e.s || 1, tilt: 0, roll: 0, seed: Math.random(), ...e }); this.list.push(e); return e; }
  remove(e) { const i = this.list.indexOf(e); if (i >= 0) this.list.splice(i, 1); }
  // gait 0 stands, 1 walks, 2 runs; the cycle advances by the ground covered, so feet do not slide
  stride(e, speed, dt) { const K = this.K[e.body], w = K.walk * e.s, turnover = 1.55 * Math.min(1.5, Math.sqrt(1 / Math.max(.2, K.leg * e.s))), tgt = speed < .05 ? 0 : speed < w * turnover ? 1 : 1 + clamp((speed - w * turnover) / (w * .7)); e.gait += (tgt - e.gait) * Math.min(1, dt * 9); const r = clamp(e.gait - 1), len = (K.walk * (1 - r) + K.run * r) * e.s; e.ph += TAU * Math.min(4.6, speed / len) * dt; }
  pose(K, e, t) { // blend this moment's clips and the few joints the game steers itself
    const n = K.nb; Q.fill(0, 0, n * 4); T0[0] = T0[1] = T0[2] = 0; const g = e.gait, mv = clamp(g), rn = clamp(g - 1), fl = K.clips.fly ? clamp(e.wing) : 0, gz = K.clips.graze ? clamp(e.head / .75) * (1 - mv) * (1 - fl) : 0, st = (1 - mv) * (1 - fl) - gz, u = e.ph / TAU, idle = K.clips.idle;
    addClip(K, 'idle', t / idle.d + e.seed, st); addClip(K, 'graze', t / 4 + e.seed, gz); addClip(K, 'walk', u, mv * (1 - rn) * (1 - fl)); addClip(K, 'run', u, rn * (1 - fl)); if (fl) addClip(K, 'fly', t / K.clips.fly.d + e.seed, fl);
    const ix = K.ix, hd = e.head * (gz ? 0 : 1); if (hd) { const N = K.neck; for (const b of N) lean(b, hd * .8 / N.length); lean(ix.head, hd * (K.kind === 1 ? .6 : .2)); }
    if (K.kind === 1) for (const [s, l] of [['R', Math.max(e.swing, e.raise * 2.65)], ['L', Math.max(e.swingL || 0, e.raise * 2.65)]]) if (l > .02) { const w = clamp(l * 1.6), a = -(l + .12) / 2, b = -(e.raise > .3 ? .16 : .55) / 2, y = (s === 'R' ? 1 : -1) * (e.raise > .3 ? -.10 : .16); toward(ix['arm' + s], Math.sin(a), 0, Math.sin(y), Math.cos(a), w); toward(ix['fore' + s], Math.sin(b), 0, 0, Math.cos(b), w); if (s === 'R' && e.swing > .02) lean(ix.spine, .16 * w); }
    const H = K.head, P = K.par; for (let i = 0; i < n; i++) {
      const j = i * 4, h = i * 3, l = 1 / Math.hypot(Q[j], Q[j + 1], Q[j + 2], Q[j + 3]); const x = Q[j] * l, y = Q[j + 1] * l, z = Q[j + 2] * l, w = Q[j + 3] * l, p = P[i];
      if (p < 0) { W[j] = x; W[j + 1] = y; W[j + 2] = z; W[j + 3] = w; X[h] = H[h] + T0[0]; X[h + 1] = H[h + 1] + T0[1]; X[h + 2] = H[h + 2] + T0[2]; }
      else { const k = p * 4, a = W[k], b = W[k + 1], c = W[k + 2], d = W[k + 3], m = p * 3, vx = H[h] - H[m], vy = H[h + 1] - H[m + 1], vz = H[h + 2] - H[m + 2], tx = 2 * (b * vz - c * vy), ty = 2 * (c * vx - a * vz), tz = 2 * (a * vy - b * vx); mulInto(W, j, a, b, c, d, x, y, z, w); X[h] = X[m] + vx + d * tx + b * tz - c * ty; X[h + 1] = X[m + 1] + vy + d * ty + c * tx - a * tz; X[h + 2] = X[m + 2] + vz + d * tz + a * ty - b * tx; }
    }
  }
  write(K, slot) { // three rows of a matrix per bone
    const H = K.head; let o = (Math.floor(slot / PER) * TW + (slot % PER) * SLOT) * 4; const base = o / 4; for (let i = 0; i < K.nb; i++, o += 12) {
      const j = i * 4, h = i * 3, x = W[j], y = W[j + 1], z = W[j + 2], w = W[j + 3], xx = x * x, yy = y * y, zz = z * z, a = 1 - 2 * (yy + zz), b = 2 * (x * y - z * w), c = 2 * (x * z + y * w), d = 2 * (x * y + z * w), e = 1 - 2 * (xx + zz), f = 2 * (y * z - x * w), g = 2 * (x * z - y * w), p = 2 * (y * z + x * w), q = 1 - 2 * (xx + yy), hx = H[h], hy = H[h + 1], hz = H[h + 2];
      bones[o] = a; bones[o + 1] = b; bones[o + 2] = c; bones[o + 3] = X[h] - a * hx - b * hy - c * hz; bones[o + 4] = d; bones[o + 5] = e; bones[o + 6] = f; bones[o + 7] = X[h + 1] - d * hx - e * hy - f * hz; bones[o + 8] = g; bones[o + 9] = p; bones[o + 10] = q; bones[o + 11] = X[h + 2] - g * hx - p * hy - q * hz;
    }
    return base;
  }
  hold(K, e) { // the tool sits in the right palm; a staff stays upright until it is swung
    const m = this.tools[e.tool]; if (!m || m.count >= 24) return; const i = K.ix.handR, f = K.ix.foreR, j = i * 4, h = i * 3, px = K.head[h] - K.head[f * 3], py = K.head[h + 1] - K.head[f * 3 + 1], pz = K.head[h + 2] - K.head[f * 3 + 2], l = .075 / Math.hypot(px, py, pz); HM.makeRotationFromQuaternion(D.quaternion.set(W[j], W[j + 1], W[j + 2], W[j + 3])); const v = sph.center.set(px * l, py * l, pz * l).applyMatrix4(HM); const X0 = X[h] + v.x, Y0 = X[h + 1] + v.y, Z0 = X[h + 2] + v.z + .02;
    if (e.tool === 1 && e.swing < .1) HM.makeRotationX(.06 + .10 * clamp(e.gait) * Math.sin(e.ph)); HM.setPosition(X0, Y0, Z0); m.setMatrixAt(m.count++, TM.multiplyMatrices(e._m, HM)); m.instanceMatrix.needsUpdate = true;
  }
  update(cam) {
    fr.setFromProjectionMatrix(pm.multiplyMatrices(cam.projectionMatrix, cam.matrixWorldInverse)); const c = cam.position, t = G.uTime.value; let slot = 0; this.tick++;
    for (const k in this.K) this.K[k].n.fill(0); for (const k in this.tools) this.tools[k].count = 0;
    for (const e of this.list) {
      if (e.hide) continue; const K = this.K[e.body], d2 = (e.x - c.x) ** 2 + (e.z - c.z) ** 2, big = Math.max(1, K.r * .8) * (K.kind === 1 ? 1.35 : 1), F = this.far * this.far * big * big; if (d2 > F * 1.4) continue; K.seen = t; if (K.state < 2) { if (!(K.late > this.tick)) this.wake(K).catch(() => {}); continue; } if (d2 > F || slot >= PER * TH) continue;
      const R = K.r * e.s; sph.center.set(e.x, e.y + e.off + R * .6, e.z); sph.radius = R * 1.5; if (!fr.intersectsSphere(sph) && d2 > 260) continue;
      const N = this.near * big, l = d2 < N * N ? 0 : d2 < N * N * 9 ? 1 : 2, i = K.n[l]; if (i >= K.cap) continue; K.n[l]++;
      this.pose(K, e, t); const base = this.write(K, slot++); D.position.set(e.x, e.y + e.off, e.z); D.rotation.set(e.tilt, e.ry, e.roll, 'YXZ'); D.scale.setScalar(e.s); D.updateMatrix(); e._m = (e._m || new THREE.Matrix4()).copy(D.matrix);
      for (const m of [K.L[l], K.H[l]]) if (m) { m.setMatrixAt(i, e._m); m.geometry.attributes.iS.setXYZ(i, base, e.sex, e.wing > .3 ? 1 : 0); } if (K.kind === 1 && e.tool && l < 2) this.hold(K, e);
    }
    for (const k in this.K) { const K = this.K[k]; if (K.L) for (let l = 0; l < 3; l++) for (const m of [K.L[l], K.H[l]]) if (m) { const n = K.n[l]; m.count = n; m.visible = n > 0; if (n) { m.instanceMatrix.needsUpdate = true; m.geometry.attributes.iS.needsUpdate = true; } } if (this.tick % 120 === 0 && K.state === 2 && t - K.seen > 25) this.sleep(K); }
    for (const k in this.tools) this.tools[k].visible = this.tools[k].count > 0; if (slot) boneTex.needsUpdate = true;
  }
  async still(id, e = {}) { // one posed animal for a portrait; returns its meshes
    const K = this.make(id); await this.wake(K); const o = { gait: 0, head: 0, wing: 0, swing: 0, raise: 0, sex: 1, ph: 0, seed: .02, ...e }; this.pose(K, o, 0); const base = this.write(K, 0); boneTex.needsUpdate = true; const M = [K.L[0], K.H[0]].filter(Boolean); TM.identity(); for (const m of M) { m.setMatrixAt(0, TM); m.geometry.attributes.iS.setXYZ(0, base, o.sex, o.wing > .3 ? 1 : 0); m.instanceMatrix.needsUpdate = m.geometry.attributes.iS.needsUpdate = true; m.count = 1; m.visible = true; } return { K, M };
  }
}
