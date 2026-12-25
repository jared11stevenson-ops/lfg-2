// Shared atmosphere: one set of uniforms drives sky, height fog, water, grass and every material.
import * as THREE from '../../vendor/three.module.min.js';

export const G = {
  uTime: { value: 0 }, uWind: { value: 1 }, uDoom: { value: 0 }, uStars: { value: 0 }, uFlash: { value: 0 },
  uSunDir: { value: new THREE.Vector3(.4, .7, .3).normalize() }, uSunCol: { value: new THREE.Color(1, .9, .7) },
  uZen: { value: new THREE.Color() }, uHor: { value: new THREE.Color() }, uGnd: { value: new THREE.Color() },
  uFog: { value: .0052 }, uMist: { value: .02 }, uMistY: { value: 4 }, uCloud: { value: .45 }, uBow: { value: 0 },
  uWater: { value: 2 }, uWave: { value: .05 }, uFocus: { value: new THREE.Vector3() },
  uHgt: { value: null }, uCol: { value: null }, uNoise: { value: null }, uMap: { value: 360 },
};

export const GLSL_SKY = /* glsl */`
uniform vec3 uSunDir,uSunCol,uZen,uHor,uGnd; uniform float uFog,uMist,uMistY,uFlash;
vec3 skyBase(vec3 d){
  float y=max(d.y,0.); vec3 c=mix(uHor,uZen,1.-exp(-y*3.2));
  float s=max(dot(d,uSunDir),0.);
  c+=uSunCol*(pow(s,6.)*.07+pow(s,40.)*.16)*(1.-.6*y);
  c=mix(c,uGnd,smoothstep(0.,-.35,d.y)*.7);
  return c+uFlash*vec3(.55,.6,.75);
}
vec3 applyFog(vec3 col,vec3 wp,vec3 cam){
  vec3 r=wp-cam; float dist=length(r); vec3 d=r/max(dist,1e-4);
  float f=1.-exp(-pow(dist*uFog,1.45));
  float hy=min(cam.y,wp.y)-uMistY; float m=1.-exp(-dist*uMist*exp(-max(hy,0.)*.22));
  vec3 fc=skyBase(normalize(vec3(d.x,max(d.y,.02)*.6+.03,d.z)));
  return mix(col,fc,clamp(max(f,m*.75),0.,1.));
}`;

const C = THREE.ShaderChunk;
C.fog_pars_vertex = '#ifdef USE_FOG\n varying vec3 vFogW;\n#endif';
C.fog_vertex = '#ifdef USE_FOG\n vFogW = transpose(mat3(viewMatrix))*mvPosition.xyz + cameraPosition;\n#endif';
C.fog_pars_fragment = '#ifdef USE_FOG\n varying vec3 vFogW;\n' + GLSL_SKY + '\n#endif';
C.fog_fragment = '#ifdef USE_FOG\n gl_FragColor.rgb = applyFog(gl_FragColor.rgb, vFogW, cameraPosition);\n#endif';

// Splice snippets into a built-in material while keeping its lighting and shadows.
// vPars/fPars: declarations. vPos: edits `transformed`. vNorm: edits `objectNormal`. fCol: edits `diffuseColor`. fLit: edits `outgoingLight`.
let uid = 0;
export function patch(mat, { vPars = '', vNorm = '', vPos = '', vEnd = '', fPars = '', fCol = '', fNorm = '', fLit = '', uniforms = {} } = {}) {
  const key = 'p' + uid++;
  mat.onBeforeCompile = sh => {
    Object.assign(sh.uniforms, G, uniforms);
    sh.vertexShader = sh.vertexShader
      .replace('#include <common>', '#include <common>\nuniform float uTime,uWind;\n' + vPars)
      .replace('#include <beginnormal_vertex>', '#include <beginnormal_vertex>\n' + vNorm)
      .replace('#include <begin_vertex>', '#include <begin_vertex>\n' + vPos)
      .replace('#include <fog_vertex>', '#include <fog_vertex>\n' + vEnd);
    sh.fragmentShader = sh.fragmentShader
      .replace('#include <common>', '#include <common>\nuniform float uTime;\n' + fPars)
      .replace('#include <color_fragment>', '#include <color_fragment>\n' + fCol)
      .replace('#include <normal_fragment_maps>', '#include <normal_fragment_maps>\n' + fNorm)
      .replace('#include <opaque_fragment>', fLit + '\n#include <opaque_fragment>');
  };
  mat.customProgramCacheKey = () => key;
  return mat;
}

