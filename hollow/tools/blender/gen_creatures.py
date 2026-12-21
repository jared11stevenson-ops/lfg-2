# ASHWICK character generator. Run:
#   blender -b -P tools/blender/gen_creatures.py -- [ids|classes|creatures|bosses|npcs|weapons|eq|all]
# Writes art/models/<id>.glb with one mesh node per rig pivot (modelled in that pivot's local space),
# art/models/wp_<vis>.glb, art/models/oh_<vis>.glb (weapons / off-hands) and art/models/eq_<slot>_<fam>.glb.
import sys, os, json, math, random, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mklib import *

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, 'art', 'models')
os.makedirs(OUT, exist_ok=True)
def jl(n): return json.load(open(os.path.join(ROOT, 'data', n + '.json')))
CRE = jl('creatures'); BOS = jl('bosses'); CLS = jl('classes'); SUR = jl('survivors')

BONE = hexc('#d8ceb4'); IVORY = hexc('#e8e2d0'); IRON = hexc('#6a6e74'); STEEL = hexc('#a8adb4')
WOOD = hexc('#5a3e24'); DWOOD = hexc('#3a2616'); LEATHER = hexc('#4a3020'); BRASS = hexc('#a8843a'); BLACK = (0.03, 0.025, 0.03)
ROPE = hexc('#a08a5a'); LINEN = hexc('#cfc6ae')
HY = 1.85              # head centre (was 1.875: shorter neck)
DY = HY - 1.875
def dyp(prof): return [(r, y + DY) for r, y in prof]

def zone_base(default=Z_SKIN):
    """Per-model zone registry: shared palette constants -> material zone (shader detail)."""
    zreset(default)
    for c in (BONE, IVORY, dark(IVORY, .2), dark(IVORY, .3)): zreg(c, Z_BONE)
    for c in (IRON, STEEL, BRASS, light(BRASS, .2)): zreg(c, Z_METAL)
    for c in (WOOD, DWOOD): zreg(c, Z_WOOD)
    for c in (LEATHER, dark(LEATHER, .1), dark(LEATHER, .2), ROPE): zreg(c, Z_LEATHER)
    zreg(LINEN, Z_CLOTH); zreg(BLACK, Z_SMOOTH)

class Model:
    def __init__(self, piv, zdefault=Z_SKIN):
        self.piv = {k: V(v) for k, v in piv.items()}; self.parts = {}
        zone_base(zdefault)
    def add(self, part, shell):
        if shell is not None and shell.tris:
            self.parts.setdefault(part, []).append(shell)
        return shell

def tame_whites(shells, lim=.5, keep=.3):
    """v1.0.2: white and near-white fabric settles to muted linen (aprons, coats, flour, the drowned dress glared under
    the lantern key). Only cloth-zone vertices; skin, bone, metal, glow and tint-base equipment are untouched."""
    for s in shells:
        if s.mat == 'glow': continue
        for i, c in enumerate(s.col):
            if i < len(s.zone) and s.zone[i] == Z_CLOTH:
                L = (c[0] + c[1] + c[2]) / 3.0
                if L > lim:
                    k = (lim + (L - lim) * keep) / L
                    s.col[i] = (c[0] * k, c[1] * k * .995, c[2] * k * .985)

def export(m, name, height=2.0, ao_dist=0.2, **bk):
    shells = [s for ss in m.parts.values() for s in ss]
    if not name.startswith(('eq_', 'wp_', 'oh_')): tame_whites(shells)
    bake(shells, ao_dist=ao_dist, height=height, **bk)
    nodes = [(p, ss, m.piv.get(p, V(0, 0, 0))) for p, ss in m.parts.items()]
    n = write_glb(os.path.join(OUT, name + '.glb'), nodes)
    print("  wrote %s.glb  %d tris  parts=%s" % (name, n, ' '.join('%s:%d' % (k, sum(len(x.tris) for x in v)) for k, v in m.parts.items())))
    cleanup()
    return n

def eyes(m, part, l, r, rad, col, glow=True, pupil=False):
    for c in (l, r):
        v, f = uvsphere(rad, c, seg=10, rings=6)
        m.add(part, hard(v, f, col, mat='glow' if glow else 'body', smooth_angle=None, gloss=0.9))

def cone_shell(base, tip, r, col, seg=8, mat='body', gloss=0.3):
    base = V(base); tip = V(tip); d = tip - base; L = d.length
    v, f = lathe([(r, 0.0), (r * 0.55, L * 0.55), (0.0, L)], seg)
    q = Vector((0, 1, 0)).rotation_difference(d.normalized()).to_matrix()
    v, f = xform((v, f), m=q, t=base)
    return hard(v, f, col, mat=mat, smooth_angle=None, gloss=gloss)

def curve_pts(pts, n=3):
    """Catmull-ish resample for skin skeletons."""
    pts = [V(p) for p in pts]; out = []
    for i in range(len(pts) - 1):
        p0 = pts[max(0, i - 1)]; p1 = pts[i]; p2 = pts[i + 1]; p3 = pts[min(len(pts) - 1, i + 2)]
        for k in range(n):
            t = k / n; t2 = t * t; t3 = t2 * t
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    out.append(pts[-1]); return out

def tube(pts, r0, r1, col, n=3, mat='body', disp=None, gloss=0.2, subsurf=1, painter=None, tris=240, zone=None):
    P = curve_pts(pts, n)
    radii = [r0 + (r1 - r0) * (i / max(1, len(P) - 1)) for i in range(len(P))]
    edges = [(i, i + 1) for i in range(len(P) - 1)]
    return skin(P, edges, radii, col, mat=mat, subsurf=subsurf, disp=disp, painter=painter, gloss=gloss, tris=tris, zone=zone)

def sheet(w, h, nx, ny, fn):
    """Grid surface: fn(u,v) -> godot point. u,v in 0..1."""
    verts = []; faces = []
    for j in range(ny + 1):
        for i in range(nx + 1):
            verts.append(tuple(fn(i / nx, j / ny)))
    for j in range(ny):
        for i in range(nx):
            a = j * (nx + 1) + i
            faces.append((a, a + 1, a + nx + 2, a + nx + 1))
    return verts, faces

# ================================================================== hair, beards, beast heads
def hair_paint(top):
    def f(p, n, c):
        k = noise.noise(Vector((p.x * 30, p.y * 4, p.z * 30)))
        c = tuple(clamp(x * (1.0 + 0.18 * k)) for x in c)
        if n.y > .35: c = light(c, .12 * smooth(.35, .9, n.y))                # painted top sheen on each lock
        return dark(c, .3 * (1.0 - smooth(top - .2, top + .12, p.y)))   # roots/underside darker
    return f

def strand(m, part, pts, r0, col, flat=0.55, n=2, tris=80, gloss=.15, taper=.85, painter=None, zone=Z_HAIR):
    P = curve_pts(pts, n)
    radii = []
    for i in range(len(P)):
        t = i / max(1, len(P) - 1); r = r0 * (1.0 - taper * t)
        radii.append((r, r * flat))
    edges = [(i, i + 1) for i in range(len(P) - 1)]
    return m.add(part, skin(P, edges, radii, col, subsurf=1, tris=tris, gloss=gloss, painter=painter, zone=zone))

def hair_clumps(m, part, hy, hc, style='short', n=14, seed=1):
    """v0.95 Ashen: a few big chunky locks (3-7) over the hair cap, not strands. Each lock leaves the scalp,
    follows the skull, then falls; big flat ribbons that read as painted hair clumps."""
    if n <= 0: return
    rnd = random.Random(seed * 31 + 7)
    ctr = V(0, hy + .035, .03)
    n = max(3, min(7, int(round(n / 2.4))))
    for i in range(n):
        t = (i + .5) / n
        if style == 'short':
            a = -2.6 + 5.2 * t + rnd.uniform(-.25, .25); el = rnd.uniform(.55, 1.1)
        else:
            a = -2.3 + 4.6 * t + rnd.uniform(-.2, .2); el = rnd.uniform(.35, 1.0)
        front = abs(a) > 2.2
        if front: el = max(el, .95)
        elif abs(a) > 1.7: el = max(el, .65 if style != 'short' else .8)   # temple locks start high: never across the cheek
        dv = V(math.sin(a) * math.cos(el), math.sin(el), math.cos(a) * math.cos(el))
        start = ctr + V(dv.x * .125, dv.y * .115, dv.z * .136)
        hz = V(dv.x, 0, dv.z)
        out = hz.normalized() if hz.length > 1e-3 else V(0, 0, 1)
        if style == 'short':
            L = rnd.uniform(.07, .1) * (0.75 if front else 1.0)
        elif style == 'wild':
            L = rnd.uniform(.24, .38)
        else:
            L = rnd.uniform(.2, .34) * (0.6 if abs(a) > 1.6 else 1.0)
        p1 = start + out * .03 + V(0, .005 if el > .8 else -.01, 0)
        p2 = p1 + out * .02 + V(0, -L * .45, 0)
        p3 = p2 + out * rnd.uniform(.0, .03) + V(rnd.uniform(-.015, .015), -L * .55, rnd.uniform(-.01, .02))
        if style == 'short':   # short locks lie on the skull: tangent sweep back/down, tips barely lift
            tang = (V(0, -1, 0) if el < .8 else V(0, -.3, 1)).normalized()
            p1 = start + out * .012 + tang * .035; p2 = p1 + out * .008 + tang * .035; p3 = p2 + out * .014 + tang * .025
        col = dark(hc, rnd.uniform(-.1, .15))
        strand(m, part, [start, p1, p2, p3], rnd.uniform(.048, .06), col, flat=.45, taper=.7, tris=70 if style == 'short' else 90, painter=hair_paint(hy))

def beard_clumps(m, part, hy, bc, L, seed=1):
    """v1.0.2: a fan of broad, blunt beard locks that hug the jaw (no icicle drips), and a moustache that frames the
    mouth with two drooping ends, so the mouth still reads above the beard."""
    rnd = random.Random(seed * 13 + 1)
    k = 6 if L > .06 else 4
    for i in range(k):
        t = (i / (k - 1) - .5) * 2.0
        x = t * .062; z = -.098 + abs(t) * .05
        start = V(x, hy - .078 - (1 - abs(t)) * .02, z)
        ln = L * (1.0 - .45 * abs(t)) * .8 + .03
        mid = start + V(x * .08, -ln * .55, -.018)
        end = mid + V(rnd.uniform(-.006, .006) - x * .18, -ln * .45, .016)
        strand(m, part, [start, mid, end], rnd.uniform(.04, .047), dark(bc, rnd.uniform(-.06, .14)), flat=.55, taper=.55, n=2, tris=50, painter=hair_paint(hy - .08))
    for s in (-1, 1):   # moustache: from under the nose out past the mouth corners
        p0 = V(s * .006, hy - .066, -.147); p1 = V(s * .03, hy - .072, -.143); p2 = V(s * .046, hy - .094, -.134)
        strand(m, part, [p0, p1, p2], .0125, dark(bc, .08), flat=.6, taper=.45, n=2, tris=40, painter=hair_paint(hy - .06))

def flat_cone(base, tip, r, col, flat=.45, seg=8, roll=0.0, gloss=.2, painter=None):
    base = V(base); tip = V(tip); d_ = tip - base; L = d_.length
    v, f = lathe([(r, 0.0), (r * .8, L * .35), (r * .45, L * .7), (0.0, L)], seg)
    v = [(x, y, z * flat) for x, y, z in v]
    q = Vector((0, 1, 0)).rotation_difference(d_.normalized()).to_matrix() @ rot(ry=roll)
    v, f = xform((v, f), m=q, t=base)
    return hard(v, f, col, smooth_angle=None, gloss=gloss, painter=painter)

def wolf_head(m, d, st, hy, sk, furp):
    """Lupine head: long tapered muzzle, tall ears, heavy brow, ruff/mane down the nape."""
    dk = dark(sk, .22); mane = dark(sk, .3); gum = hexc('#4a1014')
    H = [ell((0, hy + .02, .03), (.112, .105, .12), sk),                     # cranium
         ell((0, hy - .015, -.06), (.098, .085, .085), sk),                   # cheeks
         seg((0, hy - .01, -.09), (0, hy - .045, -.33), .066, sk, r2=.036),  # upper muzzle
         ell((0, hy + .035, -.09), (.085, .026, .045), sk),                   # brow ridge
         seg((0, hy - .085, -.08), (0, hy - .1, -.29), .046, dk, r2=.026),   # lower jaw
         ball((0, hy - .042, -.345), .028, BLACK),                            # nose
         ell((0, hy - .07, .06), (.15, .14, .13), mane), ell((0, hy - .14, -.01), (.14, .08, .12), mane),   # ruff
         ell((0, hy - .068, -.2), (.03, .012, .12), None, neg=True)]         # mouth slit
    for s in (-1, 1):
        H.append(ball((s * .046, hy + .012, -.115), .02, None, neg=True))   # eye pits
        H.append(ell((s * .085, hy - .045, -.05), (.035, .06, .055), mane))  # cheek tufts
    def wp(p, n, c):
        if abs(p.y - (hy - .068)) < .012 and p.z < -.12 and abs(p.x) < .045: return gum
        if p.z < -.2 and n.y < -.3: c = light(c, .15)
        return furp(p, n, c)
    m.add('head', organic(H, res=0.011, tris=st.get('head_tris', 1250), disp=[('CLOUDS', 0.025, 0.012)], painter=wp, gloss=.15))
    ec = hexc(d.get('eyes', '#ffd040'))
    for s in (-1, 1):
        m.add('head', hard(*uvsphere(.016, (s * .046, hy + .01, -.112), seg=10, rings=6, sc=(1.2, .8, 1)), col=ec, mat='glow', smooth_angle=None))
        # tall pointed ears, swept back
        m.add('head', flat_cone((s * .075, hy + .085, .02), (s * .12, hy + .29, .09), .052, dark(sk, .12), flat=.42, roll=s * .5,
                                painter=lambda p, n, c: dark(c, .45) if n.z < -.3 else c))
        # fangs and teeth along the jaw line
        m.add('head', cone_shell((s * .03, hy - .062, -.3), (s * .028, hy - .11, -.305), .01, IVORY, gloss=.6))
        m.add('head', cone_shell((s * .025, hy - .085, -.26), (s * .024, hy - .045, -.265), .008, IVORY, gloss=.6))
        for k in range(3):
            z = -.13 - k * .045
            m.add('head', cone_shell((s * .04, hy - .066, z), (s * .039, hy - .086, z), .006, dark(IVORY, .2), seg=5))
    # mane: coarse locks down the nape and between the shoulders
    rnd = random.Random(5)
    for i in range(10):
        a = rnd.uniform(-1.3, 1.3); y0 = hy + rnd.uniform(-.1, .07)
        st_ = V(math.sin(a) * .1, y0, .06 + math.cos(a) * .07)
        out = V(math.sin(a), 0, math.cos(a))
        L = rnd.uniform(.14, .26)
        strand(m, 'head', [st_, st_ + out * .06 + V(0, -.02, .02), st_ + out * .1 + V(0, -L * .6, .05), st_ + out * .11 + V(0, -L, .03)],
               rnd.uniform(.04, .055), dark(mane, rnd.uniform(-.1, .2)), flat=.5, tris=56)

# ================================================================== hands (round 4): palm + four curled fingers + thumb
HAND_S = 1.3   # v0.95 Ashen: big readable hands (gloves use the same scale so they still fit)
def hand_shells(m, pn, side, ap, col, grip=False, inflate=0.0, mat='body', gloss=.15):
    """Low-poly hand hanging from the wrist: palm faces the thigh (-side x), fingers point down and curl inward.
    grip=True closes the fingers further (weapon hand). Scaled HAND_S about the wrist. ~420 tris per hand."""
    wr = ap + V(side * .02, -.6, -.01)
    S = lambda q: wr + (V(q) - wr) * HAND_S
    hp = ap + V(side * .02, -.672, -.012)       # palm centre (unscaled; S() places it)
    k_ = inflate
    hs = HAND_S
    pal = [ell(S(hp), ((.019 + k_) * hs, (.042 + k_) * hs, (.044 + k_) * hs), col), ell(S(hp + V(side * .004, .03, .0)), ((.02 + k_) * hs, (.02 + k_) * hs, (.04 + k_) * hs), col),
           ell(S(hp + V(-side * .006, -.006, -.03)), ((.016 + k_) * hs, (.03 + k_) * hs, (.016 + k_) * hs), col)]          # thenar pad under the thumb
    m.add(pn, organic(pal, res=.0075, tris=110, smooth_iter=2, mat=mat, gloss=gloss))
    cur = 1.0 if grip else .55
    for i in range(4):
        z = -.033 + i * .021
        L = (.036, .04, .037, .03)[i]; r = (.0098, .0102, .0096, .0084)[i] * 1.1
        k0 = hp + V(side * .006, -.04, z)
        k1 = k0 + V(-side * .006 * cur, -L, z * .08)
        k2 = k1 + V(-side * .022 * cur, -L * (.62 - .25 * cur), 0)
        k3 = k2 + V(-side * .02 * cur, -L * .25 + .012 * cur, 0)
        m.add(pn, tube([S(k0), S(k1), S(k2), S(k3)], (r + k_) * hs, (r * .8 + k_) * hs, col, n=1, subsurf=1, tris=38, gloss=gloss, mat=mat))
    t0 = hp + V(-side * .012, .012, -.036)
    t1 = t0 + V(-side * .012, -.03, -.018)
    t2 = t1 + V(-side * (.012 + .01 * cur), -.026, .006 * cur)
    m.add(pn, tube([S(t0), S(t1), S(t2)], (.0125 + k_) * hs, (.01 + k_) * hs, col, n=1, subsurf=1, tris=36, gloss=gloss, mat=mat))

# ================================================================== HUMANOID
def hum_piv(w):
    return dict(hips=(0, .95, 0), torso=(0, .95, 0), legL=(-.13, .95, 0), legR=(.13, .95, 0), head=(0, 1.73, 0), head_gear=(0, 1.73, 0),
                armL=(-(w / 2 + .04), 1.53, 0), armR=(w / 2 + .04, 1.53, 0), wingL=(-.1, 1.45, .15), wingR=(.1, 1.45, .15),
                hand_l=(-(w / 2 + .04), .88, 0), hand_r=(w / 2 + .04, .88, 0))

def humanoid(d, st=None, name='x'):
    st = st or {}
    fat = d.get('fat', 1.0); thin = d.get('thin', False)
    w = 0.5 * fat * (0.7 if thin else 1.0)
    th = 0.74 if thin else 1.0
    m = Model(hum_piv(w))
    skin_c = hexc(d.get('skin', '#c8a080')); cloth = hexc(d.get('cloth', '#555555'))
    shade = d.get('shade', False); stone = d.get('stone', False)
    if st.get('skin'): skin_c = st['skin']                     # v1.0.2: per-style flesh override (thrall, wendigo)
    if st.get('cloth'): cloth = st['cloth']
    if shade: skin_c = (0.035, 0.035, 0.05); cloth = (0.03, 0.03, 0.045)
    human = name not in CRE and name not in BOS
    if human and not stone and not shade and not d.get('fur'):   # v1.0.2: muted, slightly cool skin (never orange)
        _g = sum(skin_c) / 3.0
        skin_c = mix(skin_c, (_g * .96, _g * .97, _g * 1.04), .22)
    if (name in CRE or name in BOS) and not stone and not shade:   # v0.95 Ashen: creature flesh is ashen and a step darker, so eyes stay the brightest point
        skin_c = mix(dark(skin_c, .2 + .25 * max(0.0, sum(skin_c) / 3 - .45)), (0.4, 0.42, 0.4), .22)   # pale flesh darkens most
    legs = st.get('legs', dark(cloth, 0.25)); boots = st.get('boots', dark(LEATHER, 0.1))
    sleeve = st.get('sleeve', cloth); fore = st.get('fore', sleeve)
    hands = st.get('hands', skin_c); belt = st.get('belt', dark(LEATHER, 0.2))
    if shade: legs = boots = sleeve = fore = hands = belt = cloth
    if stone: legs = boots = sleeve = fore = hands = belt = cloth
    sx = 1.0 + (fat - 1.0) * 0.5
    furred = d.get('fur', False)
    # material zones for the procedural detail shader (later registrations win on shared colours)
    for c_ in (cloth, legs, sleeve, fore, st.get('collar'), st.get('cuff'), st.get('hood'), st.get('cape'), (st.get('skirt') or {}).get('col')):
        if c_ is not None and not callable(c_): zreg(c_, Z_CLOTH)
    for c_ in (boots, belt, st.get('feet')): zreg(c_, Z_LEATHER)
    if hands is not skin_c: zreg(hands, Z_LEATHER)
    if st.get('hair') or d.get('hair'):
        hh = d.get('hair') or st.get('hair'); zreg(hexc(hh) if isinstance(hh, str) else hh, Z_HAIR)
    if st.get('beard'): zreg(st['beard'], Z_HAIR)
    for c_ in (st.get('hat_col'),): zreg(c_, Z_LEATHER)
    if st.get('helm_col'): zreg(st['helm_col'], Z_METAL)
    zreg(skin_c, Z_BONE if stone else (Z_HAIR if (furred or d.get('snout')) else Z_SKIN))
    ZDEF[0] = Z_BONE if stone else Z_CLOTH   # unregistered outfit colours are fabric; skin is registered explicitly
    if furred: zreg(dark(skin_c, .12), Z_HAIR); zreg(dark(skin_c, .2), Z_HAIR)
    def furp(p, n, c):
        if not furred: return c
        k = noise.noise(Vector((p.x * 55, p.y * 11, p.z * 55)))
        c = tuple(clamp(x * (1.0 + 0.5 * k)) for x in c)
        if n.z < -.45 and 0.9 < p.y < 1.45: c = light(c, .1)          # paler chest/belly fur
        if n.z > .4 and p.y > 1.3: c = dark(c, .18)                    # darker saddle down the back
        return c
    FURD = [('CLOUDS', 0.035, 0.028)]
    def gauntp(p, n, c):
        return c
    # ---------------- torso
    tp = st.get('torso_paint')
    def torso_paint(p, n, c):
        if st.get('belt_on', True) and not shade and abs(p.y - 1.05) < 0.028 and c is not skin_c: c = belt
        if st.get('ribs') and n.z < -0.2 and 1.2 < p.y < 1.45:
            b = math.sin((p.y - 1.2) * 75.0)
            if b > 0.35: c = dark(c, 0.35)
        if tp: c = tp(p, n, c)
        return furp(p, n, c)
    T = []
    T.append(ell((0, 1.0, 0), (w * .42, .11, .14 * sx), legs))
    T.append(ell((0, 1.15, -.012 * fat), (w * .39 * max(1, fat * .8), .125 + .04 * (fat - 1), .122 * fat), cloth))   # v0.95: tapered waist
    T.append(ell((0, 1.38, -.005), (w * .55 * (0.9 if thin else 1), .165, .135 * min(fat, 1.3) * (0.85 if thin else 1)), cloth))
    T.append(ell((0, 1.27, .025), (w * .46, .18, .118 * sx), cloth))
    for s_ in (-1, 1):
        T.append(ell((s_ * (w / 2 - .018), 1.478, 0), (.084 * th ** .5, .066 * th ** .5, .076 * th ** .5), sleeve))   # v0.95: broad, squared shoulders
    T.append(ell((0, 1.545, .02), (w * .44, .065, .1), cloth))
    neck_top = HY - .07
    T.append(seg((0, 1.55, .01), (0, neck_top, -.012), .09 * (0.85 if thin else 1.0), st.get('neck', skin_c), r2=.078 * (0.85 if thin else 1.0), prio=-.012))
    for s_ in (-1, 1):   # trapezius slope: neck flows into the shoulders
        T.append(seg((s_ * .045, 1.6, .03), (s_ * (w / 2 - .05), 1.5, .012), .068 * th ** .5, cloth))
    if st.get('collar'): T.append(ell((0, 1.6, .01), (.12, .06, .11), st['collar'], blend=0.006))
    if d.get('fur'):
        T.append(ell((0, 1.5, .04), (w * .6, .14, .2), dark(skin_c, .12), blend=0.03))
        T.append(ell((0, 1.36, .1), (w * .5, .18, .12), dark(skin_c, .12)))
    for e in st.get('torso_extra', []): T.append(e)
    tdisp = st.get('torso_disp', [('CLOUDS', 0.08, 0.004)] if not furred else FURD)   # v0.95: smooth painted forms, no lumps
    if stone: tdisp = [('VORONOI', 0.08, 0.02)]
    tsh = m.add('torso', organic(T, res=0.02, stretch=(0.6, 2.0, 0.6) if furred else None, tris=st.get('torso_tris', 1100), disp=tdisp, painter=torso_paint, gloss=st.get('gloss', 0.1)))
    if tsh is not None and not furred and not stone: tsh.cav_mul = .45; tsh.ao_mul = .8   # v0.95: garments read as cloth, not sculpted muscle
    # skirt / coat tails (torso shell, flares over the thighs)
    if st.get('skirt'):
        sk = st['skirt']; y1 = sk.get('bottom', 0.7); r0 = w * .44; r1 = sk.get('flare', w * .64)
        prof = [(r1, y1), (r0 * 1.06 + (r1 - r0) * .5, (y1 + 1.06) / 2), (r0 * 1.02, 1.07), (r0 * 0.95, 1.12)]
        prof = [(r1, y1), (r0 + (r1 - r0) * .66, y1 + (1.08 - y1) * .33), (r0 + (r1 - r0) * .3, y1 + (1.08 - y1) * .66), (r0 * 1.02, 1.08), (r0 * 0.9, 1.13)]
        colk = sk.get('col', cloth)
        hem_c = st.get('hem_col')
        if hem_c is not None:   # v1.0.2: rows at the hem so a trim band reads (layered garment)
            dr = r1 - prof[1][0]; dy_ = prof[1][1] - y1
            prof = [(r1, y1), (r1 - dr * .1, y1 + dy_ * .1), (r1 - dr * .18, y1 + dy_ * .18), (r1 - dr * .3, y1 + dy_ * .3)] + prof[1:]
            zreg(hem_c, Z_CLOTH)
        def skp(p, n, c, y1=y1, hem_c=hem_c):
            if hem_c is not None and y1 + .018 < p.y < y1 + .052: return hem_c
            return dark(c, 0.3) if p.y < y1 + 0.03 else (dark(c, .12) if noise.noise(p * 9) > .3 else c)
        m.piv['skirtF'] = V(0, 1.1, 0); m.piv['skirtB'] = V(0, 1.1, 0)   # torso-local (0, .15, 0) in Models.attach_authored
        for part_, a0, a1, rk in (('skirtF', math.pi - .3, math.tau + .3, 1.0), ('skirtB', -.24, math.pi + .24, 1.018)):
            v, f = arc_lathe(prof, 16, a0, a1)
            v2 = []
            for x, y, z in v:
                a = math.atan2(z, x); t = clamp((1.08 - y) / max(.01, 1.08 - y1))
                k = (1.0 + 0.09 * t * math.sin(a * 9 + 1.3) + 0.04 * t * math.sin(a * 17)) * rk
                v2.append((x * k, y, z * k * (0.15 * sx / (w * .42)) * 1.1))
            m.add(part_, hard(v2, f, colk, solid=0.012, disp=[('CLOUDS', 0.05, 0.012)], stretch=(0.35, 3.0, 0.35), smooth_angle=None, gloss=0.05,
                              painter=skp))
    if d.get('cape') or st.get('cape'):
        cc = hexc(d['cape']) if d.get('cape') else st['cape']
        hem = st.get('cape_hem', 0.35)
        def capefn(u, v):
            x = (u - 0.5) * (w * 1.15 + v * 0.35)
            y = 1.52 - v * (1.52 - hem)
            z = 0.13 * sx + 0.05 + v * 0.16 + 0.03 * math.cos((u - 0.5) * 3.0) - 0.06 * (1 - v) * abs(u - 0.5) * 2
            y += 0.04 * math.sin(u * 19.0) * v * v
            z += (0.022 * math.sin(u * 15.0 + 0.6) + 0.01 * math.sin(u * 31.0)) * (0.25 + v)   # v1.0.2: vertical folds that deepen toward the hem
            return (x, y, z)
        v, f = sheet(1, 1, 16, 11, capefn)
        m.piv['cape'] = V(0, 1.52, 0.18)   # torso-local (0, .57, .18) in Models.attach_authored
        fur_ = st.get('cape_fur')
        m.add('cape', hard(v, f, cc, solid=0.014, disp=[('CLOUDS', 0.12, 0.03)] + ([('CLOUDS', 0.02, 0.025)] if fur_ else []), stretch=(0.3, 2.5, 0.3) if not fur_ else (0.25, 3.0, 0.25), smooth_angle=None, gloss=0.08,
                          painter=(lambda p, n, c: tuple(clamp(x * (1.0 + 0.5 * noise.noise(Vector((p.x * 80, p.y * 6, p.z * 80))))) for x in c)) if fur_ else None))
        # collar
        if st.get('cape_fur'):
            m.add('torso', organic([ell((0, 1.54, .03), (w * .66, .1, .2), cc), ell((0, 1.46, .1), (w * .62, .12, .12), cc), ell((0, 1.47, -.08), (w * .5, .09, .09), cc)],
                                   res=0.02, tris=520, disp=[('CLOUDS', .018, .04), ('VORONOI', .04, .02)], stretch=(.3, 2.5, .3), painter=hair_paint(1.66)))
        else:
            m.add('torso', organic([ell((0, 1.58, .03), (w * .5, .07, .16), cc), ell((0, 1.62, .08), (w * .45, .09, .06), cc)], res=0.02, tris=300))
    if d.get('stone'):
        for i in range(3):
            pass
    # ---------------- head
    hy = HY
    faceless = d.get('faceless', False)
    wolf = bool(d.get('snout'))
    hdisp = [('CLOUDS', 0.05, 0.0018)] if not stone else [('VORONOI', 0.06, 0.012)]
    if wolf:
        wolf_head(m, d, st, hy, skin_c, furp)
    else:
        # v0.95 Ashen face: simple stylised planes, no realistic nose/lips. Strong brow shelf, deep sockets in shadow,
        # a wedge nose, a painted mouth line, small dark bead eyes with one bright glint.
        H = [ell((0, hy + .028, .022), (.122, .128, .138), skin_c),       # cranium
             ell((0, hy - .01, -.03), (.1, .112, .1), skin_c)]            # face mass
        if not faceless:
            H += [ell((0, hy - .078, -.052), (.088, .048, .078), skin_c),   # jaw: broad, squarish
                  ell((0, hy - .104, -.092), (.036, .024, .026), skin_c, blend=.02),   # chin block
                  ell((0, hy + .03, -.094), (.08, .03, .034), skin_c)]                  # brow shelf (broad soft plane)
            for s in (-1, 1):
                H += [ell((s * .064, hy - .022, -.084), (.034, .024, .028), skin_c, blend=.02),   # cheek plane
                      ell((s * .074, hy - .062, -.04), (.022, .028, .038), skin_c),               # jaw angle
                      ell((s * .116, hy - .006, .014), (.018, .034, .025), skin_c),               # ear
                      ball((s * .04, hy + .006, -.125), .0175, None, neg=True, stiff=1.2)]          # deep-set eye socket (soft rim: no cheek crease)
            H += [seg((0, hy + .022, -.116), (0, hy - .034, -.147), .01, skin_c, r2=.02),        # wedge nose
                  ell((0, hy - .058, -.082), (.07, .044, .034), skin_c, blend=.02)]               # muzzle: flat front
        else:
            H.append(ell((0, hy - .01, -.07), (.1, .12, .08), light(skin_c, .1)))
        if st.get('gape'):
            H.append(ell((0, hy - .075, -.12), (.035, .028, .04), None, neg=True))
        for e in st.get('head_extra', []): H.append(e)
        EL = V(-.04, hy + .002, -.11); ER = V(.04, hy + .002, -.11)
        _hc = d.get('hair') or st.get('hair') or st.get('beard')
        brow_c = dark(hexc(_hc) if isinstance(_hc, str) else _hc, .25) if _hc else dark(skin_c, .55)
        sock_c = dark(mix(skin_c, (0.24, 0.22, 0.26), .4), .42)      # cool deep shadow in the sockets
        grime = st.get('grime', 0.55)
        def headp(p, n, c):
            if st.get('gape') and (p - V(0, hy - .075, -.12)).length < .05 and n.z > -.6: return (0.12, 0.02, 0.02)
            if not faceless:
                de = min((p - EL).length, (p - ER).length)
                if de < .03: c = mix(c, sock_c, .8 * smooth(.03, .013, de))
                # painted mouth: one dark line with a slight downturn at the corners, a soft lower-lip shade under it
                my = hy - .079 + (abs(p.x) / .026) ** 2 * .004
                if abs(p.x) < .026 and p.z < -.1 and n.z < -.4:
                    if abs(p.y - my) < .0055: c = mix(c, (0.07, 0.035, 0.035), .9 * smooth(.0055, .0015, abs(p.y - my)) + .08)
                    elif -.015 < p.y - my < -.0055: c = light(mix(c, (0.52, 0.36, 0.36), .18), .06)   # lower lip catches the light
                    elif .0055 < p.y - my < .011: c = dark(c, .1)                                     # upper lip in shade
                if st.get('stubble') and p.y < hy - .05 and p.z < .02 and n.y < .5 and (p.y < hy - .092 or abs(p.x) > .05):
                    c = mix(c, (0.2, 0.17, 0.15), .3)
                if abs(p.x) < .035 and p.y > hy + .045 and p.z < -.05 and n.y > -.2: c = light(c, .08)    # forehead catch
                # painted planes: shadow under the brow shelf, under nose and jaw; warm cheeks
                if n.y < -.35 and p.z < -.02: c = dark(mix(c, (0.3, 0.28, 0.32), .25), .22 * smooth(-.35, -.8, n.y))
                ck = min((p - V(-.062, hy - .03, -.1)).length, (p - V(.062, hy - .03, -.1)).length)
                if ck < .03: c = mix(c, mul(mix(c, (0.62, 0.3, 0.26), .5), 1.0), .16 * smooth(.03, .0, ck))
                if p.z < -.14 and abs(p.x) < .012 and p.y > hy - .04: c = light(c, .06)                  # nose ridge catch
                # eyebrows: a thick painted wedge along the brow shelf, hair-coloured
                bx = abs(p.x) - .04
                by = p.y - (hy + .036 + bx * 0.16)                      # level, slightly stern brows
                if abs(bx) < .034 and abs(by) < .012 * (1.0 - abs(bx) / .04) and p.z < -.098 and n.y > -.5:
                    c = mix(c, brow_c, .35 if not st.get('no_brows') else .75)
            ps = V(abs(p.x), p.y, p.z)          # mirrored: grime must not read as a lopsided face
            nz = noise.noise(ps * 18 + V(4, 1, 7))
            c = dark(c, max(0.0, nz) * .05 * grime)
            return furp(p, n, c)
        hsh = m.add('head', organic(H, res=st.get('head_res', 0.009), tris=min(st.get('head_tris', 1250), 1150), disp=(hdisp if stone else None), painter=headp, gloss=st.get('gloss', 0.18), smooth_iter=st.get('head_smooth', 4), sym=True))
        if hsh is not None and not stone:   # faces: soft bake (cavity/grime blotches read as lumps up close)
            hsh.cav_mul = .25; hsh.grime_mul = .2; hsh.ao_mul = .55
        if not faceless and not st.get('faceless_eyes'):
            ec = hexc(d.get('eyes', '#101010'))
            glow = 'eyes' in d and not st.get('dark_eyes', False)
            for s in (-1, 1):
                c0 = V(s * .04, hy + .002, -.11)
                if glow:
                    m.add('head', hard(*uvsphere(.0135, c0 + V(0, 0, -.0095), seg=8, rings=5, sc=(1.15, .85, .6)), col=ec, mat='glow', smooth_angle=None, gloss=.9))   # v1.0.2: sits proud of the softer socket
                else:
                    ic = st.get('eye_col', (0.05, 0.035, 0.03))
                    ic = dark(ic, .55)
                    # v1.0.2: a muted sclera sliver either side, a bigger dark iris, one glint, and an upper lid with a lash line
                    m.add('head', hard(*uvsphere(.0118, c0 + V(0, -.0012, .0002), seg=8, rings=4, sc=(1.6, .85, .58)), col=(0.6, 0.58, 0.55), smooth_angle=None, gloss=.6, zone=Z_SMOOTH))
                    m.add('head', hard(*uvsphere(.0136, c0 + V(0, -.0012, -.0024), seg=8, rings=5, sc=(1.0, 1.05, .6)), col=ic, smooth_angle=None, gloss=1.0, zone=Z_SMOOTH))
                    m.add('head', hard(*uvsphere(.0028, c0 + V(-s * .0034, .0042, -.0088), seg=6, rings=3), col=(0.9, 0.88, 0.82), smooth_angle=None, gloss=1.0, zone=Z_SMOOTH))
                    lv, lf = uvsphere(1.0, (0, 0, 0), seg=10, rings=4, sc=(.0205, .0048, .0122))
                    m.add('head', hard(*xform((lv, lf), m=rot(rz=-s * .11), t=c0 + V(s * .0008, .0102, -.0036)), col=(0.07, 0.05, 0.05), smooth_angle=None, gloss=.3, zone=Z_SMOOTH))
                    if s > 0 and not st.get('gape'):
                        m.add('head', tube([(-.025, hy - .0806, -.1355), (-.012, hy - .0788, -.1405), (0, hy - .0784, -.1418), (.012, hy - .0788, -.1405), (.025, hy - .0806, -.1355)],
                                           .003, .003, (0.1, 0.05, 0.05), n=2, subsurf=1, tris=60, gloss=.2, zone=Z_SKIN))
                        lv2, lf2 = uvsphere(1.0, (0, 0, 0), seg=8, rings=4, sc=(.0145, .0046, .0052))
                        m.add('head', hard(*xform((lv2, lf2), t=V(0, hy - .0878, -.1378)), col=mix(dark(skin_c, .08), (0.46, 0.32, 0.32), .14), smooth_angle=None, gloss=.25, zone=Z_SKIN))
                    if not st.get('no_brows'):
                        bc_ = brow_c if _hc else dark(skin_c, .6)
                        bv, bf = uvsphere(1.0, (0, 0, 0), seg=8, rings=4, sc=(.028, .0074, .011))
                        m.add('head', hard(*xform((bv, bf), m=rot(rz=s * st.get('brow_tilt', .07)), t=V(s * .043, hy + .037 - .004 * (st.get('brow_tilt', .07) - .07) / .13, -.1315)), col=bc_, smooth_angle=None, gloss=.1, zone=Z_SKIN))   # skin zone: fine ink line
    if st.get('gape'):
        for k in range(4):
            x = (k - 1.5) * .014
            m.add('head', cone_shell((x, hy - .052, -.135), (x, hy - .066, -.137), .006, dark(IVORY, .3), seg=5))
    if d.get('fangs') and not wolf:
        for s in (-1, 1):
            z = -.27 if d.get('snout') else -.11
            yb = hy - .085 if not d.get('snout') else hy - .1
            m.add('head', cone_shell((s * .025, yb, z), (s * .023, yb - .05, z - .005), .009, IVORY, gloss=0.6))
    hair = d.get('hair') or st.get('hair')
    if hair and not st.get('no_hair') and not wolf:
        hc = hexc(hair) if isinstance(hair, str) else hair
        longh = d.get('hair_long') or st.get('hair_long')
        HR = [ell((0, hy + .052, .03), (.138, .126, .152), hc), ell((0, hy - .01, .07), (.132, .112, .114), hc),
              ell((0, hy - .055, -.14), (.15, .135, .1), None, neg=True), ell((0, hy - .1, -.01), (.16, .07, .1), None, neg=True)]
        if longh:
            HR.append(ell((0, hy - .13, .09), (.115, .16, .06), hc))
        m.add('head', organic(HR, res=0.011, tris=500, disp=[('CLOUDS', 0.012, 0.008)], stretch=(0.25, 3.0, 0.25), gloss=0.12, painter=hair_paint(hy)))
        hair_clumps(m, 'head', hy, hc, st.get('hair_style', 'long' if longh else 'short'), n=st.get('hair_n', 18 if longh else 14), seed=len(name))
    if st.get('beard'):
        bc = st['beard']; L = st.get('beard_len', .08)
        BR = [ell((0, hy - .085 - L * .35, -.085), (.07, .04 + L * .35, .05), bc), ell((0, hy - .065, -.06), (.092, .055, .07), bc),
              ell((0, hy - .063, -.121), (.036, .0085, .014), bc)] + \
             [ell((sd * .036, hy - .074, -.112), (.008, .016, .011), bc, rot=(0, 0, sd * .5)) for sd in (-1, 1)] + \
             [ell((0, hy - .079, -.135), (.026, .01, .03), None, neg=True)]     # thin moustache with drooping ends
        m.add('head', organic(BR, res=0.01, tris=320, disp=[('CLOUDS', 0.01, 0.008)], stretch=(0.25, 3.0, 0.25), gloss=0.2, painter=hair_paint(hy - .1)))
        beard_clumps(m, 'head', hy, bc, L, seed=len(name) + 3)
    gp = st.get('gear_part', 'head')
    hoodc = st.get('hood')
    if hoodc:
        HD = [ell((0, hy + .025, .025), (.175, .185, .19), hoodc), ell((0, 1.66, .05), (.22, .12, .19), hoodc), ell((0, 1.76, .04), (.19, .12, .18), hoodc),
              ell((0, hy + .1, .14), (.07, .11, .09), hoodc), ell((0, 1.6, .1), (.22, .1, .13), hoodc),
              ell((0, hy - .03, -.18), (.095, .12, .12), None, neg=True)] + ([ell((0, hy - .17, -.17), (.11, .13, .1), None, neg=True)] if st.get('hood_open') else [])
        m.add(gp, organic(HD, res=0.014, tris=700, disp=[('CLOUDS', 0.05, 0.015)], gloss=0.05,
                              painter=lambda p, n, c: dark(c, .55) if (n.z > 0.2 and p.z < -0.02) else c))
    if st.get('helm') or d.get('helm'):
        hm = st.get('helm_col', hexc('#7a7e84'))
        v, f = lathe([(r * 1.07, y + .045) for r, y in dyp([(.0, 1.84), (.135, 1.84), (.142, 1.87), (.14, 1.93), (.125, 1.99), (.09, 2.03), (.045, 2.05), (0, 2.055)])], 18, cap=False)
        sh = hard(v, f, hm, mat='metal', solid=0.01, smooth_angle=None, gloss=0.7, disp=[('CLOUDS', 0.05, 0.003)])
        m.add(gp, sh)
        v, f = lathe([(r * 1.07, y + .045) for r, y in dyp([(.146, 1.835), (.15, 1.855), (.146, 1.875)])], 18)
        m.add(gp, hard(v, f, dark(hm, .2), mat='metal', smooth_angle=None, gloss=0.6))
        if not d.get('helm'):
            v, f = box(.026, .12, .02, (0, 1.875 + DY, -.158)); m.add(gp, hard(v, f, dark(hm, .1), mat='metal', bevel=0.004, gloss=0.6))
        else:
            for s in (-1, 1):
                m.add(gp, cone_shell((s * .1, 2.02 + DY, 0), (s * .2, 2.14 + DY, .03), .03, IVORY))
    if d.get('hat') or st.get('hat'):
        hc = st.get('hat_col', hexc('#1a1512'))
        tall = d.get('hat', False)
        if tall:
            prof = [(0, 1.955), (.27, 1.955), (.28, 1.966), (.27, 1.976), (.13, 1.98), (.125, 2.2), (.13, 2.25), (0, 2.255)]
        else:
            prof = [(0, 1.955), (.24, 1.95), (.255, 1.966), (.24, 1.978), (.125, 1.985), (.12, 2.08), (.1, 2.11), (0, 2.115)]
        v, f = lathe(dyp(prof), 24)
        m.add(gp, hard(v, f, hc, smooth_angle=None, disp=[('CLOUDS', 0.1, 0.012)], gloss=0.05,
                           painter=lambda p, n, c: dark(c, .3) if abs(p.y - 2.0 - DY) < .02 else c))
    if st.get('veil'):
        # mourning crepe hung from the hat brim all the way round the face: you mostly cannot see what is under it
        vc = st['veil']; top = 1.955 + DY; bot = hy - st.get('veil_drop', .2)
        def veilfn(u, v):
            a = -math.pi / 2 + (u - 0.5) * math.radians(356)        # a full drape: front, sides and back of the head
            r = .158 + v * .045 + .012 * math.sin(u * 31.0) * v      # flares and folds toward the hem
            y = top - v * (top - bot) + .01 * math.sin(u * 47.0) * v * v
            return (math.cos(a) * r, y, math.sin(a) * r + .01)
        v_, f_ = sheet(1, 1, 22, 9, veilfn)
        m.add(gp, hard(v_, f_, vc, solid=0.006, smooth_angle=None, gloss=0.18, disp=[('CLOUDS', .04, .004)],
                       painter=lambda p, n, c: dark(c, .45) if math.sin(math.atan2(p.z, p.x) * 40.0) > .55 else c))
        for s_ in (-1, 1):   # two pale points where its eyes catch the light through the crepe
            m.add(gp, hard(*uvsphere(.0075, (s_ * .043, hy + .004, -.175), seg=6, rings=4), col=hexc(d.get('eyes', '#e8e0c0')), mat='glow', smooth_angle=None, gloss=.9))
    if d.get('horns'):
        big = name in ('wendigo',)
        hcol = (hexc('#d8ccb0') if not big else hexc('#a89c86')) if not stone else dark(skin_c, .2)
        for s in (-1, 1):
            if big:
                pts = [(s * .06, hy + .1, 0), (s * .14, hy + .25, .02), (s * .3, hy + .38, .06), (s * .42, hy + .58, .02), (s * .38, hy + .78, -.05)]
                m.add('head', tube(pts, .035, .008, hcol, gloss=0.3, zone=Z_BONE))
                m.add('head', tube([(s * .3, hy + .38, .06), (s * .44, hy + .4, .2), (s * .55, hy + .5, .25)], .015, .005, hcol, zone=Z_BONE))
                m.add('head', tube([(s * .41, hy + .55, .02), (s * .58, hy + .66, -.04)], .013, .004, hcol, zone=Z_BONE))
            else:
                pts = [(s * .07, hy + .09, -.02), (s * .13, hy + .18, .0), (s * .16, hy + .28, .07), (s * .13, hy + .34, .14)]
                m.add('head', tube(pts, .035, .006, hcol, gloss=0.4, zone=Z_BONE,
                                   painter=lambda p, n, c: dark(c, .3 * (0.5 + 0.5 * math.sin(p.y * 160)))))
    if d.get('visor'):
        v, f = box(.24, .03, .04, (0, hy, -.125)); m.add('head', hard(v, f, hexc('#ff3020'), mat='glow', bevel=0.006))
    if d.get('snakes'):
        rnd = random.Random(3); sc = hexc('#3a6a38')
        for i in range(9):
            a = i / 9 * math.tau + .2; ca, sa = math.cos(a), math.sin(a)
            base = (ca * .1, hy + .07, sa * .1 + .02)
            pts = [base, (ca * .17, hy + .14, sa * .17 + .03), (ca * .24, hy + .06 + rnd.uniform(-.05, .08), sa * .24 + .03),
                   (ca * .3, hy + .12 + rnd.uniform(-.05, .1), sa * .3), (ca * .36, hy + .08, sa * .36 - .02)]
            m.add('head', tube(pts, .022, .012, sc, gloss=0.5, tris=130, painter=lambda p, n, c: dark(c, .45) if math.sin(p.x * 90 + p.z * 70) > .4 else c))
            tip = V(pts[-1]); m.add('head', organic([ell(tip, (.022, .016, .03), dark(sc, .1))], res=0.01, tris=60))
    if d.get('face_hands'):
        for s in (-1, 1):
            m.add('head', organic([ell((s * .045, hy - .01, -.14), (.04, .08, .028), skin_c, rot=(0, 0, -s * .25)),
                                   seg((s * .05, hy - .09, -.135), (s * .09, hy - .2, -.07), .03, skin_c)], res=0.012, tris=250,
                                  disp=[('VORONOI', .06, .01)]))
    # ---------------- arms
    for side, pn in ((-1, 'armL'), (1, 'armR')):
        ap = V(m.piv[pn])
        el_ = ap + V(side * .015, -.31, .02); wr = ap + V(side * .02, -.6, -.01)
        A = [ball(ap + V(0, -.025, 0), .086 * th ** .7, sleeve), seg(ap, el_, .07 * th * sx ** .5, sleeve, r2=.058 * th),
             seg(el_, wr, .062 * th * sx ** .4, fore, r2=.048 * th)]   # v0.95: chunky forearms
        fingered = not d.get('claws') and not st.get('mitts')
        if not fingered:
            A += [ell(ap + V(side * .02, -.69, -.012), (.052, .086, .07), hands), ell(ap + V(-side * .014, -.675, -.06), (.022, .04, .024), hands, rot=(0.4, 0, 0))]
        else:
            A.append(ell(wr + V(0, -.024, -.002), (.04, .036, .05), hands))   # wrist into the palm
        if st.get('cuff'):
            A.append(ell(wr + V(0, .03, 0), (.05, .03, .05), st['cuff']))
        if d.get('fur'):
            A.append(seg(ap, el_, .07, dark(skin_c, .12)))
        for e in st.get('arm_extra', []):
            A.append(e(side, ap) if callable(e) else e)
        m.add(pn, organic(A, res=0.016, tris=st.get('arm_tris', 430), disp=tdisp, stretch=(0.6, 2.0, 0.6) if furred else None, painter=lambda p, n, c: furp(p, n, c), gloss=st.get('gloss', 0.1)))
        if fingered:
            hand_shells(m, pn, side, ap, hands, st.get('grip', pn == 'armR'))
        if d.get('claws'):
            for k in range(4):
                b = ap + V(side * .02 + (k - 1.5) * .018, -.74, -.035)
                m.add(pn, cone_shell(b, b + V(0, -.07, -.04), .011, IVORY, gloss=0.5))
        for sh in st.get('arm_shells', []):
            r_ = sh(side, ap, m)
    if furred:   # coarse fur tufts: hackles over the hump and shoulders, ruffs on the forearms
        rnd = random.Random(11); fc = dark(skin_c, .2)
        for i in range(8):
            a0 = rnd.uniform(0.0, 1.25); yy = rnd.uniform(1.36, 1.64); L = rnd.uniform(.1, .18); r_ = rnd.uniform(.05, .065); cc_ = dark(fc, rnd.uniform(-.15, .15))
            for sg in ((-1, 1) if a0 > .12 else (1,)):
                a_ = a0 * sg
                st_ = V(math.sin(a_) * w * .5, yy, .1 + math.cos(a_) * .17)
                out = V(math.sin(a_), .15, math.cos(a_)).normalized()
                strand(m, 'torso', [st_, st_ + out * .04 + V(0, -.01, .02), st_ + out * .07 + V(0, -L, .05)], r_, cc_, flat=.35, tris=36)
        for side, pn in ((-1, 'armL'), (1, 'armR')):
            ap = V(m.piv[pn])
            for k in range(3):
                b_ = ap + V(side * .05, -.36 - k * .07, .03)
                strand(m, pn, [b_, b_ + V(side * .03, -.02, .04), b_ + V(side * .05, -.09, .07)], .03, fc, flat=.45, tris=36)
    # ---------------- legs
    for side, pn in ((-1, 'legL'), (1, 'legR')):
        hp = V(m.piv[pn])
        kn = V(side * .125, .52, -.015); an = V(side * .12, .1, .02)
        bh = st.get('boot_h', 0.34)
        def legp(p, n, c, bh=bh):
            if p.y < bh and c is not skin_c: return boots if p.y < bh - .03 else dark(boots, .25)
            return c
        L = [ball(hp, .1 * sx ** .5, legs), seg(hp + V(0, -.03, 0), kn, .095 * th * sx ** .4, legs, r2=.066 * th),
             seg(kn, an, .07 * th, legs, r2=.056 * th), ell((side * .123, .37, .03), (.06 * th, .11, .062 * th), legs),
             ell((side * .12, .055, -.06), (.07, .058, .14), st.get('feet', boots)), ball((side * .12, .07, .03), .062, st.get('feet', boots))]   # v0.95: big boots
        if st.get('bare_feet'): L[4]['col'] = skin_c; L[5]['col'] = skin_c
        m.add(pn, organic(L, res=0.016, tris=st.get('leg_tris', 560), disp=tdisp, painter=(legp if not st.get('bare_feet') and not shade else None), gloss=st.get('gloss', 0.1)))
    # ---------------- wings / tail
    if d.get('wings'):
        wc = dark(cloth, .2) if name != 'imp' else dark(skin_c, .35)
        for side, pn in ((-1, 'wingL'), (1, 'wingR')):
            wp = V(m.piv[pn])
            pts = [(0, 0), (.25, .18), (.55, .3), (.7, .1), (.6, -.05), (.48, .02), (.38, -.12), (.26, -.02), (.14, -.14), (.06, -.04)]
            v, f = extrude_profile(pts, .01)
            v = [(wp.x + side * x, wp.y + y + .05, wp.z + .02 + x * .25) for x, y, z0 in v for z0 in [z0]]
            v = [(x, y, z) for (x, y, z) in v]
            m.add(pn, hard(v, f, wc, smooth_angle=0.6, gloss=0.2, painter=lambda p, n, c: c))
            m.add(pn, tube([(wp.x, wp.y + .05, wp.z), (wp.x + side * .25, wp.y + .23, wp.z + .08), (wp.x + side * .55, wp.y + .35, wp.z + .15), (wp.x + side * .7, wp.y + .15, wp.z + .19)], .02, .006, dark(wc, .3), n=2))
    if d.get('tail'):
        m.add('torso', tube([(0, 1.0, .1), (0, .9, .25), (0, .7, .35), (.05, .5, .4), (.1, .42, .3)], .035, .008, skin_c))
        m.add('torso', cone_shell((.1, .42, .3), (.14, .36, .22), .03, dark(skin_c, .2)))
    if d.get('lantern'):
        hp = V(m.piv['hand_l'])
        v, f = lathe([(.0, -.06), (.07, -.06), (.07, -.04), (.06, .1), (.075, .12), (.03, .16), (.0, .17)], 8)
        base = hp + V(0, -.2, -.05)
        m.add('hand_l', hard(*xform((v, f), t=base), col=hexc('#2a2420'), mat='metal', smooth_angle=0.6, gloss=0.5))
        v, f = lathe([(.0, -.04), (.05, -.04), (.055, .02), (.05, .09), (0, .095)], 10)
        m.add('hand_l', hard(*xform((v, f), t=base), col=hexc('#ffb040'), mat='glow', smooth_angle=None))
        m.add('hand_l', tube([hp + V(0, -.02, 0), hp + V(0, -.04, -.04), base + V(0, .17, 0)], .006, .006, IRON, n=2))
    layers(m, d, st, name, w, sx, fat, thin, skin_c, belt, cloth, shade, stone, furred)
    post_pass(m, stone=stone, blood=st.get('blood', 0.0), moss=st.get('moss', 0.0))
    return m

