# Stages 2-4 for every beast: fuse added parts, bake to one texture set, paint, rig, animate, export.
#   python beast.py id workdir outdir [fresh]     (workdir holds id.blend from beast_prep.py; settings live in beasts.py)
import sys, os; sys.path.insert(0, os.path.dirname(__file__)); from common import *
import bmesh, json, struct, io, time; from scipy.spatial import cKDTree; from PIL import Image, ImageFilter; from beasts import B, PAINT; from beast_gait import Beast, clips, sm; import beast_parts as bp
id_, W, OUT = sys.argv[1:4]; c = B[id_]; H = c['H']; T0 = time.time(); ops = bpy.ops; N = c.get('tex', 1024); cache = f'{W}/{id_}_bake.npz'; say = lambda *a: print(f'[{time.time()-T0:5.1f}s]', *a, flush=True)
def sel(*o): ops.object.select_all(action='DESELECT'); [x.select_set(True) for x in o]; bpy.context.view_layer.objects.active = o[-1]
def co(me, a='co', k=3): v = np.empty(len(me.vertices) * k, np.float32); me.vertices.foreach_get(a, v); return v.reshape(-1, k)
def mesh(n, V, F, uv=None, mat=None):
    me = bpy.data.meshes.new(n); me.from_pydata(np.asarray(V).tolist(), [], [tuple(int(i) for i in f) for f in F]); me.update()
    if uv is not None: u = me.uv_layers.new(name='UVMap'); li = np.empty(len(me.loops), np.int32); me.loops.foreach_get('vertex_index', li); u.data.foreach_set('uv', np.asarray(uv, np.float32)[li].ravel())
    if mat: me.materials.append(mat)
    me.polygons.foreach_set('use_smooth', [True] * len(me.polygons)); o = bpy.data.objects.new(n, me); bpy.context.scene.collection.objects.link(o); return o
def image_mat(n, arr): # arr: h,w,3 floats in sRGB, row 0 at v=0
    m = bpy.data.materials.new(n); m.use_nodes = True; im = bpy.data.images.new(n, arr.shape[1], arr.shape[0]); im.pixels.foreach_set(np.concatenate([arr, np.ones((*arr.shape[:2], 1))], 2).astype(np.float32).ravel()); im.pack(); t = m.node_tree.nodes.new('ShaderNodeTexImage'); t.image = im; m.node_tree.links.new(t.outputs[0], m.node_tree.nodes['Principled BSDF'].inputs['Base Color']); return m
