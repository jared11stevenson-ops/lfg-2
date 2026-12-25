# Noah, stages 3c and 4: hair, eyes, skeleton, weights, clips, GLB.   python noah_rig.py dir hair.png out.glb
import sys, os; sys.path.insert(0, os.path.dirname(__file__)); from common import *
from mathutils import Matrix, kdtree; from mathutils.bvhtree import BVHTree; import random
D, hairpng, outf = map(os.path.abspath, sys.argv[1:4]); import json; PS = json.loads(os.environ.get('PERSON', '{}')); WD = os.path.abspath(PS.get('dir', None) or D); WOMAN = PS.get('woman', 0); bpy.ops.wm.open_mainfile(filepath=D + '/noah1.blend'); sc = bpy.context.scene; ops = bpy.ops; rnd = random.Random(5); O = bpy.data.objects; link = sc.collection.objects.link
def sel(*o): ops.object.select_all(action='DESELECT'); [x.select_set(True) for x in o]; bpy.context.view_layer.objects.active = o[-1]
sm = lambda a, b, t: (lambda t: t * t * (3 - 2 * t))(min(1, max(0, (t - a) / (b - a)))); hexc = lambda h: Vector([(int(h[i:i + 2], 16) / 255) ** 2.2 for i in (1, 3, 5)]); V3 = Vector
skin, src = O['skin'], O['rigsrc']; cl = [O[n] for n in ('tunic_lo', 'mantle_lo', 'sash_lo', 'sandal_lo')]; 
if PS.get('bare'): bpy.data.objects.remove(cl.pop(1)) # works in his tunic alone
def reface(me): # one sculpt, many faces
    n = len(me.vertices); p = np.empty(n * 3, np.float32); me.vertices.foreach_get('co', p); p = p.reshape(-1, 3); q = np.empty(n * 3, np.float32); me.vertices.foreach_get('normal', q); q = q.reshape(-1, 3); ball = lambda c, r: np.exp(-(((p - np.array(c)) / np.array(r)) ** 2).sum(1)); two = lambda c, r: ball(c, r) + ball((-c[0], c[1], c[2]), r); f = PS.get('face', {}); g = lambda k: f.get(k, 0); a = g('old')
    d = g('nose') * .0040 * ball((0, -.166, 1.540), (.014, .02, .016)) + g('jaw') * .0050 * two((.058, -.06, 1.488), (.02, .04, .022)) + g('cheek') * .0035 * two((.05, -.115, 1.532), (.018, .03, .016)) + g('brow') * .0028 * two((.03, -.143, 1.594), (.022, .015, .008)) + g('chin') * .0050 * ball((0, -.15, 1.472), (.02, .02, .013)) + g('lips') * .0016 * ball((0, -.16, 1.501), (.02, .02, .009)) + g('neck') * .006 * ball((0, -.02, 1.42), (.08, .08, .03)) - a * .0030 * two((.055, -.115, 1.522), (.017, .03, .018)) + a * .0016 * two((.034, -.13, 1.557), (.014, .02, .005)); me.vertices.foreach_set('co', (p + q * d[:, None]).astype(np.float32).ravel()); me.update()
reface(skin.data); reface(src.data); sel(*cl[1:], cl[0]); ops.object.join(); cloth = cl[0]; cloth.name = 'cloth'
def tree(*obs): vs, fs = [], []; [(fs.extend([tuple(i + len(vs) for i in p.vertices) for p in o.data.polygons]), vs.extend([v.co.copy() for v in o.data.vertices])) for o in obs]; return BVHTree.FromPolygons(vs, fs)
solid = tree(src, cloth) if False else tree(src); garment = tree(cloth) if not WOMAN else BVHTree.FromPolygons([(0, 0, -9), (1, 0, -9), (0, 1, -9)], [(0, 1, 2)])
# ---- hair
src.data.calc_loop_triangles(); V = src.data.vertices; T = [t for t in src.data.loop_triangles if V[t.vertices[0]].co.z > 1.44]; cum = np.cumsum([t.area for t in T]); cards = []
def sample():
    t = T[int(np.searchsorted(cum, rnd.random() * cum[-1]))]; a, b = rnd.random(), rnd.random(); (a, b) = (1 - a, 1 - b) if a + b > 1 else (a, b); i, j, k = t.vertices; return V[i].co * (1 - a - b) + V[j].co * a + V[k].co * b, (V[i].normal * (1 - a - b) + V[j].normal * a + V[k].normal * b).normalized()
