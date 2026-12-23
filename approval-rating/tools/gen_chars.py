"""Sculpts every character and hero prop as a signed distance field, meshes it, and skins it.
usage: gen_chars.py <name>   (writes assets/chars/<name>.bin, later baked by tools/bake.gd)"""
import sys, json, struct, os
import numpy as np
from skimage.measure import marching_cubes
OUT=os.path.join(os.path.dirname(__file__),'../assets/chars')
A=lambda *v: np.array(v,float)
class M:  # material: linear-ish rgb, roughness, metallic, emission, weave
    def __init__(s,c,r=.8,m=0.,e=0.,w=0.): s.c=A(*c); s.r=r; s.m=m; s.e=e; s.w=w
class Prim:
    def __init__(self,kind,mat,k=.02,op='add',bone=None,**a): self.kind=kind;self.mat=mat;self.k=k;self.op=op;self.bone=bone;self.a=a
    def d(s,p):
        a=s.a
        if s.kind=='cap':
            ab=a['b']-a['a']; t=np.clip(((p-a['a'])@ab)/max(ab@ab,1e-9),0,1)
            q=p-(a['a']+t[...,None]*ab)
            if 'fl' in a: q=q/a['fl']; return (np.linalg.norm(q,axis=-1)-(a['r0']+(a['r1']-a['r0'])*t))*min(a['fl'])
            return np.linalg.norm(q,axis=-1)-(a['r0']+(a['r1']-a['r0'])*t)
        q=p-a['c']
        if 'R' in a: q=q@a['R']
        if s.kind=='ell':
            r=a['r']; k0=np.linalg.norm(q/r,axis=-1); k1=np.linalg.norm(q/(r*r),axis=-1)
            return np.where(k1<1e-6,-min(r),k0*(k0-1)/np.maximum(k1,1e-6))
        if s.kind=='box':
            r=a['rd']; e=np.abs(q)-a['s']+r
            return np.linalg.norm(np.maximum(e,0),axis=-1)+np.minimum(e.max(-1),0)-r
        if s.kind=='tor':
            x=np.sqrt(q[...,0]**2+(q[...,2]*a.get('sq',1.))**2)-a['R0']; return np.sqrt(x*x+(q[...,1]*a.get('fy',1.))**2)-a['r']
        if s.kind=='skirt':
            t=np.clip((a['y0']-q[...,1])/(a['y0']-a['y1']),0,1); r=a['r0']+(a['r1']-a['r0'])*t
            rad=np.sqrt(q[...,0]**2+(q[...,2]*1.35)**2)
            d=np.abs(rad-r)-a.get('th',.014); d=np.maximum(d,np.maximum(q[...,1]-a['y0'],a['y1']-q[...,1]))
            w=a.get('slit',0)
            if w: d=np.where(q[...,2]<0,np.maximum(d,w*(.3+t)-np.abs(q[...,0])),d)
            return d*.8
def rot(x=0,y=0,z=0):
    x,y,z=np.radians([x,y,z]); c,s=np.cos,np.sin
    X=np.array([[1,0,0],[0,c(x),-s(x)],[0,s(x),c(x)]]);Y=np.array([[c(y),0,s(y)],[0,1,0],[-s(y),0,c(y)]]);Z=np.array([[c(z),-s(z),0],[s(z),c(z),0],[0,0,1]])
    return Y@X@Z
def cap(a,b,r0,r1,m,**k): return Prim('cap',m,a=A(*a),b=A(*b),r0=r0,r1=r1,**k)
def ell(c,r,m,**k):
    if 'R' in k: k['R']=rot(*k['R'])
    return Prim('ell',m,c=A(*c),r=A(*r),**k)
def box(c,s,m,rd=.01,**k):
    if 'R' in k: k['R']=rot(*k['R'])
    return Prim('box',m,c=A(*c),s=A(*s),rd=rd,**k)
def tor(c,R0,r,m,**k): 
    if 'R' in k: k['R']=rot(*k['R'])
    return Prim('tor',m,c=A(*c),R0=R0,r=r,**k)
def field(prims,p,start=.2):
    f=np.full(p.shape[:-1],start)
    for q in prims:
        if q.op=='paint': continue
        d=q.d(p); k=q.k
        if q.op=='sub':
            h=np.maximum(k-np.abs(f+d),0)/k; f=np.maximum(f,-d)+h*h*k*.25
        else:
            h=np.maximum(k-np.abs(f-d),0)/k; f=np.minimum(f,d)-h*h*k*.25
    return f
