"""Synthesizes every sound and music cue from scratch (numpy only), encodes to ogg."""
import numpy as np, subprocess, os, sys
SR=44100; OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../assets/audio'); R=np.random.default_rng(7)
T=lambda d:np.arange(int(SR*d))/SR
nz=lambda d:R.uniform(-1,1,int(SR*d))
def filt(x,lo=None,hi=None,loop=False):
    n=len(x); X=np.fft.rfft(x if loop else np.r_[x,np.zeros(n)]); f=np.fft.rfftfreq(n if loop else 2*n,1/SR); g=np.ones_like(f)
    if hi: g/=np.sqrt(1+(f/hi)**6)
    if lo: g*=1/np.sqrt(1+(lo/np.maximum(f,1e-3))**6)
    return np.fft.irfft(X*g)[:n]
ex=lambda d,k:np.exp(-T(d)*k)
sweep=lambda d,a,b,k:np.sin(2*np.pi*np.cumsum(b+(a-b)*np.exp(-T(d)*k))/SR)
def rev(x,s=1.2,mix=.25):
    ir=nz(s)*np.exp(-T(s)*5/s); ir=filt(ir,200,5000); n=len(x)+len(ir); y=np.fft.irfft(np.fft.rfft(x,n)*np.fft.rfft(ir,n),n); y/=max(abs(y).max(),1e-9); return np.r_[x,np.zeros(len(ir))]*(1-mix)+y*mix*abs(x).max()
def save(n,x,g=.9,st=None):
    x=np.stack([x,x if st is None else st],1) if x.ndim==1 else x
    x=x/max(abs(x).max(),1e-9)*g; p=subprocess.Popen(['ffmpeg','-y','-loglevel','error','-f','f32le','-ar',str(SR),'-ac','2','-i','-','-c:a','libvorbis','-q:a','4',f'{OUT}/{n}.ogg'],stdin=subprocess.PIPE); p.communicate(x.astype('<f4').tobytes())
