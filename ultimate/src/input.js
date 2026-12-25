// Keyboard + mouse, gamepad and touch folded into one state object.
const KEY = { KeyW: 'up', ArrowUp: 'up', KeyS: 'down', ArrowDown: 'down', KeyA: 'left', ArrowLeft: 'left', KeyD: 'right', ArrowRight: 'right', ShiftLeft: 'sprint', ShiftRight: 'sprint', Space: 'guard' };
const PRESS = { Space: 'bid', KeyE: 'switch', Tab: 'switch', KeyQ: 'fake', Escape: 'pause', KeyP: 'pause', Enter: 'skip', KeyC: 'camera', Digit1: 'n1', Digit2: 'n2', Digit3: 'n3', Digit4: 'n4', Digit5: 'n5' };
// Second player on the same keyboard, used only in two-player matches without a spare gamepad.
const KEY2 = { ArrowUp: 'up', ArrowDown: 'down', ArrowLeft: 'left', ArrowRight: 'right', ShiftRight: 'sprint', Period: 'guard' }, PRESS2 = { Enter: 'pass', NumpadEnter: 'pass', Period: 'bid', Comma: 'switch', Slash: 'fake' };
const dz = v => Math.abs(v) < .16 ? 0 : (v - Math.sign(v) * .16) / .84;
/** What a gamepad says this frame, written onto a hand (player one or player two). */
function readPad(g, o, push) {
  const a = g.axes, b = g.buttons.map(q => q.pressed), p = o.pad.prev, lx = dz(a[0]), ly = dz(a[1]); o.pad.x = dz(a[2]); o.pad.y = -dz(a[3]); if (lx || ly) { o.mx = lx; o.my = -ly; } if (b[7] || b[5]) o.sprint = true; if (b[1]) o.guard = true;
  const live = b.some(Boolean) || lx || ly || o.pad.x || o.pad.y, hit = i => b[i] && !p[i]; if (o.pad.x || o.pad.y) o.aimSrc = 'pad';
  for (const [i, h] of [[0, false], [2, true]]) { if (hit(i)) { o.aimSrc = 'pad'; o.down = true; o.hammer = h; push('press'); push('any'); push('n1'); } if (!b[i] && p[i] && o.down) { o.down = false; push('release'); } }
  if (hit(1)) { push('bid'); push('n2'); } if (hit(3)) push('switch'); if (hit(4)) push('fake'); if (hit(9)) push('pause'); if (hit(8)) push('camera'); if (hit(14)) push('prev'); if (hit(15)) push('next'); o.pad.prev = b; return live;
}
class Hand {
  constructor() { this.k = {}; this.ev = []; this.pad = { x: 0, y: 0, prev: [] }; this.mx = this.my = 0; this.sprint = this.down = this.hammer = this.guard = false; this.aimSrc = 'dir'; this.device = 'keys'; }
  poll(g) { const k = this.k; this.mx = (k.right ? 1 : 0) - (k.left ? 1 : 0); this.my = (k.up ? 1 : 0) - (k.down ? 1 : 0); this.sprint = !!k.sprint; this.guard = !!k.guard; this.pad.x = this.pad.y = 0; if (g) { if (readPad(g, this, e => this.ev.push(e))) this.device = 'pad'; } else { this.device = 'keys'; this.aimSrc = 'dir'; } const l = Math.hypot(this.mx, this.my); if (l > 1) { this.mx /= l; this.my /= l; } const ev = this.ev; this.ev = []; return ev; }
}
export class Input {
  constructor(el) {
    this.el = el; this.k = {}; this.mx = 0; this.my = 0; this.sprint = false; this.ptr = { x: innerWidth / 2, y: innerHeight * .4 }; this.aimSrc = 'mouse'; this.down = false; this.hammer = false; this.downAt = 0; this.events = []; this.device = matchMedia('(pointer: coarse)').matches ? 'touch' : 'mouse'; this.stick = { id: null, x: 0, y: 0, ox: 0, oy: 0 }; this.aimId = null; this.pad = { x: 0, y: 0, prev: [] }; this.enabled = false; this.hammerMode = false; this.guard = this.touchGuard = false; this.p2 = new Hand(); this.split = false; this.wide = false; this.trail = []; this.flick = null; this.onDevice = () => {};
    addEventListener('keydown', e => { if (this.split && this.enabled && (e.code in KEY2 || e.code in PRESS2)) { e.preventDefault(); if (e.code in KEY2) this.p2.k[KEY2[e.code]] = true; if (e.code in PRESS2 && !e.repeat) this.p2.ev.push(PRESS2[e.code], 'any'); return; } if (e.code in KEY) { this.k[KEY[e.code]] = true; if (this.enabled) e.preventDefault(); } if (e.code in PRESS && !e.repeat) { this.push(PRESS[e.code]); if (this.enabled) e.preventDefault(); } if (this.enabled) this.setDevice('mouse'); });
    addEventListener('keyup', e => { if (e.code in KEY2) this.p2.k[KEY2[e.code]] = false; if (e.code in KEY) this.k[KEY[e.code]] = false; }); addEventListener('blur', () => { this.k = {}; this.p2.k = {}; this.touchGuard = false; if (this.down) { this.down = false; this.push('cancel'); } });
    el.addEventListener('contextmenu', e => e.preventDefault());
    el.addEventListener('pointermove', e => { if (e.pointerType !== 'touch') { this.ptr.x = e.clientX; this.ptr.y = e.clientY; if (this.enabled) this.setDevice('mouse'); this.aimSrc = 'mouse'; } else this.touchMove(e); });
    el.addEventListener('pointerdown', e => { this.push('any'); if (e.pointerType === 'touch') return this.touchDown(e); this.ptr.x = e.clientX; this.ptr.y = e.clientY; if (e.button === 0 || e.button === 2) { if (this.down) { this.down = false; this.push('cancel'); return; } this.down = true; this.btn = e.button; this.hammer = e.button === 2; this.downAt = performance.now(); this.push('press'); } });
    addEventListener('pointerup', e => { if (e.pointerType === 'touch') return this.touchUp(e); if (this.down && e.button === this.btn) { this.down = false; this.push('release'); } }); addEventListener('pointercancel', e => { if (e.pointerType === 'touch') this.touchUp(e, true); });
  }
  setDevice(d) { if (d !== this.device) { this.device = d; this.onDevice(d); } }
  push(e) { this.events.push(e); }
  touchDown(e) { this.setDevice('touch'); if (!this.wide && e.clientX < innerWidth * .42 && e.clientY > innerHeight * .45 && this.stick.id === null) { Object.assign(this.stick, { at: performance.now(), far: 0, id: e.pointerId, ox: e.clientX, oy: e.clientY, x: 0, y: 0 }); return; } if (this.aimId === null) { this.aimId = e.pointerId; this.aimSrc = 'touch'; this.t0 = this.raw = { x: e.clientX, y: e.clientY }; this.ptr.x = e.clientX; this.ptr.y = e.clientY; this.drag = false; this.trail = [[e.clientX, e.clientY]]; this.down = true; this.hammer = this.hammerMode; this.downAt = performance.now(); this.push('press'); } }
  touchMove(e) { const s = this.stick; if (e.pointerId === s.id) { let x = (e.clientX - s.ox) / 52, y = (e.clientY - s.oy) / 52; const l = Math.hypot(x, y); if (l > 1) { x /= l; y /= l; } s.x = x; s.y = y; s.far = Math.max(s.far, l); } else if (e.pointerId === this.aimId) { if (this.trail.length < 90) this.trail.push([e.clientX, e.clientY]); if (Math.hypot(e.clientX - this.t0.x, e.clientY - this.t0.y) > 14) this.drag = true; this.raw = { x: e.clientX, y: e.clientY }; this.ptr.x = e.clientX; this.ptr.y = e.clientY - (this.drag ? 56 : 0); } }
  touchUp(e, cancel) { const s = this.stick; if (e.pointerId === s.id) { s.id = null; s.x = s.y = 0; if (!cancel && s.far < .2 && performance.now() - s.at < 260 && this.aimId === null) { this.aimSrc = 'touch'; this.ptr.x = e.clientX; this.ptr.y = e.clientY; this.hammer = this.hammerMode; this.push('tap'); } } else if (e.pointerId === this.aimId) { this.aimId = null; this.down = false; this.flick = cancel ? null : this.swipe(e.clientX, e.clientY); this.push(cancel ? 'cancel' : this.flick ? 'flick' : 'release'); } }
  /** A short, quick stroke is a throw: direction, speed and bow all count. */
  swipe(x, y) {
    const [x0, y0] = this.trail[0] || [x, y], dx = x - x0, dy = y - y0, len = Math.hypot(dx, dy), ms = performance.now() - this.downAt; if (ms > 430 || len < 46) return null;
    let bow = 0; for (const [a, b] of this.trail) { const q = ((a - x0) * -dy + (b - y0) * dx) / len; if (Math.abs(q) > Math.abs(bow)) bow = q; } return { dx: dx / len, dy: dy / len, speed: len / Math.max(40, ms) * 390 / Math.min(innerWidth, innerHeight), curve: bow / len };
  }
  /** Poll once per frame. */
  poll() {
    const k = this.k; let x = (k.right ? 1 : 0) - (k.left ? 1 : 0), y = (k.up ? 1 : 0) - (k.down ? 1 : 0); this.sprint = !!k.sprint; this.guard = !!k.guard || this.touchGuard; const s = this.stick; if (s.id !== null) { x = s.x; y = -s.y; this.sprint = Math.hypot(x, y) > .8; }
    const pads = navigator.getGamepads ? [...navigator.getGamepads()].filter(p => p && p.connected && p.mapping === 'standard') : [], g = this.split && pads.length < 2 ? null : pads[0]; this.pads = pads; this.pad.x = this.pad.y = 0; this.mx = x; this.my = y;
    if (g && readPad(g, this, e => this.push(e))) this.setDevice('pad'); x = this.mx; y = this.my; this.ev2 = this.split ? this.p2.poll(pads[pads.length < 2 ? 0 : 1]) : null;
    const l = Math.hypot(x, y); if (l > 1) { x /= l; y /= l; } this.mx = x; this.my = y; const ev = this.events; this.events = []; return ev;
  }
}
