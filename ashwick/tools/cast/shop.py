"""The workshop: dresses a body in Blender (bpy), simulates cloth, grows hair, bakes painted textures from a dense mesh onto a light one."""
import bpy, bmesh, numpy as np, math, os, json, struct
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import body as B, motion as M
def hx(h): c=np.array([int(h[i:i+2],16)/255 for i in(0,2,4)]); return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
def link(o): bpy.context.scene.collection.objects.link(o); return o
def only(*obs):
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in obs]; bpy.context.view_layer.objects.active=obs[-1]
def apply(o,t,**k):
    m=o.modifiers.new('m',t); [setattr(m,a,b) for a,b in k.items()]; only(o); bpy.ops.object.modifier_apply(modifier=m.name)
def co(o): v=np.empty(len(o.data.vertices)*3); o.data.vertices.foreach_get('co',v); return v.reshape(-1,3)
def setco(o,v): o.data.vertices.foreach_set('co',v.ravel()); o.data.update()
def nrm(o): v=np.empty(len(o.data.vertices)*3); o.data.vertices.foreach_get('normal',v); return v.reshape(-1,3)
def smooth(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
class Shop:
    def __init__(s,name,spec):
        bpy.ops.wm.read_factory_settings(use_empty=True); s.n=name; s.sp=spec; s.parts=[]; s.mats={}; s.sc=bpy.context.scene; s.sc.gravity=(0,-9.8,0); s.rng=np.random.default_rng(spec.get('seed',7))
        V=B.shape(**spec['body']); F,G=B.base()[1:]; bi=sorted({i for f,g in zip(F,G) if g=='body' for i in f}); lo,hi=V[bi,1].min(),V[bi,1].max(); k=spec.get('height',1.85)/(hi-lo); V=(V-[0,lo,0])*k; s.k=k; hs=spec.get('head',1.12)
        J=B.joints(V); W=B.weights(); w=W['head'][:,None]; h=J['head'][0]; V=V+w*(V-h)*(hs-1)
        for sd in 'LR': # hands a touch larger, so they read from the camera
            w=sum(W[b+sd] for b in('hand','fing1','fing2','thumb'))[:,None]; V=V+w*(V-J['hand'+sd][0])*(spec.get('hand',1.1)-1)
        s.J=J=B.joints(V); s.V=V; s.W=W; s.F=F; s.G=G
        for sd in 'LR':
            a=J['hand'+sd][0]; f=J['fing1'+sd][0]; z=J['_ix'+sd][0]-J['_pk'+sd][0]; z/=np.linalg.norm(z); y=a-f; y-=z*(y@z); y/=np.linalg.norm(y); x=np.cross(y,z); palm=np.cross(z,y)*(1 if sd=='R' else -1); s.grip=getattr(s,'grip',{}); s.grip[sd]=(f+(a-f)*.12+palm*.035*0+np.array([0,-.03,0])*0,np.stack([x,y,z],1))
        s.body=s.pick(lambda f,g:g=='body','body'); s.bvh=BVHTree.FromObject(s.body,bpy.context.evaluated_depsgraph_get())
    def _ray(s,o,d): h=s.bvh.ray_cast(Vector(o),Vector(d),3.)[0]; return h
    def zf(s,y,x=0.): h=s._ray((x,y,2),(0,0,-1)); return h.z if h else .1
    def zb(s,y,x=0.): h=s._ray((x,y,-2),(0,0,1)); return h.z if h else -.1
    def xs(s,y,z=0.): h=s._ray((.62,y,z),(-1,0,0)); return h.x if h else .15
    # --- meshes
    def mesh(s,name,V,F,W=None,mat=None):
        m=bpy.data.meshes.new(name); m.from_pydata([tuple(v) for v in V],[],[tuple(f) for f in F]); m.update(); o=link(bpy.data.objects.new(name,m)); m.polygons.foreach_set('use_smooth',[True]*len(m.polygons))
        if isinstance(W,str): W={W:np.ones(len(V))}
        for b,x in (W or {}).items():
            i=np.nonzero(x>.004)[0]
            if len(i)==0: continue
            g=o.vertex_groups.new(name=b); [g.add([int(j)],float(x[j]),'REPLACE') for j in i]
        o['mat']=mat or 'cloth'; return o
    def pick(s,pred,name,mat='skin'):
        """faces of the base mesh by pred(face, group)"""
        fs=[f for f,g in zip(s.F,s.G) if pred(f,g)]; ix=np.array(sorted({i for f in fs for i in f})); mp={int(i):k for k,i in enumerate(ix)}; o=s.mesh(name,s.V[ix],[[mp[i] for i in f] for f in fs],{b:w[ix] for b,w in s.W.items()},mat); o['src']=ix.tolist(); return o
    def add(s,o,mat=None,tris=1000,sub=2,col=None):
        """a finished piece. sub: subdivisions for the dense version; col(P,N)->(rgb,amount) paints on it"""
        if mat: o['mat']=mat
        if sub: apply(o,'SUBSURF',levels=sub,render_levels=sub)
        s.paint(o,col); o['tris']=tris; s.parts.append(o); return o
    def paint(s,o,col):
        P=co(o); a=o.data.color_attributes.new('pc','FLOAT_COLOR','POINT'); c=np.zeros((len(P),4),np.float32)
        if col is not None: r,m=col(P,nrm(o)); c[:,:3]=r; c[:,3]=m
        a.data.foreach_set('color',c.ravel())
    # --- clothing
    def shell(s,pred,off=.012,mat='cloth',tris=900,thick=.008,sub=1,src='body',ease=4,col=None,puff=None,keep=False):
        """cloth cut from the body's own surface, let out by off, with a real hem"""
        if not hasattr(s,'fw'): s.fw={b:np.array([w[f].mean() for f in s.F]) for b,w in s.W.items()}; s.fc=np.array([s.V[f].mean(0) for f in s.F])
        arm=sum(s.fw[b+x] for b in('hand','fing1','fing2','thumb','fore') for x in 'LR'); two=pred.__code__.co_argcount>1; ok={id(f) for i,(f,g) in enumerate(zip(s.F,s.G)) if g==src and (arm[i]<.4 or two) and (pred(s.fc[i],{b:w[i] for b,w in s.fw.items()}) if two else pred(s.fc[i]))}
        o=s.pick(lambda f,g:id(f) in ok,'shell',mat); n=nrm(o); P=co(o); d=np.full(len(P),off)
        if puff is not None: d=d+puff(P)
        setco(o,P+n*d[:,None])
        if ease: apply(o,'SMOOTH',factor=.5,iterations=ease)
        P=co(o); s.out(P,min(off,.01)*.8); setco(o,P); s.lay(o); apply(o,'SOLIDIFY',thickness=thick,offset=1.,use_even_offset=False)
        if keep: return o
        s.add(o,mat,tris,sub,col); s.wear(o); return o
    def lay(s,o,e=.007):
        """nothing worn over something else may sink into it"""
        P=co(o); dg=bpy.context.evaluated_depsgraph_get()
        for q in getattr(s,'worn',[]):
            b=q[1] or BVHTree.FromObject(q[0],dg); q[1]=b
            for i,p in enumerate(P):
                h,n,_,d=b.find_nearest(Vector(p),.07)
                if h is None: continue
                g=(Vector(p)-h).dot(n)
                if g<e and (d<.028 or g<0) and n.dot(h-Vector((0,h.y,0)))>-.02: P[i]=np.array(h+n*e)
        setco(o,P)
    def wear(s,o): s.worn=getattr(s,'worn',[]); s.worn.append([o,None])
    def out(s,P,e,bvh=None):
        for i,p in enumerate(P):
            q,n,_,d=(bvh or s.bvh).find_nearest(Vector(p))
            if q is None: continue
            t=(Vector(p)-q).dot(n)
            if t<e and d<.2: P[i]=np.array(q+n*e)
    def sim(s,o,pin,frames=45,over=(),mass=.35,stiff=6,bend=.6,shrink=0.,gap=.008):
        """hang a piece of cloth on the body. pin: vertex weights that hold"""
        g=o.vertex_groups.new(name='_pin'); [g.add([i],float(w),'REPLACE') for i,w in enumerate(pin) if w>0]
        for c in(s.body,*over):
            if not any(m.type=='COLLISION' for m in c.modifiers): c.modifiers.new('c','COLLISION'); c.collision.thickness_outer=gap; c.collision.cloth_friction=8
        m=o.modifiers.new('cloth','CLOTH'); q=m.settings; q.vertex_group_mass='_pin'; q.mass=mass; q.tension_stiffness=q.compression_stiffness=stiff*3; q.shear_stiffness=stiff; q.bending_stiffness=bend; q.quality=6; q.shrink_min=shrink; m.collision_settings.distance_min=gap; m.collision_settings.collision_quality=3; m.collision_settings.use_self_collision=False; m.point_cache.frame_end=frames+2
        for f in range(1,frames+1): s.sc.frame_set(f)
        only(o); bpy.ops.object.modifier_apply(modifier=m.name); o.vertex_groups.remove(o.vertex_groups['_pin']); s.sc.frame_set(1); return o
    def skirt(s,top,bot,flare=1.25,off=.02,mat='cloth',tris=1100,thick=.008,folds=9,torn=0.,sub=1,over=(),col=None,front=None,sim=True,legs=.65,wave=.02):
        """a tube from height top to bot, gathered at the waist and left to fall"""
        nr=max(8,int((top-bot)/.035)); na=72; V=[];ring=[]
        base=[]
        for a in np.arange(na)*2*np.pi/na:
            d=np.array([math.sin(a),0,math.cos(a)]); h=s.bvh.ray_cast(Vector((0,top,0)),Vector(d),.45)[0]; base.append(max(.09,np.hypot(h.x,h.z)) if h else .16)
        base=np.array(base); base=np.array([base.take(range(i-3,i+4),mode='wrap').mean() for i in range(na)])
        for r in range(nr):
            t=r/(nr-1); y=top+(bot-top)*t
            for i in range(na):
                a=i*2*np.pi/na; w=1+(flare-1)*t+wave*t*math.sin(folds*a+1.3)/.2; q=(base[i]+off)*w; yy=y-(torn*t**6*(.5+.5*math.sin(i*2.7)+.6*math.sin(i*1.1+2)) if torn else 0)*-1; V.append([math.sin(a)*q,yy,math.cos(a)*q])
        F=[[r*na+i,(r+1)*na+i,(r+1)*na+(i+1)%na,r*na+(i+1)%na] for r in range(nr-1) for i in range(na)]; V=np.array(V)
        if front is not None: F=[f for f in F if front(V[f].mean(0))]
        ix=sorted({i for f in F for i in f}); mp={i:k for k,i in enumerate(ix)}; V=V[ix]; F=[[mp[i] for i in f] for f in F]
        o=s.mesh('skirt',V,F,None,mat)
        if sim: s.sim(o,np.where(V[:,1]>top-.03,1.,0.),over=over)
        s.lay(o); P=co(o); t=np.clip((top-P[:,1])/(s.J['thighL'][0][1]-s.J['shinL'][0][1]+.05),0,None); lw=smooth(-.09,.09,P[:,0]); g=smooth(.05,.6,t)*legs; kn=smooth(1.05,1.5,t)*.75
        fb=smooth(.0,.9,t)*.55; fr=smooth(-.12,.12,P[:,2])
        W={'hips':1-g-(1-g)*fb,'thighL':g*lw*(1-kn),'thighR':g*(1-lw)*(1-kn),'shinL':g*lw*kn,'shinR':g*(1-lw)*kn,'skirtF':(1-g)*fb*fr,'skirtB':(1-g)*fb*(1-fr)}
        for b,x in W.items():
            q=o.vertex_groups.new(name=b); [q.add([i],float(v),'REPLACE') for i,v in enumerate(x) if v>.004]
        apply(o,'SOLIDIFY',thickness=thick,offset=0.,use_even_offset=False); return s.add(o,mat,tris,sub,col)
    def cape(s,w0=.2,w1=.5,bot=.15,top=None,mat='cape',tris=1100,torn=.06,wrap=1.,sub=1,over=(),col=None,z=0.):
        """hung from the shoulders, open in front"""
        J=s.J; top=top or J['neck'][0][1]-.02; na=46; nr=max(12,int((top-bot)/.04)); V=[]
        for r in range(nr):
            t=r/(nr-1)
            for i in range(na):
                u=i/(na-1)*2-1; a=np.pi+u*np.pi*.62*wrap; sh=smooth(0,.16,np.array(t)); rx=w0*(.55+.45*sh)+(w1-w0)*t**1.2; rz=.13+.10*t+.03*sh
                V.append([math.sin(a)*rx,top-.12*sh*abs(math.sin(a))**2-(top-bot)*t*.97+(torn*t**5*(math.sin(i*2.1)+math.sin(i*.9+1))*.7),math.cos(a)*rz-.03+z+.012*math.sin(i*1.1)*t])
        V=np.array(V); s.out(V,.03); F=[[r*na+i,r*na+i+1,(r+1)*na+i+1,(r+1)*na+i] for r in range(nr-1) for i in range(na-1)]; o=s.mesh('cape',V,F,None,mat); s.sim(o,np.repeat(np.linspace(0,1,nr)<.09,na).astype(float),over=over,frames=50)
        s.lay(o,.012); P=co(o); t=np.clip((top-P[:,1])/(top-bot),0,1); c=[smooth(.02,.2,t)]; a=c[0]; k1=smooth(.3,.6,t); k2=smooth(.6,.95,t); up=(1-a); arm=smooth(.12,.24,np.abs(P[:,0]))*up*.55; W={'chest':up-arm,'clavL':arm*(P[:,0]>0),'clavR':arm*(P[:,0]<=0),'cape1':a*(1-k1),'cape2':a*k1*(1-k2),'cape3':a*k1*k2}
        for b,x in W.items():
            q=o.vertex_groups.new(name=b); [q.add([i],float(v),'REPLACE') for i,v in enumerate(x) if v>.004]
        apply(o,'SOLIDIFY',thickness=.008,offset=0.); return s.add(o,mat,tris,sub,col)
    # --- hair, fur, prims
    def tube(s,pts,rad,flat=.5,n=6,twist=0.,nor=None):
        P=np.array(pts); T=np.gradient(P,axis=0); T/=np.linalg.norm(T,axis=1,keepdims=True)+1e-9; V=[];F=[]; up=np.array(nor if nor is not None else [0,0,1.])
        for i in range(len(P)):
            x=np.cross(up,T[i]); x/=np.linalg.norm(x)+1e-9; y=np.cross(T[i],x); up=y
            for k in range(n): a=k*2*np.pi/n+twist*i; V.append(P[i]+rad[i]*(x*math.cos(a)+y*math.sin(a)*flat))
        for i in range(len(P)-1): F+=[[i*n+k,i*n+(k+1)%n,(i+1)*n+(k+1)%n,(i+1)*n+k] for k in range(n)]
        F+=[list(range(n))[::-1],[(len(P)-1)*n+k for k in range(n)]]; return V,F
    def strands(s,roots,comb,length=.3,rad=.018,mat='hair',tris=2500,steps=9,grav=.16,lift=.012,flat=.4,curl=.0,bone=None,jit=.25,over=None,taper=None,sub=1,col=None,clear=.0):
        """tapered locks. roots: (points, normals); comb(p,n)->direction; bone(p,t)->{bone:w} per ring"""
        R,N=roots; AV=[];AF=[];AW={}; rg=s.rng; bv=over or s.bvh; taper=taper or (lambda t:math.sin(math.pi*min(1,.28+t*.72))**.7*(1 if t<.98 else .15)+.05); BP=[]
        for r,(p,n) in enumerate(zip(R,N)):
            L=length(p) if callable(length) else length; L*=rg.uniform(1-jit,1+jit); d=np.array(comb(p,n),float); d/=np.linalg.norm(d)+1e-9; q=p.copy(); st=L/steps; pts=[p-n*.006]; ph=rg.uniform(0,6.28); up=n
            for i in range(steps):
                d=d+np.array([0,-grav,0])*(i>0)+rg.normal(0,.04,3); d/=np.linalg.norm(d); q=q+d*st+(np.array([math.sin(ph+i*1.3),0,math.cos(ph+i*1.3)])*curl if curl else 0)
                h,hn,_,ds=bv.find_nearest(Vector(q))
                if h is not None:
                    e=lift+rad*.45+clear; g=(Vector(q)-h).dot(hn)
                    if g<e and ds<.15: q=np.array(h+hn*e); d=d-np.array(hn)*min(0,d@np.array(hn)); d/=np.linalg.norm(d)+1e-9
                pts.append(q.copy())
            rr=rad*rg.uniform(.7,1.25); v,f=s.tube(pts,[rr*taper(i/steps) for i in range(steps+1)],flat,6,nor=up); b=len(AV); AV+=v; AF+=[[b+x for x in g] for g in f]; BP+=[(pts[i//6],(i//6)/steps) for i in range(len(v))]
        AV=np.array(AV)
        for i,(p,t) in enumerate(BP):
            for k,w in (bone(p,t) if callable(bone) else {bone or 'head':1.}).items(): AW.setdefault(k,np.zeros(len(AV)))[i]=w
        o=s.mesh('strands',AV,AF,AW,mat); o['strand']=1; return s.add(o,mat,tris,sub,col)
    def scatter(s,pred,n,o=None,seed=0):
        """n even points on the body (or a part) where pred(P,N) holds"""
        o=o or s.body; P=co(o); N=nrm(o); m=o.data; m.calc_loop_triangles(); T=np.array([t.vertices[:] for t in m.loop_triangles]); A=np.linalg.norm(np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]),axis=1); c=P[T].mean(1); ok=pred(c,N[T].mean(1)); A=A*ok; r=np.random.default_rng(seed+5); t=T[r.choice(len(T),n*14,p=A/A.sum())]; u=r.uniform(0,1,(len(t),2)); u=np.where(u.sum(1,keepdims=True)>1,1-u,u); w=np.c_[1-u.sum(1),u][:,:,None]; Q=(P[t]*w).sum(1); NN=(N[t]*w).sum(1); NN/=np.linalg.norm(NN,axis=1,keepdims=True)+1e-9
        k=[0]; d=np.linalg.norm(Q-Q[0],axis=1) # farthest point sampling
        for _ in range(n-1): j=int(d.argmax()); k.append(j); d=np.minimum(d,np.linalg.norm(Q-Q[j],axis=1))
        return Q[k],NN[k]
    def prim(s,kind,c,size,bone,mat,rot=(0,0,0),tris=120,bev=.15,sub=0,mirror=False,col=None,disp=0.,seg=24):
        """box, cyl, ball, cone, ring at c, bound to one bone (or the skin nearest to it when bone is None)"""
        bpy.ops.object.select_all(action='DESELECT')
        if kind=='box': bpy.ops.mesh.primitive_cube_add(size=2)
        elif kind=='cyl': bpy.ops.mesh.primitive_cylinder_add(radius=1,depth=2,vertices=seg)
        elif kind=='cone': bpy.ops.mesh.primitive_cone_add(radius1=1,radius2=.08,depth=2,vertices=seg)
        elif kind=='ring': bpy.ops.mesh.primitive_torus_add(major_radius=1,minor_radius=.16,major_segments=seg*2,minor_segments=10)
        else: bpy.ops.mesh.primitive_uv_sphere_add(radius=1,segments=seg,ring_count=16)
        o=bpy.context.object; P=co(o)
        if kind in('cyl','cone','ring'): P=P[:,[0,2,1]]*[1,1,-1]
        P=P*np.array(size); setco(o,P)
        if bev and kind in('box','cyl'): apply(o,'BEVEL',width=min(size)*bev,segments=3,limit_method='ANGLE')
        if disp: apply(o,'SUBSURF',levels=3,render_levels=3,subdivision_type='SIMPLE'); P=co(o); n=nrm(o); f=1/max(size); setco(o,P+n*(disp*(np.sin(P[:,0]*f*5+1)*np.sin(P[:,1]*f*4+2)*np.sin(P[:,2]*f*6)+.4*np.sin(P[:,0]*f*13)*np.sin(P[:,1]*f*11+P[:,2]*f*9)))[:,None])
        P=co(o)@M.euler(rot).T+np.array(c); setco(o,P); o.data.polygons.foreach_set('use_smooth',[True]*len(o.data.polygons)); s.bind(o,bone); s.add(o,mat,tris,sub,col); (s.wear(o) if kind=='ball' and max(size)>.07 else None)
        if mirror: # the left-hand piece again on the right
            q=o.copy(); q.data=o.data.copy(); link(q); P=co(q); P[:,0]*=-1; setco(q,P); q.data.flip_normals(); q.vertex_groups.clear(); s.bind(q,bone[:-1]+'R' if bone and bone[-1]=='L' else bone); q['mat']=mat; q['tris']=tris; s.parts.append(q)
        return o
    def bind(s,o,bone):
        if isinstance(bone,str): g=o.vertex_groups.new(name=bone); g.add(list(range(len(o.data.vertices))),1.,'REPLACE'); return
        P=co(o); src=np.array(s.body['src']); BP=co(s.body); from scipy.spatial import cKDTree; d,i=cKDTree(BP).query(P,k=4); w=1/(d+.004); w/=w.sum(1,keepdims=True)
        for b,x in s.W.items():
            v=(x[src][i]*w).sum(1)
            if v.max()>.01: g=o.vertex_groups.new(name=b); [g.add([k],float(z),'REPLACE') for k,z in enumerate(v) if z>.01]
    def rope(s,pts,r,bone,mat='rope',tris=250,flat=.9,n=8,sub=1,smooth_=4,col=None,taper=0.):
        P=np.array(pts,float)
        t=np.linspace(0,len(P)-1,(len(P)-1)*smooth_+1); Q=[]
        for x in t: # catmull-rom
            i=min(int(x),len(P)-2); f=x-i; a,b,c,d=P[max(0,i-1)],P[i],P[i+1],P[min(len(P)-1,i+2)]; Q.append(.5*((2*b)+(c-a)*f+(2*a-5*b+4*c-d)*f*f+(3*b-a-3*c+d)*f**3))
        v,f=s.tube(Q,[r*(1-taper*i/(len(Q)-1)) for i in range(len(Q))],flat,n); o=s.mesh('rope',v,f,None,mat); s.bind(o,bone); return s.add(o,mat,tris,sub,col)
    # --- materials: colour, normal and surface all baked out as one painting
    def mat(s,name,kind=None,c='808080',c2=None,rough=.8,metal=0.,bump=.5,scale=1.,edge=.35,ao=.75,emit=0.,grime=.25,grade=True,var=.25):
        m=bpy.data.materials.new(name); m.use_nodes=True; T=m.node_tree; T.nodes.clear(); N=T.nodes.new; L=T.links.new; kind=kind or name
        def n(t,**k):
            q=N(t)
            for a,b in k.items():
                if a[0]=='_': q.inputs[a[1:].replace('_',' ')].default_value=b
                else: setattr(q,a,b)
            return q
        def math_(op,a,b=None,cl=False):
            q=n('ShaderNodeMath',operation=op,use_clamp=cl)
            for i,x in enumerate((a,b)):
                if x is None: continue
                if isinstance(x,(int,float)): q.inputs[i].default_value=x
                else: L(x,q.inputs[i])
            return q.outputs[0]
        def rmp(x,a,b,c0=0.,c1=1.):
            q=n('ShaderNodeMapRange',interpolation_type='SMOOTHSTEP',clamp=True); q.inputs[1].default_value=a; q.inputs[2].default_value=b; q.inputs[3].default_value=c0; q.inputs[4].default_value=c1; L(x,q.inputs[0]); return q.outputs[0]
        def mixc(f,a,b,bl='MIX'):
            q=n('ShaderNodeMix',data_type='RGBA',blend_type=bl); i=[k for k in q.inputs if k.enabled]
            for k,x in zip(i,(f,a,b)):
                if isinstance(x,(int,float)): k.default_value=x
                elif isinstance(x,(tuple,list,np.ndarray)): k.default_value=(*[float(v) for v in x[:3]],1)
                else: L(x,k)
            return [o for o in q.outputs if o.enabled][0]
        P=n('ShaderNodeTexCoord').outputs['Object']
        def noise(sc,det=5,ro=.55,dist=0.,stretch=None):
            v=P
            if stretch: mp=n('ShaderNodeMapping'); mp.inputs['Scale'].default_value=stretch; L(P,mp.inputs['Vector']); v=mp.outputs[0]
            q=n('ShaderNodeTexNoise'); q.inputs['Scale'].default_value=sc*scale; q.inputs['Detail'].default_value=det; q.inputs['Roughness'].default_value=ro; q.inputs['Distortion'].default_value=dist; L(v,q.inputs['Vector']); return q.outputs[0]
        def voro(sc,feat='F1',rand=1.,stretch=None):
            v=P
            if stretch: mp=n('ShaderNodeMapping'); mp.inputs['Scale'].default_value=stretch; L(P,mp.inputs['Vector']); v=mp.outputs[0]
            q=n('ShaderNodeTexVoronoi',feature=feat); q.inputs['Scale'].default_value=sc*scale; q.inputs['Randomness'].default_value=rand; L(v,q.inputs['Vector']); return q.outputs[0]
        big=noise(5,4); mid=noise(22,6); fine=noise(110,4)
        if kind=='skin': h=math_('ADD',math_('MULTIPLY',voro(260,'DISTANCE_TO_EDGE'),.35),math_('MULTIPLY',mid,1.)); dist=.0016
        elif kind=='cloth':
            wv=lambda d:n('ShaderNodeTexWave',bands_direction=d,_Scale=95*scale,_Distortion=1.5,_Detail=2.)
            a=wv('Y'); b=wv('DIAGONAL'); L(P,a.inputs['Vector']); L(P,b.inputs['Vector']); h=math_('ADD',math_('MULTIPLY',math_('MULTIPLY',a.outputs[0],b.outputs[0]),.45),math_('MULTIPLY',mid,1.3)); dist=.0022
        elif kind=='leather': h=math_('ADD',math_('MULTIPLY',rmp(voro(190,'DISTANCE_TO_EDGE'),0,.2),.22),math_('MULTIPLY',noise(16,7,.62,.8),1.3)); dist=.004
        elif kind=='metal': h=math_('ADD',math_('MULTIPLY',voro(26,'SMOOTH_F1'),.8),math_('MULTIPLY',noise(60,3,.5,0,(1,.12,1)),.35)); dist=.003
        elif kind=='hair': h=noise(120,3,.6,.3,(1,.06,1)); dist=.004
        elif kind=='bone': h=math_('ADD',math_('MULTIPLY',noise(40,4,.6,0,(1,.25,1)),.7),math_('MULTIPLY',rmp(voro(35),0,.25),.6)); dist=.003
        elif kind=='wood': h=noise(45,5,.6,.6,(1,.08,1)); dist=.004
        elif kind=='gore': h=math_('ADD',voro(38,'SMOOTH_F1'),math_('MULTIPLY',mid,.8)); dist=.006
        elif kind=='rock': h=math_('ADD',voro(9,'F1'),math_('MULTIPLY',mid,.9)); dist=.014
        else: h=mid; dist=.001
        geo=n('ShaderNodeNewGeometry'); pt=geo.outputs['Pointiness']; aon=n('ShaderNodeAmbientOcclusion',samples=12,_Distance=.16); AO=aon.outputs['AO']; aos=n('ShaderNodeAmbientOcclusion',samples=8,_Distance=.035).outputs['AO']
        c1=hx(c); c2=hx(c2) if c2 else c1*.55
        col=mixc(rmp(big,.35,.65),tuple(c1),tuple(c2)); col=mixc(var,col,mixc(rmp(noise(9,3,.5,1.5),.3,.7),tuple(c1*.7*np.array([.9,.95,1.15])),tuple(np.minimum(1,c1*1.35*np.array([1.1,1.,.85])))),'MIX')
        at=n('ShaderNodeAttribute',attribute_name='pc'); col=mixc(at.outputs['Alpha'],col,at.outputs['Color']); em=0.
        crv=rmp(h,.25,.8); col=mixc(.55 if kind!='skin' else .28,col,mixc(crv,(.32,.32,.36),(1.15,1.12,1.05)),'MULTIPLY')
        if kind=='skin': col=mixc(math_('MULTIPLY',rmp(AO,1.,.45),.5),col,(.30,.035,.025)) # blood under the skin
        col=mixc(ao,col,mixc(rmp(AO,.05,.95),(.10,.085,.16),(1,1,1)),'MULTIPLY'); col=mixc(ao*.8,col,mixc(rmp(aos,.1,.9),(.14,.1,.12),(1,1,1)),'MULTIPLY')
        col=mixc(math_('MULTIPLY',rmp(pt,.505,.57),edge),col,tuple(np.minimum(1,c1*1.9+.10)))
        if grime:
            sx=n('ShaderNodeSeparateXYZ'); L(P,sx.inputs[0]); g=math_('MULTIPLY',rmp(math_('ADD',sx.outputs[1],math_('MULTIPLY',mid,.35)),.75,.12),grime*2.4,True); col=mixc(g,col,(.045,.034,.025))
            if grade: col=mixc(.4,col,mixc(rmp(sx.outputs[1],.2,1.75),(.62,.6,.72),(1.12,1.08,1.02)),'MULTIPLY') # lighter toward the face
        E=n('ShaderNodeEmission'); L(col,E.inputs[0]); orm=n('ShaderNodeCombineColor'); L(AO,orm.inputs[0]); L(math_('ADD',rough-.12,math_('MULTIPLY',rmp(fine,.2,.8),.25),True),orm.inputs[1]); orm.inputs[2].default_value=metal; E2=n('ShaderNodeEmission'); L(orm.outputs[0],E2.inputs[0])
        E3=n('ShaderNodeEmission'); E3.inputs[0].default_value=(emit,emit,emit,1)
        bp=n('ShaderNodeBump',_Strength=min(1.,bump)); bp.inputs['Distance'].default_value=dist*(1+bump); L(h,bp.inputs['Height']); bs=n('ShaderNodeBsdfPrincipled'); L(bp.outputs[0],bs.inputs['Normal']); L(col,bs.inputs['Base Color']); L(orm.outputs[0],n('ShaderNodeSeparateColor').inputs[0]); bs.inputs['Roughness'].default_value=rough; bs.inputs['Metallic'].default_value=metal
        if emit: bs.inputs['Emission Color'].default_value=(*[float(x) for x in c1],1); bs.inputs['Emission Strength'].default_value=emit*2
        O=n('ShaderNodeOutputMaterial'); L(bs.outputs[0],O.inputs[0]); s.mats[name]=(m,dict(col=E,orm=E2,emit=E3,full=bs),O); return m
    def mode(s,k):
        for m,e,O in s.mats.values(): m.node_tree.links.new(e[k].outputs[0],O.inputs[0])
    # --- finish
    def finish(s,out,size=1024,low=None,view=None):
        os.makedirs(out,exist_ok=True); dg=bpy.context.evaluated_depsgraph_get(); lows=[]
        for o in s.parts:
            o.data.materials.clear(); o.data.materials.append(s.mats[o['mat']][0]); q=o.copy(); q.data=o.data.copy(); link(q); q.data.calc_loop_triangles(); t=len(q.data.loop_triangles); r=o['tris']*(low or 1.)/t
            if r<1: apply(q,'DECIMATE',ratio=r,use_symmetry=False)
            z=q.data.attributes.new('sid','INT','FACE'); z.data.foreach_set('value',[len(lows)+1 if o.get('strand') else 0]*len(q.data.polygons)); lows.append(q)
        s.body.hide_render=s.body not in s.parts; only(*lows); bpy.ops.object.join(); L=bpy.context.object; L.name='low'; L.data.calc_loop_triangles(); k=len(L.data.loop_triangles); mx=s.sp.get('max',10**9); (apply(L,'DECIMATE',ratio=mx/k) if k>mx else None); L.data.materials.clear(); only(*s.parts); bpy.ops.object.join() if len(s.parts)>1 else None; H=bpy.context.object; H.name='high'
        for ob in list(bpy.data.objects):
            if ob not in(L,H): bpy.data.objects.remove(ob)
        only(L); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(62),island_margin=.0,area_weight=.6,correct_aspect=True); bpy.ops.object.mode_set(mode='OBJECT'); dup=s.weigh(L); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='DESELECT'); bpy.ops.object.mode_set(mode='OBJECT'); L.data.polygons.foreach_set('select',[i not in dup for i in range(len(L.data.polygons))]); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.pack_islands(rotate=True,margin=3./size,shape_method='AABB'); bpy.ops.object.mode_set(mode='OBJECT'); s.share(L,dup); L.data.polygons.foreach_set('use_smooth',[True]*len(L.data.polygons))
        sc=s.sc; sc.render.engine='CYCLES'; sc.cycles.device='CPU'; sc.cycles.samples=16; sc.cycles.use_denoising=False; sc.render.threads_mode='FIXED'; sc.render.threads=int(os.environ.get('THREADS','4'))
        bm=bpy.data.materials.new('bake'); bm.use_nodes=True; tn=bm.node_tree.nodes.new('ShaderNodeTexImage'); bm.node_tree.nodes.active=tn; L.data.materials.append(bm); IM={}
        for k,cs in(('col','sRGB'),('orm','Non-Color'),('nrm','Non-Color'),('emit','Non-Color')):
            if k=='emit' and not any(m[1]['emit'].inputs[0].default_value[0]>0 for m in s.mats.values()): continue
            im=bpy.data.images.new(k,size,size,float_buffer=False); im.colorspace_settings.name=cs; tn.image=im; s.mode('full' if k=='nrm' else k); only(H,L); sc.cycles.samples=4 if k in('nrm','emit') else 24
            bpy.ops.object.bake(type='NORMAL' if k=='nrm' else 'EMIT',use_selected_to_active=True,cage_extrusion=.014,max_ray_distance=.04,margin=8,normal_space='TANGENT',normal_g='POS_Y'); a=np.empty(size*size*4,np.float32); im.pixels.foreach_get(a); IM[k]=a.reshape(size,size,4)[::-1]
        from PIL import Image
        em=IM['emit'][...,0] if 'emit' in IM else np.zeros((size,size)); c8=lambda x:(np.clip(x,0,1)*255+.5).astype(np.uint8)
        Image.fromarray(np.dstack([c8(IM['col'][...,:3]),c8(1-em)])).save(f'{out}/{s.n}_a.png'); Image.fromarray(c8(IM['orm'][...,:3])).save(f'{out}/{s.n}_o.png'); Image.fromarray(c8(IM['nrm'][...,:3])).save(f'{out}/{s.n}_n.png')
        s.L=L; s.H=H; s.mode('full')
        if view: H.hide_render=False; L.hide_render=True; s.view(view)
        return L
    def weigh(s,L):
        """more texture for the face, less for boots and undersides"""
        m=L.data; uv=m.uv_layers.active.data; g=L.vertex_groups.find('head' if 'head' in s.J else 'qhead'); bmh=bmesh.new(); bmh.from_mesh(m); ul=bmh.loops.layers.uv.active; dl=bmh.verts.layers.deform.active; seen=set(); bmh.faces.ensure_lookup_table(); sid=bmh.faces.layers.int.get('sid'); groups={}
        for f in bmh.faces:
            if f.index in seen: continue
            isl=[];st=[f]; seen.add(f.index)
            while st:
                a=st.pop(); isl.append(a)
                for lp in a.loops:
                    for b in lp.edge.link_faces:
                        if b.index in seen: continue
                        o=[x for x in b.loops if x.vert==lp.vert]; o2=[x for x in b.loops if x.vert==lp.link_loop_next.vert]
                        if o and o2 and (o[0][ul].uv-lp[ul].uv).length<1e-5 and (o2[0][ul].uv-lp.link_loop_next[ul].uv).length<1e-5: seen.add(b.index); st.append(b)
            hd=np.mean([v[dl].get(g,0) for a in isl for v in a.verts]) if g>=0 else 0; k=1.+1.*hd*s.sp.get('facetex',1.)
            q=isl[0][sid] if sid else 0
            if q: k*=.55; groups.setdefault(q,[]).append((sum(a.calc_area() for a in isl),[a.index for a in isl]))
            if abs(k-1)>.05:
                for a in isl:
                    for lp in a.loops: lp[ul].uv*=k
        bmh.to_mesh(m); bmh.free(); dup={} # a head of hair is a few painted strands used over and over
        for q,g in groups.items():
            g.sort(key=lambda x:-x[0]); keep=g[:48]
            for i,(ar,fs) in enumerate(g[48:]):
                for f in fs: dup[f]=(fs[0],keep[i%len(keep)][1])
        return dup
    def share(s,L,dup):
        uv=L.data.uv_layers.active.data; P=L.data.polygons; box={}; ids=lambda fs:[l for f in fs for l in P[f].loop_indices]; al={}
        for f,(r,k) in dup.items(): al.setdefault(r,[[],k])[0].append(f)
        for fs,k in al.values():
            key=k[0]
            if key not in box: a=np.array([uv[l].uv for l in ids(k)]); box[key]=(a.min(0),np.ptp(a,0)+1e-7)
            lo,sz=box[key]; li=ids(fs); a=np.array([uv[l].uv for l in li]); a-=a.min(0); e=np.ptp(a,0)+1e-7
            if (e[0]>e[1])!=(sz[0]>sz[1]): a=a[:,::-1]; e=e[::-1]
            a=lo+a/e*sz*.98+sz*.01
            for l,v in zip(li,a): uv[l].uv=v
    def view(s,path,res=(660,840),cam=((1.15,1.45,3.6),(0,1.04,0)),lens=56,samples=20):
        sc=s.sc
        def aim(o,p,t): o.location=p; o.rotation_euler=(Vector(t)-Vector(p)).to_track_quat('-Z','Y').to_euler()
        c=bpy.data.objects.get('cam') or link(bpy.data.objects.new('cam',bpy.data.cameras.new('cam'))); c.data.lens=lens; aim(c,*cam); sc.camera=c
        if not bpy.data.objects.get('key'):
            for n,p,e,col,sz in(('key',(2.2,3.2,2.6),190,(1,.86,.7),1.2),('rim',(-2.4,2.6,-2.2),260,(.5,.68,1),1.),('fill',(-2.8,1.2,2.4),45,(.55,.65,1),2.5)):
                l=bpy.data.lights.new(n,'AREA'); l.energy=e; l.color=col; l.size=sz; aim(link(bpy.data.objects.new(n,l)),p,(0,1,0))
            w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.03,.035,.05,1)
        # Y is up here: roll the camera so that it is on screen too
        d=(Vector(cam[1])-Vector(cam[0])).normalized(); r=d.cross(Vector((0,1,0))).normalized(); u=r.cross(d); from mathutils import Matrix; c.rotation_euler=Matrix((r,u,-d)).transposed().to_euler()
        sc.render.engine='CYCLES'; sc.cycles.samples=samples; sc.cycles.use_denoising=True; sc.render.resolution_x,sc.render.resolution_y=res; sc.view_settings.view_transform='AgX'; sc.render.filepath=path; sc.render.image_settings.file_format='PNG'; bpy.ops.render.render(write_still=True)
