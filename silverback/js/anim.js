// Procedural locomotion and hand-keyed action clips.
import { CH, NCH, makePose, mirror } from './rig.js';
import { clamp, lerp, smooth } from './core.js';
const S = Math.sin, PI = Math.PI, TAU = PI * 2;

function cyc(p, duty) { p -= Math.floor(p); if (p < duty) return [.5 - p / duty, 0]; const u = (p - duty) / (1 - duty); return [-.5 + u * u * (3 - 2 * u), S(u * PI)]; }
const add = (o, k, x, y, z) => { const i = CH[k]; o[i] += x; o[i + 1] += y; o[i + 2] += z; };
const set = (o, k, x, y, z) => { const i = CH[k]; o[i] = x; o[i + 1] = y; o[i + 2] = z; };

/** Knuckle-walk to gallop. cfg tunes gorilla versus cat. */
export function quadLoco(cfg = {}) {
  const c = { wk: .62, gl: 1.3, lift: .13, bob: .045, roll: .07, ...cfg };
  return (A, dt, st, o) => {
    o.set(A.rig.rest); const sc = st.scale || 1, v = Math.abs(st.speed) / sc, t = st.time, g = smooth(2.2, 4.6, v), a = smooth(.04, .5, v), sg = st.speed < 0 ? -1 : 1;
    const Sd = lerp(lerp(.32, c.wk, smooth(0, 1.4, v)), c.gl, g), duty = lerp(.64, .4, g); if (v > .02) A.phase += sg * dt * Math.min(v / Sd * duty, 3.6);
    const p = A.phase, br = S(t * 1.7 + (st.seed || 0)), F = (k, off, kx) => { const [z, y] = cyc(p + off, duty), i = CH[k]; o[i + 1] += y * lerp(c.lift, c.lift * 1.7, g) * a; o[i + 2] += (z * Sd + kx) * a; o[CH[k + 'r']] += (y * .9 - z * .25 * (1 - y)) * a; };
    F('L', 0, 0); F('R', lerp(.5, .14, g), 0); F('l', lerp(.27, .52, g), .04); F('r', lerp(.77, .64, g), .04);
    const b = p * TAU;
    o[1] += -.03 + br * .008 + (S(b * 2 + .6) * c.bob * .5 * (1 - g) + (S(b + .4) * c.bob * 1.8 - .07) * g) * a; o[0] += S(b) * .025 * a * (1 - g);
    o[CH.pr] += S(b + 1.2) * .16 * g * a; o[CH.pr + 2] += S(b) * c.roll * a * (1 - g); o[CH.pr + 1] += S(b + PI / 2) * .1 * a * (1 - g);
    o[CH.s] += -S(b + .6) * .14 * g * a + br * .012; o[CH.c] += -S(b) * .12 * g * a - br * .015; o[CH.c + 1] -= S(b + PI / 2) * .12 * a * (1 - g); o[CH.c + 2] -= S(b) * c.roll * 1.3 * a * (1 - g);
    o[CH.h] += br * .02 + (.12 * g + S(b * 2) * .03 * (1 - g)) * a; o[CH.h + 1] += (1 - a) * S(t * .37 + (st.seed || 0) * 3) * .25;
    if (st.scared) { o[1] -= .12; o[CH.h] += .3; }
    if (A.rig.B.tail1) for (let i = 1; i < 5; i++) { const q = A.rig.B['tail' + i].rotation; q.y = S(t * 2 - i * .8 + b * a) * .28; q.x = S(t * 1.3 - i * .6) * .12 - (i > 2 ? .2 : 0) + g * .16; }
  };
}

