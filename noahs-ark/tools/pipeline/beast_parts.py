# Parts added to a sculpt before baking (horns, legs, wings, trains) and hair cards added after it.
import numpy as np, math, os, functools
from PIL import Image
BONES = ['head', 'chest', 'hips', 'spine', 'wingL', 'wingR', 'train', 'legL', 'legR', 'neck1', 'plume']
bone_id = BONES.index
nrm = lambda v: v / np.maximum(1e-9, np.linalg.norm(v, axis=-1, keepdims=True))
def curve(P, n): # Catmull-Rom through the marks
    P = np.asarray(P, float); Q = np.concatenate([[2 * P[0] - P[1]], P, [2 * P[-1] - P[-2]]]); t = np.linspace(0, len(P) - 1, n); i = np.minimum(t.astype(int), len(P) - 2); f = (t - i)[:, None]; a, b, c, d = Q[i], Q[i + 1], Q[i + 2], Q[i + 3]; return .5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f ** 2 + (3 * b - a - 3 * c + d) * f ** 3)
def tube(P, r, n=24, seg=10, flat=1., ref=(1, 0, 0), cap=True): # swept skin; r may be a function of 0..1
    C = curve(P, n); T = nrm(np.gradient(C, axis=0)); u = nrm(np.asarray(ref, float) - (T @ np.asarray(ref, float))[:, None] * T); v = np.cross(T, u); t = np.linspace(0, 1, n); R = np.array([r(x) for x in t]); a = np.linspace(0, math.tau, seg, endpoint=False); V = (C[:, None] + (u[:, None] * np.cos(a)[None, :, None] + v[:, None] * np.sin(a)[None, :, None] * flat) * R[:, None, None]).reshape(-1, 3); F = [(i * seg + j, i * seg + (j + 1) % seg, (i + 1) * seg + (j + 1) % seg, (i + 1) * seg + j) for i in range(n - 1) for j in range(seg)]; UV = np.stack([np.tile(np.arange(seg) / seg, n), np.repeat(t, seg)], 1)
    if cap: V = np.concatenate([V, [C[-1] + T[-1] * R[-1] * .8]]); k = len(V) - 1; F += [((n - 1) * seg + j, (n - 1) * seg + (j + 1) % seg, k) for j in range(seg)]; UV = np.concatenate([UV, [[.5, 1]]])
    return V, F, UV
def join(*g):
    V, F, U, o = [], [], [], 0
    for v, f, u in g: V.append(v); F += [tuple(i + o for i in q) for q in f]; U.append(u); o += len(v)
    return np.concatenate(V), F, np.concatenate(U)
def mirror(g): v, f, u = g; return v * [-1, 1, 1], [q[::-1] for q in f], u
def rng(s=1): return np.random.default_rng(s)
def horn_tex(base, tip, rings=26, dark=.55, h=256, w=64): # growth rings running round the horn
    v = np.linspace(0, 1, h)[:, None]; r = np.abs(np.sin(v * math.pi * rings)) ** .5; n = rng(2).normal(0, .05, (h, w)); c = np.asarray(base)[None, None] * (1 - v[..., None]) + np.asarray(tip)[None, None] * v[..., None]; return np.clip(c * (dark + (1 - dark) * np.maximum(r, sm(.7, 1, v)) + n)[..., None], 0, 1)