def _band(m, part, y, rx, rz, h, th, col, mat='body', gloss=.15, seg=22, painter=None, zone=None):
    """an elliptical band (belt, collar ring) around the body axis."""
    v, f = lathe([(1.0, -h / 2), (1.0 + th, -h / 2 + th * .3), (1.0 + th, h / 2 - th * .3), (1.0, h / 2)], seg, cap=False)
    v = [(x * rx, y + yy, z * rz) for x, yy, z in v]
    return m.add(part, hard(v, f, col, mat=mat, smooth_angle=None, gloss=gloss, painter=painter, zone=zone))

def layers(m, d, st, name, w, sx, fat, thin, skin_c, belt, cloth, shade, stone, furred):
    """v1.0.2: layered clothing and anatomy that read at phone distance: a real belt with a buckle and a hip pouch on
    clothed figures; ribs and a knobbed spine on starved creatures."""
    human = name not in CRE and name not in BOS
    if st.get('belt_on', True) and not (shade or stone or furred or d.get('snout')) and st.get('belt3d', True):
        yb = st.get('belt_y', 1.055)
        if st.get('skirt'):
            rx = w * .44 * 1.03 + .012; rz = rx * (0.15 * sx / (w * .42)) * 1.1 + .006
        else:
            rx = w * .42 * .84 + .018; rz = .14 * sx * .84 + .016
        rope = belt == ROPE
        _band(m, 'torso', yb, rx, rz, .036 if rope else .046, .1 if rope else .07, belt, gloss=.2, zone=Z_LEATHER,
              painter=(lambda p, n, c: dark(c, .3) if math.sin(math.atan2(p.z, p.x) * 60 + p.y * 120) > .5 else c) if rope else None)
        if not rope:   # buckle: a dark iron frame with a pin
            bk = st.get('buckle', IRON)
            v, f = box(.05, .044, .012, (0, yb, -rz * 1.07 - .004))
            m.add('torso', hard(v, f, bk, mat='metal', bevel=.004, gloss=.7))
            v, f = box(.026, .022, .014, (0, yb, -rz * 1.07 - .005))
            m.add('torso', hard(v, f, belt, bevel=.003, gloss=.2))
        ps = st.get('pouch_side', 1)
        if human and ps:
            a = math.radians(st.get('pouch_ang', 58))
            px = ps * math.sin(a) * rx * 1.06; pz = -math.cos(a) * rz * 1.06
            ry_ = ps * a
            pc = st.get('pouch_col', dark(LEATHER, .05))
            v, f = box(.085, .095, .045, (0, -.05, -.018))
            m.add('torso', hard(*xform((v, f), m=rot(ry=-ry_), t=V(px, yb, pz)), col=pc, bevel=.012, gloss=.12, zone=Z_LEATHER))
            v, f = box(.092, .045, .05, (0, -.012, -.022))
            m.add('torso', hard(*xform((v, f), m=rot(ry=-ry_, rx=.12), t=V(px, yb, pz)), col=dark(pc, .25), bevel=.01, gloss=.15, zone=Z_LEATHER))
            v, f = uvsphere(.008, (0, -.03, -.05), seg=6, rings=4)
            m.add('torso', hard(*xform((v, f), m=rot(ry=-ry_), t=V(px, yb, pz)), col=BRASS, mat='metal', smooth_angle=None, gloss=.8))
    if st.get('high_collar') is not None:   # v1.0.2: a vampire's tall flared collar + a blood-gem clasp: a boss silhouette
        hc = st['high_collar']
        prof = [(.11, 1.53), (.15, 1.66), (.2, 1.8), (.25, 1.92), (.27, 1.96)]
        v, f = arc_lathe(prof, 18, math.pi / 2 - 2.2, math.pi / 2 + 2.2)
        v = [(x, 1.53 + (y - 1.53) * (0.35 + 0.65 * (0.5 + 0.5 * z / max(1e-4, math.hypot(x, z)))), z + .02) for x, y, z in v]
        m.add('torso', hard(v, f, hc, solid=.012, smooth_angle=None, disp=[('CLOUDS', .05, .004)], gloss=.25,
                            painter=lambda p, n, c: light(c, .12) if p.y > 1.86 else c))
        v, f = uvsphere(.022, (0, 1.47, -.132), seg=10, rings=6, sc=(1, 1.2, .6))
        m.add('torso', hard(v, f, hexc('#c01020'), mat='glow', smooth_angle=None))
        v, f = lathe([(.026, -.006), (.03, 0), (.026, .006)], 12)
        m.add('torso', hard(*xform((v, f), m=rot(rx=math.pi / 2), t=(0, 1.47, -.128)), col=BRASS, mat='metal', smooth_angle=None, gloss=.8))
    if st.get('mantle') is not None:   # v1.0.2: a boss's layered shoulder mantle: two tiers with a ragged hem and a trim
        mc = st['mantle']; zreg(mc, Z_CLOTH)
        for tier, (y0, y1, r1, rag) in enumerate(((1.62, 1.22, w * .64 + .17, .05), (1.63, 1.38, w * .6 + .15, .03))):
            prof = [(.13, y0), (.2 + tier * .01, y0 - .07), (r1 * .9, y0 - (y0 - y1) * .55), (r1, y1)]
            v, f = lathe(prof, 26, cap=False)
            v2 = []
            for x, y, z in v:
                a_ = math.atan2(z, x); tt = clamp((y0 - y) / (y0 - y1))
                y += -rag * tt * tt * (0.5 + 0.5 * math.sin(a_ * 11 + tier * 1.3))
                v2.append((x, y, z * (.72 if tier == 0 else .76) + .015))
            m.add('torso', hard(v2, f, dark(mc, .12 * tier), solid=.012, smooth_angle=None, disp=[('CLOUDS', .08, .01)], gloss=.08,
                                painter=lambda p, n, c, y1=y1, rag=rag: dark(c, .45) if p.y < y1 + .025 else c))
    if st.get('ribs') and not stone:
        rcol = st.get('rib_col', dark(mix(skin_c, (0.6, 0.56, 0.48), .35), .08))
        zreg(rcol, Z_BONE)
        rx0 = w * .55 * (0.9 if thin else 1); rz0 = .135 * min(fat, 1.3) * (0.85 if thin else 1)
        for k, y in enumerate((1.25, 1.31, 1.37, 1.43)):
            f_ = math.sqrt(max(0.0, 1 - ((y - 1.38) / .165) ** 2)) * 1.0 + .03
            pts = []
            for sd in (-1, 1):   # each rib leaves the breastbone and sweeps down round the flank (a gap at the sternum)
                pts = []
                for i in range(5):
                    a = sd * (.16 + .82 * i / 4)
                    pts.append(V(math.sin(a) * (rx0 * f_ * (1.0 - .04 * k) + .016), y - .06 * (i / 4) ** 1.4, -.005 - math.cos(a) * (rz0 * f_ + .02)))
                m.add('torso', tube(pts, .0095, .006, rcol, n=1, subsurf=1, tris=44, gloss=.3, zone=Z_BONE))
        for k in range(7):   # spine knobs down a hunched back
            y = 1.62 - k * .075
            v, f = uvsphere(.022 - k * .0012, (0, y, .15 + .03 * math.sin(k / 6 * math.pi) - (.0 if k < 4 else .01 * (k - 3))), seg=7, rings=5, sc=(1.1, .8, 1.0))
            m.add('torso', hard(v, f, rcol, smooth_angle=None, gloss=.3, zone=Z_BONE))

def post_pass(m, stone=False, blood=0.0, moss=0.0):
    if not (stone or blood or moss): return
    for ss in m.parts.values():
        for sh in ss:
            if sh.mat == 'glow': continue
            out = []
            for i, p in enumerate(sh.pos):
                c = sh.col[i]; n = sh.nrm[i]
                if stone:
                    k = abs(noise.noise(p * 4.5 + V(7, 1, 3)))
                    if k < .035: c = dark(c, .6)
                    elif noise.noise(p * 2.0) > .45 and n.y > -.2: c = mix(c, hexc('#5a6a40'), .45)
                if blood and noise.noise(p * 7 + V(2, 9, 4)) > 1.0 - blood and n.z < .3:
                    c = mix(c, hexc('#4a0a08'), .75)
                if moss and n.y > .2 and noise.noise(p * 6) > 1.0 - moss:
                    c = mix(c, hexc('#3a5a2a'), .7)
                out.append(c)
            sh.col = out

def pauldron(side, ap, m):
    pn = 'armL' if side < 0 else 'armR'
    for k in range(2):
        r = .125 - k * .014
        v, f = lathe([(r, -.04), (r * .9, .03), (r * .4, .065), (0, .07)], 11, cap=False)
        v, f = xform((v, f), m=rot(rz=-side * (0.55 + k * .12)), t=ap + V(side * (.025 + k * .01), .02 - k * .055, .0))
        m.add(pn, hard(v, f, hexc('#80868e') if k == 0 else hexc('#6a7078'), mat='metal', solid=.008, smooth_angle=None, gloss=.75, disp=[('CLOUDS', .04, .002)],
                       painter=lambda p, n, c: dark(c, .45) if noise.noise(p * 20) > .45 else c))
    m.add(pn, hard(*uvsphere(.012, ap + V(side * .1, .06, -.04)), col=BRASS, mat='metal', smooth_angle=None, gloss=.9))

# ------------------------------------------------------------------ class styles
def class_style(cid, cl):
    o = cl['outfit']; chest = hexc(o['chest']); legs = hexc(o['legs']); hair = hexc(cl['hair'])
    st = dict(legs=legs, hair=hair, gear_part='head_gear', stubble=True, grime=.6, head_tris=1100, arm_tris=380, brow_tilt=.17)   # v1.0.2: the callings look resolute; townsfolk softer
    skin = hexc('#9a7458')
    if cid == 'nazarite':
        st.update(sleeve=skin, fore=skin, hair_long=True, hair_style='wild', hair_n=15, head_tris=900, beard=hair, beard_len=.1, belt=ROPE, cuff=LEATHER,
                  skirt=dict(bottom=.74, flare=.3), boots=hexc('#5a4028'), boot_h=0.16,
                  torso_paint=lambda p, n, c: (dark(c, .3) if math.sin(p.x * 40 + p.y * 30) > .85 else c),
                  torso_extra=[ell((0, 1.47, -.05), (.17, .05, .1), chest)], pouch_side=1, hem_col=dark(chest, .35))
    elif cid == 'shepherd':
        wool = hexc('#d6cbb0')
        st.update(collar=hexc('#d6cbb0'), sleeve=chest, fore=dark(chest, .1), stubble=False, hair_n=16, cuff=wool, skirt=dict(bottom=.7, flare=.32),
                  torso_extra=[ell((0, 1.5, .02), (.3, .1, .19), wool, blend=.02), ell((0, 1.42, .1), (.24, .12, .1), wool)],
                  torso_disp=[('VORONOI', 0.025, 0.01)],
                  torso_paint=lambda p, n, c: LEATHER if abs((p.y - 1.05) - (p.x + .25) * 0.9) < .025 and n.z < 0.5 else c, pouch_side=-1, hem_col=dark(chest, .3))
    elif cid == 'judge':
        tab = hexc('#7a2a24')
        def jp(p, n, c):
            if c is chest:
                if abs(p.x) < .1 and n.z < -.3 and p.y < 1.45: return tab if abs(p.x) < .085 else BRASS
                if math.sin(p.y * 70) > .6: return dark(c, .18)
            return c
        st.update(collar=dark(chest, .15), sleeve=chest, fore=dark(chest, .2), helm=True, helm_col=hexc('#80868e'), hands=LEATHER, cuff=LEATHER, no_hair=True, arm_shells=[pauldron],
                  skirt=dict(bottom=.72, flare=.3, col=dark(chest, .1)), torso_paint=jp, boots=hexc('#3a2a1e'), boot_h=.4, hem_col=hexc('#5a2420'), buckle=BRASS, pouch_side=1)
    elif cid == 'prophet':
        st.update(sleeve=chest, fore=chest, hood=dark(chest, .1), beard=hair, beard_len=.22, hair=hair, no_hair=True, hood_open=True, head_tris=760, arm_tris=340, skirt=dict(bottom=.42, flare=.34), cape=hexc('#5a4a36'), cape_hem=.4, cape_fur=True, stubble=False,
                  belt=ROPE, boots=hexc('#3a2a1e'), boot_h=.14, cuff=dark(chest, .2), pouch_side=-1, pouch_ang=75, hem_col=dark(chest, .3))
    elif cid == 'exorcist':
        stole = hexc('#5a2a5a'); collar = hexc('#e8e4dc')
        def ep(p, n, c):
            if n.z < -.2 and 0.07 < abs(p.x) < .12 and p.y < 1.5: return stole
            if p.y > 1.56 and p.y < 1.6: return collar
            return c
        st.update(sleeve=chest, fore=chest, hood=dark(chest, .05), skirt=dict(bottom=.5, flare=.3), torso_paint=ep, belt=dark(chest, .3),
                  hands=hexc('#2a2a2a'), boots=hexc('#18161a'), boot_h=.3, arm_shells=[], stubble=False, no_hair=True, hem_col=hexc('#4a1e4e'), pouch_side=-1, pouch_ang=95)
    elif cid == 'watchman':
        def wp_(p, n, c):
            if abs((p.y - 1.1) + (p.x - .0) * 1.1) < .03 and n.z < .6: return LEATHER
            if n.z < -.5 and abs(p.x) < .02 and p.y < 1.48: return BRASS
            return c
        st.update(collar=dark(chest, .2), sleeve=chest, fore=chest, hat=True, hat_col=hexc('#2a2420'), skirt=dict(bottom=.42, flare=.36),
                  torso_extra=[ell((0, 1.58, .04), (.22, .08, .15), dark(chest, .15))], torso_paint=wp_, cuff=dark(chest, .3),
                  boots=hexc('#2a1e16'), boot_h=.42, hands=LEATHER, pouch_side=1, pouch_ang=70, hem_col=dark(chest, .35))
    elif cid == 'horseman':
        shroud = hexc('#2a2a26')
        st.update(sleeve=chest, fore=dark(chest, .2), hood=shroud, cape=shroud, cape_hem=.25, skirt=dict(bottom=.55, flare=.3),
                  hands=hexc('#2a2622'), boots=hexc('#1c1a16'), boot_h=.36, eye_col=(0.5, 0.45, 0.3), belt=hexc('#2a2a2a'), no_hair=True, head_tris=550, arm_tris=340, pouch_side=-1, hem_col=dark(chest, .4))
    return st

