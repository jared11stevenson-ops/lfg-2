"""python3 ship.py name...: takes baked characters into the game (assets/models, assets/cast)."""
import sys, os, shutil, numpy as np; from PIL import Image
OUT=os.environ.get('OUT','/tmp/claude-0/s/533853208752/scratchpad/cast'); G=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','assets'); os.makedirs(G+'/cast',exist_ok=True)
for n in sys.argv[1:]:
    a=Image.open(f'{OUT}/{n}_a.png'); nm=np.array(Image.open(f'{OUT}/{n}_n.png')); o=np.array(Image.open(f'{OUT}/{n}_o.png')); a.save(f'{G}/cast/{n}_a.webp',quality=90,method=6,exact=True); Image.fromarray(np.dstack([nm[...,0],nm[...,1],o[...,1],o[...,2]])).save(f'{G}/cast/{n}_b.webp',quality=92,method=6,exact=True)
    shutil.copy(f'{OUT}/{n}.glb',f'{G}/models/{n}.glb')
    for k in 'ab':
        p=f'{G}/cast/{n}_{k}.webp.import'
        if not os.path.exists(p): open(p,'w').write(f'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://assets/cast/{n}_{k}.webp"\n\n[params]\n\ncompress/mode=1\ncompress/lossy_quality=0.88\nmipmaps/generate=true\n')
    print(n,sum(os.path.getsize(f'{G}/cast/{n}_{k}.webp') for k in 'ab')//1024,'KB')
