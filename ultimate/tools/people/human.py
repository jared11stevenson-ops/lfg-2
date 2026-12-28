"""Numpy reader for the MakeHuman CC0 base mesh, morph targets and fitted clothes."""
import numpy as np, gzip, json, os, re, functools
ROOT=os.path.dirname(os.path.abspath(__file__)); D=ROOT+'/mpfb/data'
def load_obj(p):
    V=[];T=[];F=[];FT=[];G=[];g='';
    for l in open(p,encoding='utf8',errors='ignore'):
        if l.startswith('v '): V.append([float(x) for x in l.split()[1:4]])
        elif l.startswith('vt '): T.append([float(x) for x in l.split()[1:3]])
        elif l.startswith('g '): g=l.split()[1] if len(l.split())>1 else ''
        elif l.startswith('f '):
            a=[x.split('/') for x in l.split()[1:]]; F.append([int(x[0])-1 for x in a]); FT.append([int(x[1])-1 if len(x)>1 and x[1] else 0 for x in a]); G.append(g)
    return np.array(V),np.array(T) if T else np.zeros((1,2)),F,FT,G
BV,BT,BF,BFT,BG=load_obj(D+'/3dobjs/base.obj')
_jg={}
for f,g in zip(BF,BG):
    if g.startswith('joint-'): _jg.setdefault(g[6:],set()).update(f)
JOINT={k:np.array(sorted(v)) for k,v in _jg.items()}
@functools.lru_cache(None)
def target(name):
    I=[];X=[]
    for l in gzip.open(f'{D}/targets/{name}.target.gz','rt',encoding='utf8',errors='ignore'):
        if l[:1] in '#\n' or not l.strip(): continue
        a=l.split(); I.append(int(a[0])); X.append([float(x) for x in a[1:4]])
    return np.array(I,int),np.array(X).reshape(-1,3)
def morph(spec):
    V=BV.copy()
    for n,w in spec.items():
        i,x=target(n)
        if len(i): V[i]+=x*w
    return V
def body(sex,race,muscle=.8,weight=.45,height=0,face=None,prop=.6):
    s={}
    for r,w in race.items(): s[f'macrodetails/{r}-{sex}-young']=w
    m={'averagemuscle':1-max(0,(muscle-.5)*2),'maxmuscle':max(0,(muscle-.5)*2)}; w={'averageweight':1-abs(weight-.5)*2,('minweight' if weight<.5 else 'maxweight'):abs(weight-.5)*2}
    for a,x in m.items():
        for b,y in w.items():
            if x*y>1e-4:
                s[f'macrodetails/universal-{sex}-young-{a}-{b}']=x*y
                if height: s[f"macrodetails/height/{sex}-young-{a}-{b}-{'max' if height>0 else 'min'}height"]=x*y*abs(height)
                k=f'macrodetails/proportions/{sex}-young-{a}-{b}-idealproportions'
                if prop and os.path.exists(f'{D}/targets/{k}.target.gz'): s[k]=x*y*prop
    for k,v in (face or {}).items():
        if '*' in k: s[k.replace('*','l')]=v; s[k.replace('*','r')]=v
        else: s[k]=v
    return morph(s)
def joints(V): return {k:V[i].mean(0) for k,i in JOINT.items()}
class Cloth:
    def __init__(s,path):
        d=os.path.dirname(path); s.name=os.path.basename(path)[:-6]; s.refs=[];s.w=[];s.off=[]; sc=[None]*3; s.dele=set(); s.obj=None; mode=''; s.mat=None
        for l in open(path,encoding='utf8',errors='ignore'):
            a=l.split()
            if not a or l[0]=='#': continue
            if a[0]=='obj_file': s.obj=os.path.join(d,a[1])
            elif a[0] in('x_scale','y_scale','z_scale'): sc['xyz'.index(a[0][0])]=(int(a[1]),int(a[2]),float(a[3]))
            elif a[0]=='material': s.mat=os.path.join(d,a[1])
            elif a[0]=='verts': mode='v'
            elif a[0]=='delete_verts': mode='d'
            elif mode=='v' and re.match(r'^-?\d+$',a[0]):
                if len(a)==1: s.refs.append([int(a[0])]*3); s.w.append([1,0,0]); s.off.append([0,0,0])
                elif len(a)>=9: s.refs.append([int(x) for x in a[:3]]); s.w.append([float(x) for x in a[3:6]]); s.off.append([float(x) for x in a[6:9]])
                else: s.refs.append([int(x) for x in a[:3]]); s.w.append([float(x) for x in a[3:6]]); s.off.append([0,0,0])
            elif mode=='d':
                t=' '.join(a)
                for m in re.finditer(r'(\d+)(?:\s*-\s*(\d+))?',t):
                    s.dele.update(range(int(m[1]),int(m[2] or m[1])+1))
            elif not re.match(r'^-?\d',a[0]): mode=''
        s.sc=sc; s.refs=np.array(s.refs);s.w=np.array(s.w);s.off=np.array(s.off)
        s.V0,s.T,s.F,s.FT,_=load_obj(s.obj)
        s.tex=None
        if s.mat and os.path.exists(s.mat):
            for l in open(s.mat,encoding='utf8',errors='ignore'):
                a=l.split()
                if a and a[0]=='diffuseTexture': s.tex=os.path.join(os.path.dirname(s.mat),a[1])
    def fit(s,V):
        k=np.ones(3)
        for i,c in enumerate(s.sc):
            if c: k[i]=abs(V[c[0]][i]-V[c[1]][i])/c[2]
        return (V[s.refs]*s.w[:,:,None]).sum(1)+s.off*k
def tri(F,FT):
    A=[];B=[]
    for f,t in zip(F,FT):
        for i in range(1,len(f)-1): A.append([f[0],f[i],f[i+1]]); B.append([t[0],t[i],t[i+1]])
    return np.array(A),np.array(B)
