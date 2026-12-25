"""Anatomy: MakeHuman's CC0 base mesh and targets, read straight from the MPFB data folder (env MPFB). Units become metres, Y up, facing +Z."""
import os, gzip, json, numpy as np
from functools import lru_cache
D=os.environ.get('MPFB','/tmp/claude-0/s/533853208752/scratchpad/mh/mpfb')+'/data/'
BONES={'pelvis':'hips','spine_01':'spine','spine_02':'spine','spine_03':'chest','neck_01':'neck','head':'head','clavicle':'clav','upperarm':'upArm','lowerarm':'fore','hand':'hand','thigh':'thigh','calf':'shin','foot':'foot','ball':'toe'}
@lru_cache(None)
def base():
    V=[];F=[];G=[];UV=[];T=[];g=''
    for l in open(D+'3dobjs/base.obj'):
        if l[:2]=='v ': V.append([float(x) for x in l.split()[1:4]])
        elif l[:2]=='g ': g=l[2:].strip()
        elif l[:2]=='f ': F.append([int(p.split('/')[0])-1 for p in l.split()[1:]]); G.append(g)
    return np.array(V),F,np.array(G)
@lru_cache(None)
def target(n):
    ix=[];d=[]
    for l in gzip.open(D+'targets/'+n+'.target.gz','rt'):
        q=l.split()
        if len(q)==4 and q[0]!='#': ix.append(int(q[0])); d.append([float(x) for x in q[1:]])
    return np.array(ix,int),np.array(d,float).reshape(-1,3)
def shape(sex='male',age='young',muscle=.5,weight=.5,ideal=1.,race=(.34,.33,.33),extra={}):
    """muscle and weight run 0 to 1, .5 is average. extra: {target path: amount}; an 'l-' name is mirrored to 'r-'"""
    V=base()[0].copy()
    def ad(n,a):
        if abs(a)<1e-3: return
        i,d=target(n); V[i]+=d*a
    for r,w in zip(('african','asian','caucasian'),race): ad(f'macrodetails/{r}-{sex}-{age}',w)
    def mix(x,k): return [(f'min{k}',max(0,1-2*x)),(f'average{k}',1-abs(2*x-1)),(f'max{k}',max(0,2*x-1))]
    for m,a in mix(muscle,'muscle'):
        for w,b in mix(weight,'weight'):
            ad(f'macrodetails/universal-{sex}-{age}-{m}-{w}',a*b)
            if a*b>.001:
                try: ad(f'macrodetails/proportions/{sex}-{age}-{m}-{w}-idealproportions',a*b*ideal)
                except FileNotFoundError: pass
    for n,a in extra.items():
        ad(n,a)
        p,q=n.rsplit('/',1)
        if q.startswith('l-'): ad(p+'/r-'+q[2:],a)
    return V
@lru_cache(None)
def weights(): # vertex x bone, on the game's own skeleton
    w=json.load(open(D+'rigs/standard/weights.game_engine.json'))['weights']; names=[]; W={}
    for k,v in w.items():
        if not v: continue
        sd='L' if k.endswith('_l') else 'R' if k.endswith('_r') else ''; b=k[:-2] if sd else k
        if b.split('_')[0] in('index','middle','ring','pinky'): n='fing'+('1' if '_01' in b else '2')
        elif b.startswith('thumb'): n='thumb'
        elif b.lower() in BONES: n=BONES[b.lower()]
        else: n='root'
        a=W.setdefault(n+sd,np.zeros(len(base()[0])))
        for i,x in v: a[int(i)]+=x
    return W
def joints(V):
    """bone -> (head position, parent)"""
    r=json.load(open(D+'rigs/standard/rig.game_engine.json')); r=r.get('bones',r); F=base()[1]; G=base()[2]; cube={}
    for f,g in zip(F,G):
        if g.startswith('joint'): cube.setdefault(g,set()).update(f)
    def at(n,e='head'):
        q=r[n][e]
        if q.get('cube_name') in cube: return V[list(cube[q['cube_name']])].mean(0)
        if 'vertex_indices' in q: return V[q['vertex_indices']].mean(0)
        if 'vertex_index' in q: return V[q['vertex_index']]
        raise KeyError(n)
    J={'root':(np.zeros(3),None),'hips':(at('pelvis'),'root'),'spine':(at('spine_01'),'hips'),'chest':(at('spine_03'),'spine'),'neck':(at('neck_01'),'chest'),'head':(at('head'),'neck')}
    for s,t in(('_l','L'),('_r','R')):
        J['clav'+t]=(at('clavicle'+s),'chest'); J['upArm'+t]=(at('upperarm'+s),'clav'+t); J['fore'+t]=(at('lowerarm'+s),'upArm'+t); J['hand'+t]=(at('hand'+s),'fore'+t)
        J['fing1'+t]=(np.mean([at(x+'_01'+s) for x in('index','middle','ring','pinky')],0),'hand'+t); J['fing2'+t]=(np.mean([at(x+'_02'+s) for x in('index','middle','ring','pinky')],0),'fing1'+t); J['thumb'+t]=(at('thumb_01'+s),'hand'+t)
        J['thigh'+t]=(at('thigh'+s),'hips'); J['shin'+t]=(at('calf'+s),'thigh'+t); J['foot'+t]=(at('foot'+s),'shin'+t); J['toe'+t]=(at('ball'+s),'foot'+t)
        J['_ix'+t]=(at('index_01'+s),None); J['_pk'+t]=(at('pinky_01'+s),None); J['_tip'+t]=(at('ball'+s,'tail'),None); J['_mid'+t]=(at('middle_03'+s,'tail'),None)
    J['_top']=(at('head','tail'),None)
    return J
