// The other places people play: a beach, a city park and a college field.
// Each set is a group built the first time it is needed; `v` is the Venue that owns it.
import * as THREE from 'three';
import { lerp, makeRng } from '../util.js';

export const VENUES = {
  stadium: { name: 'Stadium', surface: 'turf', scale: 1 },
  beach: { name: 'Beach', surface: 'sand', scale: .45 },
  park: { name: 'City park', surface: 'turf', scale: .4 },
  campus: { name: 'Campus', surface: 'turf', scale: .6 },
};
const C = c => new THREE.Color(c), std = (color, roughness = .8, o = {}) => new THREE.MeshStandardMaterial({ color, roughness, ...o });
const M = new THREE.Matrix4(), Q = new THREE.Quaternion(), E = new THREE.Euler(), P = new THREE.Vector3(), S = new THREE.Vector3();
const put = (mesh, i, x, y, z, sx, sy, sz, ry = 0, rx = 0, rz = 0) => { E.set(rx, ry, rz, 'YXZ'); mesh.setMatrixAt(i, M.compose(P.set(x, y, z), Q.setFromEuler(E), S.set(sx, sy, sz))); };
const inst = (g, geo, mat, list, shadow = false) => { const m = new THREE.InstancedMesh(geo, mat, list.length); list.forEach((a, i) => { put(m, i, ...a.slice(0, 9)); if (a.c) m.setColorAt(i, a.c); }); m.castShadow = shadow; m.receiveShadow = shadow; m.frustumCulled = false; g.add(m); return m; };
const box = new THREE.BoxGeometry(1, 1, 1);

/** Knots of people along both touchlines. */
function fans(r, n, x0 = 24.1, deep = 2.2, y = -.05) { const L = []; for (let i = 0; i < n; i++) { const s = r.chance(.5) ? 1 : -1, row = r(), z = (r() - .5) * 92, clump = Math.sin(z * .4 + s * 2) + Math.sin(z * .13); if (clump < -.5 && r.chance(.8)) continue; if (s < 0 && Math.abs(Math.abs(z) - 13) < 6) continue; L.push([s * (x0 + row * deep), y, z, Math.atan2(-s, 0) + r.range(-.4, .4), false, 1.55]); } return L; }
/** A free-standing scoreboard that shares the stadium screen's picture. */
function board(v, g, x, z, ry, w = 7) { const h = w * .406, m = new THREE.Mesh(new THREE.PlaneGeometry(w, h), v.scrMat), b = new THREE.Mesh(new THREE.BoxGeometry(w + .4, h + .4, .3), std('#23292d')); const q = new THREE.Group(); m.position.z = .17; q.add(m, b); for (const s of [-1, 1]) { const p = new THREE.Mesh(new THREE.CylinderGeometry(.1, .1, 3.2), std('#7f888c')); p.position.set(s * w * .36, -h / 2 - 1.5, 0); q.add(p); } q.position.set(x, 3 + h / 2, z); q.rotation.y = ry; g.add(q); }
/** Trees from [x, z, height, colour] rows. */
function grove(v, g, list, r) {
  const leaves = [], trunks = []; for (const [x, z, h, col] of list) { trunks.push([x, h * .25, z, h * .13, h * .6, h * .13]); const base = C(col).offsetHSL(r.range(-.035, .025), r.range(-.08, .06), r.range(-.06, .05)); for (let j = 0; j < 6; j++) { const s = h * r.range(.17, .30), a = [x + r.range(-.27, .27) * h, h * (.50 + j * .095), z + r.range(-.27, .27) * h, s, s * .86, s, r() * 6, r() * 6]; a.c = base; leaves.push(a); } }
  inst(g, v.leafGeo, v.leafMat, leaves); inst(g, new THREE.CylinderGeometry(.16, .28, 1, 6), new THREE.MeshLambertMaterial({ color: '#5a4632' }), trunks);
}
const ground = (g, mat, y = -.03) => { const m = new THREE.Mesh(new THREE.RingGeometry(30, 330, 48, 5).rotateX(-Math.PI / 2), mat); m.position.y = y; m.receiveShadow = true; g.add(m); return m; };