def build_class(cid, cl):
    d = {"rig": "humanoid", "skin": "#9a7458", "cloth": cl['outfit']['chest'], "hair": cl['hair'], "hair_long": cl['outfit'].get('hair_long', False)}
    if cid == 'nazarite': d['fat'] = 1.1
    st = class_style(cid, cl)
    m = humanoid(d, st, cid)
    if cid == 'exorcist':   # silver pectoral cross
        v, f = merge(box(.02, .09, .012, (0, 1.36, -.165)), box(.06, .02, .012, (0, 1.38, -.165)))
        m.add('torso', hard(v, f, STEEL, mat='metal', bevel=0.003, gloss=0.8))
    if cid == 'shepherd':   # satchel on the hip
        v, f = box(.12, .13, .06, (.2, .98, -.02)); m.add('torso', hard(v, f, LEATHER, bevel=0.015, subsurf=1, disp=[('CLOUDS', .05, .006)], gloss=.2))
    if cid == 'watchman':
        v, f = box(.07, .07, .05, (-.2, 1.02, -.12)); m.add('torso', hard(v, f, LEATHER, bevel=0.01, gloss=.2))
    hy = HY
    if cid == 'nazarite':   # seven locks: braids down the back
        hc = hexc(cl['hair'])
        for x in (-.07, -.025, .025, .07):
            m.add('head', tube([(x, hy - .02, .1), (x * 1.1, hy - .15, .14), (x * 1.2, hy - .3, .13), (x * 1.1, hy - .42, .12)], .022, .012, hc, n=2, gloss=.1,
                               painter=lambda p, n, c: dark(c, .35) if math.sin(p.y * 140) > .3 else c, tris=90, zone=Z_HAIR))
    if cid == 'shepherd':   # bedroll + strap
        v, f = lathe([(.075, -.2), (.08, -.17), (.08, .17), (.075, .2)], 12)
        m.add('torso', hard(*xform((v, f), m=rot(rz=math.pi / 2), t=(0, 1.47, .2)), col=hexc('#8a7a5a'), smooth_angle=None, disp=[('CLOUDS', .03, .006)],
                            painter=lambda p, n, c: dark(c, .4) if abs(abs(p.x) - .12) < .02 else c, gloss=.05))
    if cid == 'watchman':   # v1.0.2: bandolier across the chest with three bolt cases
        pts = _bandolier(m, dark(LEATHER, .15), front_z=-.175, back_z=.16)
        for k in range(3):
            q = pts[1].lerp(pts[2], .2 + k * .3)
            v, f = box(.045, .06, .03, (0, 0, 0))
            m.add('torso', hard(*xform((v, f), m=rot(rz=.75), t=q + V(0, 0, -.022)), col=dark(LEATHER, .3), bevel=.008, gloss=.2, zone=Z_LEATHER))
            v, f = uvsphere(.006, (0, 0, 0), seg=6, rings=4)
            m.add('torso', hard(*xform((v, f), t=q + V(0, .012, -.04)), col=BRASS, mat='metal', smooth_angle=None, gloss=.8))
    if cid == 'nazarite':   # v1.0.2: a lion's hide over the left shoulder, knotted at the right hip
        pelt = hexc('#3e3226'); zreg(pelt, Z_HAIR); zreg(dark(pelt, .3), Z_HAIR)
        fur = lambda p, n, c: dark(c, .3) if noise.noise(Vector((p.x * 60, p.y * 14, p.z * 60))) > .35 else c
        pts = [V(-.19, 1.6, -.03), V(-.12, 1.46, -.18), V(.0, 1.28, -.188), V(.13, 1.12, -.168), V(.2, 1.03, -.08), V(.2, 1.03, .07),
               V(.08, 1.24, .17), V(-.06, 1.44, .16), V(-.19, 1.6, .05)]
        strand(m, 'torso', pts, .085, pelt, flat=.3, taper=0.0, n=2, tris=320, painter=fur)
        m.add('torso', organic([ell((-.21, 1.6, .01), (.11, .07, .13), pelt), ell((.19, 1.05, -.1), (.065, .06, .05), dark(pelt, .1))], res=.014, tris=260,
                               disp=[('CLOUDS', .02, .01)], gloss=.08, painter=fur))
        for k in range(2):   # paws hanging from the knot
            b_ = V(.2 + k * .03, 1.05, -.12 + k * .05)
            strand(m, 'torso', [b_, b_ + V(.01, -.09, -.01), b_ + V(.0, -.17, .0)], .03, dark(pelt, .15), flat=.6, taper=.3, tris=40)
    if cid == 'watchman':   # bolt quiver on the back
        v, f = lathe([(.045, -.17), (.05, .17)], 10)
        m.add('torso', hard(*xform((v, f), m=rot(rz=-.5), t=(.08, 1.35, .17)), col=LEATHER, smooth_angle=None, gloss=.2))
        for k in range(4):
            b = V(.08 + .1 * .5 + (k - 1.5) * .015, 1.5 + .08, .17 + (k % 2) * .015)
            m.add('torso', cone_shell(b, b + V(.03, .07, 0), .012, hexc('#c8c0b0'), seg=6))
    if cid == 'judge':      # scabbard on the left hip
        v, f = box(.06, .55, .025, (0, 0, 0))
        m.add('torso', hard(*xform((v, f), m=rot(rx=-.35, rz=.25), t=(-.24, .82, .02)), col=hexc('#2a1e16'), bevel=0.008, gloss=.3))
    if cid == 'exorcist':   # chained book at the hip
        v, f = box(.12, .16, .05, (.22, .9, .04)); m.add('torso', hard(v, f, hexc('#3a1010'), bevel=0.01, gloss=.2))
        m.add('torso', tube([(.18, 1.05, -.02), (.22, .99, .0), (.22, .98, .04)], .006, .006, IRON, n=2, subsurf=0, tris=60))
    if cid == 'prophet':    # rope belt knot
        m.add('torso', tube([(.05, 1.05, -.15), (.07, .9, -.15), (.06, .75, -.14)], .014, .01, ROPE, n=2, tris=80))
        m.add('torso', tube([(-.02, 1.05, -.15), (-.03, .92, -.15)], .014, .01, ROPE, n=2, tris=60))
    if cid == 'judge':
        v, f = box(.05, .04, .014, (0, 1.05, -.142)); m.add('torso', hard(v, f, light(BRASS, .2), mat='metal', bevel=0.004, gloss=.8))
    gp = 'head_gear'
    if cid == 'shepherd':   # crook slung across the back: tall silhouette
        m.add('torso', tube([(-.17, .72, .17), (-.05, 1.2, .2), (.06, 1.65, .21), (.15, 2.02, .21)], .02, .017, WOOD, n=2, tris=140,
                            painter=lambda p, n, c: dark(c, .3) if noise.noise(p * 30) > .3 else c))
        m.add('torso', tube([(.15, 2.02, .21), (.19, 2.15, .21), (.26, 2.17, .21), (.29, 2.1, .21), (.27, 2.04, .21)], .017, .013, WOOD, n=2, tris=120))
        m.add('torso', tube([(-.2, 1.5, -.06), (0, 1.28, -.16), (.2, 1.02, -.12)], .012, .012, LEATHER, n=2, tris=80))   # satchel strap
    if cid == 'judge':      # horsehair crest + ram's-horn trumpet (Gideon's shofar) at the hip
        m.add(gp, organic([ell((0, 2.11 + DY, .0), (.026, .085, .17), hexc('#7a1a14')), ell((0, 2.03 + DY, .17), (.024, .13, .06), hexc('#7a1a14')), ell((0, 1.92 + DY, .19), (.02, .12, .04), hexc('#6a1610'))],
                          res=0.008, tris=360, disp=[('CLOUDS', .01, .008)], stretch=(.25, .25, 3.0), painter=hair_paint(2.1)))
        m.add('torso', tube([(-.2, 1.04, -.1), (-.26, .96, -.06), (-.28, .9, .03), (-.24, .88, .11), (-.19, .93, .14)], .011, .042, hexc('#c8b48a'), n=2, tris=160, gloss=.5, zone=Z_BONE,
                            painter=lambda p, n, c: dark(c, .25) if math.sin((p.x + p.y + p.z) * 120) > .6 else c))
    if cid == 'exorcist':   # violet stole hanging from the neck
        for sd in (-1, 1):
            strand(m, 'torso', [(sd * .065, 1.6, -.08), (sd * .075, 1.45, -.17), (sd * .08, 1.2, -.175), (sd * .085, .86, -.16)], .034, hexc('#5a2060'), flat=.18, taper=0.0, tris=90, zone=Z_CLOTH,
                   painter=lambda p, n, c: hexc('#c8a040') if p.y < .9 or abs(p.y - 1.3) < .012 else c)
    if cid == 'watchman':   # tall standing collar + hooded lantern at the hip
        prof = [(.105, 1.55), (.12, 1.64), (.135, 1.73), (.145, 1.77)]
        v, f = arc_lathe(prof, 16, math.pi / 2 - 2.35, math.pi / 2 + 2.35)
        v = [(x, 1.55 + (y - 1.55) * (0.45 + 0.55 * (0.5 + 0.5 * z / max(1e-4, math.hypot(x, z)))), z) for x, y, z in v]   # high at the back, low at the front
        m.add('torso', hard(v, f, dark(hexc('#3a4a4a'), .2), solid=.014, smooth_angle=None, disp=[('CLOUDS', .05, .004)], gloss=.1))
        base = V(-.25, .9, -.04)
        v, f = lathe([(.0, -.05), (.05, -.05), (.05, -.035), (.042, .07), (.055, .085), (.02, .12), (.0, .125)], 8)
        m.add('torso', hard(*xform((v, f), t=base), col=hexc('#2a2420'), mat='metal', smooth_angle=0.6, gloss=.5))
        v, f = lathe([(.0, -.03), (.036, -.03), (.04, .02), (.034, .065), (0, .07)], 10)
        m.add('torso', hard(*xform((v, f), t=base), col=hexc('#ffb040'), mat='glow', smooth_angle=None))
        m.add('torso', tube([base + V(0, .12, 0), base + V(0, .17, 0), V(-.23, 1.04, -.08)], .005, .005, IRON, n=2, subsurf=0, tris=40))
    if cid == 'horseman':   # plague mask with a long beak + iron crown over the hood
        hy = HY
        m.add(gp, organic([ell((0, hy - .005, -.085), (.106, .118, .07), hexc('#3a2e24')), ell((0, hy + .03, -.11), (.09, .03, .03), hexc('#3a2e24'))],
                              res=0.01, tris=360, disp=[('CLOUDS', .03, .004)], gloss=.35))
        m.add(gp, tube([(0, hy - .02, -.13), (0, hy - .045, -.22), (0, hy - .09, -.31), (0, hy - .14, -.35)], .05, .008, hexc('#2e241c'), n=3, tris=260, gloss=.4,
                           painter=lambda p, n, c: dark(c, .3) if abs(p.y - (hy - .06)) < .006 else c))
        for sd in (-1, 1):
            c0 = V(sd * .045, hy + .006, -.142)
            v, f = uvsphere(.026, c0, seg=12, rings=6, sc=(1, 1, .45)); m.add(gp, hard(v, f, hexc('#c86020'), mat='glow', smooth_angle=None))
            v, f = lathe([(.03, -.008), (.033, .0), (.03, .008)], 12)
            m.add(gp, hard(*xform((v, f), m=rot(rx=math.pi / 2), t=c0 + V(0, 0, .004)), col=BRASS, mat='metal', smooth_angle=None, gloss=.8))
        v, f = lathe([(.16, hy + .1), (.163, hy + .125), (.158, hy + .145)], 18)
        m.add(gp, hard(v, f, hexc('#4a4640'), mat='metal', smooth_angle=None, gloss=.6, disp=[('CLOUDS', .03, .004)]))
        for k in range(7):
            a_ = k / 7 * math.tau + .22
            b_ = V(math.cos(a_) * .156, hy + .14, math.sin(a_) * .156)
            m.add(gp, cone_shell(b_, b_ + V(math.cos(a_) * .03, .1 + .03 * (k % 2), math.sin(a_) * .03), .022, hexc('#4a4640'), seg=5, mat='metal', gloss=.6))
    return m

CREATURE_STYLE = {
    'shambler': dict(gape=True, blood=.45, ribs=True, sleeve=hexc('#3a3a30'), fore=hexc('#6a7a55'), legs=hexc('#2e2c26'), bare_feet=True, belt_on=False,
                     torso_paint=lambda p, n, c: (hexc('#5a2018') if noise.noise(p * 9) > .35 else (hexc('#6a7a55') if noise.noise(p * 6 + V(3, 1, 0)) > .3 else c))),
    'runner': dict(gape=True, blood=.6, ribs=True, sleeve=hexc('#8a7a65'), fore=hexc('#8a7a65'), bare_feet=True, belt_on=False, legs=hexc('#3a2020'),
                   torso_paint=lambda p, n, c: (hexc('#6a1a14') if noise.noise(p * 11 + V(1, 2, 3)) > .2 else c)),
    'thrall': dict(blood=.35, sleeve=hexc('#3a1018'), legs=hexc('#2a0c10'), skirt=dict(bottom=.6, flare=.3), bare_feet=True, belt=hexc('#1a0608'), gloss=0.2,
                   skin=hexc('#7a7478'), hair=hexc('#16121a'), hair_long=True, hair_n=10, grime=1.0, hem_col=hexc('#1e070c')),   # v1.0.2: grey, not an egg
    'gravedigger': dict(moss=.3, hat=True, hat_col=hexc('#2a2622'), sleeve=hexc('#2a2a28'), boots=hexc('#2a2018'), boot_h=.45, skirt=dict(bottom=.55, flare=.34),
                        torso_extra=[ell((.06, 1.6, .16), (.2, .2, .14), hexc('#2a2a28'))]),   # hunch
    'bloater': dict(gape=True, belt_on=False, sleeve=hexc('#8a9a60'), fore=hexc('#8a9a60'), bare_feet=True, gloss=0.45,
                    torso_paint=lambda p, n, c: (hexc('#b0a050') if noise.noise(p * 14) > .4 else (dark(c, .3) if math.sin(p.x * 30 + p.y * 20) > .9 else c))),
    'werewolf': dict(belt_on=False, sleeve=hexc('#4a3a30'), fore=hexc('#4a3a30'), legs=hexc('#3a2c24'), bare_feet=True, hair=None,
                     torso_extra=[ell((0, 1.5, .1), (.32, .2, .2), hexc('#3e3028')), ell((0, 1.64, .02), (.22, .12, .19), hexc('#3e3028'))]),
    'vampire_noble': dict(high_collar=hexc('#2a0610'), hair_n=5, torso_tris=760, head_tris=640, belt=hexc('#c8a040'), legs=hexc('#1a0a0e'), boots=hexc('#0e0a0a'), boot_h=.45, cuff=hexc('#e8e0d0'), skirt=dict(bottom=.55, flare=.3)),
    'pale_count': dict(high_collar=hexc('#220410'), belt=hexc('#c8a040'), legs=hexc('#1a0a0e'), boots=hexc('#0e0a0a'), boot_h=.45, cuff=hexc('#e8e0d0'), skirt=dict(bottom=.45, flare=.33)),
    'draugr': dict(gape=True, moss=.5, sleeve=hexc('#3a4a50'), legs=hexc('#2a343a'), boots=hexc('#2a2a28'), beard=hexc('#9aa4a0'), beard_len=.12, cuff=IRON),
    'hexfiend': dict(torso_tris=800, skirt=dict(bottom=.3, flare=.36), legs=hexc('#1a0a24'), bare_feet=True),
    'hellbrute': dict(belt=hexc('#3a2a20'), sleeve=hexc('#702018'), fore=hexc('#702018'), bare_feet=True, legs=hexc('#3a1810')),
    'imp': dict(sleeve=hexc('#a03020'), fore=hexc('#a03020'), bare_feet=True, legs=hexc('#701c12'), belt_on=False),
    'wendigo': dict(blood=.45, head_extra=[ell((0, 1.805, -.17), (.06, .07, .13), hexc('#a49c8c')), ell((0, 1.875, -.02), (.12, .11, .13), hexc('#a49c8c'))], ribs=True, sleeve=hexc('#7c766c'), fore=hexc('#6e685e'), bare_feet=True, belt_on=False, legs=hexc('#6a645a'),
                    skin=hexc('#8e887c'), rib_col=hexc('#b4ac9a'), cloth=hexc('#5e584e'),   # v1.0.2: bone-grey hide, ribs and spine stand out
                    torso_paint=lambda p, n, c: (hexc('#7a2a20') if noise.noise(p * 12) > .45 else c)),
    'stone_widow': dict(head_tris=520, torso_tris=760, skirt=dict(bottom=.25, flare=.38), bare_feet=True, no_hair=True),
    'mother_of_stone': dict(skirt=dict(bottom=.25, flare=.38), bare_feet=True, no_hair=True, mantle=hexc('#3a463a'), hem_col=hexc('#1e261e')),
    'weeping_statue': dict(skirt=dict(bottom=.2, flare=.34), bare_feet=True, dark_eyes=True),
    'averted_face': dict(skirt=dict(bottom=.3, flare=.3), bare_feet=True, belt_on=False),
    'doppel': dict(belt_on=False),
    'tallyman': dict(skirt=dict(bottom=.3, flare=.33), boots=hexc('#1a1410'), cuff=hexc('#d8d0b8')),
    'tally_keeper': dict(skirt=dict(bottom=.3, flare=.33), boots=hexc('#1a1410'), cuff=hexc('#d8d0b8'), mantle=hexc('#1c1712'), high_collar=None, hem_col=hexc('#5a4a2a')),
    'moon_alpha': dict(belt_on=False, sleeve=hexc('#2a2a30'), fore=hexc('#2a2a30'), legs=hexc('#22222a'), bare_feet=True, hair=None,
                     torso_extra=[ell((0, 1.5, .1), (.32, .2, .2), hexc('#24242a')), ell((0, 1.64, .02), (.22, .12, .19), hexc('#24242a'))]),
    'keeper_of_site': dict(skirt=dict(bottom=.3, flare=.32), bare_feet=True, belt=hexc('#3a3e44')),
    'knocker': dict(skirt=dict(bottom=.06, flare=.3), sleeve=hexc('#141116'), fore=hexc('#141116'), legs=hexc('#0e0c0e'), boots=hexc('#0a0909'), boot_h=.42,
                    collar=hexc('#0b0a0c'), cuff=hexc('#7a746a'), hands=hexc('#a8a092'), belt_on=False, mitts=True, hat_col=hexc('#0b0a0c'),
                    veil=hexc('#0d0c0f'), veil_drop=.22, head_tris=700, hair_n=0, no_hair=True, torso_tris=1200,
                    torso_paint=lambda p, n, c: (hexc('#6a645a') if (n.z < -.4 and abs(p.x) < .014 and math.sin(p.y * 95.0) > .82 and 1.05 < p.y < 1.55)
                                                 else (dark(c, .35) if (n.z < -.3 and abs(abs(p.x) - .055) < .006 and p.y > 1.3) else c)),
                    arm_shells=[lambda side, ap, m: knocker_hand(side, ap, m)]),
}

def knocker_hand(side, ap, m):
    """The Knocker's hands: four long jointed fingers hanging well past the cuff, each knuckle a hard knot."""
    pn = 'armL' if side < 0 else 'armR'
    hc = hexc('#a8a092'); kc = dark(hc, .18)
    for k in range(4):
        x = side * .02 + (k - 1.5) * .019 * side
        z = -.03 - abs(k - 1.5) * .006
        L = 1.0 - abs(k - 1.2) * .1
        p0 = ap + V(x, -.735, z)
        p1 = p0 + V(side * .004, -.1 * L, -.006)
        p2 = p1 + V(side * .002, -.095 * L, -.012)
        p3 = p2 + V(0, -.08 * L, -.024)
        p4 = p3 + V(0, -.05 * L, -.03)
        m.add(pn, tube([p0, p1, p2, p3, p4], .0125, .006, hc, n=2, tris=90, gloss=.25))
        for kp, kr in ((p1, .0165), (p2, .0145), (p3, .012)):
            m.add(pn, hard(*uvsphere(kr, kp, seg=7, rings=5, sc=(1, .8, 1)), col=kc, smooth_angle=None, gloss=.3))
    t0 = ap + V(-side * .02, -.7, -.05)
    m.add(pn, tube([t0, t0 + V(-side * .012, -.07, -.03), t0 + V(-side * .01, -.13, -.05)], .012, .006, hc, n=2, tris=60, gloss=.25))


# ================================================================== QUAD
QPIV = dict(body=(0, .55, 0), head=(0, .77, -.6), legFL=(-.2, .4, -.35), legFR=(.2, .4, -.35), legBL=(-.2, .4, .35), legBR=(.2, .4, .35), tail=(0, .65, .5))

def quad(d, name):
    m = Model(QPIV, Z_HAIR)   # fur by default (strand detail)
    sk = hexc(d.get('skin', '#554433')); dk = dark(sk, .25); ec = hexc(d.get('eyes', '#ffd040'))
    rat = name == 'carrion_rat'; horse = name == 'pale_rider'; deer = name == 'antlered_one'
    wolf = d.get('snout') and not horse
    furd = [('CLOUDS', 0.035, 0.024)] if not d.get('ghost') else [('CLOUDS', 0.05, 0.02)]
    belly = light(sk, .25)
    def bp(p, n, c):
        if n.y < -0.4: c = mix(c, belly, .6)
        if d.get('moss') and n.y > .3 and noise.noise(p * 8) > -.1: c = mix(c, hexc('#3a5a2a'), .8)
        if rat and noise.noise(p * 13) > .35: c = hexc('#7a5048')
        k = noise.noise(Vector((p.x * 55, p.y * 55, p.z * 12)))
        return tuple(clamp(x * (1.0 + 0.3 * k)) for x in c)
    Bd = [ell((0, .6, -.28), (.2, .21, .24), sk), ell((0, .55, 0), (.165, .165, .25), sk), ell((0, .6, .3), (.16, .17, .18), sk),
          ell((-.12, .69, -.3), (.07, .1, .1), sk), ell((.12, .69, -.3), (.07, .1, .1), sk),
          seg((0, .64, -.38), (0, .76, -.56), .11 if not horse else .1, sk)]
    if rat: Bd += [ell((0, .66, .05), (.2, .22, .34), sk), ell((0, .5, .02), (.17, .14, .3), sk)]
    if wolf: Bd += [ell((0, .72, -.42), (.18, .17, .16), dark(sk, .1), blend=.03), ell((0, .62, -.5), (.15, .15, .12), dark(sk, .1))]
    if horse: Bd += [ell((0, .85, -.5), (.035, .12, .14), hexc('#c8d8c8'))]
    if deer: Bd += [ell((0, .74, -.3), (.19, .16, .2), dark(sk, .15))]
    m.add('body', organic(Bd, res=0.02, tris=1400, disp=furd, painter=bp, gloss=0.1 if not rat else 0.25))
    # head
    hy = .8; H = [ell((0, hy, -.62), (.115, .105, .125), sk), ell((0, hy - .08, -.66), (.08, .05, .1), sk)]
    if d.get('snout') or rat:
        L = .2 if not horse else .3
        H += [seg((0, hy - .03, -.7), (0, hy - .07, -.7 - L), .06 if not rat else .045, sk, r2=.04 if not rat else .02),
              ell((0, hy - .1, -.73), (.055, .035, .11), dark(sk, .15))]
        tip = V(0, hy - .07, -.7 - L - .02)
        H.append(ball(tip, .028 if not rat else .02, BLACK if not rat else hexc('#c08080')))
    for s in (-1, 1):
        H.append(ball((s * .05, hy + .01, -.73), .026, None, neg=True))
    m.add('head', organic(H, res=0.012, tris=900, disp=furd, gloss=0.15))
    eyes(m, 'head', (-.05, hy + .01, -.715), (.05, hy + .01, -.715), .02, ec)
    for s in (-1, 1):
        if rat:
            m.add('head', organic([ell((s * .07, hy + .09, -.57), (.045, .045, .015), hexc('#a07068'), rot=(0, s * .4, 0))], res=0.01, tris=120))
        else:
            m.add('head', cone_shell((s * .065, hy + .07, -.57), (s * .085, hy + .2, -.55), .04, dark(sk, .2)))
    if d.get('snout') and not horse:
        for s in (-1, 1):
            m.add('head', cone_shell((s * .025, hy - .1, -.85), (s * .024, hy - .15, -.86), .009, IVORY, gloss=.6))
    if d.get('antlers'):
        ac = hexc('#c8bca0')
        for s in (-1, 1):
            main = [(s * .06, hy + .09, -.58), (s * .16, hy + .28, -.55), (s * .28, hy + .5, -.5), (s * .36, hy + .75, -.55), (s * .34, hy + .98, -.62)]
            m.add('head', tube(main, .035, .01, ac, gloss=.3, zone=Z_BONE))
            for (a, b) in [((s * .2, hy + .35, -.54), (s * .14, hy + .55, -.72)), ((s * .29, hy + .52, -.5), (s * .45, hy + .62, -.38)),
                           ((s * .35, hy + .74, -.55), (s * .25, hy + .92, -.7)), ((s * .35, hy + .75, -.55), (s * .52, hy + .9, -.5))]:
                mid = (V(a) + V(b)) * .5 + V(0, .05, 0)
                m.add('head', tube([a, mid, b], .018, .006, ac, n=2, zone=Z_BONE))
    if horse:
        m.add('head', organic([ell((0, hy + .05, -.55), (.03, .14, .1), hexc('#c8d8c8'))], res=0.012, tris=200, disp=[('CLOUDS', .02, .02)]))
    # legs
    for pn in ('legFL', 'legFR', 'legBL', 'legBR'):
        p = V(m.piv[pn]); s = -1 if pn.endswith('L') else 1; front = pn.startswith('legF')
        r = .055 if not horse else .05
        if front:
            el_ = p + V(0, -.16, .02); wr = p + V(0, -.34, -.01)
            Lg = [ball(p + V(0, .1, 0), .075, sk), seg(p + V(0, .08, 0), el_, r, sk, r2=r * .75), seg(el_, wr, r * .7, dk, r2=r * .55),
                  ell(wr + V(0, -.03, -.03), (.042, .03, .055), dk)]
        else:
            hk = p + V(0, -.2, .07); mt = p + V(0, -.36, .03)
            Lg = [ell(p + V(0, -.01, -.01), (.075, .14, .1), sk), seg(p + V(0, -.05, 0), hk, r * .85, sk, r2=r * .6), seg(hk, mt, r * .55, dk, r2=r * .5),
                  ell(mt + V(0, -.01, -.03), (.042, .03, .055), dk)]
        if horse:
            Lg[-1] = lathe_hoof = ell(Lg[-1]['c'], (.045, .035, .05), BLACK)
        m.add(pn, organic(Lg, res=0.013, tris=450, disp=furd, gloss=0.1))
        if not horse and not rat:
            for k in range(3):
                b = (Lg[-1]['c'] + V((k - 1) * .022, -.01, -.045))
                m.add(pn, cone_shell(b, b + V(0, -.02, -.03), .007, dark(IVORY, .3)))
    # tail
    tp = V(m.piv['tail'])
    if rat:
        m.add('tail', tube([tp, tp + V(0, -.04, .15), tp + V(.05, -.12, .35), tp + V(-.05, -.2, .55), tp + V(0, -.22, .75)], .03, .006, hexc('#b08078'), gloss=.4,
                           painter=lambda p, n, c: dark(c, .3) if math.sin(p.z * 120) > .5 else c))
    elif horse:
        m.add('tail', organic([seg(tp, tp + V(0, -.15, .2), .05, hexc('#c8d8c8')), seg(tp + V(0, -.15, .2), tp + V(0, -.45, .25), .06, hexc('#c8d8c8'), r2=.02)],
                              res=0.012, tris=300, disp=[('CLOUDS', .02, .02)], stretch=(.25, 3, .25)))
    elif deer:
        m.add('tail', organic([ell(tp + V(0, .0, .05), (.05, .06, .05), light(sk, .3))], res=0.012, tris=100))
    else:
        m.add('tail', organic([seg(tp, tp + V(0, -.05, .18), .05, sk), seg(tp + V(0, -.05, .18), tp + V(0, -.18, .4), .07, sk, r2=.03),
                               ball(tp + V(0, -.2, .45), .03, light(sk, .2))], res=0.014, tris=400, disp=furd))
    return m

# ================================================================== FLOATER
FPIV = dict(body=(0, 1.2, 0), armL=(-.28, 1.5, 0), armR=(.28, 1.5, 0), wingL=(-.15, 1.5, .1), wingR=(.15, 1.5, .1))

def floater(d, name):
    m = Model(FPIV)
    sk = hexc(d.get('skin', '#aabbcc')); cl = hexc(d.get('cloth', '#667788')); ec = hexc(d.get('eyes', '#ffffff'))
    if d.get('shade'): sk = (0.02, 0.02, 0.03); cl = sk
    harpy = name == 'harpy'
    Bd = [ell((0, 1.47, 0), (.16, .19, .11), cl if not harpy else sk), ell((0, 1.17, .01), (.19, .24, .15), cl),
          ell((0, .87, .04), (.15, .25, .12), cl), ell((0, .58, .08), (.07, .2, .06), cl), seg((0, 1.55, 0), (0, 1.7, -.01), .045, sk)]
    if harpy:
        Bd = [ell((0, 1.45, 0), (.15, .18, .11), sk), ell((0, 1.2, .02), (.17, .18, .14), cl), ell((0, 1.0, .06), (.14, .14, .14), cl),
              seg((0, 1.55, 0), (0, 1.7, -.01), .045, sk)]
        for s in (-1, 1):
            Bd += [seg((s * .07, 1.0, .02), (s * .08, .75, -.04), .05, cl), seg((s * .08, .75, -.04), (s * .08, .6, .0), .025, hexc('#c8a040'))]
    disp = [('CLOUDS', 0.06, 0.03)] if not harpy else [('VORONOI', 0.02, 0.015)]
    m.add('body', organic(Bd, res=0.018, tris=1300, disp=disp, stretch=(0.4, 2.5, 0.4) if not harpy else None, gloss=0.2,
                          painter=lambda p, n, c: dark(c, .4) if p.y < .75 else c))
    if not harpy:   # tattered trailing robe strips
        rnd = random.Random(len(name))
        for i in range(7):
            a = i / 7 * math.tau; ca, sa = math.cos(a), math.sin(a)
            pts = [(ca * .13, 1.0, sa * .1 + .03), (ca * .16, .78, sa * .13 + .06), (ca * .13 + rnd.uniform(-.04, .04), .55, sa * .12 + .1), (ca * .08, .35 + rnd.uniform(0, .1), sa * .08 + .16)]
            m.add('body', tube(pts, .04, .008, dark(cl, .15), n=2, disp=[('CLOUDS', .05, .01)]))
    H = [ell((0, 1.78, 0), (.105, .125, .12), sk), ell((0, 1.7, -.04), (.07, .05, .06), sk)]
    for s in (-1, 1): H.append(ball((s * .04, 1.79, -.11), .026, None, neg=True))
    m.add('body', organic(H, res=0.011, tris=700, disp=[('CLOUDS', .04, .006)], gloss=0.2))
    eyes(m, 'body', (-.04, 1.79, -.1), (.04, 1.79, -.1), .02, ec)
    if d.get('hair'):
        hc = hexc(d['hair'])
        m.add('body', organic([ell((0, 1.82, .03), (.12, .12, .13), hc), ell((0, 1.6, .09), (.12, .25, .06), hc), ell((0, 1.4, .11), (.09, .2, .04), hc),
                               ell((0, 1.75, -.11), (.13, .13, .09), None, neg=True)], res=0.012, tris=600, disp=[('CLOUDS', .012, .012)], stretch=(.25, 3, .25), gloss=.3))
    if d.get('shade') or name == 'unlit':
        m.add('body', organic([ell((0, 1.8, .02), (.16, .17, .17), cl), ell((0, 1.62, .05), (.2, .1, .16), cl), ell((0, 1.76, -.15), (.1, .13, .12), None, neg=True)],
                              res=0.014, tris=500, disp=[('CLOUDS', .05, .02)]))
    for side, pn in ((-1, 'armL'), (1, 'armR')):
        ap = V(m.piv[pn])
        el_ = ap + V(side * .03, -.28, -.02); wr = ap + V(side * .03, -.56, -.05)
        A = [ball(ap, .055, cl if not harpy else sk), seg(ap, el_, .04, sk if harpy else cl, r2=.032), seg(el_, wr, .03, sk, r2=.02), ell(wr + V(0, -.05, 0), (.025, .05, .03), sk)]
        if not harpy: A.append(seg(ap + V(0, -.1, 0), el_ + V(0, -.05, .03), .06, cl, r2=.07))
        m.add(pn, organic(A, res=0.013, tris=400, disp=[('CLOUDS', .05, .01)]))
        for k in range(3):
            b = wr + V((k - 1) * .016, -.09, -.01)
            m.add(pn, cone_shell(b, b + V(0, -.07, -.02), .007, IVORY))
    if d.get('wings'):
        wc = dark(cl, .2)
        for side, pn in ((-1, 'wingL'), (1, 'wingR')):
            wp = V(m.piv[pn])
            # feathered wing: layered feather blades
            for row, (L, y0, n) in enumerate([(1.0, 0.0, 7), (.75, -.06, 6), (.5, -.1, 5)]):
                for k in range(n):
                    t = k / (n - 1)
                    base = wp + V(side * (.05 + t * .8 * L), .1 * (1 - t) - row * .04, .02 + row * .01)
                    ln = .28 + .1 * (1 - abs(t - .6))
                    v, f = extrude_profile([(0, 0), (.035, -.05), (.03, -ln * .8), (0, -ln), (-.02, -ln * .7), (-.03, -.05)], .008)
                    q = rot(rz=side * (0.2 + t * 0.6))
                    v, f = xform((v, f), m=q, t=base)
                    m.add(pn, hard(v, f, mix(wc, sk, .3 * row), smooth_angle=0.8, gloss=.1))
            m.add(pn, tube([wp, wp + V(side * .3, .15, .02), wp + V(side * .7, .2, .03), wp + V(side * .85, .05, .03)], .035, .01, wc, n=2))
    return m

# ================================================================== BLOB
def blob(d, name):
    tall = d.get('tall', False)
    piv = {'body': (0, 0, 0)}
    for i in range(6):
        a = i / 6 * math.tau; piv['tent%d' % i] = (math.cos(a) * .6, .3, math.sin(a) * .6)
    piv['maw'] = (0, .55, -.78)
    m = Model(piv)
    sk = hexc(d.get('skin', '#884455')); ec = hexc(d.get('eyes', '#ffe0a0'))
    rnd = random.Random(len(name) * 7)
    coffin = name == 'blood_coffin'
    if coffin:
        wood = hexc('#3a2218')
        prof = [(-.28, 0), (.28, 0), (.4, 1.3), (.3, 2.3), (-.3, 2.3), (-.4, 1.3)]
        v, f = extrude_profile(prof, .45)
        m.add('body', hard(v, f, wood, bevel=0.02, disp=[('CLOUDS', .06, .008)], smooth_angle=.6, gloss=.2,
                           painter=lambda p, n, c: (dark(c, .4) if math.sin(p.y * 22) > .85 else c) if abs(n.z) < .5 else (hexc('#5a0a14') if noise.noise(p * 4) > .1 and n.z < 0 else c)))
        lumps = [ell((0, 1.2, -.24), (.26, .7, .08), sk)] + [ball((rnd.uniform(-.22, .22), rnd.uniform(.3, 2.0), -.25), rnd.uniform(.06, .12), dark(sk, rnd.uniform(0, .3))) for _ in range(10)]
        m.add('body', organic(lumps, res=0.02, tris=900, disp=[('CLOUDS', .05, .02)], gloss=.7))
        eyes(m, 'body', (-.1, 1.7, -.33), (.12, 1.45, -.34), .05, ec)
    else:
        H = 1.4 if not tall else 2.6; cy = .7 if not tall else 1.2
        els = [ell((0, cy, 0), (.8, H / 2, .8), sk)]
        for i in range(14):
            a = rnd.uniform(0, math.tau); y = rnd.uniform(.25, H * .9)
            rr = .8 * math.sqrt(max(0.05, 1 - ((y - cy) / (H / 2)) ** 2))
            els.append(ball((math.cos(a) * rr * .85, y, math.sin(a) * rr * .85), rnd.uniform(.18, .32), dark(sk, rnd.uniform(-.1, .25))))
        def bpaint(p, n, c):
            v = noise.noise(p * 3.5)
            if v > .35: c = light(c, .15)
            if math.sin(p.x * 9 + noise.noise(p * 2) * 6) > .93: c = dark(c, .45)
            return c
        big = d.get('scale', 1) > 2   # bosses are seen 4-5x life size: finer polygonisation, more tris, extra smoothing
        m.add('body', organic(els, res=0.018 if big else 0.03, tris=4800 if big else 2200, smooth_iter=2 if big else 1,
                              disp=[('CLOUDS', .15, .05), ('VORONOI', .06, .02)] if not big else [('CLOUDS', .15, .05), ('CLOUDS', .07, .018)], painter=bpaint, gloss=.25))
        for i in range(3):
            c = (-.4 + i * .4, 1.0 + (i % 2) * .25, -.72 - (.06 if tall else 0))
            v, f = uvsphere(.13, c, seg=12, rings=8)
            m.add('body', hard(v, f, ec, mat='glow', smooth_angle=None))
            v, f = uvsphere(.05, (c[0], c[1], c[2] - .11), seg=8, rings=5, sc=(1, 1.6, .6))
            m.add('body', hard(v, f, BLACK, smooth_angle=None, gloss=1.0))
            m.add('body', organic([ell((c[0], c[1] + .1, c[2] + .02), (.17, .07, .09), dark(sk, .2)), ell((c[0], c[1] - .1, c[2] + .02), (.16, .06, .09), dark(sk, .2))], res=0.02, tris=200, gloss=.6))
        if name == 'spore_choir':
            for i in range(7):
                a = rnd.uniform(0, math.tau); r_ = rnd.uniform(.1, .6)
                base = V(math.cos(a) * r_, H * .85 + .1 - r_ * .3, math.sin(a) * r_)
                top = base + V(0, rnd.uniform(.2, .45), 0)
                m.add('body', tube([base, top], .05, .035, hexc('#c8b8a0'), n=1))
                v, f = lathe([(0, 0), (.16, .02), (.15, .07), (.08, .12), (0, .13)], 9)
                m.add('body', hard(*xform((v, f), t=top), col=hexc('#e0ff80') if i % 2 else hexc('#a070b0'), mat='glow' if i % 2 else 'body', smooth_angle=None, gloss=.4))
    for i in range(6):
        pn = 'tent%d' % i; p = V(piv[pn]); a = i / 6 * math.tau; ca, sa = math.cos(a), math.sin(a)
        if coffin:
            p = V(ca * .3, .2, sa * .25)
        pts = [p, p + V(ca * .2, .2, sa * .2), p + V(ca * .45, .25, sa * .45), p + V(ca * .65, .05, sa * .65), p + V(ca * .8, -.25, sa * .8)]
        m.add(pn, tube(pts, .13 if not coffin else .06, .02, dark(sk, .15), gloss=.6, disp=[('CLOUDS', .05, .01)],
                       painter=lambda p_, n, c: light(c, .25) if n.y < -.3 else c))
    if d.get('maw'):
        mp = V(piv['maw'])
        lips = [ell(mp + V(0, 0, .06), (.46, .34, .12), hexc('#1a0206'))]
        for k in range(14):
            a_ = k / 14 * math.tau
            lips.append(ball(mp + V(math.cos(a_) * .46, math.sin(a_) * .34, -.02), .09, dark(sk, .25)))
        m.add('maw', organic(lips, res=0.02, tris=700, disp=[('CLOUDS', .05, .01)], gloss=.5,
                             painter=lambda p_, n, c: hexc('#3a0410') if (p_ - mp).z > .02 else c))
        for k in range(16):
            a_ = k / 16 * math.tau; ca, sa = math.cos(a_), math.sin(a_)
            b = mp + V(ca * .4, sa * .29, -.04)
            m.add('maw', cone_shell(b, b + V(-ca * .17, -sa * .14, .02), .045, IVORY, gloss=.5))
        m.add('maw', organic([seg(mp + V(0, -.15, .1), mp + V(0, -.2, -.1), .12, hexc('#7a1828'), flat=.45)], res=0.02, tris=200, gloss=.8))
    return m

# ================================================================== SWARM (bat), MIMIC
def bat(d, name):
    m = Model(dict(bat=(0, 0, 0), bat_wl=(-.04, 0, 0), bat_wr=(.04, 0, 0)))
    sk = hexc(d.get('skin', '#201820')); ec = hexc(d.get('eyes', '#ff2020'))
    m.add('bat', organic([ell((0, 0, .01), (.045, .045, .065), sk), ell((0, .025, -.05), (.032, .03, .03), sk)] +
                         [ell((s * .018, .065, -.045), (.01, .025, .008), sk) for s in (-1, 1)], res=0.006, tris=300, disp=[('VORONOI', .01, .004)]))
    eyes(m, 'bat', (-.012, .03, -.075), (.012, .03, -.075), .007, ec)
    m.add('bat', cone_shell((-.006, .008, -.074), (-.006, -.008, -.075), .003, IVORY))
    m.add('bat', cone_shell((.006, .008, -.074), (.006, -.008, -.075), .003, IVORY))
    for side, pn in ((-1, 'bat_wl'), (1, 'bat_wr')):
        pts = [(0, .02), (.06, .05), (.16, .07), (.27, .03), (.24, -.03), (.19, -.0), (.15, -.06), (.1, -.02), (.05, -.07), (0, -.03)]
        v, f = extrude_profile(pts, .004)
        v = [(side * (x + .03), y, z + x * .1) for x, y, z in v]
        m.add(pn, hard(v, f, mix(sk, hexc('#5a2a30'), .3), smooth_angle=0.6, gloss=.3))
        m.add(pn, tube([(side * .03, .02, 0), (side * .15, .07, .012), (side * .29, .03, .03)], .007, .002, dark(sk, .2), n=2, subsurf=1))
    return m

