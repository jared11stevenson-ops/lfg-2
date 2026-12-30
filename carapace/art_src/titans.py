"""The four titans. Sculpted at gladiator scale so every tool constant holds, then scaled up in the engine.
usage: python titans.py <name> [size]      Six legs each: fem1..3, tib1..3, tar1..3, mirrored left to right."""
import sys, time, os, numpy as np
from sculpt import *
from bugs import limb, spikes, eyes, antenna, maw, foot, fuzz, P
TI = {}
def titan(f): TI[f.__name__] = f; return f
SIDED = {'fem1','fem2','fem3','tib1','tib2','tib3','tar1','tar2','tar3','jaw','arm','sci','whp1','whp2','whp3','wing'}
PAR = dict(body=None, abd='body', torso='body', head='body', jaw='head', arm='body', sci='arm', whp1='body', whp2='whp1', whp3='whp2', wing='body',
           **{f'fem{i}':'body' for i in (1,2,3)}, **{f'tib{i}':f'fem{i}' for i in (1,2,3)}, **{f'tar{i}':f'tib{i}' for i in (1,2,3)})
TRI = dict(body=5200, abd=5200, torso=3200, head=4200, jaw=1500, arm=1300, sci=1700, whp1=350, whp2=400, whp3=420, wing=1200, fem1=1100, fem2=900, fem3=1000, tib1=1100, tib2=900, tib3=1000, tar1=700, tar2=600, tar3=650)

def legs(J, X, hips, knees, ankles, toes, r=(.12,.10,.075), spk=3, spl=.10, m=A, hoof=False):
    """three pairs. The knee is a swollen lit joint: that is where a titan can be broken."""
    for i,(h,k,a,t) in enumerate(zip(hips,knees,ankles,toes)):
        n = i+1; h,k,a,t = V(*h),V(*k),V(*a),V(*t); J[f'fem{n}L']=tuple(h); J[f'tib{n}L']=tuple(k); J[f'tar{n}L']=tuple(a)
        up = V(0,0,1)
        X[f'fem{n}'] = limb(h,k,r[0],r[1],1.35,n=3,spk=spk,out=up,spl=spl,m=m)
        s = limb(k,a,r[1],r[2],1.30,n=3,spk=spk,out=(k-h)*V(1,1,0)+V(0,0,.25),spl=spl*.9,m=m)
        s.ell(k,(r[1]*1.17,)*3,.2*B+.8*D,k=.012); d=(a-k)/np.linalg.norm(a-k)
        for q in np.linspace(0,2*np.pi,6,endpoint=False):    # a cage of horn round the lit joint
            e1=np.cross(d,up); e1/=np.linalg.norm(e1); e2=np.cross(d,e1); o=e1*np.cos(q)+e2*np.sin(q); s.tube([k-d*r[1]*1.25+o*r[1]*.7,k+o*r[1]*1.30,k+d*r[1]*1.4+o*r[1]*.75],[.014,.032,.012],C,k=.010,n=8)
        X[f'tib{n}'] = s
        s = Sculpt(); s.ell(a,(r[2]*.95,)*3,B); s.tube([a,(a+t)/2+(t-a)[[0,1,2]]*V(.08,.08,0),t+V(0,0,.05)],[r[2]*1.0,r[2]*1.05,r[2]*.85],m,k=.012,rf=rings(4,.22),n=12)
        o=(t-h)*V(1,1,0); o/=np.linalg.norm(o); sd=V(-o[1],o[0],0)
        for q,l in ((-.75,.8),(0,1.),(.75,.8)):
            v=o*np.cos(q)+sd*np.sin(q); s.tube([t+V(0,0,.05),t+v*r[2]*1.6*l+V(0,0,.055),t+v*r[2]*3.4*l+V(0,0,-.02)],[r[2]*.55,r[2]*.5,.005],C,k=.012,n=9)
        X[f'tar{n}'] = s

def bark(n=9, amp=.055):
    def fx(u):
        th=np.arctan2(u[:,0],u[:,2]+.2); w=th*n+1.6*np.sin(u[:,1]*4+th*2)+.8*np.sin(u[:,1]*11)
        return amp*np.abs(np.sin(w))**.55+amp*.45*np.abs(np.sin(u[:,1]*13+3*np.sin(th*4)))**2
    return fx

