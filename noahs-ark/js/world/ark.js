// The ark. About 1,900 planks in one draw call, each with a build order, so work on the ark is the ark appearing.
// Proportions are Genesis 6:15 exactly: 300 x 50 x 30 cubits, with 1 cubit = 0.24 m here.
import * as THREE from '../../vendor/three.module.min.js';
import { patch } from './atmos.js';
import { Geo } from './geo.js';
import { hash, smooth } from './noise.js';
import { PLACES, HOME_Y } from './terrain.js';
export const L = 72, W = 12, H = 7.2, LIFT = .9;
const V = THREE.Vector3, DOOR = 1.8, DOORH = 4.5;
const hull = (u, v) => new V(u * L / 2 * (.972 + .028 * v), v * H, W / 2 * (.8 + .2 * smooth(0, .4, v)) * (1 - .5 * Math.pow(Math.abs(u), 10)));
export class Ark {
  constructor(scene) {
    this.g = new THREE.Group(); this.g.position.set(PLACES.ark[0], HOME_Y + LIFT, PLACES.ark[1]); scene.add(this.g); this.base = this.g.position.clone();
    const P = []; const M = new THREE.Matrix4(), bas = new THREE.Matrix4();
    const plank = (a, b, up, h, t, ord, out = 1, tint = 1) => { const x = b.clone().sub(a), l = x.length(); x.normalize(); const z = new V().crossVectors(x, up).normalize(), y = new V().crossVectors(z, x).normalize(); M.makeBasis(x, y, z).multiply(bas.makeScale(l, h, t)).setPosition(a.clone().add(b).multiplyScalar(.5)); P.push({ m: M.clone(), ord, out, tint: tint * (.82 + hash(P.length, 3) * .36), l, h, t }); };
    const Y = new V(0, 1, 0), mir = p => new V(p.x, p.y, -p.z);
    const R = 27; for (let i = 0; i < R; i++) { const u = -1 + 2 * i / (R - 1), o = Math.abs(u) * .9 + .04, pts = [0, .33, .66, 1].map(v => hull(u, v)); pts.forEach(p => p.z -= .16); // ribs
      for (let k = 0; k < 3; k++) { plank(pts[k], pts[k + 1], new V(1, 0, 0), .24, .24, o + k * .02, 0, .8); plank(mir(pts[k]), mir(pts[k + 1]), new V(1, 0, 0), .24, .24, o + k * .02, 0, .8); } for (const k of [0, 1, 2]) plank(mir(pts[k]), pts[k], Y, .22, .22, o + .01, 0, .75); }
    for (const z of [-2.6, 0, 2.6]) for (let i = 0; i < 8; i++) plank(new V(-L / 2 * .96 + i * L * .12, -.16, z), new V(-L / 2 * .96 + (i + 1) * L * .12, -.16, z), Y, .34, .34, i * .02, 0, .7);
    const rows = 13, seg = 26; for (let r = 0; r < rows; r++) for (let s = 0; s < seg; s++) for (const side of [1, -1]) { // strakes
      const v0 = r / rows, v1 = (r + 1) / rows, vm = (v0 + v1) / 2, off = (r % 2) * .5; let u0 = -1 + 2 * (s + off - .25) / seg, u1 = u0 + 2 / seg; u0 = Math.max(-1, u0); u1 = Math.min(1, u1); if (u1 - u0 < .01) continue;
      const st = 1 + Math.min(2, Math.floor(r / rows * 3)), inS = (r % (rows / 3)) / (rows / 3), ord = st + .04 + (inS * .8 + (Math.abs(s - seg / 2) / seg) * .3) * .9;
      const go = (a, b) => { const A = hull(a, vm), B = hull(b, vm), U = hull((a + b) / 2, v1).sub(hull((a + b) / 2, v0)); if (side < 0) { A.z *= -1; B.z *= -1; U.z *= -1; } plank(A, B, U, H / rows * .985, .16, ord); };
      const d = DOOR / (L / 2 * .97); if (side > 0 && vm * H < DOORH && u0 < d && u1 > -d) { if (u0 < -d) go(u0, -d); if (u1 > d) go(d, u1); } else go(u0, u1); }
    for (let r = 0; r < rows; r++) for (const e of [1, -1]) for (let k = 0; k < 3; k++) { const vm = (r + .5) / rows, c = hull(e, vm), z0 = -c.z + k * c.z * 2 / 3; plank(new V(c.x, c.y, z0), new V(c.x, c.y, z0 + c.z * 2 / 3), Y, H / rows * .985, .16, 1 + Math.min(2, Math.floor(r / rows * 3)) + .3 + (r % 4.3) / 4.3 * .6); }
    for (let d = 0; d < 3; d++) for (let s = 0; s < 36; s++) for (let k = 0; k < 2; k++) { const x0 = -L / 2 * .95 + s * L * .95 / 36, w = hull((x0 + 1) / (L / 2), .3 + d * .2).z - .25; plank(new V(x0 + .95, d * H / 3 + .1, k ? 0 : -w), new V(x0 + .95, d * H / 3 + .1, k ? w : 0), Y, .1, 1.86, d + 1 + .1 + Math.abs(s - 18) / 18 * .7, 0, .9); }
    for (let d = 0; d < 3; d++) for (let s = 1; s < 16; s++) for (const q of [1, -1]) { const x = -L / 2 + s * L / 16, w = hull(x / (L / 2), .3 + d * .25).z - .3; if (q > 0 && Math.abs(x) < 3) continue; for (let r = 0; r < 3; r++) plank(new V(x, d * H / 3 + .5 + r * .66, q * 1.2), new V(x, d * H / 3 + .5 + r * .66, q * w), Y, .62, .09, 4 + (d * 16 + s) / 48 * .95, 0, 1.1); plank(new V(x, d * H / 3 + 1.1, q * 1.2), new V(Math.min(L / 2 * .94, x + L / 16), d * H / 3 + 1.1, q * 1.2), Y, 1.3, .07, 4 + (d * 16 + s + .5) / 48 * .95, 0, 1.05); }
    const RH = 1.7, G = .48; for (let s = 0; s < 27; s++) { const u = -1 + 2 * s / 26, p = hull(u, 1); for (const q of [1, -1]) plank(new V(p.x, H, q * (p.z - .1)), new V(p.x, H + G, q * (p.z - .1)), new V(1, 0, 0), .2, .2, 5.02 + Math.abs(u) * .2, 0, .8); }
    for (let s = 0; s < 40; s++) for (const q of [1, -1]) { const u = -1.012 + 2.024 * (s + .5) / 40, w = (hull(Math.max(-1, Math.min(1, u)), 1).z + .55), x = u * L / 2; for (let k = 0; k < 3; k++) { const a = k / 3, b = (k + 1.06) / 3, f = t => new V(x, H + G - .12 + RH * t + .03 * (k), q * w * (1 - t)); plank(f(a), f(Math.min(1, b)), new V(1, 0, 0), L * 1.012 / 40 * .985, .12, 5.2 + (Math.abs(s - 20) / 20 * .55 + k * .1), 2, .92); } }
    for (let s = 0; s < 18; s++) { const x = -L / 2 + s * L / 18; plank(new V(x, H + G + RH, 0), new V(x + L / 18, H + G + RH, 0), Y, .2, .5, 5.9 + s / 180, 2, .7); }
    for (const x of [-1, 1]) plank(new V(x * (DOOR + .12), .1, W / 2 * .99), new V(x * (DOOR + .12), DOORH + .3, W / 2 + .06), new V(1, 0, 0), .34, .3, 6.05, 1, .65); plank(new V(-DOOR - .3, DOORH + .32, W / 2 + .06), new V(DOOR + .3, DOORH + .32, W / 2 + .06), Y, .34, .32, 6.1, 1, .65);
    const n = P.length, g = new THREE.BoxGeometry(1, 1, 1), ord = new Float32Array(n * 2), dim = new Float32Array(n * 4); this.uP = { value: 0 }; this.uIn = { value: 0 }; this.uOut = { value: 0 };
    const mat = this.mat = patch(new THREE.MeshLambertMaterial({ color: '#c48a4e' }), {
      uniforms: { uProg: this.uP, uPin: this.uIn, uPout: this.uOut }, vPars: 'attribute vec2 aO; attribute vec4 aD; uniform float uProg; varying vec4 vK; varying vec3 vL; varying vec3 vN2; varying float vX;',
      vPos: /* glsl */`float tt=clamp((uProg-aO.x)*26.,0.,1.); transformed*=smoothstep(0.,.25,tt); vK=vec4(aD.w,aO.y,uProg-aO.x,fract(aD.w*37.7)); vL=position*aD.xyz; vN2=normal; vX=instanceMatrix[3].x/72.+.5;`,
      fPars: 'uniform float uPin,uPout; uniform sampler2D uNoise; varying vec4 vK; varying vec3 vL; varying vec3 vN2; varying float vX;',
      fCol: /* glsl */`vec2 uv=abs(vN2.y)>.5?vL.xz:vL.xy; vec2 o=vec2(vK.w*7.,vK.w*13.); float g1=texture2D(uNoise,uv*vec2(.10,1.7)+o).g, g2=texture2D(uNoise,uv*vec2(.45,5.)+o).r; float g3=texture2D(uNoise,uv*.25+o).r;
        vec3 w=diffuseColor.rgb*vK.x*(.55+g1*.55+g2*.35); w=mix(w,w*vec3(1.12,.92,.74),g3); 
        float isOut=step(.5,vK.y); float pr=isOut>.5?uPout:uPin; float edge=texture2D(uNoise,vec2(vX*9.,vL.y*.4+vK.w)).r*.06; float p=smoothstep(vX-.02+edge,vX+.01+edge,pr*1.12); w=mix(w,vec3(.052,.034,.025)*(.7+g1*.9)*(1.+vK.x*.4),p*(vK.y>1.5?.8:.86)); vPk=p;
        diffuseColor.rgb=w*(.8+.2*smoothstep(0.,.05,vK.z));`,
      fLit: /* glsl */`{ vec3 V=normalize(vViewPosition); outgoingLight+=uSunCol*vPk*pow(max(dot(normal,normalize(V+(viewMatrix*vec4(uSunDir,0.)).xyz)),0.),26.)*.35; }`,
    });
    const obc = mat.onBeforeCompile; mat.onBeforeCompile = sh => { obc(sh); sh.fragmentShader = sh.fragmentShader.replace('void main() {', 'float vPk;\nvoid main() {'); };
    const im = this.im = new THREE.InstancedMesh(g, mat, n); P.forEach((p, i) => { im.setMatrixAt(i, p.m); ord[i * 2] = p.ord; ord[i * 2 + 1] = p.out; dim.set([p.l, p.h, p.t, p.tint], i * 4); }); g.setAttribute('aO', new THREE.InstancedBufferAttribute(ord, 2)); g.setAttribute('aD', new THREE.InstancedBufferAttribute(dim, 4));
    const dm = new THREE.MeshDepthMaterial({ depthPacking: THREE.RGBADepthPacking }); dm.onBeforeCompile = sh => { sh.uniforms.uProg = this.uP; sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nattribute vec2 aO; uniform float uProg;').replace('#include <begin_vertex>', '#include <begin_vertex>\n transformed*=step(aO.x,uProg);'); };
    im.customDepthMaterial = dm; im.castShadow = im.receiveShadow = true; im.frustumCulled = false; this.g.add(im); this.planks = n; this.ords = P.map(p => ({ o: p.ord, p: new V().setFromMatrixPosition(p.m) })).sort((a, b) => a.o - b.o);
    // door, hinged at its foot so it is also the ramp
    const dg = new Geo(); for (let i = 0; i < 7; i++) dg.box(.5, 4.9, .14, { at: [-1.53 + i * .51, 2.45, 0], color: i % 2 ? '#8e5f34' : '#9d6a3b', jitter: .15 }); for (const y of [.5, 1.5, 2.5, 3.5, 4.4]) dg.box(3.5, .16, .12, { at: [0, y, .12], color: '#6b4526' });
    this.vm = patch(new THREE.MeshLambertMaterial({ vertexColors: true, side: THREE.DoubleSide }), {}); this.door = new THREE.Mesh(dg.done(), this.vm); this.door.position.set(0, .12, W / 2 * .93 + .12); this.door.castShadow = this.door.receiveShadow = true; this.g.add(this.door); this.setDoor(1);
    const lamp = new THREE.Mesh(new THREE.PlaneGeometry(3.4, 4.2), new THREE.MeshBasicMaterial({ color: new THREE.Color(1.5, .75, .28), transparent: true, opacity: .0, depthWrite: false })); lamp.position.set(0, 2.3, W / 2 * .55); this.g.add(lamp); this.lamp = lamp;
    const dark = new THREE.Mesh(new THREE.BoxGeometry(L * .9, H * .93, W * .1), new THREE.MeshBasicMaterial({ color: '#0b0705' })); dark.position.y = H * .47; this.g.add(dark); this.dark = dark;
    const sc = new Geo(), pole = '#a98253'; for (const q of [1, -1]) { const z = q * (W / 2 + 1.5); for (let x = -33; x <= 33; x += 6) { if (q > 0 && Math.abs(x) < 4) continue; for (const o of [-.7, .7]) sc.between([x, -LIFT - .2, z + o], [x, 6.6, z + o], .08, .06, { color: pole }, 5); if (x < 33 && !(q > 0 && x < 4 && x > -9)) { for (const y of [2.1, 4.6]) { sc.box(6.1, .08, 1.3, { at: [x + 3, y, z], color: '#9a7446', jitter: .2 }); for (const o of [-.75, .75]) sc.between([x, y - .1, z + o], [x + 6, y - .1, z + o], .05, .05, { color: pole }, 4); } sc.between([x, -.8, z + q * .8], [x + 6, 4.4, z + q * .8], .05, .05, { color: pole }, 4); } } }
    for (const x of [-20, 15]) { for (let k = 0; k < 12; k++) sc.box(.7, .06, .08, { at: [x, -.5 + k * .42, W / 2 + 2.9 - k * .05], color: pole }); for (const o of [-.35, .35]) sc.between([x + o, -LIFT, W / 2 + 2.95], [x + o, 4.7, W / 2 + 2.3], .045, .045, { color: pole }, 4); }
    this.scaf = new THREE.Mesh(sc.done(), this.vm); this.scaf.castShadow = this.scaf.receiveShadow = true; this.g.add(this.scaf);
    const bl = new Geo(); for (let x = -32; x <= 32; x += 8) for (const z of [-3.4, 0, 3.4]) bl.box(.7, LIFT + .2, .9, { at: [x, -LIFT / 2 - .2, z], color: '#6d5138', jitter: .2 }); this.blocks = new THREE.Mesh(bl.done(), this.vm); this.blocks.castShadow = true; this.blocks.position.copy(this.g.position); scene.add(this.blocks);
    const fd = new Geo(); for (let i = 0; i < 26; i++) { const x = (i % 2 ? 1 : -1) * (3.4 + (i % 7) * .75), z = W / 2 + 1.1 + (i % 3) * .7; i % 3 ? fd.ball(.36, { at: [x, -LIFT + .3 + (i > 17 ? .5 : 0), z], scale: [1, .85, .8], color: '#cdb27c', jitter: .2 }) : fd.cyl(.2, .28, .66, { at: [x, -LIFT + .33, z], color: '#b8693e', jitter: .15 }); } this.food = new THREE.Mesh(fd.done(), this.vm); this.food.castShadow = true; this.g.add(this.food);
    this.shown = 0;
  }
  setDoor(open) { this.open = open; this.door.rotation.x = open * 1.87; this.door.position.y = .12; }
  sync(prog, dt) { // prog = stage + fraction
    this.shown += (prog - this.shown) * Math.min(1, dt * 4); if (Math.abs(prog - this.shown) > 2) this.shown = prog; const p = this.shown; this.uP.value = Math.min(p, 7); this.uIn.value = Math.min(1, Math.max(0, p - 7)); this.uOut.value = Math.min(1, Math.max(0, p - 8));
    this.door.visible = p > 6.15; this.scaf.visible = p < 8.98 && prog < 9; this.food.visible = p > 9.02; this.food.scale.setScalar(Math.min(1, Math.max(.01, (p - 9) * 1.3))); this.dark.visible = p > 3.2; this.lamp.material.opacity = Math.max(0, Math.min(.85, p - 6));
  }
  // where the work is happening right now, for sparks and for placing workers
  spot(prog, out = new V()) { let lo = 0, hi = this.ords.length - 1; const o = Math.min(prog, 6.99); while (lo < hi) { const m = (lo + hi) >> 1; if (this.ords[m].o < o) lo = m + 1; else hi = m; } out.copy(this.ords[lo].p).add(this.g.position); if (prog > 7) out.set(this.g.position.x - L / 2 + ((prog % 1) * L), this.g.position.y + 2, this.g.position.z + W / 2); return out; }
}
