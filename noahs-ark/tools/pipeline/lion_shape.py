# What every lion script must agree on: where the statue's head sits, how the eyes are cut, where hair grows, which way it lies, and its colour.
import numpy as np, math
sm = lambda a, b, t: (lambda t: t * t * (3 - 2 * t))(np.clip((t - a) / (b - a), 0, 1)); hexc = lambda h: (np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255.) ** 2.2
K, NOSE, PITCH = .86, np.array([0, -.985, 1.185]), math.radians(5); _c, _s = math.cos(PITCH), math.sin(PITCH)
def place(p): p = np.atleast_2d(p); y, z = p[:, 1] - .3, p[:, 2]; return np.stack([p[:, 0], .3 + _c * y - _s * z, _s * y + _c * z], 1) * K + NOSE
def unplace(p): q = (np.atleast_2d(p) - NOSE) / K; y, z = q[:, 1] - .3, q[:, 2]; return np.stack([q[:, 0], .3 + _c * y + _s * z, -_s * y + _c * z], 1)
# ---- eyes (statue units). u runs outward along the lids, v up, h out of the head
AZ, EL, TILT, R, SINK, A = math.radians(37), math.radians(4), math.radians(9), .0305, .0215, .0265; C0 = np.array([.0965, .208, .0835]); N = np.array([math.sin(AZ) * math.cos(EL), -math.cos(AZ) * math.cos(EL), math.sin(EL)]); U0 = np.array([math.cos(AZ), math.sin(AZ), 0]); V0 = np.cross(U0, N) * -1; V0 = V0 * np.sign(V0[2]); U_ = U0 * math.cos(TILT) + V0 * math.sin(TILT); V_ = V0 * math.cos(TILT) - U0 * math.sin(TILT); EYE = C0 - N * SINK
top = lambda u: .0078 * np.clip(1 - np.abs((u + .003) / (A + .003)) ** 2.3, 0, 1) ** .75; bot = lambda u: -.0098 * np.clip(1 - np.abs((u - .001) / (A + .001)) ** 2.0, 0, 1) ** .85
ball = lambda u, v: np.sqrt(np.clip(R * R - u * u - v * v, 0, None)) - SINK
def eye_fit(p): # p in statue units: skin inside the opening drops behind the eyeball, skin around it becomes lids that wrap the ball
    q = p.copy(); sg = np.where(q[:, 0] < 0, -1, 1); q[:, 0] *= sg; d = q - C0; u, v, h = d @ U_, d @ V_, d @ N; r = np.hypot(u, v); near = (r < .06) & (h > -.05) & (h < .05)
    inside = (u > -A) & (u < A) & (v < top(u)) & (v > bot(u)); w = sm(.052, .026, r); lid = ball(u, v) + .0032 + .0050 * sm(.003, .018, v) # a heavier upper lid gives the brow its weight
    base = np.minimum(h, .004 + .10 * np.clip(r - .024, 0, 1)); t = np.where(inside, -.012, np.where(r < .0295, np.maximum(base, lid), base)); h2 = np.where(near, h * (1 - w) + t * w, h); return (q + (h2 - h)[:, None] * N) * np.stack([sg, sg * 0 + 1, sg * 0 + 1], 1)
