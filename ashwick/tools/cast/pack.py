"""Writes the finished character: skinned mesh, skeleton (identity rests, so scripts can pose it), and its motion set."""
import json, struct, numpy as np
import motion as M
EXTRA={'hair1':('head',(0,-.02,-.07)),'hair2':('hair1',(0,-.2,-.03)),'cape1':('chest',(0,.1,-.12)),'cape2':('cape1',(0,-.35,-.05)),'cape3':('cape2',(0,-.35,-.05)),'skirtF':('hips',(0,0,.08)),'skirtB':('hips',(0,0,-.08))}
def warp(a,p,b,hit=.36): # wind up, strike on the beat, follow through
    def f(u): return np.where(u<hit,a+(p-a)*(np.clip(u/hit,0,1)**1.7),p+(b-p)*(1-(1-np.clip((u-hit)/(1-hit),0,1))**1.8))
    return f
# name: (clip, from, to, seconds, options)
FIGHT={'idle':('Sword_Idle',0,1,2.2,dict(loop=1)),'run':('Sprint_Loop',0,1,.6,dict(loop=1)),'walk':('Walk_Loop',0,1,1.1,dict(loop=1)),
 'atk1':('Sword_Regular_A',0,1,.42,dict(hit=.36)),'atk2':('Sword_Regular_B',0,1,.42,dict(hit=.36)),'atk3':('Sword_Regular_C',.08,.62,.6,dict(hit=.38)),'heavy':('Sword_Attack',.0,.72,.75,dict(hit=.4)),'stab':('Punch_Cross',.05,.75,.4,dict(hit=.36)),'stab2':('Sword_Dash_RM',.25,.8,.36,dict(hit=.36)),
 'upper':('Melee_Hook',0,1,.44,dict(hit=.36)),'smash':('TreeChopping_Loop',0,1,.66,dict(hit=.4)),'spin':('Sword_Regular_B',0,1,.46,dict(hit=.4,turn=360)),'cast':('Spell_Simple_Shoot',0,1,.6,dict(hit=.3)),'shoot':('OverhandThrow',.1,.8,.4,dict(hit=.36)),'ult':('Chest_Open',.0,1,.7,dict(hit=.45)),
 'dodge':('Roll',.05,.62,.36,{}),'hit':('Hit_Chest',0,1,.3,{}),'death':('Death01',0,1,1.3,{}),'work':('Farm_Harvest',0,1,2.2,dict(loop=1)),'talk':('Idle_Talking_Loop',0,1,2.9,dict(loop=1))}
