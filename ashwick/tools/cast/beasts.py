"""Beasts: flesh grown over a skeleton, fur combed onto it, and a gait worked out from where the feet land."""
import bpy, numpy as np, math
from shop import *
from who import X, cl, hair_
import motion as M
E_=M.euler
def rx(a): return E_((a,0,0))
def swing(a,b):
    a=a/np.linalg.norm(a); b=b/np.linalg.norm(b); v=np.cross(a,b); c=a@b
    if c<-.9999: return rx(180)
    K=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]); return np.eye(3)+K+K@K/(1+c)
def lerp(a,b,t): return a+(b-a)*t
D=dict
def spec(**k):
    """withers height, body length, chest and belly girth, leg thickness, neck and head"""
    b=D(h=1.12,hz=.34,bz=-.46,chest=(.19,.25),belly=(.16,.19),rump=(.18,.22),leg=.062,paw=.055,x=.13,knee=.50,hock=.44,neck=(0,1.27,.72),nr=(.13,.095),head=(.085,.09,.11),muzz=(.052,.045,.22,-.10),jaw=1,tail=(.045,.6,-.75),coat=('6a6c74','3a3b42'),under='8a8c94',eye='ffd23d',ear='point',fur=.17,furn=330,furr=.026,mane=0,ft=3600,bt=3400,glow=.0,hoof=0,sprawl=0.)
    b.update(k); return b
