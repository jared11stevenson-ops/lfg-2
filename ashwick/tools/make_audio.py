"""Synthesizes all music and sound effects. usage: python3 make_audio.py"""
import numpy as np, soundfile as sf, os, sys
from scipy.signal import butter, sosfilt, fftconvolve
from multiprocessing import Pool
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','assets','audio'); SR=32000
R=np.random.default_rng(3)
def flt(x,f,t='low',o=2): return sosfilt(butter(o,f,t,fs=SR,output='sos'),x)
def T(d): return np.arange(int(d*SR))/SR
def env(n,a,r): t=np.arange(n)/SR; return np.minimum(1,t/max(a,1e-4))*np.exp(-t/r)
def noise(d): return R.standard_normal(int(d*SR))
def verb(x,d=1.8,mix=.35): ir=noise(d)*np.exp(-T(d)*4/d); ir=flt(ir,3500); ir/=np.sqrt((ir**2).sum()); w=fftconvolve(x,ir); n=len(x); y=w[:n].copy(); k=min(len(w)-n,n); y[:k]+=w[n:n+k]; return x*(1-mix)+y*mix   # tail wraps: seamless loops
def save(n,x,v=.85): x=np.tanh(x/(np.abs(x).max()+1e-9)*1.15); sf.write(f'{OUT}/{n}.ogg',(x/np.abs(x).max()*v).astype(np.float32),SR,format='OGG',subtype='VORBIS')
hz=lambda m:440*2**((m-69)/12)
# --- sfx
def sweep(f0,f1,d,c=4): t=T(d); f=f1+(f0-f1)*np.exp(-t*c/d); return np.sin(2*np.pi*np.cumsum(f)/SR)
def sfx():
    n=lambda d,a=.001,r=.05,lo=4000:flt(noise(d),lo)*env(int(d*SR),a,r)
    pad=lambda x,d:np.r_[x,np.zeros(max(0,int(d*SR)-len(x)))]
    for i in range(3): save(f'hit{i}',1.2*sweep(190-25*i,45,.22)*env(int(.22*SR),.001,.06)+.8*n(.22,r=.025,lo=5000-900*i)+.35*flt(noise(.22),1200)*env(int(.22*SR),.004,.05))
    for i in range(2): d=.24; t=T(d); save(f'swing{i}',flt(noise(d),[500+300*i,2600+500*i],'band')*np.sin(np.pi*t/d)**2,.4)
    save('heavy',1.6*sweep(140,26,.7)*env(int(.7*SR),.001,.2)+.9*n(.7,r=.05,lo=3200)+.5*flt(noise(.7),[60,300],'band')*env(int(.7*SR),.01,.16)+.35*np.sin(2*np.pi*610*T(.7))*env(int(.7*SR),.001,.03)); save('boom',verb(1.4*sweep(95,24,1.3)*env(int(1.3*SR),.002,.4)+n(1.3,r=.28,lo=1100),1.2,.3))
    save('crit',.8*sweep(260,50,.3)*env(int(.3*SR),.001,.07)+.5*np.sin(2*np.pi*2350*T(.3))*env(int(.3*SR),.001,.06)+n(.3,r=.03))
    d=.9; t=T(d); f=70+35*np.sin(t*7)+25*np.exp(-t*4); g=np.sign(np.sin(2*np.pi*np.cumsum(f)/SR))*(1+.6*noise(d)*.4); save('growl',flt(g,[90,900],'band')*np.sin(np.pi*t/d),.6)
    d=.5; t=T(d); save('die',flt(np.sign(np.sin(2*np.pi*np.cumsum(120-120*t)/SR))*(1+.5*noise(d)),700)*env(len(t),.01,.14),.5)
    d=1.8; t=T(d); f=300+190*np.sin(np.pi*np.minimum(1,t/1.1)); save('howl',verb(flt(sum(np.sin(2*np.pi*np.cumsum(f*k)/SR)/k for k in(1,2,3)),1800)*np.sin(np.pi*t/d)**.7,1.5,.5),.6)
    save('roar',verb(flt(np.sign(np.sin(2*np.pi*np.cumsum(62+14*np.sin(T(1.7)*11))/SR))*(1+noise(1.7)*.7),[50,1100],'band')*np.sin(np.pi*T(1.7)/1.7)**.6,1.4,.4))
    save('pickup',pad(np.sin(2*np.pi*880*T(.07)),.22)*env(int(.22*SR),.001,.06)+np.r_[np.zeros(int(.06*SR)),np.sin(2*np.pi*1320*T(.16))*env(int(.16*SR),.001,.05)][:int(.22*SR)],.35)
    def bell(f,d,r): return sum(a*np.sin(2*np.pi*f*k*T(d))*env(int(d*SR),.001,r/k**.5) for k,a in((.5,.6),(1,1),(1.19,.6),(1.5,.4),(2,.5),(2.74,.3),(4.1,.15)))
    save('bell',verb(bell(196,3.5,1.3),1.8,.3)); save('level',verb(sum(np.r_[np.zeros(int(i*.11*SR)),bell(hz(m),1.6-i*.11,.5)][:int(1.6*SR)] for i,m in enumerate((62,69,74,77))),1.2,.35),.6)
    save('omen',verb(sum(np.r_[np.zeros(int(i*.07*SR)),bell(hz(m),1.8-i*.07,.6)][:int(1.8*SR)] for i,m in enumerate((50,57,62,65)))+.5*choir(62,1.8),1.5,.4),.6); save('perfect',verb(np.sin(2*np.pi*1760*T(.6))*env(int(.6*SR),.001,.12)+.6*np.sin(2*np.pi*2637*T(.6))*env(int(.6*SR),.02,.16)+.4*sweep(90,300,.6)*np.sin(np.pi*T(.6)/.6),1.,.4),.5)
    save('ui',np.sin(2*np.pi*420*T(.07))*env(int(.07*SR),.001,.018)+n(.07,r=.008),.35); save('dodge',flt(noise(.22),900)*np.sin(np.pi*T(.22)/.22),.4); save('hurt',sweep(240,80,.3)*env(int(.3*SR),.001,.08)+n(.3,r=.05,lo=1600))
    save('fire',flt(noise(.7),[120,1900],'band')*env(int(.7*SR),.03,.2)); save('holy',verb(sum(np.sin(2*np.pi*hz(m)*T(1.2)) for m in(62,69,74,78))*np.sin(np.pi*T(1.2)/1.2),1.4,.5),.5)
    t=T(1.3); save('horn',verb(flt(sum(np.sin(2*np.pi*146.8*k*t+.02*np.sin(30*t))/k**.8 for k in range(1,9)),1500)*np.minimum(1,t/.08)*np.minimum(1,(1.3-t)/.3),1.5,.4)); save('arrow',flt(noise(.16),[1500,6000],'band')*env(int(.16*SR),.003,.04),.4); save('hoof',sweep(150,60,.1)*env(int(.1*SR),.001,.025)+n(.1,r=.012),.5)
    save('drum',verb(sweep(110,42,.8)*env(int(.8*SR),.001,.2)+n(.8,r=.02,lo=900)*.5,.9,.25)); d=.5; save('gore',flt(noise(d),700)*env(int(d*SR),.002,.07)*(1+np.sin(T(d)*180)),.6)