export function humanLoco(style = 'staff') {
  return (A, dt, st, o) => {
    o.set(A.rig.rest); const v = Math.hypot(st.speed, st.strafe || 0), sg = st.speed < -.1 ? -1 : 1, t = st.time, run = smooth(2.4, 4.6, v), a = smooth(.05, .8, v), cr = st.crouch || 0, gd = st.guard || 0;
    const Sd = lerp(lerp(.4, .8, smooth(0, 1.8, v)), 1.08, run) * (1 - cr * .25), duty = lerp(.6, .36, run); if (v > .03) A.phase += sg * dt * Math.min(v / Sd * duty, 3);
    const p = A.phase, b = p * TAU, br = S(t * 1.9), stf = clamp((st.strafe || 0) / Math.max(v, .1), -1, 1), fw = Math.sqrt(1 - stf * stf);
    for (const [k, off, sd] of [['L', 0, 1], ['R', .5, -1]]) { const [z, y] = cyc(p + off, duty), i = CH[k]; o[i] += z * Sd * stf * a - sd * .035 * run + sd * gd * .06; o[i + 1] += y * lerp(.13, .34, run) * a; o[i + 2] += (z * Sd * fw - .08 * run) * a + sd * gd * .2 * (1 - a); o[CH[k + 'r']] = (y * lerp(.35, 1.1, run) - z * .55 * (1 - y)) * a; }
    o[1] += -.025 - .02 * a + (Math.abs(S(b)) * .05 - .02) * a * (1 + run) - cr * .3 - gd * .07 + br * .004; o[CH.pr] += .06 * a + run * .2 + cr * .3 + gd * .06; o[CH.pr + 1] += S(b + PI / 2) * .14 * a + gd * -.35; o[CH.pr + 2] += S(b) * .04 * a;
    o[CH.s] += cr * .25 + run * .06; o[CH.c] += br * .015 + cr * .12; o[CH.c + 1] += -S(b + PI / 2) * .28 * a + gd * .1; o[CH.h] += -cr * .55 - run * .2 + br * .01; o[CH.h + 1] += gd * .25;
    const s = S(b + PI / 2), wl = -o[1];
    // free left arm swings against the legs
    set(o, 'l', .3 - run * .05, .95 + run * .17 - s * .06 * a * (1 + run) - wl * .8, .06 - s * (.2 + run * .16) * a + run * .1 + cr * .25); o[CH.lf] = 1; set(o, 'lr', -.2 - run * .5, 0, 0);
    if (style === 'staff') {
      const c = Math.max(a * .9, cr), u = lerp(0, 1, c); set(o, 'r', -.33, lerp(1.02, .95 + run * .06, u) + s * .04 * a - wl * u, lerp(.2, .1, u) + s * (.12 + run * .12) * a); set(o, 'rr', lerp(.04, 1.42, u), lerp(0, .12, u), lerp(.05, 0, u));
      if (gd) { const e = CH.r; const T = [-.2, 1.08 - wl * .6, .3], R = [.95, .42, 0]; for (let i = 0; i < 3; i++) { o[e + i] = lerp(o[e + i], T[i], gd); o[CH.rr + i] = lerp(o[CH.rr + i], R[i], gd); } }
    } else { const am = st.aim || 0; set(o, 'r', lerp(-.16, -.13, am), lerp(1.08, 1.42, am) - wl * .7, lerp(.16, .17, am) + s * .03 * a); set(o, 'rr', lerp(.75, .02, am) + br * .01, lerp(.75, .05, am), 0); }
  };
}