class Beast(Shop):
    def __init__(s,name,sp):
        bpy.ops.wm.read_factory_settings(use_empty=True); s.n=name; s.sp=sp; s.parts=[]; s.mats={}; s.sc=bpy.context.scene; s.rng=np.random.default_rng(sp.get('seed',7)); q=sp; h=q['h']
        J=s.J={'root':(np.zeros(3),None),'body':(np.array([0,h-.1,0]),'root'),'tail':(np.array([0,h-.03,q['bz']-.14]),'body'),'tail2':(np.array([0,h-.1,q['bz']-.14-q['tail'][1]*.42]),'tail'),'qneck':(np.array([0,h-.02,q['hz']+.04]),'body'),'qhead':(np.array(q['neck'],float),'qneck')}
        hd=J['qhead'][0]; J['jaw']=(hd+[0,-.03,.05],'qhead'); f=q['paw']*1.1
        for sd,k in(('L',1),('R',-1)):
            x=k*q['x']; J['F'+sd]=(np.array([x,h-.17,q['hz']]),'body'); J['F2'+sd]=(np.array([x*1.08,q['knee']+.06,q['hz']-.08]),'F'+sd); J['F3'+sd]=(np.array([x*1.08,.14,q['hz']-.01]),'F2'+sd); J['_fp'+sd]=(np.array([x*1.08,f*.5,q['hz']+.05]),None)
            J['B'+sd]=(np.array([x*.9,h-.15,q['bz']+.02]),'body'); J['B2'+sd]=(np.array([x*1.1,q['knee']+.07,q['bz']+.12]),'B'+sd); J['B3'+sd]=(np.array([x*1.1,q['hock']*.62,q['bz']-.14]),'B2'+sd); J['_bp'+sd]=(np.array([x*1.1,f*.5,q['bz']-.05]),None)
        s.blobs=[]; s.shape(q); s.flesh(q)
    def cap(s,a,b,ra,rb,bone,sx=1.,n=None): s.blobs.append((np.array(a,float),np.array(b,float),ra,rb,bone,sx))
    def shape(s,q):
        J=s.J; h=q['h']; g=lambda k:J[k][0]; c,b,r=q['chest'],q['belly'],q['rump']; z0,z1=q['hz'],q['bz']
        s.cap((0,h-c[1]*.95,z0-.02),(0,h-c[1]*.9,z0-.22),c[1],c[1]*.95,'body',c[0]/c[1]); s.cap((0,h-b[1]*1.0,z0-.25),(0,h-b[1]*.95,z1+.15),b[1]*1.05,b[1],'body',b[0]/b[1]); s.cap((0,h-r[1]*.95,z1+.08),(0,h-r[1]*.98,z1-.04),r[1],r[1]*.85,'body',r[0]/r[1])
        a=g('qneck'); e=g('qhead'); s.cap(a+[0,-.08,-.04],lerp(a,e,.5)+[0,-.01,0],q['nr'][0]*1.15,lerp(*q['nr'],.5),'qneck',.85); s.cap(lerp(a,e,.5)+[0,-.01,0],e,lerp(*q['nr'],.5),q['nr'][1],'qneck',.85)
        H=q['head']; m=q['muzz']; s.cap(e+[0,.02,.0],e+[0,.015,H[2]*.7],H[1],H[1]*.86,'qhead',H[0]/H[1]); s.cap(e+[0,.0,H[2]*.7],e+[0,m[3]*.9,H[2]*.7+m[2]],m[0]*1.25,m[0],'qhead',m[1]/m[0]); s.cap(e+[0,-H[1]*.55,H[2]*.4],e+[0,m[3]-m[0]*.95,H[2]*.7+m[2]*.88],m[0]*.75,m[0]*.5,'jaw',m[1]/m[0]*1.05)
        for sd in 'LR':
            k=1 if sd=='L' else -1; L=q['leg']; f=q['paw']; p=J['_fp'+sd][0]
            s.cap(g('F'+sd)+[-k*.02,.06,-.02],g('F2'+sd),L*1.9,L*1.02,'F'+sd,.72); s.cap(g('F2'+sd),g('F3'+sd),L*.98,L*.62,'F2'+sd); s.cap(g('F3'+sd),p+[0,.01,-.02],L*.64,f*.8,'F3'+sd); s.cap(p+[0,0,-.02],p+[0,-.004,.05],f*.92,f*.8,'F3'+sd,1.15)
            p=J['_bp'+sd][0]; s.cap(g('B'+sd)+[-k*.02,.03,0],g('B2'+sd)+[0,.02,-.02],L*2.4,L*1.4,'B'+sd,.66); s.cap(g('B2'+sd),g('B3'+sd),L*1.3,L*.58,'B2'+sd,.9); s.cap(g('B3'+sd),p+[0,.02,-.02],L*.62,L*.6,'B3'+sd); s.cap(p+[0,0,-.02],p+[0,-.004,.05],f*.9,f*.78,'B3'+sd,1.15)
    def flesh(s,q,vox=.013,it=9):
        obs=[]
        for a,b,ra,rb,bone,sx in s.blobs:
            n=max(2,int(np.linalg.norm(b-a)/(min(ra,rb)*.3))+1)
            for i in range(min(n,14)):
                t=i/(min(n,14)-1); bpy.ops.mesh.primitive_uv_sphere_add(radius=1,segments=16,ring_count=10); o=bpy.context.object; r=lerp(ra,rb,t); setco(o,co(o)*np.array([r*sx,r,r])+lerp(a,b,t)); obs.append(o)
        only(*obs); bpy.ops.object.join(); o=bpy.context.object; apply(o,'REMESH',mode='VOXEL',voxel_size=vox); apply(o,'SMOOTH',factor=.5,iterations=it); P=co(o); w={}
        A=np.array([x[0] for x in s.blobs]); B=np.array([x[1] for x in s.blobs]); best={}
        for a,b,ra,rb,bone,sx in s.blobs:
            t=np.clip(((P-a)@(b-a))/((b-a)@(b-a)+1e-9),0,1); d=np.linalg.norm((P-(a+t[:,None]*(b-a)))/np.array([sx,1,1]),axis=1)/(ra+(rb-ra)*t); v=np.exp(-(np.maximum(0,d-.55)/.28)**2)+1e-6; best[bone]=np.maximum(best.get(bone,0),v)
        for sd,k in(('L',1),('R',-1)): # a left leg never moves right-hand skin
            for b in best:
                if b[-1]==sd and b[0] in 'FB': best[b]=best[b]*(P[:,0]*k>-.01)
        T=sum(best.values()); s.W={b:v/T for b,v in best.items()}
        F=[list(p.vertices) for p in o.data.polygons]; bpy.data.objects.remove(o); s.V=P; s.body=s.mesh('body',P,F,s.W,'coat'); s.body['src']=list(range(len(P))); s.bvh=BVHTree.FromObject(s.body,bpy.context.evaluated_depsgraph_get()); s.F=F
        from scipy.spatial import cKDTree; s.kd=cKDTree(P)
    def at(s,p): i=s.kd.query(p)[1]; return {b:float(v[i]) for b,v in s.W.items() if v[i]>.05}
    def coat(s,tris,col=None,mat='coat'):
        o=s.body.copy(); o.data=s.body.data.copy(); link(o); s.add(o,mat,tris,1,col)
    def fur(s,pred,n,L,r,tris,mat='fur',d=(0,-.4,-1),lift=.3,grav=.08,col=None):
        c={}
        def bn(p,t):
            k=tuple(np.round(p,3))
            if t==0 or 'r' not in c: c['r']=s.at(p)
            return c['r']
        f=d if callable(d) else (lambda p:np.array(d)); s.strands(s.scatter(pred,n),lambda p,m:m*lift+f(p),L,r,mat,tris,5,grav,.004,.3,bone=bn,col=col,taper=lambda t:min(1.,.45+t*2.4)*(1-t)**.75+.03)
    # --- the gait
    def pose(s,o=(0,0,0),body=(0,0,0),neck=(0,0,0),head=(0,0,0),jaw=0,tail=(0,0,0),tail2=(0,0,0),feet=None,limp=None):
        """world transforms worked back into local rotations. feet: leg -> (offset of the paw from rest, curl)"""
        J=s.J; g=lambda k:J[k][0]; Q={'body':E_(body),'qneck':E_(neck),'qhead':E_(head),'jaw':rx(jaw),'tail':E_(tail),'tail2':E_(tail2)}; Rb=Q['body']; p0=g('body')+np.array(o)
        for sd in 'LR':
            for K,pw,pole in(('F','_fp',-1),('B','_bp',1)):
                a,b,c=K+sd,K+'2'+sd,K+'3'+sd
                if limp: Q[a],Q[b],Q[c]=[rx(v) for v in limp[K]]; continue
                off,cu=(feet or {}).get(a,((0,0,0),0)); ft=g(pw+sd)+np.array(off); r3=g(pw+sd)-g(c); W3=rx(cu); wr=ft-W3@r3; hip=p0+Rb@(g(a)-g('body')); l1=np.linalg.norm(g(b)-g(a)); l2=np.linalg.norm(g(c)-g(b)); v=wr-hip; d=np.linalg.norm(v); dm=min(max(d,abs(l1-l2)+.02),(l1+l2)*.996); v/=d; x=(l1*l1-l2*l2+dm*dm)/(2*dm); y=math.sqrt(max(0,l1*l1-x*x)); pl=np.array([0,0,float(pole)]); pl=pl-v*(pl@v); pl/=np.linalg.norm(pl); kn=hip+v*x+pl*y; W1=swing(g(b)-g(a),kn-hip); W2=swing(g(c)-g(b),hip+v*dm-kn); Q[a]=Rb.T@W1; Q[b]=W1.T@W2; Q[c]=W2.T@W3
        return Q,np.array(o,float)
    def step(s,p,stride,lift,duty=.42): # one foot's path over a full cycle
        p=p%1.
        if p<duty: u=p/duty; return (0,0,stride*(.5-u)),0
        u=(p-duty)/(1-duty); e=u*u*(3-2*u); return (0,lift*math.sin(math.pi*u)**.8,stride*(e-.5)),65*math.sin(math.pi*u)*(1-u*.6)
    def tracks(s,horde=False):
        A={}; q=s.sp; h=q['h']; S=lambda x:math.sin(2*math.pi*x); sl=q.get('low',0); neck0=q.get('carry',0)
        def bake(n,dur,f,loop=False,fps=None):
            k=max(5,int(round(dur*(fps or (20 if loop else 30))))+1); A[n]=(np.linspace(0,dur,k),[f(i/(k-1)) for i in range(k)])
        def keys(n,dur,K):
            ts=[k[0] for k in K]
            def f(u):
                i=max(0,min(len(K)-2,int(np.searchsorted(ts,u,side='right'))-1)); t=(u-ts[i])/(ts[i+1]-ts[i]); t=np.clip(t,0,1); t=t*t*(3-2*t); a,b=K[i][1],K[i+1][1]; o={}
                for k in set(a)|set(b):
                    if k=='feet': o[k]={l:(tuple(np.array(a.get(k,{}).get(l,((0,0,0),0))[0])*(1-t)+np.array(b.get(k,{}).get(l,((0,0,0),0))[0])*t),a.get(k,{}).get(l,((0,0,0),0))[1]*(1-t)+b.get(k,{}).get(l,((0,0,0),0))[1]*t) for l in('FL','FR','BL','BR')}
                    elif k=='jaw': o[k]=a.get(k,0)*(1-t)+b.get(k,0)*t
                    else: o[k]=tuple(np.array(a.get(k,(0,0,0)),float)*(1-t)+np.array(b.get(k,(0,0,0)),float)*t)
                return s.pose(**o)
            bake(n,dur,f)
        N=neck0; tl=q.get('tailup',0)
        def gallop(sp,li,off,pit,bob): return lambda u:s.pose(o=(0,bob*S(u+.1)-sl*.5-.02,0),body=(pit*S(u+.33),0,0),neck=(N+8-pit*.9*S(u+.33),0,0),head=(-6+5*S(u+.5),0,0),jaw=8+5*S(u),tail=(35+tl+12*S(u),6*S(u),0),tail2=(12*S(u+.2),8*S(u+.2),0),feet={k:s.step(u+v,sp,li) for k,v in off.items()})
        G=D(FL=.0,FR=.12,BL=.56,BR=.45); T=D(FL=0.,BR=.04,FR=.5,BL=.54)
        if horde:
            bake('walk',.62,gallop(.62,.2,G,9,.06),True); keys('atk',.45,[(0,{}),(.3,D(o=(0,-.06,-.12),body=(-10,0,0),neck=(-22,0,0),jaw=32,feet=D(FL=((0,.1,.05),40)))),(.55,D(o=(0,.0,.26),body=(9,0,0),neck=(28,8,0),head=(8,0,10),jaw=2,feet=D(FL=((0,0,.22),0),FR=((0,0,.16),0)))),(1,{})])
            keys('fall',.6,[(0,{}),(.5,D(o=(0,.1,-.1),body=(-20,0,40),neck=(30,30,0),feet=D(FL=((0,.4,.3),60),FR=((0,.5,.1),70),BL=((0,.4,-.2),40),BR=((0,.5,-.1),50)))),(1,D(o=(0,.1,-.1),body=(-10,0,60),neck=(40,-20,0),feet=D(FL=((0,.5,.2),80),FR=((0,.5,-.1),80),BL=((0,.5,0),40),BR=((0,.5,-.2),50))))]); return A
        bake('idle',2.8,lambda u:s.pose(o=(0,-.012+.01*S(u),0),body=(.6*S(u),0,0),neck=(N+3*S(u),7*S(u+.2),0),head=(4*S(u+.3),6*S(u+.35),2*S(u)),jaw=3+3*S(2*u),tail=(tl+8,12*S(u),0),tail2=(6,16*S(u-.12),0)),True)
        bake('run',.5 if h<1.3 else .56,gallop(.95*h,.24*h,G,8,.07),True); bake('walk',1.1,lambda u:s.pose(o=(0,.012*S(2*u),0),neck=(N+4*S(2*u),0,0),head=(3*S(2*u+.2),0,0),tail=(tl+6,10*S(u),0),tail2=(4,12*S(u-.1),0),feet={k:s.step(u+v,.5*h,.1*h,.62) for k,v in T.items()}),True)
        bite=[(0,{}),(.22,D(o=(0,-.08,-.16),body=(-9,0,0),neck=(N-24,-10,0),head=(-12,0,0),jaw=34)),(.38,D(o=(0,-.02,.26),body=(7,0,0),neck=(N+26,6,0),head=(6,0,14),jaw=0,feet=D(FL=((0,0,.2),0),FR=((0,0,.08),0)))),(.6,D(o=(0,-.02,.16),neck=(N+18,-14,0),head=(6,0,-18),jaw=4,feet=D(FL=((0,0,.12),0)))),(1,{})]
        swipe=[(0,{}),(.24,D(o=(0,.04,-.08),body=(-20,0,0),neck=(12,18,0),jaw=20,feet=D(FR=((-.16,.62*h,.12),50),FL=((0,.12,.08),20)))),(.38,D(o=(0,-.04,.14),body=(6,0,0),neck=(10,-20,0),jaw=26,feet=D(FR=((.24,.1,.5),-10),FL=((0,0,.12),0)))),(.6,D(o=(0,-.03,.08),neck=(6,-10,0),feet=D(FR=((.2,0,.3),0)))),(1,{})]
        rear=[(0,{}),(.3,D(o=(0,.2,-.18),body=(-42,0,0),neck=(16,0,0),head=(14,0,0),jaw=30,tail=(20,0,0),feet=D(FL=((0,.85*h,.22),60),FR=((0,.7*h,.3),40)))),(.46,D(o=(0,.24,-.12),body=(-46,0,0),neck=(4,0,0),head=(-6,0,0),jaw=36,tail=(20,0,0),feet=D(FL=((0,.95*h,.3),40),FR=((0,.9*h,.34),50)))),(.6,D(o=(0,-.14,.12),body=(9,0,0),neck=(24,0,0),jaw=12,feet=D(FL=((.05,0,.22),0),FR=((-.05,0,.26),0)))),(1,{})]
        gore_=[(0,{}),(.22,D(o=(0,-.08,-.18),body=(4,0,0),neck=(46,0,0),head=(24,0,0),feet=D(FR=((0,.16,.0),40)))),(.4,D(o=(0,.02,.32),body=(-8,0,0),neck=(2,12,0),head=(-20,0,0),feet=D(FL=((0,0,.24),0),FR=((0,0,.12),0)))),(1,{})]
        w=q.get('fight','bite'); keys('atk1',.45,gore_ if w=='gore' else bite); keys('atk2',.5,gore_ if w=='gore' else swipe); [keys(n,.8,rear) for n in('atk3','heavy','cast')]
        keys('hit',.3,[(0,{}),(.35,D(o=(0,-.05,-.06),body=(-5,0,5),neck=(-16,22,0),head=(0,14,0),jaw=20)),(1,{})])
        K=(np.linspace(0,1.2,37),[]);
        for i in range(37):
            u=i/36; a=np.clip(u/.35,0,1); b=np.clip((u-.25)/.4,0,1); b=b*b*(3-2*b); bn=.03*math.sin(min(1,max(0,(u-.65)/.2))*math.pi)
            A1,o1=s.pose(o=(0,-.3*a,.05*a),body=(14*a,0,8*a),neck=(26*a,0,0),jaw=16*a,feet=D(FL=((0,0,-.2*a),40*a),FR=((0,0,-.12*a),50*a))); A2,o2=s.pose(o=(0,-(h-.1)+q['chest'][0]*.95+bn,0),body=(0,6,84),neck=(14,10,0),head=(6,0,0),jaw=12,limp=D(F=(-12,18,24),B=(14,-16,18))); Q={k:M.qm(M.slerp(M.mq(A1[k][None]),M.mq(A2[k][None]),np.array([b])))[0] for k in A1}; K[1].append((Q,o1*(1-b)+o2*b))
        A['death']=K; return A
