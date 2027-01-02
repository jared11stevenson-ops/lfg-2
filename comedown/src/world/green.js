// Things that grow: leaf cards on twigs, and tufts of grass that nobody has cut.
import { mt } from '../geo.js';
import { hex, norm, cross } from '../math.js';
const leaf = h => mt('fabric', hex(h), { f: 2, sway: .9 });
export const LEAF = ['#5d6a3a', '#6f7a42', '#4a5733', '#7d7440'].map(leaf), DEAD = ['#7a5a2c', '#8a6a34', '#6a4d2a', '#9a5f30'].map(leaf);
const GRASS = ['#6f7a46', '#7f8650', '#5f6a3c', '#948a56'].map(leaf);
// A bush: a dark heart, and a shell of leaves that all point roughly outward.
export function shrub(g, r, x, y, z, w = .8, h = .7, L = LEAF, n = 120) {
  g.det(() => { const core = mt('fabric', hex('#2f3520'), { f: 2 }); for (let i = 0; i < 3; i++) g.sphere([x + r.range(-.25, .25) * w, y + h * .42, z + r.range(-.2, .2) * w], w * .42, core, { seg: 7, sc: [1, h / w * .8, .9] });
    for (let i = 0; i < n; i++) { const a = r.range(0, 6.28), u = r.range(-.15, 1), c = Math.sqrt(1 - u * u), d = [Math.sin(a) * c, u, Math.cos(a) * c], k = r.range(.78, 1.1), p = [x + d[0] * w * .62 * k, y + h * .38 + d[1] * h * .6 * k, z + d[2] * w * .58 * k], s = r.range(.045, .085) * (w * .5 + .6), t = norm(cross(d, [r.range(-1, 1), r.range(-.3, 1), r.range(-1, 1)])), b = norm(cross(d, t)), m = L[r.int(0, L.length - 1)], o = .35 * s; if (p[1] < y + .03) continue;
      const q = (i, j) => [p[0] + t[0] * i * s + b[0] * j * s + d[0] * o * (1 - Math.abs(i)), p[1] + t[1] * i * s + b[1] * j * s + d[1] * o * (1 - Math.abs(i)), p[2] + t[2] * i * s + b[2] * j * s + d[2] * o * (1 - Math.abs(i))]; g.sheet(q(-1, 0), q(-.1, -.5), q(1, 0), q(-.1, .5), m, { two: true }); } });
}
export function tuft(g, r, x, y, z, h = .3, n = 6) { g.det(() => { const m = GRASS[r.int(0, 3)]; for (let i = 0; i < n; i++) { const a = r.range(0, 6.28), d = r.range(0, .12), w = r.range(.014, .03), H = h * r.range(.55, 1.1), lx = Math.sin(a) * H * .45, lz = Math.cos(a) * H * .45, X = x + Math.sin(a) * d, Z = z + Math.cos(a) * d, cx = Math.cos(a) * w, cz = -Math.sin(a) * w; g.sheet([X - cx, y, Z - cz], [X + cx, y, Z + cz], [X + cx * .6 + lx * .35, y + H * .62, Z + cz * .6 + lz * .35], [X - cx * .6 + lx * .35, y + H * .62, Z - cz * .6 + lz * .35], m, { two: true }); g.sheet([X - cx * .6 + lx * .35, y + H * .62, Z - cz * .6 + lz * .35], [X + cx * .6 + lx * .35, y + H * .62, Z + cz * .6 + lz * .35], [X + lx + .002, y + H, Z + lz], [X + lx - .002, y + H, Z + lz], m, { two: true }); } }); }
export function meadow(g, r, x0, x1, z0, z1, n, skip, y = 0) { for (let i = 0; i < n; i++) { const x = r.range(x0, x1), z = r.range(z0, z1); if (!skip?.(x, z)) tuft(g, r, x, y, z, r.range(.12, .3), 7); } }
