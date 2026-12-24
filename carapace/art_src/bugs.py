"""Sixteen gladiator species + the swarm miteling. usage: python bugs.py <species> [size]"""
import sys, time, numpy as np
from sculpt import *
sq = lambda x: x*x
def P(*r): return [V(*x) for x in r]

J0 = dict(hips=(0,.05,.95), abd=(0,.17,1.0), chest=(0,.03,1.12), head=(0,-.10,1.70), mandL=(.08,-.36,1.72),
  uarmL=(.33,0,1.56), farmL=(.53,.05,1.20), handL=(.60,-.13,.88), marmL=(.24,-.12,1.26), mforL=(.40,-.22,1.02),
  wingL=(.07,.20,1.66), thighL=(.18,.03,.95), shinL=(.30,-.17,.60), footL=(.31,.12,.24))
PAR = dict(hips=None, abd='hips', tail1='abd', tail2='tail1', tail3='tail2', chest='hips', head='chest', mand='head', uarm='chest',
  farm='uarm', hand='farm', marm='chest', mfor='marm', wing='chest', thigh='hips', shin='thigh', foot='shin')
TRI = dict(head=4200, chest=3600, abd=2600, hips=800, mand=1100, uarm=800, farm=900, hand=1000, marm=350, mfor=450, wing=1500, thigh=900, shin=800, foot=800, tail1=700, tail2=700, tail3=900)

def spikes(s, pts, L, r, dirs, m=C, mirror=False):
    for p, l, d in zip(pts, L, dirs):
        p, d = np.array(p,float), np.array(d,float); d = d/np.linalg.norm(d)
        s.tube([p-d*r, p+d*l*.55+V(0,0,l*.05), p+d*l], [r*1.25, r*.7, .003], m, k=r*.9, mirror=mirror, n=8)

def limb(a, b, r0, r1, bulge=1.25, joint=1., n=2, spk=0, out=V(1,0,0), spl=.07, m=A, flat=None):
    """an armoured limb segment: flesh joint, tapered overlapping plates, blade keel, optional spines"""
    a, b = np.array(a,float), np.array(b,float); s = Sculpt(); d = (b-a)/np.linalg.norm(b-a); L = np.linalg.norm(b-a)
    out = out-d*(out@d); out = out/np.linalg.norm(out); side = np.cross(d,out); R = max(r0,r1)*bulge*.80
    s.ell(a, (r0*.74*joint,)*3, B, k=.02); s.tube([a, b], [r0*.55, r1*.50], B, k=.02, n=6)
    s.tube([a+d*L*.06, a+d*L*.26+out*.012, a+d*L*.66+out*.006, b-d*r1*.45], [r0*.52, R, R*.70, r1*.62], m, k=.006, rf=rings(n,.42,1.3), flat=(side,1.22), n=22)
    s.tube([a+d*L*.10+out*R*.72, a+d*L*.30+out*R*1.22, a+d*L*.62+out*R*.92, a+d*L*.90+out*r1*.7], [.004,.016,.012,.003], C, k=.012, flat=(side,1.8), n=14)
    s.shell(a+d*L*.10+out*r0*.12, (r0*1.02,)*3, .010, [(a+d*L*.10,-out-d*.4)], m, k=.006)      # joint cop
    s.ell(b-d*r1*.1, (r1*.80,)*3, m, k=.012)
    for i in range(spk):
        t = .25+.6*i/max(1,spk-1) if spk>1 else .5
        spikes(s, [a+d*L*t+out*R*.8], [spl*(1.15-.35*t)], .018, [out*.9+d*.55])
    return s

def claw(h, fwd=V(0,-1,0), r=.05, talon=.17, m=C):
    """grasping claw closed round a haft that runs along fwd through the grip point"""
    h = np.array(h,float); s = Sculpt(); g = h+V(.012,-.035,-.105)
    s.ell(h, (r*.85,)*3, B, k=.02); s.tube([h, h+V(.02,0,-.05), g+V(.045,0,.01)], [r*.95, r*1.15, r*.8], A, k=.02, n=8)
    s.shell(h+V(.03,.0,-.04), (r*1.25,r*1.5,r*1.7), .008, [(h+V(-.01,0,0),V(-1,0,0))], A, k=.01)
    for y in (-.05, 0, .05):
        q = g+V(0,y,0)
        s.tube([q+V(.05,0,.02), q+V(.055,0,-.035), q+V(.01,-.01,-.062), q+V(-.045,-.015,-.035)], [.024,.024,.018,.005], m, k=.012, n=10)
    s.tube([g+V(.02,-.03,.05), g+V(-.035,-.05,.045), g+V(-.055,-.05,.0)], [.024,.02,.005], m, k=.012, n=8)
    return s

def foot(f, r=.06, spur=True, toe=.2):
    f = np.array(f,float); s = Sculpt(); b = V(f[0]+.005, f[1]-toe*.75, .045)
    s.ell(f, (r*.85,)*3, B); s.tube([f+V(0,0,-.02), (f+b)/2+V(0,.02,.0), b], [r*.95, r*1.05, r*.85], A, k=.015, rf=rings(3,.14), n=10)
    for dx,l in ((-.055,.8),(0,1),(.055,.8)):
        s.tube([b+V(dx*.5,.02,.01), b+V(dx,-.07*l,.028), b+V(dx*1.35,-.17*l,-.035)], [.032,.03,.004], C, k=.012, n=9)
    if spur: s.tube([f+V(0,.02,-.03), f+V(0,.09,-.06), f+V(0,.13,-.13)], [.03,.022,.003], C, k=.012, n=8)
    return s

def eyes(s, c, r, m=D, brow=True, R=None):
    c = np.array(c,float); r = np.array(r,float)
    s.ell(c, r, m, k=.004, mirror=True, R=R)
    if brow: s.tube([c+V(-r[0]*.9,-r[1]*.7,r[2]*.5), c+V(0,-r[1]*.75,r[2]*1.02), c+V(r[0]*1.1,r[1]*.3,r[2]*.95)], [.012,.024,.01], A, k=.012, mirror=True, n=8)

def maw(s, c, w=.05, L=.09, n=2):
    """chelicerae + palps under the face"""
    c = np.array(c,float); s.ell(c, (w*1.3,.05,.05), B, k=.02)
    for i in range(n):
        x = w*(.45+.6*i)
        s.tube([c+V(x,-.02,.02), c+V(x*1.5,-.07,-.03), c+V(x*.7,-.09,-L-.01*i)], [.02,.018,.004], C, k=.008, mirror=True, n=8)

def antenna(s, a, pts, r=.012, m=C, rf=None): s.tube([a]+pts, [r*1.6,r,r*.8,r*.35], m, k=.01, mirror=True, n=16, rf=rf)

def fuzz(freq=17, amp=.05):
    def fx(u):
        th = np.arctan2(u[:,0],-u[:,1]); z = u[:,2]
        a = np.abs(np.sin(freq*.5*th+3*z)*np.cos(freq*.45*z+1.3*np.sin(3*th)))
        b = np.abs(np.sin(freq*1.35*th-5*z+1)*np.cos(freq*1.1*z+2*np.sin(5*th)))
        return amp*(.65*a**.6+.35*b**.6)
    return fx

def feathers(s, c, r, n, L, m=B, down=.6, w=.034, jit=0., mirror=True, seed=1, arc=(0,np.pi)):
    """a ring of overlapping plumes; c centre, r (rx, ry), swept outward and down"""
    g = np.random.default_rng(seed); c = V(*c)
    for a in np.linspace(arc[0]+.09, arc[1]-.09, n):
        a += g.uniform(-jit,jit); o = V(np.sin(a), -np.cos(a), 0); p = c+o*V(r[0],r[1],0); l = L*g.uniform(.82,1.15); t = V(-o[1],o[0],0)
        s.tube([p-o*.03, p+o*l*.45+V(0,0,-l*down*.15), p+o*l*.8+V(0,0,-l*down)], [w*.7, w, .004], m, k=.006, flat=(np.cross(t,o*.8+V(0,0,-down)),2.2), mirror=mirror, n=8)

def chest_base(s, w=1., d=1., h=1.):
    s.ell((0,.01,1.46), (.23*w,.165*d,.24*h), B, k=.03); s.tube([(0,.0,1.02),(0,.015,1.14),(0,.01,1.30)], [.105*w,.095*w,.15*w], B, k=.04, n=8)
    keel = lambda u: .11*np.clip(1-np.abs(u[:,0])*2.2,0,1)+.03*(np.abs(((u[:,2]*2.5+np.abs(u[:,0])*1.2)%1)-.5)<.07)
    s.shell((0,.0,1.52), (.245*w,.205*d,.19), .014, [((0,-.03,0),(0,1,0)),((.0,0,1.40),(-.0,0,-1))], A, k=.008, fx=keel)          # keeled sternum
    for i in range(4): s.shell((0,.0,1.405-.072*i), ((.205-.026*i)*w,(.19-.014*i)*d,.10), .010, [((0,-.01,0),(0,1,0)),((0,0,1.36-.072*i),(0,-.12,-1))], A, k=.005, fx=lambda u: .13*np.clip(1-np.abs(u[:,0])*2.,0,1))
    s.ell((.29*w,.0,1.56), (.095,.09,.09), B, k=.03, mirror=True); s.ell((0,-.07,1.69), (.10,.09,.08), B, k=.03)

def pronotum(s, w=1., k=1., dz=0., fx=None, m=A):
    s.shell((0,.06,1.53+dz), (.41*w,.30*k,.255), .02, [((0,0,1.50+dz),(0,.25,-1)),((0,-.17*k,0),(0,-1,.35))], m, k=.012, fx=fx)

def abd_base(s, r=(.10,.20,.19,.05), path=((0,.17,1.0),(0,.34,.86),(0,.52,.62),(0,.62,.36)), n=6, flat=None, amp=.16, m=A):
    s.ell(path[0], (.09,)*3, B, k=.03); s.tube(path, r, m, k=.02, n=26, rf=rings(n,amp), flat=flat)

def hips_part(j, r=1.):
    s = Sculpt(); h = V(*j['hips']); s.ell(h, (.15*r,.115*r,.10*r), B, k=.03); s.tube([h,h+V(0,-.01,.16)], [.10*r,.09*r], B, k=.03, n=5)
    s.torus(h+V(0,0,.045), .150*r, .024, (0,.12,1), A, k=.01); s.ell(V(*j['thighL']), (.085*r,)*3, B, k=.03, mirror=True)
    for a,l in ((.22,.17),(.75,.21),(1.30,.22),(1.95,.20)):    # skirt of lames
        o = V(np.sin(a),-np.cos(a),0); p = h+o*.150*r+V(0,0,.03); s.tube([p, p+o*.045+V(0,0,-l*.5), p+o*.06+V(0,0,-l)], [.050,.066,.020], A, k=.004, flat=(o,4.2), mirror=True, n=9)
    return s

def elytron(s, w=1., L=1., fx=None, y=0., gap=.006, th=.016, m=A):
    c = V(0,.21+y,1.66-.52*L); r = V(.36*w,.27,.60*L)
    s.shell(c, r, th, [((gap,0,0),(-1,0,0)),(c+V(0,-.02,0),(0,-1,.12))], m, k=.01, fx=fx)
    s.tube([c+V(.02,.24,.42*L), c+V(.03,.275,0), c+V(.05,.13,-.53*L)], [.010,.015,.006], C, k=.012, n=14)

ribs = lambda f=26, a=.02: (lambda u: a*np.abs(np.sin(f*np.arctan2(u[:,0],u[:,1])))**.7)
SP = {}
def species(f): SP[f.__name__] = f; return f

