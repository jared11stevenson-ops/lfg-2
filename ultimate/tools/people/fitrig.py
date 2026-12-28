"""Pose the MakeHuman body into the game's rest pose and give it the game's 21 bones."""
import human as H, numpy as np, json
A=np.array([.6428,-.7660,0.]); A/=np.linalg.norm(A)
def along(p,d): return np.array(p)+A*d
P={'hips':(0,.97,0),'spine':(0,1.09,0),'chest':(0,1.25,-.005),'neck':(0,1.468,-.020),'head':(0,1.585,.002),'clavL':(.03,1.43,0),'uarmL':(.172,1.412,-.012),'thighL':(.093,.93,0),'shinL':(.1,.505,.004),'footL':(.1,.085,-.02),'toeL':(.1,.028,.105)}
P={k:np.array(v,float) for k,v in P.items()}; P['farmL']=along(P['uarmL'],.283); P['handL']=along(P['farmL'],.258)
NAMES=['hips','spine','chest','neck','head','clavL','uarmL','farmL','handL','clavR','uarmR','farmR','handR','thighL','shinL','footL','toeL','thighR','shinR','footR','toeR']
mir=np.array([-1,1,1.])
for k in [k for k in P if k.endswith('L')]: P[k[:-1]+'R']=P[k]*mir
BI={n:i for i,n in enumerate(NAMES)}
W0=json.load(open(H.D+'/rigs/standard/weights.default.json'))['weights']
def bone_of(n):
    s='L' if n.endswith('.L') else 'R' if n.endswith('.R') else ''; b=n.split('.')[0]
    if b in('root','spine05','pelvis'): return 'hips'
    if b in('spine04','spine03'): return 'spine'
    if b in('spine02','spine01','breast'): return 'chest'
    if b.startswith('neck'): return 'neck'
    if b in('clavicle','shoulder01'): return 'clav'+s
    if b.startswith('upperarm'): return 'uarm'+s
    if b.startswith('lowerarm'): return 'farm'+s
    if b=='wrist' or b.startswith('metacarpal') or b.startswith('finger'): return 'hand'+s
    if b.startswith('upperleg'): return 'thigh'+s
    if b.startswith('lowerleg'): return 'shin'+s
    if b=='foot': return 'foot'+s
    if b.startswith('toe'): return 'toe'+s
    return 'head'
N=len(H.BV); W=np.zeros((N,21)); FW={}
for n,l in W0.items():
    j=BI[bone_of(n)]
    for i,w in l: W[int(i),j]+=w
    if n.startswith('finger'):
        a=np.zeros(N)
        for i,w in l: a[int(i)]=w
        FW[n]=a
t=W.sum(1); W[t>0]/=t[t>0][:,None]; W[t==0,BI['head']]=1
def rot(axis,a):
    x,y,z=axis/np.linalg.norm(axis); c,s=np.cos(a),np.sin(a); K=np.array([[0,-z,y],[z,0,-x],[-y,x,0]]); return np.eye(3)+s*K+(1-c)*K@K
def between(a,b):
    a=a/np.linalg.norm(a); b=b/np.linalg.norm(b); v=np.cross(a,b); n=np.linalg.norm(v)
    return np.eye(3) if n<1e-8 else rot(v,np.arctan2(n,a@b))
def frame(d,u):
    d=d/np.linalg.norm(d); u=u-d*(u@d); u/=np.linalg.norm(u); return np.stack([d,u,np.cross(d,u)],1)
def curl(V,J,ang):
    V=V.copy()
    for s,S in (('l','L'),('r','R')):
        side=J[f'{s}-finger-2-1']-J[f'{s}-finger-5-1']; sg=1 if s=='l' else -1
        for f in range(1,6):
            M=[(np.eye(3),np.zeros(3))]; acc=np.zeros_like(V); tot=np.zeros(N)
            for j in range(1,4):
                w=FW.get(f'finger{f}-{j}.{S}'); p=J[f'{s}-finger-{f}-{j}']
                if f==1: d=J[f'{s}-finger-1-4']-J[f'{s}-finger-1-1']; ax=np.cross(d,side)*sg; ax=ax if j>1 else ax*.4+d/np.linalg.norm(d)*np.linalg.norm(ax)*.9*sg; a=ang[0][j-1]
                else: ax=side*sg; a=ang[1][j-1]*(1+.10*(f-3))
                R=rot(ax,-a if f>1 else a*.6); R0,t0=M[-1]; Rn=R0@R; tn=R0@(p-R@p)+t0; M.append((Rn,tn))
                acc+=w[:,None]*(V@Rn.T+tn); tot+=w
            V=V*(1-np.minimum(tot,1))[:,None]+acc*np.where(tot>1,1/np.maximum(tot,1e-9),1)[:,None]
    return V
