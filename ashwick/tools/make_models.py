"""Sculpts every Ashwick model from signed-distance fields and exports skinned, animated GLBs.
usage: python3 make_models.py [name ...]   (no names = all, in parallel)"""
import sys, os, json, struct, numpy as np
from multiprocessing import Pool
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','assets','models')
def hx(h): return np.array([int(h[i:i+2],16)/255 for i in (0,2,4)])**2.2
def rotm(r):
    x,y,z=np.radians(r); cx,sx,cy,sy,cz,sz=np.cos(x),np.sin(x),np.cos(y),np.sin(y),np.cos(z),np.sin(z)
    return np.array([[cy,0,sy],[0,1,0],[-sy,0,cy]])@np.array([[1,0,0],[0,cx,-sx],[0,sx,cx]])@np.array([[cz,-sz,0],[sz,cz,0],[0,0,1]])
def quat(r):
    m=rotm(r); w=np.sqrt(max(0,1+m[0,0]+m[1,1]+m[2,2]))/2
    if w>1e-4: return [(m[2,1]-m[1,2])/(4*w),(m[0,2]-m[2,0])/(4*w),(m[1,0]-m[0,1])/(4*w),w]
    x=np.sqrt(max(0,1+m[0,0]-m[1,1]-m[2,2]))/2
    if x>1e-4: return [x,(m[0,1]+m[1,0])/(4*x),(m[0,2]+m[2,0])/(4*x),0]
    return [0,1,0,0]
# ---------- SDF sculpting ----------
MT=dict(skin=0,cloth=1,leather=2,metal=3,fur=4,wood=5,block=6,slate=7,plaster=8,bark=9,rock=10,bone=11)
STEEL=set('5a5a66 4a4656 4c4c58 46464f 7a7a86 9c9ca4 8a8c96 c8ccd8 c4c8d6 2a2a30 3b3b44 3a3844 6b6670 dfe3ee e6e8f0 d8dae4 c29a3d d9b04c c9a04a d8b85a b08a3c 5a5a60 9aa0ac 3a3a42 b8bcc8 a37f35 a8aebc 44444a 7d7768 34343c 5a5a68'.split())
def matof(h,fur=0,rip=0,bone=''): # which detail layer a painted colour belongs to
    r,g,b=(int(h[i:i+2],16)/255 for i in(0,2,4)); v=max(r,g,b); sat=(v-min(r,g,b))/(v+1e-9)
    if fur or bone in('hair','tail'): return 4
    if rip or bone=='cape': return 1
    if h in STEEL: return 3
    if v>.72 and sat<.32: return 11
    if r>g>b and sat>.25 and v<.5 and (r-g)/(r-b+1e-9)<.75: return 2
    return 1
class S:
    skins=(); fine=False
    def __init__(s): s.p=[]; s.m=[]
    def add(s,f,bone,col,k,em,m,mt=None):
        if mt is None: mt=0 if em or col in s.skins else matof(col,bone=bone)
        s.m+=[mt]*(2 if m else 1); s.p.append((f,bone,hx(col),k,em))
        if m:
            g=lambda P,f=f:f(P*np.array([-1,1,1])); b=bone[:-1]+'R' if bone.endswith('L') else bone
            s.p.append((g,b,hx(col),k,em))
        return s
    def cap(s,a,b,ra,rb,bone,col,k=.03,m=0,em=0,rip=0,n=9):
        a,b=np.array(a,float),np.array(b,float); ba=b-a; L=ba@ba+1e-9
        def f(P):
            h=np.clip((P-a)@ba/L,0,1); q=P-a-h[...,None]*ba
            d=np.linalg.norm(q,axis=-1)-(ra+(rb-ra)*h)
            if rip: d=d+rip*np.sin(np.arctan2(q[...,0],q[...,2])*n+h*3)*h
            return d
        return s.add(f,bone,col,k,em,m,1 if rip and col not in s.skins else None)
    def ell(s,c,r,bone,col,k=.03,m=0,em=0,rot=(0,0,0),fur=0):
        c,r=np.array(c,float),np.array(r,float); R=rotm(rot)
        def f(P):
            q=(P-c)@R; k0=np.linalg.norm(q/r,axis=-1); k1=np.linalg.norm(q/(r*r),axis=-1)+1e-9
            d=k0*(k0-1)/k1
            if fur: d=d+fur*np.sin(P[...,0]*70+P[...,1]*30)*np.sin(P[...,1]*45+P[...,2]*50)
            return d
        return s.add(f,bone,col,k,em,m,4 if fur else None)
    def box(s,c,h,bone,col,k=0,m=0,em=0,rot=(0,0,0),r=.012):
        c,h=np.array(c,float),np.array(h,float)-r; R=rotm(rot)
        def f(P):
            q=np.abs((P-c)@R)-h
            return np.linalg.norm(np.maximum(q,0),axis=-1)+np.minimum(q.max(-1),0)-r
        return s.add(f,bone,col,k,em,m)
    def path(s,pts,r0,r1,bone,col,k=.02,m=0,em=0):
        n=len(pts)-1
        for i in range(n): s.cap(pts[i],pts[i+1],r0+(r1-r0)*i/n,r0+(r1-r0)*(i+1)/n,bone,col,k,m,em)
        return s
    def raw(s,P): return np.stack([p[0](P) for p in s.p],-1)
    def d(s,P):
        out=None
        for f,_,_,k,_ in s.p:
            v=f(P)
            if out is None: out=v
            elif k>0:
                h=np.clip(.5+.5*(out-v)/k,0,1); out=out*(1-h)+v*h-k*h*(1-h)
            else: out=np.minimum(out,v)
        return out
    def mesh(s,lo,hi,vox,tris,jit=.12,seed=1):
        from skimage.measure import marching_cubes; import fast_simplification as fs
        ax=[np.arange(l,h,vox) for l,h in zip(lo,hi)]
        G=np.stack(np.meshgrid(*ax,indexing='ij'),-1).astype(np.float32)
        V,F,_,_=marching_cubes(s.d(G),0,spacing=(vox,)*3); V=V+np.array(lo); F=F[:,::-1]
        if len(F)>tris: V,F=fs.simplify(V.astype(np.float32),F.astype(np.uint32),1-tris/len(F))
        V=np.asarray(V,float); e=.006
        n=np.stack([s.d(V+np.eye(3)[i]*e)-s.d(V-np.eye(3)[i]*e) for i in range(3)],-1); n/=np.linalg.norm(n,axis=1,keepdims=True)+1e-9
        fn=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]])
        if (np.sum(fn*n[F[:,0]],1)).mean()<0: F=F[:,::-1]
        D=s.raw(V); near=D.argmin(1); col=np.array([p[2] for p in s.p])[near]; em=np.array([p[4] for p in s.p])[near]
        ao=np.ones(len(V))
        for h,w in ((.05,.35),(.12,.3),(.28,.25)): ao-=w*np.clip((h-s.d(V+n*h))/h,0,1)
        rng=np.random.default_rng(seed); j=1+jit*(np.sin(V[:,0]*31+V[:,1]*17)*np.sin(V[:,1]*23+V[:,2]*29)+rng.uniform(-.5,.5,len(V)))
        shade=(np.clip(ao,.18,1)*j)[:,None]; c=np.where(em[:,None]>0,col,col*shade)
        return V,F,n,np.c_[np.clip(c,0,1),1-np.clip(em,0,1)],D
    def weights(s,D,bones,sig=.035):
        W=np.zeros((len(D),len(bones)))
        for i,p in enumerate(s.p): W[:,bones.index(p[1])]=np.maximum(W[:,bones.index(p[1])],np.exp(-(D[:,i]-D.min(1))/sig))
        ix=np.argsort(-W,1)[:,:4]; w=np.take_along_axis(W,ix,1); return ix,w/w.sum(1,keepdims=True)
# ---------- GLB ----------
def rest(V,D,s): # rest position and material for the detail shader: UV=(x,y) UV2=(z,material)
    m=np.r_[np.array(s.m)[D.argmin(1)],np.zeros(len(V)-len(D))]; return dict(uv=V[:,:2],uv2=np.c_[V[:,2],m])
def glb(name,V,F,N,C,skin=None,anims=None,uv=None,uv2=None,mat='ashwick_vc'):
    bv,acc,buf=[],[],bytearray()
    def a(x,ct,ty,mm=False,tgt=None):
        x=np.ascontiguousarray(x); b=x.tobytes()
        while len(buf)%4: buf.append(0)
        v={'buffer':0,'byteOffset':len(buf),'byteLength':len(b)}
        if tgt: v['target']=tgt
        bv.append(v); buf.extend(b); d={'bufferView':len(bv)-1,'componentType':ct,'count':len(x),'type':ty}
        if mm: d['min'],d['max']=np.atleast_1d(x.min(0)).tolist(),np.atleast_1d(x.max(0)).tolist()
        acc.append(d); return len(acc)-1
    f=lambda x:np.asarray(x,np.float32)
    at={'POSITION':a(f(V),5126,'VEC3',True,34962),'NORMAL':a(f(N),5126,'VEC3',False,34962),'COLOR_0':a(f(C),5126,'VEC4',False,34962)}
    if uv is not None: at['TEXCOORD_0']=a(f(uv),5126,'VEC2',False,34962); at['TEXCOORD_1']=a(f(uv2),5126,'VEC2',False,34962)
    g={'asset':{'version':'2.0','generator':'ashwick'},'scene':0,'materials':[{'name':mat,'pbrMetallicRoughness':{'metallicFactor':0,'roughnessFactor':.85}}]}
    nodes=[]
    if skin:
        names,par,pos,ix,w=skin
        at['JOINTS_0']=a(ix.astype(np.uint8),5121,'VEC4',False,34962); at['WEIGHTS_0']=a(f(w),5126,'VEC4',False,34962)
        for i,n in enumerate(names):
            pp=pos[par[i]] if par[i]>=0 else np.zeros(3)
            nd={'name':n,'translation':(pos[i]-pp).tolist()}; ch=[j for j in range(len(names)) if par[j]==i]
            if ch: nd['children']=ch
            nodes.append(nd)
        ib=np.tile(np.eye(4),(len(names),1,1)); ib[:,3,:3]=-pos
        g['skins']=[{'joints':list(range(len(names))),'skeleton':0,'inverseBindMatrices':a(f(ib).reshape(-1,16),5126,'MAT4')}]
        nodes.append({'name':name,'mesh':0,'skin':0}); g['scenes']=[{'nodes':[0,len(nodes)-1]}]
        g['animations']=[]
        for an,(T,tr,hip) in (anims or {}).items():
            t=a(f(T),5126,'SCALAR',True); A={'name':an,'samplers':[],'channels':[]}
            for b,R in tr.items():
                if b not in names: continue
                A['samplers'].append({'input':t,'output':a(f([quat(r) for r in R]),5126,'VEC4')}); A['channels'].append({'sampler':len(A['samplers'])-1,'target':{'node':names.index(b),'path':'rotation'}})
            hb=1; base=pos[hb]-pos[par[hb]]
            A['samplers'].append({'input':t,'output':a(f(base+np.array(hip)),5126,'VEC3')}); A['channels'].append({'sampler':len(A['samplers'])-1,'target':{'node':hb,'path':'translation'}})
            g['animations'].append(A)
    else: nodes.append({'name':name,'mesh':0}); g['scenes']=[{'nodes':[0]}]
    g['nodes']=nodes; idx=a(np.asarray(F,np.uint32).reshape(-1),5125,'SCALAR',False,34963)
    g['meshes']=[{'name':name,'primitives':[{'attributes':at,'indices':idx,'material':0}]}]
    g['accessors'],g['bufferViews'],g['buffers']=acc,bv,[{'byteLength':len(buf)}]
    j=json.dumps(g,separators=(',',':')).encode(); j+=b' '*(-len(j)%4); buf+=b'\0'*(-len(buf)%4)
    with open(f'{OUT}/{name}.glb','wb') as o:
        o.write(struct.pack('<III',0x46546C67,2,28+len(j)+len(buf))+struct.pack('<II',len(j),0x4E4F534A)+j+struct.pack('<II',len(buf),0x004E4942)+buf)
    print(name,len(F),'tris')
# ---------- rigs & animation ----------
HB=[('root',None,(0,0,0)),('hips','root',(0,.95,0)),('spine','hips',(0,1.08,0)),('chest','spine',(0,1.26,0)),('head','chest',(0,1.52,0)),('hair','head',(0,1.6,-.09)),('cape','chest',(0,1.42,-.12)),
 ('upArmL','chest',(.2,1.42,0)),('foreL','upArmL',(.29,1.17,0)),('handL','foreL',(.35,.93,.02)),('upArmR','chest',(-.2,1.42,0)),('foreR','upArmR',(-.29,1.17,0)),('handR','foreR',(-.35,.93,.02)),
 ('thighL','hips',(.1,.92,0)),('shinL','thighL',(.12,.5,.01)),('thighR','hips',(-.1,.92,0)),('shinR','thighR',(-.12,.5,.01))]
