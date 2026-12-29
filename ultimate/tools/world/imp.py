"""Render scanned trees to pictures with see-through edges. usage: imp.py model yaw out px"""
import bpy,sys,math,numpy as np,os
from mathutils import Vector
m,yaw,out,px=sys.argv[1],float(sys.argv[2]),sys.argv[3],int(sys.argv[4])
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
if m=='palm':
    exec(open('palm.py').read())
else: bpy.ops.import_scene.gltf(filepath=os.path.abspath(f'ph/m/{m}/{m}.gltf'))
obs=[o for o in sc.objects if o.type=='MESH']; P=np.vstack([np.array([o.matrix_world@Vector(c) for c in o.bound_box]) for o in obs]); lo,hi=P.min(0),P.max(0); c=(lo+hi)/2; R=max(np.hypot(*(hi-lo)[:2])*.52,(hi-lo)[2]*.505)
cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; cam.ortho_scale=R*2; o=bpy.data.objects.new('c',cam); sc.collection.objects.link(o); sc.camera=o; a=math.radians(yaw); o.location=(c[0]+math.sin(a)*80,c[1]-math.cos(a)*80,lo[2]+R); o.rotation_euler=(math.pi/2,0,a); cam.clip_end=300
sun=bpy.data.lights.new('s','SUN'); sun.energy=3.4; sun.angle=.03; s=bpy.data.objects.new('s',sun); s.rotation_euler=(math.radians(48),0,a-math.radians(38)); sc.collection.objects.link(s)
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.72,.84,1,1); w.node_tree.nodes['Background'].inputs[1].default_value=1.0
sc.render.engine='CYCLES'; sc.cycles.samples=24; sc.cycles.use_denoising=False; sc.cycles.transparent_max_bounces=24; sc.cycles.max_bounces=5; sc.render.film_transparent=True; sc.render.resolution_x=sc.render.resolution_y=px; sc.view_settings.view_transform='Standard'; sc.render.image_settings.file_format='PNG'; sc.render.image_settings.color_mode='RGBA'; sc.render.filepath=os.path.abspath(out); sc.render.threads_mode='FIXED'; sc.render.threads=2; bpy.ops.render.render(write_still=True); print(m,'size',(hi-lo).round(2),'span',round(R*2,2))