BACK=lambda p:np.array([0,-.35,-1.])
def body_col(q,dark=None,extra=None):
    """light belly, dark spine, dirty feet"""
    a,b,u=X(q['coat'][0]),X(q['coat'][1]),X(q['under']); h=q['h']
    def f(P,N):
        t=smooth(.1,-.75,N[:,1])*smooth(h-.12,h-.35,P[:,1]); k=smooth(.45,.95,N[:,1])*smooth(h-.25,h-.05,P[:,1]); l=smooth(.5,.12,P[:,1]); c=np.tile(a,(len(P),1)); m=np.zeros(len(P)); c=c*(1-t[:,None])+u*t[:,None]; g=np.maximum(k,l)[:,None]; c=c*(1-g)+b*g; m=np.maximum.reduce([t,k,l])*.85
        if extra: c,m=extra(P,N,c,m)
        return c,m
    return f
def head_bits(s,q):
    e=s.J['qhead'][0]; H=q['head']; m=q['muzz']; s.mat('nose','leather','161212','080606',rough=.3); s.mat('eye','x',q['eye'],rough=.3,bump=0,ao=0,edge=0,grime=0,emit=1. if q.get('lit',1) else 0.); s.mat('tooth','bone','d8ccaa','8a7850'); s.mat('gum','gore','5a1a1c','2a0a0c'); tip=e+np.array([0,m[3],H[2]*.7+m[2]])
    if q.get('nose','dog')=='dog': s.prim('ball',tip+[0,m[0]*.55,m[0]*.75],(m[1]*.55,m[0]*.42,m[0]*.45),'qhead','nose',tris=40,seg=12)
    else: [s.prim('ball',tip+[k*m[1]*.5,m[0]*.25,m[0]*.88],(m[0]*.2,m[0]*.28,m[0]*.16),'qhead','nose',tris=24,seg=10) for k in(1,-1)]
    ez=q.get('ez',.62); ey=q.get('ey',.38); er=q.get('er',.16)
    for k in(1,-1):
        c=e+np.array([k*H[0]*q.get('ex',.78),H[1]*ey,H[2]*ez+H[1]*.35]); s.prim('ball',c,(H[0]*er,H[0]*er*.9,H[0]*er),'qhead','eye',tris=40,seg=10); s.prim('ball',c+[-k*.004,H[1]*.2,-.004],(H[0]*er*1.9,H[1]*.12,H[0]*er*1.8),'qhead','coat',(8,0,-k*14),40,seg=12)
        t=q['ear']; b=e+np.array([k*H[0]*.68,H[1]*.85,-H[2]*.12])
        if t=='point': s.prim('cone',b+[k*.012,H[1]*.62,-.01],(H[0]*.38,H[1]*.75,H[0]*.17),'qhead','coat',(-8,k*20,-k*16),50,seg=12)
        elif t=='round': s.prim('ball',b+[k*.02,.02,0],(H[0]*.4,H[1]*.42,H[0]*.18),'qhead','coat',(0,k*15,-k*20),60,seg=14)
        elif t=='leaf': s.prim('ball',b+[k*H[0]*.75,H[1]*.1,-.01],(H[0]*.85,H[1]*.2,H[0]*.36),'qhead','coat',(20,k*20,k*20),50,seg=12)
        if q['jaw']==1:
            for i in range(5): z=H[2]*.7+m[2]*(.98-.17*i); y=lerp(0,m[3],min(1,(.98-.17*i))); s.prim('cone',e+[k*m[1]*.72,y-m[0]*.72,z],(m[0]*.13,m[0]*(.42 if i==1 else .22),m[0]*.13),'qhead','tooth',(180,0,0),10,seg=6)
    if q['jaw']==1: s.prim('box',e+[0,m[3]*.62-m[0]*.86,H[2]*.7+m[2]*.42],(m[1]*.75,m[0]*.10,m[2]*.46),'jaw','gum',(-math.degrees(math.atan2(m[3],m[2]))*.8,0,0),40)
    if q['hoof']: 
        for sd in 'LR': [s.prim('cyl',s.J[k+sd][0]+[0,-.004,.022],(q['paw']*.86,q['paw']*.62,q['paw']*1.12),('F3' if k=='_fp' else 'B3')+sd,'nose',tris=50,seg=12) for k in('_fp','_bp')]
    else:
        for sd in 'LR':
            for k in('_fp','_bp'): [s.prim('cone',s.J[k+sd][0]+[(i-1)*q['paw']*.55,-q['paw']*.12,.05+q['paw']*.95],(q['paw']*.14,q['paw']*.42,q['paw']*.14),('F3' if k=='_fp' else 'B3')+sd,'nose',(100,0,0),10,seg=6) for i in range(3)]
