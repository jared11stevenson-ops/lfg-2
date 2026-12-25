"""Synthesises the Ollie Almost theme and the two cue tracks. Original melody, no samples."""
import json, wave, numpy as np
SR=44100; S=json.load(open('song.json')); B=S['beat']; E=B/3; rng=np.random.default_rng(7)
N={'C':0,'D':2,'E':4,'F':5,'G':7,'A':9,'B':11}
hz=lambda n:440*2**((N[n[0]]+12*(int(n[-1])+1)-69)/12)
CH={'C':('C3',['E4','G4','C5']),'G':('G2',['D4','G4','B4']),'F':('F2',['F4','A4','C5']),'Dm':('D3',['D4','F4','A4'])}
T=lambda d:np.arange(int(d*SR))/SR
def put(b,t,x,g=1):
    i=int(t*SR); n=min(len(x),len(b)-i)
    if n>0: b[i:i+n]+=x[:n]*g
def kazoo(f,d):
    t=T(d); v=1+.006*np.sin(2*np.pi*5.6*t)*np.minimum(1,t*5); ph=2*np.pi*np.cumsum(f*v)/SR
    x=sum(np.sin(k*ph)*a for k,a in [(1,1),(2,.55),(3,.5),(4,.22),(5,.18),(6,.08)])
    return x*np.minimum(1,t/.018)*np.minimum(1,(d-t)/.05)*.3
def bell(f,d=.9):
    t=T(d); return (np.sin(2*np.pi*f*2*t)+.4*np.sin(2*np.pi*f*5.4*t)*np.exp(-t*18))*np.exp(-t*6)
def tuba(f,d=.34):
    t=T(d); x=sum(np.sin(2*np.pi*f*k*t)*a for k,a in [(1,1),(2,.6),(3,.35),(4,.15)])
    return x*np.minimum(1,t/.015)*np.minimum(1,(d-t)/.06)
def pluck(f,d=.3):
    n=int(SR/f); buf=rng.uniform(-1,1,n); out=np.empty(int(d*SR))
    for i in range(0,len(out),n):
        out[i:i+n]=buf[:len(out[i:i+n])]; buf=.985*(.5*buf+.5*np.roll(buf,1))
    return out
def block(f=900):
    t=T(.06); return np.sin(2*np.pi*f*t)*np.exp(-t*70)
def crash():
    t=T(1.1); return np.diff(rng.normal(size=len(t)+1))*np.exp(-t*4)
def slide(a,b,d):
    t=T(d); f=a*(b/a)**(t/d); return np.sin(2*np.pi*np.cumsum(f)/SR)*np.minimum(1,t/.02)*np.minimum(1,(d-t)/.05)
def thud():
    t=T(.35); return np.sin(2*np.pi*(55+70*np.exp(-t*25))*t)*np.exp(-t*9)+.4*rng.normal(size=len(t))*np.exp(-t*50)
def oompah(b,t,c):
    root,tri=CH[c]; put(b,t,tuba(hz(root)),.34); put(b,t,block(700),.13)
    for k in (1,2):
        put(b,t+k*E,block(1100),.07)
        for n in tri: put(b,t+k*E,pluck(hz(n)),.13)
def hits(b,t):  # "Close e-nough!"
    for k,(l,r) in enumerate([('G5','G2'),('B5','G2'),('C5','C3')]):
        for m in (1,.5): put(b,t+k*B*.667,kazoo(hz(l)*m,.3 if k<2 else .7),.7)
        put(b,t+k*B*.667,tuba(hz(r),.35),.4); put(b,t+k*B*.667,crash(),.16)
def line(b,t0,i):
    for c in range(4): oompah(b,t0+c*B,S['chords'][i][c])
    for g,cell in enumerate(S['melody'][i]):
        ns=cell.split(); t=t0-len(ns)*E if g==0 else t0+(g-1)*B
        for n in ns:
            n,_,k=n.partition(':'); d=(int(k) if k else (2.2 if g==4 else 1))*E
            put(b,t,kazoo(hz(n),d*.94),.62); put(b,t,bell(hz(n)),.11); t+=d
def save(name,b):  # old-radio band plus a little crackle
    F=np.fft.rfft(b); f=np.fft.rfftfreq(len(b),1/SR)
    b=np.fft.irfft(F*(f**2/(f**2+90**2))/(1+(f/5200)**4),len(b))
    cr=(rng.random(len(b))>.99985)*rng.uniform(-1,1,len(b))
    b=np.tanh(b*1.5)+np.convolve(cr,np.exp(-np.arange(60)/9),'same')*.10+rng.normal(size=len(b))*.003
    b=b/np.abs(b).max()*.89; w=wave.open(name,'wb'); w.setparams((1,2,SR,0,'NONE','')); w.writeframes((b*32767).astype('<i2').tobytes())
new=lambda d:np.zeros(int(d*SR))
b=new(48*B)
for c,k in enumerate(['C','C','G','G']): oompah(b,c*B,k)
for v in (0,1):
    s=(4+20*v)*B
    for i in range(4): line(b,s+i*4*B,i)
    hits(b,s+16*B+.05)
for c,k in enumerate(['C','G','C']): oompah(b,(44+c)*B,k)
put(b,47*B,bell(hz('C5')),.4); save('sing.wav',b)
b=new(12)  # Bear or rabbit
for c in range(int(10/B)): oompah(b,c*B,['C','C','G','G','G','G','C','C'][c%8])
for t in (2.2,4.6): put(b,t,slide(300,900,.25),.4); put(b,t+.25,thud(),.7)
put(b,7,slide(1000,250,.3),.4); hits(b,10.05); save('bear.wav',b)
b=new(16)  # No record: metronome, stamp, then the band bursts in
for i in range(20): put(b,i*.5,block(1500 if i%4 else 1900),.3)
put(b,4.0,thud(),1.3); put(b,6.3,slide(200,520,1.4),.16); put(b,9.0,slide(520,180,.25),.3)
hits(b,10.05)
for c in range(6): oompah(b,12+c*B,['C','G','C','C','G','C'][c])
put(b,15.36,bell(hz('C5')),.4); save('record.wav',b)
