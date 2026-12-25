import * as THREE from '../../vendor/three.module.min.js';
import { G, patch } from './atmos.js';
import { fbm, vnoise, smooth, lerp } from './noise.js';

export const MAP = 360, HALF = MAP / 2, N = 256, HOME_Y = 5, WATER_Y = 2, EDGE = 148;
// x east, z south. Every place the player can go.
export const PLACES = {
  home: [0, 4], ark: [0, -20], tents: [-37, 6], altar: [40, 4], field: [-40, 32], well: [-22, 10],
  jabal: [6, 98], tubal: [66, 46], pits: [96, 76], flax: [-74, 22], caravan: [44, 34], ararat: [4, -116],
};
export const BIOME = [ // id, x, z, radius, height, relief, ground colour, dry colour, grass density
  ['meadow',   0,   0,  62, 5.0, .5, '#7d934a', '#a5a05c', 1.0],
  ['meadow',   8, 100,  46, 5.6, 3., '#84994c', '#ada462', 1.0],
  ['forest',  78, -70,  50, 8.0, 5., '#5a7842', '#707c48', .75],
  ['savannah',122,  8,  46, 5.4, 2., '#b89d5c', '#cbb072', .8],
  ['desert',  98,  88,  46, 5.8, 5., '#dcb173', '#e6c48b', .02],
  ['jungle', -82,  92,  50, 6.0, 5., '#4a6f3e', '#5d7f48', .9],
  ['wetland',-112,  4,  44, 1.4, 1.6,'#6d8f45', '#7e9450', .7],
  ['mountain',-8,-122,  60, 22., 15.,'#7f8467', '#8d8a78', .22],
];
export const PATHS = [[[0, 8], [27, 13], [29, 52], [6, 96]], [[27, 13], [40, 26], [64, 46], [94, 74]], [[-6, 12], [-40, 16], [-72, 22]], [[20, 6], [46, -20], [70, -52]], [[-30, 34], [-52, 62], [-76, 84]], [[40, 24], [80, 18], [118, 8]], [[-34, 0], [-40, -44], [-22, -84]]];
const RIVER = [[-40, -112], [-58, -86], [-70, -58], [-92, -34], [-112, -4]];
const segD = (x, z, L) => { let m = 1e9; for (let i = 0; i < L.length - 1; i++) { const [ax, az] = L[i], [bx, bz] = L[i + 1], dx = bx - ax, dz = bz - az, t = Math.min(1, Math.max(0, ((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz))); m = Math.min(m, Math.hypot(x - ax - dx * t, z - az - dz * t)); } return m; };

export class Terrain {
  constructor() {
    const S = N + 1, H = this.H = new Float32Array(S * S), W = this.W = new Float32Array(S * S * BIOME.length), cd = new Uint8Array(S * S * 4), wk = new Float32Array(BIOME.length);
    const cols = BIOME.map(b => [new THREE.Color(b[6]), new THREE.Color(b[7])]), rock = new THREE.Color('#8a7f70'), snow = new THREE.Color('#f2f6fb'), sand = new THREE.Color('#c9b384'), path = new THREE.Color('#b08d5c'), pitch = new THREE.Color('#1c1815'), soil = new THREE.Color('#8a5f38'), col = new THREE.Color();
    for (let j = 0; j < S; j++) for (let i = 0; i < S; i++) {
      const x = (i / N - .5) * MAP, z = (j / N - .5) * MAP, k = j * S + i, wx = x + (fbm(x * .02, z * .02, 3, 5) - .5) * 46, wz = z + (fbm(x * .02, z * .02, 3, 8) - .5) * 46;
      let sum = 0; BIOME.forEach((b, n) => { const d = Math.hypot((n ? wx : x) - b[1], (n ? wz : z) - b[2]) / b[3]; wk[n] = Math.exp(-d * d * 2.6) * (n ? 1 : 3); sum += wk[n]; });
      let h = 0; const rid = 1 - Math.abs(fbm(x * .022, z * .022, 5, 31) * 2 - 1), f = fbm(x * .035, z * .035, 4, 12) - .5;
      BIOME.forEach((b, n) => { const w = W[k * BIOME.length + n] = wk[n] / sum; const rel = b[0] === 'mountain' ? (rid * rid - .45) * b[5] * 1.7 : b[0] === 'desert' ? (1 - Math.abs(Math.sin((x * .7 + z) * .07 + f * 5))) * b[5] * .7 - 1 : f * b[5] * 2; h += w * (b[4] + rel); });
      const r = Math.hypot(x, z), rim = smooth(EDGE - 2, HALF + 8, r); h += rim * rim * (13 + rid * 17);
      const home = smooth(66, 48, Math.hypot(x, z + 2) + f * 6); h = lerp(h, HOME_Y, home);
      const a = PLACES.ararat, ar = smooth(26, 14, Math.hypot((x - a[0]) * .37, z - a[1])); h = lerp(h, 27, ar);
      for (const p of ['jabal', 'tubal']) h = lerp(h, 6, smooth(20, 9, Math.hypot(x - PLACES[p][0], z - PLACES[p][1])));
      h = lerp(h, 5.4, smooth(17, 10, Math.hypot(x - PLACES.pits[0], z - PLACES.pits[1])));
      const lake = Math.hypot((wx + 120) * .8, wz - 2); h = lerp(h, -2.6, smooth(27, 10, lake)); h = lerp(h, Math.min(h, .7), smooth(9, 2.6, segD(x, z, RIVER) + f * 4));
      H[k] = h;
    }
    for (let j = 0; j < S; j++) for (let i = 0; i < S; i++) {
      const x = (i / N - .5) * MAP, z = (j / N - .5) * MAP, k = j * S + i, h = H[k], n1 = fbm(x * .05, z * .05, 3, 77), n2 = vnoise(x * .4, z * .4, 6);
      let r = 0, g = 0, b = 0, dens = 0; BIOME.forEach((B, n) => { const w = W[k * BIOME.length + n], c = cols[n], t = smooth(.35, .65, n1); r += w * lerp(c[0].r, c[1].r, t); g += w * lerp(c[0].g, c[1].g, t); b += w * lerp(c[0].b, c[1].b, t); dens += w * B[8]; }); col.setRGB(r, g, b);
      const e = MAP / N, hx = (H[j * S + Math.min(N, i + 1)] - H[j * S + Math.max(0, i - 1)]) / (2 * e), hz = (H[Math.min(N, j + 1) * S + i] - H[Math.max(0, j - 1) * S + i]) / (2 * e), sl = Math.hypot(hx, hz);
      const mt = W[k * BIOME.length + 7], ro = smooth(.55, 1.05, sl + (n2 - .5) * .25); col.lerp(rock, ro); dens *= 1 - ro;
      const sn = smooth(19, 27, h + (n1 - .5) * 9) * smooth(1.5, .7, sl) * smooth(.25, .6, mt + (Math.hypot(x, z) > EDGE ? .2 : 0)); col.lerp(snow, sn); dens *= 1 - sn;
      const sh = smooth(WATER_Y + 1.1, WATER_Y + .2, h); col.lerp(sand, sh * .85); dens *= 1 - smooth(WATER_Y + .6, WATER_Y + .1, h);
      let pd = 1e9; for (const p of PATHS) pd = Math.min(pd, segD(x, z, p)); const pt = smooth(2.9, 1.0, pd + (n2 - .5) * 1.6) * .85; col.lerp(path, pt); dens *= 1 - pt;
      const yard = Math.max(smooth(1.15, .9, Math.max(Math.abs(x) / 40, Math.abs(z - PLACES.ark[1]) / 10.5) + (n2 - .5) * .2), smooth(8, 4, Math.hypot(x - PLACES.tents[0], z - PLACES.tents[1])) * .7); col.lerp(path, yard * .8); dens *= 1 - yard;
      const fx = Math.abs(x - PLACES.field[0]) / 11, fz = Math.abs(z - PLACES.field[1]) / 9, fl = smooth(1.06, .96, Math.max(fx, fz)); col.lerp(soil, fl * .9); dens *= 1 - fl;
      const pn = smooth(1.06, .98, Math.max(Math.abs(x) / 26, Math.abs(z - 32.5) / 18)); col.lerp(path, pn * .28); dens *= 1 - pn * .75;
      const pp = smooth(13, 5, Math.hypot(x - PLACES.pits[0], z - PLACES.pits[1]) + (n1 - .5) * 9); col.lerp(pitch, pp * .8);
      const q = k * 4; cd[q] = Math.sqrt(col.r) * 255; cd[q + 1] = Math.sqrt(col.g) * 255; cd[q + 2] = Math.sqrt(col.b) * 255; cd[q + 3] = Math.max(0, dens) * 255;
    }
    this.cd = cd;
    const half = new Uint16Array(S * S); for (let i = 0; i < half.length; i++) half[i] = THREE.DataUtils.toHalfFloat(H[i]);
    const ht = new THREE.DataTexture(half, S, S, THREE.RedFormat, THREE.HalfFloatType), ct = new THREE.DataTexture(cd, S, S);
    for (const t of [ht, ct]) { t.magFilter = t.minFilter = THREE.LinearFilter; t.needsUpdate = true; } G.uHgt.value = ht; G.uCol.value = ct; G.uMap.value = MAP;
    this.mesh = this.build(S); 
  }
  build(S) {
    const g = new THREE.BufferGeometry(), pos = new Float32Array(S * S * 3), nor = new Float32Array(S * S * 3), e = MAP / N, H = this.H;
    for (let j = 0; j < S; j++) for (let i = 0; i < S; i++) {
      const k = j * S + i, q = k * 3; pos[q] = (i / N - .5) * MAP; pos[q + 1] = H[k]; pos[q + 2] = (j / N - .5) * MAP;
      const hx = H[j * S + Math.min(N, i + 1)] - H[j * S + Math.max(0, i - 1)], hz = H[Math.min(N, j + 1) * S + i] - H[Math.max(0, j - 1) * S + i], l = Math.hypot(hx, 2 * e, hz); nor[q] = -hx / l; nor[q + 1] = 2 * e / l; nor[q + 2] = -hz / l;
    }
    g.setAttribute('position', new THREE.BufferAttribute(pos, 3)); g.setAttribute('normal', new THREE.BufferAttribute(nor, 3));
    const grp = new THREE.Group(), T = 8, C = N / T;       // 64 tiles so the frustum can cull them
    const mat = patch(new THREE.MeshLambertMaterial(), {
      vPars: 'varying vec3 vW; varying vec3 vNw;', vPos: 'vW=position; vNw=normal;',
      fPars: `varying vec3 vW; varying vec3 vNw; uniform sampler2D uCol,uNoise; uniform float uMap,uWater;`,
      fCol: /* glsl */`
        vec4 tc=texture2D(uCol,vW.xz/uMap+.5+.5/257.); vec3 b=tc.rgb*tc.rgb; vec4 n0=texture2D(uNoise,vW.xz*.021), n1=texture2D(uNoise,vW.xz*.13), n2=texture2D(uNoise,vW.xz*.55);
        float steep=smoothstep(.82,.6,vNw.y); vec4 nr=texture2D(uNoise,vec2(vW.x+vW.z,vW.y*2.2)*.06);
        float det=mix(n1.r*.55+n2.g*.45,nr.b*.7+nr.g*.3,steep);
        b*=.66+det*.68; b*=.86+n0.r*.28; b=mix(b,b*vec3(1.08,1.02,.86),n0.g);
        float wet=smoothstep(uWater+.7,uWater-.1,vW.y); b*=1.-wet*.45;
        diffuseColor.rgb=b;`,
      fNorm: `{ vec2 e=vec2(1./256.,0.); vec2 u=vW.xz*.13; float a=texture2D(uNoise,u).r; vec3 bump=vec3(a-texture2D(uNoise,u+e.xy*2.).r,0.,a-texture2D(uNoise,u+e.yx*2.).r); normal=normalize(normal+(viewMatrix*vec4(bump*2.2,0.)).xyz); }`,
    });
    for (let tj = 0; tj < T; tj++) for (let ti = 0; ti < T; ti++) {
      const idx = new Uint32Array(C * C * 6); let p = 0; const box = new THREE.Box3();
      for (let j = tj * C; j < (tj + 1) * C; j++) for (let i = ti * C; i < (ti + 1) * C; i++) { const a = j * S + i, b = a + 1, c = a + S, d = c + 1; if ((i + j) & 1) { idx.set([a, c, b, b, c, d], p); } else idx.set([a, c, d, a, d, b], p); p += 6; for (const v of [a, d]) box.expandByPoint(new THREE.Vector3(pos[v * 3], H[v], pos[v * 3 + 2])); }
      const tg = new THREE.BufferGeometry(); tg.attributes = g.attributes; tg.setIndex(new THREE.BufferAttribute(idx, 1)); tg.boundingSphere = box.getBoundingSphere(new THREE.Sphere()); tg.boundingSphere.radius += 4; tg.boundingBox = box;
      const m = new THREE.Mesh(tg, mat); m.receiveShadow = true; m.matrixAutoUpdate = false; grp.add(m);
    }
    return grp;
  }
  y(x, z) { const S = N + 1, u = Math.min(N - 1e-3, Math.max(0, (x / MAP + .5) * N)), v = Math.min(N - 1e-3, Math.max(0, (z / MAP + .5) * N)), i = u | 0, j = v | 0, a = u - i, b = v - j, H = this.H, k = j * S + i; return lerp(lerp(H[k], H[k + 1], a), lerp(H[k + S], H[k + S + 1], a), b); }
  slope(x, z) { return Math.hypot(this.y(x + 1, z) - this.y(x - 1, z), this.y(x, z + 1) - this.y(x, z - 1)) / 2; }
  idx(x, z) { return Math.round((z / MAP + .5) * N) * (N + 1) + Math.round((x / MAP + .5) * N); }
  biome(x, z) { const k = this.idx(x, z) * BIOME.length; let m = 0, r = 0; for (let n = 0; n < BIOME.length; n++) if (this.W[k + n] > m) { m = this.W[k + n]; r = n; } return BIOME[r][0]; }
  weight(name, x, z) { const k = this.idx(x, z) * BIOME.length; let s = 0; BIOME.forEach((b, n) => { if (b[0] === name) s += this.W[k + n]; }); return s; }
  density(x, z) { return this.cd[this.idx(x, z) * 4 + 3] / 255; }
}

// ---- water: lake, river, then the flood itself. One Gerstner surface whose level the story raises.
export function makeWater(q) {
  const seg = q > 1 ? 170 : q > 0 ? 120 : 80, g = new THREE.PlaneGeometry(1, 1, seg, seg); g.rotateX(-Math.PI / 2);
  const p = g.attributes.position; for (let i = 0; i < p.count; i++) { const x = p.getX(i) * 2, z = p.getZ(i) * 2, f = v => Math.sign(v) * (Math.abs(v) * .22 + Math.abs(v) ** 3 * .78); p.setXYZ(i, f(x) * 620, 0, f(z) * 620); } // dense near the camera
  const m = new THREE.ShaderMaterial({
    transparent: true, depthWrite: true, uniforms: { ...G, uDirt: { value: 0 } },
    vertexShader: /* glsl */`
      uniform float uTime,uWater,uWave; uniform vec3 uFocus; varying vec3 vW; varying vec3 vN; varying float vC;
      void w(vec2 d,float l,float a,float s,vec2 p,inout vec3 o,inout vec3 t,inout vec3 b){ float k=6.2832/l,f=k*(dot(d,p)-s*uTime),c=cos(f),n=sin(f),q=.62; o+=vec3(d.x*a*q*c,a*n,d.y*a*q*c); t+=vec3(-d.x*d.x*q*k*a*n,d.x*k*a*c,-d.x*d.y*q*k*a*n); b+=vec3(-d.x*d.y*q*k*a*n,d.y*k*a*c,-d.y*d.y*q*k*a*n); }
      void main(){ vec3 p=position+vec3(uFocus.x,0.,uFocus.z); vec3 o=vec3(0.),t=vec3(1,0,0),b=vec3(0,0,1); float A=uWave;
        w(normalize(vec2(1.,.3)),46.,A*1.5,7.5,p.xz,o,t,b); w(normalize(vec2(.6,-1.)),27.,A*.8,5.8,p.xz,o,t,b); w(normalize(vec2(-.4,1.)),15.,A*.42,4.4,p.xz,o,t,b); w(normalize(vec2(1.,.9)),8.5,A*.2,3.2,p.xz,o,t,b);
        p+=o; p.y+=uWater; vW=p; vN=normalize(cross(b,t)); vC=o.y/max(A*2.2,.02); gl_Position=projectionMatrix*viewMatrix*vec4(p,1.); }`,
    fragmentShader: /* glsl */`
      ${GLSL_W()}
      varying vec3 vW; varying vec3 vN; varying float vC; uniform sampler2D uHgt,uNoise; uniform float uTime,uMap,uWave,uDirt;
      void main(){
        vec2 u=vW.xz/uMap+.5; float inside=step(max(abs(u.x-.5),abs(u.y-.5)),.498); float bed=mix(-30.,texture2D(uHgt,u).r,inside); float dep=vW.y-bed; if(dep<-.4) discard;
        vec2 a=texture2D(uNoise,vW.xz*.045+uTime*vec2(.012,.007)).rg-.5, b2=texture2D(uNoise,vW.xz*.12-uTime*vec2(.017,-.011)).rg-.5, c3=texture2D(uNoise,vW.xz*.37+uTime*.03).rg-.5;
        vec3 v=normalize(cameraPosition-vW); float dist=length(cameraPosition-vW); float rough=(.55+uWave*.25)*exp(-dist*.006);
        vec3 n=normalize(vN+vec3((a.x+b2.x*.8+c3.x*.5)*rough,0.,(a.y+b2.y*.8+c3.y*.5)*rough));
        float fr=.03+.97*pow(1.-max(dot(n,v),0.),5.); vec3 r=reflect(-v,n); r.y=abs(r.y); vec3 sky=skyBase(r);
        vec3 shal=mix(vec3(.10,.42,.42),vec3(.33,.30,.20),uDirt), deep=mix(vec3(.015,.11,.19),vec3(.05,.08,.09),uDirt); float lum=dot(uHor,vec3(.33))+.08;
        vec3 col=mix(shal,deep,1.-exp(-max(dep,0.)*.42))*(lum*1.25); col+=shal*max(0.,vC)*.16*(uSunCol+.2)*uWave;
        col=mix(col,sky,clamp(fr,0.,1.)); float sp=pow(max(dot(n,normalize(v+uSunDir)),0.),420.); col+=uSunCol*sp*6.;
        float fn=texture2D(uNoise,vW.xz*.21+uTime*.02).g+texture2D(uNoise,vW.xz*.6-uTime*.03).r*.5; float shore=smoothstep(.75,.0,dep+ (fn-.75)*.9+sin(uTime*1.3+fn*5.)*.09);
        float cap=smoothstep(.72,1.15,vC+fn*.42)*smoothstep(.25,.9,uWave); float foam=clamp(shore*.75+cap,0.,1.); col=mix(col,vec3(.92,.96,.97)*(lum+.15),foam*.85);
        float al=clamp(max(1.-exp(-max(dep,0.)*1.7),max(foam,fr)),0.,1.)*smoothstep(-.4,.02,dep);
        gl_FragColor=vec4(applyFog(col,vW,cameraPosition),al); }` });
  const o = new THREE.Mesh(g, m); o.frustumCulled = false; o.renderOrder = 5; return o;
}
import { GLSL_SKY } from './atmos.js'; function GLSL_W() { return GLSL_SKY; }
// same waves on the CPU, so the ark rides the surface the player sees
export function waveY(x, z, t, A) { const w = (dx, dz, l, a, s) => { const n = Math.hypot(dx, dz), k = 6.2832 / l; return a * Math.sin(k * ((dx * x + dz * z) / n - s * t)); }; return w(1, .3, 46, A * 1.5, 7.5) + w(.6, -1, 27, A * .8, 5.8); }
