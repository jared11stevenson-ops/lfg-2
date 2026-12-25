# Lion, stages 3c and 4: mane, eyes, whiskers, skeleton, weights, clips (walk, run, idle, roar), GLB.   python lion_rig.py dir out.glb
import sys, os; sys.path.insert(0, os.path.dirname(__file__)); from common import *; import lion_shape as LS; from lion_shape import place, unplace, hairline, ear_w, back_w, flow, tone, mane_colour, jaw_w
from mathutils import Matrix, kdtree; from mathutils.bvhtree import BVHTree; from PIL import Image, ImageDraw; import random
D, outf = map(os.path.abspath, sys.argv[1:3]); bpy.ops.wm.open_mainfile(filepath=D + '/lion1.blend'); sc = bpy.context.scene; ops = bpy.ops; rnd = random.Random(11); sm_ = LS.sm; WANT = 1900; V3 = Vector; link = sc.collection.objects.link; low = bpy.data.objects['lion']; MK = LS.joints(np.load(D + '/marks.npz')); J = lambda k, q=1: V3((MK[k][0] * q, MK[k][1], MK[k][2]))
def sel(*o): ops.object.select_all(action='DESELECT'); [x.select_set(True) for x in o]; bpy.context.view_layer.objects.active = o[-1]
sm = lambda a, b, t: (lambda t: t * t * (3 - 2 * t))(min(1, max(0, (t - a) / (b - a)))); hexc = lambda h: V3([(int(h[i:i + 2], 16) / 255) ** 2.2 for i in (1, 3, 5)])
# ---- strand sheet: four fine locks, and a solid strip on the right for whiskers
W = 1024; big = Image.new('RGBA', (W * 2, W * 2)); dr = ImageDraw.Draw(big)
bend_ = (.10, -.10, .05, -.06)
for c in range(4):
    tuft = [(rnd.uniform(-.40, .40), rnd.uniform(.70, .985)) for _ in range(9)]
    for s_ in sorted(rnd.random() for _ in range(400)):
        r = max(-.45, min(.45, rnd.gauss(0, .24))); cl_, tl = min(tuft, key=lambda t: abs(t[0] - r) + rnd.uniform(0, .12)); L = tl * rnd.uniform(.72, 1) * (1 - abs(r) * .35); a_, b_ = rnd.uniform(0, 6), rnd.uniform(.004, .018); st_ = rnd.random() ** 1.6 * .22; g = int(255 * (.74 + .26 * s_) * rnd.uniform(.93, 1) * (.90 + .10 * math.sin(cl_ * 17))); q = [(c * W / 2 + (W / 2 - 14) * (.5 + r * (1 - .2 * (i / 24)) + (cl_ - r) * .75 * (i / 24 * L) ** 2.5 + math.sin(a_ + i / 24 * L * 5) * b_ + (i / 24 * L) ** 1.6 * bend_[c] + math.sin(i / 24 * L * 4.2 + c) * .045 * i / 24), i / 24 * L * W * 2) for i in range(25)]
        for i in range(24): i / 24 >= st_ and dr.line([q[i], q[i + 1]], fill=(g, g, g, 255), width=max(2, int(3.7 * (1 - (i / 24) ** 2.2) * min(1, .45 + (i / 24 - st_) * 5))))
im = np.asarray(big.resize((W * 2, W), Image.LANCZOS)).astype(np.float32).copy(); al = im[..., 3:] / 255; im[..., :3] = np.where(al > .6, im[..., :3] / np.maximum(al, .6), 170); im[:, -18:] = 255; Image.fromarray(np.clip(im, 0, 255).astype(np.uint8)).save(D + '/hair.png')
# ---- mouth: part the lips along their painted line, line the inside, add teeth and a tongue
import bmesh; me = low.data; bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); jl = bm.verts.layers.int.new('lowlip'); un = lambda c: unplace(np.array(c)[None])
cut, below, near = LS.lip_cut(bm)
for f in bm.faces:
    if below[f.index] and near[f.index]: [v.__setitem__(jl, 1) for v in f.verts]
bmesh.ops.split_edges(bm, edges=cut); rim_ = [(int(below[e.link_faces[0].index]), un(e.verts[0].co)[0], un(e.verts[1].co)[0]) for e in bm.edges if len(e.link_faces) == 1 and near[e.link_faces[0].index]]
for v in bm.verts:
    if any(near[f.index] for f in v.link_faces) and v[jl]: v[jl] = int(all(below[f.index] for f in v.link_faces) or un(v.co)[0][1] > LS.CUT)
bm.to_mesh(me); bm.free(); mv, mf, mc, mj = [], [], [], []
def blob(pts, faces, col, jaw): b_ = len(mv); mv.extend(tuple(place(np.array(q, float))[0]) for q in pts); mf.extend(tuple(b_ + i for i in f) for f in faces); mc.extend([(*(hexc(c_) if isinstance(c_, str) else c_), 1) for c_ in (col if isinstance(col, list) else [col] * len(pts))]); mj.extend([jaw] * len(pts))
for jw, a_, b_ in rim_: # lining: from each lip edge back to the roof or the floor of the mouth
    dz = -.020 if jw else .022; ins = lambda q: (q[0] * .62, q[1] + (.030 if q[1] < .10 else .008), q[2] + dz); blob([tuple(a_), tuple(b_), ins(b_), ins(a_), (0, .16, -.120 + dz)], [(0, 1, 2, 3), (3, 2, 4)], ['#1a0d0c'] * 2 + ['#5e2426'] * 2 + ['#2c0e10'], jw)
