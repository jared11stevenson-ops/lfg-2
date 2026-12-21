# ASHWICK v1.0.2 depth: wayside encounter props (gallows, wagon, blood bowl, trader's stall, clerk's desk, crossroads
# sign, salt ring, spare grave, ford bell, scarecrow, moving sack, confessional, lantern cairn).
#   blender -b -P tools/blender/gen_depth.py -- [only=ws_wagon,ws_gallows]
# Reuses the helpers and GLB writer of gen_props.py (imported, not run) and writes art/props/ws_*.glb.
import os, sys, math, random
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import gen_props as G
from gen_props import box, cyl, ico, uvsphere, place, paint, set_mat, xform, displace, finish, lin, mix, nz, fbm
from gen_props import stone_paint, iron_paint, wood_paint, bark_paint, coals, gable_roof, apply_mods, obj_from_bm
import bmesh
from mathutils import Vector

WOOD_OLD = (0.26, 0.21, 0.16)
WOOD_OLD_D = (0.09, 0.07, 0.05)
CANVAS = (0.50, 0.46, 0.38)
SALT = (0.9, 0.88, 0.82)
BRONZE = (0.42, 0.3, 0.15)

def old_wood(seed=0, grain=9.0):
    return wood_paint(WOOD_OLD, WOOD_OLD_D, grain, seed)

def plank(sx, sy, sz, loc, rot=(0, 0, 0), seed=0, paintf=None):
    p = box(sx, sy, sz, loc=(0, 0, 0), name="plank", bevel=min(0.02, sz * 0.3))
    place(p, loc=loc, rot=rot)
    for v in p.data.vertices: v.co.z += nz(v.co, 3.0, seed) * 0.008
    paint(p, paintf or old_wood(seed))
    return p

def rope(a, b, r=0.018, seg=5, sag=0.0):
    a = Vector(a); b = Vector(b)
    d = b - a
    c = cyl(r, r, d.length, seg, name="rope")
    up = Vector((0, 0, 1))
    rot = up.rotation_difference(d.normalized()).to_euler()
    place(c, loc=a, rot=rot)
    paint(c, lambda co, n, o: lin(mix((0.36, 0.3, 0.2), (0.55, 0.47, 0.32), 0.5 + 0.5 * nz(co, 30))))
    return c

def beam(a, b, r, seed=0, sq=True):
    """square (or round) timber from a to b"""
    a = Vector(a); b = Vector(b); d = b - a
    if sq:
        t = box(r * 2, r * 2, d.length, loc=(0, 0, d.length / 2), name="beam", bevel=0.015)
        xform(t)   # bake the offset: pivot at the base
    else:
        t = cyl(r, r * 0.9, d.length, 7, name="beam")
    rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_euler()
    place(t, loc=a, rot=rot)
    for v in t.data.vertices: v.co += Vector((nz(v.co, 2.0, seed), nz(v.co, 2.0, seed + 3), 0)) * 0.01
    paint(t, old_wood(seed))
    return t

# ------------------------------------------------------------------ gallows
def gen_gallows(name="ws_gallows"):
    objs = []
    # platform on stilts
    for i in range(6):
        objs.append(plank(0.32, 2.3, 0.07, (-1.0 + i * 0.36 + 0.18, 0, 0.82), seed=i))
    for x in (-0.95, 0.95):
        for y in (-1.0, 1.0):
            objs.append(beam((x, y, 0), (x, y, 0.8), 0.07, seed=int(x * 3 + y)))
    # steps
    for k in range(3):
        objs.append(plank(0.5, 0.26, 0.06, (1.35 + k * 0.26, 0.6, 0.62 - k * 0.24), seed=10 + k))
    objs.append(beam((1.25, 0.82, 0.0), (2.0, 0.82, 0.0), 0.04, seed=14)); objs.append(beam((1.25, 0.38, 0.0), (2.0, 0.38, 0.0), 0.04, seed=15))
    # upright, arm and brace
    objs.append(beam((-0.75, 0, 0.85), (-0.75, 0, 4.1), 0.11, seed=20))
    objs.append(beam((-0.9, 0, 4.0), (1.0, 0, 4.0), 0.09, seed=21))
    objs.append(beam((-0.75, 0, 3.2), (0.05, 0, 3.98), 0.055, seed=22))
    # noose (the hanged man is a figure placed by the game) and a second, empty one
    objs.append(rope((0.55, 0, 3.95), (0.55, 0, 2.95)))
    objs.append(rope((0.95, 0, 3.95), (0.95, 0, 3.3)))
    loop = bpy_torus(0.11, 0.02, (0.95, 0, 3.18))
    objs.append(loop)
    # trapdoor hinge iron
    hd = box(0.6, 0.04, 0.03, loc=(0.55, -0.32, 0.87), name="hinge"); paint(hd, iron_paint); set_mat(hd, "metal"); objs.append(hd)
    # crow on the arm
    cb = uvsphere(0.08, 8, 5, loc=(-0.2, 0, 4.18), name="crow"); cb.scale = (1.4, 0.8, 0.9); xform(cb)
    hd2 = uvsphere(0.05, 6, 4, loc=(-0.08, 0, 4.24), name="crowh")
    bk = cyl(0.015, 0.0, 0.07, 4, name="beak"); place(bk, loc=(-0.04, 0, 4.24), rot=(0, math.pi / 2, 0))
    for o in (cb, hd2, bk): paint(o, lambda co, n, o2: lin((0.04, 0.04, 0.05))); objs.append(o)
    finish(objs, name, 1800)

