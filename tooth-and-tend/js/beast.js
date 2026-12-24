// Animals are sculpted from signed-distance shapes, meshed with surface nets, skinned to a 21-bone rig,
// then covered in instanced fur shells. Every pose is a vector of numbers solved with two-bone IK.
const BONE_PARENT = [-1, 0, 1, 2, 3, 4, 0, 6, 7, 2, 9, 10, 2, 12, 13, 0, 15, 16, 0, 18, 19];
const HIPS = 0, SPINE = 1, CHEST = 2, NECK = 3, HEAD = 4, JAW = 5, T1 = 6, FL = 9, FR = 12, BL = 15, BR = 18;
const speciesCache = {};

// ---------- Sculpting ----------
const HEAD_SCALE = [1.12, 1.24, 1.12, 1.22, 1.08, 1.14];
function headPrims(s, P, H) {
  const k = s.kind, h = HEAD_SCALE[k], el = (b, x, y, z, r, kk = .04, rx = 0) => P.push({ e: 1, b, c: [x * h, H.y + y * h, H.z + z * h], r: r.map(v => v * h), k: kk * h, rx }),
    rc = (b, a, c, ra, rb, kk = .04) => P.push({ b, a: [a[0] * h, H.y + a[1] * h, H.z + a[2] * h], c: [c[0] * h, H.y + c[1] * h, H.z + c[2] * h], ra: ra * h, rb: rb * h, k: kk * h });
  const cfg = [
    { open: .5, piv: [-.045, .06], muz: .34, eye: [.52, .30, .80], er: .027, nose: [-.012, .378, .030], tooth: .045, gap: [.085, .02, .15] },
    { open: .5, piv: [-.055, .05], muz: .25, eye: [.50, .34, .80], er: .028, nose: [.018, .318, .033], tooth: .042, gap: [.10, .022, .12] },
    { open: .48, piv: [-.06, .08], muz: .34, eye: [.42, .30, .86], er: .024, nose: [.0, .405, .040], tooth: .05, gap: [.10, .022, .15] },
    { open: .5, piv: [-.055, .05], muz: .27, eye: [.50, .34, .80], er: .028, nose: [.018, .338, .034], tooth: .042, gap: [.10, .022, .12] },
    { open: .30, piv: [-.12, .16], muz: .5, eye: [.92, .18, .42], er: .027, nose: null, tooth: 0, gap: [.10, .016, .16] },
    { open: .42, piv: [-.09, .04], muz: .17, eye: [.36, .10, .90], er: .024, nose: null, tooth: .035, gap: [.10, .018, .09] }][k];
  const jawDir = a => [Math.sin(-a), Math.cos(a)];   // [y,z] pointing down by a
  const jaw = (len, ra, rb, w = 0) => { const [dy, dz] = jawDir(cfg.open + .1), [py, pz] = cfg.piv;
    for (const x of w ? [-w, w] : [0]) rc(JAW, [x, py - .035, pz + .03], [x * .6, py - .03 + dy * len, pz + dz * len], ra, rb, .025); };
  if (k === 0) {
    el(HEAD, 0, .03, .05, [.122, .112, .15]); rc(HEAD, [0, .01, .13], [0, -.012, .33], .082, .050);
    for (const x of [-1, 1]) { el(HEAD, x * .07, -.015, .05, [.07, .08, .09]); el(HEAD, x * .05, .075, .13, [.045, .028, .05], .03);
      rc(HEAD, [x * .075, .10, .0], [x * .105, .255, -.02], .046, .010, .025); }
    jaw(.225, .054, .032);
  } else if (k === 1 || k === 3) {
    el(HEAD, 0, .035, .05, [.145, .128, .15]); rc(HEAD, [0, .01, .13], [0, .0, .24], .10, .066);
    for (const x of [-1, 1]) { el(HEAD, x * .042, -.022, .25, [.050, .042, .052], .02); el(HEAD, x * .09, -.02, .06, [.075, .09, .08]); el(HEAD, x * .058, .085, .14, [.05, .028, .05], .03);
      el(HEAD, x * .115, .145, .0, [.052, .058, .024], .025); }
    jaw(.165, .062, .044);
  } else if (k === 2) {
    el(HEAD, 0, .03, .04, [.172, .160, .18]); rc(HEAD, [0, .0, .16], [0, -.01, .345], .098, .062);
    for (const x of [-1, 1]) { el(HEAD, x * .10, -.02, .05, [.09, .10, .10]); el(HEAD, x * .13, .155, -.01, [.056, .058, .028], .02); el(HEAD, x * .06, .09, .15, [.05, .03, .05], .03); }
    jaw(.235, .068, .042);
  } else if (k === 4) {
    el(HEAD, 0, .02, .08, [.165, .17, .22]); rc(HEAD, [0, .0, .20], [0, -.05, .46], .145, .105, .06); el(HEAD, 0, .03, .46, [.10, .08, .10], .05);
    for (const x of [-1, 1]) { rc(HEAD, [x * .13, .13, -.04], [x * .19, .27, -.05], .035, .04, .02); el(HEAD, x * .105, .09, .22, [.05, .035, .07], .03); }
    jaw(.29, .10, .07);
  } else {
    el(HEAD, 0, .04, .03, [.15, .165, .16]); el(HEAD, 0, .16, -.05, [.075, .11, .14], .07); el(HEAD, 0, .055, .145, [.135, .034, .05], .03);
    rc(HEAD, [0, -.03, .10], [0, -.045, .19], .10, .078, .04); el(HEAD, 0, .0, .235, [.058, .034, .028], .02);
    for (const x of [-1, 1]) { el(HEAD, x * .10, -.02, .10, [.06, .07, .06]); el(HEAD, x * .155, .04, .0, [.018, .04, .03], .015); el(HEAD, x * .028, -.002, .252, [.024, .02, .018], .012); }
    jaw(.115, .078, .060);
  }
  // Carve the mouth so there is a real interior when the jaw opens.
  const a = cfg.open * .5 + .05, [dy, dz] = jawDir(a), L = cfg.gap[2] * 1.05;
  P.push({ e: 1, sub: 1, b: JAW, c: [0, H.y + (cfg.piv[0] + dy * L * 1.25) * h, H.z + (cfg.piv[1] + dz * L * 1.25) * h], r: cfg.gap.map(v => v * h), k: .012, rx: a });
  // Hand back landmarks in skeleton units.
  return { ...cfg, hs: h, piv: cfg.piv.map(v => v * h), muz: cfg.muz * h, er: cfg.er * h, tooth: cfg.tooth * h, nose: cfg.nose && cfg.nose.map(v => v * h) };
}

