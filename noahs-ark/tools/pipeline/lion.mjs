// Stage 1, fusion: lion anatomy measured from a side photograph and Blainville's skeleton plate, fused into one surface.
//   node lion.mjs out.bin [cells]
import { Sculpt } from '../../js/world/sdf.js'; import { headFrame } from '../../js/world/bodies.js'; import fs from 'fs';
const C = '#c69a62', s = new Sculpt(); s.floor = true; s.soft = .01; const F = (a, u, x) => [x, u, a], mix = (a, b, t) => a + (b - a) * t;
// ---- trunk [z, top, bottom, half-width]
s.cage([[.80, .86, .62, .09], [.70, 1.0, .52, .145], [.56, 1.09, .47, .178], [.38, 1.085, .455, .2], [.16, 1.05, .468, .212], [-.08, 1.045, .5, .2], [-.27, 1.065, .56, .172], [-.44, 1.09, .61, .168], [-.6, 1.075, .67, .16], [-.74, 1.01, .73, .125], [-.84, .93, .8, .065]].reverse(), F, C, 0, .06, { end: [.6, .6] });
s.both(q => { const e = (y, z, x, ry, rz, rx, k = .06, r = null) => s.ell([q * x, y, z], [rx, ry, rz], C, 0, k, r && [r[0], (r[1] || 0) * q, (r[2] || 0) * q]);
  e(.93, .5, .125, .15, .085, .05, .09, [-.42, 0, .16]); e(.84, .56, .15, .14, .085, .055, .06, [-.35, 0, 0]);  // shoulder blade, its muscles
  e(.72, .66, .125, .1, .075, .065, .06); e(.66, .46, .15, .125, .095, .05, .06, [.55, 0, 0]);                      // point of shoulder, triceps
  e(1.0, -.5, .09, .06, .1, .055, .08); e(.86, -.6, .125, .17, .15, .062, .07, [.3, 0, 0]); e(.74, -.5, .135, .15, .13, .05, .06, [.45, 0, 0]); // hip bone, gluteal, thigh
  e(.62, -.2, .1, .07, .2, .07, .07, [-.18, 0, 0]); e(.62, -.36, .115, .1, .1, .03, .06, [-.5, 0, 0]);            // belly wall, flank fold
  e(.66, .7, .055, .11, .07, .07, .09); });
