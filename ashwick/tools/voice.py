"""Speaks every line in scene_text.py, in English, into assets/vo. Needs a folder with kokoro.onnx and the voices (Kokoro 82M, Apache 2.0):  python tools/voice.py MODEL_DIR [only ...]
The narrator is an old man who is not in a hurry and is not trying to frighten you. The things in the dark are quieter than he is."""
import sys,os,re,json,subprocess,numpy as np,soundfile as sf
H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H); import scene_text as T
M=sys.argv[1]+'/'; OUT=H+'/../assets/vo/'; SR=24000
# voice, speed, pitch, room, silence between sentences
WHO=dict(n=('bm_lewis:.8,bm_george:.2',.84,.97,.45,.5),t=('am_onyx:.6,am_michael:.4',.88,.95,.4,.45),m=('bf_isabella:.7,bf_emma:.3',.86,.93,.4,.45),k=('bm_daniel',.88,1.,.45,.5),
 c=('bf_lily:.6,af_nicole:.4',.78,.95,1.5,.8),g=('af_nicole:.7,bf_emma:.3',.76,.92,1.3,.8),x=('bm_george',.72,.86,1.6,.7))
_k=None
def style(spec): return sum(float(w)*np.fromfile(M+n+'.bin',np.float32).reshape(-1,1,256) for n,w in ((q.split(':')+['1'])[:2] for q in spec.split(',')))
def kok():
    global _k
    if _k is None:
        from kokoro_onnx import Kokoro
        np.savez(M+'v.npz',**{f[:-4]:np.fromfile(M+f,np.float32).reshape(-1,1,256) for f in os.listdir(M) if f.endswith('.bin')}); _k=Kokoro(M+'kokoro.onnx',M+'v.npz')
    return _k
def room(sec): r=np.random.default_rng(3); n=int(SR*sec); t=np.arange(n)/SR; h=r.normal(size=n)*np.exp(-t*6/sec)*(t>.012); h=np.convolve(h,np.ones(7)/7,'same'); return h/np.abs(h**2).sum()**.5*.13
def speak(who,text,path):
    v,sp,pitch,wet,gap=WHO[who]; out=[]; lang='en-gb' if v[0]=='b' else 'en-us'
    for s in re.findall(r'[^.!?|]+[.!?]*\s*\|?',text):
        held='|' in s; s=s.replace('|','').strip()
        if not re.search('[A-Za-z0-9]',s): continue
        a,_=kok().create(s,voice=style(v),speed=sp,lang=lang,trim=True); out+=[a,np.zeros(int(SR*(gap+(.45 if held else 0))))]
    a=np.concatenate(out[:-1]); h=room(.55 if wet<1 else 1.6); o=np.convolve(a,h)*wet; o[:len(a)]+=a; o/=np.abs(o).max()*1.1; sf.write(path+'.wav',o,SR)
    f=f"asetrate={int(SR*pitch)},aresample=44100,atempo={1/pitch**.5:.4f},highpass=f=60,equalizer=f=140:t=q:w=1:g=3,equalizer=f=3200:t=q:w=1.4:g=-2.5,lowpass=f=9500,acompressor=threshold=-21dB:ratio=2.6:attack=12:release=180,loudnorm=I=-18:TP=-2:LRA=9"
    subprocess.run(['ffmpeg','-y','-loglevel','error','-i',path+'.wav','-af',f,'-ar','32000','-ac','1','-c:a','libvorbis','-b:a','56k',path+'.ogg'],check=True); os.remove(path+'.wav')
if __name__=='__main__':
    os.makedirs(OUT,exist_ok=True)
    for k,L in T.SCENES.items():
        if sys.argv[2:] and k not in sys.argv[2:]: continue
        for i,q in enumerate(L): speak(q[2],q[3],f'{OUT}{k}_{i}'); print(k,i,flush=True)