def shelf(s, p, o, r, m=C, glow=True):
    """a bracket fungus standing out of the bark"""
    p=V(*p); o=V(*o)/np.linalg.norm(V(*o)); s.ell(p+o*r*.45,(r,r,r*.24),m,k=.02); s.ell(p+o*r*.5+V(0,0,r*.16),(r*.8,r*.8,r*.15),A,k=.012)
    if glow: s.ell(p+o*r*.55-V(0,0,r*.17),(r*.72,r*.72,r*.07),D,k=.008)

@titan
def grumhold():
    J=dict(body=(0,.05,.92), abd=(0,.30,.98), head=(0,-.70,.96), jawL=(.05,-1.50,.60)); X={}
    s=Sculpt(); s.ell((0,.0,.86),(.44,.62,.30),B,k=.04)                                        # belly
    s.ell((0,-.42,1.00),(.46,.40,.36),A,k=.03,fx=bark(7,.05)); s.torus((0,-.70,.98),.26,.055,(0,1,-.05),C,k=.03)
    for x,z,l in ((.0,1.36,.20),(.24,1.27,.16),(.42,1.05,.15)): spikes(s,[V(x,-.52,z)],[l],.045,[V(x*1.2,-.55,1.)],C,mirror=x>0)
    for i in range(5): s.shell((0,-.45+.24*i,.80),(.40,.20,.24),.016,[((0,0,.72),(0,-.1,1))],A,k=.008)
    X['body']=s
    s=Sculpt(); s.ell((0,.46,1.04),(.66,.82,.50),A,k=.03,fx=bark(11,.075)); s.box((0,.62,1.60),(.010,.55,.35),B,k=.02,op='s')   # split shell of bark
    s.tube([(0,-.12,1.45),(0,.3,1.56),(0,.8,1.50),(0,1.2,1.15)],[.03,.045,.04,.02],C,k=.02,n=14)
    # the stump it grew under
    c=V(.02,.42,1.52); th=lambda p:np.arctan2(p[:,0]-c[0],p[:,1]-c[1])
    def trunk(p):
        a=th(p); r=np.hypot(p[:,0]-c[0],p[:,1]-c[1]); R=.27+.02*np.abs(np.sin(a*7))+.10*np.clip((c[2]+.05-p[:,2])/.3,0,1)**2; top=c[2]+.40+.10*np.sin(a*3+1)+.07*np.sin(a*8); return np.maximum(np.maximum(r-R,p[:,2]-top),c[2]-.35-p[:,2])*.75
    s.custom(trunk,c+V(-.45,-.45,-.35),c+V(.45,.45,.60),A,k=.05)
    def hollow(p): return np.maximum(np.hypot(p[:,0]-c[0],p[:,1]-c[1])-.185,c[2]+.02-p[:,2])
    s.custom(hollow,c+V(-.2,-.2,.02),c+V(.2,.2,.8),D,k=.02,op='s')
    for a,l in ((.4,.55),(1.35,.6),(2.3,.62),(3.3,.55),(4.2,.6),(5.3,.62)):
        o=V(np.sin(a),np.cos(a),0); q=lambda f:V(c[0]+o[0]*f,c[1]+o[1]*f,0); z=lambda f:1.04+.50*np.sqrt(max(0,1-((c[0]+o[0]*f)/.66)**2-((c[1]+o[1]*f-.46)/.82)**2)); s.tube([c+o*.22+V(0,0,-.02)]+[q(f)+V(0,0,z(f)+.015) for f in (.36,l*.8,l)]+[q(l*1.12)+V(0,0,z(l*1.05)-.06)],[.075,.062,.045,.032,.012],C,k=.025,n=16)
    for p,o,r in (((.50,.10,1.30),(1,-.2,.2),.13),((.60,.38,1.14),(1,0,.1),.17),((.52,.80,1.18),(1,.5,.1),.14),((-.56,.25,1.22),(-1,-.1,.1),.16),((-.58,.62,1.10),(-1,.2,0),.13),((-.40,.95,1.20),(-.7,1,.1),.12),((.20,.16,1.90),(.6,-1,0),.09),((-.24,.50,1.78),(-1,.2,0),.10)): shelf(s,p,o,r)
    X['abd']=s
    s=Sculpt(); s.ell((0,-.80,.98),(.25,.24,.23),A,k=.03,fx=bark(5,.05)); s.ell((0,-.68,.96),(.18,.12,.18),B,k=.03)
    s.tube([(0,-.86,1.00),(0,-1.14,1.10),(0,-1.40,.98),(0,-1.52,.68)],[.17,.135,.125,.13],A,k=.03,rf=rings(7,.16,2),n=26)
    s.ell((0,-1.53,.62),(.17,.16,.15),C,k=.03,fx=lambda u:.10*np.abs(np.sin(u[:,0]*7)*np.cos(u[:,2]*7)));                       # the ram
    for q in np.linspace(-1.2,1.2,5): spikes(s,[V(np.sin(q)*.13,-1.54-np.cos(q)*.10,.58)],[.11],.035,[V(np.sin(q),-np.cos(q)*.9,-.35)],C)
    s.tube([(0,-.70,1.22),(0,-.98,1.26),(0,-1.26,1.20)],[.05,.045,.015],C,k=.02,n=12)
    eyes(s,(.215,-.90,1.04),(.05,.055,.055)); eyes(s,(.19,-.99,1.10),(.028,.03,.03),brow=False)
    s.tube([(.11,-1.16,1.09),(.36,-1.22,1.30),(.52,-1.46,1.24),(.60,-1.66,1.10)],[.026,.022,.020,.055],C,k=.012,mirror=True,n=16)
    X['head']=s
    s=Sculpt(); s.tube([(.05,-1.50,.60),(.13,-1.62,.50),(.03,-1.74,.42)],[.045,.045,.006],C,k=.012,n=9); X['jaw']=s
    legs(J,X,[(.36,-.36,.80),(.42,.12,.78),(.38,.58,.82)],[(.88,-.66,1.10),(1.00,.16,1.14),(.90,.98,1.08)],[(1.06,-.92,.46),(1.26,.18,.46),(1.08,1.32,.46)],[(1.14,-1.05,.0),(1.38,.18,.0),(1.16,1.48,.0)],r=(.135,.115,.095),spk=3,spl=.09)
    return J,X,dict(c1='3a2c1c',c2='5d4a2c',ed='a89a5a',fl='2c2016',hn='6a5638',gl='ffb23c',gr='1c2410',metal=.05,rough=.62,pit=.7,wear=.55,scale=1.5,bump=.8)

