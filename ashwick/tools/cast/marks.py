"""python3 marks.py [name...]: landmarks, defences and odd things, from the kit where it has the piece and by hand where it has not."""
import sys, os, math, numpy as np; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import arms; from arms import Arm, ST,GO,LE,BO,RU,CL,RED,BLUE,FIRE,UP
WO,PL,UB,RT,BD,BN,BT,RK,PR=0,1,2,4,13,14,15,23,24; MOSS=(.75,.85,.6); GREY=(1,1,1); A={}
def d(f): A[f.__name__]=f; return f
def org(s,n,m,c,r,l,tint=(1,1,1),em=None,caps=(1,1),us=.55):
    """a grown thing: n rings of m points round c(t), r(t, angle) wide. tint may be a function of (t, angle)"""
    P=[];T=[]
    for i in range(n):
        t=i/(n-1); o=np.array(c(t),float)
        for j in range(m): a=j*2*math.pi/m; q=r(t,a); P.append(o+(np.array([math.sin(a)*q,0,math.cos(a)*q]) if np.isscalar(q) else np.array(q))); T.append(tint(t,a) if callable(tint) else tint)
    F=[(i*m+j,i*m+(j+1)%m,(i+1)*m+(j+1)%m,(i+1)*m+j) for i in range(n-1) for j in range(m)]
    if caps[0]: F.append(tuple(range(m))[::-1])
    if caps[1]: F.append(tuple((n-1)*m+j for j in range(m)))
    return s.raw(P,F,l,T,0.,True,us)
def wrap(a): return (a+math.pi)%(2*math.pi)-math.pi
def sm(a,b,x): t=min(1,max(0,(x-a)/(b-a))); return t*t*(3-2*t)
def candle(s,x,y,z,h=.16,r=.035): s.lathe([(r*1.4,0),(r,.02),(r*.95,h),(r*.5,h+.005)],BO,(x,y,z),UP,n=7,tint=(1.1,1.05,.95)); s.lathe([(.008,h),(.022,h+.035),(.0001,h+.11)],12,(x,y,z),UP,n=6,tint=(1.,.62,.25),em=1.)
def rocks(s,L): [s.add(f'Rock_Medium_{1+i%3}',x,y,z,ry,k,c) for i,(x,y,z,ry,k,c) in enumerate(L)]; return s
def steps(s,r,h,n=2,sq=False): [s.lathe([(r+.42*(n-i),i*h),(r+.42*(n-i),(i+1)*h-.03),(r+.42*(n-i)-.03,(i+1)*h)],RT,(0,0,0),UP,n=8 if not sq else 4,flat=True) for i in range(n)]; return s
@d
def shrine(s): # a bell in a broken lychgate; whoever cast it left the clapper long
    steps(s,1.7,.16,2); y=.32
    for x in(1,-1):
        for z in(1,-1): s.box((x*1.25,y+.35,z*1.05),(.24,.35,.24),RT,uv=(.5,.0,.3)); s.box((x*1.25,y+.73,z*1.05),(.28,.045,.28),RT); s.beam((x*1.25,y+.75,z*1.05),(x*1.12,3.05,z*.9),.105,WO,(.85,.75,.7)); s.beam((x*1.2,1.9,z*1.0),(x*.45,2.95,z*.9),.06,WO,(.8,.7,.65)); candle(s,x*1.62,.16,z*1.45,.12+.08*(x>z)); candle(s,x*1.75,.16,z*1.3,.08)
    [s.beam((-1.45,3.05,z*.9),(1.45,3.05,z*.9),.11,WO,(.85,.75,.7)) for z in(1,-1)]; s.beam((0,3.0,-1.25),(0,3.0,1.25),.10,WO,(.85,.75,.7)); s.add('Roof_Tower_RoundTiles',0,3.0,0,0,(.66,.42,.62),(.75,.72,.78),t=1500)
    s.lathe([(.0001,2.88),(.14,2.87),(.24,2.78),(.30,2.50),(.36,2.24),(.50,2.02),(.53,1.98),(.49,1.98),(.33,2.24),(.0001,2.6)],GO,(0,0,0),UP,n=18,tint=(.62,.72,.62)); [s.lathe([(r,yy-.02),(r+.022,yy),(r,yy+.02)],GO,(0,0,0),UP,n=18,tint=(.8,.8,.6)) for r,yy in((.305,2.46),(.40,2.16),(.265,2.70))]; s.tube([(0,2.6,0),(.03,2.2,.02),(.05,1.78,.03)],.018,RU); s.ball((.05,1.74,.03),.085,RU); s.tube([(.05,1.70,.03),(.10,1.3,.10),(.06,.95,.2),(.16,.72,.3)],.014,LE,tint=(1.4,1.3,1.2)); s.lathe([(.05,2.86),(.06,2.95),(.05,3.0)],RU,(0,0,0),UP)
    s.blade([(-.03,-.45),(-.10,.1),(-.05,.5),(.05,.5),(.08,.05),(.02,-.40)],.006,LE,.003,(1.6,.2,.2),(1.4,.2,.2),x=1.28); s.p[-1][0][:]+=[0,2.1,.9]; s.p[-2][0][:]+=[0,2.1,.9]; s.p[-3][0][:]+=[0,2.1,.9]; s.p[-4][0][:]+=[0,2.1,.9]
    rocks(s,[(-2.0,-.05,.9,30,.26,MOSS),(1.9,-.05,-1.3,100,.3,GREY)]); s.add('Prop_Vine1',1.0,3.0,1.22,0,tint=(.45,.55,.38)); s.add('Prop_Vine2',-1.32,2.6,1.15,0,tint=(.45,.55,.38))
