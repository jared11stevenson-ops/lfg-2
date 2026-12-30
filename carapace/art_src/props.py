"""Weapons, armour, mutations and arena architecture. usage: python props.py <group> [size]
Weapons: grip at origin, blade along +Z, edge towards -Y. Armour: authored around the bone it hangs from."""
import sys, time, numpy as np
from sculpt import *
IT = {}; GR = {}
def item(group, tris):
    def d(f): IT[f.__name__] = (f, tris); GR.setdefault(group,[]).append(f.__name__); return f
    return d
def haft(s, a, b, r=.018, wraps=9, pom=True):
    s.tube([(0,0,a),(0,0,b)],[r,r*1.1,r],C,n=6); s.tube([(0,0,-.13),(0,0,.13)],[r*1.25,r*1.25],B,k=.004,n=30,rf=rings(wraps,.22))
    if pom: s.ell((0,0,a),(r*1.9,)*3,A,k=.01); s.torus((0,0,a+.03),r*1.4,.008,m=A)
def blade(s, pts, w, th=.010, m=A):   # double-tapered blade in the YZ plane
    s.tube(pts, w, m, k=.006, flat=((1,0,0), w[1]/th*.9 if len(w)>1 else 5), n=26)

# ---------------------------------------------------------------- weapons
@item('weapons',1700)
def mandible_greatblade():
    s=Sculpt(); haft(s,-.24,.22); blade(s,[(0,0,.22),(0,-.03,.6),(0,-.02,1.05),(0,-.17,1.42)],[.07,.10,.115,.004]); s.tube([(0,.03,.24),(0,.05,.7),(0,.02,1.15)],[.018,.026,.008],C,k=.012,n=16,rf=rings(8,.2))
    spikes=[(.42,.10),(.62,.12),(.84,.13),(1.05,.10)]
    for z,l in spikes: s.tube([(0,-.06,z),(0,-.10-l*.4,z+.04),(0,-.09-l*.6,z+.13)],[.035,.024,.003],A,k=.02,flat=((1,0,0),2.5),n=9)
    s.tube([(0,.16,.19),(0,.05,.20),(0,-.07,.20),(0,-.18,.27)],[.004,.03,.034,.004],C,k=.02,n=14); s.ell((0,0,.22),(.032,.036,.036),D,k=.006); return s
@item('weapons',1300)
def stinger_pike():
    s=Sculpt(); haft(s,-.75,.85,.017); blade(s,[(0,0,.84),(0,0,1.0),(0,0,1.18),(0,0,1.52)],[.03,.065,.05,.002],.016)
    for q in(-1,1): s.tube([(0,0,.86),(0,q*.12,.92),(0,q*.15,1.10)],[.024,.02,.002],C,k=.012,n=10)
    s.torus((0,0,.80),.026,.012,m=A); s.torus((0,0,.74),.024,.010,m=A); s.ell((0,0,.98),(.022,.03,.05),D,k=.004); s.tube([(0,0,-.74),(0,0,-.92)],[.024,.002],A,n=6)
    s.tube([(0,.02,.78),(.02,.08,.6),(-.01,.07,.42)],[.02,.012,.003],B,n=9); return s
@item('weapons',1700)
def geode_maul():
    s=Sculpt(); haft(s,-.42,.86,.021,11); s.box((0,0,.88),(.10,.20,.115),A,rd=.03,k=.02)
    for q in(-1,1): s.box((0,q*.19,.88),(.125,.035,.14),A,rd=.015); s.torus((0,q*.13,.88),.115,.016,(0,1,0),C)
    rng=np.random.default_rng(3)
    for i in range(12): a=rng.normal(size=3); a[1]=-abs(a[1])-.9; a/=np.linalg.norm(a); o=V(rng.uniform(-.06,.06),-.21,.88+rng.uniform(-.07,.07)); s.tube([o,o+a*rng.uniform(.06,.15)],[.032,.022,.004],D,k=.004,n=4)
    s.tube([(0,.2,.88),(0,.32,.9)],[.05,.004],C,k=.02,n=6); s.tube([(0,0,.98),(0,0,1.12)],[.03,.003],A,k=.02,n=5); return s
@item('weapons',1500)
def thorn_axe():
    s=Sculpt(); haft(s,-.38,.80,.019); 
    c=V(0,.10,.72); s.shell(c,(.03,.37,.37),.009,[((0,-.10,0),(0,1,0)),(c,(0,.5,1)),(c+V(0,0,-.13),(0,.25,-1))],A,k=.01); blade(s,[(0,-.04,.70),(0,-.18,.72),(0,-.29,.70)],[.05,.10,.13],.014)
    s.tube([(0,-.23,.98),(0,-.32,.72),(0,-.20,.44)],[.004,.022,.004],A,k=.01,flat=((1,0,0),2),n=16); s.tube([(0,.0,.72),(0,.14,.74),(0,.24,.66)],[.045,.034,.003],C,k=.02,n=9)
    for z in(.60,.68,.76): s.torus((0,0,z),.026,.009,m=C)
    s.ell((0,-.05,.71),(.03,.03,.03),D,k=.004); return s
@item('weapons',1100)
def wing_katana():
    s=Sculpt(); haft(s,-.24,.17,.016); blade(s,[(0,0,.17),(0,.015,.5),(0,.055,.85),(0,.15,1.24)],[.034,.036,.036,.003],.006); s.tube([(0,.03,.2),(0,.045,.5),(0,.085,.85),(0,.15,1.18)],[.006,.007,.006,.002],C,k=.004,n=20)
    s.ell((0,0,.17),(.062,.075,.012),A,k=.006); s.torus((0,0,.17),.062,.008,m=C)
    for z in(.32,.46,.60,.74): s.ell((0,.012+z*.02,z),(.012,.009,.022),D,k=.003)
    return s
@item('weapons',1100)
def reaper_sickle():
    s=Sculpt(); haft(s,-.20,.26,.016); s.tube([(0,0,.25),(0,-.12,.50),(0,-.36,.58),(0,-.56,.42),(0,-.60,.22)],[.03,.05,.058,.04,.002],A,k=.012,flat=((1,0,0),4.5),n=26)
    for t in((-.10,.40),(-.22,.50),(-.36,.50),(-.47,.42)): s.tube([(0,*t),(0,t[0]-.005,t[1]-.09)],[.022,.002],C,k=.012,n=5)
    s.tube([(0,0,.26),(0,.10,.33),(0,.14,.44)],[.026,.018,.002],C,n=8); s.ell((0,0,.27),(.026,)*3,D,k=.004); return s
