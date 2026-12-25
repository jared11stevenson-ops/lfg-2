"""Menu art: nine-patch frames, medallions and the backdrop. python3 make_ui.py"""
import numpy as np, os
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter as G, distance_transform_edt as D
O=os.path.join(os.path.dirname(__file__),'../assets/ui'); os.makedirs(O,exist_ok=True); R=np.random.default_rng(3); K=4
hx=lambda h:np.array([int(h[i:i+2],16) for i in(0,2,4)],float)/255
def noise(h,w,s): n=G(R.normal(size=(h,w)),s,mode='wrap'); return n/np.abs(n).max()
def shape(w,h,cut): # chamfered plate
    im=Image.new('L',(w*K,h*K)); c=cut*K; W,H=w*K-1,h*K-1; ImageDraw.Draw(im).polygon([(c,0),(W-c,0),(W,c),(W,H-c),(W-c,H),(c,H),(0,H-c),(0,c)],fill=255); return np.array(im)>127
def plate(name,w,h,cut,top,bot,rim,rimw=2.,inner=None,grain=.05,shade=0,al=1.,stud=None,depth=1):
    m=shape(w,h,cut); d=D(np.pad(m,1))[1:-1,1:-1]/K; H,W=m.shape; y=np.linspace(0,1,H)[:,None,None]; c=hx(top)*(1-y)+hx(bot)*y; c=np.repeat(c,W,1)
    c*=1+grain*(noise(H,W,(2,18))+noise(H,W,3))[...,None]
    c*=1-shade*np.exp(-d/6)[...,None] # dark towards the edge
    gy,gx=np.gradient(G(np.minimum(d,rimw*1.6),K*.5)); lit=np.clip(-(gx*.5+gy)*K*1.1*depth,-1,1) if 0 else np.clip((gx*.4+gy)*K*1.2*depth,-1,1)
    e=np.clip(rimw-d+.5,0,1)[...,None]; rc=hx(rim)*(1+.75*lit)[...,None]*(1+.12*noise(H,W,2))[...,None]; c=c*(1-e)+rc*e
    sh=np.exp(-np.abs(d-rimw-1)/.9)[...,None]*(d>rimw)[...,None]; c*=1-.45*sh
    if inner: k,off=inner; q=np.exp(-((d-off)/.55)**2)[...,None]; c=c*(1-q*.7)+hx(k)*q*.7
    if stud:
        for sx in(0,1):
            for sy in(0,1):
                cx,cy=(stud if not sx else w-stud),(stud if not sy else h-stud); yy,xx=np.mgrid[0:H,0:W]/K; r=np.abs(xx-cx)+np.abs(yy-cy); q=np.clip(4.2-r,0,1)[...,None]; f=1.1-.25*((xx-cx)+(yy-cy))/4; c=c*(1-q)+hx('d9ae58')*f[...,None]*q
    a=m*al; im=np.dstack([np.clip(c,0,1),a]); Image.fromarray((im*255).astype('uint8')).resize((w,h),Image.LANCZOS).save(f'{O}/{name}.png')

