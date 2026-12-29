// The other places people play: a beach, a city park and a college field.
// Each set is a group built the first time it is needed; `v` is the Venue that owns it.
import * as THREE from 'three';
import { lerp, makeRng } from '../util.js';
import { W, woods, blots } from './world.js';
import { prop } from './props.js';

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
/** Trees from [x, z, height, kind, tint] rows. */
function grove(v, g, list, r) { g.add(woods(v, list, () => r()), blots(list.map(t => [t[0], t[1], t[2] * .42, -.01]), v.blotK)); }
const ground = (g, mat, y = -.03) => { const m = new THREE.Mesh(new THREE.RingGeometry(30, 330, 48, 5).rotateX(-Math.PI / 2), mat); m.position.y = y; m.receiveShadow = true; g.add(m); return m; };

/** Photographed brick with recessed, lit-at-night windows, laid out in world space. */
function brickwork(v) {
  const m = std('#fff', .88); m.onBeforeCompile = s => { Object.assign(s.uniforms, { tB: { value: W.brick }, uNight: v.skyU.uNight, uSkyC: v.skyU.uMid });
    s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vP; varying vec3 vNn;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvP = (modelMatrix * instanceMatrix * vec4(position, 1.)).xyz; vNn = normal;');
    s.fragmentShader = s.fragmentShader.replace('#include <common>', `#include <common>\nvarying vec3 vP; varying vec3 vNn; uniform sampler2D tB; uniform float uNight; uniform vec3 uSkyC; ${v.noise}`).replace('#include <color_fragment>', `#include <color_fragment>
      vec2 q = vec2(abs(vNn.x) > .5 ? vP.z : vP.x, vP.y); vec3 br = texture2D(tB, q / 2.1).rgb * mix(.8, 1.15, texture2D(tB, q / 17.).g * 1.6); float wall = step(abs(vNn.y), .5); vec2 w = q / vec2(3.3, 3.7), f = fract(w), id = floor(w); vec2 a = abs(f - vec2(.5, .47)) / vec2(.23, .30); float o = max(a.x, a.y), glass = (1. - smoothstep(.93, .96, o)) * wall, trim = (1. - smoothstep(1.13, 1.16, o)) * wall - glass; float bar = max(1. - smoothstep(.03, .05, abs(f.x - .5) / .23), 1. - smoothstep(.03, .05, abs(f.y - .55) / .30)) * glass; float lit = step(.60, h21(id + floor(vP.xz * .01))) * smoothstep(.3, 1., uNight);
      vec3 pane = mix(vec3(.02, .028, .035), uSkyC * .55, .25 + .35 * f.y) * (.7 + .5 * h21(id)); diffuseColor.rgb = mix(br * diffuseColor.rgb, vec3(.62, .60, .55), clamp(trim + bar, 0., 1.)); diffuseColor.rgb = mix(diffuseColor.rgb, pane, glass * (1. - bar)); diffuseColor.rgb *= 1. - .35 * wall * smoothstep(1.16, 1.0, o) * step(1., a.y) * step(f.y, .47) * step(a.x, 1.1); float shine = glass * (1. - bar);`)
      .replace('#include <roughnessmap_fragment>', 'float roughnessFactor = mix(roughness, .08, shine);').replace('#include <emissivemap_fragment>', 'totalEmissiveRadiance += vec3(1., .76, .46) * shine * lit * (.5 + .7 * h21(id * 1.7));'); };
  return m;
}

