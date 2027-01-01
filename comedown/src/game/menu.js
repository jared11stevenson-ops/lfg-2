// Moving around any list of buttons with arrow keys, a stick or the pad's cross, and the small widgets the settings pages use.
const SEL = 'button:not(:disabled),input:not(:disabled)';
const items = box => [...box.querySelectorAll(SEL)].filter(e => e.offsetWidth);
// Step from the focused thing to the nearest one in that direction; off the end, come round to the other side.
export function step(box, dir) {
  const L = items(box); if (!L.length) return null; const cur = document.activeElement, i = L.indexOf(cur); if (i < 0) { L[0].focus(); return L[0]; }
  if (cur.type === 'range' && (dir === 'left' || dir === 'right')) { const v = cur.value; dir === 'left' ? cur.stepDown() : cur.stepUp(); if (v !== cur.value) cur.dispatchEvent(new Event('input', { bubbles: true })); return cur; }
  const c = r => [r.left + r.width / 2, r.top + r.height / 2], a = cur.getBoundingClientRect(), [x, y] = c(a), vert = dir === 'up' || dir === 'down', s = dir === 'up' || dir === 'left' ? -1 : 1; let best = null, bd = 1e9, far = null, fd = -1e9;
  for (const e of L) { if (e === cur) continue; const r = e.getBoundingClientRect(), [u, v] = c(r), m = (vert ? v - y : u - x) * s, gap = vert ? Math.max(0, r.left - a.right, a.left - r.right) : Math.max(0, r.top - a.bottom, a.top - r.bottom), o = Math.abs(vert ? u - x : v - y); if (!vert && gap > 0) continue; if (m > 4) { const d = m + gap * 2.5 + o * .15; if (d < bd) { bd = d; best = e; } } else if (vert && -m - gap * 2.5 - o * .15 > fd) { fd = -m - gap * 2.5 - o * .15; far = e; } }
  const t = best || (vert ? far : null); if (t) { t.focus({ preventScroll: true }); t.scrollIntoView({ block: 'nearest' }); } return t;
}
export const press = () => { const e = document.activeElement; if (e?.tagName === 'BUTTON' && !e.disabled) e.click(); };
export const first = box => { const L = items(box), e = L.find(e => e.hasAttribute('autofocus')) || L.find(e => !e.hasAttribute('role')) || L[0]; e?.focus({ preventScroll: true }); };
// Widgets. Each carries data-k, the option it changes.
export const slider = (k, l, v, a, b, st, f = v => Math.round(v * 100) + '%') => `<label class="sr"><span>${l}</span><input type="range" id="o-${k}" data-k="${k}" min="${a}" max="${b}" step="${st}" value="${v}" style="--p:${(v - a) / (b - a)}"><output>${f(v)}</output></label>`;
export const toggle = (k, l, v, note) => `<div class="sr"><span id="l-${k}">${l}${note ? `<small>${note}</small>` : ''}</span><button class="tog" id="o-${k}" role="switch" aria-labelledby="l-${k}" aria-checked="${!!v}" data-k="${k}"><i></i><b>${v ? 'On' : 'Off'}</b></button></div>`;
export const pickOne = (k, l, v, L, note) => `<div class="sr"><span>${l}${note ? `<small>${note}</small>` : ''}</span><div class="seg" role="radiogroup" aria-label="${l}">${L.map(([id, n]) => `<button role="radio" aria-checked="${id === v}" data-k="${k}" data-v="${id}">${n}</button>`).join('')}</div></div>`;
export const wire = (box, opts, done) => box.querySelectorAll('[data-k]').forEach(e => { const k = e.dataset.k; if (e.type === 'range') e.oninput = () => { opts[k] = +e.value; e.style.setProperty('--p', (e.value - e.min) / (e.max - e.min)); e.nextElementSibling.textContent = Math.round(e.value * 100) + '%'; done(k); }; else if (e.getAttribute('role') === 'switch') e.onclick = () => { opts[k] = !opts[k]; e.setAttribute('aria-checked', opts[k]); e.lastChild.textContent = opts[k] ? 'On' : 'Off'; done(k); }; else e.onclick = () => { opts[k] = e.dataset.v; e.parentElement.querySelectorAll('button').forEach(b => b.setAttribute('aria-checked', b === e)); done(k); }; });
