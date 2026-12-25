// HDR pipeline: MSAA scene -> bloom pyramid -> depth of field, grade, tone map.
import * as THREE from 'three';
const VS = 'varying vec2 vUv; void main(){ vUv = uv; gl_Position = vec4(position.xy, 0., 1.); }';
const mat = (u, fs, o = {}) => new THREE.ShaderMaterial({ uniforms: u, vertexShader: VS, fragmentShader: 'varying vec2 vUv;\n' + fs, depthTest: false, depthWrite: false, toneMapped: false, ...o });
export class Post {
  constructor(r) {
    this.r = r; this.cam = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1); this.quad = new THREE.Mesh(new THREE.PlaneGeometry(2, 2)); this.quad.frustumCulled = false; this.sc = new THREE.Scene(); this.sc.add(this.quad);
    this.down = mat({ t: { value: null }, px: { value: new THREE.Vector2() }, first: { value: 0 } }, `uniform sampler2D t; uniform vec2 px; uniform float first;
      vec3 s(vec2 o){ vec3 c = min(texture2D(t, vUv + o * px).rgb, vec3(40.)); if (first > .5) { float l = max(c.r, max(c.g, c.b)); c *= smoothstep(1.25, 2.8, l); c /= 1. + l * .10; } return c; }
      void main(){ vec3 c = s(vec2(0.)) * .25 + (s(vec2(-1., -1.)) + s(vec2(1., -1.)) + s(vec2(-1., 1.)) + s(vec2(1., 1.))) * .125 + (s(vec2(-2., 0.)) + s(vec2(2., 0.)) + s(vec2(0., 2.)) + s(vec2(0., -2.))) * .0625; gl_FragColor = vec4(c, 1.); }`);
    this.up = mat({ t: { value: null }, px: { value: new THREE.Vector2() } }, `uniform sampler2D t; uniform vec2 px; void main(){ vec3 c = vec3(0.); for (int i = -1; i < 2; i++) for (int j = -1; j < 2; j++) c += texture2D(t, vUv + vec2(i, j) * px).rgb * (i == 0 ? 2. : 1.) * (j == 0 ? 2. : 1.); gl_FragColor = vec4(c / 16. * .92, 1.); }`, { blending: THREE.AdditiveBlending, transparent: true });
    this.fin = mat({ t: { value: null }, b: { value: null }, dp: { value: null }, px: { value: new THREE.Vector2() }, near: { value: .1 }, far: { value: 800 }, dof: { value: 0 }, focus: { value: 10 }, bloom: { value: .4 }, exp: { value: 1 }, tint: { value: new THREE.Vector3(1, 1, 1) }, sat: { value: 1.1 }, time: { value: 0 }, vig: { value: .32 }, fade: { value: 0 }, rush: { value: 0 }, aspect: { value: 1.6 } }, `
      uniform sampler2D t, b, dp; uniform vec2 px; uniform float near, far, dof, focus, bloom, exp, sat, time, vig, fade, rush, aspect; uniform vec3 tint;
      float dep(vec2 u){ float z = texture2D(dp, u).r * 2. - 1.; return 2. * near * far / (far + near - z * (far - near)); }
      float coc(float d){ return clamp(abs(d - focus) / max(d, .5) * dof - .02 * dof, 0., 1.); }
      vec3 aces(vec3 x){ const mat3 A = mat3(.59719, .07600, .02840, .35458, .90834, .13383, .04823, .01566, .83777); const mat3 B = mat3(1.60475, -.10208, -.00327, -.53108, 1.10813, -.07276, -.07367, -.00605, 1.07602); x = A * x; x = (x * (x + .0245786) - .000090537) / (x * (.983729 * x + .4329510) + .238081); return B * x; }
      void main(){ vec2 u = vUv; vec3 c = min(texture2D(t, u).rgb, vec3(60.));
        if (dof > .001) { float d0 = dep(u), r0 = coc(d0) * 17.; float w = 1.; vec3 acc = c; for (int i = 1; i < 30; i++) { float fi = float(i), a = fi * 2.39996, r = sqrt(fi / 30.); vec2 o = vec2(cos(a), sin(a)) * r * 17. * px; float d = dep(u + o), k = coc(d) * 17.; float ok = d < d0 ? smoothstep(r * 17. - 2., r * 17. + 1., k) : smoothstep(r * 17. - 2., r * 17. + 1., min(k, max(r0, .0))); vec3 s = min(texture2D(t, u + o).rgb, vec3(14.)); acc += s * ok; w += ok; } c = acc / w; }
        if (rush > .001) { vec2 dir = (u - .5) * rush * .05; vec3 a = c; for (int i = 1; i < 6; i++) a += min(texture2D(t, u - dir * float(i) / 5.).rgb, vec3(12.)); c = mix(c, a / 6., smoothstep(.12, .55, length(u - .5))); }
        c += texture2D(b, u).rgb * bloom; c *= exp * tint; c = aces(c * 1.12); float l = dot(c, vec3(.2126, .7152, .0722)); c = mix(vec3(l), c, sat); c = mix(c, c * c * (3. - 2. * c), .16);
        vec2 q = (u - .5) * vec2(mix(1., aspect, .35), 1.); c *= 1. - vig * smoothstep(.28, .95, length(q)); c = pow(clamp(c, 0., 1.), vec3(1. / 2.2)); c += (fract(sin(dot(u + fract(time), vec2(12.9898, 78.233))) * 43758.5453) - .5) * .014; gl_FragColor = vec4(c * (1. - fade), 1.); }`);
    this.mips = [];
  }
  resize(w, h, samples) {
    if (this.rt) { this.rt.dispose(); this.rt.depthTexture.dispose(); this.mips.forEach(m => m.dispose()); }
    this.rt = new THREE.WebGLRenderTarget(w, h, { type: THREE.HalfFloatType, samples, depthTexture: new THREE.DepthTexture(w, h, THREE.UnsignedIntType) }); this.mips = []; let a = w, b = h; for (let i = 0; i < 6; i++) { a = Math.max(2, a >> 1); b = Math.max(2, b >> 1); this.mips.push(new THREE.WebGLRenderTarget(a, b, { type: THREE.HalfFloatType, depthBuffer: false })); }
    this.fin.uniforms.px.value.set(1 / w * w / 1280, 1 / h * w / 1280); this.fin.uniforms.aspect.value = w / h;
  }
  pass(m, to) { this.quad.material = m; this.r.setRenderTarget(to); this.r.render(this.sc, this.cam); }
  render(scene, cam, o) {
    const r = this.r, ac = r.autoClear; r.setRenderTarget(this.rt); r.clear(); r.render(scene, cam); r.autoClear = false; const D = this.down.uniforms, M = this.mips; let src = this.rt;
    M.forEach((m, i) => { D.t.value = src.texture; D.px.value.set(1 / src.width, 1 / src.height); D.first.value = i ? 0 : 1; this.pass(this.down, m); src = m; });
    for (let i = M.length - 1; i > 0; i--) { this.up.uniforms.t.value = M[i].texture; this.up.uniforms.px.value.set(1 / M[i].width, 1 / M[i].height); this.pass(this.up, M[i - 1]); }
    const F = this.fin.uniforms; F.t.value = this.rt.texture; F.b.value = M[0].texture; F.dp.value = this.rt.depthTexture; F.near.value = cam.near; F.far.value = cam.far; for (const k in o) F[k].value = o[k]; this.pass(this.fin, null); r.autoClear = ac;
  }
}