def bpy_torus(R, r, loc, seg=10, rs=5):
    bm = bmesh.new()
    verts = []
    for i in range(seg):
        a = i / seg * math.tau
        ring = []
        for j in range(rs):
            b = j / rs * math.tau
            p = Vector((math.cos(a) * (R + r * math.cos(b)), 0, math.sin(a) * (R + r * math.cos(b)))) + Vector((0, r * math.sin(b), 0))
            ring.append(bm.verts.new(p))
        verts.append(ring)
    for i in range(seg):
        for j in range(rs):
            a = verts[i][j]; b = verts[(i + 1) % seg][j]; c = verts[(i + 1) % seg][(j + 1) % rs]; d = verts[i][(j + 1) % rs]
            bm.faces.new((a, b, c, d))
    o = obj_from_bm(bm, "torus")
    o.location = Vector(loc); xform(o)
    paint(o, lambda co, n, o2: lin((0.5, 0.42, 0.3)))
    return o

# ------------------------------------------------------------------ the locked wagon
def wheel(loc, r=0.55, seed=0):
    objs = []
    rim = bpy_torus(r, 0.045, (0, 0, 0), 18, 5)
    hub = cyl(0.09, 0.09, 0.22, 8, loc=(0, -0.11, 0), name="hub"); place(hub, rot=(math.pi / 2, 0, 0))
    objs += [rim, hub]
    for i in range(10):
        a = i / 10 * math.tau
        s = cyl(0.025, 0.02, r, 4, name="spoke"); place(s, rot=(0, a, 0))
        objs.append(s)
    for o in objs:
        paint(o, old_wood(seed, 14.0))
    # iron tyre
    ty = bpy_torus(r + 0.03, 0.025, (0, 0, 0), 18, 4); paint(ty, iron_paint); set_mat(ty, "metal"); objs.append(ty)
    for o in objs:
        o.location = Vector(o.location) + Vector(loc); xform(o)
    return objs

def gen_wagon(name="ws_wagon"):
    objs = []
    L, Wd, H0 = 3.0, 1.5, 0.75
    # bed and sides of planks
    for i in range(5):
        objs.append(plank(L, 0.3, 0.06, (0, -Wd / 2 + 0.15 + i * 0.3, H0), seed=i))
    for side in (-1, 1):
        for k in range(3):
            objs.append(plank(L, 0.05, 0.22, (0, side * Wd / 2, H0 + 0.16 + k * 0.23), seed=10 + k + side))
    # front board and rear door with padlock
    for k in range(3): objs.append(plank(0.05, Wd, 0.22, (L / 2, 0, H0 + 0.16 + k * 0.23), seed=20 + k))
    door = plank(0.06, Wd * 0.9, 1.4, (-L / 2, 0, H0 + 0.75), seed=30); objs.append(door)
    for z in (H0 + 0.35, H0 + 1.15):
        st = box(0.03, Wd * 0.92, 0.06, loc=(-L / 2 - 0.04, 0, z), name="strap"); paint(st, iron_paint); set_mat(st, "metal"); objs.append(st)
    lk = box(0.06, 0.12, 0.14, loc=(-L / 2 - 0.08, 0.0, H0 + 0.75), name="lock"); paint(lk, lambda co, n, o: lin((0.5, 0.48, 0.42))); set_mat(lk, "metal"); objs.append(lk)
    sh = bpy_torus(0.045, 0.012, (-L / 2 - 0.08, 0, H0 + 0.86), 8, 4); paint(sh, lambda co, n, o: lin((0.5, 0.48, 0.42))); set_mat(sh, "metal"); objs.append(sh)
    # canvas cover over hoops
    bm = bmesh.new()
    nx, na = 8, 10
    grid = []
    for i in range(nx + 1):
        x = -L / 2 + 0.05 + (L - 0.1) * i / nx
        row = []
        for j in range(na + 1):
            a = math.pi * j / na
            sag = 0.05 * math.sin(i / nx * math.pi * nx) if 0 < i < nx else 0.0
            y = -math.cos(a) * (Wd / 2 + 0.04)
            z = H0 + 0.75 + math.sin(a) * 0.95 - abs(sag) * math.sin(a)
            row.append(bm.verts.new((x, y, z)))
        grid.append(row)
    for i in range(nx):
        for j in range(na):
            bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]))
    cv = obj_from_bm(bm, "canvas", "cloth"); m = cv.modifiers.new("s", "SOLIDIFY"); m.thickness = 0.02; apply_mods(cv)
    def canvas_paint(co, n, o):
        t = 0.5 + 0.5 * fbm(co, 2.0, 7)
        c = mix(dark3(CANVAS, 0.55), CANVAS, t)
        if math.sin(co.x * 9.0) > 0.96: c = dark3(c, 0.4)   # seams
        c = mix(c, (0.12, 0.1, 0.08), max(0.0, (H0 + 1.0 - co.z)) * 0.6)   # mud splash low
        return lin(c)
    paint(cv, canvas_paint); objs.append(cv)
    for i in (1, 4, 7):
        x = -L / 2 + 0.05 + (L - 0.1) * i / nx
        hp = bpy_torus(Wd / 2 + 0.05, 0.03, (x, 0, H0 + 0.75), 12, 4)
        for v in hp.data.vertices:
            if v.co.z < H0 + 0.75: v.co.z = H0 + 0.75
        paint(hp, old_wood(i)); objs.append(hp)
    # wheels, axles, shafts resting in the mud
    for x in (-0.9, 0.95):
        for side in (-1, 1):
            objs += wheel((x, side * (Wd / 2 + 0.12), 0.55), 0.55, int(x * 10) + side)
        ax = cyl(0.05, 0.05, Wd + 0.3, 6, name="axle"); place(ax, loc=(x, -(Wd + 0.3) / 2, 0.55), rot=(-math.pi / 2, 0, 0)); paint(ax, old_wood(3)); objs.append(ax)
    for side in (-1, 1):
        objs.append(beam((L / 2, side * 0.45, H0 - 0.05), (L / 2 + 1.9, side * 0.38, 0.06), 0.04, seed=40 + side))
    # lantern on a hook by the door
    lh = beam((-L / 2 + 0.05, Wd / 2, H0 + 1.4), (-L / 2 - 0.3, Wd / 2 + 0.1, H0 + 1.45), 0.02, seed=50); objs.append(lh)
    ln = cyl(0.08, 0.07, 0.2, 6, loc=(-L / 2 - 0.3, Wd / 2 + 0.1, H0 + 1.15), name="ln"); paint(ln, lambda co, n, o: lin((0.9, 0.6, 0.3))); set_mat(ln, "emit"); objs.append(ln)
    finish(objs, name, 2400)

