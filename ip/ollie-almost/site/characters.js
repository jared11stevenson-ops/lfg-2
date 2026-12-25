// Ollie Almost: every character is a function returning SVG markup, so the
// site, the films and the art exports all draw from one source.
const C = { ink:'#2b1330', coral:'#ff6b57', coralD:'#e24a3f', cream:'#fff0d0', butter:'#ffc93c',
  butterD:'#eda81f', teal:'#12a199', tealD:'#0b7a78', tealL:'#6fd3c3', plum:'#5b2a6b', plumD:'#421c50', grey:'#c9c3cf', white:'#fffaf0' };

// A rubber-hose limb: ink outline, colour on top.
function hose(d, col, w = 22) {
  return `<path d="${d}" fill="none" stroke="${C.ink}" stroke-width="${w + 12}" stroke-linecap="round"/>` +
         `<path d="${d}" fill="none" stroke="${col}" stroke-width="${w}" stroke-linecap="round"/>`;
}

// Ollie. Art box: 0 -60 400 660, feet on y=580.
function ollie(o = {}) {
  const p = Object.assign({ armL:[95,400,70,330], armR:[310,390,335,300], legL:[168,500,150,556], legR:[234,500,254,556],
    mouth:'smile', blink:0, look:[0,0], ear:0, tilt:0, solid:null }, o);
  const S = p.solid, col = (c) => S || c, ln = S || C.ink;
  const st = `stroke="${ln}" stroke-width="7" stroke-linejoin="round" stroke-linecap="round"`;
  const limb = (d, w) => S ? `<path d="${d}" fill="none" stroke="${S}" stroke-width="${w + 12}" stroke-linecap="round"/>` : hose(d, C.coral, w);
  const [lx, ly] = p.look, e = p.ear;
  const hand = ([,, x, y], flip) => `<circle cx="${x}" cy="${y}" r="25" fill="${col(C.coral)}" ${st}/>` +
    `<ellipse cx="${x + flip * 21}" cy="${y - 13}" rx="10" ry="14" transform="rotate(${flip * 40} ${x + flip * 21} ${y - 13})" fill="${col(C.coral)}" ${st}/>` +
    (S ? '' : `<circle cx="${x + flip * 9}" cy="${y - 4}" r="14" fill="${C.coral}"/>`);
  const shoe = (x, y, d) => `<path d="M${x - d * 24} ${y + 24} q${-d * 6} -40 ${d * 24} -40 q${d * 18} 0 ${d * 30} 14 q${d * 34} 2 ${d * 34} 26 z" fill="${col(C.plum)}" ${st}/>` +
    (S ? '' : `<path d="M${x + d * 6} ${y - 10} l${d * 14} 10" stroke="${C.cream}" stroke-width="5" stroke-linecap="round"/>`);
  const eye = (x, y, rx, ry) => p.blink ? `<path d="M${x - rx} ${y + 4} q${rx} ${-ry * .7} ${rx * 2} 0" fill="none" stroke="${C.ink}" stroke-width="8" stroke-linecap="round"/>` :
    `<ellipse cx="${x + lx}" cy="${y + ly}" rx="${rx}" ry="${ry}" fill="${C.ink}"/><circle cx="${x + lx + 4}" cy="${y + ly - ry * .45}" r="${rx * .38}" fill="${C.white}"/>`;
  const mouths = {
    smile: `<path d="M164 262 q38 36 82 -4" fill="none" ${st}/><path d="M196 279 l2 19 q12 3 19 -3 l-2 -20 z" fill="${C.white}" ${st.replace(/stroke-width="\d"/,'stroke-width="5"')}/>`,
    open: `<path d="M160 258 q44 14 88 -4 q0 58 -42 60 q-42 0 -46 -56 z" fill="${C.plumD}" ${st}/><path d="M176 299 q28 -20 58 -4 q-10 18 -28 19 q-20 0 -30 -15 z" fill="${C.coralD}"/><path d="M196 265 l1 18 q11 4 20 -1 l0 -18 z" fill="${C.white}"/>`,
    o: `<ellipse cx="206" cy="282" rx="15" ry="19" fill="${C.plumD}" ${st}/>`,
    flat: `<path d="M172 276 q30 -8 62 2" fill="none" ${st}/>` };
  return `<g transform="rotate(${p.tilt} 200 480)">
  ${limb(`M176 452 Q${p.legL[0]} ${p.legL[1]} ${p.legL[2]} ${p.legL[3]}`, 22)}${limb(`M226 452 Q${p.legR[0]} ${p.legR[1]} ${p.legR[2]} ${p.legR[3]}`, 22)}
  ${S ? '' : (() => { const [cx, cy, x, y] = p.legR; const q = (t) => [(1-t)**2*226 + 2*t*(1-t)*cx + t*t*x, (1-t)**2*452 + 2*t*(1-t)*cy + t*t*y];
    return [.55,.72,.89].map(t => { const [a, b] = q(t); return `<path d="M${a-11} ${b} L${a+11} ${b-3}" stroke="${C.cream}" stroke-width="9"/>`; }).join(''); })()}
  ${shoe(p.legL[2], p.legL[3], -1)}${shoe(p.legR[2], p.legR[3], 1)}
  ${limb(`M152 352 Q${p.armL[0]} ${p.armL[1]} ${p.armL[2]} ${p.armL[3]}`, 20)}${limb(`M250 352 Q${p.armR[0]} ${p.armR[1]} ${p.armR[2]} ${p.armR[3]}`, 20)}
  ${hand(p.armL, 1)}${hand(p.armR, -1)}
  <path d="M150 340 q50 -30 102 0 q26 60 12 104 q-64 34 -128 0 q-12 -48 14 -104 z" fill="${col(C.coral)}" ${st}/>
  ${S ? '' : `<path d="M139 392 q62 18 126 0 q6 30 0 53 q-64 33 -128 0 q-5 -25 2 -53 z" fill="${C.butter}" ${st}/>
  <path d="M137 445 q64 33 128 0 l2 -22 q-64 30 -131 2 z" fill="${C.butterD}"/>
  <path d="M170 398 L160 336" stroke="${C.ink}" stroke-width="26"/><path d="M170 398 L160 334" stroke="${C.butter}" stroke-width="13"/>
  <circle cx="171" cy="405" r="11" fill="${C.cream}" ${st.replace(/stroke-width="\d"/,'stroke-width="5"')}/><path d="M232 402 q8 4 6 13" fill="none" ${st.replace(/stroke-width="\d"/,'stroke-width="4"')}/>`}
  <circle cx="117" cy="136" r="47" fill="${col(C.coral)}" ${st}/>
  ${S ? '' : `<circle cx="119" cy="138" r="25" fill="${C.cream}"/>`}
  <path d="M226 158 C214 70 ${226 + e*.4} -24 ${268 + e} -34 C${306 + e} -40 ${322 + e*.6} 60 292 172 z" fill="${col(C.coral)}" ${st}/>
  ${S ? '' : `<path d="M247 136 C240 70 ${250 + e*.4} 4 ${270 + e} 0 C${290 + e} 0 ${296 + e*.6} 70 276 140 z" fill="${C.cream}"/>`}
  <path d="M200 124 C274 120 312 168 310 226 C308 296 262 326 202 326 C140 326 92 292 92 228 C92 166 134 126 200 124 z" fill="${col(C.coral)}" ${st}/>
  ${S ? '' : `<path d="M306 214 C308 290 262 322 202 322 C160 322 124 306 108 276 C160 312 280 312 306 214 z" fill="${C.coralD}" opacity=".55"/>
  <path d="M206 218 C250 214 276 240 270 270 C262 306 236 314 204 314 C168 314 144 300 138 270 C134 238 164 220 206 218 z" fill="${C.cream}"/>
  <ellipse cx="126" cy="250" rx="17" ry="12" fill="${C.coralD}"/><ellipse cx="288" cy="244" rx="14" ry="11" fill="${C.coralD}"/>
  ${eye(163, 193, 15, 27)}${eye(243, 188, 18, 32)}
  <path d="M142 148 q16 -12 32 -4" fill="none" ${st}/><path d="M232 136 q18 -8 32 6" fill="none" ${st}/>
  <path d="M184 226 q22 -10 44 -1 q-4 24 -20 25 q-18 -2 -24 -24 z" fill="${C.ink}"/><ellipse cx="200" cy="230" rx="7" ry="3.5" fill="${C.white}" opacity=".8"/>
  ${mouths[p.mouth]}`}
  </g>`;
}