def mesh(prims,lo,hi,vx):
    lo,hi=A(*lo),A(*hi); n=np.ceil((hi-lo)/vx).astype(int)+1
    out=np.empty(n,np.float32); xs=[lo[i]+np.arange(n[i])*vx for i in range(3)]
    for i in range(0,n[0],16):
        g=np.stack(np.meshgrid(xs[0][i:i+16],xs[1],xs[2],indexing='ij'),-1); out[i:i+16]=field(prims,g)
    v,f,_,_=marching_cubes(out,0.,spacing=(vx,)*3); v=v+lo
    e=vx*.6; nrm=np.stack([field(prims,v+e*np.eye(3)[i])-field(prims,v-e*np.eye(3)[i]) for i in range(3)],-1)
    nrm/=np.maximum(np.linalg.norm(nrm,axis=1,keepdims=True),1e-9)
    fn=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])
    if (fn*nrm[f[:,0]]).sum()>0: f=f[:,::-1]   # Godot wants clockwise fronts
    return v,nrm,f
def paint(prims,v):
    best=np.full(len(v),1e9); idx=np.zeros(len(v),int)
    for i,q in enumerate(prims):
        if q.op=='sub' : continue
        d=q.d(v)
        if q.op=='paint': s=d<0; idx[s]=i; best[s]=-1e9
        else: s=d<best; idx[s]=i; best[s]=d[s]
    P=lambda g:np.array([g(q) for q in prims])[idx]
    return idx,P(lambda q:q.mat.c),P(lambda q:q.mat.r),P(lambda q:q.mat.m),P(lambda q:q.mat.e),P(lambda q:q.mat.w)
BN=['hips','spine','chest','head','l_arm','l_fore','l_hand','r_arm','r_fore','r_hand','l_thigh','l_shin','l_foot','r_thigh','r_shin','r_foot']
PAR=[-1,0,1,2,2,4,5,2,7,8,0,10,11,0,13,14]
def rig(H=1.8,sh=.17,hipw=.09,arm=1.):
    s=H/1.8; b={'hips':(0,.95,0),'spine':(0,1.07,0),'chest':(0,1.24,0),'head':(0,1.53,0)}
    for n,g in(('l',-1),('r',1)):
        x=sh; b[n+'_arm']=(g*x,1.43,0);b[n+'_fore']=(g*(x+.27*arm),1.43,0);b[n+'_hand']=(g*(x+.52*arm),1.43,0)
        b[n+'_thigh']=(g*hipw,.93,0);b[n+'_shin']=(g*(hipw+.01),.50,0);b[n+'_foot']=(g*(hipw+.015),.085,.015)
    return {k:A(*v)*s if k[2:] not in('arm','fore','hand') else A(v[0],v[1]*s,v[2]) for k,v in b.items()}
def weights(v,b,prims,idx):
    ends={'hips':b['spine'],'spine':b['chest'],'chest':b['head']-A(0,.05,0),'head':b['head']+A(0,.2,0)}
    for n,g in(('l',-1),('r',1)):
        ends[n+'_arm']=b[n+'_fore'];ends[n+'_fore']=b[n+'_hand'];ends[n+'_hand']=b[n+'_hand']+A(g*.1,0,0)
        ends[n+'_thigh']=b[n+'_shin'];ends[n+'_shin']=b[n+'_foot'];ends[n+'_foot']=b[n+'_foot']+A(0,-.03,-.13)
    D=np.empty((len(v),16))
    for i,n in enumerate(BN):
        a,e=b[n],ends[n]; ab=e-a; t=np.clip((v-a)@ab/(ab@ab),0,1); D[:,i]=np.linalg.norm(v-(a+t[:,None]*ab),axis=1)
    W=np.exp(-(D-D.min(1,keepdims=True))/.022)
    for i,q in enumerate(prims):
        s=idx==i
        if q.bone is None or not s.any(): continue
        if q.bone=='skirt':
            y=v[s,1]; top=b['hips'][1]+.05; t=np.clip((top-y)/.35,0,1)*.62; L=.5-.5*np.tanh(v[s,0]/.07)
            w=np.zeros((s.sum(),16)); w[:,0]=1-t; w[:,10]=t*L; w[:,13]=t*(1-L); W[s]=w
        else: w=np.zeros((s.sum(),16)); w[:,BN.index(q.bone)]=1; W[s]=w
    o=np.argsort(-W,1)[:,:4]; w=np.take_along_axis(W,o,1); return o,w/w.sum(1,keepdims=True)
