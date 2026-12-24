// HDR pipeline: MSAA scene target, bloom pyramid, sun shafts, filmic grade.
import * as THREE from 'three';
const VS = 'varying vec2 vU; void main(){vU=uv;gl_Position=vec4(position.xy,0.,1.);}';
export class Post {
  constructor(r, q) {
    this.r = r; this.q = q; this.cam = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1); this.sc = new THREE.Scene(); this.quad = new THREE.Mesh(new THREE.PlaneGeometry(2, 2)); this.quad.frustumCulled = false; this.sc.add(this.quad);
    const M = (f, u) => new THREE.ShaderMaterial({ vertexShader: VS, fragmentShader: f, uniforms: u, depthTest: false, depthWrite: false }), t = () => ({ value: null });
    this.bright = M(`varying vec2 vU; uniform sampler2D t; uniform vec2 px; void main(){ vec3 c=vec3(0.); float w=0.; for(int i=-1;i<2;i++)for(int j=-1;j<2;j++){ vec3 s=min(texture2D(t,vU+vec2(i,j)*px).rgb,vec3(24.)); float k=1./(1.+max(s.r,max(s.g,s.b))); c+=s*k; w+=k; } c/=w; float l=max(c.r,max(c.g,c.b)); gl_FragColor=vec4(c*smoothstep(.75,2.2,l),1.); }`, { t: t(), px: { value: new THREE.Vector2() } });
    this.down = M(`varying vec2 vU; uniform sampler2D t; uniform vec2 px; void main(){ vec4 c=texture2D(t,vU)*4.; c+=texture2D(t,vU+px)+texture2D(t,vU-px)+texture2D(t,vU+vec2(px.x,-px.y))+texture2D(t,vU+vec2(-px.x,px.y)); gl_FragColor=c/8.; }`, { t: t(), px: { value: new THREE.Vector2() } });
    this.up = M(`varying vec2 vU; uniform sampler2D t,b; uniform vec2 px; void main(){ vec4 c=vec4(0.); c+=texture2D(t,vU+vec2(-2.,0.)*px)+texture2D(t,vU+vec2(2.,0.)*px)+texture2D(t,vU+vec2(0.,2.)*px)+texture2D(t,vU+vec2(0.,-2.)*px); c+=2.*(texture2D(t,vU+px)+texture2D(t,vU-px)+texture2D(t,vU+vec2(px.x,-px.y))+texture2D(t,vU+vec2(-px.x,px.y))); gl_FragColor=texture2D(b,vU)+c/12.*.85; }`, { t: t(), b: t(), px: { value: new THREE.Vector2() } });
    this.rays = M(`varying vec2 vU; uniform sampler2D t; uniform vec2 sp; uniform float a; void main(){ vec2 d=(sp-vU)*.9/20.; vec2 u=vU; vec3 c=vec3(0.); float w=1.; for(int i=0;i<20;i++){ u+=d; c+=min(texture2D(t,u).rgb,vec3(5.))*w; w*=.935; } gl_FragColor=vec4(c/20.*a,1.); }`, { t: t(), sp: { value: new THREE.Vector2() }, a: { value: 0 } });
    this.final = M(`varying vec2 vU; uniform sampler2D t,b,g; uniform float time,exp_,sat,hurt,focus,ab,fade,spirit; uniform vec3 tint; uniform vec2 px;
      vec3 aces(vec3 x){ x*=.62; return clamp((x*(2.51*x+.03))/(x*(2.43*x+.59)+.14),0.,1.); } float h(vec2 p){return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453);}
      void main(){ vec2 c=vU-.5; float r2=dot(c,c); vec3 s; float ca=ab*.02*r2*4.; if(ca>.0004){ s=vec3(texture2D(t,vU-c*ca).r,texture2D(t,vU).g,texture2D(t,vU+c*ca).b);} else s=texture2D(t,vU).rgb;
        vec3 n=texture2D(t,vU+vec2(px.x,0.)).rgb+texture2D(t,vU-vec2(px.x,0.)).rgb+texture2D(t,vU+vec2(0.,px.y)).rgb+texture2D(t,vU-vec2(0.,px.y)).rgb; s=max(s+(s-n*.25)*.22,0.);
        s+=texture2D(b,vU).rgb*.13+texture2D(g,vU).rgb; s*=exp_*tint; s=aces(s*1.25); float l=dot(s,vec3(.2126,.7152,.0722)); s=mix(vec3(l),s,sat*(1.-spirit*.75)); s=mix(s,s*vec3(.55,1.05,1.1)+vec3(0.,.02,.03),spirit); s=mix(s,s*s*(3.-2.*s),.42); s=max(s-.006,0.)*1.02; s+=vec3(.0,.003,.006)*(1.-l);
        s*=1.-smoothstep(.12,.62,r2)*.62; s=mix(s,vec3(l*.6+.12,.01,.005),clamp(hurt,0.,1.)*smoothstep(.06,.5,r2)*.85); s=pow(s,vec3(1./2.2)); s+=(h(vU*vec2(913.,517.)+fract(time))-.5)*.028; s*=1.-fade; gl_FragColor=vec4(s,1.); }`,
      { t: t(), b: t(), g: t(), time: { value: 0 }, exp_: { value: 1 }, sat: { value: 1 }, hurt: { value: 0 }, focus: { value: 0 }, ab: { value: .12 }, fade: { value: 1 }, spirit: { value: 0 }, tint: { value: new THREE.Vector3(1, 1, 1) }, px: { value: new THREE.Vector2() } });
    this.u = this.final.uniforms;
  }
  size(w, h) {
    this.rts?.forEach(r => r.dispose()); const o = { type: THREE.HalfFloatType, depthBuffer: false, minFilter: THREE.LinearFilter, magFilter: THREE.LinearFilter }; this.main = new THREE.WebGLRenderTarget(w, h, { ...o, depthBuffer: true, samples: this.q.msaa }); this.mips = []; let a = w >> 1, b = h >> 1; for (let i = 0; i < 5; i++) { this.mips.push(new THREE.WebGLRenderTarget(Math.max(4, a), Math.max(4, b), o)); a >>= 1; b >>= 1; }
    this.ups = this.mips.slice(0, 4).map(m => new THREE.WebGLRenderTarget(m.width, m.height, o)); this.ray = new THREE.WebGLRenderTarget(Math.max(4, w >> 2), Math.max(4, h >> 2), o); this.rts = [this.main, ...this.mips, ...this.ups, this.ray]; this.u.px.value.set(1 / w, 1 / h); this.w = w; this.h = h;
  }
  pass(m, o) { this.quad.material = m; this.r.setRenderTarget(o); this.r.render(this.sc, this.cam); }
  render(scene, cam, sunDir, sky) {
    const r = this.r; r.setRenderTarget(this.main); r.render(scene, cam); const M = this.mips;
    this.bright.uniforms.t.value = this.main.texture; this.bright.uniforms.px.value.set(1 / this.w, 1 / this.h); this.pass(this.bright, M[0]);
    for (let i = 1; i < 5; i++) { const s = M[i - 1]; this.down.uniforms.t.value = s.texture; this.down.uniforms.px.value.set(1 / s.width, 1 / s.height); this.pass(this.down, M[i]); }
    let t = M[4]; for (let i = 3; i >= 0; i--) { this.up.uniforms.t.value = t.texture; this.up.uniforms.b.value = M[i].texture; this.up.uniforms.px.value.set(.5 / t.width, .5 / t.height); this.pass(this.up, this.ups[i]); t = this.ups[i]; }
    const p = cam.position.clone().addScaledVector(sunDir, 500).project(cam), f = cam.getWorldDirection(new THREE.Vector3()).dot(sunDir), vis = Math.max(0, Math.min(1, (f - .25) * 2)) * (1 - sky.night * .75) * (1 - sky.rain); this.rays.uniforms.t.value = M[1].texture; this.rays.uniforms.sp.value.set(p.x * .5 + .5, p.y * .5 + .5); this.rays.uniforms.a.value = vis * .5; this.pass(this.rays, this.ray);
    const u = this.u; u.t.value = this.main.texture; u.b.value = this.ups[0].texture; u.g.value = this.ray.texture; u.exp_.value = sky.exp; u.sat.value = sky.sat; u.tint.value.fromArray(sky.tint); this.pass(this.final, null);
  }
}