def fang(x_, y_, z_, h_, r_, jw, lean=0): K_ = 8; blob([(x_ + r_ * a_ * math.cos(math.tau * i / K_), y_ + r_ * 1.15 * a_ * math.sin(math.tau * i / K_) + lean * t_ * t_, z_ + h_ * t_) for t_, a_ in ((0, 1), (.4, .86), (.75, .5)) for i in range(K_)] + [(x_, y_ + lean, z_ + h_)], [(r0 * K_ + i, r0 * K_ + (i + 1) % K_, (r0 + 1) * K_ + (i + 1) % K_, (r0 + 1) * K_ + i) for r0 in (0, 1) for i in range(K_)] + [(2 * K_ + i, 2 * K_ + (i + 1) % K_, 3 * K_) for i in range(K_)], ['#b89a63'] * K_ + ['#e6d6b0'] * K_ + ['#efe5c8'] * (K_ + 1), jw)
BK = .016 # the teeth stand this far behind the lips
for q_ in (1, -1):
    fang(q_ * .038, .070 + BK, -.098, -.052, .0100, 0, .010); fang(q_ * .031, .068 + BK, -.150, .046, .0090, 1, .006)
    for i in range(3): fang(q_ * (.006 + .0092 * i), .060 + BK + .003 * i, -.094, -.018, .0050, 0); fang(q_ * (.005 + .0075 * i), .062 + BK + .003 * i, -.144, .016, .0042, 1)
    for i in range(2): fang(q_ * (.046 + .006 * i), .118 + .028 * i, -.112, -.026, .0090, 0); fang(q_ * (.038 + .006 * i), .115 + .028 * i, -.160, .024, .0080, 1)
wl = [(x_, .195 - 2 * x_ * x_, z_) for z_ in (-.105, -.185) for x_ in np.linspace(-.072, .072, 7)]; blob(wl, [(i, i + 1, i + 8, i + 7) for i in range(6)], ['#3a1416'] * 7 + ['#240b0d'] * 7, 0); mj[-7:] = [1] * 7 # back of the mouth
tg = [(.030 * math.sin(math.pi * min(1, .25 + u_ * .75)) ** .6 * math.cos(math.tau * i / 10), .075 + .12 * u_, -.146 + .010 * math.sin(math.pi * u_) + .008 * math.sin(math.tau * i / 10)) for u_ in np.linspace(0, 1, 7) for i in range(10)]; blob(tg + [(0, .068, -.146)], [(r0 * 10 + i, r0 * 10 + (i + 1) % 10, r0 * 10 + 10 + (i + 1) % 10, r0 * 10 + 10 + i) for r0 in range(6) for i in range(10)] + [((i + 1) % 10, i, 70) for i in range(10)], '#9c5052', 1)
# ---- hair
me = low.data; me.calc_loop_triangles(); V = me.vertices; kind = np.empty(len(V), np.int32); me.attributes['kind'].data.foreach_get('value', kind); T = [t for t in me.loop_triangles if kind[t.vertices[0]] == 0]; cum = np.cumsum([t.area for t in T]); solid = BVHTree.FromPolygons([v.co.copy() for v in V], [tuple(t.vertices) for t in T]); cards = []
CO = np.array([v.co for v in V]); NO = np.array([v.normal for v in V])
def sample():
    t = T[int(np.searchsorted(cum, rnd.random() * cum[-1]))]; a, b = rnd.random(), rnd.random(); (a, b) = (1 - a, 1 - b) if a + b > 1 else (a, b); i, j, k = t.vertices; return V[i].co * (1 - a - b) + V[j].co * a + V[k].co * b, (V[i].normal * (1 - a - b) + V[j].normal * a + V[k].normal * b).normalized()
def grow(p, n, d, L, w, c, seg, grav, gap=.01, roll=.35, solidstrip=False, tipc=None, wave=0, free=False):
    d = d.normalized(); w1, w2 = rnd.gauss(0, wave), rnd.gauss(0, wave); q = p - n * .004; row = [q.copy()]; ups = [n]
    for i in range(seg):
        d = (d + V3((0, 0, -grav)) / seg + d.cross(ups[-1]) * (w1 if i < seg / 2 else w2)).normalized(); q = q + d * L / seg; up = n; h = solid.find_nearest(q)
        if h[0] and not free:
            o = (q - h[0]).dot(h[1]); gg = gap * (.4 + .6 * (i + 1) / seg)
            if o < gg and (q - h[0]).length < .12: q = h[0] + h[1] * gg; up = h[1]
        nd = q - row[-1]; d = (d * .4 + nd.normalized() * .6).normalized(); row.append(q.copy()); ups.append(up)
    sg_ = [(row[i + 1] - row[i]).normalized() for i in range(seg)]
    if min(sg_[i].dot(sg_[i + 1]) for i in range(seg - 1)) < (.45 if seg < 4 else .93 if n.z < .1 and p.y < -.55 else .75): return # a folded lock looks like crumpled paper
    cards.append((row, ups, w, c, tipc or c, rnd.randrange(4), rnd.uniform(-roll, roll), solidstrip))