QB=[('root',None,(0,0,0)),('body','root',(0,1,0)),('qneck','body',(0,1.12,.45)),('qhead','qneck',(0,1.55,.72)),('tail','body',(0,1.1,-.58)),
 ('FL','body',(.15,.95,.38)),('F2L','FL',(.15,.5,.4)),('FR','body',(-.15,.95,.38)),('F2R','FR',(-.15,.5,.4)),('BL','body',(.15,.98,-.42)),('B2L','BL',(.15,.52,-.5)),('BR','body',(-.15,.98,-.42)),('B2R','BR',(-.15,.52,-.5))]
RIDE=.38
XB=QB+[(n,('body' if n=='spine' else p),(x,y+RIDE,z)) for n,p,(x,y,z) in HB if n in('spine','chest','head','hair','cape','upArmL','foreL','handL','upArmR','foreR','handR')]
def rig(B,scale=None): 
    n=[b[0] for b in B]; return n,[n.index(b[1]) if b[1] else -1 for b in B],np.array([b[2] for b in B],float)
def keys(dur,ks,fps=20):
    """ks: [(t, {bone:(rx,ry,rz)}, (hipx,y,z))] eased between keys"""
    T=np.linspace(0,dur,max(3,int(dur*fps)+1)); bones={b for k in ks for b in k[1]}; tr={b:[] for b in bones}; hp=[]
    for t in T:
        i=max([j for j in range(len(ks)) if ks[j][0]<=t+1e-6]); j=min(i+1,len(ks)-1)
        u=0 if i==j else (t-ks[i][0])/(ks[j][0]-ks[i][0]); u=u*u*(3-2*u); z=np.zeros(3)
        for b in bones: tr[b].append(np.array(ks[i][1].get(b,z))*(1-u)+np.array(ks[j][1].get(b,z))*u)
        ha=[np.array(k[2] if len(k)>2 else z,float) for k in (ks[i],ks[j])]; hp.append(ha[0]*(1-u)+ha[1]*u)
    return T,tr,hp
def cyc(dur,f,n=16):
    T=np.linspace(0,dur,n+1); P=[f(2*np.pi*t/dur) for t in T]; return T,{b:[p[0].get(b,(0,0,0)) for p in P] for b in P[0][0]},[p[1] for p in P]
s_=np.sin; c_=np.cos
def hum_anims(style='hero'):
    b=dict(hero=0,brute=18,float=0,beast=28)[style]; g=(style=='float')
    rest={'upArmL':(-8,0,8),'upArmR':(-8,0,-8),'foreL':(-28,0,0),'foreR':(-28,0,0),'spine':(b,0,0),'head':(-b*.8,0,0)}
    def R(**k): d=dict(rest); d.update(k); return d
    def idle(p): return R(chest=(2*s_(p),0,0),upArmL=(-8,0,10+3*s_(p)),upArmR=(-8,0,-10-3*s_(p)),head=(-b*.8,4*s_(p),0),cape=(4+3*s_(p),0,0),hair=(3*s_(p),0,0),thighL=(-6,0,4),thighR=(4,0,-4),shinL=(8,0,0),shinR=(6,0,0)),(0,(.06*s_(p) if g else -.012+.01*s_(p)),0)
    def run(p):
        l=48*s_(p); q=0.15 if g else 1; a=10 if style!='hero' else 0
        return R(spine=(b+14,-7*s_(p),0),chest=(4,12*s_(p),0),thighL=(-l*q-8,0,2),thighR=(l*q-8,0,-2),shinL=((38+38*c_(p))*q,0,0),shinR=((38-38*c_(p))*q,0,0),upArmL=(l*.9-a*3,0,12),upArmR=(-l*.75-a*3,0,-12),foreL=(-70,0,0),foreR=(-60,0,0),head=(-b*.8-10,0,0),cape=(38+7*s_(2*p),0,0),hair=(30+8*s_(2*p),0,0)),(0,-.03+.045*abs(s_(p)) if not g else .05*s_(p),0)
    st=dict(thighL=(-34,0,6),shinL=(40,0,0),thighR=(24,0,-6),shinR=(16,0,0)); st2=dict(thighL=(22,0,6),shinL=(16,0,0),thighR=(-34,0,-6),shinR=(40,0,0))
    A={'idle':cyc(2.4,idle),'run':cyc(.62 if style=='hero' else .8,run)}
    A['atk1']=keys(.42,[(0,R(),),(.1,R(spine=(b,-25,0),chest=(0,-45,0),upArmR=(-80,0,-75),foreR=(-50,0,0),handR=(60,0,0),cape=(20,0,0),**st)),(.22,R(spine=(b+10,25,0),chest=(5,48,0),upArmR=(-85,0,40),foreR=(-10,0,0),handR=(80,0,0),cape=(40,-20,0),hair=(20,-20,0),**st),(0,-.08,.1)),(.42,R())])
    A['atk2']=keys(.42,[(0,R(),),(.1,R(spine=(b,25,0),chest=(0,45,0),upArmR=(-85,0,55),foreR=(-60,0,0),handR=(60,0,0),cape=(20,0,0),**st2)),(.22,R(spine=(b+8,-25,0),chest=(5,-50,0),upArmR=(-85,0,-75),foreR=(-10,0,0),handR=(80,0,0),upArmL=(30,0,40),cape=(40,20,0),hair=(20,20,0),**st2),(0,-.08,.1)),(.42,R())])
    A['atk3']=keys(.6,[(0,R(),),(.18,R(spine=(b-20,0,0),upArmR=(-190,0,-10),upArmL=(-185,0,10),foreR=(-40,0,0),foreL=(-40,0,0),handR=(20,0,0),cape=(5,0,0),**st),(0,.1,0)),(.3,R(spine=(b+38,0,0),chest=(12,0,0),upArmR=(-50,0,8),upArmL=(-50,0,-8),foreR=(-10,0,0),foreL=(-10,0,0),handR=(75,0,0),cape=(30,0,0),hair=(40,0,0),**st),(0,-.22,.15)),(.42,R(spine=(b+34,0,0),chest=(12,0,0),upArmR=(-50,0,8),upArmL=(-50,0,-8),handR=(75,0,0),cape=(20,0,0),**st),(0,-.22,.15)),(.6,R())])
    A['heavy']=keys(.75,[(0,R(),),(.25,R(spine=(b-15,-40,0),chest=(-5,-60,0),upArmR=(-100,0,-90),upArmL=(-90,0,-30),handR=(40,0,0),**st2),(0,-.1,-.1)),(.4,R(spine=(b+15,50,0),chest=(8,80,0),upArmR=(-80,0,50),upArmL=(20,0,50),foreR=(-5,0,0),handR=(85,0,0),cape=(70,-30,0),hair=(50,-30,0),**st),(0,-.18,.2)),(.55,R(spine=(b+15,50,0),chest=(8,80,0),upArmR=(-80,0,50),upArmL=(20,0,50),handR=(85,0,0),**st),(0,-.18,.2)),(.75,R())])
    A['stab']=keys(.4,[(0,R(),),(.1,R(spine=(b,-30,0),chest=(0,-50,0),upArmR=(20,0,-25),foreR=(-110,0,0),handR=(95,0,0),upArmL=(-70,0,20),cape=(15,0,0),**st),(0,-.05,-.08)),(.18,R(spine=(b+16,30,0),chest=(6,45,0),upArmR=(-92,0,8),foreR=(-4,0,0),handR=(92,0,0),upArmL=(35,0,30),cape=(55,0,0),hair=(45,0,0),**st),(0,-.16,.3)),(.27,R(spine=(b+14,28,0),chest=(6,42,0),upArmR=(-92,0,8),foreR=(-4,0,0),handR=(92,0,0),upArmL=(35,0,30),cape=(40,0,0),**st),(0,-.16,.28)),(.4,R())])
    A['stab2']=keys(.36,[(0,R(),),(.09,R(spine=(b-6,25,0),chest=(0,40,0),upArmR=(-60,0,30),foreR=(-115,0,0),handR=(85,0,0),cape=(20,0,0),**st2),(0,0,-.05)),(.17,R(spine=(b+12,-15,0),chest=(5,-20,0),upArmR=(-98,0,-14),foreR=(-4,0,0),handR=(96,0,0),upArmL=(30,0,40),cape=(55,0,0),hair=(40,0,0),**st2),(0,-.1,.26)),(.25,R(spine=(b+12,-15,0),upArmR=(-98,0,-14),foreR=(-4,0,0),handR=(96,0,0),**st2),(0,-.1,.24)),(.36,R())])
    A['upper']=keys(.44,[(0,R(),),(.12,R(spine=(b+30,-25,0),chest=(10,-35,0),upArmR=(30,0,-40),foreR=(-20,0,0),handR=(50,0,0),cape=(10,0,0),**st),(0,-.26,0)),(.24,R(spine=(b-18,22,0),chest=(-12,30,0),head=(-15,0,0),upArmR=(-185,0,10),foreR=(-10,0,0),handR=(40,0,0),upArmL=(25,0,45),cape=(-10,0,0),hair=(-20,0,0),**st2),(0,.14,.12)),(.32,R(spine=(b-16,20,0),upArmR=(-185,0,10),upArmL=(25,0,45),**st2),(0,.1,.12)),(.44,R())])
    A['smash']=keys(.66,[(0,R(),),(.2,R(spine=(b-26,-12,0),chest=(-14,-10,0),head=(10,0,0),upArmR=(-200,0,-14),upArmL=(-195,0,14),foreR=(-65,0,0),foreL=(-65,0,0),handR=(10,0,0),cape=(-8,0,0),**st),(0,.2,-.05)),(.32,R(spine=(b+48,0,0),chest=(18,0,0),head=(-20,0,0),upArmR=(-42,0,10),upArmL=(-42,0,-10),foreR=(-6,0,0),foreL=(-6,0,0),handR=(70,0,0),cape=(80,0,0),hair=(70,0,0),thighL=(-70,0,8),shinL=(78,0,0),thighR=(30,0,-8),shinR=(40,0,0)),(0,-.36,.24)),(.48,R(spine=(b+44,0,0),chest=(18,0,0),upArmR=(-42,0,10),upArmL=(-42,0,-10),handR=(70,0,0),cape=(20,0,0),thighL=(-70,0,8),shinL=(78,0,0),thighR=(30,0,-8),shinR=(40,0,0)),(0,-.36,.24)),(.66,R())])
    A['spin']=keys(.46,[(i*.46/6,R(spine=(b+10,i*60,0),upArmR=(-88,0,-55),foreR=(-6,0,0),handR=(85,0,0),upArmL=(-30,0,50),cape=(60,0,0),hair=(55,0,0),**(st if i%4<2 else st2)),(0,-.08+.05*(i%2),0)) for i in range(7)])
    A['cast']=keys(.6,[(0,R(),),(.18,R(spine=(b-14,0,0),upArmR=(-150,0,-25),upArmL=(-150,0,25),foreR=(-30,0,0),foreL=(-30,0,0),head=(-22,0,0),cape=(25,0,0),**st),(0,.05,0)),(.42,R(spine=(b-10,0,0),upArmR=(-160,0,-35),upArmL=(-160,0,35),head=(-25,0,0),cape=(35,0,0),**st),(0,.07,0)),(.6,R())])
    A['shoot']=keys(.4,[(0,R(),),(.1,R(chest=(0,-60,0),head=(0,55,0),upArmL=(-88,30,45),foreL=(0,0,0),upArmR=(-85,0,-40),foreR=(-130,0,0),**st)),(.2,R(chest=(0,-60,0),head=(0,55,0),upArmL=(-88,30,45),foreL=(0,0,0),upArmR=(-85,0,-80),foreR=(-110,0,0),**st)),(.4,R())])
    A['ult']=keys(.7,[(i*.7/8,R(spine=(b+8,i*45,0),upArmR=(-85,0,-60),upArmL=(-85,0,60),foreR=(-5,0,0),foreL=(-5,0,0),handR=(85,0,0),cape=(65,0,0),hair=(60,0,0),**(st if i%2 else st2)),(0,.06*(i%2),0)) for i in range(9)])
    A['dodge']=keys(.36,[(0,R(spine=(b+30,0,0),upArmL=(40,0,20),upArmR=(40,0,-20),cape=(60,0,0),hair=(50,0,0),**st),(0,-.2,0)),(.18,R(spine=(b+50,0,0),chest=(15,0,0),upArmL=(60,0,25),upArmR=(60,0,-25),cape=(85,0,0),hair=(70,0,0),**st2),(0,-.35,0)),(.36,R())])
    A['hit']=keys(.3,[(0,R()),(.08,R(spine=(b-24,18,0),head=(-20,0,10),upArmL=(20,0,35),upArmR=(20,0,-35)),(0,-.05,-.08)),(.3,R())])
    A['death']=keys(1.1,[(0,R()),(.35,R(spine=(b+30,0,0),head=(30,0,0),thighL=(-70,0,8),shinL=(110,0,0),thighR=(-60,0,-8),shinR=(115,0,0)),(0,-.42,0)),(.8,R(hips=(78,0,8),spine=(10,0,0),head=(-20,30,0),upArmL=(-150,0,30),upArmR=(-20,0,-60),thighL=(-10,0,10),shinL=(20,0,0),thighR=(5,0,-10),shinR=(30,0,0)),(0,-.82,.2)),(1.1,R(hips=(84,0,8),spine=(4,0,0),head=(-10,30,0),upArmL=(-160,0,40),upArmR=(-10,0,-70),shinL=(10,0,0),shinR=(20,0,0)),(0,-.84,.2))])
    A['work']=cyc(1.2,lambda p:(R(spine=(b+20+6*s_(p),0,0),upArmR=(-70-45*s_(p),0,-5),foreR=(-40,0,0),upArmL=(-30,0,10),foreL=(-50,0,0),thighL=(-12,0,5),shinL=(14,0,0)),(0,-.04,0)))
    return A
