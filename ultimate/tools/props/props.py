"""Stand every generated prop upright, thin it out, and pack them all into one script file."""
import trimesh,numpy as np,json,base64,sys,fast_simplification as fs; from scipy.spatial import cKDTree; from scipy import ndimage as nd
OUT=sys.argv[1]; buf=bytearray(); M={}
def add(a):
    while len(buf)%4: buf.append(0)
    o=len(buf); buf.extend(a.tobytes()); return o
def put(n,V,F,C):
    N=np.zeros_like(V); fn=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); [np.add.at(N,F[:,k],fn) for k in range(3)]; N/=np.maximum(np.linalg.norm(N,axis=1),1e-9)[:,None]
    lo,hi=V.min(0),V.max(0); assert len(V)<65536
    M[n]=dict(n=len(V),t=len(F)*3,lo=lo.round(4).tolist(),hi=hi.round(4).tolist(),p=add(((V-lo)/(hi-lo)*65535).round().astype('<u2')),q=add((N*127).round().astype('i1')),c=add((np.clip(C,0,1)*255).round().astype('u1')),i=add(F.astype('<u2'))); print(n,'verts',len(V),'tris',len(F),'size',(hi-lo).round(2))
AI=dict(bag=('bag-3',.52,2600,None),cooler=('cooler-4',.62,1900,None),truck=('truck-5',3.1,9000,None),chair=('chair-2',1.0,3000,None),icecart=('van-6',2.5,6500,None),lounger=('lounger-2',2.5,5000,None),tower=('tower-3',4.6,6000,None),buggy=('cart-5',1.95,5500,None),trophy=('trophy-2',.72,4200,None))
for n,(f,h,t,th) in AI.items():
    m=trimesh.load(f'mesh/{f}.ply',process=False); V=np.asarray(m.vertices,float); F=np.asarray(m.faces); C=np.asarray(m.visual.vertex_colors)[:,:3]/255.
    lab=trimesh.graph.connected_component_labels(m.edges_unique,node_count=len(V)); sz=np.bincount(lab); keep=sz[lab]>max(80,.004*len(V)); F=F[keep[F].all(1)]
    fn=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); A=np.linalg.norm(fn,axis=1); fn/=np.maximum(A,1e-12)[:,None]
    def rot(a): c,s=np.cos(a),np.sin(a); return np.array([[c,0,s],[0,1,0],[-s,0,c]])
    best=max(np.radians(np.arange(-42,12,1.)),key=lambda a:(A*np.abs(fn@rot(a)[2])**24).sum()); 
    V=V@rot(best).T; V2,F2=fs.simplify(V.astype(np.float32),F.astype(np.int32),target_count=t); d,i=cKDTree(V).query(V2,k=6); c=C[i].mean(1)
    if n!='trophy': g=c.mean(1,keepdims=True); c=np.clip((g+(c-g)*1.45)*1.28,0,1)
    V2=V2[:,[1,2,0]]; V2-=[(V2[:,0].min()+V2[:,0].max())/2,V2[:,1].min(),(V2[:,2].min()+V2[:,2].max())/2]; V2*=h/V2[:,1].max(); print('tilt',round(np.degrees(best)),end=' '); put(n,V2,F2[:,[0,1,2]],c)
for n,f in dict(bench='painted_wooden_bench',table='wooden_picnic_table',lamp='street_lamp_01').items():
    s=trimesh.load(f'../ph/m/{f}/{f}.gltf'); P=[];Q=[];K=[];o=0
    for g in s.dump(): 
        im=g.visual.material.baseColorTexture.convert('RGB'); a=np.asarray(im,float)/255; a=nd.uniform_filter(a,(9,9,1)); uv=g.visual.uv; x=(uv[:,0]%1*(a.shape[1]-1)).astype(int); y=((1-uv[:,1]%1)*(a.shape[0]-1)).astype(int); P.append(g.vertices); Q.append(np.asarray(g.faces)+o); K.append(a[y,x]); o+=len(g.vertices)
    V,F,C=np.vstack(P),np.vstack(Q),np.vstack(K); 
    if len(F)>5000: V2,F2=fs.simplify(V.astype(np.float32),F.astype(np.int32),target_count=4000); C=C[cKDTree(V).query(V2)[1]]; V,F=V2.astype(float),F2
    V=V-[(V[:,0].min()+V[:,0].max())/2,V[:,1].min(),(V[:,2].min()+V[:,2].max())/2]; put(n,V,F,C)
open(OUT,'w').write('// Sideline props. Most were drawn from a sentence by an open image model and turned into 3D by TripoSR (see README.md); the bench, table and lamp are Poly Haven scans.\nexport const PROPS = '+json.dumps(M)+';\nexport const DATA = "'+base64.b64encode(bytes(buf)).decode()+'";\n'); print(len(buf)*4//3//1000,'kB')
