# Lion, stage 3b: coat colour, markings and short-fur relief, painted per texel.   python lion_paint.py dir
# The sculpt's own texture is used only as a map of where lips, nose, lids, pads and pale fur are; every colour is new.
import sys, numpy as np; from PIL import Image; from scipy.ndimage import distance_transform_edt, gaussian_filter
D = sys.argv[1]; Z = np.load(D + '/maps.npz'); M = np.load(D + '/marks.npz'); a = Z['a']; Y, X = np.nonzero(a); P = Z['pos'][a].astype(np.float64); Nn = Z['nn'][a]; Nn = Nn / (np.linalg.norm(Nn, axis=1, keepdims=True) + 1e-9); S = Z['col'][a]; kind = np.round(Z['kind'][a]).astype(int); ao = np.clip(Z['ao'][a], 0, 1); n = len(P)
sm = lambda a, b, t: (lambda t: t * t * (3 - 2 * t))(np.clip((t - a) / (b - a), 0, 1)); hexc = lambda h: (np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255.) ** 2.2
from concurrent.futures import ThreadPoolExecutor; pool = ThreadPoolExecutor(4)
def noise(P, s, seed=0): return np.concatenate(list(pool.map(lambda q: noise_(q, s, seed), np.array_split(P.astype(np.float32), 24))))
def noise_(P, s, seed):
    P = P * s + 100 + seed * 7.31; i = np.floor(P); t = P - i; t = t * t * (3 - 2 * t); h = lambda i: ((np.sin(i[:, 0] * 127.1 + i[:, 1] * 311.7 + i[:, 2] * 74.7) * 43758.5453) % 1.); r = 0
    for c in range(8): o = np.array([c & 1, c >> 1 & 1, c >> 2]); r = r + h(i + o) * np.prod(np.where(o, t, 1 - t), 1)
    return r
x, y, z = P.T; ax = np.abs(x); nx, ny, nz = Nn.T; body = kind == 0; E = M['eye']; head = sm(-.56, -.66, y) * sm(.86, .93, z)
base = np.tile(hexc('#b08d62'), (n, 1))
def mix(c, w): w = np.clip(w, 0, 1)[:, None]; base[:] = base * (1 - w) + hexc(c) * w
# ---- coat: grey-tan, greyer on the back, warm on the flank, cream beneath and inside the legs
mix('#876c49', .8 * sm(.25, .95, nz) * sm(.7, .9, z)); mix('#b98f58', .45 * sm(.5, .72, z) * sm(.6, .1, np.abs(nz)) * sm(.3, .65, noise(P, 3.2))); mix('#d9c49d', .85 * sm(-.1, -.75, nz) * sm(.95, .6, z) * sm(.2, .4, z)); mix('#d3bc92', .7 * sm(.15, .8, -np.sign(x) * nx) * sm(.75, .55, z)); mix('#c4a679', .55 * sm(.42, .1, z)); mix('#d8c6a4', .45 * sm(.10, .02, z))
mix('#7d623f', .22 * sm(.52, .75, noise(P, 7, 3)) * sm(.4, .6, z)); mix('#221813', sm(1.42, 1.50, y) * sm(.6, .5, z))
elbow = np.exp(-(((y + .02) / .05) ** 2 + ((z - .6) / .06) ** 2)); mix('#8d6f48', .35 * elbow); hock = sm(.985, 1.03, y) * sm(.22, .28, z) * sm(.40, .34, z); mix('#6b5136', .5 * hock)
# ---- face
g = lambda c, r: np.exp(-(((ax - c[0]) / r[0]) ** 2 + ((y - c[1]) / r[1]) ** 2 + ((z - c[2]) / r[2]) ** 2)); ex, ey, ez = E[0], E[1] - .028, E[2]
mix('#a17b4e', .85 * head); mix('#7d5a37', .7 * head * sm(.06, .02, ax) * sm(-.80, -.88, y) * sm(1.02, 1.06, z)); mix('#94703f', .35 * head * sm(1.12, 1.2, z) * sm(.55, .8, noise(P * [1, .4, .4], 60, 5)))   # nose bridge and brow
mix('#c9ab7e', .6 * head * sm(.06, .11, ax) * sm(1.10, 1.02, z)); mix('#e2d0ac', .62 * g((ex + .002, ey - .004, ez - .034), (.032, .06, .014))); mix('#d6bd90', .5 * g((ex - .012, ey, ez + .038), (.022, .05, .014)))                                           # pale below and above the eye
lum = S @ np.array([.3, .59, .11]); sat = 1 - S.min(1) / (S.max(1) + 1e-6); pale = sm(.16, .34, lum) * sm(.75, .4, sat) * body; pink = sm(1.05, 1.5, S[:, 2] / (S[:, 1] + 1e-4)) * sm(.02, .05, S[:, 0]) * body; black = sm(.030, .010, lum) * body
muzz = head * sm(-.80, -.86, y) * sm(1.045, 1.0, z); mix('#dcc9a6', .85 * muzz); mix('#ddccad', np.maximum(pale * head * sm(1.02, .98, z), .95 * head * sm(-.76, -.80, y) * sm(.955, .935, z)))
# whisker rows: four lines of dark spots on each side of the muzzle
for r, zr in enumerate((1.002, .986, .970, .955)):
    for i in range(5): d2 = (y + .905 - i * .0175 - r * .004) ** 2 + (z - zr + i * .0015) ** 2; mix('#4a3626', .8 * np.exp(-d2 / .0021 ** 2) * sm(.02, .035, ax) * head)