def quad_anims(rider=False):
    H=hum_anims() if rider else {}
    def idle(p): return dict(qneck=(3*s_(p),4*s_(p),0),qhead=(4*s_(p),0,0),tail=(10,12*s_(p),0)),(0,.012*s_(p),0)
    def run(p):
        f=lambda o,a:a*s_(p+o)
        return dict(body=(6*s_(p),0,0),qneck=(12-9*s_(p),0,0),qhead=(6*s_(p),0,0),tail=(55,8*s_(p),0),FL=(f(0,50),0,0),FR=(f(.6,50),0,0),BL=(f(3,48),0,0),BR=(f(3.6,48),0,0),F2L=(38+38*c_(p),0,0),F2R=(38+38*c_(p+.6),0,0),B2L=(-25-25*c_(p+3),0,0),B2R=(-25-25*c_(p+3.6),0,0)),(0,.09*c_(p),0)
    rear=dict(body=(-38,0,0),FL=(-60,0,0),FR=(-40,0,0),F2L=(85,0,0),F2R=(95,0,0),BL=(34,0,0),BR=(34,0,0),qneck=(10,0,0),tail=(20,0,0)); Z={}
    butt=dict(body=(8,0,0),qneck=(48,0,0),qhead=(20,0,0),FL=(-25,0,0),FR=(20,0,0),BL=(20,0,0),BR=(25,0,0)); wind=dict(body=(-10,0,0),qneck=(-28,0,0),qhead=(-10,0,0))
    A={'idle':cyc(2.6,idle),'run':cyc(.5,run)}
    A['atk1']=A['atk2']=keys(.45,[(0,Z),(.15,wind,(0,0,-.1)),(.25,butt,(0,-.05,.2)),(.45,Z)])
    A['heavy']=A['cast']=A['atk3']=keys(.8,[(0,Z),(.3,rear,(0,.25,0)),(.5,rear,(0,.27,0)),(.62,butt,(0,-.08,.1)),(.8,Z)])
    A['hit']=keys(.3,[(0,Z),(.1,dict(qneck=(-20,20,0),body=(-6,0,0)),(0,-.04,-.05)),(.3,Z)])
    A['death']=keys(1.1,[(0,Z),(.4,dict(body=(20,0,10),FL=(50,0,0),FR=(40,0,0),F2L=(80,0,0),F2R=(90,0,0)),(0,-.35,0)),(1.1,dict(body=(0,0,86),qneck=(30,0,0),FL=(20,0,0),FR=(-20,0,0),BL=(20,0,0),BR=(-15,0,0)),(0,-.75,0))])
    if rider:
        up=('spine','chest','head','hair','cape','upArmL','foreL','handL','upArmR','foreR','handR')
        for n,(T,tr,hp) in H.items():
            q=A.get(n if n in('idle','run','death','heavy') else 'idle'); u={b:r for b,r in tr.items() if b in up}
            for b in q[1]: # resample horse part on rider timing
                r=np.array(q[1][b],float); x=np.linspace(0,q[0][-1],len(T)); u[b]=[[np.interp(t,q[0],r[:,i]) for i in range(3)] for t in x]
            r=np.array(q[2],float); x=np.linspace(0,q[0][-1],len(T)); A[n]=(np.linspace(0,.5,len(T)) if n=='run' else T,u,[[np.interp(t,q[0],r[:,i]) for i in range(3)] for t in x])
    return A
# ---------- body parts ----------
SK='b98d6c'
def body(s,skin=SK,top='4a4038',leg='33302c',boot='1e1a17',bulk=1.,arm=None,legs=1,head=1,eye=None,hand=None):
    b=bulk; arm=arm or top; hand=hand or skin; s.skins=(*s.skins,skin)
    s.ell((0,1.0,0),(.15*b,.12,.115*b),'hips',leg,.05); s.ell((0,1.13,0),(.14*b,.13,.105*b),'spine',top,.06); s.ell((0,1.32,.0),(.185*b,.16,.13*b),'chest',top,.06)
    s.ell((.085*b,1.36,.075*b),(.09*b,.075,.06*b),'chest',top,.03,1)
    s.cap((0,1.44,0),(0,1.55,.01),.058*b,.052*b,'head',skin,.03)
    s.ell((.2*b,1.42,0),(.075*b,.075*b,.075*b),'upArmL',arm,.04,1); s.cap((.215*b,1.4,0),(.29,1.18,0),.06*b,.047*b,'upArmL',arm,.03,1); s.cap((.29,1.17,0),(.345,.97,.015),.05*b,.036*b,'foreL',arm,.025,1)
    s.ell((.36,.9,.025),(.032*b,.055,.04*b),'handL',hand,.015,1)
    if s.fine:
        s.ell((.247,1.31,.018),(.05*b,.085,.05*b),'upArmL',arm,.03,1); s.ell((.31,1.1,.004),(.046*b,.075,.046*b),'foreL',arm,.02,1); s.cap((.05,1.49,-.02),(.17*b,1.45,-.01),.045*b,.035*b,'chest',top,.04,1)
        s.cap((.352,.895,.05),(.35,.85,.078),.016,.012,'handL',hand,.01,1); s.box((.364,.845,.032),(.016,.035,.034),'handL',hand,.02,1,rot=(8,0,4)); s.ell((.36,.795,.045),(.017,.028,.034),'handL',hand,.02,1)
        if legs: s.ell((.122,.38,-.022),(.056*b,.11,.055*b),'shinL',boot,.03,1); s.cap((.12,.475,.005),(.12,.435,.004),.074*b,.07*b,'shinL',boot,.006,1); s.ell((.112,.72,.022),(.075*b,.15,.07*b),'thighL',leg,.04,1)
    if legs:
        s.cap((.1,.94,0),(.12,.52,.01),.088*b,.062*b,'thighL',leg,.03,1); s.cap((.12,.5,.01),(.12,.12,-.01),.062*b,.044*b,'shinL',boot,.02,1); s.ell((.12,.05,.05),(.05,.05,.115),'shinL',boot,.03,1)
    if head:
        s.ell((0,1.65,.01),(.088,.115,.1),'head',skin,.03); s.ell((0,1.585,.045),(.06,.05,.055),'head',skin,.03); s.cap((0,1.66,.1),(0,1.63,.122),.012,.018,'head',skin,.015)
        s.ell((.036,1.665,.092),(.017,.011,.012),'head',eye or skin,0,1,em=1 if eye else 0); s.cap((.012,1.69,.1),(.06,1.692,.085),.012,.009,'head',skin,.012,1)
def robe(s,col,r=.3,y=.06,k=.04,rip=.02,bone='hips'):
    s.cap((0,1.05,0),(0,y+r*.2,0),.15,r,bone,col,k,rip=rip); return s
def cloak(s,col,w=.24,bot=.35):
    for i in range(5):
        x=(i-2)/2; s.cap((x*.13,1.44,-.1-.02*(1-abs(x))),(x*w,bot,-.2-.06*(1-x*x)),.045,.05,'cape',col,.05,rip=.008)
def hood(s,col):
    s.ell((0,1.67,-.035),(.125,.145,.125),'head',col,.03); s.cap((0,1.8,-.05),(0,1.74,-.17),.05,.02,'head',col,.05); s.cap((.1,1.56,.02),(.12,1.7,.05),.03,.02,'head',col,.03,1); s.ell((0,1.5,-.02),(.17,.07,.13),'chest',col,.04)
def beard(s,col,L=.22): 
    s.cap((0,1.57,.09),(0,1.57-L,.13),.055,.012,'head',col,.03,rip=.006); s.cap((.055,1.6,.06),(.02,1.52,.1),.025,.03,'head',col,.03,1)
def belt(s,c1,c2): s.box((0,1.04,0),(.165,.026,.13),'hips',c1,.01,r=.02); s.box((0,1.04,.13),(.03,.03,.012),'hips',c2)
def horns(s,col,L=.3,em=0): s.path([(.06,1.74,.02),(.16,1.82,.0),(.2,1.92,.04),(.17,1.84+L*.7,.1)],.03,.006,'head',col,.02,1,em)
def skullhead(s,col='cfc4a8',eye='ff5a1e'):
    s.ell((0,1.67,0),(.092,.11,.11),'head',col,.02); s.box((0,1.575,.05),(.05,.035,.05),'head',col,.03); s.ell((.038,1.665,.09),(.026,.026,.03),'head',eye,0,1,em=1)
def quadbody(s,col,dark,bulk=1.,neck=1,hoof='15110f',head=1,fur=0):
    b=bulk; s.ell((0,1.02,.25),(.2*b,.25*b,.3),'body',col,.08,fur=fur); s.ell((0,1.04,-.12),(.185*b,.21*b,.36),'body',col,.08,fur=fur); s.ell((0,1.05,-.42),(.19*b,.23*b,.22),'body',col,.08,fur=fur)
    if neck: s.cap((0,1.1,.42),(0,1.52,.7),.15*b,.09*b,'qneck',col,.07)
    for z,f,g in ((.38,'FL','F2L'),(-.42,'BL','B2L')):
        zz=z+(.02 if z>0 else -.08); s.cap((.14*b,.95,z),(.15,.5,zz),.1*b,.052*b,f,col,.06,1); s.cap((.15,.5,zz),(.15,.1,zz+(0 if z>0 else .06)),.048*b,.03*b,g,dark,.02,1); s.cap((.15,.07,zz+.02+(0 if z>0 else .06)),(.15,.03,zz+.05+(0 if z>0 else .06)),.045,.055,g,hoof,.01,1)
    if head: s.ell((0,1.6,.72),(.078,.1,.12),'qhead',col,.05); s.cap((0,1.57,.78),(0,1.44,1.0),.07,.052,'qhead',col,.04); s.cap((.05,1.68,.66),(.07,1.79,.64),.03,.006,'qhead',col,.02,1)
def horse(s,col='1b181c',dark='100e10'):
    quadbody(s,col,dark); s.ell((.062,1.62,.8),(.014,.018,.02),'qhead','ff3a1a',0,1,em=1)
    for i in range(7): t=i/6; s.cap((0,1.72-.5*t,.62-.3*t),(0.05*(i%2),1.58-.5*t,.5-.3*t),.035,.012,'qneck','2a0f10',.03)
    s.path([(0,1.14,-.6),(0,1.0,-.76),(0,.55,-.8)],.05,.03,'tail','2a0f10',.03)
