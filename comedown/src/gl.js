// Thin WebGL2 layer: programs, textures, framebuffers, fullscreen passes, frame uniform block.
export let gl = null;
export function initGL(canvas) {
  gl = canvas.getContext('webgl2', { antialias: false, alpha: false, depth: false, stencil: false, powerPreference: 'high-performance', preserveDrawingBuffer: false });
  if (!gl) throw new Error('WebGL2 is not available in this browser.');
  if (!gl.getExtension('EXT_color_buffer_float')) throw new Error('This GPU cannot render to floating-point textures (EXT_color_buffer_float).');
  gl.getExtension('OES_texture_float_linear'); gl.getExtension('EXT_float_blend');
  gl.aniso = gl.getExtension('EXT_texture_filter_anisotropic');
  gl.par = gl.getExtension('KHR_parallel_shader_compile');
  gl.pixelStorei(gl.UNPACK_ALIGNMENT, 1);
  fsVao = gl.createVertexArray(); return gl;
}
let fsVao, curProg = null;

const HEAD = '#version 300 es\nprecision highp float;precision highp int;precision highp sampler2D;precision highp sampler3D;precision highp sampler2DArray;precision highp sampler2DArrayShadow;precision highp usampler2D;\n';
export const FS_VERT = `out vec2 vUV;void main(){vec2 p=vec2((gl_VertexID<<1)&2,gl_VertexID&2);vUV=p;gl_Position=vec4(p*2.-1.,0.,1.);}`;

const pending = [];
export class Program {
  constructor(name, vs, fs, defs = '') {
    this.name = name; this.u = new Map(); this.units = new Map(); this.ready = false;
    const mk = (t, s) => { const o = gl.createShader(t); gl.shaderSource(o, HEAD + defs + '\n' + s); gl.compileShader(o); return o; };
    this.vs = mk(gl.VERTEX_SHADER, vs || FS_VERT); this.fs = mk(gl.FRAGMENT_SHADER, fs);
    this.p = gl.createProgram(); gl.attachShader(this.p, this.vs); gl.attachShader(this.p, this.fs); gl.linkProgram(this.p); pending.push(this);
  }
  finish() {
    if (this.ready) return this;
    if (!gl.getProgramParameter(this.p, gl.LINK_STATUS)) {
      const log = [gl.getShaderInfoLog(this.vs), gl.getShaderInfoLog(this.fs), gl.getProgramInfoLog(this.p)].join('\n');
      const src = gl.getShaderSource(/ERROR/.test(gl.getShaderInfoLog(this.vs) || '') ? this.vs : this.fs).split('\n');
      const ln = [...log.matchAll(/ERROR: \d+:(\d+)/g)].slice(0, 4).map(m => m[1] + ': ' + src[m[1] - 1]).join('\n');
      throw new Error(`Shader ${this.name}:\n${log}\n${ln}`);
    }
    const n = gl.getProgramParameter(this.p, gl.ACTIVE_UNIFORMS); let unit = 0; gl.useProgram(this.p); curProg = this;
    const B = gl.getUniformBlockIndex(this.p, 'Frame'); if (B !== gl.INVALID_INDEX) gl.uniformBlockBinding(this.p, B, 0);
    for (let i = 0; i < n; i++) {
      const a = gl.getActiveUniform(this.p, i), loc = gl.getUniformLocation(this.p, a.name); if (!loc) continue;
      const nm = a.name.replace('[0]', ''); this.u.set(nm, { loc, type: a.type, size: a.size });
      if ([gl.SAMPLER_2D, gl.SAMPLER_3D, gl.SAMPLER_2D_ARRAY, gl.SAMPLER_2D_ARRAY_SHADOW, gl.SAMPLER_2D_SHADOW, gl.UNSIGNED_INT_SAMPLER_2D].includes(a.type)) { gl.uniform1i(loc, unit); this.units.set(nm, unit++); }
    }
    this.ready = true; return this;
  }
  use() { if (!this.ready) this.finish(); if (curProg !== this) { gl.useProgram(this.p); curProg = this; } return this; }
  tex(name, t) { const u = this.units.get(name); if (u !== undefined && t) { gl.activeTexture(gl.TEXTURE0 + u); gl.bindTexture(t.target, t.tex); } return this; }
  set(name, v) {
    const u = this.u.get(name); if (!u) return this;
    switch (u.type) {
      case gl.FLOAT: u.size > 1 ? gl.uniform1fv(u.loc, v) : gl.uniform1f(u.loc, v); break;
      case gl.FLOAT_VEC2: gl.uniform2fv(u.loc, v); break; case gl.FLOAT_VEC3: gl.uniform3fv(u.loc, v); break;
      case gl.FLOAT_VEC4: gl.uniform4fv(u.loc, v); break; case gl.INT: case gl.BOOL: gl.uniform1i(u.loc, v); break;
      case gl.INT_VEC3: gl.uniform3iv(u.loc, v); break; case gl.FLOAT_MAT4: gl.uniformMatrix4fv(u.loc, false, v); break;
      default: throw new Error('uniform type ' + name);
    } return this;
  }
}
export async function finishPrograms(onProgress) {
  const total = pending.length; let done = 0;
  while (pending.length) {
    let i = 0; if (gl.par) { i = pending.findIndex(p => gl.getProgramParameter(p.p, gl.par.COMPLETION_STATUS_KHR)); if (i < 0) { await new Promise(r => setTimeout(r, 15)); continue; } }
    pending.splice(i, 1)[0].finish(); onProgress?.(++done / total); if (done % 3 === 0) await new Promise(r => setTimeout(r, 0));
  }
}