function buildPrims(s) {
  const J = s.J, R = s.R, P = [];
  const el = (b, x, y, z, r, k = .08, rx = 0) => P.push({ e: 1, b, c: [x, y, z], r, k, rx }), rc = (b, a, c, ra, rb, k = .05) => P.push({ b, a, c, ra, rb, k });
  const [cy, cz] = J.chest, [hy, hz] = J.hips, [ny, nz] = J.neck;
  el(CHEST, 0, cy - .02, cz, R.rib, .1);
  rc(SPINE, [0, cy - .02, cz - .12], [0, hy, hz + .1], R.waist[0], R.waist[1], .1);
  el(HIPS, 0, hy - .01, hz - .02, R.pel, .1);
  rc(CHEST, [0, cy + .02, cz + .1], [0, ny, nz], R.neck[0] * 1.08, R.neck[0], .1);
  rc(NECK, [0, ny, nz], [0, J.head[0], J.head[1]], R.neck[0], R.neck[1], .08);
  if (s.kind === 2) el(CHEST, 0, cy + .2, cz + .02, [.2, .2, .26], .12);            // grizzly hump
  if (s.kind === 4) { el(CHEST, 0, cy + .22, cz + .12, [.2, .17, .26], .12); for (const x of [-1, 1]) el(HIPS, x * .16, hy - .02, hz + .02, [.2, .3, .27], .02); }
  if (s.kind === 5) for (const x of [-1, 1]) el(CHEST, x * .15, cy + .02, cz + .22, [.17, .15, .10], .05);   // pecs
  if (s.kind === 3) { // mane
    el(NECK, 0, ny + .10, nz + .13, [.27, .31, .19], .07, -.35); el(NECK, 0, ny + .02, nz + .02, [.29, .33, .22], .08, -.2); el(CHEST, 0, cy - .12, cz + .22, [.20, .25, .17], .08);
  }
  if (s.kind === 0) el(NECK, 0, ny + .02, nz + .06, [.17, .2, .17], .08);
  for (const x of [1, -1]) {
    const f = x > 0 ? FL : FR, b = x > 0 ? BL : BR, ex = J.elX || J.shX * 1.06, wx = J.wrX || J.shX * 1.02, kx = J.knX || J.hpX * 1.2, fx = J.knX ? J.knX * .85 : J.hpX * 1.12;
    const A = R.arm, G = R.leg, W = R.paw;
    el(f, x * (J.shX + A[0] * .15), J.sh[0] + .0, J.sh[1] - .02, [A[0] * .95, A[0] * 1.9, A[0] * 1.45], .07, .3);
    rc(f, [x * J.shX, J.sh[0], J.sh[1]], [x * ex, J.el[0], J.el[1]], A[0], A[1]);
    rc(f + 1, [x * ex, J.el[0], J.el[1]], [x * wx, J.wr[0], J.wr[1]], A[1], A[2]);
    if (s.kind === 5) el(f + 1, x * (ex + .01), J.el[0] - .12, J.el[1] + .06, [.135, .2, .14], .05);
    el(f + 2, x * wx, W[1] + .005, J.pz, [W[0], W[1], W[2]], .035); rc(f + 2, [x * wx, J.wr[0], J.wr[1]], [x * wx, W[1] + .02, J.pz - .03], A[2], A[2] * .95, .03);
    el(b, x * (J.hpX + G[0] * .12), J.hp[0] - .07, J.hp[1] + .03, [G[0] * .82, G[0] * 1.7, G[0] * 1.4], .07, -.25);
    rc(b, [x * J.hpX, J.hp[0], J.hp[1]], [x * kx, J.kn[0], J.kn[1]], G[0], G[1]);
    rc(b + 1, [x * kx, J.kn[0], J.kn[1]], [x * fx, J.hk[0], J.hk[1]], G[1], G[2]);
    rc(b + 2, [x * fx, J.hk[0], J.hk[1]], [x * fx, W[1] + .015, J.fz - .03], G[2], G[3], .03); el(b + 2, x * fx, W[1], J.fz, [W[0] * .92, W[1], W[2]], .03);
    const n = s.kind === 4 ? 3 : 4;
    for (let i = 0; i < n; i++) { const u = (i / (n - 1) - .5) * 2, zf = W[2] * (.86 - .16 * u * u), r = W[0] * (n === 3 ? .42 : .34);
      el(f + 2, x * wx + u * W[0] * .78, W[1] * .72, J.pz + zf, [r, W[1] * .72, r * 1.25], .012); el(b + 2, x * fx + u * W[0] * .72, W[1] * .70, J.fz + zf, [r * .92, W[1] * .7, r * 1.2], .012); }
  }
  const T = J.tail, r = R.tail; if (s.kind !== 5) for (let i = 0; i < 3; i++) rc(T1 + i, [0, ...T[i]], [0, ...T[i + 1]], r[i], r[i + 1], .03);
  if (s.kind === 3) el(T1 + 2, 0, T[3][0], T[3][1], [.05, .05, .09], .04);
  const cfg = headPrims(s, P, { y: J.head[0], z: J.head[1] });
  return { P, cfg };
}

function primDist(p, x, y, z) {
  if (p.e) {
    let X = x - p.c[0], Y = y - p.c[1], Z = z - p.c[2];
    if (p.rx) { const c = Math.cos(p.rx), s = Math.sin(p.rx), t = Y * c + Z * s; Z = -Y * s + Z * c; Y = t; }
    const r = p.r, a = X / r[0], b = Y / r[1], c = Z / r[2], k0 = Math.sqrt(a * a + b * b + c * c), d = a / r[0], e = b / r[1], f = c / r[2], k1 = Math.sqrt(d * d + e * e + f * f);
    return k1 < 1e-6 ? -Math.min(r[0], r[1], r[2]) : k0 * (k0 - 1) / k1;
  }
  const a = p.a, c = p.c, bx = c[0] - a[0], by = c[1] - a[1], bz = c[2] - a[2], l2 = bx * bx + by * by + bz * bz, rr = p.ra - p.rb, a2 = l2 - rr * rr, il2 = 1 / l2;
  const px = x - a[0], py = y - a[1], pz = z - a[2], Y = px * bx + py * by + pz * bz, Z = Y - l2;
  const qx = px * l2 - bx * Y, qy = py * l2 - by * Y, qz = pz * l2 - bz * Y, x2 = qx * qx + qy * qy + qz * qz, y2 = Y * Y * l2, z2 = Z * Z * l2, k = Math.sign(rr) * rr * rr * x2;
  if (Math.sign(Z) * a2 * z2 > k) return Math.sqrt(x2 + z2) * il2 - p.rb;
  if (Math.sign(Y) * a2 * y2 < k) return Math.sqrt(x2 + y2) * il2 - p.ra;
  return (Math.sqrt(x2 * a2 * il2) + Y * rr) * il2 - p.ra;
}
const smin = (a, b, k) => { const h = Math.max(k - Math.abs(a - b), 0) / k; return Math.min(a, b) - h * h * k * .25; };
const primBox = p => { if (p.e) { const m = p.rx ? Math.max(p.r[1], p.r[2]) : 0, r = p.rx ? [p.r[0], m, m] : p.r; return [p.c.map((v, i) => v - r[i]), p.c.map((v, i) => v + r[i])]; }
  return [p.a.map((v, i) => Math.min(v - p.ra, p.c[i] - p.rb)), p.a.map((v, i) => Math.max(v + p.ra, p.c[i] + p.rb))]; };

function surfaceNets(P, h) {
  const lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9];
  for (const p of P) if (!p.sub) { const [a, b] = primBox(p); for (let i = 0; i < 3; i++) { lo[i] = Math.min(lo[i], a[i]); hi[i] = Math.max(hi[i], b[i]); } }
  for (let i = 0; i < 3; i++) { lo[i] -= 3 * h; hi[i] += 3 * h; }
  const nx = Math.ceil((hi[0] - lo[0]) / h), ny = Math.ceil((hi[1] - lo[1]) / h), nz = Math.ceil((hi[2] - lo[2]) / h), F = new Float32Array(nx * ny * nz).fill(1), sy = nx, sz = nx * ny;
  for (const p of P) {
    const [a, b] = primBox(p), e = p.k + 2 * h, i0 = a.map((v, i) => Math.max(0, Math.floor((v - e - lo[i]) / h))), N = [nx, ny, nz], i1 = b.map((v, i) => Math.min(N[i] - 1, Math.ceil((v + e - lo[i]) / h)));
    for (let k = i0[2]; k <= i1[2]; k++) for (let j = i0[1]; j <= i1[1]; j++) for (let i = i0[0]; i <= i1[0]; i++) {
      const q = i + j * sy + k * sz, d = primDist(p, lo[0] + i * h, lo[1] + j * h, lo[2] + k * h);
      F[q] = p.sub ? -smin(-F[q], d, p.k) : smin(F[q], d, p.k);
    }
  }
  const idx = new Int32Array(nx * ny * nz).fill(-1), pos = [], tri = [];
  const E = [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]], v = new Float32Array(8);
  for (let k = 0; k < nz - 1; k++) for (let j = 0; j < ny - 1; j++) for (let i = 0; i < nx - 1; i++) {
    const q = i + j * sy + k * sz; let m = 0;
    for (let c = 0; c < 8; c++) { v[c] = F[q + (c & 1) + (c >> 1 & 1) * sy + (c >> 2) * sz]; if (v[c] < 0) m |= 1 << c; }
    if (!m || m === 255) continue;
    let x = 0, y = 0, z = 0, n = 0;
    for (const [a, b] of E) if ((v[a] < 0) !== (v[b] < 0)) { const t = v[a] / (v[a] - v[b]); x += (a & 1) + ((b & 1) - (a & 1)) * t; y += (a >> 1 & 1) + ((b >> 1 & 1) - (a >> 1 & 1)) * t; z += (a >> 2) + ((b >> 2) - (a >> 2)) * t; n++; }
    idx[q] = pos.length / 3; pos.push(lo[0] + (i + x / n) * h, lo[1] + (j + y / n) * h, lo[2] + (k + z / n) * h);
    const quad = (a, b, c, d, f) => f ? tri.push(a, b, c, a, c, d) : tri.push(a, c, b, a, d, c), s = v[0] < 0;
    if (j && k && s !== v[1] < 0) quad(idx[q], idx[q - sy], idx[q - sy - sz], idx[q - sz], s);
    if (i && k && s !== v[2] < 0) quad(idx[q], idx[q - sz], idx[q - 1 - sz], idx[q - 1], s);
    if (i && j && s !== v[4] < 0) quad(idx[q], idx[q - 1], idx[q - 1 - sy], idx[q - sy], s);
  }
  return { pos, tri };
}

