"""The stones a landscape is built from (world/massif.gd), all Poly Haven, CC0: shape only, the surface is laid on in the game.
Every piece is squared to a cube two units across, so an instance's scale is its half size. Faces look along +z with their beds level.
usage: GT=/path/to/gltf-transform python3 make_kit.py      (downloads into tools/.cache)"""
import os,json,struct,subprocess,tempfile,numpy as np
from make_textures import files,get,K
from make_models import glb
GT=os.environ.get('GT','gltf-transform')
def rd(J,B,i):
    a=J['accessors'][i]; v=J['bufferViews'][a['bufferView']]; t={5121:np.uint8,5123:np.uint16,5125:np.uint32,5126:np.float32}[a['componentType']]; n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]; z=np.dtype(t).itemsize; st=v.get('byteStride',0) or n*z; o=v.get('byteOffset',0)+a.get('byteOffset',0)
    return np.lib.stride_tricks.as_strided(np.frombuffer(B,np.uint8)[o:],(a['count'],n*z),(st,1)).copy().view(t).reshape(-1,n)
def load(src):
    g=files(src)['gltf']['1k']['gltf']; d=f'{K}/{src}_g'; p=get(g['url'],f'{d}/{src}.gltf'); J=json.load(open(p)); b=J['buffers'][0]['uri']; B=open(get(g['include'][b]['url'],f'{d}/{b}'),'rb').read(); V=[];F=[];n=0
    for m in J['meshes']:
        for q in m['primitives']: v=rd(J,B,q['attributes']['POSITION']).astype(float); V.append(v); F.append(rd(J,B,q['indices']).reshape(-1,3).astype(int)+n); n+=len(v)
    return np.concatenate(V),np.concatenate(F)
def weld(V,F):
    _,i,inv=np.unique(np.round(V/np.ptp(V,0).max(),5),axis=0,return_index=True,return_inverse=True); V=V[i]; F=inv.reshape(-1)[F]; return V,F[(F[:,0]!=F[:,1])&(F[:,1]!=F[:,2])&(F[:,0]!=F[:,2])]
def slim(V,F,tris):
    V,F=weld(V,F); w=tempfile.mkdtemp(); P=V.astype(np.float32).tobytes(); I=F.astype(np.uint32).tobytes()
    g=dict(asset=dict(version='2.0'),scene=0,scenes=[dict(nodes=[0])],nodes=[dict(mesh=0)],meshes=[dict(primitives=[dict(attributes=dict(POSITION=0),indices=1)])],buffers=[dict(byteLength=len(P+I))],bufferViews=[dict(buffer=0,byteOffset=0,byteLength=len(P)),dict(buffer=0,byteOffset=len(P),byteLength=len(I))],
     accessors=[dict(bufferView=0,componentType=5126,count=len(V),type='VEC3',min=V.min(0).tolist(),max=V.max(0).tolist()),dict(bufferView=1,componentType=5125,count=F.size,type='SCALAR')])
    J=json.dumps(g).encode(); J+=b' '*(-len(J)%4); B=P+I; open(f'{w}/a.glb','wb').write(struct.pack('<III',0x46546C67,2,28+len(J)+len(B))+struct.pack('<II',len(J),0x4E4F534A)+J+struct.pack('<II',len(B),0x4E4942)+B)
    subprocess.run([GT,'simplify',f'{w}/a.glb',f'{w}/b.glb','--ratio',str(min(1,tris/len(F))),'--error','0.35'],check=True,stdout=subprocess.DEVNULL)
    B=open(f'{w}/b.glb','rb').read(); jl=struct.unpack('<I',B[12:16])[0]; j=json.loads(B[20:20+jl]); D=B[28+jl:]; p=j['meshes'][0]['primitives'][0]; return weld(rd(j,D,p['attributes']['POSITION']).astype(float),rd(j,D,p['indices']).reshape(-1,3).astype(int))