def save(name,parts,b=None,extra={}):
    V=[];N=[];F=[];C=[];U=[];U2=[];B=[];W=[];off=0
    for prims,lo,hi,vx in parts:
        v,n,f=mesh(prims,lo,hi,vx); idx,c,r,m,e,wv=paint(prims,v)
        V.append(v);N.append(n);F.append(f+off);off+=len(v)
        C.append(np.c_[c,np.ones(len(v))]);U.append(np.c_[r,m]);U2.append(np.c_[e,wv])
        if b: o,w=weights(v,b,prims,idx);B.append(o);W.append(w)
    cat=lambda l,t:np.concatenate(l).astype(t).tobytes()
    blobs=[cat(V,'<f4'),cat(N,'<f4'),cat(C,'<f4'),cat(U,'<f4'),cat(U2,'<f4'),cat(F,'<i4')]
    if b: blobs+=[cat(B,'<i4'),cat(W,'<f4')]
    h=dict(nv=off,sizes=[len(x) for x in blobs],bones=[dict(n=n,p=PAR[i],o=list(b[n])) for i,n in enumerate(BN)] if b else [],**extra)
    j=json.dumps(h).encode(); open(f'{OUT}/{name}.bin','wb').write(struct.pack('<I',len(j))+j+b''.join(blobs))
    print(name,'verts',off,'tris',sum(len(f) for f in F))
# ---------- anatomy ----------
def head(b,skin,hair=None,style='bob',lip=None,brow=None,eye=(.05,.03,.02),jaw=1.,beard=None,w=1.):
    o=b['head']; H=lambda x,y,z:(o[0]+x*w,o[1]+y,o[2]+z); lip=lip or M(skin.c*A(.8,.55,.52),.5); brow=brow or hair or skin
    white=M((.8,.78,.75),.15); ir=M(eye,.08)
    P=[ell(H(0,.145,.012),(.078*w,.098,.096),skin),ell(H(0,.085,-.028),(.062*w*jaw,.075,.066),skin,k=.03),ell(H(0,.028,-.058),(.026*jaw,.02,.024),skin,k=.03),
       cap(H(0,-.07,.02),H(0,.06,.012),.056,.05,skin,k=.03),cap(H(0,.118,-.088),H(0,.079,-.106),.008,.0135,skin,k=.016),ell(H(-.011,.076,-.094),(.009,.007,.01),skin,k=.01),ell(H(.011,.076,-.094),(.009,.007,.01),skin,k=.01)]
    for g in(-1,1):
        P+=[ell(H(g*.031,.118,-.09),(.021,.013,.014),skin,op='sub',k=.016),ell(H(g*.031,.117,-.071),(.0155,.0125,.0155),white,k=.003),
            ell(H(g*.031,.1265,-.073),(.019,.0075,.0165),skin,k=.004,R=(8,0,0)),ell(H(g*.031,.1075,-.0715),(.018,.005,.0155),skin,k=.004),
            cap(H(g*.014,.139,-.089),H(g*.05,.142,-.077),.0095,.007,skin,k=.014),ell(H(g*.046,.09,-.066),(.02,.014,.016),skin,k=.02),
            ell(H(g*.079,.11,.012),(.009,.028,.017),skin,k=.008,R=(0,g*18,0)),
            cap(H(g*.013,.1475,-.0965),H(g*.05,.148,-.083),.0045,.003,brow,k=.004),
            Prim('ell',ir,op='paint',c=A(*H(g*.030,.117,-.0865)),r=A(.0068,.0068,.006))]
    P+=[ell(H(0,.0515,-.0885),(.0235,.0055,.0105),lip,k=.006),ell(H(0,.0435,-.087),(.02,.006,.0105),lip,k=.006),cap(H(-.02,.0475,-.099),H(.02,.0475,-.099),.0022,.0022,lip,op='sub',k=.004)]
    if beard: P+=[ell(H(0,.036,-.045),(.062*jaw*w,.05,.058),beard,k=.012),cap(H(-.022,.062,-.096),H(.022,.062,-.096),.006,.006,beard,k=.006),cap(H(-.02,.0475,-.105),H(.02,.0475,-.105),.004,.004,lip,op='paint')]
    if hair:
        P+=[ell(H(0,.172,.028),(.088*w,.088,.098),hair,k=.006)]
        if style=='bob':
            P+=[ell(H(0,.11,.055),(.088,.095,.066),hair,k=.02),cap(H(-.084,.16,-.02),H(-.08,.045,-.02),.02,.013,hair,k=.02),cap(H(.084,.16,-.02),H(.078,.07,.0),.02,.012,hair,k=.02)]
            for i,a in enumerate(np.linspace(-1.75,1.75,17)): P+=[cap(H(.05*np.sin(a),.255-.01*(i%2),.03+.04*np.cos(a)),H(.092*np.sin(a),.15,.035+.092*np.cos(a)),.012,.016,hair,k=.007),cap(H(.092*np.sin(a),.15,.035+.092*np.cos(a)),H(.084*np.sin(a),.03-.014*(i%3),.04+.085*np.cos(a)),.016,.007,hair,k=.007)]
            for i,x in enumerate(np.linspace(-.06,.05,7)): P+=[cap(H(.03,.235,-.035),H(x,.172-.012*(i%2),-.088+abs(x)*.35),.018,.008,hair,k=.008)]
        if style=='slick':
            for x in np.linspace(-.06,.06,9): P+=[cap(H(x*.9,.222-abs(x)*.5,-.055+abs(x)*.3),H(x*.8,.2,.1),.013,.016,hair,k=.007)]
            P+=[cap(H(-.03,.23,-.06),H(.045,.245,-.05),.016,.02,hair,k=.012)]
        if style=='crest':
            for i,t in enumerate(np.linspace(0,1,8)): a=np.radians(-35+t*150); P+=[cap(H(0,.15+.07*np.cos(a),.02+.08*np.sin(a)),H(0,.15+.155*np.cos(a),.03+.17*np.sin(a)),.022,.005,hair,k=.012)]
    for q in P: q.bone=None
    lo=(o[0]-.2*w,o[1]-.09,o[2]-.17); hi=(o[0]+.2*w,o[1]+.34,o[2]+.25); return P,lo,hi