def grow(p, n, d, L, w, c, seg, grav, gap=.007, roll=.35, part=0, hug=0):
    d = d.normalized(); q = p - n * .003; row = [q.copy()]; ups = [n]; rest_ = 0
    for i in range(seg):
        d = (d + V3((0, 0, -grav)) / seg).normalized(); q = q + d * L / seg; up = n
        for tr, g in ((solid, gap), (garment, gap + .004)): # slide over skin and cloth instead of through them
            h = tr.find_nearest(q)
            if h[0]:
                if hug and tr is solid and h[1].dot(q - h[0]) > gap and (q.z > 1.50 or i < seg * .6): q = h[0] + (q - h[0]).normalized() * gap; up = h[1]; continue # lie on the skull
                o = (q - h[0]).dot(h[1]) if tr is solid else ((q - h[0]).length if (q - h[0]).dot(h[0] - V3((0, -.01, h[0].z))) > 0 else -(q - h[0]).length); nn = h[1] if tr is solid else (h[0] - V3((0, -.01, h[0].z - .02))).normalized()
                if o < g and (q - h[0]).length < .07: q = h[0] + nn * g * (1 + .7 * i / seg * rnd.random()); up = nn; rest_ += tr is garment
        d = (q - row[-1]).normalized(); row.append(q.copy()); ups.append(up)
        if hug and rest_ >= 2: break # the lock ends where it settles on the shoulders
    cards.append((row, ups, w, c, rnd.randrange(4), rnd.uniform(-roll, roll), part))
# strand sheet: finer than an animal's, four locks with loose tips
from PIL import Image, ImageDraw; W = 1024; big = Image.new('RGBA', (W * 2, W * 2)); dr = ImageDraw.Draw(big)
for c in range(4):
    for s_ in sorted(rnd.random() for _ in range(150)):
        r = max(-.44, min(.44, rnd.gauss(0, .23))); L = rnd.uniform(.6, .985) * (1 - abs(r) * .45); cl_ = rnd.choice((-.12, 0, .1)); a_, b_ = rnd.uniform(0, 6), rnd.uniform(.004, .02); g = int(255 * (.62 + .38 * s_) * rnd.uniform(.85, 1)); q = [(c * W / 2 + W / 2 * (.5 + r * (1 - .25 * (i / 24)) + (cl_ - r) * .3 * (i / 24 * L) ** 2 + math.sin(a_ + i / 24 * L * 6) * b_), i / 24 * L * W * 2) for i in range(25)]
        for i in range(24): dr.line([q[i], q[i + 1]], fill=(g, g, g, 255), width=max(2, int(5.5 * (1 - (i / 24) ** 2.2))))
