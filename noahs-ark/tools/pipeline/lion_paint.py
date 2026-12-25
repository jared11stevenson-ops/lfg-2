# Stage 3b: colour, roughness and fine fur relief, painted per texel in object space.
#   python lion_paint.py maps.npz front.jpg side.jpg outdir      (both photographs are CC0; see CREDITS)
import sys, numpy as np; from PIL import Image, ImageOps; from scipy.interpolate import RBFInterpolator; from scipy.ndimage import gaussian_filter, map_coordinates, distance_transform_edt
mp, ff, fs, out = sys.argv[1:5]; Z = np.load(mp); a = Z['a']; Y, X = np.nonzero(a); P = Z['pos'][a]; Nn = Z['nn'][a]; ao = Z['ao'][a].copy(); n = len(P); miss = np.linalg.norm(Z['nrm'][a] * 2 - 1, axis=1) > 1.2; ao[miss] = .8; ao = np.where(-P[:, 1] > .98, .45 + .55 * ao, ao) # rays that found no sculpt
p = np.stack([P[:, 0], P[:, 2], -P[:, 1]], 1); nr = np.stack([Nn[:, 0], Nn[:, 2], -Nn[:, 1]], 1); nr /= np.linalg.norm(nr, axis=1, keepdims=True) + 1e-9 # back to game axes
A, L, O = .42, .45, np.array([0, 1.02, .885]); d = np.array([0, -np.sin(A), np.cos(A)]); u = np.array([0, np.cos(A), np.sin(A)]); q = p - O; f = q @ d / L; v = q @ u / L; x = q[:, 0] / L; nf, nv = nr @ d, nr @ u
sm = lambda a, b, t: (lambda t: t * t * (3 - 2 * t))(np.clip((t - a) / (b - a), 0, 1)); lin = lambda c: c ** 2.2; hexc = lambda h: lin(np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255.)
rng = np.random.default_rng(4)
def noise(P, s, seed=0): # value noise on a lattice
    P = P * s + 100 + seed * 7.31; i = np.floor(P).astype(np.int64); t = P - i; t = t * t * (3 - 2 * t); h = lambda i: ((np.sin(i[:, 0] * 127.1 + i[:, 1] * 311.7 + i[:, 2] * 74.7) * 43758.5453) % 1.); r = 0
    for c in range(8): o = np.array([c & 1, c >> 1 & 1, c >> 2]); r = r + h(i + o) * np.prod(np.where(o, t, 1 - t), 1)
    return r