def hands(b,m,s=1.):
    P=[]
    for n,g in(('l',-1),('r',1)):
        h=b[n+'_hand']; H=lambda x,y,z:tuple(h+A(g*x,y,z)*s)
        P+=[box(H(.045,0,0),(.045*s,.016*s,.04*s),m,rd=.014*s,k=.025)]
        for i,z in enumerate((-.03,-.0105,.0095,.029)):
            L=(.05,.058,.054,.042)[i]; P+=[cap(H(.085,0,z),H(.085+L*.55,-.014,z),.0115*s,.0105*s,m,k=.008),cap(H(.085+L*.55,-.014,z),H(.085+L*.7,-.045,z*.9),.0105*s,.009*s,m,k=.005)]
        P+=[cap(H(.02,-.005,-.035),H(.075,-.022,-.062),.014*s,.0105*s,m,k=.015)]
    return P
def body(b,top,leg,boot,r=1.,chest=1.,arm=1.,waist=1.,fem=0,legr=1.):
    P=[]; h,s,c,hd=b['hips'],b['spine'],b['chest'],b['head']; sx=b['r_arm'][0]; ay=b['r_arm'][1]
    P+=[ell(h+A(0,-.015,.005),(.150*r+.012*fem,.105,.11*r),leg,k=.04),ell(s+A(0,.0,0),(.128*r*waist,.13,.098*r*waist),top,k=.05),ell(c+A(0,.06,.0),(.162*r*chest,.16,.115*r*chest),top,k=.05),
        cap((-sx*.8,ay,0),(sx*.8,ay,0),.066*r,.066*r,top,k=.05),cap((0,ay-.01,.005),(0,hd[1]-.03,.01),.075*r,.055*r,top,k=.05)]
    for g in(-1,1): P+=[ell(c+A(g*.068*chest*r,.085,-.075*r*chest),(.07*r*chest,.058,.05*r+.012*fem),top,k=.03),ell(h+A(g*.065*r,-.04,.055*r),(.075*r,.085,.07*r),leg,k=.03)]
    for n in'lr':
        a,f,w=(b[n+x] for x in('_arm','_fore','_hand')); g=1 if n=='r' else -1
        P+=[ell(a+A(g*.02,0,0),(.075*r*arm,.07*r*arm,.07*r*arm),top,k=.04),cap(a,f,.058*r*arm,.044*r*arm,top,k=.03),ell(a*.55+f*.45+A(0,.012,-.008),(.09,.05*r*arm,.05*r*arm),top,k=.025),cap(f,w,.046*r*arm,.031*r*arm,top,k=.02),ell(f*.7+w*.3,(.075,.046*r*arm,.046*r*arm),top,k=.02)]
        t,k_,o=(b[n+x] for x in('_thigh','_shin','_foot'))
        P+=[cap(t,k_,.085*r*legr,.056*r*legr,leg,k=.03),cap(k_,o+A(0,.05,0),.054*r*legr,.04*r*legr,leg,k=.02),ell(k_*.72+o*.28+A(0,0,.022),(.052*r*legr,.11,.052*r*legr),leg,k=.02),
            cap(o+A(0,.16,0),o+A(0,-.01,0),.054*r,.05*r,boot,k=.008),cap(o+A(0,-.025,.01),o+A(0,-.045,-.125),.046*r,.038*r,boot,k=.02),box(o+A(0,-.072,-.05),(.047*r,.015,.125*max(r,1)),M(boot.c*.4,.9),rd=.012,k=.004)]
    return P
