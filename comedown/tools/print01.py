# tools/print01.py BAKED_DIR : takes the pictures that src/story/print01.js asks for out of a tests/bake.cjs run, sizes them for the page,
# refuses a picture that is not of the moment its page was lettered for (tools/print01.want.json), turns the parking lot back into night, and writes assets/issue01/*.webp and src/story/print01.pics.js.
import sys,re,json,glob,os
import numpy as np
from PIL import Image,ImageFilter
src=sys.argv[1]; need=sorted(set(re.findall(r"x\('(\d+\.\d+)'",open('src/story/print01.js').read())),key=lambda k:[int(v) for v in k.split('.')]); os.makedirs('assets/issue01',exist_ok=True); out={}; miss=[]
H={}
WANT=json.load(open('tools/print01.want.json')); sig=lambda q:[q['k'],q['who'],q['text'].split(' ')[0] if q['k']=='play' else q['text']]; odd=[]
for f in sorted(glob.glob(src+'/*/*.json')):
    for q in json.load(open(f)):
        k=f"{os.path.basename(f)[:-5]}.{q['i']}"
        if k in need and k in WANT and sig(q)!=WANT[k]: odd.append(k); continue # a moment that is not the one the page was lettered for
        H[f"{os.path.basename(f)[:-5]}.{q['i']}"]=(q,f"{os.path.dirname(f)}/{os.path.basename(f)[:-5]}_{q['i']:03d}.webp")
def night(im,h):
    # Cool and dark, except for what a lamp would catch: warm highlights, and a soft pool round each head so skin stays skin.
    a=np.asarray(im).astype(float)/255; H,W=a.shape[:2]; l=a.max(2,keepdims=True); warm=np.clip((l-.74)/.2,0,1)*np.clip((a[...,:1]-a[...,2:])*6-.35,0,1)
    warm=np.maximum(warm,np.clip((a.min(2,keepdims=True)-.8)/.12,0,1))
    warm=np.asarray(Image.fromarray((warm[...,0]*255).astype('uint8')).filter(ImageFilter.GaussianBlur(3))).astype(float)[...,None]/255
    y,x=np.mgrid[0:H,0:W]; s=max(.05,(h or {}).get('s') or .1)*H
    for i in 'ab':
        if (h or {}).get(i):
            d=np.hypot((x-h[i][0]*W)/1.0,(y-h[i][1]*H+s*.25)/1.25)/s; warm=np.maximum(warm,(np.clip(1.5-d,0,1)*.9)[...,None])
    c=a**1.15*np.array([.56,.64,.84]); lit=a*np.array([.93,.88,.86]); return Image.fromarray(((c*(1-warm)+lit*warm).clip(0,1)*255).astype('uint8'))
bad=[k for k in need if k not in H]
if bad: sys.exit(f'nothing written. missing {bad} of which taken at the wrong moment {odd}')
for k in need:
    if k not in H: miss.append(k); continue
    q,f=H[k]; im=Image.open(f).convert('RGB')
    if k.startswith('1.'): im=night(im,q.get('h'))
    n=k.replace('.','_')+'.webp'; im.resize((860,round(860*im.height/im.width)),Image.LANCZOS).save('assets/issue01/'+n,quality=66,method=6); r=lambda v:[round(c,3) for c in v]; h=q.get('h') or {}; out[k]={'f':n,'h':{**{i:r(h[i]) for i in 'ab' if h.get(i)},'s':round(h.get('s') or .1,3)}}
for f in os.listdir('assets/issue01'):
    if f not in {v['f'] for v in out.values()}: os.remove('assets/issue01/'+f)
open('src/story/print01.pics.js','w').write('// Made by tools/print01.py. Which picture, and where the heads are in it.\nexport const PICS = '+json.dumps(out,separators=(',',':'))+';\n')
print(len(out),'pictures',sum(os.path.getsize('assets/issue01/'+v['f']) for v in out.values())//1024,'KB','missing',miss)