@species
def goliarch():
    """rhinoceros beetle - vanguard"""
    j = dict(J0); X = {}
    s = Sculpt(); h = V(0,-.24,1.76)
    s.ell(h, (.155,.16,.125), A, k=.03); s.tube([(0,-.08,1.70),(0,-.2,1.74)], [.10,.12], B, k=.04, n=5)
    s.shell(h+V(0,.02,.02), (.18,.18,.14), .015, [(h,(0,-.35,-1))], A, k=.012); eyes(s, h+V(.125,-.075,.0), (.034,.04,.034)); maw(s, h+V(0,-.14,-.085), .05, .11)
    s.tube([h+V(0,-.08,.07), h+V(0,-.26,.15), h+V(0,-.38,.38), h+V(0,-.35,.62)], [.085,.062,.05,.036], C, k=.04, n=20, rf=rings(9,.10))
    s.tube([h+V(0,-.36,.56), h+V(.07,-.35,.67), h+V(.17,-.27,.76)], [.036,.034,.004], C, k=.025, mirror=True, n=10)
    s.tube([h+V(0,-.355,.40), h+V(.045,-.40,.47), h+V(.10,-.41,.55)], [.034,.022,.003], C, k=.02, mirror=True, n=8)
    antenna(s, h+V(.09,-.13,-.03), [h+V(.16,-.22,-.03), h+V(.21,-.27,.03), h+V(.24,-.32,.02)], .012); X['head'] = s
    s = Sculpt(); chest_base(s,1.18,1.15); pronotum(s,1.14,1.1)
    s.tube([(0,.02,1.80),(0,-.12,1.93),(0,-.32,1.97)], [.085,.055,.006], C, k=.05, n=12, rf=rings(5,.1))
    spikes(s, [(.40,.02,1.62),(.36,.20,1.62),(.24,.10,1.76)], [.13,.11,.08], .032, [(1,-.2,.55),(1,.6,.45),(.5,.1,1)], mirror=True); X['chest'] = s
    s = Sculpt(); abd_base(s,(.11,.24,.23,.05)); X['abd'] = s
    s = Sculpt(); elytron(s,1.12,1.02,ribs(9,.022)); X['wing'] = s
    X['uarm'] = limb(j['uarmL'],j['farmL'],.105,.075,1.2,spk=1,spl=.10); X['farm'] = limb(j['farmL'],j['handL'],.085,.065,1.45,spk=3,out=V(1,.2,0)); X['hand'] = claw(j['handL'],r=.062)
    X['thigh'] = limb(j['thighL'],j['shinL'],.125,.085,1.2,spk=1); X['shin'] = limb(j['shinL'],j['footL'],.092,.062,1.25,spk=2,out=V(.5,-1,0)); X['foot'] = foot(j['footL'],.07)
    s = Sculpt(); m=V(*j['mandL'])+V(0,.02,-.04); s.tube([m,m+V(.07,-.12,-.03),m+V(.0,-.23,-.07)], [.04,.034,.004], C, n=10); X['mand']=s
    return j, X, dict(c1='230b0b',c2='5e1914',ed='d9a24a',fl='3a211a',hn='3a2a20',gl='ffb23c',metal=.55,rough=.30,pit=.45), 1.08

@species
def manthrax():
    """orchid mantis - assassin, folded scythes"""
    j = dict(J0, head=(0,-.13,1.84), uarmL=(.24,-.05,1.66), farmL=(.47,.03,1.36), handL=(.56,-.21,1.10), mandL=(.035,-.33,1.76), wingL=(.06,.16,1.55), marmL=(.18,-.12,1.24), mforL=(.33,-.22,1.0)); X = {}
    s = Sculpt(); h = V(0,-.24,1.93)
    s.ell(h+V(0,0,.02), (.10,.085,.075), A, k=.05); s.tube([(0,-.11,1.82),(0,-.2,1.9)], [.05,.06], B, k=.03, n=5)
    s.tube([h+V(0,-.03,.02), h+V(0,-.085,-.07), h+V(0,-.09,-.16)], [.085,.055,.022], A, k=.05, n=9)
    eyes(s, h+V(.125,-.02,.055), (.058,.066,.088), brow=False, R=rot(0,28,0))
    s.tube([h+V(.07,-.08,.0), h+V(.10,-.06,.10), h+V(.17,.02,.17)], [.012,.02,.008], C, k=.015, mirror=True, n=9)
    s.tube([h+V(0,-.02,.08), h+V(0,.02,.20), h+V(0,.10,.32)], [.05,.034,.004], A, k=.04, n=10, rf=rings(4,.15)); maw(s, h+V(0,-.085,-.15), .025, .05, 1)
    antenna(s, h+V(.04,-.05,.08), [h+V(.12,-.10,.30), h+V(.24,.02,.47), h+V(.36,.22,.52)], .009); X['head'] = s
    s = Sculpt(); chest_base(s,.80,.85); s.tube([(0,.04,1.35),(0,.0,1.6),(0,-.10,1.86)], [.12,.115,.065], A, k=.03, n=16, rf=rings(5,.13))
    s.shell((0,.03,1.62), (.27,.20,.24), .014, [((0,0,1.55),(0,.2,-1)),((0,-.10,0),(0,-1,.3))], A, k=.012, fx=ribs(7,.05))
    for i in range(4): spikes(s, [(0,.17-.05*i,1.50+.10*i)], [.10-.012*i], .022, [(0,1,.5)])
    X['chest'] = s
    s = Sculpt(); abd_base(s,(.07,.15,.15,.02), ((0,.17,1.0),(0,.38,.92),(0,.62,.80),(0,.86,.86)), 7, amp=.2); spikes(s, [(.03,.84,.86)],[.15],.018,[(.3,1,.4)],mirror=True); X['abd'] = s
    s = Sculpt()
    for i,(w,l) in enumerate(((.17,1.),(.13,.84))):
        y = .022*i; s.tube([(.06,.18+y,1.55),(.13+.06*i,.33+y,1.18),(.15+.1*i,.52+y,.70+.12*i),(.10+.1*i,.62+y,.44+.2*i)], [.03,w,w*.95,.01], A, k=.006, flat=((.25,1,.45),9), n=20)
        for q in (-.05,.0,.05): s.tube([(.065,.165+y,1.52),(.13+.06*i+q,.31+y,1.18),(.14+.1*i+q,.50+y,.72+.12*i)], [.008,.008,.003], C, k=.008, n=12)
    X['wing'] = s
    X['uarm'] = limb(j['uarmL'],j['farmL'],.068,.05,1.25); f = limb(j['farmL'],j['handL'],.062,.045,1.3,out=V(1,.3,0))
    a = V(*j['farmL']); b = V(*j['handL'])    # raptorial scythe swept back along the forearm
    f.tube([b+V(.03,.02,.02), b+V(.11,.13,.02), a+V(.15,.24,.08), a+V(.10,.38,.34)], [.03,.055,.045,.004], C, k=.02, flat=((1,.25,0),3.2), n=20)
    for i in range(5): t=i/4; p=(b+V(.11,.13,.02))*(1-t)+(a+V(.14,.26,.12))*t; f.tube([p,p+V(.02,.06,-.035),p+V(.02,.10,-.03)],[.014,.01,.002],C,k=.01,n=6)
    X['farm'] = f; X['hand'] = claw(j['handL'],r=.044)
    X['thigh'] = limb(j['thighL'],j['shinL'],.085,.055,1.35,spk=1); X['shin'] = limb(j['shinL'],j['footL'],.06,.042,1.2,spk=3,out=V(.2,1,0),spl=.06); X['foot'] = foot(j['footL'],.048,toe=.22)
    return j, X, dict(c1='27402c',c2='6f8f58',ed='efe6c4',fl='6b3a3f',hn='d9c8a4',gl='ff4f7a',metal=.12,rough=.36,pit=.25,wear=.55), 1.04

@species
def stagmaw():
    """stag beetle - heavy, antler mandibles"""
    j = dict(J0, mandL=(.10,-.36,1.79)); X = {}
    s = Sculpt(); h = V(0,-.23,1.77)
    s.box(h, (.17,.13,.09), A, k=.04, rd=.06); s.tube([(0,-.08,1.70),(0,-.2,1.75)], [.11,.12], B, k=.04, n=5)
    s.tube([h+V(-.0,-.12,.05), h+V(.10,-.10,.09), h+V(.20,.04,.06)], [.03,.04,.014], A, k=.02, mirror=True, n=9); eyes(s, h+V(.16,-.06,-.01), (.03,.036,.028)); maw(s, h+V(0,-.12,-.07), .045, .09)
    s.ell(h+V(.10,-.11,.02),(.065,.06,.06),B,k=.02,mirror=True); antenna(s, h+V(.15,-.09,-.03), [h+V(.24,-.17,-.02), h+V(.30,-.18,.05), h+V(.34,-.24,.07)], .013); X['head'] = s
    s = Sculpt(); m = V(*j['mandL'])
    s.ell(m,(.055,)*3,C); s.tube([m, m+V(.17,-.14,.06), m+V(.23,-.36,.17), m+V(.10,-.55,.24), m+V(-.03,-.60,.25)], [.062,.056,.045,.034,.004], C, k=.02, n=24, flat=((0,.3,1),1.35), rf=rings(10,.06))
    spikes(s, [m+V(.215,-.27,.13), m+V(.20,-.41,.19), m+V(.14,-.51,.225)], [.15,.085,.065], .026, [(-1,-.35,.1),(-1,-.2,.1),(-1,-.1,.1)])
    spikes(s, [m+V(.24,-.33,.16)], [.09], .022, [(1,-.4,.4)]); X['mand'] = s
    s = Sculpt(); chest_base(s,1.12,1.1); pronotum(s,1.10,1.05); s.tube([(.0,.10,1.80),(.20,.08,1.79),(.42,.04,1.60)], [.03,.045,.03], A, k=.02, mirror=True, n=12)
    spikes(s, [(.43,.03,1.58),(.38,.22,1.56)], [.17,.10], .036, [(1,-.1,.75),(1,.7,.4)], mirror=True); X['chest'] = s
    s = Sculpt(); abd_base(s,(.11,.21,.21,.05)); X['abd'] = s
    s = Sculpt(); elytron(s,1.04,1.08,ribs(4,.03)); X['wing'] = s
    X['uarm'] = limb(j['uarmL'],j['farmL'],.10,.07,1.2,spk=2,spl=.08); X['farm'] = limb(j['farmL'],j['handL'],.08,.062,1.5,spk=2,out=V(1,.4,0),spl=.11); X['hand'] = claw(j['handL'],r=.06)
    X['thigh'] = limb(j['thighL'],j['shinL'],.115,.08,1.2,spk=2); X['shin'] = limb(j['shinL'],j['footL'],.085,.058,1.25,spk=2,out=V(.5,-1,0)); X['foot'] = foot(j['footL'],.066)
    return j, X, dict(c1='0e1a2c',c2='23506e',ed='7fc4d6',fl='22232c',hn='262a36',gl='58e0ff',metal=.72,rough=.24,pit=.3,wear=.6), 1.06

def fly_wing(s, L=1.0, two=True, m=A, w=.13):
    """glassy vein-and-cell wings with real perforations"""
    for i in range(2 if two else 1):
        k = 1-.3*i; tip = V(.10+.16*i,.26,.62)*1. ; a = V(.07,.20,1.64-.05*i); e = V(.42+.1*i,.62,1.05-.38*i)*V(L,1,1); e2 = a+(e-a)*1.32*k
        ax = np.cross(e-a, V(0,0,1)); ax = ax/np.linalg.norm(ax); up = np.cross(ax,(e-a)/np.linalg.norm(e-a))
        s.tube([a, a+(e2-a)*.5+up*.03, a+(e2-a)*.85, e2], [.025,w*k,w*1.05*k,.02], m, k=.004, flat=(ax,16), n=18)
        for q in (-.7,-.25,.25,.75): s.tube([a, a+(e2-a)*.5+up*w*k*q, a+(e2-a)*(.95-abs(q)*.12)+up*w*k*q*.9], [.012,.008,.004], C, k=.006, n=12)