def full(b,m=.16,x=.17): 
    X=b['r_hand'][0]+x; return (-X,-.02,-.30),(X,b['head'][1]+.02,.34)
BLACK=M((.018,.018,.022),.75,0,0,.6)
def ines():
    b=rig(1.72,.155,.085,.95); coat=M((.42,.12,.022),.62,0,0,.35); jean=M((.035,.045,.07),.85,0,0,1); skin=M((.36,.19,.115),.5); hair=M((.034,.020,.015),.62); boot=M((.05,.028,.018),.5); knit=M((.10,.10,.09),.95,0,0,1); brass=M((.6,.42,.15),.3,1); strap=M((.03,.025,.02),.55); ref=M((.75,.78,.75),.3,.2,.12)
    P=body(b,coat,jean,boot,.93,1.02,1.0,.98,1); h,s,c=b['hips'],b['spine'],b['chest']
    P+=[Prim('skirt',coat,k=.015,bone='skirt',c=A(0,0,0),y0=1.045,y1=.52,r0=.132,r1=.235,slit=.05)]
    for g in(-1,1): P+=[cap((g*.02,1.12,-.118),(g*.075,1.40,-.095),.012,.024,coat,k=.012),cap((g*.075,1.40,-.09),(g*.08,1.455,.05),.024,.026,coat,k=.015)]
    P+=[cap((0,1.42,-.088),(0,1.15,-.11),.034,.012,knit,op='paint'),cap((-.08,1.445,.06),(.08,1.445,.06),.045,.045,coat,k=.03)]
    P+=[cap((-.13,1.43,-.08),(.13,1.03,-.115),.013,.013,strap,k=.004),cap((-.13,1.43,.08),(.13,1.03,.115),.013,.013,strap,k=.004),cap((-.13,1.44,-.08),(-.13,1.44,.08),.013,.013,strap,k=.004)]
    P+=[box((.17,.93,.03),(.045,.085,.075),strap,rd=.018,k=.004,bone='hips'),box((.213,.95,.03),(.006,.012,.018),brass,rd=.003,k=.002,bone='hips'),tor((0,1.0,0),.15,.014,strap,sq=1.35,k=.004,bone='hips')]
    for n in'lr':
        g=1 if n=='r' else -1; w=b[n+'_hand']; f=b[n+'_fore']; P+=[cap(w-A(g*.045,0,0),w-A(g*.02,0,0),.04,.041,coat,k=.004),cap(f-A(g*.09,0,0),f-A(g*.07,0,0),.066,.066,ref,op='paint')]
    P+=[box((0,1.2,.16),(.2,.02,.05),ref,op='paint',rd=.001)]
    P+=hands(b,M((.05,.04,.035),.6),.95)
    hp,l,u=head(b,skin,hair,'bob',brow=hair,jaw=.93)
    lo,hi=full(b); save('ines',[(P,lo,hi,.0075),(hp,l,u,.0032)],b)