// ------------------------------------------------------------------ beach
function beach(v) {
  const g = new THREE.Group(), r = makeRng(71); ground(g, v.fieldMat);
  // Sea on the right-hand side, with foam that breathes in and out along the shoreline.
  const sea = new THREE.Mesh(new THREE.PlaneGeometry(420, 900, 1, 1).rotateX(-Math.PI / 2), new THREE.ShaderMaterial({ uniforms: { uTime: v.time, uTop: v.skyU.uTop, uLow: v.skyU.uLow, uMid: v.skyU.uMid, uSun: v.skyU.uSun, uGlow: v.skyU.uGlow, uNight: v.skyU.uNight }, transparent: true,
    vertexShader: 'varying vec3 vW; void main(){ vec4 w = modelMatrix * vec4(position, 1.); vW = w.xyz; gl_Position = projectionMatrix * viewMatrix * w; }',
    fragmentShader: `varying vec3 vW; uniform float uTime, uNight; uniform vec3 uTop, uLow, uMid, uSun, uGlow; ${v.noise}
      void main(){ vec2 p = vW.xz; float shore = p.x - 38.5 - 3.5 * sin(p.y * .045) - 1.6 * sin(p.y * .13 + 1.) - 1.3 * sin(uTime * .55 + p.y * .03); if (shore < 0.) discard;
        vec2 q = p * .16 + vec2(-uTime * .20, uTime * .06); float e = .35, dist = length(cameraPosition - vW), calm = 1. / (1. + dist * .035); float a = fbm(q), b = fbm(q + vec2(e, 0.)), c = fbm(q + vec2(0., e)); vec3 N = normalize(vec3((a - b) * 1.5 * calm, 1., (a - c) * 1.5 * calm)); vec3 V = normalize(cameraPosition - vW); float fr = .04 + .96 * pow(1. - max(dot(N, V), 0.), 4.);
        vec3 R = reflect(-V, N); vec3 sky = mix(uLow, mix(uMid, uTop, smoothstep(.1, .7, R.y)), smoothstep(0., .2, R.y)); vec3 deep = mix(vec3(.10, .42, .42), vec3(.015, .11, .20), smoothstep(0., 55., shore)) * mix(1., .16, uNight); vec3 col = mix(deep, sky, clamp(fr, 0., .85));
        col += uGlow * pow(max(dot(R, normalize(uSun)), 0.), 160.) * 1.4 * (1. - uNight);
        float set = fract(shore * .055 + uTime * .05 + .12 * n2(p * .06)); float brk = smoothstep(.93, .99, set) * smoothstep(34., 6., shore) * smoothstep(.35, .7, n2(p * vec2(.5, .22) + 3.)); float foam = smoothstep(1.5, .1, shore) * (.55 + .6 * n2(p * 2.4 + uTime * .4)) + brk; col = mix(col, vec3(.93, .95, .94) * mix(1., .25, uNight), clamp(foam, 0., 1.) * .9);
        gl_FragColor = vec4(col, smoothstep(0., .5, shore)); }` })); sea.position.set(238, .015, 0); sea.renderOrder = 1; g.add(sea);
  const palms = []; for (let i = 0; i < 70; i++) { const land = i < 48; palms.push([land ? -r.range(31, 74) : r.range(-30, 24), land ? r.range(-92, 104) : (i % 2 ? 1 : -1) * r.range(64, 96), r.range(7.5, 12.5), 6 + i % 2, r.pick(['#c2b08e', '#b4aa84', '#a89f86'])]); } grove(v, g, palms, r);
  // Sunbathers' loungers, towels, a lifeguard tower and an ice cream cart
  const hue = ['#ffffff', '#ffd9a8', '#cfe8ff', '#ffc4b8'], lo = [], tw = [], co = []; for (let i = 0; i < 34; i++) { const sea2 = i % 3 > 0, x = sea2 ? r.range(28.5, 35) : -r.range(29, 42), z = r.range(-80, 90); if (Math.abs(z + 24) < 5 && sea2) continue; lo.push([x, z, (sea2 ? 0 : Math.PI) + r.range(-.5, .5), r.range(.9, 1.05), hue[i % 4]]); if (i % 2) { const q = [x + 2.2, .02, z + 1.1, .85, .03, 1.8, r.range(-.5, .5)]; q.c = C(['#ff5a36', '#f7f4ea', '#1f9fb0', '#e8447a'][(i >> 1) % 4]); tw.push(q); } if (i % 4 === 0) co.push([x - 1.4, z + .8, r() * 6]); }
  prop(g, 'lounger', lo); inst(g, box, std('#fff', .95), tw); prop(g, 'cooler', co); prop(g, 'tower', [[32, -24, -1.2], [33, 52, -1.7]]); prop(g, 'icecart', [[-28, -31, 1.3], [-29.5, 34, 1.9]]); prop(g, 'buggy', [[29.5, 8, .4]]); prop(g, 'truck', [[-36, 4, 1.45]]);
  const wall = new THREE.Mesh(box, std('#d8cdb8')); wall.scale.set(3, 1, 300); wall.position.set(-70, .4, 0); g.add(wall);
  v.crowdMesh(g, fans(r, 520)); board(v, g, 0, 61, Math.PI); return g;
}

