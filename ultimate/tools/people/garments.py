"""Cut jersey, shorts and socks from the fitted body, drape them with a cloth simulation, bake folds."""
import bpy,sys,numpy as np; sys.path.insert(0,'.')
import human as H,fitrig as R; from people import *
sex=sys.argv[1]; pid=0 if sex=='male' else 6
f,V2,X,S=R.retarget(H.body(*PEOPLE[pid])); W=R.W; B=R.BI
bodyF=[np.array(H.BF[i]) for i,g in enumerate(H.BG) if g=='body']
def vnorm(V,F):
    n=np.zeros_like(V)
    for q in F:
        a=np.cross(V[q[2]]-V[q[0]],V[q[-1]]-V[q[1]]); n[q]+=a
    return n/np.maximum(np.linalg.norm(n,axis=1),1e-12)[:,None]
Nn=vnorm(X,bodyF)
arm=(np.abs(X[:,0])-.172)*.6428-(X[:,1]-1.412)*.766
wa=W[:,[B['uarmL'],B['farmL'],B['handL'],B['uarmR'],B['farmR'],B['handR']]].sum(1)
def take(sel):
    F=[q for q in bodyF if len(q)==4 and sel[q].all()]; ids=np.array(sorted({i for q in F for i in q})); m={i:k for k,i in enumerate(ids)}; return ids,[[m[i] for i in q] for q in F]
def bound(F):
    e={}
    for q in F:
        for a,b in zip(q,q[1:]+q[:1]): e[(a,b)]=1
    return [k for k in e if (k[1],k[0]) not in e]
def subdiv(V,F,A):
    """one level of polygon subdivision into quads; original vertices come first"""
    e={}; add=[]; ad=[[] for _ in A]; n=len(V); G=[]
    def mid(ix):
        k=tuple(sorted(ix))
        if k not in e: e[k]=n+len(add); add.append(V[list(k)].mean(0)); [ad[i].append(a[list(k)].mean(0)) for i,a in enumerate(A)]
        return e[k]
    for q in F:
        L=len(q); c=mid(q); m=[mid((q[i],q[(i+1)%L])) for i in range(L)]
        for i in range(L): G.append([q[i],m[i],c,m[i-1]])
    return np.vstack([V,add]),G,[np.concatenate([a,np.array(b)]) for a,b in zip(A,ad)]
def lap(V,F,it,keep,k=.5):
    n=len(V); nb=[set() for _ in range(n)]
    for q in F:
        for a,b in zip(q,q[1:]+q[:1]): nb[a].add(b); nb[b].add(a)
    I=np.concatenate([[i]*len(s) for i,s in enumerate(nb)]).astype(int); K=np.concatenate([list(s) for s in nb]).astype(int); c=np.bincount(I,minlength=n)[:,None]
    for _ in range(it):
        m=np.zeros_like(V); np.add.at(m,I,V[K]); V=np.where(keep[:,None],V,V*(1-k)+m/c*k)
    return V
def extrude(V,F,A,pick,step,times):
    for t in range(times):
        E=[e for e in bound(F) if pick(V[e[0]]) and pick(V[e[1]])]; ids=sorted({i for e in E for i in e}); m={i:len(V)+k for k,i in enumerate(ids)}
        V=np.vstack([V,[step(V[i],t) for i in ids]]); A=[np.concatenate([a,a[ids]]) for a in A]; F=F+[[b,a,m[a],m[b]] for a,b in E]; pk=set(m.values()); lim=max(V[list(pk)][:,1]); pick=(lambda L:(lambda p:p[1]<=L+1e-6))(lim)
    return V,F,A
import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree
def cut(V,F,planes):
    """keep the part of the sheet behind every (point, normal) plane, with clean straight edges"""
    bm=bmesh.new(); vs=[bm.verts.new(v) for v in V]
    for q in F: bm.faces.new([vs[i] for i in q])
    for p,n,near in planes:
        g=[x for x in list(bm.verts)+list(bm.edges)+list(bm.faces) if all(near(np.array(v.co)) for v in ([x] if isinstance(x,bmesh.types.BMVert) else x.verts))]
        r=bmesh.ops.bisect_plane(bm,geom=g,plane_co=p,plane_no=n,clear_outer=False,dist=1e-5); n_=np.array(n)/np.linalg.norm(n)
        bad=[f for f in bm.faces if all(near(np.array(v.co)) for v in f.verts) and (np.array(f.calc_center_median())-np.array(p))@n_>0]; bmesh.ops.delete(bm,geom=bad,context='FACES')
    # keep the biggest connected piece
    seen=set(); best=[]
    for f in bm.faces:
        if f in seen: continue
        st=[f]; comp=[]; seen.add(f)
        while st:
            a=st.pop(); comp.append(a)
            for e in a.edges:
                for b in e.link_faces:
                    if b not in seen: seen.add(b); st.append(b)
        if len(comp)>len(best): best=comp
    ids={}; VV=[]; FF=[]
    for f in best:
        q=[]
        for v in f.verts:
            if v not in ids: ids[v]=len(VV); VV.append(tuple(v.co))
            q.append(ids[v])
        FF.append(q)
    return np.array(VV),FF