mix('#1d1310', .95 * black * head * sm(-.60, -.68, y)); tear = np.exp(-(((ax - (ex - .030 - .10 * np.clip(ez - .008 - z, 0, .05))) / .0055) ** 2)) * sm(ez - .055, ez - .025, z) * sm(ez + .004, ez - .006, z) * sm(-.76, -.79, y); mix('#3a2717', .5 * tear)
rim = sm(.0255, .0185, np.sqrt((ax - ex) ** 2 * .62 + (z - ez + .001) ** 2 * 2.6 + 1.1 * np.clip(np.abs(y - ey) - .012, 0, 1) ** 2)) * head; mix('#1f1511', .92 * rim)
# nose leather, lips, mouth lining
nose = pink * sm(-.86, -.885, y) * sm(.985, 1.0, z); mix('#6b4238', nose); mix('#1b1210', nose * sm(.4, .75, noise(P, 90, 6)) * .5); mix('#241715', .85 * black * sm(-.88, -.9, y)); lining = pink * (1 - nose); mix('#6e2e30', lining)
earb = np.exp(-(((y + .612) / .05) ** 2 + ((z - 1.17) / .06) ** 2)) * sm(.10, .115, ax); back = earb * sm(.0, .5, ny); mix('#2b1f17', .85 * back * sm(1.14, 1.18, z)); mix('#d6c19a', .7 * earb * sm(.1, -.4, ny)); mix('#6a4b32', .6 * earb * sm(.1, -.4, ny) * sm(.75, .4, ao))
pads = black * sm(.06, .03, z) + body * sm(-.6, -.85, nz) * sm(.02, .008, z); mix('#241a16', .95 * np.clip(pads, 0, 1))
# ---- fur: noise smeared along the way the hair lies
nosep = np.array([0, -.95, 1.02]); hf = P - nosep; hf[:, 2] *= .7; flow = np.tile(np.array([0., 1., -.32]), (n, 1)); leg = np.maximum(sm(.66, .5, z), sm(1.02, 1.12, y))[:, None]; flow = flow * (1 - leg) + np.array([0, .12, -1.]) * leg; flow = flow * (1 - head[:, None]) + hf / np.linalg.norm(hf, axis=1, keepdims=True) * head[:, None]; flow -= Nn * (flow * Nn).sum(1, keepdims=True); flow /= np.linalg.norm(flow, axis=1, keepdims=True) + 1e-6; side = np.cross(Nn, flow)
fl = flow + ((noise(P, 26, 1) - .5) * .9)[:, None] * side; ln = (.0042 - .0018 * head)[:, None]; fr = 480; fur = sum(noise(P + fl * ln * k, fr) for k in range(-3, 4)) / 7; fur = np.clip((fur - .5) * 2.6 + .5, 0, 1); lock = sum(noise(P + fl * .008 * k, 95, 2) for k in (-1, 0, 1)) / 3; hairy = np.clip(1 - nose - lining - np.clip(pads, 0, 1) - black * head * .8, 0, 1) * body
base *= 1 + (hairy * ((.62 + .52 * fur + .24 * lock) * (1 - .4 * head) + .4 * head * (.9 + .15 * fur) - 1))[:, None]; tip = hairy * sm(.72, .95, fur) * (.20 - .13 * head); mix('#e6d3ac', tip * sm(.05, .2, base[:, 0]))
# ---- teeth, tongue, claws keep their own colours, cleaned up
t = kind == 1; tong = t & (S[:, 0] > 2.2 * S[:, 1]); tooth = t & ~tong; base[tooth] = hexc('#e6dabb') * (.55 + .5 * np.clip(lum[tooth] / .35, 0, 1))[:, None]; base[tong] = hexc('#a2585a') * (.7 + .5 * noise(P[tong], 300))[:, None]; c = kind == 2; base[c] = hexc('#c9b592') * (.45 + .6 * np.clip(lum[c] / .3, 0, 1))[:, None]
ao = .3 + .7 * ao ** .9; base *= (.5 + .5 * ao)[:, None]
mz = np.maximum(sm(-.52, -.44, y) * sm(.02, -.06, y) * sm(.62, .72, z), 0) * (1 - head); mix('#5d4229', .8 * mz) # skin under the mane
rough = np.full(n, .86); rough -= .45 * nose + .4 * lining + .3 * black * head * sm(-.7, -.8, y); rough[tooth] = .35; rough[tong] = .5; rough[c] = .45
N = a.shape[0]; _, ix = distance_transform_edt(~a, return_indices=True)
def img(v, name, srgb): I = np.zeros((N, N, 3), np.float32); I[Y, X] = v; I = np.clip(I[ix[0], ix[1]], 0, 1) ** (1 / 2.2 if srgb else 1); Image.fromarray((I[::-1] * 255 + .5).astype(np.uint8)).save(f'{D}/{name}.jpg', quality=92, subsampling=0)
body[:] = body; base[body] *= .86; img(base, 'color', True); img(np.stack([ao, rough, rough * 0], 1), 'orm', False)
nm = Z['nrm'][a] * 2 - 1; miss = (Z['hit'][a] < .5) | (nm[:, 2] < .35) | (np.linalg.norm(nm, axis=1) < .5) | (kind > 0); nm[miss] = (0, 0, 1); lipz = head * sm(-.68, -.72, y) * sm(.975, .955, z) * sm(.90, .92, z); nm[:, :2] *= (1 - .8 * lipz)[:, None]
H = np.zeros((N, N), np.float32); H[Y, X] = (fur * .75 + lock * .5) * hairy; H = H[ix[0], ix[1]]; gy, gx = np.gradient(H); amp = .75 * (1 - .35 * head); nm[:, 0] -= gx[Y, X] * amp; nm[:, 1] -= gy[Y, X] * amp; nm /= np.linalg.norm(nm, axis=1, keepdims=True); img(nm * .5 + .5, 'normal', False); print('missed', miss.mean().round(3))
