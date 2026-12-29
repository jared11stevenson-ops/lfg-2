import json,sys,os,urllib.request as u
from concurrent.futures import ThreadPoolExecutor
def get(url,p):
    os.makedirs(os.path.dirname(p),exist_ok=True); r=u.Request(url,headers={'User-Agent':'asset-fetch/1.0'}); open(p,'wb').write(u.urlopen(r,timeout=90).read())
res=sys.argv[1]
for n in sys.argv[2:]:
    d=json.load(u.urlopen(u.Request('https://api.polyhaven.com/files/'+n,headers={'User-Agent':'asset-fetch/1.0'}),timeout=30)); g=d['gltf'][res]['gltf']; J=[(g['url'],f'ph/m/{n}/{n}.gltf')]+[(v['url'],f'ph/m/{n}/'+os.path.normpath(k).lstrip('/.')) for k,v in g['include'].items()]
    with ThreadPoolExecutor(6) as ex: list(ex.map(lambda a:get(*a),J))
    print(n,sum(os.path.getsize(p) for _,p in J)//1000000,'MB')