@d
def statue(s): # a mourner with nothing under the hood
    s.box((0,.13,0),(.82,.13,.82),RT); s.box((0,.45,0),(.60,.22,.60),RT); s.box((0,.70,0),(.68,.05,.68),RT); S_=lambda t,a:(.88+.12*math.cos(a*2),)*3
    def body(t,a):
        w=.47-.21*sm(0,.55,t)+.09*sm(.55,.80,t)-.30*sm(.84,1.,t); f=.045*(1-sm(.55,.8,t))*math.sin(a*9+1.3*math.sin(t*4))+.012*math.sin(a*17); return (w+f)*(1.-.12*abs(math.cos(a)))
    org(s,18,40,lambda t:(0,.75+1.42*t,.05*math.sin(t*2.4)),body,PL,lambda t,a:tuple(np.array((.62,.66,.74))*(.72+.28*math.sin(a*9+1.3*math.sin(t*4)))))
    def hood(t,a):
        w=.235*math.sin(math.pi*min(1,(t*.80+.17)))**.6; f=max(0,math.cos(a))**6; dent=.17*f*sm(.05,.25,t)*(1-sm(.62,.86,t)); lip=.05*max(0,math.cos(a))**2*sm(.45,.8,t)*(1-sm(.9,1,t)); return w-dent+lip
    org(s,14,32,lambda t:(0,1.98+.52*t,.06+.06*math.sin(t*3)),hood,PL,lambda t,a:(.05,.05,.06) if abs(wrap(a))<.62 and .16<t<.70 else (.66,.70,.78))
    for x in(1,-1): s.tube([(x*.30,1.98,.03),(x*.37,1.72,.12),(x*.27,1.52,.30),(x*.05,1.60,.40)],[.12,.125,.115,.075],PL,n=10,tint=(.60,.64,.72)); s.tube([(x*.06,1.56,.40),(x*.02,1.76,.42),(x*.012,1.86,.40)],[.045,.034,.012],PL,n=6,tint=(.75,.78,.85)); s.tube([(x*.27,1.50,.28),(x*.30,1.2,.27),(x*.24,1.02,.26)],[.085,.10,.05],PL,n=8,tint=(.56,.6,.68))
    candle(s,.45,.75,.45,.14); candle(s,-.5,.75,.42,.07); candle(s,.33,.75,.54,.05); s.add('Prop_Vine1',-.25,1.75,.40,0,(.6,.55,1),(.45,.55,.38)); rocks(s,[(.9,-.05,.5,40,.16,MOSS)])