ear = J('ear'); eye = J('eye'); NR = np.random.default_rng(5); TI = np.array([t.vertices[:] for t in T]); AR = np.array([t.area for t in T])
def bulk(n): k = NR.choice(len(TI), n, p=AR / AR.sum()); w = NR.dirichlet((1, 1, 1), n)[..., None]; p = (CO[TI[k]] * w).sum(1); m = (NO[TI[k]] * w).sum(1); return p, m / np.linalg.norm(m, axis=1, keepdims=True)
p, m = bulk(400000); S_ = unplace(p); hl = hairline(S_); ok = ~((np.abs(S_[:, 0]) < .10) & (S_[:, 1] < .225) & (S_[:, 2] > -.27) & (S_[:, 2] < -.13)) & (hl > 0) & (ear_w(S_) < .25) & (p[:, 1] < .2) & (S_[:, 1] > .16); bw = np.where(p[:, 1] < -.45, 1, back_w(p)); ok &= NR.random(len(p)) < bw; dens = 1 + 2.2 * sm_(.09, .0, hl) + .8 * (S_[:, 2] > .15) + .5 * (p[:, 2] < .85) * (p[:, 1] < -.2); ok &= NR.random(len(p)) < dens / 4.5; idx = np.nonzero(ok)[0]
took = []; grid = {} # even spacing, tighter at the face
for i_ in idx:
    if len(took) >= WANT: break
    rad = .020 if hl[i_] > .06 else .0135; c_ = tuple((p[i_] / .02).astype(int)); near = [q for a_ in (-1, 0, 1) for b_ in (-1, 0, 1) for d_ in (-1, 0, 1) for q in grid.get((c_[0] + a_, c_[1] + b_, c_[2] + d_), ())]
    if near and np.min(np.linalg.norm(p[near] - p[i_], axis=1)) < rad: continue
    took.append(i_); grid.setdefault(c_, []).append(i_)
F_ = flow(p[took], m[took]); TN = tone(p[took])
for i_, f_, tn in zip(took, F_, TN):
    h, q, no = hl[i_], V3(p[i_]), V3(m[i_]); crown = sm(.13, .22, S_[i_][2]) * sm(.30, .12, abs(S_[i_][0])); low_ = sm(1.0, .72, q.z); edge = sm(0, .10, h); tn = tn + rnd.gauss(0, .055) + .30 * sm(-.1, -.7, no.z); c = V3(mane_colour(np.array([tn]))[0]); tc = V3(mane_colour(np.array([max(0, tn - .10 + .22 * (tn > .5) * 0)]))[0]) * 1.25
    L = (.060 + .20 * edge + .03 * low_) * (1 - .35 * (1 - bw[i_])) * rnd.uniform(.78, 1.2) * (1 - .12 * crown); lift = .12 + .30 * edge + .45 * crown * edge; j_ = V3([rnd.gauss(0, .10) for _ in range(3)])
    if abs(S_[i_][0]) < .20 and S_[i_][1] < .40 and S_[i_][2] < -.10 and (no.y < 0 or no.z < .1): # under the jaw the hair hangs clear of the throat
        out = V3((no.x, min(no.y, -.25), 0)); grow(q, out.normalized(), out * .30 + V3((0, 0, -1)) + j_ * .8, L * .9, .05 * rnd.uniform(.85, 1.15), c, 4, .3, tipc=tc, roll=.45, wave=.05, free=True); continue
    grow(q, no, no * lift + V3(f_) + j_, L, (.034 + .032 * edge) * rnd.uniform(.85, 1.15), c, 4, .75 - .40 * crown, gap=.003 + .008 * edge + (.045 * rnd.random() ** 1.5) * (.15 + .85 * edge), tipc=tc, roll=.45, wave=.09)
print('mane', len(took)); k = 0; dark = hexc('#3a2214')
t3, t4 = J('t3'), J('t4'); tv = [v for v in V if v.co.y > t4.y - .10 and kind[v.index] == 0]
for _ in range(95): v = rnd.choice(tv); f = sm(t4.y - .10, t4.y, v.co.y); grow(v.co.copy(), v.normal.copy(), v.normal * .55 + V3((0, .75, -.45)), rnd.uniform(.05, .10), rnd.uniform(.028, .04), dark * rnd.uniform(.45, .8), 3, .3, gap=.004) # tail tuft
bp, bn = bulk(400000); bs = unplace(bp); bh = hairline(bs); tr_ = np.nonzero((bh > -.030) & (bh < .022) & (bp[:, 1] < -.6) & (ear_w(bs) < .2) & (bs[:, 1] > .15) & (bs[:, 2] > -.22))[0]; tk = []; bf = None
for i_ in tr_: # a fringe of very short hair so the face melts into the mane
    if len(tk) >= 470: break
    if tk and np.min(np.linalg.norm(bp[tk] - bp[i_], axis=1)) < .0085: continue
    tk.append(i_)
