"""Set pieces for the named places (world/places.gd). usage: python3 props_places.py [name ...]"""
import sys,numpy as np
from multiprocessing import Pool
from make_props import P,hx,lathe,ball,fire
Q={}
def b(f): Q[f.__name__]=f; return f
D='3a2a1c'; W='5a4430'; W2='6a4f36'; ST='6a6a72'; ST2='74757f'; IR='3a3a42'; GL='ffb24a'
c,s=np.cos,np.sin
@b
def sign(p): # every arm says the same thing
    p.cyl((0,0,0),(0,2.9,0),.09,.07,D,7,jit=.06)
    for y,a,t in((2.6,20,3),(2.2,-75,-4),(1.8,145,5)): r=np.radians(a); p.box((c(r)*.62,y,-s(r)*.62),(.68,.15,.035),W2,rot=(0,a,t),jit=.012); p.box((c(r)*1.32,y+np.sin(np.radians(t))*.75,-s(r)*1.32),(.1,.1,.03),W2,rot=(0,a,45+t))
    for i in range(5): a=i*1.25; p.box((c(a)*.25,.08,s(a)*.25),(.14,.12,.12),ST,rot=(0,a*50,0),jit=.05)
@b
def pew(p):
    p.box((0,.5,0),(1.5,.05,.28),W2,jit=.01); p.box((0,.95,-.27),(1.5,.36,.04),W,rot=(-6,0,0),jit=.01); p.box((0,1.34,-.31),(1.52,.05,.07),D)
    for x in(-1.45,1.45): p.box((x,.55,-.02),(.05,.55,.33),D); p.box((x,1.2,-.24),(.06,.2,.09),D)
@b
def organ(p): # a harmonium, open, with the music still up
    p.box((0,.55,0),(.9,.55,.32),'4a2f20'); p.box((0,1.45,-.15),(.9,.4,.16),'4a2f20'); p.box((0,.98,.42),(.82,.05,.18),D); p.box((0,1.05,.42),(.76,.025,.14),'d8d2bc')
    for i in range(17):
        if i%7 not in(2,6): p.box((-.7+i*.0875,1.085,.37),(.02,.02,.08),'1a1a1e')
    p.box((0,1.4,.05),(.34,.2,.015),'d8cfb0',rot=(-14,0,0)); p.box((0,1.9,-.15),(.98,.05,.24),D)
    for x in(-.75,.75): p.cyl((x,1.95,-.05),(x,2.12,-.05),.05,.05,'d8cfb8',6); p.cyl((x,2.14,-.05),(x,2.27,-.05),.03,0,GL,5,em=1)
    p.box((0,.42,1.05),(.42,.04,.22),W2); [p.box((x,.2,1.05),(.04,.2,.18),D) for x in(-.35,.35)]; [p.box((x,.14,.36),(.14,.03,.12),W,rot=(18,0,0)) for x in(-.2,.2)]
@b
def ribbons(p): # a bare tree with every wish tied to it
    r=np.random.default_rng(8); K='3a2f2a'; p.cyl((0,-.1,0),(.15,1.7,0),.5,.36,K,9,jit=.08); p.cyl((.15,1.7,0),(0,3.1,.1),.36,.24,K,8,jit=.06)
    for i in range(6): a=i*1.05; p.cyl((c(a)*.3,.35,s(a)*.3),(c(a)*1.25,-.05,s(a)*1.25),.2,.04,K,5)
    C=['8e2a34','b8a888','3a5a8e','c29a3d','d8d0c0','5a7a5a','7a3a6a']
    for i in range(9):
        a=i*.698+r.uniform(-.2,.2); y=r.uniform(1.9,3.1); a0=np.array([c(a)*.2,y,s(a)*.2]); m=a0+[c(a)*1.2,r.uniform(.4,.9),s(a)*1.2]; e=m+[c(a+.4)*1.2,r.uniform(.1,.8),s(a+.4)*1.2]; p.cyl(a0,m,.15,.09,K,6); p.cyl(m,e,.09,.02,K,5)
        for t in range(6): q=a0+(m-a0)*(t/3) if t<3 else m+(e-m)*((t-2)/3); L=r.uniform(.45,1.05); x=r.uniform(-9,9); p.mt=1; p.box((q[0],q[1]-L/2,q[2]),(.05,L/2,.008),C[(i*3+t)%7],rot=(x,r.uniform(0,180),r.uniform(-7,7))); p.mt=None
