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
loop('mus_den',72,8,[('O       o       ',.55),('    x      x    ',.18)],[0,0,-2,-2,1,1,0,0],[0,None,2,None,4,None,3,2,None,None,1,None,0,None,None,None,4,None,5,None,4,3,None,2,1,None,None,0,None,None,None,None],PH,.6,[110,165,220])
loop('mus_hunt',96,8,[('o  o  x o  o x  ',.5),('- - - - - - - - ',.5)],[0,None,0,3,5,None,3,1],[4,None,2,3,None,0,None,1,2,None,4,None,7,None,5,4,None,2,None,3,1,None,0,None,2,None,1,None,0,None,None,None],PH,.6,[146.8,220])

# ---- fight music: two layers a region, same length to the sample, so the game can lean on the second as a bout turns
import sys
def save2(n,l,r,v,ref):   # stereo; both layers share one gain so they balance as written
    x=np.stack([l,r],1); x=np.tanh(x/ref*1.25)/np.tanh(1.25)*v
    w=wave.open(f'../assets/audio/{n}.wav','wb'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x*32000).astype('<i2').tobytes()); w.close()
class Mix:
    def __init__(s,bpm,bars): s.b=60/bpm; s.bars=bars; s.n=int(bars*4*s.b*SR); s.l=np.zeros(s.n); s.r=np.zeros(s.n)
    def put(s,beat,q,gain=1.,pan=0.):   # wraps round the loop point, tail and all
        i=int(beat*s.b*SR)%s.n; idx=(i+np.arange(len(q)))%s.n; np.add.at(s.l,idx,q*gain*min(1,1-pan)); np.add.at(s.r,idx,q*gain*min(1,1+pan))
