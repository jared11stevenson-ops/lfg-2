"""Photographed skies: sun turned to the middle, upper half kept, bright range packed into 8 bits."""
import bpy,sys,numpy as np
from PIL import Image
OUT=sys.argv[1]; MAX=6.
for n,f in (('day','kloofendal_48d_partly_cloudy_puresky'),('golden','kloppenheim_06_puresky'),('rain','kloofendal_overcast_puresky'),('dusk','belfast_sunset_puresky')):
    im=bpy.data.images.load(f'{sys.argv[2]}/ph/sky/{f}.hdr'); w,h=im.size; a=np.empty(w*h*4,np.float32); im.pixels.foreach_get(a); a=a.reshape(h,w,4)[::-1,:,:3]; bpy.data.images.remove(im)
    L=a.mean(2); s=L.reshape(h//8,8,w//8,8).mean((1,3)); y,x=np.unravel_index(s[:h//16].argmax(),s[:h//16].shape); el=90-(y+.5)*8/h*180; a=np.roll(a,w//2-int((x+.5)*8),1); up=a[:int(h*.53)]
    k=.42/np.median(L[h//8:h//2]); up=up*k; H=up.shape[0]; b=up[:H//2*2].reshape(H//2,2,w//2,2,3).mean((1,3)); e=np.sqrt(np.clip(b/MAX,0,1)); Image.fromarray((e*255+.5).astype(np.uint8)).save(f'{OUT}/sky-{n}.jpg',quality=88); print(n,b.shape,'sun elev',round(el,1),'gain',round(float(k),3),'mean',b.mean((0,1)).round(2),'horizon',b[-60:-34].mean((0,1)).round(2))
