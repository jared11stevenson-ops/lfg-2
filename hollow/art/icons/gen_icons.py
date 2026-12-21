"""Ashwick launcher icons (v1.0), painted procedurally in the Ashen look: a lantern on a dark road under trees.

    python3 art/icons/gen_icons.py            -> art/icons/icon_192.png, adaptive_fg_432.png, adaptive_bg_432.png,
                                                 adaptive_mono_432.png, preview_*.png (mask previews, not shipped)

Painted at 4x and downsampled. Background = night sky, fog, tree line, road and the lantern's light pool; foreground =
the lantern and its halo, kept inside the adaptive-icon safe circle (66 of 108 dp). Original art, no sources.
"""
import math, os, random
from PIL import Image, ImageDraw, ImageFilter, ImageChops

OUT = os.path.dirname(os.path.abspath(__file__))
N = 432
K = 4
S = N * K
rnd = random.Random(1137)

def C(r, g, b, a=1.0):
    return (int(r * 255), int(g * 255), int(b * 255), int(a * 255))

def layer():
    return Image.new("RGBA", (S, S), (0, 0, 0, 0))

def over(base, top):
    return Image.alpha_composite(base, top)

def add(base, top):
    """Additive blend of an RGBA glow layer (alpha scales the colour)."""
    r, g, b, a = top.split()
    a_f = a.point(lambda v: v)
    rgb = Image.merge("RGB", (ImageChops.multiply(r, a_f), ImageChops.multiply(g, a_f), ImageChops.multiply(b, a_f)))
    out = ImageChops.add(base.convert("RGB"), rgb)
    out = out.convert("RGBA"); out.putalpha(base.split()[3])
    return out

def vgrad(stops):
    """Vertical gradient from [(y_frac, colour)] stops."""
    im = Image.new("RGBA", (1, S))
    px = im.load()
    for y in range(S):
        f = y / (S - 1)
        for i in range(len(stops) - 1):
            y0, c0 = stops[i]; y1, c1 = stops[i + 1]
            if y0 <= f <= y1:
                t = (f - y0) / max(1e-6, y1 - y0)
                t = t * t * (3 - 2 * t)
                px[0, y] = tuple(int(c0[k] + (c1[k] - c0[k]) * t) for k in range(4))
                break
    return im.resize((S, S))

def radial(cx, cy, r, col, power=2.0):
    im = layer()
    d = ImageDraw.Draw(im)
    steps = 64
    for i in range(steps, 0, -1):
        f = i / steps
        a = (1.0 - f) ** power
        rr = r * f
        d.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], fill=(col[0], col[1], col[2], int(col[3] * a)))
    return im.filter(ImageFilter.GaussianBlur(r * 0.06))

def pine(d, x, base_y, h, w, col, tiers=6, lean=0.0):
    """Layered pine silhouette: stacked drooping triangles."""
    for i in range(tiers):
        t0 = i / tiers
        ty = base_y - h * (0.18 + t0 * 0.82)
        tw = w * (1.0 - t0 * 0.8)
        top = base_y - h * min(1.0, 0.18 + (i + 1.6) / tiers * 0.82)
        cx = x + lean * (base_y - ty) * 0.08
        pts = [(cx, top), (cx + tw * 0.5, ty + h * 0.05), (cx + tw * 0.18, ty - h * 0.015),
               (cx, ty + h * 0.02), (cx - tw * 0.2, ty - h * 0.012), (cx - tw * 0.5, ty + h * 0.05)]
        d.polygon(pts, fill=col)
    d.rectangle([x - w * 0.03, base_y - h * 0.2, x + w * 0.03, base_y + h * 0.05], fill=col)

def branch(d, x0, y0, ang, length, width, col, depth):
    if depth <= 0 or length < S * 0.008: return
    x1 = x0 + math.cos(ang) * length; y1 = y0 + math.sin(ang) * length
    d.line([(x0, y0), (x1, y1)], fill=col, width=max(1, int(width)))
    d.ellipse([x1 - width * 0.5, y1 - width * 0.5, x1 + width * 0.5, y1 + width * 0.5], fill=col)
    for k in range(2):
        branch(d, x1, y1, ang + rnd.uniform(-0.65, 0.65) + (0.25 if k else -0.25), length * rnd.uniform(0.6, 0.78), width * 0.66, col, depth - 1)