@titan
def ossivor():
    J=dict(body=(0,.0,.62), abd=(0,.22,.64), head=(0,-.50,.60), jawL=(.20,-.78,.58)); X={}
    s=Sculpt(); s.ell((0,-.05,.60),(.36,.34,.22),B,k=.04); s.ell((0,-.30,.60),(.22,.24,.16),A,k=.03,fx=lambda u:.05*np.abs(np.sin(u[:,1]*12)))
    s.shell((0,.0,.62),(.46,.36,.27),.022,[((0,0,.62),(0,0,-1))],A,k=.012,fx=lambda u:.06*np.abs(np.sin(u[:,0]*9)))
    for y,l in ((-.18,.20),(.02,.26),(.20,.22)): spikes(s,[V(.0,y,.88)],[l],.04,[V(0,.25,1)],C); spikes(s,[V(.28,y,.80)],[l*.8],.035,[V(.7,.25,.8)],C,mirror=True)
    X['body']=s
    seg=lambda u:.075*np.abs(((u[:,1]*3.4)%1)-.5)*2
    s=Sculpt(); s.ell((0,.80,.68),(.66,.78,.44),A,k=.03,fx=lambda u:seg(u)+.03*np.abs(np.sin(u[:,0]*11)))
    for i,y in enumerate((.32,.56,.80,1.04,1.26)):            # rib bones it wears, and bristle tufts between
        w=.62*np.sqrt(max(.05,1-((y-.8)/.80)**2)); h=.40*np.sqrt(max(.05,1-((y-.8)/.82)**2))
        s.tube([(0,y,.70+h),(w*.62,y+.02,.70+h*.93),(w*1.10,y+.05,.70+h*.25),(w*1.02,y+.06,.52)],[.040,.046,.038,.012],C,k=.014,mirror=True,n=14); s.ell((0,y,.72+h),(.06,.055,.055),C,k=.02)
        spikes(s,[V(0,y,.74+h)],[.17],.03,[V(0,.5,1)],C)
        for z,q in ((.55,.2),(.80,.6)): s.tube([(w*.98,y+.12,z),(w*1.22,y+.17,z+.02),(w*1.42,y+.26,z-.02)],[.030,.020,.003],B,k=.012,mirror=True,n=7)
        s.ell((w*.93,y+.11,.70),(.045,.05,.05),D,k=.006,mirror=True)
    s.tube([(0,1.46,.62),(0,1.66,.56),(0,1.84,.66)],[.12,.07,.006],C,k=.03,n=9); X['abd']=s
    s=Sculpt(); s.ell((0,-.66,.60),(.36,.26,.17),A,k=.03,fx=lambda u:.06*np.abs(np.sin(u[:,0]*8))+.05*(u[:,2]>.2)); s.ell((0,-.50,.60),(.16,.12,.12),B,k=.03)
    s.shell((0,-.62,.66),(.37,.28,.17),.020,[((0,0,.68),(0,0,-1))],A,k=.01)
    for x,y in ((.10,-.80),(.20,-.76),(.29,-.68)): spikes(s,[V(x,y+.06,.78)],[.13],.03,[V(x,-.4,1)],C,mirror=True)
    for x,y,z,r in ((.27,-.80,.70,.050),(.33,-.72,.67,.040),(.20,-.86,.68,.034),(.33,-.80,.60,.030)): s.ell((x,y,z),(r,)*3,D,k=.004,mirror=True)
    s.ell((0,-.88,.55),(.16,.07,.07),B,k=.02); maw(s,(0,-.90,.54),.06,.09,2); X['head']=s
    s=Sculpt(); s.ell((.20,-.78,.58),(.10,.10,.09),B,k=.02); s.tube([(.20,-.78,.58),(.46,-1.02,.60),(.56,-1.36,.62),(.38,-1.72,.62),(.06,-1.92,.60)],[.105,.115,.090,.060,.006],C,k=.02,rf=rings(9,.10,2),n=28)
    for p,o,l in (((.44,-1.16,.60),(-.9,-.45,0),.20),((.47,-1.42,.61),(-1,-.35,0),.24),((.36,-1.66,.61),(-.9,-.5,0),.15)): spikes(s,[V(*p)],[l],.05,[V(*o)],C)
    for p in ((.60,-1.18,.64),(.62,-1.38,.65),(.50,-1.62,.65)): spikes(s,[V(*p)],[.10],.03,[V(1,-.2,.5)],C)
    X['jaw']=s
    legs(J,X,[(.26,-.22,.56),(.36,.05,.56),(.38,.34,.58)],[(.76,-.62,.98),(.98,.04,1.02),(.96,.72,1.00)],[(1.12,-.92,.42),(1.42,.04,.42),(1.30,1.06,.42)],[(1.24,-1.06,.0),(1.58,.04,.0),(1.40,1.24,.0)],r=(.105,.092,.075),spk=4,spl=.12)
    return J,X,dict(c1='6e5638',c2='a08256',ed='e8d6ac',fl='4a3424',hn='d8c8a0',gl='ff6a2a',gr='3a2614',metal=.05,rough=.58,pit=.6,wear=.6,scale=1.5,bump=.7)

