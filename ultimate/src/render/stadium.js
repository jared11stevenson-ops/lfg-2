// A stadium grown from a handful of numbers. Each club's ground gets its own roof, colours and banners from its name.
import * as THREE from 'three';
import { makeRng, lerp } from '../util.js';
import { BOWL, keyed } from './light.js';
import { W } from './world.js';
import { Soup } from './soup.js';

const rgb = c => new THREE.Color(c).toArray();

/** Rounded U around the pitch, pushed outward by d. Point i is the same place along every ring. */
const NS = 30, NC = 14, NE = 14;
export function ring(d) {
  const { hx, hz, r, open } = BOWL, R = r + d, out = [], arc = (cx, s) => { for (let i = 1; i <= NC; i++) { const a = i / NC * Math.PI / 2; out.push(s < 0 ? [cx - Math.cos(a) * R, hz - r + Math.sin(a) * R, -Math.cos(a), Math.sin(a)] : [cx + Math.sin(a) * R, hz - r + Math.cos(a) * R, Math.sin(a), Math.cos(a)]); } };
  for (let i = 0; i <= NS; i++) out.push([-hx - d, lerp(open, hz - r, i / NS), -1, 0]); arc(-hx + r, -1);
  for (let i = 1; i <= NE; i++) out.push([lerp(-hx + r, hx - r, i / NE), hz + d, 0, 1]); arc(hx - r, 1);
  for (let i = 1; i <= NS; i++) out.push([hx + d, lerp(hz - r, open, i / NS), 1, 0]); return out;
}
const BASE = ring(0), ARC = [0]; for (let i = 1; i < BASE.length; i++) ARC.push(ARC[i - 1] + Math.hypot(BASE[i][0] - BASE[i - 1][0], BASE[i][1] - BASE[i - 1][1]));
export const LEN = ARC[ARC.length - 1];
/** A point `s` metres round the front rail, then d outward. */
export function at(s, d, lift = 0) { s = Math.min(LEN - 1e-3, Math.max(0, s)); let i = 1; while (ARC[i] < s) i++; const t = (s - ARC[i - 1]) / (ARC[i] - ARC[i - 1]), a = BASE[i - 1], b = BASE[i]; let nx = lerp(a[2], b[2], t), nz = lerp(a[3], b[3], t); const l = Math.hypot(nx, nz); nx /= l; nz /= l; return { x: lerp(a[0], b[0], t) + nx * d, y: lift, z: lerp(a[1], b[1], t) + nz * d, nx, nz, p(dd = 0, y = 0, ds = 0) { return [this.x + nx * dd + nz * ds, y, this.z + nz * dd - nx * ds]; } }; }

/** profile: [[outward, height], ...] swept round the ring. */
export function sweep(profile, mat, shade = () => 1) {
  const rows = profile.map(p => ring(p[0])), n = rows[0].length, P = [], C = [], U = [], I = [];
  for (let j = 0; j < profile.length - 1; j++) { const o = P.length / 3; for (let i = 0; i < n; i++) for (const k of [j, j + 1]) { const p = rows[k][i], s = shade(profile[k][0], profile[k][1], j); P.push(p[0], profile[k][1], p[1]); C.push(s, s, s); U.push(ARC[i], k - j); } for (let i = 0; i < n - 1; i++) { const a = o + i * 2; I.push(a, a + 1, a + 2, a + 1, a + 3, a + 2); } }
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); g.setAttribute('color', new THREE.Float32BufferAttribute(C, 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute(U, 2)); g.setIndex(I); g.computeVertexNormals(); return new THREE.Mesh(g, mat);
}