for i_, f_ in zip(tk, flow(bp[tk], bn[tk])): c_ = V3(mane_colour(np.array([.04 + .05 * rnd.random()]))[0]) * rnd.uniform(.95, 1.15); grow(V3(bp[i_]), V3(bn[i_]), V3(f_) + V3(bn[i_]) * .10 + V3([rnd.gauss(0, .10) for _ in range(3)]), rnd.uniform(.035, .060) + .5 * max(0, bh[i_]), rnd.uniform(.020, .030), c_, 2, .2, gap=.0035, roll=.2, tipc=c_)
ch = np.nonzero((bs[:, 1] < .17) & (bs[:, 2] < LS.lip_z(bs) - .035) & (bs[:, 2] > -.24) & (np.abs(bs[:, 0]) < .075) & (hairline(bs) < 0))[0]
for i_ in ch[:110]: grow(V3(bp[i_]), V3(bn[i_]), V3(bn[i_]) * .25 + V3((0, .25, -.9)), rnd.uniform(.030, .055), .022, hexc('#ecd3a2') * rnd.uniform(.8, 1.05), 2, .4, gap=.003, roll=.3) # white chin tuft
ea = np.nonzero((ear_w(bs) > .5) & (bn[:, 1] < .2))[0]
for i_ in ea[:90]: sg = 1 if bp[i_][0] > 0 else -1; grow(V3(bp[i_]), V3(bn[i_]), V3((sg * .75, .10, .55)) + V3(bn[i_]) * .35 + V3([rnd.gauss(0, .15) for _ in range(3)]), rnd.uniform(.035, .06), .022, hexc('#b98850').lerp(hexc('#8a5c32'), rnd.random() * .7) * rnd.uniform(.8, 1.1), 2, .2, gap=.003) # fuzzy ears
for q_ in (1, -1): # whiskers, from the painted rows
    for r_ in range(4):
        for i in range(5):
            sy_, sz_ = .038 + i * .020 + r_ * .004, -.040 - r_ * .0165 - i * .0035; o = V3(place(np.array([.25 * q_, sy_, sz_]))[0]); h = solid.ray_cast(o, V3((-q_, 0, 0)))
            if h[0] is None or (r_ + i) % 2: continue
            L = rnd.uniform(.12, .20); d_ = V3((q_ * .9, .30 + .12 * i, .12 - .10 * r_)).normalized(); a = h[0]; row = [a, a + d_ * L * .35, a + d_ * L * .7 - V3((0, 0, .008)), a + d_ * L - V3((0, 0, .030))]; cards.append((row, [V3((0, 0, 1))] * 4, .0015, V3((.85, .82, .76)), V3((.85, .82, .76)), 0, 0, True))
vs, fs, uv, cs, ns, own = [], [], [], [], [], []
for ci, (row, ups, w, c, tc, col, roll, strip) in enumerate(cards):
    b = len(vs); m = len(row) - 1
    for i, q in enumerate(row):
        t = i / m; dd = (row[min(i + 1, m)] - row[max(i - 1, 0)]).normalized(); sd = dd.cross(ups[i]); sd = sd.normalized() if sd.length > 1e-4 else V3((1, 0, 0)); up = sd.cross(dd).normalized(); axis = V3((0, q.y, max(.86, min(1.02, 1.0 - (q.y + .5) * .1)))); ref = V3((0, -1, .5)) if not strip and (w < .0191 or (row[0].z > 1.28 and row[0].y < -.62)) else ups[i] * .35 + V3((0, 0, .5)) + (q - axis).normalized() * (1 if row[0].y < .05 and row[0].z > .5 else 0) if not strip else ups[i]; up = up if up.dot(ref) > 0 else -up; sd = dd.cross(up).normalized(); sd = sd * math.cos(roll) + up * math.sin(roll); ww = w * ((1 - .8 * t) if strip else (.8 + .4 * math.sin(math.pi * min(1, t * .8 + .15)))) * .5; axis = V3((0, q.y, max(.86, min(1.02, 1.0 - (q.y + .5) * .1)))); rad_ = V3((q.x, 0, (q.z - axis.z) * .5)) if row[0].y > -.5 and row[0].y < .3 and row[0].z > .5 else q - axis; rad_ = rad_.normalized() if rad_.length > .02 else V3((0, -1, 0)); rad_ = (rad_ + V3((0, -1.5 * sm(-.12, -.50, q.y) * sm(1.20, .98, q.z), 0))).normalized(); on = (up * (.6 if up.dot(rad_) > .15 else 0) + rad_ * .5 + V3((0, 0, .35))).normalized(); on.z = max(on.z, .05); on.normalize()
        for s in (-1, 1): vs.append(tuple(q + sd * s * ww)); uv.append((.9965 + s * .0015, .5) if strip else (col / 4 + (.485 + s * .44) / 4, 1 - t * .995)); cs.append((*(c.lerp(tc, t ** 1.5) * (1 if strip else .92 + .12 * t if m == 2 else .50 + .62 * t ** .7)), 1)); ns.append(tuple(on)); own.append(ci)
    for i in range(m): a = b + i * 2; fs.append((a, a + 1, a + 3, a + 2))
