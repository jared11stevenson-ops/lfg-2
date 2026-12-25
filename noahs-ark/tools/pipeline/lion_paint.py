# Lion, stage 3b: coat colour, markings and short-fur relief, painted per texel.   python lion_paint.py dir
# Everything is placed in the head's own coordinates (lion_shape.unplace), so it stays put when the head moves.
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from lion_shape import *; from PIL import Image; from scipy.ndimage import distance_transform_edt; from concurrent.futures import ThreadPoolExecutor
D = sys.argv[1]; Z = np.load(D + '/maps.npz'); a = Z['a']; Y, X = np.nonzero(a); P = Z['pos'][a].astype(np.float64); Nn = Z['nn'][a]; Nn = Nn / (np.linalg.norm(Nn, axis=1, keepdims=True) + 1e-9); ao = np.clip(Z['ao'][a], 0, 1); n = len(P); pool = ThreadPoolExecutor(4)
def noise(P, s, seed=0): return np.concatenate(list(pool.map(lambda q: noise_(q, s, seed), np.array_split(P.astype(np.float32), 24))))
def noise_(P, s, seed):
    P = P * s + 100 + seed * 7.31; i = np.floor(P); t = P - i; t = t * t * (3 - 2 * t); h = lambda i: ((np.sin(i[:, 0] * 127.1 + i[:, 1] * 311.7 + i[:, 2] * 74.7) * 43758.5453) % 1.); r = 0
    for c in range(8): o = np.array([c & 1, c >> 1 & 1, c >> 2]); r = r + h(i + o) * np.prod(np.where(o, t, 1 - t), 1)
    return r
x, y, z = P.T; nx, ny, nz = Nn.T; s = unplace(P); ax, sy, sz = np.abs(s[:, 0]), s[:, 1], s[:, 2]; hl = hairline(s); ew = ear_w(s); head = sm(.05, -.01, hl) * sm(-.60, -.66, y) * sm(-.25, -.21, sz); wob = noise(P, 26, 4) - .5
mane = sm(-.03, .06, hl + .06 * wob) * np.where(y < -.45, 1, back_w(P)) * sm(-.9, -.8, y + 1 * (hl < 0)) * (1 - ew); mane = np.where(sy < .16, mane * sm(-.2, -.23, sz) * 0, mane)
base = np.tile(hexc('#b98a56'), (n, 1))
def mix(c, w): w = np.clip(w, 0, 1)[:, None]; base[:] = base * (1 - w) + (hexc(c) if isinstance(c, str) else c) * w
# ---- body: warm gold, deeper along the spine, cream beneath and inside the legs
mix('#93683a', .75 * sm(.25, .95, nz) * sm(.7, .9, z)); mix('#c49255', .5 * sm(.5, .72, z) * sm(.6, .1, np.abs(nz)) * sm(.3, .65, noise(P, 3.2))); mix('#e6d0a4', .85 * sm(-.1, -.75, nz) * sm(.95, .6, z) * sm(.2, .4, z)); mix('#dec394', .7 * sm(.15, .8, -np.sign(x) * nx) * sm(.75, .55, z)); mix('#d0a86f', .5 * sm(.42, .1, z)); mix('#e2cb9f', .45 * sm(.10, .02, z))
mix('#7d5a33', .20 * sm(.52, .75, noise(P, 7, 3)) * sm(.4, .6, z)); mix('#1f120c', sm(1.42, 1.50, y) * sm(.6, .5, z)); mix('#8a6236', .35 * np.exp(-(((y + .02) / .05) ** 2 + ((z - .6) / .06) ** 2))); mix('#5d4128', .5 * sm(.985, 1.03, y) * sm(.22, .28, z) * sm(.40, .34, z))
# ---- face
g = lambda c, r: np.exp(-(((ax - c[0]) / r[0]) ** 2 + ((sy - c[1]) / r[1]) ** 2 + ((sz - c[2]) / r[2]) ** 2)); d = np.stack([ax, sy, sz], 1) - C0; u, v = d @ U_, d @ V_; lz = lip_z(s); lipd = sz - lz
mix('#b98852', .9 * head); mix('#7a512c', .72 * head * sm(.075, .02, ax) * sm(.15, .05, sy)); mix('#94673a', .40 * head * sm(.10, .03, ax) * sm(.05, .16, sy)); mix('#8d6236', .45 * head * sm(.10, .2, sz) * sm(.5, .8, noise(P * [1, .35, .35], 70, 5)))          # dark bridge, brindled forehead
mix('#d9b278', .55 * head * sm(.085, .13, ax) * sm(.06, .0, sz)); mix('#e6cd9c', .75 * head * sm(.018, .008, np.abs(v + .024)) * sm(.040, .022, np.abs(u - .004))); mix('#e3c48d', .7 * head * sm(.016, .004, np.abs(v - .036)) * sm(.03, .01, np.abs(u + .012)))     # pale under and over the eye
muz = head * sm(.13, .085, sy) * sm(.0, -.035, sz); mix('#ead6ae', .80 * muz); chin = head * sm(.004, -.008, lipd) * sm(.21, .13, sy); mix('#efdcb4', .9 * chin); mix('#efdfbd', .6 * head * sm(-.02, -.06, lipd + 0 * sz) * sm(.13, .2, sy))
for r in range(4): # whisker rows
    for i in range(5): d2 = (sy - (.038 + i * .020 + r * .004)) ** 2 + (sz - (-.040 - r * .0165 - i * .0035)) ** 2; mix('#3d2a1c', .85 * np.exp(-d2 / .0026 ** 2) * sm(.02, .035, ax) * head)