def even(V,F,n):
    me=bpy.data.meshes.new('q'); me.from_pydata(V.tolist(),[],F); bm=bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=.0015); bmesh.ops.dissolve_degenerate(bm,edges=bm.edges,dist=.001); bmesh.ops.triangulate(bm,faces=bm.faces)
    for _ in range(6):
        bad=[f for e in bm.edges if len(e.link_faces)>2 for f in e.link_faces[2:]]+[v.link_faces[0] for v in bm.verts if not v.is_manifold and not v.is_boundary and v.link_faces]
        bow=[v for v in bm.verts if v.is_boundary and sum(e.is_boundary for e in v.link_edges)>2]; bad+=[f for v in bow for f in v.link_faces]
        if not bad: break
        bmesh.ops.delete(bm,geom=list(set(bad)),context='FACES')
    loose=[v for v in bm.verts if not v.link_faces]; bmesh.ops.delete(bm,geom=loose,context='VERTS'); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); print('nonmanifold',sum(not e.is_manifold and not e.is_boundary for e in bm.edges),'holes',sum(e.is_boundary for e in bm.edges)); bm.to_mesh(me); bm.free(); o=bpy.data.objects.new('q',me); bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.objects.active=o; o.select_set(True)
    bpy.ops.object.quadriflow_remesh(mode='FACES',target_faces=n,use_mesh_symmetry=False,use_preserve_boundary=True,use_preserve_sharp=False,smooth_normals=False,seed=1)
    me=o.data; V=np.array([v.co for v in me.vertices]); F=[list(p.vertices) for p in me.polygons]; bpy.data.objects.remove(o); return V,F
useB=sorted({i for q in bodyF for i in q}); um={i:k for k,i in enumerate(useB)}; Xs=X.copy(); XB=lap(X[useB],[[um[i] for i in q] for q in bodyF],14,np.zeros(len(useB),bool),.5)
tr=np.array([W[i,[B['hips'],B['spine'],B['chest']]].sum() for i in useB])*np.clip((1.38-X[useB][:,1])/.06,0,1)*np.clip((.19-np.abs(X[useB][:,0]))/.04,0,1); XB=np.where(tr[:,None]>0,X[useB]*(1-tr[:,None])+XB*tr[:,None],XB); BFi=[[um[i] for i in q] for q in bodyF]; NB_=vnorm(XB,BFi); WB=W[useB]
def attach(V):
    t=BVHTree.FromPolygons(XB.tolist(),BFi); w=np.zeros((len(V),21))
    for k,v in enumerate(V):
        _,_,fi,_=t.find_nearest(Vector(v)); q=BFi[fi]; d=1/(np.linalg.norm(XB[q]-v,axis=1)+1e-3)**2; w[k]=(WB[q]*(d/d.sum())[:,None]).sum(0)
    return w
al_=lambda p:(abs(p[0])-.172)*.6428-(p[1]-1.412)*.766
def clip(V,F,field):
    """keep field<=0; edges land exactly on the zero line, near misses are snapped so no slivers appear"""
    V=V.copy(); f=np.array([field(v) for v in V]); E=set()
    for q in F:
        for a,b in zip(q,q[1:]+q[:1]):
            if f[a]*f[b]<0: E.add((min(a,b),max(a,b)))
    mv={}
    for a,b in E:
        t=f[a]/(f[a]-f[b]); p=V[a]+(V[b]-V[a])*t
        for i,d in ((a,t),(b,1-t)):
            if d<.42 and (i not in mv or d<mv[i][0]): mv[i]=(d,p)
    for i,(d,p) in mv.items(): V[i]=p; f[i]=0
    new={}; add=[]; G=[]
    def x(a,b):
        k=(min(a,b),max(a,b))
        if k not in new: t=f[a]/(f[a]-f[b]); new[k]=len(V)+len(add); add.append(V[a]+(V[b]-V[a])*t)
        return new[k]
    for q in F:
        if all(f[i]>=0 for i in q): continue
        r=[]
        for a,b in zip(q,q[1:]+q[:1]):
            if f[a]<=0: r.append(a)
            if f[a]*f[b]<0: r.append(x(a,b))
        if len(r)>2: G.append(r)
    V=np.vstack([V,add]) if add else V
    par=list(range(len(V)))
    def find(a):
        while par[a]!=a: par[a]=par[par[a]]; a=par[a]
        return a
    for q in G:
        for b in q[1:]: par[find(b)]=find(q[0])
    from collections import Counter
    big=Counter(find(q[0]) for q in G).most_common(1)[0][0]; G=[q for q in G if find(q[0])==big]
    u=sorted({i for q in G for i in q}); m={i:k for k,i in enumerate(u)}; return V[u],[[m[i] for i in q] for q in G]
