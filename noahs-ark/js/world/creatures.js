// All creatures and people: one instanced draw per kind and LOD. Skeleton maths runs in the vertex shader,
// driven by eight numbers per instance, so a hundred walking animals cost the CPU almost nothing.
import * as THREE from '../../vendor/three.module.min.js';
import { G, patch } from './atmos.js';
import { BODIES, FOLK, person } from './bodies.js';
import { SP } from '../sim/data.js';

const ANIM_PARS = /* glsl */`
attribute vec4 aP; attribute vec3 aPv; attribute vec4 iA; attribute vec4 iB; uniform float uKind,uLeg; 
#ifndef ANIM_TIME
#define ANIM_TIME
#endif
vec2 rot(vec2 v,float a){ float c=cos(a),s=sin(a); return vec2(v.x*c-v.y*s,v.x*s+v.y*c); }
void animate(inout vec3 p,inout vec3 n,float T){
  float ph=iA.x,g=iA.y,sex=mod(iA.w,2.),tool=floor(iA.w*.5+.01); int part=int(aP.x+.5); float w=aP.y; vec3 v=aPv;
  if((aP.z>.5&&aP.z<1.5&&sex<.5)||(aP.z>9.5&&abs(aP.z-10.-tool)>.5)){ p=v; return; }
  bool man=uKind>.5&&uKind<1.5, bird=uKind>1.5&&uKind<2.5;
  if(uKind>2.5){ float a=sin(p.z*4.6+ph*1.2)*.17*(.35+g)*smoothstep(1.1,.2,p.z); p.x+=a; float hd=smoothstep(.55,1.,p.z); p.y+=hd*(.05+iB.y*.35); return; }
  if(part>=1&&part<=4){
    bool front=part<3; float o=(part==1||part==4)?0.:3.1416; if(man) o=(part==1||part==3)?0.:3.1416; if(man&&part==4) o=3.1416; if(man&&part==1) o=3.1416; if(man&&part==2) o=0.;
    if(g>1.35&&!man&&!bird) o=(part==1?0.:part==2?.7:part==3?3.3:4.);      // gallop
    float s=ph+o, amp=(man?(front?.62:.62):.5)*min(g,1.5);
    if(!(man&&front)){ float ky=v.y*.5; float kw=smoothstep(ky+uLeg*.09,ky-uLeg*.09,p.y); float kb=max(0.,cos(s))*1.05*min(g,1.5)*kw*(front&&!man?-1.:1.); if(bird) kb*=1.2; p.yz=rot(p.yz-vec2(ky,v.z),kb)+vec2(ky,v.z); n.yz=rot(n.yz,kb); }
    float a=-sin(s)*amp*w;
    if(man&&front){ float lift=iB.y*2.65+(part==2?iB.x:iB.w); a=(sin(s)*-.6*min(g,1.3)*(1.-min(1.,iB.y+abs(part==2?iB.x:iB.w)*.6))-lift-.08)*w; }
    p.yz=rot(p.yz-v.yz,a)+v.yz; n.yz=rot(n.yz,a);
  } else if(part==5){ float a=(iA.z+sin(ph*(man?2.:1.)+.6)*.045*g+sin(T*1.3+iA.x)*.02)*w; float b=sin(T*.7+ph*.13)*.1*w*(1.-min(g,1.)); p.yz=rot(p.yz-v.yz,a)+v.yz; n.yz=rot(n.yz,a); p.xz=rot(p.xz-v.xz,b)+v.xz; n.xz=rot(n.xz,b); }
  else if(part==6){ float b=sin(T*2.1+ph*.5+p.y*2.)*.24*w*w; p.xz=rot(p.xz-v.xz,b)+v.xz; }
  else if(part==7||part==8){ float s=part==7?1.:-1.; float f=iB.z; vec3 q=p-v; q.yz=rot(q.yz,1.2*(1.-f)); n.yz=rot(n.yz,1.2*(1.-f)); float yw=-1.38*s*(1.-f); q.xz=rot(vec2(q.x,q.z),yw); n.xz=rot(n.xz,yw); float fl=s*sin(T*11.+ph)*.75*f*w; q.xy=rot(q.xy,fl); n.xy=rot(n.xy,fl); p=v+q; }
  if(man&&part==0){ float sk=smoothstep(.98,.3,p.y); p.z+=sin(ph)*sign(p.x)*smoothstep(0.,.12,abs(p.x))*-.13*g*sk; p.x*=1.+.05*g*sk; }
  if(!bird||iB.z<.5) p.y+=abs(sin(ph))*uLeg*.055*g;
  if(g>1.35&&!man&&!bird){ float a=sin(ph)*.07; p.yz=rot(p.yz-vec2(uLeg,0.),a)+vec2(uLeg,0.); }
}`;

