"""python gen.py clips.txt seeds steps [names,...]"""
exec(open('sfx.py').read().split("t=time.time()")[0])
from moss_soundeffect_v2.diffsynth.pipelines import wan_audio as WA
from safetensors import safe_open
cfg=json.load(open('moss/transformer/config.json')); torch.set_grad_enabled(False); cfg0={k:(tuple(v) if isinstance(v,list) else v) for k,v in cfg.items() if k[0]!='_'}
torch.nn.init.kaiming_uniform_=lambda t,*a,**k:t
torch.set_default_dtype(torch.bfloat16); dit=WA.WanAudioModel(**{k:(tuple(v) if isinstance(v,list) else v) for k,v in cfg.items() if k[0]!='_' }); torch.set_default_dtype(torch.float32)
sd={}
with safe_open('moss/transformer/diffusion_pytorch_model.safetensors','pt') as f:
    for k in f.keys(): sd[k]=f.get_tensor(k).to(torch.bfloat16)
r=dit.load_state_dict(WA._convert_hf_dit_state_dict(sd),strict=False,assign=True); print('missing',r.missing_keys[:3],r.unexpected_keys[:3])
meta=[n for n,b in list(dit.named_buffers())+list(dit.named_parameters()) if b.is_meta]; print('meta left',meta)
dit2=WA.WanAudioModel(**{**cfg0,'num_layers':1}); [setattr(dit,n,b) for n,b in dit2.named_buffers() if '.' not in n]
fr=[a for a in dir(dit) if 'freq' in a]; dit.eval()
vae=WA.DAC.load('moss/vae/vae_128d_48k.pth').float(); pipe=WA.WanAudioPipeline(device='cpu',torch_dtype=torch.bfloat16); pipe.vae=vae; pipe.dit=dit; emb=torch.load('emb.pt'); os.makedirs('raw',exist_ok=True)
class PE:
    def encode_prompt(self,p,positive=True,device=None): return emb[p]
pipe.prompter=PE(); pipe.audio_latent_dim=128; pipe.num_samples_division_factor=vae.hop_length; dec=vae.decode; vae.decode=lambda z:z
if os.environ.get('RT'):
    v,_=sf.read('voice.wav',dtype='float32'); v=np.interp(np.arange(0,48000*4)/2,np.arange(24000*2),v[:48000]).astype('f4'); q=vae.encode(torch.tensor(v)[None,None])[0]; zz=q.mode(); y=dec(zz)[0,0,:len(v)].numpy(); print('roundtrip corr',np.corrcoef(v,y[:len(v)])[0,1],'latent std',float(zz.std()),flush=True)
if hasattr(WA.WanAudioModel,'__x'): pass
seeds=[int(x) for x in sys.argv[2].split(',')]; N=int(sys.argv[3]); only=sys.argv[4].split(',') if len(sys.argv)>4 else None
for l in open(sys.argv[1]):
    n,s,_=l.strip().split('|'); s=float(s)
    if only and n not in only: continue
    for seed in seeds:
        if os.path.exists(f'raw/{n}-{seed}.wav'): continue
        t=time.time(); full=int(os.environ.get('FULL','0')) or max(5,int(s+.99))
        with torch.autocast('cpu',dtype=torch.bfloat16): z=pipe(prompt=n,negative_prompt='',seed=seed,cfg_scale=4.0,sigma_shift=5.0,num_inference_steps=N,num_samples=48000*full,num_channels=1,progress_bar_cmd=lambda x:x)
        x=dec(z.float())[0,0,:int(48000*s)].numpy(); sf.write(f'raw/{n}-{seed}.wav',x,48000); print(n,seed,round(time.time()-t),'s peak',round(float(np.abs(x).max()),2),flush=True)
