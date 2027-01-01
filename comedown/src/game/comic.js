// The comic. While he plays, the moments that matter are kept: where everybody stood, how they were standing, what the light was
// doing, who said what. When a mission ends they are staged again for a camera that can go anywhere, inked, and laid out as a page.
import { add, sub, mul, mad, norm, cross, len, clamp, lerp } from '../math.js';
import { TPL, layout } from './pages.js';
import { Shelf } from './shelf.js';
const pick = a => a[Math.random() * a.length | 0], rnd = (a, b) => a + Math.random() * (b - a), flat = (a, b) => Math.hypot(a[0] - b[0], a[2] - b[2]);
// How much a moment is worth, and how it is drawn.
const KIND = { place: [2, 'wide'], talk: [1.2, 'talk'], say: [2.4, 'talk'], choice: [3, 'close'], after: [2.2, 'two'], look: [1.2, 'mid'], wait: [0, 'mid'], floor: [3, 'cine'], hand: [3.4, 'cine'], still: [2, 'mid'], work: [2.6, 'low'], sneak: [2.2, 'mid'], save: [3.4, 'two'], lift: [3.6, 'low'], ko: [2.6, 'act'], hit: [2.2, 'act'], catch: [3, 'act'], finish: [4.2, 'act'], throw: [3.6, 'act'], smash: [3, 'act'], disarm: [3, 'act'], yield: [2.4, 'act'], ask: [3.2, 'act'], boss: [3.6, 'act'], snap: [3.2, 'cine'], run: [2, 'mid'] };
const SFX = { ko: ['WHUD', 'THOK', 'KRUMP', 'BAP'], hit: ['KRAK', 'THWOK', 'DOFF'], catch: ['KLANG', 'TANG'], finish: ['KRUNNCH', 'WHAMM', 'DOOMF'], throw: ['FWUMP', 'HRRF'], smash: ['KRASSH', 'KRUMBL'], disarm: ['SNIK', 'KLATTER'], lift: ['HNNNGH', 'KRREEK'], boss: ['BROOOM'] };
const NAMES = { nobody: 'Saint Nobody', eddie: 'Eddie', gram: 'Gram', ruth: 'Ruth', mara: 'Mara', danny: 'Danny', dov: 'Dov Marrin', tamm: 'Inspector Tamm', widow: 'Mrs. Sorn', aunt: 'Aunt Tess', leon: 'The man in the lot', dutch: 'Dutch', lantern: 'The man in the lantern', denise: 'Denise', nell: 'Nell', marcus: 'Marcus' };
const nice = s => s.toLowerCase().replace(/(^|[\s-])\w/g, m => m.toUpperCase()).replace(/\b(Of|The|A|With|On|In|At|To)\b/g, (m, w, i) => i ? m.toLowerCase() : m);
export const nameOf = a => !a ? '' : a.name || NAMES[a.id] || (a.title ? nice(a.title) : a.team === 'foe' ? 'One of them' : 'Somebody');
// What fits in a balloon: whole sentences, never half of one.
export const trim = (t, n = 120) => { if (!t || t.length <= n) return t || ''; const S = t.match(/[^.!?]+[.!?]+["']?\s*/g) || [t]; let o = ''; for (const s of S) { if ((o + s).length > n && o) break; o += s; } return o.trim(); };
export class Comic {
  constructor(G) { this.G = G; this.shelf = new Shelf(); this.reset(); }
  reset() { this.cur = null; this.todo = []; this.pages = []; this.n = 0; this.cover = null; }
  // A new issue. Whatever pages it already has (he stopped half way through it) are still there.
  issue(n) { this.reset(); this.n = n; this.book = this.G.save.bk.key ||= 'b' + Date.now().toString(36) + (Math.random() * 1e4 | 0); }
  ensure() { const S = this.G.save; if (!S.bk) return; if (this.n !== S.issue || this.book !== S.bk.key) { this.issue(S.issue); this.pages = (S.bk.cur?.pages || []).map(p => ({ ...p })); this.cover = S.bk.cur?.cover || null; } }
  begin(o = {}) { this.ensure(); this.cur = { ...o, y: this.G.save.h, L: [], n: 0, w: this.G.world }; }
  get due() { return this.todo.some(p => p.L.length); }
  // ---- recording ----
  beat(k, o = {}) {
    const C = this.cur, G = this.G; if (!C || !KIND[k] || G.replay || C.L.length > 60 || (k === 'talk' && !(o.text || '').trim())) return; const t = G.time, last = C.L.filter(b => b.k === k).at(-1); const act = KIND[k][1] === 'act'; if (act && last && t - last.t < .5) return; if (o.text && C.L.some(b => b.text === o.text)) return; if (act && C.L.filter(b => KIND[b.k][1] === 'act').length > 13) { const i = C.L.map((b, i) => [KIND[b.k][1] === 'act' ? b.s : 99, i]).sort((a, b) => a[0] - b[0])[0][1]; C.L.splice(i, 1); }
    const b = { k, t, i: C.n++, s: KIND[k][0] + Math.random() * .6 + (act && G.style?.n > 4 ? .5 : 0), text: o.text || '', voice: o.voice, did: o.did, note: o.note, sfx: o.sfx || (SFX[k] && pick(SFX[k])), an: nameOf(o.a), bn: nameOf(o.b), place: G.world?.name }; C.L.push(b); if (G.nodraw) return;
    const shoot = late => { if (!G.mesh || (late && this.cur !== C)) return; try { this.freeze(b, o); if (!late) b.sc.cam = null; } catch (e) { b.sc = null; console.warn('comic', e); } }; // Kept at once, and again a moment later when the camera has cut and the mouth is open. Whoever skips ahead still gets a picture.
    const cam = G.cine; shoot(false); if (b.sc && cam && !o.soon && KIND[k][1] !== 'talk') b.sc.cam = { pos: [...G.cam.pos], fwd: [...G.cam.fwd], fov: G.cam.fov }; if (o.soon || KIND[k][1] === 'talk') G.later(o.soon || .42, () => shoot(true));
  }
  freeze(b, o) {
    const G = this.G, P = G.player, c = a => { const m = a.r3.mesh && a.rig; if (!m || a.r3.hidden && a !== o.a) return null; const bones = a.r3.bones.slice(); return { ...a.r3, bones, prev: bones, center: [...a.r3.center], fade: 1, hidden: false, flash: 0, face: a.r3.face?.on ? still(a.r3.face) : a.r3.face, who: a }; }, near = o.a?.pos || P?.pos || G.cam.pos;
    const who = a => a && a.at && { id: a.id, name: nameOf(a), head: [...a.at('head')], chest: [...a.at('chest')], pos: [...a.pos], yaw: a.yaw, foe: a.team === 'foe' }; const A = G.actors.filter(a => !a.gone && flat(a.pos, near) < 34).sort((x, y) => flat(x.pos, near) - flat(y.pos, near)).slice(0, 16);
    b.a = who(o.a || P); b.b = who(o.b && o.b.at ? o.b : null); b.sc = { w: G.world, mesh: G.mesh, chars: [...A.map(c), ...(G.boss ? [c(G.boss)] : [])].filter(Boolean).map(x => { const { who: w, ...r } = x; void w; return r; }), heads: A.map(a => [...a.at('head')]), dyn: G.dynamics.filter(d => !d.pos || flat(d.pos, near) < 60).map(d => ({ ...d, m: d.m.slice(), pm: d.m.slice() })), lights: [...G.lights, ...G.lightsX].map(l => ({ ...l, pos: [...l.pos], col: [...l.col] })), parts: G.fx.p.slice(-160).map(q => { const u = q.t / q.life; return { d: [...q.p, lerp(q.s0, q.s1, u), ...q.c, q.a * (1 - u * u), ...q.v, q.k] }; }), env: { ...G.envC }, cam: G.cine && G.cam.pos ? { pos: [...G.cam.pos], fwd: [...G.cam.fwd], fov: G.cam.fov } : null };
  }
  end(o = {}) {
    const C = this.cur; this.cur = null; if (!C) return; C.r = o.r; C.line = o.line || (C.scene && C.last) || ''; C.pick = o.pick; const L = C.L.filter(b => !b.dead); if (!L.length || (C.scene && L.length < 2)) return; C.L = this.choose(L, C); this.todo.push(C);
  }
  // Which of them make the page.
  choose(L, C) {
    const max = C.intro ? 1 : C.home ? 4 : C.side ? 4 : 6, act = b => ['act', 'low'].includes(KIND[b.k][1]), out = new Set(), kinds = {}; if (C.intro) return [L.sort((a, b) => b.s - a.s)[0]]; const place = L.find(b => b.k === 'place'); if (place) out.add(place); const ch = L.find(b => b.k === 'choice'), af = L.find(b => b.k === 'after'); if (ch) out.add(ch); else if (af) out.add(af);
    for (const b of L.filter(act).sort((a, b) => b.s - a.s)) { if (out.size >= max - 1) break; if ((kinds[b.k] = (kinds[b.k] || 0) + 1) > 2) continue; out.add(b); if ([...out].filter(act).length >= 3) break; } for (const b of L.filter(b => !out.has(b) && !act(b) && b.k !== 'wait').sort((a, b) => b.s + (b.text ? .8 - Math.abs(b.text.length - 70) / 120 : 0) - a.s - (a.text ? .8 - Math.abs(a.text.length - 70) / 120 : 0))) { if (out.size >= max) break; if (b.k === 'talk' && [...out].filter(x => x.k === 'talk').length >= (C.scene ? 4 : 2)) continue; out.add(b); } const R = [...out].sort((a, b) => a.i - b.i);
    // An answer goes in the same picture as the thing it answers.
    for (const b of R) if (b.k === 'talk') { const p = L.find(x => x.i === b.i + 1 && x.k === 'talk' && x.an !== b.an && !out.has(x)); if (p) { b.reply = p.text; b.ran = p.an; b.rvoice = p.voice; } } return R;
  }
  // ---- developing: stage it, light it, ink it ----
  *develop(D) {
    const G = this.G, T = this.todo.splice(0); void D; if (!T.length) return; const go = !G.nodraw && G.mesh; if (go) { G.hold = true; G.ui.inking?.(true); }
    for (const C of T) { const L = C.L, tp = C.intro ? TPL.strip : layout(L.map(b => KIND[b.k][1]), !!C.scene), pg = { t: C.t || '', d: C.d || '', cap: C.intro && !L[0].text ? C.cap || '' : C.intro ? '' : C.cap || '', line: C.line || '', r: C.r, y: Math.floor(C.y), side: C.side ? 1 : 0, home: C.home ? 1 : 0, intro: C.intro ? 1 : 0, tail: C.tail ? 1 : 0, scene: C.scene ? 1 : 0, tp: tp.id, P: [] };
      for (let i = 0; i < L.length; i++) { const b = L[i], cell = tp.cells[i] || tp.cells.at(-1), p = { k: b.k, an: b.an, bn: b.bn, text: b.text, voice: b.voice, reply: b.reply, ran: b.ran, rvoice: b.rvoice, did: b.did, sfx: b.sfx, note: b.note || '' }; if (go && b.sc && b.sc.w === G.world) { const id = `${this.book}/${this.n}/${Date.now().toString(36)}${i}`; const r = yield* this.shoot(b, cell.a, cell.w); if (r) { p.id = id; p.h = r.h; this.shelf.put(id, r.blob); } if (!C.intro && !C.side && (!this.cover || b.s + .2 > this.cover.s) && ['act', 'low', 'wide', 'two'].includes(KIND[b.k][1])) { b.cov = 1; const q = yield* this.shoot(b, .66, 1240, true); b.cov = 0; if (q) { const cid = `${this.book}/${this.n}/cover`; this.shelf.put(cid, q.blob); this.cover = { id: cid, s: b.s, h: q.h }; } } } b.sc = null; pg.P.push(p); }
      this.pages.push(pg); } const cur = G.save.bk?.cur; if (cur) { cur.pages = this.pages; cur.cover = this.cover; } if (go) { G.hold = false; G.ui.inking?.(false); G.r.reset = true; }
  }
  // Finds a camera for it. Every candidate is checked against the world, and against everybody's heads.
  camera(b, a, cover) {
    const G = this.G, S = b.sc, A = b.a, B = b.b && flat(b.b.pos, A.pos) < 7 ? b.b : null, kind = cover ? 'hero' : KIND[b.k][1]; if (kind === 'cine' && S.cam || S.cam && !cover && ['talk', 'close', 'two', 'wide'].includes(kind) && b.k !== 'choice') { const t = S.cam, tv = Math.tan(t.fov / 2); return { pos: t.pos, fwd: t.fwd, fov: 2 * Math.atan(a < 1.2 ? tv * .95 : a > 2 ? tv * .78 : tv * .9), up: [0, 1, 0] }; }
    const mid = B ? mul(add(A.head, B.head), .5) : A.head, f = [Math.sin(A.yaw), 0, Math.cos(A.yaw)], ab = B ? norm([B.pos[0] - A.pos[0], 0, B.pos[2] - A.pos[2]]) : f, base = Math.atan2(ab[0], ab[2]); let best = null, bs = -1e9; const see = (p, h) => { const v = sub(h, p), l = len(v); const r = G.phys.ray(p, mul(v, 1 / l), l - .25); return !r; };
    for (let i = 0; i < 46; i++) {
      let tgt, dist, el, az, fov, tilt = 0, off = [0, 0, 0]; const sd = i % 2 ? 1 : -1; const sep = B ? flat(A.pos, B.pos) : 0;
      if (kind === 'wide') { tgt = add(A.head, [0, -.1, 0]); dist = rnd(5, 11); el = rnd(.02, .5); az = base + Math.PI + sd * rnd(0, 1.3); fov = .8; }
      else if (kind === 'hero') { tgt = add(A.chest, [0, .1, 0]); dist = rnd(2.5, 3.6); el = rnd(-.2, .02); az = base + sd * rnd(.2, 1.2); fov = .74; tilt = sd * rnd(0, .1); }
      else if (kind === 'act') { tgt = add(mul(add(A.chest, B ? B.chest : A.chest), .5), [0, .1, 0]); dist = Math.max(2.5, sep * 1.25 + 1.4) * rnd(.92, 1.25) * (a < 1 ? 1.25 : 1); el = rnd(-.24, .3); az = base + sd * rnd(.75, 2.1); fov = .76; tilt = sd * rnd(.05, .17); }
      else if (kind === 'low') { tgt = add(A.chest, [0, .25, 0]); dist = rnd(2.6, 4); el = rnd(-.3, .05); az = base + sd * rnd(.15, .9); fov = .8; tilt = sd * rnd(0, .08); }
      else if (kind === 'talk') { tgt = add(A.head, [0, -.06, 0]); dist = rnd(1.5, 2.1) * (a < 1 ? 1.15 : 1); el = rnd(-.06, .12); az = base + sd * rnd(.25, .8); fov = .6; off = mul(cross(ab, [0, 1, 0]), sd * .16); }
      else if (kind === 'close') { tgt = add(A.head, [0, -.02, 0]); dist = rnd(1.05, 1.4); el = rnd(-.1, .1); az = A.yaw + sd * rnd(.1, .7); fov = .55; }
      else if (kind === 'two') { tgt = add(mid, [0, -.25, 0]); dist = Math.max(2.9, sep * 1.2 + 1.9) * rnd(.95, 1.3); el = rnd(0, .35); az = base + sd * rnd(.9, 2); fov = .7; }
      else { tgt = add(A.chest, [0, .2, 0]); dist = rnd(2.4, 3.6); el = rnd(-.05, .4); az = base + sd * rnd(.3, 1.5); fov = .72; }
      const dir = [Math.sin(az) * Math.cos(el), Math.sin(el), Math.cos(az) * Math.cos(el)], t = add(tgt, off); let p = mad(t, dir, dist); const hit = G.phys.ray(t, dir, dist + .3); let sc = 0; if (hit) { if (hit.t < dist * .62) continue; p = mad(t, dir, hit.t - .3); sc -= 1.5; } const g = G.phys.ground(p[0], p[1] + .2, p[2], 0, 40); if (g !== null && g !== undefined && isFinite(g) && p[1] < g + .22) { p = [p[0], g + .22, p[2]]; } if (!see(p, A.head)) continue; if (B && !see(p, B.head)) sc -= kind === 'act' || kind === 'two' ? 4 : 1;
      const fw = norm(sub(t, p)); // whose face is toward the lens
      const fa = -(f[0] * fw[0] + f[2] * fw[2]); sc += fa * (kind === 'talk' || kind === 'close' ? 3 : kind === 'wide' ? .2 : 1.4); if (B) { const bf = [Math.sin(B.yaw), 0, Math.cos(B.yaw)]; sc += -(bf[0] * fw[0] + bf[2] * fw[2]) * .7; } for (const h of S.heads) { const v = sub(h, p), l = len(v), z = v[0] * fw[0] + v[1] * fw[1] + v[2] * fw[2]; if (l < .9) sc -= 5; else if (z > 0 && z < len(sub(A.head, p)) - .5 && flat(h, A.head) > .3 && (!B || flat(h, B.head) > .3)) { const o = Math.sqrt(Math.max(0, l * l - z * z)) / z; if (o < .3) sc -= 2.5; } }
      const bk = G.phys.ray(add(t, mul(fw, .6)), fw, 30); sc += (bk ? Math.min(30, bk.t) : 26) / (kind === 'wide' ? 9 : 22); if (sc > bs) { bs = sc; best = { pos: p, fwd: fw, fov: fov * (a < .8 ? 1.25 : 1), up: norm(add([0, 1, 0], mul(norm(cross(fw, [0, 1, 0])), tilt))) }; }
    }
    return best || (S.cam && { ...S.cam, up: [0, 1, 0] }) || { pos: add(A.head, [Math.sin(A.yaw) * 2.4, .1, Math.cos(A.yaw) * 2.4]), fwd: norm([-Math.sin(A.yaw), -.05, -Math.cos(A.yaw)]), fov: .7, up: [0, 1, 0] };
  }
  *shoot(b, a, w, cover) { // a: shape of the panel, width over height
    const G = this.G, r = G.r, cv = r.canvas || document.getElementById('view'), S = b.sc, c = this.camera(b, a, cover); if (!c) return null; const Ac = cv.width / cv.height, tv = Math.tan(c.fov / 2), fov = a > Ac ? 2 * Math.atan(Math.min(1.5, tv * a / Ac)) : c.fov, cam = { pos: c.pos, fwd: c.fwd, up: c.up, fov, near: .06 }, e = S.env; const env = { ...e, dim: 0, dimSeed: 0, dimDouble: 0, rainT: G.rainT, rainHang: 0, wet: [e.wet[0], e.wet[1], e.wet[2], 0], fx: [0, 0, 0, 0], dof: [5, 0], motionBlur: 0, ink: Math.min(1.5, e.ink * 1.5 + .2), hatch: Math.min(.9, e.hatch * 1.4 + .12), red: 0 }, sc = { statics: [S.mesh], dynamics: S.dyn, chars: S.chars, lights: S.lights, particles: S.parts }; const dyn = r.dyn; r.dyn = Math.max(dyn, .8); r.reset = true; let n = 0, k = 0, out = null;
    try { for (; ;) { r.render(sc, cam, env, 1 / 30, G.time + n / 30); n++; if (r.gi.ready || n > 70) k++; if (k >= 7) { out = this.ink(cv, a, w, b, r); break; } yield 0; } } catch (x) { console.warn('comic', x); } r.dyn = dyn; r.reset = true; this.fr = (this.fr || 0) + n; this.sn = (this.sn || 0) + 1; if (!out) return null; let blob = null; yield out.blob.then(v => { blob = v; }); return blob && { blob, h: out.h };
  }
  // Ink and paper: flatter colour, harder darks, and dots where the middle tones were.
  ink(cv, a, w, b, r) {
    const Ac = cv.width / cv.height, sw = a > Ac ? cv.width : cv.height * a, sh = a > Ac ? cv.width / a : cv.height, sx = (cv.width - sw) / 2, sy = (cv.height - sh) / 2, W = Math.round(Math.min(w, 1100) * .74), H = Math.round(W / a), c = document.createElement('canvas'); c.width = W; c.height = H; const x = c.getContext('2d', { willReadFrequently: true }); x.imageSmoothingQuality = 'high'; x.drawImage(cv, sx, sy, sw, sh, 0, 0, W, H); const I = x.getImageData(0, 0, W, H), D = I.data; let m = 0, n = 0; for (let i = 0; i < D.length; i += 64) { m += D[i] * .3 + D[i + 1] * .59 + D[i + 2] * .11; n++; } m /= n * 255; const gain = clamp((b.cov ? .52 : .45) / Math.max(.06, m), .85, 1.9);
    for (let y = 0, i = 0; y < H; y++) for (let X = 0; X < W; X++, i += 4) { let R = Math.min(1, D[i] / 255 * gain), g = Math.min(1, D[i + 1] / 255 * gain), B = Math.min(1, D[i + 2] / 255 * gain); let l = R * .3 + g * .59 + B * .11; const s = l * l * (3 - 2 * l); let q = s * .55 + l * .45; const st = Math.floor(q * 6 + .5) / 6; q = q * .45 + st * .55; const u = (X + y) * .7071 / 4.6, v = (X - y) * .7071 / 4.6, dot = (Math.cos(u * 6.2832) + Math.cos(v * 6.2832)) * .25 + .5; if (q > .1 && q < .72) q *= 1 - .2 * clamp((dot - .3 - q * .55) * 5); if (q < .085) q *= .45; const k = l > .002 ? q / l : 0, sat = 1.16, lq = q; R = lq + (R * k - lq) * sat; g = lq + (g * k - lq) * sat; B = lq + (B * k - lq) * sat; D[i] = clamp(R * .955 + .012) * 255; D[i + 1] = clamp(g * .935 + .01) * 255; D[i + 2] = clamp(B * .875 + .018) * 255; }
    x.putImageData(I, 0, 0); const at = h => { const p = r.project(h); if (!p || p[2] <= 0) return null; const X = (p[0] * cv.width - sx) / sw, Y = (p[1] * cv.height - sy) / sh; return [+X.toFixed(3), +Y.toFixed(3)]; }, h = {}; if (b.a) h.a = at(b.a.head); if (b.b) h.b = at(b.b.head); h.o = b.sc.heads.map(at).filter(p => p && p[0] > 0 && p[0] < 1 && p[1] > 0 && p[1] < 1).slice(0, 6); const sz = b.a && at(add(b.a.head, [0, -.3, 0])); h.s = h.a && sz ? Math.min(.6, Math.abs(sz[1] - h.a[1])) : .1;
    return { h, blob: new Promise(ok => c.toBlob(q => ok(q), 'image/webp', .84)) };
  }
  // ---- the finished issue ----
  *bind(D, n, title, lines) {
    const G = this.G, S = G.save; this.cur = null; if (this.due) yield* this.develop(D); this.ensure(); const I = { n, t: title, y: Math.floor(S.h), h: S.h, pages: this.pages, cover: this.cover, lines, hook: null, at: Date.now() }; (S.bk.made ||= []).push([n, title, this.pages.length]); this.last = I; if (!G.replay && !G.trial) this.shelf.save(this.book, I); this.reset(); if (D.bot && !D.bot.hands) { yield .02; return; } G.control = false; G.input.unlock(); let d = false; if (G.reader) { G.reader.open(I, { end: () => d = true, btn: n < 100 ? 'Next issue' : 'Close the book' }); yield () => d; } else yield* D.page(`Issue ${n}`, title, lines, {});
  }
}
// A face that has stopped moving.
const still = f => { const g = Object.create(Object.getPrototypeOf(f)); Object.assign(g, f); for (const k of ['a', 'b', 'u0', 'u1', 'u2', 'eye', 'brow', 'lip', 'm', 'sac']) if (Array.isArray(f[k])) g[k] = [...f[k]]; g.say = null; return g; };
