// Particles, impact flashes, claw trails and the post-processing chain (bloom, light shafts, grade).
class Sparks {
  constructor(n = 1400) {
    this.n = n; this.i = 0; this.p = Array.from({ length: n }, () => ({ life: 0 })); const g = this.geo = new THREE.BufferGeometry(); this.P = new Float32Array(n * 3); this.C = new Float32Array(n * 4); this.D = new Float32Array(n * 2);
    g.setAttribute('position', new THREE.BufferAttribute(this.P, 3)); g.setAttribute('col', new THREE.BufferAttribute(this.C, 4)); g.setAttribute('d', new THREE.BufferAttribute(this.D, 2));
    this.m = new THREE.Points(g, new THREE.ShaderMaterial({ transparent: true, depthWrite: false, blending: THREE.CustomBlending, blendSrc: THREE.OneFactor, blendDst: THREE.OneMinusSrcAlphaFactor, uniforms: { res: uRes },
      vertexShader: 'attribute vec4 col;attribute vec2 d;uniform float res;varying vec4 c;varying float a;void main(){c=col;a=d.y;vec4 q=modelViewMatrix*vec4(position,1.);gl_PointSize=min(d.x*res/max(-q.z,.1),240.);gl_Position=projectionMatrix*q;}',
      fragmentShader: 'varying vec4 c;varying float a;void main(){float r=length(gl_PointCoord-.5)*2.;float k=a>.5?smoothstep(1.,.0,r):smoothstep(1.,.3,r);if(k<.01)discard;gl_FragColor=vec4(c.rgb*c.a*k,a>.5?0.:c.a*k);}' })); this.m.frustumCulled = false; this.m.renderOrder = 5;
  }
  add(o) { const p = this.p[this.i = (this.i + 1) % this.n]; Object.assign(p, { x: 0, y: 0, z: 0, vx: 0, vy: 0, vz: 0, g: 0, drag: 1, size: .1, grow: 0, life: .5, glow: 1, r: 1, gr: 1, b: 1, al: 1, floor: 0 }, o); p.max = p.life; }
  burst(at, n, o) { const c = new THREE.Color(o.color); for (let i = 0; i < n; i++) { const a = rand(6.28), e = rand(-.4, 1), s = rand(.3, 1) * (o.speed || 5); this.add({ x: at.x + rand(-.1, .1), y: at.y + rand(-.1, .1), z: at.z + rand(-.1, .1), vx: Math.cos(a) * s * (o.flat ? 1 : .8) + (o.dir || 0) * s * .7, vy: (o.flat ? .15 : e) * s, vz: Math.sin(a) * s * .6, g: o.g ?? 9, drag: o.drag ?? 1.5, size: rand(.5, 1.2) * (o.size || .08), grow: o.grow || 0, life: rand(.5, 1) * (o.life || .5), glow: o.glow ?? 1, r: c.r * (o.hdr || 1), gr: c.g * (o.hdr || 1), b: c.b * (o.hdr || 1), al: o.alpha ?? 1 }); } }
  dust(at, n = 10, col = '#b89a78', s = 2.6) { this.burst(at, n, { color: col, speed: s, flat: true, g: -.4, drag: 3, size: .42, grow: 1.1, life: 1, glow: 0, alpha: .42 }); }
  update(dt) {
    for (let i = 0; i < this.n; i++) { const p = this.p[i]; if (p.life <= 0) { this.C[i * 4 + 3] = 0; this.D[i * 2] = 0; continue; } p.life -= dt; p.vy -= p.g * dt; const k = Math.exp(-p.drag * dt); p.vx *= k; p.vy *= k; p.vz *= k; p.x += p.vx * dt; p.y += p.vy * dt; p.z += p.vz * dt; if (p.y < .02 && p.vy < 0) { p.y = .02; p.vy *= -.3; } p.size += p.grow * dt;
      const t = clamp(p.life / p.max); this.P[i * 3] = p.x; this.P[i * 3 + 1] = p.y; this.P[i * 3 + 2] = p.z; this.C[i * 4] = p.r; this.C[i * 4 + 1] = p.gr; this.C[i * 4 + 2] = p.b; this.C[i * 4 + 3] = p.al * Math.min(1, t * 1.8); this.D[i * 2] = p.size; this.D[i * 2 + 1] = p.glow; }
    for (const k of ['position', 'col', 'd']) this.geo.attributes[k].needsUpdate = true;
  }
}
class FX {
  constructor(scene) {
    this.s = scene; this.parts = new Sparks(); scene.add(this.parts.m); this.live = []; this.shake = 0; this.flash = 0; this.ca = 0;
    this.starGeo = new THREE.PlaneGeometry(1, 1);
  }
  dust(...a) { this.parts.dust(...a); }
  quad(at, frag, life, size, col, o = {}) {
    const m = new THREE.Mesh(this.starGeo, new THREE.ShaderMaterial({ transparent: true, depthWrite: false, depthTest: o.depth ?? false, side: THREE.DoubleSide, blending: THREE.AdditiveBlending, uniforms: { t: { value: 0 }, c: { value: new THREE.Color(col).multiplyScalar(o.hdr || 3) }, r: { value: rand(6.28) } },
      vertexShader: o.world ? 'varying vec2 v;void main(){v=uv*2.-1.;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}' : 'varying vec2 v;void main(){v=uv*2.-1.;vec4 p=modelViewMatrix*vec4(0.,0.,0.,1.);p.xy+=position.xy*length(modelMatrix[0].xyz);gl_Position=projectionMatrix*p;}', fragmentShader: GLSL_NOISE + 'varying vec2 v;uniform float t,r;uniform vec3 c;void main(){float a=0.;float l=length(v);float an=atan(v.y,v.x)+r;' + frag + 'gl_FragColor=vec4(c*a,a);}' }));
    m.position.copy(at); m.scale.setScalar(size); if (o.world) m.rotation.x = -Math.PI / 2; m.renderOrder = 6; this.s.add(m); this.live.push({ m, t: 0, life, grow: o.grow || 0, size }); return m;
  }
  hit(at, col = '#ffd27a', s = 1, dir = 0) {
    this.quad(at, 'float k=pow(abs(sin(an*3.5+vnoise(vec3(an*2.,r,1.))*3.)),5.);a=smoothstep(.25+.75*k,.0,l/(.35+t*.75))*(1.-t);a+=smoothstep(.3,.0,l)*(1.-t)*1.5;', .2, 2.2 * s, col); this.quad(at, 'float q=t*.85+.1;a=smoothstep(.10*(1.-t)+.01,.0,abs(l-q))*(1.-t)*.8;', .3, 2.8 * s, col, { hdr: 1.6 });
    this.parts.burst(at, Math.round(16 * s), { color: col, speed: 8 * s, size: .07, life: .5, hdr: 3, dir }); }
  block(at) { this.quad(at, 'float hx=max(abs(v.x),abs(v.x)*.5+abs(v.y)*.866);a=smoothstep(.06,.0,abs(hx-.45-t*.3))*(1.-t)+smoothstep(.6,.0,l)*(1.-t)*.3;', .22, 2, '#8fe0ff', { hdr: 2 }); this.parts.burst(at, 8, { color: '#bfeaff', speed: 5, size: .05, life: .3, hdr: 2 }); }
  parry(at) { this.quad(at, 'float k=pow(abs(cos(an*2.)),30.);a=k*smoothstep(1.,.0,l)*(1.-t)+smoothstep(.05,.0,abs(l-t))*(1.-t);', .45, 5, '#fff2c0', { hdr: 4 }); this.flash = .35; this.parts.burst(at, 40, { color: '#ffe9a0', speed: 9, size: .06, life: .6, hdr: 4 }); }
  ring(at, col, size = 7, life = .55) { this.quad(V3(at.x, .06, at.z), 'float q=t*.9;a=smoothstep(.14*(1.-t)+.02,.0,abs(l-q))*(1.-t)*(.6+.6*vnoise(vec3(v*9.,1.)));', life, size, col, { world: true, depth: true }); }
  wave(at, col, size = 3, life = .5) { this.quad(at, 'a=(smoothstep(.09,.0,abs(l-t*.9))+smoothstep(.07,.0,abs(l-t*.65)))*(1.-t)*.8;', life, size, col, { hdr: 1.8 }); }
  slash(at, col, dir = 1, tilt = 0, size = 2.6) { const m = this.quad(at, `for(int i=0;i<3;i++){float o=float(i)*.20-.20;vec2 p=v;p.y-=o;float arc=p.y-.35*(p.x*p.x)*1.2+.1;float sweep=smoothstep(t*3.2-1.,t*3.2-1.6,p.x*${(-dir).toFixed(1)})*smoothstep(t*2.2-1.6,t*2.2-.6,p.x*${(-dir).toFixed(1)}+.6);a+=smoothstep(.055*(1.-abs(p.x)),.0,abs(arc))*step(abs(p.x),.95)*(1.-t)*1.4;}`, .2, size, col, { world: true, hdr: 3.2 }); m.rotation.set(0, 0, tilt); }
  update(dt) {
    this.parts.update(dt); for (let i = this.live.length; i--;) { const l = this.live[i]; l.t += dt; l.m.material.uniforms.t.value = clamp(l.t / l.life); if (l.t >= l.life) { l.m.removeFromParent(); l.m.material.dispose(); this.live.splice(i, 1); } }
    this.shake = damp(this.shake, 0, 7, dt); this.flash = damp(this.flash, 0, 9, dt); this.ca = damp(this.ca, 0, 6, dt);
  }
  clear() { for (const l of this.live) { l.m.removeFromParent(); l.m.material.dispose(); } this.live.length = 0; for (const p of this.parts.p) p.life = 0; this.shake = this.flash = this.ca = 0; }
}