s.carve(() => s.both(q => { s.ell([q * .222, .8, .3], [.024, .2, .055], C, 0, .1, [-.25, 0, 0]); s.ell([q * .205, .8, -.3], [.026, .15, .07], C, 0, .1, [.35, 0, 0]); s.ell([q * .2, .7, -.79], [.03, .12, .03], C, 0, .06, [.2, 0, 0]); for (let i = 0; i < 5; i++) s.cap([q * .218, .86 - i * .012, .2 - i * .062], [q * .222, .6, .12 - i * .06], .004, .005, C, 0, .035); }));
// ---- legs: [height, front z, back z, half-width]
const limb = (rows, x, p, q, k) => { const m = rows.map(r => [-r[0], r[1], r[2], r[3]]); s.cage(m, (a, u, v) => [x * q + v, -a, u], C, p, k * 1.5, { end: [.8, .3] }); };
for (const q of [1, -1]) {
  const f = q > 0 ? 1 : 2, h = q > 0 ? 3 : 4; s.pivot(f, [.135 * q, .72, .5], .72); s.pivot(h, [.125 * q, .84, -.6], .84);
  limb([[.9, .58, .46, .03], [.76, .655, .4, .062], [.64, .655, .38, .078], [.54, .625, .385, .075], [.45, .602, .425, .066], [.34, .588, .458, .055], [.24, .58, .476, .049], [.17, .583, .478, .052], [.12, .592, .486, .052], [.07, .62, .49, .056], [.03, .63, .49, .058]], .138, f, q, .05);
  s.ell([.145 * q, .55, .4], [.035, .045, .04], C, f, .04); s.ell([.142 * q, .45, .56], [.045, .1, .045], C, f, .04, [.1, 0, 0]); s.ell([.14 * q, .185, .476], [.018, .028, .018], C, f, .02); // elbow, forearm muscle, carpal pad
  limb([[1.0, -.52, -.66, .03], [.92, -.44, -.76, .062], [.8, -.345, -.835, .095], [.69, -.315, -.82, .093], [.59, -.34, -.785, .077], [.5, -.43, -.775, .06], [.42, -.525, -.79, .048], [.35, -.605, -.822, .041], [.295, -.655, -.842, .041], [.22, -.69, -.812, .039], [.14, -.692, -.798, .041], [.08, -.665, -.798, .047], [.03, -.655, -.795, .05]], .128, h, q, .05);
  s.ell([.13 * q, .6, -.365], [.05, .055, .045], C, h, .04); s.ell([.13 * q, .325, -.822], [.022, .035, .024], C, h, .025); s.carve(() => { for (const e of [1, -1]) s.cap([(.128 + e * .043) * q, .44, -.755], [(.128 + e * .038) * q, .33, -.775], .008, .008, C, h, .022); }); // knee, heel, hollow before the tendon
  for (const [p, x, z, w] of [[f, .142, .572, 1.2], [h, .132, -.71, 1.08]]) { // paws: pad, four knuckled toes, sheathed claws
    s.ell([x * q, .055, z + .035], [.062 * w, .05, .075 * w], C, p, .03); for (let i = 0; i < 4; i++) { const t = i - 1.5, tx = x * q + t * .034 * w, tz = z + .1 * w - Math.abs(t) * .017 * w; s.cap([tx * .6 + x * q * .4, .075, z + .035], [tx, .058 - Math.abs(t) * .003, tz], .024 * w, .0255 * w, C, p, .012); s.ell([tx, .036, tz + .021 * w], [.0195 * w, .024 * w, .024 * w], C, p, .01); s.horn([[tx, .044 * w, tz + .036 * w], [tx, .043 * w, tz + .048 * w], [tx, .03 * w, tz + .053 * w]], .0055, .001, '#2a211a', p, { seg: 5, sides: 6 }); }
    s.carve(() => { for (let i = 0; i < 3; i++) { const tx = x * q + (i - 1) * .034 * w; s.cap([tx, .1, z + .08 * w], [tx, .02, z + .128 * w], .0035, .0045, '#8a6a44', p, .012); } }); }
}
// ---- neck and head
s.pivot(5, [0, .9, .66], .4); s.cage([[.5, .16, -.2, .13], [.62, .165, -.2, .14], [.74, .155, -.19, .14], [.86, .14, -.17, .135], [.98, .12, -.15, .13]], (a, u, x) => [x, .905 + (a - .6) * .24 + u, a - u * .24], C, 5, .08);
const h = headFrame(s, [0, 1.02, .885], .42, .45), e = (f, v, x, a, b, c, k = .02, r) => h.b(f, v, x, a, b, c, C, k, r), m = (f, v, a, b, c, k = .02, r) => h.e(f, v, 0, a, b, c, C, k, r);
// skull and muzzle: flat forehead, straight nose, square deep muzzle about half as wide as the face
h.cage([[-.08, .16, -.2, .2], [.06, .235, -.26, .275], [.2, .265, -.3, .305], [.34, .25, -.31, .3], [.45, .205, -.31, .262], [.54, .165, -.31, .225], [.65, .138, -.31, .195], [.76, .116, -.305, .18], [.86, .098, -.295, .17], [.93, .075, -.27, .152]], C, .025, { end: [.6, .22] });
s.both(q => h.c([.38, .2, q * .034], [.85, .07, q * .04], .052, .052, C, .02));                                  // broad flat bridge of the nose
e(.415, .172, .125, .085, .034, .06, .035, [.2, .3, .25]); e(.36, -.02, .2, .17, .09, .08, .08, [.1, .35, 0]); e(.2, -.12, .21, .17, .14, .08, .08); // brow, cheekbone, jaw muscle
e(.795, -.1, .096, .115, .105, .1, .012, [.1, .15, 0]); e(.63, -.1, .12, .11, .11, .07, .05); m(.83, -.27, .095, .07, .098, .014); m(.56, -.27, .22, .05, .11, .05); // whisker pads, chin, lower jaw
s.with({ gl: .5 }, () => { m(.888, .072, .036, .033, .085, .009); s.both(q => { h.c([.912, .058, 0], [.89, .054, q * .08], .031, .024, C, .008); h.c([.915, .05, q * .02], [.915, -.012, 0], .026, .014, C, .008); }); });
const solid = s.P.slice(), skinAt = (a, b, d = 0) => { let t = 0; const g = x => a.map((v, i) => v + (b[i] - v) * x); for (let i = 0; i < 400; i++) { if (s.f(solid, ...g(t)) < 0) break; t += .0025; } const L = Math.hypot(...a.map((v, i) => b[i] - v)); return g(t + d / L); }; // first point of skin on the way from a to b
const line = (P, r, col, k, d = 0) => { const Q = P.map(([f, v, x]) => skinAt(h.P(f + (x ? .06 : .3), v, x * 3 + (x ? 0 : .0)), h.P(f - .3, v, x * .2), d)); for (let i = 0; i < Q.length - 1; i++) s.cap(Q[i], Q[i + 1], r[Math.min(i, r.length - 1)] * h.l, r[Math.min(i + 1, r.length - 1)] * h.l, col, 5, k * h.l); return Q; };
s.carve(() => { line([[.95, -.02, 0], [.94, -.07, 0], [.93, -.135, 0]], [.006, .007, .009], '#3a201a', .014);
  s.both(q => { line([[.92, -.135, 0], [.92, -.165, .03 * q], [.9, -.19, .07 * q], [.82, -.208, .12 * q], [.72, -.2, .15 * q], [.6, -.165, .18 * q]], [.008, .009, .0095, .0095, .009, .004], '#2a1612', .02);
    const n = [[.94, .034, .03 * q], [.92, .042, .06 * q], [.88, .056, .09 * q]].map(P => skinAt(h.P(P[0] + .2, P[1], P[2] * 1.2), h.P(P[0] - .3, P[1], P[2]))); s.cap(n[0], n[1], .0085, .0065, '#1a0f0c', 5, .002); s.cap(n[1], n[2], .0065, .0025, '#1a0f0c', 5, .002);
    s.ell(h.P(.505, .11, q * .15), [.05 * h.l, .034 * h.l, .06 * h.l], C, 5, .015, [.42, q * .5, q * -.2]); }); });