def sfx():
    s=np.tanh
    save('shot',rev(s(3*(filt(nz(.22),300,7000)*ex(.22,38)+sweep(.22,420,70,40)*ex(.22,22))),.7,.18))
    save('shotgun',rev(s(4*(filt(nz(.5),80,4200)*ex(.5,16)+sweep(.5,220,38,22)*ex(.5,10))),1.1,.25))
    save('enemy_shot',rev(s(2*(sweep(.25,1500,180,22)*ex(.25,18)+filt(nz(.25),800,5000)*ex(.25,40)*.6)),.6,.2),.7)
    save('rail',rev(s(3*(sweep(.8,2400,45,9)*ex(.8,5)+filt(nz(.8),200,9000)*ex(.8,12))),1.4,.3))
    save('boom',rev(s(5*(filt(nz(1.4),20,900)*ex(1.4,4)+sweep(1.4,110,24,8)*ex(1.4,3.5))),1.8,.3))
    save('slam',rev(s(5*(sweep(1.,90,22,7)*ex(1.,4)+filt(nz(1.),40,1800)*ex(1.,9))),1.5,.25))
    g=sum(np.sin(2*np.pi*f*T(1.))*ex(1.,R.uniform(6,18))*R.uniform(.3,1) for f in R.uniform(1800,9000,26)); save('glass',rev(g/6+filt(nz(1.),3000,None)*ex(1.,14),1.2,.3),.75)
    save('hit',s(3*(filt(nz(.09),500,4000)*ex(.09,55)+sweep(.09,240,90,50)*ex(.09,40))),.7)
    save('shield',rev((np.sin(2*np.pi*880*T(.3))+np.sin(2*np.pi*1327*T(.3))+np.sin(2*np.pi*2210*T(.3))*.5)*ex(.3,16),.8,.3),.5)
    save('hurt',s(3*(sweep(.25,160,60,20)*ex(.25,14)+filt(nz(.25),100,900)*ex(.25,20))),.8)
    for i in range(3): save(f'step{i}',filt(nz(.13),90+30*i,1400+500*i)*ex(.13,38+6*i)+sweep(.13,120,55,40)*ex(.13,40)*.7,.45)
    c=np.zeros(int(SR*.9)); 
    for t,f in((0,1800),(.12,1100),(.55,2400),(.66,1500)): k=filt(nz(.05),f*.6,f*2.2)*ex(.05,90); i=int(t*SR); c[i:i+len(k)]+=k
    save('reload',c,.6); save('empty',filt(nz(.04),1500,6000)*ex(.04,120),.4)
    save('dodge',filt(nz(.35),300,2200)*np.sin(np.pi*T(.35)/.35)**2,.45)
    save('ui',(np.sin(2*np.pi*620*T(.09))+.4*np.sin(2*np.pi*1240*T(.09)))*ex(.09,40),.35)
    save('ui_ok',np.r_[np.sin(2*np.pi*440*T(.07))*ex(.07,20),np.sin(2*np.pi*660*T(.2))*ex(.2,18)],.4)
    save('pickup',rev(np.r_[np.sin(2*np.pi*523*T(.07)),np.sin(2*np.pi*784*T(.07)),np.sin(2*np.pi*1046*T(.25))*ex(.25,12)],.8,.3),.45)
    d=1.2; gl=np.repeat(R.uniform(200,3200,40),int(SR*d/40)); save('hijack',s(2*np.sign(np.sin(2*np.pi*np.cumsum(gl)/SR))*.4+filt(nz(d),1000,6000)[:len(gl)]*.5)*np.linspace(1,.3,len(gl)),.5)
    save('alert',rev(np.r_[np.sin(2*np.pi*740*T(.1)),np.zeros(1500),np.sin(2*np.pi*988*T(.2))*ex(.2,9)],.6,.25),.5)
    save('zap',s(4*filt(nz(.5),600,7000)*np.sign(np.sin(2*np.pi*60*T(.5)))*ex(.5,7)+sweep(.5,300,90,8)*ex(.5,6)),.6)
    save('dash',rev(sweep(.4,200,1600,-4)*np.sin(np.pi*T(.4)/.4)+filt(nz(.4),800,6000)*ex(.4,9)*.5,.8,.3),.5)
    save('whoosh',filt(nz(.8),120,1400)*np.sin(np.pi*T(.8)/.8)**3,.6)
    save('takedown',s(4*(sweep(.3,130,45,18)*ex(.3,12)+filt(nz(.3),400,2500)*ex(.3,30))),.8)
    save('focus_in',rev(sweep(.9,600,60,4)*ex(.9,3)+filt(nz(.9),60,400)*ex(.9,4),1.2,.35),.6)
    save('stinger',rev(s(3*sum(np.sin(2*np.pi*f*T(2.2)+3*np.sin(2*np.pi*f*T(2.2))*ex(2.2,2)) for f in(55,58.3,110,164.8))/4)*ex(2.2,1.5),2,.35),.8)
    ap=filt(nz(4.),700,5000,True)*(.5+.5*np.abs(filt(nz(4.),6,40,True))/.02).clip(0,2.5); save('applause',ap,.35)
    a=filt(nz(8.),900,9000,True)*.5+filt(nz(8.),80,500,True)*.6; b=filt(nz(8.),900,9000,True)*.5+filt(nz(8.),80,500,True)*.6
    for _ in range(900):
        i=R.integers(0,len(a)-900); f=R.uniform(1500,5000); d=np.sin(2*np.pi*f*T(.02))*ex(.02,250)*R.uniform(.05,.35); (a if R.random()<.5 else b)[i:i+len(d)]+=d
    save('rain',a,.4,b)
    h=sum(np.sin(2*np.pi*f*T(8.))*w for f,w in((60,1),(120,.5),(180,.2),(55,.6))); save('hum',h/2+filt(nz(8.),40,300,True)*2,.3)
    w=filt(nz(8.),100,700,True)*(1+.6*np.sin(2*np.pi*T(8.)/8*2)); save('wind',w,.45,np.roll(w,9000))