@d
def grave(s):
    o=[(math.sin(a)*.36,.80+math.cos(a)*.36) for a in np.linspace(-1.571,1.571,11)]; o=[(.37,-.1)]+[(x,y) for x,y in o[::-1]]+[(-.37,-.1)]; k=len(s.p); s.blade([(x,y) for x,y in o],.17,PL,.03,(.50,.52,.57),(.75,.77,.82),rim=.055)
    for q in s.p[k:]: q[0][:]=q[0][:,[1,2,0]]; q[1][:]=q[1][:,[1,2,0]]
    s.box((0,.82,.088),(.028,.20,.012),PL,tint=(.14,.14,.17),uv=(1,0,0)); s.box((0,.89,.088),(.12,.026,.012),PL,tint=(.14,.14,.17),uv=(1,0,0)); [s.box((.02*(i%2),.52-.09*i,.088),(.20-.04*(i%2),.012,.008),PL,tint=(.2,.2,.23),uv=(1,0,0)) for i in range(3)]; s.box((0,.03,0),(.45,.07,.16),PL,tint=(.5,.52,.57),uv=(.6,0,0))
    org(s,7,18,lambda t:(0,-.06+.24*math.sin(t*1.571),.85),lambda t,a:(math.sin(a)*.40*(1-t**2.4)*(1+.10*math.sin(a*5)),0,math.cos(a)*.76*(1-t**2.4)*(1+.06*math.sin(a*7))),RK,(.62,.46,.36)); candle(s,.24,.02,.26,.10); rocks(s,[(-.42,-.02,1.25,20,.07,GREY),(.42,-.02,.8,70,.06,GREY)]); s.add('Flower_3_Group' if 0 else 'Fern_1',-.40,0,.35,30,.26,(.5,.6,.42))
@d
def hollow(s): # it was a tree once. The door is on the inside of it
    r=np.random.default_rng(6); ph=r.uniform(0,6.28,6)
    def hw(t): y=t*6.4; return .62*math.sqrt(max(0,1-((y-1.15)/1.75)**2)) if y<2.9 else 0
    def tr(t,a):
        y=t*6.4; w=1.28-.42*sm(0,.55,t)+.16*sm(.75,1,t); fl=1.55*math.exp(-y/.62)*(.35+.65*max(0,math.sin(a*3.5+ph[0]))**1.2); ri=.10*math.sin(a*9+ph[1]+1.6*math.sin(t*5))+.055*math.sin(a*17+ph[2]+t*7); q=w+fl+ri*(1-.3*t)
        h=hw(t); x=abs(wrap(a)); lip=.20*math.exp(-((x-h-.12)/.13)**2) if h>0 else 0; q=q+lip
        if x<h: q=min(q,.35+.5*sm(.55,1.,x/max(h,1e-6)))
        return q
    def tc(t,a):
        h=hw(t); x=abs(wrap(a)); 
        if x<h*.80: return (.03,.02,.03)
        g=max(0,math.sin(a-2.2))*(1-t); return (1.25-.35*g,1.1-.05*g,1.0-.40*g)
    top=lambda t:(.28*math.sin(t*2.6),t*6.4-.1,-.22*math.sin(t*1.8)); org(s,34,72,top,tr,BD,tc,us=.36); e=np.array(top(1))
    for x,y,z,b in((2.0,1.7,.5,.5),(-1.7,2.1,.3,.45),(.4,2.5,-1.3,.4),(-.9,1.2,-1.5,.36),(1.2,2.2,-1.,.34)):
        m=np.array([x,y,z]); s.tube([e+m*[.10,-.18,.10],e+m*[.35,.12,.35],e+m*[.62,.5,.55],e+m*[.95,.85,1.0],e+m*[1.2,1.15,1.35]],[b,b*.8,b*.5,b*.28,.03],BD,n=9,tint=(1.2,1.05,.95)); q=e+m*[.62,.5,.55]; s.tube([q,q+m*[.5,.05,-.3]+[0,.3,.2],q+m*[.9,.25,-.6]+[0,.6,.3]],[b*.35,b*.2,.02],BD,n=6,tint=(1.2,1.05,.95)); q=e+m*[.95,.85,1.]; s.tube([q,q+m*[-.1,.3,.3],q+m*[-.3,.5,.5]],[b*.2,b*.1,.015],BD,n=5,tint=(1.2,1.05,.95))
    for i in range(7): a=[.9,1.6,2.4,3.3,4.2,5.0,5.5][i]; v=np.array([math.sin(a),0,math.cos(a)]); w=np.array([v[2],0,-v[0]])*r.uniform(-.5,.5); s.tube([v*1.5+[0,.55,0],v*2.1+w*.4+[0,.30,0],v*2.7+w+[0,.16,0],v*3.3+w*1.8+[0,-.08,0]],[.26,.20,.13,.05],BD,n=8,tint=(1.15,1.05,.9))
    t=np.linspace(0,1,34); s.tube([(math.sin(q*13.5)*.55*(1-q)*.72,1.45+math.cos(q*13.5)*.80*(1-q)*.8,.52+.30*q*0) for q in t],[.034,.022,.03,.018,.026],12,n=5,tint=(.72,.35,1.),em=1.)
    [s.lathe([(.022,0),(.03,.01),(.02,.16),(.0001,.20)],RU,(math.sin(a)*1.25,2.75+.12*math.sin(a*5),math.cos(a)*1.10),(math.sin(a),.2,math.cos(a)),n=5) for a in(-.55,-.38,-.2,.0,.2,.38,.55)]; [s.add('Mushroom_Laetiporus',math.sin(a)*1.22,y,math.cos(a)*1.2,math.degrees(a),.42,(1.,.85,.75),t=260) for a,y in((1.1,1.6),(1.25,2.3),(-1.15,1.9),(2.4,1.5))]; [candle(s,x,.0,z,h) for x,z,h in((-1.15,1.9,.14),(-1.35,1.75,.08),(1.2,1.95,.12))]; s.add('Fern_1',2.1,0,1.2,30,.45,(.5,.6,.42)); s.add('Fern_1',-2.2,0,.7,80,.4,(.5,.6,.42))
