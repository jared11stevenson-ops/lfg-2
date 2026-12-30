"""Who they are. Every function dresses one character."""
import numpy as np, math
from shop import Shop, smooth, hx, co, nrm, apply
X=lambda h:hx(h)
def eyes(s,iris='6a4a28',white='d8ccb8',glow=None,pupil='080504'):
    for sd,g in((1,'helper-l-eye'),(-1,'helper-r-eye')):
        o=s.pick(lambda f,q:q==g,'eye','eye'); P=co(o); c=P.mean(0); r=np.abs(P-c).max()
        def col(P,N,c=c,r=r):
            d=(P-c)/r; a=np.degrees(np.arccos(np.clip(d[:,2]/np.linalg.norm(d,axis=1),-1,1))); w=np.tile(X(white),(len(P),1)); k=smooth(34,27,a)[:,None]; w=w*(1-k)+X(iris)*k; k=smooth(15,10,a)[:,None]; w=w*(1-k)+(X(pupil) if not glow else X(glow)*1.6)*k; return np.clip(w,0,1),np.ones(len(P))
        s.add(o,'eyeglow' if glow else 'eye',60,2,col)
def face(s,lip='7a3a30',lid='5a2a26',nail='8a6a58',brow='1a100c',browon=True,shade=.6,extra=None):
    """painted skin: lips, lids, cheeks, nails, brow"""
    e=co(s.body); J=s.J; le=np.mean([s.V[f].mean(0) for f,g in zip(s.F,s.G) if g=='helper-l-eye'],0); hs=J['_top'][0][1]-J['head'][0][1]; s.eye=le; u=le[0]/.0345; s.u=u
    m=np.mean([s.V[f].mean(0) for f,g in zip(s.F,s.G) if g=='helper-upper-teeth'],0); s.mouth=m
    def col(P,N):
        r=np.zeros((len(P),3)); a=np.zeros(len(P)); x=np.abs(P[:,0]); y=P[:,1]; f=P[:,2]>le[2]-.02*u
        def put(k,c,am):
            nonlocal r,a
            k=k*am; t=np.clip(k/(a*(1-k)+k+1e-6),0,1)[:,None]; r=r*(1-t)+X(c)*t; a=a*(1-k)+k
        put(np.exp(-((x/(.026*u))**4+((y-m[1]+.004*u)/(.0095*u))**2)**1.)*f*(P[:,2]>m[2]),lip,.75)
        put(np.exp(-(((x-le[0])/(.022*u))**2+((y-le[1])/(.013*u))**2))*f,lid,shade)
        put(np.exp(-(((x-le[0]*1.15)/(.022*u))**2+((y-le[1]+.032*u)/(.02*u))**2))*f,'8a3a2a',.28)
        put(np.exp(-((x/(.012*u))**2+((y-m[1]-.028*u)/(.012*u))**2))*f,'8a3a2a',.25)
        if browon: put(np.exp(-(((x-le[0]*1.05)/(.024*u))**4+((y-le[1]-.0205*u-.12*(x-le[0]*.6)*(x<le[0]*1.3)+.1*(x-le[0]))/(.0048*u))**2))*f,brow,.92)
        for sd in 'LR':
            t=J['_mid'+sd][0]; put(np.exp(-(np.linalg.norm(P-t,axis=1)/.018)**2),nail,.35)
        if extra: extra(P,N,put)
        return r,a
    return col
def scalp(s,front=.5,low=0.):
    """where hair grows"""
    J=s.J; h=J['head'][0]; T=J['_top'][0]; e=s.eye; H=T[1]-h[1]
    def f(P,N):
        y=P[:,1]; z=P[:,2]; return (y>h[1]-.01+low)&((z<e[2]-.075*s.u-(.0*y))&(y>e[1]-.055*s.u+low)|(y>e[1]+(.052+.02*(1-front))*s.u+.35*np.maximum(0,np.abs(P[:,0])-.045*s.u)*0)&(z<e[2]+.02*s.u)&(np.abs(P[:,0])<.2))&~((np.abs(P[:,0])>.062*s.u)&(y<e[1]+.02*s.u)&(z>e[2]-.105*s.u))
    return f
def hairw(s,a='hair1',b='hair2',y0=None,L=.4):
    y0=y0 or s.J['head'][0][1]+.05
    def f(p,t):
        d=(y0-p[1])/L; k=float(smooth(0.,.45,np.array(d))); j=float(smooth(.5,1.1,np.array(d))); return {'head':1-k,a:k*(1-j),b:k*j}
    return f
def nazarite(s):
    J=s.J; hip=J['hips'][0][1]; kn=J['shinL'][0][1]; wr=J['handL'][0]; sh=J['upArmL'][0]; nk=J['neck'][0][1]
    s.mat('skin','skin','a86a48','8a4e36',rough=.55,bump=.45,grime=.3,edge=.25); s.mat('eye','x','d8ccb8',rough=.2,bump=0,ao=.4,edge=0,grime=0,var=0); s.mat('hair','hair','2e1a12','140a08',rough=.55,bump=.9,edge=.5,grime=.0); s.mat('hide','hair','6a5038','3a2a20',rough=.9,bump=.8,edge=.45); s.mat('leather','leather','5a3420','2e1a12',rough=.6,bump=.8,edge=.55); s.mat('kilt','cloth','4a3a30','2a2220',rough=.9,bump=.8); s.mat('sash','cloth','8a1a18','4a0c0e',rough=.8,bump=.7,edge=.4); s.mat('wrap','cloth','a08a6a','6a5640',rough=.95,bump=.9,edge=.4); s.mat('gold','metal','c08a3a','6a4418',rough=.4,metal=1,bump=.8,edge=.6); s.mat('bone','bone','cdbd98','8a7450',rough=.7,bump=.8); s.mat('rope','cloth','8a7048','4a3a22',rough=.95,bump=1)
    def scars(P,N,put):
        for a,b,w in(((.03,nk-.10,0),(.16,nk-.24,0),.006),((-.02,nk-.17,0),(-.17,nk-.13,0),.005),((.06,hip+.2,0),(.15,hip+.12,0),.005)):
            a=np.array(a[:2]);b=np.array(b[:2]); q=P[:,:2]-a; t=np.clip(q@(b-a)/((b-a)@(b-a)),0,1); d=np.linalg.norm(q-t[:,None]*(b-a),axis=1); put(np.exp(-(d/w)**2)*(P[:,2]>.02),'c8836a',.7); put(np.exp(-((d-w*1.7)/w)**2)*(P[:,2]>.02),'5a2018',.35)
    cen=lambda P:P
    fc=face(s,extra=scars); hidden=lambda f:s.V[f].mean(0)[1]; keep=lambda c:(c[1]>hip-.02) or (kn-.16<c[1]<kn+.18)
    b=s.pick(lambda f,g:g=='body' and keep(s.V[f].mean(0)),'skin','skin'); s.add(b,'skin',7000,2,fc); eyes(s)
    # kilt, belt, sash
    k=s.skirt(hip+.055,kn+.03,1.32,.018,'kilt',1300,folds=11,torn=.09,wave=.022)
    s.shell(lambda c,w:hip+.0<c[1]<hip+.125 and sum(w[b+x] for b in('hand','fore','fing1','fing2','thumb','upArm') for x in 'LR')<.2,.03,'leather',500,.014,ease=6)
    s.prim('cyl',(0,hip+.06,s.zf(hip+.06)+.045),(.05,.012,.05),'hips','gold',(90,0,0),160,seg=28); s.prim('ball',(0,hip+.06,s.zf(hip+.06)+.058),(.02,.02,.012),'hips','sash',tris=60)
    s.skirt(hip+.03,kn-.06,1.12,.045,'sash',420,folds=5,torn=.07,front=lambda c:c[2]>.05 and abs(c[0])<.075+.03*(hip-c[1]),wave=.012)
    # arms and feet
    lim=lambda a,b,bn:(lambda c,w:w[bn+'L']+w[bn+'R']>.5 and a<np.linalg.norm(c*[1,1,1]-J['hand'+('L' if c[0]>0 else 'R')][0])<b)
    s.shell(lambda c,w:w['foreL']+w['foreR']>.45 and np.linalg.norm(c-J['hand'+('L' if c[0]>0 else 'R')][0])<.17,.007,'wrap',900,.006,ease=1,sub=2,puff=lambda P:.005*np.sin(np.linalg.norm(P*[1,1,1]-np.where(P[:,:1]>0,J['handL'][0],J['handR'][0]),axis=1)*230))
    s.shell(lambda c,w:w['foreR']>.5 and .06<np.linalg.norm(c-J['handR'][0])<.2,.016,'leather',380,.008)
    s.shell(lambda c:c[1]<J['footL'][0][1]+.09,.010,'leather',900,.008,ease=5,src='helper-tights'); s.shell(lambda c:J['footL'][0][1]+.05<c[1]<kn-.10,.014,'wrap',800,.006,ease=1,puff=lambda P:.007*np.abs(np.sin(P[:,1]*75+P[:,0]*22)))
    # the hide over one shoulder
    A=s.scatter(lambda P,N:(P[:,1]>nk-.17+.0*P[:,0])&(P[:,1]<nk+.0)&(P[:,0]>-.02)&(np.linalg.norm(P-sh,axis=1)<.21),95); s.strands(A,lambda p,n:n*.55+np.array([.25*np.sign(p[0]-.08),-.7,-.05]),.15,.027,'hide',1400,5,.12,.016,.5,bone=None and 0 or (lambda p,t:{'chest':.45,'clavL':.35,'upArmL':.2} if p[0]>.1 else {'chest':.85,'clavL':.15}))
    s.rope([(.13,nk-.02,-.02),(.10,nk-.09,s.zf(nk-.09,.1)+.02),(.0,nk-.2,s.zf(nk-.2)+.02),(-.11,nk-.33,s.zf(nk-.33,-.11)+.02),(-.17,hip+.14,.06),(-.17,hip+.12,-.06),(-.06,nk-.3,s.zb(nk-.3,-.06)-.02),(.06,nk-.14,s.zb(nk-.14,.06)-.02),(.12,nk-.03,-.05)],.016,None,'leather',420,.45)
    for i in range(5): t=i/4; y=nk-.06-.05*math.sin(math.pi*t)-.03; x=-.06+.12*t; s.prim('cone',(x,y-.012,s.zf(y,x)+.012),(.007,.02,.007),'chest','bone',(180,0,0),36,seg=8)
    # never cut
    sc=scalp(s); R=s.scatter(sc,210); s.strands(R,lambda p,n:np.array([n[0]*.5,.0,-.8 if p[1]>s.eye[1]+.03 else -.35])+n*.12+[0,-.5*(p[1]<s.eye[1]+.03),0],lambda p:.66 if p[1]>s.eye[1]+.03 else .5,.0215,'hair',3400,14,.55,.005,.42,curl=.0035,bone=hairw(s))
    m=s.mouth; u=s.u; bd=lambda P,N:(P[:,1]<m[1]-.006*u)&(P[:,1]>J['head'][0][1]-.045*u)&(P[:,2]>s.eye[2]-.085*u)&(N[:,1]<.6)|(P[:,1]>m[1]+.007*u)&(P[:,1]<m[1]+.02*u)&(np.abs(P[:,0])<.03*u)&(P[:,2]>m[2])|(np.abs(P[:,0])>.047*u)&(P[:,1]<s.eye[1]-.02*u)&(P[:,1]>m[1]-.02*u)&(P[:,2]>s.eye[2]-.085*u)&(P[:,2]<s.eye[2]-.03*u)
    s.strands(s.scatter(bd,210),lambda p,n:n*.5+np.array([p[0]*-2,-1,.25]),lambda p:.07+.13*max(0,1-abs(p[0])/(.05*u))*(p[1]<m[1]),.0078,'hair',1500,6,.35,.002,.5,bone=lambda p,t:{'head':1})
NAZ=dict(body=dict(sex='male',age='young',muscle=1.,weight=.74,race=(.25,.2,.55),extra={'arms/l-upperarm-shoulder-muscle-incr':.6,'torso/torso-vshape-incr':.8,'torso/torso-muscle-pectoral-incr':.9,'torso/torso-muscle-dorsi-incr':.8,'stomach/stomach-tone-incr':1.,'arms/l-upperarm-muscle-incr':.6,'arms/l-lowerarm-muscle-incr':.6,'torso/measure-shoulder-dist-incr':.7,'torso/torso-scale-depth-incr':.4}),height=1.93,head=1.08,hand=1.12)

