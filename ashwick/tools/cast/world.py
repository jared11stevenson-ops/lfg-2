"""python3 world.py [tex] [name...]: builds the town, the trees and the clutter out of the CC0 megakits, repainted for Ashwick.
Every vertex says which painting it wears (UV2.x = 100 + layer) and carries its own shade (COLOR.rgb) and light (1 - COLOR.a)."""
import sys, os, glob, json, struct, math, numpy as np; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import kit
from kit import part, Q
G=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','assets')
LAY=['T_WoodTrim_BaseColor','T_Plaster_BaseColor','T_UnevenBrick_BaseColor','T_Brick_BaseColor','T_RockTrim_BaseColor','T_RoundTiles_BaseColor','T_Trim_Props_BaseColor','T_Trim_Furniture_BaseColor','T_Trim_Metal_BaseColor','T_Trim_Cloth_BaseColor','T_MetalOrnaments_BaseColor','T_VineLeaf','window','Bark_DeadTree','Bark_NormalTree','Bark_TwistedTree','Leaf_Pine','Leaves_TwistedTree','Leaves_NormalTree','Leaves','Grass','Flowers','Mushrooms','Rocks_Diffuse','PathRocks_Diffuse']
MET=('steel','gold','leather','bone','rust') # painted here, layers 25 to 29
L={k:i for i,k in enumerate(LAY)}
MAT={'MI_WoodTrim':0,'MI_WoodTrim_Wear':0,'MI_Plaster':1,'MI_UnevenBrick':2,'MI_Brick':3,'MI_RedBrick':3,'MI_RockTrim':4,'MI_RoundTiles':5,'MI_Trim_Props':6,'MI_Trim_Props_Vertex':6,'MI_Page_Empty':1,'MI_Trim_Furniture':7,'MI_Trim_Metal':8,'MI_Trim_Metal_Vertex':8,'MI_Trim_Cloth':9,'MI_Banner':9,'MI_MetalOrnaments':10,'MI_Vine':11,'MI_WindowGlass':12,'Bark_DeadTree':13,'Bark_NormalTree':14,'Bark_TwistedTree':15,'Leaves_Pine':16,'Leaves_TwistedTree':17,'Leaves_NormalTree':18,'Leaves':19,'Grass':20,'Flowers':21,'Mushrooms':22,'Rocks':23,'PathRocks':24}
# saturation, tint, contrast: the kits are sunny, Ashwick is not
GR={0:(.62,(.80,.72,.68),1.25),1:(.6,(.80,.76,.70),1.2),2:(.5,(.74,.74,.80),1.3),3:(.5,(.72,.72,.78),1.3),4:(.5,(.72,.72,.80),1.3),5:(.16,(.60,.67,.82),1.35),6:(.75,(.9,.86,.84),1.15),7:(.7,(.80,.70,.64),1.3),8:(.5,(.40,.40,.44),1.3),9:(.55,(.78,.62,.58),1.2),10:(.5,(.40,.42,.48),1.3),13:(.5,(1.35,1.2,1.15),1.3),14:(.45,(.72,.66,.66),1.35),15:(.8,(1.15,1.15,1.05),1.3),19:(.7,(.62,.72,.58),1.2),20:(.0,(1,1,1),1.),21:(.8,(.9,.86,.92),1.1),22:(.8,(.85,.8,.8),1.2),23:(.45,(.95,.98,1.1),1.35),24:(.45,(.9,.9,1.),1.3)}
def needles(v,N,r): # twigs off a stem, and every twig thick with needles: no two the same length, slant or shade
    from PIL import Image, ImageDraw
    r=np.random.default_rng(16); K=N/1024; lay=Image.new('F',(N,N),0.); D=ImageDraw.Draw(lay); tw=[]
    for k in range(46):
        y=r.uniform(.06,.98); s=1 if k%2 else -1; a=math.radians(r.uniform(28,58)); L=r.uniform(.22,.42); tw.append((.5,y,.5+s*math.sin(a)*L,y-math.cos(a)*L*.75+r.uniform(-.02,.05)))
    tw.sort(key=lambda q:q[1]); tw.append((.5,1.,.5,.02))
    for x0,y0,x1,y1 in tw:
        dx,dy=x1-x0,y1-y0; l=math.hypot(dx,dy); dx/=l; dy/=l; n=int(l*330); sh=r.uniform(-.10,.08)
        for j in range(n):
            f=r.random(); s=r.choice([-1,1]); a=r.uniform(.45,1.05)*s; q=r.uniform(.045,.085)*(1.05-.5*f); px,py=x0+dx*l*f,y0+dy*l*f; c,sn=math.cos(a),math.sin(a); ex,ey=px+(dx*c-dy*sn)*q,py+(dx*sn+dy*c)*q
            D.line([(px*N,py*N),(ex*N,ey*N)],fill=float(sh+r.uniform(-.17,.20)),width=max(1,int(r.uniform(3,7)*K)))
        D.line([(x0*N,y0*N),(x1*N,y1*N)],fill=-.24,width=max(1,int(5*K)))
    return v*.92+np.asarray(lay)