def mesh(n, vs, fs, cs): me = bpy.data.meshes.new(n); me.from_pydata(vs, [], fs); ca = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); ca.data.foreach_set('color', np.array(cs, np.float32).ravel()); me.polygons.foreach_set('use_smooth', [True] * len(fs)); ob = bpy.data.objects.new(n, me); link(ob); return ob
mane = mesh('mane', vs, fs, cs); m_ = mane.data; u = m_.uv_layers.new(name='UVMap'); li = np.empty(len(m_.loops), np.int32); m_.loops.foreach_get('vertex_index', li); u.data.foreach_set('uv', np.array(uv, np.float32)[li].ravel()); m_.normals_split_custom_set_from_vertices(ns)
# ---- eyes: amber, round pupil, dark limbus
R = float(MK['eyer']); rings = [(0, '#040303'), (.17, '#040303'), (.205, '#5a3812'), (.28, '#b8823a'), (.42, '#cf9d50'), (.60, '#9a672c'), (.68, '#2a180c'), (.78, '#1a100c'), (1.0, '#2c1c14'), (1.5, '#1a100c'), (2.0, '#120b08')]; vs, fs, cs = [], [], []; K = 18; GZ, GP = math.radians(17), math.radians(-1)
for s in (1, -1):
    b0 = len(vs); fw = V3((s * math.sin(GZ), -math.cos(GZ), math.sin(GP))).normalized(); rt = fw.cross(V3((0, 0, 1))).normalized() * -1; up_ = rt.cross(fw) * -1; up_ = up_ if up_.z > 0 else -up_; rt = fw.cross(up_) * -1
    for th, c in rings:
        for j_ in range(K): a = math.tau * j_ / K; dv = fw * math.cos(th) + (rt * math.cos(a) + up_ * math.sin(a)) * math.sin(th); vs.append(tuple(J('eye', s) + dv * R * (1.02 if th < .65 else 1.0))); cs.append((*(hexc(c) * (.8 + .4 * ((j_ * 7) % 5) / 5 if .2 < th < .6 else 1) * (1 - .55 * sm(.0, .85, math.sin(a) * min(1, th / .40)))), 1))
    for i in range(len(rings) - 1): fs += [(b0 + (i + 1) * K + j_, b0 + (i + 1) * K + (j_ + 1) % K, b0 + i * K + (j_ + 1) % K, b0 + i * K + j_) for j_ in range(K)]
eyes = mesh('eyes', vs, fs, cs); mouth = mesh('mouth', mv, mf, mc); bm = bmesh.new(); bm.from_mesh(mouth.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(mouth.data); bm.free()
# ---- materials
def mat(name, base=None, orm=None, nrm=None, vcol=False, alpha=False, rough=.8):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; p = nt.nodes['Principled BSDF']; L = nt.links; p.inputs['Roughness'].default_value = rough
    def tex(f, cs): t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(f); t.image.colorspace_settings.name = cs; return t
    s_ = None
    if base: t = tex(base, 'sRGB'); s_ = t.outputs[0]
    if vcol:
        c = nt.nodes.new('ShaderNodeVertexColor'); c.layer_name = 'Col'
        if s_: x = nt.nodes.new('ShaderNodeMix'); x.data_type = 'RGBA'; x.blend_type = 'MULTIPLY'; x.inputs[0].default_value = 1; L.new(s_, x.inputs[6]); L.new(c.outputs[0], x.inputs[7]); s_ = x.outputs[2]
        else: s_ = c.outputs[0]
    L.new(s_, p.inputs['Base Color'])
    if alpha: gt = nt.nodes.new('ShaderNodeMath'); gt.operation = 'GREATER_THAN'; gt.inputs[1].default_value = .38; L.new(t.outputs[1], gt.inputs[0]); L.new(gt.outputs[0], p.inputs['Alpha'])
    m.use_backface_culling = not alpha
    if orm: s = nt.nodes.new('ShaderNodeSeparateColor'); L.new(tex(orm, 'Non-Color').outputs[0], s.inputs[0]); L.new(s.outputs[1], p.inputs['Roughness']); L.new(s.outputs[2], p.inputs['Metallic'])
    if nrm: n = nt.nodes.new('ShaderNodeNormalMap'); L.new(tex(nrm, 'Non-Color').outputs[0], n.inputs['Color']); L.new(n.outputs[0], p.inputs['Normal'])
    return m
for ob, m in ((low, mat('body', *[D + f'/{k}.jpg' for k in ('color', 'orm', 'normal')])), (mane, mat('mane', D + '/hair.png', vcol=True, alpha=True, rough=.9)), (eyes, mat('eyes', vcol=True, rough=.1)), (mouth, mat('mouth', vcol=True, rough=.4))): ob.data.materials.clear(); ob.data.materials.append(m)
# ---- skeleton, joints carried over from the sculpt's anatomy
ar = bpy.data.armatures.new('rig'); rig = bpy.data.objects.new('rig', ar); link(rig); sel(rig); ops.object.mode_set(mode='EDIT')
def bone(n, a, b, par=None, con=False, deform=True): e = ar.edit_bones.new(n); e.head, e.tail = a, b; e.use_deform = deform; e.roll = 0; e.parent = ar.edit_bones[par] if par else None; e.use_connect = con
bone('root', (0, 0, 0), (0, -.2, 0), deform=False); bone('hips', J('spine'), J('rump'), 'root'); bone('spine', J('spine'), J('chest'), 'root'); bone('chest', J('chest'), J('neck'), 'spine', True); bone('neck', J('neck'), J('head'), 'chest', True); bone('head', J('head'), J('nose'), 'neck', True); bone('jaw', J('hinge'), J('chin'), 'head', deform=False)
Tl = [J(k) for k in ('rump', 't1', 't2', 't3', 't4')]; [bone(f'tail{i+1}', Tl[i], Tl[i + 1], f'tail{i}' if i else 'hips', i > 0) for i in range(4)]; LG = {}
for s, q in (('L', 1), ('R', -1)):
    for k, ks, N, par in (('F' + s, ('Fscap', 'Fup', 'Flow', 'Fpaw', 'Ftoe', 'Fend'), ['scap', 'upper', 'lower', 'paw', 'toe'], 'chest'), ('H' + s, ('Hup', 'Hlow', 'Hpaw', 'Htoe', 'Hend'), ['upper', 'lower', 'paw', 'toe'], 'hips')):
        P = [J(x, q) for x in ks]; [bone(n + k, P[i], P[i + 1], N[i - 1] + k if i else par, i > 0) for i, n in enumerate(N)]; i = N.index('paw'); bone('ik' + k, P[i], P[i + 1], None, deform=False); LG[k] = P[i + 1]
ops.object.mode_set(mode='OBJECT')
# heat weights on the skin alone; teeth, claws and hair follow it
skin = low.copy(); skin.data = low.data.copy(); link(skin); bm = bmesh.new(); bm.from_mesh(skin.data); lay = bm.verts.layers.int['kind']; bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4); bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-5); seen, isl = set(), []
for v0 in bm.verts:
    if v0 in seen: continue
    st, c_ = [v0], []; seen.add(v0)
    while st:
        v_ = st.pop(); c_.append(v_)
        for e_ in v_.link_edges:
            w_ = e_.other_vert(v_)
            if w_ not in seen: seen.add(w_); st.append(w_)
    isl.append(c_)
