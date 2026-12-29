// Small parts, one mesh.
import * as THREE from 'three';

/** Collects boxes, tubes and panels into one mesh, so thousands of parts cost a single draw. */
export class Soup {
  constructor() { this.P = []; this.N = []; this.C = []; this.I = []; }
  quad(a, b, c, d, col) { const o = this.P.length / 3, ux = c[0] - a[0], uy = c[1] - a[1], uz = c[2] - a[2], vx = d[0] - b[0], vy = d[1] - b[1], vz = d[2] - b[2]; /* the diagonals still give a normal when two corners meet, as at a hipped roof end */ let nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx; const l = Math.hypot(nx, ny, nz) || 1; nx /= l; ny /= l; nz /= l; for (const p of [a, b, c, d]) { this.P.push(p[0], p[1], p[2]); this.N.push(nx, ny, nz); this.C.push(col[0], col[1], col[2]); } this.I.push(o, o + 1, o + 2, o, o + 2, o + 3); }
  /** Box at a point, turned to face along (nx, nz): w across, h up, d along. */
  box(x, y, z, w, h, d, nx, nz, col) {
    const tx = nz, tz = -nx, q = (a, b, c) => [x + tx * a * w / 2 + nx * c * d / 2, y + b * h / 2, z + tz * a * w / 2 + nz * c * d / 2], F = [[[-1, -1, 1], [1, -1, 1], [1, 1, 1], [-1, 1, 1]], [[1, -1, -1], [-1, -1, -1], [-1, 1, -1], [1, 1, -1]], [[1, -1, 1], [1, -1, -1], [1, 1, -1], [1, 1, 1]], [[-1, -1, -1], [-1, -1, 1], [-1, 1, 1], [-1, 1, -1]], [[-1, 1, 1], [1, 1, 1], [1, 1, -1], [-1, 1, -1]], [[-1, -1, -1], [1, -1, -1], [1, -1, 1], [-1, -1, 1]]];
    for (const f of F) this.quad(...f.map(v => q(...v)), col);
  }
  tube(a, b, r, col, n = 7) {
    const dx = b[0] - a[0], dy = b[1] - a[1], dz = b[2] - a[2], L = Math.hypot(dx, dy, dz) || 1, D = [dx / L, dy / L, dz / L], h = Math.abs(D[1]) > .9 ? [1, 0, 0] : [0, 1, 0]; let ux = D[1] * h[2] - D[2] * h[1], uy = D[2] * h[0] - D[0] * h[2], uz = D[0] * h[1] - D[1] * h[0]; const l = Math.hypot(ux, uy, uz); ux /= l; uy /= l; uz /= l; const vx = D[1] * uz - D[2] * uy, vy = D[2] * ux - D[0] * uz, vz = D[0] * uy - D[1] * ux, o = this.P.length / 3;
    for (let i = 0; i <= n; i++) { const t = i / n * 6.28319, c = Math.cos(t), s = Math.sin(t), nx = ux * c + vx * s, ny = uy * c + vy * s, nz = uz * c + vz * s; for (const p of [a, b]) { this.P.push(p[0] + nx * r, p[1] + ny * r, p[2] + nz * r); this.N.push(nx, ny, nz); this.C.push(col[0], col[1], col[2]); } if (i) { const k = o + i * 2; this.I.push(k - 2, k - 1, k, k - 1, k + 1, k); } }
  }
  mesh(mat, shadow = false) { const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(this.P, 3)); g.setAttribute('normal', new THREE.Float32BufferAttribute(this.N, 3)); g.setAttribute('color', new THREE.Float32BufferAttribute(this.C, 3)); g.setIndex(this.I); const m = new THREE.Mesh(g, mat); m.castShadow = m.receiveShadow = shadow; return m; }
}