# ---- music: 100 bpm, 16 bars; explore and combat are stems of one tune and crossfade in game
def note(n): return 55*2**(n/12)
def music(name):
    boss=name=='boss'; bpm=126 if boss else 100; beat=60/bpm; bars=16; N=int(round(bars*4*beat*SR)); L=np.zeros(N); Rr=np.zeros(N)
    def put(t,x,g=1.,pan=0.):
        i=np.arange(len(x)); i=(i+int(t*SR))%N; np.add.at(L,i,x*g*min(1,1-pan)); np.add.at(Rr,i,x*g*min(1,1+pan))
    saw=lambda f,d,det=.004:sum(((T(d)*f*(1+k*det)+R.random())%1)*2-1 for k in(-1,0,1))/3
    env=lambda d,a,r:np.minimum(1,T(d)/a)*np.minimum(1,(d-T(d))/r)
    roots=[0,0,-4,-4,3,3,-2,-1] if not boss else [0,0,1,1,-4,-4,-2,-1]
    chords={0:(0,3,7,14),-4:(-4,0,3,10),3:(3,7,10,14),-2:(-2,2,5,12),-1:(-1,2,5,8),1:(1,5,8,12)}
    kick=np.tanh(3*sweep(.35,170,42,28)*ex(.35,9)); sn=rev(filt(nz(.25),900,8000)*ex(.25,17)+sweep(.25,260,160,30)*ex(.25,20)*.7,.7,.25); hat=filt(nz(.06),7000)*ex(.06,75); ohat=filt(nz(.2),6000)*ex(.2,16)
    for b in range(bars):
        t0=b*4*beat; r=roots[(b//1)%8 if boss else (b//2)%8]; d=4*beat
        if name in('explore','menu'):
            for i,c in enumerate(chords[r]): f=note(c+24); d2=d+1.; put(t0,filt(saw(f,d2,.006),90,750+350*(i%2))*env(d2,1.2,1.4),.16,(-1)**i*.45)
            put(t0,np.sin(2*np.pi*note(r)*T(d))*env(d,.05,.4),.38)
            mel=[(0,19),(1.5,22),(3,15)] if b%4==0 else [(0,14),(2.5,12)] if b%4==2 else [(1,26)] if b%4==3 else []
            for o,n in mel: f=note(n+24); x=np.sin(2*np.pi*f*T(1.6)+1.8*np.sin(2*np.pi*f*2*T(1.6))*ex(1.6,6))*ex(1.6,3); y=rev(x,2.2,.5); put(t0+o*beat,y,.20,.3 if b%2 else -.3)
            if name=='explore':
                for e in range(16): put(t0+e*beat/4,filt(saw(note(r+12),.12),60,500+250*(e%4))*ex(.12,22),.24 if e%4!=0 else .1)
                for e in(2,6,10,14): put(t0+e*beat/4,hat,.07,.4)
        if name=='combat' or boss:
            for q in range(4): put(t0+q*beat,kick,.85)
            put(t0+beat,sn,.5);put(t0+3*beat,sn,.5)
            for e in range(16): put(t0+e*beat/4,hat,.16 if e%2 else .09,.35)
            put(t0+3.5*beat,ohat,.18,-.3)
            pat=[0,0,12,0,0,10,0,12,0,0,12,3,0,7,10,12]
            for e in range(16): f=note(r+pat[e]); x=np.tanh((5 if boss else 3)*filt(saw(f,.17,.008),40,900+(1400 if e%3==0 else 0)))*ex(.17,10); put(t0+e*beat/4,x,.34)
            if b%2==0:
                for i,c in enumerate(chords[r][:3]): f=note(c+24); x=np.tanh(2.5*filt(saw(f,.55,.01),180,2600))*ex(.55,5); put(t0,rev(x,1.2,.3),.22,(-1)**i*.5); put(t0+1.5*beat,rev(x,1.2,.3),.16,(-1)**i*.5)
            if boss:
                for e,n in enumerate((24,27,31,27,24,27,32,31)): f=note(n+r*0+12+ (1 if r==1 else 0)); x=np.sign(np.sin(2*np.pi*f*T(.2)))*ex(.2,11); put(t0+e*beat/2,filt(x,300,3800),.10,.5*(-1)**e)
                if b%8==7:
                    for e in range(8): put(t0+(2+e/4)*beat,sn,.18+.05*e)
    save('music_'+name,np.stack([np.tanh(L*1.1),np.tanh(Rr*1.1)],1),.8)
a=sys.argv[1]
sfx() if a=='sfx' else music(a)