ops.wm.open_mainfile(filepath=f"{W}/{c.get('src', id_)}.blend"); sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.render.threads_mode = 'FIXED'; sc.render.threads = 1; src = bpy.data.objects['src']
if 'fresh' in sys.argv or not os.path.exists(cache):
    # ---- 2a. clean the source: cut stands and strays, weld, straighten, smooth if it is coarse
    bm = bmesh.new(); bm.from_mesh(src.data); ps = np.array([v.co for v in bm.verts]); bm.verts.ensure_lookup_table()
    if 'cut' in c: kill = c['cut'](ps); bmesh.ops.delete(bm, geom=[bm.verts[i] for i in np.nonzero(kill)[0]], context='VERTS')
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-4 * H); bm.to_mesh(src.data); bm.free(); me = src.data
    if c.get('keep'): # drop loose crumbs left by a scan or a cut
        bm = bmesh.new(); bm.from_mesh(me); seen = set(); kill = []
        for v in bm.verts:
            if v in seen: continue
            st, cc = [v], []; seen.add(v)
            while st:
                x = st.pop(); cc.append(x)
                for e in x.link_edges:
                    w = e.other_vert(x)
                    if w not in seen: seen.add(w); st.append(w)
            if len(cc) < c['keep']: kill += cc
        bmesh.ops.delete(bm, geom=kill, context='VERTS'); bm.to_mesh(me); bm.free()
    if 'shape' in c: v = c['shape'](co(me).astype(np.float64)); me.vertices.foreach_set('co', v.astype(np.float32).ravel()); me.update()
    if c.get('ground'): v = co(me); me.vertices.foreach_set('co', (v - [0, 0, c['ground']]).astype(np.float32).ravel())
    me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
    if c.get('sub'): m = src.modifiers.new('s', 'SUBSURF'); m.levels = c['sub']; m.uv_smooth = 'PRESERVE_BOUNDARIES'; sel(src); ops.object.modifier_apply(modifier='s')
    nf = len(src.data.polygons); low = src.copy(); low.data = src.data.copy(); low.name = 'low'; sc.collection.objects.link(low)
    parts = [(o, *t) for o, *t in c['parts'](bp, mesh, image_mat)] if 'parts' in c else []
    # ---- 2b. retopologise to a phone budget
    pt = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o, *_ in parts); want = c.get('tris', 9000) - pt; tr = sum(len(p.vertices) - 2 for p in low.data.polygons)
    if tr > want: m = low.modifiers.new('d', 'DECIMATE'); m.ratio = want / tr; m.use_symmetry = False; sel(low); ops.object.modifier_apply(modifier='d')
    tag = [np.full((len(low.data.vertices), 2), -1, np.int32)]; tag[0][:, 1] = 0; htag = []; objs, hobjs = [low], [src]
    for o, bone, flag in parts: tag.append(np.tile([[bp.bone_id(bone), flag]], (len(o.data.vertices), 1))); h = o.copy(); h.data = o.data.copy(); sc.collection.objects.link(h); hobjs.append(h); objs.append(o)
    P0 = np.concatenate([co(o.data) for o in objs]); TG = np.concatenate(tag); sel(*objs[1:], low); len(objs) > 1 and ops.object.join(); sel(*hobjs[1:], src); len(hobjs) > 1 and ops.object.join(); _, ii = cKDTree(P0).query(co(low.data)); TG = TG[ii]
    m = low.modifiers.new('t', 'TRIANGULATE'); sel(low); ops.object.modifier_apply(modifier='t')
    while low.data.uv_layers: low.data.uv_layers.remove(low.data.uv_layers[0])
    low.data.uv_layers.new(name='UVMap'); sel(low); ops.object.mode_set(mode='EDIT'); ops.mesh.select_all(action='SELECT'); ops.uv.smart_project(angle_limit=math.radians(c.get('uvangle', 72)), island_margin=.003, area_weight=.4); ops.uv.pack_islands(margin=.003, rotate=True) if c.get('repack') else None; ops.object.mode_set(mode='OBJECT'); low.data.polygons.foreach_set('use_smooth', [True] * len(low.data.polygons)); say('low', len(low.data.polygons), 'from', nf)
    # ---- 3a. bake colour, tangent normals, position, object normals and occlusion
    lm = bpy.data.materials.new('bake'); lm.use_nodes = True; tn = lm.node_tree.nodes.new('ShaderNodeTexImage'); lm.node_tree.nodes.active = tn; low.data.materials.clear(); low.data.materials.append(lm); low.data.polygons.foreach_set('material_index', [0] * len(low.data.polygons)); maps = {}
    sc.render.bake.use_selected_to_active = True; sc.render.bake.cage_extrusion = c.get('cage', .012) * H; sc.render.bake.max_ray_distance = c.get('cage', .012) * 3 * H; sc.render.bake.margin = 8; sc.world = sc.world or bpy.data.worlds.new('w')
    def bake(name, typ, spp, setup=None):
        im = bpy.data.images.new(name, N, N, float_buffer=True, alpha=False); im.colorspace_settings.name = 'Non-Color'; tn.image = im; sc.cycles.samples = spp; sel(src, low); undo = []
        if setup:
            for mt in src.data.materials:
                if not mt: continue
                nt = mt.node_tree; o = next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL'); old = o.inputs[0].links[0].from_socket if o.inputs[0].links else None; e = nt.nodes.new('ShaderNodeEmission'); setup(nt, e); nt.links.new(e.outputs[0], o.inputs[0]); undo.append((nt, o, old))
        ops.object.bake(type=typ); [nt.links.new(old, o.inputs[0]) for nt, o, old in undo if old]; a = np.empty(N * N * 4, np.float32); im.pixels.foreach_get(a); maps[name] = a.reshape(N, N, 4)[..., :3]; say(name)
    def col(nt, e):
        b = next((n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'), None); i = b.inputs['Base Color'] if b else None
        if c.get('vcol'): v = nt.nodes.new('ShaderNodeVertexColor'); v.layer_name = 'Col'; nt.links.new(v.outputs[0], e.inputs[0])
        elif i and i.links: # go straight to the author's picture, past any mixing nodes
            n = i.links[0].from_node; sk = i.links[0].from_socket; hop = 0
            while n.type != 'TEX_IMAGE' and hop < 6: ls = [l for x in n.inputs for l in x.links]; ls.sort(key=lambda l: l.from_node.type != 'TEX_IMAGE'); hop += 1; n, sk = (ls[0].from_node, ls[0].from_socket) if ls else (n, sk)
            nt.links.new(sk if n.type == 'TEX_IMAGE' else i.links[0].from_socket, e.inputs[0])
        elif i: e.inputs[0].default_value = i.default_value
    def geo(k): return lambda nt, e: nt.links.new(nt.nodes.new('ShaderNodeNewGeometry').outputs[k], e.inputs[0])
    bake('col', 'EMIT', 1, col); bake('pos', 'EMIT', 1, geo('Position')); bake('nob', 'EMIT', 1, geo('Normal')); bake('nrm', 'NORMAL', 1); sc.world.light_settings.distance = c.get('aod', 10) * (H if 'aod' in c else 1); bake('ao', 'AO', c.get('aospp', 10))
    # ---- lighter copies for distance
    L = []; me = low.data
    for k, t in enumerate((None, c.get('mid', 2600), c.get('far', 800))):
        o = low
        if t:
            o = low.copy(); o.data = me.copy(); sc.collection.objects.link(o); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-3 * H); seen = set(); kill = []
            for v in bm.verts: # crumbs no one sees from afar only block the reduction
                if v in seen: continue
                st, cc = [v], []; seen.add(v)
                while st:
                    x = st.pop(); cc.append(x)
                    for e in x.link_edges:
                        w = e.other_vert(x)
                        if w not in seen: seen.add(w); st.append(w)
                q = np.array([x.co for x in cc]); kill += cc if np.linalg.norm(np.ptp(q, 0)) < (.03, .07)[k - 1] * H else []
            bmesh.ops.delete(bm, geom=kill, context='VERTS'); bm.to_mesh(o.data); bm.free(); m = o.modifiers.new('d', 'DECIMATE'); m.ratio = min(1, t / max(1, len(o.data.polygons))); sel(o); ops.object.modifier_apply(modifier='d')
        d = o.data; f = np.empty(len(d.polygons) * 3, np.int32); d.loops.foreach_get('vertex_index', f); u = np.empty(len(d.loops) * 2, np.float32); d.uv_layers[0].data.foreach_get('uv', u); p = co(d); L.append((p, f.reshape(-1, 3), u.reshape(-1, 2), co(d, 'normal'), TG if not t else TG[cKDTree(P0 if False else co(me)).query(p)[1]]))
    d = {}
    for i, l in enumerate(L):
        for n, a in zip('vfunt', l): d[f'{n}{i}'] = a
    np.savez(cache, **d, **{'m_' + k: v.astype(np.float16) for k, v in maps.items()}); say('baked')
Z = dict(np.load(cache)); L = [[Z[f'{n}{i}'] for n in 'vfunt'] for i in range(3)]; M = {k[2:]: v.astype(np.float32) for k, v in Z.items() if k.startswith('m_')}
# ---- 3b. paint: the author's colours, corrected towards the living animal, with fur or hide in the fine detail
C, rough, bump = PAINT(id_, c, M); s_ = lambda x: np.clip(x, 0, 1); C = s_(C)
def heightnormal(h, amt): gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)); gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)); return np.stack([-gx * amt, -gy * amt, np.zeros_like(h)], 2)
n = M['nrm'] * 2 - 1; empty = np.abs(M['nrm']).sum(2) < .05; n[empty] = (0, 0, 1); n = n * c.get('nrmk', 1) + (0, 0, 1 - c.get('nrmk', 1)) if c.get('nrmk') else n; n[..., 2] = np.maximum(n[..., 2], .25); n = n + heightnormal(bump, 1); n /= np.maximum(1e-6, np.linalg.norm(n, axis=2, keepdims=True)); NM = n * .5 + .5
im8 = lambda a: Image.fromarray((s_(a[::-1]) * 255 + .5).astype(np.uint8)); im_c, im_n = im8(C), im8(NM); say('painted')
# ---- 4a. skeleton from the marks in beasts.py; leg joints are found in the mesh itself
V0 = Z['v0'].astype(np.float64); tg0 = Z['t0']; [l[4].__setitem__((c['flagm'](l[0]), 1), 1) for l in L] if 'flagm' in c else None; body = V0[tg0[:, 0] < 0]; bones = [('root', None, (0, 0, 0), (0, -.1 * H, 0))]; P3 = lambda q: np.array(q if len(q) == 3 else (0, *q), float)
pel, mid, ch = map(P3, c['spine']); nk = [P3(q) for q in c['neck']]; nose = P3(c['nose']); bones += [('hips', 'root', pel, P3(c['tail'][0]) if c.get('tail') else pel + [0, .1 * H, 0]), ('spine', 'root', pel, mid), ('chest', 'spine', mid, nk[0])]
for i in range(len(nk) - 1): bones.append((f'neck{i+1}', f'neck{i}' if i else 'chest', nk[i], nk[i + 1]))
bones.append(('head', f'neck{len(nk)-1}', nk[-1], nose)); tl = [P3(q) for q in c.get('tail', [])]
for i in range(len(tl) - 1): bones.append((f'tail{i+1}', f'tail{i}' if i else 'hips', tl[i], tl[i + 1]))
for n_, par, a, b in c.get('extra', []): bones.append((n_, par, P3(a), P3(b)))
def trace(front, side): # follow the leg down through slices of the mesh
    m = c['F' if front else 'Hn']; a, b, z2, z3 = P3(m[0]), P3(m[1]), m[2], m[3]; q = body[(body[:, 0] * side > .004 * H)]; yb = c.get('split', (pel[1] + ch[1]) / 2); q = q[(q[:, 1] < yb) if front else (q[:, 1] >= yb)]; q = q[q[:, 2] < b[2] + .06 * H]; q = q[np.abs(q[:, 1] - b[1]) < c.get('reach', .45) * H]; z0 = q[:, 2].min(); foot = q[q[:, 2] < z0 + .045 * H]; toe = np.array([np.median(foot[:, 0]), np.percentile(foot[:, 1], 4), z0 + .004 * H]); k = lambda z: z0 + z / b[2] * (b[2] - z0)
    def cen(z, near, r): s = q[np.abs(q[:, 2] - z) < .025 * H]; s = s[np.hypot(s[:, 0] - near[0], s[:, 1] - near[1]) < r]; return np.array([(s[:, 0].min() + s[:, 0].max()) / 2, (s[:, 1].min() + s[:, 1].max()) / 2, z]) if len(s) else np.array([near[0], near[1], z])
    f = cen(k(z3), (foot[:, 0].mean(), foot[:, 1].mean()), .13 * H); p = f
    for z in np.linspace(k(z3), k(z2), 5)[1:]: p = cen(z, p, .11 * H)
    lx = p[0]; return [np.array([c.get('sx', .85) * lx, a[1], a[2]]), np.array([.95 * lx, b[1], b[2]]), p, f, toe]
