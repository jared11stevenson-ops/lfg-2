// Deferred frame graph. See docs/PLAN.md section 4 for the pass order.
import { gl, initGL, Program, texture, target, bind, fullscreen, quads, freeTex, finishPrograms, resetProg, upload2D } from './gl.js';
import { mat4, v3, add, sub, mul, mad, norm, cross, dot, len, frustum, boxInFrustum, clamp } from './math.js';
import { buildMaterials } from './materials.js';
import { GI } from './gi.js';
import * as S from './shaders/scene.js';

export const QUALITY = {
  low: { scale: .62, matSize: 256, sm: 1024, vol: [96, 40, 96], probes: [24, 10, 24], slices: 4, giPeriod: 4, fogSteps: 10, reflDiv: 3, maxLights: 14, detail: 22, bloom: 4 },
  medium: { scale: .8, matSize: 512, sm: 1536, vol: [128, 48, 128], probes: [32, 12, 32], slices: 6, giPeriod: 2, fogSteps: 14, reflDiv: 2, maxLights: 28, detail: 34, bloom: 5 },
  high: { scale: 1, matSize: 1024, sm: 2048, vol: [160, 56, 160], probes: [40, 16, 40], slices: 8, giPeriod: 2, fogSteps: 20, reflDiv: 2, maxLights: 48, detail: 48, bloom: 6 },
  ultra: { scale: 1, matSize: 1024, sm: 3072, vol: [192, 64, 192], probes: [48, 16, 48], slices: 12, giPeriod: 1, fogSteps: 32, reflDiv: 1, maxLights: 64, detail: 70, bloom: 6 },
};
const MAXROW = 84, HALTON = Array.from({ length: 16 }, (_, i) => { const h = (n, b) => { let f = 1, r = 0; while (n) { f /= b; r += f * (n % b); n = Math.floor(n / b); } return r; }; return [h(i + 1, 2) - .5, h(i + 1, 3) - .5]; });

