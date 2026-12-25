// Sculpts the athletes as signed distance fields, polygonises them with surface nets,
// computes skin weights and ambient occlusion, builds two LODs and packs the result
// into assets/characters.js. Run: node tools/bake_characters.mjs <path-to-node_modules>
import { writeFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';
import { BONES, B, ARM_DIR, UPPER, FORE, REGION as R, HEAD } from '../src/render/rig.js';
const { MeshoptSimplifier } = await import(pathToFileURL(process.argv[2] + '/meshoptimizer/index.js'));
await MeshoptSimplifier.ready;

// ------------------------------------------------------------ SDF kit
const { min, max, abs, hypot, sin, cos } = Math;
const clamp = (v, a, b) => max(a, min(b, v)), mix = (a, b, t) => a + (b - a) * t, ss = (a, b, v) => { const t = clamp((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
const smin = (a, b, k) => { const h = max(k - abs(a - b), 0) / k; return min(a, b) - h * h * k * .25; };
const smax = (a, b, k) => -smin(-a, -b, k);
const ell = (c, r) => (x, y, z) => { const px = (x - c[0]) / r[0], py = (y - c[1]) / r[1], pz = (z - c[2]) / r[2]; const k0 = hypot(px, py, pz), k1 = hypot(px / r[0], py / r[1], pz / r[2]); return k1 < 1e-9 ? -min(...r) : k0 * (k0 - 1) / k1; };
const cone = (a, b, ra, rb) => { const d = [b[0] - a[0], b[1] - a[1], b[2] - a[2]], l2 = d[0] ** 2 + d[1] ** 2 + d[2] ** 2; return (x, y, z) => { const t = clamp(((x - a[0]) * d[0] + (y - a[1]) * d[1] + (z - a[2]) * d[2]) / l2, 0, 1); return hypot(x - a[0] - d[0] * t, y - a[1] - d[1] * t, z - a[2] - d[2] * t) - mix(ra, rb, t); }; };
const un = (k, ...f) => (x, y, z) => { let d = f[0](x, y, z); for (let i = 1; i < f.length; i++) d = smin(d, f[i](x, y, z), k); return d; };
const sub = (k, a, b) => (x, y, z) => smax(a(x, y, z), -b(x, y, z), k);
const both = f => (x, y, z) => f(abs(x), y, z);
const n3 = (x, y, z) => sin(x * 1.7 + sin(y * 2.3)) * sin(y * 1.9 + sin(z * 2.1)) * sin(z * 1.8 + sin(x * 2.7));
const at = (o, d, n = 0, z = 0) => [o[0] + ARM_DIR[0] * d - .766 * n, o[1] + ARM_DIR[1] * d - .643 * n, o[2] + z];
// Heads are sculpted at life size, then scaled up a touch and seated on a shorter neck.
const hs = f => (x, y, z) => f((x) / HEAD.s, (y - HEAD.c - HEAD.dy) / HEAD.s + HEAD.c, (z - HEAD.dz) / HEAD.s) * HEAD.s;
const SH = BONES[B.uarmL][2], EL = BONES[B.farmL][2], WR = BONES[B.handL][2];

function sculpt(fem) {
  const m = fem ? 0 : 1, f = {};
  // ---- head
  let head = un(.03, ell([0, 1.717, -.012], [.080, .088, .099]), ell([0, 1.655, .020], [mix(.063, .068, m), .084, .073]));
  head = un(.022, head, ell([0, mix(1.599, 1.596, m), .046], [mix(.030, .037, m), mix(.027, .033, m), .038]),
    both(cone([mix(.050, .057, m), 1.640, -.004], [mix(.013, .021, m), 1.588, .060], mix(.019, .023, m), .019)), both(ell([mix(.041, .039, m), 1.654, .057], [.027, .020, .023])));
  head = un(.012, head, both(cone([.010, 1.7045, .088], [.050, 1.704, .067], mix(.0085, .0115, m), mix(.0075, .010, m))));
  head = sub(.014, head, both(ell([.0305, 1.681, .108], [.021, .0125, .023])));
  head = un(.010, head, cone([0, 1.694, .089], [0, 1.654, mix(.108, .112, m)], mix(.0062, .0082, m), mix(.0098, .0122, m)), both(ell([.0112, 1.6495, .099], [.0088, .0070, .0100])), cone([0, 1.6445, .098], [0, 1.628, .094], .0075, .0085));
  head = sub(.003, head, both(ell([.0062, 1.6452, .1035], [.0036, .0026, .0052])));
  const eyeC = [.0305, 1.681, .0745];
  const lid = (x, y, z) => { const d = hypot(abs(x) - eyeC[0], y - eyeC[1], z - eyeC[2]) - .0186; const open = max((y - eyeC[1]) - .0052 + (abs(x) - eyeC[0]) * -.10, -(y - eyeC[1]) - .0066); return max(d, -open); };
  head = un(.004, head, lid);
  head = un(.007, head, ell([0, 1.6190, .0890], [mix(.0265, .0275, m), mix(.0062, .0052, m), .0115]), ell([0, 1.6078, .0875], [mix(.0215, .0230, m), mix(.0074, .0066, m), .0112]));
  head = sub(.004, head, (x, y, z) => cone([-.028, 1.6132 + x * x * 2.6, .100], [.028, 1.6132 + x * x * 2.6, .100], .0030, .0030)(x, y, z));
  head = un(.008, head, both(sub(.006, ell([.0795, 1.668, -.010], [.0095, .029, .0185]), ell([.090, 1.670, -.004], [.0085, .018, .010]))));
  const nr = mix(.041, .051, m);
  f.head = un(.028, hs(head), cone([0, 1.58, -.022], [0, 1.40, -.022], nr, nr + .010), both(cone([.034, 1.575, -.012], [.012, 1.425, .034], .014, .012)));
  f.eye = hs(both(ell(eyeC, [.0166, .0166, .0166])));
  f.brow = hs(both((x, y, z) => { const t = clamp((x - .012) / .040, 0, 1), cy = 1.7085 + sin(t * 2.4) * mix(.0055, .0025, m), cz = .0985 - t * t * .024; const q = hypot((x - .012 - t * .040), (y - cy) * mix(1.25, .95, m), (z - cz)); return q - mix(.0052, .0025, t); }));
  // ---- arm and hand
  const k = mix(.86, 1, m);
  let arm = un(.03, cone(at(SH, .04), EL, .046 * k, .034 * k), cone(EL, WR, .034 * k, .0235 * k));
  arm = un(.03, arm, ell(at(SH, .165, 0, .018), [.036 * k, .054 * k, .036 * k]), ell(at(SH, .155, 0, -.022), [.036 * k, .060 * k, .034 * k]), ell(at(EL, .060, .004, .008), [.036 * k, .054 * k, .038 * k]), ell(at(EL, .002, 0, -.022), [.018, .020, .016]));
  const P = (d, n, z) => at(WR, d, n, z), hk = mix(.92, 1.03, m);
  let hand = un(.016, cone(P(.0, 0, -.004), P(.02, 0, .002), .024, .024), cone(P(.035, 0, -.020), P(.078, 0, -.026), .0165, .0145), cone(P(.035, 0, 0), P(.082, -.001, 0), .0175, .015), cone(P(.035, 0, .018), P(.080, 0, .024), .0175, .0145));
  hand = un(.012, hand, cone(P(.018, .006, .022), P(.048, .014, .046), .0155, .012), cone(P(.048, .014, .046), P(.076, .032, .052), .0115, .0092));
  const fz = [-.0305, -.0105, .0100, .0290], fl = [.052, .068, .073, .064];
  fz.forEach((z, i) => { const a = P(.078, .001, z * .9), b = P(.078 + fl[i] * .50, .013, z * 1.04), c = P(.078 + fl[i] * .82, .044, z * 1.04); hand = un(.006, hand, cone(a, b, .0102, .0092), cone(b, c, .0092, .0076)); });
  const handS = hand; hand = (x, y, z) => handS(WR[0] + (x - WR[0]) / hk, WR[1] + (y - WR[1]) / hk, z / hk) * hk;
  f.arm = un(.018, arm, hand);
  // ---- leg, sock, shoe
  const lk = mix(.94, 1, m);
  let leg = un(.04, cone([.094, .86, 0], [.100, .52, .004], .086 * lk, .052 * lk), cone([.1, .50, .002], [.1, .09, -.018], .049 * lk, .032 * lk));
  leg = un(.035, leg, ell([.108, .70, .032], [.062 * lk, .150, .054 * lk]), ell([.084, .585, .024], [.032 * lk, .058, .034 * lk]), ell([.098, .66, -.032], [.056 * lk, .140, .048 * lk]), ell([.110, .385, -.034], [.036 * lk, .085, .040 * lk]), ell([.088, .372, -.032], [.036 * lk, .092, .041 * lk]), ell([.100, .508, .037], [.031, .036, .024]));
  f.leg = leg;
  f.sock = (x, y, z) => max(leg(x, y, z) - .0045 - .003 * ss(.262, .272, y) * ss(.300, .290, y) - .0012 * sin(y * 340) * ss(.255, .265, y), y - .295, .06 - y);
  let shoe = un(.035, cone([.099, .046, -.048], [.101, .040, .055], .041, .043), cone([.101, .040, .055], [.103, .034, .138], .043, .033), ell([.1, .072, .012], [.037, .050, .075]), cone([.1, .06, -.028], [.1, .112, -.024], .044, .041));
  shoe = sub(.012, shoe, ell([.1, .150, -.018], [.034, .042, .036]));
  shoe = un(.006, shoe, both((x, y, z) => { const q = clamp(z, .045, .105); return hypot(x - .101, y - (.093 - (q - .045) * .42), (z - q)) - .008; }), (x, y, z) => { const yy = .098 - (z - .03) * .40, i = Math.round((z - .035) / .017); const c = .035 + clamp(i, 0, 4) * .017; return max(hypot(y - (.0985 - (c - .03) * .42), z - c) - .0042, abs(x - .1) - .021); });
  const soleS = un(.02, cone([.099, .018, -.050], [.101, .018, .055], .046, .047), cone([.101, .018, .055], [.103, .020, .142], .047, .036));
  f.shoe = (x, y, z) => max(smin(shoe(x, y, z), max(soleS(x, y, z), y - .026), .004), .001 - y - .005 * ss(.08, .15, z));
  // ---- jersey
  const W = (a, b) => mix(a, b, m);
  let top = un(.07, ell([0, 1.30, -.004], [W(.138, .163), .165, W(.098, .114)]), ell([0, 1.12, .002], [W(.116, .134), .18, W(.090, .100)]), ell([0, .915, .002], [W(.166, .163), .20, W(.130, .128)]));
  top = un(.05, top, both(cone([.02, 1.400, -.016], [W(.138, .158), 1.385, -.012], .060, W(.046, .054))), both(cone([.02, 1.452, -.024], [.13, 1.400, -.02], W(.044, .056), .036)));
  top = m ? un(.05, top, both(ell([.068, 1.330, .062], [.080, .060, .046]))) : un(.04, top, both(ell([.060, 1.300, .062], [.058, .054, .044])));
  const slv = both(cone(at(SH, .0), at(SH, .23), W(.046, .053), W(.054, .062)));
  top = un(.032, top, slv);
  // Loose drape only; fine creases are shaded at run time.
  const fold = (x, y, z) => { const a = Math.atan2(x, z); return .0050 * sin(a * 7 + sin(y * 9) * .8) * ss(1.10, .90, y) + .0030 * sin(y * 30 + a * 3) * ss(1.16, 1.02, y) * ss(.90, 1.0, y) + .0022 * n3(x * 13, y * 8, z * 13); };
  f.jersey = (x, y, z) => {
    const ax = abs(x), s = (ax - SH[0]) * ARM_DIR[0] + (y - SH[1]) * ARM_DIR[1];
    let d = top(x, y, z) + fold(x, y, z);
    d = smax(d, (.862 + .004 * sin(x * 9 + z * 7) - .012 * ss(.02, .10, -z)) - y, .016);
    d = smax(d, s - .178 - 2 * ss(1.17, 1.08, y) - 2 * ss(.16, .11, ax), .014);
    const neckHole = cone([0, 1.446, .014], [0, 1.60, -.03], W(.055, .066), .080)(x, y, z);
    return smax(d, -neckHole, .014);
  };
  let sh = un(.045, ell([0, .925, 0], [W(.140, .136), .100, W(.104, .102)]), both(cone([.078, .90, 0], [.108, .60, .002], .080, .096)));
  f.shorts = (x, y, z) => { let d = sh(x, y, z) + .0048 * sin(Math.atan2(abs(x) - .1, z) * 5 + y * 6) * ss(.80, .60, y) + .0022 * n3(x * 13, y * 10, z * 13); d = smax(d, (.572 + .005 * sin(z * 20 + x * 8)) - y, .014); d = smax(d, -(abs(x) - .006 - .02 * ss(.86, .6, y)) * ss(.88, .84, y) - (1 - ss(.88, .84, y)) * .2, .012); return smax(d, y - .965, .01); };
  return f;
}

// ------------------------------------------------------------ polygoniser
function nets(f, lo, hi, h) {
  const n = lo.map((v, i) => Math.ceil((hi[i] - v) / h) + 1), [nx, ny, nz] = n, g = new Float32Array(nx * ny * nz), id = (i, j, k) => i + nx * (j + ny * k);
  for (let k = 0; k < nz; k++) for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) g[id(i, j, k)] = f(lo[0] + i * h, lo[1] + j * h, lo[2] + k * h);
  const vi = new Int32Array(nx * ny * nz).fill(-1), P = [], I = [];
  for (let k = 0; k < nz - 1; k++) for (let j = 0; j < ny - 1; j++) for (let i = 0; i < nx - 1; i++) {
    let c = 0, x = 0, y = 0, z = 0; const v = [];
    for (let q = 0; q < 8; q++) v[q] = g[id(i + (q & 1), j + (q >> 1 & 1), k + (q >> 2))];
    for (let a = 0; a < 8; a++) for (const s of [1, 2, 4]) if (!(a & s)) { const b = a | s; if ((v[a] < 0) !== (v[b] < 0)) { const t = v[a] / (v[a] - v[b]); x += (a & 1) + (s === 1 ? t : 0); y += (a >> 1 & 1) + (s === 2 ? t : 0); z += (a >> 2) + (s === 4 ? t : 0); c++; } }
    if (c) { vi[id(i, j, k)] = P.length / 3; P.push(lo[0] + (i + x / c) * h, lo[1] + (j + y / c) * h, lo[2] + (k + z / c) * h); }
  }
  const quad = (a, b, c, d, flip) => { if (min(a, b, c, d) < 0) return; flip ? I.push(a, c, b, a, d, c) : I.push(a, b, c, a, c, d); };
  for (let k = 1; k < nz - 1; k++) for (let j = 1; j < ny - 1; j++) for (let i = 1; i < nx - 1; i++) {
    const s = g[id(i, j, k)] < 0;
    if (s !== g[id(i + 1, j, k)] < 0) quad(vi[id(i, j - 1, k - 1)], vi[id(i, j, k - 1)], vi[id(i, j, k)], vi[id(i, j - 1, k)], !s);
    if (s !== g[id(i, j + 1, k)] < 0) quad(vi[id(i - 1, j, k - 1)], vi[id(i - 1, j, k)], vi[id(i, j, k)], vi[id(i, j, k - 1)], !s);
    if (s !== g[id(i, j, k + 1)] < 0) quad(vi[id(i - 1, j - 1, k)], vi[id(i, j - 1, k)], vi[id(i, j, k)], vi[id(i - 1, j, k)], !s);
  }
  return { P: new Float32Array(P), I: new Uint32Array(I) };
}
const grad = (f, x, y, z, e = .0015) => { const a = f(x + e, y, z) - f(x - e, y, z), b = f(x, y + e, z) - f(x, y - e, z), c = f(x, y, z + e) - f(x, y, z - e), l = hypot(a, b, c) || 1; return [a / l, b / l, c / l]; };

// ------------------------------------------------------------ skin weights
const ramp = (v, c, w) => ss(c - w, c + w, v);
const W = {
  head: (x, y) => { const h = ramp(y, 1.525, .04), c = 1 - ramp(y, 1.445, .03); return [[B.head, h], [B.neck, (1 - h) * (1 - c)], [B.chest, (1 - h) * c]]; },
  rigidHead: () => [[B.head, 1]],
  armL: (x, y, z) => { const s = (x - SH[0]) * ARM_DIR[0] + (y - SH[1]) * ARM_DIR[1]; const e = ramp(s, UPPER, .05), h = ramp(s, UPPER + FORE + .004, .03); return [[B.uarmL, 1 - e], [B.farmL, e * (1 - h)], [B.handL, h]]; },
  legL: (x, y) => { const s = 1 - ramp(y, .505, .06), f = 1 - ramp(y, .085, .03); return [[B.thighL, 1 - s], [B.shinL, s * (1 - f)], [B.footL, f]]; },
  shoeL: (x, y, z) => { const t = ramp(z, .085, .03), c = ramp(y, .125, .03) * .6; return [[B.footL, (1 - t) * (1 - c)], [B.toeL, t], [B.shinL, (1 - t) * c]]; },
  jersey: (x, y, z) => {
    const s = x < 0 ? 1 : 0, ax = abs(x); const q = (ax - SH[0]) * .93 - (y - SH[1]) * .36;
    const u = ss(-.075, .055, q) * ss(1.27, 1.38, y + ss(.15, .23, ax) * .22), cl = ss(.05, .13, ax) * ss(1.30, 1.42, y) * .55 * (1 - u);
    const r = 1 - u - cl, c = ramp(y, 1.19, .08), sp = ramp(y, 1.03, .07), th = (1 - ss(.88, .98, y)) * .22, side = ss(-.05, .05, x);
    return [[s ? B.uarmR : B.uarmL, u], [s ? B.clavR : B.clavL, cl], [B.chest, r * c], [B.spine, r * (1 - c) * sp], [B.hips, r * (1 - c) * (1 - sp) * (1 - th)], [B.thighL, r * (1 - c) * (1 - sp) * th * side], [B.thighR, r * (1 - c) * (1 - sp) * th * (1 - side)]];
  },
  shorts: (x, y, z) => { const t = 1 - ss(.76, .95, y), side = ss(-.025, .025, x), sp = ramp(y, 1.03, .06); return [[B.hips, (1 - t) * (1 - sp)], [B.spine, (1 - t) * sp], [B.thighL, t * side], [B.thighR, t * (1 - side)]]; },
};
const MIR = { [B.uarmL]: B.uarmR, [B.farmL]: B.farmR, [B.handL]: B.handR, [B.thighL]: B.thighR, [B.shinL]: B.shinR, [B.footL]: B.footR, [B.toeL]: B.toeR };

function build(f, parts, all) {
  const out = { p: [], n: [], si: [], sw: [], r: [], ao: [], i0: [], i1: [] };
  for (const pt of parts) {
    const fn = pt.f, m = nets(fn, pt.lo, pt.hi, pt.h), nv = m.P.length / 3, N = new Float32Array(nv * 3);
    for (let i = 0; i < nv; i++) { let [x, y, z] = [m.P[i * 3], m.P[i * 3 + 1], m.P[i * 3 + 2]]; let g = grad(fn, x, y, z); for (let q = 0; q < 2; q++) { const d = clamp(fn(x, y, z), -pt.h, pt.h); x -= g[0] * d * .8; y -= g[1] * d * .8; z -= g[2] * d * .8; } g = grad(fn, x, y, z); m.P.set([x, y, z], i * 3); N.set(g, i * 3); }
    const lod = r => MeshoptSimplifier.simplifyWithAttributes(m.I, m.P, 3, N, 3, [pt.nw ?? .35, pt.nw ?? .35, pt.nw ?? .35], null, max(60, Math.floor(m.I.length * r / 3) * 3), .02, [])[0];
    const t0 = pt.t0 * 3 / m.I.length, L0 = lod(t0), L1 = lod(t0 * .30);
    const used = new Map(), order = []; for (const i of [...L0, ...L1]) if (!used.has(i)) { used.set(i, order.length); order.push(i); }
    for (const mirror of pt.mirror ? [0, 1] : [0]) {
      const base = out.p.length / 3, sx = mirror ? -1 : 1;
      for (const i of order) {
        const x = m.P[i * 3], y = m.P[i * 3 + 1], z = m.P[i * 3 + 2], nx = N[i * 3], ny = N[i * 3 + 1], nz = N[i * 3 + 2];
        out.p.push(x * sx, y, z); out.n.push(nx * sx, ny, nz); out.r.push(pt.r);
        let o = 0; for (const [d, w] of [[.012, .30], [.03, .25], [.065, .25], [.13, .20]]) o += w * clamp(1 - all(x * sx + nx * sx * d, y + ny * d, z + nz * d) / d, 0, 1);
        out.ao.push(clamp(1 - o * .95, .12, 1));
        let w = pt.w(x, y, z).filter(a => a[1] > .004).sort((a, b) => b[1] - a[1]).slice(0, 4); const s = w.reduce((a, b) => a + b[1], 0);
        for (let q = 0; q < 4; q++) { out.si.push(w[q] ? (mirror ? MIR[w[q][0]] ?? w[q][0] : w[q][0]) : 0); out.sw.push(w[q] ? w[q][1] / s : 0); }
      }
      for (const [L, dst] of [[L0, out.i0], [L1, out.i1]]) for (let t = 0; t < L.length; t += 3) { const a = base + used.get(L[t]), b = base + used.get(L[t + 1]), c = base + used.get(L[t + 2]); mirror ? dst.push(a, c, b) : dst.push(a, b, c); }
    }
  }
  return out;
}

const chunks = []; let off = 0; const put = ta => { const b = Buffer.from(ta.buffer, ta.byteOffset, ta.byteLength), o = off; chunks.push(b); off += b.length; const pad = (4 - off % 4) % 4; if (pad) { chunks.push(Buffer.alloc(pad)); off += pad; } return o; };
function pack(m) {
  const n = m.p.length / 3, lo = [9, 9, 9], hi = [-9, -9, -9]; for (let i = 0; i < m.p.length; i++) { lo[i % 3] = min(lo[i % 3], m.p[i]); hi[i % 3] = max(hi[i % 3], m.p[i]); }
  const sw = new Uint8Array(n * 4); for (let i = 0; i < n; i++) { let s = 0; for (let q = 1; q < 4; q++) { sw[i * 4 + q] = Math.round(m.sw[i * 4 + q] * 255); s += sw[i * 4 + q]; } sw[i * 4] = 255 - s; }
  return { n, lo, hi, p: put(Uint16Array.from(m.p, (v, i) => Math.round((v - lo[i % 3]) / (hi[i % 3] - lo[i % 3]) * 65535))), nr: put(Int8Array.from(m.n, v => Math.round(v * 127))), si: put(Uint8Array.from(m.si)), sw: put(sw), r: put(Uint8Array.from(m.r)), ao: put(Uint8Array.from(m.ao, v => Math.round(v * 255))), i0: put(Uint16Array.from(m.i0)), c0: m.i0.length, i1: put(Uint16Array.from(m.i1)), c1: m.i1.length };
}

const meta = { bodies: [], hair: [] };
for (const fem of [0, 1]) {
  const f = sculpt(fem), arm = (x, y, z) => { const s = (x - SH[0]) * ARM_DIR[0] + (y - SH[1]) * ARM_DIR[1]; return max(f.arm(x, y, z), .125 - s); };
  const legCut = (x, y, z) => max(f.leg(x, y, z), y - .66, .255 - y);
  const all = (x, y, z) => { const ax = abs(x); return min(f.head(x, y, z), f.jersey(x, y, z), f.shorts(x, y, z), f.arm(ax, y, z), f.leg(ax, y, z), f.shoe(ax, y, z)); };
  const b = build(f, [
    { f: f.head, r: R.skin, w: W.head, lo: [-.115, 1.405, -.135], hi: [.115, 1.82, .15], h: .0034, t0: 5600, nw: .7 },
    { f: f.eye, r: R.eye, w: W.rigidHead, lo: [-.062, 1.61, .055], hi: [.062, 1.69, .115], h: .004, t0: 260 },
    { f: f.brow, r: R.brow, w: W.rigidHead, lo: [-.075, 1.65, .06], hi: [.075, 1.71, .13], h: .0024, t0: 160 },
    { f: arm, r: R.skin, w: W.armL, lo: [.20, .82, -.08], hi: [.68, 1.40, .09], h: .0044, t0: 2200, mirror: 1, nw: .5 },
    { f: legCut, r: R.skin, w: W.legL, lo: [0, .23, -.13], hi: [.21, .69, .13], h: .0070, t0: 1000, mirror: 1 },
    { f: f.sock, r: R.sock, w: W.legL, lo: [.02, .04, -.11], hi: [.18, .32, .09], h: .0065, t0: 480, mirror: 1 },
    { f: f.shoe, r: R.shoe, w: W.shoeL, lo: [.03, -.012, -.12], hi: [.17, .18, .20], h: .0042, t0: 1500, mirror: 1, nw: .5 },
    { f: f.jersey, r: R.jersey, w: W.jersey, lo: [-.40, .85, -.18], hi: [.40, 1.54, .18], h: .0062, t0: 5600, nw: .5 },
    { f: f.shorts, r: R.shorts, w: W.shorts, lo: [-.25, .54, -.17], hi: [.25, 1.03, .17], h: .0068, t0: 2300, nw: .5 },
  ], all);
  console.log(fem ? 'F' : 'M', 'verts', b.p.length / 3, 'lod0', b.i0.length / 3, 'lod1', b.i1.length / 3); meta.bodies.push(pack(b));
}
// ---- hair: rigid to the head bone, shared by both bodies
const skull = (o, y = 0) => ell([0, 1.716 + y, -.014], [.078 + o, .087 + o, .099 + o]);
const line = (x, y, z) => { const t = clamp((z + .10) / .17, 0, 1); return mix(1.612, 1.742, t * t * .55 + t * .45) - y - .012 * ss(.03, .07, abs(x)) * ss(.0, .06, z); };
const ear = (x, y, z) => ell([.082, 1.668, -.006], [.030, .036, .027])(abs(x), y, z);
const cap = (o, k = .008) => (x, y, z) => smax(smax(skull(o)(x, y, z), line(x, y, z), k), -ear(x, y, z), .008);
const styles = [
  (x, y, z) => cap(.0050)(x, y, z),
  (x, y, z) => un(.03, (a, b, c) => cap(.013, .012)(a, b, c) + .0045 * sin(a * 95 + sin(c * 60) * 2) * cos(c * 70 + a * 20), ell([0, 1.800, .035], [.058, .024, .052]), ell([.02, 1.795, .058], [.045, .022, .030]))(x, y, z) + .003 * sin(x * 160 + z * 40),
  (x, y, z) => smax(ell([0, 1.735, -.020], [.112, .108, .122])(x, y, z) + .009 * sin(x * 125) * sin(y * 125) * sin(z * 125 + 1) + .004 * n3(x * 60, y * 60, z * 60), line(x, y, z) - .004, .014),
  (x, y, z) => un(.018, cap(.0095), ell([0, 1.752, -.122], [.020, .020, .020]), cone([0, 1.755, -.140], [0, 1.690, -.185], .024, .031), cone([0, 1.690, -.185], [0, 1.560, -.175], .031, .012))(x, y, z) + .0022 * sin(x * 260 + y * 20),
  (x, y, z) => un(.012, cap(.0095), ell([0, 1.778, -.108], [.040, .038, .038]))(x, y, z) + .0025 * sin(x * 190 + y * 80),
  (x, y, z) => { const c = cap(.014)(x, y, z), sd = smax(ell([0, 1.665, -.030], [.098, .115, .092])(x, y, z), z - .032, .02); return smin(c, smax(sd, 1.575 - y, .012), .02) + .0030 * sin(x * 170 + z * 150) ; },
  (x, y, z) => cap(.0060)(x, y, z),
];
// Locs, a swept undercut and a long braid. Stored after the headband so older indices keep their meaning.
const locs = []; for (let i = 0; i < 15; i++) { const a = -2.35 + i / 14 * 4.7, s = sin(a), c = -cos(a), l = .105 + .02 * sin(i * 7.1); locs.push(cone([s * .080, 1.735, c * .090 - .012], [s * .100, 1.70 - l * .45, c * .104 - .014], .0125, .0135), cone([s * .100, 1.70 - l * .45, c * .104 - .014], [s * .098, 1.70 - l * 1.15, c * .098 - .02], .0135, .0085)); }
const braid = (x, y, z) => { let d = 9; for (let i = 0; i < 9; i++) { const t = i / 8, yy = 1.715 - t * .25, zz = -.122 - sin(t * 2.6) * .035; d = smin(d, ell([(i % 2 ? 1 : -1) * .007 * (1 - t * .4), yy, zz], [.023 - t * .010, .021 - t * .004, .021 - t * .009])(x, y, z), .008); } return d; };
const extra = [
  (x, y, z) => un(.010, cap(.0120), ...locs)(x, y, z) + .0016 * sin(y * 420 + x * 60),
  (x, y, z) => smin(smax(cap(.0035)(x, y, z), y - 1.752, .004), un(.02, ell([.012, 1.790, .012], [.062, .030, .082]), ell([-.018, 1.800, .052], [.046, .026, .040]))(x, y, z) + .0040 * sin(x * 120 + z * 70 + sin(z * 40) * 1.5), .010),
  (x, y, z) => smin(cap(.0095)(x, y, z) + .0014 * sin(x * 210), braid(x, y, z), .012),
];
const hatDome = (x, y, z) => smax(ell([0, 1.722, -.014], [.0965, .104, .116])(x, y, z) + .0012 * max(0, cos(Math.atan2(x, z + .014) * 6)), 1.722 + (z * .10) - y, .006);
const brim = (x, y, z) => { const r = hypot(x / .088, (z - .062) / .108); const yy = 1.738 - x * x * 3.4 - max(0, z - .09) * .24; return max((r - 1) * .08, abs(y - yy) - .0035, .055 - z); };
const band = (x, y, z) => smax(skull(.0165)(x, y, z), abs(y - (1.735 + z * .18)) - .0125, .006);
const box = { lo: [-.16, 1.42, -.27], hi: [.16, 1.86, .22] };
const mk = (f, r, h, t0) => ({ f: hs(f), r, w: W.rigidHead, ...box, h, t0, nw: .5 });
for (const s of [[mk(styles[0], R.hair, .0075, 600)], [mk(styles[1], R.hair, .0055, 1200)], [mk(styles[2], R.hair, .0070, 1500)], [mk(styles[3], R.hair, .0060, 1300)], [mk(styles[4], R.hair, .0060, 1200)], [mk(styles[5], R.hair, .0060, 1300)], [mk(styles[6], R.hair, .0075, 500), mk(un(.004, hatDome, brim), R.trim, .0042, 1000)], [mk(band, R.trim, .0050, 420)], [mk(extra[0], R.hair, .0052, 2200)], [mk(extra[1], R.hair, .0055, 1200)], [mk(extra[2], R.hair, .0050, 1700)]]) {
  const f = s.map(q => q.f), h = build(null, s, (x, y, z) => min(...f.map(q => q(x, y, z)), hs(skull(0))(x, y, z))); meta.hair.push(pack(h)); console.log('hair', h.i0.length / 3, h.i1.length / 3);
}
const bin = Buffer.concat(chunks);
writeFileSync(new URL('../assets/characters.js', import.meta.url), `// Generated by tools/bake_characters.mjs. Do not edit.\nexport const META = ${JSON.stringify(meta)};\nexport const DATA = "${bin.toString('base64')}";\n`);
console.log('bytes', bin.length);
