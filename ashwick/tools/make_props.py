"""Props, trees, buildings and weapons (static GLBs). usage: python3 make_props.py [name ...]"""
import sys, numpy as np
from multiprocessing import Pool
from make_models import S, glb, hx, rotm, STEEL, MT
def matof(h): # painted colour -> detail layer (see MT in make_models.py)
    r,g,b=(int(h[i:i+2],16)/255 for i in(0,2,4)); v=max(r,g,b); sat=(v-min(r,g,b))/(v+1e-9)
    if h in STEEL: return 3
    if v>.7 and sat<.35: return 11
    if sat<.17: return 10
    if r>g>b and .12<(g-b)/(r-b+1e-9)<.75: return 5
    return 1
LEAF=dict(firA=(0,0,.5,.5),firB=(.5,0,1,.5),strandA=(0,.5,.125,1),strandB=(.125,.5,.25,1),spray=(.25,.5,.5,1),grassA=(.505,.505,1,.75),grassB=(.505,.755,.745,1),fern=(.755,.755,.88,1))
class P:
    mt=None; ori=0; cm=1
    def card(s,base,tip,side,cell,col=(1,1,1),nrm=None,flip=0,sway=1.):
        """one foliage card: stem at base, growing to tip, side = half width"""
        b,t,d=(np.array(x,float) for x in(base,tip,side)); u0,v0,u1,v1=LEAF[cell]
        if flip: u0,u1=u1,u0
        n=np.cross(t-b,d) if nrm is None else np.array(nrm,float); n=n/(np.linalg.norm(n)+1e-9)
        q=[(b-d,(u0,v1)),(b+d,(u1,v1)),(t+d,(u1,v0)),(t-d,(u0,v0))]
        for i in(0,1,2,0,2,3): s.V.append(q[i][0]); s.N.append(n); s.C.append([*np.clip(np.array(col)*(.62 if i<2 else 1),0,1),1]); s.U.append(q[i][1]); s.M.append((-1,0 if i<2 else sway))
    def __init__(s,seed=0): s.V=[];s.N=[];s.C=[];s.U=[];s.M=[];s.seen=set();s.r=np.random.default_rng(seed)
    def tri(s,a,b,c,col,em=0,grad=1.):
        key=frozenset(tuple(np.round(v,4)) for v in(a,b,c))
        if key in s.seen: return # the shader draws both sides, so a second copy would only flicker
        s.seen.add(key); n=np.cross(np.subtract(b,a),np.subtract(c,a)); n=n/(np.linalg.norm(n)+1e-9)
        for v in (a,b,c): s.V.append(v); s.N.append(n); s.C.append([*np.clip(col*(1 if em else grad*(.55+.45*min(1,max(0,v[1])/1.2+.15))),0,1),1-em]); s.U.append((0,0)); s.M.append((0 if em else (s.mt if s.mt is not None else s.cm),s.ori))
    def quad(s,a,b,c,d,col,em=0): j=1+s.r.uniform(-.12,.12); s.tri(a,b,c,col,em,j); s.tri(a,c,d,col,em,j)
    def box(s,c,h,col,rot=(0,0,0),em=0,tap=1.,jit=0):
        c,h=np.array(c,float),np.array(h,float); R=rotm(rot); k=hx(col); s.cm=matof(col); s.ori=0 if s.cm not in(5,3) else (0,1,2)[(1,0,2).index(int(np.argmax(np.abs(R[:,int(np.argmax(h))]))))]
        q=[np.array([x,y,z],float)*h*(tap if y>0 else 1)**np.array([1,0,1]) for y in(-1,1) for x,z in((-1,-1),(1,-1),(1,1),(-1,1))]
        q=[c+R@(v+s.r.uniform(-jit,jit,3)) for v in q]
        for f in((0,1,2,3),(7,6,5,4),(4,5,1,0),(5,6,2,1),(6,7,3,2),(7,4,0,3)): s.quad(*[q[i] for i in f],k,em)
        return s
    def cyl(s,a,b,ra,rb,col,n=8,em=0,cap=1,jit=0):
        a,b=np.array(a,float),np.array(b,float); d=(b-a)/np.linalg.norm(b-a); u=np.cross(d,[0,0,1] if abs(d[2])<.9 else [1,0,0]); u/=np.linalg.norm(u); w=np.cross(d,u); k=hx(col); s.cm=matof(col); s.ori=(1,0,2)[int(np.argmax(np.abs(d)))]
        A=[a+(u*np.cos(t)+w*np.sin(t))*ra*(1+s.r.uniform(-jit,jit)) for t in np.arange(n)*2*np.pi/n]; B=[b+(u*np.cos(t)+w*np.sin(t))*rb*(1+s.r.uniform(-jit,jit)) for t in np.arange(n)*2*np.pi/n]
        for i in range(n):
            j=(i+1)%n
            if rb>1e-3: s.quad(A[i],A[j],B[j],B[i],k,em)
            else: s.tri(A[i],A[j],b,k,em,1+s.r.uniform(-.12,.12))
            if cap: 
                if rb>1e-3: s.tri(B[i],B[j],b,k,em)
                s.tri(A[j],A[i],a,k,em)
        return s
    def roof(s,c,w,d,h,col,over=.25,rows=5):
        """gabled shingle roof: ridge along z"""
        x0,y0,z0=c; k=hx(col)*1.9; W=w+over; D=d+over; s.cm=7; s.ori=0; old=s.mt; s.mt=None
        for sd in(-1,1):
            for i in range(rows):
                t0,t1=i/rows,(i+1)/rows; xa,xb=W*(1-t0),W*(1-t1); ya,yb=y0+h*t0+.07,y0+h*t1+.02; m=6
                for j in range(m):
                    za,zb=z0-D+2*D*j/m,z0-D+2*D*(j+1)/m; dy=s.r.uniform(-.03,.03); q=[(x0+sd*xa,ya+dy-.1,za),(x0+sd*xa,ya+dy-.1,zb),(x0+sd*xb,yb+dy,zb),(x0+sd*xb,yb+dy,za)]
                    s.quad(*(q if sd<0 else q[::-1]),k*s.r.uniform(.75,1.2)); s.quad(*(q[::-1] if sd<0 else q),k*.35)
        for z in(z0-d,z0+d):
            a,b,cc=(x0-w,y0,z),(x0+w,y0,z),(x0,y0+h,z); s.tri(*((a,b,cc) if z>z0 else (b,a,cc)),hx('6b6252')*.8)
        s.cm=5; s.ori=2; s.mt=old; s.box((x0,y0+h+.05,z0),(.11,.09,D+.05),'2b2019')
        for z in(z0-D,z0+D): # barge boards
            for sd in(-1,1): a=np.array([x0+sd*(W+.05),y0-.08,z]); e=np.array([x0,y0+h+.1,z]); s.cm=5; s.ori=1; dn=np.array([0,-.2,0]); s.quad(a,e,e+dn,a+dn,hx('2b2019')); s.quad(e,a,a+dn,e+dn,hx('2b2019'))
        return s
    def house(s,w=2,d=2.4,h=2.4,wall='7a6f5c',roof='3a2c30',rh=1.7,win=1,door=1,chim=1,x=0,z=0,wm=8,sh='3f4a3c'):
        s.mt=6; s.box((x,.28,z),(w+.14,.28,d+.14),'6a6a70',jit=.03); s.mt=wm; s.box((x,h/2+.4,z),(w,h/2,d),wall); s.mt=None
        T='2b2019'
        for a in(-1,1):
            for b in(-1,1): s.box((x+a*w,h/2+.4,z+b*d),(.12,h/2+.05,.12),T,rot=(0,a*b*2,0))
            s.box((x+a*w,h+.35,z),(.1,.11,d),T); s.box((x,h+.35,z+a*d),(w,.11,.1),T); s.box((x+a*w*.55,h/2+.4,z+d+.02),(.06,h/2,.05),T,rot=(0,0,a*14)); s.box((x+a*(w+.02),h/2+.4,z),(.05,h/2,.06),T,rot=(16,0,0)); s.box((x,.62,z+a*(d+.03)),(w,.07,.05),T)
        for i in range(4): s.box((x-w*.75+i*w*.5,h+.3,z+d+.16),(.06,.07,.2),T)
        s.roof((x,h+.4,z),w,d,rh,roof)
        if door:
            for i in(-1,0,1): s.box((x+i*.29,1.05,z+d+.05),(.135,.85,.05),'4a3020',jit=.008)
            s.box((x,1.97,z+d+.08),(.58,.09,.1),T); [s.box((x+a*.5,1.1,z+d+.07),(.07,.88,.09),T) for a in(-1,1)]; [s.box((x-.05,y,z+d+.11),(.36,.035,.015),'2a2a30') for y in(.65,1.5)]; s.box((x+.27,1.05,z+d+.13),(.04,.05,.04),'c9a04a'); s.mt=10; s.box((x,.12,z+d+.42),(.7,.12,.3),'6a6a70',jit=.03); s.mt=None
        def pane(c,ax):
            f=lambda u,v,o,hu,hv,ho,col,em=0:s.box((c[0]+u,c[1]+v,c[2]+o*c[3]) if ax else (c[0]+o*c[3],c[1]+v,c[2]+u),(hu,hv,ho) if ax else (ho,hv,hu),col,em=em)
            f(0,0,0,.26,.32,.03,'ffb24a',.9); f(0,0,.05,.018,.32,.015,T); f(0,.05,.05,.26,.018,.015,T); f(0,-.36,.08,.36,.045,.1,T); f(0,.36,.05,.34,.045,.06,T)
            for a in(-1,1): f(a*.4,0,.05,.12,.34,.02,sh); f(a*.4,.2,.075,.12,.02,.01,T); f(a*.4,-.2,.075,.12,.02,.01,T)
        if win:
            for a in(-1,1):
                if door or 1: pane((x+a*w*.64,1.6,z+d+.04,1),1)
                for b in(-.5,.5): pane((x+a*(w+.03),1.7,z+b*d,a),0)
        if chim: s.mt=6; s.box((x+w*.55,h+1.5,z-d*.5),(.28,1.15,.28),'6a6a70',jit=.03); s.mt=10; s.box((x+w*.55,h+2.65,z-d*.5),(.36,.08,.36),'55555c',jit=.02); s.mt=None; [s.cyl((x+w*.55+a*.12,h+2.7,z-d*.5),(x+w*.55+a*.12,h+2.95,z-d*.5),.09,.075,'6b3a2a',6) for a in(-1,1)]
        return s
    def out(s,n): V=np.array(s.V); glb(n,V,np.arange(len(V)).reshape(-1,3),np.array(s.N),np.array(s.C),uv=np.array(s.U,float),uv2=np.array(s.M,float))