@item('weapons',1500)
def censer_mace():
    s=Sculpt(); haft(s,-.32,.62,.018); s.ell((0,0,.74),(.10,.10,.115),D,k=.01)
    for i in range(6):
        a=i*np.pi/3; x=V(np.cos(a),np.sin(a),0); s.tube([(0,0,.60),x*.12+V(0,0,.66),x*.135+V(0,0,.78),(0,0,.90)],[.016,.02,.02,.012],A,k=.008,n=14); s.tube([x*.12+V(0,0,.74),x*.24+V(0,0,.77)],[.026,.002],C,k=.012,n=5)
    s.tube([(0,0,.88),(0,0,1.05)],[.03,.002],A,k=.015,n=5); s.torus((0,0,.60),.04,.014,m=A); return s
@item('weapons',1500)
def tide_trident():
    s=Sculpt(); haft(s,-.62,.74,.018); s.tube([(0,-.17,.82),(0,0,.76),(0,.17,.82)],[.022,.034,.022],A,n=12)
    for y,h in((-.17,1.18),(0,1.32),(.17,1.18)): blade(s,[(0,y,.80),(0,y*1.05,.95),(0,y*1.0,h-.10),(0,y*.9,h)],[.022,.030,.032,.002],.012); s.tube([(0,y,h-.13),(0,y+.055*(1 if y>=0 else -1),h-.17)],[.016,.002],C,k=.01,n=5)
    s.ell((0,0,.77),(.034,.034,.034),D,k=.004); s.torus((0,0,.68),.026,.010,m=C); return s

# ---------------------------------------------------------------- relics: each cut from one of the four titans
@item('relics',2000)
def stump_ram():
    s=Sculpt(); haft(s,-.40,.62,.021); s.tube([(0,-.30,.78),(0,-.12,.80),(0,.12,.80),(0,.28,.79)],[.175,.150,.150,.165],B,k=.02,n=26,rf=rings(9,.12))
    for i in range(7):
        a=i*2*np.pi/7; x=V(np.cos(a),0,np.sin(a)); s.tube([x*.12+V(0,-.26,.79),x*.17+V(0,-.36,.79),x*.13+V(0,-.45,.79+.03*(i%2))],[.045,.034,.003],A,k=.025,n=9)
        s.tube([x*.13+V(0,.10,.79),x*.17+V(0,.0,.79),x*.13+V(0,-.18,.79)],[.012,.026,.010],A,k=.015,n=12)
    for r in(.13,.09,.05): s.torus((0,.285,.79),r,.010,(0,1,0),C)
    s.ell((0,.28,.79),(.032,.03,.032),D,k=.004); s.ell((0,-.31,.79),(.085,.05,.085),D,k=.006)
    for a in(0,2.1,4.2): s.tube([(.02*np.cos(a),.02*np.sin(a),.66),(.05*np.cos(a),.05*np.sin(a),.52),(.024*np.cos(a+1),.024*np.sin(a+1),.36)],[.020,.014,.003],B,k=.012,n=12)
    return s
@item('relics',2000)
def jaw_glaive():
    s=Sculpt(); haft(s,-.62,.66,.019); s.tube([(0,.02,.62),(0,-.10,.86),(0,-.11,1.16),(0,.06,1.44)],[.050,.074,.058,.003],A,k=.012,flat=((1,0,0),3.4),n=28)
    for z,y,l in((.78,-.10,.13),(.94,-.145,.16),(1.10,-.135,.13),(1.24,-.085,.09)): s.tube([(0,y+.02,z),(0,y-l*.6,z+.03),(0,y-l,z+.10)],[.032,.022,.002],A,k=.018,flat=((1,0,0),2.2),n=9)
    s.tube([(0,.03,.66),(0,.16,.78),(0,.20,.94)],[.036,.026,.002],A,k=.014,flat=((1,0,0),2),n=12); s.ell((0,0,.67),(.040,.046,.040),D,k=.006); s.torus((0,0,.60),.032,.013,m=C); s.torus((0,0,.55),.026,.009,m=C)
    s.tube([(0,0,-.60),(0,.02,-.72),(0,.0,-.84)],[.026,.018,.002],A,k=.01,n=8); return s
@item('relics',2000)
def night_lash():   # a whip caught mid-swing: plates on a glowing cord, narrowing to a barb
    s=Sculpt(); haft(s,-.20,.20,.019); P=[(0,.02*np.sin(t*5)*t+.20*t*t*(-1),.20+1.36*t) for t in np.linspace(0,1,12)]
    s.tube(P,[.020,.012,.006],D,k=.003,n=34)
    for i in range(1,11):
        a=np.array(P[i]); b=np.array(P[i+1]) if i<11 else a; w=.046-.0026*i; s.tube([tuple(a-(b-a)*.30),tuple(a+(b-a)*.12),tuple(a+(b-a)*.42)],[w*.75,w,w*.35],A,k=.004,flat=((1,0,0),1.7),n=9)
        if i%2: s.tube([tuple(a),tuple(a+V(0,.055+w*.6,-.03))],[w*.5,.002],C,k=.008,n=5); s.tube([tuple(a),tuple(a+V(0,-.055-w*.6,-.03))],[w*.5,.002],C,k=.008,n=5)
    e=np.array(P[-1]); s.tube([tuple(e-V(0,-.03,.08)),tuple(e),tuple(e+V(0,-.09,.12))],[.018,.030,.002],A,k=.006,flat=((1,0,0),2.4),n=10)
    s.ell((0,0,.20),(.050,.050,.022),A,k=.006); [s.tube([(0,0,.20),(0,k*.08,.22),(0,k*.11,.30)],[.022,.015,.002],C,k=.008,n=8) for k in(1,-1)]; return s
@item('relics',2000)
def queens_scythe():
    s=Sculpt(); haft(s,-.50,.82,.019); s.tube([(0,.05,.80),(0,-.12,.98),(0,-.40,1.00),(0,-.66,.80),(0,-.78,.50)],[.055,.090,.082,.052,.002],A,k=.012,flat=((1,0,0),4.6),n=34)
    s.tube([(0,-.06,.90),(0,-.36,.93),(0,-.60,.76)],[.018,.022,.006],D,k=.006,n=20)
    for y,z in((-.16,1.04),(-.32,1.06),(-.48,.98)): s.tube([(0,y,z-.02),(0,y+.02,z+.09)],[.026,.002],C,k=.014,n=6)
    for k in(-1,0,1): s.tube([(0,.03,.80),(k*.05,.13,.92),(k*.08,.16,1.08+.05*(k==0))],[.030,.020,.002],A,k=.014,n=11)
    s.ell((0,.02,.82),(.046,.052,.052),D,k=.006); s.torus((0,0,.73),.032,.013,m=C); s.torus((0,0,.67),.026,.009,m=C); return s