@b
def supper(p): # laid for a great many, and nobody has sat down
    p.mt=1; p.box((0,.86,0),(5.2,.03,.72),'c8c0ac'); [p.box((0,.66,z),(5.2,.2,.012),'b8b09c') for z in(-.72,.72)]; p.mt=None; p.box((0,.8,0),(5.1,.05,.66),W2)
    for x in(-4.8,-1.6,1.6,4.8): [p.box((x,.4,z),(.07,.4,.07),D) for z in(-.5,.5)]
    for i in range(12):
        x=-4.7+i*.855
        for z in(-1,1):
            p.cyl((x,.89,z*.45),(x,.915,z*.45),.17,.19,'d8d4c8',10); p.box((x+.27,.91,z*.45),(.012,.008,.11),'9c9ca4'); p.cyl((x+.24,.89,z*.18),(x+.24,1.03,z*.18),.045,.055,'9c9ca4',7)
            p.box((x,.46,z*1.12),(.21,.03,.2),W); p.box((x,.82,z*1.33),(.21,.36,.025),W,rot=(z*5,0,0)); [p.box((x+q*.17,.22,z*(1.12+k*.16)),(.025,.23,.025),D) for q in(-1,1) for k in(-1,1)]
    for x in(-3.4,0,3.4):
        p.cyl((x,.89,0),(x,1.16,0),.05,.03,'a37f35',6); p.cyl((x,1.16,0),(x,1.36,0),.035,.035,'d8cfb8',6); p.cyl((x,1.38,0),(x,1.52,0),.03,0,GL,5,em=1)
    ball(p,(-1.7,1.02,0),.2,'8a5a30',8); ball(p,(1.7,1.0,0),.18,'9a6a3a',8); p.box((2.5,.96,0),(.24,.09,.13),'a87a40',jit=.03)
@b
def ironbed(p): # turned down, ready
    for z,h in((-1.05,1.15),(1.05,.8)):
        [p.cyl((x,0,z),(x,h,z),.035,.035,IR,6) for x in(-.55,.55)]; p.cyl((-.55,h,z),(.55,h,z),.03,.03,IR,6); [p.cyl((x,.4,z),(x,h,z),.016,.016,IR,5) for x in(-.3,-.1,.1,.3)]; [ball(p,(x,h+.04,z),.055,'a37f35',6) for x in(-.55,.55)]
    p.mt=1; p.box((0,.5,0),(.54,.12,1.02),'b8b4a8',jit=.01); p.box((0,.6,.28),(.57,.07,.76),'5a6478',jit=.02); p.box((0,.66,-.42),(.56,.03,.1),'d8d4c8',rot=(0,0,2)); p.box((0,.69,-.75),(.36,.08,.2),'dcd8cc',jit=.03); p.mt=None
@b
def pier(p):
    for i in range(17): p.box((p.r.uniform(-.05,.05),.5,-3.4+i*.42),(1.0+p.r.uniform(-.08,.08),.045,.17),W2 if i%3 else W,rot=(0,p.r.uniform(-3,3),p.r.uniform(-2,2)))
    for z in(-3.2,-.9,1.4,3.3): [p.cyl((x,-.3,z),(x+.03,1.0+.35*(z>3),z),.1,.09,D,7,jit=.07) for x in(-1.0,1.0)]
    p.cyl((1.0,1.35,3.3),(1.0,1.42,3.3),.13,.13,D,7); p.box((-1.0,1.6,3.3),(.13,.18,.13),GL,em=1); p.box((-1.0,1.82,3.3),(.17,.04,.17),IR); [p.cyl((1.0,.95-i*.05,3.3),(1.0,1.0-i*.05,3.3),.14,.14,'a08a60',8) for i in range(3)]
