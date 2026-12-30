"""The skin of every hill (world/massif.gd): Poly Haven rock_face_04, CC0, at 2k. The stones themselves come from make_kit.py.
hill.webp    red: light and dark, evened out so it can be tinted; green: height; blue: how open each point is
hill_n.webp  the scan's own normal map, OpenGL way up"""
import numpy as np
from PIL import Image
from make_textures import files,get,K,O,nd
def g(k): return Image.open(get(files('rock_face_04')[k]['2k']['jpg']['url'],f'{K}/rock_face_04_{k}_2k.jpg'))
a=np.asarray(g('Diffuse').convert('RGB'),float)/255; L=a@[.3,.5,.2]; L=np.clip(L,0,np.percentile(L,96)); L=np.clip(.5+(L-nd.gaussian_filter(L,180,mode='wrap'))*2.6,0,1)
h=np.asarray(g('Displacement').convert('L'),float); h=(h-h.min())/np.ptp(h); ao=np.asarray(g('AO').convert('L'),float)/255
Image.fromarray((np.dstack([L,h,ao])*255).astype(np.uint8)).save(f'{O}/hill.webp',quality=90); g('nor_gl').convert('RGB').save(f'{O}/hill_n.webp',quality=92); print('hill',L.shape,'open',ao.mean().round(2))