im = np.asarray(big.resize((W, W), Image.LANCZOS)).astype(np.float32).copy(); al = im[..., 3:] / 255; im[..., :3] = np.where(al > .05, im[..., :3] / np.maximum(al, .05), 205); Image.fromarray(np.clip(im, 0, 255).astype(np.uint8)).save(WD + '/hair.png'); hairpng = WD + '/hair.png'
HC = PS.get('hair', ['#aaa399', '#efeae0']); BL, HL = PS.get('beardL', 1), PS.get('hairL', 1); grey = lambda: hexc(HC[0]).lerp(hexc(HC[1]), rnd.random() ** .6); cnt = dict(b=0, s=0, m=0, e=0, h=0); want = {**dict(b=300, s=150, m=80, e=90, h=370), **PS.get('want', {})}
for _ in range(400000):
    if all(cnt[k] >= want[k] for k in cnt): break
    p, n = sample(); x, y, z = p; ax = abs(x); sg = 1 if x > 0 else -1; j = V3([rnd.gauss(0, .1) for _ in range(3)])
    if y < -.055 and 1.452 < z < 1.492 and n.y < .5 and ax < .06 and cnt['b'] < want['b']: cnt['b'] += 1; c = 1 - ax / .06; grow(p, n, n * .55 + V3((0, -.15, -.9)) + j, BL * (.09 + .13 * c ** .8) * rnd.uniform(.75, 1.15), rnd.uniform(.02, .032), grey(), 5, .5, gap=.012 + .03 * rnd.random() * c, part=1)
    elif ax > .04 and -.105 < y < -.02 and 1.465 < z < 1.60 and (z < 1.545 - .5 * max(0, -.075 - y) or y > -.06 and ax > .066) and not (ax > .076 and y > -.045 and z > 1.52) and cnt['s'] < want['s']: cnt['s'] += 1; grow(p, n, n * .4 + V3((0, -.25, -1)) + j, (.4 + .6 * BL) * rnd.uniform(.05, .09) * (.45 + .55 * sm(1.6, 1.5, z)), rnd.uniform(.016, .026), grey(), 4, .4, gap=.004 + .008 * rnd.random(), part=1)
    elif y < -.135 and ax < .03 and 1.508 < z < 1.523 and n.z < .6 and cnt['m'] < want['m']: cnt['m'] += 1; grow(p, n, n * .35 + V3((sg * (.35 + ax * 22), 0, -.75)) + j * .7, rnd.uniform(.03, .055), .012, grey(), 4, .7, gap=.004, part=1)
    elif y < -.115 and .013 < ax < .054 and abs(z + .0065 * WOMAN - (1.5935 + .10 * (ax - .013) - 2.2 * max(0, ax - .036) ** 1.5)) < .0035 and cnt['e'] < want['e']: cnt['e'] += 1; grow(p, n, n * .32 + V3((sg, .1, (.28 if WOMAN else .5) - ax * 16)) + j * .6, rnd.uniform(.011, .019) * (.62 if WOMAN else 1), .0045 * (.6 if WOMAN else 1), grey(), 2, .3, gap=.0015, roll=.2, part=1)
    elif WOMAN: # parted in the middle and swept back under the veil
        if y < -.055 and z > 1.6400 - .55 * max(0, ax - .036) and ax > .003 and cnt['h'] < want['h']: cnt['h'] += 1; t = V3((sg * 1., .30, -.35)); t = t - n * t.dot(n); grow(p, n, t.normalized() + j * .35, rnd.uniform(.05, .085), rnd.uniform(.016, .026), grey(), 5, .6, gap=.003 + .004 * rnd.random(), part=1, hug=1)
    elif (z > (1.6455 if rnd.random() < .5 else 1.65) - .25 * max(0, ax - .035) or (y > -.058 and z > 1.6) or (y > -.012 and z > 1.50)) and not (ax > .074 and -.07 < y < .012 and z < 1.605) and cnt['h'] < want['h']:
        cnt['h'] += 1; top = sm(1.62, 1.68, z); fr = sm(-.03, -.09, y); t = V3((sg * (.25 + .5 * fr) * min(1, .25 + ax / .02), .75, -.9 + .8 * top)); t = t - n * t.dot(n); lay = rnd.random(); grow(p, n, t.normalized() + j * .5, max(.07, HL * max(.12, (z - 1.43) * 1.15 + .06)) * rnd.uniform(.85, 1.1), rnd.uniform(.022, .034), grey(), 9, 1.7, gap=.004 + .012 * lay, part=2, hug=1)