# ------------------------------------------------------------------ background
VP = (S * 0.5, S * 0.5)          # vanishing point of the road

def background():
    bg = vgrad([(0.0, C(0.045, 0.055, 0.085)), (0.36, C(0.11, 0.13, 0.17)), (0.52, C(0.25, 0.27, 0.29)),
                (0.6, C(0.13, 0.14, 0.16)), (1.0, C(0.05, 0.05, 0.06))])
    # pale moon haze high on the right
    bg = add(bg, radial(S * 0.72, S * 0.2, S * 0.3, C(0.35, 0.42, 0.5, 0.35), 2.2))
    m = layer(); d = ImageDraw.Draw(m)
    d.ellipse([S * 0.66, S * 0.13, S * 0.78, S * 0.25], fill=C(0.82, 0.84, 0.78, 0.55))
    bg = over(bg, m.filter(ImageFilter.GaussianBlur(S * 0.006)))
    # far tree line, fogged into the sky
    far = layer(); d = ImageDraw.Draw(far)
    x = -S * 0.05
    while x < S * 1.05:
        h = S * rnd.uniform(0.09, 0.17)
        pine(d, x, S * 0.53, h, h * 0.42, C(0.16, 0.19, 0.22), 5)
        x += S * rnd.uniform(0.025, 0.05)
    bg = over(bg, far.filter(ImageFilter.GaussianBlur(S * 0.003)))
    # fog band over the horizon
    bg = add(bg, vgrad([(0.0, (0, 0, 0, 0)), (0.42, (0, 0, 0, 0)), (0.52, C(0.2, 0.23, 0.25, 0.55)), (0.62, (0, 0, 0, 0)), (1.0, (0, 0, 0, 0))]))
    # ground
    g = layer(); d = ImageDraw.Draw(g)
    d.rectangle([0, int(S * 0.525), S, S], fill=(255, 255, 255, 255))
    ground = vgrad([(0.0, C(0.2, 0.22, 0.24)), (0.525, C(0.2, 0.22, 0.24)), (0.6, C(0.085, 0.095, 0.1)), (1.0, C(0.035, 0.04, 0.045))])
    bg = Image.composite(ground, bg, g.split()[3])
    # road: a trapezoid to the vanishing point, slightly curving
    road = layer(); d = ImageDraw.Draw(road)
    pts = []
    for i in range(41):
        t = i / 40.0; y = VP[1] + (S - VP[1]) * t
        half = S * (0.012 + 0.48 * t ** 1.15)
        cx = VP[0] + math.sin(t * 2.6) * S * 0.03 * (1 - t)
        pts.append((cx - half, y))
    for i in range(40, -1, -1):
        t = i / 40.0; y = VP[1] + (S - VP[1]) * t
        half = S * (0.012 + 0.48 * t ** 1.15)
        cx = VP[0] + math.sin(t * 2.6) * S * 0.03 * (1 - t)
        pts.append((cx + half, y))
    d.polygon(pts, fill=(255, 255, 255, 255))
    roadcol = vgrad([(0.0, C(0.22, 0.23, 0.24)), (0.5, C(0.2, 0.21, 0.22)), (0.62, C(0.13, 0.125, 0.12)), (1.0, C(0.09, 0.085, 0.08))])
    road = Image.composite(roadcol, layer(), road.split()[3])
    d = ImageDraw.Draw(road)
    # ruts
    for side in (-1, 1):
        rp = []
        for i in range(41):
            t = i / 40.0; y = VP[1] + (S - VP[1]) * t
            half = S * (0.012 + 0.48 * t ** 1.15)
            cx = VP[0] + math.sin(t * 2.6) * S * 0.03 * (1 - t)
            rp.append((cx + side * half * 0.5, y))
        d.line(rp, fill=C(0.06, 0.055, 0.055, 0.8), width=int(S * 0.012))
    bg = over(bg, road.filter(ImageFilter.GaussianBlur(S * 0.002)))
    # stones and tufts at the verges
    st = layer(); d = ImageDraw.Draw(st)
    for i in range(70):
        t = rnd.uniform(0.15, 1.0); y = VP[1] + (S - VP[1]) * t
        half = S * (0.012 + 0.48 * t ** 1.15)
        x = VP[0] + rnd.choice((-1, 1)) * half * rnd.uniform(0.95, 1.25)
        r = S * 0.006 * (0.3 + t) * rnd.uniform(0.6, 1.4)
        d.ellipse([x - r * 1.4, y - r, x + r * 1.4, y + r * 0.6], fill=C(0.11, 0.11, 0.12))
    bg = over(bg, st)
    # the lantern's warm pool on the road (under where the foreground lantern stands)
    bg = add(bg, radial(S * 0.5, S * 0.7, S * 0.34, C(0.62, 0.34, 0.1, 0.6), 2.6))
    bg = add(bg, radial(S * 0.5, S * 0.68, S * 0.14, C(0.7, 0.42, 0.15, 0.55), 2.0))
    # near trees framing the road: dark, cool
    near = layer(); d = ImageDraw.Draw(near)
    for (x, h, w) in [(S * 0.06, S * 0.95, S * 0.42), (S * 0.2, S * 0.62, S * 0.26), (S * 0.94, S * 1.0, S * 0.44), (S * 0.8, S * 0.6, S * 0.24)]:
        pine(d, x, S * 0.98 if h > S * 0.9 else S * 0.7, h, w, C(0.02, 0.035, 0.04) if h > S * 0.9 else C(0.05, 0.07, 0.075), 8)
    # bare branches reaching over the road from the left
    branch(d, S * 0.02, S * 0.28, -0.35, S * 0.2, S * 0.022, C(0.03, 0.04, 0.045), 5)
    branch(d, S * 0.98, S * 0.36, math.pi + 0.3, S * 0.18, S * 0.02, C(0.03, 0.04, 0.045), 5)
    near = near.filter(ImageFilter.GaussianBlur(S * 0.0015))
    # warm rim light on the trees nearest the lantern
    rim = radial(S * 0.5, S * 0.72, S * 0.5, C(0.5, 0.3, 0.1, 0.35), 2.0)
    near_rgb = add(near, Image.composite(rim, layer(), near.split()[3]))
    bg = over(bg, near_rgb)
    # low ground fog
    fog = layer(); d = ImageDraw.Draw(fog)
    for i in range(16):
        y = S * rnd.uniform(0.6, 0.95); x = S * rnd.uniform(-0.1, 1.0); w = S * rnd.uniform(0.3, 0.6)
        d.ellipse([x, y - S * 0.025, x + w, y + S * 0.025], fill=C(0.5, 0.56, 0.6, 0.07))
    bg = over(bg, fog.filter(ImageFilter.GaussianBlur(S * 0.02)))
    # vignette
    vig = layer(); d = ImageDraw.Draw(vig)
    for i in range(40):
        f = i / 40.0
        a = int(255 * 0.5 * f ** 2.2)
        inset = S * 0.5 * (1 - f)
        d.ellipse([S * 0.5 - S * 0.75 + inset * 0.0 - (1 - f) * 0, S * 0.5 - S * 0.75, S * 0.5 + S * 0.75, S * 0.5 + S * 0.75], outline=None)
    v = Image.new("L", (S, S), 0)
    vd = ImageDraw.Draw(v)
    steps = 48
    for i in range(steps):
        f = i / steps
        rr = S * (0.95 - 0.45 * f)
        vd.ellipse([S * 0.5 - rr, S * 0.5 - rr, S * 0.5 + rr, S * 0.5 + rr], fill=int(255 * f))
    v = v.filter(ImageFilter.GaussianBlur(S * 0.04))
    dark = Image.new("RGBA", (S, S), C(0.01, 0.01, 0.02))
    bg = Image.composite(bg, dark, v.point(lambda p: int(110 + p * 145 / 255)))
    return bg.convert("RGBA")

