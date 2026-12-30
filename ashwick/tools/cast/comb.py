"""python3 comb.py: hair is hundreds of loose strands, and lit one by one they look like broken glass. This bends the
normals of every strand on a head toward the shape of the whole head, so it takes light as one mass. Safe to run twice."""
import sys, os, json, struct, glob, numpy as np
G=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','assets','models'); C={5126:np.float32,5121:np.uint8,5123:np.uint16,5125:np.uint32}; K={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
for path in ([f'{G}/{n}.glb' for n in sys.argv[1:]] or sorted(glob.glob(f'{G}/*.glb'))):
    d=bytearray(open(path,'rb').read()); l=struct.unpack('<I',d[12:16])[0]; j=json.loads(bytes(d[20:20+l])); o=28+l
    if not j.get('skins') or 'head' not in [j['nodes'][x].get('name') for x in j['skins'][0]['joints']]: continue
    def ac(i): a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; return np.frombuffer(d,C[a['componentType']],a['count']*K[a['type']],o+v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],-1)
    pr=j['meshes'][0]['primitives'][0]; at=pr['attributes']
    if 'indices' not in pr or 'WEIGHTS_0' not in at: continue
    P=ac(at['POSITION']).astype(float); N=ac(at['NORMAL']); T=ac(pr['indices']).astype(int).reshape(-1,3); W=ac(at['WEIGHTS_0']); W=W/(255. if W.dtype==np.uint8 else 1.); J=ac(at['JOINTS_0']); nm=[j['nodes'][x].get('name') for x in j['skins'][0]['joints']]
    w=np.unique(np.round(P,5),axis=0,return_inverse=True)[1].ravel(); par=list(range(w.max()+1))
    def f(x):
        while par[x]!=x: par[x]=par[par[x]]; x=par[x]
        return x
    for t in w[T]: a=f(t[0]); par[f(t[1])]=a; par[f(t[2])]=a
    r=np.array([f(x) for x in w]); ids,ct=np.unique(r[T[:,0]],return_counts=True); hw=(np.isin(J,[i for i,x in enumerate(nm) if x in('head','hair1','hair2','jaw')])*W).sum(1); L=[]
    for i,c in zip(ids,ct):
        if c>60: continue
        q=np.where(r==i)[0]
        if hw[q].mean()<.9 or len(q)<5: continue
        e=np.linalg.svd(P[q]-P[q].mean(0),compute_uv=False)
        if e[0]>2.2*e[1]: L.append(q)
    if len(L)<25: continue
    q=np.concatenate(L); top=P[q][:,1].max(); c=np.median(P[q],0); c[1]=top-.13; v=P[q]-c; v[:,1]=np.where(v[:,1]<0,v[:,1]*.25,v[:,1]) # below the crown it hangs: light it like a column
    v/=np.linalg.norm(v,axis=1,keepdims=True)+1e-9; n=N[q]*.18+v; n/=np.linalg.norm(n,axis=1,keepdims=True)+1e-9; a=j['accessors'][at['NORMAL']]; b=j['bufferViews'][a['bufferView']]; M=N.copy(); M[q]=n.astype(np.float32)
    s=o+b.get('byteOffset',0)+a.get('byteOffset',0); d[s:s+M.nbytes]=M.tobytes(); open(path,'wb').write(d); print(os.path.basename(path),len(L),'strands')
