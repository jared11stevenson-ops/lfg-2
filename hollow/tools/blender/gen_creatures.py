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

def export(m, name, height=2.0, ao_dist=0.2, **bk):
    shells = [s for ss in m.parts.values() for s in ss]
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
        k = noise.noise(Vector((p.x * 110, p.y * 9, p.z * 110)))
        c = tuple(clamp(x * (1.0 + 0.45 * k)) for x in c)
        return dark(c, .35 * (1.0 - smooth(top - .2, top + .12, p.y)))   # roots/underside darker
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
    """Clumped locks over the hair cap: each lock leaves the scalp, follows the skull, then falls."""
    rnd = random.Random(seed * 31 + 7)
    ctr = V(0, hy + .035, .03)
    for i in range(n):
        if style == 'short':
            a = rnd.uniform(-2.9, 2.9); el = rnd.uniform(.35, 1.2)
        else:
            a = rnd.uniform(-2.5, 2.5); el = rnd.uniform(.1, 1.15)
        front = abs(a) > 2.2
        if front: el = max(el, .95)
        elif abs(a) > 1.7: el = max(el, .55 if style != 'short' else .75)   # temple locks start high: never across the cheek
        dv = V(math.sin(a) * math.cos(el), math.sin(el), math.cos(a) * math.cos(el))
        start = ctr + V(dv.x * .128, dv.y * .118, dv.z * .14)
        hz = V(dv.x, 0, dv.z)
        out = hz.normalized() if hz.length > 1e-3 else V(0, 0, 1)
        if style == 'short':
            L = rnd.uniform(.05, .09) * (0.7 if front else 1.0)
        elif style == 'wild':
            L = rnd.uniform(.2, .38)
        else:
            L = rnd.uniform(.16, .36) * (0.55 if abs(a) > 1.6 else 1.0)
        p1 = start + out * .028 + V(0, .005 if el > .8 else -.01, 0)
        p2 = p1 + out * .018 + V(0, -L * .45, 0)
        p3 = p2 + out * rnd.uniform(.0, .035) + V(rnd.uniform(-.02, .02), -L * .55, rnd.uniform(-.01, .02))
        if style == 'short':   # short locks lie on the skull: tangent sweep back/down, tips barely lift
            tang = (V(0, -1, 0) if el < .8 else V(0, -.3, 1)).normalized()
            p1 = start + out * .01 + tang * .03; p2 = p1 + out * .006 + tang * .03; p3 = p2 + out * .012 + tang * .02
        col = dark(hc, rnd.uniform(-.12, .18))
        strand(m, part, [start, p1, p2, p3], rnd.uniform(.022, .03), col, flat=.5, tris=44 if style == 'short' else 60, painter=hair_paint(hy))

