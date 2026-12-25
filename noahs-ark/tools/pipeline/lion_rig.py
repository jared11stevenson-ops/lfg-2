# Lion, stages 3c and 4: mane, eyes, whiskers, skeleton, weights, clips (walk, run, idle, roar), GLB.   python lion_rig.py dir out.glb
import sys, os; sys.path.insert(0, os.path.dirname(__file__)); from common import *
from mathutils import Matrix, kdtree; from mathutils.bvhtree import BVHTree; from PIL import Image, ImageDraw; import random
D, outf = map(os.path.abspath, sys.argv[1:3]); bpy.ops.wm.open_mainfile(filepath=D + '/lion1.blend'); sc = bpy.context.scene; ops = bpy.ops; rnd = random.Random(11); V3 = Vector; link = sc.collection.objects.link; low = bpy.data.objects['lion']; MK = {k: v for k, v in np.load(D + '/marks.npz').items()}; J = lambda k, q=1: V3((MK[k][0] * q, MK[k][1], MK[k][2]))
def sel(*o): ops.object.select_all(action='DESELECT'); [x.select_set(True) for x in o]; bpy.context.view_layer.objects.active = o[-1]
sm = lambda a, b, t: (lambda t: t * t * (3 - 2 * t))(min(1, max(0, (t - a) / (b - a)))); hexc = lambda h: V3([(int(h[i:i + 2], 16) / 255) ** 2.2 for i in (1, 3, 5)])
# ---- strand sheet: four fine locks, and a solid strip on the right for whiskers
W = 1024; big = Image.new('RGBA', (W * 2, W * 2)); dr = ImageDraw.Draw(big)
for c in range(4):
    tuft = [(rnd.uniform(-.40, .40), rnd.uniform(.70, .985)) for _ in range(9)]
    for s_ in sorted(rnd.random() for _ in range(230)):
        r = max(-.45, min(.45, rnd.gauss(0, .24))); cl_, tl = min(tuft, key=lambda t: abs(t[0] - r) + rnd.uniform(0, .12)); L = tl * rnd.uniform(.72, 1) * (1 - abs(r) * .35); a_, b_ = rnd.uniform(0, 6), rnd.uniform(.004, .018); g = int(255 * (.60 + .40 * s_) * rnd.uniform(.85, 1)); q = [(c * W / 2 + (W / 2 - 14) * (.5 + r * (1 - .2 * (i / 24)) + (cl_ - r) * .75 * (i / 24 * L) ** 2.5 + math.sin(a_ + i / 24 * L * 6) * b_), i / 24 * L * W * 2) for i in range(25)]
        for i in range(24): dr.line([q[i], q[i + 1]], fill=(g, g, g, 255), width=max(2, int(4.6 * (1 - (i / 24) ** 2.2))))
im = np.asarray(big.resize((W, W), Image.LANCZOS)).astype(np.float32).copy(); al = im[..., 3:] / 255; im[..., :3] = np.where(al > .6, im[..., :3] / np.maximum(al, .6), 170); im[:, -9:] = 255; Image.fromarray(np.clip(im, 0, 255).astype(np.uint8)).save(D + '/hair.png')
# ---- hair
me = low.data; me.calc_loop_triangles(); V = me.vertices; kind = np.empty(len(V), np.int32); me.attributes['kind'].data.foreach_get('value', kind); T = [t for t in me.loop_triangles if kind[t.vertices[0]] == 0]; cum = np.cumsum([t.area for t in T]); solid = BVHTree.FromPolygons([v.co.copy() for v in V], [tuple(t.vertices) for t in T]); cards = []
def sample():
    t = T[int(np.searchsorted(cum, rnd.random() * cum[-1]))]; a, b = rnd.random(), rnd.random(); (a, b) = (1 - a, 1 - b) if a + b > 1 else (a, b); i, j, k = t.vertices; return V[i].co * (1 - a - b) + V[j].co * a + V[k].co * b, (V[i].normal * (1 - a - b) + V[j].normal * a + V[k].normal * b).normalized()
