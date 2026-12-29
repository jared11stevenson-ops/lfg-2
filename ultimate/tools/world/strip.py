"""Cut the real horizon out of a panorama: sky becomes see-through."""
import sys,numpy as np
from PIL import Image; from scipy import ndimage as nd
Image.MAX_IMAGE_PIXELS=None
n,out,lo,hi,tol=sys.argv[1],sys.argv[2],float(sys.argv[3]),float(sys.argv[4]),float(sys.argv[5])
im=Image.open(f'ph/pan/{n}.jpg').convert('RGB'); W=8192; im=im.resize((W,W//2),Image.LANCZOS) if im.width!=W else im
y0,y1=int((90-hi)/180*W/2),int((90-lo)/180*W/2); a=np.asarray(im.crop((0,y0,W,y1)),float)/255; a=np.roll(a,int(sys.argv[7]) if len(sys.argv)>7 else 0,1); print(n,im.size,a.shape)
L=a@[.3,.59,.11]; bl=a[:,:,2]-a[:,:,0]
# the sky is whatever connects to the top without a sudden change from a smooth estimate of the sky above it
ref=np.zeros_like(a); r=nd.gaussian_filter(a[0],[40,0]); sky=np.zeros(L.shape,bool); live=np.ones(W,bool)
for y in range(a.shape[0]):
    d=np.abs(a[y]-r).max(1); dark=(r@[.3,.59,.11])-L[y]; ok=(d<tol)&(dark<tol*.7); sky[y]=ok
    m=ok.astype(float); w=nd.gaussian_filter1d(m,24,mode='wrap'); s=nd.gaussian_filter1d(a[y]*m[:,None],24,axis=0,mode='wrap'); r=np.where((w>.04)[:,None],r*.86+.14*s/np.maximum(w,1e-3)[:,None],r)
if tol>.5: sky=(L>.56)&(bl>-.06)&(np.arange(len(L))[:,None]<int((hi-1.2)/(hi-lo)*len(L)))
gate=nd.binary_opening(sky,np.ones((3,3))); lab,k=nd.label(gate); top=np.unique(lab[0]); big=np.isin(lab,top[top>0]); big=nd.binary_dilation(big,iterations=2)&sky
lab,k=nd.label(sky&~big); sizes=nd.sum(sky,lab,range(k+1)); bright=nd.mean(L,lab,range(k+1)); G=float(sys.argv[6]); good=np.nonzero((sizes>3)&(sizes<G)&(bright>.55))[0]; gaps=np.isin(lab,good)&(np.arange(len(L))[:,None]<int((hi-2.5)/(hi-lo)*len(L)))
sky=big|gaps
if tol<.5: # drop scraps of cloud that float free of the ground
    lab,k=nd.label(~sky,np.ones((3,3))); sky|=~np.isin(lab,np.unique(lab[-1]))
al=nd.gaussian_filter((~sky).astype(float),.7); 
# clean the fringe: colour at the edge comes from inside the silhouette
ins=~sky; ins=nd.binary_erosion(ins,iterations=1)|(nd.binary_opening(ins,iterations=1)); idx=nd.distance_transform_edt(~ins,return_distances=False,return_indices=True); c=a[idx[0],idx[1]]
hor=int(hi/(hi-lo)*len(L)); al[hor+4:]=1
S=2; A=np.dstack([c,al]); A=A[:len(A)//2*2]; pm=A.copy(); pm[:,:,:3]*=al[:len(A),:,None]; q=pm.reshape(len(A)//2,2,W//2,2,4).mean((1,3)); q[:,:,:3]/=np.maximum(q[:,:,3:],1e-3); np.save(f'imp/{out}.npy',q.astype(np.float32)); Image.fromarray((np.clip(q,0,1)*255).astype(np.uint8)).save(f'imp/{out}.png'); print(out,q.shape,'covered',(q[:,:,3]>.5).mean(1)[::12].round(2))