# ------------------------------------------------------------------ foreground: the lantern
LX, LY = S * 0.5, S * 0.54     # globe centre
def lantern(glow=True, mono=False):
    fg = layer()
    if glow and not mono:
        fg = over(fg, radial(LX, LY, S * 0.33, C(1.0, 0.6, 0.2, 0.5), 2.8))
        fg = over(fg, radial(LX, LY, S * 0.17, C(1.0, 0.76, 0.4, 0.6), 2.0))
    d = ImageDraw.Draw(fg)
    iron = C(1, 1, 1) if mono else C(0.09, 0.075, 0.07)
    iron_hi = C(1, 1, 1) if mono else C(0.42, 0.3, 0.18)
    u = S * 0.01
    # bail handle
    d.arc([LX - 5.2 * u, LY - 17.5 * u, LX + 5.2 * u, LY - 8 * u], 180, 360, fill=iron, width=int(1.1 * u))
    d.ellipse([LX - 1.4 * u, LY - 18.6 * u, LX + 1.4 * u, LY - 15.9 * u], outline=iron, width=int(0.8 * u))
    # cap: a little roof
    d.polygon([(LX - 7.2 * u, LY - 8.2 * u), (LX + 7.2 * u, LY - 8.2 * u), (LX + 4 * u, LY - 12.2 * u), (LX - 4 * u, LY - 12.2 * u)], fill=iron)
    d.rectangle([LX - 2.4 * u, LY - 13.6 * u, LX + 2.4 * u, LY - 12 * u], fill=iron)
    d.rectangle([LX - 6.6 * u, LY - 8.6 * u, LX + 6.6 * u, LY - 6.9 * u], fill=iron)
    # globe
    if mono:
        d.ellipse([LX - 6.4 * u, LY - 7.6 * u, LX + 6.4 * u, LY + 7.4 * u], fill=C(1, 1, 1))
    else:
        g = layer(); gd = ImageDraw.Draw(g)
        gd.ellipse([LX - 6.4 * u, LY - 7.6 * u, LX + 6.4 * u, LY + 7.4 * u], fill=C(0.78, 0.32, 0.06))
        g = over(g, Image.composite(radial(LX, LY + 0.5 * u, 9.5 * u, C(1.0, 0.86, 0.5, 1.0), 1.4), layer(), g.split()[3]))
        fg = over(fg, g)
        fl = layer(); fd = ImageDraw.Draw(fl)
        fd.polygon([(LX, LY - 5.6 * u), (LX + 2.0 * u, LY + 0.2 * u), (LX + 1.2 * u, LY + 2.0 * u), (LX, LY + 2.6 * u), (LX - 1.2 * u, LY + 2.0 * u), (LX - 2.0 * u, LY + 0.2 * u)], fill=C(1.0, 0.7, 0.25))
        fd.polygon([(LX, LY - 3.6 * u), (LX + 1.1 * u, LY + 0.6 * u), (LX, LY + 1.9 * u), (LX - 1.1 * u, LY + 0.6 * u)], fill=C(1.0, 0.99, 0.9))
        fg = over(fg, fl.filter(ImageFilter.GaussianBlur(u * 0.25)))
        d = ImageDraw.Draw(fg)
    # cage wires and frame
    for x in (-6.2, -2.2, 2.2, 6.2):
        bow = 0.6 if abs(x) > 3 else 0.15
        pts = [(LX + x * u * (1 + bow * math.sin(t / 10 * math.pi) * 0.12), LY - 7 * u + t * 1.45 * u) for t in range(11)]
        d.line(pts, fill=C(0, 0, 0, 0) if mono else iron, width=int(0.55 * u))
    # base
    d.rectangle([LX - 7.2 * u, LY + 6.8 * u, LX + 7.2 * u, LY + 9.2 * u], fill=iron)
    d.polygon([(LX - 6 * u, LY + 9.2 * u), (LX + 6 * u, LY + 9.2 * u), (LX + 6.8 * u, LY + 10.6 * u), (LX - 6.8 * u, LY + 10.6 * u)], fill=iron)
    if not mono:
        # warm highlights on the iron facing the flame
        d.line([(LX - 6.4 * u, LY - 7.4 * u), (LX + 6.4 * u, LY - 7.4 * u)], fill=iron_hi, width=int(0.5 * u))
        d.line([(LX - 6.8 * u, LY + 7.0 * u), (LX + 6.8 * u, LY + 7.0 * u)], fill=iron_hi, width=int(0.5 * u))
        # shadow cast forward on the road
        sh = layer(); sd = ImageDraw.Draw(sh)
        sd.ellipse([LX - 9 * u, LY + 9.6 * u, LX + 9 * u, LY + 12.4 * u], fill=C(0, 0, 0, 0.55))
        fg = Image.alpha_composite(sh.filter(ImageFilter.GaussianBlur(u)), fg)
        # glass sheen
        s2 = layer(); s2d = ImageDraw.Draw(s2)
        s2d.ellipse([LX - 4.6 * u, LY - 5.4 * u, LX - 2.4 * u, LY + 1.2 * u], fill=C(1, 1, 0.95, 0.35))
        fg = over(fg, s2.filter(ImageFilter.GaussianBlur(u * 0.4)))
        # moths
        md = ImageDraw.Draw(fg)
        for (mx, my) in [(LX + 11 * u, LY - 9 * u), (LX - 12 * u, LY - 3 * u), (LX + 9 * u, LY + 2 * u)]:
            md.ellipse([mx - 0.5 * u, my - 0.35 * u, mx + 0.5 * u, my + 0.35 * u], fill=C(1, 0.9, 0.7, 0.85))
    return fg

