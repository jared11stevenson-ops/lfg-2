# Stages 3c and 4: mane of hair cards, skeleton, skin weights, walk/run/idle cycles, GLB.   python lion_rig.py dir out.glb
import sys, os; sys.path.insert(0, os.path.dirname(__file__)); from common import *
from mathutils import Matrix, kdtree; from PIL import Image, ImageDraw, ImageFilter; import random
D, outf = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2]); bpy.ops.wm.open_mainfile(filepath=D + '/lion.blend'); sc = bpy.context.scene; ops = bpy.ops; rnd = random.Random(7); G = lambda x, y, z: Vector((x, -z, y)); low = bpy.data.objects['lion']
def sel(*o): ops.object.select_all(action='DESELECT'); [x.select_set(True) for x in o]; bpy.context.view_layer.objects.active = o[-1]
sm = lambda a, b, t: (lambda t: t * t * (3 - 2 * t))(min(1, max(0, (t - a) / (b - a)))); hexc = lambda h: Vector([(int(h[i:i + 2], 16) / 255) ** 2.2 for i in (1, 3, 5)])
# ---- strand sheet: four locks side by side
W = 1024; big = Image.new('RGBA', (W * 2, W * 2), (0, 0, 0, 0)); dr = ImageDraw.Draw(big)
for c in range(4):
    x0 = c * W / 2; cw = W / 2
    for s in sorted((rnd.random() for _ in range(260))):
        r = rnd.gauss(0, .24); r = max(-.42, min(.42, r)); L = rnd.uniform(.55, .985) * (1 - abs(r) * .5); cl = rnd.choice((-.2, 0, .18)) * .8; a, b = rnd.uniform(0, 6), rnd.uniform(.003, .012); g = int(255 * (.42 + .58 * s) * rnd.uniform(.85, 1)); pts = []
        for i in range(25): t = i / 24 * L; pts.append((x0 + cw * (.5 + r + (cl - r) * .32 * t ** 1.8 + math.sin(a + t * 7) * b), t * W * 2))
        for i in range(24): dr.line([pts[i], pts[i + 1]], fill=(g, g, g, 255), width=max(2, int(6.5 * (1 - (i / 24) ** 2.2))))
im = big.resize((W, W), Image.LANCZOS); al = im.getchannel('A'); rgb = im.convert('RGB'); m = np.asarray(im, np.float32); col = np.where(m[..., 3:] > 40, m[..., :3], 0); wgt = (m[..., 3:] > 40).astype(np.float32)
for k in (3, 9, 25): bl = lambda a_: np.asarray(Image.fromarray(a_.astype(np.uint8)).filter(ImageFilter.GaussianBlur(k)), np.float32); ws = bl(wgt[..., 0] * 255)[..., None] / 255; f = bl(col) / np.maximum(ws, .02); fill = (wgt < .5) & (ws > .02); col = np.where(fill, f, col); wgt = np.where(fill, 1, wgt)
Image.fromarray(np.concatenate([np.clip(col, 0, 255), np.asarray(al, np.float32)[..., None]], 2).astype(np.uint8)).save(D + '/hair.png')
# ---- where hair grows, how long, and which way it falls (game axes)
A, HL, O = .42, .45, Vector((0, 1.02, .885)); low.data.calc_loop_triangles(); V = low.data.vertices; T = low.data.loop_triangles; cum = np.cumsum([t.area for t in T])
def sample():
    t = T[int(np.searchsorted(cum, rnd.random() * cum[-1]))]; a, b = rnd.random(), rnd.random(); (a, b) = (1 - a, 1 - b) if a + b > 1 else (a, b); p = V[t.vertices[0]].co * (1 - a - b) + V[t.vertices[1]].co * a + V[t.vertices[2]].co * b; n = (V[t.vertices[0]].normal * (1 - a - b) + V[t.vertices[1]].normal * a + V[t.vertices[2]].normal * b).normalized(); return Vector((p.x, p.z, -p.y)), Vector((n.x, n.z, -n.y))
cards = []
def card(p, n, d, L, w, c, seg=4, grav=.3, bone=None, lift=.0):
    d = d.normalized(); q = p - n * .012; row = [q.copy()]
    for i in range(seg): q = q + d * L / seg; d = (d + Vector((0, -grav, 0)) / seg * 2 + n * lift / seg).normalized(); row.append(q.copy())
    cards.append((row, n, w, c, rnd.randrange(4), rnd.uniform(-.5, .5)))