// ---------- gorilla ----------
const g = o => makePose(o, GR); let GR;
export function gorillaClips(rest) {
  GR = rest; const Rst = g({ p: [0, -.03, 0] });
  const upright = { p: [0, .04, .1], pr: [-.62, 0, 0], s: [-.18, 0, 0], c: [-.12, 0, 0], h: [.75, 0, 0], L: [.27, .1, -.32], R: [-.27, .1, -.4] };
  const chest = (l, r, o = {}) => g({ ...upright, l: [.15, .74 - l * .12, .47 + l * .15], lr: [-1.9, -.9, 0], la: 1, r: [-.15, .74 - r * .12, .47 + r * .15], rr: [-1.9, .9, 0], ra: 1, jaw: .42, ...o });
  const swW = g({ p: [0, .02, -.08], pr: [-.42, -.35, 0], s: [-.1, -.2, 0], c: [-.05, -.45, .1], h: [.45, .7, 0], r: [-.78, 1.5, -.05], rr: [-1.4, -.4, 0], l: [.42, .17, .5], jaw: .3 });
  const swH = g({ p: [0, -.08, .2], pr: [-.1, .3, 0], s: [0, .22, 0], c: [.08, .5, -.1], h: [.05, -.5, 0], r: [.05, .75, 1.22], rr: [-1.1, .9, 0], l: [.5, .17, .5], jaw: .5, R: [-.26, .1, -.55] });
  const swE = g({ p: [0, -.1, .2], pr: [0, .4, 0], s: [0, .25, 0], c: [.1, .6, -.1], h: [.05, -.6, 0], r: [.62, .55, .75], rr: [-.8, 1.4, 0], l: [.5, .17, .5], jaw: .3, R: [-.26, .1, -.55] });
  const slW = g({ ...upright, p: [0, .1, .02], pr: [-.75, 0, 0], c: [-.3, 0, 0], h: [.6, 0, 0], l: [.24, 2.15, -.1], lr: [-2.4, 0, 0], r: [-.24, 2.15, -.1], rr: [-2.4, 0, 0], jaw: .5 });
  const slH = g({ p: [0, -.16, .32], pr: [.12, 0, 0], s: [.12, 0, 0], c: [.2, 0, 0], h: [-.3, 0, 0], l: [.24, .14, 1.12], lr: [-.3, 0, 0], r: [-.24, .14, 1.12], rr: [-.3, 0, 0], jaw: .5 });
  const roar = g({ p: [0, -.02, .02], pr: [-.12, 0, 0], c: [-.1, 0, 0], h: [-.15, 0, 0], jaw: .62, l: [.52, .17, .5], r: [-.52, .17, .5] });
  const crouch = g({ p: [0, -.16, -.12], pr: [.1, 0, 0], h: [-.15, 0, 0], jaw: .2, l: [.45, .17, .45], r: [-.45, .17, .45] });
  const leap = g({ p: [0, .1, .1], pr: [-.35, 0, 0], l: [.3, 1.35, .9], lr: [-1.6, 0, 0], r: [-.3, 1.35, .9], rr: [-1.6, 0, 0], L: [.24, .2, -.7], R: [-.24, .2, -.7], h: [.1, 0, 0], jaw: .5 });
  const hurt = g({ p: [0, -.05, -.16], pr: [-.2, .2, .1], c: [-.12, .25, .1], h: [-.2, .5, .2], jaw: .4, l: [.55, .3, .2] });
  const stag = g({ p: [0, -.22, -.1], pr: [.05, 0, .1], s: [.15, 0, 0], c: [.18, 0, .1], h: [.35, .2, .25], l: [.5, .17, .3], r: [-.3, .17, .55], jaw: .2 });
  const yieldP = g({ p: [0, -.32, -.05], pr: [.12, 0, 0], s: [.16, 0, 0], c: [.16, 0, 0], h: [.4, 0, 0], l: [.3, .08, .85], lr: [-1.4, 0, 0], r: [-.3, .08, .85], rr: [-1.4, 0, 0], L: [.32, .1, -.3], R: [-.32, .1, -.3] });
  const sit = (lh, rh, o = {}) => g({ p: [0, -.45, -.05], pr: [-.5, 0, 0], s: [-.06, 0, 0], c: [.04, 0, 0], h: [.5, 0, 0], L: [.34, .1, .1], Lr: [-.25, .3, 0], R: [-.34, .1, .1], Rr: [-.25, -.3, 0], l: lh, lr: [-.9, 0, 0], r: rh, rr: [-.9, 0, 0], ...o });
  const sA = sit([.42, .42, .3], [-.42, .42, .3]), sB = sit([.42, .42, .3], [-.2, .75, .52], { h: [.35, 0, 0] }), sC = sit([.42, .42, .3], [-.05, 1.02, .42], { h: [.42, 0, 0], jaw: .15, rr: [-1.8, .5, 0] });
  const throwW = g({ ...upright, c: [-.15, -.5, 0], r: [-.55, 1.9, -.2], rr: [-2, 0, 0], l: [.45, 1.1, .7], lr: [-1.4, 0, 0], jaw: .3 }), pickP = g({ p: [0, -.18, .1], pr: [.12, -.2, 0], r: [-.35, .12, .8], h: [-.1, -.2, 0] });
  const throwH = g({ ...upright, p: [0, .0, .25], pr: [-.35, .2, 0], c: [.15, .5, 0], h: [.35, -.4, 0], r: [-.1, 1.25, 1.2], rr: [-1.2, 0, 0], l: [.55, .7, .2], jaw: .5 });
  const bow = g({ p: [0, -.12, -.02], pr: [.14, 0, 0], c: [.12, 0, 0], h: [.45, 0, 0], r: [-.33, .17, .6] });
  const C = {
    swipeR: { len: 1.0, keys: [[0, Rst], [.42, swW], [.5, swW], [.62, swH, 'in'], [.74, swE, 'out'], [1, Rst]] },
    slam: { len: 1.5, keys: [[0, Rst], [.55, slW, 'out'], [.72, slW], [.86, slH, 'in'], [1.15, slH], [1.5, Rst]] },
    leap: { len: 1.35, keys: [[0, Rst], [.35, crouch], [.45, crouch], [.6, leap, 'out'], [.82, leap], [.95, slH, 'in'], [1.15, slH], [1.35, Rst]] },
    throw: { len: 1.7, keys: [[0, Rst], [.35, pickP], [.5, pickP], [.95, throwW], [1.1, throwW], [1.24, throwH, 'in'], [1.7, Rst]] },
    roar: { len: 1.7, keys: [[0, Rst], [.3, crouch], [.5, roar, 'out'], [1.3, roar], [1.7, Rst]], fn: (o, t) => { if (t > .4 && t < 1.4) { o[CH.h + 1] += S(t * 34) * .05; o[CH.jaw] += S(t * 47) * .05; } } },
    hurt: { len: .42, keys: [[0, hurt], [.1, hurt], [.42, Rst]] },
    stagger: { len: 2.6, keys: [[0, hurt], [.25, stag], [2.2, stag], [2.6, Rst]], fn: (o, t) => { o[CH.pr + 2] += S(t * 5) * .06; } },
    brace: { len: .5, loop: true, keys: [[0, crouch], [.5, crouch]], fn: (o, t) => { o[0] += S(t * 60) * .008; } },
    yield: { len: 1.2, hold: true, keys: [[0, hurt], [.5, stag], [1.2, yieldP]], fn: (o, t) => { o[1] += S(t * 2.6) * .012; } },
    sit: { len: 9, loop: true, keys: [[0, sA], [2.4, sA], [3.3, sB], [4.1, sC], [5, sC], [5.6, sB], [6.2, sC], [7, sC], [8, sA], [9, sA]], fn: (o, t) => { o[CH.c] += S(t * 1.6) * .02; o[CH.h + 1] += S(t * .5) * .2; o[CH.jaw] += Math.max(0, S(t * 9)) * .1 * (o[CH.r + 1] > .7 ? 1 : 0); } },
    bow: { len: 2.6, keys: [[0, Rst], [.8, bow], [1.9, bow], [2.6, Rst]] },
    cower: { len: 2, loop: true, keys: [[0, crouch], [2, crouch]], fn: (o, t) => { o[0] += S(t * 38) * .006; o[CH.h] += .4; } },
  };
  C.swipeL = { len: 1.0, keys: C.swipeR.keys.map(k => [k[0], mirror(k[1]), k[2]]) };
  C.combo = { len: 2.15, keys: [[0, Rst], [.38, swW], [.46, swW], [.58, swH, 'in'], [.68, swE, 'out'], [.88, mirror(swW)], [.94, mirror(swW)], [1.06, mirror(swH), 'in'], [1.16, mirror(swE), 'out'], [1.45, slW, 'out'], [1.55, slW], [1.68, slH, 'in'], [1.85, slH], [2.15, Rst]] };
  const cb = [[0, Rst], [.4, chest(1, 0)]]; for (let i = 0; i < 12; i++) cb.push([.5 + i * .11, i % 2 ? chest(1, 0) : chest(0, 1), 'lin']); cb.push([2.2, Rst]);
  C.chestbeat = { len: 2.2, keys: cb }; C.drum = { len: .44, loop: true, keys: [[0, chest(1, 0)], [.22, chest(0, 1)], [.44, chest(1, 0)]] };
  return C;
}