# ---------- characters ----------
def nazarite(s):
    body(s,skin='a9764f',top='a9764f',leg='4b2f22',boot='3a2a20',bulk=1.22); H='2a1a12'
    s.ell((.06,1.2,.105),(.045,.035,.03),'spine','a9764f',.02,1); s.ell((.06,1.12,.105),(.045,.035,.03),'spine','a9764f',.02,1)
    s.ell((0,1.7,-.03),(.108,.105,.115),'head',H,.02)
    for i in range(6): x=(i-2.5)/2.5; s.path([(x*.08,1.72,-.07),(x*.12,1.5,-.16),(x*.15+.02*(i%2),1.22,-.2),(x*.1,1.0+.05*(i%3),-.2)],.045,.012,'hair',H,.03)
    beard(s,H,.2); s.cap((0,1.03,0),(0,.68,0),.17,.215,'hips','5a2f1f',.03,rip=.02); belt(s,'8e1f1a','c9a04a'); s.box((.03,.8,.2),(.05,.17,.012),'hips','8e1f1a',.01)
    s.cap((.31,1.1,.005),(.34,.99,.015),.064,.054,'foreL','d8cba6',0,1); s.path([(-.2,1.44,.1),(0,1.28,.17),(.16,1.12,.13)],.022,.022,'chest','3a2a20',.01)
    L='9a7340'; M_='5a3618'; s.ell((.2,1.46,-.01),(.15,.075,.15),'upArmL',L,.03,fur=.006); s.path([(.12,1.5,-.1),(.05,1.3,-.2),(.0,1.0,-.235),(.03,.75,-.25)],.075,.06,'cape',L,.06); s.ell((.24,1.5,.09),(.075,.06,.085),'upArmL',L,.03); s.ell((.245,1.48,.165),(.04,.032,.04),'upArmL',L,.02); s.ell((.247,1.487,.203),(.016,.011,.01),'upArmL','1a100c',0)
    for a in(-1,1): s.ell((.245+a*.032,1.525,.15),(.011,.009,.01),'upArmL','ffb040',0,em=.8); s.ell((.245+a*.06,1.555,.07),(.022,.026,.014),'upArmL',M_,.01)
    for i in range(7): a=i*.9; s.ell((.225+.085*s_(a),1.5+.055*c_(a),.045),(.035,.034,.03),'upArmL',M_,.02,fur=.006)
    for y in(.16,.24,.32): s.cap((.12,y,-.01),(.12,y+.03,-.008),.062+.02*(y-.1),.064+.02*(y-.1),'shinL','b8a27c',.004,1)
    for y in(1.02,1.07,1.12): s.cap((.33-.27*(y-1.02),y,.01),(.325-.27*(y-1.02),y+.02,.01),.062,.063,'foreL','3a2a20',0)
def shepherd(s):
    body(s,top='6a5538',leg='4a3c2a',boot='2c231a'); robe(s,'6f5a3c',.25,.2); cloak(s,'3d3424',.25,.3); hood(s,'4a3f2b'); s.ell((0,1.47,.0),(.2,.075,.155),'chest','d9d0ba',.03,fur=.012); s.ell((.2,1.44,0),(.09,.06,.09),'upArmL','d9d0ba',.02,1,fur=.012); beard(s,'6b5a45',.13); belt(s,'2c2118','b08a3c'); s.ell((.17,.95,.06),(.06,.075,.05),'hips','8a6a42',.01)
def judge(s):
    body(s,top='1d1b22',leg='1d1b22',boot='121014',bulk=1.12,hand='3b3b44'); robe(s,'1f1b24',.3,.05); cloak(s,'5a1116',.27,.15)
    s.box((0,.6,.265),(.075,.4,.015),'hips','c29a3d',.01,rot=(-13,0,0)); s.box((0,1.3,.14),(.05,.16,.02),'chest','c29a3d',.01)
    s.ell((.225,1.47,0),(.125,.07,.12),'upArmL','4c4c58',0,1,rot=(0,0,-20)); s.ell((.23,1.5,0),(.09,.05,.09),'upArmL','c29a3d',0,1,rot=(0,0,-20)); s.cap((.3,1.12,0),(.34,.99,.01),.064,.056,'foreL','4c4c58',0,1)
    s.ell((0,1.71,-.02),(.112,.1,.118),'head','d8d4ca',.02); 
    for i in range(4): s.ell((.115,1.68-.055*i,-.005),(.03,.032,.05),'head','d8d4ca',.01,1)
    s.box((0,1.775,.02),(.11,.014,.12),'head','c29a3d',.01); [s.box((x,1.81,.12-abs(x)*.5),(.012,.03,.01),'head','c29a3d',0) for x in(-.08,-.04,0,.04,.08)]
    s.path([(.17,1.46,.1),(.1,1.33,.165),(0,1.25,.18)],.014,.014,'chest','c29a3d',0,1); s.ell((0,1.22,.18),(.05,.05,.014),'chest','c29a3d',0); s.ell((0,1.22,.195),(.02,.02,.01),'chest','b0202a',0,em=.5)
    s.cap((.07,1.5,-.07),(.12,1.62,-.1),.05,.03,'chest','5a1116',.03,1); belt(s,'2a2a30','c29a3d'); s.box((-.17,.93,.08),(.035,.09,.02),'hips','5a2a1a',.005); s.box((-.17,.93,.1),(.028,.08,.012),'hips','d8cdb0',.003)
def prophet(s):
    body(s,skin='8d6446',top='8a7f6c',leg='6b6252',boot='4a4236',eye='ffb13d'); robe(s,'8f846f',.27,.12,rip=.03); s.cap((.31,1.12,0),(.35,.98,.01),.055,.1,'foreL','8f846f',.02,1,rip=.01); cloak(s,'5c5344',.2,.45); beard(s,'d6d2c8',.38)
    s.ell((0,1.72,-.03),(.104,.09,.112),'head','d6d2c8',.02); s.path([(.03,1.7,-.1),(.09,1.45,-.15),(.1,1.25,-.15)],.05,.015,'hair','d6d2c8',.03,1); belt(s,'6d2418','c29a3d'); s.box((0,1.3,.125),(.03,.22,.015),'chest','6d2418',.01)
    for i in range(12):
        a=i*np.pi/6; s.cap((.19*s_(a),1.68+.19*c_(a),-.13),(.225*s_(a),1.68+.225*c_(a),-.13),.01,.004,'head','ffb13d',0,em=1)
def exorcist(s):
    body(s,skin='c7a98f',top='17171b',leg='17171b',boot='0d0d10',hand='2a2024'); s.cap((0,1.05,-.01),(0,.35,-.03),.155,.235,'hips','1a1a20',.03,rip=.018); cloak(s,'141419',.22,.3); s.box((0,1.5,.055),(.03,.022,.03),'chest','e8e4da',0)
    s.cap((0,1.785,0),(0,1.775,0),.18,.19,'head','131316',0) if 0 else s.ell((0,1.755,0),(.235,.018,.235),'head','131316',.01); s.ell((0,1.82,-.01),(.105,.09,.11),'head','131316',.02); s.ell((0,1.775,-.01),(.11,.018,.115),'head','7c1616',0)
    s.box((0,1.25,.145),(.012,.07,.01),'chest','d9b04c',em=.4); s.box((0,1.275,.145),(.04,.012,.01),'chest','d9b04c',em=.4); s.path([(.1,1.48,.09),(.03,1.32,.14)],.008,.008,'chest','d9b04c',0,1); s.box((.2,1.0,.03),(.03,.08,.06),'hips','5a2a1a'); belt(s,'33241c','9c9ca4'); [(s.box((a*.075,1.2,.142),(.03,.26,.012),'chest','4a2458',.004,rot=(4,0,0)),s.box((a*.085,.82,.2),(.034,.16,.012),'hips','4a2458',.004,rot=(-13,0,0)),s.box((a*.088,.75,.228),(.012,.035,.008),'hips','d9b04c',0,rot=(-13,0,0)),s.box((a*.088,.76,.226),(.026,.011,.008),'hips','d9b04c',0,rot=(-13,0,0))) for a in(-1,1)]; s.cap((.12,1.53,.03),(.17,1.5,-.03),.035,.03,'chest','1a1a20',.03,1)
def watchman(s):
    body(s,top='3b4654',leg='2b2f36',boot='1f1b18',arm='2b3440'); s.ell((0,1.3,.02),(.195,.17,.135),'chest','4e3b2a',.02); s.cap((0,1.03,0),(0,.72,0),.165,.21,'hips','33445c',.02,rip=.02); cloak(s,'27405f',.25,.25); hood(s,'2c4769'); belt(s,'4e3b2a','c9a04a')
    s.cap((.1,1.55,-.2),(-.08,1.0,-.22),.055,.045,'chest','5b3d26',.01)
    for i in range(4): s.cap((.1+.025*(i-1.5),1.56,-.2),(.14+.025*(i-1.5),1.74,-.2),.008,.014,'chest','d8d4ca',0)
    s.path([(.19,1.06,.05),(.24,.98,.1),(.24,.9,.17),(.21,.86,.25)],.018,.05,'hips','d8c48a',.02); s.cap((.31,1.12,.005),(.34,.99,.015),.058,.05,'foreL','6b4a30',0,1); s.ell((.23,1.46,0),(.1,.07,.11),'upArmL','4e3b2a',0,1,rot=(0,0,-22)); s.cap((-.19,1.02,.07),(-.2,.98,.08),.008,.008,'hips','c9a04a',0); s.box((-.205,.92,.085),(.028,.045,.028),'hips','ffb84a',.006,em=1); s.box((-.205,.975,.085),(.036,.01,.036),'hips','2a2a30',.003); s.box((-.205,.868,.085),(.036,.01,.036),'hips','2a2a30',.003); s.box((.0,1.3,.155),(.03,.12,.01),'chest','3a2a20',.004,rot=(0,0,35))
def horseman(s):
    horse(s,'201b22'); r=RIDE; t=S(); body(t,skin='14090a',top='46464f',leg='46464f',boot='2a2a30',legs=0,head=0,hand='2a2a30',bulk=1.08)
    t.ell((0,1.65,0),(.105,.13,.12),'head','5a5a66',.02); t.box((0,1.64,.1),(.065,.012,.03),'head','ff3018',em=1); t.box((0,1.58,.11),(.012,.06,.02),'head','2a2a30',.01)
    t.path([(0,1.77,.06),(0,1.86,-.02),(0,1.8,-.16),(0,1.6,-.24)],.03,.05,'hair','a3181a',.03); t.ell((.22,1.47,0),(.115,.075,.115),'upArmL','5a5a66',0,1,rot=(0,0,-22)); cloak(t,'5e1014',.3,.7); t.box((0,1.3,.13),(.1,.1,.03),'chest','5a5a66',.02)
    s.m+=t.m
    for f,b,c,k,e in t.p: b2='body' if b in('hips',) else b; s.p.append((lambda P,f=f:f(P-np.array([0,r,0])),b2,c,k,e))
    s.cap((.12,1.33,0),(.27,.98,.16),.1,.075,'body','46464f',.03,1); s.cap((.27,.97,.16),(.27,.6,.06),.07,.05,'body','2a2a30',.02,1); s.ell((.27,.55,.12),(.05,.045,.11),'body','2a2a30',.02,1)
    s.ell((0,1.05,-.1),(.215,.25,.3),'body','5e1014',.01); s.box((0,1.62,.86),(.04,.08,.07),'qhead','5a5a66',.02,rot=(35,0,0)); s.ell((0,1.05,.4),(.225,.2,.22),'body','5a5a66',.02)
def villager(s,a='5d5140',b='3f3a33',skin=SK,dress=0,hat=0,hair='3a281c'):
    body(s,skin=skin,top=a,leg=b,boot='2a211a'); s.ell((0,1.71,-.025),(.1,.095,.112),'head',hair,.02); s.cap((0,1.05,0),(0,.3 if dress else .8,0),.155,.25 if dress else .19,'hips',a if not dress else b,.03,rip=.015); belt(s,'2a211a','7d7768'); s.box((0,.88,.17),(.09,.15,.015),'hips','9b907a',.01)
    if dress: s.path([(0,1.7,-.1),(.02,1.5,-.15),(.03,1.3,-.15)],.06,.025,'hair',hair,.03); s.ell((0,1.47,0),(.18,.05,.13),'chest','8a7e68',.02)
    if hat: s.ell((0,1.76,0),(.19,.016,.19),'head','6d5a38',.01); s.ell((0,1.79,0),(.1,.06,.1),'head','6d5a38',.02)
def thrall(s):
    body(s,skin='b9b4bc',top='2b2a33',leg='2b2a33',boot='1b1a20',bulk=1.15,eye='ff2020',hand='1b1a20'); s.ell((0,1.32,.03),(.2,.17,.15),'chest','3a3844',.01); s.ell((.23,1.48,0),(.13,.08,.12),'upArmL','4a4656',0,1,rot=(0,0,-25)); s.path([(.25,1.52,0),(.33,1.62,0)],.03,.004,'upArmL','4a4656',0,1)
    cloak(s,'6e0f18',.3,.1); s.cap((0,1.03,0),(0,.65,0),.165,.22,'hips','4a0d14',.02,rip=.02); s.ell((0,1.73,-.02),(.11,.09,.12),'head','3a3844',.01); s.path([(.09,1.75,0),(.17,1.86,-.05)],.025,.004,'head','4a4656',.01,1); s.cap((.13,1.5,-.04),(.16,1.66,-.08),.03,.015,'chest','6e0f18',.03,1); s.cap((.1,.75,.03),(.12,.55,.04),.1,.075,'thighL','4a4656',0,1); s.cap((.12,.48,.02),(.12,.15,0),.075,.058,'shinL','4a4656',0,1)
