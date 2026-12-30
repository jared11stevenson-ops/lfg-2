"""Builds assets/tex from Poly Haven scans (CC0, https://polyhaven.com/license) plus a little generated noise.
Downloads are cached in tools/.cache.   usage: python3 make_textures.py
detail.webp  one layer per material, R = light and dark, G = height, B = roughness (used by shaders/surface.gdshaderinc)
ground_*     three layers per place: open ground, undergrowth, path. RGB around mid grey, A = height
leaf.webp    foliage atlas, four 512 px cells"""
import os, json, subprocess, numpy as np
from PIL import Image
from scipy import ndimage as nd
H=os.path.dirname(os.path.abspath(__file__)); K=os.path.join(H,'.cache'); O=os.path.join(H,'..','assets','tex')
def get(url,out):
    if not os.path.exists(out): os.makedirs(os.path.dirname(out),exist_ok=True); subprocess.run(['curl','-sf','-m','120','-A','asset-fetch/1.0',url,'-o',out],check=True)
    return out
def files(n): return json.load(open(get(f'https://api.polyhaven.com/files/{n}',f'{K}/{n}.json')))
def tex(n,kind='Diffuse',ext='jpg'):
    r=files(n)[kind]['1k']; e=ext if ext in r else next(k for k in('png','jpg') if k in r); return Image.open(get(r[e]['url'],f'{K}/{n}_{kind}.{e}'))
def arr(im,s): return np.asarray(im.convert('RGB').resize((s,s),Image.LANCZOS),float)/255
def lum(n,s): return arr(tex(n),s)@[.3,.55,.15]
def hgt(n,s): 
    a=np.asarray(tex(n,'Displacement').resize((s,s),Image.LANCZOS),float); a=a if a.ndim==2 else a[...,0]; return (a-a.min())/(np.ptp(a)+1e-9)
def norm(a,sd): a=a-a.mean(); return np.clip(.5+a/(a.std()+1e-9)*sd,0,1)
def noise(s,fx,fy,seed,p=1.6): # tileable; fx, fy = how many features across and down
    r=np.random.default_rng(seed); X,Y=np.meshgrid(np.fft.fftfreq(s)*s,np.fft.fftfreq(s)*s); q=np.sqrt((X/fx)**2+(Y/fy)**2)
    return norm(np.fft.ifft2(np.fft.fft2(r.normal(size=(s,s)))*np.exp(-(q**p))*(q>0)).real,.18)
def ridge(a): return 1-np.abs(a-.5)*2
def hp(a,r): return a-nd.gaussian_filter(a,r,mode='wrap')
def detail(s=512):
    L=[]
    def add(l,h,sd,rough): L.append(np.stack([norm(l,sd),norm(h,.2),np.clip(rough,0,1)+0*l],-1))
    n=noise(s,9,9,1); add(n+.4*noise(s,40,40,2),noise(s,14,14,3),.05,.62)                                            # 0 skin
    f=ridge(noise(s,9,2.2,4))+.7*ridge(noise(s,17,3.5,5)); w=hp(lum('rough_linen',s),12); add(f*.12+w*1.2+.1*noise(s,5,5,6),f+w,.13,.93)   # 1 cloth: long folds over a real weave
    a=lum('fabric_leather_02',s); c=nd.gaussian_filter(ridge(noise(s,22,9,7))**4,2,mode='wrap'); add(hp(a,30)-c*.05+.3*noise(s,5,5,8),hgt('fabric_leather_02',s)-c*.15,.14,.6)      # 2 leather
    a=lum('rusty_metal_02',s); sc=ridge(noise(s,3,60,9))**8; add(hp(a,60)*.5+.06*sc+.5*noise(s,7,7,10),noise(s,13,13,11)+sc*.15,.15,.36+.25*noise(s,8,8,12))   # 3 metal, hammered
    f=ridge(noise(s,46,5,13)); a=lum('curly_teddy_natural',s); add(f*.4+hp(a,20)*.6,f+a,.17,.95)                               # 4 fur and hair
    for nme,sd,r in(('weathered_planks',.16,.85),('medieval_blocks_06',.16,.9),('roof_slates_02',.16,.8),('worn_mossy_plasterwall',.12,.95),('bark_brown_02',.18,.95),('rocks_ground_08',.17,.92)): # 5 wood 6 blocks 7 slate 8 plaster 9 bark 10 rock
        a=lum(nme,s); h=hgt(nme,s); add(hp(a,90)+.35*(h-h.mean()),h,sd,r)
    c=nd.gaussian_filter(ridge(noise(s,9,30,14))**7,1.5,mode='wrap'); add(.5*noise(s,8,8,15)-c*.12,-c*.3+.2*noise(s,30,30,16),.09,.7)                                         # 11 bone
    return np.concatenate(L)
def lin(c): return c**2.2
def hx(h): return np.array([int(h[i:i+2],16)/255 for i in(0,2,4)])
def ground(names,cols,keep,s=1024):
    L=[]
    for n,c,k in zip(names,cols,keep):
        a=lin(arr(tex(n),s)); m=a.mean((0,1)); t=lin(hx(c)); t=t/t.mean(); own=m/m.mean(); ch=own*k+t*(1-k); a=a/m*ch*.2
        g=a.mean(-1,keepdims=True); big=nd.gaussian_filter(g,(90,90,0),mode='wrap'); a=a*(g.mean()/big)**.7            # even out the scan so tiling does not show
        L.append(np.dstack([np.clip(a,0,1)**(1/2.2),norm(hgt(n,s),.2)]))
    return np.concatenate(L)
