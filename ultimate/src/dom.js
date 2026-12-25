// Tiny DOM and storage helpers shared by the UI files.
export const $ = id => document.getElementById(id);
export const el = (tag, cls, txt) => { const e = document.createElement(tag); if (cls) e.className = cls; if (txt != null) e.textContent = txt; return e; };
export const paint = (e, t) => { e.style.setProperty('--p', t.primary); e.style.setProperty('--s', t.secondary); return e; };
export const count = (n, w, many = w + 's') => `${n} ${n === 1 ? w : many}`;
export const store = { get(k, d) { try { return JSON.parse(localStorage.getItem('layout.' + k)) ?? d; } catch { return d; } }, set(k, v) { try { localStorage.setItem('layout.' + k, JSON.stringify(v)); } catch { /* private mode */ } } };
/** A main button and any number of quieter ones. */
export const sheetRow = (...list) => { const r = el('div', 'row'); list.forEach(([t, f], i) => { const b = el('button', i ? 'back' : 'go', t); b.onclick = f; r.append(b); }); return r; };
