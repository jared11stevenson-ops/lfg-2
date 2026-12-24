"""tileable ground textures and particle sprites"""
import numpy as np
from PIL import Image
r=np.random.default_rng(7); N=1024
def fft(b,n=N,seed=0):
    g=np.random.default_rng(seed); f=np.fft.fft2(g.normal(size=(n,n))); k=np.hypot(*np.meshgrid(np.fft.fftfreq(n)*n,np.fft.fftfreq(n)*n)); k[0,0]=1; x=np.fft.ifft2(f*k**-b*(k>1.5)).real; return (x-x.min())/(x.max()-x.min())
from scipy.spatial import cKDTree
def vor(c,n=N,seed=1):
    g=np.random.default_rng(seed); p=g.uniform(0,1,(c,2)); q=np.vstack([p+[i,j] for i in(-1,0,1) for j in(-1,0,1)]); X=np.stack(np.meshgrid(np.arange(n)/n,np.arange(n)/n),-1).reshape(-1,2); d,i=cKDTree(q).query(X,k=2); return (d[:,1]-d[:,0]).reshape(n,n),(i[:,0]%c).reshape(n,n)
def nrm(h,s):
    dx=(np.roll(h,-1,1)-np.roll(h,1,1))*s; dy=(np.roll(h,1,0)-np.roll(h,-1,0))*s; n=np.dstack([-dx,-dy,np.ones_like(h)]); n/=np.linalg.norm(n,axis=2,keepdims=True); return n*.5+.5
crack,cell=vor(130); peb,pc=vor(2600,seed=3); base=fft(1.6,seed=1); fine=fft(.9,seed=2); big=fft(2.4,seed=5)
stone=np.clip(peb*38,0,1)**.6*(np.random.default_rng(1).uniform(0,1,2600)[pc]>.72)
h=base*.55+fine*.22+stone*.10-np.clip(1-crack*70,0,1)*.10*(big>.5)
Image.fromarray((nrm(h,26)*255).astype(np.uint8)).save('../assets/tex/ground_nrm.png')
mask=np.dstack([np.clip((big-.3)*2.2,0,1),np.clip(base*.6+fine*.4+stone*.3,0,1),np.clip(1-crack*60,0,1)*(big>.45)]); Image.fromarray((mask*255).astype(np.uint8)).save('../assets/tex/ground_mask.png')
n=128; y,x=np.mgrid[-1:1:n*1j,-1:1:n*1j]; d=np.hypot(x,y); w=fft(1.8,n,9)
def spr(a,name): a=np.clip(a,0,1); Image.fromarray((np.dstack([np.ones((n,n,3)),a])*255).astype(np.uint8)).save(f'../assets/tex/{name}.png')
spr(np.exp(-d*d*6)*(1-d.clip(0,1))*1.4,'soft'); spr((1-d.clip(0,1))**1.2*np.clip(w*2.2-.55,0,1),'smoke'); th=np.arctan2(y,x)
spr(np.clip(.045/(np.abs(np.sin(th*3+.4))+.05)*(1-d.clip(0,1))**1.5+np.exp(-d*d*22),0,1)*(d<1),'star')
f=np.clip(1-np.abs(x)/(.62*np.clip((1-y)*.5,0,1)**.0*np.clip(1.05-((y-.25)/1.15)**2,0.01,1)*(.35+.65*np.clip((y+1)/1.4,0,1))),0,1)*np.clip(w*1.8,0,1.2); spr(f*1.3,'flame')
