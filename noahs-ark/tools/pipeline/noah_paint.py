# Noah, stage 3b: weathered skin and woven cloth, painted per texel in object space (nothing taken from photographs of people).   python noah_paint.py dir
import sys, numpy as np; from PIL import Image; from scipy.ndimage import distance_transform_edt
import os, json; PS = json.loads(os.environ.get('PERSON', '{}')); AGE = PS.get('age', 1); HALF = PS.get('half', 0); OUT = PS.get('dir', None) or sys.argv[1]; load = lambda p: {k: (v[::2, ::2] if HALF else v) for k, v in np.load(p).items()}
D = sys.argv[1]; sm = lambda a, b, t: (lambda t: t * t * (3 - 2 * t))(np.clip((t - a) / (b - a), 0, 1)); hexc = lambda h: (np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255.) ** 2.2
def noise(P, s, seed=0):
    P = P * s + 100 + seed * 7.31; i = np.floor(P).astype(np.int64); t = P - i; t = t * t * (3 - 2 * t); h = lambda i: ((np.sin(i[:, 0] * 127.1 + i[:, 1] * 311.7 + i[:, 2] * 74.7) * 43758.5453) % 1.); r = 0
    for c in range(8): o = np.array([c & 1, c >> 1 & 1, c >> 2]); r = r + h(i + o) * np.prod(np.where(o, t, 1 - t), 1)
    return r
fbm = lambda P, s, k=3, seed=0: sum(noise(P, s * 2.03 ** i, seed + i) * .5 ** i for i in range(k)) / sum(.5 ** i for i in range(k))
def write(Z, col, rough, hgt, ao, name, amp=1.):
    a = Z['a']; N = a.shape[0]; Y, X = np.nonzero(a); _, ix = distance_transform_edt(~a, return_indices=True)
    def img(v, n, g): I = np.zeros((N, N, 3), np.float32); I[Y, X] = v; I = np.clip(I[ix[0], ix[1]], 0, 1) ** g; Image.fromarray((I[::-1] * 255 + .5).astype(np.uint8)).save(f'{OUT}/{name}_{n}.jpg', quality=93, subsampling=0)
    img(col, 'color', 1 / 2.2); img(np.stack([ao, rough, rough * 0], 1), 'orm', 1); nm = Z['nrm'][a] * 2 - 1; bad = (np.linalg.norm(nm, axis=1) > 1.2) | (nm[:, 2] < .2); nm[bad] = (0, 0, 1)
    F = lambda v: (lambda I: (I.__setitem__((Y, X), v), I)[1])(np.zeros((N, N) + v.shape[1:], np.float32)); H = F(hgt.astype(np.float32)); P = F(Z['pos'][a]); dn = lambda ax: np.linalg.norm(np.roll(P, -1, ax) - np.roll(P, 1, ax), axis=2)[Y, X]
    for ax, c in ((1, 0), (0, 1)): sp = dn(ax); dh = (np.roll(H, -1, ax) - np.roll(H, 1, ax))[Y, X]; ok = (sp > 1e-5) & (sp < .02) & a[Y, (X + 1) % N] & a[Y, X - 1] & a[(Y + 1) % N, X] & a[Y - 1, X]; nm[:, c] -= np.where(ok, np.clip(dh / np.maximum(sp, 1e-5), -1.2, 1.2), 0) * amp
    nm /= np.linalg.norm(nm, axis=1, keepdims=True); img(nm * .5 + .5, 'normal', 1); print(name, 'texels', len(Y), 'bad normals', int(bad.sum()))