export class Renderer {
  constructor(canvas, qname) {
    initGL(canvas); this.canvas = canvas; this.q = { ...QUALITY[qname] }; this.qname = qname; this.frame = 0; this.dyn = 1;
    this.ubo = gl.createBuffer(); this.ud = new Float32Array(8 * 16 + 18 * 4); gl.bindBuffer(gl.UNIFORM_BUFFER, this.ubo); gl.bufferData(gl.UNIFORM_BUFFER, this.ud.byteLength, gl.DYNAMIC_DRAW);
    const P = (n, v, f, d) => new Program(n, v, f, d);
    this.p = {
      gs: P('gbuf-static', S.STATIC_VS, S.STATIC_FS), gd: P('gbuf-dyn', S.STATIC_VS, S.STATIC_FS, '#define SWAY'), gk: P('gbuf-skin', S.SKIN_VS, S.SKIN_FS), ss: P('sh-static', S.SHADOW_VS, S.SHADOW_FS), sk: P('sh-skin', S.SHADOW_SKIN_VS, S.SHADOW_FS),
      ao: P('ao', null, S.AO_FS), aob: P('aoblur', null, S.AOBLUR_FS), ssr: P('ssr', null, S.SSR_FS), tmp: P('temporal', null, S.TEMPORAL_FS), light: P('light', null, S.LIGHT_FS), lvol: P('lvol', S.LVOL_VS, S.LVOL_FS), fog: P('fog', null, S.FOG_FS, '#define FSTEPS ' + this.q.fogSteps),
      comp: P('comp', null, S.COMP_FS), taa: P('taa', null, S.TAA_FS), down: P('down', null, S.DOWN_FS), up: P('up', null, S.UP_FS), lum: P('lum', null, S.LUM_FS), lens: P('lens', null, S.LENS_FS), final: P('final', null, S.FINAL_FS), rain: P('rain', S.RAIN_VS, S.RAIN_FS), part: P('part', S.PART_VS, S.PART_FS),
    };
    this.gi = new GI(this.q); this.mats = buildMaterials(this.q.matSize);
    this.atlas = texture({ w: 8, h: 8, fmt: 'SRGBA8', data: new Uint8Array(256).fill(200) });
    this.sm = texture({ w: this.q.sm, h: this.q.sm, d: 3, array: true, fmt: 'D32F', compare: true }); this.smT = [0, 1, 2].map(i => target([], { t: this.sm, layer: i }));
    this.bones = texture({ w: 32 * 3, h: MAXROW * 3, fmt: 'RGBA32F', filter: 'nearest' }); this.bd = new Float32Array(32 * 12 * MAXROW * 3);
    this.lumT = [0, 1].map(() => { const t = texture({ w: 1, h: 1, fmt: 'RGBA32F', filter: 'nearest' }); return { t, f: target([t]) }; });
    this.pbuf = gl.createBuffer(); this.pvao = gl.createVertexArray(); gl.bindVertexArray(this.pvao); gl.bindBuffer(gl.ARRAY_BUFFER, this.pbuf); this.pd = new Float32Array(12 * 1200); gl.bufferData(gl.ARRAY_BUFFER, this.pd.byteLength, gl.DYNAMIC_DRAW);
    for (let i = 0; i < 3; i++) { gl.enableVertexAttribArray(i); gl.vertexAttribPointer(i, 4, gl.FLOAT, false, 48, i * 16); gl.vertexAttribDivisor(i, 1); } gl.bindVertexArray(null);
    this.stats = { tris: 0, draws: 0 }; this.prevVP = null; this.prevJit = [0, 0]; this.reset = true;
  }
  async init(onP) { await finishPrograms(p => onP('Compiling shaders', p * .6)); await this.mats.run(p => onP('Synthesising materials', .6 + p * .4)); resetProg(); }
  setAtlas(cv) { const g = cv.getContext('2d'), d = g.getImageData(0, 0, cv.width, cv.height); freeTex(this.atlas); this.atlas = texture({ w: cv.width, h: cv.height, fmt: 'SRGBA8', data: new Uint8Array(d.data.buffer), mips: true }); if (gl.aniso) { gl.bindTexture(gl.TEXTURE_2D, this.atlas.tex); gl.texParameterf(gl.TEXTURE_2D, gl.aniso.TEXTURE_MAX_ANISOTROPY_EXT, 8); } }
  resize(cw, ch) {
    const s = this.q.scale * this.dyn, w = Math.max(64, Math.round(cw * s) & ~1), h = Math.max(64, Math.round(ch * s) & ~1);
    if (this.canvas.width !== cw || this.canvas.height !== ch) { this.canvas.width = cw; this.canvas.height = ch; }
    if (this.w === w && this.h === h) return; this.w = w; this.h = h; this.reset = true;
    (this.rts || []).forEach(t => { freeTex(t); }); (this.fbs || []).forEach(f => gl.deleteFramebuffer(f.fb)); this.rts = []; this.fbs = [];
    const T = (d, fmt, filter = 'linear') => { const t = texture({ w: Math.max(1, Math.ceil(w / d)), h: Math.max(1, Math.ceil(h / d)), fmt, filter }); this.rts.push(t); return t; }, R = (...a) => { const f = target(...a); this.fbs.push(f); return f; };
    this.g0 = T(1, 'RGBA8', 'nearest'); this.g1 = T(1, 'RGBA16F', 'nearest'); this.g2 = T(1, 'RGBA8', 'nearest'); this.g3 = T(1, 'RG16F', 'nearest'); this.depth = T(1, 'D32F', 'nearest'); this.fG = R([this.g0, this.g1, this.g2, this.g3], this.depth);
    this.ao = [T(2, 'RG8'), T(2, 'RG8')]; this.fAO = this.ao.map(t => R([t]));
    const rd = this.q.reflDiv; this.rf = [T(rd, 'RGBA16F'), T(rd, 'RGBA16F'), T(rd, 'RGBA16F')]; this.fRF = this.rf.map(t => R([t]));
    this.fg = [T(4, 'RGBA16F'), T(4, 'RGBA16F'), T(4, 'RGBA16F')]; this.fFG = this.fg.map(t => R([t]));
    this.hdr = T(1, 'RGBA16F'); this.fHDR = R([this.hdr]); this.cmp = T(1, 'RGBA16F'); this.fCMP = R([this.cmp]);
    this.hist = [T(1, 'RGBA16F'), T(1, 'RGBA16F')]; this.fH = this.hist.map(t => R([t])); this.lens = T(1, 'RGBA16F'); this.fLens = R([this.lens]);
    this.bl = []; for (let i = 0; i < this.q.bloom; i++) { const t = T(2 << i, 'R11G11B10F'); this.bl.push({ t, f: R([t]) }); }
  }
  shadowMats(cam, env) {
    const L = env.sunDir, R = env.shadowR || [9, 28, 80], out = [], fwd = cam.fwd;
    for (let i = 0; i < 3; i++) {
      const r = R[i], c = mad(cam.pos, fwd, r * .72), up = Math.abs(L[1]) > .95 ? [1, 0, 0] : [0, 1, 0], v = mat4.look(mad(c, L, 120), c, up);
      const tx = 2 * r / this.q.sm, o = mat4.pt(v, c), sx = Math.round(o[0] / tx) * tx, sy = Math.round(o[1] / tx) * tx;
      // Anchor the grid to world space so texels do not crawl as the camera moves.
      const w0 = mat4.pt(v, [0, 0, 0]), ax = ((w0[0] % tx) + tx) % tx, ay = ((w0[1] % tx) + tx) % tx; void sx; void sy;
      const pr = mat4.ortho(-r, r, -r, r, 1, 260); const m = mat4.mul(pr, v); const p = mat4.proj(m, [0, 0, 0]); const n = this.q.sm / 2; m[12] += (Math.round(p[0] * n) - p[0] * n) / n; m[13] += (Math.round(p[1] * n) - p[1] * n) / n; void ax; void ay; out.push(m);
    } return out;
  }
  writeBones(chars) {
    let r = 0; for (const c of chars) { if (r >= MAXROW) { c.row = -1; continue; } c.row = r * 3; const st = 32 * 12; this.bd.set(c.bones, c.row * st); this.bd.set(c.prev, (c.row + 1) * st); this.bd.set(c.late || c.bones, (c.row + 2) * st); r++; }
    if (r) { gl.activeTexture(gl.TEXTURE0 + 15); gl.bindTexture(gl.TEXTURE_2D, this.bones.tex); gl.texSubImage2D(gl.TEXTURE_2D, 0, 0, 0, 96, r * 3, gl.RGBA, gl.FLOAT, this.bd.subarray(0, 32 * 12 * r * 3)); }
  }
  drawStatic(scene, pl, camPos, detR, count = true) {
    for (const st of scene.statics) {
      gl.bindVertexArray(st.vao); const sz = st.it === gl.UNSIGNED_SHORT ? 2 : 4;
      for (const c of st.chunks) {
        if (!boxInFrustum(pl, c.mn, c.mx)) continue; const d = Math.hypot(Math.max(c.mn[0] - camPos[0], 0, camPos[0] - c.mx[0]), Math.max(c.mn[2] - camPos[2], 0, camPos[2] - c.mx[2]));
        if (c.n0) { gl.drawElements(gl.TRIANGLES, c.n0, st.it, c.o0 * sz); if (count) { this.stats.tris += c.n0 / 3; this.stats.draws++; } }
        if (c.n1 && d < detR) { gl.drawElements(gl.TRIANGLES, c.n1, st.it, c.o1 * sz); if (count) { this.stats.tris += c.n1 / 3; this.stats.draws++; } }
      }
    }
  }
  render(scene, cam, env, dt, time) {
    const { p, q } = this, G = gl; this.frame++; this.stats.tris = this.stats.draws = 0; const w = this.w, h = this.h;
    // Lights: nearest first, importance weighted.
    const lights = scene.lights.filter(l => l.on !== false && len(l.col) > .001).map(l => ({ l, k: Math.hypot(l.pos[0] - cam.pos[0], l.pos[1] - cam.pos[1], l.pos[2] - cam.pos[2]) - l.r * 1.5 })).sort((a, b) => a.k - b.k).slice(0, q.maxLights).map(x => x.l);
    if (this.gi.prims) this.gi.bake(cam.pos); const gd = this.gi.frameData(cam.pos);
    // Camera and frame block.
    const jt = HALTON[this.frame % 16], jx = jt[0] * 2 / w, jy = jt[1] * 2 / h, proj = mat4.persp(cam.fov, w / h, cam.near || .08, 900); proj[8] = -jx; proj[9] = -jy;
    const view = mat4.look(cam.pos, mad(cam.pos, cam.fwd, 1), cam.up || [0, 1, 0]), vp = mat4.mul(proj, view), ivp = mat4.inv(vp), sm = this.shadowMats(cam, env), U = this.ud; if (!this.prevVP) this.prevVP = vp;
    const R = env.shadowR || [9, 28, 80]; [vp, ivp, this.prevVP, view, proj, ...sm].forEach((m, i) => U.set(m, i * 16));
    [[...cam.pos, time % 3600], [...env.sunDir, this.frame % 1024], [...env.sunCol, 1], [w, h, 1 / w, 1 / h], gd.vol, [...gd.voln, env.farAmb ?? .6], gd.probe, [...gd.proben, env.gi ?? 1], env.fog, env.fogCol, env.skyA, env.skyB, env.skyC, env.wet, [env.dim || 0, env.dimSeed || 0, env.dimDouble || 0, env.ink ?? .8], [R[0] * 1.45, R[1] * 1.45, R[2] * 1.4, 1.1 / q.sm], [env.mode, env.exposure || 0, Math.tan(cam.fov / 2), env.hatch ?? .25], [jx, jy, this.prevJit[0], this.reset ? 9 : this.prevJit[1]]].forEach((v, i) => U.set(v.slice(0, 4), 128 + i * 4));
    G.bindBuffer(G.UNIFORM_BUFFER, this.ubo); G.bufferSubData(G.UNIFORM_BUFFER, 0, U); G.bindBufferBase(G.UNIFORM_BUFFER, 0, this.ubo); this.vp = vp;
    const pl = frustum(vp); const chars = scene.chars; this.writeBones(chars);

    // Shadow cascades. Characters may cast a mistimed shadow while the connection fails.
    G.disable(G.BLEND); G.enable(G.DEPTH_TEST); G.depthMask(true); G.depthFunc(G.LEQUAL); G.enable(G.CULL_FACE); G.cullFace(G.BACK);
    for (let i = 0; i < 3; i++) {
      bind(this.smT[i]); G.clear(G.DEPTH_BUFFER_BIT); G.enable(G.POLYGON_OFFSET_FILL); G.polygonOffset(1.6, 3); const f = frustum(sm[i]); f.length = 5; const s = p.ss.use().set('uL', sm[i]).set('uM', ID); this.drawStatic(scene, f, cam.pos, i === 0 ? 14 : i === 1 ? 10 : 0, false);
      for (const d of scene.dynamics) { if (d.noShadow || d.hidden) continue; s.set('uM', d.m); G.bindVertexArray(d.mesh.vao); G.drawElements(G.TRIANGLES, d.mesh.n, d.mesh.it, 0); }
      const k = p.sk.use().set('uL', sm[i]).set('uOff', [0, 0, 0]).tex('uBones', this.bones); for (const c of chars) { if (c.row < 0 || c.hidden || c.noShadow || (i === 2 && !c.big)) continue; k.set('uRow', c.row + (c.lateShadow ? 2 : 0)); const m = i ? c.mesh.lod || c.mesh : c.mesh; G.bindVertexArray(m.vao); G.drawElements(G.TRIANGLES, m.n, m.it, 0); }
    }
    G.disable(G.POLYGON_OFFSET_FILL);

    // G-buffer.
    bind(this.fG); G.clearBufferfv(G.DEPTH, 0, [1]); G.clearBufferfv(G.COLOR, 0, [0, 0, 0, 1]); G.clearBufferfv(G.COLOR, 1, [0, 0, 1, 0]); G.clearBufferfv(G.COLOR, 2, [0, 0, 0, 0]); G.clearBufferfv(G.COLOR, 3, [0, 0, 0, 0]);
    const gm = P => this.gi.bindVol(P).tex('uMA', this.mats.A).tex('uMB', this.mats.B).tex('uAtlas', this.atlas).set('uFade', 1);
    gm(p.gk.use()).tex('uBones', this.bones);
    for (const c of chars) { if (c.row < 0 || c.hidden || !boxInFrustum(pl, sub(c.center, [c.rad, c.rad, c.rad]), add(c.center, [c.rad, c.rad, c.rad]))) continue; const far = Math.hypot(...sub(c.center, cam.pos)) > (q.detail * .45) && !c.big, m = far ? c.mesh.lod || c.mesh : c.mesh; p.gk.set('uRow', c.row).set('uPRow', c.row + 1).set('uCh', [c.flash || 0, c.wet ?? env.wet[0], c.dirt ?? .3, c.emblem ? 1 : 0]).set('uCh2', c.tint || WHITE).set('uDye', c.dye ? [...c.dye, 1] : ZERO).set('uFade', c.fade ?? 1); const fc = c.face, fo = fc?.on && !far; p.gk.set('uF0', fo ? fc.u0 : ZERO); if (fo) p.gk.set('uF1', fc.u1).set('uF2', fc.u2).set('uFa', fc.a).set('uFb', fc.b).set('uEye', fc.eye).set('uBrow', fc.brow).set('uLip', fc.lip); G.bindVertexArray(m.vao); G.drawElements(G.TRIANGLES, m.n, m.it, 0); this.stats.tris += m.n / 3; this.stats.draws++; }
    gm(p.gd.use());
    for (const d of scene.dynamics) { if (d.hidden) continue; if (d.rad) { const c = [d.m[12], d.m[13], d.m[14]], r = d.rad; if (!boxInFrustum(pl, [c[0] - r, c[1] - r, c[2] - r], [c[0] + r, c[1] + r, c[2] + r])) continue; } p.gd.set('uM', d.m).set('uPM', d.pm || d.m).set('uTint', d.tint || WHITE).set('uFade', d.fade ?? 1); G.bindVertexArray(d.mesh.vao); G.drawElements(G.TRIANGLES, d.mesh.n, d.mesh.it, 0); this.stats.tris += d.mesh.n / 3; this.stats.draws++; }
    gm(p.gs.use()).set('uM', ID).set('uPM', ID).set('uTint', WHITE); this.drawStatic(scene, pl, cam.pos, q.detail);
    G.disable(G.DEPTH_TEST); G.disable(G.CULL_FACE); G.depthMask(false);

    // AO.
    const caps = []; for (const c of chars) if (c.caps && !c.hidden && Math.hypot(...sub(c.center, cam.pos)) < 16 && caps.length < 24 * 8 - 8) caps.push(...c.caps); const cn = Math.min(24, caps.length / 8 | 0);
    bind(this.fAO[0]); p.ao.use().tex('uD', this.depth).tex('uG1', this.g1).set('uCN', cn); if (cn) p.ao.set('uCaps', new Float32Array(caps.slice(0, cn * 8).concat(new Array(192 - cn * 8).fill(0)))); fullscreen();
    for (const [a, b, d] of [[1, 0, [2 / w, 0]], [0, 1, [0, 2 / h]]]) { bind(this.fAO[a]); p.aob.use().tex('uT', this.ao[b]).tex('uD', this.depth).set('uDir', d); fullscreen(); }
    // GI.
    this.gi.update(lights);
    const cur = this.frame & 1, prev = 1 - cur;
    // Reflections, then temporal resolve.
    bind(this.fRF[2]); const sr = p.ssr.use().tex('uD', this.depth).tex('uG1', this.g1).tex('uPrev', this.hist[prev]); this.gi.bindVol(sr); this.gi.bindSH(sr); fullscreen();
    bind(this.fRF[cur]); p.tmp.use().tex('uT', this.rf[2]).tex('uH', this.rf[prev]).tex('uV', this.g3).tex('uD', this.depth).set('uK', this.reset ? 0 : .9); fullscreen();
    // Lighting.
    bind(this.fHDR); const L = p.light.use().tex('uG0', this.g0).tex('uG1', this.g1).tex('uG2', this.g2).tex('uD', this.depth).tex('uAO', this.ao[0]).tex('uRef', this.rf[cur]).tex('uSM', this.sm); this.gi.bindVol(L); this.gi.bindSH(L); fullscreen();
    const n = lights.length, LP = this.LP ||= new Float32Array(256), LC = this.LC ||= new Float32Array(256), LD = this.LD ||= new Float32Array(256);
    lights.forEach((l, i) => { LP.set([...l.pos, l.r], i * 4); LC.set([...l.col, l.shadow === false ? 0 : 1], i * 4); LD.set(l.dir ? [...l.dir, l.cos ?? .7] : [0, -1, 0, -2], i * 4); });
    if (n) { G.enable(G.BLEND); G.blendFunc(G.ONE, G.ONE); const v = p.lvol.use().tex('uG0', this.g0).tex('uG1', this.g1).tex('uG2', this.g2).tex('uD', this.depth).tex('uAO', this.ao[0]).set('uLP', LP).set('uLC', LC).set('uLD', LD); this.gi.bindVol(v); quads(n); G.disable(G.BLEND); }
    // Fog.
    bind(this.fFG[2]); const f = p.fog.use().tex('uD', this.depth).tex('uSM', this.sm).set('uLP', LP.subarray(0, 64)).set('uLC', LC.subarray(0, 64)).set('uLD', LD.subarray(0, 64)).set('uLN', Math.min(16, n)); this.gi.bindSH(f); fullscreen();
    bind(this.fFG[cur]); p.tmp.use().tex('uT', this.fg[2]).tex('uH', this.fg[prev]).tex('uV', this.g3).tex('uD', this.depth).set('uK', this.reset ? 0 : .88); fullscreen();
    // Composite with ink, then forward effects.
    bind(this.fCMP); p.comp.use().tex('uHDR', this.hdr).tex('uG0', this.g0).tex('uFogT', this.fg[cur]).tex('uD', this.depth).tex('uG1', this.g1).tex('uG2', this.g2).tex('uE', this.lumT[prev].t); fullscreen();
    G.enable(G.BLEND); G.blendFunc(G.ONE, G.ONE_MINUS_SRC_ALPHA);
    if (scene.particles?.length) { let k = 0; for (const a of scene.particles) { if (k >= 1200) break; this.pd.set(a.d, k++ * 12); } G.bindBuffer(G.ARRAY_BUFFER, this.pbuf); G.bufferSubData(G.ARRAY_BUFFER, 0, this.pd.subarray(0, k * 12)); p.part.use().tex('uD', this.depth); G.bindVertexArray(this.pvao); G.drawArraysInstanced(G.TRIANGLES, 0, 6, k); }
    if (env.wet[1] > .01) { G.enable(G.DEPTH_TEST); const r = p.rain.use().set('uR', [env.rainT || 0, env.rainHang || 0, 0, 0]); this.gi.bindVol(r); r.set('uRC', env.rainCol || [.5, .5, .55, .1]); G.bindFramebuffer(G.FRAMEBUFFER, this.fRainFB()); quads(Math.floor(5200 * env.wet[1] * (this.qname === 'low' ? .4 : 1))); G.disable(G.DEPTH_TEST); }
    G.disable(G.BLEND);
    // TAA.
    bind(this.fH[cur]); p.taa.use().tex('uT', this.cmp).tex('uH', this.hist[prev]).tex('uV', this.g3).tex('uD', this.depth); fullscreen(); let src = this.hist[cur];
    // Exposure, bloom.
    bind(this.lumT[cur].f); p.lum.use().tex('uT', src).tex('uH', this.lumT[prev].t).set('uP', [1 - Math.exp(-dt * 1.6), this.reset ? 1 : 0, 0, 0]); fullscreen();
    let s0 = src; this.bl.forEach((b, i) => { bind(b.f); p.down.use().tex('uT', s0).set('uP', [i === 0 ? .6 : 0, 0, 0, 0]); fullscreen(); s0 = b.t; });
    G.enable(G.BLEND); G.blendFunc(G.ONE, G.ONE); for (let i = this.bl.length - 1; i > 0; i--) { bind(this.bl[i - 1].f); p.up.use().tex('uT', this.bl[i].t).set('uP', [.85, 0, 0, 0]); fullscreen(); } G.disable(G.BLEND);
    // Lens effects only when asked for.
    const dof = env.dof || [5, 0], mb = env.motionBlur ?? .5; if (dof[1] > 0 || (mb > 0 && this.qname !== 'low')) { bind(this.fLens); p.lens.use().tex('uT', src).tex('uD', this.depth).tex('uV', this.g3).set('uP', [dof[0], dof[1], mb, .016]); fullscreen(); src = this.lens; }
    bind(null); p.final.use().tex('uT', src).tex('uB', this.bl[0].t).tex('uE', this.lumT[cur].t).set('uP', [env.key ?? .19, env.sat ?? 1.05, env.contrast ?? .3, env.vignette ?? .5]).set('uGrade', env.grade || [1, 1, 1, 0]).set('uFx', env.fx || [0, 0, 0, 0]).set('uRed', env.red || 0).set('uPr', [env.print ?? 0, env.splash || 0, Math.max(4.2, this.canvas.height / 190), 0]); fullscreen();
    G.depthMask(true); this.prevVP = vp; this.prevJit = [jx, jy]; this.reset = false;
  }
  fRainFB() { if (!this._rain || this._rain.src !== this.cmp) { const f = target([this.cmp], this.depth); this.fbs.push(f); this._rain = { f, src: this.cmp }; } return this._rain.f.fb; }
  project(p) { if (!this.vp) return null; const r = mat4.proj(this.vp, p); return [r[0] * .5 + .5, .5 - r[1] * .5, r[3]]; }
}
const ID = mat4.id(), WHITE = [1, 1, 1, 1], ZERO = [0, 0, 0, 0];