print('cards', cnt); vs, fs, uv, cs, ns, pt = [], [], [], [], [], []
for row, ups, w, c, col, roll, part in cards:
    b = len(vs); m = len(row) - 1
    for i, q in enumerate(row):
        t = i / m; dd = (row[min(i + 1, m)] - row[max(i - 1, 0)]).normalized(); sd = dd.cross(ups[i]); sd = sd.normalized() if sd.length > 1e-4 else V3((1, 0, 0)); up = sd.cross(dd).normalized(); up = up if up.dot(ups[i]) > 0 else -up; sd = sd * math.cos(roll) + up * math.sin(roll); ww = w * (.8 + .4 * math.sin(math.pi * min(1, t * .8 + .15))) * .5; on = (up * .5 + (q - V3((0, -.03, max(1.42, min(q.z, 1.57))))).normalized() * .8).normalized()
        for s in (-1, 1): vs.append(tuple(q + sd * s * ww - up * .002)); uv.append((col / 4 + (.5 + s * .46) / 4, 1 - t * .995)); cs.append((*(c * (.68 + .42 * t ** .7)), 1)); ns.append(tuple(on)); pt.append((part, row[0].z))
    for i in range(m): a = b + i * 2; fs.append((a, a + 1, a + 3, a + 2))
def mesh(n, vs, fs, cs): me = bpy.data.meshes.new(n); me.from_pydata(vs, [], fs); ca = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); ca.data.foreach_set('color', np.array(cs, np.float32).ravel()); me.polygons.foreach_set('use_smooth', [True] * len(fs)); ob = bpy.data.objects.new(n, me); link(ob); return ob
hair = mesh('hair', vs, fs, cs); me = hair.data; u = me.uv_layers.new(name='UVMap'); li = np.empty(len(me.loops), np.int32); me.loops.foreach_get('vertex_index', li); u.data.foreach_set('uv', np.array(uv, np.float32)[li].ravel()); me.normals_split_custom_set_from_vertices(ns)
# ---- eyes: rings of colour from pupil to white
E = np.load(D + '/eye.npz'); C, R = V3(E['c']), float(E['r']) * .985; rings = [(0, '#050404'), (.13, '#050404'), (.16, '#2b170b'), (.24, PS.get('iris', '#5a3519')), (.36, '#4a2a14'), (.41, '#1c100a'), (.46, '#a3968a'), (.7, '#b9ab9c'), (1.1, '#a88a7c'), (1.6, '#8a5f52')]; vs, fs, cs = [], [], []; K = 24
for s in (1, -1):
    b0 = len(vs)
    for th, c in rings:
        for j_ in range(K): a = math.tau * j_ / K; r = R * (1.02 if th < .4 else 1); dv = V3((math.sin(th) * math.cos(a), -math.cos(th), math.sin(th) * math.sin(a))); dv.rotate(Matrix.Rotation(-.05 * s, 3, 'Z')); vs.append(tuple(V3((C.x * s, C.y, C.z)) + dv * r)); cs.append((*(hexc(c) * (.8 + .4 * ((j_ * 7) % 5) / 5 if .15 < th < .4 else 1) * (.62 if math.sin(a) > .3 and th > .3 else 1)), 1))
    for i in range(len(rings) - 1): fs += [(b0 + (i + 1) * K + j_, b0 + (i + 1) * K + (j_ + 1) % K, b0 + i * K + (j_ + 1) % K, b0 + i * K + j_) for j_ in range(K)]
eyes = mesh('eyes', vs, fs, cs)
# ---- materials
def mat(name, base=None, orm=None, nrm=None, vcol=False, alpha=False, rough=.8, two=False):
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
    m.use_backface_culling = not (alpha or two)
    if orm: s = nt.nodes.new('ShaderNodeSeparateColor'); L.new(tex(orm, 'Non-Color').outputs[0], s.inputs[0]); L.new(s.outputs[1], p.inputs['Roughness']); L.new(s.outputs[2], p.inputs['Metallic'])
    if nrm: n = nt.nodes.new('ShaderNodeNormalMap'); L.new(tex(nrm, 'Non-Color').outputs[0], n.inputs['Color']); L.new(n.outputs[0], p.inputs['Normal'])
    return m
