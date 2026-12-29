"""Draw props from words with an open image model (MIT), on the processor."""
import torch,sys,json,time; from diffusers import DiffusionPipeline,LCMScheduler,StableDiffusionPipeline
torch.set_num_threads(4); p=StableDiffusionPipeline.from_pretrained('lcm',torch_dtype=torch.float32,safety_checker=None,requires_safety_checker=False); p.scheduler=LCMScheduler.from_config(p.scheduler.config); p.set_progress_bar_config(disable=True)
for a in sys.argv[1:]:
    n,seed,txt=a.split('|'); t=time.time(); im=p(f'{txt}, isolated product photo, one object only, whole object visible, centered, small in frame, plain pure white background, 3d render, sharp focus',num_inference_steps=5,guidance_scale=8.,height=512,width=512,generator=torch.Generator().manual_seed(int(seed))).images[0]; im.save(f'img/{n}-{seed}.png'); print(n,seed,round(time.time()-t,1),flush=True)
