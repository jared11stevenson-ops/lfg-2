// Places: the sanctuary and four arenas. Sky, terrain, props, grass and weather, all generated.
const PLACES = {
  meadow: { name: 'The Sanctuary', top: '#3f86a8', mid: '#a9cfc4', hor: '#f7dfae', sun: '#ffe2b4', sunI: 3.3, sunDir: [-.55, .42, -.62], hemi: ['#c8e4ec', '#7d7a48', 1.5], fog: '#d8dcb8', fogD: .012, ground: ['#5f7a2c', '#7d8f3c', '#8a6a3e'], ridge: ['#5f8a66', '#8fb29a', '#bfd3b4'], grass: ['#4d6e20', '#a3b84c'], weather: 'pollen', sat: 1.08, rim: '#ffd9a0' },
  redrock: { name: 'Redrock Gorge', top: '#1f6684', mid: '#86bdb8', hor: '#ffd6a0', sun: '#ffcf9c', sunI: 3.1, sunDir: [-.7, .26, -.6], hemi: ['#bcdce0', '#9a5a3a', 1.2], fog: '#e6b48a', fogD: .011, ground: ['#b5552e', '#cc7440', '#8a3a20'], ridge: ['#a84a2a', '#cc7848', '#e8a874'], grass: ['#9a7a34', '#d8b45c'], weather: 'dust', sat: 1.0, rim: '#ffd8a8' },
  frost: { name: 'Frostfang Pass', top: '#1f4f6e', mid: '#8fc3cc', hor: '#f6e6da', sun: '#ffe6cc', sunI: 2.7, sunDir: [.6, .34, -.6], hemi: ['#bfe0ee', '#7f98a8', 1.05], fog: '#cfe0e2', fogD: .017, ground: ['#c6d8de', '#a9c3cd', '#86a3b0'], ridge: ['#7f9fae', '#a9c3cc', '#d3e0e0'], grass: null, weather: 'snow', sat: 1.0, rim: '#dff4ff' },
  jungle: { name: 'Temple of Roots', top: '#1f5a4c', mid: '#7fb08a', hor: '#eef0b8', sun: '#fff3b8', sunI: 3.4, sunDir: [.35, .6, -.7], hemi: ['#c8ecc0', '#3a4a22', 1.05], fog: '#a9c998', fogD: .026, ground: ['#4a5a28', '#64733a', '#4a3a24'], ridge: ['#3a6a4c', '#6a9a72', '#9fc49a'], grass: ['#2f5a1c', '#8ab040'], weather: 'leaves', sat: 1.1, rim: '#f4ffc0' },
  caldera: { name: 'The Caldera', top: '#2a1a24', mid: '#8a3426', hor: '#ff9a4a', sun: '#ffd0a8', sunI: 3.4, sunDir: [-.3, .22, -.8], hemi: ['#f0b8a0', '#6a3424', 1.7], fog: '#7a3626', fogD: .015, ground: ['#4a3f3c', '#5c4d47', '#332a29'], ridge: ['#2c1412', '#4c1c14', '#7a2c1a'], grass: null, weather: 'embers', sat: 1.12, rim: '#ff7a3a', lava: 1 }
};
const uWorld = { uTime: { value: 0 }, uWind: { value: 1 } };

function skyDome(c) {
  const u = { top: { value: new THREE.Color(c.top) }, mid: { value: new THREE.Color(c.mid) }, hor: { value: new THREE.Color(c.hor) }, sun: { value: new THREE.Color(c.sun) }, sd: { value: V3(...c.sunDir).normalize() }, night: { value: 0 }, uTime: uWorld.uTime, clouds: { value: c.lava ? .75 : .5 } };
  const m = new THREE.Mesh(new THREE.SphereGeometry(260, 32, 20), new THREE.ShaderMaterial({ side: THREE.BackSide, depthWrite: false, fog: false, uniforms: u,
    vertexShader: 'varying vec3 d;void main(){d=normalize(position);gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
    fragmentShader: GLSL_NOISE + `varying vec3 d;uniform vec3 top,mid,hor,sun,sd;uniform float uTime,night,clouds;
    void main(){vec3 n=normalize(d);float h=max(n.y,0.);vec3 c=mix(hor,mid,smoothstep(0.,.16,h));c=mix(c,top,smoothstep(.10,.62,h));
     float s=max(dot(n,sd),0.);c+=sun*(pow(s,6.)*.28+pow(s,60.)*.6)*(1.-night*.8);c+=sun*smoothstep(.9993,.9996,s)*mix(14.,3.,night);
     if(h>.02){vec2 p=n.xz/(h+.12)*1.5;float f=fbm(vec3(p+uTime*.012,uTime*.01))+.28*fbm(vec3(p*3.1-uTime*.02,4.));float a=smoothstep(.98-clouds*.6,1.2-clouds*.5,f)*smoothstep(.02,.2,h);
      vec3 cl=mix(mix(mid,top,.35),mix(hor,vec3(1.),.4)*1.15,smoothstep(.5,.95,f+pow(s,3.)*.4));c=mix(c,cl,a*.85*(1.-night*.6));}
     if(night>0.){float st=step(.9975,h31(floor(n*170.)));c+=st*night*smoothstep(.05,.3,h)*1.3;} gl_FragColor=vec4(c,1.);}` }));
  m.userData = { fx: 'sky', u }; return m;
}
const groundH = (x, z, amp = 1) => { const d = Math.max(0, Math.max(Math.abs(x) - 11, 0) * .7 + Math.max(-z - 6, z - 6, 0)); return sstep(0, 26, d) * (fbm3(x * .05 + 9, 0, z * .05) - .28) * 13 * amp; };

