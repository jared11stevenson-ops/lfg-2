import bpy, numpy as np, math, sys, os
from mathutils import Vector
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.view_settings.view_transform = 'AgX'; return sc
def load(path, name, soft_only=False): # game axes (y up, z forward) -> Blender axes (z up, -y forward)
    b = open(path, 'rb').read(); n, ni, hs, hv = np.frombuffer(b, np.uint32, 4); o = 16; f = lambda c, k: np.frombuffer(b, np.float32, c * k, o).reshape(-1, k)
    p = f(n, 3); o += n * 12; o += n * 12; c = f(n, 3); o += n * 12; a = f(n, 4); o += n * 16; i = np.frombuffer(b, np.uint32, ni, o).reshape(-1, 3)
    def mk(nm, i):
        u, inv = np.unique(i, return_inverse=True); me = bpy.data.meshes.new(nm); me.from_pydata(np.stack([p[u, 0], -p[u, 2], p[u, 1]], 1).tolist(), [], inv.reshape(-1, 3).tolist()); at = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); at.data.foreach_set('color', np.concatenate([c[u], np.ones((len(u), 1), np.float32)], 1).ravel()); pa = me.attributes.new('part', 'INT', 'POINT'); pa.data.foreach_set('value', a[u, 0].astype(np.int32)); me.polygons.foreach_set('use_smooth', [True] * len(me.polygons)); me.update(); ob = bpy.data.objects.new(nm, me); bpy.context.scene.collection.objects.link(ob); return ob
    return mk(name, i[:hs // 3]), mk(name + '_hard', i[hs // 3:]) if ni > hs else None
def clay(col=(.55, .5, .45), rough=.65):
    m = bpy.data.materials.new('clay'); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*col, 1); b.inputs['Roughness'].default_value = rough; return m
def light(sc):
    w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.62, .7, .8, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .55
    for r, e, a in (((50, 0, 40), 3.6, .1), ((60, 0, -120), 1.2, .4)):
        l = bpy.data.lights.new('s', 'SUN'); l.energy = e; l.angle = a; o = bpy.data.objects.new('s', l); o.rotation_euler = [math.radians(v) for v in r]; sc.collection.objects.link(o)
def shot(sc, path, target, az, el, dist=8, fov=None, ortho=None, size=(700, 500), spp=20): # az 0 looks at the face, 90 at the animal's left side
    c = bpy.data.cameras.new('c'); o = bpy.data.objects.new('c', c); sc.collection.objects.link(o); a, e = math.radians(az), math.radians(el); t = Vector(target); o.location = t + Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e))) * dist; o.rotation_euler = (t - o.location).to_track_quat('-Z', 'Y').to_euler(); c.clip_end = 100
    if ortho: c.type = 'ORTHO'; c.ortho_scale = ortho
    else: c.angle = math.radians(fov or 25)
    sc.camera = o; sc.render.resolution_x, sc.render.resolution_y = size; sc.cycles.samples = spp; sc.cycles.use_denoising = True; sc.render.filepath = path; sc.render.image_settings.file_format = 'PNG'; bpy.ops.render.render(write_still=True)
