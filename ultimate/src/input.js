// Keyboard + mouse, gamepad and touch folded into one state object.
const KEY = { KeyW: 'up', ArrowUp: 'up', KeyS: 'down', ArrowDown: 'down', KeyA: 'left', ArrowLeft: 'left', KeyD: 'right', ArrowRight: 'right', ShiftLeft: 'sprint', ShiftRight: 'sprint' };
const PRESS = { Space: 'bid', KeyE: 'switch', Tab: 'switch', KeyQ: 'fake', Escape: 'pause', KeyP: 'pause', Enter: 'skip', KeyC: 'camera' };
export class Input {
  constructor(el) {
    this.el = el; this.k = {}; this.mx = 0; this.my = 0; this.sprint = false; this.ptr = { x: innerWidth / 2, y: innerHeight * .4 }; this.aimSrc = 'mouse'; this.down = false; this.hammer = false; this.downAt = 0; this.events = []; this.device = matchMedia('(pointer: coarse)').matches ? 'touch' : 'mouse'; this.stick = { id: null, x: 0, y: 0, ox: 0, oy: 0 }; this.aimId = null; this.pad = { x: 0, y: 0, prev: [] }; this.enabled = false; this.hammerMode = false; this.onDevice = () => {};
    addEventListener('keydown', e => { if (e.code in KEY) { this.k[KEY[e.code]] = true; if (this.enabled) e.preventDefault(); } if (e.code in PRESS && !e.repeat) { this.push(PRESS[e.code]); if (this.enabled) e.preventDefault(); } if (this.enabled) this.setDevice('mouse'); });
    addEventListener('keyup', e => { if (e.code in KEY) this.k[KEY[e.code]] = false; }); addEventListener('blur', () => { this.k = {}; if (this.down) { this.down = false; this.push('cancel'); } });
    el.addEventListener('contextmenu', e => e.preventDefault());
    el.addEventListener('pointermove', e => { if (e.pointerType !== 'touch') { this.ptr.x = e.clientX; this.ptr.y = e.clientY; if (this.enabled) this.setDevice('mouse'); this.aimSrc = 'mouse'; } else this.touchMove(e); });
    el.addEventListener('pointerdown', e => { this.push('any'); if (e.pointerType === 'touch') return this.touchDown(e); this.ptr.x = e.clientX; this.ptr.y = e.clientY; if (e.button === 0 || e.button === 2) { if (this.down) { this.down = false; this.push('cancel'); return; } this.down = true; this.btn = e.button; this.hammer = e.button === 2; this.downAt = performance.now(); this.push('press'); } });
    addEventListener('pointerup', e => { if (e.pointerType === 'touch') return this.touchUp(e); if (this.down && e.button === this.btn) { this.down = false; this.push('release'); } }); addEventListener('pointercancel', e => { if (e.pointerType === 'touch') this.touchUp(e, true); });
  }
  setDevice(d) { if (d !== this.device) { this.device = d; this.onDevice(d); } }
  push(e) { this.events.push(e); }
  touchDown(e) { this.setDevice('touch'); if (e.clientX < innerWidth * .42 && e.clientY > innerHeight * .45 && this.stick.id === null) { Object.assign(this.stick, { id: e.pointerId, ox: e.clientX, oy: e.clientY, x: 0, y: 0 }); return; } if (this.aimId === null) { this.aimId = e.pointerId; this.aimSrc = 'touch'; this.t0 = { x: e.clientX, y: e.clientY }; this.ptr.x = e.clientX; this.ptr.y = e.clientY; this.drag = false; this.down = true; this.hammer = this.hammerMode; this.downAt = performance.now(); this.push('press'); } }
  touchMove(e) { const s = this.stick; if (e.pointerId === s.id) { let x = (e.clientX - s.ox) / 52, y = (e.clientY - s.oy) / 52; const l = Math.hypot(x, y); if (l > 1) { x /= l; y /= l; } s.x = x; s.y = y; } else if (e.pointerId === this.aimId) { if (Math.hypot(e.clientX - this.t0.x, e.clientY - this.t0.y) > 14) this.drag = true; this.ptr.x = e.clientX; this.ptr.y = e.clientY - (this.drag ? 56 : 0); } }
  touchUp(e, cancel) { const s = this.stick; if (e.pointerId === s.id) { s.id = null; s.x = s.y = 0; } else if (e.pointerId === this.aimId) { this.aimId = null; this.down = false; this.push(cancel ? 'cancel' : 'release'); } }
  /** Poll once per frame. */
  poll() {
    const k = this.k; let x = (k.right ? 1 : 0) - (k.left ? 1 : 0), y = (k.up ? 1 : 0) - (k.down ? 1 : 0); this.sprint = !!k.sprint; const s = this.stick; if (s.id !== null) { x = s.x; y = -s.y; this.sprint = Math.hypot(x, y) > .8; }
    const g = navigator.getGamepads ? [...navigator.getGamepads()].find(p => p && p.connected && p.mapping === 'standard') : null; this.pad.x = this.pad.y = 0;
    if (g) { const dz = v => Math.abs(v) < .16 ? 0 : (v - Math.sign(v) * .16) / .84, a = g.axes, b = g.buttons.map(q => q.pressed), p = this.pad.prev; const lx = dz(a[0]), ly = dz(a[1]); this.pad.x = dz(a[2]); this.pad.y = -dz(a[3]); if (lx || ly) { x = lx; y = -ly; } if (b.some(Boolean) || lx || ly || this.pad.x || this.pad.y) { this.setDevice('pad'); if (this.pad.x || this.pad.y) this.aimSrc = 'pad'; }
      if (b[7] || b[5]) this.sprint = true; const hit = i => b[i] && !p[i], up = i => !b[i] && p[i]; for (const [i, h] of [[0, false], [2, true]]) { if (hit(i)) { this.aimSrc = 'pad'; this.down = true; this.hammer = h; this.downAt = performance.now(); this.push('press'); this.push('any'); } if (up(i) && this.down) { this.down = false; this.push('release'); } } if (hit(1)) this.push('bid'); if (hit(3)) this.push('switch'); if (hit(4)) this.push('fake'); if (hit(9)) this.push('pause'); if (hit(8)) this.push('camera'); this.pad.prev = b; }
    const l = Math.hypot(x, y); if (l > 1) { x /= l; y /= l; } this.mx = x; this.my = y; const ev = this.events; this.events = []; return ev;
  }
}