def retarget(V,pose='relax'):
    """-> function(points, weights) mapping MakeHuman space (dm) to the game's rest pose (m), and the posed body."""
    J=H.joints(V); y0=V[H.JOINT['ground']][:,1].mean()
    ang={'relax':([.15,.25,.25],[.28,.42,.30]),'grip':([.35,.35,.30],[.62,.75,.45])}[pose]
    V=curl(V,J,ang); J=H.joints(V); J={k:v/10-np.array([0,y0/10,0]) for k,v in J.items()}; m=lambda *k:sum(J[a] for a in k)/len(k)
    S=(P['head'][1]-P['footL'][1])/(J['head'][1]-J['l-ankle'][1])
    T={}
    def seg(n,a,b,ta,tb,R=None,k=1.):
        d=b-a; e=tb-ta; R=between(d,e) if R is None else R; L=np.linalg.norm(e)/np.linalg.norm(d); u=e/np.linalg.norm(e); Sm=np.eye(3)*S*k+np.outer(u,u)*(L-S*k); M=Sm@R; T[n]=(M,ta-M@a)
    I=np.eye(3)
    hp=J['pelvis']; T['hips']=(I*S,P['hips']-S*(hp+np.array([0,.004,-.002]))*np.array([0,1,1]))
    def trunk(n,src,dst,k): M=np.diag([S,k,S]); T[n]=(M,dst-M@(src*np.array([0,1,1])))
    trunk('spine',J['spine-3'],P['spine']+np.array([0,0,-.012]),S); trunk('chest',J['spine-1'],P['chest']+np.array([0,.012,-.030]),S)
    trunk('neck',J['neck'],P['neck']+np.array([0,.020,.020]),S); T['head']=(I*S*1.03,P['head']+np.array([0,0,.034])-S*1.03*J['head']*np.array([0,1,1]))
    for s,X in (('l','L'),('r','R')):
        sh,el,wr=J[f'{s}-shoulder'],J[f'{s}-elbow'],J[f'{s}-hand']; q=lambda n:P[n+X]
        seg('clav'+X,J[f'{s}-clavicle'],sh,q('clav'),q('uarm')); 
        seg('uarm'+X,sh,el,q('uarm'),q('farm')); seg('farm'+X,el,wr,q('farm'),q('hand'))
        d=J[f'{s}-finger-3-1']-wr; th=J[f'{s}-finger-2-1']-J[f'{s}-finger-5-1']; a=A if X=='L' else A*mir
        R=frame(a,np.array([0,0,1.]))@frame(d,th).T; M=R*S*1.0; T['hand'+X]=(M,q('hand')-M@wr)
        # forearm rolls half way with the hand so the wrist does not candy-wrap
        hip,kn,an,ft=J[f'{s}-upper-leg'],J[f'{s}-knee'],J[f'{s}-ankle'],J[f'{s}-foot-1']
        seg('thigh'+X,hip,kn,q('thigh'),q('shin')); seg('shin'+X,kn,an,q('shin'),q('foot'))
        d=(ft-an)*np.array([1,0,1]); R=frame(np.array([0,0,1.]),np.array([0,1.,0]))@frame(d,np.array([0,1.,0])).T; M=R*S*.97; T['foot'+X]=(M,q('foot')-M@an); T['toe'+X]=T['foot'+X]
    Mx=np.stack([T[n][0] for n in NAMES]); tx=np.stack([T[n][1] for n in NAMES])
    def f(p,w):
        p=np.asarray(p)/10-np.array([0,y0/10,0]); return np.einsum('vb,bij,vj->vi',w,Mx,p)+w@tx
    X=f(V,W); lo=min(X[:13380,1].min(),9)
    return f,V,X,S