function ground(c) {
  const g = new THREE.PlaneGeometry(170, 130, 130, 100); g.rotateX(-Math.PI / 2); g.translate(0, 0, -30); const p = g.attributes.position, C = [], a = c.ground.map(k => new THREE.Color(k)), t = new THREE.Color();
  for (let i = 0; i < p.count; i++) { const x = p.getX(i), z = p.getZ(i); p.setY(i, groundH(x, z)); const n = fbm3(x * .22, 3, z * .22), lane = Math.exp(-((z / 2.6) ** 2)) * sstep(12, 7, Math.abs(x)); t.copy(a[0]).lerp(a[1], sstep(.35, .7, n)).lerp(a[2], clamp(lane * 1.0 + sstep(.62, .75, n) * .4)); C.push(t.r, t.g, t.b); }
  g.setAttribute('color', new THREE.Float32BufferAttribute(C, 3)); g.computeVertexNormals();
  const m = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: .95 });
  m.onBeforeCompile = s => { s.uniforms.uTime = uWorld.uTime; s.uniforms.uLava = { value: c.lava || 0 };
    s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vW;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvW=position;');
    s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec3 vW;uniform float uTime,uLava;' + GLSL_NOISE)
      .replace('#include <color_fragment>', '#include <color_fragment>\nfloat gn=fbm(vW*2.2)*.6+vnoise(vW*14.)*.4; diffuseColor.rgb*=.62+.76*gn; float peb=smoothstep(.74,.8,vnoise(vW*vec3(7.,1.,7.)+3.)); diffuseColor.rgb*=1.-peb*.22;')
      .replace('#include <emissivemap_fragment>', `if(uLava>0.){float w=abs(fbm(vec3(vW.xz*.42,2.))-.5)+.04*vnoise(vW*5.); float cr=smoothstep(.035,.008,w)*smoothstep(1.6,4.2,abs(vW.z)); totalEmissiveRadiance+=vec3(3.2,.62,.07)*cr*(.75+.35*sin(uTime*1.4+vW.x)); totalEmissiveRadiance+=vec3(.5,.07,.01)*smoothstep(.10,.02,w)*smoothstep(1.6,4.2,abs(vW.z));}`); };
  const M = new THREE.Mesh(g, m); M.userData.fx = 'ground'; return M;
}
function ridges(c, G, R) {
  [[62, 11, .06], [92, 22, .045], [132, 38, .034]].forEach(([rad, h, f], i) => {
    const P = [], I = [], n = 150, C = [], a = new THREE.Color(c.ridge[i]), b = new THREE.Color(c.fog).lerp(new THREE.Color(c.hor), .4);
    for (let k = 0; k <= n; k++) { const t = lerp(-1.75, 1.75, k / n), x = Math.sin(t) * rad, z = -Math.cos(t) * rad - 4; let y = (fbm3(x * f + i * 31, 1, z * f) - .18) * h * 1.5; if (c === PLACES.redrock) y = Math.round(y / (h * .28)) * h * .28 + noise3(x * .4, 0, z) * 1.4; if (c === PLACES.frost || c.lava) y *= 1 + Math.abs(noise3(x * f * 3, 5, z * f * 3) - .5) * 1.5;
      for (const [yy, q] of [[-6, 1], [Math.max(y * .45, .5), .55], [Math.max(y, 1), 0]]) { P.push(x, yy, z); const cc = a.clone().lerp(b, q * .75); if (c === PLACES.frost && !q) cc.set('#ffffff'); C.push(cc.r, cc.g, cc.b); }
      if (k) { const o = k * 3; for (const j of [0, 1]) I.push(o - 3 + j, o + j, o - 2 + j, o + j, o + 1 + j, o - 2 + j); } }
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); g.setAttribute('color', new THREE.Float32BufferAttribute(C, 3)); g.setIndex(I);
    G.add(new THREE.Mesh(g, new THREE.MeshBasicMaterial({ vertexColors: true, fog: false, side: THREE.DoubleSide })));
  });
}
const vcMat = (o = {}) => new THREE.MeshStandardMaterial({ vertexColors: true, roughness: .92, ...o });
function scatter(G, geo, mat, n, R, f, shadow = true) {
  const m = new THREE.InstancedMesh(geo, mat, n), o = new THREE.Object3D(); let k = 0;
  for (let t = 0; k < n && t < n * 20; t++) { const r = f(R); if (!r) continue; o.position.set(r[0], r[1] ?? groundH(r[0], r[2]), r[2]); o.rotation.set(r[5] || 0, r[4] ?? R() * 6.28, r[6] || 0); o.scale.setScalar(r[3]); o.updateMatrix(); m.setMatrixAt(k++, o.matrix); }
  m.count = k; m.castShadow = shadow; m.receiveShadow = true; m.frustumCulled = false; G.add(m); return m;
}
const spot = (R, zNear = 6, zFar = 48, w = 46) => { const z = -zNear - R() * R() * (zFar - zNear), x = (R() - .5) * 2 * (w * .5 + -z * .6); return [x, z]; };
function treeGeo(R, leafA, leafB, trunk = '#5a4028') {
  const L = [{ g: new THREE.CylinderGeometry(.14, .34, 3.4, 8, 3), m: mat4(0, 1.7, 0, 0, 0, .05), col: trunk }, { g: new THREE.CylinderGeometry(.06, .13, 1.8, 6), m: mat4(.6, 3.2, 0, 0, 0, -.9), col: trunk }, { g: new THREE.CylinderGeometry(.06, .13, 1.6, 6), m: mat4(-.5, 3.1, .2, 0, 0, .8), col: trunk }];
  const a = new THREE.Color(leafA), b = new THREE.Color(leafB), t = new THREE.Color();
  for (let i = 0; i < 8; i++) { const an = i / 8 * 6.28, r = i < 7 ? 1.25 : 0; L.push({ g: blob(1.15 + R() * .4, 2, .34, 2.6, i * 5), m: mat4(Math.cos(an) * r, 4.2 + R() * 1.0 + (i === 7 ? 1 : 0), Math.sin(an) * r, 0, R() * 6, 0, 1.15, .85, 1.15), col: (x, y, z, ny) => t.copy(a).lerp(b, clamp((y - 3.4) / 2.8 * .7 + ny * .35)).getHex() }); }
  return mergeGeos(L);
}
function pineGeo(R, leaf, tip) {
  const L = [{ g: new THREE.CylinderGeometry(.12, .24, 1.8, 7), m: mat4(0, .9, 0), col: '#4a3628' }], a = new THREE.Color(leaf), b = new THREE.Color(tip), t = new THREE.Color();
  for (let i = 0; i < 6; i++) { const g = new THREE.ConeGeometry(1.75 - i * .26, 1.75, 11, 3), p = g.attributes.position; for (let k = 0; k < p.count; k++) { const s = 1 + (noise3(p.getX(k) * 3 + i * 9, p.getY(k) * 3, p.getZ(k) * 3) - .5) * .55; p.setX(k, p.getX(k) * s); p.setZ(k, p.getZ(k) * s); p.setY(k, p.getY(k) - Math.hypot(p.getX(k), p.getZ(k)) * .22); } g.computeVertexNormals(); L.push({ g, m: mat4(0, 1.7 + i * .85, 0, 0, i, 0), col: (x, y, z, ny) => t.copy(a).lerp(b, clamp(ny * .95 + noise3(x * 4, y * 4, z * 4) * 1.1 - .72)).getHex() }); }
  return mergeGeos(L);
}
function rockGeo(seed, a, b) { const A = new THREE.Color(a), B = new THREE.Color(b), t = new THREE.Color(); return mergeGeos([{ g: blob(1, 3, .42, 1.7, seed, true), m: mat4(0, .3, 0, 0, 0, 0, 1.2, .85, 1), col: (x, y, z, ny) => t.copy(A).lerp(B, clamp(ny * .8 + .1 + noise3(x * 5, y * 5, z * 5) * .3)).getHex() }]); }