def down(im, n):
    return im.resize((n, n), Image.LANCZOS)

def rounded_mask(n, r):
    m = Image.new("L", (n * 4, n * 4), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, n * 4 - 1, n * 4 - 1], radius=r * 4, fill=255)
    return m.resize((n, n), Image.LANCZOS)

def main():
    bg = background()
    fg = lantern()
    mono = lantern(glow=False, mono=True)
    bg432 = down(bg, N).convert("RGB")
    fg432 = down(fg, N)
    mono432 = down(mono, N)
    bg432.save(os.path.join(OUT, "adaptive_bg_432.png"))
    fg432.save(os.path.join(OUT, "adaptive_fg_432.png"))
    mono432.save(os.path.join(OUT, "adaptive_mono_432.png"))
    comp = Image.alpha_composite(bg.convert("RGBA"), fg)
    # legacy main icon: the full scene, a touch tighter on the lantern (the adaptive layers sit in 108 dp with 18 dp bleed)
    crop = S * 0.1
    main = comp.crop((int(crop), int(crop), int(S - crop), int(S - crop)))
    i192 = main.resize((192, 192), Image.LANCZOS)
    i192.putalpha(rounded_mask(192, 34))
    i192.save(os.path.join(OUT, "icon_192.png"))
    main.resize((512, 512), Image.LANCZOS).convert("RGB").save(os.path.join(OUT, "icon_512.png"))
    # previews: what a launcher shows through a circle and a squircle (72/108 of the layer)
    prev = Image.new("RGBA", (3 * 220 + 40, 260), (30, 30, 34, 255))
    full = Image.alpha_composite(bg432.convert("RGBA"), fg432)
    inner = full.crop((int(N * 18 / 108), int(N * 18 / 108), int(N * 90 / 108), int(N * 90 / 108))).resize((200, 200), Image.LANCZOS)
    circ = Image.new("L", (800, 800), 0); ImageDraw.Draw(circ).ellipse([0, 0, 799, 799], fill=255); circ = circ.resize((200, 200), Image.LANCZOS)
    sq = rounded_mask(200, 60)
    for i, (m, img) in enumerate([(circ, inner), (sq, inner), (None, i192.resize((200, 200), Image.LANCZOS))]):
        tile = img.copy()
        if m is not None: tile.putalpha(m)
        prev.alpha_composite(tile, (20 + i * 220, 30))
    prev.save("/tmp/polish/icon_preview.png")

if __name__ == "__main__":
    main()
