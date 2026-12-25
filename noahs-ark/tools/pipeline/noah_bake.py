# Noah, stage 3a: game mesh, UVs and bakes for skin and for cloth.   python noah_bake.py dir
import sys, os; sys.path.insert(0, os.path.dirname(__file__)); from common import *
import bmesh; D = os.path.abspath(sys.argv[1]); bpy.ops.wm.open_mainfile(filepath=D + '/noah0.blend'); sc = bpy.context.scene; ops = bpy.ops; O = bpy.data.objects; link = sc.collection.objects.link; N = 2048
def sel(*o): ops.object.select_all(action='DESELECT'); [x.select_set(True) for x in o]; bpy.context.view_layer.objects.active = o[-1]
def edit(f): ops.object.mode_set(mode='EDIT'); ops.mesh.select_all(action='SELECT'); f(); ops.object.mode_set(mode='OBJECT')
# skin: only what clothing leaves in view; the untouched body stays as the source of skin weights
rigsrc = O['skin'].copy(); rigsrc.data = O['skin'].data.copy(); rigsrc.name = 'rigsrc'; link(rigsrc); low = O['skin']; low.hide_render = False
bm = bmesh.new(); bm.from_mesh(low.data); vis = lambda c: c.z > 1.30 and abs(c.x) < .13 or abs(c.x) > .27 and c.z < 1.12 or c.z < .45; bmesh.ops.delete(bm, geom=[f for f in bm.faces if not vis(f.calc_center_median())], context='FACES'); bm.to_mesh(low.data); bm.free()
g = low.vertex_groups.new(name='k')
for v in low.data.vertices: c = v.co; w = 0 if c.z > 1.45 and c.y < -.05 else (.45 if c.z > 1.45 else (.5 if abs(c.x) > .33 else 1)); g.add([v.index], max(.02, w), 'REPLACE')
low.data.calc_loop_triangles(); d = low.modifiers.new('d', 'DECIMATE'); d.ratio = min(1, 8200 / len(low.data.loop_triangles)); d.vertex_group = 'k'; d.vertex_group_factor = 1; sel(low); ops.object.modifier_apply(modifier='d'); low.vertex_groups.clear()
def scale_uv(ob, fac):
    bm = bmesh.new(); bm.from_mesh(ob.data); uv = bm.loops.layers.uv.active; seen = set()
    for f in bm.faces: # whole islands only, so nothing tears
        if f in seen: continue
        st, isl = [f], []; seen.add(f)
        while st:
            x = st.pop(); isl.append(x)
            for l in x.loops:
                r = l.link_loop_radial_next
                if r is not l and r.face not in seen and (r[uv].uv - l.link_loop_next[uv].uv).length < 1e-5 and (r.link_loop_next[uv].uv - l[uv].uv).length < 1e-5: seen.add(r.face); st.append(r.face)
        A = sum(x.calc_area() for x in isl); U = 0
        for x in isl: q = [l[uv].uv for l in x.loops]; U += abs(sum(q[i].x * q[(i + 1) % len(q)].y - q[(i + 1) % len(q)].x * q[i].y for i in range(len(q)))) / 2
        c = sum((x.calc_center_median() for x in isl), Vector()) / len(isl); s = fac(c) * math.sqrt(A / max(U, 1e-9))
        for x in isl:
            for l in x.loops: l[uv].uv *= s
    bm.to_mesh(ob.data); bm.free()
def pack(ob, m=.003): edit(lambda: (ops.uv.select_all(action='SELECT'), ops.uv.pack_islands(rotate=True, scale=True, margin=m)))
scale_uv(low, lambda c: 1.9 if c.z > 1.45 else (1.0 if abs(c.x) > .3 else .7)); pack(low); low.data.polygons.foreach_set('use_smooth', [True] * len(low.data.polygons)); print('skin tris', len(low.data.polygons))
# cloth: collapse the draped sheets, fold a hem back at each edge, smart UVs
cl = []
for n, t in (('tunic_hi', 5200), ('mantle_hi', 4200), ('sash', 0), ('sandal', 0)):
    h = O[n]; c = h.copy(); c.data = h.data.copy(); c.name = n.replace('_hi', '') + '_lo'; link(c); c.hide_render = False
    if t: c.data.calc_loop_triangles(); d = c.modifiers.new('d', 'DECIMATE'); d.ratio = t / len(c.data.loop_triangles); sel(c); ops.object.modifier_apply(modifier='d')
    [c.data.uv_layers.remove(u) for u in list(c.data.uv_layers)]; u = c.data.uv_layers.new(name='UVMap'); a = c.data.attributes.new('kind', 'INT', 'POINT'); a.data.foreach_set('value', [len(cl)] * len(c.data.vertices)); sel(c); edit(lambda: ops.uv.smart_project(angle_limit=math.radians(70), island_margin=.004)); c.data.polygons.foreach_set('use_smooth', [True] * len(c.data.polygons)); cl.append(c)