def dark3(c, k): return tuple(x * (1 - k) for x in c)

# ------------------------------------------------------------------ the blood bowl
def gen_bowl(name="ws_bowl"):
    objs = []
    st = cyl(0.42, 0.55, 0.95, 9, name="stump")
    displace(st, 0.05, 2.0, 4)
    paint(st, stone_paint((0.36, 0.34, 0.32), (0.14, 0.13, 0.12), 3.0, 3))
    objs.append(st)
    prof = [(0.0, 0.0), (0.3, 0.0), (0.62, 0.12), (0.7, 0.32), (0.64, 0.34), (0.56, 0.18), (0.0, 0.12)]
    bm = bmesh.new()
    rings = []
    seg = 16
    for (r, z) in prof:
        rings.append([bm.verts.new((math.cos(i / seg * math.tau) * r, math.sin(i / seg * math.tau) * r, z + 0.95)) for i in range(seg)])
    for k in range(len(rings) - 1):
        for i in range(seg):
            bm.faces.new((rings[k][i], rings[k][(i + 1) % seg], rings[k + 1][(i + 1) % seg], rings[k + 1][i]))
    bw = obj_from_bm(bm, "bowl")
    def bowl_paint(co, n, o):
        r = math.hypot(co.x, co.y)
        base = stone_paint((0.4, 0.38, 0.35), (0.16, 0.15, 0.14), 4.0, 5)(co, n, o)
        if n.z > 0.3 and r < 0.6: return lin(mix((0.18, 0.02, 0.02), (0.38, 0.05, 0.04), 0.5 + 0.5 * nz(co, 8)))   # old blood
        if r > 0.6 and co.z > 1.05 and nz(co, 12, 2) > 0.25: return lin((0.3, 0.04, 0.03))   # drips over the rim
        return base
    paint(bw, bowl_paint); objs.append(bw)
    pool = cyl(0.5, 0.5, 0.01, 14, loc=(0, 0, 1.1), name="pool"); paint(pool, lambda co, n, o: lin((0.16, 0.01, 0.01))); set_mat(pool, "flesh"); objs.append(pool)
    # offerings at the foot
    for i in range(5):
        a = i * 1.3 + 0.4
        s = ico(0.07, 1, loc=(math.cos(a) * 0.75, math.sin(a) * 0.75, 0.04), name="tooth"); s.scale = (0.6, 0.6, 1.3); xform(s)
        paint(s, lambda co, n, o: lin((0.76, 0.72, 0.6))); objs.append(s)
    finish(objs, name, 1200)