def tex():
    from PIL import Image, ImageFilter
    N=1024; pg=[]; ng=[]; r=np.random.default_rng(2)
    for i,n in enumerate(LAY):
        if n=='window': # small leaded panes with a fire somewhere behind them
            y,x=np.mgrid[0:N,0:N]/N; g=np.exp(-(((x-.5)/.42)**2+((y-.62)/.45)**2)); c=np.stack([.95*g+.10,.56*g+.05,.20*g+.05],-1); u=(x*6+y*6)%1; v=(x*6-y*6)%1; ld=(np.minimum(u,1-u)<.05)|(np.minimum(v,1-v)<.05); c*=.8+.35*np.floor((x*6+y*6))[...,None]%2*.5; c[ld]=.03; a=np.where(ld,0.,1.); pg.append(np.dstack([c,np.ones((N,N))]).clip(0,1)); ng.append(np.full((512,512,3),(.5,.5,1.))); continue
        im=Image.open(glob.glob(f'{Q}/x_*/**/{n}.png',recursive=True)[0]).convert('RGBA').resize((N,N),Image.LANCZOS); a=np.asarray(im).astype(float)/255; c=a[...,:3]; al=a[...,3]
        if i in(11,16,17,18): # white cut-outs: paint each leaf, dark at the stem and lit at the rim
            d=np.asarray(Image.fromarray((al*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(26 if i==16 else 16))).astype(float)/255; y,x=np.mgrid[0:N,0:N]/N; k=r.uniform(0,1,(24,24)); k=np.asarray(Image.fromarray((k*255).astype(np.uint8)).resize((N,N),Image.BICUBIC))/255.; v=.52+.42*(1-d)*1.4+.22*k; v=needles(v,N,r) if i==16 else v; c=np.repeat(v[...,None],3,-1).clip(0,1.)
            m=al>.4; fill=c.copy(); 
        elif i in GR:
            s,t,k=GR[i]; l=(c@[.35,.5,.15])[...,None]; c=l+(c-l)*s; c=((c-.45)*k+.45).clip(0,1)*np.array(t)
            if i==20: y=np.linspace(0,1,N)[:,None,None]; c=np.ones((N,N,3))*.8
        if (al<.99).any() and i not in(11,16,17,18): # bleed colour outward so the edges never turn white
            w=np.asarray(Image.fromarray((np.dstack([c*al[...,None],al])*255).clip(0,255).astype(np.uint8),'RGBA').filter(ImageFilter.GaussianBlur(10))).astype(float)/255; b=w[...,:3]/np.maximum(w[...,3:],.02); c=np.where(al[...,None]>.6,c,b)
        pg.append(np.dstack([c.clip(0,1),al if i in(11,16,17,18,19,21) else np.ones((N,N))]))
        f=[x for x in glob.glob(f"{Q}/x_*/**/{n.replace('_BaseColor','')}_Normal.png",recursive=True) if 'Unreal' not in x]; ng.append(np.asarray(Image.open(f[0]).convert('RGB').resize((512,512),Image.LANCZOS))/255. if f and i<16 else np.full((512,512,3),(.5,.5,1.)))
    c8=lambda x:(np.clip(x,0,1)*255+.5).astype(np.uint8)
    from scipy.ndimage import gaussian_filter as gf
    ns=lambda s:(lambda a:a/np.abs(a).max())(gf(r.normal(size=(N,N)),s,mode='wrap'))
    for k in MET:
        a,b=ns((1.2,46)),ns(26); sc=np.zeros((N,N)); y,x=np.mgrid[0:N,0:N]
        for _ in range(90 if k in('steel','gold','rust') else 0): u=r.uniform(0,N,2); th=r.normal(0,.7); q=np.abs((x-u[0])*math.sin(th)-(y-u[1])*math.cos(th)); l=np.abs((x-u[0])*math.cos(th)+(y-u[1])*math.sin(th)); sc+=(q<1.1)*(l<r.uniform(12,70))
        C=dict(steel=(.60,.63,.70),gold=(.72,.50,.17),leather=(.36,.23,.15),bone=(.66,.58,.43),rust=(.36,.33,.34))[k]; v=1+.22*a+.35*b+.30*sc
        if k=='leather': v=1+.5*b+.35*ns(3)+.2*a
        if k=='gold': v=1+.16*a+.12*b+.22*sc
        if k=='bone': v=1+.20*a+.35*b-.35*np.clip(ns((.8,30))-.25,0,1)
        c=np.array(C)*v[...,None]
        if k=='rust': m=np.clip(ns(12)*3+.1,0,1)[...,None]; c=c*(1-m)+np.array((.40,.22,.13))*v[...,None]*m
        pg.append(np.dstack([c.clip(0,1),np.ones((N,N))]))
    Image.fromarray(c8(np.concatenate([np.concatenate(pg[r_*5:r_*5+5],1) for r_ in range(6)],0))).save(f'{G}/tex/kit_a.webp',quality=90,method=5,exact=True); Image.fromarray(c8(np.concatenate([np.concatenate(ng[r_*4:r_*4+4],1) for r_ in range(4)],0))).save(f'{G}/tex/kit_n.webp',quality=92,method=5)
    for k,h,v in(('a',5,6),('n',4,4)):
        p=f'{G}/tex/kit_{k}.webp.import'
        open(p,'w').write(f'[remap]\n\nimporter="2d_array_texture"\ntype="CompressedTexture2DArray"\n\n[deps]\n\nsource_file="res://assets/tex/kit_{k}.webp"\n\n[params]\n\ncompress/mode=2\nmipmaps/generate=true\nslices/horizontal={h}\nslices/vertical={v}\n')
RY=lambda a:np.array([[math.cos(math.radians(a)),0,math.sin(math.radians(a))],[0,1,0],[-math.sin(math.radians(a)),0,math.cos(math.radians(a))]])
def RE(x,y,z): 
    import motion as M; return M.euler((x,y,z))
_lod={}
def lod(n,t):
    """a part with about t triangles"""
    if (n,t) in _lod: return _lod[(n,t)]
    import bpy; out=[]; ps=part(n); T=sum(len(p[3]) for p in ps)//3
    for P,N,U,I,m in ps:
        if t>=T: out.append((P,N,U,I,m)); continue
        me=bpy.data.meshes.new('x'); me.from_pydata([tuple(v) for v in P],[],[tuple(f) for f in I.reshape(-1,3)]); uv=me.uv_layers.new(); vi=np.empty(len(me.loops),int); me.loops.foreach_get('vertex_index',vi); uv.data.foreach_set('uv',U[vi].ravel()); me.polygons.foreach_set('use_smooth',[True]*len(me.polygons)); o=bpy.data.objects.new('x',me); bpy.context.scene.collection.objects.link(o); w=o.modifiers.new('w','WELD'); w.merge_threshold=1e-4; d=o.modifiers.new('d','DECIMATE'); d.ratio=t/T; e=o.evaluated_get(bpy.context.evaluated_depsgraph_get()); q=e.to_mesh(); q.calc_loop_triangles(); k=len(q.loop_triangles)*3; li=np.empty(k,int); q.loop_triangles.foreach_get('loops',li); lv=np.empty(len(q.loops),int); q.loops.foreach_get('vertex_index',lv); V=np.empty(len(q.vertices)*3); q.vertices.foreach_get('co',V); V=V.reshape(-1,3); LU=np.empty(len(q.loops)*2); q.uv_layers[0].data.foreach_get('uv',LU); LU=LU.reshape(-1,2)
        P2=V[lv[li]]; U2=LU[li]; from scipy.spatial import cKDTree; N2=N[cKDTree(P).query(P2)[1]]; fn=np.cross(P2[1::3]-P2[::3],P2[2::3]-P2[::3]); fn/=np.linalg.norm(fn,axis=1,keepdims=True)+1e-9; fn=np.repeat(fn,3,0); bad=(N2*fn).sum(1)<.2; N2[bad]=fn[bad]; key=np.c_[np.round(P2,4),np.round(U2,4),np.round(N2,2)]; _,fi,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); out.append((P2[fi],N2[fi],U2[fi],inv.ravel(),m)); bpy.data.objects.remove(o)
    _lod[(n,t)]=out; return out