@d
def den(s): # something drags what it kills in here
    rocks(s,[(-1.25,-.25,.0,20,.72,(.95,.98,.9)),(1.3,-.25,-.1,195,.74,GREY),(.0,.95,-.35,95,.74,(.9,.98,.82)),(-.2,-.2,-1.1,140,.75,GREY),(1.75,-.1,.75,60,.28,MOSS),(-1.8,-.1,.7,10,.3,MOSS)]); org(s,8,20,lambda t:(0,-.05+1.2*t,.42-.35*t),lambda t,a:(math.sin(a)*.78*math.sqrt(1-t*t*.98),0,math.cos(a)*.22),BD,(.03,.025,.03)); [s.ball((x,.52,.62),.035,12,(1.,.75,.2),1.,n=6) for x in(-.11,.11)]
    [s.tube([(x,.03,z),(x+.32*math.cos(a),.05,z+.32*math.sin(a))],[.035,.026,.035],BO,n=6) for x,z,a in((-.5,1.0,.4),(.3,1.15,2.),(.75,.9,1.),(-.05,1.2,.1))]; s.ball((.45,.1,1.05),.11,BO); [s.tube([(-.75+.13*i,.02,.95+.05*i),(-.82+.13*i,.26,1.0+.04*i),(-.68+.13*i,.38,.92+.04*i)],[.02,.02,.008],BO,n=5) for i in range(4)]; s.add('Fern_1',1.4,.0,1.1,20,.4,(.45,.55,.38))
@d
def vault(s):
    s.box((0,.12,0),(1.55,.12,1.05),RT); s.box((0,.58,0),(1.32,.36,.84),RT); s.box((0,1.0,0),(1.46,.08,.96),RT); [s.box((x,.58,z),(.14,.38,.12),RT,tint=(1.1,1.1,1.1)) for x in(-1.25,1.25) for z in(.80,-.80)]; k=len(s.p); s.box((0,1.16,0),(1.36,.09,.86),PL,tint=(.52,.55,.62),uv=(.5,0,0)); s.box((0,1.27,.0),(.07,.04,.62),RU,uv=(1,0,0)); s.box((0,1.27,-.22),(.36,.04,.07),RU,uv=(1,0,0))
    for q in s.p[k:]: q[0][:]=q[0]@arms.RY(7).T+[.10,0,.05]
    [s.tube([(x,.25,.98),(x,1.05,1.03),(x,1.32,.9),(x,1.32,-.9),(x,1.0,-1.03),(x,.25,-.98)],.032,RU,n=5) for x in(-.75,.75)]; s.box((0,.66,.90),(.17,.21,.05),GO,uv=(1,0,0)); s.lathe([(.10,0),(.10,.03),(.0001,.035)],RU,(0,.70,.95),(0,0,1)); s.box((0,.64,.985),(.018,.06,.006),13,tint=(.02,.02,.02)); [s.box((x,.60,.87),(.09,.14,.02),12,tint=(1.,.75,.35),em=.5,uv=(1,0,0)) for x in(-.95,.95)]; candle(s,-1.15,1.1,.7,.12); candle(s,1.2,1.1,.65,.06); s.add('Prop_Vine1',-.9,1.15,.99,0,(.7,.5,1),(.45,.55,.38)); rocks(s,[(1.6,-.03,.9,40,.13,MOSS)])