def tube(rings):
    """closed capped tube through (centre, rx, rz) rings"""
    n=48; V=[];F=[]
    for c,rx,rz in rings:
        for k in range(n): a=2*np.pi*k/n; V.append((c[0]+rx*np.cos(a),c[1],c[2]+rz*np.sin(a)))
    for r in range(len(rings)-1):
        for k in range(n): F.append([r*n+k,r*n+(k+1)%n,(r+1)*n+(k+1)%n,(r+1)*n+k])
    F.append(list(range(n))[::-1]); F.append([(len(rings)-1)*n+k for k in range(n)]); return np.array(V),F
def solid(parts,vox,it):
    """fuse closed pieces into one clean surface"""
    V=[];F=[];o=0
    for v,f in parts: V.append(v); F+=[[int(i)+o for i in q] for q in f]; o+=len(v)
    me=bpy.data.meshes.new('s'); me.from_pydata(np.vstack(V).tolist(),[],F); ob=bpy.data.objects.new('s',me); bpy.context.scene.collection.objects.link(ob); m=ob.modifiers.new('r','REMESH'); m.mode='VOXEL'; m.voxel_size=vox; q=ob.modifiers.new('t','SMOOTH'); q.factor=.5; q.iterations=it
    e=ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).data; V=np.array([v.co for v in e.vertices]); F=[list(p.vertices) for p in e.polygons]; bpy.data.objects.remove(ob); return V,F
def ringat(y,ext):
    q=XB[(np.abs(XB[:,1]-y)<.02)&(wa[useB]<.35)]; c=(q[:,2].max()+q[:,2].min())/2; return np.abs(q[:,0]).max()+ext,(q[:,2].max()-q[:,2].min())/2+ext,c
def jersey():
    armB=arm[useB]; waB=wa[useB]; off=.017+.007*np.clip((1.40-XB[:,1])/.25,0,1)*(waB<.35)+.014*np.clip((armB+.02)/.16,0,1)*(waB>=.2); A=(.6428,-.766,0)
    ys=[1.10,1.05,1.0,.95,.90,.86,.82,.78,.74,.70]; R0=[ringat(max(y,.93),.026) for y in ys]; mx=[max(r[0] for r in R0[max(0,k-3):k+1]) for k in range(len(ys))]
    sk=tube([((0,y,R0[k][2]),mx[k]+.002*max(0,k-3),max(r[1] for r in R0[max(0,k-3):k+1])+.004) for k,y in enumerate(ys)])
    up=[q for q in BFi if XB[q][:,1].min()>.80 or np.abs(XB[q][:,0]).max()>.3]; V,F=solid([(XB+NB_*off[:,None],BFi),sk],.0085,6)
    V,F=clip(V,F,lambda p:min(al_(p)-.185,abs(p[0])-.19,p[1]-1.08))
    V,F=clip(V,F,lambda p:.815-p[1])
    V,F=clip(V,F,lambda p:p[1]-1.512)
    NC=np.array([0,1.503,.004]); NR=np.array([.100,.092,.104]); V,F=clip(V,F,lambda p:(1-np.linalg.norm((p-NC)/NR))*.09)
    w=attach(V); k=np.clip((.99-V[:,1])/.1,0,1)[:,None]; tw=np.zeros(21); tw[B['hips']]=1; w=w*(1-k*.75)+tw*k*.75
    d=np.abs(np.linalg.norm((V-NC)/NR,axis=1)-1)*.09; pin=(V[:,1]>1.36)*np.clip(1-d/.025,0,1)
    return V,F,w,pin,-.006
