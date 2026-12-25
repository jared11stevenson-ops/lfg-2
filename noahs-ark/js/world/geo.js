// Tiny mesh kit: merges coloured primitives into one buffer, so a whole camp is a single draw call.
import * as THREE from '../../vendor/three.module.min.js';
const V = THREE.Vector3, v = new V(), n = new V(), M = new THREE.Matrix4(), NM = new THREE.Matrix3(), E = new THREE.Euler(), Q = new THREE.Quaternion(), C = new THREE.Color();
export class Geo {
  constructor() { this.p = []; this.n = []; this.c = []; this.u = []; this.i = []; }
  get verts() { return this.p.length / 3; }
  add(g, { at = [0, 0, 0], rot = [0, 0, 0], scale = [1, 1, 1], color = '#888', color2 = null, jitter = 0, uv = null, quat = null, warp = null } = {}) {
    if (typeof scale === 'number') scale = [scale, scale, scale];
    const P = g.attributes.position, N = g.attributes.normal, U = g.attributes.uv, base = this.verts;
    M.compose(new V(...at), quat || Q.setFromEuler(E.set(...rot)), new V(...scale)); NM.getNormalMatrix(M);
    const a = new THREE.Color(color), b = new THREE.Color(color2 || color); g.computeBoundingBox(); const y0 = g.boundingBox.min.y, y1 = g.boundingBox.max.y - y0 || 1;
    for (let i = 0; i < P.count; i++) {
      v.fromBufferAttribute(P, i); const h = (v.y - y0) / y1; if (warp) warp(v); v.applyMatrix4(M); n.fromBufferAttribute(N, i).applyMatrix3(NM).normalize();
      this.p.push(v.x, v.y, v.z); this.n.push(n.x, n.y, n.z); C.copy(a).lerp(b, h); if (jitter) { const j = 1 + (Math.random() - .5) * jitter; C.multiplyScalar(j); } this.c.push(C.r, C.g, C.b);
      if (uv) this.u.push(uv[0], uv[1]); else this.u.push(U ? U.getX(i) : 0, U ? U.getY(i) : 0);
    }
    if (g.index) for (let i = 0; i < g.index.count; i++) this.i.push(base + g.index.getX(i)); else for (let i = 0; i < P.count; i++) this.i.push(base + i);
    return this;
  }
  box(w, h, d, o) { return this.add(new THREE.BoxGeometry(w, h, d), o); }
  cyl(r1, r2, h, o, seg = 8) { return this.add(new THREE.CylinderGeometry(r1, r2, h, seg), o); }
  ball(r, o, d = 1) { const g = new THREE.IcosahedronGeometry(r, d); return this.add(g, o); }
  between(a, b, r1, r2, o = {}, seg = 6) { const A = new V(...a), B = new V(...b), d = B.clone().sub(A), L = d.length(); return this.add(new THREE.CylinderGeometry(r2, r1, L, seg, 1), { ...o, at: A.add(B).multiplyScalar(.5).toArray(), quat: new THREE.Quaternion().setFromUnitVectors(new V(0, 1, 0), d.normalize()) }); }
  tri(a, b, c, color) { const A = new V(...a), nn = new V(...b).sub(A).cross(new V(...c).sub(A)).normalize(), k = this.verts; C.set(color); for (const p of [a, b, c]) { this.p.push(...p); this.n.push(nn.x, nn.y, nn.z); this.c.push(C.r, C.g, C.b); this.u.push(0, 0); } this.i.push(k, k + 1, k + 2); return this; }
  quad(a, b, c, d, color) { return this.tri(a, b, c, color).tri(a, c, d, color); }
  done() { const g = new THREE.BufferGeometry(), f = (a, k) => new THREE.BufferAttribute(new Float32Array(a), k); g.setAttribute('position', f(this.p, 3)); g.setAttribute('normal', f(this.n, 3)); g.setAttribute('color', f(this.c, 3)); g.setAttribute('uv', f(this.u, 2)); g.setIndex(this.verts > 65535 ? new THREE.BufferAttribute(new Uint32Array(this.i), 1) : new THREE.BufferAttribute(new Uint16Array(this.i), 1)); g.computeBoundingSphere(); return g; }
}