# ---------------------------------------------------------------- armour: three sets. origin = bone head
def _pauldron(sty):
    s=Sculpt(); n={'bark':3,'bronze':3,'amber':2}[sty]
    for i in range(n): s.shell((.05+.03*i,.0,.02-.055*i),(.17-.012*i,.17,.13),.013,[((0,0,.015-.06*i),(-.35,0,-1)),((-.03,0,0),(-1,0,0))],A,k=.006)
    s.torus((.045,0,.03),.165,.010,(-.35,0,1),C)
    if sty=='bark':
        for y in(-.08,.0,.08): s.tube([(.09,y,.12),(.16,y*1.3,.21),(.17,y*1.4,.31-abs(y))],[.035,.024,.003],C,k=.02,n=9)
    if sty=='bronze':
        s.tube([(-.02,.0,.15),(.02,.02,.24),(.02,-.10,.30)],[.03,.03,.004],A,k=.02,flat=((1,0,0),1.6),n=10); [s.ell((.115,y,.09),(.016,)*3,C,k=.003) for y in(-.07,0,.07)]
    if sty=='amber':
        for i,(y,l) in enumerate(((-.07,.17),(.02,.26),(.09,.15),(.05,.12))): s.tube([(.07+.02*i,y,.10),(.12+.03*i,y*1.4,.12+l)],[.04,.03,.004],D,k=.004,n=5)
    return s
def _plate(sty):
    s=Sculpt()
    s.shell((0,0,.42),(.30,.27,.24),.014,[((0,-.06,0),(0,1,.1)),((0,0,.30),(0,0,-1)),((0,0,.56),(0,-.3,1))],A,k=.008)
    for i in range(3): s.shell((0,.0,.26-.075*i),(.27-.02*i,.245-.012*i,.11),.012,[((0,-.05,0),(0,1,0)),((0,0,.22-.075*i),(0,0,-1))],A,k=.006)
    s.tube([(-.24,-.11,.55),(0,-.245,.50),(.24,-.11,.55)],[.012,.02,.012],C,k=.008,n=14); s.tube([(-.25,.0,.05),(0,-.25,.03),(.25,.0,.05)],[.022,.028,.022],B,k=.006,n=14)
    if sty=='bark': [s.tube([(x,-.22,.44),(x*1.6,-.27,.30),(x*.8,-.25,.14)],[.02,.024,.006],C,k=.02,mirror=True,n=10) for x in(.06,.13)]
    if sty=='bronze':
        s.ell((0,-.27,.40),(.075,.03,.075),A,k=.01); s.torus((0,-.285,.40),.062,.010,(0,1,0),C); s.ell((0,-.295,.40),(.03,.018,.03),D,k=.004)
        for q in(1,): s.tube([(.06,-.27,.44),(.15,-.24,.52),(.20,-.18,.46)],[.012,.018,.003],C,k=.01,mirror=True,n=10)
    if sty=='amber':
        s.ell((0,-.265,.40),(.055,.05,.10),D,k=.004); [s.tube([(.05*i,-.255+.02*i,.42-.03*i),(.05*i+.05,-.31+.03*i,.50-.05*i)],[.028,.004],D,k=.004,mirror=True,n=4) for i in(1,2,3)]
    s.tube([(0,-.22,.0),(0,-.24,-.12),(0,-.20,-.30)],[.10,.11,.09],B,k=.01,flat=((0,1,.1),7),n=10); return s
def _helm(sty):
    """sits on the brow, open faced so each species' own head still reads"""
    s=Sculpt(); c=V(0,-.13,.06)
    s.shell(c,(.20,.20,.17),.013,[(c+V(0,0,.05),(0,-.35,-1))],A,k=.008); s.tube([c+V(-.19,.03,.06),c+V(0,-.19,.055),c+V(.19,.03,.06)],[.016,.022,.016],C,k=.008,n=14)
    s.tube([c+V(.17,-.05,.05),c+V(.185,-.10,-.06),c+V(.13,-.16,-.13)],[.035,.045,.006],A,k=.012,flat=((1,-.5,0),3),mirror=True,n=10)
    if sty=='bark': [s.tube([c+V(.09+.04*i,-.05+.08*i,.13),c+V(.17+.05*i,-.03+.12*i,.26),c+V(.15+.09*i,-.05+.14*i,.42-.07*i)],[.034,.026,.003],C,k=.02,mirror=True,n=11) for i in(0,1)]
    if sty=='bronze':
        for i in range(13): t=i/12; a=V(0,-.17+.36*t,.10+.10*np.sin(np.pi*(t*.8+.1))); s.tube([c+a,c+a*V(1,1.2,1)+V(0,.05,.17)],[.022,.016,.004],B,k=.006,n=5)
        s.tube([c+V(0,-.19,.07),c+V(0,-.05,.19),c+V(0,.17,.12)],[.02,.028,.02],A,k=.01,n=12)
    if sty=='amber': [s.tube([c+V(x,-.10+abs(x)*.6,.12),c+V(x*1.8,-.10+abs(x)*.9,.16+l)],[.034,.026,.004],D,k=.004,n=5) for x,l in((0,.24),(.07,.18),(-.07,.18),(.13,.11),(-.13,.11))]
    return s
def _greave(sty):
    """origin at the knee; shin runs roughly (.01,.29,-.36)"""
    s=Sculpt(); e=V(.01,.29,-.36); u=e/np.linalg.norm(e); f=V(0,-1,-.75)/1.25
    s.tube([u*.05+f*.03,u*.20+f*.045,u*.38+f*.03],[.10,.098,.075],A,k=.01,n=12,rf=rings(3,.16)); s.custom(lambda p:np.linalg.norm(p-u*np.clip(p@u,-.2,.7)[:,None],axis=1)-.070,V(-.15,-.1,-.5),V(.15,.45,.15),np.zeros(4),op='s',k=.006)
    s.custom(lambda p:-((p-u*.1)@f)-.02,V(-.2,-.0,-.6),V(.2,.6,.2),np.zeros(4),op='s',k=.006); s.ell(f*.09+V(0,0,.02),(.065,.04,.075),A,k=.012)
    if sty=='bark': s.tube([f*.11+V(0,0,.05),f*.20+V(0,0,.10),f*.21+V(0,0,.21)],[.03,.022,.003],C,k=.015,n=8)
    if sty=='bronze': s.torus(f*.125+V(0,0,.02),.04,.009,f,C); s.tube([u*.08+f*.12,u*.34+f*.10],[.012,.010],C,k=.008,n=6)
    if sty=='amber': [s.tube([f*.10+u*t,f*.20+u*(t-.08)],[.03,.004],D,k=.004,n=4) for t in(0,.11,.22)]
    return s
for st in('bark','bronze','amber'):
    for pc,fn,t in(('pauldron',_pauldron,900),('plate',_plate,1500),('helm',_helm,1200),('greave',_greave,600)):
        IT[f'{st}_{pc}']=(lambda fn=fn,st=st:fn(st),t); GR.setdefault('armour',[]).append(f'{st}_{pc}')

# ---------------------------------------------------------------- mutations (living upgrades)
@item('mutations',1000)
def titan_horn():
    s=Sculpt(); c=V(0,-.16,.16); s.shell(c,(.11,.11,.07),.012,[(c,(0,0,-1))],A); s.tube([c,c+V(0,-.12,.20),c+V(0,-.20,.42),c+V(0,-.12,.66)],[.07,.058,.042,.003],C,k=.03,n=22,rf=rings(10,.14)); [s.tube([c+V(.03,-.10,.15+.1*i),c+V(.10,-.14,.24+.1*i)],[.022,.002],C,k=.012,mirror=True,n=5) for i in(0,1)]; return s