def mimic(d, name):
    m = Model(dict(body=(0, 0, 0), lid=(0, .5, .32)))
    wood = hexc('#5a3a1a'); band = hexc('#5a5650')
    def wp(p, n, c):
        if abs(n.y) < .7 and math.sin(p.y * 38) > .88: return dark(c, .45)
        if abs(n.y) > .7 and math.sin(p.x * 30) > .9: return dark(c, .45)
        return c
    v, f = box(1.0, .5, .65, (0, .25, 0))
    m.add('body', hard(v, f, wood, bevel=0.025, disp=[('CLOUDS', .08, .01)], painter=wp, gloss=.15, smooth_angle=.6))
    for x in (-.38, .38):
        v, f = box(.07, .52, .67, (x, .25, 0)); m.add('body', hard(v, f, band, mat='metal', bevel=0.01, gloss=.6, disp=[('CLOUDS', .03, .003)]))
    v, f = box(1.02, .07, .67, (0, .08, 0)); m.add('body', hard(v, f, band, mat='metal', bevel=0.01, gloss=.6))
    v, f = box(1.0, .18, .65, (0, .59, 0))
    m.add('lid', hard(v, f, light(wood, .05), bevel=0.03, subsurf=0, disp=[('CLOUDS', .08, .01)], painter=wp, gloss=.15, smooth_angle=.6))
    for x in (-.38, .38):
        v, f = box(.07, .2, .67, (x, .59, 0)); m.add('lid', hard(v, f, band, mat='metal', bevel=0.01, gloss=.6))
    v, f = box(.12, .13, .05, (0, .52, -.335)); m.add('lid', hard(v, f, BRASS, mat='metal', bevel=0.01, gloss=.8))
    for i in range(9):
        x = -.4 + i * .1
        m.add('lid', cone_shell((x, .51, -.29), (x, .4, -.3), .035, IVORY, gloss=.6))
        m.add('body', cone_shell((x, .49, -.29), (x, .6, -.3), .03, IVORY, gloss=.6))
    m.add('body', organic([seg((0, .4, .1), (0, .5, -.25), .1, hexc('#8a2030'), flat=.4), ell((0, .42, 0), (.4, .06, .25), hexc('#4a0810'))], res=0.02, tris=300, gloss=.9))
    eyes(m, 'body', (-.2, .45, -.12), (.2, .45, -.12), .05, hexc(d.get('eyes', '#ff2020')))
    return m

# ================================================================== WEAPONS (hand local: grip at origin, blade along +Y)
def weapon_shells(vis):
    S = []
    def grip(y0=-.12, y1=.12, r=.022, col=LEATHER):
        v, f = lathe([(r, y0), (r * 1.1, (y0 + y1) / 2), (r, y1)], 8)
        S.append(hard(v, f, col, smooth_angle=None, disp=[('CLOUDS', .01, .002)], painter=lambda p, n, c: dark(c, .35) if math.sin(p.y * 160) > .5 else c))
    def pole(y0, y1, r=.022, col=WOOD):
        v, f = lathe([(r, y0), (r * 1.05, (y0 + y1) / 2), (r * .95, y1)], 8)
        S.append(hard(v, f, col, smooth_angle=None, disp=[('CLOUDS', .02, .002)], painter=lambda p, n, c: dark(c, .25) if noise.noise(V(0, p.y * 30, 0) + p * 3) > .3 else c))
    if vis == 'club':   # Samson's jawbone
        pts = [(0, -.12, 0), (0, .1, 0), (.02, .3, -.02), (.06, .5, -.03), (.03, .62, .02), (-.02, .66, .07)]
        S.append(tube(pts, .035, .045, BONE, gloss=.3, painter=lambda p, n, c: dark(c, .25 * max(0, noise.noise(p * 15)))))
        for k in range(6):
            b = V(.01 + k * .008, .32 + k * .055, -.05)
            S.append(cone_shell(b, b + V(.005, .01, -.05), .012, IVORY, gloss=.4))
        S.append(organic([ell((-.03, .62, .05), (.05, .07, .04), BONE)], res=0.01, tris=150))
        grip(-.12, .1, .028, LEATHER)
    elif vis in ('sword', 'greatsword'):
        L = .95 if vis == 'sword' else 1.4; wd = .045 if vis == 'sword' else .07
        prof = [(-wd, .16), (wd, .16), (wd * .9, .16 + L * .8), (0, .16 + L), (-wd * .9, .16 + L * .8)]
        v, f = extrude_profile(prof, .012)
        S.append(hard(v, f, lambda p, n: STEEL if abs(p.x) > .008 else dark(STEEL, .3), mat='metal', bevel=0.004, smooth_angle=.5, gloss=.9,
                      painter=lambda p, n, c: dark(c, .3 * max(0, noise.noise(p * 12)))))
        v, f = box(.26 if vis == 'sword' else .36, .04, .045, (0, .14, 0)); S.append(hard(v, f, IRON, mat='metal', bevel=0.012, gloss=.6))
        grip(-.12 if vis == 'sword' else -.24, .12, .022)
        S.append(hard(*uvsphere(.035, (0, -.15 if vis == 'sword' else -.27, 0)), col=IRON, mat='metal', smooth_angle=None, gloss=.6))
    elif vis == 'maul':
        pole(-.25, .9, .028)
        v, f = box(.22, .26, .44, (0, .85, 0)); S.append(hard(v, f, hexc('#6a6a68'), bevel=0.04, disp=[('VORONOI', .05, .02)], smooth_angle=.7, gloss=.2))
        v, f = box(.24, .06, .46, (0, .85, 0)); S.append(hard(v, f, IRON, mat='metal', bevel=0.01, gloss=.6))
    elif vis == 'gate':
        pole(-.3, 1.1, .035)
        v, f = box(.8, .9, .1, (0, 1.15, 0))
        S.append(hard(v, f, hexc('#5a4630'), bevel=0.02, disp=[('CLOUDS', .05, .01)], smooth_angle=.6, gloss=.1, painter=lambda p, n, c: dark(c, .45) if math.sin(p.x * 30) > .85 else c))
        for y in (.85, 1.45):
            v, f = box(.84, .07, .12, (0, y, 0)); S.append(hard(v, f, IRON, mat='metal', bevel=0.01, gloss=.5))
    elif vis in ('staff', 'rod'):
        pts = [(0, -.5, 0), (.01, 0, 0), (-.01, .6, .01), (.02, 1.15, 0), (0, 1.3, .0)]
        S.append(tube(pts, .025, .03, WOOD if vis == 'staff' else hexc('#3a3a40'), gloss=.2, painter=lambda p, n, c: dark(c, .3) if noise.noise(p * 25) > .3 else c))
        if vis == 'staff':
            for k in range(4):
                a = k / 4 * math.tau
                S.append(tube([(0, 1.22, 0), (math.cos(a) * .07, 1.32, math.sin(a) * .07), (math.cos(a) * .04, 1.44, math.sin(a) * .04)], .014, .006, WOOD, n=2))
            S.append(hard(*uvsphere(.06, (0, 1.36, 0)), col=hexc('#ff8030'), mat='glow', smooth_angle=None))
        else:
            S.append(hard(*uvsphere(.07, (0, 1.36, 0)), col=hexc('#90c8ff'), mat='glow', smooth_angle=None))
            v, f = lathe([(.03, 1.25), (.06, 1.29), (.02, 1.3)], 10); S.append(hard(v, f, BRASS, mat='metal', smooth_angle=None, gloss=.8))
        grip(-.1, .1, .028)
    elif vis == 'cross':
        v, f = merge(box(.045, .6, .04, (0, .25, 0)), box(.28, .045, .04, (0, .42, 0)))
        S.append(hard(v, f, hexc('#8a8c90'), mat='metal', bevel=0.008, gloss=.7, disp=[('CLOUDS', .03, .002)], painter=lambda p, n, c: dark(c, .4) if noise.noise(p * 20) > .3 else c))
        S.append(hard(*uvsphere(.03, (0, .42, -.025)), col=hexc('#c02020'), mat='glow', smooth_angle=None))
        for e in (.55, ):
            S.append(hard(*uvsphere(.028, (0, e, 0)), col=hexc('#8a8c90'), mat='metal', smooth_angle=None, gloss=.7))
    elif vis == 'mace':
        pole(-.15, .55, .022, IRON)
        v, f = lathe([(0, .5), (.08, .56), (.1, .66), (.08, .76), (0, .8)], 12)
        S.append(hard(v, f, STEEL, mat='metal', smooth_angle=None, gloss=.8, painter=lambda p, n, c: dark(c, .3) if math.sin(math.atan2(p.x, p.z) * 8) > .7 else c))
    elif vis == 'sling':
        S.append(tube([(0, -.05, 0), (0, .15, .02), (.02, .3, -.02), (0, .38, 0)], .01, .008, ROPE, n=3))
        S.append(organic([ell((0, .42, 0), (.045, .03, .05), LEATHER)], res=0.008, tris=150))
        S.append(hard(*uvsphere(.03, (0, .44, 0)), col=hexc('#8a8a84'), smooth_angle=None))
    elif vis == 'crossbow':
        v, f = box(.06, .5, .07, (0, .18, 0)); S.append(hard(v, f, WOOD, bevel=0.015, gloss=.2))
        pts = [(-.28, .38, .03), (-.15, .43, 0), (0, .44, 0), (.15, .43, 0), (.28, .38, .03)]
        S.append(tube(pts, .016, .016, IRON, mat='metal', n=2, gloss=.6))
        S.append(tube([(-.28, .38, .03), (0, .3, .02), (.28, .38, .03)], .004, .004, LINEN, n=1, subsurf=0))
        v, f = box(.012, .4, .012, (0, .3, -.04)); S.append(hard(v, f, DWOOD))
    elif vis == 'pistol':
        v, f = lathe([(.022, 0), (.022, .36), (.026, .37), (.026, .4)], 10); S.append(hard(v, f, IRON, mat='metal', smooth_angle=None, gloss=.7))
        v, f = box(.05, .2, .07, (0, -.05, .06)); S.append(hard(*xform((v, f), m=rot(rx=.5), t=(0, 0, 0)), col=WOOD, bevel=0.015, gloss=.25))
        v, f = box(.04, .1, .06, (0, .03, .02)); S.append(hard(v, f, BRASS, mat='metal', bevel=0.006, gloss=.7))
    elif vis == 'musket':
        v, f = lathe([(.018, 0), (.018, 1.05), (.022, 1.07)], 10); S.append(hard(v, f, IRON, mat='metal', smooth_angle=None, gloss=.7))
        v, f = box(.06, .55, .08, (0, -.12, .03)); S.append(hard(v, f, WOOD, bevel=0.02, subsurf=1, gloss=.25))
    elif vis in ('scythe', 'sickle'):
        L = 1.9 if vis == 'scythe' else .45
        if vis == 'scythe':
            S.append(tube([(0, -.55, 0), (.02, .2, 0), (-.02, .8, 0), (.0, 1.35, 0)], .022, .02, DWOOD, gloss=.2))
            top = V(0, 1.32, 0); bl = .75
        else:
            grip(-.1, .12, .022, WOOD); top = V(0, .12, 0); bl = .38
        outer = []; inner = []
        for i in range(12):
            t = i / 11
            x = -t * bl; y = top.y + .03 - t * t * bl * .38 + math.sin(t * math.pi) * bl * .06
            wd = (.12 if vis == 'scythe' else .07) * (1 - t) ** .8 + .004
            outer.append((x, y)); inner.append((x + wd * .15, y - wd))
        prof = outer + list(reversed(inner))
        v, f = extrude_profile(prof, .012)
        S.append(hard(v, f, lambda p, n: STEEL, mat='metal', smooth_angle=.6, gloss=.9, bevel=.003,
                      painter=lambda p, n, c: light(c, .35) if n.y < -.5 else dark(c, .35 * max(0, noise.noise(p * 10)))))
        v, f = box(.06, .06, .05, (0, top.y, 0)); S.append(hard(v, f, IRON, mat='metal', bevel=0.01, gloss=.5))
    elif vis == 'bow':
        pts = [(0, -.5, .1), (0, -.25, .02), (0, 0, 0), (0, .25, .02), (0, .5, .1)]
        S.append(tube(pts, .02, .02, hexc('#1a1a1e'), n=3, gloss=.3))
        S.append(tube([(0, -.5, .1), (0, 0, .14), (0, .5, .1)], .003, .003, LINEN, n=1, subsurf=0))
    elif vis == 'shovel':
        pole(-.3, .85, .022)
        v, f = extrude_profile([(-.1, 0), (.1, 0), (.1, .22), (0, .3), (-.1, .22)], .012)
        S.append(hard(*xform((v, f), t=(0, .8, 0)), col=IRON, mat='metal', bevel=0.004, gloss=.5, painter=lambda p, n, c: mix(c, hexc('#6a4030'), .6) if noise.noise(p * 14) > .1 else c))
    elif vis == 'axe':
        pole(-.25, .75, .022)
        v, f = extrude_profile([(0, -.04), (.08, -.06), (.2, -.12), (.22, .0), (.2, .12), (.08, .06), (0, .05)], .02)
        S.append(hard(*xform((v, f), t=(0, .66, 0)), col=hexc('#7a7e84'), mat='metal', bevel=0.005, gloss=.6, painter=lambda p, n, c: light(c, .3) if p.x > .19 else dark(c, .3 * max(0, noise.noise(p * 12)))))
    else:
        pole(-.1, .7, .025)
    return S

def offhand_shells(vis):
    S = []
    if vis == 'shield_round':   # offhand root rotated +90deg Y and shifted; model in root space (face toward -Z)
        v, f = lathe([(0, .03), (.33, .0), (.35, -.03), (.32, -.05), (0, -.02)], 24)
        S.append(hard(*xform((v, f), m=rot(rx=math.pi / 2), t=(0, -.1, -.1)), col=hexc('#6a4a2a'), smooth_angle=.5, disp=[('CLOUDS', .05, .006)], gloss=.15,
                      painter=lambda p, n, c: dark(c, .4) if math.sin(p.x * 28) > .85 else c))
        v, f = lathe([(.345, .0), (.36, -.02), (.345, -.045)], 24)
        S.append(hard(*xform((v, f), m=rot(rx=math.pi / 2), t=(0, -.1, -.1)), col=IRON, mat='metal', smooth_angle=None, gloss=.6))
        v, f = lathe([(0, .02), (.08, .0), (.09, -.02), (0, -.04)], 12)
        S.append(hard(*xform((v, f), m=rot(rx=-math.pi / 2), t=(0, -.1, -.15)), col=STEEL, mat='metal', smooth_angle=None, gloss=.8))
    elif vis == 'shield_tower':
        v, f = box(.6, 1.1, .07, (0, -.1, -.1)); S.append(hard(v, f, hexc('#5a5e66'), mat='metal', bevel=0.03, subsurf=1, gloss=.5))
        v, f = box(.09, 1.0, .09, (0, -.1, -.14)); S.append(hard(v, f, BRASS, mat='metal', bevel=0.01, gloss=.7))
    elif vis in ('lantern', 'torch'):
        v, f = lathe([(.022, -.1), (.025, .3)], 8); S.append(hard(v, f, DWOOD, smooth_angle=None))
        v, f = lathe([(.03, .28), (.06, .35), (.07, .45), (.03, .5)], 10)
        S.append(hard(v, f, hexc('#ffb040'), mat='glow', smooth_angle=None, disp=[('CLOUDS', .03, .02)]))
    elif vis == 'book':
        v, f = box(.24, .045, .32, (0, -.05, -.1)); S.append(hard(v, f, hexc('#4a1414'), bevel=0.01, gloss=.2))
        v, f = box(.22, .035, .3, (.012, -.05, -.1)); S.append(hard(v, f, LINEN, bevel=0.003))
        v, f = box(.04, .05, .04, (0, -.05, -.2)); S.append(hard(v, f, BRASS, mat='metal', gloss=.8))
    elif vis == 'spyglass':
        v, f = lathe([(.03, 0), (.03, .14), (.036, .15), (.036, .26), (.042, .27), (.042, .42)], 12)
        S.append(hard(*xform((v, f), m=rot(rx=-math.pi / 2), t=(0, -.05, .0)), col=BRASS, mat='metal', smooth_angle=.5, gloss=.85))
    elif vis == 'rosary':
        for i in range(9):
            S.append(hard(*uvsphere(.022, (0.015 * math.sin(i), -.05 - i * .04, .02 * math.sin(i * 1.3))), col=hexc('#3a2a20'), smooth_angle=None, gloss=.6))
        v, f = merge(box(.025, .11, .012, (0, -.44, 0)), box(.07, .022, .012, (0, -.42, 0)))
        S.append(hard(v, f, STEEL, mat='metal', bevel=0.003, gloss=.8))
    elif vis == 'scales':
        v, f = lathe([(.012, -.1), (.012, .32)], 6); S.append(hard(v, f, BRASS, mat='metal', smooth_angle=None, gloss=.8))
        v, f = box(.42, .02, .02, (0, .3, 0)); S.append(hard(v, f, BRASS, mat='metal', gloss=.8))
        for x, y in ((-.2, .1), (.2, .18)):
            v, f = lathe([(0, 0), (.07, .02), (.075, .035)], 12); S.append(hard(*xform((v, f), t=(x, y, 0)), col=BRASS, mat='metal', smooth_angle=None, gloss=.8))
    return S

def export_simple(name, node, shells, ao=0.08):
    m = Model({node: (0, 0, 0)}); [m.add(node, s) for s in shells]
    return export(m, name, height=1.0, ao_dist=ao, floor_ao=False)

# ================================================================== equipment overlays (tinted in-engine: vertex colour is near-white detail)
def eq_shells(slot, fam):
    W = (0.92, 0.92, 0.92); w = 0.5
    if fam == 'plate': W = (0.7, 0.7, 0.71)      # v1.0.2: tinted steel no longer glares white under the lantern
    if fam == 'mail': W = (0.78, 0.78, 0.78)
    m = Model(hum_piv(w), {'cloth': Z_CLOTH, 'hide': Z_LEATHER, 'mail': Z_METAL, 'plate': Z_METAL}[fam])
    def tex(p, n, c):
        if fam == 'mail' and math.sin(p.y * 260) * math.sin(p.x * 260 + p.z * 260) > .3: return dark(c, .35)
        if fam == 'hide' and noise.noise(p * 18) > .3: return dark(c, .25)
        if fam == 'cloth' and math.sin(p.y * 80) > .7: return dark(c, .15)
        return c
    mat = 'metal' if fam in ('mail', 'plate') else 'cloth'
    gl = {'cloth': .0, 'hide': .2, 'mail': .6, 'plate': .72}[fam]
    if slot == 'chest':
        E = [ell((0, 1.37, -.005), (w * .61, .185, .165), W), ell((0, 1.15, -.012), (w * .47, .145, .15), W), ell((0, 1.27, .025), (w * .55, .205, .145), W),
             ell((0, 1.0, 0), (w * .46, .085, .16), W), ell((0, 1.545, .02), (w * .48, .07, .115), W)]
        if fam == 'plate':
            E = [ell((0, 1.38, -.01), (w * .63, .19, .18), W), ell((0, 1.15, -.015), (w * .49, .14, .16), W), ell((0, 1.27, .025), (w * .57, .21, .15), W),
                 ell((0, 1.55, .02), (w * .5, .07, .12), W)]
        m.add('torso', organic(E, res=0.02, tris=900, disp=[('CLOUDS', .05, .006)] if fam != 'plate' else None, mat=mat, painter=tex, gloss=gl))
        if fam == 'plate':   # v1.0.2: gorget ring and a fauld of three riveted lames over the hips
            _band(m, 'torso', 1.6, .145, .13, .05, .1, dark(W, .05), mat=mat, gloss=gl, seg=18)
            for k in range(3):
                yb = 1.03 - k * .055; rx = w * .5 + .012 + k * .014; rz = .185 + k * .012
                _band(m, 'torso', yb, rx, rz, .058, .07, dark(W, .05 + .05 * k), mat=mat, gloss=gl, seg=22,
                      painter=lambda p, n, c, yb=yb: dark(c, .35) if p.y < yb - .022 else c)
                for s_ in (-1, 1):
                    m.add('torso', hard(*uvsphere(.009, (s_ * rx * .55, yb + .01, -rz * .86 - .012), seg=6, rings=4), col=dark(W, .35), mat=mat, smooth_angle=None, gloss=.9))
        if fam in ('mail', 'plate', 'hide'):
            for side, pn in ((-1, 'armL'), (1, 'armR')):
                ap = V(m.piv[pn])
                if fam == 'plate':   # v1.0.2: a pauldron of three overlapping lames with a rolled edge and a rivet
                    for k in range(3):
                        r = .13 - k * .014
                        v, f = lathe([(r, -.045), (r * .94, .02), (r * .5, .066), (0, .072)], 14, cap=False)
                        v, f = xform((v, f), m=rot(rz=-side * (0.5 + k * .16)), t=ap + V(side * (.03 + k * .012), .03 - k * .05, .0))
                        m.add(pn, hard(v, f, W if k == 0 else dark(W, .08 * k), mat=mat, solid=.008, smooth_angle=None, gloss=gl,
                                       painter=lambda p, n, c: light(c, .12) if n.y < -.55 else c))
                    m.add(pn, hard(*uvsphere(.012, ap + V(side * .11, .07, -.05)), col=dark(W, .3), mat=mat, smooth_angle=None, gloss=.9))
                else:
                    m.add(pn, organic([ell(ap + V(side * .01, -.02, 0), (.095, .08, .095), W)], res=0.016, tris=200, mat=mat, painter=tex, gloss=gl))
    elif slot == 'head':
        hy = HY
        if fam == 'cloth':
            E = [ell((0, hy + .015, .02), (.152, .162, .168), W), ell((0, 1.73, .04), (.18, .08, .16), W), ell((0, hy - .02, -.155), (.105, .13, .12), None, neg=True)]
            m.add('head', organic(E, res=0.014, tris=600, disp=[('CLOUDS', .05, .012)], mat=mat, gloss=gl, painter=lambda p, n, c: dark(c, .5) if (n.z > .2 and p.z < -.02) else c))
        elif fam == 'hide':
            E = [ell((0, hy + .04, .02), (.14, .12, .15), W), ell((0, hy - .05, .06), (.14, .1, .1), W), ell((0, hy - .03, -.15), (.13, .12, .11), None, neg=True)]
            m.add('head', organic(E, res=0.013, tris=500, disp=[('VORONOI', .02, .01)], mat=mat, painter=tex, gloss=gl))
        elif fam == 'mail':
            E = [ell((0, hy + .01, .015), (.142, .155, .155), W), ell((0, 1.73, .02), (.19, .08, .17), W), ell((0, hy - .03, -.15), (.09, .1, .11), None, neg=True)]
            m.add('head', organic(E, res=0.014, tris=600, mat=mat, painter=tex, gloss=gl))
        else:
            v, f = lathe(dyp([(.0, 1.74), (.15, 1.74), (.155, 1.8), (.15, 1.92), (.14, 1.98), (.1, 2.04), (0, 2.06)]), 18, cap=False)
            m.add('head', hard(v, f, W, mat=mat, solid=.01, smooth_angle=.8, gloss=gl))
            v, f = box(.22, .025, .05, (0, hy - .0, -.15)); m.add('head', hard(v, f, (0.05, 0.05, 0.05), bevel=.005))
            v, f = box(.03, .26, .26, (0, 2.04 + DY, .02)); m.add('head', hard(v, f, W, mat=mat, bevel=.01, gloss=gl))
    elif slot == 'hands':
        for side, pn in ((-1, 'armL'), (1, 'armR')):
            ap = V(m.piv[pn])
            E = [seg(ap + V(side * .02, -.5, -.01), ap + V(side * .02, -.62, -.01), .058, W, r2=.054), ell(ap + V(side * .02, -.63, -.012), (.048, .038, .06), W)]
            if fam in ('mail', 'plate'): E.append(seg(ap + V(side * .02, -.36, 0), ap + V(side * .02, -.55, -.01), .064, W))
            m.add(pn, organic(E, res=0.012, tris=240, mat=mat, painter=tex, gloss=gl))
            hand_shells(m, pn, side, ap, W, grip=(pn == 'armR'), inflate=.0035, mat=mat, gloss=gl)   # fingered glove over the fingered hand
    elif slot == 'feet':
        for side, pn in ((-1, 'legL'), (1, 'legR')):
            E = [ell((side * .12, .055, -.06), (.074, .065, .148), W), ball((side * .12, .075, .03), .068, W), seg((side * .12, .1, .012), (side * .122, .34, -.002), .07, W, r2=.08)]
            if fam in ('mail', 'plate'): E.append(seg((side * .122, .34, -.004), (side * .125, .5, -.018), .086, W))   # v1.0.2: covers the calf (no shin show-through)
            m.add(pn, organic(E, res=0.012, tris=320, mat=mat, painter=tex, gloss=gl))
    return m

# ================================================================== v0.6 relic weapons / off-hands (relicart): wp_<vis> / oh_<vis>
STONE = hexc('#6e665a'); BRONZE = hexc('#b08a40'); REDSTEEL = hexc('#7a2a24'); BLKIRON = hexc('#2a2a2e')
def relic_weapon_shells(vis):
    S = []
    def grip(y0=-.12, y1=.12, r=.022, col=LEATHER):
        v, f = lathe([(r, y0), (r * 1.1, (y0 + y1) / 2), (r, y1)], 8)
        S.append(hard(v, f, col, smooth_angle=None, disp=[('CLOUDS', .01, .002)], painter=lambda p, n, c: dark(c, .35) if math.sin(p.y * 160) > .5 else c))
    def pole(y0, y1, r=.022, col=WOOD):
        v, f = lathe([(r, y0), (r * 1.05, (y0 + y1) / 2), (r * .95, y1)], 8)
        S.append(hard(v, f, col, smooth_angle=None, disp=[('CLOUDS', .02, .002)], painter=lambda p, n, c: dark(c, .25) if noise.noise(V(0, p.y * 30, 0) + p * 3) > .3 else c))
    if vis == 'u_dagon_pillar':      # a broken drum of Dagon's temple column for a maul head
        pole(-.25, .92, .03, DWOOD)
        for y in (-.05, .3, .6):
            v, f = lathe([(.034, y), (.036, y + .04)], 8, cap=False); S.append(hard(v, f, BRONZE, mat='metal', solid=.004, smooth_angle=None, gloss=.7))
        prof = [(.0, -.27), (.17, -.27), (.17, -.23), (.145, -.21)] + [(.145, -.21 + k * .042) for k in range(1, 10)] + [(.145, .2), (.17, .22), (.17, .27), (0, .27)]
        v, f = lathe(prof, 24)
        vv = []
        for x, y, z in v:   # fluting on the shaft, the drum lying across the haft
            a = math.atan2(z, x); r = (x * x + z * z) ** .5
            if abs(y) < .2 and r > .1: k = 1.0 - .07 * max(0, math.cos(a * 12)) ** 2
            else: k = 1.0
            vv.append((x * k, y, z * k))
        vv = [(x, z + .88, y) for x, y, z in vv]
        def crack(p, n, c):
            k = noise.noise(p * 7)
            if abs(k) < .015: return hexc('#c87a3a')    # a seam of heat in the stone (shake-again)
            if abs(k - .3) < .02: return dark(c, .6)
            return dark(c, .25 * max(0, noise.noise(p * 20)))
        S.append(hard(vv, f, STONE, smooth_angle=.6, disp=[('VORONOI', .04, .008)], gloss=.0, painter=crack, zone=Z_WOOD))
        S.append(organic([ell((.05, .74, -.12), (.04, .03, .05), STONE), ell((-.06, .72, .1), (.035, .025, .04), STONE)], res=.01, tris=80, disp=[('VORONOI', .02, .01)], zone=Z_WOOD))
        S.append(hard(*xform(lathe([(.153, -.006), (.153, .006)], 20, cap=False), m=rot(rx=math.pi / 2), t=(0, .88, .06)), col=hexc('#ffa040'), mat='glow', solid=.004, smooth_angle=None))
    elif vis == 'u_gaza_doors':      # the city gate of Gaza, torn off its posts
        pole(-.3, 1.05, .04, DWOOD)
        v, f = box(.86, 1.0, .1, (0, 1.12, 0))
        S.append(hard(v, f, hexc('#5e4428'), bevel=.02, disp=[('CLOUDS', .05, .01)], smooth_angle=.6, gloss=.1,
                      painter=lambda p, n, c: dark(c, .5) if (math.sin(p.x * 22) > .9 or abs(p.x) < .012) else dark(c, .2 * max(0, noise.noise(p * 8)))))
        for y in (.75, 1.12, 1.5):
            v, f = box(.9, .075, .13, (0, y, 0)); S.append(hard(v, f, BRONZE, mat='metal', bevel=.012, gloss=.7, painter=lambda p, n, c: dark(c, .35 * max(0, noise.noise(p * 12)))))
            for x in (-.36, -.18, .18, .36):
                for z in (-.068, .068):
                    S.append(hard(*uvsphere(.018, (x, y, z), seg=6, rings=4), col=BRONZE, mat='metal', smooth_angle=None, gloss=.8))
        v, f = box(.012, .96, .104, (0, 1.12, 0)); S.append(hard(v, f, hexc('#ffb040'), mat='glow'))   # charged seam between the leaves
        for s_ in (-1, 1):   # torn hinge pins
            S.append(tube([(s_ * .44, .8, 0), (s_ * .5, .82, .01), (s_ * .53, .79, -.01)], .02, .012, IRON, n=2, mat='metal', tris=60, gloss=.5))
    elif vis == 'u_brook_sling':     # braided river reed, a pale stone from the brook
        for k in range(2):
            ph = k * math.pi
            pts = [(.008 * math.cos(ph + t * 9), -.05 + t * .43, .008 * math.sin(ph + t * 9) + .02 * math.sin(t * 3)) for t in [i / 8 for i in range(9)]]
            S.append(tube(pts, .008, .006, hexc('#8a9a5a') if k == 0 else hexc('#6a7a44'), n=2, tris=120, zone=Z_LEATHER))
        S.append(organic([ell((0, .43, 0), (.05, .032, .055), hexc('#5a6a3a'))], res=.008, tris=160, disp=[('CLOUDS', .02, .003)], painter=lambda p, n, c: dark(c, .3) if math.sin(p.x * 200) > .6 else c, zone=Z_LEATHER))
        S.append(hard(*uvsphere(.034, (0, .455, 0), seg=12, rings=8, sc=(1, .85, 1)), col=hexc('#e8f0ff'), mat='glow', smooth_angle=None))
        S.append(organic([ball((0, -.06, 0), .022, hexc('#6a7a44'))], res=.006, tris=60, zone=Z_LEATHER))
    elif vis == 'u_gideon_sword':    # inscribed fuller, a pitcher for a pommel with a flame in it
        L = .98; wd = .047
        prof = [(-wd, .16), (wd, .16), (wd * .92, .16 + L * .8), (0, .16 + L), (-wd * .92, .16 + L * .8)]
        v, f = extrude_profile(prof, .012)
        def rune(p, n, c):
            if abs(p.x) < .011 and .22 < p.y < .9:
                return hexc('#e0a040') if math.sin(p.y * 240) * math.sin(p.y * 37) > .35 else dark(STEEL, .55)
            return c
        S.append(hard(v, f, lambda p, n: STEEL if abs(p.x) > .008 else dark(STEEL, .3), mat='metal', bevel=.004, smooth_angle=.5, gloss=.9, painter=rune))
        v, f = extrude_profile([(-.15, -.01), (-.1, .02), (0, .03), (.1, .02), (.15, -.01), (.1, .0), (0, .0), (-.1, .0)], .045)
        S.append(hard(*xform((v, f), t=(0, .13, 0)), col=BRONZE, mat='metal', bevel=.006, gloss=.75))
        grip(-.12, .12, .022)
        v, f = lathe([(.0, -.26), (.03, -.25), (.045, -.21), (.04, -.17), (.024, -.145), (.03, -.13), (.0, -.13)], 12)
        S.append(hard(v, f, hexc('#8a4a2a'), smooth_angle=.7, gloss=.15, disp=[('CLOUDS', .03, .002)], zone=Z_BONE))
        S.append(cone_shell((0, -.27, 0), (0, -.33, 0), .018, hexc('#ff9030'), seg=6, mat='glow'))
    elif vis == 'u_horeb_staff':     # gnarled staff, a split rock crown, a small flame that does not consume
        pts = [(0, -.5, 0), (.02, -.1, .01), (-.015, .3, -.01), (.02, .75, .015), (-.01, 1.1, 0), (0, 1.22, 0)]
        S.append(tube(pts, .028, .034, WOOD, n=3, gloss=.15, disp=[('VORONOI', .03, .006)], painter=lambda p, n, c: dark(c, .35) if noise.noise(p * 18) > .25 else c, tris=300, zone=Z_WOOD))
        for y in (.45, .8):
            S.append(organic([ell((.03, y, 0), (.02, .03, .018), WOOD)], res=.008, tris=50, zone=Z_WOOD))
        for s_ in (-1, 1):
            S.append(organic([ell((s_ * .055, 1.3, 0), (.05, .09, .055), STONE, rot=(0, 0, -s_ * .25)), ell((s_ * .04, 1.22, .02), (.045, .04, .045), STONE)], res=.01, tris=180, disp=[('VORONOI', .04, .012)], zone=Z_WOOD))
        S.append(cone_shell((0, 1.28, 0), (0, 1.44, 0), .03, hexc('#ffb040'), seg=8, mat='glow'))
        S.append(hard(*uvsphere(.03, (0, 1.29, 0), seg=8, rings=5), col=hexc('#fff0b0'), mat='glow', smooth_angle=None))
        S.append(tube([(.028, .02, 0), (0, .06, -.03), (-.028, .1, 0)], .006, .006, LEATHER, n=2, tris=40, subsurf=0))
    elif vis == 'u_hyssop':          # an aspergillum whose head is a sprig of hyssop dripping light
        v, f = lathe([(.02, -.15), (.022, .4), (.03, .44), (.018, .5)], 10)
        S.append(hard(v, f, hexc('#c0c4c8'), mat='metal', smooth_angle=None, gloss=.85, painter=lambda p, n, c: dark(c, .4) if math.sin(p.y * 90) > .85 else c))
        rnd = random.Random(3)
        for k in range(14):
            a = rnd.uniform(0, math.tau); el = rnd.uniform(.2, 1.1)
            b = V(math.cos(a) * .015, .5 + rnd.uniform(0, .05), math.sin(a) * .015)
            d = V(math.cos(a) * math.sin(el), math.cos(el), math.sin(a) * math.sin(el)) * rnd.uniform(.09, .15)
            S.append(tube([b, b + d * .5 + V(0, .01, 0), b + d], .006, .003, hexc('#5a7a3a'), n=1, tris=24, subsurf=0, zone=Z_HAIR))
            S.append(organic([ell(b + d, (.012, .02, .012), hexc('#7a9a4a'))], res=.006, tris=24, zone=Z_HAIR))
        for k in range(5):
            a = k / 5 * math.tau
            S.append(hard(*uvsphere(.011, (math.cos(a) * .06, .48 - k % 2 * .03, math.sin(a) * .06), seg=6, rings=4, sc=(1, 1.4, 1)), col=hexc('#d8ecff'), mat='glow', smooth_angle=None))
        grip(-.15, .1, .026, hexc('#3a2a4a'))
    elif vis == 'u_lantern_musket':  # a hooded lantern lashed under the barrel
        v, f = lathe([(.018, 0), (.018, 1.05), (.022, 1.07)], 10); S.append(hard(v, f, IRON, mat='metal', smooth_angle=None, gloss=.7))
        v, f = box(.06, .55, .08, (0, -.12, .03)); S.append(hard(v, f, WOOD, bevel=.02, subsurf=1, gloss=.25))
        v, f = box(.075, .1, .07, (0, .62, .07)); S.append(hard(v, f, BRASS, mat='metal', bevel=.008, gloss=.8))
        v, f = box(.05, .07, .03, (0, .62, .042)); S.append(hard(v, f, hexc('#ffb040'), mat='glow'))
        v, f = lathe([(.05, 0), (.02, .04)], 8); S.append(hard(*xform((v, f), m=rot(rx=math.pi / 2), t=(0, .69, .07)), col=dark(BRASS, .3), mat='metal', smooth_angle=None, gloss=.6))
        for y in (.54, .7):
            v, f = lathe([(.032, -.006), (.034, .006)], 10, cap=False)
            S.append(hard(*xform((v, f), s=(1, 1, 1.9), t=(0, y, .035)), col=ROPE, solid=.006, smooth_angle=None))
    elif vis == 'u_red_sword':       # Edom's red steel: a huge greatsword that runs hot
        L = 1.5; wd = .085
        prof = [(-wd, .18), (wd, .18), (wd * 1.08, .18 + L * .35), (wd * .85, .18 + L * .82), (0, .18 + L), (-wd * .85, .18 + L * .82), (-wd * 1.08, .18 + L * .35)]
        v, f = extrude_profile(prof, .02)
        S.append(hard(v, f, lambda p, n: REDSTEEL if abs(p.x) > .01 else dark(REDSTEEL, .45), mat='metal', bevel=.005, smooth_angle=.5, gloss=.85,
                      painter=lambda p, n, c: light(c, .25) if abs(p.x) > wd * .78 else dark(c, .3 * max(0, noise.noise(p * 10)))))
        v, f = box(.016, L * .75, .022, (0, .2 + L * .375, 0)); S.append(hard(v, f, hexc('#ff4020'), mat='glow'))
        v, f = extrude_profile([(-.22, .03), (-.12, -.01), (0, .0), (.12, -.01), (.22, .03), (.2, .07), (0, .05), (-.2, .07)], .05)
        S.append(hard(*xform((v, f), t=(0, .12, 0)), col=BLKIRON, mat='metal', bevel=.008, gloss=.6))
        grip(-.3, .12, .026, hexc('#3a1a14'))
        S.append(hard(*uvsphere(.045, (0, -.34, 0), seg=10, rings=6), col=BLKIRON, mat='metal', smooth_angle=None, gloss=.6))
        S.append(hard(*uvsphere(.02, (0, -.34, -.04), seg=6, rings=4), col=hexc('#ff3a20'), mat='glow', smooth_angle=None))
    return S

