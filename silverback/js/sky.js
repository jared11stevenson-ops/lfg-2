// Sky dome, distant peaks, sun, fog and time-of-day presets.
import * as THREE from 'three';
import { V, G, FOG, GLSL_G, lerp, smooth, fbm, damp } from './core.js';

const C = (r, g, b) => new THREE.Color(r, g, b), sun = (az, el) => V(Math.sin(az) * Math.cos(el), Math.sin(el), Math.cos(az) * Math.cos(el));
export const TOD = {
  dawn: { dir: sun(-2.2, .24), sun: C(1, .62, .36), si: 4.4, hs: C(.5, .6, .8), hg: C(.2, .17, .12), hi: 2.0, fog: C(.25, .3, .36), fs: C(1.0, .5, .2), fd: .0062, top: C(.1, .2, .42), hor: C(.72, .56, .45), exp: 1.48, night: 0, rain: 0, sat: 1.05, tint: [1.03, 1, .96] },
  day: { dir: sun(-.7, .92), sun: C(1, .9, .74), si: 5, hs: C(.55, .68, .9), hg: C(.2, .19, .1), hi: 1.45, fog: C(.27, .37, .42), fs: C(.45, .38, .2), fd: .0045, top: C(.09, .25, .58), hor: C(.55, .68, .76), exp: 1.32, night: 0, rain: 0, sat: 1.08, tint: [1.01, 1.01, .98] },
  gold: { dir: sun(1.9, .3), sun: C(1, .58, .27), si: 5.6, hs: C(.45, .5, .72), hg: C(.26, .17, .09), hi: 1.4, fog: C(.3, .26, .26), fs: C(1.2, .55, .17), fd: .0068, top: C(.11, .2, .42), hor: C(.95, .58, .3), exp: 1.43, night: 0, rain: 0, sat: 1.1, tint: [1.05, 1, .92] },
  night: { dir: sun(.9, .75), sun: C(.5, .62, .95), si: 2.3, hs: C(.24, .32, .52), hg: C(.07, .08, .1), hi: 1.9, fog: C(.035, .055, .095), fs: C(.05, .08, .14), fd: .011, top: C(.006, .013, .04), hor: C(.035, .06, .11), exp: 1.91, night: 1, rain: 0, sat: .9, tint: [.93, 1, 1.1] },
  storm: { dir: sun(.4, .8), sun: C(.5, .6, .8), si: 1.9, hs: C(.3, .37, .5), hg: C(.09, .1, .11), hi: 2.0, fog: C(.06, .08, .11), fs: C(.05, .06, .08), fd: .015, top: C(.018, .028, .05), hor: C(.06, .08, .115), exp: 1.91, night: .75, rain: 1, sat: .82, tint: [.94, 1, 1.07] },
  ember: { dir: sun(1.4, .28), sun: C(1, .42, .16), si: 4.6, hs: C(.45, .36, .36), hg: C(.28, .14, .07), hi: 1.9, fog: C(.27, .18, .14), fs: C(.7, .26, .07), fd: .011, top: C(.14, .11, .13), hor: C(.7, .3, .12), exp: 1.45, night: .15, rain: 0, sat: 1.05, tint: [1.08, .98, .88] },
  judge: { dir: sun(1.15, .46), sun: C(1, .45, .2), si: 5.4, hs: C(.42, .4, .58), hg: C(.26, .14, .1), hi: 2.3, fog: C(.2, .13, .14), fs: C(1.1, .34, .1), fd: .0115, top: C(.08, .05, .12), hor: C(.7, .22, .1), exp: 1.48, night: .3, rain: 0, sat: 1.08, tint: [1.08, .97, .92] },
};
const clone = p => { const o = {}; for (const k in p) o[k] = p[k].clone ? p[k].clone() : Array.isArray(p[k]) ? [...p[k]] : p[k]; return o; };