// ------------------------------------------------------------------ beach
function beach(v) {
  const g = new THREE.Group(), r = makeRng(71); ground(g, v.fieldMat);
  // Sea on the right-hand side, with foam that breathes in and out along the shoreline.
  const sea = new THREE.Mesh(new THREE.PlaneGeometry(420, 900, 1, 1).rotateX(-Math.PI / 2), new THREE.ShaderMaterial({ uniforms: { uTime: v.time, uTop: v.skyU.uTop, uLow: v.skyU.uLow, uMid: v.skyU.uMid, uSun: v.skyU.uSun, uGlow: v.skyU.uGlow, uNight: v.skyU.uNight }, transparent: true,
    vertexShader: 'varying vec3 vW; void main(){ vec4 w = modelMatrix * vec4(position, 1.); vW = w.xyz; gl_Position = projectionMatrix * viewMatrix * w; }',
    fragmentShader: `varying vec3 vW; uniform float uTime, uNight; uniform vec3 uTop, uLow, uMid, uSun, uGlow; ${v.noise}
      void main(){ vec2 p = vW.xz; float shore = p.x - 38.5 - 3.5 * sin(p.y * .045) - 1.6 * sin(p.y * .13 + 1.) - 1.3 * sin(uTime * .55 + p.y * .03); if (shore < 0.) discard;
        vec2 q = p * .16 + vec2(-uTime * .20, uTime * .06); float e = .35; float a = fbm(q), b = fbm(q + vec2(e, 0.)), c = fbm(q + vec2(0., e)); vec3 N = normalize(vec3((a - b) * 1.4, 1., (a - c) * 1.4)); vec3 V = normalize(cameraPosition - vW); float fr = .04 + .96 * pow(1. - max(dot(N, V), 0.), 4.);
        vec3 R = reflect(-V, N); vec3 sky = mix(uLow, mix(uMid, uTop, smoothstep(.1, .7, R.y)), smoothstep(0., .2, R.y)); vec3 deep = mix(vec3(.10, .42, .42), vec3(.015, .11, .20), smoothstep(0., 55., shore)) * mix(1., .16, uNight); vec3 col = mix(deep, sky, clamp(fr, 0., .85));
        col += uGlow * pow(max(dot(R, normalize(uSun)), 0.), 160.) * 1.4 * (1. - uNight);
        float set = fract(shore * .055 + uTime * .05 + .12 * n2(p * .06)); float brk = smoothstep(.93, .99, set) * smoothstep(34., 6., shore) * smoothstep(.35, .7, n2(p * vec2(.5, .22) + 3.)); float foam = smoothstep(1.5, .1, shore) * (.55 + .6 * n2(p * 2.4 + uTime * .4)) + brk; col = mix(col, vec3(.93, .95, .94) * mix(1., .25, uNight), clamp(foam, 0., 1.) * .9);
        gl_FragColor = vec4(col, smoothstep(0., .5, shore)); }` })); sea.position.set(238, .015, 0); sea.renderOrder = 1; g.add(sea);
  // Palms: a bowed trunk and a crown of drooping fronds.
  const tg = new THREE.CylinderGeometry(.11, .20, 1, 7, 10).translate(0, .5, 0), tp = tg.attributes.position; for (let i = 0; i < tp.count; i++) { const y = tp.getY(i); tp.setX(i, tp.getX(i) * (1 + .10 * Math.sin(y * 60)) + y * y * .22 * 1); } tg.computeVertexNormals();
  const fp = [], fi = []; for (let k = 0; k < 13; k++) { const a = k / 13 * 6.283 + (k % 2) * .2, up = k % 3 === 0 ? .55 : .25, len = 2.6 + (k % 2) * .5; for (let i = 0; i <= 7; i++) { const t = i / 7, rr = t * len, y = up * rr - .30 * rr * rr * (.62 + up * .2), w = .30 * Math.sin(Math.PI * Math.min(1, t * .92 + .08)) + .03, c = Math.cos(a), s = Math.sin(a), o = fp.length / 3; fp.push(c * rr - s * w, y - w * .55, s * rr + c * w, c * rr, y, s * rr, c * rr + s * w, y - w * .55, s * rr - c * w); if (i) fi.push(o - 3, o - 2, o, o - 2, o + 1, o, o - 2, o - 1, o + 1, o - 1, o + 2, o + 1); } }
  const fg = new THREE.BufferGeometry(); fg.setAttribute('position', new THREE.Float32BufferAttribute(fp, 3)); fg.setIndex(fi); fg.computeVertexNormals();
  const trunks = [], crowns = []; for (let i = 0; i < 74; i++) { const land = i < 52, x = land ? -r.range(30, 66) : r.range(-26, 26), z = land ? r.range(-88, 100) : (i % 2 ? 1 : -1) * r.range(63, 92), h = r.range(6, 10.5), a = r() * 6.283; trunks.push([x, -.1, z, 1.15, h, 1.15, a]); const b = .22 * 1.15, c = [x + Math.cos(a) * b, h - .1, z - Math.sin(a) * b, 1.15, 1.15, 1.15, r() * 6]; c.c = C('#5d8a3a').offsetHSL(r.range(-.03, .03), 0, r.range(-.05, .05)); crowns.push(c); }
  inst(g, tg, new THREE.MeshLambertMaterial({ color: '#8d7355' }), trunks, true); inst(g, fg, new THREE.MeshLambertMaterial({ color: '#fff', side: THREE.DoubleSide }), crowns, true);
  // Umbrellas and towels
  const hue = ['#ff5a36', '#ffc233', '#f7f4ea', '#1f9fb0', '#e8447a'], um = [], po = [], tw = []; for (let i = 0; i < 46; i++) { const sea2 = i % 3 > 0, x = sea2 ? r.range(28.5, 35.5) : -r.range(28.5, 42), z = r.range(-80, 90), t = r.range(-.18, .18), c = C(hue[i % 5]); const u = [x, 2.15, z, 1.35, .5, 1.35, r() * 6, t]; u.c = c; um.push(u); po.push([x, 1.05, z, .03, 2.2, .03, 0, t]); const q = [x + r.range(-.8, .8), .02, z + 1.1, .85, .03, 1.8, r.range(-.5, .5)]; q.c = C(hue[(i * 3 + 1) % 5]); tw.push(q); }
  inst(g, new THREE.ConeGeometry(1, 1, 10, 1, true), std('#fff', .8, { side: THREE.DoubleSide }), um, true); inst(g, new THREE.CylinderGeometry(1, 1, 1, 6), std('#eee'), po); inst(g, box, std('#fff', .95), tw);
  // Lifeguard tower
  const lt = new THREE.Group(), wood = std('#e9e3d2'), red = std('#e8452f'); const add = (m, sx, sy, sz, x, y, z) => { const b = new THREE.Mesh(box, m); b.scale.set(sx, sy, sz); b.position.set(x, y, z); b.castShadow = true; lt.add(b); }; for (const a of [-1, 1]) for (const b of [-1, 1]) add(wood, .15, 2.6, .15, a, 1.3, b); add(wood, 3, .15, 3, 0, 2.6, 0); add(red, 2.2, 1.7, 2.2, 0, 3.5, 0); add(wood, 3, .15, 3, 0, 4.45, 0); add(std('#2b3840', .3), 1.6, .8, 2.25, 0, 3.7, 0); lt.position.set(31.5, 0, -24); g.add(lt);
  // Promenade and hotels inland, headland beyond
  const b = []; for (let i = 0; i < 26; i++) { const h = r.range(7, 24), q = [-82 - r() * 14, h / 2 - .5, -130 + i * 11, 13, h, 9]; q.c = C(['#f2ece0', '#efd9c3', '#d9e6e8', '#f5f3ee'][i % 4]); b.push(q); } inst(g, box, v.towerMat, b);
  const wall = new THREE.Mesh(box, std('#d8cdb8')); wall.scale.set(3, 1, 300); wall.position.set(-70, .4, 0); g.add(wall);
  v.crowdMesh(g, fans(r, 520)); board(v, g, 0, 61, Math.PI); return g;
}