for ob, m in ((skin, mat('skin', *[WD + f'/skin_{k}.jpg' for k in ('color', 'orm', 'normal')])), (cloth, mat('cloth', *[WD + f'/cloth_{k}.jpg' for k in ('color', 'orm', 'normal')], two=True)), (hair, mat('hair', hairpng, vcol=True, alpha=True, rough=.9)), (eyes, mat('eyes', vcol=True, rough=.12))): ob.data.materials.clear(); ob.data.materials.append(m)
# ---- skeleton
ar = bpy.data.armatures.new('rig'); rig = bpy.data.objects.new('rig', ar); link(rig); sel(rig); ops.object.mode_set(mode='EDIT')
def bone(n, a, b, par=None, con=False, deform=True): e = ar.edit_bones.new(n); e.head, e.tail = a, b; e.use_deform = deform; e.roll = 0; e.parent = ar.edit_bones[par] if par else None; e.use_connect = con
bone('root', (0, 0, 0), (0, -.2, 0), deform=False); bone('hips', (0, 0, .92), (0, -.005, 1.03), 'root'); bone('spine', (0, -.005, 1.03), (0, -.01, 1.19), 'hips', True); bone('chest', (0, -.01, 1.19), (0, .005, 1.38), 'spine', True); bone('neck', (0, .005, 1.38), (0, -.03, 1.49), 'chest', True); bone('head', (0, -.03, 1.49), (0, -.04, 1.68), 'neck', True); B = {}
for s, q in (('L', 1), ('R', -1)):
    A = [(.03 * q, -.01, 1.36), (.165 * q, .012, 1.335), (.287 * q, .01, 1.092), (.372 * q, -.09, .895), (.415 * q, -.115, .77)]; G = [(.095 * q, .0, .9), (.142 * q, .004, .49), (.168 * q, .055, .085), (.192 * q, -.045, .022), (.205 * q, -.1, .02)]
    for i, n in enumerate(('clav', 'arm', 'fore', 'hand')): bone(n + s, A[i], A[i + 1], ('clav', 'arm', 'fore')[i - 1] + s if i else 'chest', i > 0)
    for i, n in enumerate(('thigh', 'shin', 'foot', 'toe')): bone(n + s, G[i], G[i + 1], ('thigh', 'shin', 'foot')[i - 1] + s if i else 'hips', i > 0)
    bone('ik' + s, G[2], G[3], None, deform=False); B[s] = G
ops.object.mode_set(mode='OBJECT'); src.hide_set(False); sel(src, rig); ops.object.parent_set(type='ARMATURE_AUTO'); print('unweighted', sum(1 for v in src.data.vertices if not v.groups)); names = [g.name for g in src.vertex_groups]; WT = [{names[g.group]: g.weight for g in v.groups if g.weight > .01} for v in src.data.vertices]
kd = kdtree.KDTree(len(V)); [kd.insert(v.co, v.index) for v in src.data.vertices]; kd.balance()
def near(p, k=4): r = {}; [[r.__setitem__(b, r.get(b, 0) + w / (d + .004)) for b, w in WT[i].items()] for _, i, d in kd.find_n(p, k)]; return r
def follow(ob, per, relax=0):
    for n in names: ob.vertex_groups.new(name=n)
    A = np.zeros((len(ob.data.vertices), len(names)), np.float64); ix = {n: k for k, n in enumerate(names)}
    for i, v in enumerate(ob.data.vertices):
        for b, x in per(i, v.co).items(): A[i, ix[b]] = x
    A /= A.sum(1, keepdims=True); E = np.array([e.vertices[:] for e in ob.data.edges]); deg = np.bincount(E.ravel(), minlength=len(A))[:, None]
    for _ in range(relax): N_ = np.zeros_like(A); np.add.at(N_, E[:, 0], A[E[:, 1]]); np.add.at(N_, E[:, 1], A[E[:, 0]]); A = .4 * A + .6 * N_ / np.maximum(deg, 1)
    for i in range(len(A)):
        w = [(names[k], A[i, k]) for k in np.argsort(-A[i])[:4] if A[i, k] > 0]; s = sum(x for _, x in w) or 1; [ob.vertex_groups[b].add([i], x / s, 'REPLACE') for b, x in w]
    ob.parent = rig; m = ob.modifiers.new('a', 'ARMATURE'); m.object = rig
