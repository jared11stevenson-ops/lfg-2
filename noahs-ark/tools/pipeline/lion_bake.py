# Lion, stage 3a: game mesh, UVs and maps.   python lion_bake.py dir
# Needs fused.blend from lion_head.py. One half gets the whole texture; the other half is its mirror image, which doubles the detail.
import sys, os; sys.path.insert(0, os.path.dirname(__file__)); from common import *; from lion_shape import *
import bmesh
D = os.path.abspath(sys.argv[1]); bpy.ops.wm.open_mainfile(filepath=D + '/fused.blend'); sc = bpy.context.scene; ops = bpy.ops; O = bpy.data.objects; N = 2048; sc.render.threads_mode = 'FIXED'; sc.render.threads = 4
def sel(*o): ops.object.select_all(action='DESELECT'); [x.select_set(True) for x in o]; bpy.context.view_layer.objects.active = o[-1]
U = O['U']; [bpy.data.objects.remove(o) for o in list(O) if o.name != 'U']; U.data.normals_split_custom_set([(0, 0, 0)] * len(U.data.loops))
lo = U.copy(); lo.data = U.data.copy(); lo.name = 'low'; sc.collection.objects.link(lo); bm = bmesh.new(); bm.from_mesh(lo.data); bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=(-1, 0, 0), clear_outer=True, dist=1e-5); bm.to_mesh(lo.data); bm.free(); me = lo.data
def arr(me): a = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', a); return a.reshape(-1, 3).astype(float)
P = arr(me); s = unplace(P); face = sm(.02, -.03, hairline(s)) * (P[:, 1] < -.55) * (s[:, 2] > -.24); eyew = sm(.055, .035, np.linalg.norm(s - C0, axis=1)); imp = np.maximum.reduce([.10 + 0 * face, .72 * face, eyew, .75 * ear_w(s), .45 * sm(.12, .07, P[:, 2]), .85 * face * sm(.014, .006, np.abs(s[:, 2] - lip_z(s))), .35 * (P[:, 1] > 1.0)]); g = lo.vertex_groups.new(name='keep'); q = np.round(1 - .94 * imp, 2)
for u in np.unique(q): g.add(np.nonzero(q == u)[0].tolist(), float(u), 'REPLACE')
sel(lo); m = lo.modifiers.new('t', 'TRIANGULATE'); ops.object.modifier_apply(modifier='t'); d = lo.modifiers.new('d', 'DECIMATE'); d.ratio = 12000 / 2 / len(me.polygons); d.vertex_group = 'keep'; d.vertex_group_factor = 1; ops.object.modifier_apply(modifier='d'); lo.vertex_groups.clear(); me = lo.data; bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
for _ in range(6): # a triangle with all three corners on the lip line would show as a black sliver: close it up
    on = {v for e in lip_cut(bm)[0] for v in e.verts}; bad = [f for f in bm.faces if all(v in on for v in f.verts)]
    if not bad: break
    es = {min(f.edges, key=lambda e: e.calc_length()) for f in bad}; used = set(); es = [e for e in es if not (set(e.verts) & used or used.update(e.verts))]; bmesh.ops.collapse(bm, edges=es); bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
print('lip slivers left', len(bad))
for v in {v for e in lip_cut(bm)[0] for v in e.verts}: s_ = unplace(np.array(v.co)[None]); s_[0][2] = lip_z(s_)[0]; v.co = Vector(place(s_)[0]) # one clean edge between the lips, so the painted line runs along it
bm.to_mesh(me); bm.free(); print('low half', len(me.polygons)); me.attributes.new('kind', 'INT', 'POINT'); [me.uv_layers.remove(l) for l in list(me.uv_layers)]
# ---- new UVs for this half; the face gets extra room
nu = me.uv_layers.new(name='UVMap'); me.uv_layers.active = nu; ops.object.mode_set(mode='EDIT'); ops.mesh.select_all(action='SELECT'); ops.uv.smart_project(angle_limit=math.radians(64), island_margin=.002); bm = bmesh.from_edit_mesh(me); uv = bm.loops.layers.uv['UVMap']; kd = bm.verts.layers.int['kind']
for f in bm.faces:
    c = f.calc_center_median(); s = 1.9 if hairline(unplace(np.array(c)))[0] < .02 and c.y < -.6 and c.z > .95 else 1.2 if c.z < .1 else 1.0
    for l in f.loops: l[uv].uv *= s