gold, tan, dark, black = hexc('#c39a62'), hexc('#a0743f'), hexc('#6b472b'), hexc('#3b2a1e'); want = 1500; tries = 0
while len(cards) < want and tries < 400000:
    tries += 1; p, n = sample(); q = p - O; f = (-math.sin(A) * q.y + math.cos(A) * q.z) / HL; v = (math.cos(A) * q.y + math.sin(A) * q.z) / HL; ax = abs(p.x) / HL
    throat = v < -.26 and f < .5 and n.y < .3; crown = f < .31 and v > .17 and ax < .24
    if p.z < .4 or (f > .2 and not throat and not crown) or p.y < .5: continue
    ear = ((f - .02) / .13) ** 2 + ((v - .28) / .14) ** 2 + ((ax - .27) / .11) ** 2
    if ear < 1 or (abs(p.x) > .1 and p.y < .62 and p.z < .7): continue
    dens = sm(.4, .56, p.z) * (.45 + .55 * sm(.1, -.2, n.y - .4)); dens = max(dens, 1 if f > -.12 or throat else 0)
    short = 1 - .6 * sm(.02, .28, f) if v > .1 else 1
    if rnd.random() > dens: continue
    rim = sm(-.25, .12, f); top = max(0, n.y); under = max(0, -n.y); j = Vector([rnd.gauss(0, .09) for _ in range(3)])
    d = n * (.42 + .42 * rim) + Vector((0, -.75 + 1.1 * top, -.55 - .5 * top + .15 * under)) + j
    L = short * (.14 + .13 * (1 - rim) + .08 * sm(.95, .65, p.y)) * rnd.uniform(.8, 1.2); back = sm(-.05, -.75, f); lowr = sm(.92, .66, p.y); c = gold.lerp(tan, rnd.uniform(.1, .8)).lerp(dark, min(1, back * .85 + rnd.uniform(-.1, .2))).lerp(black, min(1, max(0, lowr * .75 * (1 - rim * .6) + back * .25 + rnd.uniform(-.2, .15))))
    card(p, n, d, L, rnd.uniform(.06, .085), c * rnd.uniform(.75, 1.25), grav=.32 + .2 * lowr, lift=.1)
print('cards', len(cards), tries)
for i in range(110): a = rnd.uniform(0, 6.283); n = Vector((math.cos(a), .3 * math.sin(a), math.sin(a) * .9)).normalized(); t = rnd.random(); p = Vector((0, .36, -1.07)).lerp(Vector((0, .24, -1.14)), t) + n * .01; card(p, n, n * .4 + Vector((0, -1, -.45)), rnd.uniform(.1, .16), .055, black * rnd.uniform(.8, 1.5), seg=3, grav=.1)
nT = 60; k = 0
while k < 46:
    p, n = sample(); q = p - O; f = (-math.sin(A) * q.y + math.cos(A) * q.z) / HL; v = (math.cos(A) * q.y + math.sin(A) * q.z) / HL
    if .72 < f < .93 and v < -.27: card(p, n, n * .35 + Vector((0, -.8, -.5)), rnd.uniform(.03, .05), .04, hexc('#f4ead6') * rnd.uniform(1.3, 1.7), seg=2, grav=.1); k += 1
vs, fs, uv, cs, ns = [], [], [], [], []
for row, n, w, c, col, roll in cards:
    b = len(vs); m = len(row) - 1
    for i, q in enumerate(row):
        t = i / m; dd = (row[min(i + 1, m)] - row[max(i - 1, 0)]).normalized(); sd = dd.cross(n).normalized(); up = sd.cross(dd).normalized(); sd = (sd * math.cos(roll) + up * math.sin(roll)); ww = w * (.75 + .5 * math.sin(math.pi * min(1, t * .8 + .15))) * .5; cen = Vector((0, .93, min(.8, q.z))); on = (n * .55 + (q - cen).normalized() * .6 + up * .35).normalized()
        for s in (-1, 1): e = q + sd * s * ww - up * .004; vs.append(G(*e)); uv.append((col / 4 + (.5 + s * .46) / 4, 1 - t * .995)); shade = .62 + .55 * t ** .7; cs.append((*(c * shade), 1)); ns.append(G(*on))
    for i in range(m): a = b + i * 2; fs.append((a, a + 1, a + 3, a + 2))