@titan
def noctivane():
    J=dict(body=(0,.0,.90), abd=(0,.36,.92), head=(0,-.36,.92), jawL=(.07,-.58,.84), armL=(.30,-.34,.90), sciL=(.80,-.78,1.16), whp1L=(.40,-.16,.98), whp2L=(.96,-.72,1.62), whp3L=(1.22,-1.62,1.30)); X={}
    s=Sculpt(); s.ell((0,.0,.88),(.44,.38,.15),B,k=.04); s.shell((0,.0,.90),(.56,.45,.21),.024,[((0,0,.88),(0,0,-1))],A,k=.012,fx=lambda u:.07*np.abs(np.sin(np.arctan2(u[:,0],-u[:,1])*4.5))+.03*np.abs(np.sin(np.hypot(u[:,0],u[:,1])*14)))
    for a in np.linspace(-2.4,2.4,11): spikes(s,[V(np.sin(a)*.53,-np.cos(a)*.42,.92)],[.12],.03,[V(np.sin(a),-np.cos(a),.35)],C)
    s.ell((0,.0,1.10),(.075,.10,.06),D,k=.01); s.torus((0,.0,1.08),.115,.022,(0,0,1),C,k=.012); X['body']=s
    s=Sculpt(); s.ell((0,.36,.90),(.14,.10,.10),B,k=.03)
    for i in range(7):                                        # lit plates, like a string of lanterns
        y=.46+.115*i; w=[.27,.35,.39,.39,.34,.26,.16][i]; s.ell((0,y,.92+.01*i),(w,.085,.17*w/.39+.03),A,k=.010,fx=lambda u:.06*np.abs(np.sin(u[:,0]*8)))
        s.ell((w*.55,y+.005,1.02+.01*i-.02*(w<.3)),(.055,.036,.045),D,k=.006,mirror=True); spikes(s,[V(w*.92,y,.94)],[.11],.025,[V(1,.4,.1)],C,mirror=True)
    s.ell((0,.80,.80),(.26,.38,.10),D,k=.03); s.tube([(0,1.20,.96),(0,1.36,1.02),(0,1.50,1.16)],[.06,.035,.004],C,k=.02,n=8); X['abd']=s
    s=Sculpt(); s.ell((0,-.44,.90),(.22,.15,.12),A,k=.03); s.ell((0,-.36,.90),(.18,.12,.10),B,k=.03)
    for x,y,z,r in ((.05,-.57,.98,.034),(.13,-.54,.97,.026),(.19,-.49,.95,.022),(.04,-.55,1.03,.020)): s.ell((x,y,z),(r,)*3,D,k=.004,mirror=True)
    s.tube([(0,-.36,1.02),(0,-.50,1.06),(0,-.60,1.14)],[.05,.04,.005],C,k=.02,n=8); maw(s,(0,-.55,.84),.07,.12,2); X['head']=s
    s=Sculpt(); s.tube([(.07,-.58,.84),(.13,-.70,.80),(.05,-.80,.70)],[.05,.045,.005],C,k=.012,n=9); X['jaw']=s
    a,b=V(*J['armL']),V(*J['sciL']); s=limb(a,b,.105,.090,1.35,n=2,spk=4,out=V(-.4,-1,.6),spl=.16); X['arm']=s
    c=V(.34,-1.36,.92); s=limb(b,c,.095,.070,1.30,n=2,spk=0,out=V(-1,-.2,0)); d=(c-b)/np.linalg.norm(c-b)          # a basket of spears
    for t,l in ((.18,.24),(.38,.34),(.58,.38),(.78,.30),(.95,.24)): spikes(s,[b+d*np.linalg.norm(c-b)*t+V(-.05,0,-.02)],[l],.032,[V(-1,-.45,-.25)],C)
    s.tube([c,c+V(-.12,-.16,-.04),c+V(-.30,-.22,-.12)],[.065,.045,.005],C,k=.02,n=9); s.ell(b,(.105,)*3,A,k=.012); X['sci']=s
    w=[V(*J['whp1L']),V(*J['whp2L']),V(*J['whp3L']),V(1.05,-2.55,.72)]; rr=(.058,.040,.030,.008)
    for i in range(3):
        s=Sculpt(); q=(w[i]+w[i+1])/2+V(.10,.02,.10-.03*i); s.ell(w[i],(rr[i]*1.35,)*3,C,k=.01); s.tube([w[i],q,w[i+1]],[rr[i],(rr[i]+rr[i+1])/2,rr[i+1]],A if i==0 else C,k=.01,rf=rings(9,.20,2),n=20)
        if i==2: [s.ell(w[2]+(w[3]-w[2])*t+V(.10,.02,.05)*(4*t*(1-t)),(.030,)*3,D,k=.006) for t in (.25,.5,.75)]
        X[f'whp{i+1}']=s
    legs(J,X,[(.42,-.02,.88),(.42,.14,.88),(.36,.26,.88)],[(1.10,-.36,1.52),(1.22,.28,1.56),(1.02,.86,1.50)],[(1.50,-.62,.52),(1.72,.38,.52),(1.42,1.26,.52)],[(1.60,-.70,.0),(1.84,.42,.0),(1.52,1.38,.0)],r=(.085,.080,.058),spk=3,spl=.10)
    return J,X,dict(c1='10131f',c2='28344e',ed='7fa6c8',fl='1c1c30',hn='39496a',gl='48f0ff',gr='05070c',metal=.30,rough=.34,pit=.35,wear=.45,scale=1.5,bump=.6)

