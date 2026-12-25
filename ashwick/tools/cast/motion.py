"""Motion: Quaternius' CC0 Universal Animation Libraries carried over to the game's skeleton (bind pose = rest, every rest rotation identity)."""
import json, struct, numpy as np, os
Q=os.environ.get('UAL','/tmp/claude-0/s/533853208752/scratchpad/q')
SRC=[Q+'/universal_animation_library_2standard/Universal Animation Library 2 [Standard]/Unreal-Godot/UAL2_Standard.glb',Q+'/universal_animation_librarystandard/Animation Library[Standard]/Godot/AnimationLibrary_Godot_Standard.glb']
def qm(q):
    x,y,z,w=q[...,0],q[...,1],q[...,2],q[...,3]
    return np.stack([1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w),2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w),2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)],-1).reshape(q.shape[:-1]+(3,3))
def mq(m):
    m=np.asarray(m); w=np.sqrt(np.maximum(0,1+m[...,0,0]+m[...,1,1]+m[...,2,2]))/2; x=np.sqrt(np.maximum(0,1+m[...,0,0]-m[...,1,1]-m[...,2,2]))/2; y=np.sqrt(np.maximum(0,1-m[...,0,0]+m[...,1,1]-m[...,2,2]))/2; z=np.sqrt(np.maximum(0,1-m[...,0,0]-m[...,1,1]+m[...,2,2]))/2
    x=np.copysign(x,m[...,2,1]-m[...,1,2]); y=np.copysign(y,m[...,0,2]-m[...,2,0]); z=np.copysign(z,m[...,1,0]-m[...,0,1]); q=np.stack([x,y,z,w],-1); return q/np.linalg.norm(q,axis=-1,keepdims=True)
def slerp(a,b,t):
    d=(a*b).sum(-1,keepdims=True); b=np.where(d<0,-b,b); d=np.abs(d).clip(0,1); t=t[...,None] if np.ndim(t) else t; q=a*(1-t)+b*t; return q/np.linalg.norm(q,axis=-1,keepdims=True)
class Lib:
    def __init__(s,f):
        b=open(f,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; s.j=json.loads(b[20:20+n]); s.b=b[28+n:]; N=s.j['nodes']; s.par=[-1]*len(N)
        for i,q in enumerate(N):
            for c in q.get('children',[]): s.par[c]=i
        s.name={q.get('name'):i for i,q in enumerate(N)}; s.order=[]; seen=set()
        def go(i):
            if i in seen: return
            if s.par[i]>=0: go(s.par[i])
            seen.add(i); s.order.append(i)
        for i in range(len(N)): go(i)
        s.an={a['name']:a for a in s.j.get('animations',[])}
    def acc(s,i):
        a=s.j['accessors'][i]; v=s.j['bufferViews'][a['bufferView']]; k={'SCALAR':1,'VEC3':3,'VEC4':4}[a['type']]; o=v.get('byteOffset',0)+a.get('byteOffset',0); return np.frombuffer(s.b,'<f4',a['count']*k,o).reshape(-1,k).astype(float)
    def world(s,an,t):
        N=s.j['nodes']; T=np.array([q.get('translation',[0,0,0]) for q in N],float)[None].repeat(len(t),0); R=np.array([q.get('rotation',[0,0,0,1]) for q in N],float)[None].repeat(len(t),0); Sc=[np.array(q.get('scale',[1,1,1]),float) for q in N]
        a=s.an[an]
        for c in a['channels']:
            sm=a['samplers'][c['sampler']]; k=s.acc(sm['input'])[:,0]; v=s.acc(sm['output']); i=c['target']['node']; p=c['target']['path']
            if p=='scale': continue
            if len(k)==1: x=v[[0]].repeat(len(t),0)
            else:
                e=np.searchsorted(k,t,'right').clip(1,len(k)-1); f=((t-k[e-1])/(k[e]-k[e-1]+1e-9)).clip(0,1); x=slerp(v[e-1],v[e],f) if p=='rotation' else v[e-1]*(1-f[:,None])+v[e]*f[:,None]
            (R if p=='rotation' else T)[:,i]=x
        M=[None]*len(N); P=[None]*len(N); S=[None]*len(N)
        for i in s.order:
            m=qm(R[:,i]); q=s.par[i]
            if q<0: M[i]=m; P[i]=T[:,i]; S[i]=Sc[i].mean()
            else: M[i]=M[q]@m; P[i]=P[q]+np.einsum('tij,tj->ti',M[q],T[:,i]*S[q]); S[i]=S[q]*Sc[i].mean()
        return M,P
    def dur(s,an): return max(s.acc(q['input'])[-1,0] for q in s.an[an]['samplers'])
UE={'hips':'pelvis','spine':'spine_01','chest':'spine_03','neck':'neck_01','head':'Head'}
DF={'hips':'DEF-hips','spine':'DEF-spine.001','chest':'DEF-spine.003','neck':'DEF-neck','head':'DEF-head'}
for a,(u,d) in {'clav':('clavicle','shoulder'),'upArm':('upperarm','upper_arm'),'fore':('lowerarm','forearm'),'hand':('hand','hand'),'fing1':('middle_01','f_middle.01'),'fing2':('middle_02','f_middle.02'),'thumb':('thumb_02','thumb.02'),'thigh':('thigh','thigh'),'shin':('calf','shin'),'foot':('foot','foot'),'toe':('ball','toe')}.items():
    for s in 'LR': UE[a+s]=u+'_'+s.lower(); DF[a+s]=f'DEF-{d}.{s}'
NEXT={'hips':'spine','spine':'chest','chest':'neck','neck':'head'}
for s in 'LR': NEXT.update({'clav'+s:'upArm'+s,'upArm'+s:'fore'+s,'fore'+s:'hand'+s,'hand'+s:'fing1'+s,'fing1'+s:'fing2'+s,'thigh'+s:'shin'+s,'shin'+s:'foot'+s,'foot'+s:'toe'+s})
def swing(a,b):
    a=a/np.linalg.norm(a); b=b/np.linalg.norm(b); v=np.cross(a,b); c=a@b; k=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]); return np.eye(3)+k+k@k/(1+c+1e-9)