function restJoints(s) {
  const J = s.J, j = [], v = (x, a) => V3(x, a[0], a[1]);
  j[HIPS] = v(0, J.hips); j[SPINE] = V3(0, (J.hips[0] + J.chest[0]) / 2, (J.hips[1] + J.chest[1]) / 2); j[CHEST] = v(0, J.chest); j[NECK] = v(0, J.neck); j[HEAD] = v(0, J.head);
  for (let i = 0; i < 3; i++) j[T1 + i] = v(0, J.tail[i]);
  for (const [x, f, b] of [[1, FL, BL], [-1, FR, BR]]) {
    j[f] = v(x * J.shX, J.sh); j[f + 1] = v(x * (J.elX || J.shX * 1.06), J.el); j[f + 2] = v(x * (J.wrX || J.shX * 1.02), J.wr);
    j[b] = v(x * J.hpX, J.hp); j[b + 1] = v(x * (J.knX || J.hpX * 1.2), J.kn); j[b + 2] = v(x * (J.knX ? J.knX * .85 : J.hpX * 1.12), J.hk);
  }
  return j;
}

function buildSpecies(key, cell = .0185) {
  if (speciesCache[key]) return speciesCache[key];
  const s = SPECIES[key], { P, cfg } = buildPrims(s), J = restJoints(s), H = J[HEAD]; J[JAW] = V3(0, H.y + cfg.piv[0], H.z + cfg.piv[1]);
  const { pos, tri } = surfaceNets(P, cell), n = pos.length / 3;
  const solid = P.filter(p => !p.sub), gap = P.find(p => p.sub), sd = (x, y, z) => { let d = 1; for (const p of solid) d = smin(d, primDist(p, x, y, z), p.k); return d; };
  // Eyes sit where a ray from the skull meets the sculpted surface.
  const eyes = [1, -1].map(x => { const d = V3(cfg.eye[0] * x, cfg.eye[1], cfg.eye[2]).normalize(), o = V3(0, H.y + .035 * cfg.hs, H.z + (s.kind === 4 ? .12 : .06) * cfg.hs); let t = .02; for (let i = 0; i < 60; i++) { const q = sd(o.x + d.x * t, o.y + d.y * t, o.z + d.z * t); t -= q * .8; if (Math.abs(q) < 5e-4) break; } return o.addScaledVector(d, t - cfg.er * .66); });
  const SI = new Uint16Array(n * 4), SW = new Float32Array(n * 4), M = new Float32Array(n * 4), D = new Float32Array(21);
  const furBy = b => b === NECK ? s.fur[1] : b === HEAD || b === JAW ? s.fur[2] : b >= T1 && b < FL ? s.fur[4] : b >= FL ? [s.fur[0] * .62, s.fur[0] * .34, s.fur[3]][(b - FL) % 3] : s.fur[0];
  for (let i = 0; i < n; i++) {
    const x = pos[i * 3], y = pos[i * 3 + 1], z = pos[i * 3 + 2]; D.fill(1); let mn = 1;
    for (const p of solid) { const d = Math.max(primDist(p, x, y, z), -.05); if (d < D[p.b]) D[p.b] = d; if (d < mn) mn = d; }
    const w = []; for (let b = 0; b < 21; b++) { const sharp = b === HEAD || b === JAW ? .012 : .032, q = Math.exp(-(D[b] - mn) / sharp); if (q > .004) w.push([q, b]); }
    w.sort((a, b) => b[0] - a[0]); w.length = Math.min(w.length, 4); const S = w.reduce((a, b) => a + b[0], 0); let fur = 0, head = 0, leg = 0;
    w.forEach(([q, b], k) => { q /= S; SI[i * 4 + k] = b; SW[i * 4 + k] = q; fur += q * furBy(b); if (b === HEAD || b === JAW) head += q; if (b >= FL) leg += q * [.25, .8, 1][(b - FL) % 3]; });
    const mouth = 1 - sstep(.004, .016, Math.abs(primDist(gap, x, y, z))), hz = (z - H.z) / cfg.hs, hy = (y - H.y) / cfg.hs;
    if (head > .3 && s.kind !== 4) { fur *= 1 - .6 * sstep(.1, .3, hz) * head; if (s.kind === 5) fur *= sstep(.10, -.02, hz); if ((s.kind === 1 || s.kind === 3) && Math.abs(x) > .1 && hy < .05 && hz < .14) fur += .035 * head; }
    if (s.kind === 5) fur *= 1 - .95 * sstep(.13, .22, z - s.J.chest[1]) * sstep(1.12, .78, Math.hypot(x / .27, (y - .98) / .2) + (fbm3(x * 14, y * 14, 3) - .5) * .5);
    let ed = 1; for (const e of eyes) ed = Math.min(ed, Math.hypot(x - e.x, y - e.y, z - e.z)); fur *= sstep(cfg.er * .9, cfg.er * 3, ed);
    M[i * 4] = head; M[i * 4 + 1] = leg; M[i * 4 + 2] = mouth * (head > .2 ? 1 : 0); M[i * 4 + 3] = fur * (1 - mouth);
  }
  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); geo.setIndex(tri); geo.computeVertexNormals();
  geo.setAttribute('skinIndex', new THREE.BufferAttribute(SI, 4)); geo.setAttribute('skinWeight', new THREE.BufferAttribute(SW, 4)); geo.setAttribute('aM', new THREE.BufferAttribute(M, 4));
  geo.boundingSphere = new THREE.Sphere(V3(0, .8, 0), 4);
  // Hard parts: nose, teeth, claws, horns, tongue.
  const X = [], add = (b, mat, g, x, y, z, rx = 0, rz = 0) => { g.applyMatrix4(mat4(x, y, z, rx, 0, rz)); X.push({ b, mat, g }); };
  const cone = (r, h) => { const g = new THREE.ConeGeometry(r, h, 7); g.translate(0, h / 2, 0); return g; }, ell = (a, b, c) => new THREE.SphereGeometry(1, 14, 10).applyMatrix4(mat4(0, 0, 0, 0, 0, 0, a, b, c));
  if (cfg.nose) { const [y, z, r] = cfg.nose; add(HEAD, 'nose', ell(r, r * .72, r * .6), 0, H.y + y, H.z + z - .026); }
  const [py, pz] = cfg.piv, jy = -Math.sin(cfg.open + .1), jz = Math.cos(cfg.open + .1), jl = cfg.muz * .66, tw = [.030, .042, .044, .042, .05, .05][s.kind] * cfg.hs;
  if (cfg.tooth) for (const x of [-1, 1]) {
    add(HEAD, 'tooth', cone(cfg.tooth * .2, cfg.tooth), x * tw, H.y - (s.kind === 5 ? .105 : .045) * cfg.hs, H.z + cfg.muz * (s.kind === 5 ? 1.25 : .93), Math.PI + .12); add(HEAD, 'tooth', cone(.007, .02), x * tw * .4, H.y - (s.kind === 5 ? .105 : .045) * cfg.hs, H.z + cfg.muz * (s.kind === 5 ? 1.35 : 1.0), Math.PI);
    add(JAW, 'tooth', cone(cfg.tooth * .17, cfg.tooth * .8), x * tw * .72, H.y + py - .01 + jy * jl, H.z + pz + jz * jl, .35);
    for (let i = 1; i < 4; i++) add(HEAD, 'tooth', cone(.009, .02), x * tw * 1.25, H.y - (s.kind === 5 ? .1 : .05) * cfg.hs, H.z + cfg.muz * (.93 - i * .14), Math.PI);
  }
  add(JAW, 'tongue', ell(tw * .8, .010, cfg.muz * .30), 0, H.y + py + .006 + jy * jl * .55, H.z + pz + jz * jl * .55, cfg.open + .02);
  if (s.kind === 4) { const horn = (r, h, bend) => { const g = new THREE.ConeGeometry(r, h, 14, 8); g.translate(0, h / 2, 0); const p = g.attributes.position; for (let i = 0; i < p.count; i++) { const t = p.getY(i) / h; p.setZ(i, p.getZ(i) - bend * t * t); } g.computeVertexNormals(); return g; };
    add(HEAD, 'horn', horn(.078, .44, .14), 0, H.y + .075, H.z + .50, .42); add(HEAD, 'horn', horn(.058, .21, .04), 0, H.y + .14, H.z + .30, .2); }
  else if (s.kind !== 5) for (const [x, f, b] of [[1, FL, BL], [-1, FR, BR]]) for (let i = 0; i < 4; i++) { const u = (i / 3 - .5) * 2, W = s.R.paw, r = W[1] * .2, len = s.kind === 0 ? .035 : s.kind === 2 ? .085 : .05;
    add(f + 2, 'claw', cone(r, len), J[f + 2].x + u * W[0] * .78, W[1] * .8, s.J.pz + W[2] * (1.12 - .16 * u * u), 1.95); add(b + 2, 'claw', cone(r, len * .7), J[b + 2].x + u * W[0] * .72, W[1] * .7, s.J.fz + W[2] * (1.1 - .16 * u * u), 1.95); }
  const parts = {}; for (const e of X) (parts[e.b + e.mat] ||= { b: e.b, mat: e.mat, list: [] }).list.push({ g: e.g, col: '#ffffff' });
  const hard = Object.values(parts).map(p => { const g = mergeGeos(p.list); g.translate(-J[p.b].x, -J[p.b].y, -J[p.b].z); return { b: p.b, mat: p.mat, g }; });
  return speciesCache[key] = { s, key, cfg, J, geo, hard, eyes, S: s.J.sh[0] / .70, lieY: s.R.rib[0] + .02 };
}