def paint_skin():
    # ---- skin
    Z = load(D + '/skin.npz'); a = Z['a']; P = Z['pos'][a].astype(np.float64); nn = Z['nn'][a]; ao = Z['ao'][a]; x, y, z = P.T; ax = np.abs(x); n = len(P); front = sm(-.05, -.09, y)
    col = np.tile(hexc('#94694a'), (n, 1)); 
    def mix(c, w): w = np.clip(w, 0, 1)[:, None]; col[:] = col * (1 - w) + hexc(c) * w
    g3 = lambda c, r: np.exp(-(((np.stack([ax, y, z], 1) - np.array(c)) / np.array(r)) ** 2).sum(1)); head = z > 1.45; hf = head * 1.
    mix('#7d5136', .55 * sm(.42, .7, fbm(P, 60))); mix('#b98a62', .4 * sm(.5, .75, fbm(P, 38, 3, 5))); mix('#9a5a42', .5 * (g3((0, -.165, 1.537), (.016, .03, .014)) + g3((.045, -.12, 1.54), (.022, .04, .018)) + .5 * g3((0, -.14, 1.625), (.05, .04, .02)) + g3((.09, -.03, 1.56), (.02, .04, .035)) * .6))
    mix('#6d4632', .6 * g3((.033, -.13, 1.572), (.022, .03, .011)) * front); lip = front * sm(.0065, .003, np.abs(z - 1.5005 + .012 * ax)) * sm(.026, .018, ax) * hf; mix('#85493c', .75 * lip)
    sp = noise(P, 170, 9) * sm(.55, .75, noise(P, 45, 3)); mix('#5d3a26', .6 * sm(.72, .85, sp + .12 * (z > 1.6)) * ((z > 1.52) | (z < 1.1)))
    # wrinkles as a height field in metres
    w = np.zeros(n); wob = (fbm(P, 45, 2, 2) - .5)
    for i, (zz, d) in enumerate(((1.606, .8), (1.6165, 1), (1.6275, 1), (1.638, .7))): t = z - zz - .006 * wob - 5 * ax ** 2 * (.3 if i % 2 else -.25); w -= d * 9e-4 * np.exp(-(t / .0013) ** 2) * sm(.062, .035, ax) * front
    t = ax - .0075 - .15 * np.maximum(0, z - 1.59) - .003 * wob; w -= 8e-4 * np.exp(-(t / .0012) ** 2) * sm(1.578, 1.586, z) * sm(1.608, 1.598, z) * front
    dx, dz = ax - .046, z - 1.573; rr = np.hypot(dx, dz); th = np.arctan2(dz, dx) + wob * .5; w -= 7e-4 * np.maximum(0, np.cos(th * 9)) ** 5 * sm(.004, .009, rr) * sm(.032, .014, rr) * (np.abs(th) < .95) * hf
    for k_, d in ((.0105, 7e-4), (.0165, 6e-4), (.022, 4e-4)): t = np.hypot((ax - .033) * .55, z - 1.5745) - k_ - .002 * wob; w -= d * np.exp(-(t / .0009) ** 2) * (z < 1.568) * sm(.062, .045, ax) * front * hf
    for o, d in ((.006, 5e-4), (.012, 4e-4)): t = ax - (.022 + o + (1.545 - z) * .42) + .003 * wob; w -= d * np.exp(-(t / .001) ** 2) * sm(1.49, 1.505, z) * sm(1.545, 1.53, z) * front * hf
    neck = sm(1.462, 1.45, z) * (z > 1.3); w -= 6e-4 * neck * np.maximum(0, np.sin(z * 480 + 5 * wob)) ** 4; hand = (ax > .33) & (z < .9)
    w += 3.0e-4 * (fbm(P, 420, 2, 4) - .5) + 5e-4 * (fbm(P, 160, 2, 6) - .5) * (.5 + hand); w *= .12 + .88 * AGE; mix('#5a3827', .5 * sm(2e-4, 8e-4, -w)); lid = g3((.033, -.128, 1.574), (.019, .02, .0062)); mix('#4d2d20', .55 * lid * (ao < .75) * hf)
    # scalp and beard line show grey stubble under the hair cards; nails paler
    beard = hf * front * np.maximum(sm(1.503, 1.488, z) * sm(1.45, 1.462, z), sm(.03, .05, ax) * sm(1.55, 1.52, z) * sm(1.452, 1.47, z)); scalp = hf * np.maximum(sm(1.642, 1.652, z), sm(-.075, -.055, y) * sm(1.5, 1.53, z) * (ax < .079) ); mix(PS.get('stub', '#a79c8c'), .72 * np.maximum(beard * PS.get('beard', 1), scalp) * (.6 + .4 * noise(P, 700)))
    if 'skin' in PS: col *= (hexc(PS['skin']) / hexc('#94694a'))[None]
    if PS.get('lips'): col[:] = col * (1 - .5 * lip[:, None]) + hexc(PS['lips']) * .5 * lip[:, None]
    col *= (.45 + .55 * ao)[:, None]; col *= (.9 + .2 * noise(P, 900, 3))[:, None]; dirt = sm(.2, .02, z); mix('#6e5a40', .4 * dirt * fbm(P, 50)); rough = .62 - .14 * g3((0, -.16, 1.55), (.03, .04, .06)) + .12 * neck - .15 * lip + .1 * (fbm(P, 300, 2) - .5)
    write(Z, col, rough, w, ao, 'skin')