def euler(d): x,y,z=np.radians(d); cx,sx,cy,sy,cz,sz=np.cos(x),np.sin(x),np.cos(y),np.sin(y),np.cos(z),np.sin(z); return np.array([[cy,0,sy],[0,1,0],[-sy,0,cy]])@np.array([[1,0,0],[0,cx,-sx],[0,sx,cx]])@np.array([[cz,-sz,0],[sz,cz,0],[0,0,1]])
_l=[]
def libs():
    if not _l: _l.extend(Lib(f) for f in SRC)
    return _l
def clip(J,name,a=0.,b=1.,dur=None,n=None,add={},amp={},mirror=False,loop=False,lift=1.):
    """a part [a,b] of a library clip as (times, {bone: quats}, hip offsets). add: {bone: (x,y,z) degrees or f(u)}, amp: {bone: stronger}"""
    k=next(i for i,l in enumerate(libs()) if name in l.an); L=libs()[k]; mp=UE if k==0 else DF; D=L.dur(name); dur=dur or D*(b-a); n=n or max(4,int(round(dur*24))+1); u=np.linspace(0,1,n); t=(a+(b-a)*u)*D
    M0,P0=L.world('A_TPose',np.zeros(1)); M,P=L.world(name,t); W={}; order=[x for x in J if x!='root' and not x.startswith('_') and x in mp]
    flip=np.diag([-1.,1,1]); sw=lambda x:x[:-1]+('R' if x[-1]=='L' else 'L') if x[-1] in 'LR' and x not in('_L',) else x
    for x in order:
        i=L.name[mp[sw(x) if mirror else x]]; R=M[i]@M0[i][0].T
        if mirror: R=flip@R@flip
        A=np.eye(3)
        if x in NEXT and NEXT[x] in mp and x[:-1] in('upArm','fore','hand','thigh','shin','fing1','clav'):
            o=L.name[mp[x]]; e=L.name[mp[NEXT[x]]]; A=swing(J[NEXT[x]][0]-J[x][0],P0[e][0]-P0[o][0])
        W[x]=R@A
    for x in order: # a hand follows the forearm's correction, fingers the hand's
        if x[:-1] in('hand','fing1','fing2','thumb'):
            s=x[-1]; o=L.name[mp['fore'+s]]; e=L.name[mp['hand'+s]]; i=L.name[mp[sw(x) if mirror else x]]; R=M[i]@M0[i][0].T
            if mirror: R=flip@R@flip
            W[x]=R@swing(J['hand'+s][0]-J['fore'+s][0],P0[e][0]-P0[o][0])
    out={}
    for x in order:
        p=J[x][1]; m=np.transpose(W[p],(0,2,1))@W[x] if p in W else W[x]; q=mq(m)
        if x in amp: q=slerp(np.array([[0,0,0,1.]]).repeat(n,0),q,amp[x]*np.ones(n))
        if x in add: f=add[x]; q=mq(qm(q)@np.stack([euler(f(v) if callable(f) else f) for v in u]))
        for i in range(1,n):
            if q[i]@q[i-1]<0: q[i]*=-1
        if loop: q[-1]=q[0]
        out[x]=q
    h=L.name[mp['hips']]; leg=(J['hips'][0][1]-min(J['footL'][0][1],J['footR'][0][1]))/max(.1,P0[h][0][1]-P0[L.name[mp['footL']]][0][1]); off=(P[h]-P0[h][0])*leg
    if mirror: off[:,0]*=-1
    off[:,[0,2]]-=np.linspace(0,1,n)[:,None]*(off[-1,[0,2]]-off[0,[0,2]])+off[0,[0,2]] # stay in place
    off[:,1]*=lift
    if loop: off[-1]=off[0]
    return u*dur,out,off