kind = [0] * len(cloth.data.vertices); cloth.data.attributes['kind'].data.foreach_get('value', kind)
def wcloth(i, p):
    if kind[i] == 3: return near(p, 3)
    if WOMAN and kind[i] == 1: h = sm(1.40, 1.50, p.z); return {'head': h, 'neck': (1 - h) * sm(1.33, 1.42, p.z), 'chest': (1 - h) * (1 - sm(1.33, 1.42, p.z)) + 1e-4}
    r = near(p, 26); ta = sm(.17, .30, abs(p.x)) if p.z > .84 and kind[i] == 0 else 0; ra = {} # sleeve: ease from the body's weights into the arm's
    if ta > 0:
        q = 'L' if p.x > 0 else 'R'; ra = {b: w for b, w in r.items() if b[:4] in ('fore', 'hand') or b[:3] == 'arm'} or {'arm' + q: 1}; h = sum(ra.pop('hand' + k, 0) for k in 'LR'); ra['fore' + q] = ra.get('fore' + q, 0) + h; S_ = sum(ra.values()); ra = {b: w / S_ * ta for b, w in ra.items()}
        if ta >= 1: return ra
    r = {b: w for b, w in r.items() if b[:4] not in ('fore', 'hand') and b[:4] not in ('thig', 'shin')} or {'hips': 1}; T_ = sum(r.values()); r = {b: w / T_ for b, w in r.items()}; t = sm(1.0, .70, p.z) * (.62 if kind[i] == 1 and p.y > 0 else .94); L_ = sm(-.11, .11, p.x); u = (.5 + .35 * sm(-.05, .1, p.y)) * sm(.55, .32, p.z)
    if t > 0: r = {b: w * (1 - t) for b, w in r.items()}; [r.__setitem__(b, r.get(b, 0) + w) for b, w in (('thighL', t * L_ * (1 - u)), ('thighR', t * (1 - L_) * (1 - u)), ('shinL', t * L_ * u), ('shinR', t * (1 - L_) * u))]
    if ta > 0: r = {b: w * (1 - ta) for b, w in r.items()}; [r.__setitem__(b, r.get(b, 0) + w) for b, w in ra.items()]
    return r
follow(skin, lambda i, p: near(p, 2)); follow(cloth, wcloth, 7); follow(eyes, lambda i, p: {'head': 1}); follow(hair, lambda i, p: {'head': 1} if pt[i][0] == 1 and p.z > 1.44 else {'head': sm(1.30, 1.50, p.z) + .02, 'chest': 1 - sm(1.30, 1.50, p.z)})
bpy.data.objects.remove(src)
# limbs slim down where cloth hides them, so they never push through a cuff or hem
for v in skin.data.vertices:
    c = v.co; q = 1 if c.x > 0 else -1
    for a_, b_, f in ((V3((.287 * q, .01, 1.092)), V3((.372 * q, -.09, .895)), .5 * sm(.985, 1.04, c.z) if abs(c.x) > .25 else 0), (V3((.142 * q, .014, .49)), V3((.168 * q, .055, .085)), .42 * sm(.265, .33, c.z) if .2 < c.z < .6 else 0)):
        if f: d = (b_ - a_).normalized(); on = a_ + d * (c - a_).dot(d); v.co = on + (c - on) * (1 - f)
