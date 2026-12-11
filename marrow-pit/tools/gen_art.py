#!/usr/bin/env python3
"""Deterministic placeholder art generator for Marrow Pit. Requires Pillow."""
import json, math, random, os
from PIL import Image, ImageDraw, ImageFilter, ImageChops

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets/art/placeholder")
BONE = (232, 224, 208); BLOOD = (122, 28, 20); INK = (20, 17, 15)
entries = []

def save(img, sub, name, aid):
    d = os.path.join(OUT, sub); os.makedirs(d, exist_ok=True)
    img.save(os.path.join(d, name + ".png"))
    entries.append({"id": aid, "path": f"res://assets/art/placeholder/{sub}/{name}.png", "placeholder": True})

def noise(size, seed, scale=8):
    r = random.Random(seed)
    small = Image.new("L", (max(2, size[0] // scale), max(2, size[1] // scale)))
    small.putdata([r.randint(0, 255) for _ in range(small.size[0] * small.size[1])])
    return small.resize(size, Image.BICUBIC).filter(ImageFilter.GaussianBlur(scale / 3))

def lerp(a, b, t): return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))

def tint_noise(size, seed, base, hi, scale=24):
    n = noise(size, seed, scale)
    return Image.composite(Image.new("RGB", size, hi), Image.new("RGB", size, base), n.point(lambda v: v // 3))

# ---------- creatures ----------
def E(c, x, y, rx, ry): return ("e", x, y, rx, ry)
def P(*pts): return ("p", pts)
def L(*pts): return ("l", pts)  # thick limb stroke

SPECIES = {
 "ash_hound": ([E(0,230,280,110,60), E(0,350,250,50,40), P((370,215),(420,170),(400,235)), P((355,215),(375,150),(385,225)),
   P((385,250),(470,275),(385,285)), L(150,320,130,420,110,440), L(200,330,200,430,185,445), L(290,330,300,425,320,440), L(330,320,360,420,385,440),
   L(125,265,70,215,50,170)], (150,70,40)),
 "gutter_boar": ([E(0,240,285,135,85), E(0,380,290,60,50), P((410,300),(470,330),(420,335)), P((405,290),(440,250),(420,300)),
   P((360,240),(375,195),(395,245)), L(160,340,150,430,135,445), L(210,350,210,435,195,445), L(290,350,300,435,320,445), L(335,340,355,430,370,445),
   P((120,230),(170,190),(250,200),(300,200),(330,240),(150,260))], (110,60,30)),
 "carrion_strix": ([E(0,256,300,50,70), E(0,256,215,35,38), P((256,225),(300,260),(256,265)), P((205,300),(60,200),(90,330),(40,380),(215,380)),
   P((307,300),(452,200),(422,330),(472,380),(297,380)), L(235,360,225,430,200,440), L(277,360,287,430,312,440), P((256,380),(240,460),(272,460))], (80,60,70)),
 "marrow_crawler": ([E(0,256,300,170,95), E(0,256,240,120,70), E(0,420,300,45,40)] +
   [L(120+i*45,360,95+i*50,430,85+i*50,450) for i in range(6)] + [P((140,200),(170,150),(200,205)),P((220,190),(256,130),(292,190)),P((310,205),(345,150),(375,200))], (60,50,90)),
 "pale_stag": ([E(0,240,290,110,65), E(0,350,200,28,70), E(0,385,150,35,28), L(395,130,370,70,330,30), L(370,70,400,40,430,20), L(395,125,440,70,480,50), L(440,70,455,30),
   L(350,125,300,70,270,30), L(160,340,150,440,145,470), L(200,345,205,445,200,470), L(290,345,295,445,300,470), L(325,335,350,440,355,470)], (200,190,170)),
 "gloam_lurker": ([E(0,256,320,190,55), E(0,420,320,50,35), P((330,280),(360,200),(380,285)), P((300,285),(300,220),(340,285)),
   P((70,320),(20,250),(20,390)), E(0,420,312,10,10)] + [L(180+i*45,350,175+i*45,420,160+i*45,440) for i in range(3)], (30,70,70)),
 "bile_sloth": ([E(0,256,260,150,120), E(0,256,150,50,50), L(120,230,60,330,70,440), L(390,230,450,330,440,440), L(190,360,180,430,160,450), L(320,360,330,430,350,450),
   E(0,256,160,22,18)], (90,100,40)),
 "grave_wyrm": ([L(40,440,90,330,160,360,230,250,300,300,330,180,300,110), E(0,330,110,55,40), P((350,95),(460,120),(350,140)),
   P((310,80),(290,30),(340,70)), P((120,330),(130,290),(150,340)), P((200,260),(215,220),(230,265)), P((290,275),(310,240),(320,290))], (120,40,30)),
}

def draw_shapes(d, shapes, fill, w=28):
    for s in shapes:
        if s[0] == "e": _, x, y, rx, ry = s; d.ellipse([x-rx, y-ry, x+rx, y+ry], fill=fill)
        elif s[0] == "p": d.polygon(s[1], fill=fill)
        else:
            p = s[1:] if False else s[1]
            d.line(p, fill=fill, width=w, joint="curve")
            for i in range(0, len(p) - 1, 2): d.ellipse([p[i]-w//2, p[i+1]-w//2, p[i]+w//2, p[i+1]+w//2], fill=fill)

def fix_limbs(shapes):
    return [s if s[0] != "l" else ("l", s[1:]) for s in shapes] if False else shapes

def creature(name, shapes, hue, seed):
    S = 2; sz = (512 * S, 512 * S)
    m = Image.new("L", sz, 0); d = ImageDraw.Draw(m)
    sc = []
    for s in shapes:
        if s[0] == "e": sc.append(("e",) + tuple(v * S for v in s[1:]))
        elif s[0] == "p": sc.append(("p", [(x * S, y * S) for x, y in s[1]]))
        else: sc.append(("l", tuple(v * S for v in s[1])))
    for s in sc:
        draw_shapes(d, [s], 255, 28 * S)
    m = m.filter(ImageFilter.GaussianBlur(3)).point(lambda v: 255 if v > 110 else 0).filter(ImageFilter.GaussianBlur(1.5))
    m = m.resize((512, 512), Image.LANCZOS)
    # body: ink-wash with hue rim light
    n = noise((512, 512), seed, 14); n2 = noise((512, 512), seed + 1, 4)
    body = Image.new("RGB", (512, 512), INK)
    base = lerp(INK, hue, 0.45)
    wash = Image.composite(Image.new("RGB", (512, 512), base), Image.new("RGB", (512, 512), INK), n.point(lambda v: min(255, v * 2 - 60) if v > 30 else 0))
    inner = m.filter(ImageFilter.GaussianBlur(10)).point(lambda v: 255 - v)  # edge highlight where mask falls off
    rim = ImageChops.multiply(m, inner.point(lambda v: min(255, v * 2)))
    wash = Image.composite(Image.new("RGB", (512, 512), lerp(hue, BONE, 0.2)), wash, rim)
    grain = n2.point(lambda v: 40 if v > 150 else 0)
    wash = Image.composite(Image.new("RGB", (512, 512), BONE), wash, grain.point(lambda v: v if v else 0))
    out = Image.new("RGBA", (512, 512), (0, 0, 0, 0)); out.paste(wash, (0, 0), m)
    # blood fleck + eye
    d = ImageDraw.Draw(out); r = random.Random(seed)
    ys, xs = [], []
    px = m.load()
    pts = [(x, y) for x in range(0, 512, 6) for y in range(0, 512, 6) if px[x, y] > 200]
    for x, y in r.sample(pts, min(10, len(pts))): d.ellipse([x-3, y-2, x+4, y+3], fill=BLOOD + (255,))
    return out

# ---------- backgrounds ----------
W, H = 1080, 1920
def vgrad(top, bot):
    g = Image.linear_gradient("L").resize((W, H))
    return Image.composite(Image.new("RGB", (W, H), bot), Image.new("RGB", (W, H), top), g)

def vignette(img, strength=0.85):
    v = Image.radial_gradient("L").resize((W, H))  # black centre -> white edge
    dark = Image.new("RGB", (W, H), INK)
    return Image.composite(dark, img, v.point(lambda p: int(p * strength)))

def ridge(d, seed, base_y, amp, fill, step=30, rough=1.0):
    r = random.Random(seed); pts = [(0, H)]
    y = base_y
    for x in range(0, W + step, step):
        y = base_y + r.uniform(-amp, amp) * rough; pts.append((x, y))
    pts.append((W, H)); d.polygon(pts, fill=fill)

def habitat(name, seed, top, bot, accent, kind):
    img = vgrad(top, bot); n = noise((W, H), seed, 40)
    img = Image.composite(Image.new("RGB", (W, H), lerp(top, accent, .35)), img, n.point(lambda v: v // 4))
    d = ImageDraw.Draw(img); r = random.Random(seed)
    for i, col in enumerate([lerp(bot, INK, .3), lerp(bot, INK, .55), lerp(bot, INK, .8)]):
        y0 = 900 + i * 240
        if kind == "weir":
            for k in range(7): x = k * 170 + r.randint(-20, 20); d.rectangle([x, y0 - 300 + i * 40, x + 60, H], fill=col)
            ridge(d, seed + i, y0 + 100, 20, col, rough=0.3)
        elif kind == "ash":
            ridge(d, seed + i, y0 - 100, 130, col)
        elif kind == "wood":
            for k in range(9):
                x = r.randint(0, W); d.line([x, H, x + r.randint(-40, 40), y0 - 500], fill=col, width=r.randint(24, 46))
                for b in range(3): bx = x; by = H - (b + 1) * 260; d.arc([bx - 90, by - 140, bx + 90, by + 40], 200, 340, fill=col, width=14)
        elif kind == "deep":
            ridge(d, seed + i, y0 - 150, 90, col, step=60)
            for k in range(5): x = r.randint(0, W); d.polygon([(x, 0), (x + 40, 0), (x + 20, r.randint(250, 700))], fill=col)
        elif kind == "throat":
            for k in range(12): y = 160 * k + i * 40; d.arc([-300 + i * 80, y, W + 300 - i * 80, y + 320], 0, 180, fill=col, width=40)
    # marrow glow veins
    glow = Image.new("RGB", (W, H), INK); gd = ImageDraw.Draw(glow)
    for k in range(6):
        x, y = r.randint(100, 980), H
        pts = [(x, y)]
        while y > 700:
            x += r.randint(-50, 50); y -= r.randint(60, 120); pts.append((x, y))
        gd.line(pts, fill=accent, width=6)
    glow = glow.filter(ImageFilter.GaussianBlur(7))
    img = ImageChops.add(img, glow.point(lambda v: v // 2))
    return vignette(img)

def arena():
    img = vgrad((14, 11, 10), (40, 30, 24)); d = ImageDraw.Draw(img); r = random.Random(77)
    d.rectangle([0, 0, W, 420], fill=(28, 22, 19))
    for k in range(0, W, 90): d.rectangle([k, 100, k + 50, 420], fill=(20, 16, 14))
    d.ellipse([-120, 520, W + 120, 1760], fill=(86, 70, 54)); d.ellipse([-60, 580, W + 60, 1700], fill=(116, 98, 78))
    img = Image.composite(tint_noise((W, H), 5, (70, 56, 44), (150, 130, 105), 20), img, Image.new("L", (W, H), 0))  # noop guard
    n = noise((W, H), 9, 12).point(lambda v: v // 6)
    d = ImageDraw.Draw(img)
    for _ in range(60): x, y = r.randint(150, 930), r.randint(700, 1600); d.ellipse([x, y, x + r.randint(20, 80), y + r.randint(8, 30)], fill=BLOOD if r.random() < .5 else (60, 48, 38))
    d.rectangle([440, 380, 640, 520], fill=INK); d.rectangle([450, 390, 630, 520], fill=(8, 6, 5))  # gate
    d.ellipse([-120, 520, W + 120, 1760], outline=BONE, width=4)
    img = ImageChops.add(img, Image.merge("RGB", (n, n, n)))
    return vignette(img, .9)

def crowd():
    w, h = 1080, 320
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0)); d = ImageDraw.Draw(img); r = random.Random(33)
    for row, col in enumerate([(32, 26, 22), (20, 17, 15), (10, 8, 7)]):
        x = -20 + row * 25
        while x < w:
            by = 140 + row * 60 + r.randint(-8, 8); hw = r.randint(26, 36); pose = r.randint(0, 3)
            d.ellipse([x - hw, by, x + hw, by + 200], fill=col + (255,))   # shoulders/body
            d.ellipse([x - 17, by - 38, x + 17, by - 4], fill=col + (255,))  # faceless head
            if pose == 1: d.line([x - hw + 6, by + 30, x - hw - 6, by - 60], fill=col + (255,), width=12)
            if pose == 2: d.line([x + hw - 6, by + 30, x + hw + 6, by - 60], fill=col + (255,), width=12); d.line([x - hw + 6, by + 30, x - hw - 6, by - 55], fill=col + (255,), width=12)
            if pose == 3: d.line([x + hw - 6, by + 30, x + hw + 14, by - 30], fill=col + (255,), width=12)
            x += r.randint(46, 64)
    rim = img.split()[3].filter(ImageFilter.GaussianBlur(2))
    return img

# ---------- overlays / icons ----------
def blank(): return Image.new("RGBA", (128, 128), (0, 0, 0, 0))

def scar(i):
    S = 4; im = Image.new("RGBA", (128 * S, 128 * S), (0, 0, 0, 0)); d = ImageDraw.Draw(im); r = random.Random(100 + i)
    col = BLOOD + (230,); pale = BONE + (200,)
    if i == 0: d.line([(20*S,20*S),(108*S,108*S)], fill=col, width=7*S)
    elif i == 1:
        for k in range(3): d.line([((20+k*18)*S,16*S),((50+k*18)*S,112*S)], fill=col, width=5*S)
    elif i == 2: d.line([(15*S,90*S),(60*S,50*S),(70*S,70*S),(112*S,30*S)], fill=col, width=6*S)
    elif i == 3:
        d.ellipse([34*S,34*S,94*S,94*S], outline=col, width=7*S)
        for k in range(8): a = k*math.pi/4; d.line([(64+30*math.cos(a))*S,(64+30*math.sin(a))*S,(64+50*math.cos(a))*S,(64+50*math.sin(a))*S], fill=pale, width=3*S)
    elif i == 4:
        d.line([(24*S,64*S),(104*S,64*S)], fill=col, width=7*S)
        for k in range(6): x = (30+k*14)*S; d.line([x,48*S,x,80*S], fill=pale, width=3*S)
    else:
        d.polygon([(64*S,16*S),(76*S,60*S),(112*S,64*S),(76*S,72*S),(64*S,112*S),(54*S,72*S),(16*S,64*S),(54*S,60*S)], fill=col)
    im = im.resize((128, 128), Image.LANCZOS)
    return im

def disc(): 
    im = blank(); d = ImageDraw.Draw(im); d.ellipse([4, 4, 123, 123], fill=INK + (255,), outline=BONE + (255,), width=3); return im

def mutation(i):
    S = 4; im = Image.new("RGBA", (128*S, 128*S), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.ellipse([4*S,4*S,123*S,123*S], fill=INK+(255,), outline=BLOOD+(255,), width=4*S); B = BONE+(255,); R = BLOOD+(255,)
    if i == 0:  # long tendons: taut lines
        for k in range(3): d.line([(34+k*30)*S,28*S,(44+k*30)*S,100*S], fill=B, width=5*S)
    elif i == 1:  # marrow vein
        d.line([(64*S,24*S),(48*S,56*S),(76*S,76*S),(60*S,104*S)], fill=R, width=8*S)
    elif i == 2:  # lantern eye
        d.ellipse([24*S,44*S,104*S,84*S], outline=B, width=5*S); d.ellipse([52*S,48*S,76*S,80*S], fill=R)
    elif i == 3:  # vestigial arm
        d.line([(40*S,100*S),(60*S,60*S),(92*S,44*S)], fill=B, width=9*S)
        for k in range(3): d.line([(92*S,44*S),((108+k*2)*S,(26+k*14)*S)], fill=B, width=4*S)
    elif i == 4:  # hollow song
        for k in range(3): d.arc([(34-k*10)*S,(34-k*10)*S,(94+k*10)*S,(94+k*10)*S], -50, 50, fill=B, width=5*S)
        d.ellipse([30*S,54*S,50*S,74*S], fill=R)
    else:  # marrow echo: concentric
        for k in range(3): d.ellipse([(24+k*14)*S,(24+k*14)*S,(104-k*14)*S,(104-k*14)*S], outline=B if k != 1 else R, width=5*S)
    return im.resize((128, 128), Image.LANCZOS)

def icon(name):
    S = 4; im = Image.new("RGBA", (128*S, 128*S), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.ellipse([4*S,4*S,123*S,123*S], fill=INK+(255,), outline=BONE+(255,), width=3*S); B = BONE+(255,); R = BLOOD+(255,)
    c = 64*S
    def pt(x, y): return (x*S, y*S)
    if name == "marrow":
        d.polygon([pt(64,22),pt(92,70),pt(64,106),pt(36,70)], fill=R, outline=B); d.line([pt(64,40),pt(64,90)], fill=B, width=3*S)
    elif name == "bone":
        d.line([pt(36,92),pt(92,36)], fill=B, width=12*S)
        for p in [(30,86),(42,98),(86,30),(98,42)]: d.ellipse([(p[0]-10)*S,(p[1]-10)*S,(p[0]+10)*S,(p[1]+10)*S], fill=B)
    elif name == "favor":
        pts = [pt(64+ (34 if k%2==0 else 15)*math.cos(-math.pi/2+k*math.pi/5), 64+(34 if k%2==0 else 15)*math.sin(-math.pi/2+k*math.pi/5)) for k in range(10)]
        d.polygon(pts, fill=B)
    elif name == "debt":
        d.rectangle([pt(34,28),pt(94,100)], outline=B, width=4*S)
        for y in (46,62,78): d.line([pt(44,y),pt(84,y)], fill=B, width=3*S)
        d.line([pt(40,92),pt(88,36)], fill=R, width=5*S)
    elif name == "mercy":
        d.ellipse([pt(44,50),pt(84,106)], outline=B, width=5*S)
        d.polygon([pt(64,24),pt(52,44),pt(76,44)], fill=B); d.line([pt(64,44),pt(64,60)], fill=B, width=4*S)
    elif name == "slay":
        d.line([pt(64,22),pt(64,92)], fill=B, width=8*S); d.polygon([pt(64,108),pt(56,92),pt(72,92)], fill=B)
        d.line([pt(42,52),pt(86,52)], fill=R, width=7*S)
    elif name == "week":
        d.ellipse([pt(30,30),pt(98,98)], outline=B, width=5*S); d.line([pt(64,64),pt(64,42)], fill=B, width=4*S); d.line([pt(64,64),pt(82,72)], fill=R, width=5*S)
    elif name == "feed":
        d.pieslice([pt(28,40),pt(100,112)], 0, 180, fill=B); d.line([pt(24,56),pt(104,56)], fill=B, width=4*S)
        for x in (48,64,80): d.ellipse([pt(x-5,30),pt(x+5,46)], fill=R)
    elif name == "calm":
        for k in range(3): d.arc([pt(24,36+k*20),pt(72,76+k*20)], 180, 360, fill=B, width=4*S); d.arc([pt(56,36+k*20),pt(104,76+k*20)], 0, 180, fill=B, width=4*S)
    return im.resize((128, 128), Image.LANCZOS)

def panel():
    sz = 192; im = tint_noise((sz, sz), 4, (24, 20, 18), (46, 38, 32), 12).convert("RGBA")
    d = ImageDraw.Draw(im); d.rectangle([0, 0, sz-1, sz-1], outline=BONE+(255,), width=3); d.rectangle([10, 10, sz-11, sz-11], outline=BLOOD+(255,), width=2)
    for x, y in [(6,6),(sz-7,6),(6,sz-7),(sz-7,sz-7)]: d.ellipse([x-5, y-5, x+5, y+5], fill=BONE+(255,))
    return im

def app_icon():
    S = 4; im = Image.new("RGB", (128*S, 128*S), INK); d = ImageDraw.Draw(im)
    d.ellipse([28*S,28*S,100*S,100*S], outline=BONE, width=6*S); d.line([(40*S,90*S),(88*S,38*S)], fill=BLOOD, width=8*S)
    return im.resize((128, 128), Image.LANCZOS)

def main():
    for i, (sp, (shapes, hue)) in enumerate(SPECIES.items()):
        save(creature(sp, shapes, hue, 1000 + i), "creatures", sp, f"art.creature.{sp}")
    hab = {
     "gutter_weirs": ((20,26,24),(40,52,46),(60,140,110),"weir"),
     "ashfall_barrens": ((30,24,22),(80,64,54),(200,90,40),"ash"),
     "ribcage_wood": ((18,16,16),(60,52,46),(190,180,160),"wood"),
     "seeping_deep": ((14,12,24),(40,30,60),(150,60,170),"deep"),
     "the_throat": ((24,8,8),(70,18,14),(220,60,40),"throat")}
    for i, (n, (t, b, a, k)) in enumerate(hab.items()):
        save(habitat(n, 200 + i, t, b, a, k), "habitats", n, f"art.habitat.{n}")
    save(arena(), "arena", "arena_main", "art.arena.main")
    save(crowd(), "crowd", "crowd_strip", "art.crowd.strip")
    for i in range(6): save(scar(i), "scars", f"scar_{i+1}", f"art.scar.{i+1}")
    for i in range(6): save(mutation(i), "mutations", f"mutation_{i+1}", f"art.mutation.{i+1}")
    for n in ["marrow","bone","favor","debt","mercy","slay","week","feed","calm"]:
        save(icon(n), "icons", n, f"art.icon.{n}")
    save(panel(), "ui", "panel", "art.ui.panel")
    app_icon().save(os.path.join(OUT, "icon.png"))
    with open(os.path.join(ROOT, "data/asset_manifest_art.json"), "w") as f:
        json.dump({"entries": entries}, f, indent=1); f.write("\n")
    print(len(entries), "entries")

if __name__ == "__main__":
    main()