legs = {}; NM_ = {'F': ('chest', ['upper', 'lower', 'cannon', 'hoof']), 'H': ('hips', ['thigh', 'shin', 'hock', 'hoofh'])}
for fr in () if c['cls'] == 'slither' else ('F', 'H') if 'F' in c or c.get('Fx') else ('H',):
    for s, q in ((1, 'L'), (-1, 'R')):
        PT = [np.array(p, float) * [s, 1, 1] for p in c[fr + 'x']] if fr + 'x' in c else trace(fr == 'F', s); par, nm = NM_[fr]; k = fr + q; legs[k] = [x + q for x in nm]
        for i in range(4): bones.append((nm[i] + q, nm[i - 1] + q if i else par, PT[i], PT[i + 1]))
R = Beast(bones); R.setup(legs, c); say('legs', {k: np.round(R.PT[k][:, 1:], 2).tolist() for k in list(legs)[::2]}, 'dz', round(R.dz, 3))
# ---- 4b. weights grown through the inside of the body, carried to every level of detail
from beast_bind import bind; soft = [b for b in bones if b[0] != 'root' and not b[0].startswith('wing') and b[0] not in c.get('rigid', ())]; f0 = Z['f0']; f0 = f0[(tg0[f0][:, :, 0] < 0).all(1)]; pv, w_ = bind(V0, f0, [(b[2], b[3]) for b in soft], c.get('res', 72), c.get('pow', 4.), c.get('wsm', 3)); SW = np.zeros((len(pv), R.n)); SW[:, [R.ix[b[0]] for b in soft]] = w_
if 'weights' in c: SW = c['weights'](pv, SW, R.ix)
kd = cKDTree(pv); say('weights', len(pv), 'voxels')
def weigh(p, tg):
    d, i = kd.query(p, k=4); w = 1 / np.maximum(d, 1e-5) ** 2; w /= w.sum(1, keepdims=True); S = (SW[i] * w[..., None]).sum(1)
    for b in np.unique(tg[tg[:, 0] >= 0, 0]):
        nme = bp.BONES[b]; m = tg[:, 0] == b
        if callable(getattr(bp, 'W_' + nme, None)): S[m] = getattr(bp, 'W_' + nme)(p[m], R)
        elif nme in R.ix: S[m] = 0; S[m, R.ix[nme]] = 1
    o = np.argsort(-S, 1)[:, :4]; v = np.take_along_axis(S, o, 1); v[v < .02] = 0; return o.astype(np.uint8), (v / v.sum(1, keepdims=True)).astype(np.float32)