print('islands', sorted(map(len, isl))[::-1][:6], 'open or tangled edges', sum(not e_.is_manifold for e_ in bm.edges)); keepv = set(max(isl, key=len)); bmesh.ops.delete(bm, geom=[v for v in bm.verts if v not in keepv], context='VERTS'); bm.to_mesh(skin.data); bm.free(); sel(skin, rig); ops.object.parent_set(type='ARMATURE_AUTO'); print('unweighted', sum(1 for v in skin.data.vertices if not v.groups)); names = [g.name for g in skin.vertex_groups] + ['jaw']; ix = {n: i for i, n in enumerate(names)}; SW = np.zeros((len(skin.data.vertices), len(names)))
for v in skin.data.vertices:
    for g in v.groups: SW[v.index, g.group] = g.weight
SW[SW.sum(1) == 0, ix['head']] = 1; SW /= SW.sum(1, keepdims=True); E = np.array([e.vertices[:] for e in skin.data.edges]); deg = np.bincount(E.ravel(), minlength=len(SW))[:, None]
for _ in range(4): N_ = np.zeros_like(SW); np.add.at(N_, E[:, 0], SW[E[:, 1]]); np.add.at(N_, E[:, 1], SW[E[:, 0]]); SW = .5 * SW + .5 * N_ / np.maximum(deg, 1)
sj = np.zeros(len(SW)); face = sj > .002; sj = np.clip(sj, 0, 1)[:, None]
SW = np.where(sj > 0, SW * (1 - sj), SW); SW[:, ix['jaw']] += sj[:, 0]; su = unplace(np.array([v.co for v in skin.data.vertices])); hw = LS.sm(.46, .33, su[:, 1])[:, None] * LS.sm(-.36, -.24, su[:, 2])[:, None]; SW *= 1 - hw; SW[:, ix['head']] += hw[:, 0]; hd = np.zeros(len(SW), bool); keep = SW[hd]; j = keep[:, ix['jaw']].copy(); keep[:] = 0; keep[:, ix['head']] = 1 - j; keep[:, ix['jaw']] = j; SW[hd] = keep
kd = kdtree.KDTree(len(SW)); [kd.insert(v.co, v.index) for v in skin.data.vertices]; kd.balance(); ll = np.empty(len(V), np.int32); me.attributes['lowlip'].data.foreach_get('value', ll); us = unplace(np.array([v.co for v in V])); pj = jaw_w(us, (ll == 1) & (us[:, 1] < LS.CUT)); kl = kdtree.KDTree(len(V)); [kl.insert(v.co, v.index) for v in V]; kl.balance()
def jawed(r, j): r = r * (1 - j); r[ix['jaw']] += j; return r
def follow(ob, per):
    for n in names: ob.vertex_groups.new(name=n)
    for i in range(len(ob.data.vertices)):
        w = per(i); o = np.argsort(-w)[:4]; s = w[o].sum(); [ob.vertex_groups[names[k]].add([i], float(w[k] / s), 'REPLACE') for k in o if w[k] / s > .003]
    ob.parent = rig; m = ob.modifiers.new('a', 'ARMATURE'); m.object = rig