@item('mutations',1100)
def antler_crown():
    s=Sculpt(); c=V(0,-.10,.16); s.tube([c+V(.05,0,0),c+V(.19,-.02,.16),c+V(.22,-.12,.38),c+V(.10,-.22,.52)],[.045,.04,.03,.003],C,k=.02,mirror=True,n=18,rf=rings(7,.1)); [s.tube([c+V(*a),c+V(*b)],[.026,.002],C,k=.015,mirror=True,n=5) for a,b in(((.20,-.05,.22),(.34,-.02,.34)),((.22,-.11,.36),(.33,-.13,.50)),((.17,-.02,.13),(.08,-.10,.24)))]; s.ell(c+V(0,-.08,.02),(.035,.03,.045),D,k=.006); return s
@item('mutations',1400)
def thorn_ridge():
    s=Sculpt()
    for i in range(6): z=.60-.10*i; y=.27+.03*np.sin(i*.6); s.tube([(0,y,z),(0,y+.13,z+.08),(0,y+.17-.01*i,z+.22-.02*i)],[.045,.032,.003],C,k=.02,n=9); s.tube([(.10,y-.03,z-.03),(.17,y+.07,z+.03),(.19,y+.10,z+.12)],[.032,.022,.002],C,k=.015,mirror=True,n=8)
    s.tube([(0,.24,.64),(0,.29,.35),(0,.24,.03)],[.03,.05,.03],A,k=.02,n=14,rf=rings(6,.25)); return s
@item('mutations',1500)
def geode_back():
    s=Sculpt(); rng=np.random.default_rng(8); s.ell((0,.25,.42),(.20,.08,.24),A,k=.03)
    for i in range(20): x,z=rng.uniform(-.17,.17),rng.uniform(.22,.62); l=.10+.24*np.exp(-((x/.1)**2+((z-.45)/.15)**2))*rng.uniform(.6,1.2); s.tube([(x,.27,z),(x*1.9,.29+l,z+(z-.36)*.7)],[.036,.030,.003],D,k=.003,n=4)
    return s
@item('mutations',900)
def scythe_tail():
    s=Sculpt(); s.tube([(0,.36,-.42),(0,.54,-.52),(0,.80,-.42),(0,.98,-.16)],[.06,.055,.045,.03],A,k=.015,n=22,rf=rings(7,.25)); s.tube([(0,.96,-.18),(0,1.10,.04),(0,1.02,.32),(0,.84,.46)],[.03,.07,.06,.002],C,k=.02,flat=((1,0,0),4),n=18); return s
@item('mutations',900)
def ember_gland():
    s=Sculpt(); s.ell((0,.40,-.40),(.15,.17,.19),D,k=.02); [s.tube([(np.sin(a)*.05,.30,-.22),(np.sin(a)*.17,.42-.17*np.cos(a),-.38),(np.sin(a)*.06,.46,-.62)],[.02,.026,.006],A,k=.01,n=12) for a in np.arange(5)*2*np.pi/5+.3]; s.tube([(0,.46,-.58),(0,.52,-.74)],[.04,.004],C,k=.02,n=5); return s

# ---------------------------------------------------------------- arena kit
def grain(a,f): return lambda p,M: a*np.sin(p[:,0]*f+3*np.sin(p[:,2]*f*.37))*np.sin(p[:,1]*f*.9+2)*np.sin(p[:,2]*f*1.1+1)
def chips(a,seed=1):
    r=np.random.default_rng(seed); W=r.normal(size=(9,3))*3.2; ph=r.uniform(0,6,9)
    def fn(p,M): n=sum(np.sin(p@w+q) for w,q in zip(W,ph))/9; return a*(np.abs(n)*2-.6)
    return fn
@item('stone',2600)
def colosseum_bay():
    """4 m wide arch bay with podium wall and a tier above; tiles round the ring"""
    s=Sculpt(); s.box((0,.5,1.25),(2.02,.5,1.25),A,rd=.05); s.box((0,.42,2.58),(2.04,.62,.12),A,rd=.04,k=.03); s.box((0,.42,.14),(2.04,.64,.16),A,rd=.05,k=.03)
    for x in(-1.0,1.0): s.box((x,-.02,1.25),(.62,.06,.72),A,rd=.03,k=.02); s.torus((x,-.08,1.35),.36,.05,(0,1,0),A); s.ell((x,-.08,1.35),(.16,.09,.2),C,k=.03); s.tube([(x-.12,-.08,1.45),(x-.32,-.14,1.6),(x-.22,-.18,1.85)],[.05,.04,.01],C,k=.02,n=8); s.tube([(x+.12,-.08,1.45),(x+.32,-.14,1.6),(x+.22,-.18,1.85)],[.05,.04,.01],C,k=.02,n=8)
    s.box((0,1.1,4.0),(2.02,.35,1.5),A,rd=.04,k=.02)
    for x in(-1.0,1.0): s.box((x,1.0,3.6),(.62,.6,.75),np.zeros(4),op='s',rd=.02); s.custom(lambda p,x=x:np.hypot(p[:,0]-x,p[:,2]-4.35)-.62,V(x-.65,.3,3.7),V(x+.65,1.7,5.0),np.zeros(4),op='s')
    for x in(-2.0,0,2.0): s.tube([(x,.72,2.7),(x,.72,5.2)],[.17,.15],A,n=5); s.box((x,.72,2.8),(.24,.22,.12),A,rd=.03); s.box((x,.72,5.2),(.25,.24,.12),A,rd=.03)
    s.box((0,.95,5.5),(2.04,.62,.16),A,rd=.04,k=.02); [s.tube([(x,.5,5.6),(x,.42,5.95),(x,.52,6.25)],[.13,.09,.01],C,k=.05,n=8) for x in(-1.4,0,1.4)]
    s.disp(chips(.022)); return s
@item('stone',1300)
def broken_column():
    s=Sculpt(); s.box((0,0,.15),(.62,.62,.15),A,rd=.05); s.torus((0,0,.36),.44,.10,m=A); s.custom(lambda p:np.hypot(p[:,0],p[:,1])-.40-.022*np.abs(np.sin(8*np.arctan2(p[:,1],p[:,0]))),V(-.45,-.45,.3),V(.45,.45,2.9),A)
    s.custom(lambda p:(2.45+.5*p[:,0]+.25*np.sin(p[:,1]*7)-p[:,2]),V(-.5,-.5,2.),V(.5,.5,3.),np.zeros(4),op='s',k=.03); s.custom(lambda p:np.maximum(np.abs(p[:,2]-1.3-.2*p[:,0])-.02,np.hypot(p[:,0],p[:,1])-.5),V(-.5,-.5,1.1),V(.5,.5,1.5),np.zeros(4),op='s'); s.disp(chips(.018,2)); return s