# ---- coat, measured from the reference: warm tan, darker along the spine, cream below and inside the legs
base = np.tile(hexc('#a98250'), (n, 1)); mixc = lambda c, w: base.__setitem__(slice(None), base * (1 - w[:, None]) + hexc(c) * w[:, None])
mixc('#9c7444', .55 * sm(.35, .95, nr[:, 1]) * sm(.8, 1.0, p[:, 1])); mixc('#dcc49a', .85 * sm(-.15, -.8, nr[:, 1]) * sm(.95, .6, p[:, 1])); inner = sm(.2, .8, -np.sign(p[:, 0]) * nr[:, 0]) * sm(.75, .5, p[:, 1]); mixc('#d9c094', .7 * inner); mixc('#cba878', .5 * sm(.2, .05, p[:, 1]))
mixc('#a87e4c', .35 * sm(.5, .8, noise(p, 5)))
mixc('#2a1c12', sm(-1.07, -1.1, p[:, 2]) * sm(.5, .3, p[:, 1]))                                                        # tail tip
flow = np.stack([np.zeros(n), np.full(n, -.45), np.full(n, -.9)], 1); leg = sm(.6, .45, p[:, 1])[:, None]; flow = flow * (1 - leg) + np.array([0, -1, -.1]) * leg; flow -= nr * (flow * nr).sum(1, keepdims=True); flow /= np.linalg.norm(flow, axis=1, keepdims=True) + 1e-6; side = np.cross(nr, flow)
fl = flow + (noise(p, 22, 1) - .5)[:, None] * side * .7; fur = sum(noise(p + fl * (k_ * .0055), 330) for k_ in range(-3, 4)) / 7; fur = np.clip((fur - .5) * 2.4 + .5, 0, 1); cl = noise(p + fl * .01, 46, 2); base *= (.72 + .4 * fur + .16 * cl)[:, None]  # white noise smeared along the lie of the hair
# ---- photographs onto the face, warped through matched landmarks
def tps(src, dst, pts, s=.0): return RBFInterpolator(np.array(src, float), np.array(dst, float), smoothing=s, kernel='thin_plate_spline')(pts)
def photo(fn, box, W): im = ImageOps.exif_transpose(Image.open(fn)).convert('RGB'); w, h = im.size; k = (box[2] - box[0]) * w / W; return lin(np.asarray(im, np.float32) / 255), np.array([box[0] * w, box[1] * h]), k
def take(im, xy): return np.stack([map_coordinates(im[..., c], [xy[:, 1], xy[:, 0]], order=1, mode='nearest') for c in range(3)], 1)
hd = f > -.35; hf, hv, hx = f[hd], v[hd], x[hd]; s_ = hv * .906 - hf * .42
im, o, k = photo(ff, (.36, .24, .86, 1), 789); F = lambda ff_, vv, xx: (xx, vv * .906 - ff_ * .42)
src = [F(.462, .108, .13), F(.915, .075, 0), F(.9, .055, .085), F(.92, -.03, 0), F(.93, -.135, 0), F(.75, -.2, .15), F(.84, -.31, 0), F(.2, .265, 0), F(.0, .3, .3), F(.1, .16, .2), F(.3, .0, .3), F(.4, -.2, .24), F(.7, .12, 0), F(.55, .19, 0), F(.86, -.1, .1)]
dst = [(111, 262), (0, 396), (80, 402), (0, 470), (0, 512), (104, 556), (0, 600), (0, 95), (285, 85), (170, 170), (250, 290), (205, 460), (0, 320), (0, 235), (90, 470)]
S2 = src + [(-a_, b) for a_, b in src if a_]; D2 = [(403 + a_, b) for a_, b in dst] + [(403 - a_, b) for (a_, b), (sx, _) in zip(dst, src) if sx]
fr = take(im, o + tps(S2, D2, np.stack([hx, s_], 1)) * k)
im, o, k = photo(fs, (.2, 0, 1, 1), 900)
src = [(.462, .11), (.93, .07), (.89, .05), (.93, -.16), (.6, -.17), (.84, -.33), (.3, .265), (.07, .12), (0, .36), (.45, -.31), (.7, .13), (-.1, -.1), (.15, -.25)]; dst = [(425, 320), (728, 458), (680, 486), (668, 598), (478, 606), (590, 688), (440, 195), (300, 290), (215, 66), (400, 632), (600, 330), (130, 380), (230, 590)]
sd = take(im, o + tps(src, dst, np.stack([hf, hv], 1)) * k)
ok = (nf[hd] > .35) & (hf > .1); ref = fr[ok]; tgt = np.log(ref + .01); sl = np.log(sd + .01); oks = (np.abs(nr[hd][:, 0]) > .5) & (hf > .1) & (hf < .9); sl = (sl - sl[oks].mean(0)) / sl[oks].std(0) * tgt.std(0) * .85 + tgt.mean(0) - .1; sd = np.exp(sl) - .01
lum = lambda c: c @ np.array([.3, .59, .11])
wf = np.clip(nf[hd] * .85 + nv[hd] * .3, 0, 1) ** 1.6; ws = np.abs(nr[hd][:, 0]) ** 1.8 * sm(.02, .14, hf) * (.25 + .75 * sm(.95, .75, hf)) + 1e-4; mid = sm(.06, .1, np.abs(hx)); ws = ws * (.05 + .95 * mid)
# only the light and dark of each photograph is kept; one palette colours both, so they join without a seam
Lf, Ls = lum(fr), lum(sd); Lf = np.interp(Lf, np.quantile(Lf[ok], np.linspace(0, 1, 40)), np.quantile(Lf[ok], np.linspace(0, 1, 40))); Ls = np.interp(Ls, np.quantile(Ls[oks], np.linspace(0, 1, 40)), np.quantile(Lf[ok], np.linspace(0, 1, 40))) * 1.04
near_eye = sm(.16, .08, np.sqrt((hf - .46) ** 2 + (hv - .108) ** 2 + (np.abs(hx) - .13) ** 2)); lm = (Lf * wf + Ls * ws) / (wf + ws); st = np.array([0, .02, .07, .2, .36, .55, .8, 1.1]); pal = np.stack([hexc(h) for h in ('#0c0807', '#2a1a12', '#694a2c', '#a07a48', '#c09a64', '#dcc49c', '#f0e4cc', '#faf4e8')]); lm = np.clip(lm, 0, 1) * (1 - .5 * sm(.13, .05, np.abs(hx)) * sm(-.02, .06, hv) * sm(.86, .78, hf)) * (1 - .3 * sm(.1, .2, hv) * sm(.5, .4, hf)); g_ = 1; lm = lm ** 1.25; lm = lm * (.175 / np.quantile(lm[ok], .5)); pc = np.stack([np.interp(lm, st, pal[:, c]) for c in range(3)], 1)
amt = sm(.08, .24, hf) * sm(-.42, -.3, hv) * np.clip((wf + ws) * 3, 0, 1) * (1 - .55 * sm(.72, .6, hf) * sm(-.3, -.2, hv) * (1 - near_eye)); b = base[hd]; base[hd] = b * (1 - amt[:, None]) + pc * amt[:, None]
# ---- accents the photographs cannot place exactly
def acc(c, w): mixc(c, np.clip(w, 0, 1))
near = lambda c, r: sm(1, .55, np.sqrt((((np.stack([f, v, np.abs(x)], 1) - np.array(c)) / np.array(r)) ** 2).sum(1)))
acc('#6e3f35', .75 * near((.915, .035, 0), (.05, .06, .04))); acc('#1c1210', .9 * near((.925, .035, .045), (.04, .02, .03))); acc('#1c1210', .85 * near((.462, .108, .13), (.075, .048, .075))); acc('#7a5a44', .6 * sm(.2, -.1, f) * near((.02, .24, .262), (.2, .1, .1)) * sm(.2, .8, nf))
joint = sm(.045, .015, np.abs(p[:, 2] - .805)); ao = ao + (1 - ao) * joint; base *= (.42 + .58 * np.clip(ao, 0, 1) ** 1.1)[:, None]
mz = sm(.42, .58, p[:, 2]) * sm(.16, .06, f) * sm(.42, .55, p[:, 1]) * (1 - near((.02, .24, .262), (.16, .16, .13))); base = base * (1 - .85 * mz[:, None]) + hexc('#46301d') * .85 * mz[:, None] * (.7 + .6 * fur)[:, None] # undercoat of the mane
rough = np.full(n, .82) - .42 * near((.92, .03, 0), (.06, .07, .09)); hgt = fur.copy()
# ---- write, with colours bled past the island edges
N = a.shape[0]
def img(vals, name, srgb=True):
    I = np.zeros((N, N, vals.shape[1]), np.float32); I[Y, X] = vals; _, ix = distance_transform_edt(~a, return_indices=True); I = I[ix[0], ix[1]]; I = np.clip(I, 0, 1) ** (1 / 2.2 if srgb else 1); Image.fromarray((I[::-1] * 255 + .5).astype(np.uint8)).save(f'{out}/{name}.jpg', quality=93, subsampling=0)
img(base, 'color'); img(np.stack([ao, rough, rough * 0], 1), 'orm', False)
H = np.zeros((N, N), np.float32); H[Y, X] = hgt; gy, gx = np.gradient(H); nm = Z['nrm'][a] * 2 - 1; nm[miss] = (0, 0, 1); nm[:, :2] *= (1 - joint)[:, None]; amp = .55 * (1 - .75 * (f[:] > .85)); nm[:, 0] -= gx[Y, X] * amp; nm[:, 1] -= gy[Y, X] * amp; nm /= np.linalg.norm(nm, axis=1, keepdims=True); img(nm * .5 + .5, 'normal', False)