me = bpy.data.meshes.new('mane'); me.from_pydata(vs, [], fs); u = me.uv_layers.new(name='UVMap'); li = np.empty(len(me.loops), np.int32); me.loops.foreach_get('vertex_index', li); u.data.foreach_set('uv', np.array(uv, np.float32)[li].ravel()); ca = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); ca.data.foreach_set('color', np.array(cs, np.float32).ravel()); me.polygons.foreach_set('use_smooth', [True] * len(fs)); me.normals_split_custom_set_from_vertices([tuple(n) for n in ns]); mane = bpy.data.objects.new('mane', me); sc.collection.objects.link(mane)
# ---- materials
def mat(name, base=None, orm=None, nrm=None, vcol=False, alpha=False, rough=.8):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; p = nt.nodes['Principled BSDF']; L = nt.links; p.inputs['Roughness'].default_value = rough
    def tex(f, cs): t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(f); t.image.colorspace_settings.name = cs; return t
    src = None
    if base: t = tex(base, 'sRGB'); src = t.outputs[0]
    if vcol:
        c = nt.nodes.new('ShaderNodeVertexColor'); c.layer_name = 'Col'
        if src: x = nt.nodes.new('ShaderNodeMix'); x.data_type = 'RGBA'; x.blend_type = 'MULTIPLY'; x.inputs[0].default_value = 1; L.new(src, x.inputs[6]); L.new(c.outputs[0], x.inputs[7]); src = x.outputs[2]
        else: src = c.outputs[0]
    L.new(src, p.inputs['Base Color'])
    if alpha: gt = nt.nodes.new('ShaderNodeMath'); gt.operation = 'GREATER_THAN'; gt.inputs[1].default_value = .38; L.new(t.outputs[1], gt.inputs[0]); L.new(gt.outputs[0], p.inputs['Alpha']); m.use_backface_culling = False
    else: m.use_backface_culling = True
    if orm: s = nt.nodes.new('ShaderNodeSeparateColor'); L.new(tex(orm, 'Non-Color').outputs[0], s.inputs[0]); L.new(s.outputs[1], p.inputs['Roughness']); L.new(s.outputs[2], p.inputs['Metallic'])
    if nrm: n = nt.nodes.new('ShaderNodeNormalMap'); L.new(tex(nrm, 'Non-Color').outputs[0], n.inputs['Color']); L.new(n.outputs[0], p.inputs['Normal'])
    return m
low.data.materials.clear(); low.data.materials.append(mat('body', D + '/color.jpg', D + '/orm.jpg', D + '/normal.jpg')); mane.data.materials.append(mat('mane', D + '/hair.png', vcol=True, alpha=True, rough=.9)); hards = [bpy.data.objects[o] for o in ('H_hard', 'B_hard') if o in bpy.data.objects]; hm = mat('eyes', vcol=True, rough=.12)
for h in hards: h.data.materials.clear(); h.data.materials.append(hm)
for o in ('H', 'B'): bpy.data.objects.remove(bpy.data.objects[o])
# ---- skeleton
ar = bpy.data.armatures.new('rig'); rig = bpy.data.objects.new('rig', ar); sc.collection.objects.link(rig); sel(rig); ops.object.mode_set(mode='EDIT')
def bone(n, a, b, par=None, con=False, deform=True): e = ar.edit_bones.new(n); e.head, e.tail = G(*a), G(*b); e.use_deform = deform; e.roll = 0; e.parent = ar.edit_bones[par] if par else None; e.use_connect = con; return e
bone('root', (0, 0, 0), (0, 0, .2), deform=False); bone('hips', (0, .95, -.45), (0, .95, -.72), 'root'); bone('spine', (0, .95, -.45), (0, .93, -.05), 'root'); bone('chest', (0, .93, -.05), (0, .92, .42), 'spine', True); bone('neck', (0, .92, .5), (0, 1.0, .86), 'chest'); bone('head', (0, 1.0, .86), (0, .85, 1.25), 'neck', True)
Tl = [(0, .955, -.78), (0, .92, -.92), (0, .74, -1.0), (0, .5, -1.05), (0, .24, -1.13)]
for i in range(4): bone(f'tail{i+1}', Tl[i], Tl[i + 1], f'tail{i}' if i else 'hips', i > 0)
LG = {}
for s, q in (('L', 1), ('R', -1)):
    F = [(.115 * q, .9, .47), (.14 * q, .72, .6), (.142 * q, .55, .455), (.142 * q, .17, .525), (.144 * q, .055, .575), (.145 * q, .03, .68)]; H = [(.12 * q, .88, -.6), (.13 * q, .585, -.4), (.132 * q, .3, -.8), (.134 * q, .07, -.725), (.136 * q, .03, -.61)]
    for k, (P, N, par) in {'F' + s: (F, ['scap', 'upper', 'lower', 'paw', 'toe'], 'chest'), 'H' + s: (H, ['upper', 'lower', 'paw', 'toe'], 'hips')}.items():
        for i, n in enumerate(N): bone(n + k, P[i], P[i + 1], N[i - 1] + k if i else par, i > 0)
        i = N.index('paw'); bone('ik' + k, P[i], P[i + 1], None, deform=False); LG[k] = N
