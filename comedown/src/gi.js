// Global illumination: SDF scene volume -> lit voxel radiance -> 4 world-space radiance cascades -> L1 SH probe grid.
import { gl, Program, texture, target, bind, fullscreen, upload3D, upload2D } from './gl.js';
import { FRAME, LIB, SKY, VOLUME, PROBES } from './shaders/common.js';

export class GI {
  // Some hosts refuse a worker from a file URL; then the same script is started from a blob. Bakes asked for meanwhile wait.
  startWorker() {
    const url = new URL('./giworker.js', import.meta.url); this.queue = []; let tried = false; const use = w => { this.worker = w; w.onmessage = e => { this.heard = true; this.onBaked(e.data); }; w.onerror = () => { if (!this.heard) viaBlob(); }; };
    const viaBlob = async () => { if (tried) return; tried = true; this.worker = null; const src = await (await fetch(url)).text(); use(new Worker(URL.createObjectURL(new Blob([src], { type: 'text/javascript' })))); const last = this.queue.at(-1); if (last) this.worker.postMessage(last); };
    try { use(new Worker(url)); } catch { viaBlob(); }
  }
  constructor(q) {
    this.q = q; const [vx, vy, vz] = q.vol; this.dims = q.vol;
    const mk = (fmt, data) => texture({ w: vx, h: vz, d: vy, fmt, data });
    this.sdf = [0, 1].map(() => mk('R8', new Uint8Array(vx * vy * vz).fill(255))); this.alb = [0, 1].map(() => mk('RGBA8')); this.top = [0, 1].map(() => texture({ w: vx, h: vz, fmt: 'R32F', filter: 'nearest', data: new Float32Array(vx * vz).fill(-100) }));
    this.rad = mk('RGBA16F'); this.radT = Array.from({ length: vy }, (_, i) => target([{ t: this.rad, layer: i }]));
    const [px, py, pz] = q.probes; this.pd = q.probes; this.casc = [];
    for (let i = 0; i < 4; i++) { const n = [px >> i, py >> i, pz >> i], D = 4 << i, t = texture({ w: n[0] * D, h: n[2] * n[1] * D, fmt: 'RGBA16F' }); this.casc.push({ n, D, t, fb: target([t]) }); }
    this.sh = [0, 1, 2].map(() => texture({ w: px, h: pz, d: py, fmt: 'RGBA16F' })); this.shT = Array.from({ length: py }, (_, i) => target(this.sh.map(t => ({ t, layer: i }))));
    this.cur = 0; this.origin = [0, 0, 0]; this.vox = .5; this.spacing = 1.25; this.pending = false; this.req = 0; this.slice = 0; this.frame = 0; this.prims = null; this.ready = false; this.fresh = 2;
    this.startWorker();

    const LIGHTS = `uniform vec4 uLP[16];uniform vec4 uLC[16];uniform int uLN;`;
    this.pInject = new Program('gi-inject', null, FRAME + LIB + SKY + VOLUME.replace('uniform sampler3D uRad;', '').replace(/vec3 radAt[^\n]*\n/, '') + PROBES + LIGHTS + `
     uniform sampler3D uAlb;uniform float uLayer;in vec2 vUV;out vec4 o;
     void main(){vec3 p=uVol.xyz+vec3(gl_FragCoord.x,uLayer+.5,gl_FragCoord.y)*uVol.w;float d=sdfAt(p);if(abs(d)>uVol.w*1.6){o=vec4(0);return;}
      vec4 a=texelFetch(uAlb,ivec3(gl_FragCoord.xy,int(uLayer)),0);vec3 al=a.rgb*a.rgb;float e=a.a*a.a*32.;vec3 n=sdfN(p),q=p+n*(uVol.w*1.4-d);vec3 L=vec3(0);
      float nl=dot(n,uSunDir.xyz);if(nl>0.)L+=uSunCol.rgb*nl*sdfShadow(q,uSunDir.xyz,40.,10.,20);
      for(int i=0;i<uLN;i++){vec3 v=uLP[i].xyz-q;float r=length(v);if(r>uLP[i].w)continue;v/=r;float c=dot(n,v);if(c<=0.)continue;float w=sq(sat(1.-sq(sq(r/uLP[i].w))))/(r*r+.25);L+=uLC[i].rgb*c*w*sdfShadow(q,v,r-.3,6.,8);}
      vec3 ir=giAt(q+n*uProbe.w*.4,n);o=vec4(al*(L/PI+ir*.95)+al*e,1.);}`);
    this.pTrace = [0, 1, 2, 3].map(i => new Program('rc-trace' + i, null, FRAME + LIB + SKY + VOLUME + `
     #define CI ${i}
     #define DN ${4 << i}
     uniform sampler2D uUp;uniform vec4 uO;uniform ivec3 uN;uniform vec4 uUO;uniform ivec3 uUN;uniform vec2 uIv;in vec2 vUV;out vec4 o;
     vec3 dirOf(ivec2 t,int D){return octDec((vec2(t)+.5)/float(D)*2.-1.);}
     #if CI<3
     // Bilinear in xz inside a probe tile, linear between y slices; alpha carries probe validity.
     vec4 upS(ivec2 t,vec3 g){int D=DN*2;vec3 n=vec3(uUN);vec2 c=clamp(g.xz,vec2(.5),n.xz-.5);float y=clamp(g.y-.5,0.,n.y-1.);float y0=floor(y),fy=y-y0;vec2 sz=vec2(n.x*float(D),n.z*n.y*float(D));
      vec4 r=vec4(0);for(int k=0;k<2;k++){float yy=min(y0+float(k),n.y-1.);vec2 u=vec2(float(t.x)*n.x+c.x,(float(t.y)*n.y+yy)*n.z+c.y)/sz;r+=textureLod(uUp,u,0.)*(k==0?1.-fy:fy);}return r;}
     #endif
     void main(){ivec2 f=ivec2(gl_FragCoord.xy);ivec2 t=ivec2(f.x/uN.x,f.y/(uN.z*uN.y));int row=f.y%(uN.z*uN.y);ivec3 pi=ivec3(f.x%uN.x,row/uN.z,row%uN.z);
      vec3 p=uO.xyz+(vec3(pi)+.5)*uO.w;float s0=sdfAt(p);if(s0<uVol.w*.15&&CI<2){o=vec4(0);return;}
      vec3 d=dirOf(t,DN);bool left;float h=sdfTrace(p,d,uIv.x,uIv.y,CI==0?10:CI==1?14:18,left);
      if(h>=0.){vec3 q=p+d*h;o=vec4(radAt(q-d*uVol.w*.1),1.);return;}
      #if CI==3
      vec3 s=d.y>-.05?skyFull(d):uSkyC.rgb*.5;float city=smoothstep(.0,.35,d.y);if(uMisc.x<.5||uMisc.x>1.5)s*=mix(.45,1.,city);o=vec4(s,1.);
      #else
      vec3 g=(p+d*uIv.y*.0-uUO.xyz)/uUO.w;vec4 r=vec4(0);for(int k=0;k<4;k++)r+=upS(t*2+ivec2(k&1,k>>1),g);o=r.a>.001?vec4(r.rgb/r.a,1.):vec4(uSkyC.rgb*.2,1.);
      #endif
     }`));
    this.pSH = new Program('rc-sh', null, LIB + `uniform sampler2D uC0;uniform ivec3 uN;uniform int uLayer;in vec2 vUV;layout(location=0)out vec4 R;layout(location=1)out vec4 G;layout(location=2)out vec4 B;
     void main(){ivec2 f=ivec2(gl_FragCoord.xy);vec3 c0=vec3(0);mat3 c1=mat3(0.);float w=0.,ws=0.;for(int y=0;y<4;y++)for(int x=0;x<4;x++){vec3 d=octDec((vec2(x,y)+.5)/4.*2.-1.);vec4 s=texelFetch(uC0,ivec2(x*uN.x+f.x,(y*uN.y+uLayer)*uN.z+f.y),0);float sa=1.;ws+=s.a;c0+=s.rgb*sa;c1+=outerProduct(s.rgb,d)*sa;w+=sa;}
      if(ws<8.){R=G=B=vec4(0);return;}c0/=w;c1/=w;c1=c1*2.; // irradiance/PI convention: r0 = mean radiance, r1 = 2/3 * 3 * mean(L*d)
      R=vec4(c0.r,c1[0].r,c1[1].r,c1[2].r);G=vec4(c0.g,c1[0].g,c1[1].g,c1[2].g);B=vec4(c0.b,c1[0].b,c1[1].b,c1[2].b);}`);
    // Fill invalid (in-wall) probes from valid neighbours so interpolation does not leak darkness.
    this.shB = [0, 1, 2].map(() => texture({ w: px, h: pz, d: py, fmt: 'RGBA16F' })); this.shBT = Array.from({ length: py }, (_, i) => target(this.shB.map(t => ({ t, layer: i }))));
    this.pFill = new Program('rc-fill', null, LIB + `uniform sampler3D uShR;uniform sampler3D uShG;uniform sampler3D uShB;uniform int uLayer;uniform ivec3 uN;layout(location=0)out vec4 R;layout(location=1)out vec4 G;layout(location=2)out vec4 B;
     void main(){ivec3 f=ivec3(gl_FragCoord.xy,uLayer);R=texelFetch(uShR,f,0);G=texelFetch(uShG,f,0);B=texelFetch(uShB,f,0);if(R.x+G.x+B.x>0.)return;float w=0.;
      for(int i=0;i<27;i++){ivec3 o=ivec3(i%3,(i/3)%3,i/9)-1,q=clamp(f+o,ivec3(0),uN.xzy-1);vec4 r=texelFetch(uShR,q,0),g=texelFetch(uShG,q,0),b=texelFetch(uShB,q,0);if(r.x+g.x+b.x<=0.)continue;float k=1./float(dot(vec3(o),vec3(o))+.5);R+=r*k;G+=g*k;B+=b*k;w+=k;}
      if(w>0.){R/=w;G/=w;B/=w;}}`);
  }
  // Which SH set the shaders should read (the filled copy).
  get shOut() { return this.shB; }
  setScene(prims, vox, spacing) { this.prims = prims; this.vox = vox; this.spacing = spacing; this.ready = false; this.pending = false; this.origin = null; this.req++; }
  bake(center) {
    const q = this.vox * 16, d = this.dims, snap = (c, n, off = .5) => Math.floor((c - n * this.vox * off) / q + .5) * q;
    const o = [snap(center[0], d[0]), snap(center[1], d[1], .32), snap(center[2], d[2])];
    if (this.pending || (this.origin && o.every((v, i) => Math.abs(v - this.origin[i]) < q * .75))) return;
    // Cull to the volume before sending.
    const P = this.prims, S = 20, r = d.map(n => n * this.vox), out = []; const m = this.vox * 10;
    for (let k = 0; k < P.length; k += S) { const e = Math.hypot(P[k + 4], P[k + 5], P[k + 6]) + m; if (P[k + 1] + e < o[0] || P[k + 1] - e > o[0] + r[0] || P[k + 2] + e < o[1] || P[k + 2] - e > o[1] + r[1] || P[k + 3] + e < o[2] || P[k + 3] - e > o[2] + r[2]) continue; for (let j = 0; j < S; j++) out.push(P[k + j]); }
    this.pending = true; const msg = { id: this.req, prims: new Float32Array(out), origin: o, vox: this.vox, dims: d }; this.queue = [msg]; this.worker?.postMessage(msg);
  }
  onBaked(m) {
    if (m.id !== this.req) return; const i = 1 - this.cur; upload3D(this.sdf[i], m.S); upload3D(this.alb[i], m.C); upload2D(this.top[i], m.T);
    this.cur = i; this.origin = m.origin; this.pending = false; this.ready = true; this.fresh = 2; this.topData = m.T;
  }
  frameData(cam) {
    this.willUpdate = this.fresh > 0 || (this.frame + 1) % this.q.giPeriod === 0 || !this.pO;
    const s = this.spacing, n = this.pd, c = this.origin || [0, 0, 0], bias = [.5, .35, .5];
    if (this.willUpdate) this.pO = this.casc.map((k, i) => { const sp = s * (1 << i); return [0, 1, 2].map(a => Math.floor((cam[a] - k.n[a] * sp * bias[a]) / sp) * sp).concat(sp); });
    return { vol: [...c, this.vox], voln: [...this.dims], probe: this.pO[0], proben: n };
  }
  bindVol(p) { return p.tex('uSdf', this.sdf[this.cur]).tex('uRad', this.rad).tex('uTop', this.top[this.cur]); }
  bindSH(p) { return p.tex('uShR', this.shB[0]).tex('uShG', this.shB[1]).tex('uShB', this.shB[2]); }
  update(lights) {
    if (!this.ready) return; gl.disable(gl.DEPTH_TEST); gl.disable(gl.BLEND); gl.disable(gl.CULL_FACE);
    const n = Math.min(16, lights.length), LP = new Float32Array(64), LC = new Float32Array(64);
    for (let i = 0; i < n; i++) { const l = lights[i]; LP.set([...l.pos, l.r], i * 4); LC.set([...l.col, 0], i * 4); }
    const all = this.fresh > 0, ny = this.dims[1], cnt = all ? ny : this.q.slices, p = this.pInject.use(); this.bindVol(p); this.bindSH(p); p.tex('uAlb', this.alb[this.cur]).set('uLP', LP).set('uLC', LC).set('uLN', n);
    for (let i = 0; i < cnt; i++) { const y = this.slice = (this.slice + 1) % ny; bind(this.radT[y]); p.set('uLayer', y); fullscreen(); }
    if (all) this.fresh--;
    this.frame++; if (!all && !this.willUpdate) return;
    const iv = [[0, 1.1], [1.1, 4.4], [4.4, 14], [14, 56]];
    for (let i = 3; i >= 0; i--) {
      const c = this.casc[i], u = this.casc[i + 1], t = this.pTrace[i].use(); this.bindVol(t); t.set('uO', this.pO[i]).set('uN', c.n).set('uIv', iv[i].map(v => v * this.spacing));
      if (u) t.tex('uUp', u.t).set('uUO', this.pO[i + 1]).set('uUN', u.n); bind(c.fb); fullscreen();
    }
    const c0 = this.casc[0], s = this.pSH.use().tex('uC0', c0.t).set('uN', c0.n); this.shT.forEach((t, y) => { bind(t); s.set('uLayer', y); fullscreen(); });
    const f = this.pFill.use().tex('uShR', this.sh[0]).tex('uShG', this.sh[1]).tex('uShB', this.sh[2]).set('uN', c0.n); this.shBT.forEach((t, y) => { bind(t); f.set('uLayer', y); fullscreen(); });
  }
}
