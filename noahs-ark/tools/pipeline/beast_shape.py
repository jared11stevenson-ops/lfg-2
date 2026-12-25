# Pose changes made to a sculpt before it is rigged: a museum mount or a street pose becomes a neutral stance.
import numpy as np
from beast_paint import sm
def turn(v, piv, a, w=1): # pitch about a (y, z) pivot; positive tips the front down
    y, z = v[:, 1] - piv[0], v[:, 2] - piv[1]; a = a * w; c, s = np.cos(a), np.sin(a); o = v.copy(); o[:, 1] = piv[0] + y * c - z * s; o[:, 2] = piv[1] + y * s + z * c; return o
def yaw(v, piv, a, w=1):
    x, y = v[:, 0] - piv[0], v[:, 1] - piv[1]; a = a * w; c, s = np.cos(a), np.sin(a); o = v.copy(); o[:, 0] = piv[0] + x * c - y * s; o[:, 1] = piv[1] + x * s + y * c; return o
def serpent(v): # lay the body out straight; the wave comes back as motion
    o = np.stack([-v[:, 1], v[:, 0], v[:, 2]], 1); y = o[:, 1]; b = np.linspace(y.min(), y.max(), 61); k = np.clip(np.digitize(y, b) - 1, 0, 59); m = (b[1:] + b[:-1]) / 2; lo = np.array([o[k == i, 0].min() if (k == i).any() else np.nan for i in range(60)]); hi = np.array([o[k == i, 0].max() if (k == i).any() else np.nan for i in range(60)]); c = (lo + hi) / 2; ok = ~np.isnan(c); c = np.interp(m, m[ok], c[ok])
    for _ in range(2): c = np.convolve(np.pad(c, 1, 'edge'), [.25, .5, .25], 'valid')
    g = np.gradient(c, m); o[:, 0] = (o[:, 0] - np.interp(y, m, c)) / np.sqrt(1 + np.interp(y, m, g) ** 2); return o
def eagle(v): o = v - [.075, 0, 0]; o = yaw(o, (0, -.05), -.09); o = yaw(o, (0, -.27), 1.30, sm(.56, .70, o[:, 2])) - [0, 0, .05]; return o
def crane(v): o = turn(v, (.22, .45), .62, 1); z = v[:, 2]; p = turn(np.array([[0, -.03, .76]]), (.22, .45), .62)[0]; o = turn(o, p[1:], -.66, sm(.70, .95, z)); return o + [0, 0, .30]
def peacock(v): o = v.copy(); w = sm(.12, .24, v[:, 1]) * sm(.62, .45, v[:, 2]); d = np.maximum(0, .60 - v[:, 2]); o[:, 1] += w * d * .75; o[:, 2] += w * d * .60; o = yaw(o, (0, -.2), .5, sm(.86, .91, v[:, 2]) * (v[:, 1] < -.15)); return (o - [0, 0, .27]) * 1.25
def ostrich(v): # the sculptor's eyes sat outside the skull
    o = v.copy(); a = np.abs(o[:, 0]); m = (a > .050) & (o[:, 2] > 2.12); o[m, 0] = np.sign(o[m, 0]) * (.050 + (a[m] - .050) * .22); return o
def ape(v): # from standing upright to walking on the knuckles
    a = np.abs(v[:, 0]); z = v[:, 2]; thr = np.interp(z, [.3, .6, .9, 1.02, 1.12], [.24, .235, .205, .21, .25]); arm = sm(-.012, .03, a - thr) * sm(1.24, 1.12, z); piv = (.15, .60); A = .86; t = turn(v, piv, A, sm(.46, .74, z)); sh = np.array([[0, .02, 1.10]]); d = (turn(sh, piv, A) - sh)[0]; m = turn(v, (.02, 1.10), .10) + d; q = (z - 1.05) * .5 - v[:, 1] * .87; n = turn(np.array([[0, -.02, 1.14]]), piv, A)[0]; t = turn(t, n[1:], -.72, sm(.03, .13, q) * sm(1.0, 1.08, z)); return t * (1 - arm[:, None]) + m * arm[:, None]

def lioness(v): # laid along the wrong axis with an open snarl: stand her up and close the jaw
    o = np.stack([v[:, 0], -(v[:, 2] - .56), v[:, 1] + .272], 1) * 2.2; hy, hz = -.847, .972; dy, dz = o[:, 1] - hy, o[:, 2] - hz; a = np.degrees(np.arctan2(-dz, -dy)); w = sm(21, 27, a) * sm(80, 52, a) * sm(-.835, -.90, o[:, 1]); t = -np.radians(21) * w; c, s = np.cos(t), np.sin(t); o[:, 1] = hy + c * dy - s * dz; o[:, 2] = hz + s * dy + c * dz; return o
