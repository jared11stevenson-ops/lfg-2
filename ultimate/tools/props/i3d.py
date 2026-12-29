"""Picture to 3D with TripoSR (MIT), on the processor. Third-party helpers it does not need here are stubbed."""
import sys,types,time,numpy as np,torch; torch.set_num_threads(4)
for n in('rembg','imageio','moderngl','xatlas'): sys.modules[n]=types.ModuleType(n)
from skimage import measure
mc=types.ModuleType('torchmcubes')
def marching_cubes(v,t):
    a,f,_,_=measure.marching_cubes(v.numpy(),t); return torch.from_numpy(a[:,::-1].copy()).float(),torch.from_numpy(f[:,::-1].copy()).long()
mc.marching_cubes=marching_cubes; sys.modules['torchmcubes']=mc; sys.path.insert(0,'TripoSR-main')
from tsr.system import TSR; from omegaconf import OmegaConf; from PIL import Image; from scipy import ndimage as nd
import transformers,onnxruntime as ort; so=ort.SessionOptions(); so.intra_op_num_threads=4; SEG=ort.InferenceSession('isnet.onnx',so,providers=['CPUExecutionProvider'])
cfg=OmegaConf.load('config.yaml'); OmegaConf.resolve(cfg); m=TSR(cfg); sd=torch.load('model.ckpt',map_location='cpu',weights_only=True)
R=[('.encoder.layer.','.layers.'),('.attention.attention.query','.attention.q_proj'),('.attention.attention.key','.attention.k_proj'),('.attention.attention.value','.attention.v_proj'),('.attention.output.dense','.attention.o_proj'),('.intermediate.dense','.mlp.fc1')]
def nm(k):
    if not k.startswith('image_tokenizer.model.encoder'): return k
    for a,b in R: k=k.replace(a,b)
    return k.replace('.output.dense','.mlp.fc2')
r=m.load_state_dict({nm(k):v for k,v in sd.items()},strict=False); print('missing',len(r.missing_keys),r.missing_keys[:4],'unexpected',len(r.unexpected_keys),r.unexpected_keys[:4],flush=True); m.eval(); m.renderer.set_chunk_size(65536)
for f in sys.argv[1:]:
    t=time.time(); im=Image.open(f'img/{f}.png').convert('RGB'); a=np.asarray(im,float)/255
    x=np.asarray(im.resize((1024,1024)),np.float32)/255-.5; al=SEG.run(None,{SEG.get_inputs()[0].name:x.transpose(2,0,1)[None]})[0][0,0]; al=(al-al.min())/(al.max()-al.min()); al=np.asarray(Image.fromarray((al*255).astype(np.uint8)).resize((512,512),Image.LANCZOS),float)/255; fg=al>.5; lab,k=nd.label(fg); fg=lab==(1+np.argmax(nd.sum(fg,lab,range(1,k+1)))); al=np.where(nd.binary_dilation(fg,iterations=2),al,0)
    ys,xs=np.nonzero(fg); s=int(max(np.ptp(ys),np.ptp(xs))/.85); cy,cx=(ys.min()+ys.max())//2,(xs.min()+xs.max())//2; P=np.full((s,s,3),.5); c=a*al[:,:,None]+.5*(1-al[:,:,None])
    for y in range(s):
        Y=cy-s//2+y
        if 0<=Y<512:
            x0=cx-s//2; l=max(0,-x0); r_=min(s,512-x0); P[y,l:r_]=c[Y,x0+l:x0+r_]
    q=Image.fromarray((P*255).astype(np.uint8)).resize((512,512)); q.save(f'mesh/{f}-in.png')
    with torch.no_grad(): sc=m([q],device='cpu')
    M=m.extract_mesh(sc,True,resolution=176)[0]; M.export(f'mesh/{f}.ply'); print(f,len(M.faces),M.bounds.round(2).tolist(),round(time.time()-t,1),flush=True)