def relic_offhand_shells(vis):
    S = []
    if vis == 'u_harp_saul':         # a small kinnor: soundbox, two horn arms, glowing strings
        v, f = box(.16, .1, .06, (0, .02, 0)); S.append(hard(v, f, hexc('#7a4a26'), bevel=.02, subsurf=1, gloss=.4, zone=Z_WOOD))
        for s_ in (-1, 1):
            S.append(tube([(s_ * .07, .06, 0), (s_ * .1, .2, 0), (s_ * .09, .32, 0), (s_ * .06, .38, 0)], .014, .01, hexc('#9a6a3a'), n=2, tris=120, gloss=.4, zone=Z_WOOD))
        S.append(tube([(-.085, .36, 0), (0, .38, 0), (.085, .36, 0)], .012, .012, hexc('#5a3a1e'), n=2, tris=80, zone=Z_WOOD))
        for k in range(6):
            x = -.05 + k * .02
            v, f = box(.0035, .3, .0035, (x, .2, -.01)); S.append(hard(v, f, hexc('#ffe8a0'), mat='glow'))
        v, f = box(.04, .02, .03, (0, -.06, 0)); S.append(hard(v, f, LEATHER, bevel=.005))
    elif vis == 'u_three_hundred':   # Gideon's three hundred: a tower shield studded with bronze, the rim glows
        v, f = box(.62, 1.12, .07, (0, -.1, -.1)); S.append(hard(v, f, hexc('#4e3a26'), bevel=.03, subsurf=1, gloss=.2,
                     painter=lambda p, n, c: BRONZE if (n.z < -.5 and math.sin(p.x * 140) > .7 and math.sin(p.y * 140) > .7) else dark(c, .25 * max(0, noise.noise(p * 9)))))
        v, f = box(.66, 1.16, .05, (0, -.1, -.09)); vv, ff = v, f
        for x in (-.31, .31):
            v, f = box(.04, 1.16, .09, (x, -.1, -.1)); S.append(hard(v, f, BRONZE, mat='metal', bevel=.01, gloss=.75))
        for y in (-.66, .46):
            v, f = box(.66, .04, .09, (0, y, -.1)); S.append(hard(v, f, BRONZE, mat='metal', bevel=.01, gloss=.75))
        for x in (-.15, 0, .15):
            for y in (-.45, -.1, .25):
                S.append(hard(*uvsphere(.032, (x, y, -.14), seg=8, rings=5, sc=(1, 1, .6)), col=BRONZE, mat='metal', smooth_angle=None, gloss=.85))
        for x in (-.335, .335):
            v, f = box(.012, 1.1, .012, (x, -.1, -.152)); S.append(hard(v, f, hexc('#ffc060'), mat='glow'))
    elif vis == 'u_raven_book':      # black-bound, raven feathers in the spine, a crackling clasp
        v, f = box(.25, .05, .33, (0, -.05, -.1)); S.append(hard(v, f, hexc('#141418'), bevel=.012, gloss=.35))
        v, f = box(.23, .038, .31, (.012, -.05, -.1)); S.append(hard(v, f, LINEN, bevel=.003))
        for k in range(5):
            a = -.5 + k * .25
            b = V(-.125, -.04, -.22 + k * .03)
            d = V(-math.cos(a) * .16, .05 + k * .01, math.sin(a) * .08)
            S.append(tube([b, b + d * .5 + V(0, .02, 0), b + d], .012, .003, hexc('#1a1c26'), n=2, tris=50, gloss=.6, zone=Z_HAIR))
        v, f = box(.05, .06, .05, (.125, -.05, -.1)); S.append(hard(v, f, hexc('#bfe0ff'), mat='glow'))
        v, f = box(.03, .07, .08, (.13, -.05, -.1)); S.append(hard(v, f, STEEL, mat='metal', bevel=.004, gloss=.9))
    elif vis == 'u_seven_seals':     # rosary of seven red wax seals
        for i in range(10):
            S.append(hard(*uvsphere(.018, (.012 * math.sin(i), -.04 - i * .03, .015 * math.sin(i * 1.3)), seg=6, rings=4), col=hexc('#2a1c14'), smooth_angle=None, gloss=.6))
        for k in range(7):
            a = k / 7 * math.tau
            c = V(math.cos(a) * .1, -.42 + math.sin(a) * .1, 0)
            v, f = lathe([(0, -.008), (.032, -.008), (.036, 0), (.032, .008), (0, .008)], 12)
            S.append(hard(*xform((v, f), m=rot(rx=math.pi / 2), t=c), col=hexc('#8a1814'), smooth_angle=.7, gloss=.5, disp=[('CLOUDS', .02, .003)], zone=Z_SMOOTH))
            v, f = lathe([(0, .0), (.014, .0), (.014, .004)], 8)
            S.append(hard(*xform((v, f), m=rot(rx=-math.pi / 2), t=c + V(0, 0, -.009)), col=hexc('#ff5030'), mat='glow', smooth_angle=None))
        S.append(tube([(0, -.32, 0), (.1, -.38, 0), (.1, -.46, 0), (0, -.52, 0), (-.1, -.46, 0), (-.1, -.38, 0), (0, -.32, 0)], .004, .004, hexc('#2a1c14'), n=2, tris=80, subsurf=0))
    elif vis == 'u_far_glass':       # brass spyglass, leather grip, a cracked lens that glints red
        v, f = lathe([(.03, 0), (.03, .14), (.036, .15), (.036, .26), (.042, .27), (.042, .42), (.048, .43), (.048, .45)], 14)
        S.append(hard(*xform((v, f), m=rot(rx=-math.pi / 2), t=(0, -.05, 0)), col=BRASS, mat='metal', smooth_angle=.5, gloss=.85,
                      painter=lambda p, n, c: LEATHER if -.26 < p.z < -.16 else c))
        v, f = lathe([(0, 0), (.04, 0), (.04, .004)], 14)
        S.append(hard(*xform((v, f), m=rot(rx=-math.pi / 2), t=(0, -.05, -.452)), col=hexc('#ff3020'), mat='glow', smooth_angle=None))
    elif vis == 'u_black_scales':    # black iron scales, one pan always weighed down by a lump of shadow
        v, f = lathe([(.014, -.1), (.014, .32)], 6); S.append(hard(v, f, BLKIRON, mat='metal', smooth_angle=None, gloss=.7))
        v, f = box(.44, .022, .022, (0, .3, 0)); S.append(hard(*xform((v, f), m=rot(rz=-.18), t=(0, 0, 0)), col=BLKIRON, mat='metal', gloss=.7))
        S.append(hard(*uvsphere(.03, (0, .34, 0), seg=8, rings=5), col=hexc('#7a6a9a'), mat='glow', smooth_angle=None))
        for x, y in ((-.2, .2), (.2, .04)):
            yb = .3 - x * .18 * 1.0
            S.append(tube([(x, yb, 0), (x - .05, y + .02, 0)], .003, .003, BLKIRON, n=1, tris=20, subsurf=0, mat='metal'))
            S.append(tube([(x, yb, 0), (x + .05, y + .02, 0)], .003, .003, BLKIRON, n=1, tris=20, subsurf=0, mat='metal'))
            v, f = lathe([(0, 0), (.075, .02), (.08, .035)], 14); S.append(hard(*xform((v, f), t=(x, y, 0)), col=BLKIRON, mat='metal', smooth_angle=None, gloss=.7))
        S.append(organic([ball((.2, .08, 0), .045, hexc('#140c1c')), ball((.22, .11, .01), .03, hexc('#140c1c'))], res=.008, tris=120, mat='glow', disp=[('CLOUDS', .03, .01)]))
    return S

# ================================================================== v0.6 relic set looks (relicart): eq_<slot>_<set>.glb
# Real colours (attached untinted in Models.dress). One recognisable silhouette + palette per calling.
RELIC_WP = ['u_dagon_pillar', 'u_gaza_doors', 'u_brook_sling', 'u_gideon_sword', 'u_horeb_staff', 'u_hyssop', 'u_lantern_musket', 'u_red_sword']
RELIC_OH = ['u_harp_saul', 'u_three_hundred', 'u_raven_book', 'u_seven_seals', 'u_far_glass', 'u_black_scales']
RELIC_SETS = ['s_nazarite', 's_watch', 's_horse', 's_shepherd', 's_judge', 's_prophet', 's_exorcist']

def _torso_base(w, col, plate=False, bulk=1.0):
    k = bulk
    if plate:
        return [ell((0, 1.38, -.01), (w * .64 * k, .195, .185 * k), col), ell((0, 1.15, -.015), (w * .5 * k, .145, .165 * k), col),
                ell((0, 1.27, .025), (w * .58 * k, .21, .155 * k), col), ell((0, 1.55, .02), (w * .5, .07, .12), col)]
    return [ell((0, 1.37, -.005), (w * .615 * k, .188, .168 * k), col), ell((0, 1.15, -.012), (w * .475 * k, .148, .153 * k), col),
            ell((0, 1.27, .025), (w * .555 * k, .208, .148 * k), col), ell((0, 1.0, 0), (w * .465 * k, .088, .163 * k), col),
            ell((0, 1.545, .02), (w * .485, .072, .118), col)]

def _flap(m, part, x0, x1, y0, y1, z, col, sag=0.0, front=True, tatter=0.0, seed=0, painter=None, gloss=.05, mat='body', nx=6, ny=8, curve=0.0):
    """Hanging cloth panel (tabard/stole/coat tail) from y0 (top) down to y1; z<0 is the front."""
    def fn(u, v):
        x = x0 + (x1 - x0) * u
        y = y0 - (y0 - y1) * v
        if tatter > 0: y += tatter * v * (0.5 + 0.5 * math.sin(u * 23.0 + seed * 1.7) * math.sin(u * 9.0 + seed))
        zz = z + (-1 if front else 1) * (sag * v + curve * (1 - 4 * (u - .5) ** 2))
        return (x, y, zz)
    v, f = sheet(1, 1, nx, ny, fn)
    return m.add(part, hard(v, f, col, solid=.012, smooth_angle=None, disp=[('CLOUDS', .05, .008)], gloss=gloss, painter=painter, mat=mat, stretch=(.4, 2.5, .4)))

def _ring_studs(m, part, pts, r, col, gloss=.85):
    for p in pts: m.add(part, hard(*uvsphere(r, p, seg=8, rings=5), col=col, mat='metal', smooth_angle=None, gloss=gloss))

def relic_shells(slot, sid):
    w = 0.5
    m = Model(hum_piv(w), Z_CLOTH)
    m.piv['skirtF'] = V(0, 1.1, 0); m.piv['skirtB'] = V(0, 1.1, 0)
    arms = ((-1, 'armL'), (1, 'armR')); legs_ = ((-1, 'legL'), (1, 'legR'))
    hy = HY
    def gauntlet(col, cuff_r=.06, cuff_col=None, mat='body', gloss=.2, painter=None, long_=False, fingers=True, disp=None):
        for side, pn in arms:
            ap = V(m.piv[pn])
            E = [seg(ap + V(side * .02, -.48 if not long_ else -.4, -.01), ap + V(side * .02, -.62, -.01), .06, col, r2=.054),
                 ell(ap + V(side * .02, -.63, -.012), (.048, .038, .06), col)]
            m.add(pn, organic(E, res=.012, tris=240, mat=mat, gloss=gloss, painter=painter, disp=disp))
            c2 = cuff_col or col
            v, f = lathe([(.058, 0), (max(cuff_r, .066), .1), (max(cuff_r, .066) * 1.04, .115)], 12, cap=False)
            m.add(pn, hard(*xform((v, f), t=ap + V(side * .02, -.56 if not long_ else -.52, -.01)), col=c2, mat=mat, solid=.008, smooth_angle=None, gloss=gloss, painter=painter))
            if fingers: hand_shells(m, pn, side, ap, col, grip=(pn == 'armR'), inflate=.0035, mat=mat, gloss=gloss)
    def boots(col, top=.34, cuff=None, mat='body', gloss=.15, painter=None, toe=1.0):
        for side, pn in legs_:
            E = [ell((side * .12, .055, -.06 * toe), (.075, .066, .148 * toe), col), ball((side * .12, .075, .03), .068, col),
                 seg((side * .12, .1, .02), (side * .122, top, .02), .065, col, r2=.069)]
            m.add(pn, organic(E, res=.012, tris=320, mat=mat, gloss=gloss, painter=painter))
            if cuff is not None:
                v, f = lathe([(.064, 0), (.078, .06), (.08, .075)], 12, cap=False)
                m.add(pn, hard(*xform((v, f), t=(side * .122, top - .04, .02)), col=cuff, solid=.01, smooth_angle=None, gloss=gloss, disp=[('CLOUDS', .03, .006)]))

    # ------------------------------------------------------------------ NAZARITE: the lion's skin
    if sid == 's_nazarite':
        FUR = hexc('#a87a3a'); MANE = hexc('#5e3a1c'); BRZ = hexc('#b08a40'); LTH = hexc('#4a2e1a'); FANG = IVORY
        zreg(FUR, Z_HAIR); zreg(MANE, Z_HAIR); zreg(BRZ, Z_METAL); zreg(LTH, Z_LEATHER)
        furp = lambda p, n, c: tuple(clamp(x * (1.0 + 0.45 * noise.noise(Vector((p.x * 70, p.y * 9, p.z * 70))))) for x in c)
        if slot == 'chest':
            def harness(p, n, c):
                if abs((p.y - 1.28) - p.x * .9) < .03 or abs((p.y - 1.28) + p.x * .9) < .03: return LTH
                return c
            m.add('torso', organic(_torso_base(w, dark(FUR, .25), bulk=1.02), res=.02, tris=800, disp=[('CLOUDS', .05, .006)], painter=harness, gloss=.15))
            # great mane collar (the lion's head lies on the back, mane around the shoulders)
            M = [ell((0, 1.56, .04), (.33, .12, .22), MANE), ell((-.2, 1.5, -.06), (.12, .13, .1), MANE), ell((.2, 1.5, -.06), (.12, .13, .1), MANE),
                 ell((0, 1.5, .17), (.25, .15, .1), MANE)]
            m.add('torso', organic(M, res=.02, tris=700, disp=[('CLOUDS', .02, .035), ('VORONOI', .05, .02)], stretch=(.3, 2.5, .3), painter=hair_paint(1.62)))
            # pelt hanging down the back with paws over the hips
            def pelt(u, v):
                x = (u - .5) * (.48 + .1 * v); y = 1.5 - v * .72; z = .2 + .05 * v + .03 * math.cos((u - .5) * 3)
                y += .06 * v * v * math.sin(u * 13)
                return (x, y, z)
            vv, ff = sheet(1, 1, 8, 9, pelt)
            m.add('torso', hard(vv, ff, FUR, solid=.016, disp=[('CLOUDS', .03, .02)], stretch=(.3, 2.5, .3), smooth_angle=None, gloss=.05, painter=furp))
            for s_ in (-1, 1):
                m.add('torso', tube([(s_ * .2, 1.42, -.12), (s_ * .16, 1.25, -.17), (s_ * .12, 1.12, -.175)], .045, .035, FUR, n=2, painter=furp, tris=120))
                for k in range(3):
                    b = V(s_ * (.1 + k * .018), 1.1, -.19)
                    m.add('torso', cone_shell(b, b + V(0, -.04, -.015), .008, FANG, seg=5, gloss=.5))
            m.add('torso', hard(*xform(lathe([(0, .012), (.05, .01), (.055, -.005), (0, -.01)], 14), m=rot(rx=math.pi / 2), t=(0, 1.28, -.2)), col=BRZ, mat='metal', smooth_angle=None, gloss=.85,
                                painter=lambda p, n, c: dark(c, .4) if (p.x * p.x + (p.y - 1.28) ** 2) ** .5 < .03 else c))
            for side, pn in arms:   # shoulder pelts
                ap = V(m.piv[pn])
                m.add(pn, organic([ell(ap + V(side * .02, -.0, 0), (.1, .085, .1), FUR)], res=.016, tris=180, disp=[('CLOUDS', .02, .02)], painter=furp))
                v, f = lathe([(.06, 0), (.062, .05)], 12, cap=False)
                m.add(pn, hard(*xform((v, f), t=ap + V(side * .015, -.2, 0)), col=BRZ, mat='metal', solid=.008, smooth_angle=None, gloss=.8))
        elif slot == 'head':
            # lion's head worn as a crown: upper jaw over the brow, mane down the back, ears
            H = [ell((0, hy + .07, .0), (.165, .11, .18), FUR), ell((0, hy + .04, -.13), (.1, .055, .09), FUR), ell((0, hy + .1, -.06), (.12, .07, .1), FUR)]
            m.add('head', organic(H, res=.012, tris=600, disp=[('CLOUDS', .03, .01)], painter=furp))
            m.add('head', organic([ell((0, hy + .0, .1), (.2, .2, .13), MANE), ell((0, hy - .14, .1), (.17, .12, .09), MANE), ell((-.15, hy - .02, .03), (.06, .15, .09), MANE),
                                   ell((.15, hy - .02, .03), (.06, .15, .09), MANE)], res=.014, tris=500, disp=[('CLOUDS', .02, .03)], stretch=(.3, 2.5, .3), painter=hair_paint(hy + .1)))
            m.add('head', organic([ell((0, hy + .045, -.205), (.045, .035, .03), dark(FUR, .55))], res=.01, tris=60))    # nose
            for s_ in (-1, 1):
                m.add('head', organic([ell((s_ * .12, hy + .17, .02), (.04, .05, .02), FUR)], res=.01, tris=70, painter=furp))
                for k, (x, L) in enumerate(((.07, .07), (.035, .035))):
                    b = V(s_ * x, hy + .01, -.19 + k * .02)
                    m.add('head', cone_shell(b, b + V(0, -L, -.005), .012 if k == 0 else .008, FANG, seg=6, gloss=.5))
                m.add('head', hard(*uvsphere(.014, (s_ * .07, hy + .1, -.175), seg=8, rings=5), col=hexc('#ffb040'), mat='glow', smooth_angle=None))
            v, f = lathe([(.158, 0), (.162, .03)], 20, cap=False)
            m.add('head', hard(*xform((v, f), t=(0, hy + .0, .0)), col=BRZ, mat='metal', solid=.008, smooth_angle=None, gloss=.85))
        elif slot == 'hands':
            def wrap(p, n, c): return dark(c, .3) if math.sin(p.y * 140 + p.x * 40) > .6 else c
            gauntlet(LTH, cuff_r=.062, cuff_col=BRZ, painter=wrap)
            for side, pn in arms:
                ap = V(m.piv[pn])
                for k in range(3):
                    b = ap + V(side * .045, -.66 - k * .018, -.04)
                    m.add(pn, cone_shell(b, b + V(side * .045, 0, -.01), .009, BRZ, seg=6, mat='metal', gloss=.8))
        elif slot == 'feet':
            def lace(p, n, c): return LTH if math.sin(p.y * 90) > .5 and p.y < .3 else c
            boots(dark(FUR, .45), top=.32, painter=lace)
            for side, pn in legs_:
                v, f = lathe([(.066, .0), (.07, .14), (.072, .2)], 12, cap=False)
                m.add(pn, hard(*xform((v, f), t=(side * .122, .16, .02)), col=BRZ, mat='metal', solid=.01, smooth_angle=None, gloss=.8,
                               painter=lambda p, n, c: dark(c, .35) if math.sin(p.y * 120) > .8 else c))
                m.add(pn, organic([ell((side * .122, .38, .02), (.085, .045, .085), MANE)], res=.012, tris=140, disp=[('CLOUDS', .02, .02)], painter=hair_paint(.4)))
    # ------------------------------------------------------------------ WATCHMAN: the greatcoat on the wall
    elif sid == 's_watch':
        SLATE = hexc('#2e4648'); DS = hexc('#1e2e30'); LTH = hexc('#3a2618'); BR = BRASS; LIN = hexc('#b8b0a0')
        zreg(SLATE, Z_CLOTH); zreg(DS, Z_CLOTH); zreg(LTH, Z_LEATHER); zreg(LIN, Z_CLOTH)
        if slot == 'chest':
            def coatp(p, n, c):
                if n.z < -.3 and abs(abs(p.x) - .07) < .018 and 1.05 < p.y < 1.5 and math.sin(p.y * 62) > .55: return BR   # double row of buttons
                if abs((p.y - 1.12) + p.x * 1.05) < .028 and n.z < .5: return LTH                                        # bandolier
                if abs(p.y - 1.05) < .025: return LTH
                return c
            m.add('torso', organic(_torso_base(w, SLATE, bulk=1.03), res=.02, tris=900, disp=[('CLOUDS', .05, .006)], painter=coatp, gloss=.08))
            # tall standing collar
            v, f = lathe([(.12, 1.55), (.125, 1.66), (.14, 1.72)], 18, cap=False)
            m.add('torso', hard(*xform((v, f), t=(0, 0, .02)), col=DS, solid=.012, smooth_angle=None, gloss=.05, disp=[('CLOUDS', .03, .004)]))
            # shoulder capelet
            v, f = lathe([(.33, 1.36), (.3, 1.45), (.2, 1.55), (.13, 1.58)], 20, cap=False)
            m.add('torso', hard(*xform((v, f), t=(0, 0, .02), s=(1, 1, .72)), col=SLATE, solid=.014, smooth_angle=None, gloss=.06, disp=[('CLOUDS', .05, .008)],
                                painter=lambda p, n, c: dark(c, .35) if p.y < 1.375 else c))
            # bolts in the bandolier
            for k in range(5):
                x = -.18 + k * .07; y = 1.12 - x * 1.05
                b = V(x, y, -.17 - .02 * (1 - abs(x) * 3))
                m.add('torso', hard(*xform(lathe([(.008, 0), (.008, .08)], 6), m=rot(rz=.75), t=b), col=DWOOD, smooth_angle=None))
                m.add('torso', cone_shell(b + V(-.055, .055, 0), b + V(-.075, .075, 0), .01, STEEL, seg=5, mat='metal', gloss=.8))
            # long coat tails
            for s_ in (-1, 1):   # open coat: two front panels, legs show between them
                _flap(m, 'skirtF', min(s_ * .03, s_ * .21), max(s_ * .03, s_ * .21), 1.12, .32, -.185, SLATE, sag=.05, front=True, nx=4,
                      painter=lambda p, n, c: dark(c, .35) if p.y < .36 else (dark(c, .2) if abs(p.x) < .045 else c))
            _flap(m, 'skirtB', -.23, .23, 1.12, .3, .19, SLATE, sag=.1, front=False, painter=lambda p, n, c: dark(c, .3) if p.y < .34 or abs(p.x) < .008 else c)
            for side, pn in arms:
                ap = V(m.piv[pn])
                m.add(pn, organic([ell(ap + V(side * .01, -.03, 0), (.095, .085, .095), SLATE), seg(ap + V(side * .015, -.05, 0), ap + V(side * .02, -.45, -.01), .062, SLATE, r2=.056)],
                                  res=.014, tris=260, disp=[('CLOUDS', .04, .005)]))
                v, f = lathe([(.058, 0), (.07, .08), (.072, .09)], 12, cap=False)
                m.add(pn, hard(*xform((v, f), t=ap + V(side * .02, -.5, -.01)), col=DS, solid=.01, smooth_angle=None))
        elif slot == 'head':
            # wide brim with the front corner cocked up, a brass lantern badge and a grey feather
            def brim(u, v):
                a = u * math.tau; r = .17 + v * .16
                up = .08 * v * max(0, math.cos(a + math.pi / 2)) ** 3 + .03 * v * max(0, -math.cos(a + math.pi / 2))
                return (math.cos(a) * r, hy + .13 + up - .015 * v, math.sin(a) * r * .95 + .01)
            vv, ff = sheet(1, 1, 28, 3, brim)
            m.add('head', hard(vv, ff, LTH, solid=.012, smooth_angle=None, gloss=.12, disp=[('CLOUDS', .04, .004)], painter=lambda p, n, c: dark(c, .4) if (p.x * p.x + p.z * p.z) ** .5 > .3 else c))
            v, f = lathe(dyp([(.16, 1.98), (.158, 2.06), (.14, 2.12), (.1, 2.15), (0, 2.155)]), 20)
            m.add('head', hard(v, f, LTH, smooth_angle=.8, gloss=.12, disp=[('CLOUDS', .04, .004)]))
            v, f = lathe(dyp([(.161, 1.99), (.163, 2.02)]), 20, cap=False)
            m.add('head', hard(v, f, BR, mat='metal', solid=.006, smooth_angle=None, gloss=.8))
            v, f = box(.05, .06, .03, (0, hy + .2, -.165)); m.add('head', hard(v, f, BR, mat='metal', bevel=.006, gloss=.85))
            m.add('head', hard(*uvsphere(.016, (0, hy + .2, -.182), seg=8, rings=5), col=hexc('#ffc060'), mat='glow', smooth_angle=None))
            strand(m, 'head', [(.12, hy + .17, .05), (.2, hy + .28, .12), (.22, hy + .36, .24)], .03, LIN, flat=.25, tris=90, zone=Z_HAIR)
        elif slot == 'hands':
            def stud(p, n, c): return BR if (math.sin(p.y * 160) > .85 and abs(n.x) > .6) else c
            gauntlet(LTH, cuff_r=.085, cuff_col=dark(LTH, .2), painter=stud, long_=True)
        elif slot == 'feet':
            boots(dark(LTH, .2), top=.48, cuff=LTH, gloss=.3)
            for side, pn in legs_:
                v, f = box(.05, .03, .02, (side * .12, .26, -.08)); m.add(pn, hard(v, f, BR, mat='metal', bevel=.005, gloss=.85))
                v, f = lathe([(.064, 0), (.066, .022)], 12, cap=False)
                m.add(pn, hard(*xform((v, f), t=(side * .122, .25, .02)), col=dark(LTH, .5), solid=.006, smooth_angle=None))
    # ------------------------------------------------------------------ PALE HORSE: shroud and bone
    elif sid == 's_horse':
        ASH = hexc('#7e8472'); DASH = hexc('#3e4238'); BN = hexc('#d0c8b0'); GG = hexc('#9ae060'); RAG = hexc('#5c6052')
        zreg(ASH, Z_CLOTH); zreg(DASH, Z_CLOTH); zreg(RAG, Z_CLOTH); zreg(BN, Z_BONE)
        grime = lambda p, n, c: dark(c, .35 * max(0, noise.noise(p * 9))) if p.y > .6 else dark(c, .45)
        if slot == 'chest':
            m.add('torso', organic(_torso_base(w, DASH), res=.02, tris=700, disp=[('CLOUDS', .06, .01)], painter=grime, gloss=.04))
            # bone rib harness across the chest
            for k in range(4):
                y = 1.42 - k * .075; r = .2 - k * .01
                pts = [(-r, y - .04, -.1), (-r * .6, y, -.175), (0, y + .02, -.19), (r * .6, y, -.175), (r, y - .04, -.1)]
                m.add('torso', tube(pts, .013, .013, BN, n=2, tris=120, gloss=.3, zone=Z_BONE))
            m.add('torso', tube([(0, 1.5, -.18), (0, 1.18, -.19)], .018, .014, BN, n=1, tris=80, zone=Z_BONE))
            # ragged shroud mantle front + back
            _flap(m, 'torso', -.3, .3, 1.58, 1.05, .2, ASH, sag=.04, front=False, tatter=.14, seed=2, painter=grime, nx=10, ny=7)
            _flap(m, 'skirtB', -.25, .25, 1.12, .32, .19, RAG, sag=.08, front=False, tatter=.2, seed=5, painter=grime, nx=10)
            _flap(m, 'skirtF', -.07, .07, 1.08, .5, -.19, ASH, sag=.05, front=True, tatter=.12, seed=9, painter=grime)
            v, f = lathe([(.34, 1.32), (.3, 1.44), (.2, 1.55), (.12, 1.6)], 20, cap=False)
            vv = []
            for x, y, z in v:   # tattered cowl edge
                a = math.atan2(z, x)
                if y < 1.35: y += .05 * math.sin(a * 11) + .03 * math.sin(a * 23)
                vv.append((x, y, z * .75 + .02))
            m.add('torso', hard(vv, f, ASH, solid=.012, smooth_angle=None, disp=[('CLOUDS', .06, .01)], painter=grime))
            for side, pn in arms:
                ap = V(m.piv[pn])
                v, f = lathe([(.075, -.4), (.078, -.25), (.085, -.1), (.1, .0)], 14, cap=False)
                vv = [(x + ap.x + side * .01, y + ap.y + (.06 * math.sin(math.atan2(z, x) * 7 + side) + .03 * math.sin(math.atan2(z, x) * 13) if y < -.39 else 0), z + ap.z) for x, y, z in v]
                m.add(pn, hard(vv, f, RAG, solid=.01, smooth_angle=None, disp=[('CLOUDS', .05, .01)], painter=grime))
        elif slot == 'head':
            m.add('head', organic([ell((0, hy + .03, .03), (.175, .185, .19), ASH), ell((0, hy + .2, .08), (.08, .12, .1), ASH, rot=(-.5, 0, 0)), ell((0, 1.72, .05), (.2, .09, .18), ASH),
                                   ell((0, hy - .01, -.17), (.125, .15, .13), None, neg=True)], res=.013, tris=650, disp=[('CLOUDS', .05, .012)],
                                  painter=lambda p, n, c: dark(c, .6) if (n.z > .2 and p.z < -.03) else grime(p, n, c)))
            # skull mask
            v, f = lathe([(.0, -.1), (.07, -.09), (.1, -.03), (.105, .04), (.09, .09), (.0, .11)], 14)
            vv = [(x, y + hy, -.13 - abs(z) * .25 if z < 0 else -.13 - z * .1) for x, y, z in v]
            m.add('head', hard(vv, f, BN, smooth_angle=.6, gloss=.35, zone=Z_BONE, painter=lambda p, n, c: dark(c, .5) if abs(p.x) < .012 and p.y < hy - .02 else c))
            for s_ in (-1, 1):
                m.add('head', hard(*uvsphere(.02, (s_ * .042, hy + .02, -.17), seg=8, rings=5, sc=(1.2, .8, .6)), col=GG, mat='glow', smooth_angle=None))
            for k in range(5):
                v, f = box(.012, .025, .01, (-.036 + k * .018, hy - .065, -.165)); m.add('head', hard(v, f, BN, zone=Z_BONE))
        elif slot == 'hands':
            def band(p, n, c): return dark(c, .35) if math.sin(p.y * 220 + p.z * 60) > .4 else c
            gauntlet(RAG, cuff_r=.06, cuff_col=DASH, painter=band, disp=[('CLOUDS', .03, .004)])
            for side, pn in arms:
                ap = V(m.piv[pn])
                for k in range(3):
                    b = ap + V(side * .018, -.71, -.03 + k * .02)
                    m.add(pn, cone_shell(b, b + V(-side * .01, -.035, -.005), .008, BN, seg=5, gloss=.4))
        elif slot == 'feet':
            def band(p, n, c): return dark(c, .4) if math.sin(p.y * 160 + p.x * 50) > .5 else c
            boots(RAG, top=.42, painter=band)
            for side, pn in legs_:
                m.add(pn, tube([(side * .17, .09, .1), (side * .12, .1, .13), (side * .07, .09, .1)], .008, .008, IRON, n=2, mat='metal', tris=60, subsurf=0))
                b = V(side * .12, .1, .14); m.add(pn, hard(*xform(lathe([(.025, -.004), (.025, .004)], 8), m=rot(rx=math.pi / 2), t=b + V(0, 0, .02)), col=IRON, mat='metal', smooth_angle=None, gloss=.6))
    # ------------------------------------------------------------------ SHEPHERD: fleece and ram's horn
    elif sid == 's_shepherd':
        WOOL = hexc('#c8bc9c'); OCH = hexc('#86683a'); LTH = hexc('#5a3a22'); HORN = hexc('#9c8462')
        zreg(WOOL, Z_HAIR); zreg(OCH, Z_CLOTH); zreg(LTH, Z_LEATHER); zreg(HORN, Z_BONE)
        woolp = lambda p, n, c: dark(c, .18 * max(0, noise.noise(p * 28)))
        if slot == 'chest':
            def tunic(p, n, c):
                if abs((p.y - 1.08) - (p.x + .22) * .95) < .022 and n.z < .5: return LTH
                if abs(p.y - 1.05) < .025: return LTH
                return c
            m.add('torso', organic(_torso_base(w, OCH), res=.02, tris=700, disp=[('CLOUDS', .05, .008)], painter=tunic, gloss=.05))
            F = []
            rnd = random.Random(7)
            for k in range(22):   # clumped fleece over shoulders and back
                a = k / 22 * math.tau
                F.append(ball((math.cos(a) * .25, 1.5 + .04 * math.sin(a * 3) + rnd.uniform(-.02, .03), math.sin(a) * .17 + .03), .07 + rnd.uniform(0, .025), WOOL))
            F += [ell((0, 1.38, .17), (.24, .16, .08), WOOL), ell((0, 1.6, .03), (.2, .06, .14), WOOL)]
            m.add('torso', organic(F, res=.016, tris=1000, disp=[('VORONOI', .045, .018)], painter=woolp))
            # sling-stone pouch at the hip
            m.add('torso', organic([ell((-.23, .98, -.06), (.06, .075, .045), LTH)], res=.012, tris=140, disp=[('CLOUDS', .04, .006)]))
            m.add('torso', tube([(-.21, 1.06, -.1), (-.19, 1.08, -.11)], .012, .012, ROPE, n=1, tris=40))
            for side, pn in arms:
                ap = V(m.piv[pn])
                m.add(pn, organic([ball(ap + V(side * .03, 0, .0), .085, WOOL), ball(ap + V(side * .04, -.07, .03), .06, WOOL)], res=.014, tris=200, disp=[('VORONOI', .04, .015)], painter=woolp))
        elif slot == 'head':
            m.add('head', organic([ell((0, hy + .07, .02), (.158, .125, .165), WOOL), ell((0, hy + .0, .09), (.15, .12, .09), WOOL)], res=.012, tris=500, disp=[('VORONOI', .03, .012)], painter=woolp))
            v, f = lathe([(.155, 0), (.16, .028)], 20, cap=False)
            m.add('head', hard(*xform((v, f), t=(0, hy + .0, .02)), col=LTH, solid=.008, smooth_angle=None, gloss=.2))
            for s_ in (-1, 1):   # curled ram horns
                pts = []
                R = rot(ry=-s_ * .7)
                for i in range(17):
                    t = i / 16; a = t * 1.75 * math.tau
                    r = .12 * (1 - .6 * t)
                    q = R @ V(s_ * .05 * t, math.cos(a) * r, -math.sin(a) * r)
                    pts.append(V(s_ * .13, hy + .03, .05) + q + V(0, 0, 0))
                m.add('head', tube(pts, .045, .014, HORN, n=1, tris=420, gloss=.35, zone=Z_BONE, painter=lambda p, n, c: dark(c, .3) if math.sin((p.y + p.z) * 220) > .5 else c))
        elif slot == 'hands':
            def wrap(p, n, c): return dark(c, .25) if math.sin(p.y * 120 - p.z * 40) > .55 else c
            gauntlet(LTH, cuff_r=.07, cuff_col=WOOL, painter=wrap)
        elif slot == 'feet':
            def lace(p, n, c): return LTH if math.sin(p.y * 70 + p.x * 30) > .6 else c
            boots(dark(WOOL, .25), top=.4, cuff=WOOL, painter=lace)
    # ------------------------------------------------------------------ JUDGE: blackened plate and crimson
    elif sid == 's_judge':
        BS = hexc('#454a52'); DBS = hexc('#2a2e34'); CRM = hexc('#8a1c1c'); GOLD = hexc('#c09a48')
        zreg(BS, Z_METAL); zreg(DBS, Z_METAL); zreg(CRM, Z_CLOTH); zreg(GOLD, Z_METAL)
        if slot == 'chest':
            def plt(p, n, c):
                if abs(p.y - 1.36) < .012 and n.z < 0: return GOLD
                if abs(p.x) < .012 and n.z < -.5 and p.y > 1.12: return GOLD
                return c
            m.add('torso', organic(_torso_base(w, BS, plate=True, bulk=1.05), res=.02, tris=800, mat='metal', gloss=.75, painter=plt))
            v, f = lathe([(.13, 1.55), (.12, 1.62), (.115, 1.66)], 18, cap=False)
            m.add('torso', hard(*xform((v, f), t=(0, 0, .02)), col=DBS, mat='metal', solid=.012, smooth_angle=None, gloss=.7))
            # crimson tabard with gold border and the balance emblem
            def tab(p, n, c):
                if abs(abs(p.x) - .145) < .014 or p.y < .52: return GOLD
                return c
            _flap(m, 'skirtF', -.16, .16, 1.12, .48, -.2, CRM, sag=.05, front=True, painter=tab)
            _flap(m, 'skirtB', -.18, .18, 1.12, .46, .2, CRM, sag=.07, front=False, painter=tab)
            _flap(m, 'torso', -.15, .15, 1.48, 1.08, -.215, CRM, sag=.0, front=True, painter=lambda p, n, c: GOLD if abs(abs(p.x) - .135) < .012 else c, nx=5, ny=4, curve=.03)
            v, f = merge(box(.012, .14, .01, (0, 1.3, -.25)), box(.12, .012, .01, (0, 1.36, -.25)))
            m.add('torso', hard(v, f, GOLD, mat='metal', bevel=.003, gloss=.9))
            for x in (-.055, .055): m.add('torso', hard(*xform(lathe([(0, 0), (.025, .006), (.028, .01)], 10), t=(x, 1.29, -.25)), col=GOLD, mat='metal', smooth_angle=None, gloss=.9))
            for side, pn in arms:   # great layered pauldrons with gilt edges
                ap = V(m.piv[pn])
                for k in range(3):
                    r = .15 - k * .018
                    v, f = lathe([(r, -.05), (r * .9, .035), (r * .45, .075), (0, .08)], 14, cap=False)
                    v, f = xform((v, f), m=rot(rz=-side * (0.5 + k * .14)), t=ap + V(side * (.03 + k * .012), .03 - k * .06, .0))
                    m.add(pn, hard(v, f, BS if k == 0 else DBS, mat='metal', solid=.009, smooth_angle=None, gloss=.8, painter=lambda p, n, c, ap=ap, r=r: GOLD if (p - ap).length > r * .93 + .03 else c))
                v, f = lathe([(.058, 0), (.062, .2), (.06, .22)], 12, cap=False)
                m.add(pn, hard(*xform((v, f), t=ap + V(side * .02, -.48, -.01)), col=BS, mat='metal', solid=.008, smooth_angle=None, gloss=.8))
        elif slot == 'head':
            v, f = lathe(dyp([(.0, 1.7), (.15, 1.71), (.162, 1.8), (.158, 1.93), (.146, 1.99), (.1, 2.05), (0, 2.07)]), 20, cap=False)
            m.add('head', hard(v, f, BS, mat='metal', solid=.012, smooth_angle=.8, gloss=.8, painter=lambda p, n, c: dark(c, .9) if (abs(p.y - (hy + .01)) < .012 and p.z < -.08) else c))
            v, f = merge(box(.016, .18, .012, (0, hy - .03, -.168)), box(.15, .016, .012, (0, hy + .04, -.168)))
            m.add('head', hard(v, f, GOLD, mat='metal', bevel=.004, gloss=.9))
            for i in range(11):   # crimson crest
                t = i / 10; a = -1.1 + t * 2.2
                b = V(0, hy + .2 + .02 * math.cos(a), math.sin(a) * .13)
                m.add('head', tube([b, b + V(0, .1 + .07 * math.cos(a), math.sin(a) * .1), b + V(0, .14 + .06 * math.cos(a), math.sin(a) * .2)], .022, .008, CRM, n=1, tris=50, gloss=.1, zone=Z_HAIR))
            v, f = box(.03, .03, .32, (0, hy + .21, 0)); m.add('head', hard(v, f, GOLD, mat='metal', bevel=.006, gloss=.9))
        elif slot == 'hands':
            gauntlet(BS, cuff_r=.09, cuff_col=DBS, mat='metal', gloss=.75, painter=lambda p, n, c: GOLD if math.sin(p.y * 90) > .93 else c)
        elif slot == 'feet':
            boots(BS, top=.46, mat='metal', gloss=.75, painter=lambda p, n, c: dark(c, .3) if math.sin(p.z * 120) > .8 and p.y < .12 else c)
            for side, pn in legs_:
                m.add(pn, hard(*uvsphere(.07, (side * .122, .5, -.025), seg=12, rings=6, sc=(1, .8, .7)), col=DBS, mat='metal', smooth_angle=None, gloss=.8))
                m.add(pn, hard(*uvsphere(.022, (side * .122, .5, -.075), seg=8, rings=5), col=GOLD, mat='metal', smooth_angle=None, gloss=.9))
    # ------------------------------------------------------------------ PROPHET: camel hair and the coal on the lips
    elif sid == 's_prophet':
        UMB = hexc('#6a3e26'); CAM = hexc('#8a6a42'); SAF = hexc('#c08a30'); EMB = hexc('#ff8a30'); DUMB = hexc('#7a4428')
        zreg(UMB, Z_CLOTH); zreg(CAM, Z_HAIR); zreg(SAF, Z_CLOTH); zreg(DUMB, Z_CLOTH)
        shag = lambda p, n, c: tuple(clamp(x * (1.0 + 0.4 * noise.noise(Vector((p.x * 60, p.y * 8, p.z * 60))))) for x in c)
        if slot == 'chest':
            def robe(p, n, c):
                if abs((p.y - 1.15) + p.x * .8) < .045 and n.z < .5: return SAF
                return c
            m.add('torso', organic(_torso_base(w, UMB), res=.02, tris=700, disp=[('CLOUDS', .05, .008)], painter=robe, gloss=.05))
            # glowing sigils on the sash
            for k in range(4):
                x = -.15 + k * .1; y = 1.15 - x * .8
                m.add('torso', hard(*uvsphere(.014, (x, y, -.175 - .02 * (1 - abs(x) * 4)), seg=6, rings=4, sc=(1, 1, .4)), col=EMB, mat='glow', smooth_angle=None))
            # shaggy camel-hair mantle
            M = [ell((0, 1.52, .05), (.32, .1, .22), CAM), ell((0, 1.38, .16), (.27, .2, .09), CAM), ell((-.2, 1.42, -.08), (.09, .14, .07), CAM), ell((.2, 1.42, -.08), (.09, .14, .07), CAM)]
            m.add('torso', organic(M, res=.018, tris=800, disp=[('CLOUDS', .02, .03)], stretch=(.3, 2.5, .3), painter=shag))
            _flap(m, 'skirtB', -.22, .22, 1.12, .3, .2, CAM, sag=.08, front=False, tatter=.08, seed=4, painter=shag)
            # scroll cases at the belt
            for x in (.16, .22):
                v, f = lathe([(.022, -.1), (.024, .1)], 10)
                m.add('torso', hard(*xform((v, f), m=rot(rz=.2), t=(x, .9, -.1)), col=LEATHER, smooth_angle=None, gloss=.2))
                v, f = lathe([(.026, 0), (.026, .02)], 10); m.add('torso', hard(*xform((v, f), m=rot(rz=.2), t=(x - .02, .99, -.1)), col=BRASS, mat='metal', smooth_angle=None, gloss=.8))
        elif slot == 'head':
            m.add('head', organic([ell((0, hy + .04, .04), (.19, .2, .2), DUMB), ell((0, hy + .22, .1), (.09, .13, .1), DUMB, rot=(-.6, 0, 0)), ell((0, 1.7, .06), (.24, .1, .2), DUMB),
                                   ell((0, hy - .01, -.17), (.125, .15, .13), None, neg=True)],
                                  res=.013, tris=700, disp=[('CLOUDS', .05, .012)], painter=lambda p, n, c: dark(c, .55) if (n.z > .2 and p.z < -.03) else (dark(c, .3) if math.sin(p.y * 60 + p.x * 20) > .85 else c)))
            v, f = lathe([(.176, 0), (.18, .025)], 22, cap=False)
            v, f = lathe([(.196, 0), (.2, .025)], 22, cap=False)
            m.add('head', hard(*xform((v, f), t=(0, hy + .08, .03)), col=SAF, mat='metal', solid=.008, smooth_angle=None, gloss=.7))
            for k in range(7):   # crown of small flames over the brow
                a = math.pi / 2 + (k - 3) * .3
                b = V(math.cos(a) * .19, hy + .11, -math.sin(a) * .19 + .03)
                h = .07 if k == 3 else (.055 if k in (2, 4) else .04)
                m.add('head', cone_shell(b, b + V(0, h, -.01), .018, EMB, seg=6, mat='glow'))
        elif slot == 'hands':
            def script(p, n, c): return dark(c, .3) if math.sin(p.y * 130 + p.x * 50) > .6 else c
            gauntlet(DUMB, cuff_r=.06, cuff_col=CAM, painter=script)
            for side, pn in arms:
                ap = V(m.piv[pn])
                v, f = lathe([(.054, 0), (.054, .012)], 12, cap=False)
                for y in (-.5, -.54):
                    m.add(pn, hard(*xform((v, f), t=ap + V(side * .02, y, -.01)), col=EMB, mat='glow', solid=.004, smooth_angle=None))
        elif slot == 'feet':
            def lace(p, n, c): return LEATHER if math.sin(p.y * 80 - p.x * 40) > .55 else c
            boots(dark(UMB, .3), top=.3, painter=lace)
    # ------------------------------------------------------------------ EXORCIST: cassock, stole and silver
    elif sid == 's_exorcist':
        BLK = hexc('#1e1c22'); VIO = hexc('#5c2468'); SIL = hexc('#c8ccd2'); WHT = hexc('#e4e0d6')
        zreg(BLK, Z_CLOTH); zreg(VIO, Z_CLOTH); zreg(SIL, Z_METAL); zreg(WHT, Z_CLOTH)
        if slot == 'chest':
            def cas(p, n, c):
                if n.z < -.3 and abs(p.x) < .012 and p.y < 1.5 and math.sin(p.y * 80) > .6: return SIL
                return c
            m.add('torso', organic(_torso_base(w, BLK), res=.02, tris=700, disp=[('CLOUDS', .04, .006)], painter=cas, gloss=.1))
            # white surplice yoke with a scalloped hem
            v, f = lathe([(.32, 1.3), (.3, 1.42), (.2, 1.54), (.12, 1.58)], 22, cap=False)
            vv = [(x, y + (.02 * math.sin(math.atan2(z, x) * 18) if y < 1.31 else 0), z * .74 + .02) for x, y, z in v]
            m.add('torso', hard(vv, f, WHT, solid=.01, smooth_angle=None, gloss=.05, disp=[('CLOUDS', .03, .004)], painter=lambda p, n, c: dark(c, .2) if p.y < 1.32 else c))
            v, f = lathe([(.11, 1.56), (.105, 1.64)], 16, cap=False)
            m.add('torso', hard(*xform((v, f), t=(0, 0, .02)), col=BLK, solid=.008, smooth_angle=None, painter=lambda p, n, c: WHT if p.z < -.09 and abs(p.x) < .03 else c))
            # long violet stole: two bands down the front to the shins, gold-silver crosses at the ends
            for s_ in (-1, 1):
                _flap(m, 'torso', s_ * .06 - .035, s_ * .06 + .035, 1.58, 1.1, -.2, VIO, sag=.0, front=True, nx=2, ny=5, curve=.0)
                _flap(m, 'skirtF', s_ * .065 - .035, s_ * .065 + .035, 1.12, .42, -.205, VIO, sag=.05, front=True, nx=2, ny=8, painter=lambda p, n, c: SIL if p.y < .46 else c)
            v, f = merge(box(.03, .2, .014, (0, 1.32, -.215)), box(.12, .03, .014, (0, 1.37, -.215)))
            m.add('torso', hard(v, f, SIL, mat='metal', bevel=.004, gloss=.95))
            m.add('torso', tube([(-.2, 1.5, -.12), (-.12, 1.38, -.2), (0, 1.43, -.21)], .006, .006, SIL, n=2, mat='metal', subsurf=0, tris=60))
            for side, pn in arms:
                ap = V(m.piv[pn])
                m.add(pn, organic([ell(ap + V(side * .01, -.03, 0), (.09, .08, .09), BLK), seg(ap + V(side * .015, -.05, 0), ap + V(side * .02, -.42, -.01), .06, BLK, r2=.064)], res=.014, tris=240))
                v, f = lathe([(.062, 0), (.09, .07), (.094, .08)], 14, cap=False)
                m.add(pn, hard(*xform((v, f), m=rot(rx=math.pi), t=ap + V(side * .02, -.38, -.01)), col=WHT, solid=.008, smooth_angle=None, painter=lambda p, n, c: dark(c, .15) if math.sin(math.atan2(p.z, p.x) * 20) > .5 else c))
        elif slot == 'head':
            # saturno: wide round brim and a round crown
            v, f = lathe(dyp([(.32, 1.97), (.3, 1.985), (.18, 1.995), (.16, 2.0)]), 28, cap=False)
            m.add('head', hard(v, f, BLK, solid=.014, smooth_angle=None, gloss=.25))
            v, f = lathe(dyp([(.158, 1.99), (.16, 2.04), (.135, 2.1), (.07, 2.13), (0, 2.135)]), 22)
            m.add('head', hard(v, f, BLK, smooth_angle=.8, gloss=.25, painter=lambda p, n, c: VIO if p.y < 2.04 + DY else c))
            m.add('head', organic([ell((0, hy + .03, .03), (.155, .16, .165), BLK), ell((0, hy - .01, -.155), (.11, .13, .12), None, neg=True)], res=.013, tris=420, disp=[('CLOUDS', .04, .008)],
                                  painter=lambda p, n, c: dark(c, .5) if (n.z > .2 and p.z < -.03) else c))
            m.add('head', hard(*uvsphere(.022, (0, 2.15 + DY, 0), seg=8, rings=5), col=SIL, mat='metal', smooth_angle=None, gloss=.9))
        elif slot == 'hands':
            gauntlet(BLK, cuff_r=.065, cuff_col=WHT, gloss=.3)
            for side, pn in arms:
                if side > 0: continue
                ap = V(m.piv[pn])
                for i in range(14):   # rosary wound twice around the left wrist
                    a = i / 14 * 2 * math.tau
                    p = ap + V(side * .02 + math.cos(a) * .058, -.54 - i * .005, -.01 + math.sin(a) * .058)
                    m.add(pn, hard(*uvsphere(.012, p, seg=6, rings=4), col=hexc('#2a1a14'), smooth_angle=None, gloss=.6))
                v, f = merge(box(.012, .05, .008, (0, 0, 0)), box(.03, .012, .008, (0, .012, 0)))
                m.add(pn, hard(*xform((v, f), t=ap + V(side * .02, -.65, -.075)), col=SIL, mat='metal', gloss=.9))
        elif slot == 'feet':
            boots(BLK, top=.36, gloss=.45)
            for side, pn in legs_:
                v, f = box(.05, .035, .015, (side * .12, .08, -.15)); m.add(pn, hard(v, f, SIL, mat='metal', bevel=.005, gloss=.95))
    return m

