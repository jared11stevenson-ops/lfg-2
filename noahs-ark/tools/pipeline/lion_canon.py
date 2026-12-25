# Lion, stage 1a: crop the statue's head, find its plane of symmetry and turn it to face forward, nose at the origin.   python lion_canon.py statue.glb dir
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from common import *; import bmesh
from scipy.spatial import cKDTree; from scipy.optimize import minimize
f,o=sys.argv[1:3]; sc=reset(); bpy.ops.import_scene.gltf(filepath=f); V=[];F=[];n0=0
for x in [x for x in bpy.data.objects if x.type=='MESH']:
    me=x.data; n=len(me.vertices); a=np.empty(n*3,np.float32); me.vertices.foreach_get('co',a); m=np.array(x.matrix_world); V.append(a.reshape(-1,3)@m[:3,:3].T+m[:3,3]); me.calc_loop_triangles(); t=np.empty(len(me.loop_triangles)*3,np.int32); me.loop_triangles.foreach_get('vertices',t); F.append(t.reshape(-1,3)+n0); n0+=n
P=np.concatenate(V).astype(float); F=np.concatenate(F); lo,hi=P.min(0),P.max(0); P=(P-(lo+hi)/2)*2/max(hi-lo)
a=math.radians(60); P=(P-[-.42,0,.62])@np.array([[math.cos(a),-math.sin(a),0],[math.sin(a),math.cos(a),0],[0,0,1]]).T
keep=(np.abs(P)<[.62,.75,.62]).all(1)&(P[:,2]>-.5); idx=-np.ones(len(P),int); idx[keep]=np.arange(keep.sum()); F=idx[F]; F=F[(F>=0).all(1)]; P=P[keep]; print('kept',len(P),len(F)); np.savez(o+'/raw.npz',P=P,F=F)
R=np.random.default_rng(1); print('front y',P[:,1].min(), 'at',P[P[:,1].argmin()])
w_=(P[:,2]>.02)&(P[:,2]<.12)&(abs(P[:,0])<.2); nose=P[w_][P[w_][:,1].argmin()]; print('nose',nose)
def rot(y,r): c,s=math.cos(y),math.sin(y); A=np.array([[c,-s,0],[s,c,0],[0,0,1]]); c,s=math.cos(r),math.sin(r); return np.array([[c,0,s],[0,1,0],[-s,0,c]])@A
def cost(q,ret=False):
    Q=(P-nose)@rot(q[0],q[1]).T; Q[:,0]-=q[2]; m=(Q[:,1]<.24)&(np.abs(Q[:,0])<.15)&(Q[:,2]>-.2)&(Q[:,2]<.2); A=Q[m]; B=A[R0[:min(3000,len(R0))]%len(A)]*[-1,1,1]; d=cKDTree(A[::2]).query(B)[0]; d=np.sort(d)[:int(len(d)*.8)]; return d.mean()
R0=R.integers(0,10**9,3000); best=None
for y in np.radians([-30,-15,0,15,30]):
    r=minimize(cost,[y,0,0],method='Nelder-Mead',options=dict(initial_simplex=[[y,0,0],[y+.15,0,0],[y,.08,0],[y,0,.03]],maxiter=70)); print(np.degrees(y).round(),r.x.round(3),r.fun)
    if best is None or r.fun<best.fun: best=r
q=best.x; Q=(P-nose)@rot(q[0],q[1]).T; Q[:,0]-=q[2]; np.savez(o+'/canon.npz',P=Q,F=F)
me=bpy.data.meshes.new('h'); me.from_pydata(Q.tolist(),[],F.tolist()); me.polygons.foreach_set('use_smooth',[True]*len(me.polygons)); [bpy.data.objects.remove(x) for x in list(bpy.data.objects)]; ob=bpy.data.objects.new('h',me); sc.collection.objects.link(ob); me.materials.append(clay((.5,.42,.34))); bpy.ops.wm.save_as_mainfile(filepath=o+'/canon.blend')