def guard(heavy=False):
    b=rig(2.02,.25,.125,1.1) if heavy else rig(1.84,.175,.095,1.0); r=1.38 if heavy else 1.04
    suit=M((.022,.026,.034),.85,0,0,1); pl=M((.62,.64,.66),.32,.15) if not heavy else M((.30,.05,.035),.35,.3); dk=M((.03,.032,.04),.4,.5); gl=M((.05,.75,.7) if not heavy else (1.,.25,.05),.2,0,3.5)
    P=body(b,suit,suit,dk,r,1.05,1.05); c,h=b['chest'],b['hips']; k=r
    P+=[box(c+A(0,.075,-.105*k),(.135*k,.115,.032),pl,rd=.028,k=.008,bone='chest'),box(c+A(0,.075,.115*k),(.13*k,.14,.05),dk,rd=.02,k=.006,bone='chest'),box(c+A(0,-.09,-.10*k),(.085*k,.045,.025),pl,rd=.02,k=.006,bone='spine'),box(c+A(.06*k,.12,-.14*k),(.03,.005,.012),gl,rd=.002,k=.002,bone='chest'),box(c+A(0,.075,-.14*k),(.004,.11,.02),dk,rd=.001,op='paint'),
        tor(h+A(0,.06,0),.15*k,.022,dk,sq=1.3,fy=.7,k=.005,bone='hips')]
    for x in(-.12,-.06,.07,.13): P+=[box(h+A(x*k,.045,-.105*k),(.022,.035,.022),suit,rd=.008,k=.004,bone='hips')]
    for n in'lr':
        g=1 if n=='r' else -1; a,f,w=(b[n+x] for x in('_arm','_fore','_hand')); t,s,o=(b[n+x] for x in('_thigh','_shin','_foot'))
        P+=[ell(a+A(g*.045,.028,0),(.088*k,.07*k,.088*k),pl,k=.006,bone=n+'_arm'),box(f*.55+w*.45+A(0,.02,0),(.085,.036*k,.046*k),pl,rd=.018,k=.005,bone=n+'_fore'),box(t*.55+s*.45+A(g*.02,0,-.045*k),(.05*k,.12,.04*k),pl,rd=.025,k=.006,bone=n+'_thigh'),
            ell(s+A(0,.0,-.035*k),(.052*k,.062,.045*k),dk,k=.005,bone=n+'_shin'),box(s*.55+o*.45+A(0,0,-.03*k),(.042*k,.13,.036*k),pl,rd=.022,k=.006,bone=n+'_shin'),box(a+A(g*.06,.092*k,0),(.03,.006,.004),gl,rd=.002,k=.001,bone=n+'_arm')]
    if heavy:
        for g in(-1,1): P+=[cap(c+A(g*.09,-.02,.21),c+A(g*.09,.2,.21),.055,.055,dk,k=.01,bone='chest'),tor(c+A(g*.09,.19,.21),.054,.008,gl,k=.002,bone='chest')]
    P+=hands(b,dk,1.05 if not heavy else 1.35)
    o=b['head']; H=lambda x,y,z:o+A(x,y,z)
    hp=[cap(H(0,-.07,.02),H(0,.06,.01),.062,.06,suit),ell(H(0,.13,.008),(.108,.128,.125),pl,k=.02),box(H(0,.045,-.055),(.062,.045,.06),dk,rd=.025,k=.012),box(H(0,.125,-.098),(.085,.028,.04),dk,rd=.02,k=.004),box(H(0,.125,-.128),(.068,.0075 if heavy else .013,.014),gl,rd=.006,k=.001),
        box(H(0,.235,.01),(.016,.02,.085),dk,rd=.01,k=.006)]
    for g in(-1,1): hp+=[cap(H(g*.095,.115,.01),H(g*.122,.115,.01),.036,.03,dk,k=.004),cap(H(g*.03,.03,-.115),H(g*.045,.03,-.125),.018,.016,pl,k=.004)]
    hp+=[cap(H(.115,.14,.02),H(.12,.27,.05),.005,.003,dk,k=.004)]
    lo,hi=full(b); save('heavy' if heavy else 'guard',[(P,lo,hi,.0105),(hp,tuple(H(-.2,-.09,-.2)),tuple(H(.2,.32,.2)),.0055)],b)
def sidekick():
    b=rig(1.76,.16,.085,1.); a=M((.23,.015,.36),.35,.1,0,.3); w=M((.75,.7,.2),.4); gl=M((.85,.3,1.),.2,0,3); dk=M((.03,.02,.045),.5)
    P=body(b,a,a,w,.96,1.05,1.02,.95); c,h=b['chest'],b['hips']
    P+=[box(c+A(0,.06,-.13),(.035,.2,.09),dk,op='paint',rd=.001),tor(h+A(0,.05,0),.143,.016,w,sq=1.35,k=.004,bone='hips')]
    for g in(-1,1): P+=[cap(c+A(0,.0,-.125),c+A(g*.1,.13,-.105),.009,.011,gl,k=.003)]
    for n in'lr':
        g=1 if n=='r' else -1; q=b[n+'_hand'];P+=[tor(q-A(g*.05,0,0),.044,.012,gl,k=.003,R=(0,0,90)),cap(q-A(g*.13,0,0),q-A(g*.05,0,0),.05,.043,w,k=.004)]
    P+=hands(b,dk,1.); hp,l,u=head(b,M((.55,.36,.27),.5),M((.75,.72,.68),.5),'crest',brow=dk)
    o=b['head']; hp+=[box(o+A(0,.118,-.07),(.09,.021,.06),dk,op='paint',rd=.01),ell(o+A(-.031,.117,-.09),(.013,.008,.02),gl,op='paint'),ell(o+A(.031,.117,-.09),(.013,.008,.02),gl,op='paint')]
    lo,hi=full(b); save('sidekick',[(P,lo,hi,.0105),(hp,l,u,.0045)],b)