def tail_(s,q,mat='fur',n=70,tris=520,L=.2,r=.022,thin=0):
    a=s.J['tail'][0]; T=q['tail']; pts=[a+[0,.03,.05],a+[0,-.02,-T[1]*.3],a+[0,T[2]*.35*T[1],-T[1]*.55],a+[0,T[2]*T[1],-T[1]*.72]]; o=s.rope(pts,T[0],None,'coat',160,1.,8,1,4,taper=.55)
    o.vertex_groups.clear(); P=co(o); w=smooth(a[2]-T[1]*.3,a[2]-T[1]*.55,P[:,2]); 
    for b,x in(('tail',1-w),('tail2',w)): g=o.vertex_groups.new(name=b); [g.add([i],float(v),'REPLACE') for i,v in enumerate(x) if v>.01]
    if thin: return
    PP=np.array(pts); r_=np.random.default_rng(1); R=[];N=[]
    for i in range(n): t=r_.uniform(.15,1)*2.99; j=int(t); p=lerp(PP[j],PP[j+1],t-j); an=r_.uniform(0,6.28); m=np.array([math.cos(an),math.sin(an),0]); R.append(p+m*T[0]*.7); N.append(m)
    dr=PP[3]-PP[1]; dr/=np.linalg.norm(dr); s.strands((np.array(R),np.array(N)),lambda p,m:m*.35+dr,L,r,mat,tris,4,.03,.0,.5,bone=lambda p,t:{'tail2':1.} if p[2]<a[2]-T[1]*.4 else {'tail':1.},over=BVHTree.FromPolygons([(9,9,9),(9.1,9,9),(9,9.1,9)],[(0,1,2)]))
def common(s,q,pred=None):
    s.mat('coat','hair',q['coat'][0],q['coat'][1],rough=.8,bump=.6,edge=.2,grime=.2,emit=q['glow']); hair_(s,q['coat'][0],q['coat'][1],'fur',emit=q['glow'],rough=.85,edge=.35,bump=.6); hair_(s,q.get('mc',q['coat'][1]),q.get('mc2',None) or '14100e','mane',emit=q['glow'],rough=.85,edge=.35); s.coat(q['bt'],body_col(q,extra=q.get('paint'))); head_bits(s,q); h=q['h']
    if q['fur']:
        c=body_col(q); s.fur(pred or (lambda P,N:(P[:,1]>q['knee']+.1)&(np.abs(N[:,0])<.985)&(P[:,2]<s.J['qhead'][0][2]+.02)),q['furn'],q['fur'],q['furr'],q['ft'],lift=.16,col=lambda P,N:(c(P,N)[0],c(P,N)[1]*.7))
    if q['mane']: a=s.J['qneck'][0]; e=s.J['qhead'][0]; s.fur(q.get('mp') or (lambda P,N:(P[:,2]>a[2]-.22)&(P[:,2]<e[2]+.03)&(P[:,1]>h-.12)&(np.abs(P[:,0])<.11)&(N[:,1]>.1)),q.get('mn',110),q['mane'],q['furr']*1.35,q.get('mt',900),'mane',q.get('md',(0,.25,-1)),.7,.05)
def cracks(col,k=1.,lo=.3):
    c0=X(col)
    def f(P,N,c,m): g=np.abs(np.sin(P[:,2]*17+2.4*np.sin(P[:,1]*11))*np.sin(P[:,1]*15+2*np.sin(P[:,2]*13+P[:,0]*9))); a=smooth(.10,.02,g)*smooth(lo,lo+.2,P[:,1])*k; a=a[:,None]; return c*(1-a)+c0*a,np.maximum(m,a[:,0])
    return f