ops.object.mode_set(mode='OBJECT'); sel(low, rig); ops.object.parent_set(type='ARMATURE_AUTO'); bad = sum(1 for v in low.data.vertices if not v.groups); print('unweighted', bad)
# hair and claws follow the skin beneath them
kd = kdtree.KDTree(len(V)); [kd.insert(v.co, v.index) for v in V]; kd.balance(); names = [g.name for g in low.vertex_groups]
def follow(ob, per):
    for n in names: ob.vertex_groups.new(name=n)
    for i, v in enumerate(ob.data.vertices):
        r = per(i, v)
        if r is None: ob.vertex_groups['head'].add([i], 1, 'REPLACE'); continue
        for g in low.data.vertices[kd.find(r)[1]].groups: ob.vertex_groups[names[g.group]].add([i], g.weight, 'REPLACE')
    ob.parent = rig; m = ob.modifiers.new('a', 'ARMATURE'); m.object = rig
root_of = []; [root_of.extend([G(*row[0])] * (2 * len(row))) for row, *_ in cards]; follow(mane, lambda i, v: root_of[i])
for h in hards: follow(h, (lambda i, v: None) if h.name[0] == 'H' else (lambda i, v: v.co))
# ---- gaits: paws follow planned tracks, inverse kinematics finds the legs, then everything is baked to plain keys
sel(rig); ops.object.mode_set(mode='POSE'); pb = rig.pose.bones
for b in pb: b.rotation_mode = 'XYZ'
for k in LG: c = pb['lower' + k].constraints.new('IK'); c.target = rig; c.subtarget = 'ik' + k; c.chain_count = 2; c = pb['paw' + k].constraints.new('COPY_ROTATION'); c.target = rig; c.subtarget = 'ik' + k
rest = {k: pb['ik' + k].bone.matrix_local.copy() for k in LG}
def world_rot(b, ang): # turn about the animal's left-right axis through the bone's own head
    r = pb[b].bone.matrix_local.to_3x3(); return (r.inverted() @ Matrix.Rotation(ang, 3, 'X') @ r).to_euler('XYZ')
