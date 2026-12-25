# Stage 3a: retopology, UVs, and baking the sculpt's detail to maps.   python lion_bake.py head.bin body.bin outdir
import sys, os; sys.path.insert(0, os.path.dirname(__file__)); from common import *
import bmesh
hb, bb, out = sys.argv[1:4]; sc = reset(); sc.render.threads_mode = 'FIXED'; sc.render.threads = 4; N = 2048
H, hh = load(hb, 'H'); B, bh = load(bb, 'B'); ops = bpy.ops
def sel(*o):
    ops.object.select_all(action='DESELECT'); [x.select_set(True) for x in o]; bpy.context.view_layer.objects.active = o[-1]
# low poly: fuse the two pieces in a voxel grid, then collapse edges, keeping more on the face
low = H.copy(); low.data = H.data.copy(); b2 = B.copy(); b2.data = B.data.copy(); [sc.collection.objects.link(o) for o in (low, b2)]; sel(b2, low); ops.object.join(); low.name = 'lion'
bm = bmesh.new(); bm.from_mesh(low.data); bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0); bm.to_mesh(low.data); bm.free()
r = low.modifiers.new('r', 'REMESH'); r.mode = 'VOXEL'; r.voxel_size = .0042; sel(low); ops.object.modifier_apply(modifier='r')
bm = bmesh.new(); bm.from_mesh(low.data); bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=(-1, 0, 0), clear_outer=True); bm.to_mesh(low.data); bm.free() # work on one half, mirror later
me = low.data; co = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3); g = low.vertex_groups.new(name='keep'); face = np.maximum(np.clip((-co[:, 1] - .98) / .12, 0, 1), .9 * ((co[:, 2] > 1.06) & (-co[:, 1] > .8) & (abs(co[:, 0]) > .07))); paw = np.clip((.13 - co[:, 2]) / .06, 0, 1) * .55; tail = .5 * (co[:, 1] > .84); w = np.maximum(np.maximum(face, paw), tail)
for lv in range(1, 11): g.add(np.where(np.round(w * 10) == lv)[0].tolist(), 1 - lv / 10 * .93, 'REPLACE')
g.add(np.where(np.round(w * 10) == 0)[0].tolist(), 1, 'REPLACE'); d = low.modifiers.new('d', 'DECIMATE'); d.ratio = 4700 / (2 * len(me.polygons)); d.use_symmetry = False; d.vertex_group = 'keep'; d.vertex_group_factor = 1.0; ops.object.modifier_apply(modifier='d'); mm = low.modifiers.new('m', 'MIRROR'); mm.use_clip = True; mm.merge_threshold = .0015; ops.object.modifier_apply(modifier='m'); low.vertex_groups.clear(); low.data.polygons.foreach_set('use_smooth', [True] * len(low.data.polygons)); print('low', len(low.data.polygons), 'faces')
# UVs: seam-free smart islands, face islands twice as large
ops.object.mode_set(mode='EDIT'); ops.mesh.select_all(action='SELECT'); ops.mesh.quads_convert_to_tris(); ops.uv.smart_project(angle_limit=math.radians(62), island_margin=.003); bm = bmesh.from_edit_mesh(low.data); uv = bm.loops.layers.uv.active
for f in bm.faces:
    s = 2.1 if -f.calc_center_median().y > 1.0 else 1.0
    for l in f.loops: l[uv].uv *= s