// eyes: almond openings, set back under a slanting upper lid
s.both(q => { s.eye(h.P(.452, .108, q * .139), .0205, h.dir(.94, -.1, q * .34), '#a87420', 5, { k: .88, white: '#1a100a' }); const L = (a, b, r1, r2) => h.c([a[0], a[1], a[2] * q], [b[0], b[1], b[2] * q], r1, r2, C, .006);
  L([.522, .082, .088], [.512, .132, .118], .008, .011); L([.512, .132, .118], [.468, .152, .158], .011, .0125); L([.468, .152, .158], [.425, .122, .185], .0125, .009); L([.522, .078, .088], [.5, .066, .128], .008, .0105); L([.5, .066, .128], [.425, .11, .185], .0105, .009); });
// ears: rounded cups set wide and low
s.both(q => { const c = h.P(.02, .23, q * .262), r = [-.05, .5 * q, -.6 * q]; s.ell(c, [.053, .058, .02], C, 5, .02, r); s.cap(h.P(.07, .15, q * .2), c, .034, .032, C, 5, .03); s.carve(() => s.ell([c[0] + .012 * q, c[1] - .002, c[2] + .021], [.038, .043, .02], '#7a5a42', 5, .008, r)); });
// ---- tail
const T = [[0, .96, -.78], [0, .93, -.9], [0, .8, -.98], [0, .62, -1.025], [0, .45, -1.05], [0, .32, -1.08], [0, .24, -1.14]]; s.pivot(6, T[0], .9); s.chain(T, [.042, .034, .028, .024, .021, .018, .016], C, 6, .003);
const reg = process.argv[4]; if (reg === 'head') s.clip = [[-1, .5, .77], [1, 2, 2]]; if (reg === 'body') s.clip = [[-1, 0, -2], [1, 2, .84]]; // meshed apart: the face needs cells of two millimetres
if (reg) { const zc = q => { q.g.computeBoundingBox(); return q.g.boundingBox.getCenter(new (Object.getPrototypeOf(q.g.boundingBox.min).constructor)()).z; }; s.hard = s.hard.filter(q => (zc(q) > .8) === (reg === 'head')); }
const o = s.raw(+(process.argv[3] || 200), true), n = o.p.length / 3, H = Buffer.from(new Uint32Array([n, o.i.length, o.hs, o.hv]).buffer); fs.writeFileSync(process.argv[2], Buffer.concat([H, ...[new Float32Array(o.p), new Float32Array(o.n), new Float32Array(o.c), new Float32Array(o.a), new Uint32Array(o.i)].map(a => Buffer.from(a.buffer))])); console.log(n, 'verts', o.i.length / 3, 'tris');