@item('stone',900)
def boulder():
    s=Sculpt(); r=np.random.default_rng(5); s.ell((0,0,.35),(.8,.65,.5),A,k=.05); s.ell((.45,.2,.25),(.45,.5,.35),A,k=.05)
    for i in range(9): n=r.normal(size=3); n[2]=abs(n[2]); n/=np.linalg.norm(n); o=r.uniform(.50,.62); s.custom(lambda p,n=n,o=o:o-(p-V(0,0,.2))@n,V(-1.2,-1,-.3),V(1.2,1,1.2),np.zeros(4),op='s',k=.03)
    s.disp(chips(.02,4)); return s
@item('stone',1500)
def brazier():
    s=Sculpt(); s.box((0,0,.08),(.34,.34,.08),A,rd=.03); s.tube([(0,0,.1),(0,0,.55),(0,0,1.05)],[.22,.11,.20],A,n=12,rf=rings(4,.15)); s.shell((0,0,1.42),(.46,.46,.38),.045,[((0,0,1.36),(0,0,1))],A,k=.02); s.torus((0,0,1.36),.44,.05,m=C)
    for i in range(4): a=i*np.pi/2+.78; x=V(np.cos(a),np.sin(a),0); s.tube([x*.40+V(0,0,1.2),x*.62+V(0,0,1.42),x*.55+V(0,0,1.78)],[.05,.045,.006],C,k=.02,n=9)
    r=np.random.default_rng(2); [s.ell((*r.uniform(-.22,.22,2),1.32+r.uniform(0,.08)),(.11,.1,.08),D,k=.01) for _ in range(11)]; return s
@item('stone',2200)
def beetle_gate():
    """champion's gate: a colossal beetle skull set in the wall"""
    s=Sculpt(); s.box((0,.7,1.9),(2.02,.45,1.9),A,rd=.06); s.box((0,.5,1.35),(1.05,.9,1.35),np.zeros(4),op='s',rd=.05); s.custom(lambda p:np.hypot(p[:,0],(p[:,2]-2.6)*.9)-1.05,V(-1.1,-.4,2.),V(1.1,1.4,3.9),np.zeros(4),op='s')
    s.box((0,1.0,1.7),(1.1,.05,1.7),B,rd=.02); [s.tube([(x,.75,0),(x,.75,3.4)],[.045,.045],C,n=4) for x in(-.75,-.25,.25,.75)]; [s.tube([(-1.05,.75,z),(1.05,.75,z)],[.04,.04],C,n=4) for z in(.7,1.5,2.3)]
    h=V(0,.1,4.25); s.ell(h,(.95,.65,.62),C,k=.08); s.ell(h+V(.48,-.42,.05),(.26,.3,.24),np.zeros(4),op='s',mirror=True,k=.05); s.ell(h+V(.46,-.22,.05),(.13,.13,.13),D,k=.01,mirror=True)
    s.tube([h+V(.45,-.3,-.35),h+V(1.25,-.55,-.7),h+V(1.35,-.75,-1.7),h+V(.75,-.75,-2.35)],[.26,.22,.17,.02],C,k=.06,mirror=True,n=20,rf=rings(9,.08)); [s.tube([h+V(*a),h+V(*b)],[.11,.01],C,k=.05,mirror=True,n=5) for a,b in(((1.33,-.66,-1.1),(.95,-.7,-1.15)),((1.25,-.75,-1.75),(.85,-.75,-1.65)))]
    s.tube([h+V(0,-.35,.4),h+V(0,-.8,.95),h+V(0,-.75,1.7)],[.28,.19,.02],C,k=.1,n=14,rf=rings(6,.1)); s.disp(chips(.02,6)); return s
@item('flora',1200)
def giant_mushroom():
    s=Sculpt(); s.tube([(0,0,0),(.08,.05,1.0),(-.02,0,2.0)],[.24,.15,.19],B,n=16); s.shell((-.02,0,1.95),(.95,.95,.55),.05,[((0,0,2.0),(0,0,-1))],A,k=.02); s.ell((-.02,0,2.05),(.86,.86,.10),D,k=.05,fx=lambda u:.12*np.abs(np.sin(14*np.arctan2(u[:,1],u[:,0]))))
    r=np.random.default_rng(1); [s.ell(V(-.02,0,1.95)+V(.93*np.cos(a)*np.sin(b),.93*np.sin(a)*np.sin(b),.55*np.cos(b)),(.09,.09,.05),C,k=.03) for a,b in zip(r.uniform(0,6.3,14),r.uniform(.1,1.2,14))]; s.torus((.0,0,1.55),.2,.05,m=B,k=.04); return s
@item('flora',700)
def grass_blades():
    s=Sculpt(); r=np.random.default_rng(4)
    for i in range(7): a=r.uniform(0,6.3); x=V(np.cos(a),np.sin(a),0); h=r.uniform(1.3,2.7); s.tube([x*.12,x*.22+V(0,0,h*.55),x*(.45+.18*h)+V(0,0,h*.95),x*(.8+.25*h)+V(0,0,h*.82)],[.07,.085,.06,.004],A,flat=(x,5),n=14)
    return s
@item('flora',1300)
def root_arch():
    s=Sculpt(); r=np.random.default_rng(6)
    for i in range(5): o=r.uniform(-.22,.22,(4,3)); s.tube([V(-1.9,0,-.1)+o[0],V(-1.2,.1,1.7)+o[1],V(.4,.0,2.3)+o[2],V(1.8,-.1,-.1)+o[3]],[.26,.19,.17,.24],A,k=.06,n=22)
    for i in range(7): t=r.uniform(-1.3,1.1); s.tube([(t,0,2.0-.25*t*t),(t+.1,r.uniform(-.3,.3),1.4),(t+.2,r.uniform(-.4,.4),.9)],[.05,.03,.006],B,k=.04,n=9)
    s.disp(chips(.025,7)); return s
@item('flora',1300)
def amber_cluster():
    s=Sculpt(); r=np.random.default_rng(11); s.ell((0,0,.05),(.7,.6,.25),A,k=.08)
    for i in range(10): a=r.uniform(0,6.3); l=r.uniform(.5,1.7)*(1-.03*i); t=r.uniform(.1,.55); d=V(np.cos(a)*np.sin(t),np.sin(a)*np.sin(t),np.cos(t)); o=V(np.cos(a),np.sin(a),0)*r.uniform(0,.4); s.tube([o,o+d*l*.8,o+d*l],[.16,.13,.01],D,k=.004,n=6)
    return s
@item('flora',1500)
def rib_bones():
    s=Sculpt(); s.tube([(0,-2.0,.25),(0,0,.5),(0,2.0,.2)],[.12,.2,.1],C,n=26,rf=rings(9,.35))
    for i in range(5): y=-1.4+.7*i; h=1.9-.35*abs(i-2); s.tube([(.1,y,.45),(.95,y,.7+h*.4),(1.0,y+.1,h),(.45,y+.15,h+.45)],[.10,.10,.08,.01],C,k=.05,mirror=True,n=16)
    s.disp(chips(.012,3)); return s

