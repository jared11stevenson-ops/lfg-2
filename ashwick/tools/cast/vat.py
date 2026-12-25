"""python3 vat.py name...: turns a baked horde creature into a mesh plus a table of poses (walk, atk, fall), so one draw call can animate hundreds.
Writes <name>.crowd: header [verts, indices, walk frames, atk frames, fall frames], uv, index, then per frame positions and normals (float32)."""
import sys, os, json, struct, numpy as np; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import motion as M
OUT=os.environ.get('OUT','/tmp/claude-0/s/533853208752/scratchpad/cast'); G=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','assets','cast')
FR=dict(walk=16,atk=10,fall=6)
for n in sys.argv[1:]:
    d=open(f'{OUT}/{n}.glb','rb').read(); l=struct.unpack('<I',d[12:16])[0]; j=json.loads(d[20:20+l]); B=d[28+l:]; C={5126:np.float32,5121:np.uint8,5125:np.uint32}; K={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
    def ac(i): a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; return np.frombuffer(B,C[a['componentType']],a['count']*K[a['type']],v['byteOffset']).reshape(a['count'],-1)
    pr=j['meshes'][0]['primitives'][0]; at=pr['attributes']; P=ac(at['POSITION']).astype(float); N=ac(at['NORMAL']).astype(float); U=ac(at['TEXCOORD_0']); J=ac(at['JOINTS_0']).astype(int); W=ac(at['WEIGHTS_0']).astype(float); I=ac(pr['indices']).ravel(); nd=j['nodes']; par={c:i for i,q in enumerate(nd) for c in q.get('children',[])}; IB=ac(j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1).astype(float); JN=j['skins'][0]['joints']; out=[];cnt=[]
    for k,f in FR.items():
        a=next(x for x in j['animations'] if x['name']==k); tr={}
        for c in a['channels']: s=a['samplers'][c['sampler']]; tr[(c['target']['node'],c['target']['path'])]=(ac(s['input'])[:,0].astype(float),ac(s['output']).astype(float))
        T=max(t[-1] for t,_ in tr.values()); cnt.append(f)
        for i in range(f):
            t=T*(i/f if k=='walk' else i/(f-1)); w={}
            def wm(x):
                if x in w: return w[x]
                m=np.eye(4); q=nd[x]; r=np.array(q.get('rotation',[0,0,0,1.])); o=np.array(q.get('translation',[0,0,0.]))
                if (x,'rotation') in tr: a_,b_=tr[(x,'rotation')]; e=np.clip(np.searchsorted(a_,t)-1,0,len(a_)-2); u=np.array([(t-a_[e])/(a_[e+1]-a_[e])]).clip(0,1); r=M.slerp(b_[e:e+1],b_[e+1:e+2],u)[0]
                if (x,'translation') in tr: a_,b_=tr[(x,'translation')]; o=np.array([np.interp(t,a_,b_[:,z]) for z in range(3)])
                m[:3,:3]=M.qm(r[None])[0]; m[:3,3]=o
                if x in par: m=wm(par[x])@m
                w[x]=m; return m
            S=np.stack([wm(x) for x in JN])@IB; X=(S[J]*W[...,None,None]).sum(1); p=np.einsum('vij,vj->vi',X[:,:3,:3],P)+X[:,:3,3]; q=np.einsum('vij,vj->vi',X[:,:3,:3],N); q/=np.linalg.norm(q,axis=1,keepdims=True)+1e-9
            p[:,[0,2]]-=0; out.append(np.c_[p,q].astype(np.float32))
    lo=min(o[:,1].min() for o in out[:FR['walk']])
    for o in out: o[:,1]-=lo # soles on the ground
    open(f'{G}/{n}.crowd','wb').write(struct.pack('<5i',len(P),len(I),*cnt)+U.astype(np.float32).tobytes()+I.astype(np.int32).tobytes()+b''.join(o.tobytes() for o in out)); print(n,'verts',len(P),'tris',len(I)//3,'size',[round(float(x),2) for x in out[0][:,:3].max(0)-out[0][:,:3].min(0)])
