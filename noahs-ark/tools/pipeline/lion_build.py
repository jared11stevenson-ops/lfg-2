# Lion, stages 1-2: a CC-BY anatomical sculpt ("Free strong lioness - 4k" by Pebegou) becomes a heavy adult male with a working jaw.
#   python lion_build.py lioness.glb outdir [render]
import sys, os; sys.path.insert(0, os.path.dirname(__file__)); from common import *
import bmesh; src, D = sys.argv[1:3]; sc = reset(); bpy.ops.import_scene.gltf(filepath=src); link = sc.collection.objects.link
sm = lambda a, b, t: (lambda t: t * t * (3 - 2 * t))(np.clip((t - a) / (b - a), 0, 1)); SC = .0108 # centimetres of the source to metres, at a big male's size
HY, HZ, CLOSE = -60., 96., math.radians(25) # jaw hinge, and how far the source's open mouth has to turn to shut
lipU = lambda y: np.interp(y, [-80, -78, -74, -71.5, -70, -66], [90.7, 90.4, 90.3, 89.3, 88.2, 87.5]) # edge of the upper lip, seen from the side
def jaw_weight(p, shell=True):
    x, y, z = p.T; b = np.clip(y + 69.7, 0, None); mid = np.interp(y, [-82, -75, -71.5, -69.7], [87, 87, 86.9, 87.1]) + b * .55; wd = .35 + .75 * b; return sm(wd, -wd, z - mid) * sm(-56.5, -65, y) * sm(76, 80, z + (y < -66) * 9)
def turn(p, w, a): c, s = np.cos(a * w), np.sin(a * w); y, z = p[:, 1] - HY, p[:, 2] - HZ; q = p.copy(); q[:, 1] = HY + c * y + s * z; q[:, 2] = HZ - s * y + c * z; return q
def male(p):
    x, y, z = p.T.copy(); q = np.stack([x, y, z], 1); ax = np.abs(q[:, 0]); sg = np.sign(q[:, 0])
    ear = sm(6.5, 9.5, ax + .55 * (z - 106)) * sm(105, 108.5, z) * sm(-66, -62, y) * sm(-50, -53, y); eb = np.stack([sg * 10.2, np.full(len(q), -57.), np.full(len(q), 107.)], 1); q += (eb - q) * (.24 * ear)[:, None]; q[:, 2] -= 1.6 * ear; q[:, 0] += sg * .8 * ear
    mz = sm(-69.5, -76, y); q[:, 0] *= 1 + .17 * mz * sm(101, 96, z); q[:, 2] -= .9 * mz * sm(95, 86, z); q[:, 1] -= 1.5 * sm(-68, -80, y); q[:, 2] += .25 * sm(-73, -78, y) * sm(95, 98, z)       # long square muzzle, deep chin
    nk = np.exp(-((y + 36) / 17) ** 2) * sm(52, 72, z); q[:, 0] *= 1 + .16 * nk; q[:, 2] = 96 + (q[:, 2] - 96) * (1 + .12 * nk)
    h = sm(-46, -63, y)[:, None]; c = np.array([0, -55., 99.]); q = q * (1 - h) + (c + (q - c) * [1.17, 1.15, 1.15]) * h
    ch = np.exp(-((y + 14) / 24) ** 2) * sm(48, 62, z); q[:, 0] *= 1 + .09 * ch; q[:, 2] -= 3.5 * ch * sm(75, 55, z) * sm(9, 5, ax)
    q[:, 2] -= 3.6 * np.exp(-((y - 34) / 24) ** 2) * sm(74, 60, z) * sm(16, 9, ax)
    for sel, cx, zs, ys, k in (((y < 6) & (y > -45), 11.4, [0, 9, 23, 37, 51, 62], [-20, -16, -14.5, -14.5, -13.5, -14], .17), ((y > 50) & (y < 101), 12.4, [0, 9, 23, 30, 37, 44, 51, 62], [91, 94, 94.5, 91, 85, 77, 73, 70], .08)):
        w = sel * sm(66, 44, z) * sm(1.5, 4, ax); lx, ly = sg * cx, np.interp(z, zs, ys); q[:, 0] += w * k * (x - lx); q[:, 1] += w * k * (y - ly); paw = w * sm(9, 4, z) * .06; q[:, 0] += paw * (x - lx); q[:, 1] += paw * (y - ly)
    t = sm(99, 106, y); ty = [98, 104, 112, 120, 128, 136, 147]; tz = np.interp(y, ty, [84, 75.6, 67.6, 55.8, 40.5, 30.6, 29]); q[:, 0] *= 1 + .35 * t; q[:, 2] += .35 * t * (z - tz)
    return q