def one(**k): w = np.zeros(len(names)); [w.__setitem__(ix[n], v) for n, v in k.items()]; return w
def body(i):
    if kind[i] == 1: return one(jaw=float(pj[i]), head=1 - float(pj[i]))
    if kind[i] == 2: h = kd.find(V[i].co); r = np.zeros(len(names)); q = 'L' if V[i].co.x > 0 else 'R'; r[ix['toe' + ('F' if V[i].co.y < .3 else 'H') + q]] = 1; return r
    return jawed(SW[kd.find(V[i].co)[1]], pj[i])
legs = [ix[n] for n in names if n[:5] in ('upper', 'lower') or n[:3] in ('paw', 'toe')]; CW = []
for row, ups, *_, strip in cards:
    r = SW[[i for _, i, _ in kd.find_n(row[0], 6)]].mean(0).copy()
    if strip: r = one(head=1)
    elif row[0].y < 0 and row[0].z > .55: r[ix['chest']] += r[legs].sum(); r[legs] = 0
    if not strip: r = jawed(r, pj[kl.find(row[0])[1]])
    CW.append(r)
follow(low, body); follow(mane, lambda i: CW[own[i]]); follow(eyes, lambda i: one(head=1)); mouth.data.materials[0].use_backface_culling = False; follow(mouth, lambda i: one(head=1 - mj[i], jaw=mj[i])); bpy.data.objects.remove(skin)
# ---- clips: paws follow planned tracks, inverse kinematics finds the legs, then everything is baked to plain keys
sel(rig); ops.object.mode_set(mode='POSE'); pb = rig.pose.bones; tau = math.tau
for b in pb: b.rotation_mode = 'QUATERNION'
for k in LG: c = pb['lower' + k].constraints.new('IK'); c.target = rig; c.subtarget = 'ik' + k; c.chain_count = 2; c = pb['paw' + k].constraints.new('COPY_ROTATION'); c.target = rig; c.subtarget = 'ik' + k
rest = {k: pb['ik' + k].bone.matrix_local.copy() for k in LG}; LIFT = .002
def clip(name, N, body):
    act = bpy.data.actions.new(name); rig.animation_data_create(); rig.animation_data.action = act; prev = {}
    for fr in range(N + 1):
        sc.frame_set(fr); t = fr / N
        def rot(b, x=0, y=0, z=0): r = pb[b].bone.matrix_local.to_3x3(); q = (r.inverted() @ (Matrix.Rotation(z, 3, 'Z') @ Matrix.Rotation(y, 3, 'Y') @ Matrix.Rotation(x, 3, 'X')) @ r).to_quaternion(); q = -q if b in prev and prev[b].dot(q) < 0 else q; prev[b] = q; pb[b].rotation_quaternion = q; pb[b].keyframe_insert('rotation_quaternion', frame=fr)
        def loc(b, v): pb[b].location = pb[b].bone.matrix_local.to_3x3().inverted() @ V3(v); pb[b].keyframe_insert('location', frame=fr)
        def paw(k, fwd=0, up=0, roll=0, curl=0): # roll: heel lifts over planted toes; curl: the whole paw folds back in the air
            piv = LG[k]; w = rest[k].translation; M = Matrix.Translation(V3((0, -fwd, up + LIFT))) @ Matrix.Translation(piv) @ Matrix.Rotation(roll, 4, 'X') @ Matrix.Translation(-piv) @ Matrix.Translation(w) @ Matrix.Rotation(curl, 4, 'X') @ Matrix.Translation(-w) @ rest[k]; pb['ik' + k].matrix = M; rot('toe' + k, -roll * .95 + curl * .35); pb['ik' + k].keyframe_insert('location', frame=fr); pb['ik' + k].keyframe_insert('rotation_quaternion', frame=fr)
        body(t, rot, loc, paw)
    sc.frame_start, sc.frame_end = 0, N; ops.pose.select_all(action='SELECT'); ops.nla.bake(frame_start=0, frame_end=N, step=1, only_selected=True, visual_keying=True, clear_constraints=False, use_current_action=True, bake_types={'POSE'}); act = rig.animation_data.action; act.name = name; act.use_fake_user = True; rig.animation_data.action = None
    for b in pb: b.matrix_basis = Matrix()
    return act
def track(u, stride, stance, lift, curl):
    if u < stance: k = u / stance; return stride * (.5 - k), 0, .62 * sm(.62, 1, k) ** 1.5, 0
    k = (u - stance) / (1 - stance); return stride * (-.5 + sm(0, 1, k)), lift * math.sin(math.pi * k) ** .9, .62 * (1 - sm(0, .4, k)), curl * math.sin(math.pi * min(1, k * 1.15)) ** 1.3