@species
def vespyr():
    """royal hornet - assassin"""
    j = dict(J0, head=(0,-.09,1.72), mandL=(.05,-.34,1.68), wingL=(.07,.18,1.62)); X = {}
    s = Sculpt(); h = V(0,-.23,1.80)
    s.ell(h, (.125,.105,.145), A, k=.03); s.tube([(0,-.07,1.71),(0,-.18,1.78)], [.07,.08], B, k=.04, n=5)
    eyes(s, h+V(.098,-.045,.03), (.052,.066,.098), brow=False, R=rot(0,-14,0)); s.shell(h+V(0,-.02,0),(.075,.11,.13),.012,[(h+V(0,-.02,0),(0,1,0))],A,k=.012)
    spikes(s, [h+V(0,-.05,.14),h+V(.06,-.02,.13)], [.13,.10], .024, [(0,-.1,1),(.45,.2,1)], mirror=True); maw(s, h+V(0,-.09,-.12), .035, .05, 1)
    antenna(s, h+V(.035,-.10,.06), [h+V(.09,-.24,.17), h+V(.20,-.33,.13), h+V(.29,-.38,-.02)], .015, rf=rings(9,.2)); X['head'] = s
    s = Sculpt(); m=V(*j['mandL']); s.ell(m,(.032,)*3,B); s.tube([m,m+V(.055,-.07,-.03),m+V(.03,-.14,-.09),m+V(-.045,-.16,-.12)],[.034,.036,.026,.004],C,n=12); spikes(s,[m+V(.035,-.12,-.08)],[.05],.013,[(-1,-.1,-.1)]); X['mand']=s
    s = Sculpt(); chest_base(s,.92,.95); s.ell((0,.05,1.56),(.22,.18,.17),B,k=.03); [feathers(s,(0,.03,1.70-.05*i),(.12+.045*i,.10+.035*i),9+i,.13,down=.6,w=.034,jit=.08,seed=i) for i in range(3)]; s.shell((0,.07,1.57),(.27,.22,.19),.014,[((0,0,1.60),(0,0,-1))],A,k=.012)
    s.shell((.29,.02,1.60),(.11,.13,.11),.012,[((0,0,1.56),(0,0,-1))],A,k=.01,mirror=True); X['chest'] = s
    s = Sculpt(); s.ell((0,.17,1.0),(.07,)*3,B); s.tube([(0,.17,1.0),(0,.25,.98),(0,.30,.93)],[.05,.035,.06],A,n=8)
    s.tube([(0,.29,.94),(0,.42,.84),(0,.58,.60),(0,.60,.30)],[.09,.20,.185,.03],A,k=.02,n=28,rf=rings(6,.15)); s.tube([(0,.60,.33),(0,.58,.17),(0,.50,.02)],[.036,.022,.002],C,k=.02,n=10)
    band=lambda p: (np.sin(((p[:,1]-.29)*.55-(p[:,2]-.94))*42)>.15)*1.
    s.paint(lambda p: band(p)*(p[:,2]>.36)*(p[:,1]>.30)*.55, D*.0+A*.35+D*.65); X['abd'] = s
    s = Sculpt(); fly_wing(s,1.05); X['wing'] = s
    X['uarm'] = limb(j['uarmL'],j['farmL'],.078,.055,1.2); X['farm'] = limb(j['farmL'],j['handL'],.065,.05,1.3,spk=1,out=V(1,.5,0),spl=.13); X['hand'] = claw(j['handL'],r=.048)
    X['thigh'] = limb(j['thighL'],j['shinL'],.095,.06,1.3); X['shin'] = limb(j['shinL'],j['footL'],.065,.045,1.2,spk=1,out=V(0,1,0),spl=.10); X['foot'] = foot(j['footL'],.052)
    return j, X, dict(c1='1c110c',c2='4a2812',ed='f0b93a',fl='c98a24',hn='4a2410',gl='ffc21a',metal=.35,rough=.27,pit=.3,wear=.8), 1.0

@species
def skorvane():
    """scorpion - hybrid, pincers and an overhead sting"""
    j = dict(J0, marmL=(.27,-.13,1.28), mforL=(.47,-.31,1.10), abd=(0,.15,1.0), tail1=(0,.50,.86), tail2=(0,.86,1.22), tail3=(0,.88,1.74)); X = {}
    s = Sculpt(); h = V(0,-.22,1.75)
    s.ell(h,(.17,.15,.085),A,k=.03); s.tube([(0,-.07,1.69),(0,-.18,1.73)],[.11,.12],B,k=.04,n=5); s.shell(h+V(0,.02,.0),(.21,.19,.11),.014,[(h+V(0,0,.0),(0,-.2,-1))],A,k=.012,fx=ribs(5,.05))
    eyes(s,h+V(.035,-.135,.055),(.022,.022,.022),brow=False); 
    for i in range(3): s.ell(h+V(.10+.03*i,-.125+.035*i,.02),(.014,)*3,D,k=.004,mirror=True)
    s.tube([h+V(.05,-.10,-.04),h+V(.08,-.22,-.05),h+V(.06,-.27,-.14)],[.05,.045,.006],C,k=.02,mirror=True,n=10); s.tube([h+V(.12,-.08,-.04),h+V(.17,-.17,-.08),h+V(.13,-.2,-.17)],[.03,.024,.004],C,k=.02,mirror=True,n=9)
    spikes(s,[h+V(.13,.03,.08),h+V(.06,.05,.10)],[.13,.10],.028,[(.7,.5,.7),(.2,.6,.8)],mirror=True); X['head']=s
    s = Sculpt(); chest_base(s,1.05,1.05)
    for i in range(4): s.shell((0,.07,1.30+.115*i),(.33+.02*i,.24,.15),.015,[((0,0,1.31+.115*i),(0,.15,-1)),((0,-.05,0),(0,-1,.2))],A,k=.01); spikes(s,[(0,.29,1.38+.115*i)],[.06],.02,[(0,1,.5)])
    spikes(s,[(.37,.05,1.66)],[.15],.034,[(1,.1,.6)],mirror=True); X['chest']=s
    s = Sculpt(); abd_base(s,(.12,.19,.17,.10),((0,.15,1.0),(0,.27,.90),(0,.40,.83),(0,.50,.86)),4); X['abd']=s
    def seg(a,b,r): 
        s=Sculpt(); a,b=V(*a),V(*b); m=(a+b)/2+V(0,.06,-.02); s.ell(a,(r*.85,)*3,B); s.tube([a,m,b],[r*.95,r*1.1,r*.95],A,k=.015,n=18,rf=rings(3,.2)); s.ell(b,(r*.75,)*3,B,k=.02)
        for t in(.25,.6,.9): spikes(s,[a+(b-a)*t+V(0,.10,0)],[.07],.02,[(0,1,.3)])
        return s
    X['tail1']=seg(j['tail1'],j['tail2'],.105); X['tail2']=seg(j['tail2'],j['tail3'],.09)
    s=Sculpt(); t=V(*j['tail3']); s.ell(t,(.07,)*3,B); s.tube([t,t+V(0,-.03,.12),t+V(0,-.13,.24)],[.07,.08,.075],A,n=10,rf=rings(2,.2)); g=t+V(0,-.20,.29); s.ell(g,(.10,.125,.095),D,k=.02); s.shell(g,(.112,.135,.105),.01,[(g+V(0,0,.01),(0,-.3,-1))],A,k=.01); s.tube([g+V(0,-.08,.01),g+V(0,-.22,.0),g+V(0,-.29,-.16)],[.05,.032,.002],C,k=.03,n=12); X['tail3']=s
    X['uarm']=limb(j['uarmL'],j['farmL'],.092,.065,1.2,spk=2); X['farm']=limb(j['farmL'],j['handL'],.075,.058,1.4,spk=2,out=V(1,.3,0)); X['hand']=claw(j['handL'],r=.056)
    X['marm']=limb(j['marmL'],j['mforL'],.06,.05,1.2); s=Sculpt(); m=V(*j['mforL']); s.ell(m,(.05,)*3,B); s.ell(m+V(.02,-.12,-.02),(.075,.13,.09),A,k=.02); s.tube([m+V(.05,-.2,.0),m+V(.10,-.33,.0),m+V(.03,-.44,-.02)],[.05,.04,.004],C,k=.025,n=12); s.tube([m+V(-.02,-.2,-.01),m+V(-.055,-.31,-.01),m+V(-.01,-.42,-.03)],[.036,.03,.004],C,k=.02,n=12); X['mfor']=s
    X['thigh']=limb(j['thighL'],j['shinL'],.108,.074,1.2,spk=1); X['shin']=limb(j['shinL'],j['footL'],.08,.055,1.2,spk=2,out=V(.4,-1,0)); X['foot']=foot(j['footL'],.062)
    return j, X, dict(c1='33200f',c2='85592a',ed='f0d08a',fl='5a2a1c',hn='3a2214',gl='7dff5a',metal=.25,rough=.33,pit=.55,wear=.6), 1.02

@species
def formaul():
    """bullet ant - vanguard legionary"""
    j = dict(J0, head=(0,-.10,1.71), mandL=(.085,-.37,1.70)); X = {}
    s=Sculpt(); h=V(0,-.24,1.79)
    s.ell(h+V(0,.03,.03),(.165,.15,.15),A,k=.03); s.ell(h+V(.075,.05,.06),(.11,.12,.12),A,k=.03,mirror=True); s.tube([h+V(0,-.04,0),h+V(0,-.14,-.08)],[.13,.095],A,k=.04,n=6); s.tube([(0,-.07,1.70),(0,-.18,1.76)],[.06,.07],B,k=.04,n=5)
    eyes(s,h+V(.145,-.055,.03),(.026,.036,.038)); s.tube([h+V(0,-.14,.07),h+V(0,-.165,-.02),h+V(0,-.16,-.12)],[.016,.022,.012],C,k=.015,n=8)
    antenna(s,h+V(.055,-.13,.03),[h+V(.16,-.18,.22),h+V(.24,-.32,.20),h+V(.28,-.44,.06)],.015); maw(s,h+V(0,-.16,-.12),.03,.05,1); X['head']=s
    s=Sculpt(); m=V(*j['mandL']); s.ell(m,(.04,)*3,B); s.tube([m,m+V(.085,-.09,-.01),m+V(.06,-.20,-.03),m+V(-.055,-.26,-.04)],[.045,.05,.042,.004],C,n=16,flat=((0,.2,1),1.5)); [spikes(s,[m+V(.055-.022*i,-.15-.035*i,-.025)],[.05],.014,[(-1,-.1,0)]) for i in range(3)]; X['mand']=s
    s=Sculpt(); chest_base(s,1.0,.95); s.ell((0,.06,1.58),(.24,.19,.16),A,k=.025); s.ell((0,.12,1.36),(.17,.15,.15),A,k=.025); s.shell((.28,.01,1.62),(.15,.16,.12),.014,[((0,0,1.57),(-.2,0,-1))],A,k=.01,mirror=True); s.shell((.31,.01,1.56),(.15,.17,.11),.012,[((0,0,1.52),(-.2,0,-1))],A,k=.01,mirror=True)
    spikes(s,[(.07,.24,1.62),(.06,.25,1.42)],[.12,.15],.026,[(.35,1,.7),(.3,1,.35)],mirror=True); X['chest']=s
    s=Sculpt(); s.ell((0,.17,1.0),(.06,)*3,B); s.ell((0,.25,1.0),(.06,.05,.10),A,k=.02); s.tube([(0,.17,1.0),(0,.34,.93)],[.04,.045],A,n=5); s.tube([(0,.33,.93),(0,.46,.86),(0,.66,.68),(0,.76,.50)],[.08,.20,.18,.03],A,k=.02,n=26,rf=rings(4,.13)); s.tube([(0,.75,.52),(0,.79,.40),(0,.77,.29)],[.03,.016,.002],C,n=8); X['abd']=s
    X['uarm']=limb(j['uarmL'],j['farmL'],.085,.06,1.25); X['farm']=limb(j['farmL'],j['handL'],.072,.055,1.35,spk=1,out=V(1,.3,0)); X['hand']=claw(j['handL'],r=.052)
    X['thigh']=limb(j['thighL'],j['shinL'],.10,.066,1.35); X['shin']=limb(j['shinL'],j['footL'],.07,.05,1.2,spk=1,out=V(.3,-1,0)); X['foot']=foot(j['footL'],.058)
    return j, X, dict(c1='150b0a',c2='4a1710',ed='e8743a',fl='2a1410',hn='32201a',gl='ff5a2a',metal=.3,rough=.29,pit=.35,wear=.5), .98