// ---------- leopard ----------
export function leopardClips(rest) {
  const p = o => makePose(o, rest), R = p({}), cr = p({ p: [0, -.24, -.06], pr: [-.05, 0, 0], h: [.05, 0, 0], jaw: .15 }), up = p({ p: [0, .12, .12], pr: [-.4, 0, 0], l: [.13, .85, .72], lr: [-1.2, 0, 0], r: [-.13, .85, .72], rr: [-1.2, 0, 0], L: [.115, .25, -.85], R: [-.115, .25, -.85], jaw: .75, h: [.2, 0, 0] });
  const sw = p({ p: [0, .02, .05], pr: [-.3, .3, 0], r: [-.35, .95, .4], rr: [-1.4, 0, 0], jaw: .6 }), sh = p({ p: [0, -.04, .12], pr: [-.05, -.2, 0], r: [.2, .35, .85], rr: [-.9, .8, 0], jaw: .7 }), hu = p({ p: [0, -.08, -.12], pr: [-.1, .3, .2], h: [-.3, .5, .2], jaw: .6 }), dn = p({ p: [.05, -.5, 0], pr: [0, 0, 1.35], h: [.2, 0, .1], l: [.5, .2, .55], r: [.35, .08, .6], L: [.5, .2, -.75], R: [.35, .06, -.8] });
  return {
    pounce: { len: 1.25, keys: [[0, R], [.35, cr], [.55, cr], [.66, up, 'out'], [.9, up], [1.02, cr], [1.25, R]] }, claw: { len: .7, keys: [[0, R], [.28, sw], [.34, sw], [.43, sh, 'in'], [.7, R]] },
    hurt: { len: .35, keys: [[0, hu], [.08, hu], [.35, R]] }, down: { len: .6, hold: true, keys: [[0, hu], [.6, dn]] }, growl: { len: 1.4, keys: [[0, R], [.3, cr], [1.1, cr], [1.4, R]], fn: (o, t) => { o[CH.jaw] += .4 * smooth(.2, .4, t) * (1 - smooth(1, 1.3, t)); } },
    stagger: { len: 1.4, keys: [[0, hu], [.3, cr], [1.1, cr], [1.4, R]] },
  };
}