// ---------- Coat shader ----------
const COAT_GLSL = GLSL_NOISE + `
uniform vec3 cA,cB,cC,cD,uHead,uRim,uEye; uniform float uHS,uEye2; uniform float uDirt,uWound,uFlash,uFade; varying vec3 vRest,vNr; varying vec4 vM; varying float vShell;
vec3 coat(vec3 p,vec3 n,vec4 m){
 float ns=fbm(p*7.),nn=ns-.5,up=n.y; vec3 c=cA,q=(p-uHead)/uHS; float head=m.x,leg=m.y,ax=abs(p.x);
 float under=smoothstep(.05,-.65,up+nn*.7)*(1.-leg*.6);
 #if KIND==0
 c=mix(cA,cB,smoothstep(.4,.7,fbm(p*4.+9.))*.5); c=mix(c,cD,smoothstep(.15,.9,up+nn*.9)*(1.-leg)*(1.-head*.4)*.9);
 c=mix(c,cC,max(under,leg*.55)); float mz=head*smoothstep(.10,.2,q.z)*smoothstep(.055,-.01,q.y+nn*.03); c=mix(c,cC,max(mz,head*smoothstep(.0,-.06,q.y)));
 c=mix(c,cD,head*smoothstep(.17,.25,q.y)*.9); c=mix(c,cD,smoothstep(-.98,-1.1,p.z));
 #elif KIND==1
 c=mix(cA,cB,smoothstep(.2,1.,up)*.6); c=mix(c,cC,max(under,leg*smoothstep(.3,-.3,abs(n.x)-.6)*.5));
 c=mix(c,cC,head*max(smoothstep(.02,-.04,q.y),smoothstep(.035,.0,length(vec2(ax-.075,q.y-.125)))*step(.05,q.z)));
 float b=abs(fract(p.z*5.2+nn*1.5+p.y*.5)-.5)*2.,w=mix(.42,.2,smoothstep(.2,-.6,up))+nn*.3;
 float s1=smoothstep(w,w-.12,b)*(1.-leg)*(1.-head),lb=abs(fract(p.y*9.+nn*1.2)-.5)*2.,s2=smoothstep(.36,.22,lb+nn*.4)*leg*step(.12,p.y);
 float hb=abs(fract(length(vec2(q.x*.8,q.y-.02))*15.+nn*1.1)-.5)*2.,s3=smoothstep(.4,.25,hb)*head*smoothstep(.16,.10,q.z)*smoothstep(.06,.09,length(q.xy));
 float s4=p.z<-.8?smoothstep(.45,.3,abs(fract(p.z*7.)-.5)*2.):0.; c=mix(c,cD,clamp(max(max(s1,s2),max(s3,s4)),0.,1.)); c=mix(c,cD,head*smoothstep(.175,.2,q.y)*step(q.z,.02));
 #elif KIND==2
 c=mix(cA,cB,smoothstep(.35,.75,ns)*smoothstep(-.2,.6,up)); c=mix(c,cD,max(leg*.7,smoothstep(.1,-.7,up)*.5)); c=mix(c,cC,head*smoothstep(.13,.24,q.z)*.9);
 #elif KIND==3
 c=mix(cA,cC,max(under,head*smoothstep(.02,-.05,q.y)*smoothstep(.08,.18,q.z))); float d=length((p-uHead-vec3(0,-.13,-.12))*vec3(1.,.85,1.));
 float mane=smoothstep(.40,.33,d+nn*.05)*(1.-leg)*(1.-head*smoothstep(-.02,.06,q.z)); c=mix(c,mix(cB,cD,smoothstep(.12,-.3,q.z+q.y*.5+nn*.3)),mane); c=mix(c,cD,smoothstep(-1.4,-1.5,p.z));
 #elif KIND==4
 c=mix(cA,cD,smoothstep(.5,.75,fbm(p*3.))*.45); c=mix(c,cC,smoothstep(-.1,1.,up)*.5); float wr=abs(vnoise(p*vec3(9.,16.,16.))-.5)*2.; c*=mix(.72,1.,smoothstep(.0,.16,wr)); c=mix(c,cD,leg*smoothstep(.12,.03,p.y));
 #else
 c=mix(cA,cD,.4*ns); float sil=smoothstep(.0,-.35,p.z)*smoothstep(-.2,.5,up+nn*.5)*(1.-leg); c=mix(c,cB,sil*.85);
 float bare=smoothstep(.02,.008,m.w); c=mix(c,cC*(.7+.6*ns),bare); c*=1.-.6*head*smoothstep(.02,.0,abs(q.y-.0))*step(.24,q.z)*step(ax,.04)*step(.014,ax);
 #endif
 float ed=length(vec3(ax,p.yz)-uEye); c=mix(c,cD*.35,smoothstep(1.6,1.1,ed/uEye2)*head);
 c*=.88+.24*vnoise(p*22.); return c;}`;