@b
def boat(p):
    n=9; L=np.linspace(-1.9,1.9,n); w=lambda z:.72*np.sqrt(max(0,1-(abs(z)/2.02)**2.4)); h=lambda z:.5+.24*(abs(z)/1.9)**2; p.cm=5; p.ori=1; K=hx(W2)
    for i in range(n-1):
        for sd in(-1,1):
            a,bb=L[i],L[i+1]; q=[(sd*w(a),h(a),a),(sd*w(bb),h(bb),bb),(sd*w(bb)*.55,.1,bb),(sd*w(a)*.55,.1,a)]; p.cm=5; p.quad(*(q if sd>0 else q[::-1]),K); p.box((sd*(w(a)+w(bb))/2,(h(a)+h(bb))/2,(a+bb)/2),(.04,.035,.26),D,rot=(0,np.degrees(np.arctan2(sd*(w(bb)-w(a)),bb-a)),0))
        p.cm=5; p.quad((-w(L[i])*.55,.1,L[i]),(-w(L[i+1])*.55,.1,L[i+1]),(w(L[i+1])*.55,.1,L[i+1]),(w(L[i])*.55,.1,L[i]),K*.7)
    [p.box((0,.42,z),(w(z)*.92,.03,.14),W) for z in(-1.0,0,1.0)]; p.cyl((.3,.5,-1.5),(-.2,.62,1.9),.03,.03,D,6)
@b
def desk(p): # a school desk, with a slate on it
    p.box((0,.72,0),(.5,.035,.3),W2,rot=(9,0,0)); p.box((0,.6,0),(.46,.1,.26),W); [p.box((x,.3,z),(.03,.32,.03),IR) for x in(-.42,.42) for z in(-.2,.2)]; p.box((0,.42,-.52),(.44,.03,.15),W2); [p.box((x,.2,-.52),(.03,.21,.03),IR) for x in(-.36,.36)]
    p.box((-.12,.775,.02),(.17,.012,.12),'22242a',rot=(9,8,0)); p.box((-.12,.77,.02),(.19,.012,.14),W,rot=(9,8,0)); p.cyl((.28,.76,.12),(.28,.8,.12),.03,.03,'1a1a1e',6)
@b
def pegs(p): # a wall of pegs with little coats on. One peg is bare
    p.mt=6; [p.box((-2.6+i*.65,.5+.35*(i%3==0),-.12),(.33,.5+.35*(i%3==0),.12),ST2,jit=.05) for i in range(9)]; p.mt=None
    for y in(1.35,): p.box((0,y,.02),(2.9,.09,.04),W); [p.box((x,.9,.0),(.06,.95,.06),D) for x in(-2.8,2.8)]
    C=['5a3a34','3a4a5e','6a5a3a','4a5a40','5a4050','7a5a40']
    for i in range(11):
        x=-2.6+i*.52; p.cyl((x,1.35,.05),(x,1.38,.17),.02,.02,'9c8a60',5)
        if i==7: continue
        p.mt=1; k=C[i%6]; p.box((x,1.02,.13),(.15,.29,.06),k,tap=.62,jit=.012); [p.box((x+q*.15,1.05,.13),(.045,.2,.05),k,rot=(0,0,q*11)) for q in(-1,1)]; p.mt=None
@b
def steeple(p): # as much of the church as the mud has left
    p.mt=7; r=1.55; H=5.6
    for lv in range(6):
        y0,y1=.9+lv*.78,.9+(lv+1)*.78; r0,r1=r*(1-lv/6),r*(1-(lv+1)/6)
        for i in range(4):
            a0,a1=np.pi/4+i*np.pi/2,np.pi/4+(i+1)*np.pi/2; q=[(c(a0)*r0*1.05,y0,s(a0)*r0*1.05),(c(a1)*r0*1.05,y0,s(a1)*r0*1.05),(c(a1)*r1,y1,s(a1)*r1),(c(a0)*r1,y1,s(a0)*r1)]; p.cm=7; p.ori=0; p.quad(*q[::-1],hx('3a3e4a')*p.r.uniform(.8,1.15))
    p.mt=6; [p.box((x,.45,z),(.17,.62,.17),ST2,jit=.03) for x in(-.92,.92) for z in(-.92,.92)]; p.box((0,1.0,0),(1.12,.1,1.12),ST,jit=.02); p.mt=None
    lathe(p,[(.5,.12),(.46,.2),(.34,.5),(.24,.72),(.05,.78)],'8a6a34',10); p.box((0,6.05,0),(.045,.5,.045),IR); p.box((0,6.2,0),(.26,.045,.045),IR)
    for i in range(12): a=i*.52; p.box((c(a)*p.r.uniform(1.3,2.3),.05,s(a)*p.r.uniform(1.3,2.3)),(.3,.12,.24),'4a4234',rot=(0,a*60,p.r.uniform(-9,9)),jit=.07)
