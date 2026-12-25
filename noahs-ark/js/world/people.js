// People. One rig for everyone: arms 1-2 hang from the shoulder, legs 3-4 from the hip, 5 is head and neck.
// SubD cages give skull, chest, limbs and sleeves; the faces, hands and drapery are sculpted; the tools are NURBS solids.
import { Sculpt } from './sdf.js';
import { revolve, sweep, skin } from './nurbs.js';
const mix = (a, b, t) => a + (b - a) * t;

export function person({ robe = '#d9ccb0', mantle = null, hair = '#3a2618', beard = null, skin: sk = '#b5805a', veil = null, bulk: b = 1, tools = false, trim = null, hem = .15, long = .5, sash = '#6a4426', age = 0 }) {
  const s = new Sculpt(), w = !!veil, up = (a, u, x) => [x, a, u], SX = (w ? .175 : .2) * b; s.floor = true; s.soft = .005;
  s.pivot(1, [SX, 1.4, 0], .56); s.pivot(2, [-SX, 1.4, 0], .56); s.pivot(3, [.1, .85, 0], .85); s.pivot(4, [-.1, .85, 0], .85); s.pivot(5, [0, 1.46, -.01], .13);
  const flesh = f => s.with({ gl: .14, fur: 0, ly: 1 }, f), cover = f => s.with({ ly: 2 }, f); // skin, and hair or veil

  // ---- tunic: chest cage, then a folded skirt
  s.cage([[.94, .115 * b, -.115 * b, .16 * b], [1.06, .11 * b, -.11 * b, .152 * b], [1.2, .13 * b, -.12 * b, .172 * b], [1.32, .125 * b, -.12 * b, .185 * b], [1.4, .09 * b, -.095 * b, .158 * b], [1.45, .068, -.082, .1], [1.49, .052, -.07, .066]], up, robe, 0, .04, { end: [.5, .3] });
  if (w) s.both(q => s.ell([q * .062, 1.235, .085], [.062, .066, .052], robe, 0, .05)); else s.both(q => s.ell([q * .075 * b, 1.29, .085 * b], [.075 * b, .055, .04 * b], robe, 0, .05));
  s.robe([0, 0, 0], [[1.05, .148 * b], [.86, .182 * b], [.6, .212 * b], [Math.min(.4, hem + .16), .238 * b], [hem, (hem > .3 ? .245 : .27) * b]], .9, 9, .17, robe, 0, .03, b * 7);
  s.carve(() => s.ell([0, hem - .03, 0], [.215 * b, .1, .19 * b], '#5a4a3a', 0, .02)); // hollow under the hem
  // woven stripe above the hem
  s.band = trim ? { y: [hem + .025, hem + .06], c: trim } : null;
  // sash with a knot and two hanging ends
  s.cage([[.985, .128 * b, -.126 * b, .172 * b], [1.01, .133 * b, -.13 * b, .176 * b], [1.05, .13 * b, -.128 * b, .172 * b], [1.07, .125 * b, -.123 * b, .167 * b]], up, sash, 0, .006, { end: [.3, .3] }); s.carve(() => s.both(q => s.cap([-.17 * b * q, 1.02, .07], [0, 1.03 + q * .01, .137 * b], .003, .003, sash, 0, .01)));
  s.ell([.05, 1.02, .136 * b], [.024, .024, .018], sash, 0, .008); s.with({ sq: 1.9 }, () => { s.cap([.026, 1.01, .14 * b], [.02, .8, .178 * b], .009, .012, sash, 0, .006); s.cap([.032, 1.01, .14 * b], [.044, .74, .19 * b], .009, .012, sash, 0, .006); });
  // neckline: a slit in the tunic with the chest beneath
  s.carve(() => { s.cap([0, 1.5, -.01], [0, 1.47, .03], .055, .056, robe, 0, .012); s.cap([0, 1.46, .07], [0, 1.37, .13 * b], .034, .006, robe, 0, .01); }); flesh(() => { s.ell([0, 1.42, .0], [.13 * b, .06, .066 * b], sk, 0, .04); s.ell([0, 1.37, .035 * b], [.09, .07, .07 * b], sk, 0, .04); });

  // ---- mantle: pleats over the left shoulder, across the chest, and a cape falling behind
  if (mantle && !w) { const B = b, P = 6; for (let i = 0; i < P; i++) { const t = i / (P - 1) - .5, o = t * .15; s.chain([[(.115 + t * .1) * B, 1.455 - Math.abs(t) * .02 - (t > 0 ? t * .05 : 0), -.01], [(.105 + t * .1) * B, 1.36 + o * .1, .098 * B], [(.02 + t * .06) * B, 1.21 + o, .143 * B], [-.09 * B, 1.1 + o, .128 * B], [-.172 * B, 1.03 + o, .03]], [.02, .021, .02, .02, .024].map(v => v * B), mantle, 0, .014); s.chain([[-.172 * B, 1.03 + o, .03], [-.12 * B, 1.09 + o * 1.1, -.12 * B], [.02 * B, 1.24 + o, -.142 * B], [(.115 + t * .1) * B, 1.455 - Math.abs(t) * .02 - (t > 0 ? t * .05 : 0), -.01]], [.024, .024, .022, .02].map(v => v * B), mantle, 0, .02); }
    const n = 7, bot = Math.max(.24, hem + .1); for (let i = 0; i < n; i++) { const t = i / (n - 1), x = mix(.2, -.05, t) * B, z = -.13 * B; s.chain([[mix(.17, .04, t) * B, 1.42, -.05], [x, 1.2, z - .01], [x * 1.08, .8, z - .05 - (i % 2) * .012], [x * 1.18, bot + (i % 3) * .02, z - .085 - (i % 2) * .02]], [.024, .026, .028, .03].map(v => v * B), mantle, 0, .022); }
    s.chain([[.19 * B, 1.42, .0], [.215 * B, 1.2, -.04], [.235 * B, .8, -.05], [.25 * B, bot, -.06]], [.024, .03, .03, .034], mantle, 0, .03); }

  // ---- head
  const f = w ? .96 : 1, Y = y => 1.565 + (y - 1.565) * 1.06, O = .012, face = () => {
    s.cage([[1.44, .048, -.07, .062 * b], [1.5, .042, -.064, .05 * b], [1.56, .04, -.066, .05 * b], [1.62, .03, -.07, .055]], (a, u, x) => [x, a, u - .006], sk, 5, .02, { end: [.3, .3] });
    s.cage([[1.548, .094, .045, .02], [1.566, .099, .0, .042], [1.592, .1, -.045, .061], [1.63, .099, -.085, .071], [1.67, .098, -.1, .0765], [1.71, .1, -.106, .079], [1.75, .092, -.104, .077], [1.785, .066, -.085, .062], [1.808, .03, -.05, .034]].map(r => [Y(r[0]), r[1], r[2], r[3] * f]), (a, u, x) => [x, a, u + O], sk, 5, .02, { end: [.5, .4] });
    const e = (x, y, z, rx, ry, rz, k = .012, r) => s.ell([x, Y(y), z + O], [rx, ry, rz], sk, 5, k, r);
    s.both(q => { e(q * .047, 1.648, .07, .023, .017, .02, .02); e(q * .031, 1.716, .088, .028, .008, .014, .014, [0, 0, q * -.12]); if (!w) e(q * .055, 1.592, .02, .02, .022, .035, .02); }); // cheekbone, brow, jaw
    s.carve(() => s.both(q => s.ell([q * .032, Y(1.69), .113 + O], [.0225, .0125, .0205], sk, 5, .014)));
    s.cap([0, Y(1.702), .098 + O], [0, Y(1.652), .122 + O], .0088, .0125, sk, 5, .012); e(0, 1.648, .118, .0125, .0095, .0125, .006); s.both(q => e(q * .0115, 1.645, .107, .0078, .0078, .0095, .006)); s.carve(() => s.both(q => s.ell([q * .0065, Y(1.637), .117 + O], [.0036, .003, .005], '#3a1a10', 5, .002)));
    const lip = w ? '#b06254' : '#95594a'; s.with({ gl: .3 }, () => { s.both(q => s.cap([q * .003, Y(1.6195), .1035 + O], [q * .0245, Y(1.6145), .089 + O], .0052, .0024, lip, 5, .005)); s.ell([0, Y(1.609), .101 + O], [.0195, .0052, .009], lip, 5, .006); }); s.carve(() => s.both(q => s.cap([0, Y(1.6145), .111 + O], [q * .027, Y(1.6145), .092 + O], .0011, .0008, '#4a1f18', 5, .002)));
    s.both(q => { s.eye([q * .0318, Y(1.688), .0808 + O], .0148, [q * .06, .0, 1], '#4a2a14', 5, { white: '#b9aa9a', k: .72 }); s.ell([q * .0325, Y(1.688) + .0098, .0838 + O], [.021, .0072, .0148], sk, 5, .004, [.3, 0, q * -.12]); s.ell([q * .0325, Y(1.688) - .0112, .0825 + O], [.0195, .0058, .0138], sk, 5, .005); s.paint(() => s.cap([q * .017, Y(1.688) + .0042, .0965 + O], [q * .049, Y(1.688) + .0036, .088 + O], .0024, .0024, '#24140e', 5, .0012)); // lash line
      s.with({ fur: 0 }, () => s.cap([q * .015, Y(1.7185), .1035 + O], [q * .0525, Y(1.719), .087 + O], .0052 + (w ? -.0016 : 0), .003, beard || (w ? '#2a1a12' : hair), 5, .003)); // eyebrow
      s.ell([q * .081 * f, Y(1.668), -.004 + O], [.009, .031, .019], sk, 5, .008, [-.18, q * .45, 0]); s.carve(() => s.ell([q * .089 * f, Y(1.67), .003 + O], [.005, .019, .0095], '#7a4a36', 5, .004, [-.18, q * .45, 0])); });
    if (age) s.carve(() => { for (let i = 0; i < 2; i++) s.cap([-.035, Y(1.738) + i * .014, .1 + O - i * .004], [.035, Y(1.738) + i * .014, .1 + O - i * .004], .0012, .0012, sk, 5, .006); s.both(q => s.cap([q * .018, Y(1.645), .108 + O], [q * .035, Y(1.612), .09 + O], .002, .0015, sk, 5, .008)); });
  }; flesh(face);
  const Z = z => z + O;
  cover(() => { if (veil) { // a folded head cloth
    s.with({ fur: 0 }, () => { s.cage([[1.60, .02, -.108, .1], [1.66, .052, -.128, .102], [1.72, .078, -.13, .1], [1.77, .078, -.12, .092], [1.81, .045, -.09, .065], [1.83, .0, -.045, .03]].map(r => [Y(r[0]), ...r.slice(1)]), (a, u, x) => [x, a, u + O], veil, 5, .012, { end: [.3, .5] });
      s.both(q => { for (let i = 0; i < 4; i++) s.chain([[q * (.09 - i * .012), Y(1.7), Z(.045 - i * .05)], [q * (.101 - i * .012), 1.56, Z(.03 - i * .048)], [q * (.118 - i * .014), 1.42, .05 - i * .055], [q * (.125 - i * .02), 1.24 - (i % 2) * .03, .075 - i * .075]], [.016, .02, .024, .026], veil, 5, .02); }); for (let i = -2; i <= 2; i++) s.chain([[i * .03, Y(1.74), -.095], [i * .038, 1.5, -.105 - (i & 1) * .01], [i * .05, 1.1 - Math.abs(i) * .03, -.155 - (i & 1) * .012]], [.026, .03, .032], veil, 5, .02); });
    s.with({ fur: .006 }, () => s.both(q => s.chain([[q * .006, Y(1.782), Z(.077)], [q * .05, Y(1.752), Z(.068)], [q * .073, Y(1.7), Z(.036)]], [.012, .013, .01], hair === '#3a2618' ? '#24150e' : hair, 5, .008))); s.with({ sq: 1 }, () => s.chain([[-.09, Y(1.735), Z(.03)], [-.055, Y(1.768), Z(.082)], [0, Y(1.788), Z(.096)], [.055, Y(1.768), Z(.082)], [.09, Y(1.735), Z(.03)]], [.007, .008, .008, .008, .007], trim || robe, 5, .004)); }
  else s.with({ fur: .007 }, () => { const L = 1.7 - long * .32; // hair in locks, parted in the middle
    s.cage([[1.63, -.03, -.112, .083], [1.68, .0, -.122, .089], [1.73, .045, -.124, .09], [1.775, .082, -.114, .083], [1.808, .062, -.09, .066], [1.832, .02, -.05, .034]].map(r => [Y(r[0]), ...r.slice(1)]), (a, u, x) => [x, a, u + O], hair, 5, .008, { end: [.4, .5] }); for (let i = 0; i < 11; i++) { const a = (i / 10 - .5) * 4.1, x = Math.sin(a), z = -Math.cos(a), wv = Math.sin(i * 2.4) * .008; s.chain([[x * .04, Y(1.822), Z(z * .05)], [x * .088, Y(1.73), Z(z * .108 + .0)], [x * (.093 + wv), 1.66, Z(z * .11)], [x * (.098 - wv), L + .02 * (i % 3) - (Math.abs(a) < 1.2 ? .03 : -.05), Z(z * .112 - .006)]], [.014, .02, .02, .009], hair, 5, .01); } });
  if (beard) s.with({ fur: .008 }, () => { const d = .06 + long * .2; s.both(q => s.chain([[q * .077, Y(1.685), Z(.022)], [q * .072, Y(1.63), Z(.05)], [q * .045, Y(1.585), Z(.083)]], [.009, .017, .021], beard, 5, .012)); s.ell([0, Y(1.572), Z(.082)], [.045, .024, .034], beard, 5, .012); s.cap([0, Y(1.596), Z(.1)], [0, Y(1.58), Z(.1)], .011, .02, beard, 5, .006);
      for (let i = 0; i < 7; i++) { const t = i / 6 * 2 - 1; s.chain([[t * .046, Y(1.592) - Math.abs(t) * -.012, Z(.098 - Math.abs(t) * .026)], [t * .05 + Math.sin(i * 2) * .004, Y(1.55) - d * .35, Z(.112 - Math.abs(t) * .024)], [t * .026 + Math.sin(i * 3.1) * .008, Y(1.55) - d * (1 - Math.abs(t) * .35), Z(.122 - Math.abs(t) * .02)]], [.016, .019, .006], beard, 5, .008); }
      s.both(q => s.chain([[q * .003, Y(1.631), Z(.1105)], [q * .022, Y(1.624), Z(.103)], [q * .036, Y(1.6), Z(.088)]], [.0062, .0074, .0045], beard, 5, .004)); }); });

  // ---- arms, sleeves and hands
  s.both(q => { const p = q > 0 ? 1 : 2, l = q > 0 ? 3 : 4, X = q * .275 * b, sh = q * SX, m = w ? .85 : b;
    s.chain([[sh * .72, 1.4, -.005], [sh * 1.04, 1.352, 0], [q * .25 * b, 1.18, .006]], [.05 * b, .061 * b, .056 * b], robe, p, .045);
    const A = [sh * 1.14, 1.29, 0], E = [X, .99, .062], d = E.map((v, i) => v - A[i]), D = Math.hypot(...d), t = d.map(v => v / D), sd = [Math.sqrt(1 - t[0] * t[0]), -t[0] * t[1] / Math.sqrt(1 - t[0] * t[0]), -t[0] * t[2] / Math.sqrt(1 - t[0] * t[0])], u = [t[1] * sd[2] - t[2] * sd[1], t[2] * sd[0] - t[0] * sd[2], t[0] * sd[1] - t[1] * sd[0]], F = (a, v, x) => A.map((o, i) => o + t[i] * a + u[i] * v + sd[i] * x);
    s.cage([[0, .058 * m, -.058 * m, .056 * m], [D * .4, .062 * m, -.062 * m, .056 * m], [D * .75, .074 * m, -.082 * m, .058 * m], [D, .086 * m, -.105 * m, .062 * m]], F, robe, p, .02, { end: [.4, .12] }); for (let i = 0; i < 3; i++) s.cap(F(D * .1, .05 - i * .045, .045 * m * q), F(D * .98, .075 - i * .075, .056 * m * q), .008, .013, robe, p, .014);
    s.carve(() => s.cap(F(D * .62, -.004, 0), F(D * 1.12, -.01, 0), .034 * m, .066 * m, '#4a3a2e', p, .006)); if (trim) s.paint(() => s.ell(F(D * 1.0, -.01, 0), [.09 * m, .02, .12 * m], trim, p, .004));
    flesh(() => { const g = w ? .82 : Math.min(1.12, b); s.chain([[X, 1.07, .03], [X, 1.0, .055], [X * .995, .9, .1], [X * .99, .865, .113]], [.036 * g, .04 * g, .029 * g, .024 * g], sk, p, .015); const hx = X * .985, hz = .127; s.ell([hx, .825, hz], [.0175 * g, .04 * g, .036 * g], sk, p, .012, [-.2, 0, 0]); for (let i = 0; i < 4; i++) { const z = hz + (1.5 - i) * .0178 * g - .004, L = [.028, .032, .03, .023][i] * g; s.chain([[hx, .797, z], [hx - q * .008, .797 - L, z + .002], [hx - q * .032 * g, .79 - L * 1.05, z + .003], [hx - q * .042 * g, .803 - L * .5, z + .003]], [.0098 * g, .0092 * g, .0085 * g, .0075 * g], sk, p, .0045); } s.chain([[hx - q * .004, .838, hz + .03 * g], [hx - q * .016, .81, hz + .046 * g], [hx - q * .034, .785, hz + .04 * g]], [.0125 * g, .0108 * g, .0085 * g], sk, p, .007); });
    // ---- legs, feet, sandals
    flesh(() => { const g = w ? .88 : Math.min(1.15, b); s.cage([[-.9, .07 * g, -.075 * g, .07 * g], [-.6, .062 * g, -.062 * g, .058 * g], [-.5, .055 * g, -.05 * g, .05 * g], [-.4, .044 * g, -.066 * g, .05 * g], [-.3, .04 * g, -.066 * g, .05 * g], [-.17, .033 * g, -.042 * g, .034 * g], [-.09, .033 * g, -.038 * g, .031 * g], [-.05, .04 * g, -.045 * g, .034 * g]], (a, v, x) => [q * .1 + x, -a, v], sk, l, .02, { end: [.3, .3] });
      s.chain([[q * .1, .062, -.03], [q * .101, .062, .03], [q * .106, .04, .1]], [.034 * g, .034 * g, .026 * g], sk, l, .02); s.both(e => s.ell([q * .1 + e * .032 * g, .092, -.004], [.009, .013, .012], sk, l, .01)); for (let i = 0; i < 5; i++) { const x = q * (.081 + i * .0135), z = .142 - i * i * .0028; s.ell([x, .029, z], [i ? .0074 : .0105, i ? .0085 : .011, i ? .015 : .0185], sk, l, .005); } });
    const Lc = '#5a3820'; s.with({ gl: .1 }, () => { s.cage([[-.075, .02, .002, .028], [-.04, .02, .002, .034], [.03, .02, .002, .034], [.1, .02, .002, .047], [.15, .02, .002, .038]], (a, v, x) => [q * .103 + x, v, a], Lc, l, .003, { end: [.5, .5] }); const y0 = .066; s.chain([[q * .1 - .044, .02, .085], [q * .1 - .03, .062, .078], [q * .1 + .012, .07, .072], [q * .1 + .046, .05, .078], [q * .1 + .052, .02, .085]], [.006, .006, .006, .006, .006], Lc, l, .003); for (const y of [.125]) s.ell([q * .1, y, -.004], [.037, .008, .041], Lc, l, .003); s.cap([q * .1, .07, .07], [q * .1, .122, .034], .006, .006, Lc, l, .003); }); });
  if (tools) toolkit(s, [-.275 * b * .985 + .02, .782, .13]);
  return s;
}