def werewolf(s):
    F='3a322e'; D='26201e'; body(s,skin=F,top=F,leg=F,boot=D,bulk=1.32,head=0,hand=D); s.ell((0,1.4,-.03),(.25,.19,.19),'chest',D,.08,fur=.018); s.ell((0,1.5,.04),(.17,.12,.15),'chest',D,.05,fur=.018); s.ell((0,1.65,.08),(.1,.1,.12),'head',F,.05,fur=.008); s.cap((0,1.62,.15),(0,1.57,.31),.062,.042,'head',F,.03); s.cap((0,1.55,.14),(0,1.49,.27),.04,.028,'head',D,.015)
    s.cap((.06,1.72,.03),(.1,1.88,-.02),.036,.005,'head',D,.02,1); s.ell((.045,1.68,.17),(.016,.013,.014),'head','ffc21f',0,1,em=1); s.ell((0,1.58,.35),(.018,.015,.015),'head','0c0a09',.01)
    for i in range(3): s.cap((.02*i+.008,1.585-.004*i,.3-.04*i),(.02*i+.008,1.545,.3-.04*i),.007,.002,'head','e8e0cc',0,1); s.cap((.345+.02*(i-1),.86,.04+.02*i),(.35+.025*(i-1),.76,.08+.02*i),.013,.003,'handL','d8cba6',.005,1)
    s.ell((.27,1.14,0),(.075,.16,.075),'foreL',D,.04,1,fur=.015); s.path([(0,1.0,-.12),(0,.85,-.32),(0,.6,-.42)],.05,.05,'hips',D,.05)
def witch(s):
    body(s,skin='8f9a86',top='2a2130',leg='2a2130',legs=0,eye='7dff6a',hand='6f7a66'); robe(s,'2e2436',.3,.0,rip=.045); cloak(s,'1d1722',.27,.1); s.ell((0,1.76,0),(.26,.018,.25),'head','1a141f',.02); s.path([(0,1.78,0),(0,1.95,-.03),(.05,2.08,-.1),(.13,2.12,-.13)],.11,.01,'head','1a141f',.03); s.cap((0,1.65,.11),(0,1.6,.19),.02,.008,'head','8f9a86',.02)
    for i in range(6): x=(i-2.5)/2.5; s.path([(x*.09,1.7,-.05),(x*.14,1.42,-.05-.05*(1-abs(x))),(x*.17,1.15+.06*(i%2),-.06)],.028,.008,'hair','5f6a58',.02)
    s.cap((.31,1.12,0),(.35,.95,.01),.05,.12,'foreL','2e2436',.02,1,rip=.015)
    for i in range(3): s.cap((.35+.015*(i-1),.87,.03+.02*i),(.36+.02*(i-1),.76,.06+.03*i),.01,.003,'handL','6f7a66',.01,1)
    s.path([(.1,1.3,.13),(.0,1.18,.15),(-.1,1.3,.13)],.018,.018,'chest','cfc4a8',0)
def golem(s):
    B='c4b795'; D='8a7d60'; body(s,skin=B,top=D,leg=D,boot=B,arm=B,bulk=1.35,head=0,hand=B); skullhead(s,B,'59c8ff')
    for i in range(5): y=1.16+.07*i; s.path([(.0,y,.17),(.13,y+.01,.14),(.2,y+.02,.02),(.13,y+.04,-.13)],.022,.02,'chest' if i>1 else 'spine',B,.008,1)
    s.ell((.27,1.5,0),(.14,.13,.13),'upArmL',B,.02,1); s.path([(.28,1.58,0),(.36,1.76,-.03)],.045,.006,'upArmL',D,.02,1); s.cap((.3,1.13,0),(.36,.9,.02),.11,.13,'foreL',B,.03,1); s.ell((0,1.28,.08),(.06,.08,.06),'chest','59c8ff',0,em=1); s.path([(.03,1.76,-.03),(.02,1.9,-.08)],.03,.005,'head',D,.01,1)
    for i in range(5): s.cap((0,1.05+.11*i,-.16),(0,1.1+.11*i,-.3),.035,.005,'spine' if i<2 else 'chest',B,.02)
def demon(s):
    F='6b1512'; D='2a0a0a'; body(s,skin=F,top=F,leg=D,boot=D,bulk=1.22,eye='ffd23d',hand=D); horns(s,'1a1210',.35); s.ell((0,1.28,.12),(.02,.1,.03),'chest','ff7a1e',.0,em=1); s.path([(.03,1.36,.14),(.1,1.42,.11)],.01,.006,'chest','ff7a1e',0,1,em=1)
    for a,b in (((.42,1.9,-.3),(.75,1.45,-.4)),((.42,1.9,-.3),(.6,1.1,-.38)),((.42,1.9,-.3),(.36,.95,-.33))): s.path([(.08,1.42,-.12),a,b],.035,.012,'cape',D,.01,1)
    for u in range(4): s.path([(.14+.09*u,1.5+.09*u,-.2-.02*u),(.24+.12*u,1.15+.08*u,-.33)],.026,.02,'cape','4a0f0e',.06,1)
    s.path([(0,1.0,-.12),(0,.7,-.35),(.08,.4,-.5),(.1,.45,-.68)],.05,.012,'hips',F,.03); s.cap((0,1.0,0),(0,.72,0),.165,.2,'hips',D,.02,rip=.03)
def pale(s):
    body(s,skin='d8d4dc',top='22202a',leg='22202a',legs=0,eye='ff1a2a',hand='d8d4dc'); robe(s,'25222e',.3,.0,rip=.035); cloak(s,'16141c',.42,.02); s.ell((0,1.5,-.02),(.22,.09,.16),'chest','cfcad6',.03,fur=.016); s.cap((.14,1.5,-.06),(.24,1.76,-.13),.04,.012,'chest','7a0f1a',.05,1); s.cap((0,1.5,-.14),(0,1.74,-.2),.12,.09,'chest','7a0f1a',.05)
    for i in range(5): x=(i-2)/2; s.path([(x*.07,1.75,-.04),(x*.12,1.5,-.12),(x*.13,1.2,-.17)],.045,.012,'hair','e6e2ea',.03)
    s.path([(.05,1.76,.0),(.14,1.92,-.03),(.13,2.1,.02),(.2,2.26,.0)],.02,.005,'head','cfc4a8',.01,1); s.path([(.14,1.92,-.03),(.26,2.02,.02),(.3,2.14,.03)],.014,.004,'head','cfc4a8',.01,1); s.box((0,1.25,.14),(.018,.2,.012),'chest','a3142a',em=.3); s.cap((.31,1.12,0),(.35,.98,.01),.05,.095,'foreL','25222e',.02,1); s.box((0,.55,.27),(.06,.45,.015),'hips','7a0f1a',.01,rot=(-12,0,0))
    for i in range(3): s.cap((.35+.015*(i-1),.87,.03+.02*i),(.36+.02*(i-1),.77,.06+.02*i),.01,.003,'handL','d8d4dc',.01,1)
def mire(s):
    G='4d5b46'; body(s,skin='7d8f7a',top=G,leg=G,legs=0,eye='b8ff5a',hand='7d8f7a',bulk=1.2); s.cap((0,1.05,0),(0,.1,0),.19,.46,'hips','333f30',.06,rip=.06,n=7)
    for i in range(9): a=i*.7; s.path([(.3*s_(a),.35,.3*c_(a)),(.5*s_(a+.2),.12,.5*c_(a+.2)),(.75*s_(a+.5),.06,.75*c_(a+.5))],.07,.015,'root','2c3829',.06)
    for i in range(9): x=(i-4)/4; s.path([(x*.09,1.74,.0-.06*(1-abs(x))),(x*.18,1.45,-.02-.1*(1-abs(x))),(x*.24,1.05,-.05-.1*(1-abs(x))),(x*.26,.7+.1*(i%3),-.08)],.045,.012,'hair','1e2a1e',.03)
    s.ell((.2,1.46,0),(.12,.07,.12),'upArmL','5f7a3e',.03,1,fur=.02); s.ell((0,1.42,.1),(.12,.06,.08),'chest','5f7a3e',.03,fur=.015)
    for i in range(3): s.ell((.07*(i-1),1.18-.02*(i%2),.17),(.03,.035,.03),'spine','b8ff5a',.01,em=.8)
    s.path([(.07,1.75,0),(.18,1.9,-.02),(.16,2.05,.03)],.025,.005,'head','4a3d2c',.02,1); s.cap((.31,1.12,0),(.36,.92,.02),.055,.13,'foreL','333f30',.02,1,rip=.02)
def stag(s):
    C='241a18'; quadbody(s,C,'140f0e',1.18,hoof='ff6a1a',fur=.012); s.ell((0,1.18,.44),(.21,.24,.22),'qneck','3a2620',.06,fur=.022); E='ff6a1a'
    for i in range(5): s.path([(.17+.02*(i%2),1.2-.02*i,.3-.17*i),(.225,1.05,.26-.17*i),(.2,.9,.22-.17*i)],.014,.006,'body',E,.0,1,em=1)
    s.ell((.066,1.62,.8),(.018,.02,.024),'qhead','ffe07a',0,1,em=1); s.path([(.05,1.7,.68),(.2,1.95,.6),(.36,2.2,.62),(.34,2.5,.72)],.035,.01,'qhead','1a1210',.015,1)
    for a,b in (((.2,1.95,.6),(.2,2.2,.76)),((.28,2.07,.61),(.5,2.2,.56)),((.36,2.2,.62),(.54,2.42,.64)),((.35,2.35,.66),(.2,2.52,.7))): s.path([a,b],.02,.006,'qhead','1a1210',.01,1); s.ell(b,(.022,.035,.022),'qhead',E,.01,1,em=1)
    for i in range(6): t=i/5; s.cap((0,1.72-.55*t,.6-.4*t),(.0,1.84-.5*t,.42-.42*t),.05,.008,'qneck',E,.02,em=.9)
    s.path([(0,1.15,-.6),(0,1.2,-.78),(0,1.05,-.95)],.05,.02,'tail',E,.03,em=.8); s.cap((0,1.45,.97),(0,1.4,1.03),.03,.025,'qhead','140f0e',.02)
def wolfq(s,c='4a4a50',d='2c2c32',eye='ffd23d'):
    quadbody(s,c,d,.95,neck=0,hoof=d,head=0,fur=.015); s.cap((0,1.1,.42),(0,1.28,.68),.16,.11,'qneck',d,.07); s.ell((0,1.32,.76),(.1,.1,.13),'qhead',c,.04); s.cap((0,1.29,.86),(0,1.24,1.05),.058,.038,'qhead',c,.03); s.cap((.06,1.38,.72),(.09,1.54,.68),.036,.006,'qhead',d,.02,1); s.ell((.055,1.35,.86),(.018,.016,.016),'qhead',eye,0,1,em=1); s.path([(0,1.12,-.58),(0,1.0,-.85),(0,.8,-1.05)],.05,.07,'tail',d,.04)
def dog(s): wolfq(s,'9fc4e8','6f98c8','ffffff')
def sheep(s):
    quadbody(s,'8fa8c0','6f88a8',.8,neck=0,head=0); s.ell((0,1.05,-.05),(.3,.29,.5),'body','dbe9f7',.05,fur=.03); s.ell((0,1.3,.6),(.09,.11,.14),'qhead','8fa8c0',.03); s.ell((0,1.38,.52),(.12,.09,.1),'qhead','dbe9f7',.03,fur=.02); s.cap((.08,1.35,.55),(.18,1.3,.54),.03,.012,'qhead','8fa8c0',.02,1); s.ell((.06,1.33,.7),(.014,.014,.014),'qhead','ffffff',0,1,em=1)
def greywolf(s): wolfq(s,'6a6c74','3a3b42','ffd23d'); s.ell((0,1.12,.3),(.2,.2,.18),'body','8a8c94',.05,fur=.03)
def cinderhound(s):
    wolfq(s,'3a2824','1c1412','ff7a22'); [s.ell((0,1.26-.03*abs(i),.25-.17*i),(.02,.035,.05),'body','ff7a22',0,em=.9) for i in range(5)]; s.cap((.12,1.05,.3),(.14,.9,.34),.012,.006,'body','ff5a12',0,1,em=.9)