// ------------------------------------------------------------------ city park
function park(v) {
  const g = new THREE.Group(), r = makeRng(90); ground(g, v.fieldMat);
  const col = () => r.pick(['#4c7a35', '#5b8a3a', '#3f6f3a', '#7d8f35', '#4c7a35']); const L = []; for (let i = 0; i < 205; i++) { const a = r() * 6.283, d = r.range(0, 1), x = Math.cos(a) * lerp(39, 100, d), z = Math.sin(a) * lerp(73, 140, d); if (Math.abs(x) < 37 && Math.abs(z) < 68) continue; L.push([x, z, r.range(6.5, 13), col()]); } grove(v, g, L, r);
  // Skyline on three sides
  const b = []; for (let i = 0; i < 120; i++) { const a = r.range(-2.7, .9), d = r.range(170, 260), h = 24 + r() * 46 + Math.pow(r(), 5) * 90, q = [Math.cos(a) * d, h / 2 - 2, Math.sin(a) * d, 12 + r() * 14, h, 12 + r() * 14]; q.c = C(r.pick(['#b9c4cd', '#c9b8a4', '#a8b4bd', '#b78a70', '#d5d2c8'])).offsetHSL(0, 0, r.range(-.08, .06)); b.push(q); } inst(g, box, v.towerMat, b);
  // A gravel path loops the pitch, with benches and lamps along it
  const pt = []; for (let i = 0; i <= 80; i++) { const a = i / 80 * 6.283, w = 1 + .06 * Math.sin(a * 3 + 1); pt.push([Math.cos(a) * 33.5 * w, Math.sin(a) * 65 * w]); } const pv = [], pi = []; pt.forEach(([x, z], i) => { const k = 1.045; pv.push(x, 0, z, x * k + Math.sign(x) * .6, 0, z * k); if (i) { const o = i * 2; pi.push(o - 2, o, o - 1, o - 1, o, o + 1); } }); const pg = new THREE.BufferGeometry(); pg.setAttribute('position', new THREE.Float32BufferAttribute(pv, 3)); pg.setIndex(pi); pg.computeVertexNormals(); const path = new THREE.Mesh(pg, std('#b7a88c', .95, { side: THREE.DoubleSide })); path.position.y = .012; path.receiveShadow = true; g.add(path);
  const seat = [], legs = [], lamps = [], heads = []; for (let i = 0; i < 26; i++) { const a = i / 26 * 6.283 + .1, x = Math.cos(a) * 37, z = Math.sin(a) * 69.5, ry = Math.atan2(-x, -z); if (i % 2) { seat.push([x, .46, z, 1.9, .07, .5, ry], [x + Math.sin(ry) * -.24, .78, z + Math.cos(ry) * -.24, 1.9, .42, .06, ry]); legs.push([x, .22, z, 1.5, .44, .3, ry]); } else { lamps.push([x, 2.1, z, .06, 4.2, .06]); heads.push([x, 4.3, z, .24, .32, .24]); } } inst(g, box, std('#7a5636'), seat, true); inst(g, box, std('#3a4144'), legs); inst(g, new THREE.CylinderGeometry(1, 1.3, 1, 8), std('#2c3436'), lamps); inst(g, new THREE.SphereGeometry(1, 10, 8), v.lampMat, heads);
  // Picnics
  const bl = [], bk = []; for (let i = 0; i < 30; i++) { const s = r.chance(.5) ? 1 : -1, x = s * r.range(26.5, 31), z = r.range(-54, 54), q = [x, .02, z, 1.9, .03, 1.7, r() * 3]; q.c = C(r.pick(['#d8402a', '#f4e6c8', '#2f6fa8', '#e7b53c'])); bl.push(q); bk.push([x + .3, .17, z, .45, .28, .3, r() * 3]); } inst(g, box, std('#fff', .95), bl); inst(g, box, std('#a5763f'), bk, true);
  v.crowdMesh(g, fans(r, 380, 23.9, 5)); board(v, g, 0, 60, Math.PI, 5); return g;
}

