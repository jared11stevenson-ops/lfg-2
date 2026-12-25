# Stage 1 for every beast: bring a downloaded sculpt into one frame (faces -Y, feet on z=0, metres, one mesh, plain colour materials).
#   python beast_prep.py source.glb out.blend height yaw [frame=N] [drop=regex] [cut=zfrac] [rest=1]
import sys, os; sys.path.insert(0, os.path.dirname(__file__)); from common import *
import bmesh, re
from mathutils import Matrix
src, out, H, yaw = sys.argv[1], sys.argv[2], float(sys.argv[3]), float(sys.argv[4]); O = dict(a.split('=', 1) for a in sys.argv[5:]); sc = reset(); ops = bpy.ops; ops.import_scene.gltf(filepath=src)
if 'rest' in O: [setattr(o.data, 'pose_position', 'REST') for o in bpy.data.objects if o.type == 'ARMATURE']
elif 'frame' in O: sc.frame_set(int(O['frame']))
bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); parts = []
for o in [o for o in bpy.data.objects if o.type == 'MESH' and o.name not in ('Icosphere',)]:
    mats = ','.join(m.name for m in o.data.materials if m); 
    if 'drop' in O and re.search(O['drop'], o.name + '|' + mats, re.I): print('drop', o.name, mats, len(o.data.polygons)); continue
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); me.transform(o.matrix_world); n = bpy.data.objects.new('p', me); parts.append(n); print('part', o.name, '|', mats, '|', len(me.polygons), '| uv', len(me.uv_layers), '| vcol', len(me.color_attributes))
for o in [o for o in bpy.data.objects if o not in parts]: bpy.data.objects.remove(o)
for n in parts:
    sc.collection.objects.link(n); u = n.data.uv_layers
    while len(u) > 1: u.remove(u[-1])
    if len(u): u[0].name = 'UVMap'
    if n.data.color_attributes: n.data.color_attributes[0].name = 'Col'
ops.object.select_all(action='DESELECT'); [n.select_set(True) for n in parts]; bpy.context.view_layer.objects.active = parts[0]; len(parts) > 1 and ops.object.join(); b = parts[0]; b.name = 'src'
me = b.data; me.transform(Matrix.Rotation(math.radians(yaw), 4, 'Z')); g = lambda: (lambda a: (me.vertices.foreach_get('co', a), a.reshape(-1, 3))[1])(np.empty(len(me.vertices) * 3, np.float32)); p = g(); lo, hi = np.percentile(p, .02, 0), np.percentile(p, 99.98, 0); s = H / (hi[2] - lo[2]); c = (lo + hi) / 2; me.transform(Matrix.Scale(s, 4) @ Matrix.Translation((-c[0], -c[1], -lo[2])))
for m in me.materials: # keep only the painted colour, whatever shading the author used
    if not m: continue
    m.use_nodes = True; nt = m.node_tree; b0 = next((x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED'), None)
    if not b0: continue
    i = b0.inputs['Base Color']; lk = i.links[0].from_socket if i.links else None; nrm = b0.inputs['Normal'].links[0].from_socket if b0.inputs['Normal'].links else None; print('mat', m.name, 'tex' if lk else tuple(round(v, 2) for v in i.default_value), 'nrm' if nrm else ''); b0.inputs['Metallic'].default_value = 0; [nt.links.remove(l) for l in list(b0.inputs['Metallic'].links) + list(b0.inputs['Roughness'].links)]; b0.inputs['Roughness'].default_value = .8; b0.inputs['Emission Strength'].default_value = 0
    for k in ('Emission Color', 'Alpha'): [nt.links.remove(l) for l in list(b0.inputs[k].links) if k != 'Alpha']
p = g(); print('size', np.round(p.max(0) - p.min(0), 3), 'verts', len(p)); ops.wm.save_as_mainfile(filepath=out); ops.export_scene.gltf(filepath=out.replace('.blend', '.glb'), export_format='GLB', export_animations=False, export_image_format='JPEG', export_jpeg_quality=80)