const furShells = { n: 18 };
function coatMaterial(kind, U, fur) {
  const m = new THREE.MeshStandardMaterial({ roughness: kind === 4 ? .72 : .86, metalness: 0 });
  m.defines = { KIND: kind }; if (fur) { m.defines.FUR = 1; m.alphaToCoverage = true; }
  m.onBeforeCompile = sh => {
    Object.assign(sh.uniforms, U);
    sh.vertexShader = sh.vertexShader.replace('#include <common>', `#include <common>
      attribute vec4 aM; varying vec3 vRest,vNr; varying vec4 vM; varying float vShell; uniform float uTime;
      #ifdef FUR
      attribute float shell;
      #endif`).replace('#include <begin_vertex>', `vec3 transformed=position; vRest=position; vNr=normal; vM=aM; vShell=0.;
      #ifdef FUR
      vShell=shell; vec3 cb=mix(vec3(0.,-.55,-.85),vec3(0.,-1.,-.25),aM.y); cb-=normal*dot(cb,normal);
      float wv=sin(uTime*2.3+position.x*5.+position.z*4.)*.10; transformed+=normal*(aM.w*shell+.001)+(cb*.75+vec3(wv,0.,wv))*aM.w*shell*shell;
      #endif`);
    sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\n' + COAT_GLSL)
      .replace('#include <color_fragment>', `vec3 nR=normalize(vNr); vec3 cc=coat(vRest,nR,vM);
      cc=mix(cc,vec3(.30,.035,.04)*(1.-.6*smoothstep(.2,.02,vRest.z-uHead.z)),vM.z);
      float dn=fbm(vRest*5.+3.); float dirt=smoothstep(1.05-uDirt*.95,1.25-uDirt*.95,dn+.28*vM.y+.2*max(-nR.y,0.)); cc=mix(cc,vec3(.085,.055,.032)*(.6+dn),dirt*.92);
      float sc=smoothstep(.05,.0,abs(fract((vRest.z*2.+vRest.y*3.)*2.3)-.5))*step(.62,vnoise(vRest*vec3(3.,4.,3.)+17.)); cc=mix(cc,vec3(.35,.02,.015),sc*uWound*.8);
      #ifdef FUR
      if(vM.w<.004) discard; vec3 g=vRest*mix(150.,96.,smoothstep(.02,.07,vM.w)); vec3 id=floor(g),f=fract(g)-.5; float r=h31(id),len=.45+.55*r; float dd=length(f-(vec3(h31(id+3.),h31(id+7.),h31(id+11.))-.5)*.35);
      float th=.62*(1.-vShell/len); float a=smoothstep(th+.10,th-.10,dd); if(vShell>len||a<.08) discard; diffuseColor.a=a;
      float sf=smoothstep(.012,.06,vM.w); cc*=mix(mix(.82,.34,sf),1.16,pow(vShell,.8))*(1.+(r-.5)*mix(.10,.34,sf));
      #else
      cc*=mix(1.,.45,smoothstep(.02,.07,vM.w));
      #endif
      diffuseColor.rgb=cc;`)
      .replace('#include <normal_fragment_maps>', `#if KIND==4 || KIND==5
      #ifndef FUR
      { float hh=vnoise(vRest*42.)*.5+abs(vnoise(vRest*vec3(9.,16.,16.))-.5)*1.4; vec3 dx=dFdx(-vViewPosition),dy=dFdy(-vViewPosition); vec3 r1=cross(dy,normal),r2=cross(normal,dx); float det=dot(dx,r1); vec3 gr=sign(det)*(dFdx(hh)*r1+dFdy(hh)*r2)*.010; normal=normalize(abs(det)*normal-gr); }
      #endif
      #endif`)
      .replace('#include <opaque_fragment>', `float fr=pow(1.-clamp(dot(normal,normalize(vViewPosition)),0.,1.),3.); outgoingLight+=uRim*fr*(diffuseColor.rgb*1.6+.05)*(1.-vM.z);
      outgoingLight+=(diffuseColor.rgb*1.6+vec3(.5,.3,.16)*(.35+fr))*uFlash*.7; if(uFade>0.&&h31(floor(gl_FragCoord.xyz))<uFade) discard; gl_FragColor=vec4(outgoingLight,diffuseColor.a);`);
  };
  return m;
}
const HARD = {};
function hardMat(k) {
  return HARD[k] ||= new THREE.MeshStandardMaterial({ nose: { color: '#191414', roughness: .28 }, tooth: { color: '#f3ead2', roughness: .3 }, claw: { color: '#2b2420', roughness: .35 }, horn: { color: '#6d6152', roughness: .5 }, tongue: { color: '#b8434a', roughness: .35 } }[k]);
}
function eyeTexture(iris) {
  const c = document.createElement('canvas'); c.width = 4; c.height = 128; const x = c.getContext('2d'), g = x.createLinearGradient(0, 0, 0, 128);
  [[0, '#020202'], [.12, '#020202'], [.14, iris], [.30, iris], [.40, '#2a1408'], [.44, '#0a0504'], [.6, '#140c0a'], [1, '#140c0a']].forEach(([a, b]) => g.addColorStop(a, b));
  x.fillStyle = g; x.fillRect(0, 0, 4, 128); const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; return t;
}

// ---------- Poses ----------
const PF = ['pz', 'py', 'pitch', 'roll', 'yaw', 'sp', 'sy', 'np', 'ny', 'hp', 'hy', 'hr', 'jaw', 'tp', 'ty', 'fa', 'ba', 'flx', 'fly', 'flz', 'frx', 'fry', 'frz', 'blx', 'bly', 'blz', 'brx', 'bry', 'brz', 'pw', 'lie'];
const PI_ = {}; PF.forEach((n, i) => PI_[n] = i); const PN = PF.length;
const pose = (o = {}) => { const p = new Float32Array(PN); for (const k in o) p[PI_[k]] = o[k]; return p; };
const mirror = p => { const q = Float32Array.from(p), sw = (a, b) => { const t = q[PI_[a]]; q[PI_[a]] = q[PI_[b]]; q[PI_[b]] = t; };
  for (const k of ['roll', 'yaw', 'sy', 'ny', 'hy', 'hr', 'ty']) q[PI_[k]] *= -1; for (const c of ['x', 'y', 'z']) { sw('fl' + c, 'fr' + c); sw('bl' + c, 'br' + c); } for (const k of ['flx', 'frx', 'blx', 'brx']) q[PI_[k]] *= -1; return q; };
