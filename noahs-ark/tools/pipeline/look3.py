# Contact renders of a GLB at any aim point.   python look3.py x.glb out clip frame x,y,z,az,el,dist,fov,w,h:...
import sys, os; sys.path.insert(0, os.path.dirname(__file__)); from common import *
g, out, clip, fr, views = sys.argv[1:6]; sc = reset(); bpy.ops.import_scene.gltf(filepath=os.path.abspath(g)); rig = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]; [setattr(o, 'hide_render', True) for o in bpy.data.objects if o.name.startswith('Icosphere')]
for t in rig.animation_data.nla_tracks: t.mute = True
a = [a for a in bpy.data.actions if a.name.startswith(clip)][0]; rig.animation_data.action = a; rig.animation_data.action_slot = a.slots[0]
sc.frame_set(int(fr)); light(sc); sc.render.threads_mode = 'FIXED'; sc.render.threads = 2; bpy.ops.mesh.primitive_plane_add(size=40); bpy.context.object.data.materials.append(clay((.32, .3, .18), .95))
for i, v in enumerate(views.split(':')): x, y, z, az, el, d, f, w, h = map(float, v.split(',')); shot(sc, f'{out}_{i}.png', (x, y, z), az, el, dist=d, fov=f, size=(int(w), int(h)), spp=12)
