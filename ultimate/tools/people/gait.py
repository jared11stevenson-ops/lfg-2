"""Captured motion -> the animator's own pose vector (36 numbers a frame)."""
import numpy as np,json,glb
from mocap import tracks
from scipy.spatial.transform import Rotation as Ro
from scipy.signal import savgol_filter as sg
def fr(x,up):
    x=x/np.linalg.norm(x,axis=-1,keepdims=True); z=np.cross(x,up); z/=np.linalg.norm(z,axis=-1,keepdims=True); y=np.cross(z,x); return np.stack([x,y,z],-1)
def rest(f):
    j,_=glb.load(f); N=j['nodes']; par={c:i for i,x in enumerate(N) for c in x.get('children',[])}; W={}
    def w(i):
        if i in W: return W[i]
        p=np.array(N[i].get('translation',[0,0,0]),float); R=Ro.from_quat(N[i].get('rotation',[0,0,0,1]))
        if i in par: P,Q=w(par[i]); W[i]=(P+Q.apply(p),Q*R)
        else: W[i]=(p,R)
        return W[i]
    return {N[i]['name']:w(i)[0][None] for i in range(len(N)) if 'name' in N[i]}
A=np.array([.6428,-.766,0]); SH=np.array([.172,1.412,-.012]); CH=np.array([0,1.25,-.005]); HJ=np.array([.093,.93,0]); LEG=.4252+.4207; ARM=.283+.258
M=np.array([-1,1,1.])
def vec(f,yaw=None):
    T,P,_=tracks(f); P0=rest(f); P={k:sg(v,7,2,axis=0) if len(v)>9 else v for k,v in P.items()}; n=len(T)
    q=lambda P:(fr(P['thigh_l']-P['thigh_r'],P['spine_02']-P['pelvis']),fr(P['upperarm_l']-P['upperarm_r'],P['neck_01']-P['spine_02']))
    H,C=q(P); H0,C0=q(P0); s=LEG/(np.linalg.norm(P0['thigh_l']-P0['calf_l'])+np.linalg.norm(P0['calf_l']-P0['foot_l'])); a=ARM/(np.linalg.norm(P0['upperarm_l']-P0['lowerarm_l'])+np.linalg.norm(P0['lowerarm_l']-P0['hand_l']))
    # rest frames are upright by definition, so motion is measured from them
    flat=lambda F:F@np.linalg.inv(fr(np.array([[1.,0,0]]),np.array([[0,1.,0]]))); H=H@np.linalg.inv(H0)@np.eye(3); C=C@np.linalg.inv(C0)
    mid=(P['thigh_l']+P['thigh_r'])/2; 
    if yaw is None: k=np.polyfit(T,mid[:,[0,2]],1)[0]; yaw=np.arctan2(k[0],k[1])
    Yi=Ro.from_euler('y',-yaw).as_matrix(); ground=min(np.percentile(P['foot_l'][:,1],3),np.percentile(P['foot_r'][:,1],3))
    out=np.zeros((n,36)); mm=mid@Yi.T; H=Yi@H; C=Yi@C; out[:,3:6]=np.array([Ro.from_matrix(m).as_euler('YXZ')[[1,0,2]] for m in H]); out[:,6:9]=np.array([Ro.from_matrix(h.T@c).as_euler('YXZ')[[1,0,2]] for h,c in zip(H,C)])
    out[:,0:3]=mm*s; out[:,1]=(mid[:,1]-ground)*s+.085-.93
    for sd,x,lh,lp,lf in ((1,'l',9,15,21),(-1,'r',12,18,26)):
        m=np.array([sd,1,1.]); sh,el,wr=[P[k+x]@Yi.T for k in('upperarm_','lowerarm_','hand_')]; L=np.einsum('nji,nj->ni',C,wr-sh)*a; out[:,lh:lh+3]=SH*m+L; d=wr-sh; d/=np.linalg.norm(d,axis=1)[:,None]; e=el-sh; e-=d*(e*d).sum(1)[:,None]; e=np.einsum('nji,nj->ni',C,e); out[:,lp:lp+3]=e/np.maximum(np.linalg.norm(e,axis=1),1e-6)[:,None]
        hj,an,ba=[P[k+x]@Yi.T for k in('thigh_','foot_','ball_')]; out[:,lf:lf+3]=(an-mm)*s; b0=(P0['ball_'+x]-P0['foot_'+x])[0]; p0=np.arctan2(-b0[1],np.hypot(b0[0],b0[2])); y0=np.arctan2(b0[0],b0[2]); b=ba-an; out[:,lf+3]=np.arctan2(-b[:,1],np.hypot(b[:,0],b[:,2]))-p0; out[:,lf+4]=(np.arctan2(b[:,0],b[:,2])-y0+np.pi)%(2*np.pi)-np.pi
    return T,out,mm*s