@species
def lunath():
    """moon moth - hybrid mystic with an eye-spot cloak"""
    j = dict(J0, head=(0,-.08,1.74), wingL=(.08,.16,1.66)); X = {}
    s=Sculpt(); h=V(0,-.20,1.83)
    s.ell(h,(.108,.10,.108),B,k=.03); feathers(s,h+V(0,.03,.05),(.05,.06),5,.10,down=-.5,w=.026,seed=4,arc=(1.2,np.pi)); s.shell(h+V(0,-.03,.02),(.08,.105,.12),.012,[(h+V(0,-.03,0),(0,1,0))],A,k=.014); eyes(s,h+V(.082,-.062,.012),(.045,.05,.056),brow=False)
    for i in range(9):   # feathered antennae
        t=i/8; p=h+V(.045+.20*t,-.06-.05*t+.10*t*t,.09+.36*t); l=.10*np.sin(np.pi*(t*.85+.12)); 
        for q in(-1,1): s.tube([p,p+V(q*l*.6,-.01,l*.45),p+V(q*l,.0,l*.8)],[.009,.007,.003],C,k=.005,mirror=True,n=5)
    s.tube([h+V(.04,-.06,.07),h+V(.15,-.09,.28),h+V(.26,-.0,.47)],[.016,.012,.004],C,k=.01,mirror=True,n=12); s.tube([h+V(0,-.10,-.06),h+V(0,-.15,-.12),h+V(0,-.12,-.17),h+V(0,-.10,-.13)],[.02,.014,.01,.006],C,n=12); X['head']=s
    s=Sculpt(); chest_base(s,.85,.9)
    s.ell((0,0,1.62),(.24,.19,.12),B,k=.03); [feathers(s,(0,.0,1.71-.05*i),(.13+.045*i,.11+.035*i),9+i,.19,down=.45+.15*i,w=.042,jit=.06,seed=i) for i in range(4)]; s.ell((0,-.225,1.44),(.035,.03,.05),D,k=.008); X['chest']=s
    s=Sculpt(); s.ell((0,.17,1.),(.09,)*3,B); s.tube([(0,.17,1.),(0,.31,.86),(0,.46,.62),(0,.52,.36)],[.10,.16,.14,.03],B,k=.02,n=26,rf=rings(7,.25)); X['abd']=s
    s=Sculpt(); U=dict(a=V(.08,.17,1.66)); ax=V(.35,1,.15)
    s.tube([(.08,.17,1.64),(.36,.21,1.68),(.70,.27,1.70),(1.0,.33,1.92)],[.03,.15,.17,.012],A,k=.02,flat=(ax,14),n=18); s.tube([(.09,.19,1.60),(.34,.27,1.36),(.58,.36,1.10),(.60,.42,.86)],[.03,.20,.20,.05],A,k=.03,flat=(ax,14),n=18); s.tube([(.10,.22,1.5),(.26,.38,1.05),(.34,.50,.60),(.26,.60,.14)],[.03,.15,.10,.02],A,k=.03,flat=(ax,12),n=18)
    for e in ((.96,.33,1.88),(.80,.30,1.60),(.62,.38,1.02),(.40,.44,.80),(.27,.58,.20)): e=V(*e); a=V(.09,.19,1.62); s.tube([a,(a+e)/2+V(0,.01,.02),a+(e-a)*.95],[.013,.009,.004],C,k=.012,n=12)
    ey=[V(.50,.33,1.24),V(.62,.26,1.71)]
    for i,c in enumerate(ey):
        r=.105-.035*i; dd=lambda p,c=c: np.linalg.norm((p-c)*V(1,.35,1),axis=1)
        s.paint(lambda p,dd=dd,r=r:(dd(p)<r)*1.,C); s.paint(lambda p,dd=dd,r=r:(dd(p)<r*.72)*1.,D); s.paint(lambda p,dd=dd,r=r:(dd(p)<r*.36)*1.,C)
    s.paint(lambda p: (np.sin(np.linalg.norm(p-V(.08,.17,1.66),axis=1)*46)>.72)*.6*(np.linalg.norm(p-V(.08,.17,1.66),axis=1)>.45),B); X['wing']=s
    X['uarm']=limb(j['uarmL'],j['farmL'],.075,.055,1.2); X['farm']=limb(j['farmL'],j['handL'],.062,.048,1.3,out=V(1,.3,0)); feathers(X['farm'],V(*j['farmL'])*.45+V(*j['handL'])*.55,(.045,.045),9,.11,down=1.,w=.026,mirror=False,arc=(0,2*np.pi)); X['hand']=claw(j['handL'],r=.046)
    X['thigh']=limb(j['thighL'],j['shinL'],.088,.06,1.25); X['shin']=limb(j['shinL'],j['footL'],.062,.046,1.2); feathers(X['shin'],V(*j['shinL'])*.5+V(*j['footL'])*.5,(.045,.045),9,.12,down=1.,w=.028,mirror=False,arc=(0,2*np.pi)); X['foot']=foot(j['footL'],.05)
    return j, X, dict(c1='5d5a86',c2='b9b4d8',ed='f3ecff',fl='d8cfe0',hn='4a3558',gl='8be9ff',metal=.12,rough=.5,pit=.12,wear=.5,gr='2a2038'), 1.0

@species
def bastillid():
    """armoured isopod - bulwark"""
    j = dict(J0, uarmL=(.36,-.02,1.52), mandL=(.06,-.37,1.62)); X = {}
    s=Sculpt(); h=V(0,-.24,1.72)
    s.ell(h,(.17,.14,.11),A,k=.03); s.tube([(0,-.08,1.68),(0,-.18,1.71)],[.12,.12],B,k=.04,n=5)
    for i in range(3): s.shell(h+V(0,.03+.03*i,.03+.02*i),(.21+.015*i,.18,.13),.014,[(h+V(0,-.09+.07*i,.02),(0,-1,-.35)),(h+V(0,0,-.01),(0,0,-1))],A,k=.008)
    eyes(s,h+V(.115,-.095,-.01),(.042,.03,.022)); maw(s,h+V(0,-.12,-.07),.045,.08); antenna(s,h+V(.07,-.13,.01),[h+V(.18,-.24,.02),h+V(.27,-.24,-.12),h+V(.32,-.32,-.26)],.017,rf=rings(6,.2)); X['head']=s
    s=Sculpt(); chest_base(s,1.22,1.2)
    for i in range(5):
        z=1.26+.105*i; s.shell((0,.06,z),(.43-.018*abs(i-2),.31,.17),.017,[((0,0,z+.0),(0,.25,-1)),((0,-.07,0),(0,-1,.2))],A,k=.008)
        spikes(s,[(.41-.02*abs(i-2),.10,z+.03)],[.075],.024,[(1,.3,-.25)],mirror=True); s.ell((.14,.33,z+.095),(.018,)*3,C,k=.012,mirror=True)
    X['chest']=s
    s=Sculpt(); s.ell((0,.17,1.),(.11,)*3,B)
    for i in range(6): t=i/5; c=V(0,.22+.36*t,.96-.56*t); s.shell(c,(.31-.13*t,.17-.05*t,.15-.03*t),.015,[(c,(0,-.75,-1))],A,k=.008,R=rot(-40*t,0,0)); s.ell(c,(.22-.10*t,.12-.03*t,.10),B,k=.03)
    spikes(s,[(.07,.62,.38)],[.17],.028,[(.35,.9,-.5)],mirror=True); X['abd']=s
    X['uarm']=limb(j['uarmL'],j['farmL'],.115,.08,1.2,n=4); X['farm']=limb(j['farmL'],j['handL'],.095,.072,1.5,n=4,out=V(1,.2,0)); X['farm'].shell(V(*j['farmL'])*.5+V(*j['handL'])*.5+V(.03,0,0),(.13,.15,.20),.013,[(V(*j['farmL'])*.5+V(*j['handL'])*.5+V(.05,0,0),(-1,0,0))],A,k=.01,fx=ribs(6,.05)); X['hand']=claw(j['handL'],r=.066)
    X['thigh']=limb(j['thighL'],j['shinL'],.13,.092,1.2,n=4); X['shin']=limb(j['shinL'],j['footL'],.10,.07,1.25,n=4,out=V(.5,-1,0)); X['foot']=foot(j['footL'],.075)
    return j, X, dict(c1='1f272f',c2='4c5c68',ed='c9d6d2',fl='3b3140',hn='a59a86',gl='b48cff',metal=.4,rough=.42,pit=.7,wear=.75), 1.06