# ---- 5. clips, then one GLB for the gate and a compact pack for the game
CL, spd = clips(R, c); lods = []
Y = lambda v: np.stack([v[..., 0], v[..., 2], -v[..., 1]], -1); Yq = lambda q: np.stack([q[..., 0], q[..., 2], -q[..., 1], q[..., 3]], -1)
for p, f, u, nr, tg in L: # split vertices at texture seams
    lv = f.ravel(); key = np.concatenate([lv[:, None].astype(np.float64), np.round(u * 8192)], 1); _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); vi = lv[first]; j, w = weigh(p.astype(np.float64), tg); lods.append(dict(p=Y(p[vi]).astype(np.float32), n=Y(nr[vi]).astype(np.float32), u=np.stack([u[first, 0], 1 - u[first, 1]], 1).astype(np.float32), j=j[vi], w=w[vi], f=inv.reshape(-1, 3).astype(np.uint32), g=tg[vi, 1].astype(np.uint8)))
if c.get('unweld'): # feet fused in the sculpt: drop the few triangles that bridge a front and a hind leg, or a left and a right one
    side = np.array([(1 if n.startswith(('upper', 'lower', 'cannon', 'hoofL', 'hoofR')) else 2 if n.startswith(('thigh', 'shin', 'hock', 'hoofh')) else 0) * 10 + (n[-1] == 'L') for n in R.names]); side[side < 10] = 0
    for l in lods: q = side[l['j'][np.arange(len(l['j'])), l['w'].argmax(1)]][l['f']]; l['f'] = l['f'][~((q.min(1) > 0) & (q.min(1) != q.max(1)))]
