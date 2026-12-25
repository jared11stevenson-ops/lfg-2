// All creatures and people: one instanced draw per kind and LOD, from models baked by tools/bake.mjs. Skeleton maths runs in the vertex shader,
// driven by eight numbers per instance, so a hundred walking animals cost the CPU almost nothing.
import * as THREE from '../../vendor/three.module.min.js';
import { G, patch } from './atmos.js';
import { BODIES, FOLK, person } from './bodies.js';
import { Sculpt } from './sdf.js';
import { SP } from '../sim/data.js';

const ANIM_PARS = /* glsl */`
attribute vec4 aP; attribute vec4 aF; attribute vec4 iA; attribute vec4 iB; uniform float uKind,uLeg; uniform vec3 uPiv[10]; uniform vec3 uJ;
#ifndef ANIM_TIME
#define ANIM_TIME
#endif
vec2 rot(vec2 v,float a){ float c=cos(a),s=sin(a); return vec2(v.x*c-v.y*s,v.x*s+v.y*c); }
void animate(inout vec3 p,inout vec3 n,float T){
  float ph=iA.x,g=iA.y,sex=mod(iA.w,2.),tool=floor(iA.w*.5+.01); int part=int(aP.x+.5); float w=aP.y/255.; vec3 v=uPiv[part];
  if((aP.z>.5&&aP.z<1.5&&sex<.5)||(aP.z>9.5&&abs(aP.z-10.-tool)>.5)){ p=v; return; }
  bool man=uKind>.5&&uKind<1.5, bird=uKind>1.5&&uKind<2.5;
  if(uKind>2.5){ float a=sin(p.z*4.6+ph*1.2)*.17*(.35+g)*smoothstep(1.1,.2,p.z); p.x+=a; float hd=smoothstep(.55,1.,p.z); p.y+=hd*(.05+iB.y*.35); return; }
  if(part>=1&&part<=4){
    bool front=part<3; float o=(part==1||part==4)?0.:3.1416; if(man) o=(part==1||part==3)?0.:3.1416; if(man&&part==4) o=3.1416; if(man&&part==1) o=3.1416; if(man&&part==2) o=0.;
    if(g>1.35&&!man&&!bird) o=(part==1?0.:part==2?.7:part==3?3.3:4.);      // gallop
    float s=ph+o, amp=(man?(front?.62:.62):.5)*min(g,1.5);
    if(!(man&&front)){ float ky=v.y*(front?uJ.x:uJ.y), kz=v.z+(front?0.:uJ.z*v.y); float kw=smoothstep(ky+uLeg*.09,ky-uLeg*.09,p.y); float kb=max(0.,cos(s))*1.05*min(g,1.5)*kw*(front&&!man?-1.:1.); if(bird) kb*=1.2; p.yz=rot(p.yz-vec2(ky,kz),kb)+vec2(ky,kz); n.yz=rot(n.yz,kb); }
    float a=-sin(s)*amp*w;
    if(man&&front){ float lift=iB.y*2.65+(part==2?iB.x:iB.w); a=(sin(s)*-.6*min(g,1.3)*(1.-min(1.,iB.y+abs(part==2?iB.x:iB.w)*.6))-lift-.08)*w; }
    p.yz=rot(p.yz-v.yz,a)+v.yz; n.yz=rot(n.yz,a);
  } else if(part==5){ float a=(iA.z+sin(ph*(man?2.:1.)+.6)*.045*g+sin(T*1.3+iA.x)*.02)*w; float b=sin(T*.7+ph*.13)*.1*w*(1.-min(g,1.)); p.yz=rot(p.yz-v.yz,a)+v.yz; n.yz=rot(n.yz,a); p.xz=rot(p.xz-v.xz,b)+v.xz; n.xz=rot(n.xz,b); }
  else if(part==6){ float b=sin(T*2.1+ph*.5+p.y*2.)*.24*w*w; p.xz=rot(p.xz-v.xz,b)+v.xz; }
  else if(part==7||part==8){ float s=part==7?1.:-1.; float f=iB.z; vec3 q=p-v; q.x*=mix(.52,1.,f); q.yz=rot(q.yz,1.2*(1.-f)); n.yz=rot(n.yz,1.2*(1.-f)); float yw=-1.38*s*(1.-f); q.xz=rot(vec2(q.x,q.z),yw); n.xz=rot(n.xz,yw); float fl=s*sin(T*11.+ph)*.75*f*w; q.xy=rot(q.xy,fl); n.xy=rot(n.xy,fl); p=v+q; }
  if(man&&part==0){ float sk=smoothstep(.98,.3,p.y); p.z+=sin(ph)*sign(p.x)*smoothstep(0.,.12,abs(p.x))*-.13*g*sk; p.x*=1.+.05*g*sk; }
  if(!bird||iB.z<.5) p.y+=abs(sin(ph))*uLeg*.055*g;
  if(g>1.35&&!man&&!bird){ float a=sin(ph)*.07; p.yz=rot(p.yz-vec2(uLeg,0.),a)+vec2(uLeg,0.); }
}`;