// ---- time of day and the darkening of the world
const c = h => new THREE.Color(h);
const KEYS = [ // t, zenith, horizon, ground, sun colour, sun intensity, hemi intensity
  [0.00, c('#10224d'), c('#27406f'), c('#0c1a2c'), c('#8fb0ff'), .75, .55],
  [0.10, c('#24427f'), c('#c98a78'), c('#2c3038'), c('#ffb27a'), .9, .6],
  [0.18, c('#3a7fd0'), c('#ffcf9a'), c('#6d6a55'), c('#ffc98a'), 2.5, .9],
  [0.35, c('#2f7fe0'), c('#bfe2f5'), c('#8a9572'), c('#fff0d2'), 3.3, 1.15],
  [0.60, c('#2f76d8'), c('#c9e4ee'), c('#8f9670'), c('#ffeccb'), 3.2, 1.1],
  [0.78, c('#3560b0'), c('#ffc07a'), c('#7a6650'), c('#ffb066'), 2.7, .85],
  [0.88, c('#2b3a80'), c('#f08a5c'), c('#4a3a40'), c('#ff8a50'), 1.3, .65],
  [0.95, c('#152a5c'), c('#4a4a78'), c('#141f33'), c('#8fb0ff'), .7, .55],
  [1.00, c('#10224d'), c('#27406f'), c('#0c1a2c'), c('#8fb0ff'), .75, .55],
];
const tmpA = new THREE.Color(), STORM = { z: c('#161c26'), h: c('#3c4650'), g: c('#12181d'), s: c('#9db0c4') }, DOOM = { z: c('#3a3350'), h: c('#d08a62') };

export class Atmosphere {
  constructor(scene) {
    this.sun = new THREE.DirectionalLight(0xffffff, 3); this.hemi = new THREE.HemisphereLight(0xffffff, 0x888866, 1);
    scene.add(this.sun, this.sun.target, this.hemi); scene.fog = new THREE.FogExp2(0xffffff, .001);
    this.t = .3; this.storm = 0; this.doom = 0; this.lock = null; this.shadowR = 42; this.exposure = 1;
  }
  shadows(size) {
    const s = this.sun; s.castShadow = size > 0; if (!size) return;
    s.shadow.mapSize.set(size, size); const R = this.shadowR; Object.assign(s.shadow.camera, { left: -R, right: R, top: R, bottom: -R, near: 1, far: 260 });
    s.shadow.camera.updateProjectionMatrix(); s.shadow.bias = -.0006; s.shadow.normalBias = .06; s.shadow.radius = 2.2; this.texel = R * 2 / size;
  }
  update(dt, focus) {
    if (this.lock === null) { const night = this.t < .12 || this.t > .92; this.t = (this.t + dt / (night ? 60 : 170)) % 1; } else this.t += (this.lock - this.t) * Math.min(1, dt * 1.2);
    const t = this.t; let i = 0; while (KEYS[i + 1][0] < t) i++;
    const a = KEYS[i], b = KEYS[i + 1], f = (t - a[0]) / (b[0] - a[0]), st = this.storm, dm = this.doom * (1 - st);
    G.uZen.value.copy(a[1]).lerp(b[1], f).lerp(DOOM.z, dm * .45).lerp(STORM.z, st);
    G.uHor.value.copy(a[2]).lerp(b[2], f).lerp(DOOM.h, dm * .4).lerp(STORM.h, st);
    G.uGnd.value.copy(a[3]).lerp(b[3], f).lerp(STORM.g, st);
    tmpA.copy(a[4]).lerp(b[4], f).lerp(STORM.s, st);
    const inten = (a[5] + (b[5] - a[5]) * f) * (1 - st * .72) * (1 - dm * .15), hem = (a[6] + (b[6] - a[6]) * f) * (1 - st * .25);
    const day = t > .12 && t < .92, ang = day ? (t - .12) / .8 * Math.PI : ((t < .12 ? t + 1 : t) - .92) / .2 * Math.PI;
    const d = G.uSunDir.value.set(-Math.cos(ang) * .85, Math.max(.16, Math.sin(ang) * .95), .55).normalize();
    this.sun.color.copy(tmpA); this.sun.intensity = inten; G.uSunCol.value.copy(tmpA).multiplyScalar(Math.min(1.2, inten * .42));
    this.hemi.color.copy(G.uZen.value).lerp(G.uHor.value, .55); this.hemi.groundColor.copy(G.uGnd.value).multiplyScalar(1.05); this.hemi.intensity = hem * 1.9 + G.uFlash.value * 2;
    G.uStars.value = (1 - Math.min(1, Math.max(0, (Math.min(t, 1 - t) - .03) / .09))) * (1 - st);
    G.uFog.value = .0027 + dm * .0011 + st * .0055; G.uMist.value = (.003 + .013 * Math.exp(-(((t - .17) / .06) ** 2))) * (1 - st) + st * .004;
    G.uCloud.value = .42 + dm * .2 + st * .5; G.uDoom.value = dm; G.uWind.value = 1 + st * 2.2 + dm * .5;
    G.uFlash.value *= Math.exp(-dt * 7);
    const q = this.texel || .05, R = 110, tx = Math.round(focus.x / q) * q, tz = Math.round(focus.z / q) * q; // snap to texels: no shadow crawl
    this.sun.target.position.set(tx, focus.y, tz); this.sun.position.set(tx + d.x * R, focus.y + d.y * R, tz + d.z * R);
    this.exposure = 1.0 + G.uStars.value * .25;
  }
}

