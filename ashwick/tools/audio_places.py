"""Sounds of the named places and of the forest left alone. usage: python3 audio_places.py"""
from make_audio import *
def E(d,a,r): return env(int(d*SR),a,r)
def tone(f,d): return np.sin(2*np.pi*f*T(d))
def mk():
    # harmonium: four reedy notes, the last a hair flat
    x=np.zeros(int(4.2*SR))
    for i,(m,cents) in enumerate(((57,0),(60,0),(64,0),(62,-28))):
        d=1.5 if i==3 else 1.0; f=hz(m+cents/100); t=T(d); y=sum(np.sin(2*np.pi*f*k*t+.3*k)/k**1.1 for k in range(1,11))+.5*sum(np.sin(2*np.pi*f*1.006*k*t)/k**1.2 for k in range(1,9)); y*=np.minimum(1,t/.09)*np.minimum(1,(d-t)/.22)*(1+.06*np.sin(2*np.pi*5*t)); o=int(i*.72*SR); x[o:o+len(y)]+=y
    save('organ',verb(flt(x,2400),1.9,.35),.6)
    # crow: two rough calls
    x=np.zeros(int(1.3*SR))
    for o,l,b in((.0,.3,1.),(.42,.36,.9)): t=T(l); f=(520*b)*(1-.22*t/l)+18*np.sin(2*np.pi*31*t); s=np.sign(np.sin(2*np.pi*np.cumsum(f)/SR))*(1+.8*noise(l)); s=flt(s,[700,2900],'band')*np.minimum(1,t/.02)*np.minimum(1,(l-t)/.09); i=int(o*SR); x[i:i+len(s)]+=s
    save('caw',verb(x,1.6,.45),.5)
    d=1.1; t=T(d); f=np.zeros(len(t)); w=flt(noise(d),[300,2600],'band')*np.clip(np.sin(2*np.pi*(15-5*t)*t),0,1)**2*np.exp(-t*2.4); save('wings',w,.6)
    d=1.7; t=T(d); f=62+26*np.sin(2*np.pi*.7*t)+9*np.sin(2*np.pi*2.3*t); p=np.cumsum(f)/SR; s=(p%1<.06).astype(float); save('creak',verb(flt(s*(1+.4*noise(d)),[260,1700],'band')*np.sin(np.pi*t/d)**.8,1.4,.35),.5)
    x=np.zeros(int(2.3*SR))
    for o,l in((0,.22),(.36,.16),(.56,.7)): t=T(l); s=(np.sin(2*np.pi*(372-14*t/l)*t)+.18*np.sin(2*np.pi*744*t))*np.sin(np.pi*t/l)**.7; i=int(o*SR); x[i:i+len(s)]+=s
    save('owl',verb(x,2.2,.55),.45)
    x=np.zeros(int(1.6*SR))
    for k in range(4): l=.17; t=T(l); s=np.sin(2*np.pi*178*t)*(np.sin(2*np.pi*46*t)>0)*np.sin(np.pi*t/l); i=int(.33*k*SR+R.uniform(0,.05)*SR); x[i:i+len(s)]+=flt(s,1300)
    save('frog',verb(x,1.0,.3),.45)
    x=np.zeros(int(1.4*SR))
    for o,f0 in((0,620),(.31,840),(.8,540)): l=.12; t=T(l); s=np.sin(2*np.pi*(f0*t+f0*2.2*t*t))*np.exp(-t*34); i=int(o*SR); x[i:i+len(s)]+=s
    save('drip',verb(x,1.8,.6),.45)
    d=3.4; t=T(d); w=flt(noise(d),[140,620],'band'); g=np.sin(np.pi*t/d)**2; save('gust',w*g*(1+.4*np.sin(2*np.pi*.9*t)),.5)
    save('farbell',flt(verb(sum(a*np.sin(2*np.pi*131*k*T(4.2))*E(4.2,.004,1.5/k**.5) for k,a in((.5,.8),(1,1),(1.19,.55),(1.5,.35),(2,.4),(2.74,.15))),2.4,.6),900),.55)
    # children, a long way off, holding one note and then not
    d=3.6; t=T(d); x=sum(np.sin(2*np.pi*np.cumsum(hz(m)*(1+.007*np.sin(2*np.pi*(4.4+i*.37)*t+i))*k)/SR)*a for i,m in enumerate((69,69.12,72,76.1,68.9)) for k,a in((1,1),(2,.32),(3,.12))); x*=np.minimum(1,t/.9)*np.minimum(1,(d-t)/.5); save('children',verb(flt(x,2100),2.4,.6),.42)
    d=2.6; t=T(d); c=flt(noise(d),[70,340],'band')*(1+.7*np.sin(2*np.pi*1.7*t)); k=np.zeros(len(t))
    for i in range(3): o=int((.1+.82*i)*SR); s=sweep(90,48,.5)*E(.5,.002,.12); k[o:o+len(s)]+=s
    save('wheel',verb(c*.6*np.sin(np.pi*t/d)+k,1.2,.3),.6)
    d=1.2; x=np.zeros(int(d*SR))
    for i in range(26): o=int(R.uniform(0,1.05)*SR); l=int(R.uniform(.004,.02)*SR); x[o:o+l]+=R.standard_normal(l)*R.uniform(.2,1)*np.exp(-np.arange(l)/(l*.3))
    save('crackle',flt(x,[500,5200],'band'),.4)
    d=1.5; t=T(d); s=flt(noise(d),[180,900],'band')*(.5+.5*np.sin(2*np.pi*11*t))*np.sin(np.pi*t/d); save('scrape',verb(s,1.0,.25),.5)
    d=1.5; t=T(d); save('cluck',flt(sum(np.r_[np.zeros(int(o*SR)),(np.sign(np.sin(2*np.pi*(430-300*T(.07))*T(.07)))*np.sin(np.pi*T(.07)/.07)),np.zeros(int(d*SR))][:int(d*SR)] for o in(0,.16,.29,.55)),[400,2200],'band'),.3)
mk()