def beard_clumps(m, part, hy, bc, L, seed=1):
    rnd = random.Random(seed * 13 + 1)
    k = 9 if L > .06 else 6
    for i in range(k):
        t = (i / (k - 1) - .5) * 2.0
        x = t * .06; z = -.1 + abs(t) * .045
        start = V(x, hy - .085 - (1 - abs(t)) * .02, z)
        ln = L * (1.0 - .45 * abs(t)) + .03
        mid = start + V(x * .1, -ln * .5, -.025)
        end = mid + V(rnd.uniform(-.012, .012) - x * .15, -ln * .5, .01)
        strand(m, part, [start, mid, end], rnd.uniform(.02, .026), dark(bc, rnd.uniform(-.1, .15)), flat=.6, n=2, tris=36, painter=hair_paint(hy - .08))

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
def hand_shells(m, pn, side, ap, col, grip=False, inflate=0.0, mat='body', gloss=.15):
    """Low-poly hand hanging from the wrist: palm faces the thigh (-side x), fingers point down and curl inward.
    grip=True closes the fingers further (weapon hand). ~420 tris per hand."""
    hp = ap + V(side * .02, -.672, -.012)       # palm centre
    k_ = inflate
    pal = [ell(hp, (.019 + k_, .042 + k_, .044 + k_), col), ell(hp + V(side * .004, .03, .0), (.02 + k_, .02 + k_, .04 + k_), col),
           ell(hp + V(-side * .006, -.006, -.03), (.016 + k_, .03 + k_, .016 + k_), col)]          # thenar pad under the thumb
    m.add(pn, organic(pal, res=.0065, tris=110, smooth_iter=2, disp=[('CLOUDS', .02, .0015)], mat=mat, gloss=gloss))
    cur = 1.0 if grip else .55
    for i in range(4):
        z = -.033 + i * .021
        L = (.036, .04, .037, .03)[i]; r = (.0098, .0102, .0096, .0084)[i]
        k0 = hp + V(side * .006, -.04, z)
        k1 = k0 + V(-side * .006 * cur, -L, z * .08)
        k2 = k1 + V(-side * .022 * cur, -L * (.62 - .25 * cur), 0)
        k3 = k2 + V(-side * .02 * cur, -L * .25 + .012 * cur, 0)
        m.add(pn, tube([k0, k1, k2, k3], r + k_, r * .78 + k_, col, n=1, subsurf=1, tris=38, gloss=gloss, mat=mat))
    t0 = hp + V(-side * .012, .012, -.036)
    t1 = t0 + V(-side * .012, -.03, -.018)
    t2 = t1 + V(-side * (.012 + .01 * cur), -.026, .006 * cur)
    m.add(pn, tube([t0, t1, t2], .0125 + k_, .0095 + k_, col, n=1, subsurf=1, tris=36, gloss=gloss, mat=mat))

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
    if shade: skin_c = (0.035, 0.035, 0.05); cloth = (0.03, 0.03, 0.045)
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
    T.append(ell((0, 1.15, -.012 * fat), (w * .42 * max(1, fat * .8), .13 + .04 * (fat - 1), .13 * fat), cloth))
    T.append(ell((0, 1.37, -.005), (w * .56 * (0.9 if thin else 1), .17, .145 * min(fat, 1.3) * (0.85 if thin else 1)), cloth))
    T.append(ell((0, 1.27, .025), (w * .5, .19, .125 * sx), cloth))
    for s_ in (-1, 1):
        T.append(ball((s_ * (w / 2 - .025), 1.47, 0), .064 * th ** .5, sleeve))
    T.append(ell((0, 1.545, .02), (w * .44, .065, .1), cloth))
    neck_top = HY - .07
    T.append(seg((0, 1.55, .01), (0, neck_top, -.012), .09 * (0.85 if thin else 1.0), st.get('neck', skin_c), r2=.078 * (0.85 if thin else 1.0), prio=-.012))
    for s_ in (-1, 1):   # trapezius slope: neck flows into the shoulders
        T.append(seg((s_ * .045, 1.6, .03), (s_ * (w / 2 - .06), 1.5, .012), .06 * th ** .5, cloth))
    if st.get('collar'): T.append(ell((0, 1.6, .01), (.12, .06, .11), st['collar'], blend=0.006))
    if d.get('fur'):
        T.append(ell((0, 1.5, .04), (w * .6, .14, .2), dark(skin_c, .12), blend=0.03))
        T.append(ell((0, 1.36, .1), (w * .5, .18, .12), dark(skin_c, .12)))
    for e in st.get('torso_extra', []): T.append(e)
    tdisp = st.get('torso_disp', [('CLOUDS', 0.06, 0.012)] if not furred else FURD)
    if stone: tdisp = [('VORONOI', 0.08, 0.02)]
    m.add('torso', organic(T, res=0.02, stretch=(0.6, 2.0, 0.6) if furred else None, tris=st.get('torso_tris', 1100), disp=tdisp, painter=torso_paint, gloss=st.get('gloss', 0.1)))
    # skirt / coat tails (torso shell, flares over the thighs)
    if st.get('skirt'):
        sk = st['skirt']; y1 = sk.get('bottom', 0.7); r0 = w * .44; r1 = sk.get('flare', w * .64)
        prof = [(r1, y1), (r0 * 1.06 + (r1 - r0) * .5, (y1 + 1.06) / 2), (r0 * 1.02, 1.07), (r0 * 0.95, 1.12)]
        prof = [(r1, y1), (r0 + (r1 - r0) * .66, y1 + (1.08 - y1) * .33), (r0 + (r1 - r0) * .3, y1 + (1.08 - y1) * .66), (r0 * 1.02, 1.08), (r0 * 0.9, 1.13)]
        colk = sk.get('col', cloth)
        m.piv['skirtF'] = V(0, 1.1, 0); m.piv['skirtB'] = V(0, 1.1, 0)   # torso-local (0, .15, 0) in Models.attach_authored
        for part_, a0, a1, rk in (('skirtF', math.pi - .3, math.tau + .3, 1.0), ('skirtB', -.24, math.pi + .24, 1.018)):
            v, f = arc_lathe(prof, 16, a0, a1)
            v2 = []
            for x, y, z in v:
                a = math.atan2(z, x); t = clamp((1.08 - y) / max(.01, 1.08 - y1))
                k = (1.0 + 0.09 * t * math.sin(a * 9 + 1.3) + 0.04 * t * math.sin(a * 17)) * rk
                v2.append((x * k, y, z * k * (0.15 * sx / (w * .42)) * 1.1))
            m.add(part_, hard(v2, f, colk, solid=0.012, disp=[('CLOUDS', 0.05, 0.012)], stretch=(0.35, 3.0, 0.35), smooth_angle=None, gloss=0.05,
                              painter=lambda p, n, c: dark(c, 0.3) if p.y < y1 + 0.03 else (dark(c, .12) if noise.noise(p * 9) > .3 else c)))
    if d.get('cape') or st.get('cape'):
        cc = hexc(d['cape']) if d.get('cape') else st['cape']
        hem = st.get('cape_hem', 0.35)
        def capefn(u, v):
            x = (u - 0.5) * (w * 1.15 + v * 0.35)
            y = 1.52 - v * (1.52 - hem)
            z = 0.13 * sx + 0.05 + v * 0.16 + 0.03 * math.cos((u - 0.5) * 3.0) - 0.06 * (1 - v) * abs(u - 0.5) * 2
            y += 0.04 * math.sin(u * 19.0) * v * v
            return (x, y, z)
        v, f = sheet(1, 1, 10, 11, capefn)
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
        H = [ell((0, hy + .028, .022), (.122, .128, .138), skin_c),        # cranium
             ell((0, hy - .012, -.032), (.097, .112, .102), skin_c)]        # face mass
        if not faceless:
            H += [ell((0, hy - .084, -.064), (.076, .04, .07), skin_c),  # jaw
                  ell((0, hy - .104, -.1), (.028, .022, .022), skin_c, blend=.02),    # chin
                  ell((0, hy + .034, -.102), (.084, .015, .024), skin_c, blend=.02)]   # brow ridge (soft)
            for s in (-1, 1):
                H += [ell((s * .062, hy - .02, -.082), (.036, .026, .03), skin_c, blend=.02),    # cheekbone (broad, soft)
                      ell((s * .07, hy - .06, -.04), (.02, .026, .036), skin_c),   # jaw angle
                      ell((s * .116, hy - .008, .014), (.017, .034, .025), skin_c),    # ear
                      ball((s * .041, hy + .008, -.126), .0158, None, neg=True)]      # eye socket (shallow: eyes sit forward)
            H += [seg((0, hy + .02, -.118), (0, hy - .033, -.15), .011, skin_c, r2=.015),    # nose bridge
                  ball((0, hy - .038, -.148), .016, skin_c),                                  # nose tip
                  ell((0, hy - .056, -.08), (.074, .046, .036), skin_c, blend=.02),          # muzzle: flat front, fills the mouth area
                  ell((0, hy - .074, -.112), (.031, .0075, .0105), skin_c, blend=.02),       # upper lip (flatter: no pout)
                  ell((0, hy - .085, -.109), (.027, .0075, .0095), skin_c, blend=.02)]       # lower lip
            for s in (-1, 1): H.append(ball((s * .017, hy - .046, -.136), .011, skin_c))     # nostril wings
        else:
            H.append(ell((0, hy - .01, -.07), (.1, .12, .08), light(skin_c, .1)))
        if st.get('gape'):
            H.append(ell((0, hy - .075, -.12), (.035, .028, .04), None, neg=True))
        for e in st.get('head_extra', []): H.append(e)
        EL = V(-.041, hy + .004, -.11); ER = V(.041, hy + .004, -.11)
        _hc = d.get('hair') or st.get('hair') or st.get('beard')
        brow_c = dark(hexc(_hc) if isinstance(_hc, str) else _hc, .15) if _hc else dark(skin_c, .5)
        grime = st.get('grime', 0.55)
        def headp(p, n, c):
            if st.get('gape') and (p - V(0, hy - .075, -.12)).length < .05 and n.z > -.6: return (0.12, 0.02, 0.02)
            if not faceless:
                de = min((p - EL).length, (p - ER).length)
                if de < .03: c = mix(c, dark(mix(c, (0.35, 0.12, 0.12), .25), .3), (1 - de / .03) ** 2.0)
                if abs(p.y - (hy - .0805)) < .0035 and abs(p.x) < .03 and n.z < -.45: c = dark(mix(c, (0.4, 0.1, 0.08), .5), .55)
                elif abs(p.y - (hy - .08)) < .013 and abs(p.x) < .03 and p.z < -.108: c = mix(c, (0.42, 0.18, 0.15), .28)
                if st.get('stubble') and p.y < hy - .05 and p.z < .02 and n.y < .5 and (p.y < hy - .092 or abs(p.x) > .05):
                    c = mix(c, (0.16, 0.12, 0.1), .1 + .03 * noise.noise(p * 300))
                if abs(p.x) < .03 and p.y > hy + .06 and p.z < -.05: c = light(c, .06)    # forehead catch
                # eyebrows: a soft arch over each eye, hair-coloured
                bx = abs(p.x) - .043
                by = p.y - (hy + .03 - bx * bx * 6.0)
                if abs(bx) < .026 and abs(by) < .0055 * (1.0 - abs(bx) / .03) and n.z < -.3 and p.z < -.09:
                    c = mix(c, brow_c, .8)
            ps = V(abs(p.x), p.y, p.z)          # mirrored: grime must not read as a lopsided face
            nz = noise.noise(ps * 18 + V(4, 1, 7))
            c = dark(c, max(0.0, nz) * .07 * grime)
            return furp(p, n, c)
        hsh = m.add('head', organic(H, res=st.get('head_res', 0.009), tris=st.get('head_tris', 1250), disp=hdisp, painter=headp, gloss=st.get('gloss', 0.18), smooth_iter=st.get('head_smooth', 6), sym=True))
        if hsh is not None and not stone:   # faces: soft bake (cavity/grime blotches read as lumps up close)
            hsh.cav_mul = .3; hsh.grime_mul = .35; hsh.ao_mul = .7
        if not faceless and not st.get('faceless_eyes'):
            ec = hexc(d.get('eyes', '#101010'))
            glow = 'eyes' in d and not st.get('dark_eyes', False)
            lid = dark(skin_c, .25)
            for s in (-1, 1):
                c0 = V(s * .041, hy + .003, -.108)
                if glow:
                    m.add('head', hard(*uvsphere(.017, c0, seg=8, rings=5), col=ec, mat='glow', smooth_angle=None, gloss=.9))
                else:
                    m.add('head', hard(*uvsphere(.0158, c0, seg=8, rings=5), col=(0.8, 0.76, 0.7), smooth_angle=None, gloss=.9, zone=Z_SMOOTH))
                    ic = st.get('eye_col', (0.16, 0.1, 0.06))
                    m.add('head', hard(*uvsphere(.0082, c0 + V(0, -.0005, -.0128), seg=8, rings=4, sc=(1, 1, .4)), col=ic, smooth_angle=None, gloss=1.0, zone=Z_SMOOTH))
                    m.add('head', hard(*uvsphere(.0036, c0 + V(0, -.0005, -.0158), seg=6, rings=3, sc=(1, 1, .4)), col=(0.02, 0.015, 0.015), smooth_angle=None, gloss=1.0, zone=Z_SMOOTH))
                # upper lid with a dark lash line on its lower rim, small lower lid
                m.add('head', hard(*uvsphere(.0188, c0 + V(0, .0086, -.0012), seg=8, rings=4, sc=(1.1, .52, .9)), col=lid, smooth_angle=None, gloss=.2,
                                   painter=lambda p, n, c: (0.05, 0.035, 0.03) if n.y < -.25 else c))
                m.add('head', hard(*uvsphere(.0172, c0 + V(0, -.0099, .0008), seg=8, rings=3, sc=(1.05, .32, .85)), col=dark(skin_c, .12), smooth_angle=None, gloss=.25))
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
        hcol = hexc('#d8ccb0') if not stone else dark(skin_c, .2)
        big = name in ('wendigo',)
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
        A = [ball(ap + V(0, -.025, 0), .078 * th ** .7, sleeve), seg(ap, el_, .064 * th * sx ** .5, sleeve, r2=.052 * th),
             seg(el_, wr, .053 * th * sx ** .4, fore, r2=.04 * th)]
        fingered = not d.get('claws') and not st.get('mitts')
        if not fingered:
            A += [ell(ap + V(side * .02, -.69, -.012), (.04, .068, .055), hands), ell(ap + V(-side * .012, -.675, -.05), (.017, .032, .019), hands, rot=(0.4, 0, 0))]
        else:
            A.append(ell(wr + V(0, -.02, -.002), (.034, .03, .042), hands))   # wrist into the palm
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
             seg(kn, an, .066 * th, legs, r2=.048 * th), ell((side * .123, .37, .03), (.056 * th, .11, .058 * th), legs),
             ell((side * .12, .05, -.055), (.06, .05, .125), st.get('feet', boots)), ball((side * .12, .065, .03), .052, st.get('feet', boots))]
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
    post_pass(m, stone=stone, blood=st.get('blood', 0.0), moss=st.get('moss', 0.0))
    return m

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
    st = dict(legs=legs, hair=hair, gear_part='head_gear', stubble=True, grime=.6, head_tris=1100, arm_tris=380)
    skin = hexc('#9a7458')
    if cid == 'nazarite':
        st.update(sleeve=skin, fore=skin, hair_long=True, hair_style='wild', hair_n=15, head_tris=900, beard=hair, beard_len=.1, belt=ROPE, cuff=LEATHER,
                  skirt=dict(bottom=.74, flare=.3), boots=hexc('#5a4028'), boot_h=0.16,
                  torso_paint=lambda p, n, c: (dark(c, .3) if math.sin(p.x * 40 + p.y * 30) > .85 else c),
                  torso_extra=[ell((0, 1.47, -.05), (.17, .05, .1), chest)])
    elif cid == 'shepherd':
        wool = hexc('#d6cbb0')
        st.update(collar=hexc('#d6cbb0'), sleeve=chest, fore=dark(chest, .1), stubble=False, hair_n=16, cuff=wool, skirt=dict(bottom=.7, flare=.32),
                  torso_extra=[ell((0, 1.5, .02), (.3, .1, .19), wool, blend=.02), ell((0, 1.42, .1), (.24, .12, .1), wool)],
                  torso_disp=[('VORONOI', 0.025, 0.01)],
                  torso_paint=lambda p, n, c: LEATHER if abs((p.y - 1.05) - (p.x + .25) * 0.9) < .025 and n.z < 0.5 else c)
    elif cid == 'judge':
        tab = hexc('#7a2a24')
        def jp(p, n, c):
            if c is chest:
                if abs(p.x) < .1 and n.z < -.3 and p.y < 1.45: return tab if abs(p.x) < .085 else BRASS
                if math.sin(p.y * 70) > .6: return dark(c, .18)
            return c
        st.update(collar=dark(chest, .15), sleeve=chest, fore=dark(chest, .2), helm=True, helm_col=hexc('#80868e'), hands=LEATHER, cuff=LEATHER, no_hair=True, arm_shells=[pauldron],
                  skirt=dict(bottom=.72, flare=.3, col=dark(chest, .1)), torso_paint=jp, boots=hexc('#3a2a1e'), boot_h=.4)
    elif cid == 'prophet':
        st.update(sleeve=chest, fore=chest, hood=dark(chest, .1), beard=hair, beard_len=.22, hair=hair, no_hair=True, hood_open=True, head_tris=760, arm_tris=340, skirt=dict(bottom=.42, flare=.34), cape=hexc('#5a4a36'), cape_hem=.4, cape_fur=True, stubble=False,
                  belt=ROPE, boots=hexc('#3a2a1e'), boot_h=.14, cuff=dark(chest, .2))
    elif cid == 'exorcist':
        stole = hexc('#5a2a5a'); collar = hexc('#e8e4dc')
        def ep(p, n, c):
            if n.z < -.2 and 0.07 < abs(p.x) < .12 and p.y < 1.5: return stole
            if p.y > 1.56 and p.y < 1.6: return collar
            return c
        st.update(sleeve=chest, fore=chest, hood=dark(chest, .05), skirt=dict(bottom=.5, flare=.3), torso_paint=ep, belt=dark(chest, .3),
                  hands=hexc('#2a2a2a'), boots=hexc('#18161a'), boot_h=.3, arm_shells=[], stubble=False, no_hair=True)
    elif cid == 'watchman':
        def wp_(p, n, c):
            if abs((p.y - 1.1) + (p.x - .0) * 1.1) < .03 and n.z < .6: return LEATHER
            if n.z < -.5 and abs(p.x) < .02 and p.y < 1.48: return BRASS
            return c
        st.update(collar=dark(chest, .2), sleeve=chest, fore=chest, hat=True, hat_col=hexc('#2a2420'), skirt=dict(bottom=.42, flare=.36),
                  torso_extra=[ell((0, 1.58, .04), (.22, .08, .15), dark(chest, .15))], torso_paint=wp_, cuff=dark(chest, .3),
                  boots=hexc('#2a1e16'), boot_h=.42, hands=LEATHER)
    elif cid == 'horseman':
        shroud = hexc('#2a2a26')
        st.update(sleeve=chest, fore=dark(chest, .2), hood=shroud, cape=shroud, cape_hem=.25, skirt=dict(bottom=.55, flare=.3),
                  hands=hexc('#2a2622'), boots=hexc('#1c1a16'), boot_h=.36, eye_col=(0.5, 0.45, 0.3), belt=hexc('#2a2a2a'), no_hair=True, head_tris=550, arm_tris=340)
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
    'thrall': dict(blood=.35, sleeve=hexc('#3a1018'), legs=hexc('#2a0c10'), skirt=dict(bottom=.6, flare=.3), bare_feet=True, belt=hexc('#1a0608'), gloss=0.2),
    'gravedigger': dict(moss=.3, hat=True, hat_col=hexc('#2a2622'), sleeve=hexc('#2a2a28'), boots=hexc('#2a2018'), boot_h=.45, skirt=dict(bottom=.55, flare=.34),
                        torso_extra=[ell((.06, 1.6, .16), (.2, .2, .14), hexc('#2a2a28'))]),   # hunch
    'bloater': dict(gape=True, belt_on=False, sleeve=hexc('#8a9a60'), fore=hexc('#8a9a60'), bare_feet=True, gloss=0.45,
                    torso_paint=lambda p, n, c: (hexc('#b0a050') if noise.noise(p * 14) > .4 else (dark(c, .3) if math.sin(p.x * 30 + p.y * 20) > .9 else c))),
    'werewolf': dict(belt_on=False, sleeve=hexc('#4a3a30'), fore=hexc('#4a3a30'), legs=hexc('#3a2c24'), bare_feet=True, hair=None,
                     torso_extra=[ell((0, 1.5, .1), (.32, .2, .2), hexc('#3e3028')), ell((0, 1.64, .02), (.22, .12, .19), hexc('#3e3028'))]),
    'vampire_noble': dict(hair_n=5, torso_tris=760, head_tris=640, belt=hexc('#c8a040'), legs=hexc('#1a0a0e'), boots=hexc('#0e0a0a'), boot_h=.45, cuff=hexc('#e8e0d0'), skirt=dict(bottom=.55, flare=.3)),
    'pale_count': dict(belt=hexc('#c8a040'), legs=hexc('#1a0a0e'), boots=hexc('#0e0a0a'), boot_h=.45, cuff=hexc('#e8e0d0'), skirt=dict(bottom=.45, flare=.33)),
    'draugr': dict(gape=True, moss=.5, sleeve=hexc('#3a4a50'), legs=hexc('#2a343a'), boots=hexc('#2a2a28'), beard=hexc('#9aa4a0'), beard_len=.12, cuff=IRON),
    'hexfiend': dict(torso_tris=800, skirt=dict(bottom=.3, flare=.36), legs=hexc('#1a0a24'), bare_feet=True),
    'hellbrute': dict(belt=hexc('#3a2a20'), sleeve=hexc('#702018'), fore=hexc('#702018'), bare_feet=True, legs=hexc('#3a1810')),
    'imp': dict(sleeve=hexc('#a03020'), fore=hexc('#a03020'), bare_feet=True, legs=hexc('#701c12'), belt_on=False),
    'wendigo': dict(blood=.45, head_extra=[ell((0, 1.805, -.17), (.06, .07, .13), hexc('#e8e2d0')), ell((0, 1.875, -.02), (.12, .11, .13), hexc('#e8e2d0'))], ribs=True, sleeve=hexc('#d8d2c4'), fore=hexc('#d8d2c4'), bare_feet=True, belt_on=False, legs=hexc('#c8c0b0'),
                    torso_paint=lambda p, n, c: (hexc('#7a2a20') if noise.noise(p * 12) > .45 else c)),
    'stone_widow': dict(head_tris=520, torso_tris=760, skirt=dict(bottom=.25, flare=.38), bare_feet=True, no_hair=True),
    'mother_of_stone': dict(skirt=dict(bottom=.25, flare=.38), bare_feet=True, no_hair=True),
    'weeping_statue': dict(skirt=dict(bottom=.2, flare=.34), bare_feet=True, dark_eyes=True),
    'averted_face': dict(skirt=dict(bottom=.3, flare=.3), bare_feet=True, belt_on=False),
    'doppel': dict(belt_on=False),
    'tallyman': dict(skirt=dict(bottom=.3, flare=.33), boots=hexc('#1a1410'), cuff=hexc('#d8d0b8')),
    'tally_keeper': dict(skirt=dict(bottom=.3, flare=.33), boots=hexc('#1a1410'), cuff=hexc('#d8d0b8')),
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
    m = Model(hum_piv(w), {'cloth': Z_CLOTH, 'hide': Z_LEATHER, 'mail': Z_METAL, 'plate': Z_METAL}[fam])
    def tex(p, n, c):
        if fam == 'mail' and math.sin(p.y * 260) * math.sin(p.x * 260 + p.z * 260) > .3: return dark(c, .35)
        if fam == 'hide' and noise.noise(p * 18) > .3: return dark(c, .25)
        if fam == 'cloth' and math.sin(p.y * 80) > .7: return dark(c, .15)
        return c
    mat = 'metal' if fam in ('mail', 'plate') else 'cloth'
    gl = {'cloth': .0, 'hide': .2, 'mail': .6, 'plate': .85}[fam]
    if slot == 'chest':
        E = [ell((0, 1.37, -.005), (w * .61, .185, .165), W), ell((0, 1.15, -.012), (w * .47, .145, .15), W), ell((0, 1.27, .025), (w * .55, .205, .145), W),
             ell((0, 1.0, 0), (w * .46, .085, .16), W), ell((0, 1.545, .02), (w * .48, .07, .115), W)]
        if fam == 'plate':
            E = [ell((0, 1.38, -.01), (w * .63, .19, .18), W), ell((0, 1.15, -.015), (w * .49, .14, .16), W), ell((0, 1.27, .025), (w * .57, .21, .15), W),
                 ell((0, 1.55, .02), (w * .5, .07, .12), W)]
        m.add('torso', organic(E, res=0.02, tris=900, disp=[('CLOUDS', .05, .006)] if fam != 'plate' else None, mat=mat, painter=tex, gloss=gl))
        if fam in ('mail', 'plate', 'hide'):
            for side, pn in ((-1, 'armL'), (1, 'armR')):
                ap = V(m.piv[pn])
                if fam == 'plate':
                    v, f = uvsphere(.11, ap + V(side * .02, .02, 0), seg=14, rings=8, sc=(1, .8, 1))
                    m.add(pn, hard(v, f, W, mat=mat, smooth_angle=None, gloss=gl))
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
            E = [seg(ap + V(side * .02, -.5, -.01), ap + V(side * .02, -.62, -.01), .05, W, r2=.046), ell(ap + V(side * .02, -.63, -.012), (.04, .03, .05), W)]
            if fam in ('mail', 'plate'): E.append(seg(ap + V(side * .02, -.36, 0), ap + V(side * .02, -.55, -.01), .054, W))
            m.add(pn, organic(E, res=0.012, tris=240, mat=mat, painter=tex, gloss=gl))
            hand_shells(m, pn, side, ap, W, grip=(pn == 'armR'), inflate=.0035, mat=mat, gloss=gl)   # fingered glove over the fingered hand
    elif slot == 'feet':
        for side, pn in ((-1, 'legL'), (1, 'legR')):
            E = [ell((side * .12, .05, -.05), (.06, .055, .125), W), ball((side * .12, .07, .03), .055, W), seg((side * .12, .1, .02), (side * .122, .34, .02), .056, W, r2=.06)]
            if fam in ('mail', 'plate'): E.append(seg((side * .122, .34, .0), (side * .125, .5, -.02), .068, W))
            m.add(pn, organic(E, res=0.012, tris=320, mat=mat, painter=tex, gloss=gl))
    return m

