"""Assemble every athlete: skin, kit, shoes, eyes, hair. Writes out/pack/* for the node packer and assets/people/*.jpg|webp"""
import sys,os,glob,json,numpy as np; sys.path.insert(0,'.')
import human as H,fitrig as R,push; from people import *
from PIL import Image
import bpy
from mathutils import Vector
OUT=sys.argv[1]; os.makedirs('out/pack',exist_ok=True); os.makedirs(OUT,exist_ok=True); B=R.BI; A2=1408
base='pk/makehuman_system_assets_cc0/'
SETS={}
# ---- which skin can be seen
f,V2,X0,_=R.retarget(H.body(*PEOPLE[0])); W=R.W; wa=W[:,[B[k] for k in('uarmL','farmL','handL','uarmR','farmR','handR')]].sum(1); arm=(np.abs(X0[:,0])-.172)*.6428-(X0[:,1]-1.412)*.766
fi=[i for i,g in enumerate(H.BG) if g=='body']; BFb=[np.array(H.BF[i]) for i in fi]
def seen(q):
    y=X0[q][:,1]
    if y.max()<.105: return False
    if y.min()>.655 and y.max()<1.425 and wa[q].max()<.35: return False
    if arm[q].max()<.13 and wa[q].max()>=.35 and y.min()>1.1: return False
    if y.min()>1.425 and y.max()<1.475 and np.linalg.norm((X0[q].mean(0)-np.array([0,1.503,.004]))/np.array([.100,.092,.104]))>1.22: return False
    if y.min()>.655 and y.max()<1.46 and np.abs(X0[q][:,0]).max()<.235 and wa[q].max()<.7: return y.min()>1.38 and np.abs(X0[q][:,0]).max()<.13
    return True
