"""App icon and splash: a road that spirals back to a lit gate."""
import math,os
from PIL import Image,ImageDraw,ImageFilter,ImageFont
A=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','assets'); N=1024
def art(bg=True):
    im=Image.new('RGBA',(N,N),(14,16,24,255) if bg else (0,0,0,0)); d=ImageDraw.Draw(im); c=N/2
    if bg:
        for r in range(520,0,-8): t=1-r/520; d.ellipse([c-r,c-r,c+r,c+r],fill=(int(14+t*46),int(16+t*30),int(24+t*30),255))
        for i in range(34): a=i*2*math.pi/34; r=455+22*math.sin(i*5); x,y=c+r*math.cos(a),c+r*math.sin(a); h=150+40*math.sin(i*3); [d.polygon([(x-46+k*8,y+h*.3-k*38),(x+46-k*8,y+h*.3-k*38),(x,y-h*.45-k*38)],fill=(10,15,18,255)) for k in range(2)]
    pts=[(c+(355-330*t)*math.cos(t*4.6*math.pi+1.57),c+(355-330*t)*math.sin(t*4.6*math.pi+1.57)*.94) for t in [i/400 for i in range(340)]]
    for i,(x,y) in enumerate(pts): t=i/340; w=36-20*t; d.ellipse([x-w,y-w,x+w,y+w],fill=(int(120+100*t),int(88+90*t),int(58+40*t),255))
    g=Image.new('RGBA',(N,N),(0,0,0,0)); e=ImageDraw.Draw(g); e.ellipse([c-190,c-210,c+190,c+170],fill=(255,170,70,150)); im=Image.alpha_composite(im,g.filter(ImageFilter.GaussianBlur(60))); d=ImageDraw.Draw(im); K=(16,14,18,255)
    d.rectangle([c-120,c-120,c-70,c+110],fill=K); d.rectangle([c+70,c-120,c+120,c+110],fill=K); d.polygon([(c-150,c-110),(c+150,c-110),(c,c-215)],fill=K); d.rectangle([c-66,c-104,c+66,c+110],fill=(255,196,92,255)); d.polygon([(c-20,c+110),(c+20,c+110),(c+13,c+5),(c-13,c+5)],fill=K); d.ellipse([c-15,c-28,c+15,c+2],fill=K); return im
im=art(); im.resize((512,512),1).save(f'{A}/icon.png'); im.resize((432,432),1).save(f'{A}/icon_bg.png')
fg=Image.new('RGBA',(432,432),(0,0,0,0)); fg.save(f'{A}/icon_fg.png'); im.resize((192,192),1).save(f'{A}/icon_192.png')
s=Image.new('RGB',(1560,720),(5,6,9)); s.paste(im.convert('RGB').resize((300,300),1),(630,130),im.resize((300,300),1).split()[3]); m=Image.new('L',(300,300),0); ImageDraw.Draw(m).ellipse([6,6,294,294],fill=255); s=Image.new('RGB',(1560,720),(5,6,9)); s.paste(im.convert('RGB').resize((300,300),1),(630,130),m)
f=ImageFont.truetype(f'{A}/fonts/EBGaramond12-Bold.otf',96); d=ImageDraw.Draw(s); w=d.textlength('Ashwick',f); d.text((780-w/2,460),'Ashwick',(239,227,200),f); s.save(f'{A}/splash.png')