# ================================================================== driver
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
            m = humanoid(d, st0, cid)
        elif rig == 'quad': m = quad(d, cid)
        elif rig == 'floater': m = floater(d, cid)
        elif rig == 'blob': m = blob(d, cid)
        elif rig == 'swarm': m = bat(d, cid)
        elif rig == 'mimic': m = mimic(d, cid)
        else: return
        h = {'swarm': 0.3}.get(rig, 2.0)
        bk = {}
        if rig == 'blob' and d.get('scale', 1) > 2: bk = dict(grime=0.07, cav_k=0.7)   # no per-vertex speckle at boss scale
        export(m, cid, height=h, ao_dist=0.2 if rig != 'swarm' else 0.03, floor_ao=rig not in ('swarm', 'floater'), **bk)
    elif cid.startswith('npc_'):
        sid = cid[4:]; s = SUR[sid]
        cl_ = npc_cloth(sid, s)    # survivors' identity colours, muted into the grimy world
        d = {"rig": "humanoid", "skin": "#a8846a", "cloth": '#%02x%02x%02x' % tuple(int(x * 255) for x in cl_), "hair": "#3a2a1a"}
        st = npc_style(sid, s); st.setdefault('stubble', sid in ('blacksmith', 'carpenter', 'scout'))
        export(humanoid(d, st, cid), cid)
    elif cid == 'shrine_statue':
        export(humanoid({"rig": "humanoid", "skin": "#8a8a86", "cloth": "#77777a", "stone": True}, {'skirt': dict(bottom=.25, flare=.34), 'bare_feet': True, 'hood': hexc('#77777a'), 'dark_eyes': True}, cid), cid)
    elif cid.startswith('wp_'):
        export_simple(cid, 'wp', weapon_shells(cid[3:]))
    elif cid.startswith('oh_'):
        export_simple(cid, 'oh', offhand_shells(cid[3:]))
    elif cid.startswith('eq_'):
        _, slot, fam = cid.split('_')
        export(eq_shells(slot, fam), cid, ao_dist=0.06, floor_ao=False, grime=0.1)
    else:
        for i, cl in enumerate(CLS):
            key = cl.get('id', '')
            if key == cid:
                export(build_class(cid, cl), 'class_' + cid)
    print("  %s %.1fs" % (cid, time.time() - t0))

