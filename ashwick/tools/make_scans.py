"""Scanned props from Poly Haven (CC0), slimmed for phones: assets/models/<name>.glb + assets/tex/scan_<name>.webp
needs gltf-transform:  GT=/path/to/gltf-transform python3 make_scans.py [name ...]"""
import os,sys,json,struct,subprocess,numpy as np
from multiprocessing import Pool
from PIL import Image
from make_textures import files,get,K,O
from make_models import glb,rotm
GT=os.environ.get('GT','gltf-transform')
# name: (source, triangles, size in metres (longest side), rotation, brightness, saturation, texture size)
L=dict(rock0=('rock_07',420,2.1,(0,0,0),.75,.45,512),rock1=('rock_09',420,2.1,(0,0,0),1.1,.5,512),rock2=('namaqualand_boulder_02',650,3.6,(0,0,0),.62,.35,512),rock3=('namaqualand_boulder_05',650,3.4,(0,0,0),.62,.35,512),
 stump=('tree_stump_01',650,1.7,(0,0,0),.9,.7,512),log=('dead_tree_trunk',700,4.6,(0,0,0),1.,.8,512),roots=('root_cluster_01',900,3.2,(0,0,0),.6,.5,512),barrel=('wine_barrel_01',420,1.05,(0,0,0),.75,.75,256),crate=('wooden_crate_01',260,.95,(0,0,0),.7,.65,256),
 bucket=('wooden_bucket_01',400,.5,(0,0,0),.75,.7,256),lantern=('wooden_lantern_01',500,.62,(0,0,0),.9,.7,256),chest=('treasure_chest',1300,1.35,(0,0,0),.95,.8,512),statue=('gothic_statue',1700,2.5,(0,0,0),1,.0,512))
def job(n):
    src,tris,size,rot,br,sat,ts=L[n]; tris=int(tris*1.6); ts*=2; g=files(src)['gltf']['1k']['gltf']; d=f'{K}/{src}_g'; a=get(g['url'],f'{d}/{src}.gltf'); im={}
    for k,v in g['include'].items():
        if os.path.exists(f'{d}/{k}') and os.path.getsize(f'{d}/{k}')<2000 and k.endswith(('jpg','png')): os.remove(f'{d}/{k}') # placeholders from an older version
        get(v['url'],f'{d}/{k}')
    J=json.load(open(a)); tot=sum(J['accessors'][p['indices']]['count']//3 for m in J['meshes'] for p in m['primitives']); w=f'{d}/w.glb'; o=f'{d}/s.glb'
    subprocess.run([GT,'weld',a,w],check=True,stdout=subprocess.DEVNULL); subprocess.run([GT,'simplify',w,o,'--ratio',str(min(1,tris/tot)),'--error','0.2'],check=True,stdout=subprocess.DEVNULL)
    B=open(o,'rb').read(); jl=struct.unpack('<I',B[12:16])[0]; J=json.loads(B[20:20+jl]); D=B[28+jl:]
    def rd(i):
        A=J['accessors'][i]; v=J['bufferViews'][A['bufferView']]; t={5121:np.uint8,5123:np.uint16,5125:np.uint32,5126:np.float32}[A['componentType']]; c={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[A['type']]; st=v.get('byteStride',0); off=v.get('byteOffset',0)+A.get('byteOffset',0); sz=np.dtype(t).itemsize
        if st and st!=c*sz: return np.stack([np.frombuffer(D,t,c,off+st*k) for k in range(A['count'])])
        return np.frombuffer(D,t,c*A['count'],off).reshape(-1,c)
    V,N,U,F,T=[],[],[],[],[]; b=0; mats=[]
    def walk(i,M):
        nonlocal b; q=J['nodes'][i]; m=np.eye(4)
        if 'matrix' in q: m=np.array(q['matrix']).reshape(4,4).T
        else:
            x,y,z,ww=q.get('rotation',(0,0,0,1)); R=np.array([[1-2*(y*y+z*z),2*(x*y-z*ww),2*(x*z+y*ww)],[2*(x*y+z*ww),1-2*(x*x+z*z),2*(y*z-x*ww)],[2*(x*z-y*ww),2*(y*z+x*ww),1-2*(x*x+y*y)]]); m[:3,:3]=R*np.array(q.get('scale',(1,1,1))); m[:3,3]=q.get('translation',(0,0,0))
        M=M@m
        if 'mesh' in q:
            for p in J['meshes'][q['mesh']]['primitives']:
                A=p['attributes']; mt=J['materials'][p['material']]['name']; 
                if 'glass' in mt.lower(): continue
                v=rd(A['POSITION'])@M[:3,:3].T+M[:3,3]; nn=rd(A['NORMAL'])@np.linalg.inv(M[:3,:3]); V.append(v); N.append(nn/(np.linalg.norm(nn,axis=1,keepdims=True)+1e-9)); U.append(rd(A['TEXCOORD_0'])); F.append(rd(p['indices']).reshape(-1,3).astype(int)+b); b+=len(v)
        for c in q.get('children',[]): walk(c,M)
    for i in J['scenes'][0]['nodes']: walk(i,np.eye(4))
    V,N,U,F=map(np.concatenate,(V,N,U,F)); R=rotm(rot); V=V@R.T; N=N@R.T; lo,hi=V.min(0),V.max(0); V=(V-[(lo[0]+hi[0])/2,lo[1],(lo[2]+hi[2])/2])*size/(hi-lo).max(); U=U-np.floor(U.min(0)) if U.min()<-.01 else U
    glb(n,V,F,N,np.ones((len(V),4)),uv=U,uv2=np.tile([-2.,0],(len(V),1)),mat='ashwick_scan')
    inc=sorted(k for k in g['include'] if 'diff' in k and 'glass' not in k); a=np.asarray(Image.open(f'{d}/{inc[0]}').convert('RGB').resize((ts,ts),Image.LANCZOS),float)/255; ao=[k for k in g['include'] if k.replace('arm','diff')==inc[0]]
    if n=='statue': a=np.full_like(a,.42)
    if ao: x=np.asarray(Image.open(f'{d}/{ao[0]}').convert('RGB').resize((ts,ts),Image.LANCZOS),float)/255; a=a*(.35+.65*x[...,:1])*(1 if n!='statue' else .6+.8*x[...,1:2])
    a=a.mean(-1,keepdims=True)*(1-sat)+a*sat; Image.fromarray((a*br*255).clip(0,255).astype(np.uint8)).save(f'{O}/scan_{n}.webp',quality=88); nm=[k for k in g['include'] if k.replace('nor_gl','diff')==inc[0]]; nm and Image.open(f'{d}/{nm[0]}').convert('RGB').resize((ts,ts),Image.LANCZOS).save(f'{O}/scan_{n}_n.webp',quality=90); print(n,len(F),'tris',bool(nm),(hi-lo).round(2)*size/(hi-lo).max())
if __name__=='__main__':
    with Pool(4) as p: p.map(job,sys.argv[1:] or list(L),1)