@d
def wagon(s):
    s.add('Prop_Wagon',0,0,-.15,180,1.18,(1.05,1.,.95),t=1400); W=1.18*1.0
    for i in range(5): z=-1.05+.85*i; s.tube([(math.cos(a)*1.02,1.12+math.sin(a)*1.22,z) for a in np.linspace(0,math.pi,10)],.032,WO,n=5)
    n,m=9,15; P=[];T=[]
    for i in range(n):
        for j in range(m): a=math.pi*j/(m-1); z=-1.12+3.5*i/(n-1); sag=.05*math.sin(i*math.pi/2)**2*(1-abs(math.cos(a))); P.append((math.cos(a)*(1.06-sag),1.05+math.sin(a)*(1.27-sag*1.5)+.02*math.sin(i*3+j),z)); k=1-.35*abs(math.cos(a)); T.append((1.05*k,.92*k,.70*k))
    s.raw(P,[(i*m+j,i*m+j+1,(i+1)*m+j+1,(i+1)*m+j) for i in range(n-1) for j in range(m-1)],PL,T,0.,True); s.box((.0,1.35,.3),(.55,.30,.7),0,uv=(1,0,.3)); s.add('Bag',.35,1.15,-.85,20,.8,t=350); s.add('Barrel',-.40,1.05,-.8,0,.62,t=380); s.tube([(0,2.36,-1.1),(0,2.34,-1.7),(0,2.2,-2.0)],.025,RU); arms.lant(s,(0,2.0,-2.0),2.3); s.tube([(0,2.2,-2.0),(0,2.14,-2.0)],.01,RU); s.blade([(-.02,-.3),(-.13,0),(-.1,.35),(.1,.35),(.12,.02),(.03,-.28)],.006,LE,.003,(1.6,.2,.2),(1.3,.2,.2),x=1.10)
    for q in s.p[-4:]: q[0][:]+=[0,1.5,1.2]
