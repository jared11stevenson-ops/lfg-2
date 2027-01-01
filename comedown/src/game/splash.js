// The page breaking through. When something lands hard enough to be a panel in tonight's comic, the live picture becomes that panel for
// a third of a second: hard ink, gutters, and the same word that will be printed there.
const NS = 'http://www.w3.org/2000/svg', KINDS = { finish: [1, 1, .5], ko: [.56, 0, .34], throw: [.62, 0, .36], smash: [.74, 0, .4], catch: [.6, 0, .32], boss: [1, 1, .5], lift: [.8, .6, .5] };
const COL = { finish: '#c8322b', boss: '#c8322b', ko: '#e0a03c', throw: '#e0a03c', smash: '#f0e4c8', catch: '#f0e4c8', lift: '#c8322b' };
export class Splash {
  constructor(G, root) { this.G = G; this.L = []; this.k = 0; this.hold = 0; this.turn = 0; this.on = true; const d = this.el = document.createElement('div'); d.className = 'boom'; d.setAttribute('aria-hidden', 'true'); d.innerHTML = '<i class="gut"></i>'; root.append(d); this.gut = d.firstChild; }
  hit(kind, o, word) {
    const K = KINDS[kind], G = this.G; if (!this.on || !K || !word || G.nodraw || !G.player || G.letter > .5 && kind !== 'lift') return; const [size, pan, dur] = K;
    if (pan) { this.k = Math.max(this.k, pan); this.hold = dur * .62; this.gut.style.setProperty('--r', `${(this.turn % 2 ? -1 : 1) * .7}deg`); this.gut.classList.remove('go'); void this.gut.offsetWidth; this.gut.classList.add('go'); }
    const a = o.b || o.a, c = a?.at?.('chest') || o.a?.at?.('chest'); if (!c) return; if (this.L.length > 2) this.L.shift().e.remove();
    const s = document.createElementNS(NS, 'svg'), W = word.length * 62 + 60, r = (this.turn++ % 2 ? 1 : -1) * (5 + word.length % 4 * 1.6); s.setAttribute('viewBox', `${-W / 2} -75 ${W} 150`); s.setAttribute('class', 'bw'); const t = (w, col, x = 0) => `<text x="${x}" y="${38 + x}" stroke="${col}" stroke-width="${w}" fill="${w ? col : COL[kind]}">${word}</text>`;
    s.innerHTML = `<g transform="rotate(${r}) skewX(-8)">${t(30, '#120d0c', 5)}${t(28, '#120d0c')}${t(13, '#f5ecd6')}${t(5, '#120d0c')}${t(0, '#120d0c')}</g>`; s.style.width = `${W * size / 9.6}vmin`; this.el.append(s); this.L.push({ e: s, c: [...c], t: 0, d: dur + .28, s: size, side: (this.turn % 2 ? 1 : -1) });
  }
  frame(raw) {
    const G = this.G; if (this.hold > 0) this.hold -= raw; else this.k = Math.max(0, this.k - raw * 5.5); G.splashV = this.on ? this.k : 0;
    for (const q of [...this.L]) { q.t += raw; if (q.t > q.d) { q.e.remove(); this.L.splice(this.L.indexOf(q), 1); continue; } const p = G.r.project(q.c) || [.5, .4, 1], W = innerWidth, H = innerHeight, m = Math.min(W, H), z = q.t < .07 ? 1.75 - q.t / .07 * .83 : q.t < .12 ? .92 + (q.t - .07) / .05 * .08 : 1, f = Math.max(0, (q.t - q.d + .2) / .2), w = q.e.clientWidth / 2 + 12, h = q.e.clientHeight / 2 + 12; const x = Math.max(w, Math.min(W * (W > H ? .83 : 1) - w, (p[2] > 0 ? p[0] : .5) * W + q.side * m * .2 * q.s)), y = Math.max(h, Math.min(H - h, (p[2] > 0 ? p[1] : .4) * H - m * .17 * q.s)); q.e.style.transform = `translate(${x.toFixed(1)}px,${(y + f * f * 26).toFixed(1)}px) translate(-50%,-50%) scale(${z.toFixed(3)})`; q.e.style.opacity = 1 - f; }
  }
  clear() { this.L.forEach(q => q.e.remove()); this.L = []; this.k = this.hold = 0; this.G.splashV = 0; this.gut.classList.remove('go'); }
}