def elk(s):
    quadbody(s,'6e5038','3a281c',.98,fur=.008); s.ell((0,1.2,.5),(.17,.24,.16),'qneck','4a3424',.05,fur=.03); A='cdbb98'
    s.path([(.05,1.7,.68),(.2,1.88,.6),(.34,2.1,.56),(.36,2.36,.62)],.026,.008,'qhead',A,.01,1); s.path([(.2,1.88,.6),(.22,2.05,.74),(.2,2.18,.82)],.018,.005,'qhead',A,.01,1); s.path([(.32,2.06,.57),(.45,2.2,.6),(.48,2.32,.66)],.016,.005,'qhead',A,.01,1); s.path([(.12,1.79,.64),(.12,1.86,.8),(.1,1.96,.88)],.015,.005,'qhead',A,.01,1)
    s.ell((.06,1.62,.79),(.014,.014,.012),'qhead','1a1008',0,1); s.ell((0,1.1,-.62),(.05,.09,.06),'body','d8d0c0',.02)
def bear(s):
    quadbody(s,'4a3628','2c2018',1.42,neck=0,head=0,hoof='1c140e',fur=.022); s.ell((0,1.28,.22),(.24,.2,.26),'body','56402f',.08,fur=.025); s.cap((0,1.15,.42),(0,1.24,.72),.23,.16,'qneck','4a3628',.08); s.ell((0,1.3,.8),(.15,.145,.15),'qhead','4a3628',.05,fur=.012); s.cap((0,1.25,.9),(0,1.21,1.06),.075,.055,'qhead','7a5c42',.03); s.ell((0,1.235,1.11),(.028,.022,.016),'qhead','120c08',0); s.ell((.11,1.43,.76),(.045,.05,.03),'qhead','3a2a1e',.02,1); s.ell((.062,1.33,.92),(.014,.014,.012),'qhead','ffb84a',0,1,em=.7); s.ell((0,1.1,-.64),(.05,.05,.05),'tail','3a2a1e',.03)
def boar(s):
    quadbody(s,'4a3c34','2a211c',1.12,neck=0,head=0,hoof='120e0c',fur=.02); s.ell((0,1.24,.2),(.1,.16,.34),'body','2c221e',.05,fur=.04); s.cap((0,1.08,.4),(0,1.08,.72),.2,.14,'qneck','4a3c34',.07); s.cap((0,1.08,.7),(0,.98,1.04),.13,.065,'qhead','42352e',.04); s.ell((0,.97,1.08),(.056,.05,.02),'qhead','8a6458',.01); s.path([(.05,.96,.98),(.11,1.0,1.03),(.11,1.12,1.02)],.02,.005,'qhead','e8dcc0',.004,1); s.cap((.08,1.18,.68),(.13,1.32,.62),.04,.01,'qhead','2c221e',.02,1); s.ell((.085,1.12,.83),(.014,.014,.012),'qhead','ff5a3a',0,1,em=.8); s.path([(0,1.12,-.62),(0,1.05,-.72),(0,.9,-.72)],.02,.012,'tail','2a211c',.02)
def lion(s):
    quadbody(s,'b08548','8a6434',1.06,neck=0,head=0,hoof='6a4a26'); s.cap((0,1.12,.4),(0,1.32,.68),.17,.14,'qneck','a87c42',.07); s.ell((0,1.32,.58),(.25,.29,.2),'qneck','5a3418',.05,fur=.045); s.ell((0,1.4,.79),(.125,.13,.12),'qhead','b88c4e',.03); s.cap((0,1.35,.86),(0,1.31,1.0),.072,.058,'qhead','d2ac72',.03); s.ell((0,1.345,1.05),(.03,.02,.014),'qhead','3a1c12',0); s.ell((.1,1.53,.72),(.038,.04,.024),'qhead','a87c42',.015,1); s.ell((.055,1.43,.9),(.016,.013,.012),'qhead','ffd23d',0,1,em=.8); s.path([(0,1.1,-.6),(0,.9,-.86),(0,.72,-1.0)],.03,.02,'tail','a87c42',.03); s.ell((0,.68,-1.04),(.05,.06,.05),'tail','5a3418',.02,fur=.02)
def deer(s): quadbody(s,'7a5a3c','4a3626',.85); s.path([(.05,1.7,.68),(.14,1.9,.62),(.2,2.05,.68)],.018,.005,'qhead','b8a888',.01,1); s.ell((0,1.1,-.62),(.05,.08,.05),'body','d8d0c0',.02)
# fodder: posed low-poly, limbs encoded in UVs for the crowd vertex shader
def shambler(s): # a parishioner, opened
    K='76856a'; body(s,skin=K,top='4c4238',leg='332e2a',boot='5d6a54',eye='d8e890',bulk=.98,arm='4c4238',hand='5d6a54'); s.cap((0,1.06,0),(.02,.62,0),.155,.225,'hips','4c4238',.02,rip=.045,n=7); s.cap((.295,1.16,0),(.345,.97,.015),.042,.034,'foreL',K,.01,1); s.ell((0,1.72,-.04),(.1,.075,.11),'head','241c18',.02)
    s.path([(-.07,1.72,-.06),(-.11,1.55,-.07),(-.1,1.42,-.05)],.035,.012,'head','241c18',.02); s.ell((0,1.575,.105),(.036,.045,.03),'head','2a0c0e',.004); s.ell((.07,1.26,.115),(.075,.1,.05),'chest','4a1216',.004)
    for i in range(3): s.cap((.02,1.32-.055*i,.15),(.13,1.3-.055*i,.115),.012,.012,'chest','c8bc98',0)
def ghoul(s): # long arms, a spine like a saw
    K='6e6672'; D='4a4450'; body(s,skin=K,top=K,leg=D,boot=D,eye='ff3a2a',bulk=.86,hand=D); s.ell((0,1.36,-.09),(.16,.12,.1),'chest',D,.05); s.cap((0,1.03,0),(0,.74,.02),.135,.17,'hips','3a2a26',.01,rip=.045,n=6)
    s.ell((0,1.6,.11),(.055,.05,.05),'head','2a080c',.004); s.cap((-.035,1.625,.15),(-.035,1.59,.155),.01,.003,'head','d8cba6',0,1); s.cap((.09,1.7,-.01),(.17,1.78,-.06),.028,.006,'head',K,.02,1)
    for i in range(4): s.cap((0,1.5-.12*i,-.13-.03*(i in(1,2))),(0,1.56-.12*i,-.24-.03*(i in(1,2))),.032,.006,'chest','a89a84',.01)
    for i in range(3): s.cap((.35+.025*(i-1),.87,.03),(.37+.045*(i-1),.64,.11),.018,.004,'handL','b8aa88',.01,1); s.cap((.05,1.3-.06*i,.115),(.13,1.27-.06*i,.08),.012,.01,'chest','8a808c',.01,1)
def imp(s):
    K='5a3c34'; D='2a1a18'; body(s,skin=K,top=K,leg='3a2622',boot=D,eye='ffb02e',bulk=.95,hand=D); horns(s,D,.24); s.ell((0,1.27,.09),(.05,.09,.05),'chest','ff6a1a',.0,em=1); s.ell((.07,1.17,.085),(.018,.05,.03),'spine','ff5a14',0,1,em=1); s.ell((0,1.6,.1),(.045,.02,.03),'head','ff7a22',0,em=1)
    s.path([(.05,1.42,-.1),(.34,1.8,-.22),(.62,1.6,-.28)],.03,.014,'cape',D,.02,1)
    for t in(0,1,2): s.path([(.34+.09*t,1.78-.05*t,-.22),(.3+.12*t,1.45-.05*t,-.25),(.24+.13*t,1.1+.05*t,-.22)],.034,.008,'cape','6a241c',.05,1)
    s.path([(0,1.,-.1),(0,.7,-.3),(.06,.5,-.5),(.02,.62,-.66)],.035,.012,'hips',D,.03); s.cap((.02,.62,-.66),(.02,.72,-.72),.035,.004,'hips','ff6a1a',.0,em=.7)
    for i in range(3): s.cap((.35+.025*(i-1),.87,.03),(.37+.035*(i-1),.74,.09),.015,.003,'handL','ffb070',0,1)
def husk(s):
    body(s,skin='3a3630',top='2e2a26',leg='242220',eye='ffd27a',bulk=.95); hood(s,'2a2622'); s.box((0,1.2,.14),(.06,.09,.05),'spine','ffb040',em=1); s.cap((0,1.04,0),(0,.5,0),.15,.22,'hips','2e2a26',.02,rip=.03)
def rogue(s):
    body(s,top='54382c',leg='2e2a2c',boot='1a1614',bulk=1.02,arm='3a322e',hand='2a211a'); hood(s,'5a2422'); s.box((0,1.595,.095),(.075,.045,.035),'head','2a1414',.02); s.cap((0,1.04,0),(0,.74,0),.16,.2,'hips','54382c',.02,rip=.03); s.path([(.05,1.46,-.12),(.08,1.1,-.2),(.12,.62,-.26)],.1,.07,'chest','4a1c1c',.06,1)
    s.path([(-.16,1.45,.1),(.02,1.28,.14),(.15,1.1,.12)],.024,.024,'chest','241a14',.004); s.ell((.21,1.47,0),(.1,.055,.1),'upArmL','4a4a54',0,1); s.box((-.36,.93,.36),(.012,.045,.3),'handR','a8aebc',.0); s.box((-.36,.92,.08),(.03,.06,.02),'handR','3a2a1c',0); s.box((.13,1.0,.12),(.04,.05,.03),'hips','3a2a1c',.01)
def bats(s):
    for x,y,z in ((0,1.5,0),(.55,1.9,-.3),(-.5,1.2,-.25)):
        s.ell((x,y,z),(.07,.08,.12),'chest','2a2028',.02); s.ell((x,y+.05,z+.11),(.05,.05,.05),'chest','2a2028',.02); s.ell((x,y+.065,z+.155),(.028,.012,.012),'chest','ff2a2a',0,em=1)
        for d,b in((1,'upArmL'),(-1,'upArmR')):
            s.path([(x+d*.05,y+.02,z),(x+d*.22,y+.07,z),(x+d*.42,y,z-.04)],.022,.01,b,'4a2a36',.02); s.path([(x+d*.05,y,z-.07),(x+d*.2,y+.02,z-.13),(x+d*.34,y-.02,z-.12)],.03,.012,b,'4a2a36',.05)
def crawler(s):
    G='4f5a38'; s.ell((0,.38,0),(.3,.2,.42),'chest',G,.05,fur=.02); s.ell((0,.4,.42),(.17,.13,.16),'head',G,.05); s.box((0,.33,.55),(.1,.02,.05),'head','1a1410',.01); s.ell((.08,.49,.5),(.035,.035,.03),'head','c8ff5a',0,1,em=1)
    for z,b in ((.25,'thighL'),(-.05,'upArmL'),(-.32,'thighL')): s.path([(.22,.4,z),(.5,.58,z+.02),(.62,.03,z+.05)],.05,.02,b,'323a24',.03,1)
    for i in range(4): s.ell((.1*(i%2*2-1),.56,-.25+.14*i),(.06,.05,.06),'chest','6f8a3a',.02)
def wolf(s): mane(s,'4a4a50','2c2c32'); wolfq(s)
def mane(s,c,d): # hackles up, tail low
    for i in range(5): s.cap((0,1.2-.012*i,.32-.16*i),(0,1.36-.03*i,.2-.17*i),.07-.006*i,.01,'body',d,.04)
    s.ell((0,1.1,.36),(.17,.2,.17),'body',c,.06,fur=.02)
def hound(s): mane(s,'3a1f18','ff7a22' if 0 else '1c1210'); wolfq(s,'3a1f18','1c1210','ff8a1e'); [s.path([(.15,1.15-.02*i,.3-.2*i),(.2,1.0,.25-.2*i)],.02,.008,'body','ff6a1a',0,1,em=1) for i in range(4)]
def wickling(s): # a walking candle, half melted, with a fuse
    W='8a744a'; D='5e4c2e'; body(s,skin=W,top=W,leg=D,boot=D,bulk=.9,head=0); s.cap((0,1.05,0),(0,.16,0),.15,.25,'hips',W,.04,rip=.05,n=8); s.cap((0,1.46,0),(0,1.8,0),.15,.1,'head',W,.05); s.ell((0,1.79,0),(.115,.03,.115),'head','a88f58',.01)
    for a,L in((.4,.34),(1.5,.2),(2.5,.42),(3.7,.26),(5.2,.38)): s.path([(.1*s_(a),1.79,.1*c_(a)),(.14*s_(a),1.6,.14*c_(a)),(.15*s_(a),1.6-L,.15*c_(a))],.03,.022,'chest','a08850',.02)
    s.cap((0,1.8,0),(.01,1.88,0),.015,.012,'head','2a1a12',0); s.ell((.01,1.97,0),(.045,.11,.045),'head','ff9a2a',0,em=1); s.ell((.045,1.67,.105),(.028,.038,.025),'head','2a1208',0,1); s.ell((0,1.55,.13),(.036,.055,.025),'head','2a1208',0); s.ell((0,1.26,.115),(.05,.07,.045),'chest','ff6a1a',0,em=1)