def paint_cloth():
    # ---- cloth: 0 tunic, 1 mantle, 2 sash, 3 sandals
    Z = load(D + '/cloth.npz'); a = Z['a']; P = Z['pos'][a].astype(np.float64); ao = Z['ao'][a]; k = Z['k'][a]; ao = np.where(k == 2, np.maximum(ao, .62), ao) if PS else ao; x, y, z = P.T; n = len(P); ang = np.arctan2(x, -y); arm = np.abs(x) > .24
    warp = noise(np.stack([ang * 130 + 0 * x, z * 9, 0 * x], 1), 1); weft = noise(np.stack([ang * 5, z * 480, 0 * x + 3], 1), 1); slub = .5 * warp + .5 * weft; blot = fbm(P, 9); fine = noise(P, 500, 2); hem = z - .275; col = np.zeros((n, 3))
    def pick(i, c): col[k == i] = c[k == i]
    lerp = lambda a_, b_, t: hexc(a_) * (1 - np.clip(t, 0, 1)[:, None]) + hexc(b_) * np.clip(t, 0, 1)[:, None]
    sh = lambda h, f: '#' + ''.join('%02x' % int(min(255, int(h[i:i + 2], 16) * f)) for i in (1, 3, 5)); R0 = (sh(PS['robe'], .84), sh(PS['robe'], 1.12)) if 'robe' in PS else ('#b9a583', '#d8c9a8'); M0 = (sh(PS['mantle'], .78), sh(PS['mantle'], 1.2)) if 'mantle' in PS else ('#5a2a1c', '#8a4630'); B0 = PS.get('band', ['#c9a35c', '#dcbf80', '#26344a']); S0 = PS.get('sash', ['#6b5630', '#a18a52']); tun = lerp(*R0, slub * .9 + .35 * (blot - .5)); dust = sm(.55, .25, z) * (.35 + .65 * fbm(P, 14, 3, 3)); tun = tun * (1 - .5 * dust[:, None]) + hexc('#7c6345') * .5 * dust[:, None]; pick(0, tun)
    man = lerp(*M0, slub * .9 + .5 * (blot - .5)); hz = z - z[k == 1].min() if (k == 1).any() else z; st = lambda c, w_: sm(w_, w_ * .6, np.abs(hz - c)); s1 = np.maximum(st(.075, .009), st(.125, .009)); man = man * (1 - s1[:, None]) + lerp(B0[0], B0[1], slub) * s1[:, None]; s2 = st(.1, .012) * (np.sin(ang * 90) > 0); man = man * (1 - .8 * s2[:, None]) + hexc(B0[2]) * .8 * s2[:, None]; man = man * (1 - .35 * (sm(.6, .4, z) * fbm(P, 16))[:, None]) + hexc('#7c6345') * .35 * (sm(.6, .4, z) * fbm(P, 16))[:, None]; pick(1, man)
    pick(2, lerp(*S0, .7 * slub + .3 * (np.sin(z * 900) > 0))); pick(3, lerp('#3e2414', '#7a5233', fbm(P, 80)))
    wrinkle = 6e-4 * slub + 2.5e-4 * fine; wrinkle[k == 3] = (8e-4 * fbm(P, 140))[k == 3]; col *= (.35 + .65 * ao ** 1.1)[:, None] * (.9 + .2 * fine)[:, None]; write(Z, col, np.where(k == 3, .7, .93), wrinkle, ao, 'cloth', .8)
from multiprocessing import get_context
if __name__ == '__main__': P = [get_context('fork').Process(target=t) for t in (paint_skin, paint_cloth)]; [p.start() for p in P]; [p.join() for p in P]; sys.exit(any(p.exitcode for p in P))
