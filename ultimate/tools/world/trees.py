import numpy as np,sys
from PIL import Image; from scipy import ndimage as nd
N=512; out=np.zeros((N*2,N*4,4)); info=[]
for i,n in enumerate(['small0','small1','isl0','isl1','jac0','jac1','palm0','palm1']):
    a=np.asarray(Image.open(f'imp/{n}.png').convert('RGBA'),float)/255; al=a[:,:,3]; ys,xs=np.nonzero(al>.05); y0,y1,x0,x1=ys.min(),ys.max()+1,xs.min(),xs.max()+1; h,w=y1-y0,x1-x0; s=max(h,w); cx=(x0+x1)//2; s=int(s*1.02)
    c=Image.fromarray((a*255).astype(np.uint8)).crop((cx-s//2,y1-s,cx-s//2+s,y1)); 
    q=np.asarray(c,float)/255; q[:,:,:3]*=q[:,:,3:]; q=np.asarray(Image.merge('RGBA',[Image.fromarray((q[:,:,k]*255).astype(np.uint8)).resize((N-8,N-8),Image.LANCZOS) for k in range(4)]),float)/255; al=q[:,:,3]; c=q[:,:,:3]/np.maximum(al,.02)[:,:,None]
    idx=nd.distance_transform_edt(al<.35,return_distances=False,return_indices=True); c=c[idx[0],idx[1]]; T=np.zeros((N,N,4)); T[:,:,:3]=c.mean((0,1)); T[8:,4:-4,:3]=c; T[8:,4:-4,3]=al
    y,x=i//4*N,i%4*N; out[y:y+N,x:x+N]=T; info.append((n,round(h/s,3),'mean',(c[al>.5].mean(0)).round(2)))
print(*info,sep='\n'); Image.fromarray((np.clip(out,0,1)*255).astype(np.uint8)).save(sys.argv[1]+'/trees.webp',quality=84,method=5,exact=True)