# ---------------------------------------------------------------- wardrobe
SK={'pale':('b88a70','96604a'),'olive':('a87450','85503a'),'brown':('7a4c32','5a3222'),'dark':('54321f','3a2014'),'dead':('8d9184','62705f'),'white':('c9c6cc','9a93a4'),'blue':('8fa3a8','5f7a80'),'red':('7c1f18','4a0e10'),'ash':('5a504c','352c2c'),'grey':('8a8086','5c5260')}
class W:
    """lengths and landmarks, and garments cut to them"""
    def __init__(w,s,skin='olive',lidc='5a2a26',lip='7a3a30',brow='1a100c',iris='6a4a28',glow=None,white='d8ccb8',keep=None,tris=5200,browon=True,shade=.6,extra=None,eyeson=True,rough=.55):
        w.s=s; J=s.J; w.hip=J['hips'][0][1]; w.kn=J['shinL'][0][1]; w.nk=J['neck'][0][1]; w.an=J['footL'][0][1]; w.sh=J['upArmL'][0]; w.hd=J['head'][0]; w.top=J['_top'][0][1]
        a,b=SK.get(skin,(skin,None)) if isinstance(skin,str) else skin
        s.mat('skin','skin',a,b,rough=rough,bump=.45,grime=.22,edge=.25); s.mat('eye','x',white,rough=.2,bump=0,ao=.4,edge=0,grime=0,var=0); s.mat('eyeglow','x',glow or 'ffffff',rough=.3,bump=0,ao=0,edge=0,grime=0,var=0,emit=1.); s.mat('gold','metal','c08a3a','6a4418',rough=.4,metal=1,bump=.7,edge=.6); s.mat('iron','metal','6a6a74','32323c',rough=.45,metal=1,bump=.9,edge=.7); s.mat('steel','metal','9a9ea8','5a5e6a',rough=.35,metal=1,bump=.7,edge=.7); s.mat('leather','leather','4e3020','2a1810',rough=.6,bump=.8,edge=.55); s.mat('dkleather','leather','2c2422','14100f',rough=.55,bump=.8,edge=.6); s.mat('bone','bone','cdbd98','8a7450',rough=.7,bump=.8); s.mat('rope','cloth','8a7048','4a3a22',rough=.95,bump=1); s.mat('wood','wood','5a3e28','2e1e14',rough=.8,bump=.9); s.mat('gore','gore','5a1012','2a0608',rough=.3,bump=.9,edge=.2)
        f=face(s,lip,lidc,'8a6a58',brow,browon,shade,extra); fw={b:np.array([x[q].mean() for q in s.F]) for b,x in s.W.items()}; s.fw=fw; s.fc=np.array([s.V[q].mean(0) for q in s.F]); g=lambda i:{b:x[i] for b,x in fw.items()}
        keep=keep or (lambda c,q:c[1]>w.nk-.06 or w.hands(q) or w.armv(q)>.5 and w.al(c)>1.05); ok={id(q) for i,q in enumerate(s.F) if s.G[i]=='body' and keep(s.fc[i],g(i))}
        w.skin=s.add(s.pick(lambda q,_:id(q) in ok,'skin','skin'),'skin',tris,2,f)
        if eyeson: eyes(s,iris,white,glow)
    hands=staticmethod(lambda q:sum(q[b+x] for b in('hand','fing1','fing2','thumb') for x in 'LR')>.35)
    armv=staticmethod(lambda q:sum(q[b+x] for b in('hand','fing1','fing2','thumb','fore','upArm') for x in 'LR'))
    def al(w,c): # 0 at the shoulder, 1 at the elbow, 2 at the wrist
        J=w.s.J; sd='L' if c[0]>0 else 'R'; a,b,d=J['upArm'+sd][0],J['fore'+sd][0],J['hand'+sd][0]; u=(c-a)@(b-a)/((b-a)@(b-a))
        if u<1: return u
        return 1+max(0,(c-b)@(d-b)/((d-b)@(d-b)))
    def shirt(w,mat,sleeve=2.,off=.014,tris=1700,low=None,puff=.012,ease=5,neck=.0,col=None,thick=.007):
        low=w.hip-.06 if low is None else low; s=w.s
        return s.shell(lambda c,q:low<c[1]<w.nk+.005+neck and w.armv(q)<.5 and q['head']<.3 or w.armv(q)>=.5 and not w.hands(q) and w.al(c)<sleeve,off,mat,tris,thick,1,'helper-tights',ease,col,lambda P:puff*np.abs(np.sin(P[:,1]*31+P[:,0]*17)*np.sin(P[:,0]*26+P[:,2]*21)))
    def plate(w,mat='iron',a=None,b=None,off=.03,tris=700,arm=.35,thick=.012,ease=8,col=None): # breastplate
        a=w.hip+.10 if a is None else a; b=w.nk-.055 if b is None else b; return w.s.shell(lambda c,q:a<c[1]<b and w.armv(q)<arm,off,mat,tris,thick,1,'helper-tights',ease,col)
    def legs(w,mat,off=.012,tris=900,low=None,puff=.01): low=w.an+.02 if low is None else low-.12; return w.s.shell(lambda c:low<c[1]<w.hip+.05,off,mat,tris,.006,1,'helper-tights',4,None,lambda P:puff*np.abs(np.sin(P[:,1]*37+P[:,0]*23)))
    def boots(w,mat='leather',top=None,off=.014,tris=800): top=w.an+.2 if top is None else top; return w.s.shell(lambda c:c[1]<top,off,mat,tris,.009,1,'helper-tights',5)
    def cuffs(w,mat='leather',a=1.25,b=1.95,off=.016,tris=420,side='LR',thick=.009,ease=2,puff=None): return w.s.shell(lambda c,q:w.armv(q)>.6 and a<w.al(c)<b and ('L' if c[0]>0 else 'R') in side,off,mat,tris,thick,1,'body',ease,None,puff)
    def belt(w,mat='leather',y=.06,h=.05,off=.028,buckle='gold',tris=360):
        s=w.s; s.shell(lambda c,q:w.hip+y-h<c[1]<w.hip+y+h and w.armv(q)<.2,off,mat,tris,.012,1,'helper-tights',6)
        if buckle: s.prim('box',(0,w.hip+y,s.zf(w.hip+y)+off+.014),(.034,.028,.007),'hips',buckle,tris=60)
    def robe(w,mat,bot=.08,flare=1.5,top=.07,tris=1500,torn=0.,folds=10,off=.022,front=None,wave=.03,col=None): return w.s.skirt(w.hip+top,bot,flare,off,mat,tris,folds=folds,torn=torn,wave=wave,front=front,col=col)
    def stole(w,mat,x=.075,wd=.032,low=None,tris=420,trim=None): # two bands down the front
        s=w.s; low=w.hip-.28 if low is None else low
        for sd in(1,-1):
            n=16; V=[];F=[]
            for i in range(n):
                t=i/(n-1); y=w.nk+.0-(w.nk-low)*t; xx=sd*(x*(.75+.35*min(1,t*3))); z=max(s.zf(max(y,w.hip-.02),xx)+.034,.12+.05*max(0,(w.hip-y)/.3))
                if i==0: V+=[[xx-wd,y+.03,-.04],[xx+wd,y+.03,-.04]]
                V+=[[xx-wd,y,z],[xx+wd,y,z]]
            F=[[2*i,2*i+2,2*i+3,2*i+1][::-1] for i in range(n)]; V=np.array(V); t=np.clip((w.hip-V[:,1])/.35,0,1); o=s.mesh('stole',V,F,{'chest':smooth(w.hip+.1,w.hip+.25,V[:,1]),'hips':(1-smooth(w.hip+.1,w.hip+.25,V[:,1]))*(1-.6*t),'skirtF':.6*t*(1-smooth(w.hip+.1,w.hip+.25,V[:,1]))},mat); apply(o,'SOLIDIFY',thickness=.009,offset=1.); s.add(o,mat,tris//2,2)
    def hood(w,mat,up=True,tris=900,off=.03,peak=.05,drape=.22,col=None):
        s=w.s; e=s.eye; u=s.u
        if up: s.shell(lambda c,q:q['head']+q['neck']>.4 and c[1]>w.nk-.01 and not(c[2]>e[2]-.05*u and abs(c[0])<.078*u and w.nk+.03<c[1]<e[1]+.075*u) and not(abs(c[0])>.066*u and e[2]-.11*u<c[2]<e[2]-.05*u and abs(c[1]-e[1]+.02*u)<.05*u and False),off,mat,tris,.012,1,'body',14,col,lambda P:.03*smooth(w.nk+.02,w.nk+.0,P[:,1])*0+peak*smooth(e[2]-.09*u,e[2]-.2*u,P[:,2])*smooth(e[1]-.02,e[1]+.1,P[:,1]))
        if drape: s.cape(w.sh[0]+.035,w.sh[0]+.09,w.nk-drape,w.nk+.045,mat,tris//2+150,.02,1.5,z=.02)
    def pauldron(w,mat='iron',r=.105,side='LR',spikes=0,rim='gold',tris=260,layers=2):
        s=w.s
        for sd in side:
            k=1 if sd=='L' else -1; c=np.array([k*(w.sh[0]+.012),w.sh[1]+.02,w.sh[2]])
            for i in range(layers): s.prim('ball',c+np.array([k*.03*i,-.052*i,0]),(r*(1-.08*i),r*(.72-.05*i),r*(1.08-.08*i)),'upArm'+sd if i else 'clav'+sd,mat,(0,0,-k*(28+14*i)),tris//layers,0)
            if rim: s.prim('ring',c+np.array([k*.03*(layers-1),-.052*(layers-1)-.02,0]),(r*.93,r*.5,r*1.0),'upArm'+sd,rim,(0,0,-k*50),110)
            for j in range(spikes): a=(j-(spikes-1)/2)*.7; s.prim('cone',c+np.array([k*r*.55*math.cos(a),r*.75,r*.8*math.sin(a)]),(.014,.05,.014),'clav'+sd,'bone' if spikes>2 else mat,(math.degrees(a)*.6,0,-k*32),40,seg=10)
    def beard(w,mat='hair',L=.16,n=170,tris=1500,rad=.008,mus=True,wide=1.):
        s=w.s; m=s.mouth; u=s.u; e=s.eye
        bd=lambda P,N:(P[:,1]<m[1]-.006*u)&(P[:,1]>w.hd[1]-.045*u)&(P[:,2]>e[2]-.085*u)&(N[:,1]<.6)|mus&(P[:,1]>m[1]+.007*u)&(P[:,1]<m[1]+.02*u)&(np.abs(P[:,0])<.03*u)&(P[:,2]>m[2])|(np.abs(P[:,0])>.047*u)&(P[:,1]<e[1]-.02*u)&(P[:,1]>m[1]-.02*u)&(P[:,2]>e[2]-.085*u)&(P[:,2]<e[2]-.03*u)
        s.strands(s.scatter(bd,n),lambda p,n:n*.5+np.array([p[0]*-2*wide,-1,.25]),lambda p:.05+L*max(0,1-abs(p[0])/(.055*u))*(p[1]<m[1]),rad,mat,tris,6,.35,.002,.5,bone=lambda p,t:{'head':1})
    def hair(w,mat='hair',L=.3,n=230,tris=3000,rad=.0165,front=.5,back=0.,curl=.003,steps=9,grav=.55,low=0.,short=False):
        s=w.s; e=s.eye; s.strands(s.scatter(scalp(s,front,low),n),(lambda p,n:np.array([n[0]*.5,.0,-.8 if p[1]>e[1]+.03 else -.35])+n*.12+[0,-.5*(p[1]<e[1]+.03),0]) if not short else (lambda p,n:n*.25+np.array([0,-.2,-.6])),lambda p:L if p[1]>e[1]+.03 else L*.75,rad,mat,tris,steps,grav,.004,.42,curl=curl,bone=hairw(s))
    def fur(w,mat,pred,n=130,L=.12,rad=.018,tris=1500,d=(0,-.8,0),bone='clav',grav=.15,o=None):
        s=w.s; J=s.J
        def bn(p,t):
            a=float(np.clip((abs(p[0])-.09)/.1,0,1)); k='L' if p[0]>0 else 'R'; return {'chest':1-a*.75,'clav'+k:a*.5,'upArm'+k:a*.25} if bone=='clav' else {bone:1.}
        s.strands(s.scatter(pred,n,o),lambda p,n:n*.55+np.array(d),L,rad,mat,tris,5,grav,.012,.5,bone=bn)
    def collar(w,r=.2): return lambda P,N:(P[:,1]>w.nk-.12)&(P[:,1]<w.nk+.015)&(np.linalg.norm(P[:,[0,2]]-[0,-.02],axis=1)<r)&(N[:,1]>.05)
    def hang(w,x,y,z,kind,size,mat,bone='hips',**k): return w.s.prim(kind,(x,y,w.s.zf(y,x)+z),size,bone,mat,**k)
    def crown(w,mat='gold',n=8,h=.05,r=None,tris=70,lean=12,y=None):
        s=w.s; y=y or s.eye[1]+.062*s.u; c=np.array([0,y,(s.zf(y)+s.zb(y))/2]); rx=s.xs(y,c[2])+.008; rz=(s.zf(y)-s.zb(y))/2+.008; s.prim('cyl',c,(rx,.016,rz),'head',mat,(-lean*.5,0,0),260,bev=.3,seg=36)
        for i in range(n): a=2*math.pi*i/n; s.prim('cone',c+np.array([math.sin(a)*rx,h*.8,math.cos(a)*rz]),(.012,h*(1.3 if i==0 else 1),.006),'head',mat,(0,math.degrees(a),0),tris//2,seg=8)
        return c
E=dict
def hair_(s,c,c2=None,n='hair',**k): s.mat(n,'hair',c,c2,**{**dict(rough=.6,bump=.9,edge=.5,grime=0.),**k})
def cl(s,n,c,c2=None,**k): s.mat(n,'cloth',c,c2,**{**dict(rough=.9,bump=.8,edge=.4),**k})
# ---------------------------------------------------------------- heroes
def shepherd(s):
    w=W(s,'olive',brow='8a8078'); hair_(s,'b8aa98','7a6c5c'); hair_(s,'d8ccb0','9a8c70','wool',edge=.4,bump=1.); cl(s,'robe','9a8a6c','6a5a44'); cl(s,'cloak','5e6a58','38443a'); cl(s,'blue','2c4a6e','182c48')
    w.boots('leather',w.an+.24); w.robe('robe',.2,1.35,torn=.03); w.shirt('robe',1.75); w.belt('rope',.06,.025,buckle=None); w.s.rope([(.05,w.hip+.06,s.zf(w.hip+.06)+.04),(.06,w.hip-.08,s.zf(w.hip)+.08),(.055,w.hip-.3,s.zf(w.hip)+.12)],.011,'skirtF','rope'); w.cuffs('leather',1.4,1.95)
    c=s.cape(w.sh[0]+.05,.5,.24,None,'cloak',1300,.03,1.15); w.hood('cloak',True,900,.03,.05,.0); w.fur('wool',w.collar(.24),150,.10,.022,1700); w.beard(L=.2,n=190); s.shell(lambda c,q:w.hip+.09<c[1]<w.hip+.2 and w.armv(q)<.2,.024,'blue',420,.01,ease=5)
    s.prim('box',(.2,w.hip-.1,.06),(.05,.08,.085),'hips','leather',(0,10,-6),140); s.rope([(.2,w.hip,.06),(.1,w.hip+.3,s.zf(w.hip+.3,.1)+.03),(-.1,w.nk-.07,s.zf(w.nk-.07,-.1)+.03),(-.12,w.nk,-.03),(.02,w.hip+.3,s.zb(w.hip+.3)-.04),(.19,w.hip-.02,-.05)],.013,None,'leather',340,.4)
def judge(s):
    w=W(s,'pale',brow='2a2422',shade=.8); hair_(s,'3a3432','1c1816'); cl(s,'black','26242c','121118',edge=.5); cl(s,'white','b8b0a4','7a7270'); cl(s,'red','7a1420','3e0a12')
    w.boots('dkleather',w.an+.12); w.robe('black',.07,1.55,folds=12); w.shirt('black',2.); w.plate('iron',off=.032,tris=900); w.belt('dkleather',.075,.045); w.robe('red',w.kn-.1,1.1,top=.05,off=.05,front=lambda c:c[2]>.05 and abs(c[0])<.09,tris=420,wave=.01); w.pauldron('iron',.13,rim='gold',tris=420,layers=3); w.cuffs('iron',1.2,1.98,.022,520)
    s.cape(w.sh[0]+.06,.52,.1,None,'black',1200,.02,1.); w.beard(L=.13,n=200,wide=.2); w.hair(L=.13,n=170,tris=1700)
    s.shell(lambda c,q:w.nk-.075<c[1]<w.nk+.035 and w.armv(q)<.1,.04,'white',500,.014,1,'helper-tights',5)
    for i in range(13): a=(i/12-.5)*2.3; x=math.sin(a)*.15; y=w.nk-.06-.16*math.cos(a)**2; s.prim('ring',(x,y,s.zf(y,x)+.055),(.02,.02,.02),'chest','gold',(90,0,35*(i%2)),44,seg=8)
    s.prim('ball',(0,w.nk-.25,s.zf(w.nk-.25)+.06),(.036,.036,.012),'chest','gold',tris=110)
def prophet(s):
    def soot(P,N,put): put(smooth(.02,.0,np.abs(P[:,0]-.1*np.sin(P[:,1]*20)*.1))*(P[:,1]<w0[0])*0+.0,'000000',.5)
    w0=[0]; w=W(s,'ash',glow='ff8a2a',brow='c8c0b8',shade=.95,lip='3a2020'); hair_(s,'d0c8c0','8a8280'); cl(s,'rag','4c4440','2a2424',edge=.5); cl(s,'rag2','6e3a22','3a1c14'); s.mat('ember','x','ff6a1c',emit=1.,ao=.2,edge=0,grime=0)
    bn=lambda P,N:(np.where((P[:,1]<w.kn-.1+.12*np.sin(P[:,0]*21)*np.sin(P[:,2]*17+1))[:,None],X('140c0a'),X('4c4440')),smooth(w.kn+.1,w.kn-.2,P[:,1])*.85)
    w.robe('rag',.1,1.5,torn=.16,folds=9,col=bn); w.shirt('rag',1.6,puff=.02); w.belt('rope',.06,.022,buckle=None); s.skirt(w.hip+.05,w.kn-.05,1.2,.05,'rag2',700,folds=6,torn=.14,front=lambda c:c[0]>-.05,wave=.03); w.cuffs('rope',1.6,2.,.008,320,puff=lambda P:.006*np.abs(np.sin(P[:,1]*120)))
    s.cape(w.sh[0]+.04,.46,.3,None,'rag2',1200,.2,.9); w.hair(L=.42,n=240,tris=3200,curl=.006); w.beard(L=.34,n=220,tris=2000); w.boots('leather',w.an+.05)
    for i in range(5): a=i*1.25; s.prim('ball',(.21*math.sin(a),.16+.03*(i%2),.21*math.cos(a)),(.012,.02,.012),'skirtF' if math.cos(a)>0 else 'skirtB','ember',tris=24,seg=8)
    s.prim('box',(0,w.nk-.2,s.zf(w.nk-.2)+.035),(.035,.05,.006),'chest','wood',tris=50); s.prim('ball',(0,w.nk-.2,s.zf(w.nk-.2)+.045),(.012,.024,.008),'chest','ember',tris=40); s.rope([(-.08,w.nk,0.02),(-.05,w.nk-.08,s.zf(w.nk-.08,-.05)+.02),(0,w.nk-.16,s.zf(w.nk-.16)+.03),(.05,w.nk-.08,s.zf(w.nk-.08,.05)+.02),(.08,w.nk,.02)],.006,'chest','rope',130)
def hat(s,w,mat='dkleather',r=.2,h=.12,band='gold',tris=420):
    y=s.eye[1]+.052*s.u; z=(s.zf(y)+s.zb(y))/2; s.prim('cyl',(0,y,z),(r,.008,r*1.05),'head',mat,(-6,0,0),tris//2,bev=.4,seg=44,disp=.0); rx=s.xs(y,z)+.012; s.prim('cyl',(0,y+h*.55,z-.008),(rx,h*.6,rx*1.12),'head',mat,(-6,0,0),tris//2,bev=.3,seg=30)
    if band: s.prim('cyl',(0,y+.026,z-.002),(rx+.005,.013,rx*1.12+.005),'head',band,(-6,0,0),100,seg=30)
def exorcist(s):
    w=W(s,'pale',brow='14100e',shade=.9); hair_(s,'1c1816','0c0a0a'); cl(s,'coat','1e1e26','0e0e14',edge=.6); cl(s,'white','c8c0b0','8a8276'); cl(s,'violet','4a2468','28123e'); s.mat('lamp','x','ffb050',emit=1.,ao=.1,edge=0,grime=0)
    w.boots('dkleather',w.kn-.06); w.legs('coat',low=w.kn-.1); w.shirt('coat',2.); w.robe('coat',.22,1.45,front=lambda c:not(c[2]>.02 and abs(c[0])<.05+.12*(w.hip-c[1])),folds=8,tris=1300); w.belt('dkleather',.07,.035); w.stole('violet',.07,.034); w.cuffs('dkleather',1.35,1.98,.018)
    s.shell(lambda c,q:w.nk-.03<c[1]<w.nk+.06 and w.armv(q)<.1,.028,'coat',300,.012,1,'helper-tights',5); s.shell(lambda c,q:w.nk+.0<c[1]<w.nk+.03 and w.armv(q)<.1,.016,'white',120,.006,1,'helper-tights',5); s.cape(w.sh[0]+.05,.36,w.hip-.02,None,'coat',800,.02,1.2); hat(s,w,'dkleather',.215,.12,'violet'); w.hair(L=.12,n=120,tris=1200,front=0.); w.beard(L=.03,n=150,tris=1000,rad=.006)
    x,y,z=0,w.nk-.24,s.zf(w.nk-.24)+.035; s.prim('box',(x,y,z),(.009,.05,.006),'chest','gold',tris=40); s.prim('box',(x,y+.014,z),(.03,.009,.006),'chest','gold',tris=40); s.rope([(-.08,w.nk,.03),(-.04,w.nk-.1,s.zf(w.nk-.1,-.04)+.03),(0,y+.05,z),(.04,w.nk-.1,s.zf(w.nk-.1,.04)+.03),(.08,w.nk,.03)],.005,'chest','gold',120)
    p=(-.235,w.hip-.12,.03); s.prim('cyl',p,(.034,.045,.034),'hips','lamp',tris=70,seg=10); [s.prim('cyl',(p[0],p[1]+d,p[2]),(.04,.008,.04),'hips','iron',tris=60,seg=10) for d in(-.05,.05)]; s.prim('box',(.225,w.hip-.09,.03),(.03,.065,.05),'hips','leather',(0,0,-5),90)
def watchman(s):
    w=W(s,'olive',brow='2a1c12'); hair_(s,'4a3220','241810'); cl(s,'green','3e4a38','222c22'); cl(s,'tunic','6a5e48','443a2c'); hair_(s,'5a5048','34302c','fur')
    w.boots('leather',w.kn-.04); w.legs('tunic',low=w.kn-.08); w.shirt('tunic',2.); w.plate('leather',w.hip-.02,off=.026,tris=900,arm=.3); w.robe('tunic',w.kn+.08,1.25,torn=.02,folds=7,tris=700); w.belt('dkleather',.05,.035,.04); w.cuffs('leather',1.15,1.98,.018); w.pauldron('leather',.10,'L',rim=None,tris=260); s.cape(w.sh[0]+.05,.46,.3,None,'green',1200,.06,1.05); w.hood('green',True,900,.03,.06,.2); w.beard(L=.05,n=170,tris=1200)
    s.rope([(.16,w.nk-.03,.0),(.1,w.nk-.12,s.zf(w.nk-.12,.1)+.05),(-.05,w.hip+.2,s.zf(w.hip+.2,-.05)+.05),(-.19,w.hip+.02,.03),(-.1,w.hip+.2,s.zb(w.hip+.2,-.1)-.04),(.1,w.nk-.12,s.zb(w.nk-.12,.1)-.04),(.16,w.nk-.03,-.03)],.014,None,'dkleather',340,.4)
    s.rope([(-.19,w.hip+.02,.08),(-.25,w.hip-.06,.13),(-.27,w.hip-.02,.21),(-.25,w.hip+.07,.27)],.038,'hips','bone',240,1.,taper=.75); s.prim('ring',(-.195,w.hip+.01,.085),(.034,.034,.034),'hips','gold',(40,30,0),70)
    s.prim('cyl',(-.07,w.nk-.2,-.235),(.055,.21,.045),'chest','leather',(0,0,-22),180,seg=16)
    for i in range(6): s.prim('cyl',(.02+.012*(i%3),w.nk+.03+.02*(i%2),-.235+.02*(i//3)),(.004,.09,.004),'chest','wood',(0,0,-22),18,seg=6); s.prim('box',(.045+.012*(i%3),w.nk+.09+.02*(i%2),-.235+.02*(i//3)),(.014,.03,.002),'chest','fur',(0,20*i,-22),12)
def helm(s,w,mat='steel',crest=None,horns=False,tris=700,vis=True):
    e=s.eye; u=s.u; s.shell(lambda c,q:q['head']>.5 and c[1]>e[1]-.075*u and not(c[2]>e[2]-.03*u and (abs(c[1]-e[1])<.011*u and abs(c[0])<.055*u or abs(c[0])<.007*u and c[1]<e[1]) and vis),.024,mat,tris,.01,1,'body',18)
    if crest:
        P=[];N=[]
        for i in range(34): a=-.5+2.6*i/33; y=e[1]+.03*u; r=.135*u; P.append([.004*(i%2*2-1),y+r*math.cos(a)*.95,(s.zf(y)+s.zb(y))/2-r*math.sin(a)*1.02+.0]); N.append([.1*(i%3-1),math.cos(a),-math.sin(a)])
        s.strands((np.array(P),np.array(N)),lambda p,n:n+np.array([0,.3,-.5]),.2,.014,crest,900,6,.35,.0,.5,bone=lambda p,t:{'head':1-.4*t,'hair1':.4*t})
def horseman(s):
    w=W(s,'olive',eyeson=True,glow='a8d0ff'); hair_(s,'8a1a18','4a0c0c','crest'); cl(s,'red','7a1a1c','3a0c10',edge=.5); cl(s,'mail','5a5a64','2c2c34',rough=.5,bump=1.); cl(s,'dark','26242a','131216')
    w.boots('steel',w.kn-.02,.02,1000); w.legs('mail',.014,low=w.kn-.06); w.shirt('mail',2.); w.plate('steel',off=.034,tris=1000); w.robe('mail',w.kn+.1,1.25,folds=6,tris=700); w.robe('red',w.kn-.02,1.15,top=.05,off=.045,front=lambda c:c[2]>.05 and abs(c[0])<.09,tris=420,torn=.05); w.belt('dkleather',.07,.03,.045); w.pauldron('steel',.125,rim='iron',tris=420,layers=3); w.cuffs('steel',1.1,1.98,.022,560); s.cape(w.sh[0]+.05,.52,.2,None,'red',1300,.12,1.); helm(s,w,'steel','crest')
def job(s):
    def sores(P,N,put):
        r=np.random.default_rng(4); Q=P[r.choice(len(P),46)]
        for i,q in enumerate(Q): d=np.linalg.norm(P-q,axis=1); k=r.uniform(.008,.022); put(np.exp(-(d/k)**2),'6a1a18',.75); put(np.exp(-((d-k*1.2)/(k*.4))**2),'c89078',.4)
    w=W(s,'brown',brow='b8aca0',shade=.95,extra=sores,tris=7500,keep=lambda c,q:c[1]>.0); hair_(s,'c8beb0','8a8072'); cl(s,'sack','7a684a','4a3c2a',bump=1.2,edge=.5); cl(s,'band','a89a80','6a5a48',edge=.4)
    s.skirt(w.hip+.06,w.kn-.02,1.3,.02,'sack',1300,folds=10,torn=.14,wave=.03); w.belt('rope',.05,.022,buckle=None); s.shell(lambda c,q:c[1]>w.hip+.05 and c[1]<w.nk-.0 and w.armv(q)<.35 and (c[0]*1.1+(c[1]-w.nk+.3)>.02),.016,'sack',900,.008,ease=4,puff=lambda P:.012*np.abs(np.sin(P[:,1]*40+P[:,0]*22)))
    b=lambda P:.006*np.abs(np.sin(P[:,1]*85+P[:,0]*30)); w.cuffs('band',1.1,2.,.007,520,puff=b); s.shell(lambda c:w.an+.03<c[1]<w.kn-.12 and c[0]>0,.008,'band',420,.006,ease=1,puff=b); s.shell(lambda c,q:q['head']>.5 and s.eye[1]+.02*s.u<c[1]<s.eye[1]+.06*s.u,.006,'band',260,.006,ease=1,puff=b); w.beard(L=.24,n=200,tris=1700)
def solomon(s):
    w=W(s,'brown',brow='120c0a',shade=.75,glow=None,iris='c08a2a'); hair_(s,'1c1412','0c0808'); cl(s,'royal','1e2f66','0f1838',edge=.35); cl(s,'white','cabda0','8e8268'); cl(s,'purple','4c1f5a','280f34'); s.mat('gem','x','38c8ff',emit=1.,ao=0,edge=0,grime=0)
    tr=lambda P,N:(np.tile(X('c89438'),(len(P),1)),smooth(.16,.14,P[:,1])*.95); w.boots('gold',w.an+.05); w.robe('white',.09,1.4,folds=11,col=tr); w.shirt('white',2.); w.robe('royal',.14,1.6,top=.075,off=.04,folds=10,front=lambda c:not(c[2]>0 and abs(c[0])<.06+.1*(w.hip-c[1])),tris=1500,col=lambda P,N:(np.tile(X('c89438'),(len(P),1)),smooth(.2,.18,P[:,1])*.95)); s.shell(lambda c,q:c[1]>w.hip-.02 and c[1]<w.nk and w.armv(q)<.5 and not(abs(c[0])<.055 and c[2]>0) or w.armv(q)>=.5 and w.al(c)<1.1,.028,'royal',1100,.01,1,'helper-tights',5); w.belt('gold',.07,.04,.036,'gold')
    s.cape(w.sh[0]+.06,.56,.05,None,'purple',1300,.0,1.05); w.fur('hair2',w.collar(.25),150,.075,.02,1500) if s.mat('hair2','hair','d8ccb8','8a7a68',rough=.9,bump=.9,grime=0) else 0; w.pauldron('gold',.1,rim=None,tris=240); w.hair(L=.24,n=220,tris=2600,curl=.008); w.beard(L=.2,n=230,tris=2000,wide=.2); w.crown('gold',10,.06); s.prim('ball',(0,s.eye[1]+.075*s.u,s.zf(s.eye[1]+.06*s.u)+.02),(.012,.016,.008),'head','gem',tris=40); w.cuffs('gold',1.5,1.95,.016,380)
    for i in range(4): s.prim('ball',(-.09+.06*i,w.nk-.17-.03*math.sin(i*1.05),s.zf(w.nk-.18,-.09+.06*i)+.045),(.02,.02,.01),'chest','gold',tris=60)
    k=s.J['fing1R'][0]; s.prim('ball',k+np.array([-.012,.012,0]),(.013,.013,.013),'fing1R','gem',tris=36,seg=8)
def jael(s):
    w=W(s,'brown',brow='140c0a',lip='8a3830',lidc='2a1412',shade=.95,iris='4a6a3a'); hair_(s,'1a100e','0a0606'); cl(s,'wine','6a1c2a','380e18',edge=.4); cl(s,'sand','a88a62','6e563c'); cl(s,'dark','3a2a2a','201616')
    w.boots('leather',w.kn-.08); w.legs('dark',low=w.kn-.12); w.shirt('sand',1.15,off=.01,puff=.008); s.shell(lambda c,q:w.hip+.0<c[1]<w.nk-.12 and w.armv(q)<.3,.018,'leather',900,.01,1,'helper-tights',4); w.robe('wine',w.an+.16,1.5,torn=.06,folds=9,front=lambda c:not(c[0]>.03 and c[2]>-.02 and c[1]<w.hip-.12),tris=1500); w.belt('dkleather',.04,.045,.034,'gold'); w.cuffs('leather',1.15,1.98,.012); w.cuffs('gold',.55,.7,.012,240)
    s.cape(w.sh[0]+.02,.36,.42,None,'wine',1100,.07,.9); s.shell(lambda c,q:w.nk-.06<c[1]<w.nk+.05 and w.armv(q)<.1,.03,'sand',500,.014,1,'helper-tights',5,puff=lambda P:.014*np.abs(np.sin(P[:,1]*60+P[:,0]*18))); w.hair(L=.46,n=250,tris=3400,curl=.004,rad=.015); w.crown('gold',0,.02)
    for i in range(5): s.prim('cone',(-.16+.026*i,w.hip-.06-.012*(i%2),s.zf(w.hip-.02,-.14+.024*i)+.05),(.009,.06,.009),'hips','iron',(180,0,0),30,seg=7)
def BD(sex='male',age='young',m=.6,w=.5,race=(.3,.3,.4),**e): return dict(sex=sex,age=age,muscle=m,weight=w,race=race,extra={k.replace('__','/').replace('_','-'):v for k,v in e.items()})
# ---------------------------------------------------------------- the town
def villager0(s): # a farmer
    w=W(s,'olive',brow='3a2a1c'); hair_(s,'5a4430','2e2018'); cl(s,'shirt','8a7a5e','5e5240'); cl(s,'pants','4a4034','2c2620'); cl(s,'vest','5a3e2a','36241a')
    w.boots(top=w.kn-.12); w.legs('pants',low=w.kn-.16); w.shirt('shirt',1.5); w.robe('shirt',w.kn+.2,1.15,tris=500,folds=6); s.shell(lambda c,q:w.hip+.0<c[1]<w.nk-.03 and w.armv(q)<.3 and not(abs(c[0])<.045 and c[2]>0),.024,'vest',700,.01,1,'helper-tights',5); w.belt(y=.04,h=.03); w.hair(L=.1,n=170,tris=1300,rad=.013); w.beard(L=.06,n=150,tris=900)
    y=s.eye[1]+.06*s.u; hat(s,w,'vest',.17,.08,None,300)
def villager1(s): # a mother
    w=W(s,'pale',brow='3a2418',lip='8a4038'); hair_(s,'6a3e24','3a2014'); cl(s,'dress','5a6470','38404a'); cl(s,'apron','a89c84','786e5c'); cl(s,'shawl','7a3a34','4a201e')
    w.boots(top=w.an+.12); w.robe('dress',.12,1.45,folds=11); w.shirt('dress',1.9); s.skirt(w.hip+.09,w.kn-.05,1.2,.045,'apron',420,front=lambda c:c[2]>.03 and abs(c[0])<.15,wave=.02); w.belt('apron',.09,.02,.034,None); w.hair(L=.2,n=200,tris=1900); s.cape(w.sh[0]+.03,.3,w.hip+.12,None,'shawl',700,.04,1.45); s.shell(lambda c,q:w.nk-.05<c[1]<w.nk+.02 and w.armv(q)<.1,.03,'shawl',260,.012,1,'helper-tights',5)
def villager2(s): # a man who was somebody's soldier
    w=W(s,'brown',brow='1a100c'); hair_(s,'1c1412','0c0808'); cl(s,'shirt','4c4a44','2e2c2a'); cl(s,'pants','3a332c','221e1a'); cl(s,'scarf','6e2a22','3e1614')
    w.boots(top=w.kn-.04); w.legs('pants',low=w.kn-.08); w.shirt('shirt',2.); w.plate('leather',w.hip+.0,off=.028,arm=.3); w.robe('shirt',w.kn+.14,1.2,tris=500,folds=6,torn=.02); w.belt('dkleather',.05,.035); w.pauldron('leather',.1,'L',rim=None,tris=200); w.cuffs('dkleather',1.3,1.98); s.shell(lambda c,q:w.nk-.06<c[1]<w.nk+.05 and w.armv(q)<.1,.034,'scarf',400,.014,1,'helper-tights',4,puff=lambda P:.014*np.abs(np.sin(P[:,1]*60+P[:,0]*18))); w.hair(L=.06,n=170,tris=1100,rad=.011,short=True); w.beard(L=.04,n=170,tris=1000)
def villager3(s): # an old one
    w=W(s,'olive',brow='a8a098',shade=.85); hair_(s,'b0a89c','787068'); cl(s,'robe','5c5444','3a342a'); cl(s,'cloak','4a4e5a','2c2f38')
    w.boots(top=w.an+.12); w.robe('robe',.14,1.4,folds=9,torn=.03); w.shirt('robe',1.9); w.belt('rope',.06,.02,buckle=None); s.cape(w.sh[0]+.04,.4,.45,None,'cloak',900,.05,1.35); w.hood('cloak',True,700,.03,.05,0); w.hair(L=.22,n=140,tris=1300); w.beard(L=.14,n=170,tris=1200)
# ---------------------------------------------------------------- the road's captains
def thrall(s):
    w=W(s,'white',glow='ff2018',lidc='4a1016',lip='6a1420',brow='14101a',shade=1.); hair_(s,'14121a','08080c'); cl(s,'black','1e1c26','0e0c14'); cl(s,'red','6a0c18','30060c',edge=.4); s.mat('iron','metal','4a4656','1e1c28',rough=.35,metal=1,bump=.9,edge=.8)
    w.boots('iron',w.kn+.02,.02,900); w.legs('black',low=w.kn-.04); w.shirt('black',2.); w.plate('iron',off=.034,tris=900); w.robe('black',w.kn-.05,1.3,tris=800,torn=.1,folds=8); w.robe('red',w.kn-.1,1.1,top=.05,off=.045,front=lambda c:c[2]>.05 and abs(c[0])<.08,tris=350,torn=.08); w.belt('dkleather',.07,.035); w.pauldron('iron',.135,rim='iron',spikes=3,tris=420,layers=3); w.cuffs('iron',1.05,1.98,.024,520); s.cape(w.sh[0]+.06,.6,.1,None,'red',1300,.2,1.); w.hair(L=.34,n=200,tris=2200)
    for sd in(1,-1): s.prim('cone',(sd*.13,w.nk+.07,-.06),(.05,.13,.012),'chest','iron',(0,0,-sd*14),60)
def witch(s):
    w=W(s,'dead',glow='7dff5a',lidc='1c2a16',lip='2a3018',brow='4a5240',shade=1.); hair_(s,'5a6450','30382c'); cl(s,'rag','32283c','1a1420',edge=.5); cl(s,'rag2','4a4a34','2a2a1e'); s.mat('glow','x','7dff5a',emit=1.,ao=.1,edge=0,grime=0)
    w.robe('rag',.03,1.75,torn=.24,folds=9,wave=.05); w.shirt('rag',1.7,puff=.025); s.skirt(w.hip+.06,.3,1.4,.05,'rag2',800,folds=7,torn=.26,wave=.04,front=lambda c:c[0]<.05); w.belt('rope',.05,.02,buckle=None); s.cape(w.sh[0]+.05,.5,.35,None,'rag',1100,.28,1.); w.hair(L=.5,n=230,tris=2800,curl=.012); w.fur('bone',lambda P,N:(P[:,1]>w.nk-.1)&(P[:,1]<w.nk)&(np.abs(P[:,0])<.2),34,.13,.011,500,(0,.5,-.3),grav=0.)
    hat(s,w,'rag',.25,.02,None,300); y=s.eye[1]+.07*s.u; z=(s.zf(y)+s.zb(y))/2; s.rope([(0,y,z),(0,y+.12,z-.02),(.03,y+.24,z-.07),(.09,y+.3,z-.14)],.1,'head','rag',340,1.,12,taper=.85)
    for i in range(4): x=-.12+.08*i; s.prim('ball',(x,w.hip-.04,s.zf(w.hip,x)+.06),(.022,.03,.022),'hips','glow' if i%2 else 'bone',tris=50,seg=10)
def werewolf(s):
    w=W(s,('4a3a30','2a201c'),glow='ffb81f',tris=3600,keep=lambda c,q:q['head']+q['neck']<.62,eyeson=False,rough=.85); hair_(s,'3c312a','1a1412','fur',edge=.45); hair_(s,'262020','100c0c','mane'); s.mat('nose','leather','141010','080606',rough=.3)
    e=s.eye; H=w.hd+np.array([0,.05,.05]); f='fur'
    s.prim('ball',H+[0,.07,.02],(.095,.09,.12),'head',f,tris=260); s.prim('ball',H+[0,.03,.16],(.056,.05,.12),'head',f,(8,0,0),200); s.prim('ball',H+[0,-.03,.13],(.042,.025,.1),'head',f,(20,0,0),120); s.prim('ball',H+[0,.055,.275],(.024,.02,.02),'head','nose',tris=40); s.prim('box',H+[0,-.002,.16],(.04,.012,.085),'head','gore',(14,0,0),40)
    for sd in(1,-1):
        s.prim('cone',H+[sd*.065,.19,-.02],(.034,.08,.016),'head',f,(0,0,-sd*14),50,seg=10); s.prim('ball',H+[sd*.045,.1,.115],(.014,.011,.012),'head','eyeglow',tris=36,seg=10); s.prim('ball',H+[sd*.048,.122,.105],(.032,.016,.03),'head',f,(0,0,sd*16),60)
        for i in range(4): s.prim('cone',H+[sd*(.026+.004*i),.008-.004*i,.25-.035*i],(.006,.022 if i in(0,3) else .014,.006),'head','bone',(180,0,0),12,seg=6); s.prim('cone',H+[sd*.026,-.015,.225-.035*i],(.005,.014,.005),'head','bone',tris=12,seg=6)
    B=s.BV=[o for o in s.parts if o['mat']=='fur'][0]
    w.fur(f,lambda P,N:(P[:,1]>w.hip-.1)&(P[:,1]<w.nk+.05)&(np.abs(P[:,0])<.4),420,.1,.017,3600,(0,-.9,0),'clav'); w.fur('mane',lambda P,N:(P[:,1]>w.nk-.16)&(P[:,1]<w.nk+.12)&(P[:,2]<.12),200,.19,.022,2200,(0,-.5,-.35),'clav')
    for b,p in(('thigh','L'),('thigh','R')): j=s.J[b+p][0]; s.strands(s.scatter(lambda P,N,x=j[0]:(P[:,1]<w.hip-.02)&(P[:,1]>w.kn-.1)&(P[:,0]*x>0)&(np.abs(P[:,0])<.3),110,seed=3),lambda p,n:n*.4+[0,-.9,-.1],.1,.017,f,900,5,.1,.01,.5,bone=lambda p,t,b=p:{'thigh'+b:1.} if p[1]>w.kn+.05 else {'shin'+b:1.})
    for p in 'LR': k=1 if p=='L' else -1; s.strands(s.scatter(lambda P,N:(P[:,0]*k>.3)&(np.linalg.norm(P-s.J['fore'+p][0],axis=1)<.2)&(np.linalg.norm(P-s.J['hand'+p][0],axis=1)>.05),80,seed=4),lambda _,n,v=s.J['hand'+p][0]-s.J['fore'+p][0]:n*.4+v*4,.09,.016,f,620,5,.05,.01,.5,bone='fore'+p)
    r=np.array([[0,-.0,0]])
    for p in 'LR':
        ix=s.J['_ix'+p][0]; pk=s.J['_pk'+p][0]; m=s.J['_mid'+p][0]; f2=s.J['fing2'+p][0]; d=m-f2; d/=np.linalg.norm(d)
        for i in range(4): c=f2+(ix-pk)*(.5-i/3)*1.; tip=c+d*.05; s.rope([tip,tip+d*.05+[0,.0,.015],tip+d*.1+[0,-.02,.02]],.011,'fing2'+p,'nose',36,1.,6,0,2,taper=.9)
    s.rope([(0,w.hip,s.zb(w.hip)),(0,w.hip-.12,-.24),(.03,w.hip-.35,-.32),(.0,w.hip-.5,-.3)],.05,'skirtB',f,200,1.,taper=.6); cl(s,'rag','4a3c34','2a221e'); s.skirt(w.hip+.04,w.kn+.05,1.2,.03,'rag',500,torn=.2,folds=6)
def golem(s): # what the graveyard gave back, in the wrong order
    w=W(s,('7a6c54','4a4032'),glow='59c8ff',tris=2600,keep=lambda c,q:True,eyeson=False,rough=.9); s.mat('soul','x','59c8ff',emit=1.,ao=.2,edge=0,grime=0); s.mat('moss','hair','4a5236','262c1c',rough=.95,bump=.9); J=s.J; rg=np.random.default_rng(3)
    skull(s,w,1.25,'soul')
    for i in range(7): # ribs like a cage
        y=w.hip+.14+.052*i; W0=.17+.035*math.sin(i/6*3); 
        for sd in(1,-1): s.rope([(sd*.015,y+.02,s.zb(y)-.05),(sd*W0*.9,y+.035,-.08),(sd*W0*1.12,y,.03),(sd*W0*.7,y-.03,s.zf(y)+.055),(sd*.03,y-.02,s.zf(y)+.075)],.017,'chest' if i>2 else 'spine','bone',110,.6,7,1,3)
    s.prim('ball',(0,w.nk-.24,s.zf(w.nk-.24)+.02),(.075,.1,.04),'chest','soul',tris=90)
    for i in range(9): y=w.hip+.02+.058*i; s.prim('cone',(0,y+.02,s.zb(y)-.08),(.028,.075,.03),'chest' if i>4 else 'spine','bone',(-115,0,0),40,seg=8)
    for sd in(1,-1):
        p='L' if sd>0 else 'R'; c=J['upArm'+p][0]; s.prim('ball',c+[sd*.03,.03,0],(.13,.11,.13),'clav'+p,'bone',(0,0,-sd*25),260,disp=.012)
        for j in range(3): s.prim('cone',c+[sd*(.05+.03*j),.12,-.06+.06*j],(.022,.09,.022),'clav'+p,'bone',(rg.uniform(-25,25),0,-sd*(20+12*j)),40,seg=8,disp=.0)
        a,b=J['fore'+p][0],J['hand'+p][0]
        for j in range(4): an=j*math.pi/2; o=np.array([math.cos(an)*.045,math.sin(an)*.02,math.sin(an)*.045]); s.rope([a+o*.7,(a+b)/2+o*1.5,b+o*1.1],.026,'fore'+p,'bone',80,1.,7,1,2)
        s.prim('ball',J['fing1'+p][0],(.07,.05,.075),'hand'+p,'bone',tris=130,disp=.01); a,b=J['thigh'+p][0],J['shin'+p][0]; s.rope([a*[1.3,1,1]+[0,-.05,.06],(a+b)/2+[sd*.03,0,.09],b+[0,.05,.07]],.045,'thigh'+p,'bone',130,.8); s.prim('ball',b+[0,0,.05],(.06,.07,.05),'shin'+p,'bone',tris=110,disp=.008); s.rope([b+[0,-.05,.05],J['foot'+p][0]+[0,.06,.05]],.04,'shin'+p,'bone',90,.8)
    w.fur('moss',lambda P,N:(P[:,1]>w.nk-.12)&(P[:,1]<w.nk+.02)&(np.abs(P[:,0])<.26),80,.09,.016,700); s.rope([(.0,w.hip+.1,.14),(.17,w.hip+.12,.02),(0,w.hip+.12,-.15),(-.17,w.hip+.1,.02),(0,w.hip+.09,.14)],.022,'hips','rope',160); s.skirt(w.hip+.05,w.kn+.08,1.2,.03,'rope',500,torn=.18,folds=5)
def skull(s,w,k=1.,glow='soul',jaw=True,bone='head',c=None,mat='bone',tris=1.):
    c=np.array(c if c is not None else w.hd+[0,.085*k,.02]); f=lambda *a:c+np.array(a)*k
    s.prim('ball',f(0,.03,-.015),(.083*k,.085*k,.1*k),bone,mat,tris=int(300*tris)); s.prim('box',f(0,-.02,.065),(.05*k,.035*k,.03*k),bone,mat,tris=int(120*tris),bev=.5); s.prim('box',f(0,-.055,.07),(.034*k,.016*k,.026*k),bone,mat,tris=int(60*tris),bev=.4)
    for sd in(1,-1): s.prim('ball',f(sd*.033,.008,.079),(.022*k,.021*k,.014*k),bone,'dkleather',tris=40); s.prim('ball',f(sd*.033,.008,.09),(.0095*k,.0095*k,.006*k),bone,glow,tris=24,seg=8); s.prim('ball',f(sd*.036,.04,.074),(.03*k,.012*k,.02*k),bone,mat,(0,0,sd*14),50); s.prim('ball',f(sd*.056,-.02,.05),(.02*k,.012*k,.035*k),bone,mat,tris=50)
    s.prim('cone',f(0,-.018,.098),(.011*k,.02*k,.006*k),bone,'dkleather',tris=16,seg=6)
    for i in range(6): x=(i-2.5)*.0105; s.prim('box',f(x,-.077,.092-abs(x)*.35),(.0045*k,.011*k,.004*k),bone,mat,tris=12,bev=.3)
    if jaw:
        s.prim('box',f(0,-.108,.055),(.036*k,.012*k,.035*k),bone,mat,(12,0,0),70,bev=.5)
        for i in range(6): x=(i-2.5)*.01; s.prim('box',f(x,-.094,.087-abs(x)*.35),(.004*k,.008*k,.004*k),bone,mat,tris=12,bev=.3)
def horns(s,w,mat,L=.3,r=.032,curve=1.,tris=200,up=1.):
    e=s.eye; u=s.u
    for sd in(1,-1): a=np.array([sd*.055*u,e[1]+.065*u,e[2]-.06*u]); s.rope([a-[sd*.01,.02,.0],a+np.array([sd*.35,.3*up,-.05])*L,a+np.array([sd*.6*curve,.75*up,-.12])*L,a+np.array([sd*.42*curve,1.25*up,.1])*L],r,'head',mat,tris,1.,10,1,5,taper=.88)
def demon(s):
    def veins(P,N,put):
        q=np.abs(np.sin(P[:,0]*24+3*np.sin(P[:,1]*13))*np.sin(P[:,1]*19+2*np.sin(P[:,0]*17+P[:,2]*21))); put(smooth(.10,.02,q)*(P[:,1]>w0[0]-.1),'ff6a1a',.75)
    w0=[1.]; w=W(s,'red',glow='ffd23d',lidc='160404',lip='1a0606',brow='100404',shade=1.,extra=veins,tris=6500,keep=lambda c,q:c[1]>.0,rough=.4); w0[0]=w.hip; s.mat('horn','bone','2a2020','0e0a0a',rough=.5,bump=1.); s.mat('hoof','leather','1a1212','0a0606'); s.mat('fire','x','ff7a1e',emit=1.,ao=.1,edge=0,grime=0); hair_(s,'2a1010','100606','fur'); cl(s,'rag','2c1a18','140c0c')
    horns(s,w,'horn',.27,.036); s.skirt(w.hip+.04,w.kn,1.2,.03,'rag',700,torn=.22,folds=7); w.belt('dkleather',.05,.03,.02,'iron'); w.cuffs('iron',1.5,1.95,.016,300); w.boots('hoof',w.an+.1,.02,400)
    for p in 'LR': k=1 if p=='L' else -1; s.strands(s.scatter(lambda P,N:(P[:,1]<w.kn+.04)&(P[:,1]>w.an)&(P[:,0]*k>0),90,seed=5),lambda p,n:n*.45+[0,-.9,0],.1,.018,'fur',700,5,.1,.01,.5,bone='shin'+p)
    for i in range(7): y=w.hip+.1+.07*i; s.prim('cone',(0,y,s.zb(y)-.03),(.016,.05,.018),'chest' if i>2 else 'spine','horn',(-120,0,0),30,seg=7)
    s.prim('ball',(0,w.nk-.21,s.zf(w.nk-.21)-.002),(.02,.075,.012),'chest','fire',tris=60)
    for sd in(1,-1): # wings, folded like a closed book
        J0=np.array([sd*.09,w.nk-.12,-.16]); el=J0+[sd*.28,.42,-.12]; tips=[el+[sd*.38,-.28,-.08],el+[sd*.26,-.68,-.05],el+[sd*.05,-.92,.0],J0+[sd*.05,-.5,-.12]]; s.rope([J0,(J0+el)/2+[0,.05,-.05],el],.03,'cape1','horn',110,1.,8); [s.rope([el,(el+q)/2+[sd*.04,.03,-.03],q],.016,'cape2','horn',80,1.,6,taper=.7) for q in tips[:3]]
        V=[];F=[]; seg=[J0]+tips[::-1]; n=8; P=[tips[3],tips[2],tips[1],tips[0]]
        for a,b in zip(P[:-1],P[1:]):
            k=len(V)
            for i in range(n+1):
                for j in range(n+1): u=i/n; v=j/n; p=el*(1-v)+(a*(1-u)+b*u)*v; p=p+np.array([0,.10*v*math.sin(math.pi*u),-.05*math.sin(math.pi*u)*v]); V.append(p)
            F+=[[k+i*(n+1)+j,k+i*(n+1)+j+1,k+(i+1)*(n+1)+j+1,k+(i+1)*(n+1)+j] for i in range(n) for j in range(n)]
        o=s.mesh('wing',V,F,{'cape1':np.full(len(V),.4),'cape2':np.full(len(V),.6)},'skin'); apply(o,'SOLIDIFY',thickness=.008,offset=0.); s.add(o,'skin',420,1,lambda P,N:(np.tile(X('3a0c0c'),(len(P),1)),np.full(len(P),.7)))
def warden(s):
    w=W(s,'dead',glow='ffb040',lidc='201810',shade=1.); cl(s,'mail','3e3c40','1e1d22',rough=.55,bump=1.1); cl(s,'coat','3a3230','1e1a1a'); s.mat('rust','metal','6a4a3a','3a2a28',rough=.6,metal=1,bump=1.,edge=.7)
    w.boots('iron',w.kn,.022,900); w.legs('mail',low=w.kn-.06); w.shirt('mail',2.,.018); w.plate('rust',off=.045,tris=900); w.robe('coat',w.kn-.12,1.3,torn=.1,folds=8,tris=900); w.belt('iron',.06,.045,.045,'gold'); w.pauldron('rust',.15,rim='iron',tris=420,layers=3); w.cuffs('iron',1.05,1.98,.026,520); s.cape(w.sh[0]+.07,.52,.25,None,'coat',1000,.2,1.); helm(s,w,'rust',None); s.shell(lambda c,q:w.nk-.05<c[1]<w.nk+.05 and w.armv(q)<.1,.04,'rust',360,.014,1,'helper-tights',5)
    j=s.J['handL'][0]; a=s.J['foreL'][0]; c=(a+j)/2+[.10,.0,.10]
    for i in range(4): s.prim('box',c+[.02,.0,-.21+.14*i],(.025,.52-.05*abs(i-1.5),.064),'foreL','wood',(0,0,38),110,sub=0,disp=.004) # a piece of the gate
    for y in(-.28,.26): s.prim('box',c+[.05+y*-.62,y*.8,0],(.012,.035,.29),'foreL','iron',(0,0,38),60)
    s.prim('ball',c+[.045,0,0],(.03,.07,.07),'foreL','iron',(0,0,38),110)
def doctor(s):
    w=W(s,'white',browon=False,eyeson=False); cl(s,'coat','201e20','0e0d10',edge=.6); s.mat('mask','leather','8a7a60','4a3e30',rough=.6,edge=.6); s.mat('lens','x','9aff5a',emit=1.,ao=0,edge=0,grime=0); s.mat('vial','x','b06aff',emit=1.,ao=0,edge=0,grime=0)
    w.boots('dkleather',w.an+.2); w.robe('coat',.06,1.5,folds=10); w.shirt('coat',2.); w.plate('dkleather',w.hip+.05,off=.024,arm=.2,tris=600); w.belt('leather',.06,.03); w.cuffs('leather',1.2,2.6,.016,600); s.cape(w.sh[0]+.05,.5,.12,None,'coat',1200,.08,1.1); s.cape(w.sh[0]+.05,.36,w.nk-.3,w.nk+.02,'dkleather',500,.02,1.5,z=.02); hat(s,w,'dkleather',.22,.1,'leather'); e=s.eye; u=s.u
    s.shell(lambda c,q:q['head']>.5 and c[1]>e[1]-.1*u and c[1]<e[1]+.075*u,.016,'mask',400,.008,1,'body',14); s.shell(lambda c,q:q['head']+q['neck']>.4 and c[2]<e[2]-.07*u,.022,'dkleather',400,.01,1,'body',10); s.rope([(0,e[1]-.03*u,e[2]-.01),(0,e[1]-.04*u,e[2]+.09),(0,e[1]-.075*u,e[2]+.19),(0,e[1]-.13*u,e[2]+.26)],.046,'head','mask',300,.8,12,1,5,taper=.86)
    for sd in(1,-1): s.prim('ball',(sd*e[0],e[1],e[2]+.02),(.021,.021,.012),'head','lens',tris=60); s.prim('ring',(sd*e[0],e[1],e[2]+.02),(.026,.026,.026),'head','gold',(90,0,0),90)
    for i in range(4): x=-.13+.085*i; z=s.zf(w.hip,x)+.07; s.prim('cyl',(x,w.hip-.02,z),(.014,.036,.014),'hips','vial' if i%2 else 'lens',tris=40,seg=9); s.prim('cyl',(x,w.hip+.024,z),(.009,.012,.009),'hips','wood',tris=20,seg=7)
def widow(s):
    w=W(s,'white',glow='6ab0ff',lidc='101830',lip='182040',brow='8088a0',shade=1.); hair_(s,'cdd4e4','8a92aa'); cl(s,'gown','b4bacb','6e7690',edge=.5); cl(s,'veil','8e98b4','565f7c',edge=.4)
    w.robe('gown',-.0,1.8,torn=.22,folds=12,wave=.05); w.shirt('gown',1.95,.01,puff=.008); s.skirt(w.hip+.07,.3,1.45,.045,'veil',800,folds=8,torn=.24,wave=.05); w.belt('veil',.06,.02,.02,None); s.cape(w.sh[0]+.02,.62,.05,None,'veil',1300,.35,1.); w.hair(L=.6,n=250,tris=3000,curl=.012); w.hood('veil',True,800,.03,.02,.0); w.fur('hair',w.collar(.2),60,.1,.012,500)
# ---------------------------------------------------------------- the lords
def antlers(s,mat,c,L=.5,r=.02,bone='head',tris=1.):
    for sd in(1,-1):
        m=lambda *a:np.array(c)+np.array([sd*a[0],a[1],a[2]])*L; s.rope([m(.08,0,0),m(.3,.35,-.12),m(.62,.75,-.1),m(.66,1.2,.05),m(.5,1.55,.12)],r,bone,mat,int(220*tris),1.,9,1,5,taper=.8)
        for a,b,d in(((.22,.25,-.1),(.2,.5,.12),(.26,.72,.24)),((.45,.55,-.12),(.72,.62,.05),(.98,.85,.12)),((.63,.85,-.08),(.86,1.05,-.12),(1.05,1.35,-.08)),((.67,1.1,.02),(.48,1.2,.14),(.36,1.42,.24))): s.rope([m(*a),m(*b),m(*d)],r*.62,bone,mat,int(80*tris),1.,7,1,4,taper=.85)
def pale(s):
    w=W(s,'white',glow='ff1a2a',lidc='3a0c18',lip='5a1420',brow='d0ccd8',shade=1.); hair_(s,'d8d4de','9490a4'); cl(s,'black','201e2a','0e0d14',edge=.55); cl(s,'grey','4a4656','26242e',edge=.5); cl(s,'red','7a0e20','3a060e'); hair_(s,'a8a2b0','5a5666','fur')
    w.robe('black',-.02,1.7,torn=.18,folds=12,wave=.045,tris=1900); w.shirt('black',2.); s.skirt(w.hip+.06,.2,1.35,.05,'grey',900,folds=8,torn=.2,front=lambda c:not(c[2]>0 and abs(c[0])<.09),wave=.035); w.robe('red',.3,1.1,top=.06,off=.05,front=lambda c:c[2]>.05 and abs(c[0])<.075,tris=420,torn=.08); w.belt('dkleather',.07,.03,.03,'iron'); w.cuffs('grey',1.3,1.95,.02,420); s.cape(w.sh[0]+.08,.72,-.0,None,'black',1700,.25,1.1); w.fur('fur',w.collar(.27),210,.15,.022,2200); w.hair(L=.62,n=270,tris=3400); w.beard(L=.0,n=1,tris=20,mus=False) if 0 else None
    c=w.crown('iron',0); antlers(s,'bone',c+[0,.0,-.0],.42,.022); [s.prim('cone',(.03*(i-2.5),w.nk-.15-.03*math.sin(i*.62),s.zf(w.nk-.17,.03*(i-2.5))+.05),(.008,.026,.008),'chest','bone',(180,0,0),20,seg=6) for i in range(6)]
def mire(s):
    def weed(P,N,put): put(smooth(.55,.75,np.sin(P[:,0]*16)*np.sin(P[:,1]*13+1)*np.sin(P[:,2]*15)+.3),'3a4a2a',.7)
    w=W(s,('6a7c68','3e4c40'),glow='c8ff5a',lidc='141c10',lip='1c2a18',brow='1e2a1a',shade=1.,extra=weed); hair_(s,'2a3826','121a12'); cl(s,'rag','3a4a3a','1a241c',edge=.4,rough=.5); cl(s,'weed','5a6a2e','323e1a',edge=.4,rough=.5); s.mat('egg','x','b8ff5a',emit=.7,ao=.4,edge=.1,grime=0,var=.3)
    w.robe('rag',-.03,2.3,torn=.2,folds=9,wave=.09,tris=2200); w.shirt('rag',1.3,puff=.02); s.skirt(w.hip+.06,.15,1.9,.05,'weed',1000,folds=7,torn=.35,wave=.08,front=lambda c:math.sin(c[0]*30+c[2]*22)>-.3); s.cape(w.sh[0]+.05,.6,.1,None,'weed',1200,.4,1.); w.hair(L=.95,n=300,tris=4200,curl=.014,steps=13); w.fur('weed',w.collar(.26),90,.22,.017,1000); w.crown('wood',11,.11,lean=0); w.cuffs('weed',1.2,1.9,.012,380,puff=lambda P:.01*np.abs(np.sin(P[:,1]*60)))
    for i in range(9): a=i*.7+.3; y=w.hip-.05-.06*(i%3); s.prim('ball',(.19*math.sin(a),y,.17*math.cos(a)+.02),(.034,.04,.034),'hips','egg',tris=70,seg=12)
def choir(s):
    w=W(s,('b4a490','7a6a5a'),glow='ff5a3a',lidc='2a0c0c',lip='3a0a10',shade=1.); cl(s,'dark','2a1a24','140c12',edge=.5); cl(s,'white','c4b8a0','867a66',edge=.35); cl(s,'red','6e1524','360a12'); s.mat('mouth','x','ff5a3a',emit=.8,ao=.3,edge=0,grime=0)
    w.robe('dark',.0,1.6,torn=.08,folds=12); w.shirt('dark',2.); s.skirt(w.nk-.24,w.kn-.05,1.7,.03,'white',1600,folds=13,torn=.05,wave=.05,legs=.4); s.shell(lambda c,q:w.nk-.27<c[1]<w.nk+.0 and w.armv(q)<.6,.035,'white',700,.01,1,'helper-tights',5); s.cape(w.sh[0]+.05,.42,w.nk-.34,w.nk+.02,'red',900,.03,1.6,z=.02); s.cape(w.sh[0]+.07,.6,.05,None,'red',1300,.1,.9); w.hair(L=.1,n=120,tris=900) if hair_(s,'2a2020') else None
    for x,y,z,k in((.17,.13,-.05,.95),(-.17,.13,-.05,.95),(0,.27,-.07,1.05)): # borrowed faces
        c=w.hd+np.array([x,y,z]); s.prim('ball',c,(.066*k,.09*k,.07*k),'head','skin',tris=220); s.prim('ball',c+[0,-.028*k,.06*k],(.02*k,.026*k,.012*k),'head','gore',tris=50)
        for sd in(1,-1): s.prim('ball',c+[sd*.025*k,.018*k,.061*k],(.012*k,.009*k,.006*k),'head','gore',tris=30,seg=8); s.prim('ball',c+[sd*.026*k,.036*k,.055*k],(.02*k,.007*k,.012*k),'head','skin',(0,0,-sd*12),40)
        s.prim('ball',c+[0,.0,.068*k],(.009*k,.02*k,.01*k),'head','skin',tris=30,seg=8); s.rope([w.hd+[x*.3,.02,-.03],c-[0,.05,.01]],.035,'head','skin',60)
    r=np.random.default_rng(2)
    for i in range(11): # and mouths where the buttons were
        a=r.uniform(-1.1,1.1); y=w.hip-.28+.075*i*.62; x=.24*math.sin(a); h=s.parts[-1]; z=.30*math.cos(a)+.03; s.prim('ring',(x,y,z),(.034,.034,.02),'skirtF' if y<w.hip else 'spine','gore',(90,math.degrees(a)*0,r.uniform(-30,30)),70,seg=10); s.prim('ball',(x,y,z-.006),(.028,.02,.01),'skirtF' if y<w.hip else 'spine','mouth',tris=30,seg=8)
def ferry(s):
    w=W(s,('8aa09c','566a6c'),glow='7fe8ff',lidc='0c181c',lip='2a3a3c',brow='c0ccc8',shade=1.); hair_(s,'9aa8a4','5c6a68'); cl(s,'oil','2c3c42','141e22',rough=.45,edge=.55); cl(s,'net','5a5a48','32322a',bump=1.3); s.mat('lamp','x','7fe8ff',emit=1.,ao=.1,edge=0,grime=0)
    w.robe('oil',-.0,1.65,torn=.14,folds=9,wave=.05); w.shirt('oil',2.,.022); s.cape(w.sh[0]+.08,.62,.0,None,'oil',1500,.2,1.15); w.hood('oil',True,1000,.045,.12,.26); w.beard(L=.42,n=230,tris=2200); w.belt('rope',.06,.03,.03,None); s.skirt(w.hip+.04,.35,1.3,.045,'net',700,folds=6,torn=.2,front=lambda c:c[0]>-.02); w.pauldron('wood',.12,'R',rim='rope',tris=280)
    for i in range(7): x=-.12+.04*i; y=w.nk-.2-.03*math.sin(i*.52); s.prim('cyl',(x,y,s.zf(y,x)+.055),(.019,.019,.004),'chest','gold',(90,0,0),44,seg=14) # paid in advance
    p=(.22,w.hip-.14,.1); s.prim('cyl',p,(.04,.055,.04),'hips','lamp',tris=70,seg=8); [s.prim('cyl',(p[0],p[1]+d,p[2]),(.05,.009,.05),'hips','iron',tris=50,seg=8) for d in(-.06,.06)]; s.rope([(-.2,w.hip,.08),(-.24,w.hip-.2,.1),(-.18,w.hip-.36,.12),(-.12,w.hip-.2,.14),(-.14,w.hip,.13)],.018,'hips','rope',160)
def oldwick(s):
    w=W(s,('3a2c24','1e1612'),keep=lambda c,q:w_h(q) or .0<q['neck'] and c[1]<s.J['head'][0][1]+.02,eyeson=False); cl(s,'coat','4a3826','281e16',edge=.6); cl(s,'cloak','3a3026','1c1612'); s.mat('flame','x','ffb84a',emit=1.,ao=0,edge=0,grime=0); hair_(s,'c8b070','7a6236','wax',bump=.4,edge=.6,rough=.4)
    w.boots('dkleather',w.kn-.05); w.legs('coat',low=w.kn-.1); w.robe('coat',.2,1.5,torn=.1,folds=8,front=lambda c:not(c[2]>.02 and abs(c[0])<.05+.08*(w.hip-c[1]))); w.shirt('coat',2.,.02); w.belt('leather',.06,.04); w.cuffs('leather',1.2,2.,.02); s.cape(w.sh[0]+.08,.55,.15,None,'cloak',1300,.2,1.1); s.cape(w.sh[0]+.06,.4,w.nk-.26,w.nk+.03,'coat',700,.05,1.6,z=.02); c=w.hd+np.array([0,.11,.01]) # his head is the lamp
    s.prim('box',c,(.066,.1,.066),'head','flame',tris=60); [s.prim('box',c+[x,0,z],(.011,.12,.011),'head','iron',tris=30) for x in(-.078,.078) for z in(-.078,.078)]; s.prim('box',c-[0,.125,0],(.1,.014,.1),'head','iron',tris=50); s.prim('box',c+[0,.125,0],(.108,.014,.108),'head','iron',tris=50); s.prim('cone',c+[0,.19,0],(.105,.06,.105),'head','iron',tris=80,seg=4); s.prim('ring',c+[0,.27,0],(.032,.032,.032),'head','iron',(90,0,0),80); [s.prim('box',c+[0,y,.077],(.074,.006,.004),'head','iron',tris=20) for y in(-.04,.04)]
    for i in range(6): a=i*1.05+.4; p=np.array([.2*math.sin(a),w.hip-.1,.19*math.cos(a)]); s.prim('cyl',p,(.02,.055+.01*(i%3),.02),'hips','wax',tris=50,seg=10); s.prim('ball',p+[0,.09+.01*(i%3),0],(.01,.024,.01),'hips','flame',tris=24,seg=7)
    s.strands(s.scatter(lambda P,N:(P[:,1]>w.nk-.1)&(P[:,1]<w.nk+.02)&(np.abs(P[:,0])<.2)&(N[:,1]>0),40),lambda p,n:n*.3+[0,-1,0],.16,.02,'wax',500,6,.4,.045,.9,bone='chest')
# ---------------------------------------------------------------- the horde: painted at full detail, worn by a thousand triangles
def matted(s,w,locks=0,L=.2,off=.017,tris=90): # at this size loose strands come out as spikes: a cap that has not been washed, and a few heavy ropes of it
    e=s.eye; s.shell(lambda c,q:q['head']>.5 and (c[1]>e[1]+.055*s.u or c[1]>e[1]-.075*s.u and c[2]<e[2]-.095*s.u) and c[2]<e[2]+.02*s.u,off,'hair',tris,.012,1,ease=2,puff=lambda P:.007*np.sin(P[:,0]*90)*np.sin(P[:,1]*70+P[:,2]*80))
    hd=w.hd
    for i in range(locks):
        a=1.75+i*2.78/max(1,locks-1); d=np.array([math.sin(a),0,math.cos(a)]); r=.088*s.u; l=L*(.8+.35*((i*7)%3)/2); y=e[1]+.02
        s.rope([hd*[1,0,1]+d*r*.9+[0,y+.05,0],hd*[1,0,1]+d*r*1.18+[0,y-.03,0],hd*[1,0,1]+d*r*1.3+[0,y-l*.55,-.01],hd*[1,0,1]+d*r*1.22+[0,y-l,-.015]],.024,'head','hair',22,.5,5,1,2,taper=.55)
def shambler(s): # a parishioner, opened
    def rot(P,N,put): put(smooth(.35,.75,np.sin(P[:,0]*31+1)*np.sin(P[:,1]*27)*np.sin(P[:,2]*29)+.4),'3a2a24',.6); put(np.exp(-(np.linalg.norm(P-np.array([.05,w0[0],w0[1]]),axis=1)/.05)**2),'5a1010',.95)
    J=s.J; w0=[J['head'][0][1]+.06,s.V[:,2].max()*.0+.12]; w=W(s,'dead',glow='e8f090',lidc='1c1412',lip='2a1210',brow='2a221a',shade=1.,extra=rot,tris=900,keep=lambda c,q:c[1]>J['neck'][0][1]-.3 or W.armv(q)>.4 or c[1]<J['shinL'][0][1]+.1); hair_(s,'2c241c','14100c'); cl(s,'shirt','6a5e4a','3a3226',edge=.5); cl(s,'pants','3a3432','1e1a1a')
    w.legs('pants',tris=150,low=w.kn+.02); w.robe('shirt',w.kn+.1,1.25,torn=.2,folds=6,tris=170); s.shell(lambda c,q:w.hip-.05<c[1]<w.nk-.01 and w.armv(q)<.5 and not(c[0]>.02 and c[2]>0 and c[1]>w.hip+.12) or w.armv(q)>=.5 and w.al(c)<(1.2 if c[0]<0 else .5),.016,'shirt',240,.008,1,'helper-tights',3,puff=lambda P:.02*np.abs(np.sin(P[:,1]*31+P[:,0]*17)))
    for i in range(4): y=w.nk-.14-.055*i; s.rope([(.02,y,s.zf(y,.02)+.012),(.07,y+.01,s.zf(y,.07)+.016),(.13,y+.03,s.zf(y,.12)+.01)],.013,'chest','bone',14,.8,6,1,2)
    s.prim('ball',(.075,w.nk-.24,s.zf(w.nk-.24,.07)-.01),(.07,.12,.03),'chest','gore',tris=36,disp=.01); matted(s,w,5,.13)
def ghoul(s):
    J=s.J; w=W(s,'grey',glow='ff3a2a',lidc='1a0c10',lip='2a0a10',browon=False,shade=1.,tris=950,keep=lambda c,q:True,extra=lambda P,N,put:put(smooth(.2,.7,np.sin(P[:,0]*23)*np.sin(P[:,1]*19+2)*np.sin(P[:,2]*21)+.2),'3a2c3a',.6)); cl(s,'rag','4a3830','241a18')
    s.prim('ball',s.mouth+np.array([0,-.012,.0]),(.032,.03,.022),'head','gore',tris=20); [s.prim('cone',s.mouth+np.array([(i-2)*.011,.006 if i%2 else -.03,.02]),(.004,.012,.004),'head','bone',(180*(i%2),0,0),6,seg=5) for i in range(5)]; s.skirt(w.hip+.03,w.kn+.1,1.15,.02,'rag',110,torn=.2,folds=5)
    for i in range(7): y=w.hip+.05+.075*i; s.prim('cone',(0,y,s.zb(y)-.03),(.018,.055,.02),'chest' if i>3 else 'spine','bone',(-120,0,0),10,seg=6)
    for p in 'LR': k=J['_mid'+p][0]; d=k-J['fing2'+p][0]; d/=np.linalg.norm(d); [s.prim('cone',k+d*.012+np.array([0,0,(i-1)*.022]),(.007,.06,.007),'fing2'+p,'bone',(0,0,(-1 if p=='L' else 1)*(180-38)),6,seg=5) for i in range(3)]
def imp(s):
    w=W(s,'red',glow='ffb02e',lidc='140404',lip='1a0404',brow='100404',shade=1.,tris=820,keep=lambda c,q:True,extra=lambda P,N,put:put(smooth(.14,.03,np.abs(np.sin(P[:,0]*22+3*np.sin(P[:,1]*11))*np.sin(P[:,1]*17+P[:,2]*14))),'ff6a1a',.8)); s.mat('horn','bone','2a2020','0e0a0a'); cl(s,'rag','2c1a18','140c0c'); horns(s,w,'horn',.2,.028,tris=26); s.skirt(w.hip+.03,w.kn+.12,1.1,.02,'rag',80,torn=.2,folds=5)
    for sd in(1,-1):
        a=np.array([sd*.06,w.nk-.12,-.12]); e=a+[sd*.3,.38,-.1]; q=[e+[sd*.3,-.3,0],e+[sd*.12,-.62,0],a+[sd*.03,-.3,-.03]]; V=[a,e,*q]; o=s.mesh('w',V,[[0,1,2],[0,2,3],[0,3,4]],'cape1','skin'); apply(o,'SOLIDIFY',thickness=.014,offset=0.); s.add(o,'skin',24,0,lambda P,N:(np.tile(X('3a0c0c'),(len(P),1)),np.full(len(P),.8)))
def rogue(s):
    w=W(s,'olive',lidc='2a1a16',shade=.8,tris=420); cl(s,'coat','4e3a2c','2a1e18',edge=.55); cl(s,'red','7a2420','3e0e10'); cl(s,'pants','33302e','1a1818'); w.boots('dkleather',w.kn-.06,tris=120); w.legs('pants',tris=110,low=w.kn-.02); w.shirt('coat',2.,tris=260); w.robe('coat',w.kn+.05,1.25,tris=130,folds=6,torn=.06); w.belt('dkleather',.05,.035,buckle=None,tris=50); w.hood('red',True,150,.034,.06,.18); s.shell(lambda c,q:q['head']>.5 and c[1]<s.eye[1]-.018*s.u and c[2]>s.eye[2]-.09*s.u,.018,'red',60,.006,1,'body',6)
    a,b=s.J['handR'][0],s.J['fing1R'][0]; g,R=s.grip['R']; s.prim('box',g+R@np.array([0,0,.36]),(.022,.004,.26) if 0 else (.026,.005,.26),'handR','steel',tris=16)
def wickling(s): # a walking candle, half melted
    w=W(s,('9a8454','6a5632'),keep=lambda c,q:W.armv(q)>.3 or c[1]<s.J['shinL'][0][1],eyeson=False,tris=430); s.mat('wax','x','b09658','6e582e',rough=.4,bump=.2,edge=.5,ao=.9); s.mat('fire','x','ffa02a',emit=1.,ao=0,edge=0,grime=0); w.robe('wax',.04,1.6,top=.13,torn=.05,folds=8,tris=210,wave=.05); H=w.hd
    s.prim('cyl',(0,(w.hip+H[1])/2+.09,0),(.135,(H[1]-w.hip)/2+.12,.115),'chest','wax',tris=120,bev=.3,disp=.022); s.prim('cyl',H+[0,.09,0],(.082,.12,.084),'head','wax',tris=70,bev=.35,disp=.012)
    for i in range(12): a=i*.55; L=.12+.16*((i*7)%5)/5; r=.12+.02*(i%2); s.rope([(r*.6*math.sin(a),w.nk+.03,r*.6*math.cos(a)),(r*1.15*math.sin(a),w.nk-.06,r*1.1*math.cos(a)),(r*1.25*math.sin(a),w.nk-.08-L,r*1.15*math.cos(a))],.022,'chest','wax',12,1.,6,1,2)
    for sd in(1,-1): s.prim('ball',H+[sd*.03,.10,.078],(.017,.026,.012),'head','dkleather',tris=12,seg=8)
    s.prim('ball',H+[0,.03,.08],(.022,.036,.012),'head','dkleather',tris=12,seg=8); s.prim('cone',H+[0,.31,0],(.042,.115,.042),'head','fire',tris=26,seg=8); s.prim('cyl',H+[0,.22,0],(.008,.03,.008),'head','dkleather',tris=8,seg=5)
def hanged(s):
    w=W(s,('7a7262','4e463c'),keep=lambda c,q:W.hands(q) or W.armv(q)>.5 and w_al(s,c)>1. or c[1]<s.J['footL'][0][1]+.1,eyeson=False,tris=330); cl(s,'sack','9a8558','5e4e32',bump=1.3,edge=.4); cl(s,'coat','3c3834','201c1a',edge=.5); w.legs('coat',tris=130); w.shirt('coat',1.5,.03,tris=280,puff=.03); w.robe('coat',w.kn-.05,1.25,torn=.16,folds=6,tris=130)
    s.shell(lambda c,q:q['head']+q['neck']>.5,.034,'sack',170,.01,1,'body',22,lambda P,N:(np.tile(X('0c0806'),(len(P),1)),np.maximum.reduce([np.exp(-(((P[:,0]-sd*s.eye[0])/.017)**2+((P[:,1]-s.eye[1])/.02)**2)**2)*(P[:,2]>0) for sd in(1,-1)]+[np.exp(-((np.abs(np.sin(P[:,0]*150))*.012+np.abs(P[:,1]-s.mouth[1]))/.012)**2)*(P[:,2]>0)*(np.abs(P[:,0])<.05)])))
    y=w.nk+.02; r=.125
    for d in(0,.03): s.rope([(r*math.sin(a),y+d+.01*math.sin(a*2),r*math.cos(a)) for a in np.linspace(0,6.28,8)],.02,'neck','rope',44,1.,6,1,2)
    s.rope([(.08,y,.06),(.13,y-.2,.16),(.1,w.hip+.05,.2),(.16,w.hip-.25,.2)],.02,'chest','rope',40,1.,6,1,2); [s.rope([(-.2,w.hip+.12+.1*i,s.zf(w.hip+.12)*.6),(0,w.hip+.15+.1*i,s.zf(w.hip+.15+.1*i)+.05),(.2,w.hip+.2+.1*i,.05)],.018,'spine','rope',24,1.,6,1,2) for i in range(3)]
def husk(s): # sent out to light the way. The lamp is still going; it is only the man that went out
    w=W(s,('6e6658','443c32'),keep=lambda c,q:W.hands(q) or W.armv(q)>.6 and w_al(s,c)>1.3 or c[1]<s.J['footL'][0][1]+.1,eyeson=False,tris=250); cl(s,'coat','2e2c30','151418',bump=1.2,edge=.6); s.mat('fire','x','ffb040',emit=1.,ao=0,edge=0,grime=0); w.legs('coat',tris=90); w.shirt('coat',1.6,.03,tris=230,puff=.025); w.robe('coat',.14,1.45,torn=.22,folds=7,tris=190); w.hood('coat',tris=150)
    y=w.hip+.28; z=s.zf(y,0)+.05; s.prim('box',(0,y,z),(.05,.07,.045),'spine','fire',tris=14); [s.prim('box',(x,y,z+k),(.008,.085,.008),'spine','iron',tris=12) for x in(-.055,.055) for k in(-.05,.05)]; [s.prim('box',(0,y+d,z),(.068,.012,.062),'spine','iron',tris=12) for d in(-.08,.08)]
    s.prim('ball',w.hd+[0,.02,.03],(.07,.09,.05),'head','dkleather',tris=24,seg=8)
def w_al(s,c):
    J=s.J; sd='L' if c[0]>0 else 'R'; b,d=J['fore'+sd][0],J['hand'+sd][0]; return 1+(c-b)@(d-b)/((d-b)@(d-b))
def drowned(s):
    w=W(s,'blue',glow='bff6ff',lidc='14242a',lip='1c2c34',browon=False,shade=1.,tris=620,rough=.3,keep=lambda c,q:c[1]>s.J['neck'][0][1]-.06 or W.armv(q)>.5 or c[1]<s.J['shinL'][0][1]); cl(s,'shirt','34504e','1a2a2c',rough=.45); cl(s,'weed','5a7034','34441c',rough=.45); hair_(s,'16241f','0a1210',rough=.3); w.shirt('shirt',1.3,tris=220,puff=.02); w.robe('shirt',.25,1.45,torn=.22,folds=7,tris=190); matted(s,w,9,.34); w.fur('weed',w.collar(.26),34,.3,.022,190)
def crawler(s): # the marsh kept this one a long time
    w=W(s,('66724e','343c28'),glow='c8ff5a',lidc='14180c',lip='20240e',browon=False,shade=1.,tris=760,rough=.3,keep=lambda c,q:True,extra=lambda P,N,put:put(smooth(.1,.7,np.sin(P[:,0]*21)*np.sin(P[:,1]*17+2)*np.sin(P[:,2]*19)+.15),'2a3018',.7)); cl(s,'rag','2c3428','161c14',rough=.5); cl(s,'weed','6a7a34','34441c',rough=.45); hair_(s,'16241f','0a1210',rough=.3); s.skirt(w.hip+.03,w.kn+.14,1.15,.02,'rag',70,torn=.25,folds=5); matted(s,w,5,.24,tris=60); w.fur('weed',lambda P,N:(P[:,1]>w.hip+.1)&(P[:,1]<w.nk)&(P[:,2]<-.05)&(np.abs(P[:,0])<.2),26,.2,.03,100,(0,-1,0),grav=.05)
    s.prim('ball',s.mouth+np.array([0,-.016,.0]),(.036,.036,.022),'head','gore',tris=16)
    for i in range(6): y=w.hip+.08+.08*i; s.prim('ball',(0,y,s.zb(y)-.005),(.024,.03,.024),'chest' if i>3 else 'spine','bone',tris=12,seg=8)
def w_h(q): return W.hands(q)
# how things that are not heroes carry themselves
Z=dict(loop=1)
HUNCH=dict(spine=(16,0,0),chest=(12,0,0),neck=(-14,0,0),head=(-10,0,0))
def beast_(**k): return {**dict(idle=('Zombie_Idle_Loop',0,1,2.6,Z),run=('Sprint_Loop',0,1,.62,dict(loop=1,add=HUNCH)),atk1=('Zombie_Scratch',0,1,.5,dict(hit=.36)),atk2=('Melee_Hook',0,1,.5,dict(hit=.36,add=HUNCH)),atk3=('Sword_Attack',0,.72,.66,dict(hit=.38,add=HUNCH)),heavy=('TreeChopping_Loop',0,1,.8,dict(hit=.4))),**k}
FLOAT={**dict(idle=('Idle_Lantern_Loop',0,1,3.,Z),run=('Walk_Loop',0,1,1.3,dict(loop=1,amp=dict(thighL=.45,thighR=.45,shinL=.5,shinR=.5))),atk1=('Spell_Simple_Shoot',0,1,.6,dict(hit=.34)))}
def horde(walk,wd,atk,a0=0,a1=1,**k): return dict(walk=(walk,0,1,wd,dict(loop=1,**k)),atk=(atk,a0,a1,.42,dict(hit=.3)),fall=('Hit_Knockback',0,.8,.6,{}))
MO={**{f'villager{i}':dict(idle=('Idle_Loop',0,1,3.+.3*i,Z)) for i in range(4)},'werewolf':beast_(),'golem':beast_(run=('Walk_Loop',0,1,.9,dict(loop=1,add=HUNCH))),'demon':beast_(idle=('Sword_Idle',0,1,2.,Z)),'witch':FLOAT,'widow':FLOAT,'mire':FLOAT,'pale':dict(run=FLOAT['run']),'choir':dict(idle=('Idle_Talking_Loop',0,1,3.2,Z),run=FLOAT['run']),'oldwick':dict(idle=FLOAT['idle']),
 'shambler':horde('Zombie_Walk_Fwd_Loop',1.5,'Zombie_Scratch',add=dict(neck=(-24,0,0),head=(-24,0,6))),'ghoul':horde('Sprint_Loop',.8,'Zombie_Scratch',add=dict(spine=(24,0,0),chest=(16,0,0),neck=(-20,0,0),head=(-16,0,0))),'imp':horde('Jog_Fwd_Loop',.8,'Melee_Hook'),'rogue':horde('Jog_Fwd_Loop',.8,'Sword_Regular_A'),'wickling':horde('Walk_Loop',1.1,'Zombie_Scratch'),'husk':horde('Zombie_Walk_Fwd_Loop',1.5,'Zombie_Scratch',add=dict(head=(16,0,8))),'hanged':horde('Zombie_Walk_Fwd_Loop',1.7,'TreeChopping_Loop',add=dict(neck=(0,0,26),head=(6,0,16))),'drowned':horde('Zombie_Walk_Fwd_Loop',1.5,'Zombie_Scratch',add=dict(neck=(-20,0,0),head=(-22,0,12)))}
CAST={'nazarite':(NAZ,nazarite,1024),
 'shepherd':(E(body=BD(age='old',m=.6,w=.55),height=1.84),shepherd,1024),'judge':(E(body=BD(m=.85,w=.7,race=(.1,.1,.8)),height=1.95),judge,1024),'prophet':(E(body=BD(age='old',m=.45,w=.22),height=1.88,hand=1.18),prophet,1024),'exorcist':(E(body=BD(m=.6,w=.42,race=(.1,.1,.8)),height=1.86),exorcist,1024),
 'watchman':(E(body=BD(m=.7,w=.45),height=1.83),watchman,1024),'horseman':(E(body=BD(m=.85,w=.55),height=1.92),horseman,1024),'job':(E(body=BD(age='old',m=.55,w=.12),height=1.84,hand=1.16),job,1024),'solomon':(E(body=BD(m=.65,w=.6,race=(.6,.2,.2)),height=1.88),solomon,1024),'villager0':(E(body=BD(m=.6,w=.5),height=1.78),villager0,512),'villager1':(E(body=BD('female',m=.45,w=.5,race=(.1,.2,.7)),height=1.68),villager1,512),'villager2':(E(body=BD(m=.75,w=.55,race=(.5,.2,.3)),height=1.84),villager2,512),'villager3':(E(body=BD(age='old',m=.4,w=.4),height=1.72),villager3,512),
 'shambler':(E(body=BD(m=.45,w=.35),height=1.76,head=1.16,hand=1.25,facetex=.6),shambler,512),'ghoul':(E(body=BD(m=.55,w=.05,arms__l_upperarm_scale_vert_incr=1.,arms__l_lowerarm_scale_vert_incr=1.),height=1.74,head=1.18,hand=1.35,facetex=.6),ghoul,512),'imp':(E(body=BD(m=.75,w=.2),height=1.7,head=1.3,hand=1.35,facetex=.6),imp,512),'rogue':(E(body=BD(m=.6,w=.4),height=1.8,facetex=.6),rogue,512),'wickling':(E(body=BD(m=.3,w=.3),height=1.76,hand=1.2,facetex=.3),wickling,512),'husk':(E(body=BD(m=.35,w=.25),height=1.9,hand=1.35,facetex=.3),husk,512),'hanged':(E(body=BD(m=.9,w=.95),height=1.84,head=1.2,hand=1.4,facetex=.6),hanged,512),'crawler':(E(body=BD(m=.5,w=.1,arms__l_upperarm_scale_vert_incr=1.,arms__l_lowerarm_scale_vert_incr=1.,legs__l_lowerleg_scale_vert_incr=1.) if 0 else BD(m=.5,w=.1,arms__l_upperarm_scale_vert_incr=1.,arms__l_lowerarm_scale_vert_incr=1.),height=1.74,head=1.2,hand=1.6,facetex=.6),crawler,512),'drowned':(E(body=BD(m=.45,w=.55),height=1.78,head=1.14,hand=1.25,facetex=.6),drowned,512),
 'thrall':(E(body=BD(m=.85,w=.5,race=(0,0,1)),height=1.9),thrall,1024),'werewolf':(E(body=BD(m=1.,w=.6,torso__torso_vshape_incr=1.,arms__l_upperarm_scale_vert_incr=.8,arms__l_lowerarm_scale_vert_incr=.8),height=1.86,hand=1.4),werewolf,1024),'witch':(E(body=BD('female','old',m=.4,w=.15,race=(0,.1,.9)),height=1.76,hand=1.3,head=1.2),witch,1024),'golem':(E(body=BD(m=1.,w=.7,torso__torso_vshape_incr=1.),height=1.85,hand=1.5),golem,1024),'demon':(E(body=BD(m=1.,w=.55,torso__torso_vshape_incr=1.),height=1.9,hand=1.35),demon,1024),
 'warden':(E(body=BD(m=.95,w=.8),height=1.92),warden,1024),'doctor':(E(body=BD(m=.5,w=.3),height=1.92),doctor,1024),'widow':(E(body=BD('female',m=.4,w=.2,race=(0,.2,.8)),height=1.84,hand=1.25),widow,1024),
 'pale':(E(body=BD(age='old',m=.55,w=.15,race=(0,0,1)),height=1.96,hand=1.35,head=1.14),pale,1024),'mire':(E(body=BD('female',m=.55,w=.6,race=(.2,.3,.5)),height=1.9,hand=1.35),mire,1024),'choir':(E(body=BD(m=.6,w=.8,race=(0,0,1)),height=1.9,hand=1.25),choir,1024),'ferry':(E(body=BD(age='old',m=.8,w=.6,race=(0,0,1)),height=1.95,hand=1.35),ferry,1024),'oldwick':(E(body=BD(m=.7,w=.45),height=1.88,hand=1.3),oldwick,1024),
 'jael':(E(body=BD('female',m=.7,w=.45,race=(.45,.25,.3)),height=1.76,head=1.14),jael,1024)}

for k,v in MO.items(): CAST[k][0]['motion']=v; ('fall' in v) and CAST[k][0].update(max=980)
CAST['crawler'][0]['max']=980