eye_r = np.maximum(np.abs(u) / (A + .003), np.where(v > 0, v / .0128, -v / .0135)); rim = head * sm(1.42, 1.08, np.sqrt((u / (A + .004)) ** 2 + np.where(v > 0, v / .0125, v / .0135) ** 2)) * (np.abs(d @ N) < .05); mix('#80603c', .8 * head * sm(-.026, -.018, v) * sm(.0, -.006, v) * sm(.034, .024, np.abs(u))); mix('#17100c', .97 * rim)
tear = head * np.exp(-((u + A + .004 + .25 * np.clip(-v, 0, .1)) / .0055) ** 2) * sm(-.055, -.02, v) * sm(.004, -.006, v); mix('#2a1a10', .75 * tear); mix('#2a1a10', .55 * head * np.exp(-((v - .004 - .15 * (u - A)) / .0045) ** 2) * sm(A - .004, A + .004, u) * sm(A + .026, A + .010, u))
half = np.interp(sz, [-.062, -.045, -.028, -.012, .004, .016], [.004, .010, .030, .056, .058, .030]); nose = sm(.006, -.004, ax - half) * sm(.020, .010, sz) * sm(.060, .045, sy) * sm(-.064, -.058, sz); mix('#1d1312', nose); mix('#4a302b', .45 * nose * sm(.3, .75, noise(P, 60, 6)) * sm(-.02, 0, sz)); mix('#0c0706', nose * sm(.7, .35, ao))
lips = head * np.exp(-(lipd / .0052) ** 2) * sm(.165, .14, sy); mix('#1a100d', .95 * lips); mix('#3a2419', .6 * head * np.exp(-(ax / .0035) ** 2) * sm(-.055, -.062, sz) * sm(-.105, -.098, sz) * (sy < .08))
mix('#a87a48', .8 * ew); mix('#4a3220', .6 * ew * sm(.75, .35, ao)); mix('#24170f', .85 * ew * sm(0, .5, ny))
pads = sm(-.6, -.85, nz) * sm(.02, .008, z); mix('#241a16', .95 * pads); smooth = np.clip(nose + pads + lips + rim, 0, 1)
# ---- which way the hair lies
hf = s - np.array([0, .02, -.01]); hf[:, 0] *= 1.2; hf[:, 2] *= .75; fl = np.tile(np.array([0., 1., -.32]), (n, 1)); leg = np.maximum(sm(.66, .5, z), sm(1.02, 1.12, y))[:, None]; fl = fl * (1 - leg) + np.array([0, .12, -1.]) * leg; hw = sm(-.60, -.68, y)[:, None]; fl = fl * (1 - hw) + hf / (np.linalg.norm(hf, axis=1, keepdims=True) + 1e-9) * hw; fl -= Nn * (fl * Nn).sum(1, keepdims=True); fl /= np.linalg.norm(fl, axis=1, keepdims=True) + 1e-6
mw = mane[:, None]; fl = fl * (1 - mw) + flow(P, Nn) * mw; fl /= np.linalg.norm(fl, axis=1, keepdims=True) + 1e-6; side = np.cross(Nn, fl); fl = fl + (wob * .9)[:, None] * side
ln = (.0042 - .0020 * head + .010 * mane)[:, None]; fur = sum(noise(P + fl * ln * k, 480) for k in range(-3, 4)) / 7; fur = np.clip((fur - .5) * 2.6 + .5, 0, 1); lock = sum(noise(P + fl * (.008 + .012 * mw) * k, 95, 2) for k in (-1, 0, 1)) / 3; hairy = 1 - smooth
short = hairy * (1 - mane); base *= (1 + short * ((.70 + .42 * fur + .20 * lock) - 1) * (1 - .35 * head))[:, None]; mix('#f0d9ac', short * sm(.72, .95, fur) * .16 * (1 - .8 * head))
t = np.clip(tone(P) + .30 * sm(-.1, -.7, nz) + .5 * (lock - .5) + .25 * wob, 0, 1); mc = mane_colour(t) * (.50 + .75 * fur)[:, None] * (.35 + .75 * sm(.25, .85, ao))[:, None]; mix(mc * (1 - .5 * sm(.02, .09, hl))[:, None], mane)
base *= (.45 + .55 * (.25 + .75 * ao ** .9))[:, None]; rough = .86 - .36 * nose - .35 * lips - .35 * rim
N_ = a.shape[0]; _, ix = distance_transform_edt(~a, return_indices=True)
def img(v, name, srgb): I = np.zeros((N_, N_, 3), np.float32); I[Y, X] = v; I = np.clip(I[ix[0], ix[1]], 0, 1) ** (1 / 2.2 if srgb else 1); Image.fromarray((I[::-1] * 255 + .5).astype(np.uint8)).save(f'{D}/{name}.jpg', quality=92, subsampling=0)
img(base, 'color', True); img(np.stack([.3 + .7 * ao, rough, rough * 0], 1), 'orm', False)
nm = Z['nrm'][a] * 2 - 1; miss = (Z['hit'][a] < .5) | (nm[:, 2] < .25) | (np.linalg.norm(nm, axis=1) < .5); nm[miss] = (0, 0, 1)
H = np.zeros((N_, N_), np.float32); H[Y, X] = (fur * .75 + lock * .5) * hairy * (1 + .8 * mane); H = H[ix[0], ix[1]]; gy, gx = np.gradient(H); amp = .75 * (1 - .35 * head); nm[:, 0] -= gx[Y, X] * amp; nm[:, 1] -= gy[Y, X] * amp; nm /= np.linalg.norm(nm, axis=1, keepdims=True); img(nm * .5 + .5, 'normal', False); print('missed', miss.mean().round(3))