const K = (f, o, e) => ({ f, p: o === null ? null : o instanceof Float32Array ? o : pose(o), e });
const mirrorClip = c => c.map(k => ({ ...k, p: k.p && mirror(k.p) }));
const BASE = {
  stand: pose(), fight: pose({ py: -.06, np: -.18, hp: .06, sp: -.04, flz: .07, frz: -.05, blz: -.07, brz: .05, jaw: .08, tp: .15 }),
  guard: pose({ py: -.17, pz: -.12, np: -.42, hp: -.30, pitch: .10, flz: .10, frz: .06, flx: -.03, frx: .03, sp: .1 }),
  sit: pose({ pitch: .62, py: -.40, pz: -.02, blz: .24, brz: .24, blx: .05, brx: -.05, np: .05 }),
  sleep: pose({ py: -.50, flz: .24, frz: .20, blz: .26, brz: .26, blx: .07, brx: -.07, np: -.75, hp: -.05, ny: .5, sy: .2, tp: -.3, ty: .7 }),
  rest: pose({ py: -.48, flz: .24, frz: .22, blz: .26, brz: .24, blx: .07, brx: -.07, np: .1, tp: -.3, ty: .4 }),
  eat: pose({ pitch: -.16, py: -.10, np: -1.05, hp: -.35, flz: .14, frz: .02, flx: .05, frx: -.05 }),
  down: pose({ lie: 1, roll: 1.42, fa: 1, ba: 1, np: -.1, hp: -.05, flz: .18, frz: .05, fly: .05, blz: .1, brz: -.05, tp: -.1 }),
  air: pose({ pitch: .18, flz: .16, frz: .10, fly: .22, fry: .18, bly: .16, bry: .12, blz: .05, np: -.1, tp: .4 }),
  float: pose({ pitch: .75, roll: .35, fa: 1, ba: 1, np: .3, hp: .4, jaw: .6, flz: .15, frz: -.05, fly: .1, blz: .15, brz: -.1, tp: .4 }),
  hurt: pose({ pz: -.16, pitch: .10, np: .15, hp: .35, hy: .45, hr: .25, jaw: .5, py: -.05 }), hurtHi: pose({ pz: -.28, pitch: .38, np: .35, hp: .45, hy: -.4, jaw: .8, fa: .5, fly: .1, py: -.06 }),
  stun: pose({ py: -.14, np: -.35, hp: -.1, hr: .3, jaw: .3, flx: .06, frx: -.06 }), roar: pose({ pitch: .10, py: -.04, np: .22, hp: .22, jaw: 1, flz: .1, frz: .04, tp: .5 }),
  rear: pose({ pitch: 1.0, pz: -.05, py: .02, fa: 1, fly: .12, fry: .2, flz: .18, frz: .12, blz: .12, brz: -.04, np: .05, jaw: 1, hp: .1 }), howl: pose({ pitch: .60, py: -.38, blz: .24, brz: .24, np: .55, hp: .75, jaw: .55 })
};
const CLIP = {
  l1: [K(0, null), K(4, { pz: -.05, yaw: -.18, roll: -.08, fly: .42, flz: -.02, np: -.1, jaw: .2 }), K(7, { pz: .26, yaw: .26, roll: .14, pitch: .14, flx: -.2, fly: .62, flz: .78, np: .05, jaw: .5, blz: -.1, pw: .5 }, 1), K(11, { pz: .22, yaw: .3, flx: -.34, fly: .2, flz: .5, np: 0, jaw: .3 }), K(22, null)],
  l3: [K(0, null), K(6, { pz: -.2, py: -.14, np: -.35, hp: .3, jaw: .9, flz: .1, frz: .1 }), K(10, { pz: .52, py: -.04, np: .12, hp: .05, jaw: 1, flz: .3, frz: .2, blz: -.18, brz: -.12 }, 1), K(13, { pz: .5, np: .08, hp: -.15, hr: .45, jaw: .05, flz: .3, frz: .2 }), K(19, { pz: .3, np: -.1, hp: -.2, hr: -.5, jaw: .05, flz: .2 }), K(34, null)],
  heavy: [K(0, null), K(12, { pitch: 1.0, pz: -.08, fa: 1, fly: .42, fry: .46, flz: .1, frz: .06, jaw: .9, np: .1, hp: .1, blz: .1 }), K(16, { pitch: 1.05, pz: -.04, fa: 1, fly: .5, fry: .52, flz: .1, frz: .1, jaw: 1, np: .15, blz: .1 }), K(20, { pitch: -.10, py: -.14, pz: .34, flz: .56, frz: .50, np: -.25, jaw: .8, sp: -.1, blz: -.1 }, 1), K(28, { pitch: -.08, py: -.12, pz: .30, flz: .52, frz: .46, np: -.2, jaw: .3 }), K(44, null)],
  launch: [K(0, null), K(8, { py: -.24, pz: -.12, np: -.75, hp: -.3, pitch: -.08, flz: .1 }), K(12, { pitch: .62, pz: .34, py: .03, np: .55, hp: .6, jaw: .6, fa: .8, fly: .1, flz: .25, fry: .1, blz: -.12 }, 1), K(20, { pitch: .5, pz: .25, np: .4, hp: .4, fa: .8, fly: .1, flz: .15 }), K(38, null)],
  sweep: [K(0, null), K(6, { py: -.26, yaw: -.35, fly: .08, flx: .2, flz: .1, np: -.2 }), K(10, { py: -.28, yaw: .45, pz: .16, fly: .05, flx: -.45, flz: .8, np: -.1, hy: -.3, jaw: .5, pw: .3 }, 1), K(15, { py: -.24, yaw: .35, flx: -.5, fly: .03, flz: .5 }), K(28, null)],
  pounce: [K(0, null), K(9, { py: -.28, pz: -.18, np: -.2, jaw: .3, flz: .1, frz: .1 }), K(14, { pitch: .30, pz: .2, fa: 1, fly: .30, fry: .34, flz: .55, frz: .50, ba: 1, blz: -.42, brz: -.36, bly: .12, bry: .16, jaw: 1, np: .05, tp: .5, pw: .5 }, 1), K(26, { pitch: -.10, fa: .6, fly: .05, flz: .5, frz: .45, ba: .8, blz: -.2, brz: -.15, bly: .15, jaw: .7 }), K(34, { py: -.18, flz: .2, frz: .15, np: -.2 }), K(46, null)],
  air: [K(0, null), K(5, { pitch: .35, fa: 1, fly: .4, fry: .42, flz: .2, frz: .2, bly: .2, bry: .16, jaw: .7 }), K(9, { pitch: -.35, fa: 1, fly: -.02, fry: 0, flz: .55, frz: .5, ba: 1, blz: -.25, brz: -.2, jaw: 1, pw: .5 }, 1), K(24, { pitch: -.3, fa: 1, flz: .5, frz: .45, ba: 1, blz: -.25 })],
  grab: [K(0, null), K(6, { pz: .1, pitch: .5, fa: 1, fly: .2, fry: .2, flx: .1, frx: -.1, flz: .3, frz: .3, jaw: .8 }), K(9, { pz: .4, pitch: .45, fa: 1, fly: .15, fry: .15, flx: -.12, frx: .12, flz: .55, frz: .55, jaw: .9 }, 1), K(30, null)],
  toss: [K(0, { pz: .4, pitch: .45, fa: 1, fly: .15, fry: .15, flz: .5, frz: .5, jaw: .9 }), K(12, { pz: .1, pitch: .8, yaw: -.6, sy: -.3, fa: 1, fly: .4, fry: .4, flz: .3, frz: .3, np: .4, jaw: .4 }), K(18, { pz: .35, pitch: .1, yaw: .7, sy: .4, np: -.3, flz: .4, frz: .3, jaw: .6 }, 1), K(40, null)],
  roar: [K(0, null), K(10, { py: -.1, pz: -.12, np: -.3, hp: -.2, jaw: .2 }), K(16, BASE.roar, 1), K(38, BASE.roar), K(52, null)],
  charge: [K(0, null), K(12, { py: -.08, np: -.55, hp: -.35, pz: -.12, fly: .2 }), K(18, { py: -.04, np: -.5, hp: -.1, pz: .12, jaw: .2 }, 1), K(60, { py: -.04, np: -.5, hp: -.1, pz: .1 }), K(66, { np: .5, hp: .5, pitch: .3, pz: .3, fa: .5, fly: .1 }, 1), K(88, null)],
  hurl: [K(0, null), K(14, { pitch: .4, pz: -.1, fa: 1, fly: -.35, fry: -.35, flz: .1, frz: .1, np: -.3 }), K(24, { pitch: 1.05, pz: -.1, fa: 1, fly: .85, fry: .85, flx: -.12, frx: .12, flz: -.05, frz: -.05, np: .2, jaw: .8 }), K(30, { pitch: .25, pz: .25, fa: 1, fly: .1, fry: .1, flz: .55, frz: .55, np: -.1, jaw: 1 }, 1), K(52, null)],
  shake: [K(0, null), ...Array.from({ length: 9 }, (_, i) => K(8 + i * 5, { roll: (i % 2 ? .24 : -.24), hr: (i % 2 ? -.5 : .5), py: -.05, ty: i % 2 ? .6 : -.6 })), K(62, null)],
  hop: [K(0, null), K(6, { py: -.18, jaw: .3 }), K(14, { py: .30, pitch: .15, fly: .45, fry: .4, bly: .32, bry: .32, jaw: .5, tp: .6 }), K(24, { py: -.12, flz: .1, jaw: .4 }), K(34, null)],
  nuzzle: [K(0, null), K(14, { np: .15, hp: .25, hr: .4, ny: .2, tp: .5, ty: .5 }), K(30, { np: .1, hp: .2, hr: -.35, ny: -.15, tp: .5, ty: -.5 }), K(46, { np: .15, hp: .25, hr: .3, tp: .5, ty: .5 }), K(66, null)]
};
const REAR = { pitch: .95, pz: -.05, fa: 1, np: .1, hp: .1, jaw: 1, fly: .2, fry: .2, flz: .2, frz: .2, blz: .1 };
CLIP.l2 = mirrorClip(CLIP.l1);
CLIP.drum = [K(0, { ...REAR, flx: -.30, fly: .28, flz: .02 }), K(5, { ...REAR, frx: .30, fry: .28, frz: .02, flz: .25 }), K(10, { ...REAR, flx: -.30, fly: .28, flz: .02 })];
const clipLen = c => c[c.length - 1].f;
function sampleClip(c, f, base, out) {
  let i = 0; while (i < c.length - 1 && c[i + 1].f <= f) i++; const a = c[i], b = c[Math.min(i + 1, c.length - 1)], span = b.f - a.f; let t = span ? clamp((f - a.f) / span) : 0;
  t = b.e ? 1 - Math.pow(1 - t, 3) : t * t * (3 - 2 * t); const A = a.p || base, B = b.p || base; for (let k = 0; k < PN; k++) out[k] = A[k] + (B[k] - A[k]) * t; return out;
}