class Set:
    def __init__(s): s.p=[]
    def add(s,n,x=0,y=0,z=0,ry=0,sc=1.,tint=(1,1,1),t=None,rot=None,em=None,skip=(),swap={}):
        R=RE(*rot) if rot is not None else RY(ry); sc=np.array([sc]*3 if np.isscalar(sc) else sc,float)
        if t is None: t=dict(Door=260,Roof=900,Wind=150,Corn=60).get(n[:4],340)
        for P,N,U,I,m in lod(n,t):
            l=MAT.get(m,0); l=swap.get(l,l)
            if l in skip: continue
            nn=N/sc; nn/=np.linalg.norm(nn,axis=1,keepdims=True)+1e-9; c=np.tile(np.array(tint,float),(len(P),1)); s.p.append([(P*sc)@R.T+[x,y,z],nn@R.T,U.copy(),I.copy(),np.full(len(P),l),c,np.full(len(P),(1. if l==12 else 0.) if em is None else em),np.zeros(len(P))])
        return s
    def box(s,c,h,l=0,rot=(0,0,0),tint=(1,1,1),em=0.,uv=(.5,.0,.3),bev=.0):
        """a plain block. uv: (scale, v offset, v height) picks a band of a trim sheet"""
        c,h=np.array(c,float),np.array(h,float); R=RE(*rot); P=[];N=[];U=[];I=[]
        for ax in range(3):
            for sg in(1,-1):
                n=np.zeros(3); n[ax]=sg; a,b=[(2,1),(0,2),(0,1)][ax]; k=len(P); long=a if h[a]>=h[b] else b; sh=b if long==a else a
                for u,v in((-1,-1),(1,-1),(1,1),(-1,1)): p=np.zeros(3); p[ax]=sg*h[ax]; p[a]=u*h[a]; p[b]=v*h[b]; P.append(p); N.append(n); w=dict(((a,u),(b,v))); U.append([(w[long]*h[long]+c[long]*.37)*uv[0],1-(uv[1]+uv[2]*(.5+.46*w[sh]))] if uv[2] else [w[a]*h[a]*uv[0],w[b]*h[b]*uv[0]])
                q=[k,k+1,k+2,k,k+2,k+3]; f=np.cross(P[k+1]-P[k],P[k+2]-P[k])@n; I+=q if f>0 else [q[0],q[2],q[1],q[3],q[5],q[4]]
        s.p.append([np.array(P)@R.T+c,np.array(N)@R.T,np.array(U),np.array(I),np.full(24,l),np.tile(np.array(tint,float),(24,1)),np.full(24,em),np.zeros(24)]); return s
    def beam(s,a,b,r=.08,l=0,tint=(1,1,1),uv=(.4,.0,.3)):
        a,b=np.array(a,float),np.array(b,float); d=b-a; n=np.linalg.norm(d); d/=n; yaw=math.degrees(math.atan2(d[0],d[2])); pit=-math.degrees(math.asin(d[1])); R=RY(yaw)@RE(pit,0,0); k=len(s.p); s.box((0,0,0),(r,r,n/2),l,uv=uv,tint=tint); q=s.p[k]; q[0]=q[0]@R.T+(a+b)/2; q[1]=q[1]@R.T; return s
    def put(s,o,x=0,y=0,z=0,ry=0,sc=1.):
        R=RY(ry)
        for q in o.p: q=[np.array(a) for a in q]; q[0]=(q[0]*sc)@R.T+[x,y,z]; q[1]=q[1]@R.T; s.p.append(q)
        return s
    def scale(s,k):
        for q in s.p: q[0]=q[0]*k
        return s
    def write(s,n,ao=True,ground=True,sway=None,dist=1.3,shade=.62):
        P=np.concatenate([q[0] for q in s.p]); N=np.concatenate([q[1] for q in s.p]); U=np.concatenate([q[2] for q in s.p]); Ly=np.concatenate([q[4] for q in s.p]); C=np.concatenate([q[5] for q in s.p]); E=np.concatenate([q[6] for q in s.p]); o=0; I=[]
        for q in s.p: I.append(q[3]+o); o+=len(q[0])
        I=np.concatenate(I)
        if ao:
            from mathutils.bvhtree import BVHTree; from mathutils import Vector
            solid=~np.isin(Ly[I[::3]],[11,16,17,18,19,20,21]) if ao!='leaf' else np.ones(len(I)//3,bool); T=I.reshape(-1,3)[solid]; VV=P; 
            if ground: k=len(P); VV=np.r_[P,[[-30,-.01,-30],[30,-.01,-30],[30,-.01,30],[-30,-.01,30]]]; T=np.r_[T,[[k,k+2,k+1],[k,k+3,k+2]]]
            bv=BVHTree.FromPolygons([tuple(v) for v in VV],[tuple(int(i) for i in t) for t in T]); r=np.random.default_rng(1); d=r.normal(0,1,(22,3)); d/=np.linalg.norm(d,axis=1)[:,None]; key=np.round(np.c_[P*50,N*8]).astype(int); _,fi,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); A=np.zeros(len(fi))
            for a,i in enumerate(fi):
                p=P[i]+N[i]*.03; q=d+N[i]*1.02; q/=np.linalg.norm(q,axis=1)[:,None]; h=0
                for v in q:
                    x=bv.ray_cast(Vector(p),Vector(v),dist)[3]
                    if x is not None: h+=1-.5*x/dist
                A[a]=1-h/len(q)
            A=A[inv.ravel()]; f=(1-shade)+shade*np.clip(A*1.25,0,1); C=C*np.c_[f**1.25,f**1.15,f][:,:]*(1-E[:,None])+C*E[:,None]
        lf=np.isin(Ly,[11,16,17,18,19]); C[lf]=np.clip(C[lf],0,1.2)**1.75*1.15 # leaf tints are picked by eye
        S=np.zeros(len(P)) if sway is None else sway(P,Ly); key=np.c_[np.round(P,4),np.round(N,2),np.round(U,4),Ly,np.round(C,2),E,np.round(S,2)]; _,fi,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); I=inv.ravel()[I]; P,N,U,Ly,C,E,S=[x[fi] for x in(P,N,U,Ly,C,E,S)]
        bvw=[];acc=[];buf=bytearray()
        def a(x,ct,ty,mm=False,tg=34962,nz=False):
            x=np.ascontiguousarray(x); b=x.tobytes(); buf.extend(b'\0'*(-len(buf)%4)); bvw.append(dict(buffer=0,byteOffset=len(buf),byteLength=len(b),target=tg)); buf.extend(b); q=dict(bufferView=len(bvw)-1,componentType=ct,count=len(x),type=ty)
            if nz: q['normalized']=True
            if mm: q['min']=x.min(0).tolist(); q['max']=x.max(0).tolist()
            acc.append(q); return len(acc)-1
        f=lambda x:np.asarray(x,np.float32); N=N/(np.linalg.norm(N,axis=1,keepdims=True)+1e-9); at=dict(POSITION=a(f(P),5126,'VEC3',True),NORMAL=a(f(N),5126,'VEC3'),TEXCOORD_0=a(f(U),5126,'VEC2'),TEXCOORD_1=a(f(np.c_[100+Ly,S]),5126,'VEC2'),COLOR_0=a(f(np.c_[np.clip(C,0,1),1-E]),5126,'VEC4')); ia=a(I.astype(np.uint32),5125,'SCALAR',tg=34963)
        j=json.dumps(dict(asset=dict(version='2.0',generator='ashwick world'),scene=0,scenes=[dict(nodes=[0])],nodes=[dict(name=n,mesh=0)],meshes=[dict(name=n,primitives=[dict(attributes=at,indices=ia,material=0)])],materials=[dict(name='ashwick_vc',doubleSided=True)],buffers=[dict(byteLength=len(buf))],bufferViews=bvw,accessors=acc),separators=(',',':')).encode(); j+=b' '*(-len(j)%4); buf+=b'\0'*(-len(buf)%4); open(f'{G}/models/{n}.glb','wb').write(struct.pack('<4sII',b'glTF',2,28+len(j)+len(buf))+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(buf),b'BIN\0')+bytes(buf)); print(n,len(I)//3,'tris',len(P),'verts',' '.join('%.1f:%.1f'%(x,y) for x,y in zip(P.min(0),P.max(0))),flush=True)
D=dict
UB,PL='Wall_UnevenBrick_','Wall_Plaster_'
SLATE=(1,1,1); RUST=(1.0,.62,.50); MOSS=(.72,.86,.66); PLUM=(.86,.70,.92)
def house(w=4,d=4,fl=1,front='WD',up='SW',side='SW',roof=SLATE,base=UB,upper=PL,plaster=(1,1,1),shut=True,lit=True,chim=None,dormer=False,door='Door_4_Flat',back=None,vine=False,skirt=True):
    """walls two metres at a time. In a row: S straight, W wide window, T thin window, D door, G timbered, O open"""
    s=Set(); fr=[w/2-1-2*i for i in range(w//2)][::-1]; sd=[d/2-1-2*i for i in range(d//2)][::-1]
    def wall(c,x,y,z,ry,k):
        R=RY(ry); at=lambda a,b=0.,e=0.:(np.array([x,y,z])+R@np.array([a,b,e]))
        if c=='O': return
        n=k+dict(S='Straight',W='Window_Wide_Flat',T='Window_Thin_Round',D='Door_Flat',G='WoodGrid')[c]
        if c=='G' and k==UB: n=PL+'WoodGrid'
        tn=plaster; s.add(n,x,y,z,ry,tint=tn)
        if c in 'WT': s.add('Window_Wide_Flat1' if c=='W' else 'Window_Thin_Round1',x,y,z,ry); shut and s.add('WindowShutters_Wide_Flat_Open' if c=='W' else 'WindowShutters_Thin_Round_Open',x,y,z,ry,tint=(.8,.8,.86))
        if c=='D': p=at(-.55,0,-.02); s.add(door,p[0],p[1],p[2],ry); s.add('DoorFrame_Flat_WoodDark',x,y,z,ry)
    for f in range(fl):
        k=base if f==0 else upper; y=3.*f; row=lambda t,n:(t*9)[:n]
        for i,x in enumerate(fr): wall(row(front if f==0 else up,len(fr))[i],x,y,d/2,0,k); wall(row(back or 'SW',len(fr))[i] if f==0 or not back else 'S',-x,y,-d/2,180,k)
        for i,z in enumerate(sd): wall(row(side,len(sd))[i],w/2,y,-z,90,k); wall(row(side,len(sd))[::-1][i],-w/2,y,z,-90,k)
        for a in(1,-1):
            for b in(1,-1): s.add('Corner_Exterior_Wood',a*w/2,y,b*d/2,{(1,1):0,(1,-1):90,(-1,-1):180,(-1,1):270}[(a,b)])
    y=3.*fl; s.add(f'Roof_RoundTiles_{w}x{d}',0,y,0,tint=roof,t=800 if w==4 else 1100)
    for a in(1,-1): s.add(f'Roof_Front_Brick{w}',0,y,a*d/2,0 if a>0 else 180,tint=plaster)
    if chim: s.add('Prop_Chimney2',chim[0],chim[1] if len(chim)>2 else y-.2,chim[-1],sc=(.8,1.05,.8))
    if dormer: s.add('Roof_Dormer_RoundTile',w*.17,y+.2,0,0,tint=roof)
    if vine: s.add('Prop_Vine5',-w/2-.06,y-.6,.4,-90,tint=(.62,.72,.5)); s.add('Prop_Vine1',w/2-.6,y-.3,d/2+.12,0,tint=(.62,.72,.5))
    if skirt:
        for x in fr: s.add('Prop_ExteriorBorder_Straight1',x,0,d/2+.0,0) if 'D' not in front or True else 0
    return s
def at(s,items):
    for i in items: s.add(i[0],i[1],i[2],i[3],i[4] if len(i)>4 else 0,i[5] if len(i)>5 else 1.,t=i[6] if len(i)>6 else 700)
    return s
def lampost(s,x,z,ry=0): s.beam((x,0,z),(x,2.3,z),.05); s.add('Lantern_Wall',x,1.35,z+.02,ry,.75,t=500); return s
B={}
def bld(n,lv=3):
    def d(f): B[n]=(f,lv); return f
    return d
K=.86
@bld('b_house')
def b_house(l): return at(house(4,4,2 if l>1 else 1,'DW','WT','ST',chim=(1.2,-1.),vine=l>2,plaster=(1,.96,.9),dormer=l>2),[('Barrel',2.5,0,1.6),('Bench',-1.,0,2.75,0,.6)][:l]).scale(K)
@bld('b_bunkhouse')
def b_bunk(l): return at(house(4,6 if l<3 else 8,1 if l<2 else 2,'WD','WW','SWS',chim=(1.2,-2.),roof=(.92,.95,1.05),plaster=(.86,.88,.94)),[('Barrel',2.5,0,2.2),('Crate_Wooden',-2.6,0,2.6,20,.8),('Bucket_Wooden_1',-2.4,0,1.6)]).scale(K)
@bld('b_infirmary')
def b_inf(l):
    s=house(4,4 if l<3 else 6,1 if l<2 else 2,'DW','TT','SW',chim=(-1.2,-1.),plaster=(1.05,1.05,1.06),roof=(.80,1.0,1.0)); z=2. if l<3 else 3.
    at(s,[('Banner_2_Cloth',.98,2.9 if l<2 else 5.2,z+.18,0,.8),('Barrel',2.5,0,1.2),('Vase_2',-2.5,0,1.8),('Vase_4',-2.6,0,1.2)]); return s.scale(K)
@bld('b_kitchen')
def b_kit(l):
    s=house(4,4,1,'WD','','SW',chim=(1.2,-1.),roof=RUST,plaster=(1.02,.92,.80),dormer=l>1,vine=l>2); at(s,[('Cauldron',3.1,.1,1.4,0,1.,900),('Table_Large',3.2,0,-.6,90,.8),('Barrel_Apples',-2.6,0,1.6,0,1.,900),('FarmCrate_Carrot',3.1,.62,-.4,80,.8,700)][:2+l]); s.box((3.1,.04,1.4),(.35,.05,.35),13,em=.0,uv=(1,.1,.6)); s.box((3.1,.1,1.4),(.22,.05,.22),12,em=1.); return s.scale(K)
@bld('b_smithy')
def b_smithy(l):
    s=house(4,4,1,'WD','','SS',chim=(1.2,-1.),roof=(.86,.80,.80),plaster=(.72,.70,.72),shut=False); x=3.4 # and a lean-to with the fire in it
    for a in(2.2,4.5): [s.beam((a,0,b),(a,2.5 if a>3 else 3.,b),.09) for b in(1.7,-1.6)]
    for i in range(6): s.box((3.35,2.82,-1.9+.75*i),(1.45,.04,.36),0,rot=(0,0,-12),tint=(.75,.75,.82),uv=(.4,.36,.26))
    s.add('Prop_Chimney2',3.9,0,-1.5,sc=(1.05,1.3,1.05)); s.box((3.6,.42,-.62),(.62,.42,.42),2,uv=(.5,0,0)); s.box((3.6,.88,-.62),(.44,.05,.28),12,em=1.); at(s,[('Anvil_Log',3.3,0,.9,30,1.,1300),('Whetstone',2.7,0,2.2,-20,1.,600),('WeaponStand',-2.4,0,2.6,0,1.,900),('Bucket_Metal',4.2,0,.6),('Crate_Metal',4.4,0,2.3,10,.9,900)][:2+l]); return s.scale(K)
@bld('b_workshop')
def b_work(l):
    s=house(4,4,1 if l<3 else 2,'DW','GW','SG',chim=(-1.2,-1.),roof=(.95,.9,.86),plaster=(.95,.88,.76)); [s.beam((a,0,1.9),(a,2.5,1.9),.08) for a in(2.3,4.3)]; [s.beam((a,0,-1.7),(a,2.5,-1.7),.08) for a in(4.3,)]
    for i in range(6): s.box((3.25,2.66,-1.8+.75*i),(1.35,.04,.36),0,rot=(0,0,-10),tint=(.8,.78,.8),uv=(.4,.36,.26))
    at(s,[('Workbench',3.4,0,0.2,90,1.,800),('Crate_Wooden',3.9,0,1.7,15,.8),('Dummy',-2.7,0,1.9,30,1.,900),('Stool',2.8,0,1.2)][:2+l]); [s.box((3.3,.14+.13*i,-1.3),(.9,.055,.3-.06*i),0,tint=(1.1,1.,.9),uv=(.4,0,.3)) for i in range(3)]; return s.scale(K)
@bld('b_storehouse')
def b_store(l): return at(house(6,6,1,'SDS','','SST',roof=(.9,.9,.95),shut=False,door='Door_8_Flat'),[('Barrel_Holder',-2.4,0,3.7,0,.9,900),('Crate_Wooden',2.6,0,3.7,10),('Crate_Wooden',2.5,.86,3.7,-20,.7),('Bag',1.7,0,3.8,40),('Barrel',3.6,0,2.4),('Crate_Metal',-3.7,0,1.8,90,.9,900)][:2+2*l]).scale(.74)
@bld('b_tavern')
def b_tav(l):
    s=house(6,6 if l<3 else 8,2,'WDW','WTW','WSW' if l<3 else 'WSWS',chim=(1.8,-1.5),roof=RUST,plaster=(1.0,.88,.72),vine=l>1,dormer=l>2); z=3. if l<3 else 4.; at(s,[('Banner_1',1.05,3.4,z+.1,-90,.9),('Barrel_Holder',-3.9,0,1.2,90,.9,900),('Bench',-2,0,z+.9,0,.62),('Table_Large',2.2,0,z+1.1,0,.7,600),('Barrel',3.7,0,1.6),('Barrel',3.8,0,.8)][:2+2*l]); s.add('Lantern_Wall',-.95,2.2,z+.05,0,.9,t=900); return s.scale(.80)
@bld('b_chapel')
def b_chap(l):
    s=house(4,6 if l<2 else 8,1,'DD' if 0 else 'TT','','TST' if l<2 else 'TSTS',roof=(.78,.80,.98),base=UB,shut=False,plaster=(.80,.80,.86)); z=(3. if l<2 else 4.)+1.; t=Set() # the bell tower stands in front, and you go in under it
    for f in range(2 if l<3 else 3):
        t.add(UB+('Door_Round' if f==0 else 'Window_Thin_Round'),0,3*f,1.,0); [t.add(UB+('Straight' if f==0 else 'Window_Thin_Round'),x,3*f,0,r) for x,r in((1,90),(-1,-90))]; f and t.add('Window_Thin_Round1',0,3*f,1.,0); f and [t.add('Window_Thin_Round1',x,3*f,0,r) for x,r in((1,90),(-1,-90))]; f==0 and t.add('Door_8_Round',-.55,0,.98,0); t.add(UB+'Straight',0,3*f,-1.,180)
        for a in(1,-1): [t.add('Corner_Exterior_Wood',a,3*f,b,{(1,1):0,(1,-1):90,(-1,-1):180,(-1,1):270}[(a,b)]) for b in(1,-1)]
    H=6. if l<3 else 9.; t.add('Roof_Tower_RoundTiles',0,H,0,0,(.52,.72,.52),(.78,.80,.98),t=1700); t.box((0,H+5.35,0),(.05,.55,.05),8,uv=(.3,.2,.2)); t.box((0,H+5.5,0),(.3,.05,.05),8,uv=(.3,.2,.2)); s.put(t,0,0,z-.1); return s.scale(.80)
@bld('b_archive')
def b_arch(l):
    s=Set()
    for f in range(1+l):
        for x,z,r in((0,1.,0),(1.,0,90),(0,-1.,180),(-1.,0,-90)):
            for q in(1,-1):
                R=RY(r); p=np.array([x*2,0,z*2])+R@np.array([q,0,0]); c='Door_Flat' if f==0 and r==0 and q>0 else 'Window_Thin_Round' if (f+ (r//90))%2==0 or r==0 else 'Straight'; k=UB if f<2 else PL; s.add(k+c,p[0],3*f,p[2],r,tint=(.82,.80,.9)); 'Window' in c and s.add('Window_Thin_Round1',p[0],3*f,p[2],r)
                if 'Door' in c: a=p+R@np.array([-.55,0,-.02]); s.add('Door_8_Flat',a[0],0,a[2],r)
        for a in(1,-1): [s.add('Corner_Exterior_Wood',a*2,3*f,b*2,{(1,1):0,(1,-1):90,(-1,-1):180,(-1,1):270}[(a,b)]) for b in(1,-1)]
    s.add('Roof_Tower_RoundTiles',0,3*(1+l),0,0,(.95,.85,.95),PLUM,t=2200); return at(s,[('BookStand',-1.2,0,3.0,10,1.,500),('Barrel',2.6,0,1.4)]).scale(.70)
@bld('b_farm')
def b_farm(l):
    s=Set(); rows=2+l
    for i in range(rows): s.box((-1.5,.1,-2.2+1.05*i),(2.1,.16,.34),13,tint=(.62,.46,.36),uv=(.25,.1,.7)); [s.add('Plant_1' if (i+j)%2 else 'Fern_1',-3.3+.6*j,.2,-2.2+1.05*i,j*70,.42 if (i+j)%2 else .26,(.75,.85,.6)) for j in range(7)]
    h=house(4,4,1,'SD','','SS',roof=(.95,.85,.72),plaster=(.9,.8,.66),shut=False); s.put(h,2.6,0,-1.1,-90,.62); [s.add('Prop_WoodenFence_Single',-3+2*i,0,z,0) for i in range(3) for z in(2.75 if l<3 else 3.3,)]; [s.add('Prop_WoodenFence_Extension1',-4.,0,-1.6+2*i,90) for i in range(2)]; s.beam((-.4,0,.6),(-.4,1.9,.6),.05); s.beam((-1.0,1.4,.6),(.2,1.4,.6),.04); s.add('Bag',-.4,1.55,.62,0,.5,t=300); at(s,[('FarmCrate_Carrot',2.2,0,1.6,20,1.,900),('Bucket_Wooden_1',1.2,0,1.9),('FarmCrate_Apple',3.1,0,1.9,-10,1.,900)][:l]); return s
@bld('b_graveyard')
def b_grave(l):
    s=Set(); r=np.random.default_rng(4)
    for i in range(3+2*l): x=-2.2+1.45*(i%4); z=-1.9+1.9*(i//4); s.box((x,.45,z),(.34,.5,.09),4,rot=(r.uniform(-9,9),r.uniform(-8,8),r.uniform(-9,9)),uv=(.5,.32,.24)); s.box((x,.92,z),(.24,.09,.085),4,rot=(0,0,r.uniform(-7,7)),uv=(.5,.32,.24)); s.box((x,.06,z+.75),(.36,.09,.6),13,tint=(.55,.42,.34),uv=(.3,.1,.6))
    [s.add('Prop_MetalFence_Simple',-2+2*i,0,-3.1,0,(1,.55,1),t=420) for i in range(3)]; [s.add('Prop_MetalFence_Simple',x,0,-2.1+2*i,90,(1,.55,1),t=420) for i in range(3) for x in(-3.1,3.1)]; s.add('DeadTree_1',2.3,0,2.0,60,.34,t=900); at(s,[('CandleStick_Stand',-2.4,0,2.3,0,.8,700),('Lantern_Wall',-2.9,.3,2.9)][:l-1]); return s
@bld('b_stage')
def b_stage(l):
    s=Set(); [s.add('Floor_WoodDark',-2+2*i,.62,z) for i in range(3) for z in(-1,1)]; [s.box((0,.31,z),(3.,.3,.04),0,uv=(.3,.36,.24)) for z in(1.98,-1.98)]; [s.box((x,.31,0),(.04,.3,2.),0,uv=(.3,.36,.24)) for x in(-2.98,2.98)]; [s.beam((x,.6,-1.8),(x,3.9,-1.8),.09) for x in(-2.8,2.8)]; s.beam((-3,3.85,-1.8),(3,3.85,-1.8),.09)
    [s.add('Banner_1_Cloth',x,3.8,-1.7,0,(1.5,1.3,1),(.9,.6,.6) if i%2 else (.8,.8,1.)) for i,x in enumerate(np.linspace(-2,2,2+l))]; at(s,[('Stool',-.6,.63,.2),('Barrel',2.3,.63,-.9),('CandleStick_Stand',-2.4,.63,.9,0,.9,700),('CandleStick_Stand',2.4,.63,1.1,0,.9,700)][:1+l]); s.box((0,.16,2.3),(.7,.15,.3),0,uv=(.3,.36,.24)); return s
@bld('b_well')
def b_well(l):
    s=Set()
    for i in range(12): a=i*30; R=RY(a); p=R@np.array([0,0,1.]); [s.box((p[0],.18+.27*k,p[2]),(.29,.14,.17),4,rot=(0,a+(4 if k%2 else -3),0),uv=(.5,.32,.24),tint=(.95+.1*((i+k)%3-1),)*3) for k in range(3)]
    s.box((0,.12,0),(.8,.04,.8),8,tint=(.12,.2,.3),uv=(.2,.2,.1)); [s.beam((x,0,0),(x,2.7,0),.085) for x in(-1.15,1.15)]; s.beam((-1.2,2.1,0),(1.2,2.1,0),.075); [s.add('Roof_Wooden_2x1',0,2.45,0,r,(1.35,1.1,.75),(.86,.86,.95)) for r in(0,180)]; s.beam((.1,2.1,0),(.1,1.2,0),.018,7); s.add('Bucket_Wooden_1',.1,.9,0,0,.9); l>1 and at(s,[('Bucket_Wooden_1',1.5,0,.8),('Stool',-1.6,0,.7)]); l>2 and s.add('Lantern_Wall',1.2,1.3,.05,0,.7,t=600); return s
@bld('b_walls')
def b_walls(l): # sharpened trunks on a stone footing
    s=Set(); r=np.random.default_rng(3)
    for i in range(11): x=-2.1+.42*i; h=2.7+r.uniform(-.25,.3); s.add('Prop_Support',0,0,0) if 0 else s.beam((x,0,0),(x+r.uniform(-.04,.04),h,r.uniform(-.05,.05)),.2,13,tint=(1.2,1.05,.95),uv=(.5,.0,.9)); s.beam((x,h-.02,0),(x,h+.42,0),.11,13,tint=(1.5,1.3,1.1),uv=(.5,.1,.3))
    [s.box((0,y,.24),(2.3,.09,.06),0,uv=(.4,0,.3)) for y in(.95,2.05)]; [s.box((-1.85+.75*i,.2,.34),(.38,.24+.05*(i%2),.22),4,rot=(0,r.uniform(-9,9),0),uv=(.5,.32,.24)) for i in range(6)]; l>1 and [s.beam((-1.5+1.5*i,.2,.3),(-1.3+1.5*i,1.5,1.2),.06,0) for i in range(3)]; l>2 and [s.box((-1.4+2.8*i,2.4,.3),(.5,.4,.05),8,uv=(.4,.1,.3)) for i in range(2)]; return s
@bld('gate',1)
def gate(l):
    s=Set()
    for x in(-2.7,2.7): [s.add(UB+'Straight',x+a,y,b,r,(.5,1,1) if r%180==0 else (.6,1,1)) for y in(0,) for a,b,r in((0,.5,0),(0,-.5,180),(.5,0,90),(-.5,0,-90))]; s.add('Roof_Tower_RoundTiles',x,3.05,0,0,(.33,.42,.33),t=900); s.add('Lantern_Wall',x*.8,1.4,.55,0,.9,t=700)
    s.beam((-2.4,3.6,0),(2.4,3.6,0),.16); s.beam((-2.4,3.15,0),(2.4,3.15,0),.1); [s.add('Banner_2_Cloth',x,3.5,.2,0,.9,(.9,.55,.55)) for x in(-.9,.9)]
    for sd in(1,-1): t=Set(); [t.box((.22+.42*i,1.35,0),(.2,1.35,.07),0,uv=(.4,.0,.3)) for i in range(5)]; [t.box((1.05,y,.08),(1.05,.09,.03),8,uv=(.4,.1,.2)) for y in(.6,2.1)]; s.put(t,sd*2.15,0,0,(-68 if sd<0 else 180+68))
    return s
@bld('b_watchtower')
def b_tower(l):
    s=Set(); H=3.4+1.2*l; [s.beam((x*1.5,0,z*1.5),(x*1.05,H,z*1.05),.12) for x in(1,-1) for z in(1,-1)]
    for i in range(1+l): y0=H*i/(1+l); y1=H*(i+1)/(1+l); q=lambda y:1.5-.45*y/H; [(s.beam((-q(y0),y0,z*q(y0)),(q(y1),y1,z*q(y1)),.055),s.beam((z*q(y0),y0,q(y0)),(z*q(y1),y1,-q(y1)),.055)) for z in(1,-1)]
    s.add('Floor_WoodDark',0,H,0,0,1.45); [s.add('Prop_WoodenFence_Single',x,H,z,r,(1.4,1.1,1)) for x,z,r in((0,1.35,0),(0,-1.35,180),(1.35,0,90),(-1.35,0,-90))]; [s.beam((x*1.2,H,z*1.2),(x*1.2,H+2.,z*1.2),.07) for x in(1,-1) for z in(1,-1)]; s.add('Roof_Tower_RoundTiles',0,H+1.95,0,0,(.58,.42,.58),t=1300); s.add('Lantern_Wall',0,H+.2,1.35,0,1.,t=700); s.beam((.35,0,2.),(.35,H,1.4),.04); s.beam((-.35,0,2.),(-.35,H,1.4),.04); [s.beam((-.35,H*i/9,2.-.6*i/9),(.35,H*i/9,2.-.6*i/9),.03) for i in range(1,9)]; return s
@bld('b_kennel')
def b_kennel(l):
    s=Set(); [s.add(PL+'WoodGrid',x,0,-1.2,180,(1,.72,1),(.75,.66,.56)) for x in(-1,1)]; [s.add(PL+'Straight',x,0,-.2,r,(1,.72,1),(.75,.66,.56)) for x,r in((2,90),(-2,-90))]; [s.beam((x,0,.8),(x,2.3,.8),.08) for x in(-2,0,2)]
    for i in range(6): s.box((-2.05+.82*i,2.5,-.2),(.4,.045,1.45),0,rot=(8,0,0),tint=(.75,.75,.82),uv=(.4,.36,.26))
    [s.add('Prop_WoodenFence_Single',x,0,1.2,0,(1,1,1)) for x in(-1.9,1.9)[:l]]; [s.box((r_,.06,q),(.7,.07,.5),7,tint=(1.3,1.1,.6),uv=(.5,.0,.1)) for r_,q in((-1,-.3),(1,-.3))]; return at(s,[('Bucket_Wooden_1',.2,0,1.1),('Bag',-2.5,0,.6,0,.9),('Barrel',2.6,0,.3)][:l])
def ruined(w,keep,seed=1):
    r=np.random.default_rng(seed); s=Set()
    for n,x,z,ry,h in keep: s.add(UB+n,x,0,z,ry,(1,h,1),(.8,.82,.88))
    for i in range(16): a=r.uniform(0,6.3); d=r.uniform(.6,w); s.add(f'Prop_Brick{1+i%4}',d*math.cos(a),.08,d*math.sin(a),r.uniform(0,360),r.uniform(1.,1.8))
    return s
@bld('b_ruin',1)
def b_ruin(l): s=ruined(2.6,[('Window_Wide_Flat',-1,-2,180,.9),('Straight',1,-2,180,.5),('Straight',-2,-1,-90,1.),('Door_Flat',-2+1,2,0,.75),('Straight',2,-1,90,.35)]); [s.beam((-1.8+1.3*i,.1,-1.2),(-1.2+1.4*i,2.4 if i<1 else .3,1.),.09,13) for i in range(3)]; s.add('Prop_Vine5',-2.1,2.4,-.6,-90,tint=(.5,.6,.4)); return s
@bld('ruin',1)
def ruin(l): s=ruined(3.,[('Window_Thin_Round',-2,0,0,1.2),('Straight',0,0,0,.75),('Straight',2,0,0,.4),('Straight',-3,-1+2,90,.9)],3); s.add('Prop_Vine1',-1.6,2.6,.14,0,tint=(.5,.6,.4)); s.add('Rock_Medium_1',2.6,0,.9,40,.35); return s
@bld('cabin',1)
def cabin(l): s=house(4,4,1,'DW','','ST',base=PL,plaster=(.62,.56,.50),roof=(.7,.78,.72),shut=True,chim=(1.2,-1.),vine=True); return at(s,[('Barrel',2.5,0,1.4),('Prop_Crate',-2.7,0,1.6,20,.7)]).scale(.82)
@bld('hut_burnt',1)
def hut(l): return ruined(2.6,[('Window_Wide_Flat',-1,-2,180,.9),('Straight',1,-2,180,.6),('Straight',-2,1,-90,.8)],7)
def simple(n,items,**k):
    def f(l): return at(Set(),items)
    B[n]=(f,1)
simple('barrel',[('Barrel',0,0,0,0,1.1,500)]); simple('crate',[('Prop_Crate',0,0,0,0,.72)]); simple('bucket',[('Bucket_Wooden_1',0,0,0,0,1.3,400)]); simple('fence',[('Prop_WoodenFence_Single',0,0,0,0,(1.5,1.3,1.2))]); simple('chest',[('Chest_Wood',0,0,0,0,1.2,1500)]); simple('dummy',[('Dummy',0,0,0,0,1.05,1500)]); simple('f_bed',[('Bed_Twin1',0,.1,0,0,.95,1200)]); simple('f_chest',[('Chest_Wood',0,0,0,0,1.,1200)]); simple('f_shelf',[('Bookcase_2',0,0,0,0,(1.1,.9,1.),1500)]); simple('f_table',[('Table_Large',0,0,0,0,.75,800),('Stool',.2,0,.8),('CandleStick_Triple',0,.6,0,0,.8,700),('Chalice',.55,.6,.1),('Table_Plate',-.5,.62,0)]); simple('f_weapons',[('WeaponStand',0,0,0,0,1.3,1500),('Shield_Wooden',.0,1.35,.1,0,1.,600)]); simple('f_stand',[('Dummy',0,0,0,0,1.,1300)])
@bld('cart',1)
def cart(l): return at(Set().add('Prop_Wagon',0,0,1.6,180,.8),[('Bag',.3,.75,.6,20,.7,400),('Crate_Wooden',-.3,.75,-.3,10,.6,500)])
@bld('camp',1)
def camp(l):
    s=Set() # a hide tent and a cold supper
    for sd in(1,-1): s.box((sd*.72-.0,.86,-1.3),(.045,1.18,1.45),9,rot=(0,0,sd*38),tint=(.72,.62,.52),uv=(.18,.02,.3))
    [s.beam((x,0,z),(-x*.12,1.95,z),.045) for x in(1.5,-1.5) for z in(.2,-2.75)]; s.beam((0,1.82,.35),(0,1.82,-2.9),.04)
    for i in range(8): a=i*45; p=RY(a)@np.array([0,0,.5]); s.add(f'Prop_Brick{1+i%4}',p[0],.07,p[2]+1.4,a,.9)
    [s.beam((.35*math.cos(i*2.1),.08,1.4+.35*math.sin(i*2.1)),(-.3*math.cos(i*2.1),.18,1.4-.3*math.sin(i*2.1)),.05,13) for i in range(3)]; return at(s,[('Stool',1.3,0,1.5),('Pot_1',-.9,0,1.9,0,1.,400),('Bag',-1.5,0,.6,0,.7,400)])
@bld('lamp',1)
def lamp(l): s=Set(); s.beam((0,0,0),(0,2.6,0),.055); s.beam((0,2.5,0),(.62,2.5,0),.04); s.beam((0,2.1,0),(.4,2.5,0),.03); s.box((0,.12,0),(.14,.12,.14),4,uv=(.5,.32,.24)); lantern_(s,.62,2.15,0); return s
def lantern_(s,x,y,z,k=1.): [s.beam((x+a*.09*k,y,z+b*.09*k),(x+a*.09*k,y+.24*k,z+b*.09*k),.012*k,8,uv=(.3,.2,.1)) for a in(1,-1) for b in(1,-1)]; s.box((x,y+.12*k,z),(.07*k,.1*k,.07*k),12,em=1.); s.box((x,y-.01,z),(.11*k,.015,.11*k),8,uv=(.3,.2,.1)); s.box((x,y+.25*k,z),(.12*k,.015,.12*k),8,uv=(.3,.2,.1)); s.box((x,y+.29*k,z),(.06*k,.03,.06*k),8,uv=(.3,.2,.1)); return s
@bld('lantern',1)
def lantern(l): return lantern_(Set(),0,.02,0,1.7)
@bld('pillar',1)
def pillar(l):
    s=Set(); r=np.random.default_rng(6); s.box((0,.15,0),(.55,.17,.55),4,uv=(.5,.32,.24))
    for i in range(6): s.box((r.uniform(-.02,.02),.55+.5*i,r.uniform(-.02,.02)),(.33-.012*i,.245,.33-.012*i),4,rot=(0,r.uniform(-7,7),0),uv=(.6,.32,.24),tint=(1+.06*(i%2),)*3)
    s.box((.05,3.45,.02),(.36,.12,.34),4,rot=(6,12,-7),uv=(.5,.32,.24)); s.add('Prop_Vine2',-.1,2.7,.34,0,.8,(.5,.6,.4)); [s.add(f'Prop_Brick{1+i}',1.+.2*i,.1,.5-.4*i,i*50,1.8) for i in range(3)]; return s
@bld('board',1)
def board(l): s=Set(); [s.beam((x,0,0),(x,2.7,0),.09) for x in(-1.5,1.5)]; [s.box((0,1.+.36*i,0),(1.6,.17,.05),0,uv=(.35,.36,.24)) for i in range(4)]; s.add('Roof_Wooden_2x1',0,2.35,0,0,(1.7,.8,.5),(.86,.86,.95)); s.add('Roof_Wooden_2x1',0,2.35,0,180,(1.7,.8,.5),(.86,.86,.95)); r=np.random.default_rng(2); [s.box((-1.1+.55*i,1.45+.35*(i%2),.07),(.17,.22,.006),1,rot=(0,0,r.uniform(-9,9)),tint=(1.25,1.2,1.05),uv=(.5,.1,.3)) for i in range(5)]; return s
@bld('f_hearth',1)
def hearth(l): s=Set(); [s.box((x,.75,0),(.28,.75,.42),2,uv=(.5,0,0)) for x in(-.92,.92)]; s.box((0,1.6,.04),(1.28,.13,.5),4,uv=(.5,.32,.24)); s.box((0,2.4,-.1),(.7,.7,.32),2,uv=(.5,0,0)); s.box((0,.06,.05),(1.2,.06,.55),4,uv=(.5,.32,.24)); s.box((0,.7,-.36),(.7,.7,.06),13,tint=(.25,.2,.2)); [s.beam((-.4,.18+.1*i,.0+.1*i),(.4,.2+.08*i,.1-.12*i),.07,13) for i in range(3)]; s.box((0,.24,.05),(.34,.09,.16),12,em=1.); return at(s,[('CandleStick',.8,1.73,.1),('Vase_4',-.8,1.73,.1,0,.6)])
@bld('cage',1)
def cage(l): s=Set(); s.add('Cage_Small',0,0,0,0,(2.,2.6,2.),t=1500); return s
@bld('f_rug',1)
def rug(l): return Set().box((0,.02,0),(1.5,.02,1.),9,tint=(1.1,.5,.45),uv=(.3,.02,.3))
# --- what grows
def leafy(P,Ly): return np.where(np.isin(Ly,[11,16,17,18,19,20,21]),np.clip(P[:,1]/6,.12,1.),0.)
def cards(n,keep,grow,seed=1):
    """fewer leaves, each a bit larger"""
    out=[]; r=np.random.default_rng(seed)
    for P,N,U,I,m in part(n):
        if not m.startswith('Leaves'): out.append((P,N,U,I,m)); continue
        T=I.reshape(-1,3); from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components; g=coo_matrix((np.ones(len(T)*2),(np.r_[T[:,0],T[:,1]],np.r_[T[:,1],T[:,2]])),(len(P),len(P))); k,lb=connected_components(g,False); ok=r.random(k)<keep; P=P.copy(); c=np.stack([np.bincount(lb,P[:,i],k) for i in range(3)],1)/np.bincount(lb,minlength=k)[:,None]; P=c[lb]+(P-c[lb])*grow; T=T[ok[lb[T[:,0]]]]; u,inv=np.unique(T,return_inverse=True); out.append((P[u],N[u],U[u],inv.ravel(),m))
    return out
def tree(n,bark,keep,grow,sc,leaf=(1,1,1),bt=(1,1,1),bare=False,hang=0):
    s=Set(); L0=_lod.get((n,bark)) or lod(n,int(sum(len(p[3])//3 for p in part(n)) and bark*sum(len(p[3])//3 for p in part(n))/max(1,sum(len(p[3])//3 for p in part(n) if not p[4].startswith('Leaves')))) if any(p[4].startswith('Leaves') for p in part(n)) else bark); lv=cards(n,keep,grow); r=np.random.default_rng(5)
    for q in [p for p in L0 if not p[4].startswith('Leaves')]+([] if bare else [p for p in lv if p[4].startswith('Leaves')]):
        P,N,U,I,m=q; l=MAT[m]; c=np.tile(np.array(leaf if l>15 else bt,float),(len(P),1)); 
        if l>15: h=(P[:,1]-P[:,1].min())/(np.ptp(P[:,1])+1e-6); d=np.linalg.norm(P[:,[0,2]],axis=1); d/=d.max(); c*=(.42+.40*h+.30*d)[:,None]
        s.p.append([P*sc,N,U,I,np.full(len(P),l),c,np.zeros(len(P)),np.zeros(len(P))])
    if hang: # moss trailing from the boughs
        A=np.concatenate([p[0] for p in s.p]); A=A[(A[:,1]>2.2)]; A=A[r.choice(len(A),hang)]
        for a in A: s.add('Prop_Vine1' if r.random()<.5 else 'Prop_Vine2',a[0],a[1]-.1,a[2],r.uniform(0,360),(.7,r.uniform(.7,1.15),.7),(.40,.50,.34))
    return s
PINE=(.30,.44,.38)
TREES={'pine0':lambda:tree('Pine_1',420,.62,1.3,1.12,PINE),'pine1':lambda:tree('Pine_4',420,.62,1.3,.95,(.26,.40,.40)),'pine2':lambda:tree('Pine_5',300,.9,1.15,1.0,(.34,.44,.32)),'willow0':lambda:tree('TwistedTree_1',760,.12,2.0,.40,(.36,.42,.24),hang=16),'willow1':lambda:tree('TwistedTree_3',760,.12,2.0,.42,(.30,.40,.28),hang=16),'willow2':lambda:tree('DeadTree_4',620,1,1,.52,bt=(.8,.9,.75),hang=18),'ash0':lambda:tree('DeadTree_1',640,1,1,.62,bt=(.62,.54,.54)),'ash1':lambda:tree('DeadTree_3',640,1,1,.50,bt=(.66,.58,.56)),'ash2':lambda:tree('TwistedTree_2',760,.05,2.2,.36,(.62,.22,.12),bt=(.6,.52,.52))}
def grow(n):
    s=Set()
    if n in TREES: return TREES[n]()
    if n=='bush': s.p=[]; [s.p.append([P*.72,N,U,I,np.full(len(P),MAT[m]),np.tile([.30,.36,.24],(len(P),1))*(.5+.6*np.clip(P[:,1:2],0,1)),np.zeros(len(P)),np.zeros(len(P))]) for P,N,U,I,m in cards('Bush_Common',.4,1.45)]
    if n=='berries': grow_=grow('bush'); s=grow_; r=np.random.default_rng(2); [s.box((.6*math.sin(i*2.4)*(.6+.4*(i%3)/2),.35+.6*((i*7)%10)/10,.6*math.cos(i*2.4)*(.6+.4*(i%3)/2)),(.05,.05,.05),21,rot=(30,40,20),tint=(.9,.10,.10),em=.25,uv=(.1,.05,.02)) for i in range(16)]
    if n=='fern': s.add('Fern_1',0,0,0,0,.62,(.62,.70,.55))
    if n=='grass': s.add('Grass_Common_Short',0,0,0,0,(.95,.62,.95),(.30,.33,.20),t=60)
    if n=='grass1': s.add('Grass_Wispy_Short',0,0,0,0,(.8,.7,.8),(.36,.36,.22),t=110)
    if n=='flowers': s.add('Flower_3_Group',0,0,0,0,.42,(.8,.8,.95),t=260)
    if n=='herbs': s.add('Flower_4_Group',0,0,0,0,.42,(.9,.9,1.),t=700)
    if n=='mushroom': s.add('Mushroom_Common',0,0,0,0,1.5,t=500); s.add('Mushroom_Laetiporus',.5,0,.3,60,.6,t=500)
    if n=='seeds': s.add('Bag',0,0,0,0,.9,t=600)
    if n[:4]=='rock': i=int(n[4]); s.add(f'Rock_Medium_{1+i%3}',0,-.12,0,[0,70,20,200][i],([.42,.34,.62],[.5,.24,.6],[.95,.75,.8],[.9,.85,.72])[i],(1,1,1))
    if n=='stone': [s.add(f'Rock_Medium_{1+i}',.35*math.sin(i*2.1),-.05,.35*math.cos(i*2.1),i*80,.26) for i in range(3)]
    if n=='pebbles': [s.add(f'Pebble_Round_{1+i}',.7*math.sin(i*2.4),0,.7*math.cos(i*2.4),i*70,1.2,(.8,.8,.88),t=40) for i in range(5)]
    if n=='flags': s.add('RockPath_Round_Small_1',0,-.02,0,0,1.2,(.8,.8,.88),t=260)
    return s
GROW=[*TREES,'bush','berries','fern','grass','grass1','flowers','herbs','mushroom','seeds','rock0','rock1','rock2','rock3','stone','pebbles','flags']
def make(n):
    if n in GROW: grow(n).write(n,ao=n[:4] in('rock','ston','mush') or n in('flags','pebbles') or n[:3]=='ash',sway=leafy,dist=.8); return
    f,lv=B[n]; [f(l).write(n if l==1 else f'{n}{l}',sway=leafy) for l in range(1,lv+1)]
if __name__=='__main__':
    a=sys.argv[1:]
    if 'tex' in a: a.remove('tex'); tex()
    for n in a or [*GROW,*B]: make(n)