def raw(): # flesh, bone and weight
    q=lambda d,a,r,lo: flt(noise(d),lo)*env(int(d*SR),a,r)
    for i in range(3): save(f'thud{i}',1.5*sweep(120-14*i,34,.3)*env(int(.3*SR),.001,.075)+.9*q(.3,.001,.03,900-150*i)+.35*q(.3,.012,.05,2600),.9)
    c=np.zeros(int(.6*SR)); c+=1.7*sweep(92,26,.6)*env(len(c),.001,.16)+.8*q(.6,.001,.05,1100)
    for k in range(6): o=int((.004+.017*k+R.uniform(0,.008))*SR); g=flt(noise(.03),[900,4200],'band')*env(int(.03*SR),.0005,.006); c[o:o+len(g)]+=g*(1-.12*k)*.9
    save('crunch',c,.95)
    t=T(.38); w=flt(noise(.38),[180,1500],'band')*np.sin(np.pi*t/.38)**2; save('whoosh',w,.7)
def weather(): # a rain bed that loops, and thunder a long way off
    L=8.0; x=flt(noise(L+1),[900,7000],'band')*.5+flt(noise(L+1),[200,900],'band')*.7; f=SR; y=x[:int(L*SR)].copy(); k=np.linspace(0,1,f); y[:f]=y[:f]*k**.5+x[int(L*SR):int(L*SR)+f]*(1-k)**.5
    for i in R.integers(0,len(y)-800,900): y[i:i+500]+=np.sin(2*np.pi*R.uniform(900,2600)*np.arange(500)/SR)*np.exp(-np.arange(500)/90)*R.uniform(.2,1.1)
    save('rain',y,.5); d=3.2; n=int(d*SR); t=T(d); g=np.interp(t,[0,.08,.3,.5,.9,1.4,3.2],[0,1,.5,.9,.4,.3,0]); save('thunder',verb(flt(noise(d),[28,260],'band')*g+.35*flt(noise(d),1400)*env(n,.004,.12),1.8,.35),.8)