const uni = K => ({ uKind: { value: K.kind }, uLeg: { value: K.leg }, uPiv: { value: K.piv }, uJ: { value: K.joint } });
function depthMat(K) {
  const m = new THREE.MeshDepthMaterial({ depthPacking: THREE.RGBADepthPacking }), u = uni(K);
  m.onBeforeCompile = sh => { Object.assign(sh.uniforms, { uTime: G.uTime }, u); sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nuniform float uTime;\n' + ANIM_PARS).replace('#include <begin_vertex>', '#include <begin_vertex>\n vec3 dn=vec3(0.,1.,0.); animate(transformed,dn,uTime);'); };
  m.customProgramCacheKey = () => 'cdepth'; return m;
}
const PATTERNS = /* glsl */`
  vec3 an=abs(vRn); vec2 uvS=vec2(vR.z+vR.x*.35*step(an.x,an.z),vR.y); vec2 uvT=an.y>max(an.x,an.z)?vec2(vR.z,vR.x):uvS; vec3 base=diffuseColor.rgb; float px=length(fwidth(vR)), hgt=0., hard=step(.5,vB.y), hair=vF.x*.1275, head=step(4.5,vB.z)*step(vB.z,5.5), limb=step(.5,vB.z)*step(vB.z,4.5);
  #define SEEN(s) clamp(1.6-px*float(s)*2.4,0.,1.)
  float Ls=1./max(uLen,.35);
  if(hard<.5){
    float wob=texture2D(uNoise,uvT*.35).r-.5, mott=texture2D(uNoise,uvT*.9*Ls).r;
    if(uKind>.5&&uKind<1.5){ // people: linen and wool for cloth, faint pores for skin, strands for hair
      float isH=smoothstep(.02,.05,vF.x), isC=(1.-isH)*(1.-smoothstep(.02,.1,vF.y));
      { vec2 q=vec2(vR.x*.6+vR.z*.6,vR.y*.12); float st=texture2D(uNoise,q*7.).g; base*=mix(1.,.5+st*1.,isH); hgt+=st*.006*isH*SEEN(90.); }
      { float we=(sin(vR.y*900.)*.5+.5)*(sin((vR.x+vR.z)*900.)*.5+.5); float sl=texture2D(uNoise,vec2((vR.x+vR.z)*1.4,vR.y*.22)).g; base*=mix(vec3(.93+mott*.14),vec3((.84+sl*.34)*mix(1.,.86+we*.28,SEEN(300.))*mix(.8,1.,smoothstep(.02,.45,vR.y+wob*.2))),isC); hgt+=(sl*.007+we*.0006*SEEN(300.))*isC; }
    } else {
      float streak=texture2D(uNoise,vec2(uvT.x*.9,uvT.y*2.8)*1.8*Ls).g;
      base*=(.78+streak*.3+mott*.16); hgt=texture2D(uNoise,vec2(uvT.x*1.1,uvT.y*3.6)*(3.2*Ls+1.)).g*.02*min(1.,hair*30.)*SEEN(40.);
      if(uPat>.5&&uPat<1.5){ float q=head>.5?vR.z*7.+vR.y*11.:(limb>.5&&vR.y<.95?vR.y*17.:vR.z*13.-abs(vR.y-.95)*3.*sign(vR.z)); float s=smoothstep(-.12,.16,sin(q*2.1+wob*4.)); s=max(s,smoothstep(.72,.6,vR.y+vB.z*0.)*step(vB.z,.5)); base*=mix(vec3(.07,.06,.055),vec3(1.),s); }
      else if(uPat>1.5&&uPat<2.5){ vec2 c=cell(uvT*mix(3.9,5.6,head)+wob*.4); float e=c.y-c.x; float low=smoothstep(.5,1.2,vR.y); base*=mix(vec3(1.),vec3(.56,.27,.12)*(.85+.4*smoothstep(.5,.1,c.x)),smoothstep(.07,.13,e)*low); }
      else if(uPat>2.5&&uPat<3.5){ float sc=mix(mix(12.5,17.,limb),26.,head); vec2 c=cell(uvT*sc+wob); float solid=max(head,limb*smoothstep(.5,.3,vR.y)); float ring=mix(smoothstep(.15,.24,c.x)*smoothstep(.47,.38,c.x)*(.55+.45*step(.35,h21(floor(uvT*sc*2.)))),smoothstep(.3,.22,c.x),solid), in_=smoothstep(.3,.15,c.x)*(1.-solid); float up=smoothstep(.36,.5,vR.y+limb*.4); base*=mix(vec3(1.),vec3(.1,.07,.055),ring*.92*up); base*=mix(vec3(1.),vec3(.72,.5,.32),in_*up); }
      else if(uPat>3.5&&uPat<4.5){ float q=limb>.5&&vR.y<.62?vR.y*17.:(head>.5?vR.z*16.+abs(vR.x)*10.-vR.y*4.:vR.z*9.5+wob*2.+sin(vR.y*7.)*.35); float s=smoothstep(.42,.68,sin(q*1.9+wob*7.)+wob*.7)*smoothstep(.3,.5,vR.y+wob*.4+limb*.2)*(1.-smoothstep(.74,.84,vR.z)*head); base*=mix(vec3(1.),vec3(.055,.04,.035),s); }
      else if(uPat>4.5&&uPat<5.5){ vec2 c=cell(uvT*9.); base=mix(base,vec3(.86,.74,.56),smoothstep(.2,.11,c.x)*step(vB.z,.5)*smoothstep(.8,.95,vR.y)); }
      else if(uPat>5.5&&uPat<6.5){ vec2 c=cell(uvT*mix(vec2(20.,17.),vec2(30.,26.),max(head,limb))); float e=smoothstep(.0,.3,c.y-c.x); base*=(.55+.6*e)*(.82+.36*smoothstep(-.2,.3,wob)); hgt+=e*.012*SEEN(20.); }
      else if(uPat>6.5&&uPat<7.5){ if(vB.z<.5&&vR.y>.15){ vec3 e=(vR-vec3(0.,.25,-.01))/vec3(.285,.2,.35); float r=texture2D(uNoise,uvT*1.6).g; base*=.72+r*.5; hgt+=r*.006; } else { vec2 c=cell(uvT*34.); float e=smoothstep(.02,.3,c.y-c.x); base*=.62+.5*e; hgt+=e*.006*SEEN(34.); } }
      else if(uPat>8.5&&uPat<9.5){ vec2 c=cell(uvT*(26.*Ls+6.)+wob*1.5); float e=smoothstep(0.,.26,c.y-c.x), cr=texture2D(uNoise,uvT*vec2(.55,1.4)*(1.4*Ls+.35)).b; base*=(.62+cr*.34+e*.16); hgt+=(e*.010+cr*.05)*SEEN(12.); }
      else if(uPat>9.5&&uPat<10.5){ float top=smoothstep(.2,.8,vRn.y+.4); float q=sin(vR.z*21.+sin(vR.x*50.)*.5); vec2 c=cell(vec2(vR.z,vR.x*1.1)*60.); float e=smoothstep(0.,.3,c.y-c.x); base*=mix(vec3(1.35,1.3,1.1),mix(vec3(.42,.33,.2),vec3(1.12),smoothstep(-.25,.25,q)),top)*(.7+.4*e); hgt+=e*.004*SEEN(60.); }
      else if(uPat>10.5&&vF.y<.3+uGl&&vB.z<5.5&&(vB.z<.5||vB.z>4.5)){ // body feathers in overlapping rows
        float dn=7.5/max(uLen,.12)*mix(1.,1.7,head); vec2 g=vec2(atan(vRn.x,vRn.y+.001)*1.1*dn*uLen*.42,(vR.z*.75-vR.y*.65)*dn); float row=floor(g.y); g.x+=mod(row,2.)*.5; vec2 f=vec2(fract(g.x)-.5,fract(g.y)); float d=length(vec2(f.x*1.25,(1.-f.y)*.95)); float e=smoothstep(1.02,.55,d); base*=mix(1.,.76+.36*e+.1*(h21(vec2(floor(g.x),row))-.5),SEEN(dn)); hgt+=e*uLen*.012*SEEN(dn); }
    }
  }
`;
// q: shells for fur. S > 0 makes the material for S layers of strands drawn over the body.
function bodyMat(K, pat, S = 0) {
  const m = patch(new THREE.MeshLambertMaterial({ vertexColors: true }), {
    uniforms: { ...uni(K), uPat: { value: pat }, uLen: { value: K.r }, uDen: { value: K.den }, uGl: { value: K.gl }, uComb: { value: K.comb } },
    vPars: ANIM_PARS + `\nvarying vec3 vR,vRn; varying vec4 vB; varying vec2 vF; ${S ? 'flat varying float vS; uniform float uComb;' : ''}`,
    vNorm: `vColor*=vColor; vec3 ap=position; vF=aF.xy/255.; vR=position; vRn=objectNormal;
      ${S ? `float shl=(float(gl_InstanceID%${S})+1.)/${S}., fl=aF.x/2000.; vS=shl; { vec3 cd=vec3(0.,-.55,uKind>.5&&uKind<1.5?0.:-.8); cd-=objectNormal*dot(cd,objectNormal); ap+=objectNormal*(fl*shl-.0015)+cd*fl*shl*shl*uComb; }` : ''} animate(ap,objectNormal,uTime);`,
    vPos: 'transformed=ap; vB=vec4(0.,aP.w,aP.x,0.);',
    fPars: /* glsl */`varying vec3 vR,vRn; varying vec4 vB; varying vec2 vF; ${S ? 'flat varying float vS;' : ''} uniform sampler2D uNoise; uniform float uPat,uLen,uKind,uDen,uGl;
      float h21(vec2 p){ p=fract(p*vec2(.1031,.1130)); p+=dot(p,p.yx+33.33); return fract((p.x+p.y)*p.x*7.13); }
      vec2 h22(vec2 p){ return vec2(h21(p),h21(p+17.3)); }
      vec2 cell(vec2 p){ vec2 i=floor(p),f=fract(p); float a=9.,b=9.; for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){ vec2 g=vec2(x,y); vec2 o=g+h22(i+g)*.8+.1-f; float d=dot(o,o); if(d<a){b=a;a=d;}else if(d<b)b=d; } return sqrt(vec2(a,b)); }`,
    fCol: (S ? /* glsl */`{ if(vF.x<.008) discard; vec3 a=abs(vRn); vec2 u=(a.y>max(a.x,a.z)?vR.xz:a.x>a.z?vR.zy:vR.xy)*uDen*exp2(-max(0.,ceil(log2(length(fwidth(vR))*uDen*.8)))); vec2 id=floor(u); float ln=(.4+.6*h21(id))*(.72+.5*texture2D(uNoise,u*.013).r); vec2 f=fract(u)-.5+(h22(id+3.)-.5)*.45; if(vS>ln||length(f)>.66*(1.-vS/ln)+.1) discard; }` : '')
      + PATTERNS + (S ? 'base*=mix(.62,1.28,vS)*(.88+.24*h21(floor(vR.xy*uDen)));' : 'base*=mix(1.,.8,clamp(vF.x*5.,0.,1.)*uFurOn);').replace('uFurOn', '0.') + 'diffuseColor.rgb=mix(vec3(dot(base,vec3(.3,.59,.11))),base,.8);',
    fNorm: S ? '' : /* glsl */`{ vec3 sp=-vViewPosition, sx=dFdx(sp), sy=dFdy(sp), R1=cross(sy,normal), R2=cross(normal,sx); float dt=dot(sx,R1); vec2 dh=vec2(dFdx(hgt),dFdy(hgt)); vec3 gr=sign(dt)*(dh.x*R1+dh.y*R2); float ad=abs(dt); vec3 nn=ad*normal-gr*1.15; if(ad>1e-10&&dot(nn,nn)>0.) normal=normalize(mix(normal,normalize(nn),.8)); }`,
    fLit: /* glsl */`{ vec3 V=normalize(vViewPosition); float fr=pow(1.-max(dot(normal,V),0.),3.), gl=vF.y; outgoingLight+=diffuseColor.rgb*(uSunCol*.5+.12)*fr*(1.-gl*.7);
       vec3 hv=normalize(V+normalize((viewMatrix*vec4(uSunDir,0.)).xyz)); float nh=max(dot(normal,hv),0.); outgoingLight+=uSunCol*gl*(pow(nh,mix(12.,90.,gl))*gl*.75+pow(nh,8.)*.05);
       if(vB.y<.5&&vF.x>.004) outgoingLight+=diffuseColor.rgb*uSunCol*pow(nh,9.)*.22;
       if(uKind>.5&&uKind<1.5&&vF.y>.1&&vF.y<.4&&vB.y<.5) outgoingLight+=diffuseColor.rgb*vec3(.34,.07,.03)*(1.-abs(dot(normal,V)))*.8;
       if(uGl>.2) outgoingLight+=diffuseColor.rgb*mix(vec3(.05,.35,.9),vec3(.1,.9,.5),fr)*(.25+fr)*step(.2,gl)*step(gl,.7); }`,
  });
  m.customProgramCacheKey = () => 'creature' + S; return m;
}

const D = new THREE.Object3D(), fr = new THREE.Frustum(), pm = new THREE.Matrix4(), sph = new THREE.Sphere();
export class Creatures {
  constructor(scene, q) { this.scene = scene; this.K = {}; this.q = q; this.far = [55, 75, 105][q]; this.near = [8, 13, 20][q]; this.shells = [0, 6, 9][q]; this.furry = [0, 7, 11][q]; this.list = []; }
  async load(url = new URL('../../models/herd.bin', import.meta.url)) { // baked models; without them `make` sculpts coarse ones on the spot
    try {
      const r = await fetch(url); if (!r.ok) throw new Error(r.status); let b = await r.arrayBuffer(), v = new Uint8Array(b); if (v[0] === 31 && v[1] === 139) b = await new Response(new Blob([b]).stream().pipeThrough(new DecompressionStream('gzip'))).arrayBuffer();
      const n = new DataView(b).getUint32(0, true); this.pack = { b, head: JSON.parse(new TextDecoder().decode(new Uint8Array(b, 4, n))), at: 4 + n };
    } catch (e) { console.info('Baked models unavailable, sculpting instead:', e.message); }
  }
  data(id) {
    const h = this.pack?.head[id]; if (!h) { const s = FOLK[id] ? person(FOLK[id]) : BODIES[id].make(), g = s.build(FOLK[id] ? 62 : 46); return g; }
    let o = this.pack.at + h.off; const b = this.pack.b, n = h.n, al = v => v + (4 - v % 4) % 4, q = new Uint16Array(b, o, n * 4), p = new Float32Array(n * 3); o += n * 8; for (let i = 0; i < n; i++) for (let a = 0; a < 3; a++) p[i * 3 + a] = h.lo[a] + q[i * 4 + a] / 65535 * (h.hi[a] - h.lo[a]);
    const nr = new Int8Array(b, o, n * 4), c = new Uint8Array(b, o += n * 4, n * 4), a = new Uint8Array(b, o += n * 4, n * 4), f = new Uint8Array(b, o += n * 4, n * 4); o += n * 4; const idx = h.idx.map(l => { const r = new Uint16Array(b, o, l); o += al(l * 2); return r; }); return { p, n: nr, c, a, f, idx, piv: h.piv };
  }
  make(id) { // one kind at a time so the loading bar can move
    if (this.K[id]) return this.K[id];
    const folk = FOLK[id], b = BODIES[id], sp = SP[id], g = this.data(id), kind = folk ? 1 : b.kind || (sp.bird || b.wingy ? 2 : 0), N = g.p.length / 3, box = new THREE.Box3(), t = new THREE.Vector3(); let fs = 0, fn = 0;
    for (let i = 0; i < N; i++) { const pt = g.a[i * 4]; if (g.f[i * 4] > 8) { fs += g.f[i * 4] / 2000; fn++; } if (pt === 7 || pt === 8 || g.a[i * 4 + 2] > 9) continue; box.expandByPoint(t.set(g.p[i * 3], g.p[i * 3 + 1], g.p[i * 3 + 2])); } // open wings and tools do not count toward size
    box.getCenter(t); let r = 0; const v = new THREE.Vector3(); for (let i = 0; i < N; i++) { const pt = g.a[i * 4]; if (pt === 7 || pt === 8 || g.a[i * 4 + 2] > 9) continue; r = Math.max(r, v.set(g.p[i * 3], g.p[i * 3 + 1], g.p[i * 3 + 2]).distanceToSquared(t)); }
    const P = g.piv, avg = fn ? fs / fn : 0, K = this.K[id] = { cap: folk ? 14 : 26, kind, leg: P[3] ? P[3].p[1] : .2, r: Math.sqrt(r), h: box.max.y, box, tris: g.idx[0].length / 3, piv: Array.from({ length: 10 }, (_, i) => new THREE.Vector3(...(P[i] ? P[i].p : [0, 0, 0]))), joint: new THREE.Vector3(P[1]?.ky ?? .5, P[3]?.ky ?? .5, P[3]?.hk ?? 0), den: Math.min(520, Math.max(150, 7 / (avg || 1))), comb: id === 'sheep' ? .1 : .8, gl: id === 'raven' ? .3 : id === 'peacock' ? .35 : 0 };
    const A = { position: new THREE.BufferAttribute(g.p, 3), normal: new THREE.BufferAttribute(g.n, 4, true), color: new THREE.BufferAttribute(g.c, 4, true), aP: new THREE.BufferAttribute(g.a, 4), aF: new THREE.BufferAttribute(g.f, 4) }, mat = bodyMat(K, folk ? 0 : b.pat), dm = depthMat(K), sphere = new THREE.Sphere(t.clone(), K.r);
    const mesh = (idx, mt, cap, S) => { const q = new THREE.BufferGeometry(); for (const k in A) q.setAttribute(k, A[k]); q.setIndex(new THREE.BufferAttribute(idx instanceof Uint16Array ? idx : N > 65535 ? new Uint32Array(idx) : new Uint16Array(idx), 1)); q.boundingBox = box; q.boundingSphere = sphere; for (const a of ['iA', 'iB']) { const w = new THREE.InstancedBufferAttribute(new Float32Array(cap * 4), 4, false, S || 1); w.setUsage(THREE.DynamicDrawUsage); q.setAttribute(a, w); } const m = new THREE.InstancedMesh(q, mt, cap); if (S) m.instanceMatrix.meshPerAttribute = S; m.count = 0; m.visible = false; m.frustumCulled = false; m.receiveShadow = true; this.scene.add(m); return m; };
    K.L = g.idx.map((ix, i) => { const m = mesh(ix, mat, K.cap, 0); m.castShadow = i === 0 || this.q > 0; m.customDepthMaterial = dm; return m; }); K.shell = this.shells && avg > .008 && g.idx.length > 1 ? mesh(g.idx[1], bodyMat(K, folk ? 0 : b.pat, this.shells), 5, this.shells) : null; return K;
  }
  add(e) { this.make(e.body); Object.assign(e, { ph: Math.random() * 6, gait: 0, head: 0, ry: e.ry ?? Math.random() * 6.28, y: 0, swing: 0, raise: 0, wing: 0, off: 0, tool: e.tool || 0, sex: e.sex || 0, s: e.s || 1, tilt: 0, roll: 0, ...e }); this.list.push(e); return e; }
  remove(e) { const i = this.list.indexOf(e); if (i >= 0) this.list.splice(i, 1); }
  // advance the walk cycle by distance covered, so feet do not slide
  stride(e, speed, dt) { const K = this.K[e.body], leg = K.leg * e.s, run = speed / Math.max(.4, leg * 3.2); const tgt = speed < .05 ? 0 : Math.min(1.6, .45 + run * .55); e.gait += (tgt - e.gait) * Math.min(1, dt * 9); e.ph += speed * dt / Math.max(.09, leg * (e.gait > 1.35 ? .95 : .62)); }
  update(cam) {
    fr.setFromProjectionMatrix(pm.multiplyMatrices(cam.projectionMatrix, cam.matrixWorldInverse)); const c = cam.position;
    for (const k in this.K) { this.K[k].n = [0, 0, 0]; this.K[k].nf = 0; }
    for (const e of this.list) {
      if (e.hide) continue; const K = this.K[e.body], d2 = (e.x - c.x) ** 2 + (e.z - c.z) ** 2, big = Math.max(1, K.r * .8); if (d2 > this.far * this.far * big * big) continue;
      const R = K.r * e.s; sph.center.set(e.x, e.y + R * .6, e.z); sph.radius = R * 1.4; if (!fr.intersectsSphere(sph) && d2 > 260) continue;
      const n2 = this.near * this.near * big * big, l = Math.min(K.L.length - 1, d2 < n2 ? 0 : d2 < n2 * 6.5 ? 1 : 2), i = K.n[l]; if (i >= K.cap) continue; K.n[l]++;
      D.position.set(e.x, e.y + e.off, e.z); D.rotation.set(e.tilt, e.ry, e.roll, 'YXZ'); D.scale.setScalar(e.s); D.updateMatrix(); const m = K.L[l]; m.setMatrixAt(i, D.matrix);
      m.geometry.attributes.iA.setXYZW(i, e.ph, e.gait, e.head, e.sex + e.tool * 2); m.geometry.attributes.iB.setXYZW(i, e.swing, e.raise, e.wing, e.swingL || 0);
      if (K.shell && K.nf < 5 && d2 < this.furry * this.furry * big * big) { const f = K.nf++, q = K.shell; q.setMatrixAt(f, D.matrix); q.geometry.attributes.iA.setXYZW(f, e.ph, e.gait, e.head, e.sex + e.tool * 2); q.geometry.attributes.iB.setXYZW(f, e.swing, e.raise, e.wing, e.swingL || 0); }
    }
    for (const k in this.K) { const K = this.K[k]; [...K.L, K.shell].forEach((m, l) => { if (!m) return; const s = m === K.shell, n = s ? K.nf : K.n[l]; m.count = s ? n * this.shells : n; m.visible = n > 0; if (n) { m.instanceMatrix.needsUpdate = true; m.geometry.attributes.iA.needsUpdate = true; m.geometry.attributes.iB.needsUpdate = true; } }); }
  }
}