bmesh.update_edit_mesh(low.data); ops.uv.select_all(action='SELECT'); ops.uv.pack_islands(rotate=True, scale=True, margin=.0022); ops.object.mode_set(mode='OBJECT')
# folded patches can land on top of themselves; find them by rasterising face ids and give each offender its own island
def overlaps(res=4096):
    me = low.data; me.calc_loop_triangles(); U = np.empty(len(me.loops) * 2, np.float32); me.uv_layers.active.data.foreach_get('uv', U); U = U.reshape(-1, 2) * res; grid = np.full((res, res), -1, np.int32); bad = set()
    for t in me.loop_triangles:
        a, b, c = U[list(t.loops)]; x0, y0 = np.floor(np.minimum(np.minimum(a, b), c)).astype(int); x1, y1 = np.ceil(np.maximum(np.maximum(a, b), c)).astype(int); X, Y = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5); e = lambda p, q: (q[0] - p[0]) * (Y - p[1]) - (q[1] - p[1]) * (X - p[0]); A = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(A) < 1e-6: continue
        s = np.sign(A); lim = .35 * math.sqrt(abs(A)) * .2; m = (e(a, b) * s > lim) & (e(b, c) * s > lim) & (e(c, a) * s > lim); g = grid[max(y0, 0):y1, max(x0, 0):x1]
        if g.shape != m.shape: bad.add(t.polygon_index); continue
        h = g[m]; bad.update(h[h >= 0].tolist()); (h >= 0).any() and bad.add(t.polygon_index); g[m] = t.polygon_index
    return bad
for k in range(5):
    bad = overlaps(); print('uv overlaps', len(bad))
    if not bad: break
    bm = bmesh.new(); bm.from_mesh(low.data); uv = bm.loops.layers.uv.active; bm.faces.ensure_lookup_table()
    for i in bad: # flatten the triangle on its own, at the texture density of its neighbours, far from everything else
        f = bm.faces[i]; n = f.normal; t = n.orthogonal().normalized(); b = n.cross(t); c = f.calc_center_median(); s = 1.1 if -c.y > 1 else .5
        for l in f.loops: q = l.vert.co - c; l[uv].uv = (2 + (i % 100) + q.dot(t) * s, 2 + i // 100 + q.dot(b) * s)
    bm.to_mesh(low.data); bm.free(); ops.object.mode_set(mode='EDIT'); ops.mesh.select_all(action='SELECT'); ops.uv.select_all(action='SELECT'); ops.uv.pack_islands(rotate=True, scale=True, margin=.0022); ops.object.mode_set(mode='OBJECT')
# bakes
m = bpy.data.materials.new('body'); m.use_nodes = True; nt = m.node_tree; low.data.materials.clear(); low.data.materials.append(m); tn = nt.nodes.new('ShaderNodeTexImage'); nt.nodes.active = tn
def bake(kind, name, samples, sela, **k):
    im = bpy.data.images.new(name, N, N, float_buffer=True, alpha=True); im.colorspace_settings.name = 'Non-Color'; tn.image = im; sc.cycles.samples = samples; sel(*((H, B, low) if sela else (low,))); ops.object.bake(type=kind, use_selected_to_active=sela, cage_extrusion=.02, max_ray_distance=.05, margin=0, **k); a = np.empty(N * N * 4, np.float32); im.pixels.foreach_get(a); return a.reshape(N, N, 4)
for o in (H, B): o.data.materials.append(clay())
hh and setattr(hh, 'hide_render', True); bh and setattr(bh, 'hide_render', True)
nrm = bake('NORMAL', 'n', 1, True, normal_space='TANGENT'); sc.world = bpy.data.worlds.new('w'); ao = bake('AO', 'ao', 24, True)
em = nt.nodes.new('ShaderNodeEmission'); ge = nt.nodes.new('ShaderNodeNewGeometry'); ou = [n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL'][0]; nt.links.new(em.outputs[0], ou.inputs[0]); ad = nt.nodes.new('ShaderNodeVectorMath'); ad.operation = 'ADD'; ad.inputs[1].default_value = (3, 3, 3)
nt.links.new(ge.outputs['Position'], ad.inputs[0]); nt.links.new(ad.outputs[0], em.inputs[0]); pos = bake('EMIT', 'p', 1, False); nt.links.new(ge.outputs['Normal'], ad.inputs[0]); nn = bake('EMIT', 'g', 1, False)
np.savez(out + '/maps.npz', nrm=nrm[..., :3], ao=ao[..., 0], pos=pos[..., :3] - 3, nn=nn[..., :3] - 3, a=pos[..., 0] > .5); em.id_data.nodes.remove(em); ops.wm.save_as_mainfile(filepath=out + '/lion.blend')