# ================================================================== driver
# ================================================================== v0.8 Deeper Woods: orchard and mill creatures
STRAW = hexc('#c8b078'); STRAW_D = hexc('#7a6438'); WEED = hexc('#2a3a24'); WEED_L = hexc('#4a5a30')
HANDC = hexc('#d8cdb8')

def _tri_blade(m, part, base, tip, w, col, back=(0, 0, 1), thick=.012, mat='metal', gloss=.7, curve=0.0, n=6):
    """a flat blade from base to tip, width w at the base, tapering, optionally curved sideways (sickle)"""
    base = V(base); tip = V(tip); d = tip - base; L = d.length; dn = d.normalized()
    side = dn.cross(V(back)).normalized(); nrm = side.cross(dn).normalized()
    verts = []; faces = []
    for i in range(n + 1):
        t = i / n
        c = base + d * t + side * (curve * math.sin(t * math.pi * .9) * L)
        ww = w * (1 - t) ** .8 + .004
        for e in (-1, 1):
            for k in (-1, 1):
                verts.append(tuple(c + side * (ww * .5 * e if e < 0 else ww * .1 * e) + nrm * thick * .5 * k))
    for i in range(n):
        a = i * 4
        for (p0, p1) in ((0, 2), (2, 3), (3, 1), (1, 0)):
            faces.append((a + p0, a + p1, a + 4 + p1, a + 4 + p0))
    faces.append((0, 1, 3, 2)); a = n * 4; faces.append((a + 2, a + 3, a + 1, a))
    nv_ = len(verts)
    verts += [tuple(V(p_) + nrm * .001) for p_ in verts]   # thin blade: a second, reversed skin so it reads from every side
    faces += [tuple(i + nv_ for i in reversed(f_)) for f_ in faces]
    m.add(part, hard(verts, faces, col, mat=mat, smooth_angle=None, gloss=gloss))

def _hand_open(m, part, wrist, down=(0, -1, 0), s=1.0, col=HANDC, splay=1.0, curl=.5, seed=0, tris=70, ptris=140):
    """an open reaching hand at `wrist`, fingers along `down`"""
    rnd = random.Random(seed)
    dn = V(down).normalized(); side = dn.cross(V(0, 0, 1)).normalized()
    if side.length < .1: side = V(1, 0, 0)
    fw = dn.cross(side).normalized()
    pc = V(wrist) + dn * .05 * s
    m.add(part, organic([ell(pc, (.05 * s, .055 * s, .028 * s), col)], res=.008 * s, tris=ptris, gloss=.3))
    for k in range(4):
        b = pc + dn * .045 * s + side * (k - 1.5) * .022 * s * splay
        L = (.085 - abs(k - 1.3) * .012) * s * rnd.uniform(.9, 1.1)
        p1 = b + (dn + side * (k - 1.5) * .12 * splay) .normalized() * L * .5
        p2 = p1 + (dn + fw * curl).normalized() * L * .45
        p3 = p2 + (dn * .3 + fw * curl * 1.4).normalized() * L * .3
        m.add(part, tube([b, p1, p2, p3], .011 * s, .007 * s, col, n=2, tris=tris, gloss=.3))
    t0 = pc + side * .045 * s
    m.add(part, tube([t0, t0 + (side + dn).normalized() * .04 * s, t0 + (side * .4 + dn + fw * .5).normalized() * .075 * s], .012 * s, .007 * s, col, n=2, tris=tris, gloss=.3))

def _fist(m, part, c, s=1.0, col=HANDC):
    c = V(c)
    els = [ell(c, (.045 * s, .05 * s, .04 * s), col)] + [ball(c + V((k - 1.5) * .022 * s, -.035 * s, -.03 * s), .016 * s, col) for k in range(4)]
    m.add(part, organic(els, res=.007 * s, tris=160, gloss=.35))

def _straw_tufts(m, part, ring_c, r, down, n, seed, L=.14, col=STRAW):
    rnd = random.Random(seed)
    for k in range(n):
        a = k / n * math.tau + rnd.uniform(-.2, .2)
        b = V(ring_c) + V(math.cos(a) * r, 0, math.sin(a) * r)
        tip = b + V(math.cos(a) * L * .4, -L * down, math.sin(a) * L * .4) + V(rnd.uniform(-.03, .03), 0, rnd.uniform(-.03, .03))
        m.add(part, cone_shell(b, tip, .014, mix(col, STRAW_D, rnd.random() * .6), seg=4, gloss=.15))

def _rope_helix(m, part, y0, y1, r0, r1, turns, col=ROPE, rr=.02, z0=0.0, seed=0):
    pts = []
    N = int(turns * 10)
    for i in range(N + 1):
        t = i / N; a = t * turns * math.tau
        r = r0 + (r1 - r0) * t
        pts.append((math.cos(a) * r, y0 + (y1 - y0) * t, math.sin(a) * r * .8 + z0))
    m.add(part, tube(pts, rr, rr * .9, col, n=1, tris=60 * turns, gloss=.1,
                     painter=lambda p, n, c: dark(c, .3) if math.sin((p.x + p.y + p.z) * 160) > .5 else c))

def _brim_hat(m, part, hy, r=.3, col=STRAW, crown=.11, sag=.05):
    prof = [(0, hy + .08), (r * .95, hy + .07 - sag), (r, hy + .06 - sag), (r * .95, hy + .075 - sag), (.13, hy + .095), (.12, hy + .095 + crown), (.06, hy + .11 + crown), (0, hy + .115 + crown)]
    v, f = lathe(prof, 20)
    m.add(part, hard(v, f, col, smooth_angle=None, disp=[('CLOUDS', .15, .01)], gloss=.05,
                     painter=lambda p, n, c: dark(c, .35) if math.sin(math.atan2(p.z, p.x) * 40) > .7 else c))

def v08_extras(m, d, cid):
    """props and anatomy the generic humanoid doesn't draw (v0.8 orchard and mill)"""
    hy = HY
    aL = V(m.piv['armL']); aR = V(m.piv['armR'])
    hL = V(m.piv['hand_l']); hR = V(m.piv['hand_r'])
    if cid == 'scarecrow_saint':
        # a post through its back: it was taken down from a field cross and it still carries it
        m.add('torso', tube([(0, .25, .2), (0, 1.3, .17), (0, 2.35, .16)], .05, .045, DWOOD, n=1, tris=80, zone=Z_WOOD,
                            painter=lambda p, n, c: dark(c, .3) if math.sin(p.y * 30) > .8 else c))
        m.add('torso', tube([(-.7, 1.52, .18), (0, 1.52, .17), (.7, 1.52, .18)], .04, .04, DWOOD, n=1, tris=60, zone=Z_WOOD))
        # straw bursting at neck, cuffs, hem and from the seams
        _straw_tufts(m, 'torso', (0, 1.58, 0), .08, -.6, 12, 1, L=.12)
        _straw_tufts(m, 'torso', (0, .6, 0), .3, 1.0, 16, 2, L=.2)
        for pn, ap in (('armL', aL), ('armR', aR)):
            _straw_tufts(m, pn, ap + V(0, -.62, 0), .05, 1.0, 9, 3 if pn == 'armL' else 4, L=.13)
        # halo: a ring of bent wire and straw stood behind the sack head, faintly lit like a votive
        pts = []
        for i in range(25):
            a = i / 24 * math.tau
            pts.append((math.cos(a) * .27, hy + .08 + math.sin(a) * .27, .17))
        m.add('head', tube(pts, .012, .012, hexc('#e8c060'), n=1, tris=120, mat='glow', gloss=.6))
        for i in range(12):
            a = i / 12 * math.tau
            b = V(math.cos(a) * .27, hy + .08 + math.sin(a) * .27, .17)
            m.add('head', cone_shell(b, b + V(math.cos(a) * .12, math.sin(a) * .12, 0), .012, STRAW, seg=4))
        # a burlap sack pulled over the head, eye-holes burning through
        burl = hexc('#8a7a52')
        m.add('head', organic([ell((0, hy + .02, .0), (.135, .155, .128), burl), ell((0, hy + .17, .02), (.05, .06, .05), burl)], res=.012, tris=600,
                              disp=[('CLOUDS', .04, .008)], gloss=.02, zone=Z_CLOTH,
                              painter=lambda p, n, c: dark(c, .25) if (math.sin(p.x * 260) > .6) ^ (math.sin(p.y * 260) > .6) else c))
        eyes(m, 'head', (-.045, hy + .03, -.124), (.045, hy + .03, -.124), .02, hexc(d.get('eyes', '#ffb030')))
        # stitched mouth and a rope noose round the sack neck
        m.add('head', tube([(-.05, hy - .07, -.125), (0, hy - .08, -.13), (.05, hy - .07, -.125)], .006, .006, BLACK, n=2, tris=40))
        _rope_helix(m, 'torso', 1.66, 1.69, .085, .085, 1.0, rr=.016)
        # the sickle in its right hand
        g0 = hR + V(0, -.02, 0)
        m.add('hand_r', tube([g0 + V(0, .06, 0), g0 + V(0, -.16, -.02)], .018, .016, WOOD, n=1, tris=40, zone=Z_WOOD))
        _tri_blade(m, 'hand_r', g0 + V(0, -.16, -.02), g0 + V(0, -.2, -.5), .05, hexc('#8a8478'), back=(1, 0, 0), curve=.45, n=8)
    elif cid == 'picker':
        # a deep wicker basket on its back, full of hands
        bc = V(0, 1.18, .27)
        v, f = lathe([(.15, -.24), (.2, -.2), (.24, .15), (.25, .2), (.23, .21)], 14, cap=True)
        m.add('torso', hard(*xform((v, f), m=rot(rx=-.2), t=bc), col=hexc('#5a4426'), smooth_angle=None, gloss=.05, zone=Z_WOOD,
                            painter=lambda p, n, c: dark(c, .45) if (math.sin(p.y * 90) > .6) ^ (math.sin(math.atan2(p.z - bc.z, p.x) * 22) > .4) else c))
        for k in range(5):
            a = k / 5 * math.tau
            _fist(m, 'torso', bc + V(math.cos(a) * .12, .2 + .03 * (k % 2), math.sin(a) * .1), 1.3)
        for s_ in (-1, 1):
            m.add('torso', tube([(s_ * .12, 1.6, -.02), (s_ * .16, 1.45, -.12), (s_ * .14, 1.1, -.12), (s_ * .13, 1.0, .1)], .015, .015, LEATHER, n=2, tris=60))
        for pn, hp in (('hand_l', hL), ('hand_r', hR)):
            _hand_open(m, pn, hp + V(0, -.02, 0), s=1.7, col=hexc('#bfb6a6'), splay=.8, curl=.35, seed=7 if pn == 'hand_l' else 8)
        _brim_hat(m, 'head_gear', hy, r=.34, col=hexc('#8a7650'), crown=.1, sag=.07)
    elif cid == 'drowned_one':
        rnd = random.Random(11)
        for k in range(9):   # river weed hanging off shoulders and head
            a = rnd.uniform(-1.2, 1.2) + (math.pi if k % 3 == 0 else 0)
            b = V(math.sin(a) * .2, 1.58 if k > 2 else hy + .05, math.cos(a) * .1 + .02)
            pn = 'torso' if k > 2 else 'head'
            pts = [b, b + V(rnd.uniform(-.04, .04), -.15, .03), b + V(rnd.uniform(-.06, .06), -.35, .05), b + V(rnd.uniform(-.06, .06), -.55 + rnd.uniform(0, .2), .06)]
            m.add(pn, tube(pts, .022, .006, mix(WEED, WEED_L, rnd.random()), n=2, tris=60, gloss=.6, zone=Z_HAIR))
        _rope_helix(m, 'torso', .95, 1.45, .2, .22, 2.3, rr=.022)
        # a rope end in its hand, trailing to the floor
        m.add('hand_r', tube([hR + V(0, -.03, 0), hR + V(.02, -.3, -.08), hR + V(-.02, -.6, .02), hR + V(.05, -.86, -.12)], .02, .018, dark(ROPE, .3), n=2, tris=80))
    elif cid == 'pilgrim':
        m.add('hand_r', tube([hR + V(0, .5, -.02), hR, hR + V(0, -.85, .03)], .025, .022, WOOD, n=1, tris=60, zone=Z_WOOD))
        m.add('hand_r', organic([ell(hR + V(0, .52, -.02), (.04, .05, .04), dark(WOOD, .2))], res=.01, tris=80))
        bc = V(0, 1.25, .24)
        m.add('torso', organic([ell(bc, (.17, .2, .11), hexc('#5a4a38')), ell(bc + V(0, .19, 0), (.13, .06, .09), dark(hexc('#5a4a38'), .2))], res=.015, tris=300, disp=[('CLOUDS', .06, .01)]))
        # scallop-shell token on a cord
        m.add('torso', organic([ell((0, 1.4, -.17), (.045, .04, .012), hexc('#e0d6c0'))], res=.006, tris=80))
    elif cid == 'orchardist':
        # a picker's ladder strapped to its back, standing a body-height above its hat
        for s_ in (-1, 1):
            m.add('torso', tube([(s_ * .17, .55, .3), (s_ * .15, 1.6, .28), (s_ * .13, 2.75, .27)], .026, .022, hexc('#4a3a26'), n=1, tris=60, zone=Z_WOOD))
        for k in range(9):
            y = .7 + k * .24; w = .17 - k * .004
            m.add('torso', tube([(-w, y, .29 - k * .002), (w, y, .29 - k * .002)], .016, .016, hexc('#5a4630'), n=1, tris=24, zone=Z_WOOD))
        for y in (1.15, 1.45):
            m.add('torso', tube([(-.2, y, -.1), (-.25, y, .1), (-.17, y, .28)], .014, .014, LEATHER, n=2, tris=40))
            m.add('torso', tube([(.2, y, -.1), (.25, y, .1), (.17, y, .28)], .014, .014, LEATHER, n=2, tris=40))
        # pruning shears for hands: long hooked blades, a pair on each arm, slightly open
        for pn, hp, s_ in (('hand_l', hL, -1), ('hand_r', hR, 1)):
            b = hp + V(0, .02, 0)
            m.add(pn, organic([ell(b + V(0, .03, 0), (.05, .07, .05), hexc('#3a3634')), ball(b + V(0, -.04, -.01), .035, BRASS)], res=.01, tris=160, gloss=.5))
            for e in (-1, 1):
                _tri_blade(m, pn, b + V(0, -.04, -.01), b + V(e * .08 + s_ * .3, -.62, -.42), .09, hexc('#9a968c') if e > 0 else hexc('#7a766e'),
                           back=(0, 0, 1), curve=-.08 * e, n=7, thick=.016)
            m.add(pn, tube([b + V(0, .06, 0), b + V(s_ * .03, .3, .02)], .03, .028, hexc('#4a3a26'), n=1, tris=40))
        _brim_hat(m, 'head_gear', hy, r=.36, col=hexc('#9a8660'), crown=.14, sag=.08)
        # a dangling string of hand-fruit at the apron belt
        for k in range(5):
            _fist(m, 'torso', (-.22 + k * .11, .98 - .04 * math.sin(k * 1.3) ** 2, -.27), 1.1)
    elif cid == 'millwife':
        # the millstone rope: wound round and round her wedding dress, trailing from both wrists
        _rope_helix(m, 'torso', .3, 1.1, .47, .25, 3.2, rr=.025)
        # the bridal veil: a long sheet from a wire crown, open at the face, hanging down her back to the knees
        vc = hexc('#8a887e'); verts = []; faces = []
        NA, NY = 12, 10
        for j in range(NY + 1):
            t = j / NY; y = hy + .16 - t * 1.25
            r = .14 + .22 * math.sin(min(1.0, t * 1.6) * math.pi / 2) + .05 * t
            for i in range(NA + 1):
                a = math.pi * (.2 + 1.6 * i / NA)    # skip the front quarter
                wob = .02 * math.sin(i * 1.7 + j * 1.1) * t
                verts.append((math.sin(a) * (r + wob), y, -math.cos(a) * (r + wob) * .95 + .02))
        for j in range(NY):
            for i in range(NA):
                a = j * (NA + 1) + i
                faces.append((a, a + 1, a + NA + 2, a + NA + 1))
        nv_ = len(verts)
        verts += [(x * .97, y, (z - .02) * .97 + .02) for (x, y, z) in verts]   # the inside of the veil: its own vertices (no normal cancelling)
        faces += [tuple(i + nv_ for i in reversed(f_)) for f_ in faces]
        m.add('head', hard(verts, faces, vc, smooth_angle=.9, gloss=.25, zone=Z_CLOTH, disp=[('CLOUDS', .3, .01)],
                           painter=lambda p, n, c: mix(c, WEED, .5) if p.y < .9 and noise.noise(p * 8) > .2 else c))
        cr = [(math.cos(k / 16 * math.tau) * .12, hy + .15, math.sin(k / 16 * math.tau) * .12) for k in range(17)]
        m.add('head', tube(cr, .01, .01, hexc('#8a8a70'), n=1, tris=60, mat='metal', gloss=.6))
        _rope_helix(m, 'torso', 1.12, 1.48, .24, .27, 1.4, rr=.022)
        for pn, hp in (('hand_l', hL), ('hand_r', hR)):
            m.add(pn, tube([hp, hp + V(0, -.3, .1), hp + V(.05, -.6, .02), hp + V(-.05, -.85, .2)], .022, .02, dark(ROPE, .25), n=2, tris=80))
        # a millstone tied at the small of her back
        v, f = lathe([(.04, -.06), (.21, -.06), (.22, -.04), (.22, .04), (.21, .06), (.04, .06)], 18, cap=False)
        m.add('torso', hard(*xform((v, f), m=rot(rx=math.pi / 2), t=(0, .92, .3)), col=hexc('#5a5c58'), smooth_angle=.5, gloss=.1, zone=Z_BONE,
                            disp=[('CLOUDS', .2, .01)], painter=lambda p, n, c: mix(c, WEED, .6) if noise.noise(p * 7) > .25 else c))
        rnd = random.Random(21)
        for k in range(6):   # river weed caught in the veil and hem
            b = V(rnd.uniform(-.4, .4), .2 + rnd.uniform(0, .2), rnd.uniform(-.3, .3))
            m.add('torso', tube([b, b + V(0, -.1, .04), b + V(rnd.uniform(-.05, .05), -.2, .02)], .02, .006, WEED_L, n=2, tris=40, gloss=.6))

def eel_mother(d, name):
    """quad rig re-read as an eel: a thick serpent body low to the floor, the legs are paddle fins, the head all mouth"""
    m = Model(QPIV, Z_SKIN)
    sk = hexc(d.get('skin', '#2a3430')); belly = hexc('#8a907a'); ec = hexc(d.get('eyes', '#e0ff80'))
    def bp(p, n, c):
        if n.y < -.3: c = mix(c, belly, .7)
        k = noise.noise(Vector((p.x * 18, p.y * 18, p.z * 4)))
        if k > .3: c = dark(c, .3)
        if abs(p.x) < .03 and n.y > .6: c = dark(c, .4)
        return c
    pts = [(0, .42, -.45), (.04, .42, -.15), (-.03, .42, .15), (0, .4, .4)]
    m.add('body', tube(pts, .26, .2, sk, n=3, tris=900, gloss=.75, painter=bp, disp=[('CLOUDS', .05, .006)]))
    m.add('body', organic([ell((0, .44, -.55), (.24, .22, .2), sk), ell((0, .4, .55), (.2, .19, .2), sk)], res=.02, tris=500, gloss=.75, painter=bp))
    # dorsal fin ridge
    fin = []
    for i in range(11):
        t = i / 10; z = -.45 + t * 1.0
        fin.append((0, .66 + .06 * math.sin(t * math.pi), z))
    v, f = extrude_profile([(z, y) for (_, y, z) in fin] + [(.55, .56), (-.45, .56)], .01)
    m.add('body', hard(*xform((v, f), m=rot(ry=math.pi / 2)), col=mix(sk, hexc('#6a3a30'), .4), smooth_angle=.6, gloss=.4))
    # head: blunt wedge with a gaping round maw of needle teeth
    hy = .48; hz = -.75
    m.add('head', organic([ell((0, hy, hz + .05), (.2, .17, .2), sk), ell((0, hy - .03, hz - .12), (.17, .12, .13), sk),
                           ell((0, hy - .03, hz - .2), (.12, .1, .06), None, neg=True)], res=.014, tris=900, gloss=.75, painter=bp))
    mc = V(0, hy - .03, hz - .2)
    m.add('head', organic([ell(mc + V(0, 0, .05), (.11, .09, .05), hexc('#3a0a10'))], res=.01, tris=120, gloss=.9))
    for k in range(14):
        a = k / 14 * math.tau
        b = mc + V(math.cos(a) * .11, math.sin(a) * .09, .0)
        m.add('head', cone_shell(b, b + V(-math.cos(a) * .06, -math.sin(a) * .05, .05), .012, IVORY, seg=4, gloss=.6))
    eyes(m, 'head', (-.13, hy + .07, hz - .02), (.13, hy + .07, hz - .02), .028, ec)
    for s_ in (-1, 1):   # barbels
        b = V(s_ * .12, hy - .08, hz - .14)
        m.add('head', tube([b, b + V(s_ * .08, -.08, -.05), b + V(s_ * .12, -.2, 0)], .012, .003, dark(sk, .2), n=2, tris=40))
    # fins on the leg pivots (the rig paddles them)
    for pn in ('legFL', 'legFR', 'legBL', 'legBR'):
        p = V(m.piv[pn]); s_ = -1 if pn.endswith('L') else 1
        prof = [(0, 0), (.22, -.04), (.3, -.18), (.12, -.2), (0, -.1)]
        v, f = extrude_profile(prof, .012)
        v = [(p.x + s_ * x * 1.5, p.y - .12 + y * .35 + z, p.z - y * .9) for x, y, z in v]
        m.add(pn, hard(v, f, mix(sk, hexc('#6a3a30'), .35), smooth_angle=.6, gloss=.5))
        m.add(pn, organic([ball(p, .07, sk)], res=.012, tris=80, gloss=.7))
    # the long tail, finned to a point
    tp = V(m.piv['tail'])
    m.add('tail', tube([tp + V(0, -.22, -.05), tp + V(.08, -.24, .35), tp + V(-.08, -.25, .75), tp + V(.04, -.26, 1.1), tp + V(0, -.26, 1.4)], .17, .02, sk, n=3, tris=500, gloss=.75, painter=bp))
    v, f = extrude_profile([(0, .0), (.5, .1), (1.0, .03), (1.0, -.03), (.5, -.1)], .01)
    v = [(tp.x, tp.y - .25 + y, tp.z + .45 + z * 0 + x * 1.0) for x, y, z in v]
    m.add('tail', hard(v, f, mix(sk, hexc('#6a3a30'), .4), smooth_angle=.6, gloss=.4))
    return m

