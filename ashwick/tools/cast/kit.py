"""Reads parts of the CC0 megakits (Quaternius) as plain arrays: P, N, U, I and the material each face wears."""
import json, os, glob, base64, numpy as np
Q=os.environ.get('KITS','/tmp/claude-0/s/533853208752/scratchpad/q'); C={5126:np.float32,5121:np.uint8,5123:np.uint16,5125:np.uint32}; K={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
FILES={os.path.basename(f)[:-5]:f for d in('stylized_nature','medieval_village','fantasy_props') for f in glob.glob(f'{Q}/x_{d}_megakitstandard/**/*.gltf',recursive=True)}
_c={}
def qm(q): x,y,z,w=q; return np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
def part(n):
    if n in _c: return _c[n]
    f=FILES[n]; j=json.load(open(f)); B=[]
    for b in j['buffers']: u=b['uri']; B.append(base64.b64decode(u.split(',')[1]) if u.startswith('data:') else open(os.path.join(os.path.dirname(f),os.path.basename(u.replace('%20',' '))),'rb').read())
    def ac(i):
        a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; t=np.dtype(C[a['componentType']]); k=K[a['type']]; o=v.get('byteOffset',0)+a.get('byteOffset',0); st=v.get('byteStride',0) or t.itemsize*k; r=np.ndarray((a['count'],k),t,B[v['buffer']],o,(st,t.itemsize)).copy()
        return r/np.iinfo(t).max if a.get('normalized') else r
    out=[]; nd=j['nodes']
    def go(i,M,T):
        q=nd[i]; m=qm(q.get('rotation',[0,0,0,1]))*np.array(q.get('scale',[1,1,1.])); M2=M@m; T2=M@np.array(q.get('translation',[0,0,0.]))+T
        if 'mesh' in q:
            for p in j['meshes'][q['mesh']]['primitives']:
                a=p['attributes']; P=ac(a['POSITION'])@M2.T+T2; N=ac(a['NORMAL'])@np.linalg.inv(M2); N/=np.linalg.norm(N,axis=1,keepdims=True)+1e-9; U=ac(a['TEXCOORD_0']) if 'TEXCOORD_0' in a else np.zeros((len(P),2)); I=ac(p['indices']).ravel().astype(int); out.append((P,N,U,I,j['materials'][p['material']]['name'] if 'material' in p else 'none'))
        for c in q.get('children',[]): go(c,M2,T2)
    for r in j['scenes'][j.get('scene',0)]['nodes']: go(r,np.eye(3),np.zeros(3))
    _c[n]=out; return out
if __name__=='__main__':
    import collections; mats=collections.Counter()
    for n in sorted(FILES):
        p=part(n); P=np.concatenate([x[0] for x in p]); a,b=P.min(0),P.max(0); t=sum(len(x[3]) for x in p)//3; mats.update(x[4] for x in p); print(n,t,'x%.1f:%.1f y%.1f:%.1f z%.1f:%.1f'%(a[0],b[0],a[1],b[1],a[2],b[2]),'/'.join(dict.fromkeys(x[4].replace('MI_','') for x in p)))
    print(mats)
