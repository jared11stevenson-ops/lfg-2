"""Quantise every athlete into one binary."""
import pickle,json,numpy as np
LO=np.array([-1.0,-.05,-.45]);HI=np.array([1.0,2.0,.45]); buf=bytearray(); A={}
def put(n,a,comp):
    while len(buf)%4: buf.append(0)
    a=np.ascontiguousarray(a); A[n]=dict(t=a.dtype.name,o=len(buf),n=int(a.size),c=comp); buf.extend(a.tobytes())
def qp(P): return np.clip((P-LO)/(HI-LO)*65535,0,65535).round().astype(np.uint16)
def oct_(N):
    N=N/np.maximum(np.linalg.norm(N,axis=1),1e-9)[:,None]; p=N[:,:2]/np.abs(N).sum(1)[:,None]; m=N[:,2]<0; q=(1-np.abs(p[:,::-1]))*np.where(p>=0,1,-1); p[m]=q[m]; return (np.clip(p,-1,1)*127).round().astype(np.int8)
def qw(w): v=np.floor(w*255).astype(int); v[:,0]+=255-v.sum(1); return v.astype(np.uint8)
def qu(u): return np.clip(u*65535,0,65535).round().astype(np.uint16)
meta=dict(lo=LO.tolist(),hi=HI.tolist(),people=[None]*12,ex=.03)
for s,x in enumerate(('male','female')):
    d=pickle.load(open(f'out/pack/{x}.pkl','rb')); put(x+'.uv',qu(d['uv']),2); put(x+'.si',d['si'].astype(np.uint8),4); put(x+'.sw',qw(d['sw']),4)
    put(x+'.rg',np.stack([d['region']*20,np.nan_to_num(d['ao']).clip(0,1)*255,d['beard'].clip(0,1)*255,np.zeros(len(d['region']))],1).round().astype(np.uint8),4)
    for k in('blink','open','smile'): e=d['ex'][k]; print(x,k,np.abs(e).max()); put(x+'.'+k,np.hstack([np.clip(e/.03*127,-127,127),np.zeros((len(e),1))]).round().astype(np.int8),4)
    put(x+'.i',d['idx'].astype(np.uint16).ravel(),1)
    for n,i in enumerate(d['ids']):
        put(f'p{i}.p',qp(d['pos'][n]),3); put(f'p{i}.n',oct_(d['nor'][n]),2)
        eye=d['pos'][n][d['region']==5]; meta['people'][i]=dict(sex=s,eyeY=float(eye[:,1].mean()),eyeZ=float(eye[:,2].max()),top=float(d['pos'][n][:,1].max()))
        for k,h in d['hair'][n].items():
            if n==0:
                Z=np.zeros(len(h['ao'])); put(f'{x}h{k}.si',h['si'].astype(np.uint8),4); put(f'{x}h{k}.sw',qw(h['sw']),4); put(f'{x}h{k}.ao',np.stack([np.clip(h['ao'],0,1)*255,Z+dict(brow=1,lash=2).get(k,0)*100,Z,Z],1).astype(np.uint8),4); put(f'{x}h{k}.bl',np.hstack([np.clip(h['bl']/.03*127,-127,127),Z[:,None]]).round().astype(np.int8),4)
            if n==0 and k!='brow': put(f'{x}h{k}.uv',qu(h['uv']),2); put(f'{x}h{k}.i',h['i'].astype(np.uint16).ravel(),1)
            if k=='brow': put(f'p{i}hbrow.uv',qu(h['uv']),2); put(f'p{i}hbrow.i',h['i'].astype(np.uint16).ravel(),1)
            if k=='brow': W0=len(h['p']); assert True; put(f'p{i}hbrow.si',h['si'].astype(np.uint8),4); put(f'p{i}hbrow.sw',qw(h['sw']),4)
            put(f'p{i}h{k}.p',qp(h['p']),3); put(f'p{i}h{k}.n',oct_(h['n']),2)
    meta['tone']=d['tone']
json.dump(dict(meta=meta,A=A),open('out/pack/raw.json','w')); open('out/pack/raw.bin','wb').write(buf); print(len(buf)/1e6,'MB')