# ------------------------------------------------------------------ trader's stall
def gen_stall(name="ws_stall"):
    objs = []
    objs.append(plank(1.8, 0.8, 0.06, (0, 0, 0.92), seed=1))
    for x in (-0.82, 0.82):
        for y in (-0.33, 0.33): objs.append(beam((x, y, 0), (x, y, 0.9), 0.04, seed=int(x * 5 + y * 3)))
    # black cloth draped over the front
    bm = bmesh.new(); vs = []
    for i in range(13):
        x = -0.95 + 1.9 * i / 12
        vs.append([bm.verts.new((x, 0.42 + 0.03 * math.sin(i * 1.7), 0.95)), bm.verts.new((x + 0.02 * math.sin(i * 2.3), 0.45 + 0.04 * math.sin(i * 2.1), 0.2 + 0.08 * math.sin(i * 1.3)))])
    for i in range(12): bm.faces.new((vs[i][0], vs[i + 1][0], vs[i + 1][1], vs[i][1]))
    cl = obj_from_bm(bm, "drape", "cloth"); m = cl.modifiers.new("s", "SOLIDIFY"); m.thickness = 0.015; apply_mods(cl)
    paint(cl, lambda co, n, o: lin(mix((0.05, 0.04, 0.05), (0.14, 0.1, 0.12), 0.5 + 0.5 * nz(co, 5)))); objs.append(cl)
    # the scales
    met = lambda co, n, o: lin(mix(BRONZE, (0.65, 0.5, 0.28), 0.5 + 0.5 * nz(co, 9)))
    post = cyl(0.025, 0.02, 0.6, 6, loc=(0, 0, 0.95), name="spost")
    arm = cyl(0.015, 0.015, 0.7, 5, name="sarm"); place(arm, loc=(-0.35, 0, 1.52), rot=(0, math.pi / 2, 0))
    base = cyl(0.12, 0.14, 0.04, 10, loc=(0, 0, 0.95), name="sbase")
    pans = []
    for x in (-0.33, 0.33):
        pn = cyl(0.13, 0.1, 0.04, 10, loc=(x, 0, 1.12 if x < 0 else 1.2), name="pan"); pans.append(pn)
        for k in range(3):
            a = k / 3 * math.tau
            pans.append(rope((x + math.cos(a) * 0.11, math.sin(a) * 0.11, 1.15 if x < 0 else 1.23), (x, 0, 1.52), 0.004, 3))
    for o in [post, arm, base] + [p for p in pans if p.name.startswith("pan")]:
        paint(o, met); set_mat(o, "metal")
    objs += [post, arm, base] + pans
    # jars with things in them
    for i, x in enumerate((-0.7, -0.5, 0.55, 0.72)):
        j = cyl(0.07, 0.08, 0.2, 8, loc=(x, -0.15 + (i % 2) * 0.1, 0.95), name="jar"); paint(j, lambda co, n, o: lin((0.28, 0.32, 0.26))); set_mat(j, "glass"); objs.append(j)
        k_ = uvsphere(0.04, 6, 4, loc=(x, -0.15 + (i % 2) * 0.1, 1.03), name="thing"); paint(k_, lambda co, n, o: lin((0.6, 0.55, 0.45))); objs.append(k_)
    # awning on two poles
    for x in (-0.95, 0.95): objs.append(beam((x, -0.5, 0), (x, -0.5, 2.1), 0.035, seed=60 + int(x)))
    bm = bmesh.new()
    a0 = [bm.verts.new((-1.0, -0.55, 2.1)), bm.verts.new((1.0, -0.55, 2.1)), bm.verts.new((1.0, 0.7, 1.75)), bm.verts.new((-1.0, 0.7, 1.75))]
    bm.faces.new(a0)
    aw = obj_from_bm(bm, "awning", "cloth"); m = aw.modifiers.new("s", "SOLIDIFY"); m.thickness = 0.02; apply_mods(aw)
    paint(aw, lambda co, n, o: lin(mix((0.22, 0.14, 0.1), (0.38, 0.26, 0.16), 0.5 + 0.5 * math.sin(co.x * 10)))); objs.append(aw)
    finish(objs, name, 2000)

# ------------------------------------------------------------------ clerk's desk
def gen_desk(name="ws_desk"):
    objs = []
    objs.append(plank(1.1, 0.65, 0.05, (0, 0, 0.82), rot=(0.12, 0, 0), seed=3))
    for x in (-0.5, 0.5):
        for y in (-0.27, 0.27): objs.append(beam((x, y, 0), (x, y, 0.8 + y * 0.12), 0.03, seed=int(x * 7 + y * 5)))
    # ledger, open
    for sx in (-1, 1):
        cv = box(0.34, 0.46, 0.02, loc=(sx * 0.175, 0.0, 0.87), name="cover"); cv.rotation_euler = (0.12, sx * -0.05, 0); xform(cv)
        paint(cv, lambda co, n, o: lin((0.18, 0.07, 0.05))); objs.append(cv)
        pg = box(0.31, 0.43, 0.05, loc=(sx * 0.165, 0.0, 0.9), name="pages"); pg.rotation_euler = (0.12, sx * -0.07, 0); xform(pg)
        def pp(co, n, o, sx=sx):
            c = (0.82, 0.77, 0.62)
            if n.z > 0.5 and math.sin(co.y * 140) > 0.8 and abs(co.x - sx * 0.165) < 0.12: c = (0.2, 0.17, 0.15)
            return lin(c)
        paint(pg, pp); objs.append(pg)
    ink = cyl(0.04, 0.05, 0.07, 8, loc=(0.45, 0.2, 0.84), name="ink"); paint(ink, lambda co, n, o: lin((0.05, 0.05, 0.07))); set_mat(ink, "glass"); objs.append(ink)
    qu = cyl(0.006, 0.002, 0.3, 4, name="quill"); place(qu, loc=(0.45, 0.2, 0.88), rot=(0.4, 0.2, 0)); paint(qu, lambda co, n, o: lin((0.85, 0.83, 0.78))); objs.append(qu)
    # stool behind
    objs.append(cyl(0.2, 0.2, 0.05, 10, loc=(0, -0.85, 0.5), name="seat"))
    paint(objs[-1], old_wood(5))
    for k in range(3):
        a = k / 3 * math.tau
        objs.append(beam((math.cos(a) * 0.15, -0.85 + math.sin(a) * 0.15, 0), (math.cos(a) * 0.12, -0.85 + math.sin(a) * 0.12, 0.5), 0.02, seed=70 + k))
    # lantern pole
    objs.append(beam((0.75, 0.25, 0), (0.75, 0.25, 1.7), 0.03, seed=80))
    objs.append(beam((0.75, 0.25, 1.68), (0.45, 0.25, 1.7), 0.02, seed=81))
    ln = cyl(0.07, 0.06, 0.18, 6, loc=(0.45, 0.25, 1.42), name="ln"); paint(ln, lambda co, n, o: lin((0.95, 0.7, 0.35))); set_mat(ln, "emit"); objs.append(ln)
    finish(objs, name, 1400)