def grow(p, n, d, L, w, c, seg, grav, gap=.01, roll=.35, solidstrip=False, tipc=None):
    d = d.normalized(); q = p - n * .004; row = [q.copy()]; ups = [n]
    for i in range(seg):
        d = (d + V3((0, 0, -grav)) / seg).normalized(); q = q + d * L / seg; up = n; h = solid.find_nearest(q)
        if h[0]:
            o = (q - h[0]).dot(h[1]); gg = gap * (.4 + .6 * (i + 1) / seg)
            if o < gg and (q - h[0]).length < .12: q = h[0] + h[1] * gg; up = h[1]
        nd = q - row[-1]; d = (d * .4 + nd.normalized() * .6).normalized(); row.append(q.copy()); ups.append(up)
    cards.append((row, ups, w, c, tipc or c, rnd.randrange(4), rnd.uniform(-roll, roll), solidstrip))
ear = J('ear'); eye = J('eye'); hair_y = lambda z: float(np.interp(z, [.80, .90, .96, 1.02, 1.10, 1.18, 1.26, 1.32], [-.75, -.775, -.755, -.705, -.668, -.655, -.700, -.700]))
gold, amber, brown, dark = [hexc(h) for h in ('#d2a468', '#b07c45', '#7a5433', '#412f23')]; cnt = dict(rim=0, mane=0, chest=0, crown=0); want = dict(rim=400, mane=520, chest=180, crown=130)
for _ in range(600000):
    if all(cnt[k] >= want[k] for k in cnt): break
    p, n = sample(); x, y, z = p; ax = abs(x); sg = 1 if x > 0 else -1; h = y - hair_y(z)
    if h < 0 or z < .55 or y > .10: continue
    e = (p - V3((ear.x * sg, ear.y, ear.z))); inear = z > ear.z - .03 and ax > ear.x - .035 and -.05 < e.y < .03
    if inear: continue
    backlim = .0 + .06 * sm(.9, 1.05, z) + .02 * math.sin(z * 40); chest = z < .74 or (n.y < -.55 and z < .86 and y < -.2)
    if y > backlim or (z < .74 and (ax > .17 or y > -.16)) or (z < .62 and ax > .12): continue
    top = sm(.35, .9, n.z); lowr = sm(.98, .70, z); back = sm(.05, .55, h); j = V3([rnd.gauss(0, .10) for _ in range(3)])
    k = 'chest' if chest else 'crown' if (z > 1.17 and h < .22 and ax < .11) else 'rim' if h < .15 else 'mane'
    if cnt[k] >= want[k]: continue
    cnt[k] += 1; dk = min(1, max(0, .85 * back + .55 * lowr * sm(.0, .25, h) + rnd.uniform(-.22, .18))); c = gold.lerp(amber, min(1, .15 + dk * 2.2 + rnd.uniform(-.1, .2))).lerp(brown, sm(.25, .75, dk)).lerp(dark, sm(.55, 1, dk)) * rnd.uniform(.66, 1.2); tipc = c.lerp(brown, .35) if dk < .5 else c.lerp(amber, .10)
    if k == 'rim': grow(p, n, n * .62 + V3((0, .52, -.35 + .5 * top)) + j, (.055 + .10 * sm(0, .05, h) + .15 * sm(.03, .14, h) + .06 * lowr) * rnd.uniform(.8, 1.15), rnd.uniform(.055, .075), c, 4, .75, gap=.012 + .035 * rnd.random(), tipc=tipc)
    elif k == 'crown': grow(p, n, n * .55 + V3((sg * .25 * rnd.random(), .85, .1)) + j * 1.3, rnd.uniform(.13, .21) * (.6 + .4 * sm(0, .08, h)), rnd.uniform(.055, .07), c.lerp(amber, .3), 4, .55, gap=.012 + .03 * rnd.random(), tipc=tipc)
    elif k == 'chest': grow(p, n, n * .30 + V3((0, -.10 + .3 * sm(.7, .9, z), -1)) + j, rnd.uniform(.22, .33), rnd.uniform(.07, .09), c.lerp(brown, .35), 4, .3, gap=.012 + .035 * rnd.random(), tipc=tipc)
    else: grow(p, n, n * .36 + V3((sg * .15 * top, .62 - .25 * lowr, -.62 + .45 * top)) + j, (.28 + .08 * lowr) * (1 - .35 * sm(-.12, .04, y)) * rnd.uniform(.8, 1.15), rnd.uniform(.07, .09), c, 4, .8, gap=.012 + .04 * rnd.random(), tipc=tipc)
