// Post chain: HDR scene with MSAA, bloom pyramid, light shafts, filmic grade. Four small full-screen passes.
import * as THREE from '../../vendor/three.module.min.js';
import { G } from './atmos.js';
const VS = 'varying vec2 vU; void main(){ vU=uv; gl_Position=vec4(position.xy,0.,1.); }';
const pass = (u, fs) => new THREE.ShaderMaterial({ uniforms: u, vertexShader: VS, fragmentShader: 'varying vec2 vU;\n' + fs, depthTest: false, depthWrite: false, toneMapped: false });
export class Post {
  constructor(r, q) {
    this.r = r; this.q = q; const ok = r.extensions.has('EXT_color_buffer_float') || r.extensions.has('EXT_color_buffer_half_float'); this.type = ok ? THREE.HalfFloatType : THREE.UnsignedByteType;
    const T = (s = 0, depth = false) => new THREE.WebGLRenderTarget(4, 4, { type: this.type, samples: s, depthBuffer: depth, minFilter: THREE.LinearFilter, magFilter: THREE.LinearFilter });
    this.main = T([0, 2, 4][q], true); this.mips = Array.from({ length: q ? 5 : 4 }, () => T()); this.rays = T();
    this.quad = new THREE.Mesh(new THREE.PlaneGeometry(2, 2)); this.quad.frustumCulled = false; this.cam = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1); this.s = new THREE.Scene(); this.s.add(this.quad);
    this.down = pass({ t: { value: null }, px: { value: new THREE.Vector2() }, first: { value: 0 } }, `uniform sampler2D t; uniform vec2 px; uniform float first;
      vec3 f(vec2 o){ vec3 c=min(texture2D(t,vU+o*px).rgb,vec3(24.)); if(first>.5){ float l=max(c.r,max(c.g,c.b)); c*=smoothstep(.85,1.9,l); c/=1.+l*.12; } return c; }
      void main(){ vec3 a=f(vec2(0.))*.25; a+=(f(vec2(-1.,-1.))+f(vec2(1.,-1.))+f(vec2(-1.,1.))+f(vec2(1.,1.)))*.125; a+=(f(vec2(-2.,0.))+f(vec2(2.,0.))+f(vec2(0.,2.))+f(vec2(0.,-2.)))*.0625; gl_FragColor=vec4(a,1.); }`);
    this.up = pass({ t: { value: null }, px: { value: new THREE.Vector2() } }, `uniform sampler2D t; uniform vec2 px; void main(){ vec3 c=vec3(0.); for(int x=-1;x<=1;x++)for(int y=-1;y<=1;y++){ float w=(x==0?2.:1.)*(y==0?2.:1.); c+=texture2D(t,vU+vec2(x,y)*px).rgb*w; } gl_FragColor=vec4(c/16.,1.); }`); this.up.blending = THREE.AdditiveBlending; this.up.transparent = true;
    this.ray = pass({ t: { value: null }, sp: { value: new THREE.Vector2() }, k: { value: 0 } }, `uniform sampler2D t; uniform vec2 sp; uniform float k; void main(){ vec2 d=(sp-vU)/22.; vec2 u=vU; vec3 c=vec3(0.); float w=1.; for(int i=0;i<22;i++){ u+=d*.92; c+=texture2D(t,clamp(u,0.,1.)).rgb*w; w*=.93; } gl_FragColor=vec4(c/22.*k,1.); }`);
    this.out = pass({ t: { value: null }, b: { value: null }, g: { value: null }, uTime: G.uTime, ex: { value: 1 }, bl: { value: .5 }, doom: G.uDoom, fade: { value: 0 }, fadeC: { value: new THREE.Color(0) }, asp: { value: 1 }, vig: { value: .22 }, bars: { value: 0 } }, `
      uniform sampler2D t,b,g; uniform float uTime,ex,bl,doom,fade,asp,vig,bars; uniform vec3 fadeC;
      vec3 aces(vec3 x){ return clamp((x*(2.51*x+.03))/(x*(2.43*x+.59)+.14),0.,1.); }
      void main(){ vec3 c=texture2D(t,vU).rgb; c+=texture2D(b,vU).rgb*bl+texture2D(g,vU).rgb; c*=ex*.78; c=aces(c);
        float l=dot(c,vec3(.2126,.7152,.0722)); c=mix(vec3(l),c,1.02-doom*.14); c=mix(c,c*vec3(1.05,.97,.90)+vec3(.012,.0,.008),doom*.7); c+=(1.-l)*vec3(-.004,.004,.012);
        vec2 q=(vU-.5)*vec2(min(asp,1.4),min(1./asp,1.4)); c*=1.-vig*smoothstep(.2,1.,dot(q,q)*2.2); c=mix(c,fadeC,fade);
        c=pow(max(c,0.),vec3(1./2.2)); c+=(fract(sin(dot(gl_FragCoord.xy+fract(uTime)*61.,vec2(12.98,78.23)))*43758.5)-.5)/170.; c*=step(bars,min(vU.y,1.-vU.y)+1e-4); gl_FragColor=vec4(c,1.); }`);
    this.v = new THREE.Vector3();
  }
  size(w, h) { this.main.setSize(w, h); let a = w >> 1, b = h >> 1; for (const m of this.mips) { m.setSize(Math.max(2, a), Math.max(2, b)); a >>= 1; b >>= 1; } this.rays.setSize(Math.max(2, w >> 2), Math.max(2, h >> 2)); this.out.uniforms.asp.value = w / h; }
  blit(m, to, clear = true) { this.quad.material = m; this.r.setRenderTarget(to); this.r.autoClear = clear; this.r.render(this.s, this.cam); this.r.autoClear = true; }
  render(scene, cam, exposure) {
    const r = this.r; r.setRenderTarget(this.main); r.render(scene, cam);
    let src = this.main; this.mips.forEach((m, i) => { const u = this.down.uniforms; u.t.value = src.texture; u.px.value.set(1 / src.width, 1 / src.height); u.first.value = i ? 0 : 1; this.blit(this.down, m); src = m; });
    const s = this.v.copy(G.uSunDir.value).multiplyScalar(500).add(cam.position).project(cam), front = this.v.z < 1 && Math.abs(s.x) < 1.6 && Math.abs(s.y) < 1.6, k = front && this.q > 0 ? .55 * (1 - Math.min(1, Math.max(0, Math.hypot(s.x, s.y) - .6))) : 0;
    const ru = this.ray.uniforms; ru.t.value = this.mips[1].texture; ru.sp.value.set(s.x * .5 + .5, s.y * .5 + .5); ru.k.value = Math.max(0, k); this.blit(this.ray, this.rays);
    for (let i = this.mips.length - 1; i > 0; i--) { const u = this.up.uniforms; u.t.value = this.mips[i].texture; u.px.value.set(1 / this.mips[i].width, 1 / this.mips[i].height); this.blit(this.up, this.mips[i - 1], false); }
    const u = this.out.uniforms; u.t.value = this.main.texture; u.b.value = this.mips[0].texture; u.g.value = this.rays.texture; u.ex.value = exposure; this.blit(this.out, null);
  }
}
