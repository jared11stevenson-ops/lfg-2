// Keyboard + mouse, gamepad and touch, folded into one action map.
import { clamp } from './core.js';
const KEY = { KeyW: 'up', ArrowUp: 'up', KeyS: 'dn', ArrowDown: 'dn', KeyA: 'lf', ArrowLeft: 'lf', KeyD: 'rt', ArrowRight: 'rt', ShiftLeft: 'sprint', ShiftRight: 'sprint', Space: 'dodge', KeyE: 'use', Enter: 'use', KeyF: 'heavy', KeyQ: 'lock', Tab: 'lock', KeyH: 'heal', KeyR: 'heal', KeyC: 'crouch', ControlLeft: 'crouch', Escape: 'pause', KeyP: 'pause', KeyJ: 'light', KeyK: 'block' };
export class Input {
  constructor(el) {
    this.h = {}; this.p = {}; this.look = { x: 0, y: 0 }; this.mv = { x: 0, y: 0 }; this.sens = 1; this.inv = 1; this.locked = false; this.free = false; this.el = el; this.active = false; this.touch = matchMedia('(pointer:coarse)').matches && !matchMedia('(any-pointer:fine)').matches; this.pad = false; this.tj = null;
    addEventListener('keydown', e => { const k = KEY[e.code]; if (!k) return; if (this.active || k === 'pause') { if (['Space', 'Tab', 'ArrowUp', 'ArrowDown'].includes(e.code)) e.preventDefault(); } if (!e.repeat) this.down(k); }); addEventListener('keyup', e => { const k = KEY[e.code]; if (k) this.h[k] = 0; });
    addEventListener('blur', () => { this.h = {}; }); el.addEventListener('contextmenu', e => e.preventDefault());
    el.addEventListener('mousedown', e => { if (this.touch || !this.active) return; if (!this.locked && !this.free) this.grab(); this.down(['light', 'lock', 'block'][e.button] || ''); }); addEventListener('mouseup', e => { this.h[['light', 'lock', 'block'][e.button]] = 0; });
    addEventListener('mousemove', e => { if (this.active && !this.touch && (this.locked || this.free)) { this.look.x += clamp(e.movementX, -160, 160); this.look.y += clamp(e.movementY, -160, 160); this.mx = e.clientX; } });
    document.addEventListener('pointerlockchange', () => { const l = document.pointerLockElement === el; if (this.locked && !l && this.active) this.onUnlock?.(); this.locked = l; }); document.addEventListener('pointerlockerror', () => { this.free = true; });
    el.addEventListener('touchstart', e => { this.setTouch(true); e.preventDefault(); for (const t of e.changedTouches) { if (t.clientX < innerWidth * .42 && !this.tj) this.tj = { id: t.identifier, x: t.clientX, y: t.clientY }; else if (!this.tl) this.tl = { id: t.identifier, x: t.clientX, y: t.clientY }; } this.onStick?.(this.tj, 0, 0); }, { passive: false });
    el.addEventListener('touchmove', e => { e.preventDefault(); for (const t of e.changedTouches) { if (this.tj?.id === t.identifier) { let x = (t.clientX - this.tj.x) / 52, y = (t.clientY - this.tj.y) / 52; const l = Math.hypot(x, y); if (l > 1) { x /= l; y /= l; } this.mv = { x, y }; this.h.sprintT = l > 1.25 ? 1 : 0; this.onStick?.(this.tj, x, y); } else if (this.tl?.id === t.identifier) { this.look.x += (t.clientX - this.tl.x) * 2.3; this.look.y += (t.clientY - this.tl.y) * 2; this.tl.x = t.clientX; this.tl.y = t.clientY; } } }, { passive: false });
    const end = e => { for (const t of e.changedTouches) { if (this.tj?.id === t.identifier) { this.tj = null; this.mv = { x: 0, y: 0 }; this.h.sprintT = 0; this.onStick?.(null); } if (this.tl?.id === t.identifier) this.tl = null; } }; el.addEventListener('touchend', end); el.addEventListener('touchcancel', end);
  }
  setTouch(b) { if (this.touch !== b) { this.touch = b; this.onTouch?.(b); } }
  bind(node, k) { node.addEventListener('pointerdown', e => { e.preventDefault(); e.stopPropagation(); this.down(k); node.classList.add('on'); }); for (const n of ['pointerup', 'pointercancel', 'pointerleave']) node.addEventListener(n, () => { this.h[k] = 0; node.classList.remove('on'); }); }
  down(k) { if (!k) return; this.h[k] = 1; this.p[k] = 1; }
  grab() { if (this.touch || this.free) return; try { const r = this.el.requestPointerLock(); r?.catch?.(() => { this.free = true; }); } catch { this.free = true; } }
  release() { if (this.locked) document.exitPointerLock(); }
  poll(dt) {
    const m = { x: (this.h.rt ? 1 : 0) - (this.h.lf ? 1 : 0), y: (this.h.dn ? 1 : 0) - (this.h.up ? 1 : 0) }; let sp = this.h.sprint || this.h.sprintT; if (this.tj) { m.x = this.mv.x; m.y = this.mv.y; }
    let lx = this.look.x * .0024 * this.sens, ly = this.look.y * .0021 * this.sens * this.inv; this.look.x = this.look.y = 0; if (this.free && this.mx !== undefined && !this.touch) { const e = this.mx / innerWidth; if (e < .06) lx -= dt * 1.8; if (e > .94) lx += dt * 1.8; }
    const g = navigator.getGamepads?.()[0]; if (g) { const d = v => Math.abs(v) < .17 ? 0 : v; if (d(g.axes[0]) || d(g.axes[1])) { m.x = d(g.axes[0]); m.y = d(g.axes[1]); this.pad = true; } lx += d(g.axes[2]) * dt * 2.9 * this.sens; ly += d(g.axes[3]) * dt * 2.1 * this.sens * this.inv; const M = { 0: 'dodge', 1: 'crouch', 2: 'light', 3: 'heavy', 4: 'block', 5: 'light', 6: 'block', 7: 'heavy', 8: 'pause', 9: 'pause', 11: 'lock', 12: 'heal', 13: 'use' }; for (const i in M) { const on = g.buttons[i]?.pressed; this.gb ||= {}; if (on && !this.gb[i]) { this.down(M[i]); this.pad = true; if (i == 0) this.p.use = 1; } if (!on && this.gb[i]) this.h[M[i]] = 0; this.gb[i] = on; } if (g.buttons[10]?.pressed) this.gsp = 1; if (Math.hypot(m.x, m.y) < .3) this.gsp = 0; sp = sp || this.gsp; }
    const l = Math.hypot(m.x, m.y); if (l > 1) { m.x /= l; m.y /= l; } const p = this.p; this.p = {}; return { m, sp: !!sp, lx, ly, p, h: this.h };
  }
}
