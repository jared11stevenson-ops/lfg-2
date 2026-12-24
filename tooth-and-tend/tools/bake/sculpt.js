// Animals are sculpted from signed-distance shapes, meshed with surface nets, skinned to a 21-bone rig,
// with fur length, comb direction and coat pattern stored per vertex. Godot adds the fur shells and the motion.
const BONE_PARENT = [-1, 0, 1, 2, 3, 4, 0, 6, 7, 2, 9, 10, 2, 12, 13, 0, 15, 16, 0, 18, 19];
const HIPS = 0, SPINE = 1, CHEST = 2, NECK = 3, HEAD = 4, JAW = 5, T1 = 6, FL = 9, FR = 12, BL = 15, BR = 18;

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
  return { s, key, cfg, J, geo, hard, eyes, M, S: s.J.sh[0] / .70, lieY: s.R.rib[0] + .02 };
}