print('mane', cnt); k = 0
t3, t4 = J('t3'), J('t4'); tv = [v for v in V if v.co.y > t4.y - .10 and kind[v.index] == 0]
for _ in range(95): v = rnd.choice(tv); f = sm(t4.y - .10, t4.y, v.co.y); grow(v.co.copy(), v.normal.copy(), v.normal * .55 + V3((0, .75, -.45)), rnd.uniform(.05, .10), rnd.uniform(.028, .04), dark * rnd.uniform(.45, .8), 3, .3, gap=.004) # tail tuft
while k < 60: # chin beard
    p, n = sample()
    if p.y < -.80 and p.z < .935 and n.z < -.1 and abs(p.x) < .055: k += 1; grow(p, n, n * .15 + V3((0, .55, -.6)), rnd.uniform(.028, .05), .03, hexc('#e6d8bd') * rnd.uniform(.9, 1.05), 2, .5, gap=.002, roll=.2)
k = 0
while k < 44: # fluff inside the ear
    p, n = sample(); sg = 1 if p.x > 0 else -1
    if p.z > ear.z - .05 and abs(p.x) > ear.x - .02 and -.05 < p.y - ear.y < .04 and n.y < -.1 and abs(p.x) < ear.x + .03: k += 1; grow(p, n, V3((sg * .55, -.25, .75)) + n * .25 + V3([rnd.gauss(0, .15) for _ in range(3)]), rnd.uniform(.03, .055), .015 * rnd.uniform(.8, 1), hexc('#d9c6a0') * rnd.uniform(.8, 1), 2, .0, gap=.002)
for a, b, c in np.load(D + '/whiskers.npy'):
    if a[2] > 1.06: continue
    a, b, c = V3(a), V3(b), V3(c); ex = 1.55 if a.z < 1.05 else 1.0; b = a + (b - a) * ex; c = a + (c - a) * ex - V3((0, 0, .012 * ex)); row = [a, a.lerp(b, .55), b, c]; cards.append((row, [V3((0, 0, 1))] * 4, .0016, V3((.8, .78, .72)), V3((.8, .78, .72)), 0, 0, True))
vs, fs, uv, cs, ns, own = [], [], [], [], [], []
for ci, (row, ups, w, c, tc, col, roll, strip) in enumerate(cards):
    b = len(vs); m = len(row) - 1
    for i, q in enumerate(row):
        t = i / m; dd = (row[min(i + 1, m)] - row[max(i - 1, 0)]).normalized(); sd = dd.cross(ups[i]); sd = sd.normalized() if sd.length > 1e-4 else V3((1, 0, 0)); up = sd.cross(dd).normalized(); axis = V3((0, q.y, max(.86, min(1.02, 1.0 - (q.y + .5) * .1)))); ref = V3((0, -1, .4)) if w < .0151 and not strip else ups[i] * .35 + V3((0, 0, .5)) + (q - axis).normalized() * (1 if row[0].y < .05 and row[0].z > .5 else 0) if not strip else ups[i]; up = up if up.dot(ref) > 0 else -up; sd = dd.cross(up).normalized(); sd = sd * math.cos(roll) + up * math.sin(roll); ww = w * ((1 - .8 * t) if strip else (.8 + .4 * math.sin(math.pi * min(1, t * .8 + .15)))) * .5; axis = V3((0, q.y, max(.86, min(1.02, 1.0 - (q.y + .5) * .1)))); on = (up * .6 + (q - axis).normalized() * .5 + V3((0, 0, .35))).normalized()
        for s in (-1, 1): vs.append(tuple(q + sd * s * ww)); uv.append((.9965 + s * .0015, .5) if strip else (col / 4 + (.485 + s * .44) / 4, 1 - t * .995)); cs.append((*(c.lerp(tc, t) * (1 if strip else .68 + .40 * t ** .6)), 1)); ns.append(tuple(on)); own.append(ci)
    for i in range(m): a = b + i * 2; fs.append((a, a + 1, a + 3, a + 2))