function grassField(G, c, n, area) {
  const P = [], N = [], U = []; for (let b = 0; b < 5; b++) { const a = b * 1.26 + .3, r = .10, bx = Math.cos(a) * r, bz = Math.sin(a) * r, w = .022, h = .24 + (b % 3) * .08, dx = Math.cos(a + 1.5) * w, dz = Math.sin(a + 1.5) * w, lx = Math.cos(a) * .10, lz = Math.sin(a) * .10;
    const v = [[bx - dx, 0, bz - dz, 0], [bx + dx, 0, bz + dz, 0], [bx - dx * .7 + lx * .3, h * .55, bz - dz * .7 + lz * .3, .55], [bx + dx * .7 + lx * .3, h * .55, bz + dz * .7 + lz * .3, .55], [bx + lx, h, bz + lz, 1]]; for (const i of [0, 1, 2, 1, 3, 2, 2, 3, 4]) { P.push(v[i][0], v[i][1], v[i][2]); N.push(0, 1, 0); U.push(v[i][3], 0); } }
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); g.setAttribute('normal', new THREE.Float32BufferAttribute(N, 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute(U, 2));
  const m = new THREE.MeshLambertMaterial({ side: THREE.DoubleSide }), A = { value: new THREE.Color(c.grass[0]) }, B = { value: new THREE.Color(c.grass[1]) };
  m.onBeforeCompile = s => { Object.assign(s.uniforms, { uTime: uWorld.uTime, uWind: uWorld.uWind, gA: A, gB: B });
    s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nuniform float uTime,uWind;varying float vH;varying vec2 vXZ;').replace('#include <begin_vertex>', `vec3 transformed=position;vH=uv.x;vec3 wp=(instanceMatrix*vec4(0.,0.,0.,1.)).xyz;vXZ=wp.xz;float gust=sin(uTime*1.7+wp.x*.35+wp.z*.2)+.5*sin(uTime*3.9+wp.x*1.3);transformed.x+=gust*.05*uWind*vH*vH;transformed.z+=gust*.02*vH*vH;`);
    s.fragmentShader = s.fragmentShader.replace('#include <normal_fragment_begin>', '#include <normal_fragment_begin>\nnormal=normalize(vNormal);');
    s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying float vH;varying vec2 vXZ;uniform vec3 gA,gB;').replace('#include <color_fragment>', 'float pat=.5+.5*sin(vXZ.x*.5+sin(vXZ.y*.7)*2.);diffuseColor.rgb=mix(gA*.7,mix(gA,gB,.35+.65*pat),vH);'); };
  const R = rng(5), F = scatter(G, g, m, n, R, R => { const x = (R() - .5) * 2 * area[0], z = lerp(area[1], area[2], R()), lane = Math.abs(z) < 1.9 && Math.abs(x) < 9; if (lane && R() < area[3]) return null; return [x, undefined, z, .42 + R() * .5 + (z < -7 ? .45 : 0)]; }, false); F.userData.fx = 'grass'; return F;
}
function weather(kind) {
  const cfg = { pollen: [260, '#fff2b0', .05, [.25, .06], 1.6], dust: [240, '#ffd9a8', .045, [1.6, -.05], .8], snow: [1000, '#ffffff', .055, [-.8, -1.1], 1], leaves: [130, '#d8e070', .09, [.5, -.45], .8], embers: [420, '#ff9040', .05, [.4, .9], 4] }[kind], [n, col, size, v, glow] = cfg, P = [], R = rng(3); for (let i = 0; i < n; i++) P.push(R() * 36, R() * 12, R() * 26);
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(P, 3));
  const m = new THREE.ShaderMaterial({ transparent: true, depthWrite: false, blending: kind === 'embers' || kind === 'pollen' ? THREE.AdditiveBlending : THREE.NormalBlending, uniforms: { uTime: uWorld.uTime, c: { value: new THREE.Color(col).multiplyScalar(glow) }, v: { value: new THREE.Vector2(...v) }, s: { value: size }, res: uRes },
    vertexShader: 'uniform float uTime,s,res;uniform vec2 v;varying float a;void main(){vec3 p=position;p.x+=uTime*v.x+sin(uTime*.9+position.z*3.)*.5;p.y+=uTime*v.y+sin(uTime*1.3+position.x)*.25;p=vec3(mod(p.x,36.)-18.,mod(p.y,12.)-.2,mod(p.z,26.)-19.);a=.45+.55*sin(uTime*3.+position.x*9.);vec4 q=modelViewMatrix*vec4(p,1.);gl_PointSize=s*res/-q.z*(.6+.8*fract(position.x*7.));gl_Position=projectionMatrix*q;}',
    fragmentShader: 'uniform vec3 c;varying float a;void main(){float d=length(gl_PointCoord-.5);float k=smoothstep(.5,.1,d);if(k<.02)discard;gl_FragColor=vec4(c,k*a*.85);}' });
  const p = new THREE.Points(g, m); p.userData.fx = 'weather'; return p;
}
const uRes = { value: 900 };
function banner(col, x, z, h = 4.4) {
  const G = new THREE.Group(), pole = new THREE.Mesh(new THREE.CylinderGeometry(.05, .07, h, 8), new THREE.MeshStandardMaterial({ color: '#4a3524', roughness: .8 })); pole.position.y = h / 2; pole.castShadow = true;
  const g = new THREE.PlaneGeometry(.95, 2.3, 8, 14); g.translate(.5, -1.15, 0); const m = new THREE.MeshStandardMaterial({ color: col, side: THREE.DoubleSide, roughness: .85 });
  m.onBeforeCompile = s => { s.uniforms.uTime = uWorld.uTime; s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nuniform float uTime;varying vec2 vB;').replace('#include <begin_vertex>', 'vec3 transformed=position;vB=position.xy;float w=position.x*.9-position.y*.3;transformed.z+=sin(uTime*3.2-position.x*3.+position.y*2.)*.13*w;');
    s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec2 vB;').replace('#include <color_fragment>', '#include <color_fragment>\nif(vB.y<-2.3+abs(vB.x-.5)*.9)discard;for(int i=0;i<4;i++){float o=float(i)*.17;float x=vB.x-.24-o;float y=vB.y+1.1;float cl=smoothstep(.045,.03,abs(x-y*.22))*step(abs(y),.42-.06*abs(float(i)-1.5));diffuseColor.rgb=mix(diffuseColor.rgb,vec3(.92,.84,.68),cl);}'); };
  const f = new THREE.Mesh(g, m); f.userData = { fx: 'banner', col }; f.position.y = h - .15; f.castShadow = true; G.add(pole, f); G.position.set(x, groundH(x, z), z); return G;
}
function flame(x, y, z, s = 1) {
  const u = { uTime: uWorld.uTime, o: { value: x * 3.1 } }, m = new THREE.Mesh(new THREE.PlaneGeometry(1.1 * s, 1.7 * s), new THREE.ShaderMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, uniforms: u, side: THREE.DoubleSide,
    vertexShader: 'varying vec2 v;void main(){v=uv;vec4 p=modelViewMatrix*vec4(0.,0.,0.,1.);p.xy+=position.xy;gl_Position=projectionMatrix*p;}', fragmentShader: GLSL_NOISE + 'varying vec2 v;uniform float uTime,o;void main(){vec2 p=v*2.-1.;float n=fbm(vec3(p.x*2.2,v.y*2.4-uTime*2.2,o+uTime*.4));float w=mix(.62,.06,pow(v.y,.8));float f=smoothstep(w,w*.15,abs(p.x+(n-.5)*.9*v.y)+(n-.45)*.55)*smoothstep(1.,.55,v.y+n*.3)*smoothstep(0.,.08,v.y);vec3 c=mix(vec3(2.6,.5,.06),vec3(3.6,2.1,.6),f*smoothstep(.75,.1,v.y));gl_FragColor=vec4(c*f,f);}' }));
  m.position.set(x, y + .75 * s, z); m.userData = { fx: 'flame', s }; return m;
}