# ---- clips
sel(rig); ops.object.mode_set(mode='POSE'); pb = rig.pose.bones; rest = {s: pb['ik' + s].bone.matrix_local.copy() for s in B}; tau = math.tau
for b in pb: b.rotation_mode = 'QUATERNION'
for s in B: c = pb['shin' + s].constraints.new('IK'); c.target = rig; c.subtarget = 'ik' + s; c.chain_count = 2; c = pb['foot' + s].constraints.new('COPY_ROTATION'); c.target = rig; c.subtarget = 'ik' + s
def clip(name, N, body):
    act = bpy.data.actions.new(name); rig.animation_data_create(); rig.animation_data.action = act; prev = {}
    for fr in range(N + 1):
        sc.frame_set(fr); t = fr / N
        def rot(b, x=0, y=0, z=0): # turns about the body's own left-right, front-back and up axes
            r = pb[b].bone.matrix_local.to_3x3(); q = (r.inverted() @ (Matrix.Rotation(z, 3, 'Z') @ Matrix.Rotation(y, 3, 'Y') @ Matrix.Rotation(x, 3, 'X')) @ r).to_quaternion(); q = -q if b in prev and prev[b].dot(q) < 0 else q; prev[b] = q; pb[b].rotation_quaternion = q; pb[b].keyframe_insert('rotation_quaternion', frame=fr)
        def loc(b, v): v = (v[0], v[1], v[2] + .018); pb[b].location = pb[b].bone.matrix_local.to_3x3().inverted() @ V3(v); pb[b].keyframe_insert('location', frame=fr)
        def foot(s, fwd=0, up=0, a=0, inw=.055, turn=0): q = 1 if s == 'L' else -1; G = [V3(g) for g in B[s]]; piv = G[3] if a > 0 else V3((G[2].x, .095, 0)); M = Matrix.Translation(V3((-inw * q, -fwd, up + .018))) @ Matrix.Translation(piv) @ Matrix.Rotation(turn * q, 4, 'Z') @ Matrix.Rotation(a, 4, 'X') @ Matrix.Translation(-piv) @ rest[s]; pb['ik' + s].matrix = M; rot('toe' + s, -max(0, a)); pb['ik' + s].keyframe_insert('location', frame=fr); pb['ik' + s].keyframe_insert('rotation_quaternion', frame=fr)
        body(t, rot, loc, foot)
    sc.frame_start, sc.frame_end = 0, N; ops.pose.select_all(action='SELECT'); ops.nla.bake(frame_start=0, frame_end=N, step=1, only_selected=True, visual_keying=True, clear_constraints=False, use_current_action=True, bake_types={'POSE'}); act = rig.animation_data.action; act.name = name; act.use_fake_user = True; rig.animation_data.action = None
    for b in pb: b.matrix_basis = Matrix()
    return act
def stepf(u, stride, stance, lift):
    if u < stance: k = u / stance; return stride * (.5 - k), 0, (-.30 * (1 - sm(0, .16, k)) + .62 * sm(.62, 1, k) ** 1.4)
    k = (u - stance) / (1 - stance); return stride * (-.5 + sm(0, 1, k)), lift * math.sin(math.pi * k), .62 * (1 - sm(0, .55, k)) - .30 * sm(.6, 1, k)
def walk(t, rot, loc, foot):
    for s, o in (('L', 0), ('R', .5)): f, u, a = stepf((t + o) % 1, .60, .62, .07); foot(s, f, u, a)
    c = math.cos(tau * t); s1 = math.sin(tau * t); loc('hips', (.014 * math.sin(tau * t - .3), 0, -.034 - .013 * math.cos(2 * tau * t))); rot('hips', .02, .02 * s1, -.09 * c); rot('spine', .03, 0, .05 * c); rot('chest', .03, -.02 * s1, .10 * c); rot('neck', .05, 0, -.03 * c); rot('head', -.08 + .015 * math.cos(2 * tau * t), 0, -.03 * c)
    for s, q, k in (('L', 1, -c), ('R', -1, c)): rot('clav' + s); rot('arm' + s, -.05 - .36 * k, .19 * q); rot('fore' + s, -.22 - .20 * max(0, k)); rot('hand' + s, -.05)