// ------------------------------------------------------------------ city park
function park(v) {
  const g = new THREE.Group(), r = makeRng(90); ground(g, v.fieldMat);
  const L = []; for (let i = 0; i < 120; i++) { const a = r() * 6.283, d = r.range(0, 1), x = Math.cos(a) * lerp(39, 100, d), z = Math.sin(a) * lerp(73, 140, d); if (Math.abs(x) < 37 && Math.abs(z) < 68) continue; L.push([x, z, r.range(7.5, 15), Math.floor(r() * 6)]); } grove(v, g, L, r);
  // A gravel path loops the pitch, with benches and lamps along it
  const pt = []; for (let i = 0; i <= 80; i++) { const a = i / 80 * 6.283, w = 1 + .06 * Math.sin(a * 3 + 1); pt.push([Math.cos(a) * 33.5 * w, Math.sin(a) * 65 * w]); } const pv = [], pi = []; pt.forEach(([x, z], i) => { const k = 1.045; pv.push(x, 0, z, x * k + Math.sign(x) * .6, 0, z * k); if (i) { const o = i * 2; pi.push(o - 2, o, o - 1, o - 1, o, o + 1); } }); const pg = new THREE.BufferGeometry(); pg.setAttribute('position', new THREE.Float32BufferAttribute(pv, 3)); pg.setIndex(pi); pg.computeVertexNormals(); const path = new THREE.Mesh(pg, std('#b7a88c', .95, { side: THREE.DoubleSide })); path.position.y = .012; path.receiveShadow = true; g.add(path);
  const seat = [], lamps = [], heads = []; for (let i = 0; i < 30; i++) { const a = i / 30 * 6.283 + .1, x = Math.cos(a) * 37, z = Math.sin(a) * 69.5, ry = Math.atan2(-x, -z); if (i % 2) seat.push([x, z, ry, 1.05]); else { lamps.push([x, z, ry]); heads.push([x, 3.42, z, .13, .17, .13]); } } prop(g, 'bench', seat); prop(g, 'lamp', lamps); inst(g, new THREE.SphereGeometry(1, 10, 8), v.lampMat, heads);
  // Picnics, a food truck and an ice cream cart by the path
  const bl = [], bk = [], ta = []; for (let i = 0; i < 30; i++) { const s = r.chance(.5) ? 1 : -1, x = s * r.range(26.5, 31), z = r.range(-54, 54); if (i % 3 === 0) { ta.push([s * r.range(28.6, 31), z, r() * 3]); continue; } const q = [x, .02, z, 1.9, .03, 1.7, r() * 3]; q.c = C(r.pick(['#d8402a', '#f4e6c8', '#2f6fa8', '#e7b53c'])); bl.push(q); bk.push([x + .3, z, r() * 3, .8]); } inst(g, box, std('#fff', .95), bl); prop(g, 'cooler', bk); prop(g, 'table', ta); prop(g, 'truck', [[-38, -24, 1.4], [30, 61, -2.4]]); prop(g, 'icecart', [[37.5, 20, -1.5]]); prop(g, 'bag', bk.slice(0, 9).map(q => [q[0] - .9, q[1] + .4, q[2]]));
  v.crowdMesh(g, fans(r, 380, 23.9, 5)); board(v, g, 0, 60, Math.PI, 5); return g;
}