const depthMats = {};
function depthMat(kind, leg) {
  const m = new THREE.MeshDepthMaterial({ depthPacking: THREE.RGBADepthPacking }); const u = { uKind: { value: kind }, uLeg: { value: leg } };
  m.onBeforeCompile = sh => { Object.assign(sh.uniforms, { uTime: G.uTime }, u); sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nuniform float uTime;\n' + ANIM_PARS).replace('#include <begin_vertex>', '#include <begin_vertex>\n vec3 dn=vec3(0.,1.,0.); animate(transformed,dn,uTime);'); };
  m.customProgramCacheKey = () => 'cdepth'; return m;
}
const SHARED = { key: 'creature' };
function bodyMat(pat, kind, leg, len) {
  const m = patch(new THREE.MeshLambertMaterial({ vertexColors: true }), {
    uniforms: { uKind: { value: kind }, uLeg: { value: leg }, uPat: { value: pat }, uLen: { value: len } },
    vPars: ANIM_PARS + '\nvarying vec3 vR; varying vec3 vRn; varying vec4 vB;',
    vNorm: 'vec3 ap=position; animate(ap,objectNormal,uTime);', vPos: 'transformed=ap; vR=position; vRn=normal; vB=vec4(iB.w,aP.w,aP.x,iA.w);',
    fPars: /* glsl */`varying vec3 vR; varying vec3 vRn; varying vec4 vB; uniform sampler2D uNoise; uniform float uPat,uLen;
      float h21(vec2 p){ return fract(sin(dot(p,vec2(41.3,289.1)))*43758.5); }
      vec2 h22(vec2 p){ return vec2(h21(p),h21(p+17.3)); }
      vec2 cell(vec2 p){ vec2 i=floor(p),f=fract(p); float a=9.,b=9.; for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){ vec2 g=vec2(x,y); vec2 o=g+h22(i+g)*.8+.1-f; float d=dot(o,o); if(d<a){b=a;a=d;}else if(d<b)b=d; } return sqrt(vec2(a,b)); }`,
    fCol: /* glsl */`
      vec3 an=abs(vRn); vec2 uvS=vec2(vR.z+vR.x*.35*step(an.x,an.z),vR.y); vec2 uvT=an.y>max(an.x,an.z)?vec2(vR.z,vR.x):uvS; vec3 base=diffuseColor.rgb;
      if(vB.y<.5){
      float fur=texture2D(uNoise,vec2(uvT.x*1.1,uvT.y*2.6)*(1.8/max(uLen,.35))).a*.5+texture2D(uNoise,uvT*2.3/max(uLen,.4)).g*.5; base*=.80+fur*.4;
      float wob=texture2D(uNoise,uvT*.35).r-.5; float bodyish=step(vB.z,.5)+step(4.5,vB.z);
      if(uPat>.5&&uPat<1.5){ float q=vB.z>4.5&&vB.z<5.5?vR.z*7.+vR.y*11.:(vB.z>.5?vR.y*17.:vR.z*13.-abs(vR.y-.95)*3.*sign(vR.z)); float s=smoothstep(-.12,.22,sin(q*2.1+wob*4.)); base*=mix(vec3(.075,.065,.06),vec3(1.),s); }
      else if(uPat<2.5&&uPat>1.5){ vec2 c=cell(uvT*vec2(3.6,3.6)+wob*.4); float e=c.y-c.x; float low=smoothstep(.45,1.15,vR.y); base*=mix(vec3(1.),vec3(.60,.33,.17),smoothstep(.07,.16,e)*low); }
      else if(uPat<3.5&&uPat>2.5){ float sc=vB.z>4.5&&vB.z<5.5?17.:10.5; vec2 c=cell(uvT*sc+wob); float ring=smoothstep(.17,.25,c.x)*smoothstep(.46,.38,c.x), in_=smoothstep(.3,.15,c.x); base*=mix(vec3(1.),vec3(.13,.09,.07),ring*.92); base*=mix(vec3(1.),vec3(.74,.55,.38),in_); }
      else if(uPat<4.5&&uPat>3.5){ float q=vB.z>.5&&vB.z<4.5?vR.y*15.:(vB.z>4.5&&vB.z<5.5?vR.z*13.+abs(vR.x)*9.:vR.z*9.5+wob*2.); float s=smoothstep(.45,.78,sin(q*1.9+wob*7.)+wob*.7)*smoothstep(.28,.48,vR.y+wob*.4); base*=mix(vec3(1.),vec3(.07,.05,.045),s); }
      else if(uPat<5.5&&uPat>4.5){ vec2 c=cell(uvT*8.); base=mix(base,vec3(.93,.84,.68),smoothstep(.2,.13,c.x)*step(vB.z,.5)*smoothstep(.72,.9,vR.y)); }
      else if(uPat<6.5&&uPat>5.5){ vec2 c=cell(uvT*vec2(15.,12.)); base*=.62+.55*smoothstep(.02,.28,c.y-c.x); }
      else if(uPat<7.5&&uPat>6.5&&vB.z<.5){ vec2 c=cell(vec2(vR.z,vR.x)*8.6+3.); base*=mix(.4,1.18,smoothstep(.03,.17,c.y-c.x))*(.8+.4*smoothstep(.5,.0,c.x)); }
      else if(uPat<8.5&&uPat>7.5&&vB.z>5.5&&vB.z<6.5&&vR.z<-.6){ vec2 g=vec2(vR.x*9.,vR.z*7.)+vec2(0.,step(1.,mod(floor(vR.x*9.),2.))*.5); vec2 f=fract(g)-.5; float d=length(f*vec2(1.,1.1)); base=mix(base,vec3(.72,.55,.16),smoothstep(.42,.36,d)); base=mix(base,vec3(.05,.5,.55),smoothstep(.3,.25,d)); base=mix(base,vec3(.03,.05,.3),smoothstep(.17,.12,d)); }
      else if(uPat<9.5&&uPat>8.5){ float cr=texture2D(uNoise,uvT*vec2(.55,1.2)).b; base*=.72+cr*.42; }
      else if(uPat>9.5){ float q=sin(vR.z*24.); base*=mix(vec3(.45,.36,.24),vec3(1.15),smoothstep(-.3,.3,q+sin(vR.x*60.)*.3)); }
      }
      diffuseColor.rgb=base;`,
    fLit: /* glsl */`{ vec3 V=normalize(vViewPosition); float fr=pow(1.-max(dot(normal,V),0.),3.); outgoingLight+=diffuseColor.rgb*(uSunCol*.55+.12)*fr*(1.-vB.y*.6);
       if(vB.y>.5){ vec3 hv=normalize(V+(viewMatrix*vec4(uSunDir,0.)).xyz); outgoingLight+=uSunCol*pow(max(dot(normal,hv),0.),60.)*.8; }
       if(uPat>7.5&&uPat<8.5) outgoingLight+=diffuseColor.rgb*vec3(.1,.9,.8)*fr*.9; }`,
  });
  m.customProgramCacheKey = () => SHARED.key; return m;
}

const D = new THREE.Object3D(), fr = new THREE.Frustum(), pm = new THREE.Matrix4(), sph = new THREE.Sphere();
export class Creatures {
  constructor(scene, q) { this.scene = scene; this.K = {}; this.q = q; this.far = [55, 75, 105][q]; this.near = [9, 16, 26][q]; this.list = []; }
  // build one kind at a time so the loading bar can move
  make(id) {
    if (this.K[id]) return this.K[id];
    const folk = FOLK[id], b = BODIES[id], sp = SP[id], s = folk ? person(folk) : b.make(), kind = folk ? 1 : b.kind || (sp.bird || b.wingy ? 2 : 0);
    const small = ['hare', 'dove', 'raven', 'fox', 'tortoise', 'serpent'].includes(id), hi = [34, 44, 58][this.q] * (small ? .72 : 1) * (folk ? 1.25 : 1) * (id === 'giraffe' || id === 'crocodile' ? 1.3 : id === 'peacock' ? 1.2 : 1), g0 = s.build(Math.round(hi)), g1 = s.build(Math.round(small ? 20 : 26));
    const leg = s.piv[3] ? s.piv[3].p[1] : .2, len = g0.boundingSphere.radius, mat = bodyMat(folk ? 0 : b.pat, kind, leg, len), dm = depthMat(kind, leg), cap = folk ? 14 : 26;
    const L = [g0, g1].map((g, i) => { for (const a of ['iA', 'iB']) { const t = new THREE.InstancedBufferAttribute(new Float32Array(cap * 4), 4); t.setUsage(THREE.DynamicDrawUsage); g.setAttribute(a, t); } const m = new THREE.InstancedMesh(g, mat, cap); m.count = 0; m.visible = false; m.frustumCulled = false; m.castShadow = i === 0 || this.q > 0; m.receiveShadow = true; m.customDepthMaterial = dm; this.scene.add(m); return m; });
    return this.K[id] = { L, cap, kind, leg, r: len, h: g0.boundingBox.max.y, tris: g0.index.count / 3, box: g0.boundingBox };
  }
  add(e) { this.make(e.body); Object.assign(e, { ph: Math.random() * 6, gait: 0, head: 0, ry: e.ry ?? Math.random() * 6.28, y: 0, swing: 0, raise: 0, wing: 0, off: 0, tool: e.tool || 0, sex: e.sex || 0, s: e.s || 1, tilt: 0, roll: 0, ...e }); this.list.push(e); return e; }
  remove(e) { const i = this.list.indexOf(e); if (i >= 0) this.list.splice(i, 1); }
  // advance the walk cycle by distance covered, so feet do not slide
  stride(e, speed, dt) { const K = this.K[e.body], leg = K.leg * e.s, run = speed / Math.max(.4, leg * 3.2); const tgt = speed < .05 ? 0 : Math.min(1.6, .45 + run * .55); e.gait += (tgt - e.gait) * Math.min(1, dt * 9); e.ph += speed * dt / Math.max(.09, leg * (e.gait > 1.35 ? .95 : .62)); }
  update(cam) {
    fr.setFromProjectionMatrix(pm.multiplyMatrices(cam.projectionMatrix, cam.matrixWorldInverse)); const c = cam.position;
    for (const k in this.K) this.K[k].n = [0, 0];
    for (const e of this.list) {
      if (e.hide) continue; const K = this.K[e.body], d2 = (e.x - c.x) ** 2 + (e.z - c.z) ** 2, big = Math.max(1, K.r * .8); if (d2 > this.far * this.far * big * big) continue;
      const R = K.r * e.s; sph.center.set(e.x, e.y + R * .6, e.z); sph.radius = R * 1.4; if (!fr.intersectsSphere(sph) && d2 > 260) continue;
      const l = d2 < this.near * this.near * big * big ? 0 : 1, i = K.n[l]; if (i >= K.cap) continue; K.n[l]++;
      D.position.set(e.x, e.y + e.off, e.z); D.rotation.set(e.tilt, e.ry, e.roll, 'YXZ'); D.scale.setScalar(e.s); D.updateMatrix(); const m = K.L[l]; m.setMatrixAt(i, D.matrix);
      m.geometry.attributes.iA.setXYZW(i, e.ph, e.gait, e.head, e.sex + e.tool * 2); m.geometry.attributes.iB.setXYZW(i, e.swing, e.raise, e.wing, e.swingL || 0);
    }
    for (const k in this.K) { const K = this.K[k]; K.L.forEach((m, l) => { const n = K.n[l]; m.count = n; m.visible = n > 0; if (n) { m.instanceMatrix.needsUpdate = true; m.geometry.attributes.iA.needsUpdate = true; m.geometry.attributes.iB.needsUpdate = true; } }); }
  }
}
