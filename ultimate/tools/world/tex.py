import json,sys,urllib.request as u,os
from concurrent.futures import ThreadPoolExecutor
def G(x): return u.urlopen(u.Request(x,headers={'User-Agent':'asset-fetch/1.0'}),timeout=60).read()
def one(n):
    d=json.loads(G('https://api.polyhaven.com/files/'+n)); r=[]
    for k in ('Diffuse','nor_gl'):
        if k in d and '1k' in d[k]: open(f'ph/t/{n}-{k}.jpg','wb').write(G(d[k]['1k']['jpg']['url'])); r.append(k)
    return n,r
with ThreadPoolExecutor(5) as ex:
    for x in ex.map(one,sys.argv[1:]): print(*x)