def lamp_wisp(d, name):
    """floater rig: a lantern on a long crooked pole, carried by nothing; a rag tied round the pole flaps where a body should be"""
    m = Model(FPIV, Z_WOOD)
    pole = [(0, .3, .02), (.02, .9, 0), (-.02, 1.5, .02), (0, 2.1, 0), (.1, 2.32, -.02), (.28, 2.34, -.04)]
    m.add('body', tube(pole, .03, .022, hexc('#3a2a1a'), n=2, tris=180, gloss=.1,
                       painter=lambda p, n, c: dark(c, .3) if math.sin(p.y * 40) > .85 else c))
    lc = V(.3, 2.05, -.04)
    m.add('body', tube([(.28, 2.34, -.04), lc + V(0, .22, 0)], .006, .006, IRON, n=1, tris=20))
    v, f = lathe([(0, -.1), (.07, -.1), (.08, -.08), (.07, .1), (.09, .12), (.04, .19), (.01, .23), (0, .24)], 10)
    m.add('body', hard(*xform((v, f), t=lc), col=hexc('#2a2420'), mat='metal', smooth_angle=.6, gloss=.5))
    v, f = lathe([(0, -.06), (.07, -.06), (.088, .0), (.08, .08), (0, .09)], 10)
    m.add('body', hard(*xform((v, f), t=lc), col=hexc('#fff0b0'), mat='glow', smooth_angle=None))
    for k in range(4):   # cage bars
        a = k / 4 * math.tau + .4
        m.add('body', tube([lc + V(math.cos(a) * .075, -.08, math.sin(a) * .075), lc + V(math.cos(a) * .078, .1, math.sin(a) * .078)], .006, .006, IRON, n=1, tris=16))
    # the rag: a tattered strip wound round the pole and trailing in a wind that isn't there
    rnd = random.Random(4)
    for k in range(6):
        y = 1.15 + k * .06
        b = V(.0, y, .02)
        pts = [b, b + V(-.1, -.05, .12), b + V(-.12 + rnd.uniform(-.05, .05), -.18, .32), b + V(-.08, -.32 + rnd.uniform(0, .1), .5)]
        m.add('body', tube(pts, .05, .012, mix(hexc('#3a3020'), hexc('#6a5a40'), rnd.random()), n=2, tris=60, gloss=.05, zone=Z_CLOTH, disp=[('CLOUDS', .06, .01)]))
    _rope_helix(m, 'body', 1.12, 1.5, .045, .045, 2.0, rr=.015)
    # two pale wax-dripping hands hang at the rag's ends: what holds the lamp up is nearly nothing
    for pn, s_ in (('armL', -1), ('armR', 1)):
        ap = V(m.piv[pn])
        _hand_open(m, pn, ap + V(s_ * .05, -.25, 0), s=1.1, col=hexc('#e8d8a8'), curl=.6, seed=30 + s_)
        m.add(pn, tube([ap + V(s_ * .0, -.05, 0), ap + V(s_ * .04, -.25, 0)], .02, .02, hexc('#e8d8a8'), n=1, tris=30, gloss=.4))
    return m

def grasper(d, name):
    """blob rig re-read as a patch of ploughed soil that is all hands: a low mound, a sheaf of forearms reaching up
    out of the middle, and six long arms (the rig's tentacles) that sweep and grab"""
    piv = {'body': (0, 0, 0)}
    for i in range(6):
        a = i / 6 * math.tau; piv['tent%d' % i] = (math.cos(a) * .6, .3, math.sin(a) * .6)
    piv['maw'] = (0, .55, -.78)
    m = Model(piv, Z_SKIN)
    soil = hexc(d.get('soil', '#3a2a1a')); hc = hexc(d.get('skin', '#d8cdb8'))
    rnd = random.Random(8)
    els = [ell((0, .0, 0), (1.0, .32, 1.0), soil)]
    for k in range(12):
        a = rnd.uniform(0, math.tau); r_ = rnd.uniform(.3, .95)
        els.append(ball((math.cos(a) * r_, .08, math.sin(a) * r_), rnd.uniform(.15, .28), dark(soil, rnd.uniform(-.2, .2))))
    m.add('body', organic(els, res=.04, tris=900, disp=[('CLOUDS', .2, .05), ('VORONOI', .08, .02)], gloss=.05, zone=Z_LEATHER,
                          painter=lambda p, n, c: mix(c, hexc('#5a4a30'), .6) if noise.noise(p * 5) > .3 else c))
    hand_paint = lambda p, n, c: (mix(c, hexc('#8a5a50'), .45) if noise.noise(p * 9) > .35 else c) if p.y > .25 else mix(c, soil, .7)
    for k in range(7):   # the sheaf: forearms straining up from the centre
        a = k / 7 * math.tau + rnd.uniform(-.3, .3); r_ = rnd.uniform(.05, .3)
        b = V(math.cos(a) * r_, .05, math.sin(a) * r_)
        top = b + V(math.cos(a) * .25, rnd.uniform(1.0, 1.6), math.sin(a) * .25)
        m.add('body', tube([b, (b + top) * .5 + V(rnd.uniform(-.08, .08), 0, rnd.uniform(-.08, .08)), top], .07, .045, hc, n=2, tris=90, gloss=.3, painter=hand_paint))
        _hand_open(m, 'body', top, down=(math.cos(a) * .3, 1, math.sin(a) * .3), s=1.6, col=hc, curl=rnd.uniform(.2, .9), seed=k, tris=36, ptris=80)
    for k in range(4):   # fingers poking out of the turf
        a = rnd.uniform(0, math.tau); r_ = rnd.uniform(.5, .9)
        _hand_open(m, 'body', (math.cos(a) * r_, .1, math.sin(a) * r_), down=(0, 1, 0), s=1.1, col=hc, curl=.8, seed=20 + k, tris=24, ptris=60)
    for i in range(6):   # the long grabbing arms
        pn = 'tent%d' % i; p = V(piv[pn]); a = i / 6 * math.tau; ca, sa = math.cos(a), math.sin(a)
        pts = [p + V(0, -.2, 0), p + V(ca * .25, .25, sa * .25), p + V(ca * .55, .45, sa * .55), p + V(ca * .85, .2, sa * .85)]
        m.add(pn, tube(pts, .075, .05, hc, n=2, tris=200, gloss=.3, painter=hand_paint))
        _hand_open(m, pn, pts[-1], down=(ca, -.6, sa), s=1.7, col=hc, splay=1.2, curl=.5, seed=40 + i, tris=40, ptris=90)
    eyes(m, 'body', (-.08, .3, -.55), (.1, .28, -.52), .02, hexc(d.get('eyes', '#2a1a10')), glow=False)
    return m

V08_STYLE = {
    'scarecrow_saint': dict(skirt=dict(bottom=.5, flare=.38), sleeve=hexc('#6a5a3a'), fore=hexc('#6a5a3a'), legs=hexc('#4a3e28'), boots=STRAW_D, boot_h=.3,
                            belt=ROPE, no_hair=True, hair_n=0, dark_eyes=False,
                            torso_paint=lambda p, n, c: (hexc('#8a2a1a') if (abs(p.x - .08) < .07 and abs(p.y - 1.3) < .08) else
                                                         (hexc('#3a4a5a') if (abs(p.x + .1) < .06 and abs(p.y - 1.1) < .06) else
                                                          (dark(c, .4) if math.sin(p.x * 140) > .9 and n.z < 0 else c)))),
    'picker': dict(skirt=dict(bottom=.5, flare=.3), legs=hexc('#2a241c'), boots=hexc('#1a1610'), boot_h=.42, belt=hexc('#2a1a10'), no_hair=True, hair_n=0, gape=True),
    'drowned_one': dict(gape=True, gloss=.55, sleeve=hexc('#2a3438'), fore=hexc('#7a8a88'), legs=hexc('#1e2628'), bare_feet=True, skirt=dict(bottom=.55, flare=.32),
                        hair_n=6, hair_style='long', moss=.35, belt_on=False,
                        torso_paint=lambda p, n, c: (mix(c, hexc('#2a3a24'), .6) if noise.noise(p * 8) > .3 else c)),
    'pilgrim': dict(skirt=dict(bottom=.25, flare=.36), hood=hexc('#6a5a48'), belt=ROPE, boots=hexc('#3a2a1c'), boot_h=.3, hair_n=0, no_hair=True),
    'orchardist': dict(skirt=dict(bottom=.35, flare=.34, col=hexc('#5a4630')), legs=hexc('#2a2218'), boots=hexc('#1a1410'), boot_h=.5, belt=hexc('#1a120c'),
                       no_hair=True, hair_n=0, gape=True, collar=hexc('#2a2218'),
                       torso_paint=lambda p, n, c: (hexc('#5a4630') if (n.z < -.2 and abs(p.x) < .17 and p.y < 1.45) else c)),
    'millwife': dict(skirt=dict(bottom=.04, flare=.56, col=hexc('#86857a')), sleeve=hexc('#8e8c80'), fore=hexc('#8a9896'), legs=hexc('#86857a'), bare_feet=True,
                     belt_on=False, gloss=.3, hair_long=True, hair_n=10, collar=hexc('#a8a69a'), cloth=hexc('#8e8c80'),   # v1.0.2: drowned grey, not a white glare
                     torso_paint=lambda p, n, c: (mix(c, hexc('#4a5a4a'), .55) if (p.y < .5 and noise.noise(p * 6) > -.2) or noise.noise(p * 9) > .45 else c)),
}

def build_id(cid):
    t0 = time.time()
    zone_base()
    if cid in CRE or cid in BOS:
        d = (CRE.get(cid) or BOS.get(cid))['model']
        rig = d.get('rig', 'humanoid')
        if rig == 'humanoid':
            st0 = dict(CREATURE_STYLE.get(cid, {}))
            if cid in CRE:   # creature budget (6k): lighter heads/hair than the hero
                st0.setdefault('head_tris', 760); st0.setdefault('hair_n', 8); st0.setdefault('torso_tris', 860); st0.setdefault('arm_tris', 320); st0.setdefault('leg_tris', 460)
            else:            # bosses are seen big: more head detail
                st0.setdefault('head_tris', 1500)
            if cid in V08_STYLE:
                st0.update(V08_STYLE[cid])
                d = {k: v for k, v in d.items() if k not in ('hat', 'hood')}   # v0.8 draws its own hats (brims, not stovepipes)
            m = humanoid(d, st0, cid)
            if cid in V08_STYLE: v08_extras(m, d, cid)
        elif rig == 'quad': m = eel_mother(d, cid) if d.get('eel') else quad(d, cid)
        elif rig == 'floater': m = lamp_wisp(d, cid) if d.get('pole') else floater(d, cid)
        elif rig == 'blob': m = grasper(d, cid) if d.get('hands') else blob(d, cid)
        elif rig == 'swarm': m = bat(d, cid)
        elif rig == 'mimic': m = mimic(d, cid)
        else: return
        h = {'swarm': 0.3}.get(rig, 2.0)
        bk = {}
        if rig == 'blob' and d.get('scale', 1) > 2: bk = dict(grime=0.07, cav_k=0.7)   # no per-vertex speckle at boss scale
        export(m, cid, height=h, ao_dist=0.2 if rig != 'swarm' else 0.03, floor_ao=rig not in ('swarm', 'floater'), **bk)
    elif cid.startswith('npc_') and (cid.endswith('_road') or cid.endswith('_road5') or cid.endswith('_home5')) and cid.rsplit('_', 1)[0][4:] in SUR:
        sid = cid.rsplit('_', 1)[0][4:]
        export(road_npc(sid, SUR[sid], cid.endswith('_road5'), cid.endswith('_home5')), cid)
    elif cid.startswith('npc_town_'):
        tid = cid[9:]
        if tid in TOWN: export(town_npc(tid, TOWN[tid]), cid)
    elif cid.startswith('npc_'):
        sid = cid[4:]; s = SUR[sid]
        cl_ = npc_cloth(sid, s)    # survivors' identity colours, muted into the grimy world
        d = {"rig": "humanoid", "skin": "#a8846a", "cloth": '#%02x%02x%02x' % tuple(int(x * 255) for x in cl_), "hair": "#3a2a1a"}
        st = npc_style(sid, s); st.setdefault('stubble', sid in ('blacksmith', 'carpenter', 'scout'))
        export(humanoid(d, st, cid), cid)
    elif cid == 'shrine_statue':
        export(humanoid({"rig": "humanoid", "skin": "#8a8a86", "cloth": "#77777a", "stone": True}, {'skirt': dict(bottom=.25, flare=.34), 'bare_feet': True, 'hood': hexc('#77777a'), 'dark_eyes': True}, cid), cid)
    elif cid.startswith('wp_'):
        export_simple(cid, 'wp', relic_weapon_shells(cid[3:]) if cid[3:] in RELIC_WP else weapon_shells(cid[3:]))
    elif cid.startswith('oh_'):
        export_simple(cid, 'oh', relic_offhand_shells(cid[3:]) if cid[3:] in RELIC_OH else offhand_shells(cid[3:]))
    elif cid.startswith('eq_'):
        _, slot, fam = cid.split('_', 2)
        if fam.startswith('s_'):   # v0.6 relic set look (real colours, attached untinted)
            export(relic_shells(slot, fam), cid, ao_dist=0.06, floor_ao=False, grime=0.08)
        else:
            export(eq_shells(slot, fam), cid, ao_dist=0.06, floor_ao=False, grime=0.1)
    else:
        for i, cl in enumerate(CLS):
            key = cl.get('id', '')
            if key == cid:
                export(build_class(cid, cl), 'class_' + cid)
    print("  %s %.1fs" % (cid, time.time() - t0))

# tan identity colours read as bare skin on a shirt-shaped torso: give those survivors real fabric colours
NPC_CLOTH = {'blacksmith': '#4c4842', 'carpenter': '#5e5a44', 'cook': '#4e4640', 'quartermaster': '#5a4232', 'physician': '#5c5a56'}
APRON = hexc('#8a8272')   # v1.0.2: the cook's linen apron, a step down so it no longer glares
def npc_cloth(sid, s):
    if sid in NPC_CLOTH: return hexc(NPC_CLOTH[sid])
    c0 = hexc(s['color']); g_ = sum(c0) / 3.0
    return dark(mix(c0, (g_, g_, g_), .4), .25)

def npc_style(sid, s):
    c = npc_cloth(sid, s)
    def shirt(p, n, col):   # button placket + seams so the torso reads as a garment, not a body
        if col == c or col is c:
            if n.z < -.45 and abs(p.x) < .011 and 1.1 < p.y < 1.52: return dark(c, .4) if math.sin(p.y * 160) > .6 else dark(c, .22)
            if abs(abs(p.x) - .17) < .008 and p.y > 1.2: return dark(c, .25)
        return col
    st = dict(legs=dark(c, .5), boots=hexc('#3a2a1e'), collar=dark(c, .3), cuff=dark(c, .25), torso_paint=shirt)
    if sid == 'blacksmith':   # linen work shirt with rolled sleeves under a scorched leather apron
        shirt = hexc('#4c4842')
        st.update(sleeve=shirt, fore=hexc('#a8846a'), cuff=dark(shirt, .15), collar=dark(shirt, .1), skirt=dict(bottom=.6, flare=.3, col=LEATHER), beard=hexc('#3a2a1a'), beard_len=.1,
                  torso_extra=[ell((0, 1.17, -.115), (.185, .2, .05), dark(LEATHER, .1), blend=.004), ell((0, 1.36, -.135), (.11, .07, .035), dark(LEATHER, .1), blend=.004)])
    if sid == 'physician': st.update(skirt=dict(bottom=.45, flare=.32), hat=True, hat_col=hexc('#1a1a1a'), hem_col=dark(c, .35))
    if sid == 'occultist': st.update(hood=dark(c, .2), skirt=dict(bottom=.25, flare=.34))
    if sid == 'cook': st.update(skirt=dict(bottom=.5, flare=.36, col=APRON), torso_extra=[ell((0, 1.17, -.05), (.24, .17, .17), c), ell((0, 1.24, -.1), (.17, .2, .06), APRON)], pouch_side=-1)
    if sid == 'scout': st.update(hood=dark(c, .2), cape=dark(c, .3), cape_hem=.6)
    if sid == 'researcher': st.update(skirt=dict(bottom=.5, flare=.3), hands=hexc('#2a2a2a'))
    if sid == 'carpenter': st.update(sleeve=dark(c, .1), beard=hexc('#5a4030'), beard_len=.05)
    if sid == 'quartermaster': st.update(skirt=dict(bottom=.35, flare=.34), hair_long=True)
    return st

# ================================================================== v0.7 townsfolk (townart): npc_town_<id> from data/townsfolk.json
try:
    TOWN = jl('townsfolk')
except Exception:
    TOWN = {}

