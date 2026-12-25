# Beauty renders of a .blend (or .glb) with the baked maps.   python look.py file out views
import sys, os; sys.path.insert(0, os.path.dirname(__file__)); from common import *
src, out, which = sys.argv[1:4]
if src.endswith('.glb'): sc = reset(); bpy.ops.import_scene.gltf(filepath=os.path.abspath(src))
else: bpy.ops.wm.open_mainfile(filepath=os.path.abspath(src)); sc = bpy.context.scene
w = os.path.dirname(os.path.abspath(src)); lo = bpy.data.objects.get('lion')
if lo and src.endswith('.blend') and os.path.exists(w + '/color.png'):
    for o in ('H', 'B'): bpy.data.objects[o].hide_render = True
    for o in ('H_hard', 'B_hard'):
        if o in bpy.data.objects:
            b = bpy.data.objects[o]; b.hide_render = False; m = bpy.data.materials.new(o); m.use_nodes = True; c = m.node_tree.nodes.new('ShaderNodeVertexColor'); c.layer_name = 'Col'; p = m.node_tree.nodes['Principled BSDF']; m.node_tree.links.new(c.outputs[0], p.inputs['Base Color']); p.inputs['Roughness'].default_value = .1; b.data.materials.clear(); b.data.materials.append(m)
    m = bpy.data.materials.new('look'); m.use_nodes = True; nt = m.node_tree; p = nt.nodes['Principled BSDF']; L = nt.links
    def tex(n, cs): t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(w + f'/{n}.png'); t.image.colorspace_settings.name = cs; return t
    L.new(tex('color', 'sRGB').outputs[0], p.inputs['Base Color']); s = nt.nodes.new('ShaderNodeSeparateColor'); L.new(tex('orm', 'Non-Color').outputs[0], s.inputs[0]); L.new(s.outputs[1], p.inputs['Roughness']); nm = nt.nodes.new('ShaderNodeNormalMap'); L.new(tex('normal', 'Non-Color').outputs[0], nm.inputs['Color']); L.new(nm.outputs[0], p.inputs['Normal']); lo.data.materials.clear(); lo.data.materials.append(m)
light(sc); sc.render.threads_mode = 'FIXED'; sc.render.threads = 2
bpy.ops.mesh.primitive_plane_add(size=40); bpy.context.object.data.materials.append(clay((.32, .3, .18), .95))
V = dict(side=dict(target=(0, .02, .62), az=90, el=3, fov=16, dist=10, size=(900, 520)), front=dict(target=(0, 0, .62), az=0, el=4, fov=12, size=(420, 520)), q=dict(target=(0, -.05, .62), az=40, el=9, fov=17, size=(800, 560)), bq=dict(target=(0, 0, .62), az=140, el=12, fov=18, size=(700, 520)), face=dict(target=(0, -1.0, .97), az=0, el=2, dist=3.4, fov=10, size=(560, 560)), prof=dict(target=(0, -1.0, .95), az=90, el=0, dist=3.4, fov=11, size=(560, 560)), fq=dict(target=(0, -1.0, .96), az=38, el=4, dist=3.4, fov=11, size=(560, 560)))
for x in which.split(','): shot(sc, f'{out}_{x}.png', spp=14, **V[x])