P = {}
for n in ('Object_7', 'Object_12', 'Object_10'):
    x = [o for o in bpy.data.objects if o.name.startswith(n)][0]; k = len(x.data.vertices); a = np.empty(k * 3, np.float32); x.data.vertices.foreach_get('co', a); m = np.array(x.matrix_world); a = a.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3]; a = np.stack([a[:, 0], -a[:, 2] - 0, a[:, 1]], 1) - [0, 3946.7, 8909.56]; me = x.data.copy(); me.name = n; me.vertices.foreach_set('co', a.astype(np.float32).ravel()); bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0008)
    bm.verts.index_update(); piece = np.zeros(len(bm.verts), int); seen = set(); info = []
    for v in bm.verts:
        if v in seen: continue
        st, c = [v], []; seen.add(v)
        while st:
            q = st.pop(); c.append(q)
            for e in q.link_edges:
                w = e.other_vert(q)
                if w not in seen: seen.add(w); st.append(w)
        co = np.array([q.co[:] for q in c]); [piece.__setitem__(q.index, len(info)) for q in c]; info.append((len(c), co.mean(0), co.min(0), co.max(0)))
    bm.to_mesh(me); bm.free(); P[n] = (me, piece, info)
[bpy.data.objects.remove(o) for o in list(bpy.data.objects)]; out = {}
for n, (me, piece, info) in P.items():
    k = len(me.vertices); a = np.empty(k * 3, np.float32); me.vertices.foreach_get('co', a); a = a.reshape(-1, 3).astype(np.float64); big = np.argmax([i[0] for i in info]); w = jaw_weight(a)
    for j, (cnt, c, lo, hi) in enumerate(info): # teeth, tongue, whiskers and claws each move as one solid piece
        if n == 'Object_7' and j == big: continue
        w[piece == j] = 1. if (c[2] < 87.6 and c[1] < -60 and n == 'Object_12' and cnt > 100) else 0.
    if n == 'Object_12': tg = np.argmax([i[0] for i in info]); t_ = piece == tg; w[t_] = sm(-60, -68, a[t_, 1]) # the tongue bends at its root
    if n == 'Object_7': # the pull of the jaw spreads evenly through the cheek and throat: harmonic weights between the two lips
        from scipy.sparse import coo_matrix, diags; from scipy.sparse.linalg import spsolve
        E = np.array([e.vertices[:] for e in me.edges]); A = coo_matrix((np.ones(2 * len(E)), (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), shape=(k, k)).tocsr(); y, z = a[:, 1], a[:, 2]; mid = np.interp(y, [-82, -75, -71.5, -69.7], [87, 87, 86.9, 87.1]); isb = piece == big
        one = isb & (y < -70.2) & (z < mid) & (z > 78); free = isb & ~one & (y < -47) & (z < 95) & ((y > -69.4) | (z < mid)) & ~((y < -69.4) & (z >= mid)); w = one.astype(float); F = np.nonzero(free)[0]; L = (diags(np.asarray(A.sum(1)).ravel()) - A).tocsr(); w[F] = spsolve(L[F][:, F].tocsc(), -(L[F] @ (w * ~free))); w = np.clip(w, 0, 1)
        low_ = np.clip(83.6 - z, 0, None) * sm(-60, -70, y) * isb; a[:, 2] -= .55 * low_ * w # a deeper chin
    rimU = rimL = None
    if n == 'Object_7': lipL = np.interp(a[:, 1], [-76, -75, -73, -71, -69.9], [83.3, 83.3, 83.5, 84.3, 86.]); rimU = isb & (np.abs(a[:, 2] - lipU(a[:, 1])) < .4) & (a[:, 1] < -70) & (np.abs(a[:, 0]) > 3.4); rimL = isb & (np.abs(a[:, 2] - lipL) < .4) & (a[:, 1] < -69.8) & (np.abs(a[:, 0]) > 3.4)
    b = turn(a, w, CLOSE)
    if n == 'Object_12': b[t_, 2] -= 1.0 * w[t_]; b[t_, 1] += 1.2 * w[t_]
    if n == 'Object_7': # lower lip meets the upper instead of passing through it
        from mathutils.bvhtree import BVHTree; from mathutils import Vector
        F_ = [list(f.vertices) for f in me.polygons if piece[f.vertices[0]] == big]; fw = np.array([w[f].mean() for f in F_]); gy = np.linspace(-79, -69.5, 39); gz = np.arange(94, 84.5, -.1)
        for it in range(3): # look at the mouth from the side, measure the opening that can be seen, and lift the lower lip by that much
            T = BVHTree.FromPolygons(b.tolist(), F_); lo_, up_ = np.zeros(39), np.zeros(39)
            for gi, g in enumerate(gy):
                H = [(z_, h[0].x, fw[h[2]]) for z_ in gz if (h := T.ray_cast(Vector((30, g, z_)), Vector((-1, 0, 0))))[0]]; up_[gi] = min(h[0] for h in H if h[2] < .3); lw = [h for h in H if h[2] > .4 and h[0] < 90.8] or [h for h in H if h[0] <= up_[gi]]; mx = max(h[1] for h in lw); lo_[gi] = max(h[0] for h in lw if h[1] > mx - .35)
            k_ = np.ones(5) / 5; gap = np.convolve(np.pad(np.clip(up_ - lo_, 0, 2.2), 2, 'edge'), k_, 'valid'); base = np.convolve(np.pad(lo_, 2, 'edge'), k_, 'valid'); print('visible mouth opening cm', gap.round(1)[::4])
            G, B_ = np.interp(b[:, 1], gy, gap), np.interp(b[:, 1], gy, base); b[:, 2] += (.9 * G) * sm(0, .5, w) * sm(-68.5, -70.5, b[:, 1]) * sm(-7, -.4, b[:, 2] - B_) * isb
        soft = isb * sm(-71.5, -69, b[:, 1]) * sm(-46, -54, b[:, 1]) * sm(98, 93, b[:, 2]); deg = np.asarray(A.sum(1)).ravel()[:, None]
        for _ in range(60): b += (.5 * soft)[:, None] * (A @ b / np.maximum(deg, 1) - b)
    me.vertices.foreach_set('co', (male(b) * SC).astype(np.float32).ravel()); at = me.attributes.new('jaw', 'FLOAT', 'POINT'); at.data.foreach_set('value', w.astype(np.float32)); at = me.attributes.new('piece', 'INT', 'POINT'); at.data.foreach_set('value', piece); me.update(); me.polygons.foreach_set('use_smooth', [True] * len(me.polygons)); ob = bpy.data.objects.new({'Object_7': 'body', 'Object_12': 'hard', 'Object_10': 'eyesrc'}[n], me); link(ob)
hinge = male(np.array([[0, HY, HZ]]))[0] * SC; ec = male(np.array([[5.75, -68.1, 102.45], [5.75, -70, 102.45]])) * SC; J = {k: male(np.array([v], float))[0] * SC for k, v in dict(hips=(0, 72, 88), rump=(0, 96, 84), spine=(0, 40, 88), chest=(0, 6, 88), neck=(0, -24, 92), head=(0, -52, 101), nose=(0, -81, 96), chin=(0, -77, 87.5), t1=(0, 104, 75.6), t2=(0, 116, 62), t3=(0, 128, 40.5), t4=(0, 147, 29), Fscap=(8, -8, 98), Fup=(11, -25, 73), Flow=(12.5, -7, 57), Fpaw=(11.4, -14.5, 16), Ftoe=(11.4, -19, 4.5), Fend=(11.5, -28, 2), Hup=(9, 78, 82), Hlow=(12.5, 66, 53), Hpaw=(12.2, 95, 30), Htoe=(12.4, 92, 5), Hend=(12.5, 82, 2), ear=(11, -57, 108)).items()}; np.savez(D + '/marks.npz', **J, hinge=hinge, eye=ec[0], eyer=np.linalg.norm(ec[1] - ec[0])); print('hinge', hinge, 'eye', ec)
# whiskers become strips later; keep only their root and tip
bod = P['Object_7']; bpy.ops.wm.save_as_mainfile(filepath=D + '/lion0.blend')
if len(sys.argv) > 3:
    light(sc); sc.render.threads_mode = 'FIXED'; sc.render.threads = 4
    for n, t, a, e, f, s in (('s', (0, .25, .58), 90, 2, 17, (900, 520)), ('q', (0, 0, .58), 38, 8, 15, (700, 520)), ('f', (0, -.85, 1.05), 0, 0, 5.2, (520, 560)), ('p', (0, -.80, 1.05), 90, 0, 5.2, (520, 560)), ('t', (0, -.80, 1.05), 35, 4, 5.2, (520, 560))): shot(sc, f'{D}/b_{n}.png', t, a, e, dist=8, fov=f, size=s, spp=8)
    from PIL import Image; im = Image.new('RGB', (1600, 1080)); [im.paste(Image.open(f'{D}/b_{n}.png').convert('RGB'), xy) for n, xy in (('s', (0, 0)), ('q', (900, 0)), ('f', (0, 520)), ('p', (520, 520)), ('t', (1040, 520)))]; im.save(D + '/b.jpg')