def wolfy(s): q=s.sp; common(s,q); tail_(s,q)
def embers(s,pts,r,col='ff7a22',tris=30):
    if 'ember' not in s.mats: s.mat('ember','x',col,emit=1.,ao=.1,edge=0,grime=0)
    for p,b in pts: s.prim('ball',p,r,b,'ember',tris=tris,seg=10)
def hellhound(s):
    q=s.sp; common(s,q); tail_(s,q,'mane'); h=q['h']; s.mat('ember','x','ff7a22',emit=1.,ao=.1,edge=0,grime=0); a=s.J['qneck'][0]
    s.fur(lambda P,N:(P[:,1]>h-.05)&(N[:,1]>.6)&(P[:,2]<a[2]),46 if q['bt']<900 else 70,.10,.018,170 if q['bt']<900 else 400,'ember',(0,.7,-.6),.8,-.05)
def antler(s,L,r,mat,tris,glow=None):
    e=s.J['qhead'][0]; H=s.sp['head']; from who import antlers
    antlers(s,mat,e+[0,H[1]*.9,.0],L,r,'qhead',tris)
    if glow: embers(s,[(e+np.array([0,H[1]*.9,0])+np.array([k*a,b,c])*L,'qhead') for k in(1,-1) for a,b,c in((.5,1.57,.12),(.26,.74,.25),(1.0,.87,.12),(1.06,1.37,-.08),(.36,1.44,.24))],(L*.045,L*.09,L*.045))
def deery(s): q=s.sp; common(s,q); tail_(s,q,'fur',26,120,.1,.02); q.get('ant') and (s.mat('ant','bone','b8a582','7a6648'),antler(s,*q['ant'][:2],'ant',q['ant'][2]))
def cinderstag(s):
    q=s.sp; common(s,q); h=q['h']; s.mat('ant','bone','241814','0c0808',rough=.6); antler(s,.62,.034,'ant',1.4,1); s.mat('ember','x','ff7a22',emit=1.,ao=.1,edge=0,grime=0); s.mat('bone','bone','b8a88c','6e5c44'); a=s.J['qneck'][0]; e=s.J['qhead'][0]; m=q['muzz']; H=q['head']
    s.fur(lambda P,N:(P[:,2]>a[2]-.5)&(P[:,2]<e[2]+.02)&(N[:,1]>.35)&(P[:,1]>h-.1),110,.24,.026,1100,'ember',(0,.9,-.75),.6,-.08); tail_(s,q,'ember',50,400,.24,.026)
    s.prim('ball',e+[0,.02,H[2]*.45],(H[0]*1.04,H[1]*1.0,H[2]*.95),'qhead','bone',tris=260); s.prim('ball',e+[0,m[3]*.5,H[2]*.7+m[2]*.5],(m[1]*1.22,m[0]*1.15,m[2]*.62),'qhead','bone',(-math.degrees(math.atan2(m[3],m[2])),0,0),260) # the skull is showing
    for i in range(6):
        z=q['hz']-.08-.11*i
        for k in(1,-1): W=q['chest'][0]*(1.02-.04*i); s.rope([(k*.03,h+.005,z),(k*W*.9,h-.10,z-.01),(k*W*1.14,h-.27,z+.01),(k*W*.86,h-.43,z+.04)],.018,'body','bone',70,.8,7,1,2)
def bear(s):
    q=s.sp; common(s,q); tail_(s,q,'fur',20,90,.1,.03)
def boar(s):
    q=s.sp; common(s,q); tail_(s,q,'mane',14,90,.1,.014,0); e=s.J['qhead'][0]; m=q['muzz']; H=q['head']; tip=e+np.array([0,m[3],H[2]*.7+m[2]]); s.prim('cyl',tip+[0,.0,m[0]*.8],(m[0]*1.02,.02,m[0]*.95),'qhead','nose',(80,0,0),80)
    for k in(1,-1): s.rope([tip+[k*m[1]*.8,-.03,-.06],tip+[k*(m[1]+.05),.0,-.02],tip+[k*(m[1]+.075),.09,-.03],tip+[k*(m[1]+.05),.16,-.07]],.021,'jaw','tooth',90,1.,8,1,4,taper=.85)
def lion(s):
    q=s.sp; common(s,q); a=s.J['qneck'][0]; e=s.J['qhead'][0]; s.fur(lambda P,N:(P[:,2]>a[2]-.12)&(P[:,2]<e[2]+.05)&(np.linalg.norm(P-(e+[0,0,.14]),axis=1)>.15)&(P[:,1]>.84),210,.27,.04,3000,'mane',lambda p:np.array([(p[0])*2.2,-.55+(p[1]-e[1])*2.6,-.62]),.75,.07); tail_(s,q,'mane',1,20,.05,.02,1); t=s.J['tail'][0]; T=q['tail']; c=t+[0,T[2]*T[1],-T[1]*.72]; r=np.random.default_rng(1).normal(0,1,(22,3)); r/=np.linalg.norm(r,axis=1)[:,None]; s.strands((c+r*.02,r),lambda p,n:n*.5+np.array([0,-1,-.3]),.15,.024,'mane',180,4,.05,0,.5,bone='tail2',over=BVHTree.FromPolygons([(9,9,9),(9.1,9,9),(9,9.1,9)],[(0,1,2)]))
def sheep(s):
    q=s.sp; q=dict(q); common(s,{**q,'fur':0}); hair_(s,'e4ecf6','a8b8cc','wool',emit=q['glow'],rough=.95,bump=1.1,edge=.3); h=q['h']; R,N=s.scatter(lambda P,N:(P[:,1]>q['knee']+.1)&(P[:,2]<s.J['qhead'][0][2]-.04),150)
    for p,n in zip(R,N):
        r=s.rng.uniform(.05,.075); bpy.ops.mesh.primitive_uv_sphere_add(radius=1,segments=14,ring_count=9); o=bpy.context.object; setco(o,co(o)*r*np.array([1.1,1,1.1])+p+n*.02); w=s.at(p); [o.vertex_groups.new(name=b).add(list(range(len(o.data.vertices))),v,'REPLACE') for b,v in w.items()]; s.add(o,'wool',16,0)
    tail_(s,q,'wool',20,90,.07,.03); hz=s.J['qhead'][0]; [s.rope([hz+[k*.05,.06,-.02],hz+[k*.13,.11,-.07],hz+[k*.17,.02,-.09],hz+[k*.15,-.05,-.0],hz+[k*.17,-.02,.06]],.026,'qhead','tooth',90,1.,8,1,4,taper=.75) for k in(1,-1) if q.get('ram')]