def tree(n,seed,kind):
    r=np.random.default_rng(seed); s=S(); col={'pine':'3a2f2a','willow':'2f3328','ash':'1f1b1c'}[kind]; H={'pine':7.5,'willow':5.,'ash':5.5}[kind]
    top=np.array([r.uniform(-.5,.5),H*(.95 if kind=='pine' else .55),r.uniform(-.5,.5)]); mid=top*.5+np.array([r.uniform(-.3,.3),0,r.uniform(-.3,.3)])
    s.path([(0,-.1,0),mid,top],.34,.12 if kind!='pine' else .05,'x',col,.1); tips=[]
    for i in range(5): a=i*1.26+r.uniform(-.3,.3); s.path([(0,.45,0),(.45*np.cos(a),.12,.45*np.sin(a)),(.95*np.cos(a),-.1,.95*np.sin(a))],.17,.05,'x',col,.12)
    if kind!='pine':
        for i in range(6):
            a=i*1.05+r.uniform(-.4,.4); t=r.uniform(.55,1); b=top*t if t<1 else top; L=r.uniform(1.3,2.3); e=b+np.array([np.cos(a)*L,r.uniform(.6,1.7),np.sin(a)*L]); m=(b+e)/2+np.array([0,-.2 if kind=='ash' else .4,0]); s.path([b,m,e],.13,.03,'x',col,.05); tips+= [m,e]
            q=e+np.array([np.cos(a+1)*.8,r.uniform(-.1,.8),np.sin(a+1)*.8]); s.path([m,q],.06,.02,'x',col,.03); tips.append(q)
        if kind=='ash':
            for i in range(4): a=i*1.6; s.path([(.3*np.cos(a),.4+.2*i,.3*np.sin(a)),(.27*np.cos(a+.2),1.+.2*i,.27*np.sin(a+.2)),(.24*np.cos(a),1.5+.2*i,.24*np.sin(a))],.045,.015,'x','ff5a14',.02,em=.95)
    V,F,N,C,D=s.mesh((-3.6,-.05,-3.6),(3.6,H+1.2,3.6),.09,560,.2,seed); p=P(seed); C[:,:3]*=np.where(C[:,3:]>.5,1.5,1.); up=np.array([0,.55,0])
    if kind=='pine': # tiers of real fir boughs, drooping, thinning to a point
        for i in range(11):
            t=i/10; y=1.7+t*(H-1.5); R=2.5*(1-t)**.8+.35; m=int(round(7-3.4*t)); ax=mid*min(1,2*y/H)*.6; c=np.array([ax[0],y,ax[2]])
            for j in range(m):
                a=j*6.283/m+i*2.4+r.uniform(-.3,.3); d=np.array([np.cos(a),0,np.sin(a)]); sd=np.array([-d[2],r.uniform(-.25,.25),d[0]]); L=R*r.uniform(.8,1.15); k=np.array([.62,.72,.74])*(.55+.45*t)*r.uniform(.8,1.12)
                p.card(c+d*.05,c+d*L+[0,L*r.uniform(-.42,-.18),0],sd*L*.5,('firA','firB')[int(r.integers(2))],k,d*.6+up,int(r.integers(2)))
        for j in range(3): a=j*2.09; p.card((ax[0],H-1.1,ax[2]),(ax[0],H+.75,ax[2]),np.array([np.cos(a),0,np.sin(a)])*.42,'firB',(.62,.72,.74),(np.cos(a),.6,np.sin(a)))
    if kind=='willow': # curtains of leaves off every branch tip
        for t in tips:
            for j in range(7): a=r.uniform(0,6.28); o=np.array([np.cos(a),0,np.sin(a)]); b0=t+o*r.uniform(.05,.75)+[0,r.uniform(-.1,.25),0]; Ln=min(r.uniform(1.4,3.),b0[1]-.35); p.card(b0+o*.25-[0,Ln,0],b0,np.array([-o[2],0,o[0]])*.2,('strandA','strandB')[j%2],np.array([.62,.72,.48])*r.uniform(.65,1.1),o+up)
            for j in range(3): a=j*2.09+r.uniform(0,1); o=np.array([np.cos(a),.35,np.sin(a)]); p.card(t,t+o*1.15,np.array([-o[2],0,o[0]])*.42,'spray',np.array([.55,.65,.42])*r.uniform(.7,1.1),o+up)
    n1=len(V); mt=np.where(C[:,3]<.5,0,9); uv=np.zeros((n1,2)); uv2=np.c_[mt,np.zeros(n1)]
    if p.V: V=np.r_[V,p.V]; N=np.r_[N,p.N]; C=np.r_[C,p.C]; F=np.r_[F,np.arange(len(p.V)).reshape(-1,3)+n1]; uv=np.r_[uv,p.U]; uv2=np.r_[uv2,p.M]
    glb(n,V,F,N,C,uv=uv,uv2=uv2)
B={}
def b(f): B[f.__name__]=f; return f
def tuft(p,n,cell,h,w,col,lean=.25,sp=.3):
    for i in range(n): a=i*np.pi/n*(2 if n>3 else 1)+p.r.uniform(-.3,.3); d=np.array([np.cos(a),0,np.sin(a)]); o=np.array([p.r.uniform(-sp,sp),-.03,p.r.uniform(-sp,sp)]); q=h*p.r.uniform(.8,1.15); p.card(o,o+[d[2]*lean*q,q,-d[0]*lean*q],d*w,cell,np.array(col)*p.r.uniform(.85,1.1),(d[2]*.3,1,-d[0]*.3),i%2)
@b
def grass(p): tuft(p,3,'grassA',.62,.62,(1,1,1)); tuft(p,1,'grassB',.8,.4,(1,1,.9))
def tufts(p,o,k): # one crop plant: cabbagey leaves or standing corn
    for i in range(3): a=i*1.05+p.r.uniform(-.3,.3); d=np.array([np.cos(a),0,np.sin(a)]); q=np.array(o,float); h=p.r.uniform(.5,.7) if k else p.r.uniform(.85,1.15); p.card(q,q+[d[2]*.1,h,-d[0]*.1],d*(.34 if k else .3),'spray' if k else 'grassB',(.7,.9,.55) if k else (1.5,1.2,.6),(0,1,0),i%2)
@b
def shroud(p): # the unburied, wrapped and tied; lies along z
    L='8d8674'; q=[(-.88,.07,.11),(-.7,.13,.16),(-.1,.15,.2),(.35,.17,.24),(.6,.14,.17),(.74,.15,.15),(.92,.09,.08)]
    p.mt=1
    for a,c in zip(q,q[1:]): p.cyl((0,a[1],a[0]),(0,c[1],c[0]),a[2],c[2],L,9,cap=0,jit=.06)
    p.box((0,.09,-.9),(.1,.08,.03),L); p.box((0,.1,.94),(.06,.05,.03),L)
    for z,r in((-.62,.17),(-.1,.215),(.36,.25),(.63,.17)): p.cyl((0,.15,z-.02),(0,.15,z+.02),r,r,'4a3a2a',9,cap=0)
    p.mt=None
@b
def fern(p): 
    for i in range(9): a=i*.7+p.r.uniform(-.2,.2); d=np.array([np.cos(a),0,np.sin(a)]); L=p.r.uniform(.75,1.05); s=np.array([-d[2],0,d[0]])*.2; m=d*L*.5+[0,L*.55,0]; p.card((0,0,0),m,s*.8,'fern',(.75,.85,.7),d*.3+[0,1,0]); p.card(m*.98,d*L*1.1+[0,L*.42,0],s,'fern',(.95,1.05,.85),d*.3+[0,1,0])
@b
def bush(p): 
    for i in range(13): a=i*2.4; d=np.array([np.cos(a),0,np.sin(a)]); e=p.r.uniform(.25,1.2); L=p.r.uniform(.8,1.15); t=d*L*np.cos(e)+[0,L*np.sin(e),0]; p.card(d*.08,t,np.array([-d[2],0,d[0]])*L*.3,'spray',np.array([.62,.72,.55])*p.r.uniform(.7,1.1),d*.6+[0,.8,0],i%2)
@b
def ruin(p):
    p.mt=6; hs=[3.1,2.7,2.9,1.2,.5,1.5,2.2]
    for i,h in enumerate(hs): h*=p.r.uniform(.85,1.1); p.box((i*.86-2.6,h/2,0),(.44,h/2,.33),'74757f',jit=.04); p.mt=10; p.box((i*.86-2.6,h+.06,0),(.3,.12,.26),'6a6b74',rot=(0,p.r.uniform(-20,20),p.r.uniform(-8,8)),jit=.07); p.mt=6
    p.box((-3.2,1.95,0),(.5,1.95,.5),'7c7d86',jit=.03); p.mt=10; p.box((-3.2,3.95,0),(.64,.14,.64),'70717a',jit=.02); p.box((-3.2,4.2,0),(.4,.14,.4),'70717a',jit=.05)
    for i in range(9): z=p.r.uniform(.6,2.); p.box((p.r.uniform(-3,3),.13,z),(p.r.uniform(.14,.34),.16,.2),'6a6b74',rot=p.r.uniform(-60,60,3),jit=.05)
    p.mt=None
    for i in range(5): x=p.r.uniform(-2.8,2); p.card((x,.1,.37),(x+.1,p.r.uniform(1.2,2.),.38),(.34,0,0),'spray',(.5,.62,.42),(0,.4,1),i%2) # ivy
