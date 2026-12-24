"""All sound is synthesised here: hits, clangs, insect voices, crowd, and two drum loops."""
import numpy as np, wave
SR=32000; g=np.random.default_rng(4); T=lambda d:np.arange(int(SR*d))/SR
def lp(x,f): 
    X=np.fft.rfft(x); k=np.fft.rfftfreq(len(x),1/SR); return np.fft.irfft(X/(1+(k/f)**4),len(x))
def hp(x,f): X=np.fft.rfft(x); k=np.fft.rfftfreq(len(x),1/SR); return np.fft.irfft(X*(k/f)**4/(1+(k/f)**4),len(x))
def bp(x,a,b): return hp(lp(x,b),a)
N=lambda d:g.normal(size=int(SR*d)); env=lambda d,a,r:np.minimum(T(d)/a,1)*np.exp(-T(d)/r)
def save(n,x,v=.9,wrap=False):
    x=x-x.mean(); x=np.tanh(x/np.abs(x).max()*1.4)/np.tanh(1.4)*v
    if not wrap: k=min(len(x),300); x[-k:]*=np.linspace(1,0,k)
    w=wave.open(f'../assets/audio/{n}.wav','wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x*32000).astype('<i2').tobytes()); w.close()
def modal(d,fs,rs,amps): return sum(a*np.sin(2*np.pi*f*T(d)+g.uniform(0,6))*np.exp(-T(d)/r) for f,r,a in zip(fs,rs,amps))
def thump(d,f0,f1,r): return np.sin(2*np.pi*np.cumsum(f1+(f0-f1)*np.exp(-T(d)*28))/SR)*np.exp(-T(d)/r)
save('hit_light',thump(.3,220,70,.06)*1.2+bp(N(.3),900,4200)*env(.3,.001,.035)*.5+bp(N(.3),200,900)*env(.3,.001,.05)*.5)
c=np.zeros(int(SR*.6)); 
for t in g.uniform(0,.12,26): i=int(t*SR); k=bp(N(.02),1200,6000)*env(.02,.0005,.004); c[i:i+len(k)]+=k*g.uniform(.3,1)*(1-t*5)
save('hit_heavy',thump(.6,190,42,.16)*1.6+c*.9+lp(N(.6),500)*env(.6,.001,.09)*1.2)
save('block',modal(.45,[620,1130,1790,2650,3900],[.05,.07,.05,.04,.03],[.6,.8,.6,.4,.3])+thump(.45,260,110,.05)*.9+hp(N(.45),2500)*env(.45,.0005,.012)*.5)
save('parry',modal(1.2,[1318,1976,2637,3951,5274,6644],[.5,.42,.35,.25,.2,.12],[.7,.6,.5,.4,.3,.2])+hp(N(1.2),3500)*env(1.2,.0005,.03)*.9+thump(1.2,300,60,.08)*.8)
for n,d,a,b,v in(('swing_light',.24,700,3200,.5),('swing_heavy',.42,300,1700,.7)):
    x=N(d); t=T(d)/d; e=np.sin(np.pi*t**1.4)**2; save(n,(bp(x,a,b*.6)*(1-t)+bp(x,a*1.6,b)*t)*e,v)
save('grab',bp(N(.3),300,1800)*env(.3,.004,.05)+thump(.3,140,60,.09)); save('break',c[:int(SR*.5)]*1.2+thump(.5,150,40,.15)*1.3+modal(.5,[210,335],[.12,.1],[.5,.4]))
save('dodge',bp(N(.26),500,2600)*np.sin(np.pi*T(.26)/.26)**2,.4); save('ko',thump(.16,420,120,.03)+c[:int(SR*.16)]*.6,.55); save('nip',bp(N(.1),1500,5000)*env(.1,.001,.015),.4)
def roar(d,f,b): t=T(d); fr=f*(1+.25*np.sin(np.pi*t/d))*(1+.03*np.sin(2*np.pi*31*t)); p=np.cumsum(fr)/SR; s=((p%1)*2-1)+.6*((p*1.503%1)*2-1); am=.6+.4*np.sign(np.sin(2*np.pi*b*t)); return bp(s*am+N(d)*.35,90,2600)*np.sin(np.pi*np.minimum(t/d*1.0,1))**.6
save('roar_low',roar(1.5,62,38)); save('roar_high',roar(1.1,190,64),.7); save('frenzy',np.concatenate([roar(1.0,85,47)+thump(1.0,90,35,.5)*2,np.zeros(6000)])); 
st=np.concatenate([N(.03)*env(.03,.001,.008) if i%2==0 else np.zeros(int(SR*(.018+.012*(i%3)))) for i in range(30)]); save('chirp',bp(st,2600,6500),.4)
save('tick',modal(.08,[1900,2850],[.018,.012],[1,.5]),.4); save('tap',modal(.14,[740,1480],[.035,.02],[1,.4])+thump(.14,300,160,.02),.5); save('deny',modal(.25,[196,185],[.09,.09],[1,1]),.5)
for i,f in enumerate((523,659,784)): save(f'link{i}',modal(.5,[f,f*2,f*3.01],[.22,.14,.07],[1,.4,.2]),.55)
save('link_done',sum(np.pad(modal(1.4,[f,f*2,f*2.99],[.5,.3,.15],[1,.35,.15]),(int(SR*.09*i),int(SR*.09*(5-i)))) for i,f in enumerate((392,523,659,784,1047)))); save('coin',modal(.5,[2093,3136],[.18,.13],[1,.8]),.4)
save('fall',np.concatenate([thump(1.6,120,28,.5)*1.5+lp(N(1.6),300)*env(1.6,.002,.3)])); save('gong',modal(4.0,[73,147,176,221,294,371,440],[2.2,1.8,1.4,1.2,.9,.7,.5],[1,.8,.5,.6,.4,.3,.2]))
# crowd: many filtered voices, seamless loop
d=8; x=bp(N(d),250,1400); m=1+.35*np.sin(2*np.pi*T(d)*3/d)+.25*np.sin(2*np.pi*T(d)*7/d+1); y=x*m
for i in range(26): t0=int(g.uniform(0,d-1.2)*SR); f=g.uniform(170,420); L=T(1.0); v=np.sin(2*np.pi*np.cumsum(f*(1+.15*np.sin(2*np.pi*L*1.1)))/SR)*np.sin(np.pi*L)**2; y[t0:t0+len(v)]+=bp(np.sign(v)*np.abs(v)**.5,300,2200)*.25*np.std(x)*4
save('crowd',y,.5,True); d=2.4; save('cheer',bp(N(d),350,2600)*np.sin(np.pi*T(d)/d)**.7*(1+.3*np.sin(2*np.pi*13*T(d))),.7)
def drum(kind):
    if kind=='O': return thump(.9,130,46,.28)*1.3+lp(N(.9),900)*env(.9,.001,.03)*.7
    if kind=='o': return thump(.5,190,82,.12)+lp(N(.5),1500)*env(.5,.001,.02)*.5
    if kind=='x': return bp(N(.12),1400,6000)*env(.12,.0005,.02)*.8+modal(.12,[880,1320],[.02,.02],[.4,.3])
    if kind=='-': return hp(N(.07),6000)*env(.07,.0005,.012)*.35
def loop(name,bpm,bars,pats,bass,lead,scale,v,pad):
    b=60/bpm; n=int(bars*4*b*SR); y=np.zeros(n+SR*3)
    for pat,gain in pats:
        for i in range(bars*16):
            k=pat[i%len(pat)]
            if k!=' ': q=drum(k)*gain*g.uniform(.85,1.05); s=int(i*b/4*SR); y[s:s+len(q)]+=q
    for i,nn in enumerate(bass):
        if nn is None: continue
        L=b*4*bars/len(bass); t=T(L*1.05); f=55*2**(nn/12); s=int(i*L*SR); q=lp(((t*f%1)*2-1)+((t*f*1.006%1)*2-1),420)*np.minimum(t/.02,1)*np.exp(-t/(L*.7))*.5; y[s:s+len(q)]+=q
    for i,nn in enumerate(lead):
        if nn is None: continue
        L=b*4*bars/len(lead); t=T(L*2.2); f=220*2**(scale[nn%7]/12+nn//7); s=int(i*L*SR); q=(np.sin(2*np.pi*f*t+2.2*np.sin(2*np.pi*f*2*t)*np.exp(-t/.25))*np.exp(-t/(L*.9))*np.minimum(t/.006,1))*.32; y[s:s+len(q)]+=q
    for f in pad: t=T((n+SR*3)/SR); w=sum(np.sin(2*np.pi*f*h*t+h)*(.5/h) for h in(1,2,3,5)); y+=lp(w,900)*.09*(1+.4*np.sin(2*np.pi*t*2/(n/SR)))
    y[:SR*3]+=y[n:n+SR*3]; save(name,y[:n],v,True)
PH=[0,1,4,5,7,8,10]
loop('mus_fight',132,8,[('O  o  O o o O oo',1.),('x x xx x x xxx x',.45),('--------'*2,.6),('                '*3+'O o O o OoOoOOOO',.8)],[0,0,1,0,0,0,-2,1,0,0,5,3,1,1,-2,-2],[0,None,1,None,2,1,None,0,None,4,None,2,3,None,1,None,0,None,1,2,4,None,3,2,None,1,0,None,-1,None,0,None],PH,.7,[110,164.8])
loop('mus_den',72,8,[('O       o       ',.55),('    x      x    ',.18)],[0,0,-2,-2,1,1,0,0],[0,None,2,None,4,None,3,2,None,None,1,None,0,None,None,None,4,None,5,None,4,3,None,2,1,None,None,0,None,None,None,None],PH,.6,[110,165,220])
loop('mus_hunt',96,8,[('o  o  x o  o x  ',.5),('- - - - - - - - ',.5)],[0,None,0,3,5,None,3,1],[4,None,2,3,None,0,None,1,2,None,4,None,7,None,5,4,None,2,None,3,1,None,0,None,2,None,1,None,0,None,None,None],PH,.6,[146.8,220])