def horse(s):
    q=s.sp; common(s,q); h=q['h']; tail_(s,q,'mane',70,520,.55,.022); s.mat('iron','metal','5a5a66','2a2a32',rough=.4,metal=1,bump=.8,edge=.7); cl(s,'red','6a1218','30080c'); cl(s,'leather','3a261a','1c120c',rough=.6); e=s.J['qhead'][0]; m=q['muzz']; H=q['head']
    n=26;V=[];F=[]
    for i in range(n):
        for j in range(13): z=lerp(q['hz']-.06,q['bz']-.02,i/(n-1)); a=(j/12-.5)*3.0; r=np.array([math.sin(a)*(q['belly'][0]+.06),math.cos(a)*.2+h-.17]); y=r[1]-(max(0,abs(a)-1.1)*(.3+.05*math.sin(i*1.9))); V.append([r[0],y,z])
    F=[[i*13+j,(i+1)*13+j,(i+1)*13+j+1,i*13+j+1] for i in range(n-1) for j in range(12)]; o=s.mesh('barding',V,F,'body','red'); P=co(o); s.out(P,.022); setco(o,P); apply(o,'SOLIDIFY',thickness=.01,offset=1.); s.add(o,'red',420,1)
    s.prim('ball',(0,h+.045,-.05),(.15,.05,.24),'body','leather',tris=160); s.prim('box',(0,h+.10,-.27),(.13,.07,.025),'body','leather',(-15,0,0),60,bev=.6); s.prim('box',(0,h+.10,.15),(.05,.07,.03),'body','leather',(12,0,0),50,bev=.6)
    s.prim('ball',e+[0,m[3]*.42+.03,H[2]*.7+m[2]*.42],(H[0]*.72,m[0]*.9,m[2]*.62),'qhead','iron',(-math.degrees(math.atan2(m[3],m[2])),0,0),180); s.prim('cone',e+[0,H[1]*.9,H[2]*.9],(.02,.09,.02),'qhead','iron',(35,0,0),40,seg=8)
    for k in(1,-1): s.rope([e+[k*(m[1]+.012),m[3]*.8,H[2]*.7+m[2]*.75],lerp(e,s.J['qneck'][0],.5)+[k*.12,.06,.1],(k*.09,h+.08,.12)],.009,'qneck','leather',50,1.,6)
def ward(s): sheep(s)
SP={
 'greywolf':(spec(coat=('6a6c74','34353c'),under='9a9ca4',mane=.12,fight='bite'),wolfy,1024),
 'dog':(spec(coat=('a8c4e4','7898c4'),under='dcecff',eye='ffffff',mane=.09,glow=.22,ft=2000,bt=2200,furn=320),wolfy,512),
 'cinderhound':(spec(coat=('3a2824','1c1210'),under='4a2a20',eye='ffb040',mane=.1,paint=cracks('ff6a1a'),chest=(.2,.27),leg=.068),hellhound,1024),
 'deer':(spec(h=1.18,coat=('8a6444','4e3624'),under='c8b498',eye='1a1008',lit=0,leg=.042,paw=.036,hoof=1,x=.11,chest=(.16,.22),belly=(.14,.17),rump=(.15,.19),neck=(0,1.62,.68),nr=(.10,.065),head=(.062,.07,.10),muzz=(.038,.034,.17,-.09),jaw=0,ear='leaf',nose='h',tail=(.03,.2,-.8),fur=0,bt=2600,ant=(.3,.014,.5),fight='gore',er=.2),deery,512),
 'elk':(spec(h=1.24,coat=('7a5a40','3a281c'),under='a08a6c',eye='1a1008',lit=0,leg=.05,paw=.045,hoof=1,x=.13,chest=(.2,.28),belly=(.18,.23),rump=(.19,.24),knee=.52,neck=(0,1.64,.74),nr=(.14,.085),head=(.075,.085,.12),muzz=(.05,.044,.22,-.12),jaw=0,ear='leaf',nose='h',tail=(.03,.18,-.8),fur=0,bt=4200,mane=.2,mc='3a281c',mp=lambda P,N:(P[:,2]>.3)&(P[:,2]<.72)&(P[:,1]>1.02),mn=190,mt=1500,md=(0,-.8,-.4),ant=(.62,.026,1.),fight='gore',er=.18),deery,1024),
 'bear':(spec(h=1.22,hz=.38,bz=-.44,coat=('4e382a','2a1c14'),under='5e4432',eye='ffb23d',chest=(.29,.35),belly=(.29,.33),rump=(.28,.33),leg=.098,paw=.09,x=.19,knee=.46,hock=.36,neck=(0,1.24,.74),nr=(.25,.16),head=(.14,.14,.14),muzz=(.07,.066,.16,-.05),ear='round',tail=(.05,.14,-.4),fur=.2,furr=.04,furn=330,ft=3800,mane=.13,er=.1,ex=.6,ez=.85),bear,1024),
 'boar':(spec(h=1.10,hz=.34,bz=-.40,coat=('4a3c34','251c18'),under='5a4a40',eye='ff8a3d',chest=(.24,.32),belly=(.22,.28),rump=(.2,.25),leg=.062,paw=.05,x=.15,knee=.42,hock=.36,hoof=1,neck=(0,.98,.66),nr=(.22,.16),head=(.12,.14,.14),muzz=(.075,.062,.26,-.09),jaw=0,ear='point',nose='h',tail=(.018,.3,-.8),fur=.18,furr=.028,mane=.22,mn=130,md=(0,.9,-.5),fight='gore',er=.1,ey=.4),boar,1024),
 'lion':(spec(h=1.16,hz=.38,bz=-.48,coat=('b88c4c','7a5628'),under='dcc090',eye='ffc23d',chest=(.22,.29),belly=(.18,.22),rump=(.19,.24),leg=.076,paw=.074,x=.15,neck=(0,1.36,.70),nr=(.17,.13),head=(.115,.12,.13),muzz=(.066,.066,.13,-.05),ear='round',tail=(.028,.95,-.5),fur=0,bt=4600,mc='5e3818',mc2='2e180a',er=.12,ez=.8,ex=.6),lion,1024),
 'stag':(spec(h=1.34,hz=.40,bz=-.50,coat=('2a1e1a','120c0c'),under='3a2018',eye='ffe07a',chest=(.24,.33),belly=(.17,.22),rump=(.21,.27),leg=.058,paw=.055,hoof=1,x=.16,knee=.56,hock=.5,neck=(0,1.84,.80),nr=(.17,.095),head=(.085,.095,.13),muzz=(.05,.044,.26,-.15),jaw=0,ear='leaf',nose='h',tail=(.04,.4,-.7),fur=.18,furn=190,furr=.03,ft=1500,bt=4600,paint=cracks('ff6a1a',1.,.25),fight='gore',er=.2),cinderstag,1024),
 'sheep':(spec(h=.98,hz=.28,bz=-.34,coat=('8fa4bc','6a809c'),under='a8bcd0',eye='ffffff',chest=(.2,.24),belly=(.21,.24),rump=(.2,.23),leg=.042,paw=.04,x=.12,knee=.38,hock=.33,hoof=1,neck=(0,1.14,.52),nr=(.12,.075),head=(.07,.08,.09),muzz=(.045,.042,.13,-.07),jaw=0,ear='leaf',nose='h',tail=(.03,.14,-.8),fur=0,glow=.2,bt=1500,ram=1,fight='gore'),sheep,512),
 'horse':(spec(h=1.36,hz=.42,bz=-.52,coat=('b4aea4','6a625c'),under='8c847a',eye='ff5a2a',chest=(.23,.31),belly=(.22,.27),rump=(.24,.29),leg=.06,paw=.06,hoof=1,x=.16,knee=.6,hock=.54,neck=(0,1.86,.86),nr=(.19,.10),head=(.085,.105,.13),muzz=(.062,.052,.30,-.20),jaw=0,ear='point',nose='h',tail=(.04,.3,-.9),fur=0,mane=.26,mn=120,mt=1100,md=(.5,.1,-.7),mc='5a5250',mc2='221c1e',bt=4200,fight='gore',er=.16),horse,1024),
 'wolf':(spec(h=1.10,coat=('4a4a50','242428'),under='6a6a70',eye='ffd23d',mane=.12,mn=22,mt=110,fur=.22,furn=44,furr=.045,ft=250,bt=430,carry=8,low=.1),wolfy,512),
 'hound':(spec(h=1.12,coat=('3a201a','180e0c'),under='4a2018',eye='ffb040',paint=cracks('ff6a1a'),mane=0,fur=.2,furn=28,furr=.045,ft=140,bt=480,chest=(.2,.27),carry=8,low=.1),hellhound,512)}