function makePlace(kind, q = 2) {
  const c = PLACES[kind], G = new THREE.Group(), R = rng(kind.length * 977 + 13), sky = skyDome(c), P = { kind, c, g: G, sky, flames: [], spots: {} }; G.add(sky, ground(c)); ridges(c, G, R);
  const sun = P.sun = new THREE.DirectionalLight(c.sun, c.sunI), d = V3(...c.sunDir).normalize(); // key light arrives from behind-left for rims, lifted so faces read
  sun.position.set(d.x * 14 + 2, 15, 11); sun.castShadow = true; sun.shadow.mapSize.setScalar(q > 1 ? 2048 : 1024); Object.assign(sun.shadow.camera, { left: -13, right: 13, top: 10, bottom: -8, near: 1, far: 45 }); sun.shadow.normalBias = .035; sun.shadow.bias = -.0004;
  P.back = new THREE.DirectionalLight(c.sun, c.sunI * .75); P.back.position.set(d.x * 20, 9, -14); P.hemi = new THREE.HemisphereLight(...c.hemi); G.add(sun, sun.target, P.back, P.hemi);
  const rock = { meadow: ['#6d6a5c', '#a3a58c'], redrock: ['#8c3f24', '#d98a56'], frost: ['#5c6d78', '#f4f8fa'], jungle: ['#4c4f40', '#7f9a52'], caldera: ['#2c2220', '#6a544a'] }[kind], rm = vcMat({ flatShading: true });
  for (let i = 0; i < 3; i++) scatter(G, rockGeo(i * 11 + 3, ...rock), rm, 26, R, R => { const [x, z] = spot(R, 5, 40); return [x, undefined, z, .25 + R() * R() * 1.9]; });
  scatter(G, rockGeo(77, ...rock), rm, 12, R, R => [(R() - .5) * 26, 0, 4.2 + R() * 2, .10 + R() * .16]);
  if (c.grass) grassField(G, c, [2500, 6000, 12000][q] * (kind === 'redrock' ? .3 : 1) | 0, kind === 'redrock' ? [26, -3, -30, .97] : [24, kind === 'meadow' ? 3.4 : 1.8, -20, kind === 'meadow' ? .72 : .85]);
  const tree = (a, b, n, near, s = 1, t) => { for (let k = 0; k < 2; k++) scatter(G, treeGeo(rng(k + 4), a, b, t), vcMat(), n, R, R => { const [x, z] = spot(R, near, 50, 40); return [x, undefined, z, (.8 + R() * .7) * s]; }); };
  const post = (x, z, h, col = '#8a8a7c') => { const m = new THREE.Mesh(mergeGeos([{ g: new THREE.BoxGeometry(1.7, .5, 1.7), m: mat4(0, .2, 0), col }, { g: new THREE.BoxGeometry(1.4, .3, 1.4), m: mat4(0, .6, 0, 0, .06, 0), col }, ...Array.from({ length: Math.ceil(h / .8) }, (_, i) => ({ g: new THREE.CylinderGeometry(.50 - i * .012, .52 - i * .012, .78, 12), m: mat4((noise3(i, x, 1) - .5) * .08, 1.1 + i * .8, 0, 0, i, (noise3(i, x, 5) - .5) * .05), col: (X, y, Z, ny) => ny > .5 || noise3(X * 2 + x, y * 1.4, Z * 2) > .62 ? '#7d9a4c' : col })), ...(h > 4 ? [{ g: new THREE.BoxGeometry(1.5, .42, 1.5), m: mat4(0, 1.0 + Math.ceil(h / .8) * .8, 0, 0, .1, .02), col: (X, y, Z, ny) => ny > .5 ? '#7d9a4c' : col }] : [])]), vcMat()); m.position.set(x, groundH(x, z), z); m.castShadow = m.receiveShadow = true; G.add(m); };
  const brazier = (x, z) => { const b = new THREE.Mesh(mergeGeos([{ g: new THREE.CylinderGeometry(.42, .24, .4, 9), m: mat4(0, 1.25, 0), col: '#2a2320' }, ...[0, 2.1, 4.2].map(a => ({ g: new THREE.CylinderGeometry(.04, .05, 1.35, 5), m: mat4(Math.cos(a) * .3, .6, Math.sin(a) * .3, Math.sin(a) * .25, 0, -Math.cos(a) * .25), col: '#2a2320' }))]), vcMat()); b.position.set(x, 0, z); b.castShadow = true; const f = flame(x, 1.35, z, .95); G.add(b, f); P.flames.push(f); };
  if (kind === 'meadow') {
    tree('#3f6a24', '#a5b848', 22, 15); scatter(G, pineGeo(R, '#2c5434', '#6d944c'), vcMat(), 30, R, R => { const [x, z] = spot(R, 16, 55); return [x, undefined, z, .9 + R() * .9]; });
    sanctuaryProps(P, G);
  } else {
    const col = { redrock: '#c23a22', frost: '#1f6f86', jungle: '#d8a020', caldera: '#b01c14' }[kind]; for (const x of [-10.5, -6.2, 6.2, 10.5]) G.add(banner(col, x, -4.6 - Math.abs(x) * .1)); for (const x of [-8.3, 8.3]) brazier(x, -4.3);
  }
  if (kind === 'redrock') { const M = vcMat({ flatShading: true }), a = new THREE.Color('#9c4426'), b = new THREE.Color('#e09a62'), t = new THREE.Color(); for (const [x, z, s, h] of [[-17, -20, 5, 11], [15, -23, 6, 13], [-4, -36, 7, 15], [27, -14, 4, 9], [-30, -16, 5, 12]]) { const g = new THREE.CylinderGeometry(s * .72, s * 1.1, h, 14, 9), p = g.attributes.position; for (let i = 0; i < p.count; i++) { const k = 1 + (fbm3(p.getX(i) * .5 + x, p.getY(i) * .9, p.getZ(i) * .5) - .5) * .5; p.setX(i, p.getX(i) * k); p.setZ(i, p.getZ(i) * k); } g.computeVertexNormals(); const m = new THREE.Mesh(mergeGeos([{ g, m: mat4(0, h / 2 - .5, 0), col: (X, y) => t.copy(a).lerp(b, noise3(3, y * 1.6, 1) * .9 + (y > h - 1 ? .3 : 0)).getHex() }]), M); m.position.set(x, groundH(x, z), z); m.castShadow = true; G.add(m); } }
  if (kind === 'frost') { scatter(G, pineGeo(R, '#1d4a48', '#e4eef0'), vcMat(), 80, R, R => { const [x, z] = spot(R, 12, 52, 34); return [x, undefined, z, .7 + R() * 1.1]; }); const ice = new THREE.MeshStandardMaterial({ color: '#9fdbe8', roughness: .12, metalness: .1, emissive: '#1c5a6c', emissiveIntensity: .5, flatShading: true }); scatter(G, new THREE.ConeGeometry(.35, 2.6, 5).translate(0, 1.1, 0), ice, 26, R, R => { const [x, z] = spot(R, 5, 18, 20); return [x, undefined, z, .4 + R() * 1.1, R() * 6, (R() - .5) * .7, (R() - .5) * .7]; }); }
  if (kind === 'jungle') { tree('#2c5c28', '#9cba48', 26, 13, 1.3, '#3f3322'); for (const [x, z, h] of [[-12.5, -5.5, 5], [-4.2, -7.5, 3.4], [4, -8, 4.6], [12.2, -5.8, 3.2], [8.6, -10, 6], [-8.8, -10.5, 6]]) post(x, z, h);
    const t = new THREE.Color(), steps = []; for (let i = 0; i < 6; i++) steps.push({ g: new THREE.BoxGeometry(17 - i * 2.6, 1.5, 9 - i * 1.3, 14, 2, 6), m: mat4(0, .6 + i * 1.5, 0), col: (x, y, z, ny) => t.set('#6f7060').lerp(new THREE.Color('#6d8a3c'), clamp((ny > .5 ? .75 : 0) + noise3(x, y * 2, z) * .5 - .1)).getHex() }); steps.push({ g: new THREE.BoxGeometry(2, 2.2, 1.4), m: mat4(0, 9.8, 0), col: '#7c7a66' }); const m = new THREE.Mesh(mergeGeos(steps), vcMat()); m.position.set(1, 0, -25); G.add(m); }
  if (kind === 'caldera') { const t = new THREE.Color(), g = new THREE.ConeGeometry(26, 26, 40, 14, true), p = g.attributes.position; for (let i = 0; i < p.count; i++) { const k = 1 + (fbm3(p.getX(i) * .2, p.getY(i) * .2, p.getZ(i) * .2) - .5) * .5; p.setX(i, p.getX(i) * k); p.setZ(i, p.getZ(i) * k); if (p.getY(i) > 8) p.setY(i, 8 + (p.getY(i) - 8) * .1); } g.computeVertexNormals(); const v = new THREE.Mesh(mergeGeos([{ g, col: (x, y, z) => { const w = Math.abs(fbm3(x * .22, y * .05, z * .22) - .5); return t.set('#241513').lerp(new THREE.Color('#ff5a14'), y > 6.5 ? .9 : w < .03 ? .85 : 0).getHex(); } }]), new THREE.MeshBasicMaterial({ vertexColors: true, fog: false })); v.position.set(18, 8, -84); G.add(v); const basalt = vcMat({ flatShading: true }); scatter(G, mergeGeos([{ g: new THREE.CylinderGeometry(.5, .55, 4, 6), m: mat4(0, 1.2, 0), col: (x, y, z, ny) => ny > .5 ? '#6e5a50' : '#3a2e2a' }]), basalt, 90, R, R => { const [x, z] = spot(R, 6, 24, 26); return [x, groundH(x, z) - 1.2 + R() * 1.6, z, .7 + R() * .8, 0]; }); }
  P.weather = weather(c.weather); G.add(P.weather);
  P.update = (dt, t) => { uWorld.uTime.value = t; };
  P.enter = scene => { scene.fog = new THREE.FogExp2(c.fog, c.fogD); scene.add(G); };
  P.dispose = () => { G.removeFromParent(); G.traverse(o => { o.geometry?.dispose(); o.material?.dispose?.(); if (o.isLight) o.shadow?.map?.dispose(); }); };
  return P;
}