def ballast():
    b=rig(2.5,.36,.165,1.42); s=M((.045,.075,.085),.6,0,0,.8); br=M((.55,.33,.12),.28,1); dk=M((.02,.022,.025),.45,.3); gl=M((1.,.55,.12),.2,0,3); skin=M((.42,.25,.18),.55); be=M((.10,.035,.015),.8)
    P=body(b,s,dk,dk,1.95,1.12,1.18,.98,0,.92); c,h=b['chest'],b['hips']
    P+=[tor(h+A(0,.10,0),.30,.05,br,sq=1.3,fy=.6,k=.01,bone='hips'),cap(h+A(0,.1,-.27),h+A(0,.1,-.235),.085,.09,br,k=.01,bone='hips'),cap(h+A(0,.1,-.30),h+A(0,.1,-.27),.05,.05,gl,k=.003,bone='hips'),
        tor(c+A(0,.30,.0),.19,.05,br,sq=1.1,k=.01,bone='chest')]
    for g in(-1,1): P+=[box(c+A(g*.13,.08,-.2),(.028,.35,.12),br,op='paint',rd=.005),cap(c+A(g*.16,.25,.2),c+A(g*.09,-.2,.2),.05,.03,br,k=.01,bone='chest')]
    for n in'lr':
        g=1 if n=='r' else -1; a,f,w=(b[n+x] for x in('_arm','_fore','_hand')); t,sn,o=(b[n+x] for x in('_thigh','_shin','_foot'))
        P+=[cap(f+A(g*.06,0,0),w-A(g*.02,0,0),.125,.115,br,k=.01,bone=n+'_fore'),tor(f+A(g*.2,0,0),.124,.012,gl,k=.003,bone=n+'_fore',R=(0,0,90)),ell(a+A(g*.05,.06,0),(.17,.13,.17),br,k=.015,bone=n+'_arm'),cap(sn+A(0,-.08,0),o+A(0,.12,0),.12,.115,br,k=.01,bone=n+'_shin')]
    P+=hands(b,skin,1.95); hp,l,u=head(b,skin,None,beard=be,brow=be,jaw=1.28,w=1.18)
    lo,hi=full(b,x=.32); hi=(hi[0],hi[1]+.02,.42); lo=(lo[0],lo[1],-.45); save('ballast',[(P,lo,hi,.0115),(hp,l,u,.0038)],b)
def glasswing():
    b=rig(1.86,.155,.085,1.02); s=M((.10,.34,.42),.12,.75); wh=M((.78,.82,.86),.2,.2); gl=M((.35,.95,1.),.1,0,2.2); skin=M((.66,.45,.37),.42); hair=M((.72,.80,.86),.3); dk=M((.02,.05,.08),.2,.6)
    P=body(b,s,s,wh,.88,1.03,.95,.88,1); c,h=b['chest'],b['hips']
    for g in(-1,1):
        P+=[cap(c+A(g*.02,-.12,-.1),c+A(g*.13,.17,-.07),.03,.045,wh,op='paint'),ell(b['r_arm' if g>0 else 'l_arm']+A(g*.03,.045,0),(.075,.045,.085),wh,k=.008,R=(0,0,-g*20)),cap(h+A(g*.13,.02,-.05),h+A(g*.10,-.32,-.06),.03,.015,dk,op='paint'),cap(c+A(g*.05,.02,.1),c+A(g*.07,.16,.13),.018,.028,gl,k=.006,bone='chest')]
    P+=[box(c+A(0,.05,-.115),(.022,.035,.02),gl,R=(0,0,45),rd=.004,k=.004),Prim('skirt',wh,k=.01,bone='skirt',c=A(0,0,0),y0=1.06,y1=.80,r0=.118,r1=.20,slit=.09,th=.010)]
    P+=hands(b,wh,.95); hp,l,u=head(b,skin,hair,'slick',jaw=.9,lip=M((.45,.10,.14),.3),brow=M((.5,.5,.5),.6),eye=(.1,.5,.6))
    o=b['head']; hp+=[cap(o+A(-.052,.128,-.09),o+A(-.085,.155,-.05),.008,.003,gl,op='paint'),cap(o+A(.052,.128,-.09),o+A(.085,.155,-.05),.008,.003,gl,op='paint'),cap(o+A(-.03,.2,.10),o+A(.02,-.04,.17),.035,.012,hair,k=.02)]
    lo,hi=full(b); save('glasswing',[(P,lo,hi,.0075),(hp,l,u,.003)],b)
