"""Commentary: every line the two commentators can say, spoken by Kokoro (Apache 2.0) on the processor."""
import json,sys,numpy as np,soundfile as sf
from kokoro_onnx import Kokoro
k=Kokoro('kok/kokoro-v1.0.onnx','kok/voices-v1.0.bin')
LAST="Okafor Lindqvist Marsh Tanaka Reyes Holloway Adeyemi Brandt Castellan Drummond Eriksen Fontaine Gallo Haddad Ishikawa Jovanic Kowalczyk Laurent Mbeki Navarro Osei Petrov Quimby Rosales Sandoval Thorne Ueda Varga Whitlock Xu Yilmaz Zamora Beckett Cruz Dahl Ferro".split()
SAY={'Xu':'Shoo','Osei':'Oh-say','Mbeki':'Em-beckey','Ueda':'Oo-eh-da','Kowalczyk':'Ko-val-chick','Yilmaz':'Yil-maz','Adeyemi':'Addeh-yemmy','Jovanic':'Yo-va-nitch'}
TEAM=['Riptide','Kiln','Understory','Live Wire','Whiteout','Nightjar','Dust Devils','Monarchs']
A={ # play by play
'open':["Hello and welcome! It's a beautiful day for ultimate.","Good evening everyone. Bright lights, big crowd, let's play ultimate.","Welcome in. It's wet, it's windy, and we've got a game on our hands."],
'pull':["And the pull is up!","Here comes the pull.","We're under way!","Long, hanging pull."],
'deep':["Going deep!","Launches it!","Oh, that's a bomb!","Long throw, looking for a runner!"],
'hammer':["Hammer! Over the top!","Goes upside down with it!"],
'catch':["Got it.","Clean grab.","Taken in stride.","Good hands.","Nice cut."],
'snag':["One hand!","Oh, what a grab!","Plucks it out of the air!"],
'toe':["Did the foot stay in? Yes it did!","Toes the line!"],
'dive':["Lays out!","Full stretch!","Oh, the layout! Got it!"],
'goal':["Goal!","And that is a goal!","In the end zone, and it's in!","Scores!"],
'goalbig':["Goal! What a point!","Oh my word! That is a goal!","Unbelievable! They've scored it!"],
'block':["Blocked!","Knocked down!","Denied!","Oh, get out of here!"],
'pick':["Picked off!","Intercepted!","Read it all the way!"],
'callahan':["Callahan! They've caught it in the end zone! Callahan goal!"],
'drop':["Dropped it!","Oh, it's on the ground.","Off the hands."],
'throwaway':["Throwaway. Turnover.","Nobody home. That's a turn.","That one gets away."],
'ob':["Out of bounds.","It's sailed out."],
'stall':["Stalled out! Held it too long.","Eight, nine... stall!"],
'high':["Stall count's climbing.","Got to move it."],
'foul':["There's a call on the field.","Contact there, and we've got a call."],
'half':["And that's half time."],
'point':["Next goal wins it.","This is for the match!"],
'level':["We're all level.","All square."],
'win':["That's the match! What a finish!","It's all over!","Game, and what a game it was."],
'cup':["They've done it! Lift that trophy! Champions!"],
'time':["Time is up."]}
B={ # second voice, a beat later
'goal':["Beautiful movement to get open there.","You have to put a body on that runner.","That's exactly how you draw it up.","The defender was a step behind, and that's all it takes."],
'goaldeep':["You just cannot give up the deep shot like that.","What a throw. Dropped it on a dinner plate."],
'dive':["That's all heart.","That is going to leave a grass stain.","Commitment. Total commitment."],
'block':["Great timing on that bid.","That's a statement.","Read the eyes, made the play."],
'turn':["They'll want that one back.","Forced it. Reset was wide open.","Tough conditions, but you've got to look after the disc."],
'long':["What patience on this possession.","They are just swinging it, waiting for the crack."],
'ahead':["They're running away with this.","It's been one way traffic."],
'close':["You couldn't separate these two.","This is as tight as it gets."],
'foul':["Good spirit from both of them. They'll sort it out.","I think that's fair."],
'filler':["Look at the space on the far side.","The wind is going to matter today.","That mark is really making it hard."]}
import time; t=time.time(); out=[]; idx={}
def trim(a):
    w=np.where(np.abs(a)>.012)[0]; return a[max(0,w[0]-240):w[-1]+1400] if len(w) else a
def add(key,text,v,sp):
    a,sr=k.create(text,voice=v,speed=sp,lang='en-us' if v[0]=='a' else 'en-gb'); a=trim(a); a=a/np.sqrt(np.mean(a**2))*.11; a=np.tanh(a*1.1)/1.1
    idx.setdefault(key,[]).append(len(out)); out.append((key,text,a.astype('f4')))
ex='!'
for q,L in A.items():
    for s in L: add('a.'+q,s,'bm_george',1.16 if q in('goal','goalbig','block','pick','dive','deep','snag','callahan','cup') else 1.08)
for q,L in B.items():
    for s in L: add('b.'+q,s,'af_heart',1.06)
for n in LAST: add('n.'+n,SAY.get(n,n)+'!','bm_george',1.08)
for n in TEAM: add('t.'+n,n+'!','bm_george',1.05)
sil=np.zeros(int(24000*.14),'f4'); buf=[]; pos=0; M={}
for i,(key,_,a) in enumerate(out):
    buf+=[a,sil]; M.setdefault(key,[]).append([round(pos/24000,3),round(len(a)/24000,3)]); pos+=len(a)+len(sil)
x=np.concatenate(buf); sf.write('voice.wav',x,24000); json.dump(M,open('voice.json','w')); print(len(out),'clips',round(len(x)/24000),'s, took',round(time.time()-t))