# ------------------------------------------------------------------ crossroads sign
def gen_signpost(name="ws_signpost"):
    objs = [beam((0, 0, 0), (0, 0, 2.7), 0.07, seed=1)]
    for i, (a, z) in enumerate(((0.2, 2.35), (1.75, 2.1), (3.3, 1.9), (4.9, 2.25))):
        sg = box(1.0, 0.05, 0.22, loc=(0.5, 0, 0), name="sign")
        for v in sg.data.vertices:
            if v.co.x > 0.9: v.co.z *= 0.25
        place(sg, loc=(0, 0, z), rot=(0, 0.05 * (i - 1.5), a))
        paint(sg, wood_paint((0.34, 0.28, 0.2), (0.12, 0.09, 0.07), 9.0, i)); objs.append(sg)
    # a dead wreath hung on the post
    wr = bpy_torus(0.22, 0.05, (0, -0.09, 1.55), 12, 5)
    for v in wr.data.vertices: v.co += Vector((nz(v.co, 9, 1), nz(v.co, 9, 2), nz(v.co, 9, 3))) * 0.03
    paint(wr, lambda co, n, o: lin(mix((0.18, 0.14, 0.08), (0.36, 0.3, 0.16), 0.5 + 0.5 * nz(co, 10)))); objs.append(wr)
    for i in range(6):
        a = i * 1.05
        st = ico(0.18, 1, loc=(math.cos(a) * 0.35, math.sin(a) * 0.35, 0.06), name="stone"); displace(st, 0.03, 4, i); paint(st, stone_paint()); objs.append(st)
    finish(objs, name, 1100)

# ------------------------------------------------------------------ salt ring
def gen_salt_ring(name="ws_salt_ring"):
    objs = []
    ring = bpy_torus(1.6, 0.09, (0, 0, 0.0), 40, 5)
    for v in ring.data.vertices:
        if v.co.z < 0: v.co.z = 0.0
        v.co.z *= 0.6
        v.co += Vector((nz(v.co, 6, 1), nz(v.co, 6, 2), 0)) * 0.05
    paint(ring, lambda co, n, o: lin(mix((0.7, 0.68, 0.62), SALT, 0.5 + 0.5 * nz(co, 14))))
    set_mat(ring, "wax"); objs.append(ring)
    # the worn path of something walking round and round
    bm = bmesh.new(); rr = []
    for i in range(48):
        a = i / 48 * math.tau
        rr.append((bm.verts.new((math.cos(a) * 2.45, math.sin(a) * 2.45, 0.012)), bm.verts.new((math.cos(a) * 2.9, math.sin(a) * 2.9, 0.012))))
    for i in range(48): bm.faces.new((rr[i][0], rr[(i + 1) % 48][0], rr[(i + 1) % 48][1], rr[i][1]))
    pth = obj_from_bm(bm, "path")
    paint(pth, lambda co, n, o: lin(mix((0.05, 0.04, 0.03), (0.13, 0.1, 0.07), 0.5 + 0.5 * nz(co, 4))))
    objs.append(pth)
    # a sack of salt and a scoop inside the ring
    sk = ico(0.22, 2, loc=(0.7, 0.5, 0.18), name="saltsack"); sk.scale = (1, 0.8, 1.15); xform(sk); displace(sk, 0.03, 5, 3)
    paint(sk, lambda co, n, o: lin((0.55, 0.5, 0.4))); set_mat(sk, "cloth"); objs.append(sk)
    finish(objs, name, 1100)