def rq(m): return M.mq(m[None])[0]
def write(s,out,motions=None):
    J=s.J; L=s.L; me=L.data; me.calc_loop_triangles(); nl=len(me.loops); tri=np.empty(len(me.loop_triangles)*3,int); me.loop_triangles.foreach_get('loops',tri); vi=np.empty(nl,int); me.loops.foreach_get('vertex_index',vi); P=np.empty(len(me.vertices)*3); me.vertices.foreach_get('co',P); P=P.reshape(-1,3); N=np.empty(nl*3); me.corner_normals.foreach_get('vector',N); N=N.reshape(-1,3); U=np.empty(nl*2); me.uv_layers.active.data.foreach_get('uv',U); U=U.reshape(-1,2)
    key=np.c_[vi,np.round(U*8192),np.round(N*100)].astype(int); _,fi,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); inv=inv.ravel(); idx=inv[tri]; v=vi[fi]; pos=P[v]; nor=N[fi]; uv=np.c_[U[fi][:,0],1-U[fi][:,1]]
    bones=[b for b in J if not b.startswith('_')]; pt={b:J[b][0] for b in bones}; par={b:J[b][1] for b in bones}
    for b,(p,o) in (EXTRA if 'head' in J else {}).items(): bones.append(b); par[b]=p; pt[b]=pt[p]+np.array(o)
    for sd in ('LR' if 'head' in J else ''): bones.append('grip'+sd); par['grip'+sd]='hand'+sd; pt['grip'+sd]=s.grip[sd][0]
    gn=[g.name for g in L.vertex_groups]; W=np.zeros((len(me.vertices),len(bones)))
    for i,q in enumerate(me.vertices):
        for g in q.groups:
            if gn[g.group] in bones: W[i,bones.index(gn[g.group])]+=g.weight
    W[W.sum(1)<1e-4,bones.index('hips' if 'hips' in bones else 'body')]=1; ix=np.argsort(-W,1)[:,:4]; w=np.take_along_axis(W,ix,1); w/=w.sum(1,keepdims=True)
    bv=[];acc=[];buf=bytearray()
    def a(x,ct,ty,mm=False,tgt=None):
        x=np.ascontiguousarray(x); b=x.tobytes(); buf.extend(b'\0'*(-len(buf)%4)); d=dict(buffer=0,byteOffset=len(buf),byteLength=len(b)); buf.extend(b)
        if tgt: d['target']=tgt
        bv.append(d); q=dict(bufferView=len(bv)-1,componentType=ct,count=len(x),type=ty)
        if mm: q['min']=np.atleast_1d(x.min(0)).tolist(); q['max']=np.atleast_1d(x.max(0)).tolist()
        acc.append(q); return len(acc)-1
    f32=lambda x:np.asarray(x,np.float32)
    at=dict(POSITION=a(f32(pos),5126,'VEC3',True,34962),NORMAL=a(f32(nor),5126,'VEC3',tgt=34962),TEXCOORD_0=a(f32(uv),5126,'VEC2',tgt=34962),JOINTS_0=a(ix[v].astype(np.uint8),5121,'VEC4',tgt=34962),WEIGHTS_0=a(f32(w[v]),5126,'VEC4',tgt=34962)); fa=a(idx.astype(np.uint32),5125,'SCALAR',tgt=34963)
    nodes=[]; ibm=[]
    for b in bones:
        p=par[b]; q=dict(name=b,translation=(pt[b]-(pt[p] if p else 0)).tolist()); m=np.eye(4); m[:3,3]=-pt[b]
        if b.startswith('grip'): r=s.grip[b[-1]][1]; q['rotation']=rq(r).tolist(); R=np.eye(4); R[:3,:3]=r.T; m=R@m
        ch=[i for i,c in enumerate(bones) if par[c]==b]
        if ch: q['children']=ch
        nodes.append(q); ibm.append(m.T)
    ib=a(f32(np.array(ibm).reshape(-1,16)),5126,'MAT4'); nodes.append(dict(name=s.n,mesh=0,skin=0)); an=[]
    mo=s.sp.get('motion',{}); tr=getattr(s,'made',{}); root='hips' if 'hips' in bones else 'body'
    for n,(T,K) in tr.items(): # worked-out motion
        ti=a(f32(T),5126,'SCALAR',True); S=[];C=[]
        for b in K[0][0]:
            z=M.mq(np.stack([k[0][b] for k in K]))
            for g in range(1,len(z)):
                if z[g]@z[g-1]<0: z[g]*=-1
            S.append(dict(input=ti,output=a(f32(z),5126,'VEC4'),interpolation='LINEAR')); C.append(dict(sampler=len(S)-1,target=dict(node=bones.index(b),path='rotation')))
        S.append(dict(input=ti,output=a(f32(np.stack([k[1] for k in K])+nodes[bones.index(root)]['translation']),5126,'VEC3'),interpolation='LINEAR')); C.append(dict(sampler=len(S)-1,target=dict(node=bones.index(root),path='translation'))); an.append(dict(name=n,samplers=S,channels=C))
    for n,(c,t0,t1,dur,o) in ({} if tr else mo if 'fall' in mo else {**FIGHT,**mo}).items():
        o=dict(o); hit=o.pop('hit',None); turn=o.pop('turn',0); loop=bool(o.pop('loop',0)); k=max(5,int(round(dur*(20 if loop else 30)))+1); u=np.linspace(0,1,k); src=t0+(t1-t0)*u; kw=dict(add=o.get('add',{}),amp=o.get('amp',{}),mirror=o.get('mirror',False))
        if hit: # find the moment the hand moves fastest
            tt,q,_=M.clip(J,c,t0,t1,n=40,mirror=kw['mirror']); h=hand(J,q,'R'); sp=np.linalg.norm(np.diff(h,axis=0),axis=1); sp=np.convolve(sp,[.25,.5,.25],'same'); pk=t0+(t1-t0)*float(np.clip((sp[2:-4].argmax()+3)/39,.12,.8)); src=warp(t0,pk,t1,hit)(u)
        _,Q,off=M.clip(J,c,0,1,n=121,loop=False,**kw); D=[]; f=src*120; i=np.clip(f.astype(int),0,119); r=f-i; ti=a(f32(u*dur),5126,'SCALAR',True); S=[];C=[]
        base=M.clip(J,c,0,1,n=121)[2] if 0 else None; of=off[i]*(1-r[:,None])+off[i+1]*r[:,None]
        if n in('dodge',): of[:,[0,2]]=0
        for b,q in Q.items():
            z=M.slerp(q[i],q[i+1],r)
            if b=='hips' and turn: y=np.radians(turn)*(u*u*(3-2*u)); z=M.mq(np.einsum('tij,tjk->tik',np.stack([M.euler((0,np.degrees(g),0)) for g in y]),M.qm(z)))
            for g in range(1,k):
                if z[g]@z[g-1]<0: z[g]*=-1
            if loop: z[-1]=z[0]*np.sign(z[0]@z[-1])
            S.append(dict(input=ti,output=a(f32(z),5126,'VEC4'),interpolation='LINEAR')); C.append(dict(sampler=len(S)-1,target=dict(node=bones.index(b),path='rotation')))
        if loop: of[-1]=of[0]
        S.append(dict(input=ti,output=a(f32(of+nodes[bones.index('hips')]['translation']),5126,'VEC3'),interpolation='LINEAR')); C.append(dict(sampler=len(S)-1,target=dict(node=bones.index('hips'),path='translation'))); an.append(dict(name=n,samplers=S,channels=C))
    j=dict(asset=dict(version='2.0',generator='ashwick cast'),scene=0,scenes=[dict(nodes=[0,len(nodes)-1])],nodes=nodes,meshes=[dict(name=s.n,primitives=[dict(attributes=at,indices=fa,material=0)])],materials=[dict(name='cast_'+s.n,pbrMetallicRoughness=dict(metallicFactor=0,roughnessFactor=.8))],skins=[dict(joints=list(range(len(bones))),inverseBindMatrices=ib,skeleton=0)],animations=an,buffers=[dict(byteLength=len(buf))],bufferViews=bv,accessors=acc)
    b=json.dumps(j,separators=(',',':')).encode(); b+=b' '*(-len(b)%4); buf+=b'\0'*(-len(buf)%4)
    open(f'{out}/{s.n}.glb','wb').write(struct.pack('<4sII',b'glTF',2,28+len(b)+len(buf))+struct.pack('<I4s',len(b),b'JSON')+b+struct.pack('<I4s',len(buf),b'BIN\0')+bytes(buf)); print(s.n,'verts',len(pos),'tris',len(idx)//3,'bones',len(bones))
def hand(J,Q,sd):
    """where the hand goes, from local rotations"""
    ch=['hips','spine','chest','clav'+sd,'upArm'+sd,'fore'+sd,'hand'+sd,'fing1'+sd]; R=None; p=None; prev=None
    for b in ch:
        o=J[b][0]-(J[prev][0] if prev else 0); q=M.qm(Q[b])
        if R is None: p=np.tile(o,(len(q),1)); R=q
        else: p=p+np.einsum('tij,j->ti',R,o); R=np.einsum('tij,tjk->tik',R,q)
        prev=b
    return p