# ---------------------------------------------------------------- one wall per region. 4 m wide, ledge for the crowd at 2.7 m
@item('timber',2600)
def log_bay():
    s=Sculpt(); r=np.random.default_rng(21); xs=np.linspace(-1.85,1.85,9)
    for i,x in enumerate(xs): h=2.45+r.uniform(-.12,.16); s.tube([(x,.30+r.uniform(-.05,.05),-.1),(x+r.uniform(-.05,.05),.26,1.2),(x,.32,h)],[.27,.235,.225],A,k=.02,n=9,rf=lambda t,q=r.uniform(0,6):1+.045*np.sin(17*t+q))
    s.box((0,.75,2.58),(2.02,.55,.11),B,rd=.05,k=.03); [s.tube([(-2.05,-.02,z),(-.7,-.08,z+.10),(.6,-.05,z-.08),(2.05,-.02,z)],[.075,.09,.08,.075],C,k=.03,n=16) for z in(.62,1.75)]
    for x,z,q in((-1.35,1.18,.36),(-1.05,.92,.26),(.85,1.32,.40),(1.25,1.02,.28),(1.55,2.05,.24)): s.ell((x,-.02,z),(q,q*.9,.085),D,k=.02); s.ell((x,.02,z+.05),(q*.96,q*.86,.075),B,k=.03)
    for x,l in((-2.0,1),(0,-1)): s.tube([(x,.75,2.5),(x+.12*l,.72,3.9),(x+.75,.80,5.0),(x+1.3,.78,5.35)],[.24,.19,.13,.05],A,k=.05,n=18,rf=rings(9,.05)); s.tube([(x+2.0,.75,2.5),(x+1.85,.78,4.0),(x+1.25,.72,5.1),(x+.6,.8,5.65)],[.22,.17,.12,.03],A,k=.05,n=18,rf=rings(8,.05))
    for i in range(12): x=r.uniform(-1.8,1.8); z=r.uniform(4.4,5.3); s.tube([(x,.75,z),(x+.05,.68,z-.4),(x-.03,.7,z-r.uniform(.7,1.3))],[.04,.03,.006],B,k=.02,n=7)
    s.disp(chips(.028,9)); return s
@item('bone',2800)
def bone_bay():
    s=Sculpt(); r=np.random.default_rng(31); s.box((0,.55,1.0),(2.02,.42,1.05),A,rd=.12,k=.05); s.box((0,.72,2.42),(2.02,.55,.20),A,rd=.08,k=.05)
    s.tube([(-2.1,.05,2.62),(-1.7,.02,2.60),(0,.0,2.52),(1.7,.02,2.60),(2.1,.05,2.62)],[.24,.17,.13,.17,.24],C,k=.03,n=20)
    for x in(-1.55,-.52,.52,1.55): s.tube([(x,.10,-.1),(x*1.02,-.16,1.2),(x*1.02,-.02,2.6),(x*1.0,.50,4.2),(x*.94,.95,5.5),(x*.86,.70,6.2)],[.15,.17,.155,.13,.09,.012],C,k=.03,n=24,rf=rings(5,.05))
    for x,z,q in((-1.04,1.12,.42),(1.04,.92,.46)):
        s.ell((x,.02,z),(q,q*.8,q*.86),C,k=.05); s.ell((x,-.12,z-q*.62),(q*.55,q*.6,q*.42),C,k=.08)
        for e in(-1,1): s.ell((x+e*q*.42,-.30,z+.05),(q*.25,q*.36,q*.27),np.zeros(4),op='s',k=.03); s.ell((x+e*q*.40,-.10,z+.05),(q*.12,)*3,D,k=.01); s.tube([(x+e*q*.55,.0,z+q*.5),(x+e*q*1.05,-.12,z+q*.95),(x+e*q*.95,-.22,z+q*1.5)],[.10,.075,.008],C,k=.04,n=9)
        s.tube([(x-.16,-.30,z-q*.8),(x,-.42,z-q*1.0),(x+.16,-.30,z-q*.8)],[.03,.05,.03],C,k=.02,n=7)
    for i in range(16): x=r.uniform(-1.9,1.9); z=r.uniform(.1,2.2); a=r.uniform(-.5,.5); s.tube([(x-.22,.12,z-a*.2),(x+.22,.12,z+a*.2)],[.05,.05],C,k=.03,n=3)
    for i in range(7): z=3.0+.42*i; s.ell((0,.90+.02*i,z),(.20-.012*i,.16,.15),C,k=.03); s.tube([(0,.85,z),(.34-.03*i,.80,z+.13)],[.06,.01],C,k=.03,n=5,mirror=True)
    s.disp(chips(.022,12)); return s
@item('cavern',2600)
def cave_bay():
    s=Sculpt(); r=np.random.default_rng(41); s.box((0,.75,1.25),(2.02,.45,1.3),A,rd=.2,k=.1)
    for i in range(15): x=r.uniform(-1.9,1.9); z=r.uniform(.0,2.1); q=r.uniform(.28,.55); s.ell((x,.34+r.uniform(-.08,.12),z),(q,q*.6,q*.8),A,k=.10)
    s.box((0,.72,2.56),(2.02,.6,.14),A,rd=.08,k=.08)
    for x,z,q in((-1.45,1.55,.55),(-.75,1.05,.40),(.65,1.80,.50),(1.35,1.25,.62),(.10,.70,.34)):
        s.shell((x,-.05,z),(q,q*.85,q*.42),.045,[((x,-.05,z),(0,0,-1))],A,k=.03); s.ell((x,-.05,z+.02),(q*.88,q*.74,.05),D,k=.02,fx=lambda u:.12*np.abs(np.sin(11*np.arctan2(u[:,1],u[:,0])))); s.ell((x,.12,z-.12),(q*.3,q*.4,.22),B,k=.08)
    for x,h in((-2.0,3.4),(-1.0,1.1),(0.1,2.9),(1.05,1.5),(2.0,3.4)): s.tube([(x,.85,2.5),(x+.05,.85,2.6+h*.5),(x-.03,.9,2.6+h)],[.30,.19,.02 if h<3 else .24],A,k=.08,n=14,rf=lambda t,q=x:1+.12*np.sin(21*t+q))
    for x,l in((-1.5,1.3),(-.55,1.8),(.6,1.5),(1.5,1.1)): s.tube([(x,.9,6.0),(x,.88,6.0-l*.6),(x+.03,.9,6.0-l)],[.26,.13,.01],A,k=.06,n=10)
    s.box((0,.95,6.05),(2.04,.5,.22),A,rd=.14,k=.12)
    for x,z in((-.35,3.0),(1.55,3.1),(-1.5,3.2)): s.tube([(x,.6,2.6),(x+.04,.55,z)],[.05,.04],B,k=.02,n=6); s.shell((x+.04,.55,z),(.24,.24,.20),.03,[((0,0,z),(0,0,-1))],C,k=.02); s.ell((x+.04,.55,z+.01),(.2,.2,.03),D,k=.01)
    s.disp(chips(.04,14)); return s