# tan identity colours read as bare skin on a shirt-shaped torso: give those survivors real fabric colours
NPC_CLOTH = {'blacksmith': '#4c4842', 'carpenter': '#5e5a44', 'cook': '#4e4640', 'quartermaster': '#5a4232'}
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
    if sid == 'physician': st.update(skirt=dict(bottom=.45, flare=.32), hat=True, hat_col=hexc('#1a1a1a'))
    if sid == 'occultist': st.update(hood=dark(c, .2), skirt=dict(bottom=.25, flare=.34))
    if sid == 'cook': st.update(skirt=dict(bottom=.5, flare=.36, col=LINEN), torso_extra=[ell((0, 1.17, -.05), (.24, .17, .17), c), ell((0, 1.24, -.1), (.17, .2, .06), LINEN)])
    if sid == 'scout': st.update(hood=dark(c, .2), cape=dark(c, .3), cape_hem=.6)
    if sid == 'researcher': st.update(skirt=dict(bottom=.5, flare=.3), hands=hexc('#2a2a2a'))
    if sid == 'carpenter': st.update(sleeve=dark(c, .1), beard=hexc('#5a4030'), beard_len=.05)
    if sid == 'quartermaster': st.update(skirt=dict(bottom=.35, flare=.34), hair_long=True)
    return st

GROUPS = {
    'classes': [c['id'] for c in CLS],
    'biome1': ['shambler', 'runner', 'carrion_rat', 'dire_wolf', 'thrall', 'bat_swarm'],
    'creatures': list(CRE.keys()), 'bosses': list(BOS.keys()),
    'npcs': ['npc_' + k for k in SUR.keys()] + ['shrine_statue'],
    'weapons': ['wp_' + v for v in ['club', 'maul', 'gate', 'sling', 'sword', 'greatsword', 'staff', 'rod', 'cross', 'mace', 'crossbow', 'pistol', 'musket', 'scythe', 'sickle', 'bow', 'shovel', 'axe']] +
               ['oh_' + v for v in ['shield_round', 'shield_tower', 'lantern', 'torch', 'book', 'spyglass', 'rosary', 'scales']],
    'eq': ['eq_%s_%s' % (s, f) for s in ('chest', 'head', 'hands', 'feet') for f in ('cloth', 'hide', 'mail', 'plate')],
}

if __name__ == '__main__':
    argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else ['classes']
    ids = []
    for a in argv:
        if a == 'all':
            for g in ('classes', 'weapons', 'biome1', 'creatures', 'bosses', 'npcs', 'eq'): ids += GROUPS[g]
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