// ------------------------------------------------------------------ campus
function campus(v) {
  const g = new THREE.Group(), r = makeRng(33), gm = new THREE.Mesh(new THREE.RingGeometry(30, 460, 64, 6).rotateX(-Math.PI / 2), v.fieldMat); gm.position.y = -.05; g.add(gm);
  // Eight-lane track
  const ov = (o, i, n) => { const R = 28 + o, H = 38, a = i / n; const q = a * 4 % 1, k = Math.floor(a * 4); if (k === 0) return [R, lerp(-H, H, q)]; if (k === 1) return [Math.cos(q * Math.PI) * R, H + Math.sin(q * Math.PI) * R]; if (k === 2) return [-R, lerp(H, -H, q)]; return [-Math.cos(q * Math.PI) * R, -H - Math.sin(q * Math.PI) * R]; };
  const tv = [], tu = [], ti = [], n = 160; for (let i = 0; i <= n; i++) { const a = ov(0, i % n, n), b = ov(8.6, i % n, n); tv.push(a[0], 0, a[1], b[0], 0, b[1]); tu.push(0, i, 1, i); if (i) { const o = i * 2; ti.push(o - 2, o - 1, o, o - 1, o + 1, o); } } const tg = new THREE.BufferGeometry(); tg.setAttribute('position', new THREE.Float32BufferAttribute(tv, 3)); tg.setAttribute('uv', new THREE.Float32BufferAttribute(tu, 2)); tg.setIndex(ti); tg.computeVertexNormals();
  const lc = document.createElement('canvas'); lc.width = 512; lc.height = 4; const lx = lc.getContext('2d'); lx.fillStyle = '#a8452f'; lx.fillRect(0, 0, 512, 4); lx.fillStyle = '#f3efe6'; for (let i = 0; i <= 8; i++) lx.fillRect(Math.min(509, i * 63.6), 0, 3, 4); const lt = new THREE.CanvasTexture(lc); lt.colorSpace = THREE.SRGBColorSpace; lt.anisotropy = 8; lt.wrapT = THREE.RepeatWrapping; const track = new THREE.Mesh(tg, std('#fff', .9, { map: lt, side: THREE.DoubleSide })); track.position.y = .02; track.receiveShadow = true; g.add(track);
  // Bleachers on the far side, press box on top
  const rows = [], seats = [], RN = 13; for (let i = 0; i < RN; i++) { rows.push([38 + i * .85, .5 + i * .24, 0, .85, 1 + i * .48, 78]); for (let z = -38.5; z < 38.5; z += .62) if (r() < .84 && Math.abs((z + 60) % 13) > 1) seats.push([38 + i * .85, 1 + i * .48, z, -Math.PI / 2 + r.range(-.25, .25), false, .95]); } inst(g, box, std('#aeb7bb', .6), rows, true); const pb = new THREE.Mesh(box, std('#8d3b2b')); pb.scale.set(4, 4, 24); pb.position.set(52, 9, 0); g.add(pb); const pw = new THREE.Mesh(box, std('#23323a', .2)); pw.scale.set(.2, 1.7, 22); pw.position.set(49.95, 9.4, 0); g.add(pw);
  // Brick halls and a clock tower
  const b = [], roof = []; for (const [x, z, w, h, d] of [[-78, -30, 22, 15, 44], [-80, 34, 20, 12, 38], [-40, 102, 40, 14, 18], [20, 108, 54, 17, 20], [-46, -112, 44, 13, 18], [30, -118, 50, 16, 20], [86, 66, 24, 15, 34], [84, -62, 24, 13, 40]]) { const q = [x, h / 2, z, w, h, d]; q.c = C('#ffffff').multiplyScalar(r.range(.8, 1.1)); b.push(q); roof.push([x, h + 2, z, w * .74, 4, d * .74, Math.PI / 4]); }
  inst(g, box, brickwork(v), b); const trims = b.map(q => [q[0], q[4] + .1, q[2], q[3] + .8, .7, q[5] + .8]); inst(g, box, std('#ece6d8'), trims);
  const tw = new THREE.Group(), part = (geo, m, y, sx, sy, sz) => { const q = new THREE.Mesh(geo, m); q.scale.set(sx, sy, sz); q.position.y = y; tw.add(q); }; { const q = [0, 16, 0, 8, 32, 8]; q.c = C('#fff'); inst(tw, box, brickwork(v), [q]); } part(box, std('#ece6d8'), 32.4, 9, 1, 9); part(box, std('#d9d2c2'), 36, 6.5, 7, 6.5); part(new THREE.ConeGeometry(1, 1, 4).rotateY(Math.PI / 4), std('#3f6a5a'), 45, 5.4, 11, 5.4); for (const [x, z, ry] of [[0, 3.3, 0], [0, -3.3, Math.PI], [3.3, 0, Math.PI / 2], [-3.3, 0, -Math.PI / 2]]) { const f = new THREE.Mesh(new THREE.CircleGeometry(2, 24), std('#fbf7ea', .5, { emissive: '#fbe9b8', emissiveIntensity: .25 })); f.position.set(x, 36, z); f.rotation.y = ry; tw.add(f); } tw.position.set(-14, 0, 104); g.add(tw);
  const L = []; for (let i = 0; i < 130; i++) { const a = r() * 6.283, x = Math.cos(a) * r.range(48, 74), z = Math.sin(a) * r.range(80, 100); if (x > 33 && Math.abs(z) < 48) continue; L.push([x, z, r.range(7, 13), Math.floor(r() * 6), r.pick(['#ffffff', '#ffc89c', '#ffe0ac', '#ffffff', '#f2b896'])]); } grove(v, g, L, r);
  prop(g, 'truck', [[-29, 69, 2.5]]); prop(g, 'buggy', [[-26.6, 30, .2], [27.2, -46, 2.6]]); prop(g, 'icecart', [[25.5, 71, -2.7]]);
  v.crowdMesh(g, [...seats, ...fans(r, 130, 23.7, 1.6)]); board(v, g, 0, 68, Math.PI, 9); return g;
}
export const BUILD = { beach, park, campus };
