import numpy as np,sys
from PIL import Image; from scipy import ndimage as nd
a=np.asarray(Image.open('imp/crowdA.png').convert('RGBA'),float)/255; al=a[:,:,3]; i=nd.distance_transform_edt(al<.6,return_distances=False,return_indices=True); c=a[:,:,:3][i[0],i[1]]
print(a.shape,'shirt/skin mean',c[al>.5].mean(0).round(2)); m=np.asarray(Image.open('imp/crowdM.png').convert('L')); 
W=2048;H=2048
def rs(x): return np.asarray(Image.fromarray((np.clip(x,0,1)*255).astype(np.uint8)).resize((W,H),Image.LANCZOS))
o=np.dstack([rs(c[:,:,k]) for k in range(3)]+[rs(al)]); Image.fromarray(o).save(sys.argv[1]+'/crowd.webp',quality=80,method=5,exact=True)
Image.fromarray(m).resize((1024,1024),Image.BOX).save(sys.argv[1]+'/crowd-shirt.jpg',quality=70)