def hanged(s): # big, slow, still wearing the rope
    R='8a6f42'; body(s,skin='6a6458',top='3a3630',leg='2c2926',boot='4a4640',bulk=1.4,arm='3a3630',hand='6a6458'); s.ell((.03,1.64,.03),(.125,.15,.135),'head','8a7c60',.02); s.cap((.03,1.53,.02),(.03,1.5,.02),.135,.15,'head',R,.01); s.path([(.1,1.52,-.08),(.17,1.68,-.16),(.14,1.95,-.12),(.2,2.12,-.06)],.028,.026,'head',R,.01)
    s.path([(.08,1.52,-.1),(.13,1.3,-.24),(.1,.9,-.26)],.026,.026,'chest',R,.01); s.cap((0,1.05,0),(0,.62,0),.2,.27,'hips','3a3630',.03,rip=.05,n=7); s.box((.075,1.66,.155),(.012,.032,.012),'head','14100c',rot=(0,0,45)); s.box((.075,1.66,.155),(.012,.032,.012),'head','14100c',rot=(0,0,-45)); s.box((-.02,1.66,.16),(.035,.012,.012),'head','14100c'); s.box((.03,1.58,.165),(.06,.008,.01),'head','14100c')
    for i in range(3): s.cap((-.16,1.3-.1*i,.175),(.16,1.36-.1*i,.175),.018,.018,'chest',R,0)
    s.cap((.33,1.02,.012),(.335,.99,.013),.068,.066,'foreL',R,0,1)
def drowned(s):
    K='5a7a76'; W='5a7034'; H='16241f'; body(s,skin=K,top='2f4442',leg='26383a',boot='4a6660',eye='bff6ff',bulk=1.05,arm='2f4442',hand=K); s.cap((0,1.05,0),(0,.42,0),.165,.26,'hips','2f4442',.03,rip=.05,n=7); s.cap((.31,1.1,.005),(.36,.86,.02),.055,.085,'foreL','263a38',.02,1,rip=.02); s.ell((0,1.73,-.02),(.1,.075,.11),'head',H,.02)
    for x in(-.09,.09): s.path([(x*.6,1.74,.03),(x*1.25,1.55,.05),(x*1.5,1.2,.09)],.04,.014,'head',H,.03)
    s.path([(0,1.75,-.08),(.02,1.4,-.17),(.04,1.0,-.2)],.08,.03,'chest',H,.04); s.ell((0,1.575,.1),(.028,.04,.02),'head','0a1414',.002)
    s.path([(-.2,1.5,.06),(-.05,1.36,.16),(.1,1.2,.15),(.14,.9,.2)],.04,.02,'chest',W,.02); s.path([(.2,1.5,.02),(.22,1.3,.1),(.2,1.1,.12)],.035,.014,'chest',W,.02)
def leech(s):
    G='4a2430'; s.path([(0,.16,-.75),(0,.24,-.35),(0,.3,.1),(0,.36,.5)],.07,.17,'chest',G,.05); s.ell((0,.38,.62),(.15,.15,.06),'head','8a3a4a',.02); s.ell((0,.38,.67),(.08,.08,.04),'head','1a0a0e',.01)
    for i in range(6): a=i*np.pi/3; s.cap((.1*s_(a),.38+.1*c_(a),.67),(.07*s_(a),.38+.07*c_(a),.73),.014,.003,'head','e8dcc0',0)
    for z,b in((.2,'thighL'),(-.1,'upArmL'),(-.4,'thighL')): s.path([(.1,.22,z),(.24,.18,z),(.32,.03,z)],.035,.012,b,G,.02,1)
def warden(s): # carries a piece of the gate
    body(s,skin='8a8478',top='34343c',leg='2a2a30',boot='1c1a1c',bulk=1.3,hand='1c1a1c',eye='ffb040'); s.ell((0,1.66,.01),(.12,.15,.135),'head','4a4a54',.01); s.box((0,1.67,.13),(.075,.012,.02),'head','ffb040',em=1); [s.box((x,1.6,.135),(.008,.05,.012),'head','2a2a30') for x in(-.04,0,.04)]
    s.ell((.27,1.5,0),(.14,.09,.14),'upArmL','4a4a54',0,1,rot=(0,0,-20)); s.cap((0,1.03,0),(0,.62,0),.2,.25,'hips','2c2428',.02,rip=.02); cloak(s,'2c2428',.28,.2); W='5a4632'
    for i in range(4): s.box((.42+.0*i,.98,.26+.0*i) if 0 else (.24+.13*i,.95,.27),(.058,.62,.03),'foreL',W,.004)
    for y in(.55,1.3): s.box((.435,y,.305),(.27,.035,.02),'foreL','7a7a86',.004)
    s.ell((.435,.95,.32),(.07,.07,.04),'foreL','7a7a86',.01)
def doctor(s):
    body(s,skin='c8c0ac',top='1c1c1e',leg='1c1c1e',boot='0e0e10',hand='3a2c22'); robe(s,'202022',.28,.04,rip=.02); cloak(s,'161618',.3,.1); s.ell((0,1.8,-.01),(.2,.016,.2),'head','121214',.01); s.ell((0,1.85,-.01),(.105,.07,.11),'head','121214',.02); s.ell((0,1.66,.03),(.1,.12,.11),'head','c8b894',.02); s.path([(0,1.65,.12),(0,1.6,.26),(0,1.5,.38)],.06,.012,'head','c8b894',.03); s.ell((.045,1.69,.115),(.028,.028,.018),'head','8aff5a',0,1,em=1)
    s.path([(.16,1.02,.08),(.18,.85,.12)],.02,.05,'hips','8aff5a',0,em=.7); s.path([(-.14,1.02,.1),(-.17,.86,.13)],.02,.045,'hips','b06aff',0,em=.7); belt(s,'3a2c22','9c9ca4')
def widow(s):
    P='c8ccd8'; body(s,skin=P,top='d8dae4',leg='d8dae4',legs=0,eye='6ab0ff',hand=P,bulk=.92); s.cap((0,1.05,0),(0,.12,0),.14,.42,'hips','c4c8d6',.05,rip=.05,n=6); s.ell((0,1.7,-.02),(.13,.14,.14),'head','e6e8f0',.02)
    for i in range(7): x=(i-3)/3; s.path([(x*.1,1.76,-.04),(x*.2,1.4,-.12),(x*.3,.85,-.22),(x*.36,.5+.1*(i%2),-.3)],.05,.02,'cape','dfe3ee',.05)
    s.ell((0,1.575,.09),(.03,.05,.03),'head','0a0a14',.01); [s.cap((.04,1.64,.1),(.045,1.5,.1),.009,.004,'head','2a3a6a',0,1)]
def choir(s): # a surplice full of borrowed mouths
    body(s,skin='b8aa98',top='e0d8c4',leg='1c1418',legs=0,hand='b8aa98',bulk=1.2); robe(s,'2a1a22',.36,.0,rip=.03); s.cap((0,1.3,0),(0,.62,0),.24,.33,'spine','ded6c2',.04,rip=.03,n=9); cloak(s,'3a1420',.4,.1); s.ell((0,1.5,-.01),(.23,.09,.17),'chest','8a1f2e',.03)
    for x,y,z,b in((0,1.68,.02,'head'),(.17,1.76,-.04,'head'),(-.17,1.76,-.04,'head'),(0,1.93,-.06,'head')): s.ell((x,y,z),(.08,.11,.09),b,'d8ccb8',.02); s.ell((x+.028,y+.02,z+.08),(.017,.02,.015),b,'120a0c',0); s.ell((x-.028,y+.02,z+.08),(.017,.02,.015),b,'120a0c',0); s.ell((x,y-.05,z+.078),(.026,.036,.016),b,'ff5a3a',0,em=1)
    for x,y in((.09,1.2),(-.1,1.08),(.03,.9),(-.06,1.32),(.13,.98)): s.ell((x,y,.245+.03*(1.2-y)),(.036,.022,.025),'spine','3a0a10',.01); s.ell((x,y,.262+.03*(1.2-y)),(.022,.01,.016),'spine','ff5a3a',0,em=1)
    s.cap((.3,1.13,0),(.36,.93,.02),.06,.14,'foreL','ded6c2',.02,1,rip=.015)
def ferry(s):
    G='3a4a50'; body(s,skin='9ab0ac',top=G,leg=G,legs=0,eye='7fe8ff',hand='9ab0ac',bulk=1.25); robe(s,'2c3a40',.38,.0,rip=.06); cloak(s,'22303a',.42,.02); s.ell((0,1.68,-.03),(.16,.18,.17),'head','2c3a40',.04); s.cap((0,1.86,-.08),(0,1.8,-.26),.06,.02,'head','2c3a40',.05); s.ell((0,1.66,.07),(.1,.12,.06),'head','0a1014',.01); s.ell((.036,1.67,.115),(.02,.012,.012),'head','7fe8ff',0,1,em=1); s.path([(0,1.52,.1),(.02,1.3,.2),(0,1.0,.22)],.06,.015,'chest','8a9a94',.04)
    for i in range(5): a=-.8+.4*i; s.path([(.24*s_(a),1.45,.17*c_(a)),(.27*s_(a),1.15,.24*c_(a))],.02,.012,'chest','8a7a4a',0); s.ell((.27*s_(a),1.12,.24*c_(a)),(.035,.035,.012),'chest','d8b85a',0,em=.3)
    s.box((.2,.86,.18),(.06,.08,.06),'hips','7fe8ff',.01,em=1); s.cap((.31,1.12,0),(.37,.9,.02),.06,.15,'foreL','2c3a40',.02,1,rip=.02)
def oldwick(s): # the first lamplighter: went out to mark the road, and is still marking it
    C='4a3a2a'; body(s,skin='3a2c24',top=C,leg='2a221c',boot='1a1410',bulk=1.25,head=0,hand='3a2c24'); s.cap((0,1.05,0),(0,.35,0),.19,.33,'hips',C,.03,rip=.03); cloak(s,'332820',.36,.12)
    s.box((0,1.72,0),(.11,.15,.11),'head','ffb84a',.01,em=1); [s.box((x,1.72,z),(.014,.17,.014),'head','1c1612') for x in(-.115,.115) for z in(-.115,.115)]; s.box((0,1.56,0),(.14,.02,.14),'head','1c1612'); s.box((0,1.89,0),(.15,.02,.15),'head','1c1612'); s.cap((0,1.9,0),(0,2.12,0),.13,.12,'head','1c1612',.01); s.ell((0,1.52,.0),(.21,.08,.16),'chest','7a2a1a',.03); s.path([(.08,1.5,.12),(.1,1.25,.17),(.08,1.0,.19)],.035,.02,'chest','7a2a1a',.02)
    for i in range(4): a=.5+.55*i; s.box((.27*c_(a),.98,.2*s_(a)),(.035,.05,.035),'hips','ffb84a',.01,em=1)
    s.box((0,1.2,.16),(.015,.2,.01),'spine','c9a04a')