# ---------------------------------------------------------------- habitats: one training station per region, a nest and a feeding bowl
@item('station',2200)
def ram_post():
    """a stump someone has been headbutting for years"""
    s=Sculpt(); s.tube([(0,0,-.1),(.02,0,.35),(0,.03,1.2),(.05,0,2.15)],[.62,.46,.40,.43],A,k=.04,n=22,rf=lambda t:1+.05*np.sin(23*t))
    for i in range(6): a=i*1.05; o=V(np.cos(a),np.sin(a),0); s.tube([o*.35+V(0,0,.35),o*.75+V(0,0,.10),o*1.15+V(0,0,-.08)],[.17,.12,.03],A,k=.08,n=9)
    for z in(.82,.94,1.06,1.18,1.30): s.torus((.01,.015,z),.43,.055,m=B,k=.012)
    s.ell((0,-.40,1.62),(.24,.13,.24),np.zeros(4),op='s',k=.06); s.ell((.20,-.36,1.45),(.14,.12,.14),np.zeros(4),op='s',k=.05)
    s.tube([(-.95,.05,1.86),(0,.0,1.92),(.95,.05,1.84)],[.11,.14,.11],A,k=.04,n=12); [s.tube([(x,.05,1.85),(x*1.12,.02,2.15),(x*1.05,-.12,2.5)],[.10,.075,.01],C,k=.03,n=10,rf=rings(4,.15)) for x in(-.92,.92)]
    s.torus((.05,0,2.15),.36,.03,m=C); s.shell((.05,0,2.05),(.30,.30,.16),.03,[((0,0,2.10),(0,0,1))],A,k=.02); s.ell((.0,-.30,2.02),(.07,.05,.07),D,k=.01); s.disp(chips(.016,51)); return s
@item('station',2400)
def bone_gauntlet():
    """two leaning ribs and a skull on a chain that swings back"""
    s=Sculpt(); s.tube([(-1.25,.1,-.1),(-1.15,0,1.5),(-.55,0,2.75),(0,0,3.02)],[.22,.17,.14,.12],C,k=.05,n=20,rf=rings(7,.08)); s.tube([(1.25,-.1,-.1),(1.15,0,1.5),(.55,0,2.75),(0,0,3.02)],[.22,.17,.14,.12],C,k=.05,n=20,rf=rings(7,.08))
    s.torus((0,0,3.0),.17,.06,(0,1,0),B,k=.02)
    for i in range(6): s.torus((0,0,2.78-.17*i),.085,.026,(1,0,0) if i%2 else (0,1,0),C,k=.004)
    h=V(0,0,1.42); s.ell(h,(.42,.46,.40),C,k=.06); s.ell(h+V(0,-.34,-.20),(.24,.26,.20),C,k=.10); s.ell(h+V(.18,-.38,.04),(.12,.16,.13),np.zeros(4),op='s',mirror=True,k=.03); s.ell(h+V(.17,-.27,.04),(.055,)*3,D,k=.01,mirror=True)
    s.tube([h+V(.34,0,.14),h+V(.74,-.10,.36),h+V(.78,-.30,.72)],[.12,.085,.008],C,k=.04,mirror=True,n=12,rf=rings(5,.12)); [s.tube([h+V(x,-.55,-.28),h+V(x,-.60,-.46)],[.04,.006],C,n=4,k=.02) for x in(-.12,-.04,.04,.12)]
    for x in(-1.2,1.2): s.ell((x,0,.05),(.42,.38,.24),A,k=.10); [s.torus((x*(1-.03*i),0,.72+.09*i),.21,.03,m=B,k=.01) for i in range(3)]
    s.disp(chips(.012,52)); return s
@item('station',2600)
def lantern_spring():
    """warm water in a ring of stones, lit from below"""
    s=Sculpt(); r=np.random.default_rng(53)
    for i in range(13): a=TAU_*i/13; q=r.uniform(.24,.36); s.ell((1.32*np.cos(a),1.32*np.sin(a),.10+r.uniform(-.03,.06)),(q,q*.9,q*.72),A,k=.07)
    s.custom(lambda p:np.maximum(np.hypot(p[:,0],p[:,1])-1.24,np.abs(p[:,2]-.17-.010*np.sin(16*np.hypot(p[:,0],p[:,1])))-.035),V(-1.3,-1.3,.05),V(1.3,1.3,.30),D)
    for x,y,q in((.45,.35,.30),(-.5,-.25,.24),(-.1,.62,.20)): s.custom(lambda p,x=x,y=y,q=q:np.maximum(np.maximum(np.hypot(p[:,0]-x,p[:,1]-y)-q,np.abs(p[:,2]-.225)-.018),-(np.abs(np.arctan2(p[:,1]-y,p[:,0]-x)-.6)-.22)*np.hypot(p[:,0]-x,p[:,1]-y)),V(x-q-.05,y-q-.05,.15),V(x+q+.05,y+q+.05,.30),B)
    s.tube([(1.15,.75,.1),(1.22,.80,1.1),(.92,.62,1.75)],[.13,.085,.06],B,k=.05,n=14); s.shell((.90,.60,1.72),(.52,.52,.34),.04,[((0,0,1.74),(0,0,-1))],A,k=.02); s.ell((.90,.60,1.76),(.46,.46,.06),D,k=.03,fx=lambda u:.12*np.abs(np.sin(9*np.arctan2(u[:,1],u[:,0]))))
    s.tube([(-1.1,.9,.1),(-1.16,.95,.55)],[.07,.05],B,k=.03,n=6); s.shell((-1.16,.95,.54),(.26,.26,.20),.03,[((0,0,.55),(0,0,-1))],A,k=.02); s.ell((-1.16,.95,.56),(.22,.22,.04),D,k=.02); s.disp(chips(.012,53)); return s
@item('station',2400)
def wind_rings():
    """three resin hoops to jump through, each higher than the last"""
    s=Sculpt()
    for x,y,h,q in((-1.35,.35,1.05,.52),(0,-.15,1.55,.56),(1.35,.35,2.10,.60)):
        s.tube([(x,y,-.1),(x+.03,y+.02,h*.4),(x,y,h-q)],[.15,.09,.075],A,k=.03,n=12,rf=rings(5,.12)); s.torus((x,y,h),q,.055,(.25,1,0),C,k=.02); s.torus((x,y,h),q*.86,.022,(.25,1,0),D,k=.006)
        for k in range(5): a=k*TAU_/5+.3; o=V(np.cos(a),0,np.sin(a)); s.tube([V(x,y,h)+o*q,V(x,y,h)+o*(q+.17)],[.045,.006],C,k=.02,n=5)
        s.ell((x,y,.03),(.36,.36,.13),A,k=.08); s.tube([(x+q*.7,y-.05,h-q*.72),(x+q*.95,y-.06,h-q*1.2),(x+q*.85,y-.02,h-q*1.7)],[.012,.06,.004],B,k=.01,n=10,flat=((0,1,0),5))
    s.disp(chips(.008,54)); return s