def shorts():
    parts=[(XB+NB_*.007,BFi)]
    for s in (-1,1):
        rg=[]
        for y in np.linspace(.93,.54,9): q=X[useB][(np.abs(X[useB][:,1]-y)<.02)&(X[useB][:,0]*s>.0)&(np.abs(X[useB][:,0])<.25)]; k=max(0,(.93-y)/.33); hi=np.abs(q[:,0]).max()+.012+.022*k; lo=.0125 if y<.86 else -.01; rg.append(((s*(hi+lo)/2,y,(q[:,2].max()+q[:,2].min())/2),(hi-lo)/2,(q[:,2].max()-q[:,2].min())/2+.012+.020*k))
        parts.append(tube(rg))
    V,F=solid(parts,.0085,9); V,F=clip(V,F,lambda p:p[1]-1.025); V,F=clip(V,F,lambda p:.612-p[1]); return V,F,attach(V),(V[:,1]>.985).astype(float),-.02
def bmesh_(n,V,F):
    me=bpy.data.meshes.new(n); me.from_pydata([(v[0],-v[2],v[1]) for v in V],[],[list(map(int,q)) for q in F]); me.polygons.foreach_set('use_smooth',[True]*len(F)); o=bpy.data.objects.new(n,me); bpy.context.scene.collection.objects.link(o); return o
def back(co): a=np.array(co).reshape(-1,3); return np.stack([a[:,0],a[:,2],-a[:,1]],1)
for kind in sys.argv[2].split(','):
    bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
    V,F,w,pin,shr=dict(jersey=jersey,shorts=shorts)[kind]()
    V1=V2_=V; F1=F2=[r for q in F for r in ([q] if len(q)<5 else [[q[0],q[k],q[k+1]] for k in range(1,len(q)-1)])]; w2,p2=w,pin
    CV,CF=XB,[q for q in BFi if not (np.abs(XB[q][:,0]).max()>.36)]
    if kind=='jersey': # drape over the shorts
        z=np.load(f'out/shorts_{sex}.npz'); CF=[q for q in CF if XB[q][:,1].min()>1.0 or np.abs(XB[q][:,0]).max()>.28]+[[i+len(CV) for i in q] for q in [q[:3] if q[3]==q[2] else q for q in z['F1'].tolist()]]; CV=np.vstack([CV,z['Y'][:int(z['n1'])]])
    bo=bmesh_('body',CV,CF); bo.modifiers.new('c','COLLISION'); bo.collision.thickness_outer=.006; bo.collision.cloth_friction=8
    o=bmesh_(kind,V2_,F2); g=o.vertex_groups.new(name='pin')
    for i in np.nonzero(p2>0)[0]: g.add([int(i)],float(p2[i]),'REPLACE')
    m=o.modifiers.new('cl','CLOTH'); c=m.settings; c.quality=9; c.mass=.16; c.tension_stiffness=c.compression_stiffness=14; c.shear_stiffness=4; c.bending_stiffness=.35; c.tension_damping=c.compression_damping=6; c.air_damping=2; c.vertex_group_mass='pin'; c.pin_stiffness=2; c.shrink_min=shr; c.time_scale=1
    m.collision_settings.distance_min=.005; m.collision_settings.collision_quality=4; m.point_cache.frame_start=1; m.point_cache.frame_end=30
    for fr in range(1,30): sc.frame_set(fr)
    ev=o.evaluated_get(bpy.context.evaluated_depsgraph_get()); co=np.zeros(len(V2_)*3); ev.data.vertices.foreach_get('co',co); Y=back(co); print(kind,sex,'base',len(V),'l1',len(V1),'l2',len(Y),'moved %.3f'%np.linalg.norm(Y-V2_,axis=1).mean(),'y',Y[:,1].min().round(3),Y[:,1].max().round(3),flush=True)
    import push; Y=push.out(Y,F2,X[useB],BFi,.006 if kind=='jersey' else .004); print('pushed',push.n)
    if kind=='shorts': # each leg stays on its own side of the middle
        cr=.755; sd=np.sign(V[:,0]); k=np.clip((cr-V[:,1])/.03,0,1); lo_=.004+.012*np.clip((cr-V[:,1])/.12,0,1); Y[:,0]=np.where((k>0)&(sd!=0),sd*np.maximum(Y[:,0]*sd,lo_*k),Y[:,0])
    np.savez(f'out/{kind}_{sex}.npz',base=V,Y=Y,F1=np.array([q if len(q)==4 else q+[q[2]] for q in F1]),F2=np.array([q if len(q)==4 else q+[q[2]] for q in F2]),n0=len(V),n1=len(V1),w=w2,start=V2_)