def grow(s,L,l=BD,t=(1.2,1.05,.95)): [s.tube(p,r,l,n=9,tint=t,sq=.95) for p,r in L]; return s
@d
def log(s): org(s,14,16,lambda t:(-2.2+4.4*t,.20+.03*math.sin(t*9),.05*math.sin(t*5)),lambda t,a:(0,math.cos(a)*(.21+.03*math.sin(a*5+t*6)),math.sin(a)*(.21+.03*math.sin(a*5+t*6))),BN,lambda t,a:(.62,.95,.5) if math.cos(a)>.35+.3*math.sin(t*14) else (1.35,1.15,1.),us=.5); [s.lathe([(.19,0),(.12,-.02),(.0001,-.05)],BD,(x*2.2,.20,.05*math.sin(5 if x>0 else 0)),(x,0,0),n=16,tint=(1.6,1.2,.8)) for x in(1,-1)]; grow(s,[([(.8,.3,0),(.95,.62,.1),(1.05,.8,.05)],[.07,.05,.02]),([(-1.1,.3,.05),(-1.0,.5,.25)],[.06,.03])]); [s.add('Mushroom_Laetiporus',x,.24,.16,0,.22,(1.,.9,.8),t=160) for x in(-.4,-.1,1.5)]
@d
def stump(s): org(s,8,30,lambda t:(0,.56*t-.04,0),lambda t,a:.40+.34*math.exp(-t*4)*max(0,math.sin(a*3+1))+.025*math.sin(a*11),BN,lambda t,a:(1.3-.4*(math.sin(a)>.3)*(1-t),1.15,1.-.4*(math.sin(a)>.3)*(1-t)),us=.8,caps=(0,0)); s.lathe([(.41,.52),(.38,.535),(.30,.52),(.22,.535),(.10,.525),(.0001,.53)],WO,(0,0,0),UP,n=20,tint=(1.25,1.05,.8)); s.blade([(-.25,.45),(-.2,.75),(-.12,.6),(-.02,.72),(.06,.45)],.05,BD,.02,(1.3,1.1,.9),(1.7,1.4,1.),x=-.36); s.add('Mushroom_Common',.42,0,.38,0,.8,t=300); s.add('Mushroom_Laetiporus',.0,.18,.42,0,.24,t=160)
@d
def roots(s): grow(s,[([(-1.5,-.1,.2),(-1.1,.5,.15),(-.4,.95,.0),(.4,.85,-.1),(1.0,.35,.05),(1.5,-.1,.1)],[.10,.17,.2,.18,.13,.07]),([(-1.0,-.1,-.8),(-.7,.4,-.5),(-.2,.75,-.1),(.3,1.0,.2),(.8,.6,.6),(1.1,-.1,.9)],[.08,.13,.17,.15,.10,.05]),([(-.6,-.1,.95),(-.35,.45,.6),(.05,.8,.1),(.1,.6,-.4),(.2,-.1,-.95)],[.07,.11,.15,.12,.06]),([(.2,.95,0),(.35,1.15,.1),(.55,1.1,.3)],[.09,.05,.015])]); [s.add('Mushroom_Laetiporus',x,y,z,0,.2,t=160) for x,y,z in((-.35,.85,.18),(.45,.72,.12))]
@d
def bonfire(s): r=np.random.default_rng(2); [s.tube([(math.cos(a)*.56,.02,math.sin(a)*.56),(math.cos(a)*.10,.62+.05*math.sin(a*3),math.sin(a)*.10)],[.075,.05],BD,n=7,tint=(.7,.55,.5)) for a in np.arange(7)*.898]; [s.add('Rock_Medium_1',math.cos(a)*.60,-.03,math.sin(a)*.60,a*70,.085) for a in np.arange(9)*.698]; [s.ball((r.normal(0,.2),.05,r.normal(0,.2)),.07,12,(1.,.38,.08),.95,n=6) for _ in range(9)]
def stake(s,a,b,r=.075,t=(1.1,.95,.85)): a,b=np.array(a,float),np.array(b,float); q=a+(b-a)*.82; s.tube([a,q,b],[r,r*.95,.008],WO,n=7,tint=t); s.tube([q,b],[r*.96,.006],WO,n=7,tint=(1.8,1.6,1.2)); return s
@d
def d_barricade(s): [stake(s,(-2.+.5*i,0,.75),(-2.08+.5*i+.12*(i%2),1.75+.2*math.sin(i*2),-.95),.085) for i in range(9)]; s.beam((-2.2,.62,.42),(2.2,.66,.42),.075,WO); s.beam((-2.2,1.22,-.25),(2.2,1.16,-.25),.07,WO); [s.beam((x,0,-.8),(x,1.05,-.1),.075,WO,(.85,.75,.7)) for x in(-1.8,0,1.8)]; [s.tube([(x+.1*math.cos(a),.64+.1*math.sin(a),.42+.02*a) for a in np.linspace(0,12,20)],.014,LE,n=4,tint=(1.5,1.4,1.2)) for x in(-1.5,-.5,.5,1.5)]
@d
def d_pit(s): org(s,6,26,lambda t:(0,.32*math.sin(t*math.pi)-.02,0),lambda t,a:2.55-.95*t+.08*math.sin(a*7),RK,(.62,.46,.36),caps=(0,0),us=.4); s.lathe([(1.62,.03),(.0001,.025)],BD,(0,0,0),UP,n=26,tint=(.06,.05,.05)); r=np.random.default_rng(5); [stake(s,(x,-.1,z),(x*1.05+r.normal(0,.06),.75+.3*r.random(),z*1.05+r.normal(0,.06)),.06) for x,z in[(math.cos(a)*q,math.sin(a)*q) for q,n in((.35,3),(.85,6),(1.32,9)) for a in np.arange(n)*2*math.pi/n+q]]; s.ball((.55,.12,.5),.12,BO)
@d
def d_salt(s): org(s,18,8,lambda t:(-2.4+4.8*t,0,.06*math.sin(t*9)),lambda t,a:(0,max(-.02,math.cos(a)*(.13+.03*math.sin(t*25))),math.sin(a)*(.26+.04*math.sin(t*17))),1,(1.9,1.9,2.05)); s.add('Bag',-1.6,0,.1,20,1.1,(1.1,1.1,1.1),t=500); s.add('Bag',1.7,0,-.05,80,.9,(1.1,1.1,1.1),t=400); [candle(s,x,.08,.0,.13) for x in(-.7,.1,.9)]
@d
def d_trench(s): [org(s,14,8,lambda t:(-2.5+5*t,-.02,z+.05*math.sin(t*11)),lambda t,a:(0,max(0,math.cos(a)*(.34+.05*math.sin(t*19))),math.sin(a)*(.34+.05*math.sin(t*13))),RK,(.62,.46,.36)) for z in(.72,-.72)]; s.box((0,.012,0),(2.5,.012,.55),BD,tint=(.10,.07,.06)); [s.lathe([(.05,-.02),(.09,.06),(.0001,.26+.08*math.sin(i*3))],12,(-2.2+.49*i,.02,.12*math.sin(i*2.2)),UP,n=5,tint=(1.,.45,.1),em=.9) for i in range(10)]; [stake(s,(x,.1,.9),(x+.05,.75,1.25),.05) for x in(-2,-1,0,1,2)]
@d
def d_ballista(s): [s.beam((0,.55,0),(math.cos(a)*.95,0,math.sin(a)*.95),.075,WO) for a in(.5,2.64,4.71)]; s.lathe([(.16,.5),(.16,.72),(.12,.74)],RU,(0,0,0),UP); s.beam((0,.88,-1.1),(0,1.05,1.3),.10,WO,(1.15,.95,.85)); s.beam((0,1.02,-1.0),(0,1.17,1.3),.028,GO); [s.box((x,1.12,.85),(.10,.27,.13),RU,uv=(1,0,0)) for x in(-.26,.26)]; [s.tube([(x*.28,1.15,.86),(x*.75,1.17,.78),(x*1.3,1.2,.38)],[.07,.055,.03],WO,n=8) for x in(1,-1)]; [s.tube([(x*1.29,1.2,.38),(0,1.09,-.55)],.013,BO,n=4) for x in(1,-1)]; stake(s,(0,1.13,-.6),(0,1.30,1.5),.028); s.lathe([(.055,0),(.0001,.26)],ST,(0,1.29,1.42),(0,.08,1),n=4,flat=True); s.lathe([(.10,-.2),(.10,.2)],WO,(0,.92,-.9),(1,0,0),n=10); [s.beam((x*.22,.92-.22,-.9),(x*.22,.92+.22,-.9),.02,WO) for x in(1,-1)]
def turn(s,k,f): 
    for q in s.p[k:]: q[0][:]=f(q[0]); q[1][:]=f(q[1])-f(np.zeros((1,3)))
    return s