def light(o): return o
HORDE=('wolf','hound')
# ---------------------------------------------------------------- things that are neither
def ik(p0,R0,g,a,b,c,goal,pole):
    """two-bone reach. R0: world turn of the parent. returns local turns for a and b, and b's world turn"""
    l1=np.linalg.norm(g(b)-g(a)); l2=np.linalg.norm(g(c)-g(b)); v=goal-p0; d=np.linalg.norm(v); dm=min(max(d,abs(l1-l2)+.02),(l1+l2)*.996); v=v/d; x=(l1*l1-l2*l2+dm*dm)/(2*dm); y=math.sqrt(max(0,l1*l1-x*x)); pl=np.array(pole,float); pl=pl-v*(pl@v); pl/=np.linalg.norm(pl); kn=p0+v*x+pl*y
    W1=swing(g(b)-g(a),kn-p0); W2=swing(g(c)-g(b),p0+v*dm-kn); return R0.T@W1,W1.T@W2,W2
def crawl(s):
    """a person on all fours, belly to the road"""
    J=s.J; g=lambda k:J[k][0]; bones=[b for b in J if not b.startswith('_') and b!='root']; A={}
    def pose(h=.42,pit=74,arch=8,neck=-46,head=-34,sway=0,feet={},o=(0,0,0)):
        Q={b:np.eye(3) for b in bones}; Q['hips']=E_((pit,sway,0)); Q['spine']=E_((-arch,sway*.6,0)); Q['chest']=E_((-arch,sway*.6,0)); Q['neck']=E_((neck,0,0)); Q['head']=E_((head,-sway*2,sway)); ph=np.array([0,h,-.28])+o; W={'hips':(ph,Q['hips'])}
        for b,p in(('spine','hips'),('chest','spine'),('clavL','chest'),('clavR','chest')): q,R=W[p]; W[b]=(q+R@(g(b)-g(p)),R@Q[b])
        for sd,k in(('L',1),('R',-1)):
            q,R=W['clav'+sd]; p0=q+R@(g('upArm'+sd)-g('clav'+sd)); f=np.array(feet.get('A'+sd,(0,0,0))); Q['upArm'+sd],Q['fore'+sd],W2=ik(p0,R,g,'upArm'+sd,'fore'+sd,'hand'+sd,np.array([k*.46,.05,.52])+f,(k*.8,1.,-.1)); Q['hand'+sd]=W2.T@swing(g('fing1'+sd)-g('hand'+sd),np.array([k*.35,-.1,1.]))
            q,R=W['hips']; p0=q+R@(g('thigh'+sd)-g('hips')); f=np.array(feet.get('L'+sd,(0,0,0))); Q['thigh'+sd],Q['shin'+sd],W2=ik(p0,R,g,'thigh'+sd,'shin'+sd,'foot'+sd,np.array([k*.40,.08,-.42])+f,(k*1.,.9,.5)); Q['foot'+sd]=W2.T@E_((20,k*20,0))
        return Q,ph-g('hips')
    st=lambda p,L,H:(lambda u:(0,0,L*(.5-u/.55)) if u<.55 else (0,H*math.sin(math.pi*(u-.55)/.45),L*((u-.55)/.45-.5)))(p%1); n=17
    A['walk']=(np.linspace(0,.8,n),[pose(sway=9*math.sin(2*math.pi*i/16),h=.42+.03*math.sin(4*math.pi*i/16),feet=dict(AL=st(i/16,.44,.16),LR=st(i/16+.06,.4,.12),AR=st(i/16+.5,.44,.16),LL=st(i/16+.56,.4,.12))) for i in range(n)])
    def key(K,n=13):
        o=[]
        for i in range(n):
            u=i/(n-1); j=max(0,min(len(K)-2,sum(k[0]<=u for k in K)-1)); t=(u-K[j][0])/(K[j+1][0]-K[j][0]); t=t*t*(3-2*t); a,b=K[j][1],K[j+1][1]; q=lambda k,d:a.get(k,d)*(1-t)+b.get(k,d)*t; f={}
            for l in('AL','AR','LL','LR'): f[l]=np.array(a.get('feet',{}).get(l,(0,0,0)))*(1-t)+np.array(b.get('feet',{}).get(l,(0,0,0)))*t
            o.append(pose(q('h',.42),q('pit',74),q('arch',8),q('neck',-46),q('head',-34),q('sway',0),f,np.array(a.get('o',(0,0,0)))*(1-t)+np.array(b.get('o',(0,0,0)))*t))
        return np.linspace(0,.42,n),o
    A['atk']=key([(0,{}),(.3,dict(h=.5,pit=40,arch=20,neck=-20,feet=dict(AL=(-.1,.75,.0),AR=(.1,.85,.0)))),(.55,dict(h=.36,pit=80,neck=-60,feet=dict(AL=(-.15,.02,.34),AR=(.15,.02,.4)),o=(0,0,.12))),(1,{})]); A['fall']=key([(0,{}),(.5,dict(h=.7,pit=20,arch=-20,neck=30,feet=dict(AL=(.2,.9,-.4),AR=(-.2,1.,-.3),LL=(0,.4,.4),LR=(0,.5,.3)))),(1,dict(h=.6,pit=-40,arch=-24,neck=40,feet=dict(AL=(.2,1.,-.8),AR=(-.2,.9,-.9),LL=(0,.7,.5),LR=(0,.6,.6))))]); return A
class Thing(Beast):
    def __init__(s,name,sp): # J and blobs come ready
        bpy.ops.wm.read_factory_settings(use_empty=True); s.n=name; s.sp=sp; s.parts=[]; s.mats={}; s.sc=bpy.context.scene; s.rng=np.random.default_rng(3); s.J={}; s.blobs=[]; sp['make'](s); s.flesh(sp,sp.get('vox',.012),5)
    def tracks(s,horde=False): return s.sp['moves'](s)