# ------------------------------------------------------------------ the spare grave
def gen_grave(name="ws_grave"):
    objs = []
    # the hole: four dark walls and a floor, sunk a little (the ground mesh covers the rim)
    for (sx, sy, x, y) in ((2.0, 0.08, 0, 0.5), (2.0, 0.08, 0, -0.5), (0.08, 1.0, 1.0, 0), (0.08, 1.0, -1.0, 0)):
        w = box(sx, sy, 0.9, loc=(x, y, -0.4), name="wall"); paint(w, lambda co, n, o: lin(mix((0.05, 0.04, 0.03), (0.16, 0.12, 0.08), 0.5 + 0.5 * nz(co, 6)))); objs.append(w)
    fl = box(2.0, 1.0, 0.04, loc=(0, 0, -0.08), name="hole"); paint(fl, lambda co, n, o: lin((0.02, 0.018, 0.015))); objs.append(fl)
    # the heap of dug earth
    mound = ico(1.0, 3, loc=(0, 1.35, 0.0), name="mound"); mound.scale = (1.25, 0.6, 0.45); xform(mound); displace(mound, 0.08, 2.5, 4)
    for v in mound.data.vertices:
        if v.co.z < 0: v.co.z = 0
    paint(mound, lambda co, n, o: lin(mix((0.1, 0.07, 0.05), (0.24, 0.17, 0.11), 0.5 + 0.5 * fbm(co, 3, 2))))
    objs.append(mound)
    # spade stuck in the heap
    sh = beam((0.5, 1.35, 0.1), (0.62, 1.3, 1.25), 0.02, seed=4, sq=False); objs.append(sh)
    bl = box(0.2, 0.03, 0.28, loc=(0.49, 1.35, 0.1), name="blade"); paint(bl, iron_paint); set_mat(bl, "metal"); objs.append(bl)
    gr = box(0.16, 0.03, 0.03, loc=(0.62, 1.3, 1.25), name="grip"); paint(gr, old_wood(9)); objs.append(gr)
    # the name board
    bd = plank(0.5, 0.04, 0.6, (-1.25, 0, 0.75), rot=(0, 0.08, 0), seed=11)
    def bp(co, n, o):
        c = old_wood(11)(co, n, o)
        if abs(n.x) > 0.6 and 0.6 < co.z < 0.95 and math.sin(co.y * 60) > 0.2 and math.sin(co.z * 45) > 0.0: return lin((0.9, 0.85, 0.7))   # fresh-cut letters
        return c
    paint(bd, bp); objs.append(bd)
    objs.append(beam((-1.25, 0, 0), (-1.25, 0, 0.5), 0.04, seed=12))
    finish(objs, name, 1300)

# ------------------------------------------------------------------ the bell under the ford
def gen_bell(name="ws_bell"):
    prof = [(0.0, 0.98), (0.14, 0.97), (0.26, 0.88), (0.3, 0.7), (0.34, 0.45), (0.44, 0.2), (0.56, 0.05), (0.58, 0.0), (0.5, 0.02), (0.4, 0.15), (0.3, 0.42), (0.26, 0.68), (0.2, 0.86), (0.0, 0.9)]
    bm = bmesh.new(); seg = 18; rings = []
    for (r, z) in prof:
        rings.append([bm.verts.new((math.cos(i / seg * math.tau) * r, math.sin(i / seg * math.tau) * r, z)) for i in range(seg)])
    for k in range(len(rings) - 1):
        for i in range(seg):
            bm.faces.new((rings[k][i], rings[k][(i + 1) % seg], rings[k + 1][(i + 1) % seg], rings[k + 1][i]))
    b = obj_from_bm(bm, "bell", "metal")
    place(b, loc=(0, 0, -0.25), rot=(0.55, 0.1, 0))
    def bellp(co, n, o):
        t = 0.5 + 0.5 * fbm(co, 4, 1)
        c = mix((0.18, 0.28, 0.22), BRONZE, t)   # verdigris
        if co.z < 0.05: c = mix(c, (0.04, 0.05, 0.04), 0.6)
        return lin(c)
    paint(b, bellp)
    objs = [b]
    yk = beam((-0.75, 0.25, 0.25), (0.6, 0.3, 0.6), 0.07, seed=3); objs.append(yk)
    for i in range(4):
        st = ico(0.25, 1, loc=(math.cos(i * 1.6) * 0.95, math.sin(i * 1.6) * 0.8, 0.02), name="stone"); st.scale.z = 0.5; xform(st); displace(st, 0.04, 4, i)
        paint(st, stone_paint((0.25, 0.27, 0.25), (0.08, 0.09, 0.08), 3, i)); objs.append(st)
    finish(objs, name, 1200)