@titan
def imperatrix():
    J=dict(body=(0,.05,1.00), abd=(0,.34,1.00), torso=(0,-.12,1.12), head=(0,-.42,1.86), jawL=(.07,-.62,1.76), armL=(.30,-.34,1.62), sciL=(.78,-.62,1.92), wingL=(.14,-.04,1.72)); X={}
    s=Sculpt(); s.ell((0,.08,.98),(.32,.36,.24),B,k=.04); s.shell((0,.06,1.02),(.40,.42,.29),.022,[((0,0,.98),(0,0,-1))],A,k=.012,fx=lambda u:.06*np.abs(np.sin(u[:,0]*8)))
    for a in (.5,1.1,1.8,2.5): o=V(np.sin(a),-np.cos(a),0); s.tube([V(0,.06,.98)+o*V(.36,.38,0),V(0,.06,.86)+o*V(.45,.46,0),V(0,.06,.70)+o*V(.44,.46,0)],[.06,.075,.012],A,k=.01,flat=(o,3.2),mirror=True,n=9)
    X['body']=s
    s=Sculpt(); c=[(0,.30,1.0),(0,.62,1.06),(0,1.05,.98),(0,1.48,.80),(0,1.80,.62)]; s.tube(c,[.17,.50,.58,.44,.10],.62*B+.38*D,k=.03,n=30,rf=lambda t:1+.035*np.sin(t*60))     # swollen, lit from within
    for i,(y,z,r) in enumerate(((.46,1.05,.40),(.70,1.06,.54),(.96,1.02,.60),(1.22,.93,.57),(1.46,.82,.47),(1.66,.71,.32))):
        s.shell((0,y,z),(r*1.02,.15,r*1.02),.024,[((0,0,z+.02),(0,0,-1)),((0,y+.10,0),(0,1,0)),((0,y-.10,0),(0,-1,0))],A,k=.008,fx=lambda u:.05*np.abs(np.sin(np.arctan2(u[:,0],u[:,2])*6)))
        s.tube([(0,y,z+r*1.02),(0,y+.06,z+r*1.02+.10),(0,y+.16,z+r*1.02+.16)],[.045,.03,.004],C,k=.02,n=8)
        s.shell((0,y,z),(r*1.03,.11,r*1.03),.018,[((0,0,z-r*.45),(0,0,1)),((0,y+.07,0),(0,1,0)),((0,y-.07,0),(0,-1,0))],C,k=.008)
    for y,z,r0 in ((.60,.72,.10),(.82,.62,.13),(1.08,.56,.14),(1.34,.52,.11)):    # what she carries, seen through the skin
        for q in (0,.9,1.8): s.paint(lambda p,c=V(.50*np.sin(q),y+.03*q,1.0-.48*np.cos(q)-.12*(y-.6)),r0=r0:np.clip(2.2*(1-np.linalg.norm((p-c),axis=1)/r0),0,1),.25*B+.75*D); s.paint(lambda p,c=V(-.50*np.sin(q),y+.03*q,1.0-.48*np.cos(q)-.12*(y-.6)),r0=r0:np.clip(2.2*(1-np.linalg.norm((p-c),axis=1)/r0),0,1),.25*B+.75*D)
    X['abd']=s
    s=Sculpt(); s.tube([(0,-.08,1.06),(0,-.20,1.34),(0,-.30,1.62)],[.18,.17,.20],B,k=.04,n=10)
    for i in range(5): z=1.20+.085*i; y=-.14-.035*i; s.shell((0,y,z),(.24+.012*i,.22,.11),.016,[((0,y+.02,0),(0,1,.1)),((0,0,z-.04),(0,-.1,-1))],A,k=.006,fx=lambda u:.12*np.clip(1-np.abs(u[:,0])*2,0,1))
    s.shell((0,-.26,1.66),(.36,.27,.22),.022,[((0,0,1.62),(0,.2,-1))],A,k=.012,fx=lambda u:.05*np.abs(np.sin(u[:,0]*9))); s.ell((0,-.36,1.44),(.07,.12,.10),D,k=.01); s.torus((0,-.46,1.44),.085,.022,(0,1,0),C,k=.01)
    for x,z,l in ((.16,1.86,.18),(.30,1.80,.24)): spikes(s,[V(x,-.16,z)],[l],.04,[V(x*2.2,.6,1)],C,mirror=True)
    s.ell((.29,-.32,1.62),(.11,)*3,B,k=.03,mirror=True); X['torso']=s
    s=Sculpt(); s.ell((0,-.50,1.90),(.17,.19,.17),A,k=.03); s.ell((0,-.42,1.80),(.10,.10,.10),B,k=.03); eyes(s,(.13,-.60,1.93),(.055,.06,.07))
    for a,l in ((0,.44),(.42,.40),(.84,.34),(1.30,.26)):    # the crown: resin spires
        o=V(np.sin(a),0,np.cos(a)); b=V(0,-.42,1.94)+o*V(.13,0,.12); s.tube([b,b+o*l*.5+V(0,.05,0),b+o*l+V(0,.13,0)],[.050,.036,.004],C,k=.012,mirror=a>0,n=10); s.tube([b+o*l*.25+V(0,-.02,0),b+o*l*.6+V(0,.03,0)],[.030,.012],D,k=.006,mirror=a>0,n=6)
    s.torus((0,-.44,2.02),.150,.030,(0,.25,1),C,k=.012); maw(s,(0,-.64,1.79),.06,.10,2); antenna(s,V(.07,-.64,2.00),[V(.22,-.90,2.16),V(.40,-1.06,1.98),V(.50,-1.14,1.74)],.018,C,rf=serr(12,.3)); X['head']=s
    s=Sculpt(); s.tube([(.07,-.62,1.76),(.17,-.76,1.70),(.05,-.90,1.62)],[.05,.05,.005],C,k=.012,n=10); X['jaw']=s
    a,b=V(*J['armL']),V(*J['sciL']); X['arm']=limb(a,b,.10,.085,1.35,n=2,spk=3,out=V(.2,.2,1),spl=.12); s=Sculpt(); s.ell(b,(.105,)*3,A,k=.012); s.ell(b,(.085,)*3,B,k=.02)
    s.tube([b,b+V(-.02,-.30,-.02),b+V(-.12,-.66,-.36),b+V(-.30,-.80,-.92)],[.085,.115,.085,.006],C,k=.02,flat=((1,-.1,.1),2.4),n=22); s.tube([b+V(0,-.06,.05),b+V(-.0,-.36,.05),b+V(-.10,-.76,-.34)],[.05,.05,.012],A,k=.015,n=14)
    for t in (.25,.42,.6,.76): p=spline([b,b+V(-.02,-.30,-.02),b+V(-.12,-.66,-.36),b+V(-.30,-.80,-.92)],41)[int(t*40)]; spikes(s,[p+V(0,.05,-.05)],[.12],.028,[V(0,.55,-1)],C)
    X['sci']=s
    s=Sculpt(); b=V(*J['wingL']); e=b+V(.62,.95,.10); mid=b+V(.42,.45,.34); d=e-b; up=V(-.1,-.2,1.)
    ax=np.cross(d,up); ax/=np.linalg.norm(ax); s.tube([b,mid,e],[.03,.17,.03],D,k=.004,flat=(ax,14),n=18); s.tube([b,mid+V(0,-.02,.17),e+V(0,0,.03)],[.040,.028,.006],C,k=.01,n=16)
    for q in (-.5,.0,.5): s.tube([b,mid+V(0,0,q*.16),e+V(-.04*q,-.1*abs(q),q*.02)],[.018,.012,.003],C,k=.006,n=12)
    X['wing']=s
    legs(J,X,[(.32,-.14,.88),(.38,.10,.88),(.34,.34,.88)],[(.94,-.52,1.18),(1.08,.12,1.22),(.98,.82,1.18)],[(1.16,-.78,.48),(1.38,.14,.48),(1.20,1.14,.48)],[(1.24,-.90,.0),(1.50,.14,.0),(1.30,1.28,.0)],r=(.110,.098,.078),spk=3,spl=.10)
    return J,X,dict(c1='3a1420',c2='7a2c22',ed='f0b45a',fl='4a2018',hn='c8883a',gl='ffa02e',gr='1c0a08',metal=.40,rough=.28,pit=.25,wear=.55,scale=1.5,bump=.5)