bmesh.update_edit_mesh(me); ops.uv.select_all(action='SELECT'); ops.uv.pack_islands(rotate=True, scale=True, margin=.002); ops.object.mode_set(mode='OBJECT')
def overlaps(res=4096):
    me.calc_loop_triangles(); Q = np.empty(len(me.loops) * 2, np.float32); me.uv_layers['UVMap'].data.foreach_get('uv', Q); Q = Q.reshape(-1, 2) * res; grid = np.full((res, res), -1, np.int32); bad = set()
    for t in me.loop_triangles:
        a, b, c = Q[list(t.loops)]; x0, y0 = np.floor(np.minimum(np.minimum(a, b), c)).astype(int); x1, y1 = np.ceil(np.maximum(np.maximum(a, b), c)).astype(int); X, Y = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5); e = lambda p, q: (q[0] - p[0]) * (Y - p[1]) - (q[1] - p[1]) * (X - p[0]); A = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(A) < 1e-6: continue
        s = np.sign(A); lim = .07 * math.sqrt(abs(A)); m = (e(a, b) * s > lim) & (e(b, c) * s > lim) & (e(c, a) * s > lim); g = grid[max(y0, 0):y1, max(x0, 0):x1]
        if g.shape != m.shape: bad.add(t.polygon_index); continue
        h = g[m]; bad.update(h[h >= 0].tolist()); (h >= 0).any() and bad.add(t.polygon_index); g[m] = t.polygon_index
    return bad
for k in range(5):
    bad = overlaps(); print('uv overlaps', len(bad))
    if not bad: break
    bm = bmesh.new(); bm.from_mesh(me); uv = bm.loops.layers.uv['UVMap']; bm.faces.ensure_lookup_table()
    for i in bad:
        f = bm.faces[i]; n = f.normal; t = n.orthogonal().normalized(); b = n.cross(t); c = f.calc_center_median(); s = .9 if c.y < -.6 and c.z > .9 else .5
        for l in f.loops: q = l.vert.co - c; l[uv].uv = (2 + (i % 100) + q.dot(t) * s, 2 + i // 100 + q.dot(b) * s)
    bm.to_mesh(me); bm.free(); ops.object.mode_set(mode='EDIT'); ops.mesh.select_all(action='SELECT'); ops.uv.select_all(action='SELECT'); ops.uv.pack_islands(rotate=True, scale=True, margin=.002); ops.object.mode_set(mode='OBJECT')
# ---- mirror; the copy's UVs sit one tile over while baking
sel(lo); m = lo.modifiers.new('m', 'MIRROR'); m.use_clip = True; m.merge_threshold = .0012; m.offset_u = 1.0; ops.object.modifier_apply(modifier='m'); me = lo.data; me.polygons.foreach_set('use_smooth', [True] * len(me.polygons)); me.validate(); print('low total', sum(len(p.vertices) - 2 for p in me.polygons))
for l in list(me.uv_layers): l.active_render = l.name == 'UVMap'
me.uv_layers.active = me.uv_layers['UVMap']; mt = bpy.data.materials.new('b'); mt.use_nodes = True; nt = mt.node_tree; me.materials.clear(); me.materials.append(mt); me.polygons.foreach_set('material_index', [0] * len(me.polygons)); tn = nt.nodes.new('ShaderNodeTexImage'); nt.nodes.active = tn; ou = [n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL'][0]; L = nt.links
def bake(kind, spp, hi=False, **k):
    im = bpy.data.images.new('t', N, N, float_buffer=True, alpha=True); im.colorspace_settings.name = 'Non-Color'; tn.image = im; sc.cycles.samples = spp; sel(*((U, lo) if hi else (lo,))); ops.object.bake(type=kind, use_selected_to_active=hi, cage_extrusion=.006, max_ray_distance=.02, margin=0, **k); a = np.empty(N * N * 4, np.float32); im.pixels.foreach_get(a); return a.reshape(N, N, 4)
for o in (U,): o.data.materials.clear(); o.data.materials.append(clay())
U.hide_render = False; nrm = bake('NORMAL', 1, True, normal_space='TANGENT'); sc.world = bpy.data.worlds.new('w'); U.hide_render = True; ao = bake('AO', 32)
em = nt.nodes.new('ShaderNodeEmission'); ge = nt.nodes.new('ShaderNodeNewGeometry'); ad = nt.nodes.new('ShaderNodeVectorMath'); ad.inputs[1].default_value = (3, 3, 3); L.new(em.outputs[0], ou.inputs[0]); L.new(ad.outputs[0], em.inputs[0]); L.new(ge.outputs['Position'], ad.inputs[0]); pos = bake('EMIT', 1); L.new(ge.outputs['Normal'], ad.inputs[0]); nn = bake('EMIT', 1)
np.savez(D + '/maps.npz', nrm=nrm[..., :3], hit=nrm[..., 3], ao=ao[..., 0], pos=pos[..., :3] - 3, nn=nn[..., :3] - 3, a=pos[..., 0] > .5); print('coverage', (pos[..., 0] > .5).mean())
Q = np.empty(len(me.loops) * 2, np.float32); me.uv_layers['UVMap'].data.foreach_get('uv', Q); Q = Q.reshape(-1, 2); pt = np.empty(len(me.polygons), np.int32); me.polygons.foreach_get('loop_start', pt)
for s in pt: Q[s:s + 3, 0] -= 1 if Q[s:s + 3, 0].mean() > 1 else 0
me.uv_layers['UVMap'].data.foreach_set('uv', Q.ravel()); bpy.data.objects.remove(U); lo.name = 'lion'; ops.wm.save_as_mainfile(filepath=D + '/lion1.blend')