const F = () => ({
  R8: [gl.R8, gl.RED, gl.UNSIGNED_BYTE], RG8: [gl.RG8, gl.RG, gl.UNSIGNED_BYTE], RGBA8: [gl.RGBA8, gl.RGBA, gl.UNSIGNED_BYTE], SRGBA8: [gl.SRGB8_ALPHA8, gl.RGBA, gl.UNSIGNED_BYTE],
  R16F: [gl.R16F, gl.RED, gl.HALF_FLOAT], RG16F: [gl.RG16F, gl.RG, gl.HALF_FLOAT], RGBA16F: [gl.RGBA16F, gl.RGBA, gl.HALF_FLOAT], R11G11B10F: [gl.R11F_G11F_B10F, gl.RGB, gl.HALF_FLOAT],
  R32F: [gl.R32F, gl.RED, gl.FLOAT], RGBA32F: [gl.RGBA32F, gl.RGBA, gl.FLOAT], D32F: [gl.DEPTH_COMPONENT32F, gl.DEPTH_COMPONENT, gl.FLOAT], D24: [gl.DEPTH_COMPONENT24, gl.DEPTH_COMPONENT, gl.UNSIGNED_INT],
});
export function texture({ w, h, d = 0, array = false, fmt = 'RGBA8', filter = 'linear', wrap = 'clamp', mips = false, data = null, levels, compare = false }) {
  const target = d ? (array ? gl.TEXTURE_2D_ARRAY : gl.TEXTURE_3D) : gl.TEXTURE_2D, tex = gl.createTexture(), [int, f, ty] = F()[fmt];
  gl.activeTexture(gl.TEXTURE0 + 15); gl.bindTexture(target, tex);
  const L = levels || (mips ? Math.floor(Math.log2(Math.max(w, h))) + 1 : 1);
  if (d) gl.texStorage3D(target, L, int, w, h, d); else gl.texStorage2D(target, L, int, w, h);
  if (data) d ? gl.texSubImage3D(target, 0, 0, 0, 0, w, h, d, f, ty, data) : gl.texSubImage2D(target, 0, 0, 0, w, h, f, ty, data);
  const li = filter === 'linear' ? gl.LINEAR : gl.NEAREST, wr = { clamp: gl.CLAMP_TO_EDGE, repeat: gl.REPEAT }[wrap];
  gl.texParameteri(target, gl.TEXTURE_MIN_FILTER, mips ? (filter === 'linear' ? gl.LINEAR_MIPMAP_LINEAR : gl.NEAREST_MIPMAP_NEAREST) : li); gl.texParameteri(target, gl.TEXTURE_MAG_FILTER, li);
  gl.texParameteri(target, gl.TEXTURE_WRAP_S, wr); gl.texParameteri(target, gl.TEXTURE_WRAP_T, wr); if (d) gl.texParameteri(target, gl.TEXTURE_WRAP_R, wr);
  if (compare) { gl.texParameteri(target, gl.TEXTURE_COMPARE_MODE, gl.COMPARE_REF_TO_TEXTURE); gl.texParameteri(target, gl.TEXTURE_COMPARE_FUNC, gl.LEQUAL); }
  if (mips && data) gl.generateMipmap(target);
  return { tex, target, w, h, d, fmt, f, ty, levels: L };
}
export function upload3D(t, data) { gl.activeTexture(gl.TEXTURE0 + 15); gl.bindTexture(t.target, t.tex); gl.texSubImage3D(t.target, 0, 0, 0, 0, t.w, t.h, t.d, t.f, t.ty, data); }
export function upload2D(t, data) { gl.activeTexture(gl.TEXTURE0 + 15); gl.bindTexture(t.target, t.tex); gl.texSubImage2D(t.target, 0, 0, 0, t.w, t.h, t.f, t.ty, data); }
export function genMips(t) { gl.activeTexture(gl.TEXTURE0 + 15); gl.bindTexture(t.target, t.tex); gl.generateMipmap(t.target); }
export function freeTex(t) { if (t) gl.deleteTexture(t.tex); }