def sm(a, b, t): t = np.clip((t - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def feather_tex(col, w=1024, h=512, n=(9, 11, 14), tip=None, bars=0, seed=3): # spread wing seen from above: x = root to tip, y = trailing to leading edge
    col = np.asarray(col, float); tip = np.asarray(tip if tip is not None else col * .6, float); y, x = np.mgrid[0:h, 0:w] / [[[h]], [[w]]]; im = np.ones((h, w, 3)) * col; R = rng(seed)
    for row, (cnt, y0, y1) in enumerate(((n[0] + n[1], 0., .62), (n[2] + 6, .50, .80), (n[2] + 14, .72, .93))): # flight feathers, then two rows of coverts over them
        u = x * cnt + (.0 if row else .35 * (.62 - y)); i = np.floor(u).astype(int); f = u - i; edge = y0 + (.05 if row else .02) * np.abs(f - .5) * 2 + (.0 if not row else .02 * np.sin(i * 2.3)); m = (y > edge) & (y < y1); sh = .72 + .36 * sm(0, .55, f) - .22 * sm(.86, 1, f); shaft = np.exp(-((f - .45) / .035) ** 2) * .16; jit = R.normal(1, .05, cnt + 3)[i]; k = np.clip((x - .25) / .75, 0, 1)[..., None] * (row == 0) * .9 + (.25 if row == 0 else 0) * np.clip(.5 - y, 0, 1)[..., None]
        c = (col * (1 - k) + tip * k) * (sh * jit + shaft + .03 * np.sin(y * 260 + f * 30))[..., None]
        if bars and row == 0: c *= (1 - bars * (np.sin(y * 46 + f * 2) > .35))[..., None]
        im[m] = c[m]
    m = y >= .90; im[m] = (col * .95 * (.9 + .2 * R.random((h, w, 1))))[m]; return np.clip(im, 0, 1)
def wing(root, span, chord, sweep=.25, fingers=.12, side=1, up=(0, 0, 1), nx=17, camber=.10): # thin closed sheet, x out, trailing edge behind
    xs = np.linspace(0, 1, nx); V, U = [], []; ny = 6
    for s_ in (1, -1):
        for x in xs:
            c = chord * (1 - .10 * sm(0, .4, x) + .05 * math.sin(x * math.pi) - .72 * sm(.55, 1.0, x) ** 1.4) + fingers * chord * (abs(math.sin(x * 22)) * sm(.5, .8, x)); le = -sweep * chord * math.sin(min(1, x * 1.15) * math.pi * .55) + .55 * chord * sm(.45, 1, x) ** 2 * .8
            for j in range(ny): v = j / (ny - 1); yy = le + c * (1 - v); z = camber * chord * math.sin(v * math.pi) * (1 - .7 * x) + s_ * .010 * chord * (1 - (2 * v - 1) ** 2) * (1 - .6 * x) + .04 * span * math.sin(x * math.pi); V.append([side * x * span, yy, z]); U.append([x, v])
    k = nx * ny; F = []
    for i in range(nx - 1):
        for j in range(ny - 1): a, b, c_, d = i * ny + j, i * ny + j + 1, (i + 1) * ny + j + 1, (i + 1) * ny + j; q = (a, d, c_, b) if side > 0 else (a, b, c_, d); F.append(q[::-1]); F.append(tuple(t + k for t in q))
    return np.array(V) + np.asarray(root, float), F, np.array(U)
def W_wing(p, R, q): # three hinges along the span
    A = R.head[R.ix['wingA' + q]]; B = R.head[R.ix['wingB' + q]]; C = R.head[R.ix['wingC' + q]]; x = np.abs(p[:, 0]); S = np.zeros((len(p), R.n)); r = abs(B[0] - A[0]) * .3; b = sm(abs(B[0]) - r, abs(B[0]) + r, x); c = sm(abs(C[0]) - r, abs(C[0]) + r, x); S[:, R.ix['wingA' + q]] = 1 - b; S[:, R.ix['wingB' + q]] = b * (1 - c); S[:, R.ix['wingC' + q]] = b * c; return S
W_wingL = lambda p, R: W_wing(p, R, 'L')
W_wingR = lambda p, R: W_wing(p, R, 'R')
def W_train(p, R): # a train hangs from the hips and trails through the tail bones
    t = R.chain('tail'); S = np.zeros((len(p), R.n)); y = p[:, 1]; k = [R.head[R.ix[n]][1] for n in t]; a = np.ones(len(p))
    for i, n in enumerate(t): nx = sm(k[i + 1] - .08, k[i + 1] + .08, y) if i + 1 < len(t) else np.zeros(len(p)); S[:, R.ix[n]] = a * (1 - nx); a = a * nx
    return S
def W_leg(p, R, q): # added shanks and toes follow the nearest leg bone
    B = [R.ix[n] for n in R.legs['H' + q]]; D = [];
    for b in B: a, d = R.head[b], R.tail[b] - R.head[b]; t = np.clip(((p - a) @ d) / max(1e-9, d @ d), 0, 1); D.append(np.linalg.norm(p - a - t[:, None] * d, axis=1))
    D = np.array(D).T; w = 1 / np.maximum(D, 1e-4) ** 4; S = np.zeros((len(p), R.n)); S[:, B] = w / w.sum(1, keepdims=True); return S
W_legL = lambda p, R: W_leg(p, R, 'L')
W_legR = lambda p, R: W_leg(p, R, 'R')
def birdleg(P, r, toe, back=.6, spread=.5): # shank with three toes forward and one behind, clawed; P: knee side ankle, ball
    P = np.asarray(P, float); s = 1 if P[-1][0] > 0 else -1; b = P[-1]; g = [tube(P, lambda t: r * (1.25 - .35 * math.sin(t * math.pi)), 10, 8, cap=False)]
    for a, L in ((0, 1.), (spread, .85), (-spread, .85), (math.pi, back)): d = np.array([math.sin(a) * 1., -math.cos(a), 0]); z = r * .55; g.append(tube([b + d * r * .2 + [0, 0, r * .6], b + d * toe * L * .45 + [0, 0, z * 1.25], b + d * toe * L * .85 + [0, 0, z * .9], b + d * toe * L * 1.05 + [0, 0, -.1 * r]], lambda t: r * (.78 - .30 * t - .28 * sm(.8, 1, t)), 9, 6))
    return join(*g)
@functools.lru_cache
def hair_sheet(): return Image.open(os.path.join(os.path.dirname(__file__), 'hair.png')).convert('RGBA').resize((512, 256), Image.LANCZOS)
def cards(roots, dirs, normals, L, W, col, tip, seg=3, droop=.35, seed=4, lift=.15, V=None): # hair in flat locks: four strand patterns across the sheet
    R = rng(seed); n = len(roots); L = np.broadcast_to(L, n) * R.uniform(.8, 1.2, n); W = np.broadcast_to(W, n) * R.uniform(.85, 1.15, n); col = np.broadcast_to(col, (n, 3)); tip = np.broadcast_to(tip, (n, 3)); P, Nn, U, C, F, RT = [], [], [], [], [], []
    for i in range(n):
        d = nrm(np.asarray(dirs[i], float) + normals[i] * lift + R.normal(0, .10, 3)); q = np.array(roots[i], float); k = R.integers(4); up = normals[i]; sh = R.uniform(.8, 1.15); b = len(P); rows = [q]
        for s in range(seg): d = nrm(d + np.array([0, 0, -droop / seg])); q = q + d * L[i] / seg; rows.append(q)
        roll = R.normal(0, .35)
        for s, q in enumerate(rows):
            t = s / seg; dd = nrm(rows[min(s + 1, seg)] - rows[max(s - 1, 0)]); sd = nrm(np.cross(dd, up) + 1e-6); nn = np.cross(sd, dd); sd2 = sd * math.cos(roll) + nn * math.sin(roll)
            for e in (-1, 1): P.append(q + sd2 * e * W[i] * (.8 + .4 * math.sin(math.pi * t) - .35 * t)); Nn.append(nrm(up + nn * .3)); U.append([k / 4 + (.485 + e * .44) / 4, .003 + t * .995]); C.append((col[i] * (1 - t) + tip[i] * t) * sh * (.62 + .45 * t)); RT.append(roots[i])
        for s in range(seg): a = b + 2 * s; F += [(a, a + 1, a + 3), (a, a + 3, a + 2)]
    return dict(p=np.array(P), n=np.array(Nn), u=np.array(U), c=np.clip(np.array(C), 0, 1), f=np.array(F), root=np.array(RT))
def merge(*h):
    o = 0; F = []
    for g in h: F.append(g['f'] + o); o += len(g['p'])
    return dict(f=np.concatenate(F), **{k: np.concatenate([g[k] for g in h]) for k in ('p', 'n', 'u', 'c', 'root')})
def crest(V, y0, y1, n, side=.02): # points along the top of the neck and back
    ys = np.linspace(y0, y1, n); o = []
    for y in ys: s = V[(np.abs(V[:, 1] - y) < abs(y1 - y0) * .06 + .01) & (np.abs(V[:, 0]) < .06)]; o.append([0, y, s[:, 2].max() if len(s) else np.nan])
    o = np.array(o); ok = ~np.isnan(o[:, 2]); return o[ok]

def ocelli(w=512, h=1024): # a peacock's train: bronze-green barbs with rows of eyes
    y, x = np.mgrid[0:h, 0:w] / [[[h]], [[w]]]; R = rng(12); f = np.abs((x * 22 + .25 * np.sin(y * 9)) % 1 - .5); c = np.array([.10, .22, .12]) * (1 - y[..., None]) + np.array([.26, .27, .10]) * y[..., None]; c = c * (.62 + .5 * np.abs(np.sin((y * 170 + f * 14) * 1.0)) ** .7 + .25 * (f < .06))[..., None] * R.normal(1, .08, (h, w))[..., None]
    for j in range(13):
        cy = .10 + j * .072; r = .018 + .016 * j / 13
        for i in range(-1, 9): cx = (i + .5 * (j % 2)) / 7.5 + R.normal(0, .006); d = np.hypot((x - cx) * .42, (y - cy - R.normal(0, .004)) * 1.0 * .85) / r * 1.05; e = np.hypot((x - cx) * .42, (y - cy + r * .15) * .85) / r; c = np.where((d < 1.5)[..., None], [.42, .40, .14], c); c = np.where((d < 1.18)[..., None], [.50, .30, .10], c); c = np.where((d < .82)[..., None], [.05, .52, .50], c); c = np.where((e < .48)[..., None], [.05, .06, .26], c)
    return np.clip(c, 0, 1)
def trainsheet(root, L, w0, w1, sag, nx=9, ny=18): # long fan resting on the ground behind the bird
    V, U, F = [], [], []; root = np.asarray(root, float)
    for s_ in (1, -1):
        for j in range(ny):
            t = j / (ny - 1); w = (w0 + (w1 - w0) * sm(0, .55, t)) * (1 - .55 * sm(.78, 1, t) ** 2); z = root[2] * (1 - sm(0, .72, t)) + sag * sm(0, .72, t)
            for i in range(nx): u = i / (nx - 1) * 2 - 1; V.append([u * w / 2, root[1] + t * L - .10 * L * t * u * u, max(.006, z + .055 * (1 - u * u) * (1 - .3 * t) + s_ * .004 + .008 * math.sin(i * 2.7 + j * .8) * t)]); U.append([i / (nx - 1), t])
    k = nx * ny
    for j in range(ny - 1):
        for i in range(nx - 1): a = j * nx + i; q = (a, a + 1, a + nx + 1, a + nx); F += [q, tuple(x + k for x in q[::-1])]
    return np.array(V), F, np.array(U)
def wings(bp, mesh, mat, root, span, chord, tex, tilt=0, **k): # both wings, laid level for the pitch the bird flies at
    o = []
    for s_, q in ((1, 'L'), (-1, 'R')):
        r = np.asarray(root, float) * [s_, 1, 1]; v, f, u = wing(r, span, chord, side=s_, **k); y, z = v[:, 1] - r[1], v[:, 2] - r[2]; c, s = math.cos(-tilt), math.sin(-tilt); v[:, 1] = r[1] + y * c - z * s; v[:, 2] = r[2] + y * s + z * c; o.append((mesh('wing' + q, v, f, u, mat('w' + q, tex)), 'wing' + q, 2))
    return o
def wingbones(root, span): r = np.asarray(root, float); o = []; [o.extend([('wingA' + q, 'chest', r * [s, 1, 1], (r + [span * .36, 0, 0]) * [s, 1, 1]), ('wingB' + q, 'wingA' + q, (r + [span * .36, 0, 0]) * [s, 1, 1], (r + [span * .68, 0, 0]) * [s, 1, 1]), ('wingC' + q, 'wingB' + q, (r + [span * .68, 0, 0]) * [s, 1, 1], (r + [span, 0, 0]) * [s, 1, 1])]) for s, q in ((1, 'L'), (-1, 'R'))]; return o
def legs(mesh, mat, P, r, toe, c0, c1, **k): o = []; [o.append((mesh('leg' + q, *birdleg(np.array(P) * [s, 1, 1], r, toe, **k), mat('leg' + q, horn_tex(c0, c1, 34, .72))), 'leg' + q, 0)) for s, q in ((1, 'L'), (-1, 'R'))]; return o