// ---- sky dome
export function makeSky() {
  const m = new THREE.ShaderMaterial({
    side: THREE.BackSide, depthWrite: false, uniforms: G,
    vertexShader: 'varying vec3 vD; void main(){ vD=position; vec4 p=projectionMatrix*mat4(mat3(viewMatrix))*vec4(position,1.); gl_Position=p.xyww; }',
    fragmentShader: /* glsl */`
    ${GLSL_SKY}
    varying vec3 vD; uniform float uTime,uCloud,uStars,uDoom,uBow; uniform sampler2D uNoise;
    float clouds(vec2 p){ float a=texture2D(uNoise,p*.045+uTime*.0011).r*.55; a+=texture2D(uNoise,p*.11-uTime*.0016).g*.28; a+=texture2D(uNoise,p*.29+uTime*.003).r*.17; return a; }
    vec3 hue(float h){ return clamp(abs(mod(h*6.+vec3(0.,4.,2.),6.)-3.)-1.,0.,1.); }
    void main(){
      vec3 d=normalize(vD); vec3 c=skyBase(d); float s=max(dot(d,uSunDir),0.);
      if(uStars>.01&&d.y>0.){ vec2 g=d.xz/(d.y+.35)*46.; vec2 id=floor(g); float r=fract(sin(dot(id,vec2(12.98,78.23)))*43758.5); vec2 o=fract(g)-.5; c+=uStars*step(.965,r)*smoothstep(.13,.0,length(o+(r-.98)*8.))*(.6+.6*sin(uTime*2.+r*900.)); }
      c+=uSunCol*(smoothstep(.9993,.9998,s)*7.+pow(s,900.)*1.6);
      if(d.y>.015){
        vec2 p=d.xz/(d.y+.12)*3.2; float n=clouds(p), cov=1.-uCloud; float a=smoothstep(cov,cov+.24,n);
        float lit=clamp((n-clouds(p+uSunDir.xz*.55))*3.2+.55,0.,1.);
        vec3 dark=mix(uHor,uZen,.55)*.62, bright=uHor*.55+uSunCol*.75; vec3 cc=mix(dark,bright,lit)+uSunCol*pow(s,14.)*.7*(1.-a*.6)+uFlash*.7;
        c=mix(c,cc,a*smoothstep(.015,.2,d.y)*.94);
      }
      if(uBow>.01){ vec3 anti=normalize(vec3(-uSunDir.x,-.12,-uSunDir.z)); float an=degrees(acos(dot(d,anti))); float k=(an-38.)/6.;
        if(k>0.&&k<1.&&d.y>-.02) c+=hue(.78*(1.-k))*uBow*.55*smoothstep(0.,.18,k)*smoothstep(1.,.82,k)*smoothstep(-.02,.12,d.y);
        float k2=(an-51.)/8.; if(k2>0.&&k2<1.&&d.y>0.) c+=hue(.78*k2)*uBow*.13*smoothstep(0.,.3,k2)*smoothstep(1.,.7,k2); c+=uBow*.05*smoothstep(38.,20.,an); }
      gl_FragColor=vec4(c,1.);
    }` });
  const o = new THREE.Mesh(new THREE.SphereGeometry(1, 32, 20), m); o.frustumCulled = false; o.renderOrder = -10; return o;
}
