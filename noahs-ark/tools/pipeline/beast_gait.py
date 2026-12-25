# Gaits for any beast, in plain numpy. Bones carry no rest rotation, so a pose is one quaternion per bone plus root offsets.
# Axes: x left, -y forward, z up. Feet follow planned tracks and never slide; two-bone IK finds the legs.
import numpy as np, math
tau = math.tau
def sm(a, b, t): t = np.clip((t - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def qx(a): return np.array([math.sin(a / 2), 0, 0, math.cos(a / 2)])
def qy(a): return np.array([0, math.sin(a / 2), 0, math.cos(a / 2)])
def qz(a): return np.array([0, 0, math.sin(a / 2), math.cos(a / 2)])
def qm(a, b): x, y, z, w = a; X, Y, Z, W = b; return np.array([w * X + x * W + y * Z - z * Y, w * Y - x * Z + y * W + z * X, w * Z + x * Y - y * X + z * W, w * W - x * X - y * Y - z * Z])
def qc(a): return np.array([-a[0], -a[1], -a[2], a[3]])
def qr(q, v): t = 2 * np.cross(q[:3], v); return v + q[3] * t + np.cross(q[:3], t)
def arc(a, b): a = a / np.linalg.norm(a); b = b / np.linalg.norm(b); c = np.cross(a, b); q = np.array([*c, 1 + a @ b]); return q / np.linalg.norm(q)
def rx(a, v): c, s = math.cos(a), math.sin(a); return np.array([v[0], v[1] * c - v[2] * s, v[1] * s + v[2] * c]) # +a sends a downward vector backwards
def eul(x=0, y=0, z=0): return qm(qz(z), qm(qy(y), qx(x)))
class Rig:
    def __init__(s, bones): # [(name, parent name, head xyz, tail xyz)]
        s.names = [b[0] for b in bones]; s.ix = {n: i for i, n in enumerate(s.names)}; s.par = [s.ix.get(b[1], -1) for b in bones]; s.head = np.array([b[2] for b in bones], float); s.tail = np.array([b[3] for b in bones], float); s.n = len(bones)
    def pose(s): return dict(q=np.tile([0., 0, 0, 1], (s.n, 1)), t=np.zeros((s.n, 3)))
    def world(s, P):
        W = np.zeros((s.n, 4)); X = np.zeros((s.n, 3))
        for i, p in enumerate(s.par):
            if p < 0: W[i] = P['q'][i]; X[i] = s.head[i] + P['t'][i]
            else: W[i] = qm(W[p], P['q'][i]); X[i] = X[p] + qr(W[p], s.head[i] - s.head[p] + P['t'][i])
        return W, X
def leg_ik(h, t, L1, L2, pole): # knee position; pole = the way the joint bends
    d = t - h; D = np.linalg.norm(d); m = (L1 + L2) * .999; over = D > m
    if over: d = d * (m / D); D = m; t = h + d
    D = max(D, abs(L1 - L2) * 1.02 + 1e-5); u = d / np.linalg.norm(d); a = (L1 * L1 - L2 * L2 + D * D) / (2 * D); r = math.sqrt(max(0, L1 * L1 - a * a)); p = pole - u * (pole @ u); p = p / max(1e-9, np.linalg.norm(p)); return h + u * a + p * r, t
class Beast(Rig):
    # legs: {key: [bone names upper, lower, cannon, toe]}; every leg has five rest points P0..P4
    def setup(s, legs, cfg):
        s.legs = legs; s.c = cfg; s.PT = {k: np.array([s.head[s.ix[b]] for b in v] + [s.tail[s.ix[v[-1]]]]) for k, v in legs.items()}; s.N = {}
        for k in legs: # neutral stance: left and right averaged, so a sculpt caught mid-stride still stands square
            o = k[0] + ('R' if k[1] == 'L' else 'L'); A, B = s.PT[k], s.PT[o] * [-1, 1, 1]; n = (A + B) / 2; e = lambda i: (lambda v: v / np.linalg.norm(v))((A[i + 1] - A[i]) / np.linalg.norm(A[i + 1] - A[i]) + (B[i + 1] - B[i]) / np.linalg.norm(B[i + 1] - B[i])); y = cfg.get('fy' if k[0] == 'F' else 'hy', n[4][1]); foot = np.array([n[4][0] * cfg.get('splay', 1), y, cfg.get('fz', {}).get(k[0], min(A[4][2], B[4][2], .02 * cfg['H']))]); L = np.linalg.norm(np.diff(A, axis=0), axis=1); c2, c3 = e(2), e(3); unit = lambda v: np.array(v, float) / np.linalg.norm(v); c2 = unit(cfg['c2'][k[0]]) if 'c2' in cfg else c2; c3 = unit(cfg['c3'][k[0]]) if 'c3' in cfg else c3
            up = (A[1] + B[1]) / 2 - ((A[0] + B[0]) / 2 + (A[2] + B[2]) / 2) / 2; bend = cfg.get('bend', {}).get(k[0]); pole = np.array(bend, float) * ([1, 1, 1] if A[0][0] > 0 else [-1, 1, 1]) if bend else np.array([0, 1. if k[0] == 'F' else -1., 0]) if abs(up[1]) < .02 * cfg['H'] or cfg['cls'] != 'sprawl' else up; s.N[k] = dict(foot=foot, L=L, c2=c2, c3=c3, pole=pole)
        z = [] # how far the body must rise or sink for the legs to stand at the wanted straightness
        for k, n in s.N.items(): a = n['foot'] - n['c3'] * n['L'][3] - n['c2'] * n['L'][2]; h = s.PT[k][0]; r = (n['L'][0] + n['L'][1]) * cfg.get('ext', .985); q = (a - h)[:2]; z.append(a[2] + math.sqrt(max(0, r * r - q @ q)) - h[2])
        if not z: s.dz, s.leg = 0, cfg['H']; return
        s.dz = min(z) if cfg.get('lift') else min(0, min(z)); s.leg = np.mean([s.PT[k][0][2] for k in legs]) + s.dz
    def solve(s, P, feet): # feet: {key: (forward, up, roll, curl, lean, side)}
        W, X = s.world(P)
        for k, (fw, up, roll, curl, lean, side) in feet.items():
            B, n = s.legs[k], s.N[k]; i0, i1, i2, i3 = (s.ix[b] for b in B); toe = n['foot'] + [side * (1 if n['foot'][0] > 0 else -1), -fw, up]; v3 = rx(roll + curl * .9, n['c3'] * n['L'][3]); p3 = toe - v3; v2 = rx(lean + curl + roll * .35, n['c2'] * n['L'][2]); p2 = p3 - v2; p1, p2b = leg_ik(X[i0], p2, n['L'][0], n['L'][1], n['pole']); p2 = p2b; A = s.PT[k]
            q0 = arc(A[1] - A[0], p1 - X[i0]); q1 = arc(A[2] - A[1], p2 - p1); q2 = arc(A[3] - A[2], v2); q3 = arc(A[4] - A[3], v3); w = [q0, q1, q2, q3]; pw = W[s.par[i0]]
            for i, q in zip((i0, i1, i2, i3), w): P['q'][i] = qm(qc(pw), q); pw = q
    def rot(s, P, b, x=0, y=0, z=0):
        if b in s.ix: P['q'][s.ix[b]] = eul(x, y, z)
    def body(s, P, x=0, y=0, z=0): P['t'][s.ix['root']] = [x, y, z + s.dz]
    def chain(s, pre): return [n for n in s.names if n.startswith(pre) and n[len(pre):].isdigit()]
def track(u, S, st, lift, curl, roll=.55): # one foot: planted for st of the cycle, then swung forward
    if u < st: k = u / st; return S * (.5 - k), 0, roll * sm(.68, 1, k) ** 1.5, 0, (k - .5)
    k = (u - st) / (1 - st); return S * (-.5 + sm(0, 1, k)), lift * math.sin(math.pi * k) ** .9, roll * (1 - sm(0, .35, k)), curl * math.sin(math.pi * min(1, k * 1.12)) ** 1.2, .5 - k
CLS = { # stride (x leg length), stance share, lift, curl front/hind, body swing
 'hoof': dict(ws=.86, wst=.64, wl=.09, cf=1.05, ch=.75, rs=1.05, rst=.30, rl=.24, bob=.012, gallop=.13, lean=.75),
 'paw': dict(ws=.92, wst=.64, wl=.10, cf=.95, ch=.6, rs=1.25, rst=.32, rl=.24, bob=.014, gallop=.20, lean=.6),
 'heavy': dict(ws=.62, wst=.70, wl=.10, cf=.75, ch=.5, rs=.85, rst=.42, rl=.16, bob=.010, gallop=.04, lean=.7),
 'hop': dict(ws=.7, wst=.5, wl=.16, cf=.7, ch=.5, rs=1.5, rst=.3, rl=.4, bob=.05, gallop=.30, lean=.4),
 'sprawl': dict(ws=1.1, wst=.66, wl=.18, cf=.5, ch=.4, rs=1.6, rst=.5, rl=.25, bob=.02, gallop=0, lean=.3),
 'ape': dict(ws=.75, wst=.62, wl=.10, cf=.5, ch=.5, rs=1.0, rst=.40, rl=.2, bob=.02, gallop=.12, lean=.5),
 'bird': dict(ws=.9, wst=.60, wl=.22, cf=1.2, ch=1.2, rs=1.5, rst=.42, rl=.35, bob=.02, gallop=0, lean=.35)}
def slither(R, cfg): # a wave runs down the body; every joint turns to follow the path the head took
    lam, A = cfg.get('lam', 1.15), cfg.get('amp', .62); out = {}; mid = (R.head[:, 1] + R.tail[:, 1]) / 2
    def pose(t, A, rise=0, look=0):
        P = R.pose(); th = np.where(np.array(R.par) < 0, 0, A * sm(-1.55, -.9, mid) * np.sin(tau * (mid / lam - t)) + A * .35 * (1 - sm(-1.55, -.9, mid)) * np.sin(tau * (mid / lam - t))); nk = R.chain('neck'); sg = lambda i: 1
        for i, p in enumerate(R.par): x = rise * (-.20 if R.names[i] in nk[1:3] else .20 if R.names[i] in nk[3:] else 0); P['q'][i] = eul(x, 0, th[i] - (th[p] if p >= 0 else 0) + (look if R.names[i] in nk[-2:] else 0))
        return P
    out['idle'] = [pose(.15, A * 1.25, 1 + .10 * math.sin(tau * i / 60 * 2), .35 * math.sin(tau * i / 60)) for i in range(60)], 5.0; out['walk'] = [pose(i / 24, A) for i in range(24)], 1.0; out['run'] = [pose(i / 18, A * .9) for i in range(18)], .5; out['graze'] = [pose(.15, A * 1.25, .05, .15 * math.sin(tau * i / 40)) for i in range(40)], 4.0; return out, dict(walk=lam * .9, run=lam * .9, leg=.4)
def clips(R, cfg):
    if cfg['cls'] == 'slither': return slither(R, cfg)
    c = {**CLS[cfg['cls']], **cfg.get('gait', {})}; cls = cfg['cls']; L = R.leg; H = cfg['H']; out = {}; bird = cls == 'bird'; neck = R.chain('neck'); tl = R.chain('tail'); trunk = R.chain('trunk'); ns = cfg.get('nod', .035)
    def tail(P, t, amp, lift=0, spd=1):
        lift += cfg.get('tailup', 0)
        for i, b in enumerate(tl): R.rot(P, b, lift * (1 - .25 * i) + .03 * math.sin(tau * t * 2 * spd - i), 0, (amp + .05 * i) * math.sin(tau * t * spd - i * .8))
        for i, b in enumerate(trunk): R.rot(P, b, .05 * math.sin(tau * t * spd - i * .6), 0, .05 * math.sin(tau * t * spd - i * .7))
        for s_, b in ((1, 'earL'), (-1, 'earR')): R.rot(P, b, 0, 0, s_ * (.10 + .16 * math.sin(tau * t * 2 * spd)))
    def nk(P, x, z=0): [R.rot(P, b, x / len(neck), 0, z / len(neck)) for b in neck]
    def walk(t):
        P = R.pose(); S = c['ws'] * L; f = {}; ph = dict(HL=0, FL=.24, HR=.5, FR=.74) if not bird else dict(HL=0, HR=.5)
        if cls == 'hop': ph = dict(HL=0, HR=.0, FL=.55, FR=.62)
        if cls == 'sprawl': ph = dict(HL=0, FL=.45, HR=.5, FR=.95)
        a = math.sin(tau * t); b = math.cos(tau * t); b2 = math.cos(2 * tau * t); y = 0 if cls in ('hop',) else 1; und = cfg.get('und', 0)
        R.body(P, .012 * L * a * y, 0, c['bob'] * L * (b2 - .6) * (1 if cls != 'hop' else 1.6 * -1)); R.rot(P, 'hips', 0, -.03 * a * y, .05 * b * y + und * b); R.rot(P, 'spine', 0, .012 * a * y, .02 * b * y); R.rot(P, 'chest', .01, .02 * a * y, -.045 * b * y - und * b)
        if bird: bobn = .10 * math.sin(2 * tau * t); nk(P, cfg.get('wneck', 0) + bobn); R.rot(P, 'head', -bobn - cfg.get('wneck', 0) * .8)
        else: n = ns * math.sin(2 * tau * t + .6); nk(P, cfg.get('wneck', .06) + n, -.02 * b * y); R.rot(P, 'head', -.03 - n * .8)
        tail(P, t, cfg.get('tailw', .13) + und, cfg.get('taill', 0))
        for k in R.legs: fw, up, ro, cu, ln = track((t - ph[k]) % 1, S, c['wst'], c['wl'] * L, c['cf'] if k[0] == 'F' else c['ch']); f[k] = (fw + cfg.get('off', {}).get(k[0], 0) * L, up, ro, cu, ln * S / L * c['lean'], 0)
        R.solve(P, f); return P
    def run(t):
        P = R.pose(); S = c['rs'] * L; f = {}; g = c['gallop']; ph = dict(HL=0, HR=.10, FL=.46, FR=.58) if g > .05 else dict(HL=0, FR=.02, HR=.5, FL=.52)
        if bird: ph = dict(HL=0, HR=.5)
        a = math.sin(tau * t); b = math.cos(tau * t); und = cfg.get('und', 0) * 1.3; b2 = math.cos(2 * tau * t)
        if g > .05: R.body(P, 0, 0, L * (.03 + .05 * math.sin(tau * t - .4))); R.rot(P, 'root', .06 * math.sin(tau * t + .2)); R.rot(P, 'hips', -g * 1.1 * b); R.rot(P, 'chest', -g * .7 * b); nk(P, cfg.get('rneck', .12) + g * .8 * b); R.rot(P, 'head', -.06 - g * .35 * b)
        else: R.body(P, 0, 0, L * (.02 + .03 * b2)); R.rot(P, 'hips', 0, -.03 * a, .06 * b + und * b); R.rot(P, 'chest', .02, .02 * a, -.05 * b - und * b); nk(P, cfg.get('rneck', .10) + .04 * b2); R.rot(P, 'head', -.05 - .03 * b2 - (cfg.get('rneck', .1) * .7 if bird else 0))
        tail(P, t, .06 + und, cfg.get('tailr', .35))
        for k in R.legs: fw, up, ro, cu, ln = track((t - ph[k]) % 1, S, c['rst'], c['rl'] * L, (c['cf'] if k[0] == 'F' else c['ch']) * 1.2, .7); f[k] = (fw + cfg.get('off', {}).get(k[0], 0) * L, up, ro, cu, ln * S / L * c['lean'], 0)
        R.solve(P, f); return P
    st = {k: (.02 * L * (1 if k in ('FL', 'HR') else -1) + cfg.get('off', {}).get(k[0], 0) * L, 0, 0, 0, 0, 0) for k in R.legs}
    def idle(t):
        P = R.pose(); b = math.sin(tau * t * 2); R.body(P, .006 * L * math.sin(tau * t), 0, -.006 * L + .002 * L * b); lk = cfg.get('look', .35) * (sm(.10, .22, t) - sm(.40, .52, t)) - cfg.get('look', .35) * .8 * (sm(.58, .68, t) - sm(.84, .96, t)); R.rot(P, 'chest', -.008 * b); nk(P, .015 * b, lk * .6); R.rot(P, 'head', -.01 * b + (.06 * math.sin(tau * t * 5) * sm(.2, .25, t) * sm(.4, .35, t) if bird else 0), 0, lk * .5); tail(P, t, cfg.get('taili', .16), 0, 2); R.solve(P, dict(st)); return P
    mouth = cfg.get('graze', .06) * H
    def bent(s_): # neck lowered by s_, crouching a little when the neck alone cannot reach
        P = R.pose(); cr = cfg.get('crouch', .10) * min(1, s_); R.body(P, 0, 0, -cr * L * .5); R.rot(P, 'root', cr * .55 * (0 if bird and cfg.get('gtilt', 0) == 0 else 1) + (cfg.get('gtilt', 0) * min(1, s_) if bird else 0)); w = cfg.get('nw', (1.0, .75, .55, .5)); [R.rot(P, b, s_ * w[min(i, 3)]) for i, b in enumerate(neck)]; 
        v = R.tail[R.ix['head']] - R.head[R.ix['head']]; dn = math.atan2(-v[2], -v[1]) + sum(s_ * w[min(i, 3)] for i in range(len(neck))) + (cr * .55 if not bird else cfg.get('gtilt', 0) * min(1, s_)); R.rot(P, 'head', min(0, cfg.get('face', 1.15) - dn)); return P # the muzzle points at the grass, never back at the chest
    def tipz(s_): W, X = R.world(bent(s_)); i = R.ix['head']; return X[i][2] + qr(W[i], R.tail[i] - R.head[i])[2]
    g = np.linspace(0, cfg.get('gmax', 2.3), 70); z = [tipz(v) for v in g]; best = next((v for v, q in zip(g, z) if q <= mouth), g[int(np.argmin(z))])
    def graze(t):
        P = bent(best * (1 - .05 * (1 + math.sin(tau * t)) * .5 - (.45 * max(0, math.sin(tau * t * 2)) ** 3 if bird else 0))); tail(P, t, cfg.get('taili', .16), 0, 2); i = R.ix['head']; P['q'][i] = qm(P['q'][i], eul(.05 * math.sin(tau * t * 4), 0, .10 * math.sin(tau * t * 2))); R.solve(P, dict(st)); return P
    def fly(t): # airborne: legs tucked back, inner wing leads, outer wing trails
        P = R.pose(); a = math.sin(tau * t); R.body(P, 0, 0, .05 * H * -a); R.rot(P, 'root', cfg.get('ftilt', .25)); nk(P, cfg.get('fneck', -.1)); R.rot(P, 'head', -cfg.get('ftilt', .25) * .5 - cfg.get('fneck', -.1) * .6); tail(P, 0, 0, .10 - .08 * a)
        for s_, q in ((1, 'L'), (-1, 'R')): R.rot(P, 'wingA' + q, 0, s_ * (-.10 - .62 * a), 0); R.rot(P, 'wingB' + q, 0, s_ * (.12 - .55 * math.sin(tau * t - .9)), 0); R.rot(P, 'wingC' + q, 0, s_ * (.10 - .40 * math.sin(tau * t - 1.5)), 0)
        for k, B in R.legs.items(): R.rot(P, B[0], cfg.get('ltuck', (1.0, -.5, .4))[0]); R.rot(P, B[1], cfg.get('ltuck', (1.0, -.5, .4))[1]); R.rot(P, B[2], cfg.get('ltuck', (1.0, -.5, .4))[2]); R.rot(P, B[3], .9)
        return P
    out['idle'] = [idle(i / 60) for i in range(60)], 5.0; out['walk'] = [walk(i / 24) for i in range(24)], 1.0; out['run'] = [run(i / 18) for i in range(18)], .6; out['graze'] = [graze(i / 40) for i in range(40)], 4.0
    if 'wingAL' in R.ix: out['fly'] = [fly(i / 16) for i in range(16)], cfg.get('beat', .4)
    for n, (F, d) in out.items(): # a sculpt whose soles sit high comes down to the ground
        if n != 'fly' and cfg.get('lower'): [f['t'].__setitem__((R.ix['root'], 2), f['t'][R.ix['root'], 2] - cfg['lower']) for f in F]
    for n, (F, d) in out.items(): # keep neighbouring keys on the same side of the sphere
        for a, b in zip(F, F[1:] + F[:1]):
            fl = (a['q'] * b['q']).sum(1) < 0
            if b is not F[0]: b['q'][fl] *= -1
    return out, dict(walk=c['ws'] * L / c['wst'], run=c['rs'] * L / c['rst'], leg=L)