@b
def shirts(p): # small shirts, pegged out
    [p.cyl((x,0,0),(x*1.03,2.3,0),.06,.05,D,6) for x in(-3.2,3.2)]
    for i in range(12): x0=-3.25+i*.542; y=lambda x:2.22-.32*(1-(x/3.25)**2); p.cyl((x0,y(x0),0),(x0+.542,y(x0+.542),0),.012,.012,'b8a888',4)
    for i in range(10):
        x=-2.75+i*.61; h=2.2-.32*(1-(x/3.25)**2); k=['d8d4c4','c8c0ae','d0ccc0'][i%3]; sw=p.r.uniform(-9,9); p.mt=1; p.box((x,h-.27,s(np.radians(sw))*.1),(.17,.26,.02),k,rot=(sw,p.r.uniform(-8,8),0),jit=.015); [p.box((x+q*.23,h-.13,0),(.1,.07,.018),k,rot=(sw,0,q*32)) for q in(-1,1)]; p.mt=None
@b
def cradle(p): # reeds, pitch, and a light left in it
    n=10
    for i in range(n):
        for lv in range(3): a0,a1=i*.628,(i+1)*.628; rx,rz=.34+.05*lv,.6+.07*lv; y=.14+lv*.13; p.cyl((c(a0)*rx,y,s(a0)*rz),(c(a1)*rx,y,s(a1)*rz),.055,.055,'8a7448' if (i+lv)%2 else '6f5c38',5)
    p.box((0,.1,0),(.28,.05,.5),D); p.mt=1; p.box((0,.27,.08),(.25,.06,.4),'c8c0ae',jit=.03); p.mt=None
    for i in range(5): a=-np.pi*(.12+.19*i); p.cyl((c(a)*.42,.45,-.2+s(a)*.5),(c(a)*.2,.86,-.3+s(a)*.2),.035,.03,'7a6640',5)
    p.box((0,.36,-.3),(.1,.05,.1),GL,em=.9)
@b
def shoes(p): # one flat stone, one pair of small shoes, set neatly
    p.cyl((0,0,0),(0,.2,0),.62,.52,ST,9,jit=.12)
    for q in(-1,1): p.box((q*.085,.24,.02),(.05,.03,.12),'4a3226',jit=.008); p.box((q*.085,.29,-.05),(.048,.05,.055),'4a3226',tap=.85); p.cyl((q*.085,.335,-.05),(q*.085,.34,-.05),.03,.03,'14100e',6)
@b
def millwheel(p): # turned by world/places.gd, round x
    R=2.1; n=14
    for x in(-.42,.42):
        for i in range(n): a0,a1=i*2*np.pi/n,(i+1)*2*np.pi/n; m=(a0+a1)/2; p.box((x,c(m)*R,s(m)*R),(.06,.13,R*np.sin(np.pi/n)*1.04),W,rot=(np.degrees(m),0,0))
        for i in range(4): p.box((x,0,0),(.05,.07,R),D,rot=(i*45,0,0))
    for i in range(n): a=i*2*np.pi/n; p.box((0,c(a)*(R+.12),s(a)*(R+.12)),(.42,.2,.03),W2,rot=(np.degrees(a)+90,0,0),jit=.01)
    p.cyl((-.95,0,0),(.6,0,0),.13,.13,IR,8)