@species
def threnody():
    """orb-weaver - assassin with four spare legs arched off the back"""
    j = dict(J0, head=(0,-.10,1.69), mandL=(.055,-.33,1.66), wingL=(.10,.20,1.52)); X = {}
    s=Sculpt(); h=V(0,-.23,1.76)
    s.ell(h,(.135,.15,.10),A,k=.03); s.tube([(0,-.07,1.69),(0,-.18,1.74)],[.08,.09],B,k=.04,n=5); s.shell(h+V(0,.03,.02),(.165,.17,.125),.014,[(h+V(0,-.05,.0),(0,-1,-.7))],A,k=.012,fx=ribs(7,.05))
    eyes(s,h+V(.042,-.140,.030),(.036,.030,.036),brow=False); eyes(s,h+V(.098,-.108,.052),(.024,.022,.024),brow=False)
    for q in ((.030,-.118,.082),(.074,-.085,.095)): s.ell(h+V(*q),(.015,)*3,D,k=.004,mirror=True)
    s.tube([h+V(.09,-.09,-.03),h+V(.17,-.20,.0),h+V(.17,-.31,-.05),h+V(.12,-.36,-.13)],[.030,.030,.026,.010],A,k=.015,mirror=True,n=14,rf=rings(4,.3))      # palps
    spikes(s,[h+V(.10,.06,.09),h+V(.045,.10,.11),h+V(.13,-.01,.06)],[.17,.13,.10],.022,[(.6,.7,.7),(.25,.9,.7),(.9,.3,.5)],mirror=True); X['head']=s
    s=Sculpt(); m=V(*j['mandL']); s.ell(m+V(.0,-.02,-.02),(.052,.055,.075),A,k=.02); s.tube([m+V(0,-.03,-.06),m+V(.018,-.09,-.13)],[.05,.036],A,n=6,rf=rings(2,.2)); s.tube([m+V(.018,-.09,-.12),m+V(.035,-.12,-.20),m+V(-.012,-.10,-.31)],[.028,.022,.002],C,k=.012,n=14); X['mand']=s
    s=Sculpt(); chest_base(s,.86,.92,.98); star=lambda u:.10*np.abs(np.cos(4*np.arctan2(u[:,0],u[:,2])))**3
    s.shell((0,.07,1.52),(.30,.25,.24),.017,[((0,0,1.42),(0,.2,-1)),((0,-.09,0),(0,-1,.35))],A,k=.012,fx=star); s.shell((.27,.0,1.60),(.13,.15,.11),.012,[((0,0,1.56),(-.2,0,-1))],A,k=.01,mirror=True)
    for i,(x,z) in enumerate(((.13,1.62),(.15,1.50),(.13,1.38))): s.ell((x,.22,z),(.055,.06,.05),B,k=.02,mirror=True)
    spikes(s,[(.31,.02,1.68),(.24,.10,1.72)],[.14,.11],.024,[(.9,.1,.7),(.5,.4,.9)],mirror=True); s.ell((0,-.205,1.42),(.026,.03,.06),D,k=.008); X['chest']=s
    s=Sculpt(); s.ell((0,.17,1.0),(.07,)*3,B); s.tube([(0,.17,1.0),(0,.27,.97)],[.05,.05],B,n=5); c=V(0,.52,.86); R=rot(-28,0,0)
    s.ell(c,(.27,.33,.27),A,k=.03,R=R,fx=lambda u:.035*np.abs(np.sin(6*u[:,1]))**.6); s.shell(c+V(0,.02,.03),(.285,.34,.27),.013,[(c,(0,-.3,-1))],A,k=.01,R=R,fx=lambda u:.05*np.abs(np.sin(7*u[:,1]+1)))
    s.paint(lambda p:((np.abs(p[:,0])<.018+.30*np.abs((p[:,2]-.90)))*(np.abs(p[:,2]-.90)<.17)*(p[:,1]>.62))*1.,D)      # hourglass
    spikes(s,[c+V(.17,.05,.20),c+V(.20,.18,.10),c+V(.09,-.04,.25),c+V(.09,.26,.12)],[.12,.12,.10,.10],.026,[(.6,.2,.9),(.8,.6,.4),(.2,.0,1),(.3,1,.6)],mirror=True)
    for x in (0,.045): s.tube([c+V(x,.25,-.17),c+V(x*1.6,.33,-.24)],[.032,.008],C,k=.012,n=6,mirror=x>0)
    X['abd']=s
    s=Sculpt(); s.ell(j['wingL'],(.06,)*3,B)      # spare legs: they open like a crown in Frenzy
    for a,kn,mid,tip,r in ((V(.10,.21,1.62),V(.46,.34,2.12),V(.80,.22,1.98),V(1.00,.02,1.42),.046),(V(.12,.23,1.50),V(.56,.46,1.72),V(.88,.44,1.42),V(1.00,.32,.86),.044),(V(.10,.23,1.39),V(.44,.52,1.28),V(.68,.58,.92),V(.76,.52,.40),.040)):
        s.ell(a,(r*1.2,)*3,B,k=.02); s.tube([a,a+(kn-a)*.5+V(0,.02,.05),kn],[r*.8,r*1.25,r*.85],A,k=.01,n=14,rf=rings(3,.3)); s.ell(kn,(r*1.05,)*3,A,k=.012); s.tube([kn,(kn+mid)/2+V(.02,0,.02),mid],[r*.8,r*1.0,r*.65],A,k=.01,n=10,rf=rings(2,.3)); s.tube([mid,(mid+tip)/2+V(.05,0,0),tip],[r*.65,r*.5,.003],C,k=.01,n=14)
        spikes(s,[kn+V(0,0,r*.5),mid+V(.01,0,.01)],[.09,.06],.018,[(.2,.3,1),(.9,.1,.6)])
    X['wing']=s
    X['uarm']=limb(j['uarmL'],j['farmL'],.078,.052,1.25,spk=1); X['farm']=limb(j['farmL'],j['handL'],.064,.048,1.35,spk=2,out=V(1,.3,0),spl=.09); X['hand']=claw(j['handL'],r=.047,talon=.2)
    X['thigh']=limb(j['thighL'],j['shinL'],.092,.058,1.3); X['shin']=limb(j['shinL'],j['footL'],.064,.044,1.25,spk=2,out=V(.3,-1,0),spl=.09); X['foot']=foot(j['footL'],.052)
    return j, X, dict(c1='0d0a12',c2='2a2036',ed='c9b8d8',fl='3a2030',hn='d8cdb8',gl='ff2540',metal=.35,rough=.24,pit=.25,wear=.5), 1.0

@species
def cicadon():
    """periodical cicada - war-drummer with resonating flanks and glass wings"""
    j = dict(J0, head=(0,-.09,1.70), wingL=(.12,.19,1.68)); X = {}
    s=Sculpt(); h=V(0,-.22,1.77)
    s.ell(h,(.19,.14,.115),A,k=.03); s.tube([(0,-.06,1.70),(0,-.17,1.75)],[.12,.13],B,k=.04,n=5)
    s.ell(h+V(0,-.10,-.015),(.085,.085,.10),A,k=.02,fx=lambda u:.035*np.abs(np.sin(5.5*u[:,2])))      # ridged brow plate
    eyes(s,h+V(.205,-.035,.025),(.066,.070,.070),brow=False); s.torus(h+V(.180,-.03,.02),.062,.016,(1,-.2,.1),A,k=.012,mirror=True)
    for q in ((0,-.075,.105),(.032,-.045,.115)): s.ell(h+V(*q),(.014,)*3,D,k=.004,mirror=q[0]>0)
    s.shell(h+V(0,.05,.04),(.22,.15,.12),.015,[(h+V(0,0,.02),(0,-.7,-1))],A,k=.012,fx=ribs(8,.05)); spikes(s,[h+V(.12,.08,.10),h+V(0,.09,.14)],[.13,.16],.03,[(.6,.7,.8),(0,.7,1)],mirror=True)
    s.tube([h+V(0,-.15,-.08),h+V(0,-.16,-.18),h+V(0,-.11,-.32)],[.040,.026,.004],C,k=.02,n=12); antenna(s,h+V(.10,-.12,.06),[h+V(.14,-.20,.15),h+V(.17,-.26,.26)],.010); X['head']=s
    s=Sculpt(); chest_base(s,1.10,1.10)
    s.shell((0,.07,1.55),(.38,.29,.235),.018,[((0,0,1.47),(0,.25,-1)),((0,-.10,0),(0,-1,.35))],A,k=.012,fx=lambda u:.07*np.clip(1-np.abs(np.abs(u[:,0])-.32)*5,0,1)+.05*np.abs(np.sin(4*u[:,1]))**.7)
    s.shell((0,.10,1.40),(.31,.25,.16),.016,[((0,0,1.36),(0,.2,-1)),((0,-.03,0),(0,-1,.2))],A,k=.01); s.shell((.33,.0,1.60),(.145,.17,.12),.013,[((0,0,1.555),(-.2,0,-1))],A,k=.01,mirror=True)
    s.torus((.15,-.165,1.44),.052,.014,(.45,-1,.1),C,k=.010,mirror=True); s.ell((.148,-.160,1.44),(.044,.022,.044),D,k=.006,mirror=True)      # drum mouths
    spikes(s,[(.40,.04,1.66)],[.13],.03,[(1,.1,.6)],mirror=True); X['chest']=s
    s=Sculpt(); abd_base(s,(.12,.215,.20,.05),((0,.17,1.0),(0,.33,.86),(0,.50,.62),(0,.58,.32)),7,amp=.20)
    for i in range(3): s.ell((.165-.012*i,.32+.075*i,.86-.105*i),(.052,.060,.036),D,k=.008,mirror=True); s.torus((.172-.012*i,.32+.075*i,.86-.105*i),.056,.012,(1,.15,.1),C,k=.010,mirror=True)
    spikes(s,[(.05,.58,.36)],[.14],.026,[(.3,.8,-.8)],mirror=True); X['abd']=s
    s=Sculpt(); a=V(*j['wingL']); ax=V(.55,1,.10); s.ell(a,(.05,)*3,B)      # long wings held like a cloak
    s.tube([a,(.40,.30,1.66),(.62,.42,1.28),(.60,.52,.72),(.44,.58,.22)],[.03,.12,.19,.17,.02],A,k=.02,flat=(ax,15),n=26); s.tube([a+V(0,.03,-.05),(.27,.36,1.30),(.33,.46,.92),(.28,.50,.62)],[.03,.12,.13,.02],A,k=.02,flat=(ax,14),n=18)
    s.tube([a,(.44,.30,1.70),(.76,.44,1.30),(.74,.53,.72),(.45,.58,.20)],[.026,.024,.018,.012,.004],C,k=.01,n=26)
    for e in ((.70,.47,1.10),(.62,.52,.72),(.50,.55,.42),(.33,.47,.80)): e=V(*e); s.tube([a,(a+e)/2+V(.05,.02,.10),e],[.016,.011,.005],C,k=.010,n=14)
    s.paint(lambda p:((np.sin(p[:,2]*34+p[:,0]*22)>.90)*(np.linalg.norm(p-a,axis=1)>.4))*.6,D); X['wing']=s
    X['uarm']=limb(j['uarmL'],j['farmL'],.092,.066,1.25,spk=1); X['farm']=limb(j['farmL'],j['handL'],.080,.060,1.5,spk=2,out=V(1,.2,0),spl=.09); X['hand']=claw(j['handL'],r=.055)
    X['thigh']=limb(j['thighL'],j['shinL'],.110,.074,1.25); X['shin']=limb(j['shinL'],j['footL'],.078,.054,1.25,spk=1,out=V(.3,-1,0)); X['foot']=foot(j['footL'],.060)
    return j, X, dict(c1='0c2a1e',c2='2c6e48',ed='e8d27a',fl='5a4a22',hn='c9a65a',gl='ff4fd8',metal=.42,rough=.26,pit=.3,wear=.6), 1.03