sel(*cl[1:], cl[0]); edits = [len(c.data.polygons) for c in cl]
U = bpy.data.objects
for c in cl: scale_uv(c, lambda q: 1)
sel(*cl); ops.object.mode_set(mode='EDIT'); ops.mesh.select_all(action='SELECT'); ops.uv.select_all(action='SELECT'); ops.uv.pack_islands(rotate=True, scale=True, margin=.0025); ops.object.mode_set(mode='OBJECT'); print('cloth tris', edits)
# bakes
def img(n): im = bpy.data.images.new(n, N, N, float_buffer=True, alpha=True); im.colorspace_settings.name = 'Non-Color'; return im
def mat(): m = bpy.data.materials.new('bk'); m.use_nodes = True; nt = m.node_tree; t = nt.nodes.new('ShaderNodeTexImage'); nt.nodes.active = t; return m, nt, t
def arr(im): a = np.empty(N * N * 4, np.float32); im.pixels.foreach_get(a); return a.reshape(N, N, 4)
sc.world = bpy.data.worlds.new('w'); lows = [low] + cl; hid = {'skin': 'skin_hi', 'tunic_lo': 'tunic_hi', 'mantle_lo': 'mantle_hi'}
for tag, obs in (('skin', [low]), ('cloth', cl)):
    m, nt, t = mat(); [(o.data.materials.clear(), o.data.materials.append(m)) for o in obs]; im = {k: img(tag + k) for k in ('n', 'ao', 'p', 'g', 'k')}
    sc.cycles.samples = 1; t.image = im['n']
    for i, o in enumerate(obs):
        if o.name in hid: h = O[hid[o.name]]; h.hide_render = False; sel(h, o); ops.object.bake(type='NORMAL', normal_space='TANGENT', use_selected_to_active=True, cage_extrusion=.012, max_ray_distance=.03, margin=0, use_clear=i == 0)
    for h in hid.values(): O[h].hide_render = True
    O['sash'].hide_render = O['sandal'].hide_render = O['rigsrc'].hide_render = True
    sc.cycles.samples = 20; t.image = im['ao']; sel(*obs); ops.object.bake(type='AO', margin=0); sc.cycles.samples = 1
    em = nt.nodes.new('ShaderNodeEmission'); ge = nt.nodes.new('ShaderNodeNewGeometry'); at = nt.nodes.new('ShaderNodeAttribute'); at.attribute_name = 'kind'; ou = [n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL'][0]; nt.links.new(em.outputs[0], ou.inputs[0]); ad = nt.nodes.new('ShaderNodeVectorMath'); ad.inputs[1].default_value = (3, 3, 3); nt.links.new(ad.outputs[0], em.inputs[0])
    for k, s in (('p', ge.outputs['Position']), ('g', ge.outputs['Normal']), ('k', at.outputs['Fac'])): nt.links.new(s, ad.inputs[0]); t.image = im[k]; sel(*obs); ops.object.bake(type='EMIT', margin=0)
    A = {k: arr(v) for k, v in im.items()}; np.savez(D + f'/{tag}.npz', nrm=A['n'][..., :3], ao=A['ao'][..., 0], pos=A['p'][..., :3] - 3, nn=A['g'][..., :3] - 3, k=np.round(A['k'][..., 0] - 3), a=A['p'][..., 0] > .5); nt.nodes.remove(em)
for h in list(hid.values()) + ['sash', 'sandal', 'mid']: bpy.data.objects.remove(O[h])
ops.wm.save_as_mainfile(filepath=D + '/noah1.blend'); print('BAKED')
