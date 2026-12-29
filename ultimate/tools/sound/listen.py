"""A pair of ears: how well does each take match a list of descriptions?"""
import sys,glob,torch,numpy as np,soundfile as sf
from transformers import ClapModel, ClapProcessor
torch.set_num_threads(2); m=ClapModel.from_pretrained('clap').eval(); p=ClapProcessor.from_pretrained('clap')
T={'murmur':'crowd murmur in a stadium','cheer':'a large crowd cheering','ooh':'a crowd gasping','groan':'a crowd groaning in disappointment','applause':'applause','clap':'a crowd clapping in rhythm','drums':'drums played by football supporters','chant':'football supporters chanting','throw':'whoosh','catch':'a slap','block':'a hard smack','drop':'something landing on grass','slide':'a body sliding on grass','thud':'a dull thud','steps':'running footsteps on grass','whistle':'a referee whistle','horn':'an air horn','rain':'rain falling','sea':'ocean waves','park':'birds singing','click':'a click','fanfare':'orchestral brass fanfare','sting':'cinematic drum hit','speech':'a person speaking','music':'pop music','noise':'static noise','silence':'silence'}
K=list(T); torch.set_grad_enabled(False)
def emb(x): return x.pooler_output if hasattr(x,'pooler_output') else x
t=emb(m.get_text_features(**p(text=list(T.values()),return_tensors='pt',padding=True))); t=t/t.norm(dim=-1,keepdim=True)
for f in sorted(sys.argv[1:] or glob.glob('raw/*.wav')):
    x,sr=sf.read(f,dtype='float32'); pk=np.abs(x).max(); a=emb(m.get_audio_features(**p(audio=x,sampling_rate=48000,return_tensors='pt'))); a=a/a.norm(dim=-1,keepdim=True); s=(a@t.T)[0]; o=s.argsort(descending=True)[:4]
    e=np.sqrt(np.convolve(x**2,np.ones(480)/480,'same'))[::480]; print(f"{f[4:]:16s} peak {pk:.3f} clip {100*(np.abs(x)>.97).mean():.2f}% rms {np.sqrt((x**2).mean()):.4f} loud@{e.argmax()/100:.2f}s ",' | '.join(f'{K[i]} {s[i]:.2f}' for i in o),flush=True)