@species
def akridon():
    """desert locust - vanguard with sprung legs folded above its back"""
    j = dict(J0, head=(0,-.10,1.70), mandL=(.045,-.33,1.60), wingL=(.11,.20,1.40)); X = {}
    s=Sculpt(); h=V(0,-.23,1.80)
    s.ell(h,(.115,.125,.13),A,k=.03); s.tube([h+V(0,-.07,.05),h+V(0,-.115,-.08),h+V(0,-.09,-.20)],[.085,.080,.055],A,k=.04,n=12); s.tube([(0,-.07,1.70),(0,-.18,1.77)],[.09,.10],B,k=.04,n=5)
    for x in (.022,.060): s.tube([h+V(x,-.135,.08),h+V(x*1.15,-.200,-.06),h+V(x*1.3,-.160,-.18)],[.008,.013,.006],C,k=.010,mirror=True,n=10)      # ridged horse face
    eyes(s,h+V(.105,-.050,.065),(.042,.058,.070),brow=False,R=rot(18,0,0)); s.shell(h+V(0,.03,.03),(.135,.145,.145),.013,[(h+V(0,-.02,0),(0,-1,-.45))],A,k=.012)
    s.tube([h+V(0,-.06,.12),h+V(0,.04,.20),h+V(0,.16,.22)],[.030,.034,.004],C,k=.03,n=10,rf=rings(4,.2)); maw(s,h+V(0,-.10,-.21),.035,.06,1); antenna(s,h+V(.045,-.12,.10),[h+V(.10,-.22,.24),h+V(.17,-.25,.42)],.013,rf=rings(8,.2)); X['head']=s
    s=Sculpt(); m=V(*j['mandL']); s.ell(m,(.030,)*3,B); s.tube([m,m+V(.030,-.05,-.03),m+V(-.005,-.085,-.09)],[.032,.036,.006],C,n=10,flat=((0,1,0),1.4)); X['mand']=s
    s=Sculpt(); chest_base(s,1.0,1.0); s.shell((0,.10,1.56),(.31,.33,.24),.018,[((0,0,1.44),(0,.2,-1)),((0,-.10,0),(0,-1,.35))],A,k=.012,fx=lambda u:.10*np.clip(1-np.abs(u[:,0])*3.2,0,1)+.05*np.abs(np.sin(5*u[:,1]))**.6)
    s.tube([(0,-.02,1.79),(0,.18,1.84),(0,.40,1.70),(0,.52,1.50)],[.020,.040,.036,.004],C,k=.03,n=14,rf=rings(6,.25)); s.shell((.28,.0,1.60),(.13,.15,.11),.012,[((0,0,1.56),(-.2,0,-1))],A,k=.01,mirror=True); spikes(s,[(.34,.04,1.66)],[.12],.026,[(1,.1,.7)],mirror=True); X['chest']=s
    s=Sculpt(); abd_base(s,(.10,.175,.150,.035),((0,.17,1.0),(0,.36,.90),(0,.60,.72),(0,.80,.56)),8,amp=.2); s.ell((0,.80,.56),(.045,.06,.045),C,k=.02); X['abd']=s
    s=Sculpt(); a=V(*j['wingL']); ax=V(1,.25,.15); s.ell(a,(.05,)*3,B)
    s.tube([a+V(0,0,.12),(.20,.40,1.34),(.22,.66,1.06),(.16,.92,.74)],[.03,.10,.095,.012],A,k=.015,flat=(ax,9),n=20)      # leathery forewing
    for q in (-.045,.0,.045): s.tube([a+V(.02,0,.12),V(.215,.40,1.34+q),V(.235,.66,1.06+q),V(.165,.90,.76)],[.008,.008,.007,.003],C,k=.006,n=12)
    hip=V(.17,.24,1.02); kn=V(.40,.56,1.98); an=V(.38,.92,.86); d=(kn-hip)/np.linalg.norm(kn-hip)      # the jumping leg
    s.ell(hip,(.070,)*3,B,k=.02); s.tube([a,(a+hip)/2+V(.03,.02,0),hip],[.035,.045,.050],B,k=.02,n=8); s.tube([hip,hip+d*.28,hip+d*.66,kn],[.055,.125,.080,.045],A,k=.012,n=22,flat=((1,-.3,0),1.5),rf=rings(9,.10,2)); s.tube([hip+d*.1+V(.0,-.10,.02),hip+d*.45+V(.0,-.115,.03),kn+V(0,-.03,.02)],[.006,.020,.010],C,k=.012,n=12)
    s.ell(kn,(.058,)*3,A,k=.015); s.tube([kn,(kn+an)/2+V(.02,.04,0),an],[.040,.030,.018],A,k=.010,n=14); s.tube([an,an+V(.02,.08,-.10),an+V(.04,.20,-.14)],[.020,.018,.003],C,n=8,k=.01)
    for i in range(5): t=.22+.16*i; p=kn+(an-kn)*t+V(0,.045,0); spikes(s,[p],[.085-.006*i],.014,[(.2,1,-.35)])
    X['wing']=s
    X['uarm']=limb(j['uarmL'],j['farmL'],.080,.056,1.2); X['farm']=limb(j['farmL'],j['handL'],.066,.050,1.3,spk=2,out=V(1,.3,0),spl=.08); X['hand']=claw(j['handL'],r=.050)
    X['thigh']=limb(j['thighL'],j['shinL'],.120,.066,1.35,spk=1); X['shin']=limb(j['shinL'],j['footL'],.068,.046,1.15,spk=4,out=V(.2,1,0),spl=.07); X['foot']=foot(j['footL'],.056,toe=.24)
    return j, X, dict(c1='3c2f16',c2='94823c',ed='f3e2a4',fl='6a3f22',hn='4a3418',gl='e6ff5a',metal=.10,rough=.38,pit=.35,wear=.6), 1.02

@species
def scarabast():
    """sacred scarab - heavy, sun disc behind the head and a digging rake for a brow"""
    j = dict(J0, head=(0,-.10,1.68), uarmL=(.36,0,1.55)); X = {}
    s=Sculpt(); h=V(0,-.24,1.73)
    s.ell(h,(.17,.14,.095),A,k=.03); s.tube([(0,-.08,1.68),(0,-.18,1.72)],[.12,.13],B,k=.04,n=5)
    s.shell(h+V(0,-.02,.0),(.215,.20,.085),.016,[(h+V(0,0,-.005),(0,.0,-1)),(h+V(0,.06,0),(0,1,0))],A,k=.010,fx=ribs(6,.05))      # shovel brow
    for i in range(3): a=.0+.44*i; o=V(np.sin(a),-np.cos(a),0); spikes(s,[h+V(0,-.02,.01)+o*V(.205,.19,0)],[.115-.012*i],.034,[o+V(0,0,-.10)],mirror=i>0)
    eyes(s,h+V(.135,-.02,-.035),(.034,.036,.026),brow=False); s.ell(h+V(.135,-.015,.05),(.030,.034,.020),D,k=.006,mirror=True); maw(s,h+V(0,-.10,-.085),.045,.07)
    for i in range(3): s.tube([h+V(.15,-.06,-.03),h+V(.23,-.13,-.02+.02*i),h+V(.29,-.17+.03*i,.03+.035*i)],[.012,.011,.016],C,k=.008,mirror=True,n=9)      # fan antennae
    X['head']=s
    s=Sculpt(); chest_base(s,1.22,1.18); pronotum(s,1.20,1.16,fx=lambda u:.045*np.abs(np.sin(7*u[:,0])*np.sin(6*u[:,1]+1))+.06*np.clip(1-np.abs(u[:,0])*4,0,1))
    s.ell((.19,.07,1.765),(.075,.075,.04),A,k=.02,mirror=True); s.ell((.19,.05,1.795),(.030,.030,.018),D,k=.006,mirror=True); spikes(s,[(.45,.02,1.58),(.42,.18,1.58)],[.10,.09],.034,[(1,-.2,.2),(1,.6,.2)],mirror=True)
    c=V(0,.27,1.98); s.torus(c,.235,.026,(0,1,-.12),C,k=.012); s.torus(c,.175,.010,(0,1,-.12),D,k=.006); s.tube([(0,.22,1.68),(0,.27,1.76)],[.060,.040],C,k=.03,n=6)
    for i in range(9): a=(i-4)*.42; o=V(np.sin(a),0,np.cos(a)); spikes(s,[c+o*.25],[.115 if i%2==0 else .070],.026,[o])
    for i in range(4): a=np.pi/4+i*np.pi/2; o=V(np.sin(a),0,np.cos(a)); s.tube([c+o*.07,c+o*.235],[.010,.014],C,k=.010,n=5)
    s.ell(c,(.075,.030,.075),D,k=.010); X['chest']=s
    s=Sculpt(); abd_base(s,(.12,.25,.24,.06)); X['abd']=s
    s=Sculpt(); elytron(s,1.20,.96,ribs(13,.028)); s.tube([(.10,.40,1.60),(.20,.44,1.38),(.12,.47,1.10)],[.010,.018,.006],D,k=.008,n=12); X['wing']=s
    X['uarm']=limb(j['uarmL'],j['farmL'],.112,.080,1.2,spk=1,spl=.08); f=limb(j['farmL'],j['handL'],.098,.074,1.55,out=V(1,.2,0)); a,b=V(*j['farmL']),V(*j['handL'])
    for i in range(4): t=.12+.24*i; spikes(f,[a+(b-a)*t+V(.085,.02,0)],[.15-.012*i],.036,[(1,.05,-.25)])      # digging rake
    X['farm']=f; X['hand']=claw(j['handL'],r=.064)
    X['thigh']=limb(j['thighL'],j['shinL'],.130,.090,1.2,spk=1); X['shin']=limb(j['shinL'],j['footL'],.096,.066,1.25,spk=3,out=V(.6,-.8,0),spl=.08); X['foot']=foot(j['footL'],.072)
    return j, X, dict(c1='4a2c0a',c2='c08a2c',ed='fff0b4',fl='23404a',hn='173a4a',gl='5affc8',metal=.82,rough=.24,pit=.25,wear=.5), 1.07

@species
def phasmora():
    """stick insect - hybrid, a dead tree that has learned to stand"""
    j = dict(J0, chest=(0,.03,1.20), head=(0,-.09,1.94), uarmL=(.24,-.01,1.72), farmL=(.46,.05,1.32), handL=(.56,-.14,.94), marmL=(.17,-.10,1.36), mforL=(.33,-.24,1.10), wingL=(.07,.17,1.66), mandL=(.03,-.26,1.90)); X = {}
    s=Sculpt(); h=V(0,-.19,2.02)
    s.ell(h,(.075,.10,.085),A,k=.03); s.tube([h+V(0,-.05,.02),h+V(0,-.13,-.06),h+V(0,-.13,-.14)],[.060,.045,.022],A,k=.03,n=9,rf=rings(4,.2)); s.tube([(0,-.06,1.90),(0,-.14,1.98)],[.050,.055],B,k=.03,n=5)
    eyes(s,h+V(.068,-.050,.025),(.024,.034,.030),brow=True)
    s.tube([h+V(.03,.0,.06),h+V(.07,.05,.20),h+V(.05,.14,.34),h+V(.11,.20,.50)],[.030,.024,.018,.004],A,k=.025,mirror=True,n=16,rf=rings(7,.3)); s.tube([h+V(.062,.08,.25),h+V(.15,.08,.33),h+V(.19,.05,.43)],[.016,.012,.003],A,k=.015,mirror=True,n=9)      # twig horns
    s.tube([h+V(.16,.08,.35),h+V(.23,.05,.36),h+V(.29,.02,.31)],[.004,.030,.003],D*.35+C*.65,k=.004,mirror=True,n=9,flat=((0,.3,1),5)); antenna(s,h+V(.035,-.09,.06),[h+V(.10,-.26,.16),h+V(.15,-.44,.12)],.009,rf=rings(9,.3)); X['head']=s
    s=Sculpt(); m=V(*j['mandL']); s.tube([m,m+V(.02,-.05,-.05),m+V(-.01,-.06,-.11)],[.020,.018,.003],C,n=8); X['mand']=s
    s=Sculpt(); s.tube([(0,.03,1.12),(0,.0,1.34),(0,.02,1.58),(0,-.03,1.80),(0,-.07,1.92)],[.085,.080,.120,.085,.050],B,k=.03,n=16)
    bark=lambda f,a:(lambda u:a*np.abs(np.sin(f*np.arctan2(u[:,0],u[:,1])+3*np.sin(4*u[:,2])))**.6)
    s.tube([(0,.035,1.18),(0,.01,1.36),(0,.03,1.58),(0,-.02,1.84)],[.095,.095,.140,.075],A,k=.015,n=24,rf=rings(6,.18)); s.shell((0,.03,1.66),(.24,.16,.19),.016,[((0,0,1.62),(0,.2,-1)),((0,-.06,0),(0,-1,.3))],A,k=.012,fx=bark(7,.09))
    s.ell((.215,0,1.72),(.070,)*3,B,k=.03,mirror=True); spikes(s,[(.20,.04,1.80),(.13,.12,1.82),(.05,.17,1.60),(.05,.15,1.40)],[.20,.13,.10,.09],.024,[(.7,.2,1),(.3,.7,.9),(.3,1,.4),(.3,1,.3)],mirror=True)
    s.ell((0,-.125,1.56),(.022,.018,.085),D,k=.008); s.ell((.045,-.105,1.44),(.012,.014,.045),D,k=.006,mirror=True); X['chest']=s
    s=Sculpt(); abd_base(s,(.065,.085,.075,.020),((0,.17,1.0),(0,.38,.80),(0,.62,.62),(0,.92,.54)),8,amp=.3); s.tube([(.02,.90,.54),(.08,1.02,.58),(.06,1.12,.50)],[.018,.012,.003],C,k=.01,mirror=True,n=8); spikes(s,[(.03,.40,.86),(.03,.62,.68)],[.10,.09],.016,[(.3,.3,1),(.3,.4,1)],mirror=True); X['abd']=s
    s=Sculpt(); a=V(*j['wingL']); s.ell(a,(.045,)*3,B)      # a broken crown of branches with a few leaves left
    br=((V(.07,.17,1.66),V(.28,.30,1.98),V(.40,.34,2.24),V(.64,.32,2.44),.036),(V(.08,.19,1.60),V(.42,.36,1.72),V(.70,.38,1.90),V(.94,.30,1.92),.032),(V(.07,.20,1.52),V(.32,.42,1.36),V(.50,.54,1.12),V(.72,.54,.98),.028))
    for p0,p1,p2,p3,r in br:
        s.tube([p0,p1,p2,p3],[r*1.1,r,r*.65,.003],A,k=.012,n=20,rf=rings(8,.28)); q=(p1+p2)/2; s.tube([q,q+V(.02,.06,.13),q+V(.09,.09,.25)],[r*.55,r*.4,.003],A,k=.012,n=9)
        for b in (p3*.55+p2*.45,q+V(.07,.08,.21)): s.tube([b,b+V(.055,-.02,.03),b+V(.13,-.03,-.02)],[.005,.036,.003],D*.30+C*.70,k=.004,n=9,flat=((.2,.3,1),5))
    X['wing']=s
    X['uarm']=limb(j['uarmL'],j['farmL'],.056,.044,1.25,n=4,spk=2,spl=.06); X['farm']=limb(j['farmL'],j['handL'],.050,.040,1.25,n=4,spk=3,out=V(1,.4,0),spl=.08); X['hand']=claw(j['handL'],r=.042)
    X['thigh']=limb(j['thighL'],j['shinL'],.074,.050,1.25,n=4,spk=2,spl=.07); X['shin']=limb(j['shinL'],j['footL'],.054,.040,1.2,n=4,spk=2,out=V(.4,-1,0),spl=.06); X['foot']=foot(j['footL'],.046,toe=.22)
    return j, X, dict(c1='2a2115',c2='71603a',ed='c4c98a',fl='4a3a22',hn='8a9a4a',gl='d8ff8a',metal=.02,rough=.62,pit=.75,wear=.8), 1.06