// ------------------------------------------------------------------ campus
function campus(v) {
  const g = new THREE.Group(), r = makeRng(33), gm = new THREE.Mesh(new THREE.RingGeometry(30, 460, 64, 6).rotateX(-Math.PI / 2), new THREE.MeshLambertMaterial({ color: '#4a6a35' })); gm.position.y = -.05; g.add(gm);
  // Eight-lane track
  const ov = (o, i, n) => { const R = 28 + o, H = 38, a = i / n; const q = a * 4 % 1, k = Math.floor(a * 4); if (k === 0) return [R, lerp(-H, H, q)]; if (k === 1) return [Math.cos(q * Math.PI) * R, H + Math.sin(q * Math.PI) * R]; if (k === 2) return [-R, lerp(H, -H, q)]; return [-Math.cos(q * Math.PI) * R, -H - Math.sin(q * Math.PI) * R]; };
  const tv = [], tu = [], ti = [], n = 160; for (let i = 0; i <= n; i++) { const a = ov(0, i % n, n), b = ov(8.6, i % n, n); tv.push(a[0], 0, a[1], b[0], 0, b[1]); tu.push(0, i, 1, i); if (i) { const o = i * 2; ti.push(o - 2, o - 1, o, o - 1, o + 1, o); } } const tg = new THREE.BufferGeometry(); tg.setAttribute('position', new THREE.Float32BufferAttribute(tv, 3)); tg.setAttribute('uv', new THREE.Float32BufferAttribute(tu, 2)); tg.setIndex(ti); tg.computeVertexNormals();
  const lc = document.createElement('canvas'); lc.width = 512; lc.height = 4; const lx = lc.getContext('2d'); lx.fillStyle = '#a8452f'; lx.fillRect(0, 0, 512, 4); lx.fillStyle = '#f3efe6'; for (let i = 0; i <= 8; i++) lx.fillRect(Math.min(509, i * 63.6), 0, 3, 4); const lt = new THREE.CanvasTexture(lc); lt.colorSpace = THREE.SRGBColorSpace; lt.anisotropy = 8; lt.wrapT = THREE.RepeatWrapping; const track = new THREE.Mesh(tg, std('#fff', .9, { map: lt, side: THREE.DoubleSide })); track.position.y = .02; track.receiveShadow = true; g.add(track);
  // Bleachers on the far side, press box on top
  const rows = [], seats = [], RN = 13; for (let i = 0; i < RN; i++) { rows.push([38 + i * .85, .5 + i * .24, 0, .85, 1 + i * .48, 78]); for (let z = -38.5; z < 38.5; z += .62) if (r() < .84 && Math.abs((z + 60) % 13) > 1) seats.push([38 + i * .85, 1 + i * .48, z, -Math.PI / 2 + r.range(-.25, .25), false, .95]); } inst(g, box, std('#aeb7bb', .6), rows, true); const pb = new THREE.Mesh(box, std('#8d3b2b')); pb.scale.set(4, 4, 24); pb.position.set(52, 9, 0); g.add(pb); const pw = new THREE.Mesh(box, std('#23323a', .2)); pw.scale.set(.2, 1.7, 22); pw.position.set(49.95, 9.4, 0); g.add(pw);
  // Brick halls and a clock tower
  const b = [], roof = []; for (const [x, z, w, h, d] of [[-78, -30, 22, 15, 44], [-80, 34, 20, 12, 38], [-40, 102, 40, 14, 18], [20, 108, 54, 17, 20], [-46, -112, 44, 13, 18], [30, -118, 50, 16, 20], [86, 66, 24, 15, 34], [84, -62, 24, 13, 40]]) { const q = [x, h / 2, z, w, h, d]; q.c = C('#9c4a35').offsetHSL(r.range(-.01, .01), r.range(-.06, .04), r.range(-.04, .04)); b.push(q); roof.push([x, h + 2, z, w * .74, 4, d * .74, Math.PI / 4]); }
  inst(g, box, v.towerMat, b); const trims = b.map(q => [q[0], q[4] + .1, q[2], q[3] + .8, .7, q[5] + .8]); inst(g, box, std('#ece6d8'), trims);
  const tw = new THREE.Group(), part = (geo, m, y, sx, sy, sz) => { const q = new THREE.Mesh(geo, m); q.scale.set(sx, sy, sz); q.position.y = y; tw.add(q); }; part(box, std('#9c4a35'), 16, 8, 32, 8); part(box, std('#ece6d8'), 32.4, 9, 1, 9); part(box, std('#a5533c'), 36, 6.5, 7, 6.5); part(new THREE.ConeGeometry(1, 1, 4).rotateY(Math.PI / 4), std('#3f6a5a'), 45, 5.4, 11, 5.4); for (const [x, z, ry] of [[0, 3.3, 0], [0, -3.3, Math.PI], [3.3, 0, Math.PI / 2], [-3.3, 0, -Math.PI / 2]]) { const f = new THREE.Mesh(new THREE.CircleGeometry(2, 24), std('#fbf7ea', .5, { emissive: '#fbe9b8', emissiveIntensity: .25 })); f.position.set(x, 36, z); f.rotation.y = ry; tw.add(f); } tw.position.set(-14, 0, 104); g.add(tw);
  const L = []; for (let i = 0; i < 130; i++) { const a = r() * 6.283, x = Math.cos(a) * r.range(48, 74), z = Math.sin(a) * r.range(80, 100); if (x > 33 && Math.abs(z) < 48) continue; L.push([x, z, r.range(6, 11), r.pick(['#4c7a35', '#b5642a', '#c8902f', '#5b8a3a', '#9c4a2a'])]); } grove(v, g, L, r);
  v.crowdMesh(g, [...seats, ...fans(r, 130, 23.7, 1.6)]); board(v, g, 0, 68, Math.PI, 9); return g;
}
export const BUILD = { beach, park, campus };