hair = c['hair'](bp, V0, Z['n0'].astype(np.float64), R) if 'hair' in c else None
if hair: j, w = weigh(hair['root'].astype(np.float64), np.full((len(hair['p']), 2), -1)); hair = dict(p=Y(hair['p']).astype(np.float32), n=Y(hair['n']).astype(np.float32), u=hair['u'].astype(np.float32), c=hair['c'].astype(np.float32), j=j, w=w, f=hair['f'].astype(np.uint32), g=np.zeros(len(j), np.uint8))
from beast_out import glb, pack; meta = dict(id=id_, h=float(lods[0]['p'][:, 1].max()), **{k: float(v) for k, v in spd.items()}, nose=Y(nose).tolist(), **c.get('meta', {})); S_ = dict(names=R.names, par=R.par, head=Y(R.head)); K = {n: (np.array([Yq(a['q']) for a in F], np.float32), np.array([Y(a['t'][R.ix['root']]) for a in F], np.float32), d) for n, (F, d) in CL.items()}
glb(f'{OUT}/{id_}.glb', lods[0], hair, S_, K, im_c, im_n, meta); pack(f'{OUT}/pack/{id_}.bin', lods, hair, S_, K, im_c, im_n, meta, c.get('ptex', 1024)); say('done', id_, 'tris', [len(l['f']) for l in lods], 'hair', len(hair['f']) if hair else 0, os.path.getsize(f'{OUT}/{id_}.glb') // 1024, 'KB; pack', os.path.getsize(f'{OUT}/pack/{id_}.bin') // 1024, 'KB', meta)