def idle(t, rot, loc, foot):
    b = math.sin(tau * t * 2); foot('L', .03, turn=.08); foot('R', -.02, turn=.12); loc('hips', (.012 * math.sin(tau * t), 0, -.012 + .002 * b)); rot('hips', 0, .012 * math.sin(tau * t)); rot('spine', .03 + .006 * b); rot('chest', .03 - .014 * b); rot('neck', .06); lk = .30 * (sm(.15, .3, t) - sm(.45, .55, t)) - .22 * (sm(.6, .7, t) - sm(.85, .97, t)); rot('head', -.06 + .02 * b, 0, lk)
    for s, q in (('L', 1), ('R', -1)): rot('clav' + s, 0, -.015 * b * q); rot('arm' + s, -.06, (.17 - .01 * b) * q); rot('fore' + s, -.30 + .02 * b); rot('hand' + s, -.1)
def work(t, rot, loc, foot):
    up = sm(0, .5, t) - sm(.55, .68, t) + 0; hit = math.exp(-((t - .70) / .05) ** 2); foot('L', .16, turn=.1); foot('R', -.12, turn=.25); loc('hips', (0, -.02 * (1 - up), -.05 - .015 * (1 - up))); rot('hips', .06); rot('spine', .10 - .06 * up + .03 * hit); rot('chest', .10 - .10 * up + .04 * hit, 0, .22 * up - .12); rot('neck', .08); rot('head', .10 - .05 * up, 0, -.15 * up + .08)
    rot('clavR', 0, .12 * up); rot('armR', -.70 - .72 * up, -.05); rot('foreR', -.95 - .95 * up + .45 * hit); rot('handR', .15 - .35 * up + .2 * hit); rot('clavL'); rot('armL', -.62, .22); rot('foreL', -.75); rot('handL', -.1)
def run(t, rot, loc, foot): # a man running in a long robe: short stance, high heel, elbows bent
    for s, o in (('L', 0), ('R', .5)): f, u, a = stepf((t + o) % 1, .72, .40, .17); foot(s, f + .02, u + (.02 if u > 0 else 0), a * 1.1)
    c = math.cos(tau * t); s1 = math.sin(tau * t); loc('hips', (.008 * s1, 0, -.050 - .022 * math.cos(2 * tau * t + .5))); rot('hips', .10, .02 * s1, -.12 * c); rot('spine', .07, 0, .08 * c); rot('chest', .06, -.02 * s1, .14 * c); rot('neck', -.02, 0, -.05 * c); rot('head', -.10, 0, -.05 * c)
    for s, q, k in (('L', 1, -c), ('R', -1, c)): rot('clav' + s); rot('arm' + s, -.05 - .62 * k, .16 * q); rot('fore' + s, -1.15 - .25 * k); rot('hand' + s, -.05)
acts = [clip('run', 20, run), clip('walk', 32, walk), clip('idle', 120, idle), clip('work', 36, work)]
for b in pb: [b.constraints.remove(c) for c in list(b.constraints)]
for a in acts: tr = rig.animation_data.nla_tracks.new(); tr.name = a.name; tr.strips.new(a.name, 0, a); tr.mute = True
ops.object.mode_set(mode='EDIT'); [ar.edit_bones.remove(ar.edit_bones['ik' + s]) for s in B]; ops.object.mode_set(mode='OBJECT'); ops.wm.save_as_mainfile(filepath=WD + '/noah2.blend')
sel(skin, cloth, hair, eyes, rig); ops.export_scene.gltf(filepath=outf, use_selection=True, export_format='GLB', export_animations=True, export_animation_mode='NLA_TRACKS', export_yup=True, export_skins=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False); print('GLB', os.path.getsize(outf) // 1024, 'KB', {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in (skin, cloth, hair, eyes)})
