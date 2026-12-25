import sys, os, time; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import who, shop, beasts
OUT=os.environ.get('OUT','/tmp/claude-0/s/533853208752/scratchpad/cast')
for n in sys.argv[1:]:
    t=time.time(); b=n in beasts.SP; sp,f,size=(beasts.SP if b else who.CAST)[n]; s=(beasts.Thing if n in beasts.THINGS else beasts.Beast if b else shop.Shop)(n,sp); f(s)
    if b: s.made=s.tracks(n in beasts.HORDE)
    if n=='crawler': s.made=beasts.crawl(s); print(n,'dressed',round(time.time()-t),'s',flush=True)
    if os.environ.get('LOOK'): # a look before baking
        for o in s.parts: o.data.materials.clear(); o.data.materials.append(s.mats[o['mat']][0])
        s.body.hide_render=True; os.makedirs(OUT,exist_ok=True); s.view(f'{OUT}/{n}_look.png',(330,420),((3.6,1.5,2.4),(0,1.0,.1)) if b else ((1.15,1.45,3.6),(0,1.04,0)),42 if b else 56,16); s.view(f'{OUT}/{n}_back.png',(330,420),cam=((-1.2,1.6,-3.2),(0,.98,0)),samples=16); print('look',round(time.time()-t))
        if os.environ['LOOK']=='1': continue
    s.finish(OUT,int(os.environ.get('SIZE',size))); import pack; pack.write(s,OUT); print(n,'done',round(time.time()-t),'s',flush=True)
