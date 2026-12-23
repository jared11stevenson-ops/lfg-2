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
plate('panel',120,120,12,'20222b','14151b','8a6c38',2.2,('c79c4a',8),.07,.35,.985,stud=15)
plate('card',96,96,8,'23252e','191a21','4c4639',1.4,None,.06,.2)
plate('card_on',96,96,8,'2c2a2a','1e1c1f','b48a44',1.8,None,.06,.2)
plate('btn',80,64,9,'343742','1e2028','6a6048',1.8,None,.05,.1)
plate('btn_hi',80,64,9,'7a2029','420f16','d9ae58',2.,('8a5a30',5),.05,.15)
plate('btn_dn',80,64,9,'2a2018','3a2a20','e0b45a',2.,None,.05,.3,depth=-1)
plate('btn_off',80,64,9,'1d1f26','17181d','33322f',1.4,None,.03,0)
plate('slot',96,96,8,'0d0e13','1a1c24','55503f',1.8,None,.05,.45,depth=-1)
plate('bar',48,24,4,'0a0b0f','121319','8a6c38',2.,None,0,0,depth=-1)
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