def relief(names,s=1024): # the scans' own normal maps (OpenGL way up) in RG, and how open each point is in B
    L=[]
    for n in names:
        r=files(n)['nor_gl']['1k']['jpg']; a=arr(Image.open(get(r['url'],f'{K}/{n}_nor_gl.jpg')),s); h=hgt(n,s); a[...,2]=np.clip(.78+(h-nd.gaussian_filter(h,14,mode='wrap'))*2.2-.3*np.clip(nd.gaussian_filter(h,4,mode='wrap')-h,0,1),0,1); L.append(a)
    return np.concatenate(L)
def cut(n,box,a='Alpha'):
    d=tex(n if n!='fir' else 'fir_tree_01','Diffuse' if n!='fir' else 'twig_diff').convert('RGB'); m=tex(n if n!='fir' else 'fir_tree_01',a,'png').convert('L').resize(d.size); d.putalpha(m); return d.crop(box)
def leaf():
    A=Image.new('RGBA',(1024,1024)); z=np.random.default_rng(3)
    def fit(im,x,y,w,h): im=im.resize((w,h),Image.LANCZOS); A.alpha_composite(im,(x,y))
    fit(cut('fir',(307,410,666,800),'twig_alpha'),6,6,500,500); fit(cut('fir',(655,30,972,384),'twig_alpha'),518,6,500,500)
    g=cut('grass_medium_01',(195,775,495,903)); fit(g,520,520,496,240); g2=cut('grass_medium_01',(245,917,490,1016)); fit(g2,520,776,240,240)
    B=[(128,96,235,334),(48,733,155,970),(235,650,342,944),(379,696,519,955),(559,695,657,907)]; lv=[cut('shrub_04',b) for b in B]
    def strand(w,h,n,size,x0,y0,up):
        C=Image.new('RGBA',(w,h)); px=np.array(C); 
        for y in range(h): 
            x=int(w/2+np.sin(y/h*5)*w*.06); px[y,max(0,x-2):x+3]=(58,50,36,255)
        C=Image.fromarray(px)
        for i in range(n):
            t=(i+.5)/n; y=int(t*h); x=w/2+np.sin(t*5)*w*.06; q=lv[int(z.integers(len(lv)))]; k=size*(1-.45*(1-t if up else t))*z.uniform(.8,1.15); q=q.resize((max(2,int(k*q.width/q.height)),int(k)),Image.LANCZOS)
            sg=1 if i%2 else -1; q=q.rotate((sg*z.uniform(35,60)) if up else 180+sg*z.uniform(-50,-20),expand=True,resample=Image.BICUBIC); px_=int(x+sg*q.width*.42-q.width/2); C.alpha_composite(q,(int(np.clip(px_,0,w-q.width)),int(np.clip(y-q.height/2,0,h-q.height))))
        A.alpha_composite(C,(x0,y0))
    strand(120,500,26,74,4,518,False); strand(120,500,22,80,132,518,False); strand(240,500,16,150,262,518,True)   # two willow strands, one leafy spray
    fit(cut('fern_02',(95,60,235,1000)).rotate(0),776,776,120,240)
    p=np.array(A).astype(float); m=p[...,3:]>225; p[...,3]=np.clip((p[...,3]-70)*1.5,0,255); ix=nd.distance_transform_edt(~m[...,0],return_distances=False,return_indices=True); p[...,:3]=p[...,:3][ix[0],ix[1]]  # bleed colour under the edges
    p[...,:3]=p[...,:3]*.8+p[...,:3].mean(-1,keepdims=True)*.2; return Image.fromarray(p.clip(0,255).astype(np.uint8))
IMP='''[remap]

importer="2d_array_texture"
type="CompressedTexture2DArray"

[deps]

source_file="res://assets/tex/%s"

[params]

compress/mode=2
compress/high_quality=false
compress/lossy_quality=0.7
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/channel_pack=1
mipmaps/generate=true
mipmaps/limit=-1
slices/horizontal=1
slices/vertical=%d
'''
def save(n,a,rows=0,q=90):
    os.makedirs(O,exist_ok=True); im=a if isinstance(a,Image.Image) else Image.fromarray((a*255).clip(0,255).astype(np.uint8)); im.save(f'{O}/{n}.webp',quality=q,method=4,exact=True)
    if rows and not os.path.exists(f'{O}/{n}.webp.import'): open(f'{O}/{n}.webp.import','w').write(IMP%(n+'.webp',rows))
G=dict(pines=(('forest_leaves_02','mud_forest','stony_dirt_path'),('4a5a48','2c3830','6a5a46'),(.35,.4,.5)),marsh=(('leafy_grass','brown_mud_leaves_01','brown_mud_rocks_01'),('4a5636','30402a','5e513a'),(.35,.3,.4)),
 ashen=(('burned_ground_01','rocks_ground_08','dry_ground_rocks'),('4a403c','3a2c2a','4a3a34'),(.6,.35,.3)),town=(('forrest_ground_01','mud_forest','cobblestone_floor_08'),('42503c','3a3a2c','62605e'),(.3,.5,.4)))
if __name__=='__main__':
    d=detail(); save('detail',d,len(d)//512,95)
    for k,v in G.items(): save('ground_'+k,ground(*v),3); save('ground_%s_n'%k,relief(v[0]),3)
    save('leaf',leaf())
