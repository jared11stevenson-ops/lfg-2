// Keyboard + mouse, gamepad and touch, merged into one action state.
const KEYS = { KeyW: 'up', ArrowUp: 'up', KeyS: 'down', ArrowDown: 'down', KeyA: 'left', ArrowLeft: 'left', KeyD: 'right', ArrowRight: 'right', ShiftLeft: 'run', ShiftRight: 'run', Space: 'dodge', KeyJ: 'light', KeyK: 'heavy', KeyE: 'use', KeyF: 'grab', KeyQ: 'read', KeyR: 'aim', Enter: 'next', KeyL: 'ledger', Tab: 'ledger', Escape: 'pause', KeyP: 'pause', KeyC: 'guard', KeyV: 'guard', KeyT: 'lock', KeyX: 'look', KeyG: 'gadget', KeyB: 'scan' };
const PAD = ['dodge', 'grab', 'light', 'heavy', 'guard', 'use', 'aim', 'run', 'ledger', 'pause', 'look', 'lock', 'scan', 'gadget'];
export class Input {
  constructor(el) {
    this.el = el; this.down = new Set(); this.hit = new Set(); this.mx = this.my = 0; this.move = [0, 0]; this.device = matchMedia('(pointer:coarse)').matches ? 'touch' : 'key'; this.sens = 1; this.invert = false; this.touch = { move: null, look: null }; this.locked = false; this.enabled = true; this.padPrev = [];
    addEventListener('keydown', e => { const a = KEYS[e.code]; if (!a || e.ctrlKey || e.metaKey || e.altKey) return; if (/^(BUTTON|INPUT|SELECT)$/.test(e.target.tagName) && (e.code === 'Enter' || e.code === 'Space' || e.code.startsWith('Arrow') || e.code === 'Tab')) return; if (this.enabled) e.preventDefault(); this.device = 'key'; if (!e.repeat) this.press(a); });
    addEventListener('keyup', e => { const a = KEYS[e.code]; if (a) this.down.delete(a); }); addEventListener('blur', () => this.down.clear());
    el.addEventListener('mousedown', e => { if (this.device === 'touch') return; this.device = 'key'; if (!this.enabled) return; if (!this.locked) { this.lock(); return; } this.press(e.button === 0 ? 'light' : e.button === 2 ? 'guard' : 'lock'); }); addEventListener('mouseup', e => this.down.delete(e.button === 0 ? 'light' : e.button === 2 ? 'guard' : 'lock')); el.addEventListener('contextmenu', e => e.preventDefault());
    addEventListener('mousemove', e => { if (this.locked) { this.mx += e.movementX; this.my += e.movementY; } }); document.addEventListener('pointerlockchange', () => { const was = this.locked; this.locked = document.pointerLockElement === el; if (was && !this.locked && this.enabled) this.onUnlock?.(); });
    el.addEventListener('wheel', e => { this.wheel = Math.sign(e.deltaY); }, { passive: true });
    el.addEventListener('touchstart', e => { this.device = 'touch'; for (const t of e.changedTouches) { const k = t.clientX < innerWidth * .42 ? 'move' : 'look'; if (!this.touch[k]) this.touch[k] = { id: t.identifier, x0: t.clientX, y0: t.clientY, x: t.clientX, y: t.clientY }; } e.preventDefault(); }, { passive: false });
    el.addEventListener('touchmove', e => { for (const t of e.changedTouches) for (const k of ['move', 'look']) { const q = this.touch[k]; if (q?.id === t.identifier) { if (k === 'look') { this.mx += (t.clientX - q.x) * 1.9; this.my += (t.clientY - q.y) * 1.9; } q.x = t.clientX; q.y = t.clientY; } } e.preventDefault(); }, { passive: false }); for (const ev of ['touchend', 'touchcancel']) el.addEventListener(ev, e => { for (const t of e.changedTouches) for (const k of ['move', 'look']) if (this.touch[k]?.id === t.identifier) this.touch[k] = null; });
  }
  lock() { if (this.device === 'key' && this.enabled) try { this.el.requestPointerLock?.()?.catch?.(() => { }); } catch { } }
  unlock() { if (document.pointerLockElement) document.exitPointerLock(); }
  press(a) { this.down.add(a); this.hit.add(a); }
  release(a) { this.down.delete(a); }
  poll(dt) {
    let x = (this.down.has('right') ? 1 : 0) - (this.down.has('left') ? 1 : 0), y = (this.down.has('up') ? 1 : 0) - (this.down.has('down') ? 1 : 0); const m = this.touch.move; if (m) { const dx = (m.x - m.x0) / 58, dy = (m.y - m.y0) / 58, l = Math.hypot(dx, dy); x = dx / Math.max(1, l); y = -dy / Math.max(1, l); this.autoRun = l > 1.15; } else this.autoRun = false;
    const p = [...(navigator.getGamepads?.() || [])].find(Boolean); if (p) { const dz = v => Math.abs(v) < .16 ? 0 : v; const ax = dz(p.axes[0]), ay = dz(p.axes[1]); if (ax || ay) { x = ax; y = -ay; this.device = 'pad'; } this.mx += dz(p.axes[2]) * 950 * dt; this.my += dz(p.axes[3]) * 700 * dt; p.buttons.forEach((b, i) => { const a = PAD[i]; if (!a) return; if (b.pressed && !this.padPrev[i]) { this.press(a); if (a === 'dodge') this.hit.add('next'); if (a === 'use') this.press('read'); this.device = 'pad'; } if (!b.pressed && this.padPrev[i]) { this.down.delete(a); if (a === 'use') this.down.delete('read'); } this.padPrev[i] = b.pressed; }); }
    const l = Math.hypot(x, y); this.move = l > 1 ? [x / l, y / l] : [x, y];
  }
  look() { const r = [this.mx * .0023 * this.sens, this.my * .0021 * this.sens * (this.invert ? -1 : 1)]; this.mx = this.my = 0; return r; }
  take(a) { const h = this.hit.has(a); this.hit.delete(a); return h; }
  is(a) { return this.down.has(a) || (a === 'run' && this.autoRun); }
  end() { this.hit.clear(); }
  label(a) { const K = { use: 'E', grab: 'F', light: 'LMB / J', heavy: 'K', dodge: 'SPACE', read: 'Q', aim: 'R', guard: 'RMB / C', lock: 'T / MMB', run: 'SHIFT', next: 'ENTER', ledger: 'L', scan: 'B', gadget: 'G' }, P = { use: 'RB', grab: 'B', light: 'X', heavy: 'Y', dodge: 'A', read: 'RB', aim: 'LT', guard: 'LB', lock: 'R3', run: 'RT', next: 'A', ledger: 'VIEW', scan: 'D-PAD UP', gadget: 'D-PAD DOWN' }, T = { use: 'HAND', grab: 'GRAB', light: 'HIT', heavy: 'HEAVY', dodge: 'DODGE', read: 'READ', aim: 'THROW', guard: 'GUARD', lock: 'LOCK', run: 'PUSH FAR', next: 'TAP', ledger: 'LEDGER', scan: 'SCAN', gadget: 'GADGET' }; return (this.device === 'pad' ? P : this.device === 'touch' ? T : K)[a] || a; }
}