def wood(f,r=.05): return modal(.22,[f,f*2.7,f*5.1],[r,r*.5,r*.25],[1,.5,.25])+bp(N(.22),900,3500)*env(.22,.0005,.008)*.5
def bone(f): return modal(.30,[f,f*1.83,f*3.9],[.04,.05,.02],[1,.7,.4])+hp(N(.30),3000)*env(.30,.0005,.006)*.5
def bell(f,d=2.6): return modal(d,[f,f*2.01,f*2.76,f*5.4],[d*.40,d*.26,d*.15,d*.07],[1,.45,.35,.15])
def pluck(f,d=.9): t=T(d); return (np.sin(2*np.pi*f*t+2.4*np.sin(4*np.pi*f*t)*np.exp(-t/.16)))*np.exp(-t/(d*.35))*np.minimum(t/.004,1)
def horn(f,d): t=T(d); vib=1+.004*np.sin(2*np.pi*5.2*t)*np.minimum(t/.4,1); p=np.cumsum(f*vib)/SR; s=((p%1)*2-1)+.7*((p*1.004%1)*2-1); return lp(s,f*5)*np.minimum(t/.05,1)*np.minimum((d-t)/.08,1)*.55
def bassn(f,d): t=T(d); return lp(((t*f%1)*2-1)+((t*f*1.007%1)*2-1),420)*np.minimum(t/.015,1)*np.exp(-t/(d*.7))
def drone(f,d,br=700): t=T(d); return sum(lp(((t*f*h*(1+.0015*k)%1)*2-1),br)*.3/h for k,h in enumerate((1,1.5,2)))*np.minimum(t/.8,1)*np.minimum((d-t)/.8,1)
def theme(key,bpm,root,scale,low,high,basso,lead,voice,perc,seed):
    global g; g=np.random.default_rng(seed); a=Mix(bpm,8); b=Mix(bpm,8); hz=lambda dg,o=0: root*2**(o+dg//len(scale)+scale[dg%len(scale)]/12)
    for i,k in enumerate(low*(128//len(low))):
        if k in 'Oo': a.put(i/4,drum(k),(.95 if k=='O' else .6)*g.uniform(.9,1.05),0)
        elif k=='t': a.put(i/4,perc(hz(0,2)*(1 if i%8<4 else 1.19)),.34*g.uniform(.8,1.1),.35 if i%4<2 else -.35)
    for i,k in enumerate(high*(128//len(high))):
        if k in 'Oox-': b.put(i/4,drum(k),{'O':.85,'o':.6,'x':.5,'-':.5}[k]*g.uniform(.85,1.05),{'x':.15,'-':-.3}.get(k,0))
        elif k=='t': b.put(i/4,perc(hz(0,2)*(1.5 if i%16>7 else 1)),.36,.45 if i%8<4 else -.45)
    for i,d in enumerate(basso):
        if d is None: continue
        L=32/len(basso)*a.b; a.put(i*32/len(basso),bassn(hz(d,0),L*1.02),.62); 
        for e in(0,.75,1.5,2.5,3.25): b.put(i*32/len(basso)+e*32/len(basso)/4,bassn(hz(d,1),a.b*.45),.34,-.1)
    for d in(0,8,16,24): a.put(d,drone(hz([0,0,basso[len(basso)//2] or 0,0][d//8],1),8*a.b*1.08),.26)
    for i,d in enumerate(lead):
        if d is None: continue
        q=voice(hz(d,2)); b.put(i*32/len(lead),q,.40,.22 if i%2 else -.22)
        if i%4==0: a.put(i*32/len(lead),pluck(hz(d,2),1.4),.13,-.3)
    ref=max(np.abs(a.l+b.l).max(),np.abs(a.r+b.r).max())*.62; save2(f'fight_{key}_a',a.l,a.r,.72,ref); save2(f'fight_{key}_b',b.l,b.r,.72,ref)
_=None
theme('rotwood',126,55.0,[0,2,3,5,7,8,10],'O  to  to t O t ','O x to xxo  ttxt'+'O x to xxoxxotot',[0,0,5,5,3,3,4,4],[0,_,2,4,_,3,2,_,4,_,5,4,2,_,1,_,0,_,2,4,_,7,6,_,5,4,_,2,1,2,_,_],lambda f:pluck(f,1.0)*1.1,wood,51)
theme('ossuary',134,49.0,[0,1,4,5,7,8,10],'O  o  O o t O tt','O xxo xxO xOoxxx'+'O xxo xxOoOoOOOO',[0,0,1,1,0,0,-2,1],[0,_,1,2,_,1,0,_,_,4,_,5,4,2,1,_,0,1,2,4,_,5,7,_,5,_,4,2,1,_,0,_],lambda f:horn(f,.62),bone,52)
theme('gloamcap',112,51.9,[0,2,3,5,7,8,11],'O     t o   t   ','O - x - o - x -t'+'O - x -oo - xt-t',[0,_,5,_,3,_,6,_],[4,_,_,2,_,_,0,_,6,_,_,4,_,3,_,_,2,_,4,_,7,_,_,6,_,4,_,2,_,0,_,_],lambda f:bell(f)*.9,lambda f:bell(f*2,.5),53)
theme('amber',142,55.0,[0,2,4,5,7,9,10],'O  oO  oO t o tt','O xoOxxoO xoOxOx'+'O xoOxxoOoxoOOOO',[0,0,-1,-1,3,3,4,4],[0,_,2,4,7,_,6,4,5,_,4,2,4,_,_,_,0,_,2,4,7,_,8,9,7,_,6,4,2,_,0,_],lambda f:horn(f,.55)+.4*horn(f*1.5,.55),wood,54)
loop('mus_home',84,8,[('        x       ',.14)],[0,0,3,3,4,4,0,0],[4,None,None,2,None,None,0,None,2,None,None,4,None,5,None,None,7,None,None,5,None,4,None,None,2,None,4,None,0,None,None],[0,2,4,5,7,9,11],.5,[130.8,196,261.6])
# ---- endings
g=np.random.default_rng(60)
def sting(n,notes,v): m=np.zeros(int(SR*4.2)); [np.add.at(m,int(t*SR)+np.arange(len(q)),q*a) for t,q,a in notes if int(t*SR)+len(q)<=len(m)]; save(n,m,v)
F=lambda s:220*2**(s/12)
sting('sting_win',[(0,drum('O'),1)]+[(.0+.16*i,horn(F(s),.34),.7) for i,s in enumerate((0,4,7))]+[(.52,drum('O'),1.2)]+[(.52,horn(F(s),1.9),.5) for s in(0,4,7,12)]+[(.52,bell(F(24),2.6),.25)],.8)
sting('sting_loss',[(0,drum('O'),1)]+[(.0+.55*i,horn(F(s)/2,.75),.7) for i,s in enumerate((7,3,1))]+[(1.65,horn(F(0)/2,2.0),.8),(1.65,horn(F(-12)/2,2.0),.6),(1.65,drum('O'),1.1)],.75)
sting('sting_morph',[(.07*i,bell(F(s),2.2),.5) for i,s in enumerate((12,16,19,23,24,28,31))],.6)
# ---- ten throats. f: pitch, rasp: noise share, beat: how fast the plates clap, kind: how it is made
def voice(n,d,f0,f1,rasp,beat,duty,lo,hi,ring=0,v=.75):
    t=T(d); u=t/d; fr=f0*(f1/f0)**u*(1+.025*np.sin(2*np.pi*(17+ring)*t)); p=np.cumsum(fr)/SR; s=((p%1)*2-1)+.55*((p*1.498%1)*2-1)+.4*np.sin(2*np.pi*p*.5); gate=1/(1+np.exp(-(np.sin(2*np.pi*beat*t)-duty)*9)); x=(s*(1-rasp)+N(d)*rasp*1.3)*(.25+.75*gate)*np.sin(np.pi*np.minimum(u*1.02,1)**.7)**.8
    y=bp(x,lo,hi); y+=(modal(d,[ring*40,ring*61],[.2,.12],[.5,.3])*np.abs(y).max()*.5 if ring else 0); save('voice_'+n,y,v)
voice('goliarch',1.5,58,40,.25,21,-.2,60,1500); voice('manthrax',.9,310,170,.45,54,.1,240,5200); voice('stagmaw',1.3,84,52,.30,33,0,80,2200,3)
voice('vespyr',1.1,205,290,.18,90,-.4,180,4200); voice('skorvane',1.2,120,66,.70,27,.3,300,6000); voice('formaul',.8,260,210,.55,72,.2,500,6500,9)
voice('lunath',1.4,420,300,.40,12,-.5,350,3800,14,.55); voice('bastillid',1.6,46,36,.35,14,.1,50,1100,2); voice('threnody',1.3,380,620,.62,38,.35,700,7500,0,.6); voice('cicadon',1.3,520,560,.35,110,.0,900,8000,0,.55)
voice('akridon',1.0,150,240,.60,64,.25,250,6500,6); voice('scarabast',1.5,66,48,.40,18,-.1,70,1600,5); voice('phasmora',1.4,96,150,.80,9,.45,180,3200,7,.7); voice('scolopex',1.2,140,90,.75,96,.45,400,7000)
voice('lampyra',1.2,520,390,.25,10,-.3,400,5200,18,.55); voice('odonax',1.0,240,330,.22,120,-.5,220,5600,0,.7)
# ---- four titans: a second or two of something with a chest the size of a gate
voice('grumhold',2.6,36,24,.40,9,-.1,28,700,3,.9); voice('ossivor',2.4,48,30,.62,14,.25,40,1700,0,.9); voice('noctivane',2.5,70,132,.70,7,.40,60,3000,9,.85); voice('imperatrix',2.6,88,52,.42,31,.0,50,2600,6,.9)
