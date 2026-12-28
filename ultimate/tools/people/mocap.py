"""World joint tracks (y up, metres) from the CMU files, plus gait statistics."""
import glb,numpy as np
from scipy.spatial.transform import Rotation as Ro
def tracks(f):
    j,acc=glb.load(f); N=j['nodes']; an=j['animations'][0]; T=acc(an['samplers'][0]['input'])[:,0]; n=len(T); par={c:i for i,x in enumerate(N) for c in x.get('children',[])}; L={}
    for i,x in enumerate(N): L[i]=[np.tile(x.get('translation',[0,0,0]),(n,1)).astype(float),np.tile(x.get('rotation',[0,0,0,1]),(n,1)).astype(float)]
    for c in an['channels']:
        s=an['samplers'][c['sampler']]; t=acc(s['input'])[:,0]; v=acc(s['output']); k=c['target']['path']; i=c['target']['node']
        if k=='scale': continue
        if len(t)!=n: ix=np.clip(np.searchsorted(t,T),0,len(t)-1); v=v[ix]
        L[i][0 if k=='translation' else 1]=v.astype(float)
    W={}
    def w(i):
        if i in W: return W[i]
        R=Ro.from_quat(L[i][1]); p=L[i][0]
        if i in par: P,PR=w(par[i]); W[i]=(P+PR.apply(p),PR*R)
        else: W[i]=(p,R)
        return W[i]
    out={N[i].get('name'):w(i) for i in range(len(N)) if N[i].get('name')}; return T,{k:v[0] for k,v in out.items()},{k:v[1] for k,v in out.items()}
if __name__=='__main__':
    import glob,sys
    for f in sorted(glob.glob('mo/*.glb')):
        T,P,R=tracks(f); h=P['pelvis']; v=np.gradient(h,T,axis=0); print(f[3:-4],'n',len(T),'dur',round(T[-1],2),'speed',np.hypot(v[:,0],v[:,2]).round(1)[::max(1,len(T)//10)].tolist(),'hipY',h[:,1].mean().round(2),'foot',P['foot_l'][:,1].min().round(2))
    print(sorted(P))