@d
def f_altar(s): s.box((0,.06,0),(.74,.06,.44),RT); s.box((0,.48,0),(.55,.36,.30),RT); s.box((0,.88,0),(.68,.05,.40),RT); k=len(s.p); s.blade([(-.24,-.42),(-.24,.0),(.24,.0),(.24,-.42),(.12,-.36),(0,-.46),(-.12,-.36)],.01,LE,.006,(1.6,.2,.2),(2.6,2.2,.8)); turn(s,k,lambda P:P[:,[1,2,0]]+[0,.94,.415]); s.box((0,.94,.1),(.25,.012,.31),LE,tint=(1.6,.2,.2),uv=(1,0,0)); s.box((0,1.28,-.12),(.03,.32,.025),GO,uv=(1,0,0)); s.box((0,1.40,-.12),(.17,.03,.025),GO,uv=(1,0,0)); s.lathe([(.12,.93),(.10,.97),(.03,.99)],GO,(0,0,-.12),UP); s.add('BookStand' if 0 else 'Book_7',0,.96,.14,90,1.1,t=300); [candle(s,x,.93,z,h) for x,z,h in((-.5,.1,.22),(.5,.05,.18),(-.42,-.2,.12),(.44,-.22,.26))]
@d
def f_harp(s): s.tube([(-.32,.08,0),(-.36,.6,0),(-.30,1.2,0),(-.34,1.55,0),(-.24,1.68,0)],[.05,.045,.04,.045,.03],GO); s.tube([(-.30,1.60,0),(-.05,1.42,0),(.16,1.42,0),(.32,1.22,0)],[.045,.05,.05,.045],WO,tint=(1.4,1.,.7)); s.tube([(.32,1.24,0),(.14,.7,0),(-.10,.14,0)],[.05,.09,.13],WO,tint=(1.4,1.,.7)); s.box((-.18,.05,0),(.30,.05,.17),WO,tint=(1.2,.9,.7)); [s.tube([(-.26+.065*i,1.56-.03*i-.02*(i>2),0),(-.13+.052*i,.26+.115*i,0)],.004,BO,n=3) for i in range(9)]; s.ball((-.24,1.72,0),.05,GO)
@d
def f_plaque(s): k=len(s.p); s.blade([(0,-.58),(-.34,-.36),(-.46,.05),(-.42,.48),(-.2,.44),(0,.56),(.2,.44),(.42,.48),(.46,.05),(.34,-.36)],.06,WO,.05,(1.1,.9,.8),(1.6,1.2,.9)); turn(s,k,lambda P:P[:,[1,2,0]]); s.lathe([(.0001,.05),(.16,.05),(.20,.035),(.22,.0)],GO,(0,.05,0),(0,0,1),n=16)
@d
def shroud(s): org(s,16,14,lambda t:(0,.12+.06*math.sin(t*3.1),-.85+1.8*t),lambda t,a:(-math.sin(a)*(.09+.11*math.sin(min(1,t*1.15)*3.0)**.7+.012*math.sin(a*3+t*30)),math.cos(a)*(.08+.10*math.sin(min(1,t*1.1)*3.0)**.7),0),PL,lambda t,a:(1.0,.9,.72) if math.sin(t*40+math.sin(a)*2)>-.3 else (.55,.47,.36),us=1.2); [s.tube([(math.cos(a)*.21,.15+math.sin(a)*.19,-.4+.4*i) for a in np.linspace(0,6.28,12)],.012,LE,n=4,tint=(1.,.9,.8)) for i in range(4)]
@d
def fish(s):
    for i in range(3): a=i*2.1; o=np.array([math.sin(a)*.62,.14+.05*i,math.cos(a)*.62]); v=np.array([math.cos(a),.1,-math.sin(a)]); s.tube([o-v*.42,o-v*.25,o,o+v*.25,o+v*.42],[.02,.075,.13,.10,.03],ST,n=9,tint=(.65,.85,.95),sq=.55); s.blade([(-.12,-.1),(0,.05),(.12,-.1)],.012,ST,.01,(.6,.75,.85),x=0); k=len(s.p)-4; turn(s,k,lambda P:P[:,[0,1,2]]@np.array([np.cross(v,UP),[0,1,0],v])+(o-v*.44)); s.ball(o+v*.33+[0,.03,0],.022,13,(.05,.05,.05),n=6)
    s.lathe([(1.25,.0),(1.05,.025),(.0001,.03)],CL,(0,0,0),UP,n=24,tint=(.10,.16,.18))