// atts: array of texture or {t, layer, level}
export function target(atts, depth) {
  const fb = gl.createFramebuffer(); gl.bindFramebuffer(gl.FRAMEBUFFER, fb);
  const at = (pt, a) => { const t = a.t || a; if (t.d) gl.framebufferTextureLayer(gl.FRAMEBUFFER, pt, t.tex, a.level || 0, a.layer || 0); else gl.framebufferTexture2D(gl.FRAMEBUFFER, pt, gl.TEXTURE_2D, t.tex, a.level || 0); };
  atts.forEach((a, i) => at(gl.COLOR_ATTACHMENT0 + i, a)); if (depth) at(gl.DEPTH_ATTACHMENT, depth);
  gl.drawBuffers(atts.length ? atts.map((_, i) => gl.COLOR_ATTACHMENT0 + i) : [gl.NONE]); if (!atts.length) gl.readBuffer(gl.NONE);
  const s = gl.checkFramebufferStatus(gl.FRAMEBUFFER); if (s !== gl.FRAMEBUFFER_COMPLETE) throw new Error('framebuffer incomplete 0x' + s.toString(16));
  const t = atts[0] || depth, tt = t.t || t, lv = t.level || 0; return { fb, w: Math.max(1, tt.w >> lv), h: Math.max(1, tt.h >> lv), atts, depth };
}
export function bind(t) { if (t) { gl.bindFramebuffer(gl.FRAMEBUFFER, t.fb); gl.viewport(0, 0, t.w, t.h); } else { gl.bindFramebuffer(gl.FRAMEBUFFER, null); gl.viewport(0, 0, gl.canvas.width, gl.canvas.height); } }
export function fullscreen() { gl.bindVertexArray(fsVao); gl.drawArrays(gl.TRIANGLES, 0, 3); }
export function quads(n) { gl.bindVertexArray(fsVao); gl.drawArraysInstanced(gl.TRIANGLES, 0, 6, n); }
export function resetProg() { curProg = null; }
