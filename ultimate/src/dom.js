// Tiny DOM and storage helpers shared by the UI files, and the picture-and-icon pieces the menus are made of.
import { icon, crest } from './icons.js';
export const $ = id => document.getElementById(id);
export const el = (tag, cls, txt) => { const e = document.createElement(tag); if (cls) e.className = cls; if (txt != null) e.textContent = txt; return e; };
export const add = (e, ...kids) => { e.append(...kids.flat().filter(k => k != null && k !== false)); return e; };
export const paint = (e, t) => { e.style.setProperty('--p', t.primary); e.style.setProperty('--s', t.secondary); e.style.setProperty('--ac', t.accent); return e; };
export const count = (n, w, many = w + 's') => `${n} ${n === 1 ? w : many}`;
export const store = { get(k, d) { try { return JSON.parse(localStorage.getItem('layout.' + k)) ?? d; } catch { return d; } }, set(k, v) { try { localStorage.setItem('layout.' + k, JSON.stringify(v)); } catch { /* private mode */ } } };
export const pic = name => { const i = el('img', 'pic'); i.src = `assets/pics/${name}.jpg`; i.alt = ''; i.decoding = 'async'; i.draggable = false; return i; };

/** A button built from a picture, crest, number or icon, with a name and one short line under it. */
export function tile({ ic, img, team, big, art, name, note, cls = '', on, go, aria }) {
  const b = el('button', 'tl ' + cls + (img ? ' haspic' : '')); if (on != null) b.setAttribute('aria-pressed', !!on); if (aria) b.setAttribute('aria-label', aria); if (go) b.onclick = go;
  add(b, img && pic(img), art, team && crest(team), big != null && el('em', 'big', big), ic && !img && icon(ic)); const t = el('span', 'tx'); add(t, name && el('b', '', name), note && el('small', '', note)); if (name || note) b.append(t); return b;
}
/** One choice out of several, as tiles. `list` holds [key, tile options]. */
export function choose(label, list, val, f, cls = '') {
  const w = el('section', 'choose ' + cls), r = el('div', 'tiles n' + list.length); r.setAttribute('role', 'group'); r.setAttribute('aria-label', label);
  for (const [k, o] of list) r.append(tile({ ...o, on: k === val, go: e => { for (const q of r.children) q.setAttribute('aria-pressed', q === e.currentTarget); f(k); } })); return add(w, el('h3', '', label), r);
}
/** Icon with a word or number: the small print of every card. */
export const chip = (ic, txt, title, cls = '') => { const c = add(el('span', 'chip ' + cls), icon(ic), el('span', '', txt)); if (title) { c.title = title; c.setAttribute('aria-label', title); } return c; };
/** A bar from 0 to 1 with its icon. */
export const meter = (ic, name, v, cls = '') => { const m = el('div', 'meter ' + cls), t = el('i'), f = el('u'); f.style.width = Math.max(4, Math.min(1, v) * 100) + '%'; t.append(f); m.title = name; m.setAttribute('aria-label', `${name} ${Math.round(v * 100)}`); return add(m, icon(ic), t); };
export const goBtn = (txt, f, ic = 'play') => { const b = add(el('button', 'go'), icon(ic), el('span', '', txt)); if (f) b.onclick = f; return b; };
export const backBtn = (txt, f, ic) => { const b = add(el('button', 'back'), ic && icon(ic), el('span', '', txt)); if (f) b.onclick = f; return b; };
/** A main button and any number of quieter ones: [text, action, icon]. */
export const sheetRow = (...list) => { const r = el('div', 'row'); list.forEach(([t, f, ic], i) => r.append(i ? backBtn(t, f, ic || 'home') : goBtn(t, f, ic))); return r; };