// Maybe, the undecided moth. Box 0 0 300 260.
function maybe(o = {}) {
  const f = o.flap ?? 1, s = `stroke="${C.ink}" stroke-width="6" stroke-linejoin="round" stroke-linecap="round"`;
  return `<g><g transform="translate(150 0) scale(${f} 1) translate(-150 0)">
  <path d="M140 120 C90 20 10 30 14 96 C18 146 70 150 136 142 z" fill="${C.tealL}" ${s}/><path d="M160 120 C214 0 300 40 286 104 C276 156 220 150 164 142 z" fill="${C.cream}" ${s}/>
  <path d="M138 146 C80 146 54 190 82 216 C110 236 136 196 146 166 z" fill="${C.cream}" ${s}/><path d="M162 146 C220 150 248 178 222 212 C196 236 168 200 156 166 z" fill="${C.tealL}" ${s}/>
  <circle cx="62" cy="88" r="17" fill="${C.teal}" ${s}/><path d="M232 72 a19 19 0 1 0 8 34 a22 22 0 0 1 -8 -34 z" fill="${C.coral}" ${s}/></g>
  <path d="M138 78 C126 44 104 40 96 52" fill="none" ${s}/><path d="M162 78 C166 40 190 26 204 34" fill="none" ${s}/><circle cx="96" cy="53" r="8" fill="${C.coral}" ${s}/><circle cx="205" cy="35" r="8" fill="${C.coral}" ${s}/>
  <path d="M128 130 q22 -14 44 0 q6 60 -22 92 q-28 -32 -22 -92 z" fill="${C.plum}" ${s}/><path d="M128 158 q22 10 45 0 M133 184 q17 8 34 0" fill="none" stroke="${C.butter}" stroke-width="8"/>
  <circle cx="150" cy="104" r="37" fill="${C.butter}" ${s}/><circle cx="137" cy="99" r="12" fill="${C.white}" ${s.replace(/stroke-width="\d"/,'stroke-width="4"')}/><circle cx="165" cy="99" r="12" fill="${C.white}" ${s.replace(/stroke-width="\d"/,'stroke-width="4"')}/>
  <circle cx="133" cy="100" r="5.5" fill="${C.ink}"/><circle cx="169" cy="100" r="5.5" fill="${C.ink}"/><path d="M138 124 q7 -8 13 0 q7 7 13 -1" fill="none" ${s.replace(/stroke-width="\d"/,'stroke-width="5"')}/></g>`;
}