@b
def pillar(p): p.box((0,.2,0),(.6,.2,.6),'60616a',jit=.03); p.cyl((0,.4,0),(0,3.4,0),.4,.34,'6a6b74',9,jit=.05); p.box((.1,3.5,0),(.5,.12,.5),'60616a',rot=(0,10,6)); p.box((1.2,.3,.3),(.35,.9,.35),'60616a',rot=(85,20,0))
@b
def shrine(p):
    for i in range(3): p.cyl((0,i*.22,0),(0,i*.22+.22,0),2.6-i*.6,2.5-i*.6,'5a5b64',10)
    for a in(-1,1): p.box((a*.95,2.1,0),(.13,1.5,.13),'2b2019',rot=(0,0,a*4)); p.box((a*.95,.95,.0),(.2,.3,.2),'5a5b64')
    p.box((0,3.6,0),(1.35,.12,.16),'2b2019'); p.roof((0,3.7,0),.9,.4,.6,'3a2c30',.3,3); p.cyl((0,3.35,0),(0,3.5,0),.05,.05,'2b2019'); p.cyl((0,2.75,0),(0,3.35,0),.42,.2,'c9a04a',10); p.cyl((0,2.7,0),(0,2.76,0),.48,.44,'a37f35',10); p.cyl((0,2.55,0),(0,2.75,0),.07,.07,'4a3a20')
    for i in range(6): a=i*1.05+.5; p.cyl((1.7*np.cos(a),.44,1.7*np.sin(a)),(1.7*np.cos(a),.62+.05*(i%3),1.7*np.sin(a)),.06,.06,'d8cfb8',6); p.cyl((1.7*np.cos(a),.66+.05*(i%3),1.7*np.sin(a)),(1.7*np.cos(a),.82+.05*(i%3),1.7*np.sin(a)),.035,0,'ffb24a',5,em=1)
@b
def cabin(p): p.house(1.9,2.1,2.1,'5a4634','2a2426',1.5,win=1,wm=5); p.box((1.2,.4,2.6),(.5,.35,.3),'4a3726',rot=(0,20,0))
@b
def cage(p):
    p.box((0,.1,0),(.9,.1,.9),'3a2a1c'); p.box((0,2.1,0),(.9,.08,.9),'3a2a1c'); p.cyl((0,2.15,0),(0,3.2,0),.04,.04,'5a5a60')
    for i in range(6):
        t=-.82+i*.328
        for q in((t,.82),(t,-.82),(.82,t),(-.82,t)): p.cyl((q[0],.1,q[1]),(q[0],2.1,q[1]),.035,.035,'5a5a60',5)
@b
def camp(p):
    p.cm=1; p.ori=0
    for a in(-1,1): p.quad((a*1.1,0,-1.4-1.5),(a*1.1,0,1.4-1.5),(0,1.6,1.4-1.5),(0,1.6,-1.4-1.5),hx('6b5f48')); p.quad((0,1.6,-1.4-1.5),(0,1.6,1.4-1.5),(a*1.1,0,1.4-1.5),(a*1.1,0,-1.4-1.5),hx('3b3428'))
    fire(p,0,1.2); p.box((1.5,.2,1.4),(.8,.18,.18),'3a2a1c',rot=(0,70,0)); p.box((-1.4,.3,.6),(.3,.3,.3),'5a4430')
def fire(p,x,z):
    for i in range(7): a=i*.9; p.box((x+.45*np.cos(a),.1,z+.45*np.sin(a)),(.14,.12,.12),'4a4a50',jit=.03)
    for i in range(4): a=i*1.57; p.cyl((x+.3*np.cos(a),.08,z+.3*np.sin(a)),(x,.4,z),.06,.05,'2b1d14',5)
    p.box((x,.09,z),(.22,.05,.22),'c23a0c',em=1,jit=.05) # embers; the flame itself is shaders/flame.gdshader
@b
def bonfire(p): fire(p,0,0); [p.cyl((.5*np.cos(i*1.05),.05,.5*np.sin(i*1.05)),(-.1*np.cos(i*1.05),.75,-.1*np.sin(i*1.05)),.08,.05,'33221a',5) for i in range(6)]
@b
def chest(p): 
    p.box((0,.3,0),(.55,.28,.36),'5a3822'); p.cyl((-.56,.58,0),(.56,.58,0),.36,.36,'6b4429',10)
    for x in(-.4,0,.4): p.box((x,.45,0),(.05,.5,.39),'c9a04a')
    p.box((0,.55,.4),(.1,.12,.04),'ffd86a',em=.6)
@b
def berries(p):
    bush(p); 
    for i in range(16): a=p.r.uniform(0,6.28); h=p.r.uniform(.3,.8); r=.55*(1.2-h*.6); c=np.array([r*np.cos(a),h,r*np.sin(a)]); p.box(c,(.05,.05,.05),'d8203a',em=.5)
@b
def mushroom(p):
    for i in range(6): x,z=p.r.uniform(-.4,.4,2); h=p.r.uniform(.2,.5); p.cyl((x,0,z),(x,h,z),.05,.04,'d8cfb8',6); p.cyl((x,h,z),(x,h+.14,z),.17,.02,'c8603a',7,em=.35)