const DEN = 4.4;
function sanctuaryProps(P, G) {
  const add = (list, x, z, o = {}) => { const m = new THREE.Mesh(mergeGeos(list), vcMat(o)); m.position.set(x, 0, z); m.castShadow = m.receiveShadow = true; G.add(m); return m; }, box = (w, h, d, ...m) => ({ g: new THREE.BoxGeometry(w, h, d), m: mat4(...m) }), W = ['#7a5232', '#8a6040', '#6a4528', '#94693f'];
  // Den: open timber shelter with a thatched roof and straw bed.
  const L = []; for (const x of [-2.5, 2.5]) for (const z of [-1.5, 1.5]) L.push({ g: new THREE.CylinderGeometry(.14, .18, 2.9, 8), m: mat4(x, 1.45, z), col: W[2] });
  for (let i = 0; i < 9; i++) L.push({ ...box(5.4, .27, .1, 0, .2 + i * .3, -1.6, 0, 0, (i % 3 - 1) * .008), col: W[i % 4] }); for (const x of [-2.6, 2.6]) for (let i = 0; i < 5; i++) L.push({ ...box(.1, .27, 3.1, x, .2 + i * .3, 0), col: W[(i + 1) % 4] });
  for (const s of [-1, 1]) for (let r = 0; r < 6; r++) for (let i = 0; i < 44; i++) { const u = r / 5, h = noise3(i * 1.7, r, s * 3); L.push({ g: new THREE.BoxGeometry(.17, 1.05 + h * .3, .06), m: mat4(-3.05 + i * .142, 4.05 - u * 1.4 - h * .06, s * (.25 + u * 2.2), -s * 1.0, 0, (h - .5) * .22), col: ['#c79a4c', '#b58438', '#d8b264', '#a8742c'][Math.floor(h * 4) % 4] }); }
  add(L, DEN, -6.9); const straw = []; for (let i = 0; i < 260; i++) { const a = rand(6.28), r = Math.sqrt(Math.random()); straw.push({ g: new THREE.BoxGeometry(.5, .022, .03), m: mat4(Math.cos(a) * r * 1.9, .05 + (1 - r) * .16 + rand(.05), Math.sin(a) * r * 1.1, rand(-.2, .2), rand(6.28), rand(-.25, .25)), col: pick(['#e0bc68', '#c99c48', '#f0d48c']) }); } add(straw, DEN, -6.5);
  // Bowl, trough, training post, fence, campfire.
  const lathe = (pts, n = 24) => new THREE.LatheGeometry(pts.map(p => new THREE.Vector2(...p)), n);
  add([{ g: lathe([[.02, .05], [.38, .06], [.56, .30], [.62, .32], [.60, .24], [.46, 0], [0, 0]]), col: '#b2552f' }], -3.4, .2, { side: THREE.DoubleSide }); P.food = new THREE.Group(); P.food.position.set(-3.4, .08, .2); G.add(P.food);
  add([box(2.0, .12, .8, 0, .1, 0), box(2.0, .5, .1, 0, .3, .38), box(2.0, .5, .1, 0, .3, -.38), box(.1, .5, .8, .98, .3, 0), box(.1, .5, .8, -.98, .3, 0)].map((b, i) => ({ ...b, col: W[i % 4] })), 3.6, .1);
  P.water = new THREE.Mesh(new THREE.PlaneGeometry(1.86, .68).rotateX(-Math.PI / 2), new THREE.MeshStandardMaterial({ color: '#3f93a8', roughness: .06, metalness: .35, transparent: true, opacity: .9 })); P.water.userData.fx = 'water'; P.water.position.set(3.6, .16, .1); G.add(P.water);
  const rope = [{ g: new THREE.CylinderGeometry(.26, .3, 2.2, 14), m: mat4(0, 1.1, 0), col: W[0] }]; for (let i = 0; i < 13; i++) rope.push({ g: new THREE.TorusGeometry(.31, .045, 6, 18), m: mat4(0, .75 + i * .082, 0, Math.PI / 2), col: i % 2 ? '#d8c08c' : '#c4a870' }); P.post = add(rope, 7.4, -1.6);
  const F = []; for (let x = -15; x <= 15; x += 2.5) if (Math.abs(x) > 3.4) { F.push({ g: new THREE.CylinderGeometry(.09, .11, 1.3, 7), m: mat4(x, .6, 0, 0, 0, (noise3(x, 1, 1) - .5) * .12), col: W[2] }); if (x < 15) for (const y of [.45, .95]) F.push({ ...box(2.55, .12, .06, x + 1.25, y, .06, 0, 0, (noise3(x, y, 4) - .5) * .06), col: W[(x + 20) % 4 | 0] }); } add(F, 0, -8.8);
  add([0, 1, 2, 3, 4, 5, 6, 7].map(i => ({ g: blob(.18, 1, .2, 2, i), m: mat4(Math.cos(i * .785) * .6, .06, Math.sin(i * .785) * .6), col: '#7c776a' })).concat([0, 1, 2].map(i => ({ g: new THREE.CylinderGeometry(.07, .08, .9, 6), m: mat4(0, .16, 0, 1.35, i * 1.05, 0), col: '#3a2618' }))), -6.6, -3.2);
  const f = flame(-6.6, .1, -3.2, .9); G.add(f); P.flames.push(f); P.fire = new THREE.PointLight('#ff9040', 0, 14, 1.6); P.fire.position.set(-6.6, 1.2, -2.8); G.add(P.fire);
  P.stones = new THREE.Group(); G.add(P.stones); P.spots = { bowl: V3(-3.4, 0, .2), trough: V3(3.6, 0, .1), bed: V3(DEN, 0, -6.0), post: V3(7.4, 0, -1.6), center: V3(0, 0, 0) };
  // Night falls: retint sun, sky, hemisphere and fog from the time of day (0..1, .5 is noon).
  const base = P.c, C = k => new THREE.Color(k), day = { top: C(base.top), mid: C(base.mid), hor: C(base.hor), sun: C(base.sun), fog: C(base.fog) }, dusk = { top: C('#2f4a6a'), mid: C('#d98a5c'), hor: C('#ffb45c'), sun: C('#ff9450'), fog: C('#d89a6c') }, night = { top: C('#050d18'), mid: C('#0f2434'), hor: C('#27485a'), sun: C('#8fb8d8'), fog: C('#142a36') };
  P.setTime = (tod, scene) => { const e = Math.sin((tod - .25) * Math.PI * 2), n = sstep(.02, -.32, e), k = sstep(.55, .12, e) * (1 - n), mix = p => day[p].clone().lerp(dusk[p], k).lerp(night[p], n), u = P.sky.userData.u; for (const p of ['top', 'mid', 'hor', 'sun']) u[p].value.copy(mix(p)); u.night.value = n;
    if (scene.fog) scene.fog.color.copy(mix('fog')); P.sun.color.copy(mix('sun')); P.sun.intensity = lerp(base.sunI, 1.0, n); P.back.color.copy(P.sun.color); P.back.intensity = lerp(2.6, .8, n); P.hemi.intensity = lerp(1.5, .62, n); P.fire.intensity = 34 * n * (1 + Math.sin(uWorld.uTime.value * 11) * .08) + 3; P.night = n; };
  P.setStones = list => { P.stones.clear(); list.slice(-9).forEach((n, i) => { const s = new THREE.Mesh(rockGeo(i * 5 + 1, '#6d6a5c', '#b4b69c'), vcMat({ flatShading: true })); s.scale.set(.3, .62, .16); s.position.set(-9.4 + (i % 3) * 1.1, .1, -4.6 - Math.floor(i / 3) * 1.1); s.rotation.y = .3 + i * .2; s.castShadow = true; P.stones.add(s); }); };
}
function foodMesh(kind) {
  const L = { meat: [{ g: blob(.2, 2, .25, 2, 4), m: mat4(0, .16, 0, 0, 0, 0, 1.4, .8, 1), col: '#a8302a' }, { g: new THREE.CylinderGeometry(.035, .035, .6, 8), m: mat4(.1, .2, 0, 0, 0, 1.4), col: '#f0e4cc' }, { g: new THREE.SphereGeometry(.06, 8, 6), m: mat4(.4, .25, 0), col: '#f0e4cc' }],
    fish: [0, 1].flatMap(i => [{ g: new THREE.SphereGeometry(.12, 12, 8), m: mat4(0, .12 + i * .1, i * .14 - .05, 0, i * .5, 0, 2.3, .7, .8), col: (x, y, z, n) => n > 0 ? '#5f8a9a' : '#dfe6e2' }, { g: new THREE.ConeGeometry(.1, .18, 5), m: mat4(-.32, .12 + i * .1, i * .14 + .1 * i - .05, 0, 0, -1.57), col: '#4c7484' }]),
    fruit: Array.from({ length: 9 }, (_, i) => ({ g: new THREE.SphereGeometry(.09, 10, 8), m: mat4(Math.cos(i * 2.4) * .06 * Math.sqrt(i * 3), .1 + (i < 3 ? .14 : 0), Math.sin(i * 2.4) * .06 * Math.sqrt(i * 3)), col: ['#d8432a', '#e8a52a', '#7a2a5a'][i % 3] })),
    greens: Array.from({ length: 22 }, (_, i) => ({ g: new THREE.ConeGeometry(.05, .4, 4), m: mat4(Math.cos(i * 2.4) * .2 * Math.sqrt(i / 22), .15, Math.sin(i * 2.4) * .2 * Math.sqrt(i / 22), Math.sin(i * 2.4) * .8, 0, -Math.cos(i * 2.4) * .8), col: ['#5f8f2c', '#8ab03c', '#4a7424'][i % 3] })) }[kind];
  const m = new THREE.Mesh(mergeGeos(L), vcMat({ roughness: .5 })); m.castShadow = true; return m;
}