// Grandpa Whatsit, a grandfather clock with no hands. Box 0 0 260 520.
function whatsit() {
  const s = `stroke="${C.ink}" stroke-width="7" stroke-linejoin="round" stroke-linecap="round"`;
  return `<g>${hose('M100 440 Q86 470 84 492', C.plum, 18)}${hose('M164 440 Q176 470 180 492', C.plum, 18)}
  <path d="M46 510 q0 -26 30 -26 q24 0 24 26 z M166 510 q0 -26 30 -26 q26 0 26 26 z" fill="${C.ink}" ${s}/>
  ${hose('M74 280 Q24 320 40 372', C.plum, 16)}${hose('M192 280 Q246 270 236 214', C.plum, 16)}<circle cx="40" cy="380" r="19" fill="${C.cream}" ${s}/><circle cx="236" cy="206" r="19" fill="${C.cream}" ${s}/>
  <path d="M78 214 L70 446 L196 446 L186 214 z" fill="${C.plum}" ${s}/><path d="M102 250 L99 410 L166 410 L162 250 z" fill="${C.plumD}" ${s}/>
  <path d="M132 252 L146 360" stroke="${C.butterD}" stroke-width="7"/><circle cx="149" cy="372" r="21" fill="${C.butter}" ${s}/>
  <path d="M34 112 Q36 34 78 48 Q94 6 132 14 Q172 4 186 46 Q230 36 230 112 L222 226 Q132 244 42 226 z" fill="${C.plum}" ${s}/>
  <circle cx="132" cy="132" r="80" fill="${C.cream}" ${s}/>${[0,30,60,90,120,150,180,210,240,270,300,330].map(a => `<path d="M132 60 v${a % 90 ? 7 : 13}" stroke="${C.plum}" stroke-width="6" stroke-linecap="round" transform="rotate(${a + (a == 60 ? 9 : 0)} 132 132)"/>`).join('')}
  <circle cx="106" cy="120" r="9" fill="${C.ink}"/><circle cx="160" cy="120" r="9" fill="${C.ink}"/><path d="M88 98 q16 -12 32 -2 M146 95 q16 -10 32 4" fill="none" stroke="${C.white}" stroke-width="13" stroke-linecap="round"/><path d="M88 98 q16 -12 32 -2 M146 95 q16 -10 32 4" fill="none" stroke="${C.ink}" stroke-width="4" stroke-linecap="round"/>
  <path d="M133 136 q-24 -8 -46 12 q-10 10 -20 4 q12 28 44 20 q14 -4 22 -14 q10 12 24 14 q30 6 42 -20 q-12 6 -22 -4 q-20 -20 -44 -12 z" fill="${C.white}" ${s.replace(/stroke-width="\d"/,'stroke-width="5"')}/><circle cx="133" cy="138" r="13" fill="${C.coral}" ${s.replace(/stroke-width="\d"/,'stroke-width="5"')}/></g>`;
}