const _q = new THREE.Quaternion(), _q2 = new THREE.Quaternion(), _e = new THREE.Euler(), _a = V3(), _b = V3(), _c = V3(), _d = V3(), _t = V3();
class Beast {
  constructor(key, coat = {}, opt = {}) {
    const B = this.def = buildSpecies(key), s = this.s = B.s; this.key = key; this.S = B.S; this.pal = { ...s.pal, ...coat };
    this.g = new THREE.Group(); this.g.scale.setScalar(s.scale * (opt.size || 1));
    const col = c => ({ value: new THREE.Color(c) }), p = this.pal;
    this.U = { cA: col(p.A), cB: col(p.B), cC: col(p.C), cD: col(p.D), uHead: { value: B.J[HEAD].clone() }, uHS: { value: B.cfg.hs }, uEye: { value: B.eyes[0].clone() }, uEye2: { value: B.cfg.er }, uRim: { value: new THREE.Color(1, .8, .6) }, uDirt: { value: 0 }, uWound: { value: 0 }, uFlash: { value: 0 }, uFade: { value: 0 }, uTime: { value: 0 } };
    this.bones = B.J.map(() => new THREE.Bone()); this.bones.forEach((b, i) => { const pr = BONE_PARENT[i]; b.position.copy(B.J[i]); if (pr >= 0) { b.position.sub(B.J[pr]); this.bones[pr].add(b); } });
    this.offs = this.bones.map(b => b.position.clone());
    this.skel = new THREE.Skeleton(this.bones); this.body = new THREE.SkinnedMesh(B.geo, coatMaterial(s.kind, this.U, false));
    this.g.add(this.bones[0]); this.skel.boneInverses.forEach((m, i) => m.makeTranslation(-B.J[i].x, -B.J[i].y, -B.J[i].z)); // bind while bones are at rest
    this.body.bind(this.skel, new THREE.Matrix4()); this.body.castShadow = this.body.receiveShadow = true; this.body.frustumCulled = false; this.g.add(this.body);
    if (s.fur[0]) {
      const ig = new THREE.InstancedBufferGeometry(); for (const k in B.geo.attributes) ig.setAttribute(k, B.geo.attributes[k]); ig.setIndex(B.geo.index); ig.boundingSphere = B.geo.boundingSphere;
      this.shells = opt.shells || furShells.n; this.furGeo = ig; this.setShells(this.shells);
      this.fur = new THREE.SkinnedMesh(ig, coatMaterial(s.kind, this.U, true)); this.fur.bind(this.skel, new THREE.Matrix4()); this.fur.receiveShadow = true; this.fur.frustumCulled = false; this.g.add(this.fur);
    }
    for (const h of B.hard) { const m = new THREE.Mesh(h.g, hardMat(h.mat)); m.castShadow = h.mat === 'horn'; this.bones[h.b].add(m); }
    this.eyeTex = eyeTexture(p.iris); const em = this.eyeMat = new THREE.MeshStandardMaterial({ map: this.eyeTex, roughness: .08, emissive: '#ffffff', emissiveMap: this.eyeTex, emissiveIntensity: .25 }), r = B.cfg.er;
    this.lidMat = new THREE.MeshStandardMaterial({ color: new THREE.Color(p.D).lerp(new THREE.Color(p.A), .55), roughness: .8 }); this.lids = [];
    B.eyes.forEach((e, i) => { const eg = new THREE.Group(); eg.position.copy(e).sub(B.J[HEAD]); const dir = V3((i ? -1 : 1) * B.cfg.eye[0] * (s.kind === 4 ? 1.2 : .95), .08, B.cfg.eye[2]).normalize(); eg.quaternion.setFromUnitVectors(V3(0, 0, 1), dir);
      const ball = new THREE.Mesh(new THREE.SphereGeometry(r, 20, 24), em); ball.rotation.x = Math.PI / 2; eg.add(ball);
      const gl = new THREE.Mesh(new THREE.SphereGeometry(r * .16, 8, 6), new THREE.MeshBasicMaterial({ color: new THREE.Color(2.2, 2.2, 2.2) })); gl.position.set((i ? -1 : 1) * r * .28 + r * .1, r * .36, r * .9); eg.add(gl);
      const lid = new THREE.Mesh(new THREE.SphereGeometry(r * 1.09, 18, 9, 0, Math.PI * 2, 0, Math.PI / 2), this.lidMat); lid.rotation.order = 'ZXY'; eg.add(lid); this.lids.push(lid); this.bones[HEAD].add(eg); });
    this.cur = pose(); this.tgt = pose(); this.base = BASE.stand; this.clip = null; this.cf = 0; this.gait = 0; this.speed = 0; this.t = rand(10); this.blink = rand(3); this.eyesShut = 0; this.anger = 0; this.stiff = 14; this.lean = 0; this.shiver = 0; this.sway = 0;
    this.wq = this.bones.map(() => new THREE.Quaternion()); this.wp = this.bones.map(() => V3()); this.seg = {};
    for (const b of [FL, FR, BL, BR]) { const d1 = B.J[b + 1].clone().sub(B.J[b]), d2 = B.J[b + 2].clone().sub(B.J[b + 1]); this.seg[b] = { l1: d1.length(), l2: d2.length(), d1: d1.normalize(), d2: d2.normalize() }; }
    this.solve();
  }
  setShells(n) { if (!this.furGeo || this.sn === n) return; this.sn = n; this.furGeo.setAttribute('shell', new THREE.InstancedBufferAttribute(Float32Array.from({ length: n }, (_, i) => 1 - i / n), 1)); this.furGeo.instanceCount = n; }
  play(name, rate = 1, loop = false) { this.clip = CLIP[name]; this.cname = name; this.cf = 0; this.rate = rate; this.loop = loop; }
  stop() { this.clip = null; }
  // dt in seconds. Combat drives clips by setting cf directly and passing advance=false.
  update(dt, advance = true) {
    this.t += dt; const T = this.tgt, t = this.t; this.U.uTime.value = t;
    if (this.clip) { if (advance) this.cf += dt * 60 * this.rate; if (this.cf >= clipLen(this.clip)) { if (this.loop) this.cf = 0; else this.clip = null; } }
    if (this.clip) sampleClip(this.clip, this.cf, this.base, T); else T.set(this.base);
    const add = (k, v) => T[PI_[k]] += v, sp = Math.abs(this.speed), airborne = this.base === BASE.air || this.base === BASE.float, still = clamp(1 - sp), alive = this.dead ? 0 : 1;
    const br = Math.sin(t * (this.base === BASE.sleep ? 1.3 : 2.4) + 1) * alive; add('py', br * .008); add('sp', br * .012); add('np', Math.sin(t * 1.7) * .03 * alive); add('hy', Math.sin(t * .7) * .05 * alive * still);
    add('ty', (Math.sin(t * (this.wag ? 9 : 1.6)) * (this.wag ? .7 : .28)) * alive); add('yaw', this.lean);
    if (this.base === BASE.fight && !this.clip && sp < .2) { const w = Math.sin(t * 4.2); add('py', Math.abs(w) * .025); add('pz', w * .02); }
    if (sp > .05 && !this.clip && !airborne && T[PI_.lie] < .5) {
      const run = sstep(2.6, 5.5, sp), A = lerp(.17, .34, run) * Math.min(1, .5 + sp * .5), dir = Math.sign(this.speed); this.gait += dt * Math.PI * (sp / this.S) / (2 * A) * .92 * dir;
      const foot = (k, ph) => { const f = ((this.gait / (Math.PI * 2) + ph) % 1 + 1) % 1; let z, y = 0; if (f < .5) z = A * (1 - f * 4); else { const u = (f - .5) * 2; z = A * (-1 + 2 * sstep(0, 1, u)); y = Math.sin(u * Math.PI) * lerp(.13, .24, run); } add(k + 'z', z); add(k + 'y', y); };
      foot('fl', 0); foot('fr', lerp(.5, .14, run)); foot('bl', lerp(.5, .55, run)); foot('br', lerp(0, .68, run));
      const g = this.gait; add('py', Math.sin(g * 2) * .014 * (1 - run) + Math.sin(g + 1) * .05 * run); add('pitch', Math.sin(g) * .11 * run); add('sp', Math.sin(g + .6) * .16 * run); add('np', Math.sin(g * 2 + 1) * .04 - .12 * run); add('roll', Math.sin(g) * .03 * (1 - run)); add('sy', Math.sin(g) * .06 * (1 - run)); add('tp', .35 * run);
    }
    if (this.shiver) add('roll', Math.sin(t * 55) * .02 * this.shiver);
    const k = 1 - Math.exp(-(this.clip ? 38 : this.stiff) * dt), C = this.cur; for (let i = 0; i < PN; i++) C[i] += (T[i] - C[i]) * k;
    this.solve();
    this.blink -= dt; if (this.blink < -.14) this.blink = rand(1.5, 5); const shut = Math.max(this.eyesShut, this.blink < 0 ? 1 : 0); this.lid = lerp(this.lid ?? 0, shut, 1 - Math.exp(-22 * dt));
    this.lids.forEach((l, i) => { l.rotation.x = lerp(-.30 + this.anger * .34, 1.4, this.lid); l.rotation.z = (i ? 1 : -1) * (.10 + this.anger * .36) * (1 - this.lid); });
    this.U.uFlash.value = damp(this.U.uFlash.value, 0, 16, Math.max(dt, .008));
  }
  solve() {
    const c = n => this.cur[PI_[n]], J = this.def.J, S = this.S, Q = this.wq, W = this.wp, O = this.offs, lie = c('lie'), pitch = c('pitch');
    W[0].copy(J[HIPS]); W[0].y = lerp(W[0].y + c('py') * S, this.def.lieY, lie); W[0].z += c('pz') * S; Q[0].setFromEuler(_e.set(-pitch, c('yaw'), c('roll'), 'YXZ'));
    const fk = (i, rx, ry, rz) => { const p = BONE_PARENT[i]; Q[i].copy(Q[p]).multiply(_q.setFromEuler(_e.set(-rx, ry, rz, 'YXZ'))); W[i].copy(O[i]).applyQuaternion(Q[p]).add(W[p]); };
    const st = -pitch * .78 * (1 - lie), sp = c('sp'), sy = c('sy');
    fk(SPINE, sp * .5, sy * .5, 0); fk(CHEST, sp * .5, sy * .5, 0); fk(NECK, c('np') * .75 + st * .6, c('ny') * .7 + c('hy') * .3, 0); fk(HEAD, c('hp') + c('np') * .1 + st * .4, c('hy') * .7 + c('ny') * .3, c('hr')); fk(JAW, (1 - clamp(c('jaw') * .86, 0, 1)) * this.def.cfg.open * 1.12, 0, 0);
    const tp = c('tp'), ty = c('ty'); fk(T1, -tp * .7, ty * .5, 0); fk(T1 + 1, -tp * .5, ty * .6, 0); fk(T1 + 2, -tp * .3, ty * .7, 0);
    const leg = (b, par, n, rel, pole, front) => {
      W[b].copy(O[b]).applyQuaternion(Q[par]).add(W[par]); const g = this.seg[b], ox = c(n + 'x') * S, oy = c(n + 'y') * S, oz = c(n + 'z') * S;
      _t.copy(J[b + 2]); if (rel > 0) { _a.copy(J[b + 2]).sub(J[par]).applyQuaternion(Q[par]).add(W[par]); _t.lerp(_a, rel); } _t.x += ox; _t.y += oy; _t.z += oz;
      _a.copy(_t).sub(W[b]); let d = _a.length(); const mx = (g.l1 + g.l2) * .995, mn = Math.abs(g.l1 - g.l2) + .04; const D = clamp(d, mn, mx); _a.multiplyScalar(1 / (d || 1));
      const x = (D * D + g.l1 * g.l1 - g.l2 * g.l2) / (2 * D), h = Math.sqrt(Math.max(0, g.l1 * g.l1 - x * x));
      _b.set(0, 0, pole).applyQuaternion(Q[par]); _b.addScaledVector(_a, -_b.dot(_a)); if (_b.lengthSq() < 1e-5) _b.set(0, 1, 0).applyQuaternion(Q[par]); _b.normalize();
      _c.copy(_a).multiplyScalar(x).addScaledVector(_b, h); // knee, relative to the hip
      _d.copy(g.d1).applyQuaternion(Q[par]); Q[b].copy(_q.setFromUnitVectors(_d, _b.copy(_c).normalize())).multiply(Q[par]); W[b + 1].copy(W[b]).add(_c);
      _b.copy(_a).multiplyScalar(D).sub(_c).normalize(); _d.copy(g.d2).applyQuaternion(Q[b]); Q[b + 1].copy(_q.setFromUnitVectors(_d, _b)).multiply(Q[b]); W[b + 2].copy(W[b + 1]).addScaledVector(_b, g.l2);
      const lift = Math.max(rel, clamp(oy * 3.2, 0, .8)); _q2.identity().slerp(Q[b + 1], lift); if (front && c('pw')) _q2.multiply(_q.setFromEuler(_e.set(-c('pw'), 0, 0))); Q[b + 2].copy(_q2);
    };
    leg(FL, CHEST, 'fl', c('fa'), -1, 1); leg(FR, CHEST, 'fr', c('fa'), -1, 1); leg(BL, HIPS, 'bl', c('ba'), 1); leg(BR, HIPS, 'br', c('ba'), 1);
    for (let i = 0; i < 21; i++) { const p = BONE_PARENT[i], b = this.bones[i]; if (p < 0) { b.quaternion.copy(Q[0]); b.position.copy(W[0]); } else b.quaternion.copy(_q.copy(Q[p]).invert()).multiply(Q[i]); }
  }
  bonePos(i, out = V3()) { return out.copy(this.wp[i]).applyMatrix4(this.g.matrixWorld); }
  mouth(out = V3()) { return out.set(0, -.04, this.def.cfg.muz).applyQuaternion(this.wq[HEAD]).add(this.wp[HEAD]).applyMatrix4(this.g.matrixWorld); }
  dispose() { this.body.material.dispose(); this.fur?.material.dispose(); this.eyeTex.dispose(); this.eyeMat.dispose(); this.lidMat.dispose(); this.furGeo?.dispose(); this.g.removeFromParent(); }
}
