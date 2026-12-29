"""Sound effects from sentences with MOSS-SoundEffect v2 (Apache 2.0), on the processor. python sfx.py 'name|seconds|seed|text' ..."""
import sys,types,time,os,json,torch,numpy as np,soundfile as sf
torch.set_num_threads(int(os.environ.get('T','4'))); os.environ['TORCHDYNAMO_DISABLE']='1'
if not hasattr(torch.jit,'script'): torch.jit.script=lambda f:f
a=types.ModuleType('audiotools'); a.AudioSignal=object; ml=types.ModuleType('audiotools.ml')
class BaseModel(torch.nn.Module):
    @classmethod
    def load(cls,p,*k,**kw):
        d=torch.load(p,map_location='cpu',weights_only=True); m=cls(**d['metadata']['kwargs']); r=m.load_state_dict(d['state_dict'],strict=False); print('vae',len(r.missing_keys),len(r.unexpected_keys)); return m
    @property
    def device(self): return next(self.parameters()).device
ml.BaseModel=BaseModel; a.ml=ml; sys.modules['audiotools']=a; sys.modules['audiotools.ml']=ml; sys.path.insert(0,'mt')
from moss_soundeffect_v2.pipeline_moss_soundeffect import MossSoundEffectPipeline as P
t=time.time(); p=P.from_pretrained('moss',torch_dtype=torch.bfloat16,device='cpu'); p.engine.vae.float(); print('loaded',round(time.time()-t),flush=True)
dec=p.engine.vae.decode; 
def decode(z,*k,**kw):
    with torch.autocast('cpu',enabled=False): return dec(z.float(),*k,**kw)
p.engine.vae.decode=decode; os.makedirs('raw',exist_ok=True); N=int(os.environ.get('STEPS','40'))
for q in sys.argv[1:]:
    n,sec,seed,txt=q.split('|'); t=time.time(); w=p(prompt=txt,seconds=float(sec),num_inference_steps=N,seed=int(seed),max_inference_seconds=int(os.environ.get('MAX','30')),progress_bar_cmd=lambda x:x)
    x=w[0].float().numpy().T; sf.write(f'raw/{n}-{seed}.wav',x,48000); print(n,seed,x.shape,'peak',round(float(np.abs(x).max()),2),round(time.time()-t),'s',flush=True)