# ------------------------------------------------------------------ scarecrow in a good coat
def gen_scarecrow(name="ws_scarecrow"):
    objs = [beam((0, 0, 0), (0, 0, 2.35), 0.05, seed=1, sq=False), beam((-0.8, 0, 1.75), (0.8, 0, 1.75), 0.04, seed=2, sq=False)]
    # burlap head, stitched mouth
    hd = ico(0.2, 2, loc=(0, 0, 2.3), name="head"); hd.scale = (0.9, 0.85, 1.05); xform(hd); displace(hd, 0.02, 6, 3)
    def hp(co, n, o):
        c = mix((0.42, 0.34, 0.22), (0.56, 0.47, 0.32), 0.5 + 0.5 * nz(co, 20))
        if n.y < -0.6 and abs(co.z - 2.24) < 0.015 and abs(co.x) < 0.09: c = (0.08, 0.05, 0.04)
        if n.y < -0.5 and 2.33 < co.z < 2.38 and 0.04 < abs(co.x) < 0.09: c = (0.02, 0.02, 0.02)
        return lin(c)
    paint(hd, hp); set_mat(hd, "cloth"); objs.append(hd)
    hat = cyl(0.27, 0.27, 0.03, 12, loc=(0, 0, 2.43), name="brim"); crown = cyl(0.16, 0.13, 0.22, 10, loc=(0, 0, 2.45), name="crown")
    for o in (hat, crown): paint(o, lambda co, n, o2: lin((0.07, 0.06, 0.06))); set_mat(o, "cloth"); objs.append(o)
    # the coat: a flared tube with sleeves along the crossbar and a velvet collar
    prof = [(0.17, 2.12), (0.24, 1.95), (0.25, 1.6), (0.29, 1.2), (0.34, 0.85)]
    bm = bmesh.new(); seg = 14; rings = []
    for k, (r, z) in enumerate(prof):
        rings.append([bm.verts.new((math.cos(i / seg * math.tau) * r * (1.0 + (0.12 * math.sin(i * 2.7 + k) if k == len(prof) - 1 else 0.0)), math.sin(i / seg * math.tau) * r * 0.8, z)) for i in range(seg)])
    for k in range(len(rings) - 1):
        for i in range(seg):
            bm.faces.new((rings[k][i], rings[k][(i + 1) % seg], rings[k + 1][(i + 1) % seg], rings[k + 1][i]))
    coat = obj_from_bm(bm, "coat", "cloth"); m = coat.modifiers.new("s", "SOLIDIFY"); m.thickness = 0.02; apply_mods(coat)
    paint(coat, lambda co, n, o: lin(mix((0.13, 0.15, 0.2), (0.22, 0.24, 0.3), 0.5 + 0.5 * nz(co, 4)))); objs.append(coat)
    for sx in (-1, 1):
        sl = cyl(0.09, 0.11, 0.62, 8, name="sleeve"); place(sl, loc=(sx * 0.18, 0, 1.75), rot=(0, sx * math.pi / 2, 0))
        paint(sl, lambda co, n, o: lin((0.17, 0.19, 0.25))); set_mat(sl, "cloth"); objs.append(sl)
        for k in range(4):
            st = cyl(0.012, 0.004, 0.22, 3, name="straw"); place(st, loc=(sx * 0.8, 0, 1.75), rot=(0.3 * (k - 1.5), sx * (math.pi / 2 + 0.2), 0))
            paint(st, lambda co, n, o: lin((0.7, 0.6, 0.32))); objs.append(st)
    col = bpy_torus(0.19, 0.045, (0, 0, 2.1), 12, 4)
    for v in col.data.vertices:
        y = v.co.y; v.co.y = -v.co.z + 2.1; v.co.z = 2.1 + y   # lay it flat
    paint(col, lambda co, n, o: lin((0.3, 0.06, 0.08))); set_mat(col, "cloth"); objs.append(col)
    for k in range(4):
        bt = uvsphere(0.025, 6, 4, loc=(0.0, -0.22 - k * 0.012, 1.95 - k * 0.22), name="btn"); paint(bt, lambda co, n, o: lin((0.75, 0.55, 0.22))); set_mat(bt, "metal"); objs.append(bt)
    # crows in a ring on the ground, none on it
    for i in range(6):
        a = i / 6 * math.tau + 0.3
        x, y = math.cos(a) * 1.6, math.sin(a) * 1.6
        cb = uvsphere(0.09, 8, 5, loc=(x, y, 0.1), name="crow"); cb.scale = (1.5, 0.85, 0.9); xform(cb)
        hh = uvsphere(0.055, 6, 4, loc=(x - math.cos(a) * 0.12, y - math.sin(a) * 0.12, 0.18), name="crowh")
        for o in (cb, hh): paint(o, lambda co, n, o2: lin((0.03, 0.03, 0.04))); objs.append(o)
    finish(objs, name, 1800)

# ------------------------------------------------------------------ a sack that moves
def gen_sack(name="ws_sack"):
    sk = ico(0.5, 3, name="sack"); sk.scale = (1.35, 0.7, 0.55); xform(sk)
    for v in sk.data.vertices:
        if v.co.z < -0.2: v.co.z = -0.2 + (v.co.z + 0.2) * 0.2
        if v.co.x > 0.45: v.co.y *= 0.55; v.co.z *= 0.6   # gathered neck
    displace(sk, 0.05, 3, 2)
    sk.location = (0, 0, 0.22); xform(sk)
    def sp(co, n, o):
        c = mix((0.36, 0.3, 0.2), (0.5, 0.43, 0.3), 0.5 + 0.5 * nz(co, 25))
        c = mix(c, (0.15, 0.11, 0.07), max(0.0, 0.25 - co.z) * 2.5)
        if nz(co, 3, 7) > 0.35: c = mix(c, (0.22, 0.05, 0.04), 0.5)   # something seeping
        return lin(c)
    paint(sk, sp); set_mat(sk, "cloth")
    objs = [sk]
    for k in range(3): objs.append(bpy_torus(0.12 - k * 0.01, 0.018, (0.62 + k * 0.04, 0, 0.22), 10, 4))
    for o in objs[1:]:
        for v in o.data.vertices:
            x = v.co.x - 0.66; v.co.x = 0.66 + v.co.y * 0.3; v.co.y = x * 0.3 + v.co.y
    objs.append(rope((0.75, 0.0, 0.22), (1.5, 0.35, 0.02)))
    finish(objs, name, 1200)