def mirror(X):
    Y=X.copy(); Y[...,0]*=-1; Y[...,4]*=-1;Y[...,5]*=-1;Y[...,7]*=-1;Y[...,8]*=-1
    for a,b in((9,12),(15,18)): Y[...,a:a+3]=X[...,b:b+3]*M; Y[...,b:b+3]=X[...,a:a+3]*M
    k=np.array([-1,1,1,1,-1]); Y[...,21:26]=X[...,26:31]*k; Y[...,26:31]=X[...,21:26]*k; return Y
def cycle(f,t0=0,t1=99,K=32):
    T,X,mm=vec(f); ok=(T>=t0)&(T<=t1); X=X[ok]; T=T[ok]; v=np.polyfit(T,X[:,2],1); sp=v[0]; X[:,2]-=np.polyval(v,T); X[:,0]-=np.polyval(np.polyfit(T,X[:,0],1),T)
    dt=T[1]-T[0]; Mx=mirror(X); best=None; w=np.r_[21:24,26:29,9:12,12:15]
    hi=.75 if sp<2.5 else .46 if sp<5 else .40
    for L in range(int((.24 if sp>5 else .28)/dt),int(hi/dt)):
        if len(X)-L<max(6,L*.12): break
        e=np.sqrt(((X[L:,w]-Mx[:-L,w])**2).mean()); 
        if best is None or e<best[0]: best=(e,L)
    e,L=best; per=2*L*dt
    # average every half stride onto one phase grid, both sides folded together
    acc=np.zeros((K,36)); wt=np.zeros(K); i0=int(np.argmax(X[:max(L*2,10),23])) # left foot furthest ahead = touchdown
    for i in range(len(X)):
        ph=((i-i0)/(2*L))%1
        for Z,p in((X[i],ph),(Mx[i],(ph+.5)%1)):
            d=(np.arange(K)/K-p+.5)%1-.5; g=np.exp(-(d*K/.8)**2); acc+=g[:,None]*Z; wt+=g
    C=acc/wt[:,None]; return dict(speed=float(sp),freq=float(1/per),err=float(e)),C
if __name__=='__main__':
    for f,a,b in(('16_31-walk',1.2,3.5),('16_35-run-jog',0,9),('16_45-run-jog',0,9),('09_01-run',0,9),('09_05-run',0,9),('141_01-run',0,9)):
        m,C=cycle(f'mo/{f}.glb',a,b); print(f,{k:round(v,3) for k,v in m.items()},'hipY',C[:,1].min().round(3),C[:,1].max().round(3),'lean',C[:,3].mean().round(2),C[:,6].mean().round(2),'footz',C[:,23].min().round(2),C[:,23].max().round(2),'footy(abs)',(C[:,22]+.93+C[:,1]).min().round(3),(C[:,22]+.93+C[:,1]).max().round(2),'pitch',C[:,24].min().round(2),C[:,24].max().round(2),'handL z',C[:,11].min().round(2),C[:,11].max().round(2),'y',C[:,10].min().round(2),C[:,10].max().round(2))