@b
def fish(p): p.cyl((0,.02,0),(0,.05,0),1.3,1.25,'2f5f80',14,em=.35); p.cyl((.2,.15,.1),(.5,.4,.2),.08,.05,'a8c8d8',6); p.cyl((-.5,.1,-.3),(-.3,.3,-.5),.07,.04,'a8c8d8',6)
@b
def seeds(p): p.cyl((0,0,0),(0,.4,0),.28,.22,'8a7348',8); p.cyl((0,.4,0),(0,.55,0),.1,.2,'8a7348',8); p.box((0,.5,0),(.1,.05,.1),'b8e05a',em=.6)
@b
def wood(p): [p.cyl((-.8,.18+.3*(i//3),-.35+.36*(i%3)+.18*(i//3)),(.8,.18+.3*(i//3),-.35+.36*(i%3)+.18*(i//3)),.17,.17,'6b4a2c',7) for i in range(5)]
@b
def stone(p): [p.box((p.r.uniform(-.5,.5),.25,p.r.uniform(-.5,.5)),(.3,.28,.28),'8a8c96',rot=p.r.uniform(-30,30,3),jit=.08) for i in range(5)]
@b
def iron(p): [p.box((p.r.uniform(-.5,.5),.22,p.r.uniform(-.5,.5)),(.28,.06+.1*(i%3),.1),'7a5a4a' if i%2 else '9aa0ac',rot=p.r.uniform(-50,50,3),jit=.03) for i in range(8)]
@b
def cloth(p): p.box((0,.18,0),(.4,.16,.3),'8e3a3a'); p.box((.05,.4,0),(.33,.08,.26),'5a6a8e'); p.box((0,.52,0),(.3,.06,.24),'b8a888')
@b
def herbs(p): grass(p); [p.box((x,.55+.1*i,z),(.06,.06,.06),'9a7aff',em=.7) for i,(x,z) in enumerate(((.1,.2),(-.3,0),(.3,-.2),(-.1,-.3)))]
@b
def bone(p): p.cyl((-.5,.1,0),(.5,.15,.1),.05,.05,'d8cba6',6); p.cyl((-.3,.1,-.4),(.2,.12,.5),.05,.05,'d8cba6',6); [p.cyl((.05+.12*i,.05,-.3),(.05+.12*i,.5,-.15),.03,.015,'d8cba6',5) for i in range(4)]; p.box((-.35,.17,.25),(.14,.15,.17),'d8cba6',jit=.03)
@b
def salt(p): [p.cyl((x,0,z),(x*1.4,h,z*1.4),.16,.02,'dce6f2',5,em=.25) for x,z,h in((0,0,.9),(.3,.1,.6),(-.3,.15,.5),(.1,-.3,.7))]
@b
def relic(p): p.box((0,.4,0),(.3,.4,.3),'5a5b64',jit=.04); p.box((0,.98,0),(.16,.2,.03),'9fc8ff',rot=(15,25,0),em=.9)
@b
def grave(p): p.box((0,.5,0),(.35,.5,.1),'5a5b64',rot=(4,0,3)); p.cyl((0,.98,-.1),(0,.98,.1),.35,.35,'5a5b64',10); p.box((0,.08,.8),(.4,.1,.75),'3a3028',jit=.05)
@b
def lamp(p): p.cyl((0,0,0),(0,2.7,0),.08,.06,'2b2019',6); p.box((.25,2.65,0),(.3,.04,.04),'2b2019'); p.box((.5,2.35,0),(.13,.17,.13),'ffb24a',em=1); p.box((.5,2.55,0),(.17,.04,.17),'2b2019')
@b
def fence(p): 
    for x in(-1.4,0,1.4): p.box((x,.6,0),(.08,.6,.08),'4a3726',jit=.03)
    p.box((0,.5,0),(1.5,.06,.04),'4a3726',rot=(0,0,2)); p.box((0,.9,0),(1.5,.06,.04),'4a3726',rot=(0,0,-2))
@b
def cart(p): 
    p.box((0,.8,0),(.8,.08,1.3),'5a4430'); [p.box((a*.8,1.05,0),(.05,.25,1.3),'5a4430') for a in(-1,1)]; [p.cyl((a*.9,.5,0),(a*1.0,.5,0),.5,.5,'3a2a1c',10) for a in(-1,1)]; p.box((0,.7,1.9),(.06,.05,.8),'3a2a1c')
@b
def wagon(p): # the long road's wagon: planks, hoops, canvas and a tail lamp
    p.box((0,.85,0),(.95,.09,1.7),'5a4430'); [p.box((a*.95,1.15,0),(.06,.3,1.7),'6a4f36',jit=.02) for a in(-1,1)]; p.box((0,1.15,-1.7),(.95,.3,.06),'5a4430')
    for z in(-1.05,1.05):
        for a in(-1,1): p.cyl((a*1.08,.58,z),(a*1.2,.58,z),.58,.58,'3a2a1c',14); p.cyl((a*1.06,.58,z),(a*1.24,.58,z),.14,.14,'8a8a90',8)
    for i in range(6):
        z=-1.5+i*.5
        for k in range(6):
            a0,a1=np.pi*k/6,np.pi*(k+1)/6; x0,y0,x1,y1=np.cos(a0)*.98,1.4+np.sin(a0)*1.05,np.cos(a1)*.98,1.4+np.sin(a1)*1.05; p.box(((x0+x1)/2,(y0+y1)/2,z+.0),(.29,.035,.27),'b8a888' if i%2 else 'a89878',rot=(0,0,np.degrees(np.arctan2(y1-y0,x1-x0))))
    p.box((0,.8,2.4),(.06,.05,.9),'3a2a1c'); p.box((0,1.5,-1.95),(.12,.16,.12),'ffb24a',em=1); p.box((0,1.7,-1.95),(.15,.04,.15),'2b2019'); p.box((.45,1.3,1.2),(.3,.22,.3),'6a4f36'); p.box((-.4,1.25,.9),(.32,.2,.26),'7a6a50')
@b
def b_farm(p):
    for i in range(5):
        p.box((-3+i*1.5,.1,0),(.5,.12,2.8),'3a2a1e',jit=.03)
        for j in range(6): z=-2.4+j*.95; tufts(p,(-3+i*1.5,.15,z),i%2)
    p.box((3.6,1.,2.2),(.05,1.,.05),'4a3726'); p.box((3.6,1.5,2.2),(.6,.05,.05),'4a3726'); p.box((3.6,1.35,2.2),(.25,.35,.15),'6b3a2a'); p.box((3.6,1.95,2.2),(.2,.2,.2),'c8a868')
@b
def b_ruin(p):
    [p.box((x,.55+.35*h,z),(.16,.55+.35*h,.9),'6a6a70',jit=.05) for x,z,h in((-2.2,-1.2,2.2),(2.2,-1.2,1.2),(-2.2,.9,.6),(2.2,.9,2.))]; [p.box((x,.5+.3*h,-2.2),(.9,.5+.3*h,.16),'6a6a70',jit=.05) for x,h in((-1.2,2.4),(1.,1.))]
    [p.box((x,1.5,z),(.09,1.7,.09),'2a201a',rot=(r,0,q)) for x,z,r,q in((-1.2,0,20,28),(.8,.4,-24,-20),(0,-1.1,30,-6))]; p.box((.3,.12,.5),(1.3,.1,.5),'3a2e24',rot=(6,18,4)); p.box((2.7,.25,2),(.4,.25,.3),'5a5a62',rot=(0,30,8),jit=.05)
@b
def b_house(p):
    p.house(2.3,2.4,2.7,'94876e','6a2f2a',2.1); p.box((-1.2,3.9,-.9),(.3,.9,.3),'5a5a62',jit=.02); p.box((0,.12,2.9),(1.1,.12,.55),'74757f'); [p.box((a*1.0,1.25,3.15),(.07,1.15,.07),'3a2a1c') for a in(-1,1)]; p.box((0,2.45,3.),(1.25,.06,.55),'6a2f2a',rot=(12,0,0)); [p.box((a*1.75,.3,2.75),(.4,.2,.2),'4a3426') for a in(-1,1)]; [p.box((a*1.75+q*.2,.58,2.75),(.07,.09,.07),c) for a in(-1,1) for q,c in((-1,'c04a4a'),(0,'d8b04a'),(1,'8a6ac8'))]
@b
def b_kennel(p):
    p.box((0,.08,0),(2.6,.08,1.9),'4a3a2a'); p.box((-1.1,.95,-.6),(1.4,.9,1.1),'6a5038',jit=.02); p.roof((-1.1,1.85,-.6),1.5,1.2,.9,'3a3226'); p.box((-1.1,.7,.52),(.5,.6,.04),'120e0c'); 
    for i in range(7): p.box((.5+i*.35,.75,1.8),(.05,.7,.05),'5a4430'); 
    for i in range(6): p.box((2.55,.75,1.7-i*.6),(.05,.7,.05),'5a4430')
    p.box((1.5,1.15,1.8),(1.15,.05,.04),'5a4430'); p.box((2.55,1.15,.2),(.04,.05,1.6),'5a4430'); p.cyl((1.4,.16,.6),(1.4,.36,.6),.38,.44,'3a3a42',10); p.cyl((1.4,.33,.6),(1.4,.35,.6),.38,.38,'24465e',10,em=.1); p.box((1.7,.3,-.9),(.7,.2,.6),'b89a52',jit=.05)
@b
def f_bed(p): p.box((0,.32,0),(.75,.1,1.15),'5a3e28'); p.box((0,.5,.1),(.7,.1,1.),'8a2f35',jit=.02); p.box((0,.62,-.8),(.5,.09,.22),'d8d0bc',jit=.02); p.box((0,.75,-1.15),(.78,.65,.06),'4a3220'); p.box((0,.5,1.15),(.78,.35,.05),'4a3220')
@b
def f_table(p): p.box((0,.8,0),(1.0,.05,.6),'6a4a30'); [p.box((x*.85,.4,z*.45),(.06,.4,.06),'4a3220') for x in(-1,1) for z in(-1,1)]; [p.box((x*.5,.45,1.),(.25,.04,.2),'5a3e28') for x in(-1,1)]; [p.box((x*.5,.2,1.),(.05,.22,.05),'4a3220') for x in(-1,1)]; p.cyl((0,.85,0),(0,.95,0),.22,.28,'8a6a42',9); [p.box((-.08+i*.08,.98,0),(.05,.05,.05),c) for i,c in enumerate(('b03a2a','c8902a','6a8a3a'))]; p.cyl((.6,.85,0),(.6,1.05,0),.03,.03,'e8dcc0',6); p.cyl((.6,1.05,0),(.6,1.15,0),.025,0,'ffc04a',5,em=1)
@b
def f_hearth(p): p.box((0,1.1,-.1),(1.1,1.1,.35),'6a6a70',jit=.03); p.box((0,.62,.27),(.6,.55,.05),'120c0a'); p.box((0,1.35,.3),(1.2,.08,.2),'4a3220'); [p.cyl((x,.15,.38),(x*.4,.62+.1*i,.36),.13,0,c,6,em=1) for i,(x,c) in enumerate(((-.2,'ff7a22'),(.2,'ff9a3a'),(0,'ffd070')))]; p.cyl((-.4,.12,.4),(.4,.12,.4),.07,.07,'3a2618',7); p.box((0,2.6,-.15),(.7,.5,.28),'5a5a62',jit=.03)
@b
def f_shelf(p): p.box((0,1.1,-.2),(.75,1.1,.04),'4a3220'); [p.box((x*.75,1.1,0),(.05,1.1,.22),'5a3e28') for x in(-1,1)]; [p.box((0,.1+i*.55,0),(.72,.035,.22),'5a3e28') for i in range(4)]; r=p.r; [p.box((-.6+j*.13,.3+i*.55,0),(.045,.16+.03*(j%3),.14),['7a2a2a','2a4a6a','3a5a3a','8a6a2a'][(i+j)%4]) for i in range(3) for j in range(9) if (i*3+j)%5]
@b
def f_altar(p): p.box((0,.5,0),(.6,.5,.35),'7a7a84',jit=.02); p.box((0,1.03,0),(.7,.05,.42),'94949e'); [p.cyl((x,1.08,0),(x,1.3,0),.045,.045,'e8dcc0',7) for x in(-.45,.45)]; [p.cyl((x,1.3,0),(x,1.44,0),.035,0,'ffc04a',5,em=1) for x in(-.45,.45)]; p.box((0,1.4,-.1),(.04,.32,.03),'c29a3d'); p.box((0,1.5,-.1),(.18,.04,.03),'c29a3d')
@b
def f_rug(p): p.box((0,.02,0),(1.5,.018,1.),'6a1f28'); p.box((0,.03,0),(1.3,.018,.82),'c29a3d'); p.box((0,.04,0),(1.22,.018,.74),'3a2438'); p.box((0,.05,0),(.5,.016,.3),'c29a3d',rot=(0,45,0))
@b
def f_weapons(p): p.box((0,1.2,-.05),(.85,.06,.06),'4a3220'); p.box((0,.6,-.05),(.85,.06,.06),'4a3220'); [p.box((x*.8,.75,-.05),(.06,.75,.08),'5a3e28') for x in(-1,1)]; [(p.box((x,1.05,.06),(.04,.6,.012),'b8bcc8'),p.box((x,.42,.06),(.13,.03,.03),'c29a3d')) for x in(-.4,0,.4)]
@b
def f_chest(p): p.box((0,.3,0),(.6,.3,.38),'5a3a22'); p.box((0,.68,0),(.62,.1,.4),'6a4628'); [p.box((x,.4,0),(.05,.42,.41),'c29a3d') for x in(-.4,.4)]; p.box((0,.55,.4),(.09,.1,.03),'c29a3d')
@b
def f_harp(p): p.box((0,.1,0),(.35,.1,.25),'4a3220'); p.cyl((-.3,.2,0),(-.42,1.5,0),.06,.05,'c29a3d',7); p.cyl((-.42,1.5,0),(.4,1.7,0),.05,.05,'c29a3d',7); p.cyl((-.2,.2,0),(.4,1.7,0),.08,.05,'6a4628',7); [p.cyl((-.33+i*.09,.3+i*.17,0),(-.36+i*.09,1.5+i*.025,0),.006,.006,'e8dcc0',3) for i in range(1,8)]
@b
def f_stand(p): p.cyl((0,0,0),(0,.08,0),.35,.32,'4a3220',9); p.cyl((0,.08,0),(0,1.2,0),.05,.05,'5a3e28',7); p.box((0,1.35,0),(.42,.06,.08),'5a3e28'); p.box((0,1.15,0),(.27,.32,.16),'5a5a66',tap=1.15); p.box((0,1.15,.17),(.03,.3,.02),'c29a3d'); p.cyl((0,1.55,0),(0,1.85,0),.15,.1,'5a5a66',9); p.box((0,1.68,.14),(.1,.02,.02),'120c0a'); [p.box((x*.4,1.4,0),(.13,.07,.14),'6a6a76') for x in(-1,1)]
@b
def f_plaque(p): p.box((0,0,0),(.5,.55,.05),'4a3220',tap=1.); p.box((0,0,.04),(.42,.47,.03),'6a4628')
@b
def vault(p): p.box((0,.25,0),(1.5,.25,1.1),'5a5a62',jit=.05); p.box((0,.62,.1),(1.05,.12,.75),'3a3a42',rot=(8,0,0)); [p.box((x,.74,.1),(.07,.05,.8),'8a8f9c',rot=(8,0,0)) for x in(-.6,0,.6)]; p.cyl((0,.76,.5),(0,.86,.5),.16,.16,'c29a3d',8); [p.box((x*1.35,.8,-.8),(.2,.75,.2),'6a6a70',jit=.05) for x in(-1,1)]
@b
def den(p): [p.box((x,h*.5,z),(w,h*.55,.6),'55565e',rot=(0,r,q),jit=.13) for x,z,w,h,r,q in((-1.2,0,.5,1.6,12,8),(1.2,-.1,.55,1.9,-14,-8),(0,-.5,1.3,1.5,4,0))]; p.box((0,1.75,.05),(1.7,.3,.9),'4a4b52',rot=(6,6,3),jit=.14); p.box((0,.7,.3),(.75,.7,.06),'08070a'); [p.cyl((-.6+i*.45,.06,1.1+.2*(i%2)),(-.3+i*.45,.1,1.25-.2*(i%2)),.04,.05,'d8cba6',5) for i in range(4)]
@b
def board(p):
    [p.box((x,1.3,0),(.09,1.3,.09),'3a2a1c') for x in(-1.25,1.25)]; p.box((0,1.55,0),(1.3,.72,.05),'6a4e32',jit=.03); [p.box((0,y,.0),(1.32,.05,.09),'3a2a1c') for y in(.8,2.3)]; p.roof((0,2.5,0),1.6,.5,.45,'4a2e26')
    [p.box((x,y,.07),(w,h,.012),c,rot=(0,0,r)) for x,y,w,h,c,r in((-.85,1.75,.25,.33,'d8caa0',4),(-.3,1.5,.2,.26,'c9b88c',-6),(.2,1.8,.24,.3,'e2d6b2',3),(.75,1.55,.28,.38,'cdbb8e',-3),(-.7,1.15,.2,.18,'bfae84',8),(.25,1.2,.18,.2,'d8caa0',-9))]; [p.box((x,y,.09),(.03,.03,.02),'b3202c') for x,y in((-.85,2.02),(-.3,1.72),(.2,2.05),(.75,1.88))]
@b
def dummy(p):
    p.cyl((0,0,0),(0,1.9,0),.07,.07,'3a2a1c',6); p.cyl((-.75,1.35,0),(.75,1.35,0),.06,.06,'3a2a1c',6); p.cyl((0,.75,0),(0,1.55,0),.28,.24,'a88a52',9,jit=.03); p.cyl((0,1.62,0),(0,2.,0),.18,.14,'b89a60',8,jit=.03); [p.cyl((0,y,0),(0,y+.06,0),.3,.3,'5a4430',9) for y in(.95,1.3)]; p.cyl((.33,0,.2),(.33,.12,.2),.02,.02,'a8aebc',4)
@b
def b_well(p): p.mt=6; p.cyl((0,0,0),(0,.9,0),1.1,1.05,'74757f',12,jit=.03); p.mt=None; p.cyl((0,.88,0),(0,.92,0),.85,.85,'24465e',10,em=.16); [p.box((a*.95,1.6,0),(.09,1.,.09),'3a2a1c') for a in(-1,1)]; p.cyl((-.95,2.2,0),(.95,2.2,0),.1,.1,'4a3726'); p.roof((0,2.5,0),1.2,.8,.8,'3a2c30'); p.cyl((.2,1.3,0),(.2,1.65,0),.17,.2,'5a4430')
@b
def b_kitchen(p): p.house(2.1,2.2,2.2,'84745a','4a2e26'); p.cyl((3,.5,1.5),(3,1.1,1.5),.5,.55,'2a2a2e',9); p.cyl((3,.1,1.5),(3,.6,1.5),.3,0,'ff7a1e',6,em=1); p.cyl((3,1.08,1.5),(3,1.12,1.5),.48,.48,'a8703a',9)
@b
def b_bunkhouse(p): p.house(2.3,3.6,2.5,'6f6656','2f3440',2.); p.box((0,3.1,3.75),(.7,.1,.4),'2f3440',rot=(20,0,0))
@b
def b_infirmary(p): p.house(2.1,2.6,2.4,'9a9484','36424a'); p.box((0,3.3,2.7),(.12,.42,.04),'b0202a',em=.4); p.box((0,3.4,2.7),(.34,.11,.04),'b0202a',em=.4)
@b
def b_smithy(p):
    p.house(2.1,2.,2.3,'6a6a70','2a2426',win=0,door=0,wm=6); p.box((0,1.2,2.05),(1.1,.75,.1),'ff6a1a',em=.9); p.box((0,.7,3.2),(.45,.15,.22),'3a3a42'); p.box((0,.35,3.2),(.2,.3,.18),'4a3726'); p.box((2.7,1.6,-.6),(.45,1.6,.5),'44444a',tap=.7,jit=.03); p.cyl((2.7,3.2,-.6),(2.7,3.6,-.6),.22,.1,'ff6a1a',6,em=1)
@b
def b_workshop(p): p.house(2.3,2.2,2.2,'7a5f42','4a3a28'); p.box((-3.1,.8,1.),(.5,.06,1.1),'6b4a2c'); p.cyl((-3.1,.9,1),(-3.05,.9,1),.45,.45,'9aa0ac',12); [p.box((3.,.15+.22*i,0),(.35,.09,1.5),'8a6a42') for i in range(4)]
@b
def b_storehouse(p): p.house(2.5,2.6,2.9,'6b4a34','33302c',2.,win=0,chim=0,wm=5); [p.cyl((3.2,0,z),(3.2,.95,z),.36,.36,'5a4028',9) for z in(-1,0,1)]; p.box((0,3.6,2.65),(.4,.4,.04),'2b2019'); [p.box((-3.1,.35,z),(.35,.35,.35),'7a6040') for z in(.2,1.1)]
@b
def b_walls(p):
    for i in range(9): h=2.7+.3*((i*7)%3)/2; p.cyl((-2+i*.5,0,0),(-2+i*.5,h,0),.26,.24,'4a3726',6); p.cyl((-2+i*.5,h,0),(-2+i*.5,h+.55,0),.24,0,'5a4430',6)
    p.box((0,.9,.3),(2.25,.1,.08),'2b2019'); p.box((0,2.1,.3),(2.25,.1,.08),'2b2019')
@b
def d_barricade(p):
    for i in range(7): x=-1.95+i*.65; p.cyl((x,0,-.55),(x+.05*(i%3-1),1.55+.14*((i*5)%3),.75),.11,.09,'5a4430',6); p.cyl((x,1.5+.14*((i*5)%3),.72),(x,1.95+.14*((i*5)%3),1.1),.09,0,'c9b99a',6)
    p.cyl((-2.2,.75,.02),(2.2,.8,.02),.12,.12,'4a3726',6); p.cyl((-2.2,.3,-.6),(2.2,.28,-.6),.13,.13,'3a2c20',6)
    for x in(-1.6,1.6): p.cyl((x,0,-1.1),(x,1.1,.1),.09,.09,'4a3726',6)
    for x in(-1.1,.2,1.3): p.box((x,.8,.03),(.07,.2,.17),'8a7a5a',rot=(0,0,12))
@b
def d_pit(p):
    n=14; R=[(1.9+.2*((i*5)%3)/2) for i in range(n)]
    for i in range(n):
        a,b=i*2*np.pi/n,(i+1)*2*np.pi/n; A=(R[i]*np.cos(a),.05,R[i]*np.sin(a)); B=(R[(i+1)%n]*np.cos(b),.05,R[(i+1)%n]*np.sin(b)); p.mt=1; p.tri((0,.04,0),B,A,hx('0b0908'))
        p.box((A[0]*1.05,.1,A[2]*1.05),(.38,.14,.24),'3a3028',rot=(0,-np.degrees(a),0),jit=.06); p.mt=None
    for i in range(15): a=i*2.4; r=.42*i**.5; p.cyl((r*np.cos(a),0,r*np.sin(a)),(r*np.cos(a)*1.06+.05,.75+.2*(i%3),r*np.sin(a)*1.06),.075,0,'cbb894',5)
@b
def d_trench(p):
    p.mt=1; p.box((0,.03,0),(2.2,.03,.55),'0e0a08'); p.mt=None
    for i in range(12): x=-2.1+(i%6)*.84; z=(-.72,.72)[i//6]; p.box((x,.12,z),(.36,.16,.2),'453a30',rot=(0,(i*37)%30-15,0),jit=.06)
    for i in range(6): p.cyl((-1.9+i*.72,.12,-.3),(-1.5+i*.68,.2,.32),.08,.07,'2b1c14',6)
    for x in(-2.35,2.35): p.cyl((x,0,0),(x,.7,0),.28,.24,'4a3726',9); p.cyl((x,.62,0),(x,.72,0),.22,.22,'151010',9)
@b
def d_salt(p):
    r=np.random.default_rng(4)
    for i in range(22): x=-2.2+i*.21; z=.16*np.sin(i*.9); s=r.uniform(.14,.26); p.cyl((x,0,z),(x+.02,s*.75,z),s,s*.25,'e8ecf2',6)
    for x in(-2.35,2.35): p.box((x,.3,0),(.17,.3,.17),'7a7c86',jit=.03,tap=.7); p.box((x,.66,0),(.08,.08,.08),'cfe4ff',em=1)
@b
def d_ballista(p):
    for a in(-1,1): p.cyl((a*.75,0,-.7),(0,.95,0),.09,.08,'4a3726',6); p.cyl((a*.75,0,.7),(0,.95,0),.09,.08,'4a3726',6)
    p.box((0,1.08,0),(.14,.1,1.25),'5a4430'); p.box((0,1.2,.75),(.34,.1,.12),'8d929c')
    for a in(-1,1): p.cyl((a*.25,1.2,.8),(a*1.05,1.22,.55),.09,.07,'6b4a30',6); p.cyl((a*1.05,1.22,.55),(a*1.4,1.22,.2),.07,.04,'6b4a30',6); p.cyl((a*1.4,1.22,.2),(0,1.22,-.65),.018,.018,'d8d0b8',4)
    p.cyl((0,1.26,-.6),(0,1.26,1.2),.05,.05,'b08a5a',6); p.cyl((0,1.26,1.2),(0,1.26,1.55),.1,0,'c9ced8',6); p.cyl((-.32,1.05,-1.05),(.32,1.05,-1.05),.13,.13,'8d929c',9)
@b
def b_watchtower(p):
    for a in(-1,1):
        for c in(-1,1): p.box((a*1.1,2.6,c*1.1),(.14,2.7,.14),'3a2a1c',rot=(c*3,0,-a*3))
    for y in(1.2,3.): [p.box((0,y,c*1.15),(1.5,.07,.07),'3a2a1c',rot=(0,0,c*35)) for c in(-1,1)]; [p.box((c*1.15,y,0),(.07,.07,1.5),'3a2a1c',rot=(c*35,0,0)) for c in(-1,1)]
    p.box((0,5.2,0),(1.6,.1,1.6),'5a4430'); [p.box((a*1.55*(k==0),5.6,a*1.55*(k==1)),(1.6 if k else .06,.35,.06 if k else 1.6),'4a3726') for a in(-1,1) for k in(0,1)]; [p.box((a*1.4,6.2,c*1.4),(.08,1.,.08),'3a2a1c') for a in(-1,1) for c in(-1,1)]; p.mt=7; p.cyl((0,7.1,0),(0,8.4,0),2.5,0,'4a3c40',4); p.mt=None; p.box((0,6.1,0),(.2,.25,.2),'ffb24a',em=1)
@b
def b_chapel(p):
    p.house(2.1,3.4,3.,'84848e','2a2c38',2.8,win=0,chim=0,door=0,wm=6); p.mt=6; p.box((0,3.2,3.7),(1.,3.2,1.),'7c7c86',jit=.03); p.mt=None; p.mt=7; p.cyl((0,6.4,3.7),(0,9.6,3.7),1.5,0,'3a3e50',4); p.mt=None; p.box((0,10.1,3.7),(.05,.6,.05),'c9a04a'); p.box((0,10.2,3.7),(.28,.05,.05),'c9a04a'); p.box((0,1.05,4.72),(.5,1.,.05),'3a2618'); p.cyl((0,3.9,4.7),(0,3.9,4.76),.5,.5,'7aa8ff',10,em=.8)
    for a in(-1,1): [p.box((a*2.13,2.,z),(.04,.75,.25),'ffb24a' if z else '7aa8ff',em=.8) for z in(-2,0,2)]
@b
def b_tavern(p): p.house(2.6,2.8,2.4,'7d6a4c','5a2a22',2.1); p.house(1.4,1.6,2.,'7d6a4c','5a2a22',1.3,x=-3.4,z=-.6,door=0,chim=0); p.box((1.3,2.6,3.3),(.04,.04,.5),'2b2019'); p.box((1.3,2.2,3.6),(.05,.32,.28),'c9a04a',em=.3); [p.cyl((3.2,0,z),(3.2,.9,z),.34,.34,'5a4028',9) for z in(1,1.9)]
@b
def b_graveyard(p):
    for i in range(9): x,z=(i%3-1)*1.9,(i//3-1)*1.9; p.box((x,.45,z),(.3,.45,.08),'666773',rot=(p.r.uniform(-6,6),p.r.uniform(-9,9),p.r.uniform(-6,6))); p.box((x,.08,z+.7),(.33,.1,.6),'3a3028',jit=.04)
    for a in(-1,1): [p.box((a*3.2,.6,z),(.06,.6,.06),'2a2a30') for z in np.linspace(-3,3,7)]; p.box((a*3.2,1.,0),(.04,.04,3.),'2a2a30')
    p.box((0,1.3,-3.2),(.12,1.3,.12),'666773'); p.box((0,1.9,-3.2),(.55,.12,.12),'666773')
@b
def b_stage(p): p.box((0,.4,0),(2.8,.4,1.9),'5a4430'); [p.box((a*2.7,2.2,-1.7),(.1,1.9,.1),'3a2a1c') for a in(-1,1)]; p.box((0,2.4,-1.75),(2.6,1.5,.05),'6e1a22'); p.box((0,4.1,-1.),(2.9,.08,1.),'3a2c30',rot=(12,0,0)); [p.box((-2.4+i*.8,3.7,-.1),(.08,.1,.08),'ffb24a',em=1) for i in range(7)]; p.cyl((1.4,.8,-.6),(1.4,1.5,-.6),.4,.4,'8a4a2a',9); p.cyl((1.4,1.5,-.6),(1.4,1.53,-.6),.38,.38,'d8cfb8',9)
@b
def b_archive(p): p.mt=6; p.cyl((0,0,0),(0,4.6,0),2.1,1.9,'74757f',12,jit=.02); p.mt=None; p.mt=7; p.cyl((0,4.6,0),(0,7.6,0),2.5,0,'36405e',12); p.mt=None; p.box((0,1.1,2.02),(.5,1.,.1),'3a2618'); [p.box((1.98*np.sin(a),3.2,1.98*np.cos(a)),(.22,.5,.08),'7aa8ff',rot=(0,np.degrees(a),0),em=.9) for a in np.arange(6)*1.047]; p.box((0,7.9,0),(.2,.2,.2),'9fc8ff',rot=(45,45,0),em=1)
@b
def gate(p): p.mt=6; [p.box((a*2.3,2.3,0),(.5,2.3,.6),'6a6a72',jit=.05) for a in(-1,1)]; p.mt=None; p.box((0,4.8,0),(3.1,.25,.5),'2b2019'); p.box((0,5.2,0),(1.1,.32,.1),'5a4430'); [p.box((a*2.3,4.9,.0),(.2,.3,.2),'ffb24a',em=1) for a in(-1,1)]; [p.box((a*1.55,1.9,-.9),(.05,1.8,.85),'4a3726',rot=(0,a*12,0)) for a in(-1,1)]
W='6b4a2c'; M='a8aebc'; G='c9a04a'
@b
def w_shard(p): # a broken jar, gripped by the neck
    p.cyl((0,0,-.12),(0,0,.12),.055,.05,'7a5a3e',8)
    for i,(x,z,h) in enumerate(((-.17,.3,.5),(-.06,.22,.72),(.06,.24,.9),(.17,.32,.62))): p.box((.02*(i%2),x,(z+h)/2),(.02,.062,(h-z)/2+.1),'b06a42' if i%2 else '9a5636',jit=.012); p.cyl((.02*(i%2),x,h-.03),(.02*(i%2),x*1.1,h+.17),.05,0,'c47c50',4)
    p.box((.024,0,.48),(.006,.2,.02),'2c211a'); p.box((.024,0,.58),(.006,.16,.012),'d8c8a0')
@b
def w_sceptre(p):
    p.cyl((0,0,-.45),(0,0,.95),.03,.034,'5a2a5a',8); [p.cyl((0,0,z),(0,0,z+.05),.052,.052,G,8) for z in(-.45,.05,.5,.9)]; p.cyl((0,0,.95),(0,0,1.02),.05,.11,G,8)
    for i in range(10): a,b=i*np.pi/5,(i+1)*np.pi/5; p.cyl((0,.19*np.sin(a),1.24+.19*np.cos(a)),(0,.19*np.sin(b),1.24+.19*np.cos(b)),.03,.03,G,6)
    for q in(0,1): c=[(0,.13*np.sin(k*2*np.pi/3+q*np.pi),1.24+.13*np.cos(k*2*np.pi/3+q*np.pi)) for k in range(3)]; [p.cyl(c[k],c[(k+1)%3],.01,.01,'ffe08a',4,em=1) for k in range(3)]
@b
def w_mallet(p): p.cyl((0,0,-.25),(0,0,.55),.03,.034,W,7); p.cyl((0,-.2,.58),(0,.2,.58),.115,.115,'7a5434',9); [p.cyl((0,a*.14,.58),(0,a*.17,.58),.124,.124,'4a4a54',9) for a in(-1,1)]; p.cyl((.02,.2,.58),(.02,.26,.58),.05,.05,M,6); p.cyl((.02,.26,.58),(.02,.66,.58),.036,0,M,5)
@b
def g_fist(p): p.cyl((0,.09,0),(0,-.13,0),.075,.085,'5a5a66',8,jit=.05); [p.cyl((x,-.1,.06),(x*1.3,-.13,.15),.024,.003,'8a8a96',5) for x in(-.05,0,.05)]; p.cyl((0,.08,0),(0,.11,0),.085,.085,'8a6a30',8)
@b
def g_pelt(p): # a mantle of hide with the head still on it
    p.mt=4
    for ring,(y,rr,n) in enumerate(((.13,.17,9),(.05,.25,11),(-.05,.29,12))):
        for k in range(n):
            a=np.pi*(.02+.96*k/(n-1))+np.pi; c,s=np.cos(a),np.sin(a); sag=.05*np.sin(k*2.3)
            p.cyl((c*rr*.75,y+.05,s*rr*.62-.02),(c*rr*1.22,y-.15-.05*ring+sag,s*rr*.95-.03),.055,.008,'5a5a64' if (k+ring)%3 else '7a7a84',5)
    for k in range(7): x=-.18+.06*k; p.cyl((x,0,-.2),(x*1.15,-.42-.07*(k%2),-.24),.05,.006,'4a4a54' if k%2 else '62626c',5) # down the back
    p.cyl((.2,.13,-.06),(.23,.15,.1),.085,.075,'5a5a64',7); p.cyl((.23,.15,.1),(.245,.11,.23),.06,.03,'4a4a54',6)
    for x in(.165,.275): p.cyl((x,.2,.0),(x+.01,.3,-.02),.03,.003,'5a5a64',5)
    p.mt=None
    for x in(.195,.275): p.box((x,.19,.12),(.011,.011,.011),'e8c040',em=1)
@b
def g_nails(p):
    p.cyl((0,.02,0),(0,.07,0),.155,.16,'4a4448',12)
    for i in range(9): a=i*2*np.pi/9; c,s=np.cos(a),np.sin(a); p.cyl((c*.15,.05,s*.15),(c*.24,.24+.05*(i%2),s*.24),.02,.002,'8a8a96',5)
@b
def g_bell(p): p.cyl((0,.06,0),(0,-.1,0),.045,.1,'c8a040',10); p.cyl((0,.06,0),(0,.1,0),.012,.012,'5a5a66',5); p.cyl((0,-.08,0),(0,-.14,0),.02,.025,'5a5a66',6)
@b
def g_greave(p):
    p.cyl((0,.12,0),(0,-.16,0),.1,.08,'3a3438',8); [p.box((0,.06-.07*i,.085),(.03,.012,.012),'ff7a2a',em=1) for i in range(3)]; p.cyl((0,.08,.05),(0,.2,.13),.04,.004,'5a5a66',5)
@b
def w_jawbone(p): [p.cyl(a,b,.05,.05,'e0d4b0',7) for a,b in(((0,0,-.1),(0,0,.45)),((0,0,.45),(0,.12,.75)),((0,.12,.75),(0,.32,.82)))]; [p.cyl((0,.05,.2+.08*i),(0,.15,.22+.08*i),.035,.012,'f4ecd4',5) for i in range(6)]; p.cyl((0,0,-.1),(0,0,.12),.06,.06,'8e1f1a',7)
@b
def w_staff(p): p.cyl((0,0,-.8),(0,0,.95),.035,.04,W,7); pts=[(0,.0,.95),(0,.12,1.12),(0,.3,1.12),(0,.38,.98),(0,.3,.88)]; [p.cyl(a,b,.04,.035,W,6) for a,b in zip(pts,pts[1:])]; p.box((0,.22,1.0),(.05,.05,.05),'8ac8ff',em=1)
@b
def w_gavel(p): p.cyl((0,0,-.4),(0,0,1.),.04,.04,W,7); p.cyl((0,-.34,1.),(0,.34,1.),.19,.19,'4c4c58',8); [p.cyl((0,a*.3,1.),(0,a*.38,1.),.22,.22,G,8) for a in(-1,1)]
@b
def w_brazier(p): p.cyl((0,0,-.6),(0,0,.8),.035,.035,'4a3a2a',7); p.cyl((0,0,.8),(0,0,.95),.07,.2,'3a3a42',8); p.cyl((0,0,.92),(0,.1,1.35),.15,0,'ff8a2a',7,em=1); p.cyl((0,0,.92),(0,.05,1.15),.09,0,'ffe08a',5,em=1)
@b
def w_cross(p): p.box((0,0,.45),(.045,.045,.65),'b8bcc8'); p.box((0,0,.75),(.045,.3,.05),'b8bcc8'); p.box((0,0,.75),(.055,.07,.07),'ffe08a',em=1); p.cyl((0,0,-.2),(0,0,.1),.05,.05,'3a1a1a',7)
@b
def w_bow(p):
    pts=[(0,0,-.75),(0,.0,-.6),(0,-.18,-.3),(0,-.2,0),(0,-.18,.3),(0,0,.6),(0,.0,.75)]; pts=[(x,y+.2,z) for x,y,z in pts]; [p.cyl(a,b,.03,.03,W,6) for a,b in zip(pts,pts[1:])]; p.cyl(pts[0],pts[-1],.007,.007,'d8d4ca',4)
@b
def w_lance(p): p.cyl((0,0,-.6),(0,0,1.7),.05,.03,'3a2a2a',7); p.cyl((0,0,1.7),(0,0,2.3),.09,0,M,6); p.cyl((0,0,.25),(0,0,.4),.16,.05,'5a5a66',8); p.box((0,.15,1.45),(.01,.15,.2),'a3181a')
@b
def w_sword(p): p.box((0,0,.62),(.012,.045,.5),M); p.cyl((0,0,1.12),(0,0,1.27),.045,0,M,4); p.box((0,0,.12),(.03,.16,.03),G); p.cyl((0,0,-.12),(0,0,.1),.027,.027,'3a1a1a',6); p.box((0,0,-.15),(.04,.04,.04),G)
@b
def w_axe(p): p.cyl((0,0,-.3),(0,0,.95),.032,.032,W,6); p.box((0,.18,.8),(.02,.17,.1),M,tap=1.); p.box((0,.34,.8),(.012,.05,.2),M); p.box((0,-.08,.8),(.03,.07,.06),M)
@b
def w_spear(p): p.cyl((0,0,-.7),(0,0,1.3),.028,.028,W,6); p.cyl((0,0,1.3),(0,0,1.65),.06,0,M,4); p.cyl((0,0,1.2),(0,0,1.32),.045,.045,'8e1f1a',6)
@b
def w_hammer(p): p.cyl((0,0,-.35),(0,0,.9),.035,.035,W,6); p.box((0,0,.9),(.12,.26,.12),'5a5a66',jit=.01); p.box((0,.28,.9),(.14,.04,.14),M)
@b
def w_sling(p): p.cyl((0,0,0),(0,-.1,.5),.014,.014,'8a6a42',5); p.cyl((0,.05,0),(0,-.06,.5),.014,.014,'8a6a42',5); p.box((0,-.08,.55),(.05,.03,.08),'5a3a22'); p.box((0,-.05,.55),(.045,.045,.045),'b8bcc8')
@b
def w_crossbow(p): p.box((0,0,.2),(.04,.05,.42),W); p.cyl((-.4,.02,.42),(0,.02,.58),.025,.03,M,5); p.cyl((.4,.02,.42),(0,.02,.58),.025,.03,M,5); p.cyl((-.4,.02,.42),(0,.02,.15),.006,.006,'d8d4ca',4); p.cyl((.4,.02,.42),(0,.02,.15),.006,.006,'d8d4ca',4); p.cyl((0,.06,.1),(0,.06,.7),.012,.012,G,4)
# --- pictures for the menus: rendered to assets/icons by tests/icons.tscn, never shipped as models
def lathe(p,prof,col,n=14,o=(0,0,0),em=0):
    for (r0,y0),(r1,y1) in zip(prof,prof[1:]): p.cyl((o[0],o[1]+y0,o[2]),(o[0],o[1]+y1,o[2]),max(r0,.012),max(r1,.012),col,n,em=em,cap=0)
def ball(p,c,r,col,n=10,em=0): lathe(p,[(r*np.sin(a),-r*np.cos(a)) for a in np.linspace(0,np.pi,7)],col,n,c,em)
@b
def i_head(p): lathe(p,[(.5,0),(.52,.12),(.52,.4),(.47,.62),(.34,.8),(.15,.9),(.02,.93)],M); lathe(p,[(.54,.3),(.56,.36),(.54,.42)],G); p.box((0,.16,.52),(.05,.24,.03),G); [p.box((s_*.24,.2,.47),(.13,.05,.04),'0a0a0c',rot=(0,s_*26,0)) for s_ in(-1,1)]; p.box((0,.72,0),(.03,.2,.44),G); [p.box((s_*.43,-.03,.2),(.06,.2,.15),M,rot=(0,s_*20,0)) for s_ in(-1,1)]
@b
def i_chest(p):
    lathe(p,[(.4,-.62),(.44,-.5),(.4,-.3),(.5,0),(.6,.3),(.56,.52),(.3,.64),(.24,.6)],M,16); lathe(p,[(.45,-.42),(.47,-.36),(.45,-.3)],G,16); p.V=[np.array(v)*(1,1,.62) for v in p.V]; p.seen=set()
    p.box((0,.1,.37),(.02,.34,.02),G); p.box((0,.22,.37),(.17,.02,.02),G)
    for s_ in(-1,1): ball(p,(s_*.62,.42,0),.24,M); lathe(p,[(.25,-.02),(.26,.03),(.24,.07)],G,12,(s_*.62,.36,0)); p.box((s_*.24,-.72,.12),(.17,.16,.05),'5a3a22'); p.box((0,-.74,.16),(.12,.18,.05),'5a3a22')
@b
def i_hands(p):
    lathe(p,[(.36,-.75),(.3,-.5),(.23,-.15),(.24,0)],M,12); lathe(p,[(.37,-.76),(.39,-.7),(.36,-.64)],G,12); p.box((0,.18,0),(.25,.2,.12),'5a3a22'); p.box((0,.2,.12),(.22,.17,.04),M,jit=.01)
    for i in range(4): x=-.19+i*.127; h=[.2,.25,.24,.17][i]; p.box((x,.4+h*.5,.02),(.052,h*.5,.07),M); p.box((x,.46+h,.05),(.047,.09,.06),'5a3a22')
    p.box((.32,.18,.05),(.06,.17,.07),M,rot=(0,0,-32))
@b
def i_legs(p):
    for s_ in(-1,1): x=s_*.25; lathe(p,[(.23,.75),(.25,.5),(.2,.15)],'5a3a22',10,(x,0,0)); lathe(p,[(.19,-.75),(.21,-.4),(.23,-.1),(.2,.05)],M,10,(x,0,0)); ball(p,(x,.1,.08),.2,M); p.box((x,.1,.27),(.05,.12,.03),G); p.box((x,-.4,.2),(.02,.3,.03),G)
    p.box((0,.78,0),(.5,.08,.24),'3a2417'); p.box((0,.78,.25),(.09,.08,.02),G)
@b
def i_feet(p):
    for s_ in(-1,1): x=s_*.27; z=-.08*s_; lathe(p,[(.17,-.25),(.18,.1),(.22,.6),(.24,.66)],'5a3a22',10,(x,0,z-.1)); lathe(p,[(.25,.5),(.27,.56),(.25,.64)],G,10,(x,0,z-.1)); p.box((x,-.36,z+.12),(.16,.12,.36),'4a2e1a',tap=.85); p.box((x,-.5,z+.12),(.18,.035,.39),'1c1410'); p.box((x,-.3,z+.38),(.14,.09,.11),M,tap=.8); p.box((x,.05,z+.08),(.12,.17,.03),M,rot=(-6,0,0))
@b
def i_trinket(p):
    q=[(np.cos(a)*.46,np.sin(a)*.46-.15,0) for a in np.linspace(0,2*np.pi,21)]; [p.cyl(a,b,.075,.075,G,8) for a,b in zip(q,q[1:])]; lathe(p,[(.1,-.1),(.24,.04),(.25,.1)],G,8,(0,.36,0)); lathe(p,[(.22,0),(.2,.13),(.02,.3)],'e0303a',7,(0,.44,0),em=.45)
@b
def i_relic(p): p.box((0,-.1,0),(.42,.38,.26),G); p.box((0,-.52,0),(.5,.06,.34),'7a5a22'); p.roof((0,.28,0),.44,.28,.42,'7a4a1a',over=.06,rows=3); p.box((0,-.08,.27),(.2,.24,.02),'8ac8ff',em=.6); p.box((0,-.08,.29),(.02,.24,.02),G); p.box((0,.0,.29),(.2,.02,.02),G); [p.box((s_*.36,-.1,.27),(.03,.36,.03),'f0d890') for s_ in(-1,1)]; p.box((0,.92,0),(.02,.17,.02),G); p.box((0,.95,0),(.1,.02,.02),G)
@b
def i_gold(p):
    for x,z,n,s_ in((-.32,0,5,0),(.22,-.22,8,3),(.3,.32,3,5),(-.1,.42,1,1)):
        r=np.random.default_rng(s_+3)
        for i in range(n): dx,dz=r.uniform(-.03,.03,2); p.cyl((x+dx,i*.085,z+dz),(x+dx,i*.085+.07,z+dz),.26,.26,'e8b040',14)
@b
def i_water(p): lathe(p,[(.38,-.5),(.46,.3)],W,12); lathe(p,[(.47,.1),(.49,.13),(.48,.2)],'5a5a66',12); lathe(p,[(.41,-.38),(.44,-.33),(.43,-.28)],'5a5a66',12); p.cyl((0,.2,0),(0,.23,0),.43,.43,'4aa8f0',14,em=.35); q=[(np.cos(a)*.47,.28+np.sin(a)*.42,0) for a in np.linspace(0,np.pi,9)]; [p.cyl(a,b,.025,.025,'5a5a66',5) for a,b in zip(q,q[1:])]
@b
def i_medicine(p): lathe(p,[(.3,-.6),(.34,-.5),(.34,0),(.14,.22),(.13,.42)],'3fb884',12,em=.3); lathe(p,[(.17,.4),(.17,.47)],'2a6a4c',10); p.cyl((0,.44,0),(0,.64,0),.12,.1,'8a5a30',8); p.box((0,-.25,.33),(.2,.17,.02),'e8dcc0'); p.box((0,-.25,.355),(.035,.1,.01),'b3202c'); p.box((0,-.25,.355),(.1,.035,.01),'b3202c')
@b
def i_pale_wool(p): r=np.random.default_rng(4); [ball(p,(np.cos(a)*q,y,np.sin(a)*q),r.uniform(.2,.29),'f0eee4',8) for y,q,k in((-.2,.36,7),(.08,.3,6),(.3,.1,3)) for a in np.arange(k)*2*np.pi/k]; p.cyl((-.5,-.1,.3),(.5,.16,.42),.03,.03,'8a2028',5)
@b
def i_mire_heart(p): ball(p,(-.2,.18,0),.3,'4a8a3a',9,em=.25); ball(p,(.2,.18,0),.3,'4a8a3a',9,em=.25); lathe(p,[(.02,-.62),(.24,-.3),(.42,.05),(.4,.2)],'4a8a3a',10,em=.25); [p.cyl((x,.3,.05),(x*1.7,.75,.05),.08,.03,'2c4a28',6) for x in(-.18,.02,.2)]; [p.cyl((x,y,.3),(x*.4,y-.4,.26),.02,.01,'c8ff9a',4,em=.8) for x,y in((-.25,.3),(.22,.28),(0,.1))]
@b
def i_cinder_antler(p):
    q=[(-.3,-.7,0),(-.2,-.25,0),(.02,.15,0),(.12,.75,0)]; [p.cyl(a,b,.1-.02*i,.08-.02*i,'5a4030',7) for i,(a,b) in enumerate(zip(q,q[1:]))]
    for a,b in(((-.2,-.25,0),(.25,-.05,.1)),((.02,.15,0),(-.35,.5,.1)),((.05,.35,0),(.5,.6,0)),((.25,-.05,.1),(.5,.25,.1))): p.cyl(a,b,.065,.015,'5a4030',6)
    [p.cyl(c,(c[0]+.01,c[1]+.12,c[2]),.05,.01,'ff7a22',6,em=.9) for c in((.12,.72,0),(-.35,.48,.1),(.5,.58,0),(.5,.22,.1))]
@b
def hollow(p): # a dead giant with a door-shaped wound in it, lit from inside
    r=np.random.default_rng(12); n=14; H=[0,.5,1.4,2.5,3.6,5.2,7.2]; R=[2.5,1.95,1.62,1.5,1.42,1.25,1.05]; K=hx('4a3a2e'); p.cm=9; p.ori=0
    rib=1+.13*np.sin(np.arange(n)*2.4)+r.uniform(-.05,.05,n)
    def pt(i,j): a=(i%n)/n*2*np.pi+np.pi/2; q=R[j]*rib[i%n]; return np.array([np.cos(a)*q,H[j],np.sin(a)*q])
    for j in range(len(H)-1):
        for i in range(n):
            if j<3 and i in(0,n-1): continue
            p.cm=9; p.quad(pt(i,j),pt(i,j+1),pt(i+1,j+1),pt(i+1,j),K*(1.15-.06*j))
    for j in range(3): # jambs and the dark behind them
        for i,s_ in((1,1),(n-1,-1)): a,b=pt(i,j),pt(i,j+1); d=np.array([-.25*s_,0,-.7]); p.cm=9; p.quad(a,b,b+d,a+d,K*.6)
    [p.box((0,y,.5),(w,.14,.03),c_,em=.7) for y,w,c_ in((.15,.62,'ffb050'),(.43,.62,'f59038'),(.71,.6,'e07428'),(.99,.56,'c05a20'),(1.27,.5,'9c451a'),(1.55,.42,'743216'),(1.83,.3,'4e2212'),(2.08,.15,'341810'))]
    for i in range(9): # roots
        a=i/9*2*np.pi+.35; L=r.uniform(2.6,3.9); e=np.array([np.cos(a)*L,-.05,np.sin(a)*L]); s0=np.array([np.cos(a)*1.5,.75,np.sin(a)*1.5]); m=(s0+e)/2+np.array([0,.12,0])
        if abs(a-np.pi/2)<.45: continue
        p.cyl(s0,m,.36,.24,'44352a',7); p.cyl(m,e,.24,.05,'44352a',6)
    for i in range(6): # broken limbs
        a=i*1.1+.2; y=r.uniform(4.6,6.9); s0=np.array([np.cos(a)*.9,y,np.sin(a)*.9]); m=s0+np.array([np.cos(a)*1.3,r.uniform(.5,1.1),np.sin(a)*1.3]); e=m+np.array([np.cos(a+.5)*1.1,r.uniform(.4,1.3),np.sin(a+.5)*1.1]); p.cyl(s0,m,.26,.15,'40322a',6); p.cyl(m,e,.15,.03,'40322a',5)
    for i in range(7): a=i/7*2*np.pi; p.cyl((np.cos(a)*.85,6.9,np.sin(a)*.85),(np.cos(a)*1.0,7.2+r.uniform(.5,1.6),np.sin(a)*1.0),.3,.02,'3a2c24',5)
    for sx in(-1,1): p.cyl((sx*1.0,2.0,1.75),(sx*1.0,2.35,1.75),.09,.05,'ffb24a',6,em=.9)
T={'pine0':(1,'pine'),'pine1':(2,'pine'),'willow0':(3,'willow'),'willow1':(4,'willow'),'ash0':(5,'ash'),'ash1':(6,'ash')}
def job(n):
    if n in T: tree(n,*T[n])
    else: p=P(7); B[n](p); p.out(n)
if __name__=='__main__':
    with Pool(4) as q: q.map(job,sys.argv[1:] or [*T,*(k for k in B if k!='chest' or 0)],1)