keep=[k for k,q in enumerate(BFb) if seen(q)]
shoe=H.Cloth('pk/shoes02_ccby/clothes/punkduck_tennis_shoes/punkduck_tennis_shoes.mhclo'); eye=H.Cloth(base+'eyes/low-poly/low-poly.mhclo')
print('shoe',len(shoe.F),shoe.tex,'eye',len(eye.F),len(eye.T))
def tris(F,FT): return H.tri(F,FT)
# corners -> unique (vertex,uv) list
def weld(F,FT):
    a,b=tris(F,FT); k=a.ravel().astype(np.int64)*200000+b.ravel(); u,inv=np.unique(k,return_inverse=True); return (u//200000).astype(int),(u%200000).astype(int),inv.reshape(-1,3)
bv,bt,bi=weld([H.BF[fi[k]] for k in keep],[H.BFT[fi[k]] for k in keep]); print('body verts',len(bv),'tris',len(bi))
# ---- atlas: one chart per connected uv island, head at full size
par=list(range(len(bv)))
def find(a):
    while par[a]!=a: par[a]=par[par[a]]; a=par[a]
    return a
for t in bi: par[find(t[1])]=find(t[0]); par[find(t[2])]=find(t[0])
root=np.array([find(i) for i in range(len(bv))]); uv=H.BT[bt]; isl=[]
for r in np.unique(root):
    m=np.nonzero(root==r)[0]; u=uv[m]; a=u.min(0); b=u.max(0); w=W[bv[m]]; isl.append(dict(m=m,a=a,b=b,head=(w[:,B['head']].mean()>.4 and (b-a).max()>.3),n=len(m)))
S=2048; rects=[]
for d in isl:
    p=4/S; d['a']=np.maximum(d['a']-p,0); d['b']=np.minimum(d['b']+p,1); d['sz']=(d['b']-d['a'])*S; d['s']=.985 if d['head'] else .62; d['rot']=d['head'] or d['sz'][1]>d['sz'][0]; w,h=d['sz'][::-1] if d['rot'] else d['sz']; d['w'],d['h']=int(np.ceil(w*d['s'])),int(np.ceil(h*d['s']))
extra=[dict(name='shoe',w=300,h=300),dict(name='eye',w=128,h=128)]
allr=sorted(isl+extra,key=lambda d:-d['h']); x=y=sh=0
for d in allr:
    if x+d['w']>A2: x=0; y+=sh+3; sh=0
    d['x'],d['y']=x,y; x+=d['w']+3; sh=max(sh,d['h'])
AH=int(np.ceil((y+sh)/64)*64); print('atlas',A2,AH,'islands',len(isl),[(d['w'],d['h'],d.get('name','head' if d.get('head') else d.get('n'))) for d in allr][:14])
buv=np.zeros((len(bv),2))
for d in isl:
    t=(uv[d['m']]-d['a'])/(d['b']-d['a']); # t.x right, t.y up
    if d['rot']: t=np.stack([t[:,1],1-t[:,0]],1)   # rotated a quarter turn: up becomes right
    buv[d['m']]=np.stack([(d['x']+t[:,0]*d['w'])/A2,(d['y']+(1-t[:,1])*d['h'])/AH],1)
from scipy import ndimage
def cover(im):
    """mask of texels some kept face really uses, then flood the rest with the nearest used colour"""
    return im
from PIL import ImageDraw
def usedmask():
    m=Image.new('L',(A2,AH)); d=ImageDraw.Draw(m); P=buv*np.array([A2,AH])
    for t in bi: d.polygon([tuple(P[k]) for k in t],fill=255,outline=255)
    return np.asarray(m)>0
UM=usedmask(); NI=ndimage.distance_transform_edt(~ndimage.binary_dilation(UM,iterations=1),return_distances=False,return_indices=True)
def paste(at,im):
    im=im.convert('RGB'); s=im.width
    for d in isl:
        c=im.crop([int(d['a'][0]*s),int((1-d['b'][1])*s),int(np.ceil(d['b'][0]*s)),int(np.ceil((1-d['a'][1])*s))])
        if d['rot']: c=c.transpose(Image.ROTATE_270)
        at.paste(c.resize((d['w'],d['h']),Image.LANCZOS),(d['x'],d['y']))
    a=np.asarray(at); at.paste(Image.fromarray(a[NI[0],NI[1]]))
sx=[d for d in allr if d.get('name')=='shoe'][0]; ex=[d for d in allr if d.get('name')=='eye'][0]
SRC={'cm':'makehuman_system_assets_cc0/skins/young_caucasian_male2','cm2':'makehuman_system_assets_cc0/skins/young_caucasian_male','am':'makehuman_system_assets_cc0/skins/young_african_male','sm':'makehuman_system_assets_cc0/skins/young_asian_male','cf':'makehuman_system_assets_cc0/skins/young_caucasian_female2','cf2':'makehuman_system_assets_cc0/skins/young_caucasian_female','af':'makehuman_system_assets_cc0/skins/young_african_female','sf':'makehuman_system_assets_cc0/skins/young_asian_female'}
tone={}
eyes=glob.glob(base+'eyes/materials/*.png'); print([os.path.basename(e) for e in eyes])
for k,p in SRC.items():
    src=[q for q in glob.glob('pk/'+p+'/*.png')][0]; im=Image.open(src); at=Image.new('RGB',(A2,AH),tuple(np.array(im.convert('RGB').resize((1,1))).ravel()[:3].tolist())); paste(at,im)
    at.paste(Image.open(shoe.tex).convert('RGB').resize((sx['w'],sx['h']),Image.LANCZOS),(sx['x'],sx['y'])); e=[q for q in eyes if os.path.basename(q).startswith('brown' if k[0]!='c' else 'grey' if k in('cm',) else 'green' if k=='cf' else 'blue')][0]; at.paste(Image.open(e).convert('RGB').resize((ex['w'],ex['h']),Image.LANCZOS),(ex['x'],ex['y']))
    at.save(f'{OUT}/skin-{k}.jpg',quality=86,optimize=True)
    g=np.asarray(at.crop((0,0,isl[0]['w'],10)) if False else at,float)/255; hd=[d for d in isl if d['head']][0]; c=g[hd['y']+hd['h']//3:hd['y']+2*hd['h']//3,hd['x']+hd['w']//2:hd['x']+int(hd['w']*.75)].reshape(-1,3); tone[k]=np.median(c**2.2,0).round(4).tolist()
print('tone',tone)
# ---- expression shapes and beard mask on the shared topology
def unit(d): return H.morph(d)-H.BV
E={'blink':unit({'expression/units/caucasian/eye-left-closure':1,'expression/units/caucasian/eye-right-closure':1}),'open':unit({'expression/units/caucasian/mouth-open':.75}),'smile':unit({'expression/units/caucasian/mouth-corner-puller':.9,'expression/units/caucasian/mouth-parling':.35,'expression/units/caucasian/mouth-elevation':.3})}
J0=H.joints(V2); mouth=J0['mouth']; P=V2
hy=P[:,1]-mouth[1]; az=np.abs(P[:,0]); lipd=np.hypot(P[:,0]/.30,hy/.13); jawb=np.clip((.42-hy-az*-.10)/.22,0,1)*np.clip((hy+1.05)/.35,0,1)*np.clip((P[:,2]-mouth[2]+1.25)/.5,0,1)*np.clip((lipd-1.0)/.35,0,1)*W[:,B['head']]; jawb*=1-np.clip((hy+.02)/.1,0,1)*np.clip((az-.40)/.12,0,1)*np.clip((P[:,2]-mouth[2]+.45)/.2,0,1)
scalp=None
def uvrect(T,d): return np.stack([(d['x']+1+T[:,0]*(d['w']-2))/A2,(d['y']+1+(1-T[:,1])*(d['h']-2))/AH],1)
sv,st,si=weld(shoe.F,shoe.FT); ev,et,ei=weld(eye.F,eye.FT)
kits={s:np.load(f'out/kit_{s}.npz') for s in('male','female')}
def cw(c): w=(W[c.refs]*c.w[:,:,None]).sum(1); w=np.maximum(w,0); return w/w.sum(1)[:,None]
def nrm(V,F):
    n=np.zeros_like(V); a=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]])
    for k in range(3): np.add.at(n,F[:,k],a)
    return n/np.maximum(np.linalg.norm(n,axis=1),1e-12)[:,None]