def leech_make(s):
    s.J['root']=(np.zeros(3),None)
    for i in range(6): s.J['body' if i==0 else f'seg{i}']=(np.array([0,.17+.012*i,.62-.27*i]),'root' if i==0 else ('body' if i==1 else f'seg{i-1}'))
    n=lambda i:'body' if i==0 else f'seg{i}'; R=[.15,.18,.185,.165,.13,.085,.03]
    for i in range(6): p=s.J[n(i)][0]; s.cap(p,p+[0,-.0,-.26],R[i],R[i+1],n(i),1.12)
    s.cap((0,.2,.62),(0,.23,.80),.15,.155,'body',1.05)
def leech_dress(s):
    s.mat('coat','skin','4a2430','241018',rough=.25,bump=.8,edge=.3,grime=.15); s.mat('maw','gore','7a1c28','2a0610',rough=.2); s.mat('tooth','bone','d8ccaa','8a7850'); s.mat('dark','x','0a0406',rough=.4,bump=0,edge=0)
    u=X('8a5a5c'); s.coat(560,lambda P,N:(np.where((np.abs(np.sin(P[:,2]*46))>.93)[:,None],X('160a10'),u),np.maximum(smooth(.1,-.8,N[:,1])*.7,(np.abs(np.sin(P[:,2]*46))>.93)*.6)))
    c=np.array([0,.235,.93]); s.prim('ring',c,(.13,.13,.13),'body','maw',(82,0,0),110); s.prim('ball',c-[0,0,.03],(.115,.115,.035),'body','dark',tris=40)
    for r,k,z in((.105,9,.02),(.066,6,-.01)): [s.prim('cone',c+[r*math.sin(i*6.283/k),r*math.cos(i*6.283/k),z],(.014,.036,.014),'body','tooth',(90,0,0) if 0 else (0,0,180-math.degrees(i*6.283/k)),10,seg=5) for i in range(k)]
def leech_moves(s):
    n=lambda i:'body' if i==0 else f'seg{i}'
    def f(ph,amp=16,lift=0,rear=0,curl=0): 
        Q={n(i):E_(((rear if i==0 else -rear*.5 if i<3 else 0)+8*math.sin(ph*2-i*1.1)+curl,amp*math.sin(ph-i*1.05)*(.6 if i==0 else 1),0)) for i in range(6)}; return Q,np.array([.05*math.sin(ph),lift,0])
    P=2*math.pi; k=lambda K:(np.linspace(0,.42,13),[(lambda u:(lambda t,a,b:f(0,16,a[0]*(1-t)+b[0]*t,a[1]*(1-t)+b[1]*t,a[2]*(1-t)+b[2]*t))(*(lambda j:((lambda x:x*x*(3-2*x))((u-K[j][0])/(K[j+1][0]-K[j][0])),K[j][1],K[j+1][1]))(max(0,min(len(K)-2,sum(q[0]<=u for q in K)-1)))))(i/12) for i in range(13)])
    return dict(walk=(np.linspace(0,.9,17),[f(P*i/16) for i in range(17)]),atk=k([(0,(0,0,0)),(.35,(.24,-48,0)),(.55,(.05,14,0)),(1,(0,0,0))]),fall=k([(0,(0,0,0)),(.5,(.2,-30,18)),(1,(.15,-10,34))]))
def bats_make(s):
    s.J['root']=(np.zeros(3),None); s.J['body']=(np.array([0,1.5,0]),'root')
    for i,(x,y,z) in enumerate(((0,1.55,.05),(.62,1.98,-.34),(-.56,1.2,-.28))):
        c=np.array([x,y,z]); s.J[f'b{i}']=(c,'body'); s.cap(c+[0,0,-.10],c+[0,.01,.06],.055,.07,f'b{i}'); s.cap(c+[0,.035,.09],c+[0,.03,.13],.062,.045,f'b{i}')
        for k,d in((1,'L'),(-1,'R')): s.J[f'w{d}{i}']=(c+[k*.05,.03,.02],f'b{i}'); s.J[f'v{d}{i}']=(c+[k*.26,.09,.01],f'w{d}{i}')
def bats_dress(s):
    s.mat('coat','hair','3a2830','181014',rough=.9,bump=.9); s.mat('skin','leather','5a2636','260e18',rough=.6); s.mat('eye','x','ff3a2a',emit=1.,ao=0,edge=0); s.mat('tooth','bone','d8ccaa'); s.coat(170)
    for i in range(3):
        c=s.J[f'b{i}'][0]
        for k,d in((1,'L'),(-1,'R')):
            a=s.J[f'w{d}{i}'][0]; e=s.J[f'v{d}{i}'][0]; T=[c+[k*.52,.02,.03],c+[k*.44,-.10,-.17],c+[k*.24,-.12,-.22],c+[k*.05,-.05,-.18]]; V=[a,e,*T]; q=[(T[j]+T[j+1])/2*.72+e*.28 for j in range(3)]; V+=q; F=[[1,2,6],[1,6,3],[1,3,7],[1,7,4],[1,4,8],[0,1,8],[0,8,5]]; w=np.array([0,.5,1,1,.6,.0,1,.8,.3]); o=s.mesh('wing',V,F,{f'w{d}{i}':1-w,f'v{d}{i}':w},'skin'); apply(o,'SOLIDIFY',thickness=.012,offset=0.); s.add(o,'skin',26,0)
            s.prim('cone',c+[k*.035,.115,.09],(.02,.045,.01),f'b{i}','coat',(0,0,-k*14),8,seg=6); s.prim('ball',c+[k*.024,.05,.152],(.012,.012,.01),f'b{i}','eye',tris=10,seg=6); s.prim('cone',c+[k*.012,.0,.165],(.005,.018,.005),f'b{i}','tooth',(180,0,0),5,seg=5)
def bats_moves(s):
    def f(p,am=62,t=0,o=(0,0,0)):
        Q={'body':E_((t,0,0))}
        for i in range(3):
            q=p*2+i*2.1; Q[f'b{i}']=E_((8*math.sin(q+1),0,6*math.sin(q*.5+i)))
            for k,d in((1,'L'),(-1,'R')): Q[f'w{d}{i}']=E_((0,0,k*(12+am*math.sin(q)))); Q[f'v{d}{i}']=E_((0,0,k*(am*.8*math.sin(q-.9))))
        return Q,np.array([0,.06*math.sin(p*2+2.),0])+o
    P=2*math.pi; return dict(walk=(np.linspace(0,.5,17),[f(P*i/16) for i in range(17)]),atk=(np.linspace(0,.42,13),[f(P*i/12,62,26*math.sin(P*i/24),(0,-.35*math.sin(P*i/24),.3*math.sin(P*i/24))) for i in range(13)]),fall=(np.linspace(0,.42,13),[f(P*i/24,20,-70*i/12,(0,-.5*i/12,0)) for i in range(13)]))
SP['leech']=(D(make=leech_make,moves=leech_moves,seed=1),leech_dress,512); SP['bats']=(D(make=bats_make,moves=bats_moves,vox=.011),bats_dress,512)
THINGS=('leech','bats'); HORDE+=THINGS
for k in HORDE: SP[k][0]['max']=980
