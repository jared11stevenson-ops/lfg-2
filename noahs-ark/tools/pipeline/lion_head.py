# Lion, stage 1b: a public-domain statue's head and mane (National Library lion, Vienna; scan by noe-3d.at, CC0) is squared up and fused onto the body.
#   python lion_head.py canon.npz dir      (dir holds lion0.blend from lion_build.py; canon.npz from lion_canon.py)
import sys, os; sys.path.insert(0, os.path.dirname(__file__)); from common import *; from lion_shape import *
import bmesh; from mathutils import Matrix; cf, D = map(os.path.abspath, sys.argv[1:3]); bpy.ops.wm.open_mainfile(filepath=D + '/lion0.blend'); sc = bpy.context.scene; ops = bpy.ops; O = bpy.data.objects; link = sc.collection.objects.link
def sel(*o): ops.object.select_all(action='DESELECT'); [x.select_set(True) for x in o]; bpy.context.view_layer.objects.active = o[-1]
def mod(ob, kind, **k): sel(ob); m = ob.modifiers.new('m', kind); [setattr(m, a, v) for a, v in k.items()]; ops.object.modifier_apply(modifier='m')
def capped(ob):
    bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0); bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4]); bm.to_mesh(ob.data); bm.free()
Z = np.load(cf); P, F = Z['P'], Z['F']; low = np.clip(-.08 - P[:, 2], 0, None); low = low * low / (low + .12); front = sm(.13, .20, P[:, 1]); P[:, 1] += low * .95 * front; P[:, 0] *= 1 + .10 * sm(-.1, -.4, P[:, 2]) # the hanging mane swings back towards the chest
me = bpy.data.meshes.new('H'); me.from_pydata(place(P).tolist(), [], F.tolist()); H = bpy.data.objects.new('H', me); link(H); bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0004)
for co, no in (((0, 0, 0), (-1, 0, 0)), ((0, 0, .76), (0, .25, -1)), ((0, -.36, 1.2), (0, 1, .15))): bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=co, plane_no=no, clear_outer=True)
seen = set(); best = [] # keep the main piece only
for v in bm.verts:
    if v in seen: continue
    st, c = [v], []; seen.add(v)
    while st:
        q = st.pop(); c.append(q)
        for e in q.link_edges:
            w = e.other_vert(q)
            if w not in seen: seen.add(w); st.append(w)
    best = c if len(c) > len(best) else best
best = set(best); bmesh.ops.delete(bm, geom=[v for v in bm.verts if v not in best], context='VERTS'); ec = Vector(place(C0)[0])
for rad in (.075, .055, .042): bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if ((e.verts[0].co + e.verts[1].co) / 2 - ec).length < rad and e.calc_length() > .0022], cuts=1, use_grid_fill=True); bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
near = [v for v in bm.verts if (v.co - ec).length < .06]
for _ in range(6): bmesh.ops.smooth_vert(bm, verts=near, factor=.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
bm.to_mesh(me); bm.free(); a = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', a); me.vertices.foreach_set('co', place(eye_fit(unplace(a.reshape(-1, 3).astype(float)))).astype(np.float32).ravel()); me.update(); mod(H, 'MIRROR', use_clip=True, merge_threshold=.0008); capped(H)
B = O['body']; pc = np.empty(len(B.data.vertices), np.int32); B.data.attributes['piece'].data.foreach_get('value', pc); big = np.bincount(pc).argmax(); bm = bmesh.new(); bm.from_mesh(B.data); lay = bm.verts.layers.int['piece']; bmesh.ops.delete(bm, geom=[v for v in bm.verts if v[lay] != big], context='VERTS'); bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, -.50, 1), plane_no=(0, -1, 0), clear_outer=True); bm.to_mesh(B.data); bm.free(); capped(B)
parts = [H, B]
for c, r, a in (((0, -.40, 1.02), (.235, .22, .30), -20), ((0, -.17, 1.0), (.215, .30, .225), 12), ((0, -.33, .77), (.175, .15, .22), -12), ((0, -.40, 1.24), (.185, .24, .20), 28), ((0, -.27, 1.13), (.195, .27, .215), 32), ((0, -.52, 1.40), (.145, .15, .075), 8), ((0, -.50, .94), (.15, .17, .20), -14)): # the mass of the mane over neck, withers and chest
    ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=32); s = bpy.context.object; s.matrix_world = Matrix.Translation(c) @ Matrix.Rotation(math.radians(a), 4, 'X') @ Matrix.Diagonal((*r, 1)); ops.object.transform_apply(location=True, rotation=True, scale=True); parts.append(s)
cp = []
for p in parts: q = p.copy(); q.data = p.data.copy(); link(q); cp.append(q)
sel(*cp[1:], cp[0]); ops.object.join(); U = cp[0]; U.name = 'U'; mod(U, 'REMESH', mode='VOXEL', voxel_size=.0038); me = U.data; n = len(me.vertices); co = np.empty(n * 3, np.float32); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
E = np.empty(len(me.edges) * 2, np.int32); me.edges.foreach_get('vertices', E); E = E.reshape(-1, 2); from scipy.sparse import coo_matrix; A = coo_matrix((np.ones(2 * len(E)), (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), shape=(n, n)).tocsr(); dg = np.asarray(A.sum(1)).ravel()[:, None]
x, y, z = co.T; w = sm(-.60, -.48, y) * sm(.06, -.06, y) * sm(.55, .66, z) # melt the joins of the mane mass
S_ = unplace(co); w = np.maximum(w, sm(-.20, -.27, S_[:, 2]) * sm(.55, .66, z) * sm(.06, -.06, y) * sm(.10, .17, S_[:, 1])); w = w[:, None] * .5; q = co.astype(np.float64)
for _ in range(90): q += w * (A @ q / dg - q)
me.vertices.foreach_set('co', q.astype(np.float32).ravel()); me.update(); me.polygons.foreach_set('use_smooth', [True] * len(me.polygons)); H.data.polygons.foreach_set('use_smooth', [True] * len(H.data.polygons))
for o in list(O):
    if o.name not in ('U', 'H', 'body'): bpy.data.objects.remove(o)
for o in (H, B): o.hide_render = True
for o in (U, H, B): o.data.materials.clear(); o.data.materials.append(clay((.5, .42, .34)))
print('union', n, 'H', len(H.data.vertices)); ops.wm.save_as_mainfile(filepath=D + '/fused.blend')
if len(sys.argv) > 3:
    from PIL import Image; light(sc); sc.render.threads_mode = 'FIXED'; sc.render.threads = 4; im = Image.new('RGB', (1700, 1160))
    for i, (t, a, e, f, s, xy) in enumerate((((0, .15, .74), 90, 3, 18, (900, 560), (0, 0)), ((0, 0, .74), 38, 6, 17, (800, 560), (900, 0)), ((0, -.8, 1.14), 0, 0, 6, (560, 600), (0, 560)), ((0, -.75, 1.14), 38, 3, 6, (560, 600), (570, 560)), ((0, -.7, 1.14), 90, 0, 6, (560, 600), (1140, 560)))): shot(sc, f'{D}/f{i}.png', t, a, e, dist=8, fov=f, size=s, spp=6); im.paste(Image.open(f'{D}/f{i}.png').convert('RGB'), xy)
    im.save(D + '/f.jpg', quality=92)
