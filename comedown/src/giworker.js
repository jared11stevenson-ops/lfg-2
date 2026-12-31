// Bakes GI proxy primitives into a banded distance volume, an albedo/emission volume and a top-down height map.
// prims: Float32Array, stride 20: type, cx,cy,cz, hx,hy,hz, m00..m22 (world->local rotation, 9), r,g,b(0..1 linear), emissive
const BAND = 10, ST = 20;
self.onmessage = e => {
  const { id, prims, origin: [ox, oy, oz], vox, dims: [X, Y, Z] } = e.data, N = X * Y * Z, D = new Float32Array(N).fill(BAND), C = new Uint8Array(N * 4), T = new Float32Array(X * Z).fill(-100);
  for (let k = 0; k < prims.length; k += ST) {
    const ty = prims[k], cx = (prims[k + 1] - ox) / vox - .5, cy = (prims[k + 2] - oy) / vox - .5, cz = (prims[k + 3] - oz) / vox - .5, hx = prims[k + 4] / vox, hy = prims[k + 5] / vox, hz = prims[k + 6] / vox;
    const a = prims[k + 7], b = prims[k + 8], c = prims[k + 9], d = prims[k + 10], f = prims[k + 11], g = prims[k + 12], h = prims[k + 13], i = prims[k + 14], j = prims[k + 15];
    const ex = Math.abs(a) * hx + Math.abs(d) * hy + Math.abs(h) * hz, ey = Math.abs(b) * hx + Math.abs(f) * hy + Math.abs(i) * hz, ez = Math.abs(c) * hx + Math.abs(g) * hy + Math.abs(j) * hz;
    const x0 = Math.max(0, Math.ceil(cx - ex - BAND)), x1 = Math.min(X - 1, Math.floor(cx + ex + BAND)), y0 = Math.max(0, Math.ceil(cy - ey - BAND)), y1 = Math.min(Y - 1, Math.floor(cy + ey + BAND)), z0 = Math.max(0, Math.ceil(cz - ez - BAND)), z1 = Math.min(Z - 1, Math.floor(cz + ez + BAND));
    if (x0 > x1 || y0 > y1 || z0 > z1) continue;
    const R = prims[k + 16] * 255 | 0, G = prims[k + 17] * 255 | 0, B = prims[k + 18] * 255 | 0, E = Math.sqrt(Math.min(prims[k + 19], 32) / 32) * 255 | 0;
    for (let y = y0; y <= y1; y++) for (let z = z0; z <= z1; z++) {
      let n = x0 + X * (z + Z * y), px = x0 - cx, py = y - cy, pz = z - cz;
      let lx = a * px + b * py + c * pz, ly = d * px + f * py + g * pz, lz = h * px + i * py + j * pz;
      for (let x = x0; x <= x1; x++, n++, lx += a, ly += d, lz += h) {
        let s;
        if (ty === 0) { const qx = Math.abs(lx) - hx, qy = Math.abs(ly) - hy, qz = Math.abs(lz) - hz, mx = qx > 0 ? qx : 0, my = qy > 0 ? qy : 0, mz = qz > 0 ? qz : 0; s = Math.sqrt(mx * mx + my * my + mz * mz) + Math.min(0, Math.max(qx, qy, qz)); }
        else if (ty === 1) { const q = Math.sqrt(lx * lx + lz * lz) - hx, w = Math.abs(ly) - hy; s = Math.min(Math.max(q, w), 0) + Math.hypot(q > 0 ? q : 0, w > 0 ? w : 0); }
        else s = Math.sqrt(lx * lx + ly * ly + lz * lz) - hx;
        const o = D[n]; if (s < o || (E && s < .9 && C[n * 4 + 3] === 0)) { if (s < o) D[n] = s; if (s < 2.5) { C[n * 4] = R; C[n * 4 + 1] = G; C[n * 4 + 2] = B; C[n * 4 + 3] = E; } }
        if (s <= .5) { const t = x + X * z, H = oy + (y + .5) * vox; if (H > T[t]) T[t] = H; }
      }
    }
  }
  const S = new Uint8Array(N); for (let n = 0; n < N; n++) { const v = (D[n] / BAND * .5 + .5) * 255; S[n] = v < 0 ? 0 : v > 255 ? 255 : v; }
  self.postMessage({ id, S, C, T, origin: [ox, oy, oz], vox }, [S.buffer, C.buffer, T.buffer]);
};
