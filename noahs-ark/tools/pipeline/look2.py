# Contact renders of an exported character GLB.   python look2.py x.glb out height clip frame views(name:az:el:tz:dist:fov:w:h,...)
import sys, os; sys.path.insert(0, os.path.dirname(__file__)); from common import *
g, out, clip, fr, views = sys.argv[1:6]; sc = reset(); bpy.ops.import_scene.gltf(filepath=os.path.abspath(g)); rig = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]; [setattr(o, 'hide_render', True) for o in bpy.data.objects if o.name.startswith('Icosphere')]
for t in rig.animation_data.nla_tracks: t.mute = True
a = [a for a in bpy.data.actions if a.name.startswith(clip)]
if a:
    rig.animation_data.action = a[0]
    if hasattr(rig.animation_data, 'action_slot') and a[0].slots: rig.animation_data.action_slot = a[0].slots[0]
sc.frame_set(int(fr)); light(sc); sc.render.threads_mode = 'FIXED'; sc.render.threads = 2; bpy.ops.mesh.primitive_plane_add(size=40); bpy.context.object.data.materials.append(clay((.32, .3, .18), .95))
for v in views.split(','): n, az, el, tz, d, f, w, h = v.split(':'); shot(sc, f'{out}_{n}.png', (0, float(0), float(tz)), float(az), float(el), dist=float(d), fov=float(f), size=(int(w), int(h)), spp=12)