// GPU mesh from interleaved static data (28 bytes) or skinned data (32 bytes).
export function uploadStatic(vb, ib) {
  const vao = gl.createVertexArray(); gl.bindVertexArray(vao); const b = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, b); gl.bufferData(gl.ARRAY_BUFFER, vb, gl.STATIC_DRAW); const e = gl.createBuffer(); gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, e); gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, ib, gl.STATIC_DRAW);
  const A = (i, n, t, nz, o) => { gl.enableVertexAttribArray(i); gl.vertexAttribPointer(i, n, t, nz, 32, o); }; A(0, 3, gl.FLOAT, false, 0); A(1, 4, gl.BYTE, true, 12); A(2, 2, gl.FLOAT, false, 16); A(3, 4, gl.UNSIGNED_BYTE, true, 24); A(4, 4, gl.UNSIGNED_BYTE, true, 28); gl.bindVertexArray(null);
  return { vao, n: ib.length, it: ib instanceof Uint16Array ? gl.UNSIGNED_SHORT : gl.UNSIGNED_INT, buf: [b, e] };
}
export function uploadSkinned(vb, ib) {
  const vao = gl.createVertexArray(); gl.bindVertexArray(vao); const b = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, b); gl.bufferData(gl.ARRAY_BUFFER, vb, gl.STATIC_DRAW); const e = gl.createBuffer(); gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, e); gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, ib, gl.STATIC_DRAW);
  const A = (i, n, t, nz, o) => { gl.enableVertexAttribArray(i); gl.vertexAttribPointer(i, n, t, nz, 32, o); }; A(0, 3, gl.FLOAT, false, 0); A(1, 4, gl.BYTE, true, 12); A(3, 4, gl.UNSIGNED_BYTE, true, 16); A(4, 4, gl.UNSIGNED_BYTE, true, 20); gl.enableVertexAttribArray(5); gl.vertexAttribIPointer(5, 4, gl.UNSIGNED_BYTE, 32, 24); A(6, 4, gl.UNSIGNED_BYTE, true, 28); gl.bindVertexArray(null);
  return { vao, n: ib.length, it: ib instanceof Uint16Array ? gl.UNSIGNED_SHORT : gl.UNSIGNED_INT, buf: [b, e] };
}
export function freeMesh(m) { gl.deleteVertexArray(m.vao); m.buf?.forEach(b => gl.deleteBuffer(b)); }