class Post {
  constructor(r, q) {
    this.r = r; this.cam = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1); this.scene = new THREE.Scene(); this.quad = new THREE.Mesh(new THREE.PlaneGeometry(2, 2)); this.quad.frustumCulled = false; this.scene.add(this.quad); this.samples = q > 0 ? 4 : 0;
    const M = (f, u) => new THREE.ShaderMaterial({ depthTest: false, depthWrite: false, uniforms: u, vertexShader: 'varying vec2 v;void main(){v=uv;gl_Position=vec4(position.xy,0.,1.);}', fragmentShader: f }), T = () => ({ value: null }); this.lv = 4;
    this.bright = M('varying vec2 v;uniform sampler2D t;void main(){vec3 c=min(texture2D(t,v).rgb,vec3(12.));float l=max(c.r,max(c.g,c.b));gl_FragColor=vec4(c*smoothstep(.85,1.9,l),1.);}', { t: T() });
    this.blur = M('varying vec2 v;uniform sampler2D t;uniform vec2 d;void main(){vec3 c=texture2D(t,v).rgb*.227;c+=(texture2D(t,v+d*1.385).rgb+texture2D(t,v-d*1.385).rgb)*.316;c+=(texture2D(t,v+d*3.231).rgb+texture2D(t,v-d*3.231).rgb)*.0703;gl_FragColor=vec4(c,1.);}', { t: T(), d: { value: new THREE.Vector2() } });
    this.comp = M(`varying vec2 v;uniform sampler2D t,b0,b1,b2,b3;uniform float ca,flash,sat,time,vig,grey,shaft,fade,dark;uniform vec2 sun;uniform vec3 tint;
      vec3 aces(vec3 x){x*=.92;return clamp((x*(2.51*x+.03))/(x*(2.43*x+.59)+.14),0.,1.);}
      void main(){vec2 d=v-.5;float r=dot(d,d);vec2 o=d*(ca*.03+.0008)*(r*4.+.2);vec3 c=vec3(texture2D(t,v+o).r,texture2D(t,v).g,texture2D(t,v-o).b);
       c+=texture2D(b0,v).rgb*.30+texture2D(b1,v).rgb*.30+texture2D(b2,v).rgb*.30+texture2D(b3,v).rgb*.34;
       if(shaft>0.){vec2 s=(sun-v)/20.;vec2 p=v;float w=1.;vec3 a=vec3(0.);for(int i=0;i<20;i++){p+=s;a+=texture2D(b1,p).rgb*w;w*=.93;}c+=a*.026*shaft;}
       c*=mix(1.,.28,dark*smoothstep(.02,.3,r)+dark*.35); c=aces(c); float l=dot(c,vec3(.2126,.7152,.0722)); c=mix(vec3(l),c,sat*(1.-grey)); c=mix(c,c*tint,.6); c=mix(c,smoothstep(0.,1.,c),.28);
       c*=1.-vig*smoothstep(.12,.62,r); c+=flash; c=pow(c,vec3(1./2.2)); c+=(fract(sin(dot(v+fract(time),vec2(12.9898,78.233)))*43758.5453)-.5)*.022; gl_FragColor=vec4(c*(1.-fade),1.);}`,
      { t: T(), b0: T(), b1: T(), b2: T(), b3: T(), ca: { value: 0 }, flash: { value: 0 }, sat: { value: 1 }, time: { value: 0 }, vig: { value: .5 }, grey: { value: 0 }, shaft: { value: 0 }, fade: { value: 0 }, dark: { value: 0 }, sun: { value: new THREE.Vector2() }, tint: { value: new THREE.Color(1, 1, 1) } });
  }
  size(w, h) {
    this.rt?.dispose(); this.b?.forEach(p => p.forEach(x => x.dispose())); const o = { type: THREE.HalfFloatType, minFilter: THREE.LinearFilter, magFilter: THREE.LinearFilter }; this.rt = new THREE.WebGLRenderTarget(w, h, { ...o, samples: this.samples }); this.b = [];
    for (let i = 0; i < this.lv; i++) { w = Math.max(2, w >> 1); h = Math.max(2, h >> 1); this.b.push([0, 1].map(() => new THREE.WebGLRenderTarget(w, h, { ...o, depthBuffer: false }))); }
  }
  pass(m, to) { this.quad.material = m; this.r.setRenderTarget(to); this.r.render(this.scene, this.cam); }
  render(scene, cam, place, fx, t) {
    const r = this.r; r.setRenderTarget(this.rt); r.clear(); r.render(scene, cam); this.bright.uniforms.t.value = this.rt.texture; this.pass(this.bright, this.b[0][0]);
    const B = this.blur.uniforms; for (let i = 0; i < this.lv; i++) { const [a, b] = this.b[i]; B.t.value = i ? this.b[i - 1][0].texture : a.texture; B.d.value.set(1 / a.width, 0); this.pass(this.blur, b); B.t.value = b.texture; B.d.value.set(0, 1 / a.height); this.pass(this.blur, a); }
    const u = this.comp.uniforms; u.t.value = this.rt.texture; this.b.forEach((p, i) => u['b' + i].value = p[0].texture); u.ca.value = fx.ca; u.flash.value = fx.flash; u.time.value = t % 10; u.sat.value = place.c.sat;
    const s = V3(...place.c.sunDir).normalize().multiplyScalar(200).add(cam.position).project(cam); u.sun.value.set(s.x * .5 + .5, s.y * .5 + .5); u.shaft.value = s.z < 1 ? sstep(1.8, .8, Math.hypot(s.x, s.y)) * (1 - (place.night || 0)) : 0; this.pass(this.comp, null);
  }
}