def tail(t, rot, amp, lift=0): [rot(f'tail{i+1}', lift * (1, .8, .5, .3)[i] + .04 * math.sin(tau * t * 2 - i * .8), 0, (amp + .04 * i) * math.sin(tau * t - i * .75)) for i in range(4)]
def walk(t, rot, loc, paw):
    ph = dict(HL=0, FL=.22, HR=.5, FR=.72)
    for k, o in ph.items(): f, u, r, c = track((t - o) % 1, .72, .63, .075 if k[0] == 'F' else .06, .75 if k[0] == 'F' else .35); paw(k, f, u, r, c)
    s, c, c2 = math.sin(tau * t), math.cos(tau * t), math.cos(2 * tau * t); loc('spine', (.010 * s, 0, -.030 + .007 * c2)); loc('hips', (.010 * s, 0, -.030 - .007 * c2)); rot('spine', 0, .02 * s, .03 * c); rot('hips', 0, -.035 * s, .06 * c); rot('chest', .02, .025 * s, -.03 * c); rot('neck', .10 + .025 * math.sin(2 * tau * t + .5), 0, -.02 * c); rot('head', -.06 - .025 * math.sin(2 * tau * t + .3)); rot('jaw')
    for q in 'LR': rot('scapF' + q, -.17 * math.sin(tau * (t - ph['F' + q]) + .5))
    tail(t, rot, .16)
def run(t, rot, loc, paw):
    ph = dict(HL=0, HR=.09, FL=.46, FR=.56)
    for k, o in ph.items(): f, u, r, c = track((t - o) % 1, 1.15, .33, .19, 1.1 if k[0] == 'F' else .7); paw(k, f, u, r, c)
    s, c = math.sin(tau * t), math.cos(tau * t); fx = .17; loc('spine', (0, 0, .02 + .045 * s)); loc('hips', (0, 0, .02 - .04 * s)); rot('spine', fx * .8 * c); rot('hips', -fx * 1.3 * c); rot('chest', -fx * c); rot('neck', .16 + .10 * c); rot('head', -.12 - .05 * c); rot('jaw')
    for q in 'LR': rot('scapF' + q, -.26 * math.sin(tau * (t - ph['F' + q]) + .5))
    [rot(f'tail{i+1}', (.30, .32, .2, .1)[i] + .12 * math.sin(tau * t - i * .7)) for i in range(4)]
def stand(paw): paw('FL', .03); paw('FR', -.03); paw('HL', -.05); paw('HR', .05)
def idle(t, rot, loc, paw):
    b = math.sin(tau * t * 3); stand(paw); loc('spine', (0, 0, -.012 + .0015 * b)); loc('hips', (0, 0, -.012)); rot('spine', .004 * b); rot('chest', -.010 * b); lk = .32 * (sm(.12, .24, t) - sm(.42, .52, t)) - .24 * (sm(.58, .68, t) - sm(.86, .97, t)); rot('neck', .03 + .012 * b, 0, lk * .5); rot('head', -.02 - .01 * b, 0, lk * .6); rot('jaw'); rot('hips')
    for q in 'LR': rot('scapF' + q)
    tail(t, rot, .14, .12); rot('tail4', .22 + .2 * math.sin(tau * t * 2), 0, .4 * math.sin(tau * t * 2 + 1))
def roar(t, rot, loc, paw):
    o = sm(.12, .32, t) - sm(.72, .92, t); g = o * math.sin(tau * t * 9) * .02; dip = sm(.0, .14, t) - sm(.14, .3, t); stand(paw); loc('spine', (0, -.02 * o, -.012 - .012 * o)); loc('hips', (0, 0, -.012)); rot('spine', .02 * o); rot('chest', -.05 * o + .02 * dip + g * .5); rot('neck', .03 + .06 * dip - .10 * o + g); rot('head', -.02 + .10 * dip - .22 * o + g * .7); rot('jaw', .52 * o + g); rot('hips')
    for q in 'LR': rot('scapF' + q, .03 * o)
    tail(t, rot, .10, .14)
acts = [clip('walk', 34, walk), clip('run', 16, run), clip('idle', 150, idle), clip('roar', 84, roar)]
for b in pb: [b.constraints.remove(c) for c in list(b.constraints)]
for a in acts: tr = rig.animation_data.nla_tracks.new(); tr.name = a.name; tr.strips.new(a.name, 0, a); tr.mute = True
ops.object.mode_set(mode='EDIT'); [ar.edit_bones.remove(ar.edit_bones['ik' + k]) for k in LG]; ar.edit_bones['jaw'].use_deform = True; ops.object.mode_set(mode='OBJECT'); ops.wm.save_as_mainfile(filepath=D + '/lion2.blend')
sel(low, mane, eyes, mouth, rig); ops.export_scene.gltf(filepath=outf, use_selection=True, export_format='GLB', export_animations=True, export_animation_mode='NLA_TRACKS', export_yup=True, export_skins=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False); print('GLB', os.path.getsize(outf) // 1024, 'KB', {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in (low, mane, eyes, mouth)}, 'cards', len(cards))
