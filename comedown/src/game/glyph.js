// Pictures of buttons. Text anywhere in the game can carry a token for an action; rich() swaps it for the key, pad button or touch icon in use.
const esc = s => String(s).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
const svg = (d, v = '0 0 24 24') => `<svg viewBox="${v}" aria-hidden="true">${d}</svg>`;
// What each action looks like: touch buttons and the gear rack share these.
export const ICON = {
  light: svg('<path d="M5 10.5c0-1.3 1.7-1.6 2.3-.6V7.6c0-1.5 2.2-1.6 2.5-.2.2-1.5 2.5-1.5 2.7 0 .3-1.3 2.5-1.2 2.6.3.5-1 2.4-.7 2.4.8v5.2c0 3-2 5.3-5.6 5.3-3 0-4.3-1.5-5.3-3.8z"/><path class="c" d="M9.8 8v3M12.5 8v3M15 8.5v2.5"/>'),
  heavy: svg('<path d="M12 1.5l2.3 5 5-2-1.8 5.1 5 2.4-5 2.4 1.8 5.1-5-2-2.3 5-2.3-5-5 2 1.8-5.1-5-2.4 5-2.4L4.7 4.5l5 2z"/><circle class="h" cx="12" cy="12" r="3"/>'),
  guard: svg('<path d="M12 2l8 2.8v6.4c0 5-3.3 8.6-8 10.8-4.7-2.2-8-5.8-8-10.8V4.8z"/><path class="c" d="M12 5.5v13"/>'),
  dodge: svg('<path d="M13 4l8 8-8 8v-5H9V9h4zM3 9h3.5v6H3z"/>'),
  grab: svg('<path d="M6.5 12V6.5c0-1.5 2-1.5 2.2 0V4.7c0-1.6 2.3-1.6 2.4 0v-.9c0-1.6 2.4-1.6 2.4 0v1.5c.1-1.5 2.3-1.4 2.3.1V13l1.7-1.9c1-1.1 2.7 0 2 1.3l-3.2 6.2c-.8 1.6-2 2.4-4 2.4h-1.5c-2.5 0-4.3-1.8-4.3-4.3z"/>'),
  read: svg('<path d="M1.5 12C4 7.5 7.7 5.3 12 5.3S20 7.5 22.5 12C20 16.5 16.3 18.7 12 18.7S4 16.5 1.5 12z"/><circle class="h" cx="12" cy="12" r="4.3"/><circle cx="12" cy="12" r="1.9"/>'),
  aim: svg('<circle cx="12" cy="12" r="9.5"/><circle class="h" cx="12" cy="12" r="5.6"/><circle cx="12" cy="12" r="2.3"/>'),
  use: svg('<path d="M10 2h4v9h4.5L12 19 5.5 11H10zM4 20.5h16V23H4z"/>'),
  scan: svg('<circle cx="12" cy="18.5" r="2.8"/><path class="l" d="M6.8 14.2a7.3 7.3 0 0110.4 0M3.5 10.3a12 12 0 0117 0M.9 6.3a16 16 0 0122.2 0"/>'),
  gadget: svg('<path d="M12 2c3.8 0 6 2.8 6 6.5 0 4.5 1.2 6.3 2.7 8H3.3C4.8 14.8 6 13 6 8.5 6 4.8 8.2 2 12 2z"/><path d="M9 18.3h6a3 3 0 01-6 0z"/>'),
  fury: svg('<path d="M12 1c.6 4 6.5 6 6.5 13a6.5 6.5 0 01-13 0c0-3 1.3-4.6 2.5-6 .3 1.6.9 2.5 1.9 3C9.5 7.500 10 4 12 1z"/><path class="h" d="M12 20.500c-2 0-3.300-1.500-3.300-3.300 0-1.700 1.700-2.500 2.300-4.200 2 .9 4.300 2.200 4.300 4.400 0 1.800-1.400 3.100-3.300 3.100z"/>'),
  lock: svg('<path d="M3 3h6v2.6H5.6V9H3zM15 3h6v6h-2.6V5.6H15zM3 15h2.6v3.4H9V21H3zM18.4 15H21v6h-6v-2.6h3.4z"/><circle cx="12" cy="12" r="2.8"/>'),
  stance: svg('<path d="M12 2l4.500 5.500h-3V12H18V9l5 4.500L18 18v-3h-4.500v3.500h3L12 23l-4.500-4.500h3V15H6v3l-5-4.500L6 9v3h4.500V7.500h-3z"/>'),
  run: svg('<path d="M3 5l7 7-7 7zM12 5l7 7-7 7z"/>'),
  next: svg('<path d="M5 4l13 8-13 8z"/>'),
  pause: svg('<path d="M6 4h4.5v16H6zM13.5 4H18v16h-4.5z"/>'),
  bag: svg('<path d="M4 9h16l-1.500 13h-13z"/><path class="l" d="M8.500 9V6.500a3.500 3.500 0 017 0V9"/><path class="c" d="M9 14h6"/>'),
  ledger: svg('<path d="M5 2h12a2 2 0 012 2v18H7a2 2 0 01-2-2z"/><path class="c" d="M8.5 7h7M8.5 11h7M8.5 15h4"/>'),
};
const NAMES = { Space: 'Space', ShiftLeft: 'Shift', ShiftRight: 'Shift', ControlLeft: 'Ctrl', ControlRight: 'Ctrl', AltLeft: 'Alt', AltRight: 'Alt', Enter: 'Enter', Tab: 'Tab', Escape: 'Esc', ArrowUp: '↑', ArrowDown: '↓', ArrowLeft: '←', ArrowRight: '→', Backquote: '`', Minus: '-', Equal: '=', BracketLeft: '[', BracketRight: ']', Semicolon: ';', Quote: "'", Comma: ',', Period: '.', Slash: '/', Backslash: '\\', CapsLock: 'Caps', Backspace: 'Back', Mouse0: 'Left click', Mouse1: 'Wheel click', Mouse2: 'Right click', Mouse3: 'Mouse back', Mouse4: 'Mouse forward' };
export const codeName = c => NAMES[c] || (/^Key[A-Z]$/.test(c) ? c[3] : /^Digit\d$/.test(c) ? c[5] : /^Numpad/.test(c) ? 'Num ' + c.slice(6) : c);
export const PADN = ['A', 'B', 'X', 'Y', 'LB', 'RB', 'LT', 'RT', 'View', 'Menu', 'L3', 'R3', 'D-pad up', 'D-pad down', 'D-pad left', 'D-pad right'];
const mouse = b => `<i class="gl ms" role="img" aria-label="${NAMES['Mouse' + b]}">${svg(`<rect x="3.5" y="1.5" width="17" height="21" rx="8.5"/>${b === 0 ? '<path class="h" d="M11 3.3A7 7 0 005.3 10H11z"/>' : b === 2 ? '<path class="h" d="M13 3.3A7 7 0 0118.7 10H13z"/>' : b === 1 ? '<rect class="h" x="10" y="4.5" width="4" height="7" rx="2"/>' : `<path class="h" d="M1 ${b === 3 ? 13 : 8}h6v4H1z"/>`}`)}</i>`;
export const keyGlyph = c => /^Mouse\d$/.test(c) ? mouse(+c[5]) : `<kbd class="gl${codeName(c).length > 1 ? ' w' : ''}">${esc(codeName(c))}</kbd>`;
export const padGlyph = i => i < 4 ? `<i class="gl pd p${i}">${PADN[i]}</i>` : i >= 12 ? `<i class="gl dp" role="img" aria-label="${PADN[i]}">${svg(`<path d="M8.5 2h7v6.5H22v7h-6.5V22h-7v-6.5H2v-7h6.5z"/><path class="h" d="${['M9.5 3h5v6h-5z', 'M9.5 15h5v6h-5z', 'M3 9.5h6v5H3z', 'M15 9.5h6v5h-6z'][i - 12]}"/>`)}</i>` : `<i class="gl sh">${PADN[i] ?? '?'}</i>`;
export const touchGlyph = a => `<i class="gl tc" role="img" aria-label="${a}">${ICON[a] || ICON.use}</i>`;
const RE = /\u2039(\w+)\u203a/g;
export const tok = a => `\u2039${a}\u203a`;
export const rich = (text, input) => esc(text).replace(RE, (_, a) => input.glyph(a));
export const plain = (text, input) => String(text).replace(RE, (_, a) => input.name(a));
export { esc };