def face(s,V,F,N,C,ix,w,hb):
    """crisp features laid on the sculpt after decimation, skipped wherever hair, beard or a hood covers the skin"""
    def hit(x,y):
        z=np.arange(.3,-.05,-.002); P=np.stack([np.full_like(z,x),np.full_like(z,y),z],-1); k=np.argmax(s.d(P)<0); q=P[k:k+1]; return z[k],tuple(s.p[int(s.raw(q).argmin(1)[0])][2])
    skin=hit(.05,1.632)[1]; vs,fs,cs=[],[],[]
    def poly(pts,col,off,sh=1.,em=0):
        h=[hit(*q) for q in pts]
        if not em and any(c!=skin for _,c in h): return
        b=len(V)+len(vs); zc=[z for z,_ in h]; vs.extend([[x,y,z+off] for (x,y),z in zip(pts,zc)]); cs.extend([[*(hx(col) if isinstance(col,str) else np.array(col))*sh,1-em]]*len(pts))
        fs.extend([[b,b+i,b+i+1] for i in range(1,len(pts)-1)])
    def oval(cx,cy,rx,ry,n=10,sq=1.): return [(cx+rx*np.cos(a),cy+ry*np.sin(a)*(1 if np.sin(a)>0 else sq)) for a in np.arange(n)*2*np.pi/n]
    glow=any(p[4] and p[1]=='head' for p in s.p) and hit(.036,1.665)[1]!=skin; lit=hit(.036,1.665)[1]
    for sd in(1,-1):
        if glow: poly(oval(sd*.036,1.664,.017,.0095),lit,.004,1.,1)
        poly(oval(sd*.037,1.664,.0215,.0135),skin,.0015,.5); poly(oval(sd*.037,1.663,.017,.0085,sq=.8),'d9d0bd',.003); poly(oval(sd*.036,1.6635,.0075,.0078,8),'1a120c',.0045)
        q=[(sd*.014,1.681),(sd*.034,1.6865),(sd*.06,1.681),(sd*.06,1.6865),(sd*.034,1.695),(sd*.014,1.6885)]; poly(q if sd>0 else q[::-1],'2a1c14',.004)
    poly(oval(0,1.592,.027,.0048,10,1.3),'5a2a22',.003); poly(oval(0,1.583,.018,.003,8),skin,.003,.72)
    z=[hit(0,1.67),hit(.015,1.622),hit(0,1.628),hit(0,1.616)]
    if all(c==skin for _,c in z):
        b=len(V)+len(vs); t=z[2][0]+.013; vs.extend([[0,1.672,z[0][0]+.004],[.0165,1.622,z[1][0]+.002],[0,1.627,t],[-.0165,1.622,z[1][0]+.002],[0,1.615,z[3][0]+.002]]); cs.extend([[*np.array(skin)*k,1] for k in(1.05,.8,1.15,.8,.5)]); fs.extend([[b,b+2,b+1],[b,b+3,b+2],[b+1,b+2,b+4],[b+2,b+3,b+4]])
    if not vs: return V,F,N,C,ix,w
    vs=np.array(vs,float); f=np.array(fs); a=vs-0; g=lambda i:a[f[:,i]-len(V)]; nn=np.cross(g(1)-g(0),g(2)-g(0)); f[nn[:,2]<0]=f[nn[:,2]<0][:,::-1]
    n=vs-np.array([0,1.65,-.03]); n/=np.linalg.norm(n,axis=1,keepdims=True); I=np.zeros((len(vs),4),ix.dtype); I[:,0]=hb; W=np.zeros((len(vs),4)); W[:,0]=1
    return np.r_[V,vs],np.r_[F,f],np.r_[N,n],np.r_[C,np.clip(np.array(cs),0,1)],np.r_[ix,I],np.r_[w,W]
def job_(s): # the man from Uz: sackcloth, ash and sores, half wrapped
    body(s,skin='a5806a',top='6f665a',leg='5a5248',boot='4a4038',bulk=1.06,arm='a5806a',eye='bfe0ff'); s.cap((0,1.06,0),(0,.42,0),.165,.24,'hips','7a705f',.04,rip=.03); s.cap((-.16,1.46,.02),(.1,1.1,.07),.1,.11,'chest','7d7262',.03,rip=.02); beard(s,'8f8a82',.3)
    s.ell((0,1.72,-.03),(.102,.085,.11),'head','8f8a82',.02); s.path([(.04,1.7,-.09),(.08,1.5,-.14),(.09,1.34,-.13)],.045,.014,'hair','8f8a82',.03,1); cloak(s,'4c4740',.17,.7); belt(s,'3a342c','8a7a5a')
    s.cap((.3,1.13,0),(.345,.98,.01),.056,.046,'foreL','cfc6b2',.006,1); s.cap((.235,1.35,.01),(.262,1.27,.01),.07,.066,'upArmL','cfc6b2',.006); s.cap((.12,.44,.005),(.12,.2,-.005),.074,.056,'shinL','cfc6b2',.006,1)
    for x,y,z in((.09,1.36,.13),(.13,1.27,.12),(.05,1.22,.135)): s.ell((x,y,z),(.017,.014,.008),'chest','8e2a22',.004)
    for x,y in((.225,1.41),(.27,1.24)): s.ell((-x,y,.06),(.016,.02,.01),'upArmR','8e2a22',.004)
def solomon(s):
    body(s,skin='a87c54',top='2c2350',leg='2c2350',boot='6b4a1e',bulk=1.05); robe(s,'33285c',.31,.05); cloak(s,'6e1a2a',.29,.12); beard(s,'1d1612',.2); s.ell((0,1.715,-.03),(.102,.09,.112),'head','1d1612',.02); s.path([(.04,1.69,-.1),(.07,1.5,-.14),(.08,1.38,-.13)],.045,.02,'hair','1d1612',.03,1)
    s.box((0,.6,.27),(.07,.42,.014),'hips','d9a93c',.01,rot=(-13,0,0)); s.box((0,.24,.31),(.16,.03,.03),'hips','d9a93c',.01); s.ell((0,1.47,0),(.2,.07,.15),'chest','d9a93c',.02); s.ell((.21,1.46,0),(.11,.06,.11),'upArmL','d9a93c',.01,1,rot=(0,0,-18))
    s.box((0,1.33,.135),(.085,.075,.014),'chest','d9a93c',.005); [s.box((x,1.33+y,.152),(.016,.014,.008),'chest',c,.002,em=.35) for (x,y,c) in((-.045,.03,'d03040'),(0,.03,'40b070'),(.045,.03,'4070e0'),(-.045,-.03,'e0b040'),(0,-.03,'a050d0'),(.045,-.03,'40c0d0'))]
    s.box((0,1.765,.01),(.112,.022,.12),'head','d9a93c',.008); [s.box((.108*s_(a),1.81,.01+.115*c_(a)),(.014,.035,.014),'head','d9a93c',.004) for a in np.arange(8)*np.pi/4]; s.ell((0,1.775,.135),(.016,.016,.01),'head','d03040',0,em=.8)
    s.cap((.31,1.12,0),(.35,.98,.01),.055,.095,'foreL','33285c',.02,1); s.ell((-.356,.868,.075),(.018,.018,.018),'handR','ffd060',0,em=1); belt(s,'8a1c2c','ffd060')
def jael(s): # travelling clothes: long layered dress, headscarf, pegs at the belt
    body(s,skin='b0845c',top='2f5a58',leg='26403f',boot='4a3220',bulk=.92); s.cap((0,1.05,0),(0,.3,0),.15,.24,'hips','2f5a58',.04,rip=.02); s.cap((0,1.06,0),(0,.62,0),.158,.215,'hips','8c3a2a',.03,rip=.02); s.box((0,.63,.2),(.12,.012,.02),'hips','d2a04a',.01)
    s.cap((-.15,1.45,.03),(.13,1.1,.06),.07,.075,'chest','8c3a2a',.03,rip=.01); s.ell((0,1.47,0),(.175,.06,.135),'chest','c9b48a',.02); belt(s,'4a3220','d2a04a')
    s.ell((0,1.705,-.045),(.106,.1,.108),'head','c9b48a',.02); s.path([(0,1.72,-.1),(.03,1.5,-.16),(.02,1.2,-.19)],.085,.05,'hair','c9b48a',.04); s.cap((.085,1.66,.03),(.1,1.5,.04),.026,.04,'head','c9b48a',.02,1)
    s.box((0,1.745,.088),(.075,.011,.016),'head','8c3a2a',.004); s.path([(.075,1.72,.07),(.082,1.62,.065),(.07,1.56,.06)],.017,.01,'head','2a1a12',.01,1)
    s.cap((.3,1.13,0),(.345,.97,.01),.052,.044,'foreL','6a4a2c',.006,1); [s.cap((.1+.04*i,1.03,.1-.02*i),(.105+.04*i,.86,.13-.02*i),.012,.006,'hips','b8bcc8',0) for i in range(3)]
HERO=dict(nazarite=nazarite,shepherd=shepherd,judge=judge,prophet=prophet,exorcist=exorcist,watchman=watchman,job=job_,solomon=solomon,jael=jael)
def job(n):
    s=S(); H=((-.95,-.02,-.75),(.95,2.35,.75))
    def hum(fn,style,tris,vox=.0155,lo=H[0],hi=H[1]):
        s.fine=True; fn(s); V,F,N,C,D=s.mesh(lo,hi,vox,tris); nm,pa,po=rig(HB); ix,w=s.weights(D,nm)
        if n in HERO or n.startswith('villager'): V,F,N,C,ix,w=face(s,V,F,N,C,ix,w,nm.index('head'))
        glb(n,V,F,N,C,(nm,pa,po,ix,w),hum_anims(style),**rest(V,D,s))
    def qd(fn,B,tris,rider=False,vox=.019): 
        fn(s); V,F,N,C,D=s.mesh((-.7,-.02,-1.15),(.7,2.65,1.2),vox,tris); nm,pa,po=rig(B); ix,w=s.weights(D,nm,.045); glb(n,V,F,N,C,(nm,pa,po,ix,w),quad_anims(rider),**rest(V,D,s))
    def fod(fn,tris,rg=HB,kind=0):
        fn(s); V,F,N,C,D=s.mesh((-1.1,-.02,-1.15),(1.1,2.25,1.15),.026,tris); nm,pa,po=rig(rg); ix,w=s.weights(D,nm,.02); dom=[nm[i] for i in ix[:,0]]; po=dict(zip(nm,po)); uv=np.zeros((len(V),2)); uv2=np.zeros((len(V),2))
        for i,b in enumerate(dom):
            sg=1 if b.endswith('L') else -1
            if b[:-1] in('thigh','shin','B','B2','F','F2'): 
                r={'shin':'thigh','B2':'B','F2':'F'}.get(b[:-1],b[:-1]); p=po[r+b[-1]]; am=sg*(1 if r!='B' else -1)
                if kind==2: p=(0,.4,0)
                uv[i]=(am*min(1,max(0,(p[1]-V[i,1])/.12)),p[1]); uv2[i]=(p[2],0)
            elif b[:-1] in('upArm','fore','hand'):
                if kind==1: cx=min(((0,1.5),(.55,1.9),(-.5,1.2)),key=lambda c:abs(V[i,0]-sg*.2-c[0])); uv[i]=(sg*min(1,abs(V[i,0]-cx[0])/.1),cx[1]); uv2[i]=(cx[0],2)
                elif kind==2: uv[i]=(-sg,.4); uv2[i]=(0,0)
                else: uv[i]=(sg,1.42); uv2[i]=(0,1)
        uv2[:,1]+=4*np.array(s.m)[D.argmin(1)]; glb(n,V,F,N,C,uv=uv,uv2=uv2)
    if n in HERO: hum(HERO[n],'hero',12000)
    elif n=='horseman': qd(horseman,XB,14000,True)
    elif n.startswith('villager'): i=int(n[-1]); hum(lambda q:villager(q,**[dict(),dict(dress=1,a='6b4a42',b='54382f',hair='5a3218'),dict(hat=1,a='46503c',skin='8d6446'),dict(dress=1,a='3f4a5a',b='2f3846',hair='8a8278',skin='c9a184')][i]),'hero',3600)
    elif n in('warden','doctor','widow'): hum(globals()[n],dict(warden='hero',doctor='hero',widow='float')[n],5000)
    elif n in('choir','ferry','oldwick'): hum(globals()[n],dict(oldwick='hero').get(n,'float'),10000,hi=(.95,2.45,.75))
    elif n in('thrall','werewolf','witch','golem','demon'): hum(globals()[n],dict(thrall='hero',werewolf='beast',witch='float',golem='brute',demon='brute')[n],5000)
    elif n in('pale','mire'): hum(globals()[n],'float',10000)
    elif n=='stag': qd(stag,QB,10000)
    elif n in BEASTS: qd(globals()[n],QB,4200,vox=.021)
    elif n in('dog','sheep','deer'): qd(globals()[n],QB,1600,vox=.024)
    elif n in('wolf','hound'): fod(globals()[n],920,QB)
    elif n=='bats': fod(bats,900,kind=1)
    elif n in('crawler','leech'): fod(globals()[n],800,kind=2)
    else: fod(globals()[n],960)
BEASTS=['greywolf','cinderhound','elk','bear','boar','lion']
ALL=[*BEASTS,'choir','ferry','oldwick','warden','doctor','widow','wickling','hanged','drowned','leech','hound','horseman',*HERO,'pale','mire','stag','thrall','werewolf','witch','golem','demon','villager0','villager1','villager2','villager3','dog','sheep','deer','shambler','ghoul','imp','husk','rogue','bats','crawler','wolf']
if __name__=='__main__':
    os.makedirs(OUT,exist_ok=True); L=sys.argv[1:] or ALL
    with Pool(4) as p: p.map(job,L,1)
