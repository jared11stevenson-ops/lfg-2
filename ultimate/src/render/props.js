// Sideline props, unpacked once and drawn as instances.
import * as THREE from 'three';
import { PROPS, DATA } from '../../assets/props.js';
let raw; const geos = {}, mats = {};
const bytes = () => { if (raw) return raw; const s = atob(DATA); raw = new Uint8Array(s.length); for (let i = 0; i < s.length; i++) raw[i] = s.charCodeAt(i); return raw; };
export function propGeometry(n) {
  if (geos[n]) return geos[n]; const m = PROPS[n], b = bytes().buffer, g = geos[n] = new THREE.BufferGeometry(), q = new Uint16Array(b, m.p, m.n * 3), p = new Float32Array(m.n * 3), k = new Uint8Array(b, m.c, m.n * 3), c = new Float32Array(m.n * 3), t = new THREE.Color();
  for (let i = 0; i < p.length; i++) p[i] = m.lo[i % 3] + q[i] / 65535 * (m.hi[i % 3] - m.lo[i % 3]); for (let i = 0; i < m.n; i++) t.setRGB(k[i * 3] / 255, k[i * 3 + 1] / 255, k[i * 3 + 2] / 255, THREE.SRGBColorSpace).toArray(c, i * 3);
  g.setAttribute('position', new THREE.BufferAttribute(p, 3)); g.setAttribute('normal', new THREE.BufferAttribute(new Int8Array(b, m.q, m.n * 3), 3, true)); g.setAttribute('color', new THREE.BufferAttribute(c, 3)); g.setIndex(new THREE.BufferAttribute(new Uint16Array(b, m.i, m.t), 1)); return g;
}
const M = new THREE.Matrix4(), Q = new THREE.Quaternion(), UP = new THREE.Vector3(0, 1, 0);
/** list: [x, z, turn, scale?, tint?, y?] */
export function prop(g, name, list, shadow = true) {
  const mat = mats[name] ??= new THREE.MeshStandardMaterial({ vertexColors: true, roughness: name === 'trophy' ? .22 : .72, metalness: name === 'trophy' ? .95 : 0 }), m = new THREE.InstancedMesh(propGeometry(name), mat, list.length), c = new THREE.Color();
  list.forEach((a, i) => { m.setMatrixAt(i, M.compose(new THREE.Vector3(a[0], a[5] || 0, a[1]), Q.setFromAxisAngle(UP, a[2]), new THREE.Vector3().setScalar(a[3] || 1))); m.setColorAt(i, c.set(a[4] || '#fff')); }); m.castShadow = shadow; m.receiveShadow = true; g.add(m); return m;
}
