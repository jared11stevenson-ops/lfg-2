import re
exec(open('sfx.py').read().split("t=time.time()")[0])
from moss_soundeffect_v2.diffsynth.models.qwen3_text_encoder import Qwen3TextEncoder
from moss_soundeffect_v2.diffsynth.prompters import WanPrompter
te=Qwen3TextEncoder('moss/text_encoder',torch_dtype=torch.bfloat16); pr=WanPrompter(tokenizer_path='moss/tokenizer'); pr.fetch_models(te); out={}
with torch.no_grad(), torch.autocast('cpu',dtype=torch.bfloat16):
    out['']=pr.encode_prompt('',positive=False,device='cpu')
    for l in open(sys.argv[1]):
        n,s,t=l.strip().split('|'); out[n]=pr.encode_prompt(f'{t} duration: {float(s):.1f}s',positive=True,device='cpu')
torch.save(out,'emb.pt'); print('encoded',len(out),{k:tuple(v.shape) for k,v in list(out.items())[:2]})