def rough(n,w,h,top,bot,rim,rimw=2.2,wob=2.2,grain='wood',amp=.16,shade=.35,iron=0,al=1.,down=0,glow=None):
    """hand-made plate: the outline wanders, the grain runs along it, the rim is worn metal or worn paint"""
    H,W=h*K,w*K; y,x=np.mgrid[0:H,0:W]/K; e=np.minimum(np.minimum(x,w-1-x),np.minimum(y,h-1-y)); cr=np.hypot(np.clip(9-np.minimum(x,w-1-x),0,9),np.clip(9-np.minimum(y,h-1-y),0,9)); e=np.minimum(e,9-cr); d=e-1.2-wob*(.5+.5*noise(H,W,5*K//2))-.6*noise(H,W,K); m=np.clip(d*1.5+.5,0,1)
    v=(y/h)[...,None]; c=hx(top)*(1-v)+hx(bot)*v
    if grain=='wood': g=noise(H,W,(1.4*K/2,30*K))*.7+noise(H,W,(K*.5,14*K))*.5; seam=np.zeros((H,W)); 
    elif grain=='leather': g=noise(H,W,2*K/2)*.5+noise(H,W,7*K)*.8; seam=0
    else: g=noise(H,W,9*K)*.7+noise(H,W,K*.7)*.35; seam=0
    c=c*(1+amp*2*g)[...,None]; c*=(1-shade*np.exp(-np.clip(d,0,99)/7))[...,None]
    s=G(np.minimum(d,rimw*1.3),K*.45); gy,gx=np.gradient(s); lit=np.clip((gx*.5+gy)*K*(-1.1 if down else 1.1),-1,1); q=np.clip(rimw-d+.4,0,1)*(.72+.28*(noise(H,W,3*K)>-.25)); rc=hx(rim)*(1+.85*lit)[...,None]*(1+.30*noise(H,W,K*1.2))[...,None]; c=c*(1-q[...,None])+rc*q[...,None]; c*=(1-.55*np.exp(-np.abs(d-rimw-.9)/1.0)*(d>rimw))[...,None]
    if glow: c+=hx(glow)*(np.exp(-(((x/w-.5)/.5)**2+((y/h-.55)/.5)**2)*1.6)*.35)[...,None]
    if iron:
        L=iron
        for sx in(0,1):
            for sy in(0,1):
                X=x if not sx else w-1-x; Y=y if not sy else h-1-y; a=np.minimum(X,Y); b=np.maximum(X,Y); z=np.minimum(np.minimum(a-1.5,9.5-a),L-b-(a-5.5)**2*.10); k=np.clip(z+.5,0,1); gg=np.gradient(G(np.clip(z,0,2.2),K*.4)); l=np.clip((gg[1]+gg[0])*K*1.0,-1,1); ic=hx('575563')*(1+.8*l+.22*noise(H,W,K))[...,None]; c=c*(1-k[...,None]*.96)+ic*k[...,None]*.96
                for t_ in((5.5,5.5),(L-6,5.5),(5.5,L-6)): r=np.hypot(X-t_[0],Y-t_[1]); k=np.clip(2.3-r,0,1)[...,None]; c=c*(1-k)+hx('c39a50')*(1.15-.25*((X-t_[0])+(Y-t_[1]))/2.3)[...,None]*k
    Image.fromarray((np.dstack([np.clip(c,0,1),m*al])*255).astype('uint8')).resize((w,h),Image.LANCZOS).save(f'{O}/{n}.png')
rough('panel',144,144,'1f1b1c','141216','7c5c30',2.4,1.6,'wood',.20,.45,iron=34,al=.985)
rough('card',112,112,'28252a','1c1a20','4b4038',1.5,2.0,'leather',.12,.35)
rough('card_on',112,112,'3a2a24','241a1a','c89a4c',2.0,2.0,'leather',.12,.30,glow='5a2c14')
rough('btn',96,64,'3b3533','242126','7d6a49',1.9,2.2,'wood',.20,.35)
rough('btn_hi',96,64,'8a1f28','4a0f16','e0b45a',2.2,2.2,'wood',.18,.35,glow='7a2a18')
rough('btn_dn',96,64,'2a1a12','402618','e0b45a',2.0,2.2,'wood',.18,.45,down=1)
rough('btn_off',96,64,'1f1d20','19181b','38332e',1.5,2.2,'wood',.10,.2)
rough('slot',96,96,'0c0b0f','1a171c','5d4f3a',2.0,1.4,'leather',.14,.6,down=1)
rough('bar',64,28,'0b0a0d','151217','7c6236',2.2,1.2,'wood',.1,.2,down=1)
rough('paper',192,192,'e2cfa4','c9b083','8a6a3e',1.2,4.6,'paper',.09,.42)
h_,w_=48,256; y,x=np.mgrid[0:h_,0:w_].astype(float); st=noise(h_,w_,(1.0,26))*.6+noise(h_,w_,(.6,60))*.5; ed=np.clip((np.minimum(y,h_-1-y)-2-2.2*np.abs(noise(h_,w_,(2,14))))/1.6+.5,0,1); l=(1.08-.42*(y/h_)+.36*st+.35*np.exp(-((y-10)/4.5)**2))[...,None]; Image.fromarray((np.dstack([np.clip(l*.80,0,1).repeat(3,-1),ed])*255).astype('uint8')).save(f'{O}/stroke.png')
# medallion ring and disc, for skill buttons and tree nodes
n=256; yy,xx=np.mgrid[0:n*2,0:n*2]/2-n/2+.25; r=np.hypot(xx,yy); an=np.arctan2(yy,xx)
def ring(name,r0,r1,col,notch=0,disc=None):
    k=np.clip((r-r0),0,1)*np.clip(r1-r,0,1); t=(r-r0)/(r1-r0); bev=np.sin(np.clip(t,0,1)*np.pi); l=.62+.55*bev*(.6-.4*np.sin(an+.9)); c=hx(col)*l[...,None]*(1+.06*noise(n*2,n*2,2))[...,None]
    if notch: c*=(1-.35*(np.abs(np.sin(an*notch/2))<.06)*(bev>.3))[...,None]
    a=k
    if disc: dk=np.clip(r0+1-r,0,1); dc=hx(disc)*(1.25-.6*(r/r0)[...,None]**2)*(1-.12*(yy/n))[...,None]; c=np.where((r<r0)[...,None],dc,c); a=np.maximum(k,dk*.93)
    Image.fromarray((np.dstack([np.clip(c,0,1),np.clip(a,0,1)])*255).astype('uint8')).resize((n,n),Image.LANCZOS).save(f'{O}/{name}.png')
ring('medal',108,126,'c0a068',24,'1b1e28'); ring('ring',112,126,'ffffff')
g=np.exp(-(np.clip(r/(n/2),0,1)*2.2)**2)*np.clip((n/2-r)/20,0,1); Image.fromarray((np.dstack([np.ones((n*2,n*2,3)),g])*255).astype('uint8')).resize((128,128),Image.LANCZOS).save(f'{O}/glow.png')
# backdrop: the road that returns, scratched into dark wood
H,W=512,1110; yy,xx=np.mgrid[0:H,0:W].astype(float); c=hx('14151c')*np.ones((H,W,1)); c=c*(1+.22*(noise(H,W,(1.2,40))+.6*noise(H,W,(3,90))))[...,None]; cx,cy=W*.62,H*.52; r=np.hypot((xx-cx)*.92,yy-cy); a=np.arctan2(yy-cy,(xx-cx)*.92); w=r/34-a/(2*np.pi)+.18*noise(H,W,30); q=np.exp(-((w-np.round(w))/.045)**2)*np.clip(r/60,0,1)*np.exp(-r/420); c+=(hx('c79c4a')*.09)*q[...,None]; c+=hx('6a4020')*.22*np.exp(-(((xx-cx)/420)**2+((yy-40)/170)**2))[...,None]; c*=(1-.55*np.clip(np.hypot((xx-W/2)/(W/2),(yy-H/2)/(H/2))-.45,0,1))[...,None]
Image.fromarray((np.clip(c,0,1)*255).astype('uint8')).save(f'{O}/back.webp',quality=88)