def top4(w): i=np.argsort(-w,1)[:,:4]; v=np.take_along_axis(w,i,1); v/=v.sum(1)[:,None]; return i.astype(np.uint8),v
bigF=np.array([[q[0],q[a],q[a+1]] for q in BFb for a in range(1,len(q)-1)]); meta={'atlas':[A2,AH],'people':[],'tone':tone}
allm=lambda V:V
HAIR={0:base+'hair/short04',1:base+'hair/short02',2:base+'hair/afro01',3:base+'hair/ponytail01',4:'pk/hair01_cc0/hair/rehmanpolanski_hair_bun_brown',5:base+'hair/braid01',8:base+'hair/short03',9:base+'hair/short01',10:base+'hair/bob02'}
hc={}
for k,p in HAIR.items():
    m=glob.glob(p+'/*.mhclo'); hc[k]=H.Cloth(m[0]); print('hair',k,os.path.basename(p),'tris',sum(len(q)-2 for q in hc[k].F),hc[k].tex and Image.open(hc[k].tex).size)
brow=[H.Cloth(base+'eyebrows/eyebrow%03d/eyebrow%03d.mhclo'%(i,i)) for i in (1,2,3,6,8,10)]; lash=H.Cloth(base+'eyelashes/eyelashes02/eyelashes02.mhclo'); print('brow',[len(b.F) for b in brow],'lash',len(lash.F),[Image.open(b.tex).size for b in brow],Image.open(lash.tex).size)
if sys.argv[2]=='probe': sys.exit()
import mathutils
from mathutils import Vector
import fast_simplification as fs
# ---- teeth: two smooth rows laid over the front of the modelled ones
from scipy.spatial import cKDTree
tc=H.Cloth(glob.glob(base+'teeth/teeth_base/*.mhclo')[0]); TY=tc.fit(H.BV); low=np.abs((E['open'][tc.refs]*tc.w[:,:,None]).sum(1)[:,1])>.03; tT=push.tree(TY,[f for f in tc.F])
grid=[];TF=[];tref=[]
for row in (0,1):
    q=TY[low==bool(row)]; fr=q[(q[:,2]>q[:,2].max()-.10)&(np.abs(q[:,0])<.12)]; edge=fr[:,1].min() if row==0 else fr[:,1].max(); print('row',row,edge,len(fr),q[:,2].max()); o=len(grid); NX,NY=17,4; zmx=q[:,2].max()
    kd=cKDTree(q); qi=np.nonzero(low==bool(row))[0]
    for a in range(NX):
        x=(a/(NX-1)*2-1)*.27
        for b in range(NY):
            y=edge+(1 if row==0 else -1)*b/(NY-1)*.13; z=zmx-.012-x*x*2.6-(b==0)*.006; p=np.array([x,y,z]); grid.append(p); tref.append(qi[kd.query(p)[1]])
    for a in range(NX-1):
        for b in range(NY-1):
            k=o+a*NY+b; f=[[k,k+NY,k+NY+1],[k,k+NY+1,k+1]]; TF+=f if row==0 else [t[::-1] for t in f]