@b
def mill(p): p.house(2.0,2.4,2.9,'6b5a48','343844',1.9,wm=5,sh='3a4a4a'); p.mt=6; p.box((2.25,1.0,0),(.3,1.1,2.6),ST2,jit=.05); p.mt=None
@b
def furnace(p): # a bell founder's furnace, never let go out
    p.mt=6; lathe(p,[(2.0,0),(1.95,.9),(1.6,1.9),(1.0,2.8),(.72,4.6),(.8,4.7)],'7a5a4c',12); p.mt=None
    p.box((0,.75,1.82),(.62,.72,.3),'1a1210'); p.box((0,.55,2.08),(.48,.45,.05),'ff7a20',em=1); p.box((0,.28,2.1),(.5,.12,.06),'ffc050',em=1); p.box((0,1.5,1.9),(.8,.12,.32),ST,jit=.02); [p.box((x,.75,1.95),(.13,.8,.26),ST,jit=.03) for x in(-.72,.72)]
    [p.cyl((x,y,1.62),(x,y+.02,1.86),.02,.02,'ff7a20',4,em=1) for x,y in((-.3,1.95),(.35,2.05),(.05,2.2))]
    for i in range(5): p.box((2.5+.3*(i%2),.12+.2*(i//2),.6+.35*(i%3)),(.3,.1,.14),'7a5a4a',rot=(0,i*17,0))
@b
def bigbell(p): # on its side, cracked, where it fell or where it was put
    pr=[(1.25,0),(1.2,.12),(1.02,.4),(.84,1.0),(.76,1.5),(.6,1.82),(.3,1.98),(.05,2.0)]; n=16; K=hx('4a3a1e'); T=np.radians(98)
    f=lambda a,j:(lambda x,y,z:np.array([x,1.12+y*c(T)-z*s(T)*1.0,y*s(T)*1.0+z*c(T)]))(c(a)*pr[j][0],pr[j][1],s(a)*pr[j][0])
    for j in range(len(pr)-1):
        for i in range(n):
            if j<3 and i==4: continue
            a0,a1=i*2*np.pi/n,(i+1)*2*np.pi/n; p.cm=10; p.quad(f(a0,j),f(a0,j+1),f(a1,j+1),f(a1,j),K*(.7 if j%3==1 else 1.0))
    p.box((0,1.0,2.15),(.3,.12,.16),'5a4a2a'); [p.box((x,.12,z),(.3,.16,.26),ST,rot=(0,x*40,0),jit=.05) for x,z in((-.9,.7),(.95,.8),(-.8,1.5),(.75,1.5))]
@b
def ribs(p): # something that was a king
    B='6e6a60'; p.mt=11; [p.cyl((0,.2+.05*np.sin(i),-3.6+i*.62),(0,.24,-3.2+i*.62),.2,.17,B,7,jit=.1) for i in range(12)]
    for i in range(6):
        z=-2.4+i*.72; h=2.5-abs(i-2.3)*.3
        for q in(-1,1): P_=[(q*.15,.3,z),(q*1.25,h*.62,z+.1),(q*1.5,h*.98,z+.2),(q*1.0,h*1.32,z+.32),(q*.35,h*1.42,z+.45)]; [p.cyl(P_[k],P_[k+1],.13-.024*k,.106-.024*k,B,6) for k in range(4 if i!=4 or q>0 else 2)]
    p.box((0,.5,4.6),(.34,.36,.62),B,tap=.8,jit=.06); p.box((0,.38,5.35),(.2,.2,.42),B,jit=.05); [p.box((q*.26,.6,4.75),(.09,.1,.12),'14100e') for q in(-1,1)]
    for q in(-1,1):
        A=[np.array(v,float) for v in((q*.25,.8,4.3),(q*.95,1.7,4.0),(q*1.6,2.7,4.2),(q*1.75,3.7,4.7))]
        for k in range(3): p.cyl(A[k],A[k+1],.12-.03*k,.09-.03*k,'453c2e',6)
        for k,dv in((1,(q*.35,.7,.8)),(1,(q*.8,.2,-.3)),(2,(-q*.3,.8,.7)),(2,(q*.7,.5,.1))): p.cyl(A[k],A[k]+np.array(dv),.075,.01,'453c2e',5)
@b
def kiln(p): # a charcoal burner's mound, breathing
    p.mt=10; lathe(p,[(1.75,0),(1.62,.5),(1.25,1.1),(.7,1.5),(.22,1.62)],'4a4038',11); p.mt=None
    for i in range(16): a=i*.393; q=1.68+.05*(i%2); p.cyl((c(a)*q,.0,s(a)*q),(c(a)*q*.78,1.0,s(a)*q*.78),.07,.05,'2b201a',5)
    p.box((0,.28,1.66),(.24,.24,.12),'14100e'); p.box((0,.22,1.76),(.17,.14,.03),'ff6a1a',em=1); p.cyl((0,1.6,0),(0,1.68,0),.2,.2,'c23a0c',7,em=1)
@b
def ashman(p): # sat down for a rest
    K='7a7470'; r=dict(jit=.03); p.mt=10; p.box((0,.35,-.1),(.26,.12,.24),K,**r); p.box((0,.78,-.18),(.22,.34,.15),K,rot=(14,0,0),**r); ball(p,(0,1.28,.02),.15,K,8)
    for q in(-1,1): p.cyl((q*.14,.38,0),(q*.2,.62,.42),.1,.08,K,6); p.cyl((q*.2,.62,.42),(q*.2,.02,.52),.08,.06,K,6); p.cyl((q*.24,1.0,-.12),(q*.32,.72,.2),.07,.055,K,6); p.cyl((q*.32,.72,.2),(q*.1,.66,.42),.055,.045,K,6)
    p.mt=None; p.cyl((0,0,-.1),(0,.24,-.1),.34,.32,'2b201a',8)
@b
def chimney(p): # the hearth, and the house it no longer has
    h=p.r.uniform(3.9,4.4); p.mt=6; p.box((-.72,.75,0),(.3,.75,.5),ST2,jit=.04); p.box((.72,.75,0),(.3,.75,.5),ST2,jit=.04); p.box((0,1.7,0),(1.05,.24,.52),ST2,jit=.04); p.box((0,2.2,-.05),(.72,.32,.42),ST,jit=.05,tap=.8); p.box((0,h*.5+1.1,-.08),(.46,h*.5-.9,.36),ST2,jit=.04); p.box((0,h+.25,-.08),(.56,.12,.46),ST,jit=.05); p.box((0,.7,-.38),(.5,.7,.1),'221a18'); p.mt=None
    p.box((0,1.47,.5),(1.2,.05,.2),D); fire(p,0,.05); [p.box((-2.2+i*.62,.14+.1*(i%2),-.6),(.3,.16+.1*(i%2),.2),ST,jit=.06) for i in(0,1,6,7)]; p.box((.7,1.6,.48),(.06,.09,.05),'9c9ca4'); p.cyl((-.6,1.52,.48),(-.6,1.72,.48),.03,.03,'d8cfb8',5)
@b
def highseat(p): # for shooting from. They have all been turned to face in
    for x in(-.5,.5):
        for z in(-.45,.45): p.cyl((x*1.6,0,z*1.6),(x,3.0,z),.08,.06,D,6)
    p.box((0,3.0,0),(.68,.06,.6),W2); p.box((0,3.42,-.42),(.5,.36,.04),W); p.box((0,3.3,-.15),(.46,.04,.24),W2); [p.box((x,3.5,.05),(.03,.05,.5),D) for x in(-.62,.62)]; p.box((0,3.52,.55),(.64,.05,.03),D)
    for i in range(7): y=.35+i*.4; q=1-y/3*.38; p.cyl((-.32,y,.78*q+.1),(.32,y,.78*q+.1),.03,.03,W2,5)
    [p.cyl((x,.0,.98),(x,3.0,.58),.035,.035,D,5) for x in(-.34,.34)]
@b
def hand(p): # up out of the ground, as if to be counted
    K='8a8c94'; p.mt=10; p.cyl((0,-.2,0),(.04,1.25,0),.3,.2,K,9,jit=.05); p.box((.04,1.62,0),(.27,.36,.12),K,tap=1.1,jit=.03)
    for i in range(4): x=-.2+i*.155; L=(.42,.54,.5,.38)[i]; p.cyl((x+.03,1.92,0),(x*1.25+.03,1.92+L*.55,.02),.075,.068,K,6); p.cyl((x*1.25+.03,1.92+L*.55,.02),(x*1.35+.03,1.92+L,.06),.068,.045,K,6); ball(p,(x*1.35+.03,1.92+L,.06),.047,K,5)
    p.cyl((.28,1.45,.02),(.5,1.72,.06),.085,.07,K,6); p.cyl((.5,1.72,.06),(.55,1.96,.08),.07,.045,K,6)
    p.mt=None; [p.box((c(a)*.36,.04,s(a)*.36),(.16,.1,.13),ST,rot=(0,a*50,0),jit=.05) for a in np.arange(6)*1.05]
@b
def fold(p): # one hurdle of a sheepfold
    [p.cyl((x,0,0),(x*1.01,1.15,0),.055,.045,D,6) for x in(-1.35,-.45,.45,1.35)]
    for j in range(5):
        for i in range(6): x=-1.35+i*.45; o=.05*(1 if (i+j)%2 else -1); p.cyl((x,.18+j*.19,o),(x+.45,.18+j*.19,-o),.03,.03,'6f5c40' if j%2 else '5e4c36',5)
@b
def scarecrow(p):
    p.cyl((0,0,0),(0,2.1,0),.05,.045,D,6); p.cyl((-.85,1.5,0),(.85,1.55,0),.04,.035,D,6); p.mt=1; p.box((0,1.22,0),(.3,.4,.1),'6a5640',tap=.8,jit=.03); [p.box((q*.55,1.46,0),(.3,.1,.07),'6a5640',rot=(0,0,-q*6),jit=.03) for q in(-1,1)]; ball(p,(0,1.92,0),.18,'b8a070',8); p.mt=None
    p.cyl((0,2.02,0),(0,2.05,0),.34,.33,'8a7040',9); p.cyl((0,2.05,0),(0,2.26,0),.19,.14,'8a7040',8); [p.box((x,1.94,.17),(.025,.03,.015),'14100e') for x in(-.06,.06)]; p.box((0,1.85,.17),(.07,.01,.012),'14100e')
@b
def stall(p):
    [p.cyl((x,0,z),(x,2.0+.3*(z<0),z),.05,.045,D,6) for x in(-1.2,1.2) for z in(-.6,.6)]; p.box((0,.85,.1),(1.25,.05,.55),W2); p.box((0,.45,.6),(1.22,.38,.03),W)
    p.mt=1; [p.box((-1.1+i*.44,2.16,0),(.22,.02,.85),'8e2f35' if i%2 else 'c8bea4',rot=(13,0,0)) for i in range(6)]; p.mt=None
    for i in range(3): p.box((-.78+i*.78,.96,.15),(.32,.07,.3),W); [ball(p,(-.78+i*.78+p.r.uniform(-.2,.2),1.07,.15+p.r.uniform(-.18,.18)),.075,['9a3a2a','c29a3d','6a7a3a'][i],6) for _ in range(7)]
@b
def laundry(p):
    [p.cyl((x,0,0),(x,2.3,0),.05,.04,D,6) for x in(-2,2)]; p.cyl((-2,2.2,0),(0,2.02,0),.012,.012,'b8a888',4); p.cyl((0,2.02,0),(2,2.2,0),.012,.012,'b8a888',4); p.mt=1
    for x,w,h,k in((-1.45,.3,.48,'d0ccc0'),(-.7,.26,.32,'7a4038'),(-.05,.34,.52,'c8c0ae'),(.72,.22,.4,'4a5a78'),(1.35,.3,.36,'d8d4c4')): p.box((x,2.03-h+abs(x)*.08,0),(w,h,.015),k,rot=(p.r.uniform(-7,7),0,0),jit=.015)
    p.mt=None
@b
def hen(p): # low and cheap: the yard is full of them
    K='b8703a'; ball(p,(0,.24,0),.15,K,7); p.box((0,.28,-.17),(.05,.11,.08),'7a4020',rot=(-30,0,0),tap=.6); p.cyl((0,.3,.1),(0,.46,.17),.065,.045,K,6); ball(p,(0,.48,.18),.058,K,6); p.box((0,.56,.18),(.012,.035,.05),'c02020'); p.cyl((0,.47,.23),(0,.46,.3),.02,0,'d8a040',4); [p.cyl((x,0,.02),(x,.13,.01),.012,.012,'d8a040',4) for x in(-.05,.05)]; [p.box((x*.15,.26,-.01),(.02,.07,.11),'8a5028') for x in(-1,1)]
@b
def hare(p):
    K='7a6248'; p.mt=4; ball(p,(0,.2,-.08),.17,K,7); ball(p,(0,.24,.12),.12,K,6); ball(p,(0,.36,.24),.085,K,6); [p.box((x,.55,.2),(.025,.13,.035),K,rot=(-14,0,x*-90)) for x in(-.04,.04)]; ball(p,(0,.22,-.27),.055,'c8bca8',5); [p.box((x,.06,.0),(.035,.05,.13),K) for x in(-.1,.1)]; p.mt=None
@b
def crow(p): # one, standing
    K='16161c'; ball(p,(0,.2,0),.1,K,6); p.box((0,.2,-.17),(.05,.02,.12),K,rot=(-12,0,0)); ball(p,(0,.32,.1),.06,K,6); p.cyl((0,.315,.15),(0,.3,.25),.022,0,'3a3a42',4); [p.cyl((x,0,.02),(x,.12,0),.01,.01,'2a2a30',3) for x in(-.04,.04)]
@b
def stagskull(p): # for the gate, once he has been put down
    B='cfc4a4'; p.box((0,0,.16),(.2,.26,.12),B,tap=.8,jit=.03); p.box((0,-.36,.2),(.12,.22,.09),B,jit=.03); [p.box((q*.13,.02,.28),(.05,.06,.03),'14100e') for q in(-1,1)]
    for q in(-1,1):
        A=[np.array(v,float) for v in((q*.14,.22,.12),(q*.6,.6,.1),(q*.95,1.2,.2))]; [p.cyl(A[k],A[k+1],.06-.02*k,.04-.02*k,'8a7a5c',5) for k in range(2)]; [p.cyl(A[1],A[1]+np.array(d),.035,.005,'8a7a5c',4) for d in((q*.1,.5,.2),(q*.45,.1,.1))]
@b
def crook(p): p.cyl((0,-1.0,.08),(0,.6,.08),.035,.035,W2,6); A=[(0,.6),(.05,.85),(.25,.98),(.42,.85),(.4,.65)]; [p.cyl((A[i][0],A[i][1],.08),(A[i+1][0],A[i+1][1],.08),.035,.033,W2,6) for i in range(4)]; p.mt=1; p.box((0,.1,.13),(.16,.3,.05),'d8d4c8',jit=.05); p.mt=None
@b
def wreath(p): # reeds and small bells, for the drowned
    for i in range(12): a0,a1=i*.5236,(i+1)*.5236; p.cyl((c(a0)*.45,s(a0)*.45,.08),(c(a1)*.45,s(a1)*.45,.08),.075,.075,'5a6a3a' if i%2 else '6f6a3c',5)
    [ball(p,(c(a)*.45,s(a)*.45,.17),.05,'c9a04a',5) for a in(.3,1.7,3.0,4.6)]
@b
def tripod(p): # a surveyor's level, left pointing at the rock
    for i in range(3): a=i*2.094+.5; p.cyl((c(a)*.62,0,s(a)*.62),(c(a)*.07,1.42,s(a)*.07),.028,.04,W2,6); p.cyl((c(a)*.62,-.05,s(a)*.62),(c(a)*.6,.1,s(a)*.6),.02,.034,IR,5)
    p.mt=3; p.cyl((0,1.4,0),(0,1.52,0),.13,.13,'8a6a34',10); p.cyl((0,1.52,0),(0,1.6,0),.05,.05,'8a6a34',8); p.cyl((0,1.69,.3),(0,1.69,-.34),.05,.062,'a07c3c',9); p.cyl((0,1.69,-.34),(0,1.69,-.39),.075,.075,'8a6a34',9); p.cyl((0,1.79,.14),(0,1.79,-.14),.022,.022,'a07c3c',6); p.mt=None
    p.box((.52,.3,.3),(.2,.012,.15),'d8cfb0',rot=(12,30,4)); p.cyl((.3,.03,.5),(.75,.03,.72),.03,.03,IR,5)
def job(n): p=P(7); Q[n](p); p.out(n); return n,len(p.V)//3
if __name__=='__main__':
    with Pool(4) as q: print(*[f'{a}:{b_}' for a,b_ in q.map(job,sys.argv[1:] or list(Q))])
