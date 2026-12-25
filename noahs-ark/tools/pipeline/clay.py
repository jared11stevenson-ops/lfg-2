import sys, os; sys.path.insert(0, os.path.dirname(__file__)); from common import *
src, out = sys.argv[1:3]; which = sys.argv[3].split(',') if len(sys.argv) > 3 else ['side', 'front', 'q', 'face', 'prof']; sc = reset(); 
for i, f in enumerate(src.split('+')):
    a, b = load(f, f'm{i}'); a.data.materials.append(clay()); b and b.data.materials.append(clay((.12, .08, .05), .3))
light(sc); sc.render.threads_mode = 'FIXED'; sc.render.threads = 2
V = dict(side=dict(target=(0, .02, .62), az=90, el=0, ortho=2.75, size=(900, 520)), front=dict(target=(0, 0, .62), az=0, el=3, ortho=1.6, size=(420, 520)), back=dict(target=(0, 0, .62), az=180, el=3, ortho=1.6, size=(420, 520)), q=dict(target=(0, 0, .6), az=42, el=10, fov=20, size=(800, 520)), face=dict(target=(0, -1.0, .99), az=0, el=2, dist=3, ortho=.52, size=(520, 520)), prof=dict(target=(0, -1.03, .98), az=90, el=0, dist=3, ortho=.6, size=(520, 520)), fq=dict(target=(0, -1.0, .99), az=38, el=4, dist=3, ortho=.56, size=(520, 520)))
for w in which: V[w]['spp'] = 10; shot(sc, f'{out}_{w}.png', **V[w])