def mesh(n, vs, fs, cs): me = bpy.data.meshes.new(n); me.from_pydata(vs, [], fs); ca = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); ca.data.foreach_set('color', np.array(cs, np.float32).ravel()); me.polygons.foreach_set('use_smooth', [True] * len(fs)); ob = bpy.data.objects.new(n, me); link(ob); return ob
mane = mesh('mane', vs, fs, cs); m_ = mane.data; u = m_.uv_layers.new(name='UVMap'); li = np.empty(len(m_.loops), np.int32); m_.loops.foreach_get('vertex_index', li); u.data.foreach_set('uv', np.array(uv, np.float32)[li].ravel()); m_.normals_split_custom_set_from_vertices(ns)
# ---- eyes: amber, round pupil, dark limbus
R = float(MK['eyer']); rings = [(0, '#040303'), (.20, '#040303'), (.235, '#4a3012'), (.32, '#bd8a42'), (.45, '#a97834'), (.58, '#6e481c'), (.64, '#1a100a'), (.72, '#2a1c14'), (.95, '#3a281e'), (1.35, '#2a1a14')]; vs, fs, cs = [], [], []; K = 24
for s in (1, -1):
    b0 = len(vs)
    for th, c in rings:
        for j_ in range(K): a = math.tau * j_ / K; dv = V3((math.sin(th) * math.cos(a), -math.cos(th), math.sin(th) * math.sin(a))); dv.rotate(Matrix.Rotation(-.10 * s, 3, 'X') if False else Matrix.Rotation(.20 * s, 3, 'Z')); vs.append(tuple(J('eye', s) + dv * R * (1.015 if th < .65 else .995))); cs.append((*(hexc(c) * (.8 + .4 * ((j_ * 7) % 5) / 5 if .2 < th < .6 else 1) * (1 - .72 * sm(-.05, .75, math.sin(a) * min(1, th / .45)))), 1))
    for i in range(len(rings) - 1): fs += [(b0 + (i + 1) * K + j_, b0 + (i + 1) * K + (j_ + 1) % K, b0 + i * K + (j_ + 1) % K, b0 + i * K + j_) for j_ in range(K)]
eyes = mesh('eyes', vs, fs, cs)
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
for ob, m in ((low, mat('body', *[D + f'/{k}.jpg' for k in ('color', 'orm', 'normal')])), (mane, mat('mane', D + '/hair.png', vcol=True, alpha=True, rough=.9)), (eyes, mat('eyes', vcol=True, rough=.1))): ob.data.materials.clear(); ob.data.materials.append(m)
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
skin = low.copy(); skin.data = low.data.copy(); link(skin); import bmesh; bm = bmesh.new(); bm.from_mesh(skin.data); lay = bm.verts.layers.int['kind']; bmesh.ops.delete(bm, geom=[v for v in bm.verts if v[lay]], context='VERTS'); bm.to_mesh(skin.data); bm.free(); sel(skin, rig); ops.object.parent_set(type='ARMATURE_AUTO'); print('unweighted', sum(1 for v in skin.data.vertices if not v.groups)); names = [g.name for g in skin.vertex_groups] + ['jaw']; ix = {n: i for i, n in enumerate(names)}; SW = np.zeros((len(skin.data.vertices), len(names)))
for v in skin.data.vertices:
    for g in v.groups: SW[v.index, g.group] = g.weight