def nrm(V,F):
    n=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); N=np.zeros_like(V); [np.add.at(N,F[:,k],n) for k in range(3)]; return N/(np.linalg.norm(N,axis=1,keepdims=True)+1e-12)
def cube(V): V=V-(V.max(0)+V.min(0))/2; return V/np.abs(V).max(0)
def light(V,F): # red: how much sky each corner sees past its own stone. green: 0 in a fold, 1 on an edge that sticks out
    N=nrm(V,F); r=np.random.default_rng(1); d=r.normal(size=(56,3)); d/=np.linalg.norm(d,axis=1,keepdims=True); A,E1,E2=V[F[:,0]],V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]; ao=np.ones(len(V)); cv=np.zeros(len(V)); m=np.zeros(len(V))
    for i in range(len(V)):
        q=d+N[i]*1.02; q/=np.linalg.norm(q,axis=1,keepdims=True); o=V[i]+N[i]*.02; p=np.cross(q[:,None],E2[None]); t=(p*E1).sum(-1); t=np.where(np.abs(t)<1e-9,1e-9,t); s=o-A; u=(p*s).sum(-1)/t; w=np.cross(s,E1); v=(q@w.T)/t; z=(w*E2).sum(-1)/t; ao[i]=1-((u>=0)&(v>=0)&(u+v<=1)&(z>.01)&(z<1.1)).any(1).mean()
    for a,b in((0,1),(1,2),(2,0)):
        e=V[F[:,b]]-V[F[:,a]]; l=np.linalg.norm(e,axis=1)+1e-9; np.add.at(cv,F[:,a],-(e*N[F[:,a]]).sum(1)/l); np.add.at(m,F[:,a],1); np.add.at(cv,F[:,b],(e*N[F[:,b]]).sum(1)/l); np.add.at(m,F[:,b],1)
    return np.stack([ao,np.clip(.5+cv/np.maximum(m,1)*1.1,0,1),0*ao,0*ao+1],1)
def out(n,V,F): glb(n,V,F,nrm(V,F),light(V,F),uv=np.zeros((len(V),2)),uv2=np.zeros((len(V),2))); print(n,len(F),'triangles')
if __name__=='__main__':
    for n,src,t in(('k_face0','rock_face_01',1700),('k_face1','rock_face_02',1700)):
        V,F=load(src); a=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]).sum(0); print(src,len(F),'size',np.ptp(V,0).round(2),'looks',(a/np.linalg.norm(a)).round(2)); y=np.arctan2(a[0],a[2]); c,s=np.cos(-y),np.sin(-y); V=V@np.array([[c,0,s],[0,1,0],[-s,0,c]]).T; V,F=slim(V,F,t); out(n,cube(V),F)
    V,F=load('rock_09'); print('rock_09',np.ptp(V,0).round(3)); V,F=slim(V,F,680); out('k_slab',cube(V),F)
    V,F=load('namaqualand_boulder_05'); V,F=slim(V,F,460); B=(cube(V),F); out('k_round',*B)
    V,F=slim(*load('rock_07'),1000); out('hillstone',cube(V),F)
    a=slim(*load('rock_07'),44); b=slim(*load('namaqualand_boulder_05'),44); r=np.random.default_rng(4); W=[];G=[];n=0 # a spill of broken stone, thick in the middle
    for i in range(15):
        v,f=(a,b)[i%4==3]; q=np.linalg.qr(r.normal(size=(3,3)))[0]; q*=np.sign(np.linalg.det(q)); d=np.sqrt(r.random()); t=r.random()*6.283; z=(.36-.2*d)*r.uniform(.6,1.15); W.append(cube(v)@q.T*z*np.array([1,.8,1])+[np.cos(t)*d*.8,z*.35,np.sin(t)*d*.8]); G.append(f+n); n+=len(v)
    out('k_scree',np.concatenate(W),np.concatenate(G))