def town_npc(tid, t):
    pal = t.get('palette', {})
    P = lambda k, d: hexc(pal.get(k, d))
    build = t.get('build', 'average')
    fat = {'broad': 1.32, 'heavy': 1.38, 'child': 0.95}.get(build, 1.0)
    thin = build in ('thin', 'slight', 'lean')
    cloth = P('cloth', '#555555'); shirt = P('shirt', '#888888'); acc = P('accent', '#777777'); skin = P('skin', '#c8a888')
    d = {"rig": "humanoid", "skin": pal.get('skin', '#c8a888'), "cloth": pal.get('cloth', '#555555'), "hair": pal.get('hair', '#3a2a1a'), "fat": fat, "thin": thin}
    st = dict(head_tris=1000, hair_n=10, torso_tris=950, arm_tris=380, leg_tris=480, legs=dark(cloth, .35), boots=hexc('#2e241c'), collar=dark(cloth, .25), cuff=dark(cloth, .2))
    w = 0.5 * fat * (0.7 if thin else 1.0)
    hr = V(w / 2 + .04, .88, 0); hl = V(-(w / 2 + .04), .88, 0)
    hy = HY
    extra = []   # (part, shell)
    zreg(shirt, Z_CLOTH); zreg(acc, Z_CLOTH)
    if tid == 'innkeeper':
        st.update(sleeve=shirt, fore=skin, cuff=dark(shirt, .15), collar=dark(shirt, .1), beard=hexc('#8a8a84'), beard_len=.11, no_hair=True, stubble=False,
                  skirt=dict(bottom=.42, flare=.34, col=dark(LEATHER, .05)),
                  torso_extra=[ell((0, 1.2, -.13 * fat), (.2 * fat, .22, .05), dark(LEATHER, .05), blend=.004), ell((0, 1.4, -.15 * fat), (.12, .08, .035), dark(LEATHER, .05), blend=.004)])
        v, f = lathe([(0, 0), (.045, 0), (.05, .02), (.042, .1), (.048, .11), (0, .11)], 10)   # pewter cup
        extra.append(('hand_r', hard(*xform((v, f), t=hr + V(0, -.08, -.05)), col=hexc('#8a8c90'), mat='metal', smooth_angle=None, gloss=.8)))
        v, f = box(.1, .16, .05, (0, 0, 0))   # polishing rag
        extra.append(('hand_l', hard(*xform((v, f), m=rot(rz=.3), t=hl + V(0, -.1, -.02)), col=hexc('#cfc6ae'), bevel=.01, subsurf=1, disp=[('CLOUDS', .05, .01)])))
        v, f = lathe([(.0, -.05), (.04, -.05), (.04, .05), (.02, .07), (0, .075)], 8)   # the little brass lantern on his belt, always lit
        extra.append(('torso', hard(*xform((v, f), t=V(w * .5, 1.0, -.08)), col=hexc('#ffb040'), mat='glow', smooth_angle=None)))
        v, f = lathe([(.045, -.06), (.05, .055), (.025, .08)], 8)
        extra.append(('torso', hard(*xform((v, f), t=V(w * .5, 1.0, -.08)), col=hexc('#c89a3a'), mat='metal', smooth_angle=None, solid=.004, gloss=.7)))
    elif tid == 'bellringer':
        st.update(skirt=dict(bottom=.2, flare=.3), collar=dark(cloth, .1), hands=acc, hair_long=True, hair_style='long', hair_n=12, stubble=True,
                  torso_paint=lambda p, n, c: (dark(c, .5) if (n.z < -.5 and abs(p.x) < .012 and math.sin(p.y * 95) > .5) else c))
        pts = []
        for k in range(14):   # a coil of bell rope over the right shoulder, slung across the chest
            a = k / 13 * math.tau
            pts.append(V(.06 + math.cos(a) * .17, 1.36 + math.sin(a) * .26, -.0 + math.sin(a) * .06 - .02))
        extra.append(('torso', tube(pts, .022, .022, ROPE, n=2, tris=260)))
        extra.append(('torso', tube([V(.2, 1.56, -.08), V(.02, 1.3, -.17), V(-.2, 1.04, -.12)], .024, .024, dark(ROPE, .1), n=2, tris=120)))
        for s_ in (-1, 1):   # wax plugs
            extra.append(('head', hard(*uvsphere(.014, (s_ * .145, hy - .01, .0), seg=6, rings=4), col=hexc('#e0d0a0'), smooth_angle=None, gloss=.5)))
    elif tid == 'widow':
        st.update(skirt=dict(bottom=.04, flare=.36), collar=hexc('#121214'), cuff=hexc('#d8d4c8'), hair_long=False, hair_n=8, boots=hexc('#141214'))
        v, f = lathe([(0, hy + .125), (.105, hy + .12), (.11, hy + .15), (.095, hy + .185), (0, hy + .19)], 14)   # a small black mourning hat
        extra.append(('head', hard(*xform((v, f), m=rot(rx=-.12), t=V(0, -.045, .0)), col=hexc('#101012'), smooth_angle=None, gloss=.15)))
        def wveil(u, v_):   # the veil: pinned at the hat, hanging over the face only (the bun shows behind)
            a = -math.pi / 2 + (u - .5) * 2.1
            r = .122 + .05 * math.sqrt(v_) + .004 * math.sin(u * 37.0) * v_
            return (math.cos(a) * r, hy + .1 - v_ * .14, math.sin(a) * r + .015)   # a short veil: to the nose, the mouth shows
        v_, f_ = sheet(1, 1, 16, 7, wveil)
        extra.append(('head', hard(v_, f_, hexc('#141418'), solid=0.005, smooth_angle=None, gloss=.2,
                                   painter=lambda p, n, c: (dark(skin, .5) if (math.sin(math.atan2(p.z, p.x) * 70.0) * math.sin(p.y * 260.0) > -.2 and p.z < -.08) else c))))   # a net veil: the face shows through
        v, f = lathe([(0, 0), (.09, .0), (.11, .012), (.125, .022), (.12, .026), (.1, .016), (0, .014)], 18)   # the white plate held to her chest
        extra.append(('torso', hard(*xform((v, f), m=rot(rx=-math.pi / 2 + .7), t=V(0, 1.24, -.2)), col=hexc('#dcd8ce'), smooth_angle=None, gloss=.6,
                                   painter=lambda p, n, c: dark(c, .3) if abs(math.hypot(p.x, p.y - 1.24) - .085) < .006 else c)))
        v, f = box(.13, .03, .1, (0, 0, 0))
        extra.append(('torso', hard(*xform((v, f), m=rot(rx=.7), t=V(.03, 1.15, -.2)), col=hexc('#f0ece2'), bevel=.01, subsurf=1)))
        extra.append(('head', hard(*uvsphere(.06, (0, hy + .05, .12)), col=hexc('#9a9894'), smooth_angle=None, disp=[('CLOUDS', .02, .006)])))   # bun
    elif tid == 'treecounter':
        st.update(sleeve=cloth, cuff=dark(cloth, .3), skirt=dict(bottom=.52, flare=.3), legs=shirt, boot_h=.22, hair_n=8, stubble=False,
                  arm_extra=[])
        for side, pn in ((-1, 'armL'), (1, 'armR')):   # chalk tallies down both sleeves
            ap = V(m_piv_arm(w, side))
            for k in range(7):
                v, f = box(.006, .045, .012, (0, 0, 0))
                extra.append((pn, hard(*xform((v, f), m=rot(rz=(.5 if k % 5 == 4 else 0) * side), t=ap + V(side * .055, -.18 - (k // 5) * .1 - 0.0, -.03 + (k % 5) * .014)), col=hexc('#e8e4d8'), smooth_angle=None)))
        v, f = lathe([(0, 0), (.15, .0), (.16, .03), (.13, .06), (0, .07)], 14)   # flat cap with a peak
        extra.append(('head', hard(*xform((v, f), t=V(0, hy + .1, .01)), col=dark(cloth, .2), smooth_angle=None, disp=[('CLOUDS', .05, .006)])))
        v, f = box(.2, .015, .09, (0, 0, 0))
        extra.append(('head', hard(*xform((v, f), m=rot(rx=.2), t=V(0, hy + .105, -.15)), col=dark(cloth, .3), bevel=.006)))
        v, f = lathe([(.0, 0), (.012, 0), (.012, .05), (0, .05)], 6)   # chalk
        extra.append(('hand_r', hard(*xform((v, f), m=rot(rx=math.pi / 2), t=hr + V(0, -.07, -.03)), col=hexc('#f4f2ea'), smooth_angle=None)))
    elif tid == 'miller':
        flour = lambda p, n, c: light(c, .25 + .15 * max(0.0, noise.noise(Vector((p.x * 20, p.y * 20, p.z * 20)))))
        st.update(sleeve=cloth, fore=cloth, skirt=dict(bottom=.55, flare=.36, col=shirt), legs=light(cloth, .1), boots=hexc('#1a1814'), boot_h=.42, belt=hexc('#4a3a2a'),
                  hair_n=6, stubble=True, torso_paint=flour)
        v, f = uvsphere(.15, (0, 0, 0), seg=12, rings=7, sc=(1.05, .55, 1.1))   # soft floury cap
        extra.append(('head', hard(*xform((v, f), t=V(0, hy + .1, .03)), col=light(cloth, .15), smooth_angle=None, disp=[('CLOUDS', .06, .01)])))
        v, f = uvsphere(.2, (0, 0, 0), seg=12, rings=8, sc=(1.0, .75, 1.5))   # half-full sack over the left shoulder
        extra.append(('torso', hard(*xform((v, f), m=rot(rx=.3, rz=-.5), t=V(-w * .45, 1.62, .06)), col=hexc('#c8c0ac'), smooth_angle=None, disp=[('CLOUDS', .08, .02)],
                                   painter=lambda p, n, c: dark(c, .25) if abs(p.z - .06) < .015 else c)))
    elif tid == 'apprentice':
        mud = lambda p, n, c: (mix(c, hexc('#2e2418'), .7) if p.y < .55 else c)
        st.update(skirt=dict(bottom=.58, flare=.34), legs=dark(cloth, .4), boots=hexc('#2e2418'), boot_h=.5, hair_n=9, stubble=False,
                  torso_extra=[ell((0, 1.57, -.01), (.16, .06, .14), acc, blend=.006)])
        extra.append(('torso', tube([V(.06, 1.56, -.12), V(.09, 1.4, -.15), V(.08, 1.15, -.15)], .04, .03, acc, n=2, tris=90)))
        extra.append(('torso', tube([V(-.08, 1.56, .1), V(-.12, 1.42, .16), V(-.1, 1.2, .18)], .04, .03, dark(acc, .1), n=2, tris=90)))
        # the spade, taller than its owner, planted at the right side and held near the top
        extra.append(('hand_r', tube([hr + V(0, .45, -.02), hr + V(0, -.05, -.02), hr + V(0, -.55, -.02)], .018, .018, WOOD, n=1, tris=60)))
        v, f = box(.04, .14, .04, (0, 0, 0))
        extra.append(('hand_r', hard(*xform((v, f), m=rot(rz=math.pi / 2), t=hr + V(0, .47, -.02)), col=DWOOD, smooth_angle=None)))
        v, f = box(.2, .26, .015, (0, 0, 0))
        extra.append(('hand_r', hard(*xform((v, f), m=rot(ry=math.pi / 2), t=hr + V(0, -.68, -.02)), col=hexc('#5a5c60'), mat='metal', bevel=.006, gloss=.4,
                                     painter=lambda p, n, c: mix(c, hexc('#3a2e20'), .6) if p.y < hr.y - .72 else c)))
    elif tid == 'schoolmistress':
        st.update(skirt=dict(bottom=.04, flare=.32), collar=hexc('#e8e4d8'), cuff=hexc('#d8d4c8'), hair_n=8, stubble=False,
                  torso_paint=lambda p, n, c: (hexc('#1a1e30') if (n.z < -.5 and abs(p.x) < .01 and math.sin(p.y * 120) > .6) else c))
        extra.append(('head', hard(*uvsphere(.065, (0, hy + .04, .13)), col=hexc('#4a3a2e'), smooth_angle=None, disp=[('CLOUDS', .02, .006)])))   # hard bun
        for s_ in (-1, 1):   # round wire spectacles
            pts = [V(s_ * .045 + math.cos(k / 8 * math.tau) * .026, hy + .005 + math.sin(k / 8 * math.tau) * .024, -.152) for k in range(9)]
            extra.append(('head', tube(pts, .003, .003, hexc('#a8a8a0'), n=1, mat='metal', tris=48)))
        extra.append(('head', tube([V(-.02, hy + .01, -.152), V(.02, hy + .01, -.152)], .003, .003, hexc('#a8a8a0'), n=1, mat='metal', tris=12)))
        v, f = box(.22, .3, .02, (0, 0, 0))   # slate against her hip
        extra.append(('hand_l', hard(*xform((v, f), m=rot(ry=math.pi / 2 - .2), t=hl + V(-.03, -.08, -.06)), col=hexc('#3a2a1c'), bevel=.004)))
        v, f = box(.19, .26, .024, (0, 0, 0))
        extra.append(('hand_l', hard(*xform((v, f), m=rot(ry=math.pi / 2 - .2), t=hl + V(-.03, -.08, -.06)), col=hexc('#202422'), smooth_angle=None)))
        extra.append(('hand_r', tube([hr + V(0, .02, -.02), hr + V(.01, -.3, -.1), hr + V(.02, -.55, -.16)], .005, .003, hexc('#6a5a3a'), n=1, tris=30)))   # willow switch
    elif tid == 'traveller':
        st.update(skirt=dict(bottom=.22, flare=.38), collar=dark(cloth, .2), boots=hexc('#141210'), hair_n=8, stubble=True,
                  torso_paint=lambda p, n, c: light(c, .08 * max(0.0, noise.noise(Vector((p.x * 9, p.y * 9, p.z * 9))))))
        v, f = lathe(dyp([(0, 1.96), (.36, 1.955), (.37, 1.965), (.34, 1.975), (.13, 1.985), (.125, 2.09), (.1, 2.11), (0, 2.115)]), 24)   # wide brim
        extra.append(('head', hard(v, f, hexc('#3a2e22'), smooth_angle=None, disp=[('CLOUDS', .1, .01)], gloss=.05,
                                  painter=lambda p, n, c: dark(c, .35) if abs(p.y - 2.0 - DY) < .02 else c)))
        v, f = box(.46, .32, .13, (0, 0, 0))   # suitcase
        base = hr + V(.04, -.27, -.02)
        extra.append(('hand_r', hard(*xform((v, f), m=rot(ry=math.pi / 2), t=base), col=hexc('#5a3a22'), bevel=.02, subsurf=1, disp=[('CLOUDS', .05, .004)], gloss=.25,
                                     painter=lambda p, n, c: dark(c, .35) if abs(p.y - base.y) < .012 else c)))
        v, f = box(.05, .07, .004, (0, 0, 0))
        extra.append(('hand_r', hard(*xform((v, f), m=rot(rz=.3), t=base + V(.07, .13, -.12)), col=hexc('#e8dcc0'), smooth_angle=None)))
        extra.append(('hand_r', tube([base + V(0, .14, -.06), base + V(0, .2, -.03), base + V(0, .14, .06)], .012, .012, dark(LEATHER, .3), n=2, tris=40)))
    m = humanoid(d, st, 'npc_town_' + tid)
    for part, sh in extra: m.add(part, sh)
    return m

def m_piv_arm(w, side):
    return (side * (w / 2 + .04), 1.53, 0)


# ================================================================== v0.9 Kindred (kinart): survivors in road gear + rank-5 home looks
# npc_<sid>_road: the refuge survivor (same face, colours, hat, beard) equipped for the woods: weapon/tool in hand, pack, armour bits.
# npc_<sid>_home5: rank 5 at the refuge: the refuge look with the sash and keepsake (Models swaps it in by bond rank).
# npc_<sid>_road5: rank 5: the road gear plus a bond sash and a keepsake (Osric's nail-studded apron and antler blade, Ilse's lamp, ...).
SASH = hexc('#8a3a22'); SASH_GOLD = hexc('#c8a050'); GLASS = hexc('#9ab8b0')

def _strap(m, a, b, col=None, r=.022, part='torso', tris=60):
    m.add(part, tube([V(a), (V(a) + V(b)) * .5 + V(0, 0, 0), V(b)], r, r, col or dark(LEATHER, .1), n=1, tris=tris))

def _bandolier(m, col, front_z=-.16, back_z=.15, flip=False):
    """a strap from one shoulder across chest and back to the other hip (reads as 'equipped')."""
    s_ = -1 if flip else 1
    pts = [V(s_ * .16, 1.56, -.06), V(s_ * .07, 1.38, front_z - .02), V(-s_ * .07, 1.18, front_z), V(-s_ * .19, 1.02, -.04),
           V(-s_ * .2, 1.0, .06), V(-s_ * .08, 1.18, back_z), V(s_ * .08, 1.4, back_z), V(s_ * .16, 1.56, .07)]
    m.add('torso', tube(pts, .024, .024, col, n=2, tris=220))
    return pts

def _pack(m, c, sx=.34, sy=.4, sz=.18, col=None, flap=None, straps=True):
    """a canvas/leather pack on the back; c is its centre (back is +z)."""
    col = col or hexc('#5a4a34')
    v, f = box(sx, sy, sz, (0, 0, 0))
    m.add('torso', hard(*xform((v, f), t=V(c)), col=col, bevel=.03, subsurf=1, disp=[('CLOUDS', .06, .008)], gloss=.05,
                        painter=lambda p, n, cc: dark(cc, .3) if abs(p.y - (c[1] + sy * .2)) < .01 else cc))
    v, f = box(sx * 1.04, sy * .36, sz * 1.08, (0, 0, 0))   # flap
    m.add('torso', hard(*xform((v, f), m=rot(rx=.08), t=V(c) + V(0, sy * .34, .005)), col=flap or dark(col, .2), bevel=.02, subsurf=1, disp=[('CLOUDS', .05, .006)]))
    if straps:
        for s_ in (-1, 1):
            m.add('torso', tube([V(s_ * .1, 1.57, .02), V(s_ * .12, 1.6, -.1), V(s_ * .12, 1.4, -.15), V(s_ * .1, 1.18, -.1), V(s_ * .1, 1.1, c[2] - sz * .5)],
                                .018, .018, dark(LEATHER, .2), n=2, tris=90))

def _bedroll(m, c, L=.42, r=.08, col=None, ax='x'):
    col = col or hexc('#6a5a44')
    v, f = lathe([(0, -L / 2), (r * .9, -L / 2), (r, -L / 2 + .02), (r, L / 2 - .02), (r * .9, L / 2), (0, L / 2)], 12)
    m.add('torso', hard(*xform((v, f), m=rot(rz=math.pi / 2) if ax == 'x' else None, t=V(c)), col=col, smooth_angle=None, disp=[('CLOUDS', .07, .008)],
                        painter=lambda p, n, cc: dark(cc, .35) if (abs(abs(p.x - c[0]) - L * .3) < .015) else cc))

def _pauldron(m, side, col, rim=None, layers=2):
    ap = V(side * .29, 1.53, 0)
    for k in range(layers):
        v, f = uvsphere(.12 - k * .012, (0, 0, 0), seg=12, rings=6, sc=(1.0, .55, 1.05))
        v = [p for p in v]; v, f = (v, f)
        m.add('armR' if side > 0 else 'armL', hard(*xform((v, f), m=rot(rz=-side * (.35 + k * .2)), t=ap + V(side * (.025 + k * .03), .03 - k * .07, 0)), col=col,
                                                   smooth_angle=None, solid=.006, gloss=.35, mat='metal' if col in (IRON, STEEL) else 'body',
                                                   painter=(lambda p, n, cc, rim=rim: (rim if rim and n.y < -.3 else cc))))

def _sash(m, col=SASH, trim=SASH_GOLD):
    """the bond sash: a woven band over the left shoulder to the right hip, a knot and two tails."""
    pts = [V(-.17, 1.58, -.02), V(-.1, 1.44, -.165), V(.02, 1.26, -.17), V(.14, 1.08, -.15), V(.2, 1.0, -.06), V(.18, 1.02, .08),
           V(.06, 1.24, .15), V(-.08, 1.44, .14), V(-.17, 1.58, .05)]
    def sp(p, n, c):
        if math.sin((p.x + p.y) * 90) > .82: return trim
        return c
    m.add('torso', tube(pts, .032, .032, col, n=2, tris=260, painter=sp))
    m.add('torso', organic([ell((.17, 1.03, -.13), (.05, .045, .035), col)], res=.01, tris=90))
    for k, dx in enumerate((-.015, .03)):
        m.add('torso', tube([V(.17 + dx, 1.0, -.14), V(.18 + dx * 1.5, .9, -.15), V(.17 + dx * 2, .78, -.13)], .022, .016, col, n=1, tris=50, painter=sp))

def _blade(m, part, base, tip, w, col=STEEL, thick=.012):
    _tri_blade(m, part, base, tip, w, col, thick=thick)

def road_extras(m, sid, w, r5=False, home=False):
    hr = V(w / 2 + .04, .88, 0); hl = V(-(w / 2 + .04), .88, 0)
    hy = HY
    if sid == 'blacksmith':
        if r5:   # the antler blade from his quest, worn across his back; the sash
            bz = .19 if home else .31
            _tri_blade(m, 'torso', V(-.12, 1.25, bz), V(.3, 1.95, bz), .08, STEEL, thick=.012)   # the antler blade, over his back
            m.add('torso', tube([V(-.3, 1.0, bz), V(-.12, 1.25, bz)], .018, .018, BONE, n=1, tris=40))
            for k in range(3):   # antler tines on the hilt
                b = V(-.27 + k * .05, 1.04 + k * .07, bz)
                m.add('torso', tube([b, b + V(-.07, .05, .0), b + V(-.1, .11, .02)], .014, .006, BONE, n=1, tris=30))
            rnd_ = random.Random(5)
            for k in range(26):   # the apron studded with nails pulled out of the woods
                x = rnd_.uniform(-.16, .16); y = rnd_.uniform(.7, 1.3)
                z = -.135 if y > .95 else -.135 - (.95 - y) * .45
                m.add('torso', hard(*uvsphere(.011, (x, y, z), seg=5, rings=3), col=light(IRON, .3), mat='metal', smooth_angle=None, gloss=.8))
            _sash(m); return
        # forge maul, head down at his side
        m.add('hand_r', tube([hr + V(0, .14, -.01), hr + V(0, -.2, -.03), hr + V(0, -.5, -.06)], .019, .022, WOOD, n=1, tris=60))
        v, f = box(.12, .14, .26, (0, 0, 0))
        m.add('hand_r', hard(*xform((v, f), t=hr + V(0, -.56, -.07)), col=IRON, mat='metal', bevel=.012, gloss=.55,
                             painter=lambda p, n, c: light(c, .35) if abs(n.z) > .8 else c))
        for dz in (-.1, .1):
            v, f = box(.13, .15, .02, (0, 0, 0))
            m.add('hand_r', hard(*xform((v, f), t=hr + V(0, -.56, -.07 + dz)), col=dark(IRON, .3), mat='metal', smooth_angle=None))
        # iron-rimmed round shield on the left forearm, facing out
        sc_ = hl + V(-.07, .2, -.02)
        v, f = lathe([(0, -.03), (.29, -.02), (.3, 0), (.29, .02), (.1, .04), (0, .045)], 20)
        def sp(p, n, c):
            r_ = math.hypot(p.y - sc_.y, p.z - sc_.z)
            if r_ > .27: return IRON
            if abs(math.sin((p.z - sc_.z) * 30)) < .08: return dark(c, .4)
            return c
        m.add('hand_l', hard(*xform((v, f), m=rot(rz=math.pi / 2), t=sc_), col=hexc('#5a3e26'), smooth_angle=.5, painter=sp, disp=[('CLOUDS', .05, .004)]))
        v, f = uvsphere(.07, (0, 0, 0), seg=10, rings=5, sc=(.6, 1, 1))
        m.add('hand_l', hard(*xform((v, f), t=sc_ + V(-.045, 0, 0)), col=IRON, mat='metal', smooth_angle=None, gloss=.6))
        _pauldron(m, -1, dark(LEATHER, .05), rim=IRON, layers=2)
        _pauldron(m, 1, IRON, layers=1)
        m.add('torso', organic([ell((0, 1.6, .0), (.15, .045, .13), IRON)], res=.012, tris=160, gloss=.5, mat='metal'))   # iron gorget
        _pack(m, (0, 1.3, .22), sx=.3, sy=.32, sz=.14, col=dark(LEATHER, .05))
        _bedroll(m, (0, 1.53, .23), L=.38, r=.07)
        m.add('torso', tube([V(.12, 1.18, .3), V(.14, .98, .3), V(.12, .82, .3)], .012, .012, IRON, n=1, tris=30, mat='metal'))   # tongs on the pack
        m.add('torso', tube([V(.16, 1.18, .3), V(.17, .98, .3), V(.18, .82, .3)], .012, .012, IRON, n=1, tris=30, mat='metal'))
    elif sid == 'physician':
        if r5:   # a white stole and a silver watch chain (the hours she bought back)
            lb = V(.27, .86, -.14)   # the brass lamp she keeps lit for whoever is still out
            m.add('torso', tube([V(.2, 1.02, -.12), lb + V(0, .11, 0)], .004, .004, BRASS, n=1, tris=10, mat='metal'))
            v, f = lathe([(.0, -.05), (.04, -.05), (.04, -.035), (.034, .055), (.044, .07), (.018, .095), (.0, .1)], 8)
            m.add('torso', hard(*xform((v, f), t=lb), col=BRASS, mat='metal', smooth_angle=.6, gloss=.7))
            v, f = lathe([(.0, -.03), (.029, -.03), (.032, .015), (.027, .05), (0, .053)], 10)
            m.add('torso', hard(*xform((v, f), t=lb), col=hexc('#ffc060'), mat='glow', smooth_angle=None))
            _sash(m, col=hexc('#6a2228'), trim=LINEN); return
        # doctor's bag in the left hand
        base = hl + V(-.02, -.22, -.02)
        v, f = lathe([(0, -.13), (.1, -.13), (.13, -.08), (.12, .06), (.04, .1), (0, .1)], 14)
        m.add('hand_l', hard(*xform((v, f), m=rot(rx=math.pi / 2), s=(1, 1.7, 1), t=base), col=hexc('#2a1a14'), smooth_angle=.6, gloss=.35, disp=[('CLOUDS', .05, .004)],
                             painter=lambda p, n, c: BRASS if abs(p.y - (base.y + .09)) < .012 else c))
        m.add('hand_l', tube([base + V(0, .08, -.1), base + V(0, .2, 0), base + V(0, .08, .1)], .012, .012, dark(LEATHER, .3), n=2, tris=40))
        # bandage roll in the right hand, a tail of linen hanging
        v, f = lathe([(0, -.05), (.04, -.05), (.045, -.04), (.045, .04), (.04, .05), (0, .05)], 12)
        m.add('hand_r', hard(*xform((v, f), m=rot(rz=math.pi / 2), t=hr + V(-.01, -.05, -.06)), col=LINEN, smooth_angle=None, disp=[('CLOUDS', .05, .004)]))
        m.add('hand_r', tube([hr + V(-.01, -.09, -.08), hr + V(.02, -.25, -.07), hr + V(.0, -.38, -.05)], .022, .02, LINEN, n=1, tris=40))
        # bandolier of tonic vials, white armband
        pts = _bandolier(m, dark(LEATHER, .1))
        for k in range(5):
            t_ = .2 + k * .12; i0 = int(t_ * 3); p = pts[1].lerp(pts[3], (t_ - .1) / .7)
            v, f = lathe([(0, 0), (.016, 0), (.018, .05), (.009, .065), (.009, .08), (0, .08)], 8)
            m.add('torso', hard(*xform((v, f), t=p + V(0, -.04, -.025)), col=(hexc('#7aa08a') if k % 2 else hexc('#a87a4a')), smooth_angle=None, gloss=.9))
        m.add('armL', organic([ell(V(-.31, 1.34, 0), (.07, .04, .07), LINEN)], res=.01, tris=80))
        # short shoulder cape against the rain
        m.add('torso', organic([ell((0, 1.5, .03), (.25, .14, .19), dark(hexc('#2a2a30'), 0)), ell((0, 1.42, .05), (.27, .1, .2), dark(hexc('#2a2a30'), .1))], res=.016, tris=300,
                               disp=[('CLOUDS', .06, .008)]))
        _pack(m, (.0, 1.15, .2), sx=.24, sy=.22, sz=.1, col=hexc('#3a3028'), straps=False)
    elif sid == 'carpenter':
        if r5:   # the carved bird he made for the road, on a thong; a new leather cap
            m.add('torso', tube([V(-.08, 1.58, -.08), V(0, 1.36, -.17), V(.08, 1.58, -.08)], .005, .005, dark(LEATHER, .2), n=2, tris=40))
            m.add('torso', organic([ell((0, 1.33, -.18), (.03, .022, .045), hexc('#c8a060')), ell((0, 1.345, -.21), (.014, .014, .016), hexc('#c8a060'))], res=.006, tris=90))
            v, f = lathe([(0, 0), (.15, 0), (.155, .03), (.12, .08), (0, .1)], 14)
            m.add('head', hard(*xform((v, f), t=V(0, hy + .07, .01)), col=hexc('#5a3a22'), smooth_angle=None, disp=[('CLOUDS', .05, .005)]))
            _sash(m); return
        # hatchet in the right hand
        m.add('hand_r', tube([hr + V(0, .1, -.02), hr + V(0, -.15, -.04), hr + V(0, -.4, -.06)], .016, .018, WOOD, n=1, tris=50))
        _tri_blade(m, 'hand_r', hr + V(0, -.36, -.06), hr + V(0, -.36, -.22), .1, STEEL, thick=.014)
        # plank bundle on a pack frame
        for k, (dx, h) in enumerate(((-.09, 1.25), (-.03, 1.3), (.03, 1.2), (.09, 1.28))):
            v, f = box(.055, h, .025, (0, 0, 0))
            m.add('torso', hard(*xform((v, f), m=rot(rz=.06 * (k - 1.5)), t=V(dx, .7 + h * .5, .22 + (k % 2) * .03)), col=light(WOOD, .2 + .06 * k), bevel=.004,
                                painter=lambda p, n, c: dark(c, .2) if math.sin(p.y * 70 + p.x * 9) > .85 else c))
        for y_ in (.95, 1.5):
            m.add('torso', tube([V(-.16, y_, .2), V(0, y_, .27), V(.16, y_, .2)], .015, .015, ROPE, n=1, tris=40))
        # saw slung on the planks
        v, f = box(.5, .12, .006, (0, 0, 0))
        m.add('torso', hard(*xform((v, f), m=rot(rz=.9), t=V(0, 1.25, .27)), col=STEEL, mat='metal', smooth_angle=None, gloss=.6,
                            painter=lambda p, n, c: dark(c, .4) if p.y < 1.25 - .04 + (p.x * .9) * 0 else c))
        # tool apron + rope coil at the hip
        v, f = box(.34, .2, .035, (0, 0, 0))   # tool apron hung from the belt
        m.add('torso', hard(*xform((v, f), m=rot(rx=-.12), t=V(0, .93, -.165)), col=hexc('#5a4028'), bevel=.01, subsurf=1, disp=[('CLOUDS', .05, .006)],
                            painter=lambda p, n, c: dark(c, .45) if abs(p.y - .96) < .008 or abs(abs(p.x) - .06) < .006 else c))
        for k in range(3):
            m.add('torso', tube([V(-.1 + k * .08, .97, -.19), V(-.1 + k * .08, 1.07, -.195)], .009 + k * .002, .007, IRON if k else WOOD, n=1, tris=20, mat='metal' if k else 'body'))
        pts = [V(-.24 + math.cos(k / 10 * math.tau) * .09, .98 + math.sin(k / 10 * math.tau) * .1, -.02) for k in range(11)]
        m.add('torso', tube(pts, .018, .018, ROPE, n=1, tris=120))
        _pauldron(m, 1, LEATHER, layers=1)
    elif sid == 'occultist':
        if r5:   # a bone rosary and a salt-crystal circlet over the hood
            pts = [V(math.cos(a) * .13, 1.5 - math.sin(a) * .2 * (a > 0), -.15 + abs(math.cos(a)) * .05) for a in [k / 12 * math.pi for k in range(13)]]
            for k, p in enumerate(pts):
                m.add('torso', hard(*uvsphere(.016, p, seg=6, rings=4), col=BONE, smooth_angle=None, gloss=.4))
            for k in range(9):
                a = -math.pi / 2 + (k - 4) * .28
                m.add('head', hard(*uvsphere(.018, (math.cos(a) * .17, hy + .1, math.sin(a) * .17), seg=6, rings=4), col=hexc('#e8f0ee'), mat='glow', smooth_angle=None))
            _sash(m, col=hexc('#3a2a44')); return
        # a blackthorn staff hung with keys and finger bones
        top = hr + V(0, .85, -.05)
        m.add('hand_r', tube([hr + V(0, -.85, .02), hr + V(0, 0, -.02), top, top + V(.06, .08, 0), top + V(.1, .02, 0)], .02, .014, DWOOD, n=2, tris=120))
        for k in range(4):
            a = top + V(.1, 0, 0) + V(0, -.02, 0)
            L = .08 + k * .03
            m.add('hand_r', tube([a, a + V(-.01 * k, -L, -.01 * k)], .003, .003, IRON, n=1, tris=10))
            if k % 2: m.add('hand_r', hard(*xform(box(.012, .04, .006), t=a + V(-.01 * k, -L - .02, -.01 * k)), col=BRASS, mat='metal', smooth_angle=None))
            else: m.add('hand_r', tube([a + V(-.01 * k, -L, -.01 * k), a + V(-.01 * k, -L - .045, -.01 * k)], .007, .005, BONE, n=1, tris=16))
        # censer on a chain from the left hand, coals glowing
        cb = hl + V(-.02, -.34, -.04)
        m.add('hand_l', tube([hl + V(0, -.04, -.02), cb + V(0, .07, 0)], .004, .004, IRON, n=1, tris=16))
        v, f = lathe([(0, -.06), (.05, -.05), (.065, 0), (.05, .04), (.035, .06), (0, .07)], 12)
        m.add('hand_l', hard(*xform((v, f), t=cb), col=dark(BRASS, .35), mat='metal', smooth_angle=None, gloss=.5,
                             painter=lambda p, n, c: hexc('#ff8a3a') if (abs(p.y - cb.y - .015) < .01 and math.sin(math.atan2(p.z - cb.z, p.x - cb.x) * 6) > .2) else c))
        m.add('hand_l', hard(*uvsphere(.03, cb + V(0, .01, 0), seg=8, rings=5), col=hexc('#ff7a2a'), mat='glow', smooth_angle=None))
        # salt pouches and a chained book at the belt, a sigil-stitched sash
        for k, x in enumerate((-.17, -.08, .12)):
            m.add('torso', organic([ell((x, .96, -.13 + abs(x) * .3), (.045, .055, .035), LINEN if k != 1 else hexc('#3a2e26'))], res=.008, tris=70))
        v, f = box(.12, .16, .04, (0, 0, 0))
        m.add('torso', hard(*xform((v, f), m=rot(ry=.6), t=V(.2, .92, -.04)), col=hexc('#2a1a1a'), bevel=.008, painter=lambda p, n, c: BRASS if abs(n.y) < .3 and abs(p.y - .92) > .06 else c))
        m.add('torso', tube([V(.15, 1.05, -.12), V(.2, .99, -.08)], .004, .004, IRON, n=1, tris=10))
        pts = _bandolier(m, hexc('#4a3450'), flip=True)
    elif sid == 'researcher':
        if r5:   # the first thing he ever caught, glowing in a jar at his hip; brass spectacles
            v, f = lathe([(0, 0), (.05, 0), (.055, .02), (.055, .12), (.04, .14), (0, .14)], 12)
            m.add('torso', hard(*xform((v, f), t=V(-.21, .86, -.06)), col=hexc('#7ad0d0'), mat='glow', smooth_angle=None))
            v, f = lathe([(.04, .14), (.045, .16), (0, .17)], 12)
            m.add('torso', hard(*xform((v, f), t=V(-.21, .86, -.06)), col=BRASS, mat='metal', smooth_angle=None))
            for s_ in (-1, 1):
                pts = [V(s_ * .045 + math.cos(k / 8 * math.tau) * .024, hy + .005 + math.sin(k / 8 * math.tau) * .022, -.152) for k in range(9)]
                m.add('head', tube(pts, .003, .003, BRASS, n=1, mat='metal', tris=48))
            _sash(m, col=hexc('#2a4a54')); return
        # the great tuning fork, held like a sceptre
        fb = hr + V(0, -.02, -.06)
        m.add('hand_r', tube([fb + V(0, -.25, 0), fb + V(0, .12, 0)], .016, .016, STEEL, n=1, tris=30, mat='metal'))
        m.add('hand_r', tube([fb + V(0, .12, 0), fb + V(-.05, .18, 0), fb + V(-.05, .7, 0)], .019, .017, STEEL, n=2, tris=60, mat='metal'))
        m.add('hand_r', tube([fb + V(0, .12, 0), fb + V(.05, .18, 0), fb + V(.05, .7, 0)], .019, .017, STEEL, n=2, tris=60, mat='metal'))
        v, f = lathe([(0, 0), (.03, 0), (.03, .03), (0, .03)], 8)
        m.add('hand_r', hard(*xform((v, f), t=fb + V(0, -.28, 0)), col=BRASS, mat='metal', smooth_angle=None))
        # goggles pushed up on the forehead
        for s_ in (-1, 1):
            v, f = lathe([(.0, 0), (.032, 0), (.034, .025), (.026, .03), (0, .03)], 10)
            m.add('head', hard(*xform((v, f), m=rot(rx=-math.pi / 2 + .5), t=V(s_ * .05, hy + .075, -.13)), col=BRASS, mat='metal', smooth_angle=None, gloss=.7,
                                painter=lambda p, n, c: hexc('#1a2a2a') if n.z < -.5 and abs(p.x) % .1 < .05 else c))
        m.add('head', tube([V(-.08, hy + .07, -.12), V(-.15, hy + .06, -.02), V(-.12, hy + .07, .1), V(0, hy + .08, .15), V(.12, hy + .07, .1), V(.15, hy + .06, -.02), V(.08, hy + .07, -.12)],
                           .009, .009, dark(LEATHER, .2), n=2, tris=100))
        # brass apparatus backpack with a dial and an aerial
        v, f = box(.3, .34, .15, (0, 0, 0))
        m.add('torso', hard(*xform((v, f), t=V(0, 1.3, .22)), col=dark(BRASS, .25), mat='metal', bevel=.02, gloss=.5,
                            painter=lambda p, n, c: dark(c, .45) if (abs(p.y - 1.3) < .01 or math.sin(p.x * 60) > .95) else c))
        v, f = lathe([(0, 0), (.06, 0), (.065, .02), (0, .025)], 14)
        m.add('torso', hard(*xform((v, f), m=rot(rx=math.pi / 2), t=V(0, 1.34, .3)), col=hexc('#d8d0b0'), smooth_angle=None, gloss=.8))
        m.add('torso', tube([V(.1, 1.45, .24), V(.12, 1.75, .26), V(.13, 1.95, .27)], .006, .003, STEEL, n=1, tris=20, mat='metal'))
        m.add('torso', hard(*uvsphere(.018, (.13, 1.96, .27), seg=6, rings=4), col=hexc('#7ad0d0'), mat='glow', smooth_angle=None))
        for s_ in (-1, 1):
            m.add('torso', tube([V(s_ * .1, 1.57, .02), V(s_ * .12, 1.6, -.1), V(s_ * .12, 1.4, -.15), V(s_ * .1, 1.18, -.1), V(s_ * .1, 1.15, .14)], .018, .018, dark(LEATHER, .2), n=2, tris=90))
        # an empty containment jar at the belt
        v, f = lathe([(0, 0), (.045, 0), (.05, .02), (.05, .1), (.035, .12), (0, .12)], 12)
        m.add('torso', hard(*xform((v, f), t=V(.2, .86, -.06)), col=GLASS, smooth_angle=None, gloss=.95))
        v, f = lathe([(.036, .12), (.04, .14), (0, .15)], 12)
        m.add('torso', hard(*xform((v, f), t=V(.2, .86, -.06)), col=BRASS, mat='metal', smooth_angle=None))
        # notebook in the left hand
        v, f = box(.13, .18, .03, (0, 0, 0))
        m.add('hand_l', hard(*xform((v, f), m=rot(ry=math.pi / 2), t=hl + V(-.02, -.08, -.05)), col=hexc('#3a2a1a'), bevel=.006,
                             painter=lambda p, n, c: LINEN if abs(n.x) < .5 and abs(n.y) < .5 and p.z > hl.z - .1 else c))
    elif sid == 'cook':
        if r5:   # a clean apron with a copper spoon pinned like a medal, a sprig of rosemary
            def apr(u, v_):   # a clean bib apron over the old one, following his belly
                x = (u - .5) * .36; y = 1.36 - v_ * .58
                bel = max(0.0, 1 - ((y - 1.15) / .34) ** 2) ** .5
                return (x, y, -(.1 + .15 * math.cos((u - .5) * math.pi * .9) * bel) - .015)
            v_, f_ = sheet(1, 1, 8, 10, apr)
            m.add('torso', hard(v_, f_, hexc('#e8e2d0'), solid=.006, smooth_angle=None, disp=[('CLOUDS', .05, .004)],
                                painter=lambda p, n, c: SASH if abs(p.y - .86) < .015 else c))
            m.add('torso', tube([V(-.08, 1.3, -.23), V(-.02, 1.24, -.235)], .006, .004, hexc('#c87a4a'), n=1, tris=16, mat='metal'))
            m.add('torso', hard(*uvsphere(.016, (-.1, 1.315, -.225), sc=(1, 1.3, .6)), col=hexc('#c87a4a'), mat='metal', smooth_angle=None, gloss=.8))
            _sash(m); return
        # the ladle
        m.add('hand_r', tube([hr + V(0, -.12, .0), hr + V(0, .2, -.04), hr + V(0, .5, -.08)], .013, .012, WOOD, n=1, tris=40))
        v, f = lathe([(0, -.06), (.05, -.055), (.07, -.025), (.075, .01), (.068, .016), (.056, -.014), (0, -.034)], 12)
        m.add('hand_r', hard(*xform((v, f), m=rot(rx=-.5), t=hr + V(0, .56, -.12)), col=hexc('#8a5a34'), smooth_angle=None, solid=.004, gloss=.3))
        # a pie in the left hand
        pc = hl + V(-.04, -.1, -.08)
        v, f = lathe([(0, 0), (.1, 0), (.12, .035), (.11, .045), (0, .05)], 16)
        m.add('hand_l', hard(*xform((v, f), m=rot(rz=-math.pi / 2 + .25), t=pc), col=hexc('#b8823a'), smooth_angle=None, disp=[('CLOUDS', .04, .005)],
                             painter=lambda p, n, c: (dark(c, .45) if math.sin((p.y - pc.y) * 90) * math.sin((p.z - pc.z) * 90) > .7 else light(c, .15))))
        # a pot on his back with pans hung off it
        v, f = lathe([(0, 0), (.16, 0), (.18, .03), (.19, .22), (.2, .24), (.16, .25), (0, .2)], 16)
        m.add('torso', hard(*xform((v, f), m=rot(rx=math.pi / 2), t=V(0, 1.32, .14)), col=hexc('#2a2a2c'), mat='metal', smooth_angle=None, gloss=.5, solid=.006))
        for s_ in (-1, 1):
            v, f = lathe([(0, 0), (.09, 0), (.1, .03), (0, .02)], 12)
            m.add('torso', hard(*xform((v, f), m=rot(rx=math.pi / 2, rz=s_ * .4), t=V(s_ * .2, 1.05, .25)), col=hexc('#4a4446'), mat='metal', smooth_angle=None, gloss=.6))
            m.add('torso', tube([V(s_ * .2, 1.13, .26), V(s_ * .21, 1.3, .27)], .01, .01, DWOOD, n=1, tris=16))
        for s_ in (-1, 1):
            m.add('torso', tube([V(s_ * .1, 1.57, .02), V(s_ * .14, 1.6, -.12), V(s_ * .15, 1.4, -.2), V(s_ * .12, 1.15, -.2), V(s_ * .1, 1.1, .1)], .018, .018, ROPE, n=2, tris=90))
        _bedroll(m, (0, 1.6, .18), L=.4, r=.075, col=hexc('#7a6a50'))
        for k, x in enumerate((-.24, .24)):   # herb bundles hung at the hips
            m.add('torso', organic([ell((x, .93, -.04), (.03, .08, .03), hexc('#3e4a2a'))], res=.008, tris=60, disp=[('VORONOI', .02, .01)]))
    elif sid == 'scout':
        if r5:   # her brother's trail markers on a cord, and a pale feather in the hood
            for k in range(4):
                a = -.5 + k * .33
                p = V(math.sin(a) * .14, 1.4 - abs(a) * .06, -.17)
                v, f = box(.03, .04, .01, (0, 0, 0))
                m.add('torso', hard(*xform((v, f), m=rot(rz=a), t=p), col=light(WOOD, .3), smooth_angle=None,
                                    painter=lambda p_, n, c: dark(c, .6) if abs(p_.x - p.x) < .004 else c))
            m.add('torso', tube([V(-.1, 1.56, -.1), V(-.07, 1.41, -.17), V(.07, 1.41, -.17), V(.1, 1.56, -.1)], .004, .004, ROPE, n=2, tris=40))
            m.add('head', tube([V(.13, hy + .05, .06), V(.18, hy + .15, .12), V(.2, hy + .26, .2)], .012, .003, hexc('#e8e4dc'), n=2, tris=40))
            bt = hl + V(-.02, .6, .01)   # a green pennant tied to the bow tip, the one that points the way home
            def pen(u, v_):
                return (bt.x + .004 * math.sin(u * 9), bt.y - .02 - v_ * .07, bt.z + u * .3 + .03 * math.sin(u * 5 + v_))
            v_, f_ = sheet(1, 1, 8, 2, pen)
            if home: _sash(m, col=hexc('#3a5a34'))
            else: m.add('hand_l', hard(v_, f_, hexc('#3a7a3a'), solid=.004, smooth_angle=None, gloss=.1))
            return
        # a recurve bow in the left hand
        bc = hl + V(-.02, -.02, -.04)
        pts = [bc + V(0, .62, .05), bc + V(0, .5, -.05), bc + V(0, .25, -.02), bc, bc + V(0, -.25, -.02), bc + V(0, -.5, -.05), bc + V(0, -.62, .05)]
        m.add('hand_l', tube(pts, .016, .016, DWOOD, n=3, tris=120, painter=lambda p, n, c: LEATHER if abs(p.y - bc.y) < .06 else c))
        m.add('hand_l', tube([pts[0], pts[-1]], .0025, .0025, LINEN, n=1, tris=12))
        # quiver on the back, fletchings showing over the right shoulder
        qb = V(.06, 1.05, .18); qt = V(.14, 1.62, .2)
        m.add('torso', tube([qb, (qb + qt) * .5, qt], .06, .065, LEATHER, n=1, tris=100, painter=lambda p, n, c: dark(c, .4) if abs(p.y - 1.5) < .015 or abs(p.y - 1.12) < .015 else c))
        for k in range(6):
            a = k / 6 * math.tau
            o = V(math.cos(a) * .03, 0, math.sin(a) * .03)
            top = qt + o + V(.03, .17 + (k % 3) * .02, .01)
            m.add('torso', tube([qt + o + V(0, -.05, 0), top], .004, .004, light(WOOD, .2), n=1, tris=12))
            m.add('torso', hard(*xform(box(.004, .07, .03), m=rot(ry=a), t=top + V(0, -.03, 0)), col=(hexc('#e0dcd0') if k % 2 else hexc('#7a2a1a')), smooth_angle=None))
        m.add('torso', tube([V(-.17, 1.52, -.08), V(-.05, 1.3, -.17), V(.1, 1.08, -.16), V(.18, 1.02, -.02)], .016, .016, dark(LEATHER, .2), n=2, tris=80))
        # leather bracer on the bow arm, a knife on the belt
        m.add('armL', organic([seg(V(-.31, 1.06, -.005), V(-.31, .94, -.012), .05, LEATHER)], res=.01, tris=110,
                              painter=lambda p, n, c: dark(c, .4) if math.sin(p.y * 120) > .8 else c))
        m.add('torso', tube([V(-.19, 1.02, -.08), V(-.2, .86, -.1)], .012, .008, DWOOD, n=1, tris=20))
        _tri_blade(m, 'torso', V(-.2, .86, -.1), V(-.205, .72, -.11), .025, STEEL, thick=.006)
    elif sid == 'quartermaster':
        if r5:   # a brass key ring for every room in the refuge, half-moon spectacles
            for k in range(5):
                a = k / 5 * math.tau
                m.add('torso', hard(*xform(box(.008, .05, .004), m=rot(rz=a * .3), t=V(-.2 + math.cos(a) * .02, .9 + math.sin(a) * .02, -.1)), col=BRASS, mat='metal', smooth_angle=None))
            m.add('torso', tube([V(-.2 + math.cos(k / 8 * math.tau) * .03, .96 + math.sin(k / 8 * math.tau) * .03, -.1) for k in range(9)], .004, .004, BRASS, n=1, tris=30, mat='metal'))
            for s_ in (-1, 1):
                pts = [V(s_ * .045 + math.cos(k / 8 * math.pi) * .024, hy - .005 - math.sin(k / 8 * math.pi) * .018, -.152) for k in range(9)]
                m.add('head', tube(pts, .003, .003, BRASS, n=1, mat='metal', tris=40))
            _sash(m); return
        # the big frame pack: canvas body, bedroll, a pot, a hanging lantern
        _pack(m, (0, 1.2, .26), sx=.42, sy=.56, sz=.26, col=hexc('#6a5a40'), flap=hexc('#5a4a34'))
        for s_ in (-1, 1):
            m.add('torso', tube([V(s_ * .23, .8, .32), V(s_ * .23, 1.6, .32), V(s_ * .21, 1.72, .3)], .014, .014, DWOOD, n=1, tris=40))
        _bedroll(m, (0, 1.58, .3), L=.5, r=.09, col=hexc('#7a3a2a'))
        v, f = lathe([(0, 0), (.1, 0), (.11, .02), (.11, .14), (.1, .15), (0, .15)], 12)
        m.add('torso', hard(*xform((v, f), t=V(0, 1.66, .3)), col=hexc('#3a3436'), mat='metal', smooth_angle=None, gloss=.5))
        lb = V(.27, .98, .38)
        m.add('torso', tube([V(.23, 1.25, .34), lb + V(0, .12, 0)], .004, .004, IRON, n=1, tris=10))
        v, f = lathe([(.0, -.05), (.045, -.05), (.045, -.035), (.038, .06), (.048, .075), (.02, .1), (.0, .105)], 8)
        m.add('torso', hard(*xform((v, f), t=lb), col=hexc('#2a2420'), mat='metal', smooth_angle=.6, gloss=.5))
        v, f = lathe([(.0, -.03), (.032, -.03), (.035, .015), (.03, .055), (0, .058)], 10)
        m.add('torso', hard(*xform((v, f), t=lb), col=hexc('#ffb040'), mat='glow', smooth_angle=None))
        for s_ in (-1, 1):
            m.add('torso', tube([V(s_ * .1, 1.57, .02), V(s_ * .13, 1.6, -.12), V(s_ * .14, 1.4, -.17), V(s_ * .11, 1.15, -.12), V(s_ * .14, 1.0, .14)], .022, .022, dark(LEATHER, .2), n=2, tris=90))
        m.add('torso', tube([V(-.18, 1.05, -.12), V(0, 1.03, -.19), V(.18, 1.05, -.12)], .03, .03, dark(LEATHER, .25), n=2, tris=80))   # hip belt
        # the ledger, and a walking staff
        v, f = box(.16, .22, .045, (0, 0, 0))
        m.add('hand_l', hard(*xform((v, f), m=rot(ry=math.pi / 2), t=hl + V(-.02, -.1, -.06)), col=hexc('#4a2418'), bevel=.008,
                             painter=lambda p, n, c: LINEN if (abs(n.x) < .5 and abs(n.y) < .5) else (BRASS if abs(p.y - hl.y + .1) < .012 else c)))
        m.add('hand_r', tube([hr + V(0, -.88, .02), hr + V(0, 0, -.02), hr + V(.0, .55, -.05)], .016, .014, WOOD, n=1, tris=60))
        _pauldron(m, -1, hexc('#5a4a34'), layers=1)

def road_npc(sid, s, r5=False, home=False):
    cl_ = npc_cloth(sid, s)
    d = {"rig": "humanoid", "skin": "#a8846a", "cloth": '#%02x%02x%02x' % tuple(int(x * 255) for x in cl_), "hair": "#3a2a1a"}
    st = npc_style(sid, s); st.setdefault('stubble', sid in ('blacksmith', 'carpenter', 'scout'))
    if not home:   # road wear: dirtier boots, taller boots, mud at the hems
        st['boot_h'] = max(st.get('boot_h', .34), .44)
        st['grime'] = .7
        if sid in ('physician', 'researcher', 'quartermaster', 'occultist', 'cook'):
            sk = dict(st.get('skirt') or {})
            if sk: sk['bottom'] = max(sk.get('bottom', .3), .45); st['skirt'] = sk
        if sid == 'scout': st['cape_hem'] = .75
        if sid == 'occultist': st['hood_open'] = True
    m = humanoid(d, st, 'npc_%s_%s' % (sid, 'home5' if home else ('road5' if r5 else 'road')))
    zreg(SASH, Z_CLOTH); zreg(SASH_GOLD, Z_METAL); zreg(GLASS, Z_SMOOTH)
    if not home: road_extras(m, sid, .5, False)
    if r5 or home: road_extras(m, sid, .5, True, home)
    return m

GROUPS = {
    'classes': [c['id'] for c in CLS],
    'biome1': ['shambler', 'runner', 'carrion_rat', 'dire_wolf', 'thrall', 'bat_swarm'],
    'creatures': list(CRE.keys()), 'bosses': list(BOS.keys()),
    'npcs': ['npc_' + k for k in SUR.keys()] + ['shrine_statue'],
    'townsfolk': ['npc_town_' + k for k in TOWN.keys()],
    'kindred': ['npc_%s_road' % k for k in SUR.keys()] + ['npc_%s_road5' % k for k in SUR.keys()] + ['npc_%s_home5' % k for k in SUR.keys()],
    'kindred_road': ['npc_%s_road' % k for k in SUR.keys()],
    'weapons': ['wp_' + v for v in ['club', 'maul', 'gate', 'sling', 'sword', 'greatsword', 'staff', 'rod', 'cross', 'mace', 'crossbow', 'pistol', 'musket', 'scythe', 'sickle', 'bow', 'shovel', 'axe']] +
               ['oh_' + v for v in ['shield_round', 'shield_tower', 'lantern', 'torch', 'book', 'spyglass', 'rosary', 'scales']],
    'eq': ['eq_%s_%s' % (s, f) for s in ('chest', 'head', 'hands', 'feet') for f in ('cloth', 'hide', 'mail', 'plate')],
    'relic_items': ['wp_' + v for v in RELIC_WP] + ['oh_' + v for v in RELIC_OH],
    'relics': ['eq_%s_%s' % (s, f) for f in RELIC_SETS for s in ('chest', 'head', 'hands', 'feet')],
    'woods8': ['grasper', 'scarecrow_saint', 'picker', 'drowned_one', 'eel_mother', 'lamplighter_wisp', 'pilgrim', 'orchardist', 'millwife'],
}

if __name__ == '__main__':
    argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else ['classes']
    ids = []
    for a in argv:
        if a == 'all':
            for g in ('classes', 'weapons', 'biome1', 'creatures', 'bosses', 'npcs', 'eq', 'relics', 'relic_items'): ids += GROUPS[g]
        elif a in GROUPS: ids += GROUPS[a]
        else: ids.append(a)
    seen = set()
    reset()
    for i in ids:
        if i in seen: continue
        seen.add(i)
        try:
            build_id(i)
        except Exception as ex:
            import traceback; traceback.print_exc(); print("FAILED", i)
            cleanup()