def gait(name, N, stride, stance, ph, lift, curl, bob, flex, fs):
    act = bpy.data.actions.new(name); rig.animation_data_create(); rig.animation_data.action = act; tau = math.tau
    for fr in range(N + 1):
        sc.frame_set(fr); t = fr / N
        for k, p0 in ph.items():
            u = (t - p0) % 1; hind = k[0] == 'H'
            if stride == 0: y, z, a = 0, .018, 0
            elif u < stance: y = stride * (.5 - u / stance); z = 0; e = max(0, (u / stance - .72) / .28); a = e * e * .75; z = .05 * e * e
            else: w = (u - stance) / (1 - stance); e = w * w * (3 - 2 * w); y = stride * (-.5 + e); z = lift * math.sin(math.pi * w) ** .9 + .05 * (1 - w) ** 3; a = .75 * (1 - w) ** 2 + curl * math.sin(math.pi * min(1, w * 1.25)) - .22 * sm(.6, .95, w) * (1 - sm(.95, 1, w))
            y -= .02 * (1 if hind else 0); b = pb['ik' + k]; M = Matrix.Translation(Vector((0, -y, z))) @ Matrix.Translation(rest[k].translation) @ Matrix.Rotation(a, 4, 'X') @ Matrix.Translation(-rest[k].translation) @ rest[k]; b.matrix = M; b.keyframe_insert('location', frame=fr); b.keyframe_insert('rotation_euler', frame=fr)
        s1, c1 = math.sin(tau * t), math.cos(tau * t); s2 = math.sin(2 * tau * t)
        def key(b, rot=None, loc=None):
            if rot is not None: pb[b].rotation_euler = rot; pb[b].keyframe_insert('rotation_euler', frame=fr)
            if loc is not None: pb[b].location = pb[b].bone.matrix_local.to_3x3().inverted() @ Vector(loc); pb[b].keyframe_insert('location', frame=fr)
        if name == 'idle':
            br = math.sin(tau * t * 2); key('spine', world_rot('spine', .006 * br), (0, 0, .002 * br - .012)); key('hips', None, (0, 0, -.012)); key('chest', world_rot('chest', -.012 * br)); key('neck', world_rot('neck', .02 * br + .05)); e = world_rot('head', .05); e.z += .22 * sm(.2, .35, t) * (1 - sm(.6, .75, t)); key('head', e)
        else:
            yaw = .05 * s1; key('spine', world_rot('spine', flex * c1), (.008 * s1, 0, bob * (math.cos(2 * tau * t) if flex < .1 else s1) - .03)); e = world_rot('hips', -flex * 1.3 * c1); e.z += yaw; key('hips', e, (.008 * s1, 0, bob * (math.cos(2 * tau * t + .6) if flex < .1 else -s1) - .03)); e = world_rot('chest', -flex * 1.2 * c1); key('chest', e); key('neck', world_rot('neck', .06 + .05 * s2 + flex * .8 * c1)); key('head', world_rot('head', -.03 - .04 * s2))
            for s, o in (('L', ph['FL']), ('R', ph['FR'])): key('scapF' + s, world_rot('scapF' + s, -.16 * math.sin(tau * (t - o) + .6) * min(1.6, stride / .8)))
        for i in range(4): e = world_rot(f'tail{i+1}', (.05, .1, .2, .42)[i] if name != 'run' else .28); e.z += (.16 + .05 * i) * math.sin(tau * t - i * .7); key(f'tail{i+1}', e)
    sc.frame_start, sc.frame_end = 0, N; ops.pose.select_all(action='SELECT'); ops.nla.bake(frame_start=0, frame_end=N, step=1, only_selected=True, visual_keying=True, clear_constraints=False, use_current_action=True, bake_types={'POSE'}); act = rig.animation_data.action; act.name = name; act.use_fake_user = True; rig.animation_data.action = None
    for b in pb: b.matrix_basis = Matrix()
    return act
acts = [gait('walk', 34, .74, .62, dict(HL=0, FL=.25, HR=.5, FR=.75), .10, .55, .010, .015, 30), gait('run', 16, 1.25, .34, dict(HL=0, HR=.1, FL=.46, FR=.56), .2, 1.0, .045, .2, 30), gait('idle', 90, 0, .6, dict(HL=0, FL=.25, HR=.5, FR=.75), 0, 0, 0, 0, 30)]
for b in pb: [b.constraints.remove(c) for c in list(b.constraints)]
for a in acts: tr = rig.animation_data.nla_tracks.new(); tr.name = a.name; st = tr.strips.new(a.name, 0, a); tr.mute = True
ops.object.mode_set(mode='EDIT'); [ar.edit_bones.remove(ar.edit_bones['ik' + k]) for k in LG]; ops.object.mode_set(mode='OBJECT'); ops.wm.save_as_mainfile(filepath=D + '/rigged.blend')
sel(low, mane, *hards, rig); ops.export_scene.gltf(filepath=outf, use_selection=True, export_format='GLB', export_animations=True, export_animation_mode='NLA_TRACKS', export_image_format='AUTO', export_yup=True, export_skins=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False); print('GLB', os.path.getsize(outf) // 1024, 'KB', 'mane tris', len(fs) * 2, 'body tris', len(low.data.polygons))