// ---- tools in the right hand, shown one at a time (vis 11-16)
function toolkit(s, h) {
  const T = (g, c, v, gl = .1) => s.mesh(g, c, 2, { vis: v, w: .999, gl }), P = (x, y, z) => [h[0] + x, h[1] + y, h[2] + z], a = 1.35, d = [0, Math.cos(a), Math.sin(a)], along = (t, u = 0, x = 0) => P(x, d[1] * t + d[2] * u, d[2] * t - d[1] * u);
  const haft = (l0, l1, c, v, r = .0155) => T(sweep([along(l0), along(mix(l0, l1, .35), -.012), along(mix(l0, l1, .7), .008), along(l1)], t => [r * (1.15 - .2 * t), r * (1.45 - .3 * t)], { nu: 8, nv: 8 }), c, v);
  // a rounded slab standing at t along the haft, hanging by u: lofted from section to section
  const slab = (S, c, v, gl) => T(skin(S.map(([t, u, l, th]) => ({ c: along(t, u), x: [th, 0, 0], y: along(l, 0).map((q, i) => q - P(0, 0, 0)[i]) })), { nu: 8, nv: 8 }), c, v, gl);
  T(sweep([P(0, .84, .02), P(.004, .35, .0), P(-.006, -.2, .006), P(0, -.78, 0)], t => [.0175 - .004 * t, .0175 - .004 * t], { nu: 12, nv: 8, up: [0, 0, 1], color: t => (Math.round(t * 12) % 4 ? [.24, .12, .05] : [.16, .075, .03]) }), '#7a5230', 11); T(revolve(P(0, 0, .02), [[.006, .9], [.026, .885], [.03, .86], [.024, .835], [.016, .82]], { nu: 6, nv: 8 }), '#5a3a20', 11, .3); // staff and knob
  haft(-.16, .6, '#8a5f38', 12); slab([[.55, .075, .03, .018], [.55, .02, .034, .021], [.55, -.04, .035, .017], [.55, -.1, .055, .009], [.55, -.15, .078, .0015]], '#9aa2a6', 12, .9); // felling axe: poll, eye, cheek, curved bit
  haft(-.12, .4, '#8a5f38', 13); slab([[.37, .1, .029, .029], [.37, .092, .034, .034], [.37, .03, .028, .028], [.37, -.03, .028, .028], [.37, -.092, .034, .034], [.37, -.1, .029, .029]], '#5f5e5c', 13, .8); // mallet
  for (let i = 0; i < 6; i++) { const r = .1 + (i % 2) * .018, y = -.1 - i * .012, q = i * 1.1; T(sweep([0, 1, 2, 3, 4, 5, 6].map(j => { const A = q + j / 6 * 6.1; return P(Math.sin(A) * r * .55, y + Math.sin(A * 2 + i) * .016 - .05 * (1 - Math.cos(A)) * .5, Math.cos(A) * r); }), .0075, { nu: 18, nv: 5 }), i % 2 ? '#c4ad7a' : '#d3c094', 14); } // coiled net
  const by = -.27; T(revolve(P(0, by, 0), [[.02, .003], [.085, .0], [.1, .03], [.122, .1], [.13, .165], [.136, .175], [.13, .185], [.118, .175], [.1, .07], [.02, .05]], { nu: 26, nv: 16, cap: true, color: (t, u) => { const k = (Math.round(t * 26) + Math.round(u * 16)) % 2 ? 1 : .6; return [.3 * k, .16 * k, .065 * k]; } }), '#7a5230', 15); T(sweep([P(0, by + .17, -.128), P(0, by + .33, -.11), P(0, by + .33, .11), P(0, by + .17, .128)], .008, { nu: 12, nv: 6 }), '#5a3a20', 15); // basket
  haft(-.1, .42, '#8a5f38', 16); slabSickle(); function slabSickle() { T(sweep([along(.4), along(.52, .02), along(.62, -.07), along(.56, -.24), along(.38, -.27)], t => [.0035 * (1 - t * .7), .021 * (1 - t * .85) + .002], { nu: 18, nv: 6, up: [1, 0, 0] }), '#a8a49a', 16, .9); }
}
export const FOLK = {
  noah:    { robe: '#dfd3ba', mantle: '#8e2a22', hair: '#e4dfd4', beard: '#ece7dc', tools: true, trim: '#b8892f', long: 1, age: 1, hem: .13 },
  wife:    { robe: '#4d6f98', mantle: '#e8d6b0', veil: '#dfcda6', tools: true, hem: .09, trim: '#c9a24a', hair: '#8a7a6c' },
  lamech:  { robe: '#83875f', mantle: '#4e5738', hair: '#d5d0c6', beard: '#dcd7cc', tools: true, long: 1.2, age: 1, hem: .13 },
  japheth: { robe: '#cfa65c', mantle: '#3f6d4e', hair: '#5a3418', beard: '#5a3418', tools: true, bulk: 1.05, hem: .4, long: .35 },
  shem:    { robe: '#ddd0b6', mantle: '#2d557f', hair: '#24160d', beard: '#24160d', tools: true, bulk: 1.03, hem: .3, long: .55 },
  ham:     { robe: '#bd9068', mantle: '#7a3c22', hair: '#150d09', beard: '#150d09', skin: '#7d4c2e', tools: true, bulk: 1.05, hem: .42, long: .2 },
  japhethw:{ robe: '#5f8b69', veil: '#eadcbf', tools: true, hem: .1, trim: '#d9c08a', hair: '#6a3e1c' }, shemw: { robe: '#97597a', veil: '#ebdcc6', tools: true, hem: .1, trim: '#d0a04a' }, hamw: { robe: '#c48a38', veil: '#7a3a2c', skin: '#845334', tools: true, hem: .1, trim: '#5a241a' },
  jabal:   { robe: '#a97b4c', mantle: '#5c3e25', hair: '#33200f', beard: '#402813', bulk: 1.08, tools: true, hem: .36 },
  tubal:   { robe: '#4f4039', mantle: '#33261f', hair: '#170e09', beard: '#170e09', bulk: 1.18, skin: '#986241', tools: true, hem: .44, long: .3 },
  jubal:   { robe: '#6d417f', mantle: '#cc9a34', hair: '#42270f', beard: '#42270f', trim: '#cc9a34', hem: .14 },
  raider:  { robe: '#41332d', mantle: '#6c1f1b', hair: '#150c09', beard: '#150c09', bulk: 1.12, tools: true, hem: .44, long: .4 },
  giant:   { robe: '#352b28', mantle: '#4f1816', hair: '#0f0806', beard: '#0f0806', bulk: 1.3, skin: '#9c6e4c', tools: true, hem: .42, long: .8 },
};