export class Sky {
  constructor(scene, shadowSize) {
    this.scene = scene; this.cur = clone(TOD.dawn); this.name = 'dawn'; this.from = null; this.t = 1;
    const u = this.u = { ...G, uTop: { value: this.cur.top }, uHor: { value: this.cur.hor }, uSun: { value: this.cur.sun }, fogColor: { value: new THREE.Color() }, uRain: { value: 0 }, uFlash: { value: 0 } };
    const dome = new THREE.Mesh(new THREE.SphereGeometry(1400, 48, 24), new THREE.ShaderMaterial({
      uniforms: u, side: THREE.BackSide, depthWrite: false, fog: false, vertexShader: 'varying vec3 vD; void main(){vD=position; vec4 p=projectionMatrix*mat4(mat3(viewMatrix))*vec4(position,1.); gl_Position=p.xyww;}',
      fragmentShader: GLSL_G + `varying vec3 vD; uniform vec3 uTop,uHor,uSun,fogColor; uniform float uRain,uFlash; float h(vec2 p){return fract(sin(dot(p,vec2(12.98,78.23)))*43758.54);}
      void main(){ vec3 d=normalize(vD); float y=max(d.y,0.); vec3 c=mix(uHor,uTop,1.-pow(1.-y,3.2)); float s=max(dot(d,uSunDir),0.); c+=uSun*(pow(s,6.)*.28+pow(s,60.)*.6)*(1.-uRain*.9);
        float disc=smoothstep(.99955,.9997,s); c+=uSun*disc*mix(26.,3.,step(.4,uNight))*(1.-uRain);
        vec2 q=d.xz/(d.y+.16); vec2 w=vec2(uTime*.004,uTime*.0015); float n=texture2D(uNoise,q*.055+w).r*.62+texture2D(uNoise,q*.16+w*2.).r*.28+texture2D(uNoise,q*.45-w).g*.14; float cv=smoothstep(mix(.53,.36,uRain),mix(.78,.6,uRain),n)*smoothstep(.0,.16,d.y);
        float n2=texture2D(uNoise,q*.055+w+uSunDir.xz*.02).r; vec3 cc=mix(uHor*.75+uTop*.35,uSun*1.15+uHor*.3,clamp((n-n2)*2.2+.42,0.,1.)*(1.-uRain*.7)); cc=mix(cc,cc*.55,uRain); c=mix(c,cc,cv*.82);
        if(uNight>.3){ vec2 g=floor(d.xz/(d.y+1.)*260.); float st=step(.9965,h(g)); c+=st*(.5+.5*sin(uTime*2.+h(g+3.)*40.))*vec3(.8,.9,1.)*1.1*(1.-cv)*(uNight-.3)*smoothstep(.02,.3,d.y)*(1.-uRain); }
        c=mix(c,fogColor+uFogSun*(pow(s,5.)*.45),smoothstep(.2,-.015,d.y)*.92); c+=uFlash*vec3(.7,.8,1.)*(.4+n); gl_FragColor=vec4(c,1.); }`,
    })); dome.frustumCulled = false; dome.renderOrder = -10; scene.add(dome);
    // distant peaks in three haze layers, one of them an active volcano
    const mu = { ...u, uD: { value: 0 } }; this.pk = [];
    for (const [R, Hh, sd, dd] of [[950, 250, 3, .82], [700, 165, 8, .66], [470, 125, 15, .42]]) {
      const P = [], n = 220, I = []; for (let i = 0; i <= n; i++) { const a = i / n * Math.PI * 2, v = R === 950 ? Math.max(0, 1 - Math.abs(((a - 4.05 + Math.PI) % (Math.PI * 2)) - Math.PI) / .36) : 0; let h = Hh * (.45 + .9 * Math.abs(fbm(Math.cos(a) * 3 + sd, Math.sin(a) * 3 + sd, 5)) * 1.5); if (v) h = Math.max(h, Math.min(560 * Math.pow(v, 1.25), 440 + 12 * Math.sin(i * 3))); for (const y of [-60, h]) P.push(Math.sin(a) * R, y, Math.cos(a) * R); if (i) { const b = i * 2; I.push(b - 2, b, b - 1, b - 1, b, b + 1); } }
      const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); g.setIndex(I);
      const m = new THREE.Mesh(g, new THREE.ShaderMaterial({ uniforms: { ...u, uD: { value: dd } }, side: 2, vertexShader: 'varying vec3 vP; void main(){vP=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}', fragmentShader: GLSL_G + `varying vec3 vP; uniform vec3 uTop,uHor,uSun,fogColor; uniform float uD; void main(){ vec3 rd=normalize(vP-cameraPosition); float s=max(dot(rd,uSunDir),0.); vec2 q=vec2(atan(vP.x,vP.z)*9.,vP.y*.008); float n=texture2D(uNoise,q).r+texture2D(uNoise,q*3.1).r*.5; vec3 b=mix(vec3(.02,.035,.025),vec3(.05,.06,.05),n)*(uSun+.4); vec3 hz=mix(fogColor,uHor,.35)+uFogSun*pow(s,5.)*.4; vec3 c=mix(b,hz,clamp(uD+.32*smoothstep(150.,-10.,vP.y),0.,.97)); float crater=smoothstep(395.,445.,vP.y); c+=crater*vec3(1.6,.32,.05)*(.35+uNight*1.4)*(.7+.3*n); gl_FragColor=vec4(c,1.);}` })); m.frustumCulled = false; m.renderOrder = -9 + this.pk.length * .1; scene.add(m); this.pk.push(m);
    }
    this.sun = new THREE.DirectionalLight(0xffffff, 4); this.sun.castShadow = true; const S = this.sun.shadow; S.mapSize.set(shadowSize, shadowSize); this.ext = 38; Object.assign(S.camera, { left: -38, right: 38, top: 38, bottom: -38, near: 1, far: 190 }); S.bias = -.0006; S.normalBias = .05; scene.add(this.sun, this.sun.target);
    this.hemi = new THREE.HemisphereLight(0xffffff, 0x444433, 1.5); scene.add(this.hemi); scene.fog = new THREE.FogExp2(0x8899a0, .01); this.flash = 0; this.nextFlash = 5; this.apply(); this.fill = new THREE.DirectionalLight(0xffffff, .5); scene.add(this.fill);
  }
  set(name, dur = 3) { if (this.name === name && this.t >= 1) return; this.from = clone(this.cur); this.name = name; this.t = dur ? 0 : 1; this.dur = dur; if (!dur) { this.mix(TOD[name], TOD[name], 1); this.apply(); } }
  mix(a, b, t) { const c = this.cur; for (const k in b) { if (k === 'dir') c.dir.copy(a.dir).lerp(b.dir, t).normalize(); else if (b[k].isColor) c[k].copy(a[k]).lerp(b[k], t); else if (Array.isArray(b[k])) c[k] = b[k].map((v, i) => lerp(a[k][i], v, t)); else c[k] = lerp(a[k], b[k], t); } }
  apply() {
    const c = this.cur; G.uSunDir.value.copy(c.dir); G.uSunCol.value.copy(c.sun).multiplyScalar(c.si * .22); G.uFogSun.value.copy(c.fs); G.uNight.value = c.night; this.sun.color.copy(c.sun); this.sun.intensity = c.si; this.hemi.color.copy(c.hs); this.hemi.groundColor.copy(c.hg); this.hemi.intensity = c.hi; this.scene.fog.color.copy(c.fog); this.scene.fog.density = c.fd; this.u.fogColor.value.copy(c.fog); this.u.uRain.value = c.rain;
  }
  update(dt, focus, onThunder) {
    if (this.t < 1) { this.t = Math.min(1, this.t + dt / this.dur); this.mix(this.from, TOD[this.name], smooth(0, 1, this.t)); this.apply(); }
    G.uWet.value = damp(G.uWet.value, this.cur.rain, .25, dt); G.uWind.value = 1 + this.cur.rain * 1.6;
    if (this.cur.rain > .6) { this.nextFlash -= dt; if (this.nextFlash < 0) { this.flash = 1; this.nextFlash = 7 + Math.random() * 12; onThunder && onThunder(); } } this.flash *= Math.exp(-dt * 5); this.u.uFlash.value = this.flash * (Math.random() > .35 ? 1 : .3); this.hemi.intensity = this.cur.hi + this.u.uFlash.value * 4;
    const d = this.cur.dir, L = this.sun, tx = this.ext * 2 / L.shadow.mapSize.x; // snap to texels so shadows do not crawl
    const r = V(0, 1, 0).cross(d).normalize(), u = d.clone().cross(r), a = Math.round(focus.dot(r) / tx) * tx, b = Math.round(focus.dot(u) / tx) * tx, e = focus.dot(d), p = r.multiplyScalar(a).addScaledVector(u, b).addScaledVector(d, e);
    L.target.position.copy(p); L.position.copy(p).addScaledVector(d, 95); L.target.updateMatrixWorld(); this.fill.position.set(-d.x, .5, -d.z).multiplyScalar(10).add(p); this.fill.target.position.copy(p); this.fill.target.updateMatrixWorld(); this.fill.intensity = this.cur.hi * .32; this.fill.color.copy(this.cur.hs);
  }
}
