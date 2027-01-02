// Keyboard + mouse, gamepad and touch, merged into one action state. Every key and button can be changed; the defaults are below.
import { tok, keyGlyph, padGlyph, touchGlyph, codeName, PADN } from './glyph.js';
export const KEYS = { up: ['KeyW', 'ArrowUp'], down: ['KeyS', 'ArrowDown'], left: ['KeyA', 'ArrowLeft'], right: ['KeyD', 'ArrowRight'], run: ['ShiftLeft', 'ShiftRight'], look: ['KeyX'], light: ['Mouse0', 'KeyJ'], heavy: ['KeyF', 'KeyK', 'Mouse3'], guard: ['Mouse2', 'KeyC'], dodge: ['Space'], grab: ['KeyV', 'Mouse4'], read: ['KeyQ'], lock: ['KeyT', 'Mouse1'], stance: ['KeyH'], aim: ['KeyR'], gadget: ['KeyG'], use: ['KeyE'], scan: ['KeyB'], fury: ['KeyZ'], ledger: ['KeyL', 'Tab'], bag: ['KeyI'], next: ['Enter'], pause: ['Escape', 'KeyP'] };
export const PADS = { light: [2], heavy: [3], guard: [4], dodge: [0], grab: [1], read: [5], lock: [11], aim: [6], stance: [10], run: [7], gadget: [13], use: [15], scan: [12], fury: [14], ledger: [8], bag: [], pause: [9] };
export const TITLES = { up: 'Forward', down: 'Back', left: 'Left', right: 'Right', run: 'Run', look: 'Walk slowly', light: 'Strike', heavy: 'Heavy strike', guard: 'Guard', dodge: 'Dodge', grab: 'Take hold', read: 'Slow time', lock: 'Keep eyes on one', stance: 'Change how he fights', aim: 'Aim, or throw a plate', gadget: 'Gadget', use: 'Use', scan: 'Ask SEXTON', fury: 'See red', ledger: 'Ledger', bag: 'His pockets', next: 'Next line', pause: 'Pause' };
const FIXED = new Set(['Escape', 'Enter']), copy = o => Object.fromEntries(Object.entries(o).map(([k, v]) => [k, [...v]]));
const TAGS = /^(BUTTON|INPUT|SELECT)$/, NAV = { Enter: 1, Space: 1, Tab: 1 };
// Round dead zone: nothing at rest, no jump at the edge, full travel before the rim.
const stick = (x, y, dz, pw) => { const l = Math.hypot(x, y); if (l < dz) return [0, 0]; const k = Math.min(1, (l - dz) / (.95 - dz)) ** pw / l; return [x * k, y * k]; };
export class Input {
  constructor(el) {
    Object.assign(this, { el, down: new Set(), hit: new Set(), held: new Map(), mx: 0, my: 0, lx: 0, ly: 0, move: [0, 0], device: matchMedia('(pointer:coarse)').matches ? 'touch' : 'key', sens: 1, padSens: 1, invert: false, runPress: false, running: false, rumbleOn: true, touch: { move: null, look: null }, locked: false, free: false, ever: false, enabled: true, useA: false, scene: false, sceneT: 0, prev: [], edge: [], lift: [], mouseT: -1e9, touchT: -1e9, wheel: 0, cap: null }); this.bind();
    addEventListener('keydown', e => {
      if (this.cap?.dev === 'key') { e.preventDefault(); e.stopImmediatePropagation(); if (!e.repeat) this.cap.fn(e.code); return; }
      const a = this.code[e.code]; if (!a || e.ctrlKey || e.metaKey || (e.altKey && !/^Alt/.test(e.code))) return; if (TAGS.test(e.target.tagName) && (NAV[e.code] || e.code.startsWith('Arrow'))) return; if (this.enabled) e.preventDefault(); this.device = 'key'; if (!e.repeat) this.start(e.code, a);
    }, true);
    addEventListener('keyup', e => this.stop(e.code)); addEventListener('blur', () => this.clear());
    addEventListener('mousedown', e => { if (this.cap?.dev !== 'key' || performance.now() - this.cap.t < 250) return; e.preventDefault(); e.stopImmediatePropagation(); this.cap.fn('Mouse' + e.button); }, true);
    el.addEventListener('mousedown', e => { if (performance.now() - this.touchT < 900) return; this.device = 'key'; if (!this.enabled) return; e.preventDefault(); if (!this.locked && !this.free) { this.lock(true); return; } const c = 'Mouse' + e.button, a = this.code[c]; if (a) this.start(c, a); });
    addEventListener('mouseup', e => { this.stop('Mouse' + e.button); if (e.button > 2 && this.enabled) e.preventDefault(); }); addEventListener('contextmenu', e => { if (this.enabled || this.cap) e.preventDefault(); });
    addEventListener('mousemove', e => { this.cx = e.clientX / innerWidth; if (!(this.locked || (this.free && this.enabled))) return; if (Math.abs(e.movementX) > 400 || Math.abs(e.movementY) > 400) return; this.mx += e.movementX; this.my += e.movementY; if (Math.abs(e.movementX) + Math.abs(e.movementY) > 1) { this.mouseT = performance.now(); if (this.device === 'pad') this.device = 'key'; } });
    document.addEventListener('pointerlockchange', () => { const was = this.locked; this.locked = document.pointerLockElement === el; if (this.locked) { this.ever = true; this.free = false; el.style.cursor = ''; } if (was && !this.locked && this.enabled) this.onUnlock?.(); });
    el.addEventListener('wheel', e => { this.wheel = Math.sign(e.deltaY); }, { passive: true });
    el.addEventListener('touchstart', e => { this.device = 'touch'; this.touchT = performance.now(); for (const t of e.changedTouches) { const k = t.clientX < innerWidth * .42 ? 'move' : 'look'; if (!this.touch[k]) this.touch[k] = { id: t.identifier, x0: t.clientX, y0: t.clientY, x: t.clientX, y: t.clientY }; } e.preventDefault(); }, { passive: false });
    el.addEventListener('touchmove', e => { for (const t of e.changedTouches) for (const k of ['move', 'look']) { const q = this.touch[k]; if (q?.id !== t.identifier) continue; if (k === 'look') this.drag(t.clientX - q.x, t.clientY - q.y); q.x = t.clientX; q.y = t.clientY; if (k === 'move') { const dx = q.x - q.x0, dy = q.y - q.y0, l = Math.hypot(dx, dy), R = 82; if (l > R) { q.x0 += dx * (1 - R / l); q.y0 += dy * (1 - R / l); } } } e.preventDefault(); }, { passive: false });
    for (const ev of ['touchend', 'touchcancel']) el.addEventListener(ev, e => { this.touchT = performance.now(); for (const t of e.changedTouches) for (const k of ['move', 'look']) if (this.touch[k]?.id === t.identifier) this.touch[k] = null; });
  }
  // ---- bindings ----
  bind(saved) { this.keys = { ...copy(KEYS), ...copy(saved?.keys || {}) }; this.pads = { ...copy(PADS), ...copy(saved?.pads || {}) }; this.index(); }
  index() { this.code = {}; for (const [a, L] of Object.entries(this.keys)) for (const c of L) this.code[c] = a; this.btn = {}; for (const [a, L] of Object.entries(this.pads)) for (const i of L) this.btn[i] = a; }
  // Gives an action a new key or button and takes it away from whatever had it. Returns the action that lost its last one, if any.
  rebind(dev, a, c) { const M = dev === 'pad' ? this.pads : this.keys; if (dev === 'key' && FIXED.has(c)) return false; let lost = null; for (const k in M) if (k !== a && M[k].includes(c)) { M[k] = M[k].filter(x => x !== c); if (!M[k].length) lost = k; } const keep = dev === 'key' ? M[a].filter(x => FIXED.has(x) || (x.startsWith('Arrow') && x !== c)) : []; M[a] = [c, ...keep]; this.index(); return lost; }
  saved() { const d = (M, D) => Object.fromEntries(Object.entries(M).filter(([k, v]) => String(v) !== String(D[k]))); return { keys: d(this.keys, KEYS), pads: d(this.pads, PADS) }; }
  capture(dev, fn) { this.cap = { dev, t: performance.now(), fn: c => { this.cap = null; fn(c); } }; }
  // ---- mouse ----
  lock(click) {
    if (this.device !== 'key' || !this.enabled || this.free || this.locked) return; const no = () => { if (click && !this.ever) { this.free = true; this.el.style.cursor = 'none'; } }; // a browser that will not hand the mouse over still gets a camera: it turns with the pointer, and keeps turning at the edges
    try { if (!this.el.requestPointerLock) return no(); const p = this.el.requestPointerLock(); if (p?.catch) p.catch(no); else document.addEventListener('pointerlockerror', no, { once: true }); } catch { no(); }
  }
  unlock() { if (document.pointerLockElement) document.exitPointerLock(); }
  drag(dx, dy) { this.mx += dx * 1.9; this.my += dy * 1.9; this.mouseT = performance.now(); }
  // ---- presses ----
  clear() { this.down.clear(); this.held.clear(); this.running = false; }
  start(src, a) { if (a === 'dodge' && this.useA && typeof src === 'number') a = 'use'; this.held.set(src, a); this.press(a); if (this.scene && this.sceneT > .35 && ['dodge', 'use', 'light'].includes(a)) this.hit.add('next'); }
  stop(src) { const a = this.held.get(src); if (a === undefined) return; this.held.delete(src); if (![...this.held.values()].includes(a)) this.down.delete(a); }
  press(a) { if (a === 'run' && this.runPress) this.running = !this.running; this.down.add(a); this.hit.add(a); }
  release(a) { this.down.delete(a); }
  // ---- gamepad ----
  // Once a frame, whatever is on screen: which buttons changed.
  scan() {
    const p = this.pad = [...(navigator.getGamepads?.() || [])].find(p => p?.connected && p.buttons.length > 9) || null; this.edge = []; this.lift = []; if (!p) { if (this.device === 'pad') { this.device = 'key'; this.clear(); this.onPadLost?.(); } this.prev = []; return; }
    p.buttons.forEach((b, i) => { const on = b.pressed || b.value > .45; if (on && !this.prev[i]) { this.edge.push(i); this.device = 'pad'; } else if (!on && this.prev[i]) this.lift.push(i); this.prev[i] = on; }); if (this.cap?.dev === 'pad' && this.edge.length) { const i = this.edge[0]; this.edge = []; this.cap.fn(i); }
  }
  // For menus: what a pad is asking for, with a held direction repeating.
  nav(dt) {
    const o = [], p = this.pad; if (!p) return o; const M = { 0: 'ok', 1: 'back', 4: 'tabL', 5: 'tabR', 9: 'start' }; for (const i of this.edge) if (M[i]) o.push(M[i]); const [x, y] = stick(p.axes[0], p.axes[1], .5, 1), d = p.buttons[12]?.pressed || y < -.3 ? 'up' : p.buttons[13]?.pressed || y > .3 ? 'down' : p.buttons[14]?.pressed || x < -.3 ? 'left' : p.buttons[15]?.pressed || x > .3 ? 'right' : '';
    if (d) this.device = 'pad'; if (d !== this.nd) { this.nd = d; this.nt = .38; if (d) o.push(d); } else if (d && (this.nt -= dt) < 0) { this.nt = .11; o.push(d); } for (const i of this.edge) this.held.delete(i); this.edge = []; return o;
  }
  poll(dt) {
    this.sceneT = this.scene ? this.sceneT + dt : 0; let x = (this.down.has('right') ? 1 : 0) - (this.down.has('left') ? 1 : 0), y = (this.down.has('up') ? 1 : 0) - (this.down.has('down') ? 1 : 0); this.full = false; const m = this.touch.move;
    if (m) { const dx = (m.x - m.x0) / 56, dy = (m.y - m.y0) / 56, l = Math.hypot(dx, dy), k = l < .14 ? 0 : Math.min(1, (l - .14) / .8) / l; x = dx * k; y = -dy * k; this.full = l > 1.22; }
    const p = this.pad; if (p) {
      const [ax, ay] = stick(p.axes[0], p.axes[1], .15, 1.15), [lx, ly] = stick(p.axes[2], p.axes[3], .12, 1.9), l = Math.hypot(lx, ly); if (ax || ay) { x = ax; y = -ay; this.device = 'pad'; } if (l) { this.device = 'pad'; this.mouseT = performance.now(); } this.ramp = l > .9 ? Math.min(1, (this.ramp || 0) + dt * 2.2) : 0; const k = (1 + .55 * this.ramp) * this.padSens * dt; this.lx += lx * 2.7 * k; this.ly += ly * 1.75 * k;
      for (const i of this.edge) if (this.btn[i]) { this.start(i, this.btn[i]); if (i === 0) this.hit.add('next'); } for (const i of this.lift) this.stop(i);
    }
    if (this.free && this.enabled && !m && this.device === 'key' && this.cx !== undefined) { const e = this.cx < .03 ? -1 : this.cx > .97 ? 1 : 0; this.lx += e * 1.9 * dt; }
    const l = Math.hypot(x, y); this.move = l > 1 ? [x / l, y / l] : [x, y]; if (l < .1) { if ((this.stillT = (this.stillT || 0) + dt) > .25) this.running = false; } else this.stillT = 0;
  }
  look() { const s = this.invert ? -1 : 1, r = [this.mx * .0023 * this.sens + this.lx, (this.my * .0021 * this.sens + this.ly) * s]; this.mx = this.my = this.lx = this.ly = 0; return r; }
  get idleLook() { return (performance.now() - this.mouseT) / 1000; }
  take(a) { const h = this.hit.has(a); this.hit.delete(a); return h; }
  is(a) { return a === 'run' ? this.full || (this.runPress ? this.running : this.down.has('run')) : this.down.has(a); }
  end() { this.hit.clear(); this.wheel = 0; }
  rumble(strong, weak, ms) { if (!this.rumbleOn) return; try { if (this.device === 'pad') this.pad?.vibrationActuator?.playEffect?.('dual-rumble', { duration: ms, strongMagnitude: Math.min(1, strong), weakMagnitude: Math.min(1, weak) })?.catch?.(() => { }); else if (this.device === 'touch') navigator.vibrate?.(Math.min(40, ms * .35)); } catch { } }
  // ---- what to call things ----
  label(a) { return tok(a); }
  first(a) { if (this.device === 'pad') return (a === 'use' && this.useA) || a === 'next' ? 0 : this.pads[a]?.[0]; return this.keys[a]?.[0]; }
  glyph(a) { if (this.device === 'touch') return touchGlyph(a); const c = this.first(a); return c === undefined ? '<kbd class="gl w">Not set</kbd>' : this.device === 'pad' ? padGlyph(c) : keyGlyph(c); }
  name(a) { if (this.device === 'touch') return TITLES[a]; const c = this.first(a); return c === undefined ? 'Not set' : this.device === 'pad' ? PADN[c] : codeName(c); }
}