// ------------------------------------------------------------------ materials, made once and kept
const std = (color, roughness, o = {}) => new THREE.MeshStandardMaterial({ color, roughness, side: THREE.DoubleSide, vertexColors: true, ...o });
const world = s => { keyed(s); s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vWp; varying vec2 vS;').replace('#include <begin_vertex>', '#include <begin_vertex>\n#ifdef USE_INSTANCING\nvWp = (modelMatrix * instanceMatrix * vec4(position, 1.)).xyz;\n#else\nvWp = (modelMatrix * vec4(position, 1.)).xyz;\n#endif\nvS = uv;'); };
/** Cast concrete, in layers: grain, a second coarser grain, poured panels, rain streaks, then grime where water sits. */
export function concrete(color, v, { panel = 4, dirt = 1 } = {}) {
  const m = std(color, .9); m.onBeforeCompile = s => { world(s); s.uniforms.tG = { value: W.grain }; s.uniforms.uWetC = v.fieldU.uWetness;
    s.fragmentShader = s.fragmentShader.replace('#include <common>', `#include <common>\nvarying vec3 vWp; varying vec2 vS; uniform sampler2D tG; uniform float uWetC; float kGr;\n${v.noise}`)
      .replace('#include <color_fragment>', `#include <color_fragment>
        { vec3 an = abs(normalize(cross(dFdx(vWp), dFdy(vWp)))); float up = step(.7, an.y); vec2 q = up > .5 ? vWp.xz : vec2(vS.x, vWp.y); float g1 = texture2D(tG, q / 2.3).r, g2 = texture2D(tG, q.yx / 9.1).r; kGr = g1; vec3 c = diffuseColor.rgb * mix(.72, 1.28, g1) * mix(.80, 1.20, g2);
          vec2 pn = fract(q / ${panel.toFixed(1)}); float w = fwidth(q.x) * .3 + .004, seam = (1. - smoothstep(0., w, min(pn.x, 1. - pn.x))) * (1. - up); c *= 1. - .35 * seam * ${dirt.toFixed(1)};
          float streak = n2(vec2(vS.x * 2.6, vWp.y * .22)) * n2(vec2(vS.x * .7, 3.)); c *= 1. - (1. - up) * smoothstep(.30, .75, streak) * .42 * ${dirt.toFixed(1)}; c = mix(c, c * vec3(.62, .60, .52), smoothstep(.52, .82, fbm(q * .7)) * .5 * ${dirt.toFixed(1)});
          diffuseColor.rgb = c * mix(1., .62, uWetC); }`)
      .replace('#include <roughnessmap_fragment>', 'float roughnessFactor = roughness * mix(1.05, .85, kGr) * mix(1., .45, uWetC);'); }; return m;
}
function kit(v) {
  if (v.bowlKit) return v.bowlKit; const K = v.bowlKit = {};
  K.terrace = concrete('#8b9094', v); K.wall = concrete('#a7aaa8', v, { panel: 3 }); K.dark = std('#2a3138', .7); K.steel = std('#ffffff', .38, { metalness: .55 }); K.seat = new THREE.MeshStandardMaterial({ color: '#fff', roughness: .42 });
  K.lamp = new THREE.MeshBasicMaterial({ color: '#fff', side: THREE.DoubleSide, toneMapped: false });
  // Roof skin: seamed metal behind, a glazed strip along the lip that glows with whatever sky is above it.
  K.roof = std('#dfe4e6', .5, { metalness: .15 }); K.roof.onBeforeCompile = s => { world(s); s.uniforms.uSkyC = v.skyU.uHaze; s.uniforms.uNt = v.skyU.uNight; s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec3 vWp; varying vec2 vS; uniform vec3 uSkyC; uniform float uNt;').replace('#include <color_fragment>', `#include <color_fragment>
      float pw = fwidth(vS.x) + .002, rib = 1. - smoothstep(.035, .035 + pw * 1.4, abs(fract(vS.x / 1.2) - .5) * 1.2 - .0), seam = 1. - smoothstep(.03, .03 + pw * 1.4, abs(fract(vS.x / .6) - .5) * .6); diffuseColor.rgb *= 1. - .22 * seam;`)
    .replace('#include <emissivemap_fragment>', '#ifdef GLAZED\n float bar = max(rib, 1. - smoothstep(.02, .05, abs(vS.y - .5))); diffuseColor.rgb = mix(vec3(.10, .12, .13), vec3(.25), bar); totalEmissiveRadiance += (1. - bar) * mix(vec3(.62, .70, .76), uSkyC, .5) * (1. - uNt * .985) * .95;\n#endif'); };
  K.glaze = K.roof.clone(); K.glaze.onBeforeCompile = K.roof.onBeforeCompile; K.glaze.defines = { ...K.glaze.defines, GLAZED: 1 }; K.glaze.customProgramCacheKey = () => 'glaze';
  // Hospitality boxes: each window looks into a small lit room that shifts as you move past it.
  K.suite = std('#fff', .34); K.suite.onBeforeCompile = s => { world(s); s.uniforms.uNt = v.skyU.uNight; s.fragmentShader = s.fragmentShader.replace('#include <common>', `#include <common>\nvarying vec3 vWp; varying vec2 vS; uniform float uNt;\n${v.noise}`).replace('#include <color_fragment>', `
      vec3 T = normalize(vec3(dFdx(vWp).x, 0., dFdx(vWp).z) + 1e-5), nn = normalize(cross(dFdx(vWp), dFdy(vWp))); if (dot(nn, cameraPosition - vWp) < 0.) nn = -nn; T = normalize(cross(vec3(0., 1., 0.), nn)); vec3 rd = normalize(vWp - cameraPosition), r = vec3(dot(rd, T), rd.y, max(dot(rd, -nn), .05));
      const float RW = 5.2, RD = 4.6; vec2 cell = vec2(vS.x / RW, vS.y); float id = floor(cell.x), sgn = sign(dFdx(vS.x) * dot(dFdx(vWp), T) + 1e-9); vec3 o = vec3((fract(cell.x) - .5) * RW * sgn, (vS.y - .5) * 2.7, 0.); vec3 lim = vec3(RW * .5, 1.35, RD), tt = vec3((sign(r.x) * lim.x - o.x) / (r.x + 1e-5), (sign(r.y) * lim.y - o.y) / (r.y + 1e-5), RD / r.z); float t = min(tt.x, min(tt.y, tt.z)); vec3 h = o + r * t;
      float lit = .35 + .65 * step(.22, h21(vec2(id, 4.))); vec3 wallC = mix(vec3(.34, .27, .20), vec3(.20, .24, .28), step(.5, h21(vec2(id, 9.)))); vec3 room = t == tt.y ? (r.y > 0. ? vec3(1.5, 1.25, .9) * (.4 + mix(step(.8, fract(h.x * 1.1)) * step(.5, fract(h.z * .6)) * 2.2, .22, smoothstep(.008, .05, fwidth(vS.x)))) : vec3(.10, .08, .07)) : t == tt.z ? wallC * (1. + .5 * step(abs(h.y - .15), .45) * step(abs(h.x), 1.1)) : wallC * .7; room *= mix(1.1, .6, h.z / RD);
      for (int k = 0; k < 4; k++) { float z = .5 + float(k) * .85, hz = h21(vec2(id * 7. + float(k), 2.)); vec3 q = o + r * (z / r.z); if (q.z < RD && z / r.z < t) { float px = (hz - .5) * RW * .8; vec2 b = vec2(q.x - px, q.y + .45); float body = smoothstep(.24, .21, length(b * vec2(1., .42))) + smoothstep(.12, .10, length(b - vec2(0., .68))); if (body > .5 && hz > .25) { room = mix(vec3(.05, .05, .06), vec3(.35, .22, .16), step(.52, b.y)) * (.7 + hz); break; } } }
      float w = fwidth(vS.x) + .002, mull = 1. - smoothstep(.05, .05 + w, abs(fract(vS.x / 1.3 + .5) - .5) * 1.3); mull = max(mull, 1. - smoothstep(.02, .05, min(vS.y, 1. - vS.y))); diffuseColor.rgb = mix(vec3(.02), vec3(.09, .10, .11), mull); vec3 glow = room * lit * (1. - mull);`)
      .replace('#include <emissivemap_fragment>', 'totalEmissiveRadiance += glow * mix(.42, 1.7, uNt);'); };
  // Cloth that moves: banners on the back wall and flags along the roof
  K.cloth = map => { const m = new THREE.MeshStandardMaterial({ map, side: THREE.DoubleSide, roughness: .85 }); m.onBeforeCompile = s => { keyed(s); s.uniforms.uTime = v.time; s.uniforms.uWind = v.wind; s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nattribute vec2 aSway; uniform float uTime; uniform vec2 uWind;').replace('#include <begin_vertex>', '#include <begin_vertex>\n{ float k = aSway.x, p = aSway.y, ws = .5 + min(length(uWind) * .16, 1.2); transformed += normal * sin(uTime * (3.2 + ws) + p + position.y * 1.3 + position.x * .9) * k * ws + normal * sin(uTime * 1.7 + p * 1.7) * k * .6; }'); }; return m; };
  return K;
}

/** A tip-up seat with a curved back and a rolled front edge. */
const SEATS = {}; export const seat = fine => SEATS[fine ? 1 : 0] ??= seatGeometry(fine);
function seatGeometry(fine) {
  const P = [], I = [], sheet = (rows, cols, f) => { const o = P.length / 3; for (let j = 0; j <= rows; j++) for (let i = 0; i <= cols; i++) P.push(...f(i / cols * 2 - 1, j / rows)); for (let j = 0; j < rows; j++) for (let i = 0; i < cols; i++) { const a = o + j * (cols + 1) + i; I.push(a, a + 1, a + cols + 1, a + 1, a + cols + 2, a + cols + 1); } };
  if (!fine) { sheet(1, 1, (u, v) => [u * .225, .43 + v * .36, -.16 - v * .06]); sheet(1, 1, (u, v) => [u * .225, .415, -.17 + v * .40]); } else {
  sheet(3, 4, (u, v) => [u * .225, .43 + v * .36 - .02 * u * u, -.16 - v * .06 + u * u * .045]); sheet(3, 4, (u, v) => [u * .225, .415 + .02 * u * u - (v > .7 ? (v - .7) * .16 : 0), -.17 + v * .40]); sheet(1, 1, (u, v) => [u * .03, v * .41, -.12]); }
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); g.setIndex(I); g.computeVertexNormals(); return g;
}

/** What makes one club's home different from the next. */
export function plan(team) {
  let h = 7; for (const c of team.id || team.name) h = (h * 31 + c.charCodeAt(0)) % 9973; const r = makeRng(h * 17 + 3);
  return { key: team.id || team.name, roof: h % 3, bays: r.pick([5.4, 6.2, 7]), aisle: r.pick([11, 12.5, 14]), pattern: h % 4, steel: r.pick(['#d9dee1', '#f2f3f1', '#5c666d', '#39424a']), seed: h };
}

export function buildBowl(v, team, away) {
  const g = new THREE.Group(), K = kit(v), p = plan(team), rng = makeRng(p.seed), S = new Soup(), D = new Soup(), pri = new THREE.Color(team.primary), sec = new THREE.Color(team.secondary), acc = new THREE.Color(team.accent), st = rgb(p.steel), dk = [.05, .058, .066], conc = [.62, .64, .65], yel = [.85, .58, .05];
  const add = m => { g.add(m); return m; }, rows = [], tier = (d0, h0, n, dd, dh, up) => { const q = [[d0, h0 - dh]]; for (let i = 0; i < n; i++) { const d = d0 + i * dd, h = h0 + i * dh; q.push([d, h], [d + dd, h]); rows.push({ d, h, dd, dh, up, i, n }); } return q; };
  add(sweep(tier(0, 1.5, 13, .92, .44, false), K.terrace, (d, h) => 1.05 - .35 * d / 14)); add(sweep(tier(11.4, 12.2, 11, .90, .62, true), K.terrace, () => .72));

  // ---- aisles, steps and rails, then seats and people everywhere else
  const aisles = []; for (let s = p.aisle / 2; s < LEN - 2; s += p.aisle) aisles.push(s); const HALF = .62, inAisle = s => aisles.some(a => Math.abs(a - s) < HALF + .30), vom = aisles.filter((_, i) => i % 2 === 1), inVom = (s, r) => !r.up && r.i > 4 && r.i < 10 && vom.some(a => Math.abs(a - s) < 1.75);
  for (const a of aisles) for (const r of rows) { if (inVom(a, r)) continue; const q = at(a, r.d + r.dd * .25); S.box(q.x, r.h + r.dh * .25, q.z, HALF * 2, r.dh * .5, r.dd * .5, q.nx, q.nz, conc); const e = at(a, r.d + .03); S.box(e.x, r.h + r.dh * .5 + .004, e.z, HALF * 2, .012, .06, e.nx, e.nz, yel); if (r.i % 3 === 0 && r.i < r.n - 2) { const b = at(a, r.d + r.dd), t = [b.x, r.h + .95, b.z], c = at(a, r.d + r.dd * 3); S.tube([b.x, r.h, b.z], t, .024, st); S.tube(t, [c.x, r.h + r.dh * 2 + .95, c.z], .024, st); S.tube([c.x, r.h + r.dh * 2, c.z], [c.x, r.h + r.dh * 2 + .95, c.z], .024, st); } }
  const seats = [], people = []; for (const r of rows) { const k = 1 + (r.d + .4) / 40; for (let s = .5; s < LEN - .4;) { const q = at(s, r.d + r.dd * .52), corner = Math.abs(q.nx) > .02 && Math.abs(q.nz) > .02; s += .56 / (corner ? 1 + (r.d + .5) / BOWL.r : 1) * (k > 0 ? 1 : 1); if (inAisle(s) || inVom(s, r)) continue; seats.push([q.x, r.h, q.z, Math.atan2(-q.nx, -q.nz), s, r]); if (rng() < (r.up ? .78 : .93)) people.push([q.x - q.nx * .02, r.h, q.z - q.nz * .02, Math.atan2(-q.nx, -q.nz) + rng.range(-.25, .25), r.up]); } }
  const im = new THREE.InstancedMesh(seat(v.q?.hero), K.seat, seats.length), M = new THREE.Matrix4(), c = new THREE.Color(), base = pri.clone().lerp(new THREE.Color('#5f6b76'), .18), alt = sec.clone().lerp(base, .15);
  seats.forEach(([x, y, z, f, s, r], i) => { M.makeRotationY(f).setPosition(x, y, z); im.setMatrixAt(i, M); const u = r.i + (r.up ? 13 : 0), on = p.pattern === 0 ? Math.floor((s + u * .9) / 7) % 3 === 0 : p.pattern === 1 ? u % 6 < 2 : p.pattern === 2 ? Math.abs((s % 26) - 13) < 13 - u * .9 && u % 24 < 14 : rng() < u / 30; c.copy(on ? alt : base).multiplyScalar(rng.range(.82, 1.06)); im.setColorAt(i, c); }); im.frustumCulled = false; im.receiveShadow = true; add(im); v.seatIM = im;
  v.crowds = v.crowds.filter(q => !q.bowl); v.crowdMesh(g, people); v.crowds[v.crowds.length - 1].bowl = true;
  for (const a of vom) { const q = at(a, 6.4), y = 1.5 + 5 * .44, w = 3.2, h = 2.5; D.box(q.x, y + h / 2 - .2, q.z, w - .3, h - .1, 3.0, q.nx, q.nz, [.012, .013, .016]); for (const s of [-1, 1]) { const e = at(a + s * w / 2, 6.3); S.box(e.x, y + h / 2 - .1, e.z, .22, h + .3, 3.5, q.nx, q.nz, conc); } const t = at(a, 6.3); S.box(t.x, y + h + .02, t.z, w + .22, .2, 3.5, q.nx, q.nz, conc); const f = at(a, 4.52); D.box(f.x, y + h + .02, f.z, 1.7, .3, .06, q.nx, q.nz, [acc.r, acc.g, acc.b]); for (const s of [-1, 0, 1]) { const e = at(a + s * 1.5, 7.95); S.tube([e.x, y + h, e.z], [e.x, y + h + 1.05, e.z], .022, st); } const A = at(a - 1.5, 7.95), Bb = at(a + 1.5, 7.95); S.tube([A.x, y + h + 1.05, A.z], [Bb.x, y + h + 1.05, Bb.z], .024, st); }

  // ---- front wall, rail and the step between tiers
  add(sweep([[-.12, 0], [-.12, 1.1], [.10, 1.1], [.10, 1.0]], K.wall, () => 1)); for (const [d, y, h, gap] of [[0, 1.1, .42, 2.4], [11.25, 11.72, .95, 1.8]]) { const n = ring(d); for (let i = 1; i < n.length; i++) S.tube([n[i - 1][0], y + h, n[i - 1][1]], [n[i][0], y + h, n[i][1]], .032, st); for (let s = .2; s < LEN; s += gap) { const q = at(s, d); S.tube([q.x, y, q.z], [q.x, y + h, q.z], .02, st, 5); } }
  add(sweep([[12.35, 7.95], [12.35, 10.72]], K.suite)); add(sweep([[12.35, 10.72], [11.0, 10.86], [11.0, 11.72], [11.4, 11.72]], K.dark)); add(sweep([[11.96, 6.35], [12.0, 7.97], [12.35, 7.97]], K.dark)); v.ribbon.geometry.dispose(); v.ribbon.geometry = sweep([[10.96, 10.92], [10.96, 11.66]], K.dark).geometry; add(v.ribbon);
  for (let s = 1; s < LEN; s += 5.2) { const q = at(s, 12.1); S.box(q.x, 9.3, q.z, .16, 2.8, .3, q.nx, q.nz, [.3, .33, .35]); }

  // ---- back wall: piers, louvres and a lit concourse slot
  add(sweep([[21.2, 18.35], [21.3, 19.6]], K.wall, () => .62)); add(sweep([[21.3, 19.6], [21.5, 19.9], [21.5, 24.6]], K.dark, (d, h) => h > 20 ? .5 : .8)); add(sweep([[21.8, 0], [21.8, 25]], K.wall, () => .85));
  for (let s = 1; s < LEN; s += .9) { const q = at(s, 21.38); D.box(q.x, 22.2, q.z, .11, 4.4, .26, q.nx, q.nz, [.16, .18, .20]); } for (let s = p.bays / 2; s < LEN; s += p.bays) { const q = at(s, 21.15); S.box(q.x, 21.4, q.z, .5, 6.4, .6, q.nx, q.nz, conc); }

  // ---- roof
  const lip = BOWL.lip, back = 22.6, lattice = p.roof !== 2, yL = 22.9, yB = p.roof === 1 ? 28.4 : 26.8, Y = d => yL + (yB - yL) * (d - lip) / (back - lip);
  add(sweep([[11, Y(11)], [back, Y(back)]], K.roof, () => .62)); add(sweep([[back, Y(back) + .22], [11, Y(11) + .22]], K.roof)); add(sweep([[lip + .1, Y(lip)], [8.5, Y(8.5)], [11, Y(11)]], K.glaze)); add(sweep([[lip, Y(lip) - .3], [lip, Y(lip) + .5], [lip + .35, Y(lip) + .5], [lip + .35, Y(lip) - .3], [lip, Y(lip) - .3]], K.steel)); add(sweep([[back, Y(back) - .4], [back + .3, Y(back) + .6]], K.steel));
  v.lampStrip.geometry.dispose(); v.lampStrip.geometry = sweep([[lip + .45, Y(lip) - .28], [lip + .75, Y(lip) - .26]], K.lamp).geometry; add(v.lampStrip);
  for (const d of [8.6, 11, 14, 17, 20]) { const n = ring(d), y = Y(d) - .16; for (let i = 1; i < n.length; i++) S.tube([n[i - 1][0], y, n[i - 1][1]], [n[i][0], y, n[i][1]], .07, st, 5); }
  for (let s = p.bays / 2; s < LEN; s += p.bays) { // one truss a bay: three chords laced together
    const N = 7, dep = k => lerp(.5, 2.1, k / N), P = (k, o, low) => { const q = at(s, lerp(lip + .3, back - .6, k / N)); return [q.x + q.nz * o, Y(lerp(lip + .3, back - .6, k / N)) - .22 - (low ? dep(k) : 0), q.z - q.nx * o]; };
    if (lattice) for (let k = 0; k < N; k++) { for (const o of [-.42, .42]) { S.tube(P(k, o), P(k + 1, o), .065, st); S.tube(P(k, o), P(k, 0, 1), .038, st, 5); S.tube(P(k, 0, 1), P(k + 1, o), .038, st, 5); } S.tube(P(k, 0, 1), P(k + 1, 0, 1), .085, st); S.tube(P(k, -.42), P(k, .42), .034, st, 5); }
    else for (let k = 0; k < N; k++) { const a = P(k, 0), b = P(k + 1, 0); S.tube(a, b, .20, st, 9); if (k % 2) S.tube([a[0], a[1] - .2, a[2]], at(s, 21).p(0, 18.6), .07, st); }
    const q = at(s, 21); S.tube([q.x, 18.4, q.z], [q.x, Y(21) - .3, q.z], .19, st, 10); S.tube([q.x, 20.9, q.z], at(s, 16.4).p(0, Y(16.4) - 1.5), .11, st);
    if (p.roof === 1) { const m = at(s, 23.4), top = [m.x, 38, m.z]; S.tube([m.x, 0, m.z], top, .24, st, 10); for (const d of [8, 13, 18]) S.tube(top, at(s, d).p(0, Y(d) + .2), .075, st, 5); S.tube(top, at(s, 30).p(0, 0), .08, st, 5); }
    // Lamps and speakers hung from the lip
    const h = at(s, lip + 1.1); S.box(h.x, Y(lip) - .75, h.z, 1.5, .10, .5, h.nx, h.nz, st); for (const o of [-.5, 0, .5]) { const e = at(s + o, lip + .85); D.box(e.x, Y(lip) - 1.0, e.z, .42, .46, .30, h.nx, h.nz, [.10, .11, .12]); } if (Math.round(s / p.bays) % 3 === 0) for (let k = 0; k < 5; k++) { const e = at(s + p.bays * .5, lip + 1.6 + k * k * .035); D.box(e.x, Y(lip) - 1.0 - k * .33, e.z, 1.0, .30, .55, h.nx, h.nz, dk); }
  }
  const lamps = new THREE.InstancedMesh(new THREE.CircleGeometry(.17, 14), K.lamp2 ??= new THREE.MeshBasicMaterial({ color: '#fff', toneMapped: false }), 400); let n = 0; const o3 = new THREE.Object3D(); for (let s = p.bays / 2; s < LEN; s += p.bays) for (const o of [-.5, 0, .5]) { const e = at(s + o, lip + .68); o3.position.set(e.x, Y(lip) - 1.0, e.z); o3.lookAt(0, 0, e.z * .5); o3.updateMatrix(); if (n < 400) lamps.setMatrixAt(n++, o3.matrix); } lamps.count = n; lamps.frustumCulled = false; add(lamps);

  // ---- banners down the back wall, flags on the roof
  const cv = document.createElement('canvas'); cv.width = 1024; cv.height = 512; const x = cv.getContext('2d'), words = [team.name, String(1950 + p.seed % 60), team.city || team.name, team.abbr || team.name.slice(0, 3)]; words.forEach((t, i) => { const X = i * 256; x.fillStyle = i % 2 ? team.secondary : team.primary; x.fillRect(X, 0, 256, 512); x.fillStyle = i % 2 ? team.primary : team.secondary; if (i % 2 === 0) { x.beginPath(); x.moveTo(X, 512); x.lineTo(X + 256, 390); x.lineTo(X + 256, 512); x.fill(); } else x.fillRect(X, 440, 256, 26); x.save(); x.translate(X + 128, 236); x.rotate(-Math.PI / 2); x.textAlign = 'center'; x.textBaseline = 'middle'; let fs = 120; x.font = `italic 900 ${fs}px Archivo, Arial, sans-serif`; fs *= Math.min(1, 400 / x.measureText(t.toUpperCase()).width); x.font = `italic 900 ${fs}px Archivo, Arial, sans-serif`; x.fillStyle = i % 2 ? team.primary : team.secondary; x.fillText(t.toUpperCase(), 0, 0); x.restore(); }); const tex = new THREE.CanvasTexture(cv); tex.colorSpace = THREE.SRGBColorSpace; tex.anisotropy = 8;
  { const P = [], U = [], Nn = [], A = [], I = [], cloth = (q, w, h, y, k, sway, pole, flip) => { const o = P.length / 3, nx = 5, ny = 7; for (let j = 0; j <= ny; j++) for (let i = 0; i <= nx; i++) { const a = i / nx, b = j / ny; const e = pole ? [q.x + q.nz * a * w * flip, y - b * h, q.z - q.nx * a * w * flip] : [q.x + q.nz * (a - .5) * w, y - b * h, q.z - q.nx * (a - .5) * w]; P.push(...e); Nn.push(-q.nx, 0, -q.nz); U.push((k + (pole ? .02 + b * .5 : 1 - a)) / 4, pole ? .02 + a * .2 : 1 - b); A.push(pole ? sway * a : sway * b, q.x + q.z); } for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const a = o + j * (nx + 1) + i; I.push(a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1); } };
    let i = 0; for (let s = p.bays; s < LEN; s += p.bays) cloth(at(s, 21.0), 2.7, 4.6, 24.4, i++ % 4, .10, false); i = 0; for (let s = 3; s < LEN; s += p.bays * 2) { const q = at(s, back + .1), y = Y(back) + 6.2; S.tube([q.x, Y(back), q.z], [q.x, y + .1, q.z], .05, st, 6); cloth(q, 3.2, 1.9, y, i++ % 2 * 2, .34, true, 1); }
    const G = new THREE.BufferGeometry(); G.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); G.setAttribute('normal', new THREE.Float32BufferAttribute(Nn, 3)); G.setAttribute('uv', new THREE.Float32BufferAttribute(U, 2)); G.setAttribute('aSway', new THREE.Float32BufferAttribute(A, 2)); G.setIndex(I); add(new THREE.Mesh(G, K.cloth(tex))).frustumCulled = false; }

  // ---- pitch side: board housings, camera platforms, the big screen's frame
  const bd = ring(-2.1), hb = ring(-1.72); for (let i = 1; i < bd.length; i++) { D.quad([bd[i - 1][0], 1.02, bd[i - 1][1]], [bd[i][0], 1.02, bd[i][1]], [hb[i][0], 1.02, hb[i][1]], [hb[i - 1][0], 1.02, hb[i - 1][1]], [.09, .10, .11]); D.quad([hb[i - 1][0], 1.02, hb[i - 1][1]], [hb[i][0], 1.02, hb[i][1]], [hb[i][0], .05, hb[i][1]], [hb[i - 1][0], .05, hb[i - 1][1]], [.07, .08, .09]); }
  for (const s of [22, LEN / 2 - 12, LEN / 2 + 12, LEN - 22, 52, LEN - 52]) { const q = at(s, -1.1), T = [q.x, 1.52, q.z], fw = [-q.nx, -q.nz]; for (const a of [0, 2.1, 4.2]) S.tube([T[0], T[1] - .1, T[2]], [T[0] + Math.cos(a) * .52, .02, T[2] + Math.sin(a) * .52], .025, dk, 6); D.box(T[0], T[1] + .10, T[2], .26, .32, .62, fw[0], fw[1], [.06, .065, .07]); D.box(T[0] + fw[0] * .20, T[1] + .34, T[2] + fw[1] * .20, .12, .14, .30, fw[0], fw[1], [.10, .10, .11]); S.tube([T[0] + fw[0] * .30, T[1] + .10, T[2] + fw[1] * .30], [T[0] + fw[0] * .74, T[1] + .10, T[2] + fw[1] * .74], .115, dk, 14); S.tube([T[0] - fw[0] * .3, T[1], T[2] - fw[1] * .3], [T[0] - fw[0] * .75, T[1] - .15, T[2] - fw[1] * .75], .018, dk, 5); }
  for (const sx of [-1, 1]) { for (const o of [0, 1.3]) S.tube([sx * (12.9 + o), Y(back) - 2, 68.4], [sx * (12.9 + o), 34.4, 67.2], .16, st, 9); for (let k = 0; k < 7; k++) S.tube([sx * 12.9, 23.6 + k * 1.55, 68.2], [sx * 14.2, 24.4 + k * 1.55, 68.1], .06, st, 5); } for (const y of [33.6, 34.4]) S.tube([-14.2, y, 67.3], [14.2, y, 67.3], .12, st, 8); for (let k = 0; k < 18; k++) S.tube([-14 + k * 1.56, k % 2 ? 33.6 : 34.4, 67.3], [-14 + (k + 1) * 1.56, k % 2 ? 34.4 : 33.6, 67.3], .05, st, 5);
  add(S.mesh(K.steel)); add(D.mesh(K.dark2 ??= std('#fff', .55))); g.userData.free = () => { g.traverse(o => { if (o.geometry && o !== v.seatIM && o !== v.ribbon && o !== v.lampStrip) o.geometry.dispose(); }); tex.dispose(); }; g.userData.key = p.key; return g;
}
