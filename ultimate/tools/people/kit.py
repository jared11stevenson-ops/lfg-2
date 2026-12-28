"""Low-poly garments with uv and a baked fold map. usage: kit.py male|female"""
import bpy,bmesh,sys,numpy as np; sys.path.insert(0,'.')
sex=sys.argv[1]; RES=1024
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
def tolist(F): return [q[:3] if q[3]==q[2] else q for q in F.tolist()]
def mk(n,V,F):
    me=bpy.data.meshes.new(n); me.from_pydata(V.tolist(),[],F); me.polygons.foreach_set('use_smooth',[True]*len(F)); o=bpy.data.objects.new(n,me); sc.collection.objects.link(o); return o
def sel(o): bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active=o
lows=[];highs=[]
for kind,tgt in (('jersey',3400),('shorts',1500)):
    z=dict(np.load(f'out/{kind}_{sex}.npz')); z['Y']=z['Y']+np.array([5.*(kind=='shorts'),0,0]); hi=mk(kind+'H',z['Y'],tolist(z['F2'])); lo=mk(kind,z['Y'],tolist(z['F2'])); sel(lo)
    n=sum(len(p.vertices)-2 for p in lo.data.polygons); m=lo.modifiers.new('d','DECIMATE'); m.ratio=tgt/n; m.use_collapse_triangulate=True; bpy.ops.object.modifier_apply(modifier='d')
    # seams: front and back panels, sleeves split the same way, so panels flatten with little stretch
    bm=bmesh.new(); bm.from_mesh(lo.data); bm.faces.ensure_lookup_table()
    def side(f):
        c=f.calc_center_median(); return c.z>-.006 if kind=='jersey' else (c.z>.0)
    for _ in range(1):
        for e in bm.edges:
            if len(e.link_faces)==2 and side(e.link_faces[0])!=side(e.link_faces[1]): e.seam=True
            if kind=='shorts' and len(e.link_faces)==2 and all(abs(v.co.x-5)<.006 for v in e.verts): e.seam=False
    bm.to_mesh(lo.data); bm.free(); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.unwrap(method='ANGLE_BASED',margin=.004); bpy.ops.uv.average_islands_scale(); bpy.ops.object.mode_set(mode='OBJECT'); lows.append(lo); highs.append(hi)
counts=[len(o.data.vertices) for o in lows]
sel(lows[0]); lows[1].select_set(True); bpy.ops.object.join(); lo=lows[0]
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(margin=.006,rotate=True); bpy.ops.object.mode_set(mode='OBJECT')
sel(highs[0]); highs[1].select_set(True); bpy.ops.object.join(); hi=highs[0]
img=bpy.data.images.new('n',RES,RES,alpha=False,float_buffer=False); img.colorspace_settings.name='Non-Color'
mt=bpy.data.materials.new('m'); mt.use_nodes=True; t=mt.node_tree.nodes.new('ShaderNodeTexImage'); t.image=img; mt.node_tree.nodes.active=t; lo.data.materials.clear(); lo.data.materials.append(mt)
sc.render.engine='CYCLES'; sc.cycles.samples=4; sc.render.bake.use_selected_to_active=True; sc.render.bake.cage_extrusion=.012; sc.render.bake.max_ray_distance=.022; sc.render.bake.margin=8
bpy.ops.object.select_all(action='DESELECT'); hi.select_set(True); lo.select_set(True); bpy.context.view_layer.objects.active=lo; bpy.ops.object.bake(type='NORMAL',normal_space='TANGENT')
img.filepath_raw=f'out/kit_{sex}.png'; img.file_format='PNG'; img.save()
a=np.array(img.pixels[:]).reshape(RES,RES,4); bad=a[:,:,2]<.80
for _ in range(3): bad|=np.roll(bad,1,0)|np.roll(bad,-1,0)|np.roll(bad,1,1)|np.roll(bad,-1,1)
a[bad,:3]=(.5,.5,1); np.save(f'out/kitn_{sex}.npy',(a[::-1,:,:3]*255).round().astype(np.uint8))
me=lo.data; uv=me.uv_layers.active.data; V=np.array([v.co for v in me.vertices]); V[V[:,0]>2,0]-=5; key={}; VI=[];UV=[];F=[]
for p in me.polygons:
    q=[]
    for li in p.loop_indices:
        k=(me.loops[li].vertex_index,round(uv[li].uv[0],5),round(uv[li].uv[1],5))
        if k not in key: key[k]=len(VI); VI.append(k[0]); UV.append(k[1:])
        q.append(key[k])
    F.append(q)
np.savez(f'out/kit_{sex}.npz',V=V,VI=np.array(VI),UV=np.array(UV),F=np.array(F),nj=counts[0]); print(sex,'verts',len(V),'split',len(VI),'tris',len(F),'jersey verts',counts[0])