# ---- hair
hair_y = lambda z: np.interp(z, [-.30, -.22, -.19, -.1, 0, .08, .14, .19, .225, .26], [.13, .165, .20, .225, .25, .285, .325, .335, .335, .33]); EAR = np.array([.262, .43, .155])
def hairline(s): return s[:, 1] - hair_y(s[:, 2]) + .10 * sm(.13, .20, np.abs(s[:, 0])) * sm(.12, .02, s[:, 2]) # > 0 where the mane grows; the cheeks fill in from the sides
def ear_w(s): d = (np.stack([np.abs(s[:, 0]), s[:, 1], s[:, 2]], 1) - EAR) / [.055, .085, .085]; return sm(1.25, .8, np.sqrt((d ** 2).sum(1)))
def back_w(P): return sm(.05, -.07, P[:, 1] - .05 * np.sin(P[:, 2] * 31) * .5 - .10 * sm(.85, 1.05, P[:, 2])) * sm(.60, .69, P[:, 2] - .26 * sm(-.16, .0, P[:, 1])) # fades out over the shoulder and between the forelegs
def flow(P, n):
    s = unplace(P); sg = np.sign(P[:, 0] + 1e-9); h = np.clip(hairline(s), 0, 1); crown = sm(.13, .22, s[:, 2]) * sm(.30, .15, np.abs(s[:, 0])); back = sm(.10, .42, h) * (1 - crown); chk = 1 - np.maximum(crown, back)
    f = crown[:, None] * np.stack([sg * (.15 + 1.6 * np.abs(s[:, 0])), .85 + 0 * sg, .15 - 1.3 * h], 1) + back[:, None] * np.stack([sg * .10, .55 - .45 * sm(1.0, .75, P[:, 2]), -.85 + 0 * sg], 1) + chk[:, None] * np.stack([sg * .14, .48 + 0 * sg, -1 + 0 * sg], 1)
    thr = sm(.16, .06, np.abs(s[:, 0])) * sm(-.16, -.24, s[:, 2]); f = f * (1 - thr[:, None]) + thr[:, None] * np.stack([.25 * sg, .12 + 0 * sg, -1 + 0 * sg], 1) # under the chin it simply hangs
    f = f - n * (f * n).sum(1, keepdims=True); return f / (np.linalg.norm(f, axis=1, keepdims=True) + 1e-6)
STOPS = np.stack([hexc(c) for c in ('#c99a5e', '#bd8447', '#99602f', '#6c4022', '#4a3021', '#35241a')]); AT = [0, .18, .40, .62, .82, 1]
def tone(P): # 0 honey gold at the face ... 1 near-black at the chest and shoulders
    s = unplace(P); h = hairline(s); return .88 * np.clip(.05 + 1.25 * np.clip(h, 0, .6) + .62 * sm(1.02, .66, P[:, 2]) * sm(.02, .16, h) + .22 * sm(.16, .06, np.abs(s[:, 0])) * sm(-.16, -.28, s[:, 2]) - .10 * sm(.2, .3, s[:, 2]), 0, 1)
def mane_colour(t): return np.stack([np.interp(np.clip(t, 0, 1), AT, STOPS[:, c]) for c in range(3)], 1)
# ---- mouth: the line where the lips meet, and how much each point belongs to the jaw
def lip_z(s): ax = np.abs(s[:, 0]); return np.interp(np.maximum(ax * 1.15, s[:, 1] - .045), [0, .03, .06, .11, .16], [-.100, -.112, -.126, -.142, -.150])
CUT = .185 # the lips part from the front back to here
def jaw_w(s, low): return np.where(low, 1, sm(.012, -.030, s[:, 2] - lip_z(s)) * (s[:, 1] > CUT - .004)) * sm(.275, .165, s[:, 1]) * sm(-.29, -.235, s[:, 2]) * sm(.12, .02, hairline(s))
def lip_cut(bm): # edges of a mesh that follow the lip line, and the faces below it
    un = lambda c: unplace(np.array(c)[None])[0]; bm.faces.index_update(); fc = np.array([un(f.calc_center_median()) for f in bm.faces]); below = fc[:, 2] < lip_z(fc); near = (fc[:, 1] < CUT + .03) & (fc[:, 2] > -.26)
    return [e for e in bm.edges if len(e.link_faces) == 2 and all(near[f.index] for f in e.link_faces) and below[e.link_faces[0].index] != below[e.link_faces[1].index] and max(un(v.co)[1] for v in e.verts) < CUT], below, near
def joints(M): # head joints for this head; the rest of the skeleton is the body's own
    M = dict(M); f = lambda *p: place(np.array(p, float))[0]; M['eye'] = f(*EYE); M['eyer'] = np.float64(R * K); M['ear'] = f(*EAR); M['nose'] = f(0, .02, -.02); M['chin'] = f(0, .06, -.21); M['hinge'] = f(0, .27, -.07); M['head'] = f(0, .44, .02); M['neck'] = np.array([0, -.27, 1.05]); return M