// ---------- people ----------
export function humanClips(rest) {
  const p = o => makePose({ lf: 1, ...o }, rest), F = { L: [.15, .09, .34], R: [-.17, .09, -.26], Rr: [.25, -.4, 0] }, N = p({ p: [0, -.09, 0], pr: [.08, -.3, 0], h: [0, .25, 0], r: [-.2, 1.05, .3], rr: [.95, .42, 0], ...F });
  const w = o => p({ p: [0, -.1, .02], ...F, ...o });
  const a1w = w({ pr: [.05, -.45, 0], c: [0, -.65, 0], h: [0, .9, 0], r: [-.42, 1.35, -.12], rr: [1.25, -2.1, 0] }), a1h = w({ p: [0, -.16, .12], pr: [.18, .1, 0], c: [.05, .3, 0], h: [0, -.3, 0], r: [-.06, 1.12, .55], rr: [1.62, .15, 0] }), a1e = w({ p: [0, -.15, .12], pr: [.15, .3, 0], c: [.05, .65, 0], h: [0, -.7, 0], r: [.28, 1.05, .32], rr: [1.65, 1.75, 0] });
  const a2w = w({ p: [0, -.14, .08], pr: [.1, .35, 0], c: [0, .7, 0], h: [0, -.8, 0], r: [.25, 1.35, .22], rr: [1.2, 2.3, 0] }), a2h = w({ p: [0, -.16, .16], pr: [.18, 0, 0], c: [.05, -.1, 0], h: [0, .1, 0], r: [-.05, 1.15, .56], rr: [1.6, 0, 0] }), a2e = w({ p: [0, -.14, .15], pr: [.12, -.35, 0], c: [0, -.5, 0], h: [0, .7, 0], r: [-.5, 1.1, .15], rr: [1.6, -1.8, 0] });
  const ovw = w({ p: [0, -.02, -.05], pr: [-.12, -.15, 0], c: [-.2, -.15, 0], h: [.25, .2, 0], r: [-.16, 1.82, -.08], rr: [-1.0, 0, 0] }), ovh = w({ p: [0, -.28, .26], pr: [.42, 0, 0], c: [.25, 0, 0], h: [-.4, 0, 0], r: [-.08, .82, .62], rr: [1.95, 0, 0], L: [.16, .09, .52], R: [-.17, .12, -.38] });
  const blk = w({ p: [0, -.14, -.04], pr: [.12, 0, 0], r: [-.34, 1.42, .36], rr: [1.57, 1.45, 0], h: [.1, 0, 0] }), tuck = p({ p: [0, -.38, 0], pr: [.7, 0, 0], s: [.5, 0, 0], c: [.3, 0, 0], h: [.6, 0, 0], l: [.2, .7, .4], r: [-.2, .7, .4], rr: [1.4, 1.2, 0], L: [.13, .22, .12], R: [-.13, .22, .12], Lr: [.4, 0, 0], Rr: [.4, 0, 0] });
  const hu = w({ p: [0, -.08, -.14], pr: [-.2, .2, .1], c: [-.2, .3, 0], h: [-.2, -.2, .2], r: [-.45, 1.0, -.05], rr: [1.2, -.8, 0], l: [.42, 1.1, .3] }), kn = p({ p: [0, -.46, 0], pr: [.35, 0, 0], s: [.25, 0, 0], h: [.2, 0, 0], L: [.15, .09, .3], R: [-.14, .1, -.42], Rr: [.9, 0, 0], l: [.14, .55, .52], r: [-.16, .55, .5], rr: [1.5, 1.5, 0] });
  const dn = p({ p: [0, -.85, -.1], pr: [-1.45, 0, .1], h: [.1, .4, 0], l: [.55, .1, .5], r: [-.6, .1, .4], rr: [1.5, .8, 0], L: [.16, .1, .75], R: [-.2, .12, .7], Lr: [-1.2, 0, 0], Rr: [-1.2, 0, 0] }), dk = p({ r: [-.33, 1, .15], rr: [.1, 0, 0], l: [.06, 1.55, .2], lr: [-1.5, 0, 0], h: [-.3, 0, 0], L: [.12, .09, .1] });
  const bt = (l, r) => p({ p: [0, -.05, 0], c: [-.12, 0, 0], h: [-.15, 0, 0], l: [.09, 1.32, .16 + l * .16], r: [-.09, 1.32, .16 + r * .16], rr: [.2, 0, 1.4], L: [.2, .09, 0], R: [-.2, .09, 0] });
  const thW = w({ pr: [.05, -.6, 0], c: [0, -.5, 0], h: [0, 1, 0], r: [-.35, 1.25, -.2], rr: [1.57, 0, 0] }), thH = w({ p: [0, -.18, .22], pr: [.2, .2, 0], c: [0, .5, 0], h: [0, -.6, 0], r: [.02, 1.25, .68], rr: [1.57, 0, 0] });
  const bW = w({ pr: [0, -.4, 0], c: [-.05, -.4, 0], h: [0, .7, 0], r: [-.35, 1.75, .0], rr: [-.6, 0, 0], l: [.2, 1.2, .35] }), bH = w({ p: [0, -.12, .15], pr: [.2, .2, 0], c: [.05, .4, 0], h: [0, -.5, 0], r: [.05, 1.0, .58], rr: [1.5, .5, 0], l: [.35, 1.05, .0] });
  return {
    light1: { len: .56, two: 1, keys: [[0, N], [.13, a1w, 'out'], [.22, a1h, 'in'], [.31, a1e, 'out'], [.38, a1e], [.56, N]] }, light2: { len: .56, two: 1, keys: [[0, a1e], [.13, a2w, 'out'], [.22, a2h, 'in'], [.31, a2e, 'out'], [.38, a2e], [.56, N]] },
    light3: { len: .78, two: 1, keys: [[0, a2e], [.22, ovw, 'out'], [.27, ovw], [.36, ovh, 'in'], [.52, ovh], [.78, N]] }, heavy: { len: 1.12, two: 1, keys: [[0, N], [.24, thW], [.4, ovw, 'out'], [.52, ovw], [.62, ovh, 'in'], [.86, ovh], [1.12, N]] },
    finisher: { len: 1.5, two: 1, keys: [[0, N], [.2, thW], [.3, thH, 'in'], [.42, thH], [.72, ovw, 'out'], [.88, ovw], [.98, ovh, 'in'], [1.25, ovh], [1.5, N]] },
    block: { len: 1, loop: true, two: 1, keys: [[0, blk], [1, blk]] }, parry: { len: .32, two: 1, keys: [[0, blk], [.08, w({ p: [0, -.12, .12], pr: [.1, 0, 0], r: [-.36, 1.5, .55], rr: [1.57, 1.45, 0] }), 'out'], [.32, blk]] },
    roll: { len: .56, keys: [[0, tuck], [.42, tuck], [.56, N]] }, hurt: { len: .45, keys: [[0, hu], [.14, hu], [.45, N]] }, knock: { len: 1.25, keys: [[0, hu], [.28, dn], [.7, dn], [1.05, kn], [1.25, N]] }, down: { len: .6, hold: true, keys: [[0, hu], [.55, dn], [.6, dn]] },
    kneel: { len: 1, loop: true, keys: [[0, kn], [1, kn]], fn: (o, t) => { o[CH.l] += S(t * 11) * .03; o[CH.r + 1] += S(t * 9) * .02; } }, drink: { len: 1.1, keys: [[0, N], [.25, dk], [.85, dk], [1.1, N]] }, chestbeat: { len: 1.8, keys: [[0, N], [.2, bt(1, 0)], ...[...Array(10)].map((_, i) => [.32 + i * .12, i % 2 ? bt(1, 0) : bt(0, 1), 'lin']), [1.8, N]] },
    bat: { len: .85, keys: [[0, N], [.32, bW], [.4, bW], [.5, bH, 'in'], [.62, bH], [.85, N]] }, bash: { len: 1.3, keys: [[0, N], [.55, bW], [.7, bW], [.82, bH, 'in'], [1, bH], [1.3, N]] }, stagger: { len: 1.6, keys: [[0, hu], [.3, kn], [1.3, kn], [1.6, N]] }, wade: { len: 1, loop: true, keys: [[0, N], [1, N]] },
  };
}