# ------------------------------------------------------------------ roadside confessional
def gen_booth(name="ws_booth"):
    objs = []
    W, D, H = 1.9, 0.9, 2.3
    for x in (-W / 2, 0.0, W / 2):
        for k in range(4):
            objs.append(plank(0.05, D, H / 4, (x, 0, H / 8 + k * H / 4), seed=int(x * 10) + k))
    for k in range(6): objs.append(plank(W / 6, 0.05, H, (-W / 2 + W / 12 + k * W / 6, D / 2, H / 2), seed=20 + k))   # back
    objs.append(plank(W + 0.2, D + 0.2, 0.08, (0, 0, H + 0.04), seed=30))
    objs.append(plank(W + 0.3, D + 0.3, 0.05, (0, 0, H + 0.12), seed=31))
    # cross on top
    objs.append(beam((0, 0, H + 0.15), (0, 0, H + 0.75), 0.03, seed=32))
    objs.append(beam((-0.18, 0, H + 0.55), (0.18, 0, H + 0.55), 0.025, seed=33))
    # priest's side: a door; penitent's side: a curtain and a kneeler
    objs.append(plank(W / 2 - 0.1, 0.04, H - 0.2, (W / 4, -D / 2, (H - 0.2) / 2), seed=40))
    kn = box(0.2, 0.2, 0.03, loc=(W / 4 + 0.25, -D / 2 - 0.01, 1.05), name="knob"); paint(kn, iron_paint); set_mat(kn, "metal")
    bm = bmesh.new(); vs = []
    for i in range(11):
        x = -W / 2 + 0.05 + (W / 2 - 0.1) * i / 10
        y = -D / 2 - 0.02 + 0.04 * math.sin(i * 1.9)
        vs.append((bm.verts.new((x, y, H - 0.12)), bm.verts.new((x + 0.015 * math.sin(i * 2.7), y - 0.04 * math.sin(i * 1.3), 0.12))))
    for i in range(10): bm.faces.new((vs[i][0], vs[i + 1][0], vs[i + 1][1], vs[i][1]))
    cu = obj_from_bm(bm, "curtain", "cloth"); m = cu.modifiers.new("s", "SOLIDIFY"); m.thickness = 0.015; apply_mods(cu)
    paint(cu, lambda co, n, o: lin(mix((0.18, 0.04, 0.05), (0.32, 0.08, 0.08), 0.5 + 0.5 * math.sin(co.x * 40)))); objs.append(cu)
    # grille between the halves
    for k in range(5):
        g = box(0.06, 0.012, 0.4, loc=(0.0, -0.18 + k * 0.09, 1.35), name="grille"); paint(g, iron_paint); set_mat(g, "metal"); objs.append(g)
    objs.append(kn)
    finish(objs, name, 1800)

# ------------------------------------------------------------------ lantern cairn
def gen_cairn(name="ws_cairn"):
    objs = []
    rnd = random.Random(5)
    for k in range(26):
        lvl = k // 9
        a = rnd.random() * math.tau
        r = (1.1 - lvl * 0.35) * (0.4 + 0.6 * rnd.random())
        s = ico(0.28 - lvl * 0.04, 1, loc=(math.cos(a) * r, math.sin(a) * r, 0.12 + lvl * 0.32), name="st"); s.scale.z = 0.7; xform(s)
        displace(s, 0.05, 4, k); paint(s, stone_paint((0.38, 0.36, 0.33), (0.14, 0.13, 0.12), 3, k)); objs.append(s)
    for k in range(11):
        a = k / 11 * math.tau * 1.3 + rnd.random() * 0.3
        lvl = k % 3
        r = 1.05 - lvl * 0.32
        x, y, z = math.cos(a) * r, math.sin(a) * r, 0.28 + lvl * 0.32
        body = cyl(0.06, 0.055, 0.15, 6, loc=(x, y, z), name="lantern")
        lit = k not in (2, 6, 9)
        paint(body, lambda co, n, o, lit=lit: lin((1.0, 0.72, 0.35)) if lit else lin((0.12, 0.11, 0.1)))
        set_mat(body, "emit" if lit else "metal"); objs.append(body)
        cap = cyl(0.075, 0.01, 0.07, 6, loc=(x, y, z + 0.15), name="lcap"); paint(cap, iron_paint); set_mat(cap, "metal"); objs.append(cap)
    top = cyl(0.07, 0.06, 0.17, 6, loc=(0.05, 0.0, 1.05), name="nameless"); paint(top, lambda co, n, o: lin((0.12, 0.11, 0.1))); set_mat(top, "metal"); objs.append(top)
    finish(objs, name, 2000)

ALL = [gen_gallows, gen_wagon, gen_bowl, gen_stall, gen_desk, gen_signpost, gen_salt_ring, gen_grave, gen_bell, gen_scarecrow, gen_sack, gen_booth, gen_cairn]

if __name__ == "__main__":
    os.makedirs(G.OUT, exist_ok=True)
    G.reset()
    for fn in ALL:
        try:
            fn()
        except Exception as ex:
            import traceback; traceback.print_exc()
            G.REPORT.append("FAILED %s: %s" % (fn.__name__, ex))
    print("\n".join(G.REPORT))