@species
def scolopex():
    """giant centipede - vanguard, thirty legs and a tail that walks on its own"""
    j = dict(J0, head=(0,-.10,1.72), mandL=(.09,-.27,1.68), marmL=(.25,-.12,1.30), mforL=(.43,-.26,1.08), wingL=(.16,.17,1.46), abd=(0,.15,1.0), tail1=(0,.44,.78), tail2=(0,.80,.52), tail3=(0,1.16,.56)); X = {}
    leg=lambda s,a,o,l,up=.10,r=.020,mir=True: s.tube([a,a+o*l*.45+V(0,0,up),a+o*l*.85+V(0,0,-.02),a+o*l+V(0,0,-l*.45)],[r,r*.95,r*.7,.002],C,k=.008,n=11,mirror=mir,rf=rings(3,.3))
    s=Sculpt(); h=V(0,-.24,1.78)
    s.ell(h,(.155,.155,.080),A,k=.03); s.tube([(0,-.07,1.71),(0,-.19,1.76)],[.10,.11],B,k=.04,n=5); s.shell(h+V(0,.01,.01),(.180,.185,.100),.014,[(h+V(0,0,-.005),(0,-.15,-1))],A,k=.010,fx=ribs(4,.05))
    for q in ((.120,-.085,.030),(.142,-.050,.020),(.105,-.055,.062),(.128,-.020,.050)): s.ell(h+V(*q),(.019,)*3,D,k=.004,mirror=True)
    maw(s,h+V(0,-.12,-.06),.035,.06); antenna(s,h+V(.070,-.13,.04),[h+V(.16,-.30,.14),h+V(.30,-.38,.10),h+V(.42,-.34,-.06)],.017,rf=rings(14,.35)); X['head']=s
    s=Sculpt(); m=V(*j['mandL']); s.ell(m,(.055,)*3,A,k=.02); s.tube([m,m+V(.11,-.06,-.03),m+V(.135,-.20,-.06),m+V(.04,-.30,-.08)],[.055,.062,.046,.030],A,k=.015,n=16,rf=rings(3,.2)); s.tube([m+V(.06,-.285,-.08),m+V(.0,-.34,-.09),m+V(-.065,-.325,-.10)],[.032,.022,.002],C,k=.012,n=10); X['mand']=s      # venom claws
    s=Sculpt(); chest_base(s,.95,1.0,1.0)
    for i in range(5):
        z=1.24+.115*i; w=.25+.055*min(i,3)-.03*(i==4); s.shell((0,.06,z),(w,.225,.125),.016,[((0,0,z-.005),(0,.2,-1)),((0,-.05,0),(0,-1,.2))],A,k=.008)
        if i<4: leg(s,V(w*.86,.12,z+.01),V(.85,.52,.10),.36-.02*i,.09)
    s.shell((.29,.0,1.60),(.13,.15,.11),.012,[((0,0,1.56),(-.2,0,-1))],A,k=.01,mirror=True); spikes(s,[(.05,.24,1.70),(.05,.27,1.50)],[.10,.10],.022,[(.2,1,.6),(.2,1,.4)],mirror=True); X['chest']=s
    def seg(a,b,r,n,l):
        s=Sculpt(); a,b=V(*a),V(*b); d=(b-a); s.ell(a,(r*.8,)*3,B); s.tube([a,(a+b)/2,b],[r*.75,r*.78,r*.7],B,k=.02,n=8)
        for i in range(n):
            t=(i+.5)/n; c=a+d*t; pit=np.degrees(np.arctan2(d[2],d[1])); s.shell(c+V(0,0,.012),(r*1.45,np.linalg.norm(d)/n*.68,r*.95),.013,[(c+V(0,0,-.012),(0,0,-1))],A,k=.008,R=rot(pit,0,0)); leg(s,c+V(r*1.15,0,0),V(1,.12+.25*t,0),l,.11,.021)
        return s
    X['abd']=seg(j['abd'],j['tail1'],.135,3,.34); X['tail1']=seg(j['tail1'],j['tail2'],.125,4,.36); X['tail2']=seg(j['tail2'],j['tail3'],.110,3,.34)
    s=Sculpt(); t=V(*j['tail3']); s.ell(t,(.085,)*3,B); s.shell(t+V(0,.10,.04),(.135,.15,.085),.013,[(t+V(0,0,.02),(0,0,-1))],A,k=.008); s.tube([t,t+V(0,.14,.05)],[.080,.060],B,k=.02,n=5)      # the last pair is a weapon
    s.tube([t+V(.05,.15,.05),t+V(.17,.36,.22),t+V(.20,.56,.44),t+V(.12,.68,.70)],[.042,.044,.030,.003],C,k=.012,mirror=True,n=18,rf=rings(5,.25)); spikes(s,[t+V(.155,.36,.24),t+V(.185,.52,.42)],[.07,.06],.016,[(-1,.2,.4),(-1,.1,.3)],mirror=True); X['tail3']=s
    s=Sculpt(); a=V(*j['wingL']); s.ell(a,(.045,)*3,B)      # long back legs that fan out when it roars
    for i,(e,u) in enumerate(((V(.86,.26,1.98),.26),(V(.98,.34,1.62),.16),(V(.92,.42,1.24),.06))): b=a+V(.02,.02,.08-.09*i); s.tube([b,b+(e-b)*.42+V(0,.06,u*.6),b+(e-b)*.78+V(0,.02,u*.35),e+V(0,-.08,-.12)],[.034,.036,.026,.002],C,k=.010,n=18,rf=rings(5,.28))
    X['wing']=s
    X['uarm']=limb(j['uarmL'],j['farmL'],.086,.060,1.2,n=3,spk=1); X['farm']=limb(j['farmL'],j['handL'],.072,.054,1.35,n=3,spk=3,out=V(1,.3,0),spl=.08); X['hand']=claw(j['handL'],r=.053)
    X['thigh']=limb(j['thighL'],j['shinL'],.104,.070,1.2,n=3,spk=1); X['shin']=limb(j['shinL'],j['footL'],.074,.050,1.2,n=3,spk=2,out=V(.4,-1,0)); X['foot']=foot(j['footL'],.058)
    return j, X, dict(c1='0b1e2a',c2='1d4a58',ed='ffb05a',fl='5a2414',hn='c8601c',gl='ff7a2a',metal=.35,rough=.26,pit=.25,wear=.45), 1.02

@species
def lampyra():
    """firefly - hybrid lamp-bearer under a hooded shield"""
    j = dict(J0, head=(0,-.09,1.70), mandL=(.035,-.30,1.66), wingL=(.09,.19,1.64), abd=(0,.17,1.02)); X = {}
    s=Sculpt(); h=V(0,-.22,1.76)
    s.ell(h,(.115,.105,.105),B,k=.03); s.tube([(0,-.06,1.70),(0,-.16,1.74)],[.075,.085],B,k=.04,n=5); eyes(s,h+V(.088,-.055,.005),(.062,.062,.070),brow=False)
    s.shell(h+V(0,-.03,-.01),(.085,.105,.105),.012,[(h+V(0,-.04,0),(0,1,0))],A,k=.012); maw(s,h+V(0,-.10,-.075),.028,.05,1); antenna(s,h+V(.035,-.10,.06),[h+V(.12,-.24,.12),h+V(.25,-.30,.04),h+V(.33,-.26,-.12)],.015,rf=serr(16,.5))
    s.shell(h+V(0,.09,.03),(.265,.285,.205),.016,[(h+V(0,.10,.045),(0,-.30,-1)),(h+V(0,.22,0),(0,1,-.2))],A,k=.012,fx=lambda u:.035*np.abs(np.sin(4*np.arctan2(u[:,0],-u[:,1])))**.7)      # hood
    s.paint(lambda p:(np.abs(np.hypot(p[:,0],(p[:,1]+.10)*.9)-.075)<.032)*(p[:,2]>1.86)*1.,D*.6+C*.4); X['head']=s
    s=Sculpt(); chest_base(s,.92,.95); s.shell((0,.06,1.55),(.30,.24,.21),.016,[((0,0,1.48),(0,.25,-1)),((0,-.09,0),(0,-1,.35))],A,k=.012,fx=ribs(5,.04)); s.shell((.28,.0,1.60),(.14,.16,.12),.013,[((0,0,1.56),(-.2,0,-1))],A,k=.01,mirror=True)
    s.shell((.30,.0,1.545),(.145,.165,.10),.011,[((0,0,1.51),(-.2,0,-1))],A,k=.01,mirror=True)
    for i in range(3): s.ell((0,-.175+.012*i,1.45-.075*i),(.060-.010*i,.022,.022),D,k=.010)
    X['chest']=s
    s=Sculpt(); s.ell((0,.17,1.02),(.085,)*3,B,k=.02); path=((0,.17,1.02),(0,.36,.92),(0,.58,.70),(0,.68,.40)); s.tube(path[:2],[.10,.18],A,k=.02,n=8,rf=rings(2,.2))      # the lantern
    s.tube([(0,.32,.94),(0,.48,.82),(0,.64,.58),(0,.68,.36)],[.17,.225,.200,.030],D,k=.02,n=26,rf=rings(5,.13))
    for i in range(4): t=i/3; c=V(0,.38+.27*t,.90-.40*t); s.torus(c,.215-.035*abs(i-1),.020,(0,.62,-.78),A,k=.012)
    s.tube([(0,.46,1.05),(0,.72,.84),(0,.86,.52),(0,.80,.32)],[.030,.075,.065,.005],A,k=.02,n=16,flat=((0,.8,.6),2.2)); spikes(s,[(.03,.69,.38)],[.14],.022,[(.3,.3,-1)],mirror=True); X['abd']=s
    s=Sculpt(); a=V(*j['wingL']); ax=V(.55,1,.10); s.ell(a,(.045,)*3,B)
    s.tube([a,(.30,.32,1.54),(.40,.46,1.16),(.30,.62,.74)],[.03,.115,.125,.012],A,k=.015,flat=(ax,8),n=22,rf=rings(1,.0)); s.tube([a+V(.02,-.01,0),(.40,.29,1.56),(.525,.44,1.15),(.34,.62,.72)],[.010,.015,.012,.004],C,k=.010,n=16)
    s.tube([a+V(0,.02,-.03),(.46,.42,1.62),(.74,.56,1.44),(.94,.66,1.06)],[.02,.115,.130,.015],B*.6+A*.4,k=.006,flat=((.35,1,.35),15),n=18)      # under-wing
    for q in (-.06,0,.06): s.tube([a+V(0,.02,-.03),V(.46,.42,1.62+q),V(.74,.56,1.44+q),V(.90,.64,1.12)],[.010,.008,.007,.003],C,k=.006,n=12)
    X['wing']=s
    X['uarm']=limb(j['uarmL'],j['farmL'],.080,.058,1.2); X['farm']=limb(j['farmL'],j['handL'],.068,.052,1.4,spk=1,out=V(1,.3,0),spl=.10); X['farm'].ell(V(*j['farmL'])*.5+V(*j['handL'])*.5+V(.065,0,0),(.018,.030,.075),D,k=.008); X['hand']=claw(j['handL'],r=.049)
    X['thigh']=limb(j['thighL'],j['shinL'],.096,.064,1.25); X['shin']=limb(j['shinL'],j['footL'],.068,.048,1.2,spk=1,out=V(.3,-1,0)); X['foot']=foot(j['footL'],.054)
    return j, X, dict(c1='17131c',c2='41303c',ed='ff7a5c',fl='6a2a34',hn='c8584a',gl='d6ff3a',metal=.18,rough=.34,pit=.2,wear=.75), 1.0

