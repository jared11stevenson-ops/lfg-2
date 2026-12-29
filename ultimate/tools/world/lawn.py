"""Grow a tile of lawn blade by blade and photograph it from above. 1.6 m, wraps."""
import bpy,numpy as np,os,sys
R=np.random.default_rng(4); T=1.6; n=52000
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
p=R.uniform(0,T,(n,2)); a=R.uniform(0,2*np.pi,n); L=R.uniform(.022,.052,n)*(1-.25*R.random(n)); lean=R.uniform(.25,1.15,n); w=R.uniform(.0018,.0034,n); shade=np.clip(R.normal(.5,.22,n),0,1)
V=[];C=[]
off=[(i*T,j*T) for i in(-1,0,1) for j in(-1,0,1)]
P=np.concatenate([p+o for o in off]); keep=((P>-.06)&(P<T+.06)).all(1); rep=np.tile(np.arange(n),9)[keep]; P=P[keep]
d=np.stack([np.cos(a),np.sin(a)],1)[rep]; s=np.stack([-d[:,1],d[:,0]],1); L,lean,w,shade=L[rep],lean[rep],w[rep],shade[rep]
def pt(t,k): return np.column_stack([P+d*(L*np.sin(lean*(.4+.6*t))*t)[:,None]+s*(w*k*(1-t*.75))[:,None],L*np.cos(lean*(.4+.6*t))*t])
q=[pt(0,-1),pt(0,1),pt(.5,-1),pt(.5,1),pt(1,-.3),pt(1,.3)]; V=np.stack(q,1).reshape(-1,3); m=len(P); b=np.arange(m)[:,None]*6
F=np.concatenate([b+[0,1,3,2],b+[2,3,5,4]]); me=bpy.data.meshes.new('g'); me.from_pydata(V.tolist(),[],F.tolist()); ca=me.color_attributes.new('c','FLOAT_COLOR','POINT')
dead=(R.random(n)<.045)[rep]; h=np.tile([0,0,.55,.55,1,1],m); sh=np.repeat(shade,6); col=np.stack([.10+.10*sh+.04*h,.22+.13*sh+.07*h,.035+.03*sh],1); dd=np.repeat(dead,6); col[dd]=np.stack([.36+.1*sh,.30+.08*sh,.13+0*sh],1)[dd]; ca.data.foreach_set('color',np.column_stack([col,np.ones(len(col))]).astype(np.float32).ravel())
o=bpy.data.objects.new('g',me); sc.collection.objects.link(o); mt=bpy.data.materials.new('m'); mt.use_nodes=True; nt=mt.node_tree; bs=nt.nodes['Principled BSDF']; at=nt.nodes.new('ShaderNodeVertexColor'); at.layer_name='c'; nt.links.new(at.outputs[0],bs.inputs[0]); bs.inputs['Roughness'].default_value=.55; me.materials.append(mt)
bpy.ops.mesh.primitive_plane_add(size=8,location=(0,0,0)); g=bpy.context.object; m2=bpy.data.materials.new('s'); m2.use_nodes=True; m2.node_tree.nodes['Principled BSDF'].inputs[0].default_value=(.05,.06,.02,1); g.data.materials.append(m2)
c=bpy.data.cameras.new('c'); c.type='ORTHO'; c.ortho_scale=T; co=bpy.data.objects.new('c',c); co.location=(T/2,T/2,2); sc.collection.objects.link(co); sc.camera=co
l=bpy.data.lights.new('l','SUN'); l.energy=2.6; l.angle=.2; lo=bpy.data.objects.new('l',l); lo.rotation_euler=(.6,.3,0); sc.collection.objects.link(lo)
wd=bpy.data.worlds.new('w'); sc.world=wd; wd.use_nodes=True; wd.node_tree.nodes['Background'].inputs[1].default_value=1.
sc.render.engine='CYCLES'; sc.cycles.samples=40; sc.cycles.use_denoising=False; sc.render.resolution_x=sc.render.resolution_y=1024; sc.view_settings.view_transform='Standard'; sc.render.threads_mode='FIXED'; sc.render.threads=2; sc.render.filepath=os.path.abspath('imp/lawn.png'); bpy.ops.render.render(write_still=True); print('lawn ok')
