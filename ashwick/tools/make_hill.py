"""The one stone every hill is built from (world/massif.gd): Poly Haven rock_07 and rock_face_04, both CC0.
usage: make_hill.py <folder with rock_07.gltf> <folder with rock_face_04_d.jpg and _h.jpg> <gltf-transform>"""
import sys,os,json,struct,subprocess,tempfile,numpy as np
from PIL import Image,ImageFilter
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from make_models import glb
A,T,GT=sys.argv[1:4]; w=tempfile.mkdtemp()
# geometry only, squared off to a cube two units across, so an instance's scale is simply its half size
j=json.load(open(f'{A}/rock_07.gltf')); D=open(f'{A}/rock_07.bin','rb').read(); p=j['meshes'][0]['primitives'][0]
def rd(J,B,i):
    a=J['accessors'][i]; v=J['bufferViews'][a['bufferView']]; t={5123:np.uint16,5125:np.uint32,5126:np.float32}[a['componentType']]; n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]; z=np.dtype(t).itemsize; st=v.get('byteStride',0) or n*z; o=v.get('byteOffset',0)+a.get('byteOffset',0)
    return np.stack([np.frombuffer(B,t,n,o+st*k) for k in range(a['count'])])
V=rd(j,D,p['attributes']['POSITION']).astype(float); F=rd(j,D,p['indices']).reshape(-1,3).astype(int)
_,i,inv=np.unique(np.round(V,6),axis=0,return_index=True,return_inverse=True); V=V[i]; F=inv.reshape(-1)[F]; F=F[(F[:,0]!=F[:,1])&(F[:,1]!=F[:,2])&(F[:,0]!=F[:,2])]
V-=(V.max(0)+V.min(0))/2; V/=np.abs(V).max(0)
def nrm(V,F):
    n=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); N=np.zeros_like(V); [np.add.at(N,F[:,k],n) for k in range(3)]; return N/(np.linalg.norm(N,axis=1,keepdims=True)+1e-12)
P=V.astype(np.float32).tobytes(); I=F.astype(np.uint32).tobytes(); g=dict(asset=dict(version='2.0'),scene=0,scenes=[dict(nodes=[0])],nodes=[dict(mesh=0)],meshes=[dict(primitives=[dict(attributes=dict(POSITION=0),indices=1)])],buffers=[dict(byteLength=len(P+I))],bufferViews=[dict(buffer=0,byteOffset=0,byteLength=len(P)),dict(buffer=0,byteOffset=len(P),byteLength=len(I))],
 accessors=[dict(bufferView=0,componentType=5126,count=len(V),type='VEC3',min=V.min(0).tolist(),max=V.max(0).tolist()),dict(bufferView=1,componentType=5125,count=F.size,type='SCALAR')])
J=json.dumps(g).encode(); J+=b' '*(-len(J)%4); B=P+I; open(f'{w}/a.glb','wb').write(struct.pack('<III',0x46546C67,2,28+len(J)+len(B))+struct.pack('<II',len(J),0x4E4F534A)+J+struct.pack('<II',len(B),0x4E4942)+B)
subprocess.run([GT,'simplify',f'{w}/a.glb',f'{w}/b.glb','--ratio',str(620/len(F)),'--error','0.2'],check=True,stdout=subprocess.DEVNULL)
B=open(f'{w}/b.glb','rb').read(); jl=struct.unpack('<I',B[12:16])[0]; j=json.loads(B[20:20+jl]); D=B[28+jl:]; p=j['meshes'][0]['primitives'][0]; V=rd(j,D,p['attributes']['POSITION']).astype(float); F=rd(j,D,p['indices']).reshape(-1,3).astype(int)
glb('hillstone',V,F,nrm(V,F),np.ones((len(V),4)),uv=np.zeros((len(V),2)),uv2=np.zeros((len(V),2))); print(len(F),'triangles',len(V),'points')
# red: light and dark, evened out so it can be tinted; green: height
d=Image.open(f'{T}/rock_face_04_d.jpg').convert('RGB'); a=np.asarray(d,float)/255; L=a@[.3,.5,.2]; sat=a.max(2)-a.min(2); L=np.clip(L,0,np.percentile(L,96))
wrap=np.tile(L,(3,3)); lo=np.asarray(Image.fromarray((wrap*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(90)),float)[1024:2048,1024:2048]/255; L=np.clip(.5+(L-lo)*2.6,0,1); h=np.asarray(Image.open(f'{T}/rock_face_04_h.jpg').convert('L'),float)/255; h=(h-h.min())/np.ptp(h)
Image.fromarray((np.dstack([L,h,h*0])*255).astype(np.uint8)).save(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../assets/tex/hill.webp'),quality=88)