if __name__ == '__main__':
    import blend, bpy
    name=sys.argv[1]; size=int(sys.argv[2]) if len(sys.argv)>2 else 2048; t0=time.time(); out=os.environ.get('OUT','../assets/titans'); os.makedirs(out,exist_ok=True)
    J,X,pal=TI[name](); blend.reset(); PAR['head']='torso' if 'torso' in X else 'body'; PAR['arm']=PAR['wing']=PAR['head'] if 'torso' in X else 'body'
    from concurrent.futures import ThreadPoolExecutor
    names=list(X); vox=lambda n:.0075 if n in ('abd','body','torso') else .0058
    with ThreadPoolExecutor(2) as ex: ms=list(ex.map(lambda n:X[n].mesh(vox(n)),names))
    parts=[(n,*m,TRI[n]) for n,m in zip(names,ms)]; print(name,'sculpted',sum(len(m[1]) for m in ms),'tris',round(time.time()-t0),'s',flush=True)
    lows=blend.bake(parts,pal,size,f'{out}/{name}',ext=.026); print(name,'baked',round(time.time()-t0),'s',flush=True); objs=[]
    for n,o in lows.items():
        for bn,ob in ([(n+'L',o),(n+'R',blend.mirror(o,n+'R'))] if n in SIDED else [(n,o)]):
            g=ob.vertex_groups.new(name=bn); g.add(range(len(ob.data.vertices)),1.0,'REPLACE'); objs.append(ob)
            leg=(int(n[3])-1)*2+(1 if bn[-1]=='L' else 2) if n[:3] in ('fem','tib','tar') else 0      # which leg a vertex belongs to: L1 R1 L2 R2 L3 R3 = 1..6
            uv=ob.data.uv_layers.new(name='leg'); uv.data.foreach_set('uv',np.tile([leg/8+.0625,.5],len(ob.data.loops)).astype(np.float32)); ob.data.uv_layers.active_index=0
    blend.sel(*objs); bpy.ops.object.join(); body=bpy.context.view_layer.objects.active; body.name=name
    ad=bpy.data.armatures.new('rig'); arm=bpy.data.objects.new('rig',ad); bpy.context.scene.collection.objects.link(arm); blend.sel(arm); bpy.ops.object.mode_set(mode='EDIT')
    for b in [b for b in PAR if b in X]:
        for q in (('L','R') if b in SIDED else ('',)):
            p=V(*J[b+'L'])*(V(1,1,1) if q=='L' else V(-1,1,1)) if q else V(*J[b]); e=ad.edit_bones.new(b+q); e.head=p; e.tail=p+V(0,0,.1); pr=PAR[b]
            if pr: e.parent=ad.edit_bones[pr+q if pr in SIDED else pr]
    bpy.ops.object.mode_set(mode='OBJECT'); body.parent=arm; md=body.modifiers.new('a','ARMATURE'); md.object=arm
    blend.export([body,arm],f'{out}/{name}.glb'); print(name,'done tris',len(body.data.polygons),round(time.time()-t0),'s')