@species
def odonax():
    """emperor dragonfly - assassin, four blades of glass and a needle for a tail"""
    j = dict(J0, head=(0,-.08,1.72), mandL=(.04,-.29,1.64), wingL=(.07,.17,1.62), abd=(0,.15,1.02), tail1=(0,.40,.98), tail2=(0,.76,.92), tail3=(0,1.12,.92)); X = {}
    s=Sculpt(); h=V(0,-.21,1.79)
    s.ell(h,(.10,.09,.10),A,k=.03); s.tube([(0,-.06,1.71),(0,-.15,1.77)],[.045,.055],B,k=.04,n=5); eyes(s,h+V(.078,-.030,.045),(.092,.100,.105),brow=False,R=rot(0,-18,0))      # all eye
    s.tube([h+V(0,-.115,.10),h+V(0,-.125,.0),h+V(0,-.11,-.10)],[.020,.040,.045],A,k=.02,n=9,rf=rings(3,.2)); s.shell(h+V(0,.06,.02),(.125,.075,.125),.012,[(h+V(0,.055,0),(0,-1,0))],A,k=.012); maw(s,h+V(0,-.085,-.12),.035,.06,1); spikes(s,[h+V(.03,.08,.13)],[.15],.020,[(.35,.9,.7)],mirror=True); X['head']=s
    s=Sculpt(); m=V(*j['mandL']); s.ell(m,(.028,)*3,B); s.tube([m,m+V(.05,-.05,-.04),m+V(.02,-.09,-.10),m+V(-.03,-.09,-.13)],[.028,.030,.020,.003],C,n=11); X['mand']=s
    s=Sculpt(); chest_base(s,.88,.95); s.ell((0,.09,1.52),(.215,.205,.215),A,k=.02)
    for i in range(3): s.tube([(.10+.05*i,-.09+.09*i,1.70),(.205+.012*i,-.01+.09*i,1.54),(.16,.04+.08*i,1.36)],[.008,.017,.006],C if i!=1 else D,k=.010,mirror=True,n=11)      # racing stripes
    s.shell((.265,.0,1.60),(.115,.14,.10),.012,[((0,0,1.56),(-.2,0,-1))],A,k=.01,mirror=True); spikes(s,[(.30,.02,1.665)],[.15],.022,[(.8,.5,.7)],mirror=True); s.ell((.05,.25,1.66),(.045,.05,.045),C,k=.02,mirror=True); X['chest']=s
    def seg(a,b,r0,r1):
        s=Sculpt(); a,b=V(*a),V(*b); d=b-a; s.ell(a,(r0*.85,)*3,B); s.tube([a,(a+b)/2,b],[r0,(r0+r1)*.46,r1],A,k=.012,n=18,rf=rings(2,.22)); s.tube([a+d*.12+V(0,0,r0*.92),(a+b)/2+V(0,0,r0*.86),b-d*.12+V(0,0,r1*.9)],[.004,.013,.004],D,k=.008,n=9); return s
    X['abd']=seg(j['abd'],j['tail1'],.105,.070); X['tail1']=seg(j['tail1'],j['tail2'],.070,.058); X['tail2']=seg(j['tail2'],j['tail3'],.058,.056)
    s=Sculpt(); t=V(*j['tail3']); s.tube([t,t+V(0,.16,.01),t+V(0,.30,.0)],[.056,.066,.040],A,k=.015,n=12,rf=rings(3,.2)); s.ell(t,(.05,)*3,B); s.tube([t+V(.03,.28,.01),t+V(.10,.40,.05),t+V(.07,.56,.03),t+V(.01,.62,.0)],[.026,.026,.018,.002],C,k=.012,mirror=True,n=14); s.tube([t+V(0,.28,-.02),t+V(0,.46,-.08)],[.022,.002],C,n=6,k=.012); X['tail3']=s
    s=Sculpt(); a=V(*j['wingL']); s.ell(a,(.05,)*3,B)
    for z0,e,w,up in ((.03,V(1.16,.44,2.06),.125,V(0,.25,1)),(-.05,V(1.06,.62,1.50),.155,V(0,.30,1))):
        b=a+V(0,.03,z0); d=e-b; L=d/np.linalg.norm(d); up=up-L*(up@L); up=up/np.linalg.norm(up); ax=np.cross(L,up)
        s.tube([b,b+d*.30-up*w*.30,b+d*.72-up*w*.12,e],[.022,w*.82,w,.030],A,k=.004,flat=(ax,17),n=20); s.tube([b+up*.02,b+d*.35+up*w*.50,b+d*.75+up*w*.86,e+up*.01],[.024,.018,.013,.004],C,k=.008,n=18)      # leading spar
        for q in (-.75,-.35,.15): s.tube([b,b+d*.40+up*w*q,b+d*(.92-.1*abs(q))+up*w*q*.9],[.012,.008,.003],C,k=.006,n=12)
        c=b+d*.86+up*w*.55; s.paint(lambda p,c=c,L=L:((np.abs((p-c)@L)<.055)*(np.linalg.norm(p-c,axis=1)<.10))*1.,D)
    X['wing']=s
    X['uarm']=limb(j['uarmL'],j['farmL'],.070,.050,1.2); X['farm']=limb(j['farmL'],j['handL'],.060,.046,1.3,spk=3,out=V(1,.4,0),spl=.08); X['hand']=claw(j['handL'],r=.045)
    X['thigh']=limb(j['thighL'],j['shinL'],.086,.056,1.3); X['shin']=limb(j['shinL'],j['footL'],.060,.042,1.2,spk=3,out=V(.3,-1,0),spl=.07); X['foot']=foot(j['footL'],.050)
    return j, X, dict(c1='0a1c4a',c2='1f6fb0',ed='c8f4ff',fl='28324a',hn='123048',gl='4aa8ff',metal=.55,rough=.20,pit=.12,wear=.45), 1.0

@species
def miteling():
    """swarm grunt: one rigid low-poly mesh for MultiMesh rendering"""
    s=Sculpt(); s.ell((0,.03,.34),(.15,.17,.15),A,k=.03); s.ell((0,.26,.36),(.17,.21,.15),A,k=.03,fx=lambda u:.06*np.abs(np.sin(9*u[:,1])))
    s.ell((0,-.20,.38),(.11,.10,.09),A,k=.03); s.ell((.06,-.27,.41),(.028,)*3,D,k=.004,mirror=True)
    s.tube([(.04,-.27,.35),(.10,-.38,.33),(.02,-.46,.31)],[.028,.026,.004],C,mirror=True,n=8); s.tube([(.03,-.26,.45),(.08,-.34,.60),(.14,-.46,.62)],[.012,.009,.004],C,mirror=True,n=7); s.tube([(0,.05,.45),(0,.10,.60),(0,.20,.70)],[.05,.03,.004],C,n=7,k=.03)
    for y,o in((-.10,-.22),(.05,.05),(.18,.30)): s.tube([(.09,y,.32),(.27,y+o*.5,.50),(.40,y+o,.24),(.44,y+o*1.2,.01)],[.042,.038,.030,.012],A,k=.015,mirror=True,n=10)
    return None, dict(body=s), dict(c1='3a2218',c2='5a3420',ed='c98f4a',fl='3a2018',hn='32221a',gl='ff7a2a',metal=.3,rough=.35,pit=.4), 1.

if __name__ == '__main__':
    import blend, bpy
    name = sys.argv[1]; size = int(sys.argv[2]) if len(sys.argv)>2 else 1024; t0=time.time()
    j, X, pal, scale = SP[name](); blend.reset(); rigid = j is None
    if not rigid:
        X['hips'] = hips_part(j, scale)
        if 'marm' not in X:
            r=.045; X['marm']=limb(j['marmL'],j['mforL'],r,.034,1.2); m=V(*j['mforL']); s=Sculpt(); s.ell(m,(.032,)*3,B); s.tube([m,m+V(.02,-.10,-.06),m+V(-.03,-.20,-.05)],[.036,.034,.02],A,n=9); [s.tube([m+V(-.025,-.18,-.05),m+V(-.05+dx,-.26,-.05),m+V(-.07+dx,-.29,-.10)],[.017,.014,.002],C,n=7) for dx in(-.03,.02)]; X['mfor']=s
    from concurrent.futures import ThreadPoolExecutor
    names = list(X); vox = lambda n: .0045 if n in('head','mand','hand','foot','farm','mfor') else .0055
    with ThreadPoolExecutor(2) as ex: ms = list(ex.map(lambda n: X[n].mesh(.0045 if rigid else vox(n)), names))
    parts = [(n,*m, 1150 if rigid else TRI[n]) for n,m in zip(names,ms)]; print(name,'sculpted',sum(len(m[1]) for m in ms),'tris',round(time.time()-t0),'s',flush=True)
    lows = blend.bake(parts, pal, size, f'../assets/bugs/{name}'); print(name,'baked',round(time.time()-t0),'s',flush=True)
    sided = {'mand','uarm','farm','hand','marm','mfor','wing','thigh','shin','foot'}; objs=[]
    for n,o in lows.items():
        if rigid: objs.append(o); continue
        for bn, ob in ([(n+'L',o),(n+'R',blend.mirror(o,n+'R'))] if n in sided else [(n,o)]):
            g=ob.vertex_groups.new(name=bn); g.add(range(len(ob.data.vertices)),1.0,'REPLACE'); objs.append(ob)
    blend.sel(*objs); 
    if len(objs)>1: bpy.ops.object.join()
    body=bpy.context.view_layer.objects.active; body.name=name; out=[body]
    if not rigid:
        ad=bpy.data.armatures.new('rig'); arm=bpy.data.objects.new('rig',ad); bpy.context.scene.collection.objects.link(arm); blend.sel(arm); bpy.ops.object.mode_set(mode='EDIT')
        def pos(b): 
            return V(*j[b]) if b in j else (V(*j[b[:-1]+'L'])*V(-1,1,1) if b.endswith('R') else None)
        order=[b for b in PAR if b in X or b in('mand','wing')]
        for b in order:
            for q in (('L','R') if b in sided else ('',)):
                e=ad.edit_bones.new(b+q); p=pos(b+q); e.head=p; e.tail=p+V(0,0,.1); pr=PAR[b]
                if pr: e.parent=ad.edit_bones[pr+q if pr in sided else pr]
        bpy.ops.object.mode_set(mode='OBJECT'); body.parent=arm; md=body.modifiers.new('a','ARMATURE'); md.object=arm; out=[body,arm]
    blend.export(out, f'../assets/bugs/{name}.glb'); print(name,'done tris',len(body.data.polygons),round(time.time()-t0),'s')