// Mr. Exactly, a perfect square. Box 0 0 300 480.
function exactly(o = {}) {
  const s = `stroke="${C.ink}" stroke-width="7" stroke-linejoin="miter"`, a = o.arm ?? 0;
  return `<g><path d="M110 360 V448 M190 360 V448" stroke="${C.ink}" stroke-width="20"/><path d="M72 466 h52 v-22 h-30 z M228 466 h-52 v-22 h30 z" fill="${C.ink}" ${s}/>
  <path d="M60 280 L22 330 L50 372" fill="none" stroke="${C.ink}" stroke-width="18" stroke-linejoin="round"/><rect x="36" y="362" width="28" height="28" fill="${C.white}" ${s}/>
  <g transform="rotate(${a} 240 270)"><path d="M240 270 L284 220 L270 164" fill="none" stroke="${C.ink}" stroke-width="18" stroke-linejoin="round"/><rect x="256" y="142" width="28" height="28" fill="${C.white}" ${s}/>
  <path d="M263 16 h16 v160 h-16 z" fill="${C.butter}" ${s.replace(/stroke-width="\d"/,'stroke-width="5"')}/><path d="M263 40 h8 M263 62 h11 M263 84 h8 M263 106 h11 M263 128 h8" stroke="${C.ink}" stroke-width="4"/></g>
  <rect x="50" y="130" width="200" height="230" fill="${C.grey}" ${s}/><rect x="50" y="270" width="200" height="90" fill="${C.ink}"/><path d="M128 270 h44 l-22 76 z" fill="${C.white}"/><path d="M150 284 l-30 -14 v28 z M150 284 l30 -14 v28 z" fill="${C.coral}" ${s.replace(/stroke-width="\d"/,'stroke-width="5"')}/>
  <rect x="82" y="76" width="136" height="54" fill="${C.ink}"/><rect x="56" y="120" width="188" height="16" fill="${C.ink}"/><rect x="82" y="104" width="136" height="16" fill="${C.coral}"/>
  <rect x="76" y="162" width="60" height="44" fill="${C.white}" ${s}/><rect x="164" y="162" width="60" height="44" fill="${C.white}" ${s}/><path d="M136 184 h28" ${s}/><rect x="101" y="176" width="13" height="20" fill="${C.ink}"/><rect x="186" y="176" width="13" height="20" fill="${C.ink}"/>
  <rect x="96" y="222" width="108" height="13" fill="${C.ink}"/><path d="M126 252 h48" ${s}/></g>`;
}

// The town of Nearly: a skyline that never quite stands up straight. Box 0 0 W 400, ground at y=400.
function town(W = 1200, tone = [C.tealD, C.teal]) {
  let h = '', x = -20, i = 0;
  const w = [96,130,82,150,104,120,90,140], t = [190,130,250,160,220,120,270,170], r = [-4,3,-2,5,-5,2,4,-3];
  while (x < W) { const a = w[i % 8], b = t[i % 8];
    h += `<g transform="translate(${x} 400) rotate(${r[i % 8]})"><path d="M0 40 V${-b} L${a * (i % 2 ? .3 : .62)} ${-b - 56} L${a} ${-b + 12} V40 z" fill="${tone[0]}"/><path d="M${a * .72} 40 V${-b - 22} L${a} ${-b + 12} V40 z" fill="${C.ink}" opacity=".14"/>` +
      [0,1,2].map(k => -b + 30 + k * 52 < -30 ? `<rect x="${14 + (k % 2) * 6}" y="${-b + 26 + k * 52}" width="20" height="28" rx="${i % 3 ? 10 : 2}" fill="${(i + k) % 3 ? tone[1] : C.butter}"/><rect x="${a * .5}" y="${-b + 32 + k * 52}" width="18" height="26" rx="3" fill="${(i * 2 + k) % 4 ? tone[1] : C.butter}"/>` : '').join('') + `</g>`;
    x += a + 6; i++; }
  return h;
}
// Sunburst rays centred on cx,cy.
function rays(cx, cy, R, n, col, rot = 0) {
  let d = ''; for (let i = 0; i < n; i++) { const a = (i / n) * 6.28318 + rot, b = a + 3.14159 / n;
    d += `M${cx} ${cy}L${cx + R * Math.cos(a)} ${cy + R * Math.sin(a)}L${cx + R * Math.cos(b)} ${cy + R * Math.sin(b)}z`; }
  return `<path d="${d}" fill="${col}"/>`;
}
