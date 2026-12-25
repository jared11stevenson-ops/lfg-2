# Lion, stage 3a: game mesh, UVs and maps.   python lion_bake.py dir
# One half gets the whole texture; the other half is its mirror image, which doubles the detail.
import sys, os; sys.path.insert(0, os.path.dirname(__file__)); from common import *
import bmesh
D = os.path.abspath(sys.argv[1]); bpy.ops.wm.open_mainfile(filepath=D + '/lion0.blend'); sc = bpy.context.scene; ops = bpy.ops; O = bpy.data.objects; N = 2048; sc.render.threads_mode = 'FIXED'; sc.render.threads = 4
def sel(*o): ops.object.select_all(action='DESELECT'); [x.select_set(True) for x in o]; bpy.context.view_layer.objects.active = o[-1]
def pieces(ob): k = len(ob.data.vertices); a = np.empty(k, np.int32); ob.data.attributes['piece'].data.foreach_get('value', a); c = np.empty(k * 3, np.float32); ob.data.vertices.foreach_get('co', c); return a, c.reshape(-1, 3)
B, HD = O['body'], O['hard']; pc, co = pieces(B); big = np.bincount(pc).argmax()
W = [] # whiskers and brows: remember each one's line, then drop its tube
for j in np.unique(pc):
    if j == big: continue
    q = co[pc == j]; c = q.mean(0); u = np.linalg.svd(q - c)[2][0]; t = (q - c) @ u; e = [q[t <= np.quantile(t, .12)].mean(0), q[np.abs(t - np.median(t)) <= np.quantile(np.abs(t - np.median(t)), .25)].mean(0), q[t >= np.quantile(t, .88)].mean(0)]; root = np.array([0, -.80, 1.0]); W.append(e if np.linalg.norm(e[0] - root) < np.linalg.norm(e[2] - root) else e[::-1])
np.save(D + '/whiskers.npy', np.array(W)); print('whiskers', len(W))
def part(src, name, keep, tris, imp=None):
    ob = src.copy(); ob.data = src.data.copy(); ob.name = name; sc.collection.objects.link(ob); bm = bmesh.new(); bm.from_mesh(ob.data); lay = bm.verts.layers.int['piece']; bmesh.ops.delete(bm, geom=[v for v in bm.verts if not keep(v, v[lay])], context='VERTS'); bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=(-1, 0, 0), clear_outer=True, dist=1e-5); bm.to_mesh(ob.data); bm.free(); ob.data.normals_split_custom_set([(0, 0, 0)] * len(ob.data.loops)); me = ob.data; g = ob.vertex_groups.new(name='keep')
    for v in me.vertices: g.add([v.index], 1 - .93 * (imp(v.co) if imp else 0), 'REPLACE')
    sel(ob); m = ob.modifiers.new('t', 'TRIANGULATE'); ops.object.modifier_apply(modifier='t'); d = ob.modifiers.new('d', 'DECIMATE'); d.ratio = tris / 2 / len(me.polygons); d.vertex_group = 'keep'; d.vertex_group_factor = 1; ops.object.modifier_apply(modifier='d'); ob.vertex_groups.clear(); print(name, len(ob.data.polygons) * 2); return ob
c1 = lambda t: min(1, max(0, t)); imp = lambda c: max(c1((-c.y - .60) / .10) * (1 if c.z > .9 else 0), .85 * (c.z > 1.12 and c.y < -.5 and abs(c.x) > .06), .5 * c1((.12 - c.z) / .05), .35 * (c.y > 1.0), .16); hp, hc = pieces(HD); low_of = {j: (hc[hp == j].min(0), hc[hp == j].max(0), (hp == j).sum()) for j in np.unique(hp)}
lo = part(B, 'low', lambda v, j: j == big, 14200, imp); ha = part(HD, 'teeth', lambda v, j: low_of[j][0][2] > .5, 2000); # claws stay sheathed, as a walking lion's do
for ob, k in ((lo, 0), (ha, 1)): a = ob.data.attributes.new('kind', 'INT', 'POINT'); a.data.foreach_set('value', [k] * len(ob.data.vertices))
sel(ha, lo); ops.object.join(); me = lo.data; src_uv = me.uv_layers.active.name; [me.uv_layers.remove(l) for l in list(me.uv_layers) if l.name != src_uv]; me.uv_layers[0].name = 'src'; img = [n.image for n in B.data.materials[0].node_tree.nodes if n.type == 'TEX_IMAGE' and n.image.name.startswith('Image_0')][0]
# ---- new UVs for this half; the face gets extra room
nu = me.uv_layers.new(name='UVMap'); me.uv_layers.active = nu; ops.object.mode_set(mode='EDIT'); ops.mesh.select_all(action='SELECT'); ops.uv.smart_project(angle_limit=math.radians(64), island_margin=.002); bm = bmesh.from_edit_mesh(me); uv = bm.loops.layers.uv['UVMap']; kd = bm.verts.layers.int['kind']
for f in bm.faces:
    c = f.calc_center_median(); s = .8 if f.verts[0][kd] == 1 else 1.9 if c.y < -.60 and c.z > .9 else 1.2 if c.z < .1 else 1.0
    for l in f.loops: l[uv].uv *= s