def marquee():
    b=rig(1.98,.19,.092,1.05); iv=M((.80,.74,.62),.45,0,0,.4); bk=M((.014,.012,.016),.3,0,0,.2); gd=M((.85,.55,.16),.22,1); bulb=M((1.,.78,.38),.2,0,4.5); skin=M((.50,.31,.21),.42); hair=M((.03,.017,.012),.28); red=M((.45,.012,.03),.4)
    P=body(b,iv,bk,bk,1.06,1.1,1.0,.9); c,h=b['chest'],b['hips']
    P+=[cap(c+A(0,.2,-.13),c+A(0,-.1,-.13),.07,.012,bk,op='paint'),Prim('skirt',iv,k=.012,bone='skirt',c=A(0,0,0),y0=1.13,y1=.62,r0=.142,r1=.22,slit=.2),tor(h+A(0,.1,0),.155,.02,red,sq=1.3,fy=.5,k=.005,bone='hips')]
    for g in(-1,1):
        P+=[cap(c+A(g*.012,-.10,-.135),c+A(g*.10,.16,-.11),.012,.03,bk,k=.008),cap(c+A(g*.1,.16,-.105),c+A(g*.08,.26,.03),.03,.028,bk,k=.01),ell(b['r_arm' if g>0 else 'l_arm']+A(g*.03,.05,0),(.095,.042,.1),gd,k=.008)]
        for i in range(7):
            a=np.radians(-70+i*28); p=b['r_arm' if g>0 else 'l_arm']+A(g*(.03+.085*np.cos(a)),.062,.092*np.sin(a)); P+=[ell(p,(.013,.013,.013),bulb,k=.001,bone='r_arm' if g>0 else 'l_arm')]
        P+=[box(h+A(g*.115,-.40,0),(.012,.45,.02),gd,op='paint',rd=.002)]
    for y in(.02,-.05): P+=[ell(c+A(0,y,-.142),(.012,.012,.01),gd,k=.002)]
    P+=[ell(c+A(-.022,.215,-.125),(.024,.016,.012),red,k=.004),ell(c+A(.022,.215,-.125),(.024,.016,.012),red,k=.004)]
    for n in'lr': g=1 if n=='r' else -1; q=b[n+'_hand']; P+=[cap(q-A(g*.06,0,0),q-A(g*.02,0,0),.046,.044,gd,k=.004)]
    P+=hands(b,M((.8,.78,.74),.6),1.05); hp,l,u=head(b,skin,hair,'slick',jaw=1.08,eye=(.45,.28,.05))
    o=b['head']; hp+=[cap(o+A(-.022,.066,-.1),o+A(.022,.066,-.1),.0055,.003,hair,k=.004)]
    lo,hi=full(b); save('marquee',[(P,lo,hi,.0075),(hp,l,u,.003)],b)
def car():
    pa=M((.16,.17,.18),.18,.55); gs=M((.01,.013,.016),.04,.2); rb=M((.012,.012,.013),.85); ch=M((.6,.6,.62),.2,1); hl=M((1.,.93,.8),.2,0,1.2); tl=M((1.,.03,.02),.2,0,2.); dk=M((.02,.02,.022),.6)
    P=[box((0,.58,0),(.88,.27,2.2),pa,rd=.2,k=.05),box((0,.50,0),(.9,.13,2.1),pa,rd=.1,k=.08),ell((0,1.0,.22),(.76,.44,1.35),gs,k=.06),box((0,1.375,.25),(.52,.03,.62),pa,rd=.03,k=.05),box((0,.36,0),(.84,.1,2.12),dk,rd=.05,k=.02)]
    for g in(-1,1):
        for z in(-1.35,1.33): P+=[cap((g*.62,.35,z),(g*1.0,.35,z),.40,.40,dk,op='sub',k=.03),cap((g*.70,.34,z),(g*.84,.34,z),.33,.33,rb,k=.01),cap((g*.80,.34,z),(g*.868,.34,z),.2,.19,ch,k=.01)]
        P+=[box((g*.62,.66,-2.13),(.17,.045,.08),hl,rd=.03,k=.01),box((g*.6,.72,2.14),(.22,.035,.07),tl,rd=.03,k=.01),box((g*.93,.93,-.62),(.09,.06,.05),pa,rd=.03,k=.01),cap((g*.60,1.36,.75),(g*.80,.86,1.45),.04,.05,pa,k=.04),cap((g*.55,1.37,-.3),(g*.78,.86,-1.05),.032,.04,pa,k=.03),cap((g*.66,1.33,.25),(g*.86,.84,.25),.03,.035,pa,k=.03),box((g*.89,.62,.25),(.03,.3,.006),dk,op='paint',rd=.001)]
    P+=[box((0,.5,-2.2),(.55,.09,.06),dk,rd=.03,k=.01),box((0,.5,-2.24),(.5,.012,.05),ch,rd=.008,k=.004)]
    save('car',[(P,(-1.1,-.02,-2.4),(1.1,1.5,2.4),.028)])
if __name__=='__main__':
    dict(ines=ines,guard=guard,heavy=lambda:guard(True),sidekick=sidekick,ballast=ballast,glasswing=glasswing,marquee=marquee,car=car)[sys.argv[1]]()