# --- music: seamless loops
def put(b,x,t,v=1.): 
    i=int(t*SR)%len(b); n=len(b)
    while len(x): k=min(len(x),n-i); b[i:i+k]+=x[:k]*v; x=x[k:]; i=0
def pad_n(m,d,br=900,det=.12):
    t=T(d); x=sum(((hz(m+dd)*t+ph)%1-.5) for dd,ph in((-det,.1),(0,.5),(det,.8),(-12,.3))); return flt(x,br)*np.minimum(1,t/(d*.3))*np.minimum(1,(d-t)/(d*.35))
def choir(m,d): t=T(d); v=1+.006*np.sin(2*np.pi*4.8*t); x=sum(np.sin(2*np.pi*np.cumsum(hz(m)*k*v)/SR)*a for k,a in((1,1),(2,.5),(3,.28),(4,.12),(5,.07))); return (x+flt(noise(d),[500,1100],'band')*.25)*np.sin(np.pi*t/d)**.8
def pluck(m,d=1.6): f=hz(m); t=T(d); return sum(np.sin(2*np.pi*f*k*(1+.0004*k*k)*t)*np.exp(-t*(1.8+k*1.3))/k for k in range(1,7))
def strs(m,d): t=T(d); f=hz(m)*(1+.004*np.sin(2*np.pi*5.5*t)); p=np.cumsum(f)/SR; return flt((p%1-.5)+((p*1.005)%1-.5),2600)*np.minimum(1,t/.02)*np.exp(-t*2.2/d)
def taiko(v=1.): return sweep(120,44,.7)*env(int(.7*SR),.001,.17)*v+flt(noise(.7),1400)*env(int(.7*SR),.001,.02)*.5
def tick(): return flt(noise(.08),[3000,9000],'band')*env(int(.08*SR),.001,.015)
def amb(n,L,ch,mel,wind,extra=None,inst=pluck,br=600):
    b=np.zeros(int(L*SR)); w=noise(L); w=flt(np.r_[w,w[:SR]],wind,'band')[SR//2:SR//2+len(b)]; X=np.linspace(0,1,len(b)); w*=.6+.4*np.sin(2*np.pi*2*X); f=SR; w[:f]=w[:f]*np.linspace(0,1,f)+w[-f:]*0; w[-f:]*=np.linspace(1,0,f); b+=w*.25
    s=L/len(ch)
    for i,c in enumerate(ch):
        for m in c: put(b,pad_n(m,s*1.4,br),i*s,.33)
        put(b,choir(c[-1]+12,s*1.2),i*s,.10)
    for i,m in enumerate(mel):
        if m: put(b,inst(m,2.4),i*L/len(mel),.42)
    if extra: extra(b,L)
    save(n,verb(b,2.6,.4),.6)
def battle(n,bpm,bars,roots,arp,lead,heavy=1.):
    q=60/bpm; L=bars*4*q; b,b2,b3=(np.zeros(int(L*SR)) for _ in range(3))   # three stems: drums, strings, choir
    for i in range(bars):
        r=roots[i%len(roots)]; t=i*4*q
        for j in range(8): put(b2,strs(r+12+arp[(j+i)%len(arp)],q*.5),t+j*q/2,.62); put(b,strs(r,q*.45),t+j*q/2,.6)
        for j,v in((0,1.1),(1.5,.6),(2,1.),(3,.7),(3.5,.8)): put(b,taiko(),t+j*q,v*heavy)
        for j in range(16): put(b2,tick(),t+j*q/4,(.1,.05,.24,.07)[j%4])
        for j in(1,1.25,2.5,2.75,3.25,3.75): put(b3,taiko(.7),t+j*q,.55*heavy)
        put(b3,choir(r+24,4*q),t,.42); put(b3,choir(r+31,4*q),t,.3); put(b,pad_n(r+12,4*q*1.1,700),t,.35)
    for i,m in enumerate(lead):
        if m: put(b3,strs(m,q*1.8)+.5*choir(m,q*1.8),i*L/len(lead),.8)
    k=.62/max(np.abs(x).max() for x in(b,b2,b3)); [sf.write(f'{OUT}/{n}{sfx_}.ogg',np.tanh(verb(x*k*v,1.6,.22)).astype(np.float32),SR,format='OGG',subtype='VORBIS') for x,sfx_,v in((b,'',1.),(b2,'_2',1.05),(b3,'_3',1.))]
def owls(b,L):
    for t in(5,17,29): [put(b,np.sin(2*np.pi*(390-25*k)*T(.35))*np.sin(np.pi*T(.35)/.35),t+k*.55,.12) for k in range(3)]
def bog(b,L): [put(b,sweep(180+R.uniform(0,200),420+R.uniform(0,300),.12)*np.sin(np.pi*T(.12)/.12),R.uniform(0,L),.14) for _ in range(60)]
def embers(b,L): [put(b,tick(),R.uniform(0,L),R.uniform(.05,.3)) for _ in range(260)]
J=dict(sfx=sfx,weather=weather,raw=raw,
 pines=lambda:amb('m_pines',38,[(38,45,53),(36,43,51),(34,41,50),(33,40,49)],[62,0,65,0,0,69,68,0,62,0,60,0,57,0,0,0],[200,700],owls),
 marsh=lambda:amb('m_marsh',38,[(37,44,52),(38,45,53),(37,44,49),(35,42,50)],[0,61,0,64,0,0,62,0,0,56,0,61,0,0,0,57],[90,400],bog),
 ashen=lambda:amb('m_ashen',38,[(36,43,48),(36,42,51),(32,39,48),(31,38,47)],[60,0,0,63,0,0,66,0,0,0,63,0,59,0,0,0],[300,1200],embers),
 town=lambda:amb('m_town',40,[(41,48,57),(38,45,53),(34,41,50),(36,43,52)]*2,[65,69,72,0,70,69,0,62,65,0,62,0,60,64,67,0,65,69,72,74,72,0,69,0,70,0,65,0,64,0,60,0],[300,900],br=750),
 night=lambda:amb('m_night',40,[(38,45,53),(34,41,50),(41,48,57),(36,43,52)],[74,0,77,76,74,0,69,0,70,0,74,72,70,0,65,0,69,0,72,74,77,0,76,0,72,0,67,0,69,0,0,0],[400,1500],owls,br=900),
 horde=lambda:battle('m_horde',138,16,[38,38,34,36],[0,3,7,3,0,8,7,3],[0]*16+[74,0,77,76,0,74,72,0]+[69]+[0]*7),
 b0=lambda:battle('m_boss_pale',124,16,[38,37,34,33],[0,3,6,3,7,3,6,3],[74,0,77,0,81,80,77,0,74,0,73,0,69,0,0,0]*2,1.1),
 b1=lambda:battle('m_boss_mire',104,14,[33,34,33,31],[0,1,7,1,6,1,7,3],[69,0,0,70,0,0,64,0,69,0,72,0,70,0]*2,1.3),
 b2=lambda:battle('m_boss_stag',150,18,[36,36,39,34],[0,7,3,7,8,7,3,2],[72,0,75,0,79,0,78,75,72,0,0,67,0,0,72,0,74,0]*2,1.25))
def go(k): J[k](); print(k)
if __name__=='__main__':
    os.makedirs(OUT,exist_ok=True)
    with Pool(4) as p: p.map(go,sys.argv[1:] or J,1)