@d
def g_fist(s): s.box((0,0,.02),(.06,.05,.07),ST,uv=(2,0,0)); s.box((0,.03,.09),(.065,.03,.03),ST,uv=(2,0,0)); [s.lathe([(.012,0),(.0001,.06)],ST,(-.045+.03*i,.035,.11),(0,0,1),n=5,flat=True) for i in range(4)]; s.lathe([(.062,-.10),(.07,-.04)],LE,(0,0,0),(0,0,1),n=10); s.lathe([(.071,-.05),(.076,-.04),(.071,-.03)],GO,(0,0,0),(0,0,1),n=10)
@d
def g_greave(s): s.lathe([(.062,-.17),(.075,.0),(.085,.13)],ST,(0,0,0),UP,n=12); [s.lathe([(r,y-.012),(r+.01,y),(r,y+.012)],GO,(0,0,0),UP,n=12) for r,y in((.063,-.16),(.085,.12))]; s.lathe([(.05,0),(.04,.03),(.0001,.05)],GO,(0,.13,.07),(0,.1,1),n=8); [s.lathe([(.01,0),(.0001,.07)],ST,(0,.02-.06*i,.078),(0,.5,1),n=4,flat=True) for i in range(3)]
@d
def g_pelt(s):
    r=np.random.default_rng(3); org(s,8,20,lambda t:(0,.12-.5*t,-.10-.05*math.sin(t*3)),lambda t,a:(math.sin(a)*(.24+.12*math.sin(t*2.6)),0,math.cos(a)*(.12+.04*t)),LE,(.75,.8,.9))
    for i in range(130): t=r.random(); a=r.uniform(0,6.28); w=(.24+.12*math.sin(t*2.6)); p=np.array([math.sin(a)*w,.14-.5*t,-.10+math.cos(a)*(.12+.04*t)]); s.tube([p,p+[math.sin(a)*.05,-.05,math.cos(a)*.045],p+[math.sin(a)*.05,-.13,math.cos(a)*.05]],[.022,.016,.002],BD,n=4,tint=(1.1,1.1,1.2) if i%3 else (.6,.6,.65))
    s.tube([(-.12,.16,.02),(0,.2,.10),(.12,.16,.02)],[.05,.06,.05],LE,tint=(.75,.8,.9)); s.gem((0,.17,.17),.03,(1.,.6,.15))
def make(n): s=Arm(); A[n](s); s.write(n,ground=n[:2]!='g_' and n!='f_plaque',dist=.25 if n[:2]=='g_' else 1.0)
if __name__=='__main__': [make(n) for n in sys.argv[1:] or A]