SW[SW.sum(1) == 0, ix['head']] = 1; SW /= SW.sum(1, keepdims=True); E = np.array([e.vertices[:] for e in skin.data.edges]); deg = np.bincount(E.ravel(), minlength=len(SW))[:, None]
for _ in range(4): N_ = np.zeros_like(SW); np.add.at(N_, E[:, 0], SW[E[:, 1]]); np.add.at(N_, E[:, 1], SW[E[:, 0]]); SW = .5 * SW + .5 * N_ / np.maximum(deg, 1)
sj = np.empty(len(SW), np.float32); skin.data.attributes['jaw'].data.foreach_get('value', sj); face = sj > .002; sj = np.clip(sj, 0, 1)[:, None]
SW = np.where(sj > 0, SW * (1 - sj), SW); SW[:, ix['jaw']] += sj[:, 0]; hd = np.array([v.co.y < -.72 for v in skin.data.vertices]); keep = SW[hd]; j = keep[:, ix['jaw']].copy(); keep[:] = 0; keep[:, ix['head']] = 1 - j; keep[:, ix['jaw']] = j; SW[hd] = keep
kd = kdtree.KDTree(len(SW)); [kd.insert(v.co, v.index) for v in skin.data.vertices]; kd.balance(); pj = np.empty(len(V), np.float32); me.attributes['jaw'].data.foreach_get('value', pj)
def follow(ob, per):
    for n in names: ob.vertex_groups.new(name=n)
    for i in range(len(ob.data.vertices)):
        w = per(i); o = np.argsort(-w)[:4]; s = w[o].sum(); [ob.vertex_groups[names[k]].add([i], float(w[k] / s), 'REPLACE') for k in o if w[k] / s > .003]
    ob.parent = rig; m = ob.modifiers.new('a', 'ARMATURE'); m.object = rig
def one(**k): w = np.zeros(len(names)); [w.__setitem__(ix[n], v) for n, v in k.items()]; return w
def body(i):
    if kind[i] == 1: return one(jaw=float(pj[i]), head=1 - float(pj[i]))
    if kind[i] == 2: h = kd.find(V[i].co); r = np.zeros(len(names)); q = 'L' if V[i].co.x > 0 else 'R'; r[ix['toe' + ('F' if V[i].co.y < .3 else 'H') + q]] = 1; return r
    return SW[kd.find(V[i].co)[1]]
legs = [ix[n] for n in names if n[:5] in ('upper', 'lower') or n[:3] in ('paw', 'toe')]; CW = []
for row, ups, *_, strip in cards:
    r = SW[[i for _, i, _ in kd.find_n(row[0], 6)]].mean(0).copy()
    if strip: r = one(head=1)
    elif row[0].y < 0 and row[0].z > .55: r[ix['chest']] += r[legs].sum(); r[legs] = 0
    CW.append(r)
follow(low, body); follow(mane, lambda i: CW[own[i]]); follow(eyes, lambda i: one(head=1)); bpy.data.objects.remove(skin)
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
    s, c, c2 = math.sin(tau * t), math.cos(tau * t), math.cos(2 * tau * t); loc('spine', (.010 * s, 0, -.030 + .007 * c2)); loc('hips', (.010 * s, 0, -.030 - .007 * c2)); rot('spine', 0, .02 * s, .03 * c); rot('hips', 0, -.035 * s, .06 * c); rot('chest', .02, .025 * s, -.03 * c); rot('neck', .10 + .025 * math.sin(2 * tau * t + .5), 0, -.02 * c); rot('head', -.06 - .025 * math.sin(2 * tau * t + .3)); rot('jaw', .05)
    for q in 'LR': rot('scapF' + q, -.17 * math.sin(tau * (t - ph['F' + q]) + .5))
    tail(t, rot, .16)