bmesh.update_edit_mesh(me); ops.uv.select_all(action='SELECT'); ops.uv.pack_islands(rotate=True, scale=True, margin=.002); ops.object.mode_set(mode='OBJECT')
def overlaps(res=4096):
    me.calc_loop_triangles(); U = np.empty(len(me.loops) * 2, np.float32); me.uv_layers['UVMap'].data.foreach_get('uv', U); U = U.reshape(-1, 2) * res; grid = np.full((res, res), -1, np.int32); bad = set()
    for t in me.loop_triangles:
        a, b, c = U[list(t.loops)]; x0, y0 = np.floor(np.minimum(np.minimum(a, b), c)).astype(int); x1, y1 = np.ceil(np.maximum(np.maximum(a, b), c)).astype(int); X, Y = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5); e = lambda p, q: (q[0] - p[0]) * (Y - p[1]) - (q[1] - p[1]) * (X - p[0]); A = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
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
    im = bpy.data.images.new('t', N, N, float_buffer=True, alpha=True); im.colorspace_settings.name = 'Non-Color'; tn.image = im; sc.cycles.samples = spp; sel(*((B, HD, lo) if hi else (lo,))); ops.object.bake(type=kind, use_selected_to_active=hi, cage_extrusion=.006, max_ray_distance=.02, margin=0, **k); a = np.empty(N * N * 4, np.float32); im.pixels.foreach_get(a); return a.reshape(N, N, 4)
for o in (B, HD): o.data.materials.clear(); o.data.materials.append(clay())
O['eyesrc'].hide_render = True; nrm = bake('NORMAL', 1, True, normal_space='TANGENT'); sc.world = bpy.data.worlds.new('w'); B.hide_render = HD.hide_render = True; ao = bake('AO', 32)
em = nt.nodes.new('ShaderNodeEmission'); ge = nt.nodes.new('ShaderNodeNewGeometry'); ad = nt.nodes.new('ShaderNodeVectorMath'); ad.inputs[1].default_value = (3, 3, 3); L.new(em.outputs[0], ou.inputs[0]); L.new(ad.outputs[0], em.inputs[0]); L.new(ge.outputs['Position'], ad.inputs[0]); pos = bake('EMIT', 1); L.new(ge.outputs['Normal'], ad.inputs[0]); nn = bake('EMIT', 1)
st = nt.nodes.new('ShaderNodeTexImage'); st.image = img; um = nt.nodes.new('ShaderNodeUVMap'); um.uv_map = 'src'; L.new(um.outputs[0], st.inputs[0]); L.new(st.outputs[0], em.inputs[0]); col = bake('EMIT', 1)
at = nt.nodes.new('ShaderNodeAttribute'); at.attribute_name = 'kind'; L.new(at.outputs['Fac'], em.inputs[0]); kind = bake('EMIT', 1); at.attribute_name = 'jaw'; jaw = bake('EMIT', 1)
np.savez(D + '/maps.npz', nrm=nrm[..., :3], hit=nrm[..., 3], ao=ao[..., 0], pos=pos[..., :3] - 3, nn=nn[..., :3] - 3, a=pos[..., 0] > .5, col=col[..., :3], kind=kind[..., 0], jaw=jaw[..., 0]); print('coverage', (pos[..., 0] > .5).mean())
U = np.empty(len(me.loops) * 2, np.float32); me.uv_layers['UVMap'].data.foreach_get('uv', U); U = U.reshape(-1, 2); pt = np.empty(len(me.polygons), np.int32); me.polygons.foreach_get('loop_start', pt)
for s in pt: U[s:s + 3, 0] -= 1 if U[s:s + 3, 0].mean() > 1 else 0
me.uv_layers['UVMap'].data.foreach_set('uv', U.ravel()); me.uv_layers.remove(me.uv_layers['src']); [bpy.data.objects.remove(o) for o in (B, HD, O['eyesrc'])]; lo.name = 'lion'; ops.wm.save_as_mainfile(filepath=D + '/lion1.blend')
