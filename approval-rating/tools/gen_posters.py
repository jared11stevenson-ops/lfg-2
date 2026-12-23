import sys,os,random
from PIL import Image,ImageDraw,ImageFont,ImageFilter,ImageChops
import numpy as np
S=sys.argv[1]; R=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../assets'); F=lambda n,s:ImageFont.truetype(f'{R}/fonts/{n}.ttf',s); W,H=1024,576; random.seed(4)
def cut(n):
    a=np.array(Image.open(f'{S}/p_{n}.png').convert('RGB')).astype(float); g=(a[...,1]-np.maximum(a[...,0],a[...,2])); k=np.median(g[:40,:40]); al=np.clip((.72-g/k)*560,0,255); a[...,1]=np.minimum(a[...,1],np.maximum(a[...,0],a[...,2])+8)
    return Image.fromarray(np.dstack([a,al]).astype('uint8'),'RGBA')
def grad(a,b,d=(1,.4)):
    y,x=np.mgrid[0:H,0:W]; t=((x/W*d[0]+y/H*d[1])/(sum(d)))[...,None]; return Image.fromarray((np.array(a)*(1-t)+np.array(b)*t).astype('uint8'))
def rays(im,c,n=18,cx=.7,cy=.55):
    o=Image.new('RGBA',(W,H)); d=ImageDraw.Draw(o)
    for i in range(n): a=i/n*6.283; d.polygon([(cx*W,cy*H)]+[(cx*W+1500*np.cos(a+k),cy*H+1500*np.sin(a+k)) for k in(0,3.14/n)],fill=c)
    im.paste(o,(0,0),o)
def logo(d,x,y,c): d.ellipse((x,y,x+30,y+30),outline=c,width=5); d.ellipse((x+10,y+10,x+20,y+20),fill=c); d.text((x+42,y-3),'HALCYON',font=F('BarlowBold',34),fill=c)
def ad(n,hero,a,b,ray,lines,sub,col=(255,255,255),x=44,size=112,px=430):
    im=grad(a,b); rays(im,ray); 
    if hero: p=cut(hero).resize((640,640)); sh=Image.new('RGBA',p.size,(0,0,0,150)); sh.putalpha(p.split()[3].point(lambda v:v//2)); im.paste(sh.filter(ImageFilter.GaussianBlur(14)),(px+16,-30),sh.filter(ImageFilter.GaussianBlur(14))); im.paste(p,(px,-50),p)
    d=ImageDraw.Draw(im); y=70
    for l in lines: d.text((x+4,y+4),l,font=F('Anton',size),fill=(0,0,0)); d.text((x,y),l,font=F('Anton',size),fill=col); y+=int(size*1.12)
    d.text((x+2,y+18),sub,font=F('BarlowBold',30),fill=col); logo(d,x,H-62,col); im.save(f'{R}/posters/{n}.png')
ad('ad_ballast','ballast',(24,52,60),(190,96,24),(255,190,90,34),['THE WEIGHT','OF THE WORLD.','HANDLED.'],'BALLAST SLEEPS ON HALCYON MEMORY FOAM',size=88)
ad('ad_glasswing','glasswing',(8,70,92),(150,225,235),(255,255,255,40),['NOTHING','TO HIDE.'],'GLASSWING CLARITY SERUM  /  NOT EVALUATED')
ad('ad_marquee','marquee',(90,8,16),(240,150,40),(255,225,150,44),['97% OF YOU',"CAN'T BE",'WRONG.'],'MARQUEE LIVE  /  THE ANNIVERSARY SPECIAL',size=98)
ad('ad_corp',None,(236,238,236),(150,205,200),(255,255,255,60),["YOU'RE","WELCOME."],'HALCYON GROUP.  WE WERE ALREADY THERE.',col=(16,44,50),size=170)
ad('ad_ins',None,(14,20,44),(40,110,160),(255,255,255,16),['ACTS OF GOD','ARE NOT COVERED.'],'HALCYON MUTUAL  /  READ YOUR POLICY',size=122)
def leak(n,head,rows,stamp):
    im=Image.new('RGB',(W,H),(208,202,184)); d=ImageDraw.Draw(im); a=np.array(im).astype(int); a+=np.random.default_rng(3).integers(-9,9,a.shape[:2])[...,None]; im=Image.fromarray(a.clip(0,255).astype('uint8')); d=ImageDraw.Draw(im)
    d.rectangle((0,0,W,86),fill=(22,20,20)); d.text((36,14),head,font=F('BarlowBold',50),fill=(240,235,220)); y=112
    for i,r in enumerate(rows):
        if r[0]=='#': w=random.randint(300,820); d.rectangle((40,y+6,40+w,y+34),fill=(18,16,16)); y+=48
        else: big=r[0]=='!'; d.text((40,y),r.lstrip('!'),font=F('Anton' if big else 'Barlow',104 if big else 42),fill=(150,16,10) if big else (24,22,22)); y+=140 if big else 54
    s=Image.new('RGBA',(560,110)); q=ImageDraw.Draw(s); q.rectangle((4,4,555,105),outline=(190,20,14,230),width=8); q.text((280,52),stamp,font=F('Anton',62),fill=(190,20,14,230),anchor='mm'); s=s.rotate(11,expand=True,resample=3); im.paste(s,(430,390),s); im.save(f'{R}/posters/{n}.png')
leak('leak_larkin','CLAIM 4471  /  LARKIN STREET',['!112 DEAD','Listed cause: weather.','Actual cause: take six.','#'],'ACT OF GOD')
leak('leak_trial','TALENT DEVELOPMENT  /  TRIAL 09',['!31 ENROLLED','30 "relocated".','1 has a fragrance line.','#'],'DO NOT RETAIN')
leak('leak_rescue','BROADCAST SCHEDULE  /  Q3',['!EVERY RESCUE','was on the calendar','before the disaster was.','#'],'APPROVED')