def run(t, rot, loc, paw):
    ph = dict(HL=0, HR=.09, FL=.46, FR=.56)
    for k, o in ph.items(): f, u, r, c = track((t - o) % 1, 1.15, .33, .19, 1.1 if k[0] == 'F' else .7); paw(k, f, u, r, c)
    s, c = math.sin(tau * t), math.cos(tau * t); fx = .17; loc('spine', (0, 0, .02 + .045 * s)); loc('hips', (0, 0, .02 - .04 * s)); rot('spine', fx * .8 * c); rot('hips', -fx * 1.3 * c); rot('chest', -fx * c); rot('neck', .16 + .10 * c); rot('head', -.12 - .05 * c); rot('jaw', .16 + .04 * s)
    for q in 'LR': rot('scapF' + q, -.26 * math.sin(tau * (t - ph['F' + q]) + .5))
    [rot(f'tail{i+1}', (.30, .32, .2, .1)[i] + .12 * math.sin(tau * t - i * .7)) for i in range(4)]
def stand(paw): paw('FL', .03); paw('FR', -.03); paw('HL', -.05); paw('HR', .05)
def idle(t, rot, loc, paw):
    b = math.sin(tau * t * 3); stand(paw); loc('spine', (0, 0, -.012 + .0015 * b)); loc('hips', (0, 0, -.012)); rot('spine', .004 * b); rot('chest', -.010 * b); lk = .32 * (sm(.12, .24, t) - sm(.42, .52, t)) - .24 * (sm(.58, .68, t) - sm(.86, .97, t)); rot('neck', .03 + .012 * b, 0, lk * .5); rot('head', -.02 - .01 * b, 0, lk * .6); rot('jaw', .018 + .012 * b); rot('hips')
    for q in 'LR': rot('scapF' + q)
    tail(t, rot, .14, .12); rot('tail4', .22 + .2 * math.sin(tau * t * 2), 0, .4 * math.sin(tau * t * 2 + 1))
def roar(t, rot, loc, paw):
    o = sm(.12, .32, t) - sm(.72, .92, t); g = o * math.sin(tau * t * 9) * .02; dip = sm(.0, .14, t) - sm(.14, .3, t); stand(paw); loc('spine', (0, -.02 * o, -.012 - .012 * o)); loc('hips', (0, 0, -.012)); rot('spine', .02 * o); rot('chest', -.05 * o + .02 * dip + g * .5); rot('neck', .03 + .06 * dip - .10 * o + g); rot('head', -.02 + .10 * dip - .22 * o + g * .7); rot('jaw', .018 + .48 * o + g * 1.5); rot('hips')
    for q in 'LR': rot('scapF' + q, .03 * o)
    tail(t, rot, .10, .14)
acts = [clip('walk', 34, walk), clip('run', 16, run), clip('idle', 150, idle), clip('roar', 84, roar)]
for b in pb: [b.constraints.remove(c) for c in list(b.constraints)]
for a in acts: tr = rig.animation_data.nla_tracks.new(); tr.name = a.name; tr.strips.new(a.name, 0, a); tr.mute = True
ops.object.mode_set(mode='EDIT'); [ar.edit_bones.remove(ar.edit_bones['ik' + k]) for k in LG]; ar.edit_bones['jaw'].use_deform = True; ops.object.mode_set(mode='OBJECT'); ops.wm.save_as_mainfile(filepath=D + '/lion2.blend')
sel(low, mane, eyes, rig); ops.export_scene.gltf(filepath=outf, use_selection=True, export_format='GLB', export_animations=True, export_animation_mode='NLA_TRACKS', export_yup=True, export_skins=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False); print('GLB', os.path.getsize(outf) // 1024, 'KB', {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in (low, mane, eyes)}, 'cards', len(cards))