@item('station',1800)
def nest():
    """a woven bower with a leaf roof"""
    s=Sculpt(); r=np.random.default_rng(55)
    for i in range(9): z=.06+.055*i; q=.86+.10*np.sin(i*.42); s.torus((0,0,z),q,.075,(.05*np.sin(i*2.1),.05*np.cos(i*2.1),1),A if i%2 else C,k=.012)
    s.custom(lambda p:np.maximum(np.maximum(np.abs(p[:,0])-.42,p[:,1]+.35),np.abs(p[:,2]-.55)-.28),V(-.5,-1.2,.2),V(.5,-.3,.9),np.zeros(4),op='s',k=.05); s.ell((0,.05,.08),(.80,.78,.14),B,k=.05)
    for a in(.5,1.35,2.2,2.95): o=V(np.cos(a),np.sin(a),0); s.tube([o*.88+V(0,0,.1),o*.95+V(0,0,.95),o*.35+V(0,.1,1.72)],[.05,.045,.03],C,k=.02,n=14)
    for a,l in((.35,1),(1.1,1.1),(1.85,1.1),(2.6,1),(3.15,.8)): o=V(np.cos(a),np.sin(a),0); s.tube([V(0,.15,1.80),o*.65*l+V(0,.05,1.62),o*1.25*l+V(0,0,1.02)],[.05,.40,.01],B,k=.02,n=16,flat=(o*.45+V(0,0,.9),9))
    s.tube([(0,.12,1.75),(0,-.35,1.72),(0,-.52,1.50)],[.03,.02,.012],C,k=.01,n=9); s.ell((0,-.52,1.38),(.085,.085,.11),D,k=.01); return s
@item('station',1100)
def nectar_bowl():
    s=Sculpt(); s.shell((0,0,.42),(.62,.62,.38),.05,[((0,0,.40),(0,0,1))],A,k=.02,fx=lambda u:.05*np.abs(np.sin(4*np.arctan2(u[:,1],u[:,0])))); s.torus((0,0,.40),.60,.045,m=C,k=.02); s.custom(lambda p:np.maximum(np.hypot(p[:,0],p[:,1])-.55,np.abs(p[:,2]-.33)-.03),V(-.6,-.6,.25),V(.6,.6,.42),D)
    for i in range(3): a=i*TAU_/3; o=V(np.cos(a),np.sin(a),0); s.tube([o*.35+V(0,0,.18),o*.60+V(0,0,.06),o*.72+V(0,0,-.05)],[.09,.075,.04],C,k=.03,n=8)
    r=np.random.default_rng(56); [s.ell((*r.uniform(-.28,.28,2),.38),(.10,.10,.09),B,k=.01) for _ in range(5)]; return s
TAU_=2*np.pi

PAL = dict(
 station=dict(c1='4c3a28',c2='8a6a44',ed='e8cfa0',fl='6f8f3a',hn='d9c8a4',gl='ffb84a',metal=.0,rough=.66,pit=.35,pitscale=13,scale=.42,aod=.6,wear=.6,bump=.9,gr='26241a'),
 weapons=dict(c1='4b4d52',c2='8d9097',ed='f1e6c8',fl='4a2616',hn='c9b487',gl='ffb23c',metal=.95,rough=.30,pit=.25,wear=.9),
 relics=dict(c1='3a2a22',c2='7c5a3c',ed='f6e0b0',fl='2c1a14',hn='dcc79a',gl='ff9a3c',metal=.35,rough=.34,pit=.45,wear=.95),
 armour=dict(c1='5a3e1e',c2='9c7434',ed='f6dc96',fl='6b1a1a',hn='d8c49a',gl='ffb23c',metal=.9,rough=.34,pit=.35,wear=.9),
 mutations=dict(c1='3a2420',c2='6e4230',ed='e8c48a',fl='7a2f2a',hn='b79c74',gl='ff8a3c',metal=.2,rough=.36,pit=.4,wear=.7),
 stone=dict(c1='7d7466',c2='b3a68d',ed='e6dcc2',fl='2a1c14',hn='cdbb93',gl='ff8a2a',metal=.0,rough=.82,pit=.35,pitscale=9,scale=.28,aod=.6,wear=.6,bump=.9,gr='2e2a1c'),
 timber=dict(c1='4a3826',c2='7d6240',ed='c9a870',fl='5c6e2c',hn='6b5232',gl='ffb84a',metal=.0,rough=.85,pit=.4,pitscale=14,scale=.40,aod=.7,wear=.5,bump=1.0,gr='23301a'),
 bone=dict(c1='8a6e4a',c2='b8966a',ed='f0dcb4',fl='7a5a3a',hn='e6d8ba',gl='ff7a2a',metal=.0,rough=.72,pit=.35,pitscale=11,scale=.34,aod=.65,wear=.6,bump=.9,gr='4a3018'),
 cavern=dict(c1='2c3844',c2='546878',ed='a8c4cc',fl='c8d4d0',hn='6a4a8c',gl='58f0ff',metal=.05,rough=.55,pit=.35,pitscale=9,scale=.36,aod=.7,wear=.5,bump=1.0,gr='14202c'),
 flora=dict(c1='3d4a26',c2='7a8a45',ed='c9d18a',fl='8a7a5c',hn='d6c9a6',gl='ffae3a',metal=.0,rough=.6,pit=.2,pitscale=12,scale=.45,aod=.4,wear=.4,bump=.8,gr='1c1a10'))

if __name__=='__main__':
    import blend
    from concurrent.futures import ThreadPoolExecutor
    g=sys.argv[1]; size=int(sys.argv[2]) if len(sys.argv)>2 else 1024; t0=time.time(); names=GR[g]; big=g in('stone','flora','timber','bone','cavern','station'); blend.reset()
    def go(n):
        s=IT[n][0](); e=(s.hi-s.lo).max(); return s.mesh(max(.012,e/190) if big else .0042)
    with ThreadPoolExecutor(2) as ex: ms=list(ex.map(go,names))
    print(g,'sculpted',sum(len(m[1]) for m in ms),round(time.time()-t0),flush=True)
    lows=blend.bake([(n,*m,IT[n][1]) for n,m in zip(names,ms)],PAL[g],size,f'../assets/{"env" if big else "gear"}/{g}',ext=.08 if big else .02)
    d='env' if big else 'gear'
    for n,o in lows.items(): blend.export([o],f'../assets/{d}/{n}.glb')
    print(g,'done',sum(len(o.data.polygons) for o in lows.values()),round(time.time()-t0),'s')
