import numpy as np,sys
from PIL import Image; from scipy import ndimage as nd
O=sys.argv[1]
def lum(f,n=1024): return np.asarray(Image.open(f'ph/t/{f}-Diffuse.jpg').convert('L').resize((n,n),Image.LANCZOS),float)/255
def flat(x,s,k): x=x/nd.gaussian_filter(x,s,mode='wrap'); x=(x-1)*k+1; return np.clip(x*.5,0,1)
conc=flat(lum('concrete_floor'),90,1.6); sand=flat(lum('aerial_sand'),160,1.5); grav=flat(lum('gravel_floor'),60,.8)
Image.fromarray((np.stack([conc,sand,grav],2)*255).astype(np.uint8)).save(O+'/grain.jpg',quality=80,subsampling=0)
Image.open('ph/t/red_brick-Diffuse.jpg').convert('RGB').resize((512,512),Image.LANCZOS).save(O+'/brick.jpg',quality=82)
a=np.asarray(Image.open('imp/lawn.png').convert('RGB'),float)/255; a=np.where(a<.04045,a/12.92,((a+.055)/1.055)**2.4); m=a.mean((0,1)); print('lawn mean',m.round(3)); g=a/m; g=np.clip((1+(g-1)*.85)*.36,0,1)**(1/2.2); Image.fromarray((g*255).astype(np.uint8)).save(O+'/turf.jpg',quality=82)
# horizons
for n in('park','campus','beach'):
    q=np.load(f'imp/h-{n}.npy')
    if n=='beach': # a pale patch of sky and slivers between flags that the first pass kept
        L=q[:,:,:3].mean(2); b=q[:,:,2]-q[:,:,0]; yy,xx=np.mgrid[:q.shape[0],:q.shape[1]]; hz=q.shape[0]*15/16; k=(yy<hz-14)&(L>.46)&(np.abs(b)<.16)&(((xx>1500)&(xx<1860))|((xx>2048+680)&(xx<2048+1560))|(xx>4060)|(xx<6)); q[:,:,3]*=~nd.binary_opening(k,iterations=1)
    if n=='campus': pass
    if n=='park': # autumn turned back to late summer
        r,g,bb=[q[:,:,i].copy() for i in range(3)]; warm=np.clip((r-g)*4+.35,0,1); q[:,:,0]=r*(1-.36*warm); q[:,:,1]=g*(1+.10*warm); q[:,:,2]=bb*(1-.12*warm); q[:,:,:3]*=1.25
    im=(np.clip(q,0,1)*255).astype(np.uint8); Image.fromarray(im).save(f'{O}/horizon-{n}.webp',quality=80,method=5,exact=True); print(n,im.shape)