TF=np.array(TF); tref=np.array(tref); toff=np.array(grid)-TY[tref]; tu=np.arange(len(grid)); print('teeth',len(TF))
# ---- hair, brows and lashes share one picture
HS=2048; ha=np.zeros((HS,HS,4),np.uint8); CELL=640; cells={}; 
def tile(p,x,y,w,h,gain=None):
    im=np.asarray(Image.open(p).convert('RGBA').resize((w,h),Image.LANCZOS)).astype(float); a=im[:,:,3]/255; g=im[:,:,:3]@np.array([.3,.59,.11]); m=(g*a).sum()/max(a.sum(),1); g=np.clip(g/max(m,1)*(gain or 128),0,255); ni=ndimage.distance_transform_edt(a<.3,return_distances=False,return_indices=True); g=g[ni[0],ni[1]]
    o=np.stack([g,g,g,im[:,:,3]],2); ha[y:y+h,x:x+w]=o.astype(np.uint8); return (x,y,w,h)
for n,k in enumerate(HAIR): cells[k]=tile(hc[k].tex,(n%3)*(CELL+4),(n//3)*(CELL+4),CELL,CELL)
SY=3*(CELL+4)
for n,b in enumerate(brow): cells['b%d'%n]=tile(b.tex,n*(HS//8),SY,HS//8-4,HS-SY)
cells['l']=tile(lash.tex,6*(HS//8),SY,HS//8-4,HS-SY,60); him=Image.fromarray(ha); him.save(f'{OUT}/hair.webp',quality=82,alpha_quality=88,method=6)
for x in('male','female'): Image.fromarray(np.load(f'out/kitn_{x}.npy')).save(f'{OUT}/kit-{x}.jpg',quality=88)
def huv(T,c): x,y,w,h=c; T=np.clip(T,0,1); return np.stack([(x+T[:,0]*w)/HS,(y+(1-T[:,1])*h)/HS],1)
# ---- shared (per sex) body mesh
def bvh(V,F): return push.tree(V,F)
def ao(V,Nn,tree,far=.55,n=40):
    r=np.random.default_rng(4); out=np.zeros(len(V))
    d=r.normal(size=(n,3)); d/=np.linalg.norm(d,axis=1)[:,None]
    for i in range(len(V)):
        dd=d+Nn[i]*1.02; dd/=np.linalg.norm(dd,axis=1)[:,None]; o=Vector(V[i]+Nn[i]*.004); hit=0
        for q in dd:
            h=tree.ray_cast(o,Vector(q),far)
            if h[0] is not None: hit+=1-(h[3]/far)*.6
        out[i]=1-hit/n
    return out
leg=lambda v:v+np.stack([np.sign(v[:,0])*np.clip((.76-v[:,1])/.01,0,1)*.5,0*v[:,0],0*v[:,0]],1)
sexes=sys.argv[2].split(','); shared={}
def cE(c,e): return (E[e][c.refs]*c.w[:,:,None]).sum(1)
for sex in sexes:
    ids=[i for i,p in enumerate(PEOPLE) if p[0]==sex]; K=kits[sex]; jz,sz=[np.load(f'out/{k}_{sex}.npz') for k in('jersey','shorts')]; nj=int(K['nj'])
    P0=PEOPLE[ids[0]]; f0,V20,XR,_=R.retarget(H.body(*P0)); 
    kw=np.vstack([jz['w'][cKDTree(jz['Y']).query(K['V'][:nj],k=3)[1]].mean(1),sz['w'][cKDTree(leg(sz['Y'])).query(leg(K['V'][nj:]),k=3)[1]].mean(1)]); kw/=kw.sum(1)[:,None]
    BI=R.BI; LL=[BI[b] for b in BI if b.endswith('L') and not any(t in b for t in('arm','hand','clav'))]; RR=[BI[b] for b in BI if b.endswith('R') and not any(t in b for t in('arm','hand','clav'))]; sv_=K['V'][nj:]; dn=np.clip((.80-sv_[:,1])/.05,0,1)*np.clip(np.abs(sv_[:,0])/.012,0,1)
    for sg,own,oth in((1,LL,RR),(-1,RR,LL)): # no leg of the shorts follows the other leg
        m=(sv_[:,0]*sg>0)*dn; mv=kw[nj:][:,oth]*m[:,None]; kw[nj:][:,oth]; q=kw[nj:].copy(); q[:,oth]-=mv; q[:,own]+=mv; kw[nj:]=q
    jv=K['V'][:nj]; AR=[BI[b] for b in BI if 'uarm' in b or 'farm' in b or 'hand' in b]; side_=np.clip((.200-np.abs(jv[:,0]))/.02,0,1)*np.clip((1.36-jv[:,1])/.13,0,1); q=kw[:nj].copy(); mv=q[:,AR]*side_[:,None]; q[:,AR]-=mv; q[:,BI['chest']]+=mv.sum(1); kw[:nj]=q
    hy=K['V'][:nj,1]; kk=(np.clip((.95-hy)/.14,0,1)*.46)[:,None]; sn=cKDTree(K['V'][nj:]).query(K['V'][:nj]*[1,0,1]+np.stack([0*hy,np.minimum(hy,.80)-.02,0*hy],1),k=6)[1]; kw[:nj]=kw[:nj]*(1-kk)+kw[nj:][sn].mean(1)*kk
    use=np.unique(bigF); d,ix=cKDTree(XR[use]).query(K['V'],k=12); g=np.exp(-(d/(d[:,:1]+.01))**2); g/=g.sum(1)[:,None]; ix=use[ix]
    kE=[tuple(e) for e in {(min(a,b),max(a,b)) for q in K['F'] for a,b in ((q[0],q[1]),(q[1],q[2]),(q[2],q[0]))}]
    region=np.concatenate([np.zeros(len(bv)),np.where(K['VI']<nj,1,2),np.full(len(sv),4),np.full(len(ev),5),np.full(len(tu),8)])
    uvs=np.vstack([buv,np.stack([K['UV'][:,0],1-K['UV'][:,1]],1),uvrect(shoe.T[st],sx),uvrect(eye.T[et],ex),np.stack([np.arange(len(tu))//4/33.,np.arange(len(tu))%4/3.],1)])
    ws=np.vstack([W[bv],kw[K['VI']],cw(shoe)[sv],cw(eye)[ev],cw(tc)[tref]]); si4,sw4=top4(ws)
    o1=len(bv);o2=o1+len(K['VI']);o3=o2+len(sv);o4=o3+len(ev); idx=np.vstack([bi,K['F']+o1,si+o2,ei+o3,TF+o4])
    ex_={k:np.vstack([E[k][bv],np.zeros((len(K['VI'])+len(sv)+len(ev),3)),cE(tc,k)[tref] ])*S0 for k,S0 in (('blink',.1),('open',.1),('smile',.1))}
    beard=np.concatenate([jawb[bv],np.zeros(len(region)-len(bv))]); pos=[];nor=[];hair=[]; aoS=None
    kfull=K['F']; KVF=K['VI'][K['F']]
    for i in ids:
        p=PEOPLE[i]; f,V2,X,S=R.retarget(H.body(*p)); D=X-XR; KV=K['V']+(D[ix]*g[:,:,None]).sum(1); push.n=0; KV=push.out(KV,KVF.tolist(),X,[list(q) for q in BFb],.0055); sd_=np.sign(K['V'][:,0]); kl=np.clip((.75*KV[nj:,1].max()/K['V'][nj:,1].max()-KV[:,1])/.03,0,1)*(np.arange(len(KV))>=nj); KV[:,0]=np.where((kl>0)&(sd_!=0),sd_*np.maximum(KV[:,0]*sd_,.006*kl),KV[:,0]); 
        SV=f(shoe.fit(V2),cw(shoe)); EV=f(eye.fit(V2),cw(eye)); TV=f(tc.fit(V2)[tref]+toff,cw(tc)[tref]); bn=nrm(X,bigF); kn=nrm(KV,KVF); sF=np.array([[q[0],q[a],q[a+1]] for q in shoe.F for a in range(1,len(q)-1)]); eF=np.array([[q[0],q[a],q[a+1]] for q in eye.F for a in range(1,len(q)-1)])
        PV=np.vstack([X[bv],KV[K['VI']],SV[sv],EV[ev],TV]); NV=np.vstack([bn[bv],kn[K['VI']],nrm(SV,sF)[sv],nrm(EV,eF)[ev],nrm(TV,TF)]); pos.append(PV); nor.append(NV)
        if aoS is None: aoS=ao(PV,NV,bvh(PV,[t for t in idx if region[t[0]]!=8])); aoS[region==8]=.75; aoS[region==5]=.9
        hs={}
        styles=[0,1,2,8,9] if sex=='male' else [2,3,4,5,10]
        hbv=bvh(X,[list(q) for q in BFb])
        for k in styles+['brow','lash']:
            c=hc[k] if k in hc else brow[ids.index(i)] if k=='brow' else lash; cell=cells[k if k in cells else 'b%d'%ids.index(i) if k=='brow' else 'l']; a,b,t=weld(c.F,c.FT); w=cw(c); Y=f(c.fit(V2),w); FF=np.array([[q[0],q[z],q[z+1]] for q in c.F for z in range(1,len(q)-1)]); n=nrm(Y,FF)
            if k=='brow': bx=np.abs(Y[:,0]); Y[:,1]+=.0050*np.clip(1-(bx-.012)/.028,0,1)+.0015-.0025*np.clip((bx-.036)/.02,0,1)
            ctr=np.array([0,1.66,-.005]); 
            if k not in('brow','lash'): o_=Y-ctr; o_/=np.linalg.norm(o_,axis=1)[:,None]; n=n*np.sign((n*o_).sum(1))[:,None]*.45+o_*.75; n/=np.linalg.norm(n,axis=1)[:,None]
            else: n=n*.2+np.array([0,.1,1]); n/=np.linalg.norm(n,axis=1)[:,None]
            be=cE(c,'blink')*.1 if k=='lash' else np.zeros_like(Y)
            wi,wv=top4(w); y=np.clip((Y[:,1]-1.50)/.18,0,1); r=np.linalg.norm(Y-ctr,axis=1); aoh=np.clip(.35+(r-.085)/.05,.35,1) if k not in('brow','lash') else np.ones(len(Y))
            hs[str(k)]=dict(p=Y[a],n=n[a],uv=huv(c.T[b],cell),si=wi[a],sw=wv[a],bl=be[a],ao=aoh[a],i=t)
        hair.append(hs); print(sex,i,'pushed',push.n,'tall',PV[:,1].max().round(3),flush=True)
    import pickle; pickle.dump(dict(ids=ids,region=region,uv=uvs,si=si4,sw=sw4,idx=idx,ex=ex_,beard=beard,ao=aoS,pos=pos,nor=nor,hair=hair,tone=tone),open(f'out/pack/{sex}.pkl','wb'))
    print(sex,'verts',len(region),'tris',len(idx),'ao',aoS.min(),aoS.mean())

