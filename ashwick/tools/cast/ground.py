"""python3 ground.py [place...]: paints the ground (three tiling layers a place: open ground, undergrowth, path; RGB averages 0.2 linear, A = height)."""
import sys, os, math, numpy as np; from PIL import Image, ImageDraw, ImageFilter; from scipy.spatial import cKDTree; from scipy.ndimage import gaussian_filter as gf
N=1024; K=2; G=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','assets','tex')
def noise(r,f,o=4):
    a=np.zeros((N,N))
    for i in range(o): n=f*2**i; g=r.random((n,n)); g=np.pad(g,2,mode='wrap'); im=Image.fromarray(g.astype(np.float32)).resize(((n+4)*N//n,)*2,Image.BICUBIC); c=2*N//n; a+=np.asarray(im)[c:c+N,c:c+N]*.5**i
    return (a-a.min())/np.ptp(a)
class Paint:
    def __init__(s,base,r): s.r=r; s.c=Image.new('RGB',(N*K,N*K),tuple(int(x*255) for x in base)); s.h=Image.new('L',(N*K,N*K),60); s.d=ImageDraw.Draw(s.c); s.e=ImageDraw.Draw(s.h)
    def poly(s,p,c,h):
        p=np.array(p)*K; c=tuple(int(max(0,min(1,x))*255) for x in c); lo=p.min(0); hi=p.max(0); W=N*K
        for dx in [0]+([W] if lo[0]<0 else [])+([-W] if hi[0]>W else []):
            for dy in [0]+([W] if lo[1]<0 else [])+([-W] if hi[1]>W else []): q=[(x+dx,y+dy) for x,y in p]; s.d.polygon(q,c); s.e.polygon(q,int(h))
    def blades(s,n,pal,L,w,flow,mask=None,h=(60,200),curl=.5):
        r=s.r
        for i in range(n):
            x,y=r.uniform(0,N,2); k=i/n
            if mask is not None and mask[int(y),int(x)]<r.random(): continue
            a=flow[int(y),int(x)]*6.3+r.normal(0,.45); l=r.uniform(*L); b=a+r.normal(0,curl); m=(x+math.cos(a)*l*.55,y+math.sin(a)*l*.55); e=(m[0]+math.cos(b)*l*.5,m[1]+math.sin(b)*l*.5); nx,ny=-math.sin(a)*w/2,math.cos(a)*w/2
            c=np.array(pal[r.integers(len(pal))])*(.55+.6*k+r.uniform(-.1,.1)); s.poly([(x-nx,y-ny),(m[0]-nx,m[1]-ny),e,(m[0]+nx,m[1]+ny),(x+nx,y+ny)],c,h[0]+(h[1]-h[0])*k); s.poly([(x-nx*.1,y-ny*.1),(m[0]-nx*.1,m[1]-ny*.1),e,(m[0]+nx,m[1]+ny)],c*1.22,h[0]+(h[1]-h[0])*k+8)
    def leaves(s,n,pal,L,mask=None):
        r=s.r
        for i in range(n):
            x,y=r.uniform(0,N,2)
            if mask is not None and mask[int(y),int(x)]<r.random(): continue
            a=r.uniform(0,6.3); l=r.uniform(*L); u=np.array([math.cos(a),math.sin(a)]); v=np.array([-u[1],u[0]])*r.uniform(.5,.95); f=lambda q,off=0:[tuple(np.array([x,y+off])+u*l*a_+v*l*b_) for a_,b_ in q]; O=[(-.5,0),(-.25,.28),(.05,.33),(.3,.2),(.55,0),(.3,-.2),(.05,-.33),(-.25,-.28)]; c=np.array(pal[r.integers(len(pal))])*r.uniform(.7,1.15)
            s.poly(f(O,3),(.05,.045,.05),70); s.poly(f(O),c,170); s.poly(f([(-.5,0),(-.25,.28),(.05,.33),(.3,.2),(.55,0)]),c*1.25,180); s.poly(f([(-.6,-.02),(.5,-.015),(.5,.015),(-.6,.02)]),c*.6,150)
    def out(s): return np.asarray(s.c.resize((N,N),Image.LANCZOS))/255.,np.asarray(s.h.resize((N,N),Image.LANCZOS))/255.
def cells(r,n,relax=2,warp=9,seed=0):
    p=r.uniform(0,N,(n,2)); y,x=np.mgrid[0:N,0:N]; X=np.c_[x.ravel(),y.ravel()].astype(float); w=np.stack([gf(r.normal(0,1,(N,N)),18,mode='wrap') for _ in range(2)],-1); w=w/w.std()*warp; X=(X+w.reshape(-1,2))%N
    for _ in range(relax): q=r.uniform(0,N,(30000,2)); i=cKDTree(p,boxsize=N).query(q)[1]; d=(q-p[i]+N/2)%N-N/2; p=(p+np.stack([np.bincount(i,d[:,k],n)/np.maximum(1,np.bincount(i,minlength=n)) for k in(0,1)],1))%N
    d,i=cKDTree(p,boxsize=N).query(X,k=2); return (d[:,1]-d[:,0]).reshape(N,N),i[:,0].reshape(N,N)
def stones(r,n,gap,pal,soil,round_=18,seed=0,drop=0.):
    e,i=cells(r,n); t=np.clip((e-gap)/round_,0,1); h=np.sqrt(1-(1-t)**2); tone=r.uniform(.68,1.2,n); hue=np.array(pal)[r.integers(len(pal),size=n)]; keep=(r.random(n)>=drop)[i]; h=h*keep; hh=gf(h*(.7+.3*r.random(n)[i]),1.2,mode='wrap')+.10*noise(r,24)*(h>.1); gx=np.roll(hh,-2,1)-np.roll(hh,2,1); gy=np.roll(hh,-2,0)-np.roll(hh,2,0); li=np.clip(1-3.2*(gx*.6+gy),.30,2.0); c=hue[i]*tone[i][...,None]*li[...,None]*(.82+.36*noise(r,14))[...,None]; m=np.clip(h*3,0,1)[...,None]; s=np.array(soil)*(.55+.9*noise(r,20))[...,None]; return s*(1-m)+c*m,.12+.8*hh,m[...,0]
def cracked(r,n,pal,seed=0):
    e,i=cells(r,n,1,22); f,j=cells(r,n*5,0,14); t=np.clip(e/7,0,1); u=np.clip(f/3.5,0,1)*.5+.5; h=t*u; hh=gf(h,1.5,mode='wrap')+.15*noise(r,16); gx=np.roll(hh,-2,1)-np.roll(hh,2,1); gy=np.roll(hh,-2,0)-np.roll(hh,2,0); c=np.array(pal)[r.integers(len(pal),size=n)][i]*r.uniform(.8,1.12,n)[i][...,None]*(.7+.6*noise(r,18))[...,None]*np.clip(1-2.2*(gx*.6+gy),.3,1.8)[...,None]*(.25+.75*h)[...,None]; return c,.1+.75*hh
def norm(c,h):
    l=np.clip(c,0,1)**2.2; m=(l@[.3,.55,.15]).mean(); l=l*.2/m; l=l/(1+np.maximum(0,l-.55)*.8); return np.dstack([np.clip(l,0,1)**(1/2.2),np.clip((h-h.mean())/(h.std()*5)+.5,0,1)])
MOSS=[(.30,.42,.24),(.38,.47,.25),(.24,.38,.30),(.46,.47,.26)]; NEED=[(.46,.33,.22),(.38,.27,.20),(.54,.40,.25),(.30,.24,.21)]; LEAF=[(.62,.30,.14),(.52,.22,.14),(.58,.42,.20),(.36,.25,.2)]; ST=[(.50,.52,.58),(.44,.47,.55),(.56,.54,.54)]
def place(n):
    r=np.random.default_rng(dict(pines=1,marsh=2,ashen=3,town=4)[n]); fl=lambda f=3:noise(r,f,2); L=[]
    def over(p,c,h): p.c=Image.fromarray((np.clip(c,0,1)*255).astype(np.uint8)).resize((N*K,)*2,Image.BICUBIC); p.h=Image.fromarray((np.clip(h,0,1)*150).astype(np.uint8)).resize((N*K,)*2,Image.BICUBIC); p.d=ImageDraw.Draw(p.c); p.e=ImageDraw.Draw(p.h); return p
    if n in('pines','town'):
        m=np.clip((noise(r,5)-.30)*3,0,1); p=Paint((.2,.2,.16),r); p.blades(2500,NEED,(14,34),4,fl()); p.blades(11000,MOSS if n=='pines' else [(.38,.42,.24),(.46,.44,.27),(.32,.38,.24)],(16,40),7,fl(),m); p.leaves(50 if n=='pines' else 90,LEAF,(14,26)); L.append(p.out())
        p=Paint((.19,.15,.13),r); p.blades(12000,NEED,(18,46),3.4,fl(6),None,(50,170),.25); p.leaves(420,LEAF,(16,34)); p.blades(900,MOSS,(16,30),6,fl(),np.clip((noise(r,4)-.55)*4,0,1)); L.append(p.out())
        if n=='pines': c,h,k=stones(r,260,7,ST,(.34,.27,.22),14,drop=.42); p=over(Paint((0,0,0),r),c,h); p.blades(900,NEED,(12,28),3.5,fl(5),1-k); p.leaves(60,LEAF,(12,24)); L.append(p.out())
        else: c,h,k=stones(r,230,5,ST+[(.52,.47,.44)],(.26,.23,.20),13); p=over(Paint((0,0,0),r),c,h); p.blades(700,MOSS,(8,18),4.5,fl(5),(1-k)*np.clip(noise(r,4)*2-.6,0,1)); L.append(p.out())
    if n=='marsh':
        p=Paint((.16,.18,.14),r); p.blades(13000,[(.34,.42,.22),(.42,.44,.22),(.26,.36,.26),(.48,.42,.24)],(20,54),6,fl(),np.clip(noise(r,6)*2-.3,.15,1),curl=.8); L.append(p.out())
        c,h=cracked(r,60,[(.30,.27,.21),(.26,.25,.21)]); p=over(Paint((0,0,0),r),gf(c,(1.5,1.5,0)),h); p.blades(4200,[(.44,.40,.24),(.34,.36,.22),(.52,.46,.30)],(30,80),4.5,fl(4),np.clip(noise(r,5)*2.4-.8,0,1),curl=.4); p.leaves(120,[(.42,.36,.2),(.3,.3,.18)],(12,24)); L.append(p.out())
        c,h,k=stones(r,170,9,[(.40,.44,.40),(.36,.41,.42),(.44,.44,.38)],(.24,.22,.17),20,drop=.35); p=over(Paint((0,0,0),r),c,h); p.blades(1500,[(.36,.44,.22),(.28,.38,.24)],(8,20),5,fl(5),(1-k)); L.append(p.out())
    if n=='ashen':
        c,h=cracked(r,90,[(.42,.37,.36),(.36,.32,.33),(.47,.42,.40)]); p=over(Paint((0,0,0),r),c,h); p.blades(500,[(.16,.13,.13),(.24,.18,.16)],(14,40),4,fl()); L.append(p.out())
        p=Paint((.2,.18,.19),r); p.blades(8000,[(.46,.43,.43),(.34,.31,.32),(.26,.22,.22),(.55,.51,.50)],(12,34),6,fl(4),curl=.9); p.leaves(260,[(.20,.15,.14),(.42,.20,.12),(.3,.26,.26)],(14,28)); L.append(p.out())
        c,h,k=stones(r,240,7,[(.44,.40,.40),(.38,.35,.37),(.5,.42,.38)],(.24,.19,.18),12,drop=.3); L.append((c,h))
    Image.fromarray((np.concatenate([norm(*x) for x in L],0)*255+.5).astype(np.uint8),'RGBA').save(f'{G}/ground_{n}.webp',quality=92,method=5,exact=True); print(n,flush=True)
if __name__=='__main__': [place(n) for n in sys.argv[1:] or ('pines','marsh','ashen','town')]
