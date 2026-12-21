# ASHWICK world props generator.
#   blender -b -P tools/blender/gen_props.py -- [only=name,name] [notex]
# Writes art/props/<name>.glb (one joined mesh per prop, vertex-coloured, materials named by class:
#   solid / foliage / emit / metal / flesh / glass / wax) and tileable noise textures to art/props/tex/
# (textures are made by re-running this file under system python3 with numpy, since Blender ships none).
import os, sys, math, random, subprocess

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "art", "props")
TEX = os.path.join(OUT, "tex")

# ------------------------------------------------------------------ textures (python3 + numpy)
def make_textures():
    import numpy as np
    import zlib, struct
    N = 512
    rng = np.random.default_rng(7)

    def save_png(path, arr):
        arr = np.clip(arr, 0, 255).astype(np.uint8)
        h, w, c = arr.shape
        raw = b"".join(b"\x00" + arr[y].tobytes() for y in range(h))
        def chunk(t, d):
            c_ = struct.pack(">I", len(d)) + t + d
            return c_ + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
        ct = {1: 0, 3: 2, 4: 6}[c]
        png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, ct, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
        open(path, "wb").write(png)

    def spectral(beta, lo=1.0, hi=None):
        # tileable fractal noise via filtered white noise in frequency space
        white = rng.standard_normal((N, N))
        f = np.fft.fft2(white)
        fx = np.fft.fftfreq(N)[:, None] * N
        fy = np.fft.fftfreq(N)[None, :] * N
        r = np.sqrt(fx * fx + fy * fy)
        r[0, 0] = 1.0
        amp = 1.0 / r ** beta
        amp[r < lo] = 0.0
        if hi is not None: amp[r > hi] = 0.0
        out = np.real(np.fft.ifft2(f * amp))
        out -= out.min(); out /= out.max()
        return out

    def voronoi(npts, seed):
        r2 = np.random.default_rng(seed)
        pts = r2.random((npts, 2)) * N
        yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
        d1 = np.full((N, N), 1e9, np.float32); d2 = np.full((N, N), 1e9, np.float32)
        for p in pts:
            dx = np.abs(xx - p[0]); dx = np.minimum(dx, N - dx)
            dy = np.abs(yy - p[1]); dy = np.minimum(dy, N - dy)
            d = np.sqrt(dx * dx + dy * dy)
            m = d < d1
            d2 = np.where(m, d1, np.minimum(d2, d)); d1 = np.where(m, d, d1)
        return d1, d2

    low = spectral(2.2, 1, 24)
    mid = spectral(1.6, 4, 90)
    hi_ = spectral(1.0, 30, None)
    d1, d2 = voronoi(90, 3)
    cell = (d2 - d1); cell = cell / cell.max()
    rgba = np.stack([low, mid, hi_, cell], -1) * 255.0
    save_png(os.path.join(TEX, "noise.png"), rgba)
    # leaf litter / pebble mask: small voronoi cells with random per-cell value
    e1, e2 = voronoi(700, 11)
    edge = np.clip((e2 - e1) / 4.0, 0, 1)
    # per-cell random id via nearest point hashing approximated by quantised d1 pattern
    ids = spectral(0.2, 60, None)
    lit = np.stack([edge, ids, np.clip(e1 / 14.0, 0, 1), spectral(1.3, 8, 200)], -1) * 255.0
    save_png(os.path.join(TEX, "litter.png"), lit)
    # detail normal map from combined height (rock grain)
    h = low * 0.25 + mid * 0.45 + hi_ * 0.3 + (1.0 - np.clip(d1 / 30.0, 0, 1)) * 0.25
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 6.0
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 6.0
    nz = np.ones_like(h)
    ln = np.sqrt(gx * gx + gy * gy + nz * nz)
    nrm = np.stack([-gx / ln, -gy / ln, nz / ln], -1) * 0.5 + 0.5
    save_png(os.path.join(TEX, "rock_n.png"), nrm * 255.0)
    print("textures written")

if __name__ == "__main__" and "bpy" not in sys.modules:
    try:
        import bpy  # noqa
    except ImportError:
        os.makedirs(TEX, exist_ok=True)
        make_textures()
        sys.exit(0)

# ------------------------------------------------------------------ blender helpers
import bpy, bmesh
from mathutils import Vector, Matrix, noise, Euler

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ONLY = None
for a in ARGS:
    if a.startswith("only="): ONLY = set(a[5:].split(","))
REPORT = []

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def material(name):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
    return m

def obj_from_bm(bm, name, mat="solid"):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    ob.data.materials.append(material(mat))
    return ob

def set_mat(ob, mat):
    ob.data.materials.clear(); ob.data.materials.append(material(mat))

def apply_mods(ob):
    bpy.context.view_layer.objects.active = ob
    for o in bpy.context.selected_objects: o.select_set(False)
    ob.select_set(True)
    for m in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)

def xform(ob):
    bpy.context.view_layer.objects.active = ob
    for o in bpy.context.selected_objects: o.select_set(False)
    ob.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

def paint(ob, fn):
    """fn(co: Vector world, nrm: Vector, ob) -> (r,g,b)"""
    me = ob.data
    if "Col" not in me.color_attributes:
        me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    ca = me.color_attributes["Col"]
    mw = ob.matrix_world
    nm = mw.to_3x3()
    for poly in me.polygons:
        for li in poly.loop_indices:
            v = me.vertices[me.loops[li].vertex_index]
            co = mw @ v.co
            n = (nm @ v.normal).normalized()
            c = fn(co, n, ob)
            ca.data[li].color = (c[0], c[1], c[2], 1.0)
    me.color_attributes.active_color = ca

def lin(c):  # sRGB-ish 0..1 -> linear for vertex colours
    return tuple(x ** 2.2 for x in c)

def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))

def nz(co, s=1.0, o=0.0):
    return noise.noise(Vector((co.x * s + o, co.y * s + o * 1.7, co.z * s - o)))

def fbm(co, s=1.0, o=0.0):
    return noise.fractal(Vector((co.x * s + o, co.y * s, co.z * s)), 0.6, 2.0, 4)

def displace(ob, amt, scale, o=0.0, along_normal=True, mask=None):
    me = ob.data
    for v in me.vertices:
        w = 1.0 if mask is None else mask(v.co)
        d = fbm(v.co, scale, o) * amt * w
        if along_normal: v.co += v.normal * d
        else: v.co.z += d

def cyl(r1, r2, h, seg=8, loc=(0, 0, 0), name="cyl", mat="solid", cap=True):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=cap, cap_tris=False, segments=seg, radius1=r1, radius2=r2, depth=h)
    if cap: bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.translate(bm, verts=bm.verts, vec=Vector((0, 0, h / 2)))
    ob = obj_from_bm(bm, name, mat); ob.location = Vector(loc)   # origin at the base: later scaling keeps it in place
    return ob

def box(sx, sy, sz, loc=(0, 0, 0), name="box", mat="solid", bevel=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector((sx, sy, sz)), verts=bm.verts)
    ob = obj_from_bm(bm, name, mat); ob.location = Vector(loc)
    if bevel > 0:
        m = ob.modifiers.new("b", "BEVEL"); m.width = bevel; m.segments = 1; m.limit_method = "NONE"
        apply_mods(ob)
    return ob

def ico(r, sub=2, loc=(0, 0, 0), name="ico", mat="solid"):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
    ob = obj_from_bm(bm, name, mat); ob.location = Vector(loc)
    return ob

def uvsphere(r, seg=10, rings=6, loc=(0, 0, 0), name="sph", mat="solid"):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=r)
    ob = obj_from_bm(bm, name, mat); ob.location = Vector(loc)
    return ob

def place(ob, loc=None, rot=None, scale=None):
    if scale is not None: ob.scale = Vector(scale) if hasattr(scale, "__len__") else Vector((scale, scale, scale))
    if rot is not None: ob.rotation_euler = Euler(rot)
    if loc is not None: ob.location = Vector(loc)
    xform(ob)
    return ob

def skin_tree(nodes, edges, radii, name, subdiv=1):
    """nodes: list of Vector, edges: list of (a,b), radii: list of float -> skinned mesh"""
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(n) for n in nodes], edges, [])
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    sk = ob.modifiers.new("skin", "SKIN")
    sk.use_smooth_shade = True
    sk.branch_smoothing = 0.6
    for i, r in enumerate(radii):
        ob.data.skin_vertices[0].data[i].radius = (r, r)
    ob.data.skin_vertices[0].data[0].use_root = True
    if subdiv > 0:
        ss = ob.modifiers.new("ss", "SUBSURF"); ss.levels = subdiv; ss.render_levels = subdiv
    apply_mods(ob)
    ob.data.materials.append(material("solid"))
    return ob

def tri_count(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)

def finish(objs, name, budget=2000):
    if ONLY is not None and name not in ONLY:
        for o in objs: bpy.data.objects.remove(o, do_unlink=True)
        return
    for o in bpy.context.selected_objects: o.select_set(False)
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1: bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    xform(ob)
    t = tri_count(ob)
    if t > budget:
        d = ob.modifiers.new("dec", "DECIMATE"); d.ratio = budget / float(t) * 0.97
        apply_mods(ob)
    for p in ob.data.polygons: p.use_smooth = True
    # flat-ish shading for hard props: auto smooth by angle
    try:
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(50))
    except Exception:
        ob.data.use_auto_smooth = True
        ob.data.auto_smooth_angle = math.radians(50)
    t = tri_count(ob)
    path = os.path.join(OUT, name + ".glb")
    write_glb(ob, path)
    REPORT.append("%-22s %5d tris" % (name, t))
    bpy.data.objects.remove(ob, do_unlink=True)

def write_glb(ob, path):
    """Minimal GLB writer (Blender's glTF add-on needs numpy, which this Blender lacks).
    One mesh, one primitive per material, POSITION/NORMAL/COLOR_0, Y-up."""
    import struct, json
    me = ob.data
    try: me.calc_normals_split()
    except Exception: pass
    me.calc_loop_triangles()
    ca = me.color_attributes.get("Col")
    cdata = ca.data if ca else None
    corner = ca is not None and ca.domain == "CORNER"
    try: cn = me.corner_normals; use_cn = True
    except AttributeError: use_cn = False
    prims = {}
    for tri in me.loop_triangles:
        pm = prims.setdefault(tri.material_index, {"key": {}, "pos": [], "nrm": [], "col": [], "idx": []})
        for k in range(3):
            li = tri.loops[k]; vi = tri.vertices[k]
            co = me.vertices[vi].co
            n = cn[li].vector if use_cn else me.loops[li].normal
            if cdata is not None:
                c = cdata[li].color if corner else cdata[vi].color
                c = (c[0], c[1], c[2])
            else: c = (1.0, 1.0, 1.0)
            P = (co.x, co.z, -co.y); N = (n.x, n.z, -n.y)
            key = (round(P[0], 4), round(P[1], 4), round(P[2], 4), round(N[0], 2), round(N[1], 2), round(N[2], 2), round(c[0], 3), round(c[1], 3), round(c[2], 3))
            i = pm["key"].get(key)
            if i is None:
                i = len(pm["pos"]); pm["key"][key] = i
                pm["pos"].append(P); pm["nrm"].append(N); pm["col"].append(c)
            pm["idx"].append(i)
    blob = bytearray(); views = []; accs = []; gl_prims = []; mats = []
    def add_view(data, target):
        while len(blob) % 4: blob.append(0)
        off = len(blob); blob.extend(data)
        views.append({"buffer": 0, "byteOffset": off, "byteLength": len(data), "target": target})
        return len(views) - 1
    for mi, pm in sorted(prims.items()):
        n = len(pm["pos"])
        pos = b"".join(struct.pack("<3f", *p) for p in pm["pos"])
        mn = [min(p[a] for p in pm["pos"]) for a in range(3)]; mx = [max(p[a] for p in pm["pos"]) for a in range(3)]
        accs.append({"bufferView": add_view(pos, 34962), "componentType": 5126, "count": n, "type": "VEC3", "min": mn, "max": mx}); ap = len(accs) - 1
        nrm = b"".join(struct.pack("<3f", *p) for p in pm["nrm"])
        accs.append({"bufferView": add_view(nrm, 34962), "componentType": 5126, "count": n, "type": "VEC3"}); an = len(accs) - 1
        col = b"".join(struct.pack("<4f", c[0], c[1], c[2], 1.0) for c in pm["col"])
        accs.append({"bufferView": add_view(col, 34962), "componentType": 5126, "count": n, "type": "VEC4"}); ac = len(accs) - 1
        big = n > 65535
        idx = b"".join(struct.pack("<I" if big else "<H", i) for i in pm["idx"])
        accs.append({"bufferView": add_view(idx, 34963), "componentType": 5125 if big else 5123, "count": len(pm["idx"]), "type": "SCALAR"}); ai = len(accs) - 1
        mname = me.materials[mi].name if mi < len(me.materials) and me.materials[mi] else "solid"
        mats.append({"name": mname, "pbrMetallicRoughness": {"baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0.0, "roughnessFactor": 0.9}, "doubleSided": mname == "foliage"})
        gl_prims.append({"attributes": {"POSITION": ap, "NORMAL": an, "COLOR_0": ac}, "indices": ai, "material": len(mats) - 1})
    while len(blob) % 4: blob.append(0)
    gltf = {"asset": {"version": "2.0", "generator": "ashwick gen_props"}, "scene": 0, "scenes": [{"nodes": [0]}],
            "nodes": [{"name": ob.name, "mesh": 0}], "meshes": [{"name": ob.name, "primitives": gl_prims}],
            "materials": mats, "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    js = json.dumps(gltf, separators=(",", ":")).encode()
    while len(js) % 4: js += b" "
    out = struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(blob))
    out += struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob)
    open(path, "wb").write(out)

def want(name):
    return ONLY is None or name in ONLY

# ------------------------------------------------------------------ palettes (sRGB, converted when painting)
BARK = (0.16, 0.12, 0.09)
BARK_D = (0.06, 0.05, 0.04)
BARK_PALE = (0.32, 0.30, 0.27)
NEEDLE = (0.07, 0.13, 0.09)
NEEDLE_TIP = (0.16, 0.22, 0.13)
STONE = (0.34, 0.33, 0.31)
STONE_D = (0.17, 0.16, 0.15)
MOSS = (0.20, 0.27, 0.11)
BONE = (0.78, 0.74, 0.62)
WOOD = (0.30, 0.20, 0.12)
WOOD_D = (0.14, 0.09, 0.06)
IRON = (0.22, 0.22, 0.24)

def bark_paint(dark=BARK_D, light=BARK, moss=0.0):
    def f(co, n, ob):
        t = 0.5 + 0.5 * fbm(co * Vector((3, 3, 0.6)), 1.0, 3.1)
        c = mix(dark, light, t)
        if moss > 0 and n.z > -0.2:
            m = max(0.0, (0.6 - co.z * 0.25)) * (0.5 + 0.5 * nz(co, 2.0, 5.0))
            c = mix(c, MOSS, m * moss)
        return lin(c)
    return f

# ------------------------------------------------------------------ nature
def gen_pine(name, seed, h=11.0, tiers=9, spread=2.6):
    rnd = random.Random(seed)
    objs = []
    tr = cyl(0.32, 0.06, h, 8, name="trunk")
    displace(tr, 0.05, 2.0, seed)
    paint(tr, bark_paint(moss=0.4)); objs.append(tr)
    for i in range(5):   # root flare diving into the ground
        a = i / 5 * math.tau + rnd.random() * 0.5
        r = cyl(0.2, 0.03, 0.8, 5, name="root")
        place(r, loc=(math.cos(a) * 0.12, math.sin(a) * 0.12, 0.22), rot=(0, 2.05, a))
        paint(r, bark_paint()); objs.append(r)
    for k in range(4):   # dead lower branch stubs
        a = rnd.random() * math.tau
        b = cyl(0.05, 0.01, 0.8, 4, name="stub")
        place(b, loc=(0, 0, h * rnd.uniform(0.12, 0.25)), rot=(0, 1.9, a))
        paint(b, bark_paint()); objs.append(b)
    n_t = int(tiers * 1.5)
    for t in range(n_t):
        f = t / (n_t - 1)
        z = h * (0.24 + 0.74 * f) + rnd.uniform(-0.15, 0.15)
        R = spread * (1.0 - f * 0.88) * rnd.uniform(0.85, 1.1) + 0.25
        pts = 11 + rnd.randint(0, 2)
        bm = bmesh.new()
        top = bm.verts.new((0, 0, z + 0.6 * (1.0 - f * 0.4)))
        rings = []
        rot0 = rnd.random() * math.tau
        for ri, (fr, dz) in enumerate([(0.35, 0.15), (0.7, -0.25), (1.0, -0.75)]):
            ring = []
            for i in range(pts * 2):
                a = rot0 + i / (pts * 2) * math.tau + (rnd.uniform(-0.05, 0.05) if ri else 0)
                star = 1.0 if i % 2 == 0 else (rnd.uniform(0.55, 0.75) if ri == 2 else 0.9)
                rr = R * fr * star * rnd.uniform(0.9, 1.1)
                droop = dz * (0.6 + 0.6 * R / spread) * rnd.uniform(0.8, 1.25)
                ring.append(bm.verts.new((math.cos(a) * rr, math.sin(a) * rr, z + droop)))
            rings.append(ring)
        n = pts * 2
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((top, rings[0][i], rings[0][j]))
            for ri in range(2):
                bm.faces.new((rings[ri][i], rings[ri + 1][i], rings[ri + 1][j], rings[ri][j]))
        ob = obj_from_bm(bm, "tier", "foliage")
        tone = rnd.uniform(-0.08, 0.08)
        def fol(co, nn, o, R=R, tone=tone):
            d = math.hypot(co.x, co.y) / max(R, 0.1)
            c = mix(NEEDLE, NEEDLE_TIP, d * 0.85 + 0.25 * nz(co, 3.0, seed) + tone)
            if nn.z < 0: c = mix(c, (0.02, 0.03, 0.02), 0.6)
            return lin(c)
        paint(ob, fol); objs.append(ob)
    finish(objs, name, 1900)

def gen_dead_tree(name, seed, h=7.5):
    rnd = random.Random(seed)
    nodes = [Vector((0, 0, -0.4))]; edges = []; radii = [0.55]
    def grow(parent, pos, d, length, rad, depth):
        segs = 4 if depth == 0 else 3
        cur = parent
        for s in range(segs):
            d = (d + Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-0.3, 0.6))) * (0.25 + depth * 0.15)).normalized()
            pos = pos + d * (length / segs)
            rad *= 0.78
            nodes.append(pos.copy()); radii.append(max(rad, 0.025)); edges.append((cur, len(nodes) - 1))
            cur = len(nodes) - 1
            if depth < 2 and s >= (1 if depth == 0 else 0) and rnd.random() < (0.75 if depth == 0 else 0.5):
                side = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), 0)).normalized()
                cd = (d * 0.4 + side + Vector((0, 0, rnd.uniform(0.1, 0.7)))).normalized()
                grow(cur, pos, cd, length * rnd.uniform(0.45, 0.65), rad * 0.7, depth + 1)
    lean = Vector((rnd.uniform(-0.15, 0.15), rnd.uniform(-0.15, 0.15), 1)).normalized()
    nodes.append(Vector((0, 0, 0.3))); radii.append(0.42); edges.append((0, 1))
    grow(1, Vector((0, 0, 0.3)), lean, h, 0.4, 0)
    # roots
    for i in range(5):
        a = i / 5 * math.tau + rnd.random()
        p = Vector((math.cos(a) * 0.9, math.sin(a) * 0.9, -0.25))
        nodes.append(p); radii.append(0.16); edges.append((1, len(nodes) - 1))
        p2 = Vector((math.cos(a) * 1.7, math.sin(a) * 1.7, -0.45))
        nodes.append(p2); radii.append(0.06); edges.append((len(nodes) - 2, len(nodes) - 1))
    ob = skin_tree(nodes, edges, radii, "dead", 1)
    displace(ob, 0.06, 3.0, seed)
    paint(ob, bark_paint(BARK_D, BARK_PALE, 0.3))
    finish([ob], name, 1500)

def gen_rock(name, seed, sx=1.0, sy=0.8, sz=0.6, sub=3):
    ob = ico(1.0, sub, name="rock")
    ob.scale = (sx, sy, sz); xform(ob)
    displace(ob, 0.35, 0.9, seed)
    displace(ob, 0.08, 4.0, seed + 3)
    for v in ob.data.vertices:
        if v.co.z < -sz * 0.35: v.co.z = -sz * 0.35 + (v.co.z + sz * 0.35) * 0.15
    ob.location.z = sz * 0.3; xform(ob)
    def f(co, n, o):
        t = 0.5 + 0.5 * fbm(co, 2.2, seed)
        c = mix(STONE_D, STONE, t)
        c = mix(c, (0.08, 0.07, 0.07), max(0.0, -n.z) * 0.6)
        return lin(c)
    paint(ob, f)
    finish([ob], name, 900)

def gen_stump(name, seed):
    rnd = random.Random(seed)
    objs = []
    s = cyl(0.55, 0.45, 0.8, 10, name="stump")
    for v in s.data.vertices:
        if v.co.z > 0.7: v.co.z += rnd.uniform(-0.15, 0.12)
    displace(s, 0.05, 3.0, seed)
    def f(co, n, o):
        if n.z > 0.7:
            r = math.hypot(co.x, co.y)
            return lin(mix((0.36, 0.27, 0.18), (0.22, 0.15, 0.1), 0.5 + 0.5 * math.sin(r * 40)))
        return bark_paint(moss=0.7)(co, n, o)
    paint(s, f); objs.append(s)
    for i in range(5):
        a = i / 5 * math.tau + rnd.random() * 0.6
        r = cyl(0.26, 0.05, 0.8, 6, name="root")
        place(r, loc=(math.cos(a) * 0.28, math.sin(a) * 0.28, 0.2), rot=(0, 1.95, a))
        paint(r, bark_paint(moss=0.5)); objs.append(r)
    finish(objs, name, 700)

def bone_obj(length=0.6, r=0.04):
    b = cyl(r, r, length, 6, name="bone", cap=True)
    for z in (0.0, length):
        k = uvsphere(r * 1.7, 6, 4, loc=(0, 0, z), name="knob")
        b.select_set(False)
        for o in bpy.context.selected_objects: o.select_set(False)
        k.select_set(True); b.select_set(True); bpy.context.view_layer.objects.active = b
        bpy.ops.object.join()
    b.location.z = -length / 2; xform(b)
    return b

def skull_obj(r=0.13):
    s = uvsphere(r, 10, 7, name="skull")
    s.scale = (1.0, 1.2, 0.95); xform(s)
    j = box(r * 1.2, r * 0.9, r * 0.6, loc=(0, -r * 0.7, -r * 0.6), name="jaw", bevel=0.02)
    for o in bpy.context.selected_objects: o.select_set(False)
    j.select_set(True); s.select_set(True); bpy.context.view_layer.objects.active = s
    bpy.ops.object.join()
    return s

def bone_paint(co, n, o):
    c = mix((0.45, 0.40, 0.32), BONE, 0.5 + 0.5 * nz(co, 8.0, 2.0))
    return lin(c)

def gen_bones(name, seed):
    rnd = random.Random(seed)
    objs = []
    for i in range(7):
        b = bone_obj(rnd.uniform(0.35, 0.7), rnd.uniform(0.025, 0.045))
        place(b, loc=(rnd.uniform(-0.5, 0.5), rnd.uniform(-0.5, 0.5), 0.05 + i * 0.02), rot=(math.pi / 2 + rnd.uniform(-0.2, 0.2), 0, rnd.random() * math.tau))
        objs.append(b)
    for i in range(3):
        r = cyl(0.18, 0.18, 0.02, 10, name="rib")
        place(r, loc=(rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3), 0.1), rot=(rnd.uniform(1.2, 1.6), 0, rnd.random() * 3))
        objs.append(r)
    sk = skull_obj(0.13)
    place(sk, loc=(0.15, -0.1, 0.12), rot=(0.3, 0.2, rnd.random() * 6))
    objs.append(sk)
    for o in objs: paint(o, bone_paint)
    finish(objs, name, 900)

def gen_grass(name, seed, blades=14, h=0.55, col=(0.20, 0.26, 0.12), tip=(0.42, 0.42, 0.22)):
    rnd = random.Random(seed)
    bm = bmesh.new()
    for i in range(blades):
        a = rnd.random() * math.tau
        rr = rnd.uniform(0, 0.25)
        base = Vector((math.cos(a) * rr, math.sin(a) * rr, 0))
        lean = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), 0)).normalized() * rnd.uniform(0.1, 0.35)
        hh = h * rnd.uniform(0.6, 1.2)
        side = Vector((-lean.y, lean.x, 0)).normalized() if lean.length > 0 else Vector((1, 0, 0))
        w = rnd.uniform(0.025, 0.045)
        prev = None
        for s in range(4):
            t = s / 3
            p = base + lean * (t * t) * hh * 1.5 + Vector((0, 0, t * hh))
            ww = w * (1 - t) + 0.002
            if s < 3:
                v1 = bm.verts.new(p - side * ww); v2 = bm.verts.new(p + side * ww)
                if prev: bm.faces.new((prev[0], prev[1], v2, v1))
                prev = (v1, v2)
            else:
                v = bm.verts.new(p); bm.faces.new((prev[0], prev[1], v))
    ob = obj_from_bm(bm, "grass", "foliage")
    def f(co, n, o): return lin(mix(col, tip, co.z / h + 0.2 * nz(co, 9, seed)))
    paint(ob, f)
    finish([ob], name, 400)

def gen_fern(name, seed, fronds=12, L=0.6):
    rnd = random.Random(seed)
    bm = bmesh.new()
    for i in range(fronds):
        a = i / fronds * math.tau + rnd.uniform(-0.2, 0.2)
        d = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-d.y, d.x, 0))
        LL = L * rnd.uniform(0.7, 1.1)
        segs = 6
        prev = None
        for s in range(segs + 1):
            t = s / segs
            p = d * t * LL + Vector((0, 0, math.sin(t * math.pi * 0.8) * LL * 0.7 + 0.05))
            w = 0.3 * math.sin(min(1.0, t * 1.1) * math.pi) * LL + 0.01
            # serrated edge
            w *= 0.75 if s % 2 else 1.1
            v1 = bm.verts.new(p - side * w); v0 = bm.verts.new(p); v2 = bm.verts.new(p + side * w)
            v0.co.z += 0.03
            if prev:
                bm.faces.new((prev[0], prev[1], v0, v1)); bm.faces.new((prev[1], prev[2], v2, v0))
            prev = (v1, v0, v2)
    ob = obj_from_bm(bm, "fern", "foliage")
    def f(co, n, o): return lin(mix((0.14, 0.24, 0.09), (0.36, 0.46, 0.18), math.hypot(co.x, co.y) / L + 0.15 * nz(co, 7, seed)))
    paint(ob, f)
    finish([ob], name, 500)

def gen_mushrooms(name, seed):
    rnd = random.Random(seed)
    objs = []
    for i in range(5):
        x, y = rnd.uniform(-0.25, 0.25), rnd.uniform(-0.25, 0.25)
        hh = rnd.uniform(0.08, 0.22)
        st = cyl(0.02, 0.015, hh, 6, loc=(x, y, 0), name="stem")
        cap = uvsphere(rnd.uniform(0.05, 0.1), 8, 4, loc=(x, y, hh), name="cap")
        cap.scale.z = 0.5; xform(cap)
        paint(st, lambda co, n, o: lin((0.7, 0.68, 0.6)))
        paint(cap, lambda co, n, o: lin(mix((0.25, 0.3, 0.22), (0.45, 0.55, 0.35), 0.5 + nz(co, 20, 1))))
        set_mat(cap, "glow"); objs += [st, cap]
    finish(objs, name, 400)

# ------------------------------------------------------------------ main
def run_textures():
    os.makedirs(TEX, exist_ok=True)
    if want("tex") or ONLY is None:
        subprocess.run(["python3", os.path.abspath(__file__)], check=False)

def main():
    os.makedirs(OUT, exist_ok=True)
    if "notex" not in ARGS: run_textures()
    reset()
    for i, (h, t, s) in enumerate([(11, 9, 2.6), (14, 11, 3.0), (8.5, 7, 2.2)]):
        gen_pine("pine_%d" % i, 10 + i, h, t, s)
    for i in range(3):
        gen_dead_tree("dead_tree_%d" % i, 20 + i, [7.5, 9.0, 6.0][i])
    gen_rock("rock_0", 31, 1.0, 0.8, 0.6, 4)
    gen_rock("rock_1", 32, 1.3, 0.7, 0.9, 4)
    gen_rock("rock_2", 33, 0.8, 0.8, 0.45, 4)
    gen_rock("boulder", 34, 1.6, 1.3, 1.5, 4)
    gen_stump("stump", 41)
    gen_bones("bones", 51)
    gen_grass("grass", 61)
    gen_grass("grass_dry", 62, 10, 0.4, (0.25, 0.22, 0.13), (0.48, 0.42, 0.26))
    gen_fern("fern", 71)
    gen_mushrooms("mushrooms", 81)
    for fn in EXTRA: fn()
    print("\n".join(REPORT))

EXTRA = []

# ------------------------------------------------------------------ architecture & dungeon props
def stone_paint(base=STONE, dark=STONE_D, s=2.0, seed=0.0, grime=0.5):
    def f(co, n, o):
        t = 0.5 + 0.5 * fbm(co, s, seed)
        c = mix(dark, base, t)
        c = mix(c, (0.06, 0.06, 0.06), max(0.0, 0.6 - co.z) * grime * 0.6)
        return lin(c)
    return f

def iron_paint(co, n, o):
    t = 0.5 + 0.5 * fbm(co, 5.0, 2.0)
    c = mix((0.12, 0.11, 0.11), (0.30, 0.22, 0.16), t * 0.7)   # rust blotches
    return lin(c)

def wood_paint(light=WOOD, dark=WOOD_D, grain=8.0, seed=0.0):
    def f(co, n, o):
        g = 0.5 + 0.5 * math.sin((co.x + co.y) * grain + fbm(co, 2.0, seed) * 4.0)
        return lin(mix(dark, light, g * 0.6 + 0.4 * (0.5 + 0.5 * nz(co, 4.0, seed))))
    return f

def coals(r, z, name="coals"):
    c = ico(r, 2, loc=(0, 0, z), name=name)
    c.scale.z = 0.55; xform(c)
    displace(c, 0.06, 6.0, 3.0)
    def f(co, n, o):
        k = abs(nz(co, 7.0, 1.0))
        return lin((1.0, 0.55, 0.15)) if k < 0.12 else lin(mix((0.12, 0.03, 0.01), (0.45, 0.12, 0.03), 0.5 + nz(co, 3.0, 2.0)))
    paint(c, f)
    set_mat(c, "emit")
    return c

def gen_brazier(name="brazier"):
    objs = []
    bowl = cyl(0.28, 0.5, 0.35, 12, loc=(0, 0, 0.75), name="bowl", cap=False)
    paint(bowl, iron_paint); set_mat(bowl, "metal"); objs.append(bowl)
    rim = cyl(0.54, 0.54, 0.05, 12, loc=(0, 0, 1.08), name="rim", cap=False); paint(rim, iron_paint); set_mat(rim, "metal"); objs.append(rim)
    for i in range(3):
        a = i / 3 * math.tau
        leg = cyl(0.04, 0.03, 1.0, 5, name="leg")
        place(leg, loc=(math.cos(a) * 0.32, math.sin(a) * 0.32, 0.0), rot=(0, -0.25, a))
        paint(leg, iron_paint); set_mat(leg, "metal"); objs.append(leg)
    objs.append(coals(0.4, 1.1))
    finish(objs, name, 800)

def gen_candles(name="candles"):
    rnd = random.Random(5)
    objs = []
    for i in range(6):
        x, y = rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3)
        h = rnd.uniform(0.12, 0.45)
        c = cyl(0.035, 0.035, h, 8, loc=(x, y, 0), name="wax")
        for v in c.data.vertices:
            if v.co.z > h - 0.01: v.co.z -= rnd.uniform(0, 0.03)
        paint(c, lambda co, n, o: lin(mix((0.75, 0.70, 0.55), (0.92, 0.88, 0.75), 0.5 + nz(co, 30, 1))))
        set_mat(c, "wax"); objs.append(c)
        fl = uvsphere(0.022, 6, 4, loc=(x, y, h + 0.035), name="flame"); fl.scale.z = 1.9; xform(fl)
        paint(fl, lambda co, n, o: lin((1.0, 0.72, 0.35))); set_mat(fl, "emit"); objs.append(fl)
        # wax drips pooled at base
        d = cyl(0.06, 0.05, 0.015, 8, loc=(x, y, 0), name="pool")
        paint(d, lambda co, n, o: lin((0.8, 0.75, 0.6))); set_mat(d, "wax"); objs.append(d)
    finish(objs, name, 700)

def column(h=5.0, r=0.5, flutes=12, broken=False, seed=0):
    rnd = random.Random(seed)
    objs = []
    shaft = cyl(r, r * 0.88, h - 0.9, flutes * 2, loc=(0, 0, 0.45), name="shaft", cap=True)
    me = shaft.data
    for v in me.vertices:
        a = math.atan2(v.co.y, v.co.x)
        k = 1.0 - 0.06 * (0.5 + 0.5 * math.cos(a * flutes))
        v.co.x *= k; v.co.y *= k
        if broken and v.co.z > h * 0.55:
            v.co.z = h * 0.55 + (v.co.z - h * 0.55) * 0.1 + rnd.uniform(-0.25, 0.25)
    displace(shaft, 0.03, 3.0, seed)
    objs.append(shaft)
    base = box(r * 2.6, r * 2.6, 0.3, loc=(0, 0, 0.15), name="base", bevel=0.04); objs.append(base)
    b2 = cyl(r * 1.15, r * 1.05, 0.18, 16, loc=(0, 0, 0.3), name="torus"); objs.append(b2)
    if not broken:
        cap = cyl(r * 0.95, r * 1.3, 0.3, 16, loc=(0, 0, h - 0.5), name="cap"); objs.append(cap)
        ab = box(r * 2.7, r * 2.7, 0.25, loc=(0, 0, h - 0.08), name="abacus", bevel=0.03); objs.append(ab)
    else:
        for i in range(4):
            ch = ico(rnd.uniform(0.15, 0.3), 1, loc=(rnd.uniform(-1, 1), rnd.uniform(-1, 1), 0.1), name="chunk")
            displace(ch, 0.05, 4.0, i); objs.append(ch)
    return objs

def gen_pillar(name, base, dark, broken=False, seed=1):
    objs = column(5.0, 0.5, 12, broken, seed)
    for o in objs: paint(o, stone_paint(base, dark, 1.6, seed))
    finish(objs, name, 1400)

def gen_plinth(name="plinth"):
    a = box(1.1, 1.1, 0.5, loc=(0, 0, 0.25), name="pl", bevel=0.05)
    b = box(0.9, 0.9, 0.15, loc=(0, 0, 0.55), name="pl2", bevel=0.03)
    for o in (a, b): paint(o, stone_paint((0.42, 0.42, 0.42), (0.2, 0.2, 0.2)))
    finish([a, b], name, 300)

def gen_flesh_pillar(name="pillar_flesh", seed=4):
    rnd = random.Random(seed)
    nodes = [Vector((0, 0, -0.2))]; radii = [0.9]; edges = []
    for i in range(1, 7):
        nodes.append(Vector((rnd.uniform(-0.25, 0.25), rnd.uniform(-0.25, 0.25), i * 0.9)))
        radii.append(0.55 + 0.25 * math.sin(i * 1.7) + (0.4 if i == 6 else 0.0)); edges.append((i - 1, i))
    # sinews
    for k in range(4):
        a = k / 4 * math.tau
        s0 = len(nodes)
        nodes.append(Vector((math.cos(a) * 1.0, math.sin(a) * 1.0, -0.1))); radii.append(0.18); edges.append((0, s0))
    ob = skin_tree(nodes, edges, radii, "fp", 1)
    displace(ob, 0.12, 2.0, seed)
    def f(co, n, o):
        v = abs(nz(co, 3.0, seed))
        c = mix((0.55, 0.16, 0.18), (0.30, 0.06, 0.08), 0.5 + 0.5 * fbm(co, 1.5, seed))
        if v < 0.06: c = (0.75, 0.12, 0.12)
        return lin(c)
    paint(ob, f); set_mat(ob, "flesh")
    finish([ob], name, 1500)

def gen_standing_stone(name="standing_stone", seed=6):
    ob = box(1.0, 0.55, 3.4, loc=(0, 0, 1.5), name="ss", bevel=0.12)
    m = ob.modifiers.new("s", "SUBSURF"); m.levels = 3; m.subdivision_type = "SIMPLE"; apply_mods(ob)
    for v in ob.data.vertices:
        v.co.x *= 1.0 - max(0.0, v.co.z) * 0.12
    displace(ob, 0.12, 1.2, seed); displace(ob, 0.03, 5.0, seed + 1)
    def f(co, n, o):
        c = stone_paint((0.42, 0.41, 0.37), (0.17, 0.17, 0.15), 1.5, seed)(co, n, o)
        # carved spiral glyph band
        if abs(co.z - 1.9) < 0.6 and abs(n.y) > 0.6:
            r = math.hypot(co.x, co.z - 1.9)
            if abs(math.sin(r * 18.0 + math.atan2(co.z - 1.9, co.x) * 1.0)) < 0.18: c = lin((0.12, 0.12, 0.11))
        return c
    paint(ob, f)
    finish([ob], name, 1200)

EXTRA += [gen_brazier, gen_candles, lambda: gen_pillar("pillar", (0.42, 0.40, 0.42), (0.18, 0.16, 0.18)),
          lambda: gen_pillar("pillar_broken", (0.42, 0.40, 0.42), (0.18, 0.16, 0.18), True, 3),
          lambda: gen_pillar("pillar_concrete", (0.45, 0.47, 0.5), (0.22, 0.23, 0.25), False, 5),
          gen_plinth, gen_flesh_pillar, gen_standing_stone]

# ------------------------------------------------------------------ decor batch 2
def gen_tomb(name="tomb", seed=7):
    objs = []
    base = box(1.1, 2.3, 0.75, loc=(0, 0, 0.375), name="tb", bevel=0.04)
    lid = box(1.25, 2.45, 0.16, loc=(0.03, 0.05, 0.83), name="lid", bevel=0.03)
    lid.rotation_euler = (0, 0, 0.06); xform(lid)
    ped = box(1.3, 2.5, 0.12, loc=(0, 0, 0.06), name="ped", bevel=0.02)
    objs += [base, lid, ped]
    # effigy: a carved recumbent figure on the lid
    body = uvsphere(0.22, 10, 6, loc=(0.03, 0.15, 1.0), name="eff"); body.scale = (1.0, 3.2, 0.45); xform(body)
    head = uvsphere(0.14, 10, 6, loc=(0.03, -0.75, 1.0), name="effh")
    objs += [body, head]
    for o in objs: displace(o, 0.015, 6.0, seed); paint(o, stone_paint((0.46, 0.44, 0.42), (0.2, 0.19, 0.19), 2.5, seed))
    finish(objs, name, 1200)

def gen_urn(name="urn", seed=8):
    bm = bmesh.new()
    prof = [(0.0, 0.0), (0.16, 0.0), (0.2, 0.06), (0.26, 0.25), (0.3, 0.42), (0.24, 0.6), (0.13, 0.7), (0.15, 0.78), (0.18, 0.8), (0.0, 0.8)]
    verts = [bm.verts.new((r, 0, z)) for r, z in prof]
    for i in range(len(verts) - 1): bm.edges.new((verts[i], verts[i + 1]))
    bmesh.ops.spin(bm, geom=bm.verts[:] + bm.edges[:], cent=(0, 0, 0), axis=(0, 0, 1), angle=math.tau, steps=14, use_duplicate=False)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.001)
    ob = obj_from_bm(bm, "urn")
    displace(ob, 0.01, 8.0, seed)
    def f(co, n, o):
        c = mix((0.22, 0.14, 0.09), (0.42, 0.26, 0.15), 0.5 + 0.5 * fbm(co, 5.0, seed))
        if 0.36 < co.z < 0.46: c = mix(c, (0.5, 0.4, 0.2), 0.6)   # painted band
        return lin(c)
    paint(ob, f)
    finish([ob], name, 600)

def gen_gravestone(name, seed, kind=0):
    objs = []
    rnd = random.Random(seed)
    if kind == 0:
        st = box(0.75, 0.18, 1.1, loc=(0, 0, 0.55), name="gs")
        m = st.modifiers.new("b", "BEVEL"); m.width = 0.03; m.segments = 2; apply_mods(st)
        top = cyl(0.375, 0.375, 0.18, 14, loc=(0, 0, 0), name="gt"); place(top, loc=(0, 0.09, 1.1), rot=(math.pi / 2, 0, 0))
        objs += [st, top]
    else:
        v = box(0.18, 0.16, 1.35, loc=(0, 0, 0.67), name="cv", bevel=0.02)
        h = box(0.8, 0.16, 0.18, loc=(0, 0, 1.0), name="ch", bevel=0.02)
        objs += [v, h]
    for o in objs:
        displace(o, 0.02, 4.0, seed)
    ob_tilt = []
    mound = ico(0.6, 2, loc=(0, -0.55, -0.32), name="mound"); mound.scale = (0.9, 1.6, 0.6); xform(mound)
    displace(mound, 0.06, 3.0, seed)
    paint(mound, lambda co, n, o: lin(mix((0.12, 0.1, 0.07), (0.18, 0.2, 0.1), 0.5 + nz(co, 3.0, seed))))
    for o in objs:
        o.rotation_euler = (rnd.uniform(-0.12, 0.12), rnd.uniform(-0.1, 0.1), 0); xform(o)
        paint(o, stone_paint((0.44, 0.43, 0.41), (0.17, 0.17, 0.16), 3.0, seed))
    finish(objs + [mound], name, 900)

def plank_box(sx, sy, sz, loc, name, planks=4, seed=0):
    objs = []
    rnd = random.Random(seed)
    core = box(sx * 0.96, sy * 0.96, sz * 0.96, loc=loc, name=name + "c")
    objs.append(core)
    for i in range(4):   # corner posts
        dx = (1 if i % 2 else -1) * sx / 2; dy = (1 if i // 2 else -1) * sy / 2
        objs.append(box(0.07, 0.07, sz, loc=(loc[0] + dx, loc[1] + dy, loc[2]), name="post"))
    for z in (-sz / 2 + 0.04, sz / 2 - 0.04):
        objs.append(box(sx + 0.02, sy + 0.02, 0.07, loc=(loc[0], loc[1], loc[2] + z), name="band"))
    objs.append(box(sx * 1.35, 0.05, 0.08, loc=(loc[0], loc[1] - sy / 2 - 0.01, loc[2]), name="diag"))
    objs[-1].rotation_euler = (0, math.atan2(sz, sx) * 0.9, 0); xform(objs[-1])
    for o in objs: paint(o, wood_paint((0.36, 0.26, 0.15), (0.16, 0.11, 0.07), 14.0, seed))
    return objs

def gen_crate(name="crate"):
    objs = plank_box(0.9, 0.9, 0.9, (0, 0, 0.45), "cr", 4, 1)
    objs += plank_box(0.6, 0.6, 0.6, (0.15, 0.1, 1.2), "cr2", 4, 2)
    objs[-1].rotation_euler = (0, 0, 0.0)
    finish(objs, name, 600)

def gen_barrel(name="barrel"):
    bm = bmesh.new()
    prof = [(0.0, 0.0), (0.3, 0.0), (0.36, 0.25), (0.38, 0.45), (0.36, 0.65), (0.3, 0.9), (0.0, 0.9)]
    verts = [bm.verts.new((r, 0, z)) for r, z in prof]
    for i in range(len(verts) - 1): bm.edges.new((verts[i], verts[i + 1]))
    bmesh.ops.spin(bm, geom=bm.verts[:] + bm.edges[:], cent=(0, 0, 0), axis=(0, 0, 1), angle=math.tau, steps=16, use_duplicate=False)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.001)
    ob = obj_from_bm(bm, "barrel")
    def f(co, n, o):
        if any(abs(co.z - z) < 0.035 for z in (0.12, 0.3, 0.6, 0.78)): return iron_paint(co, n, o)
        a = math.atan2(co.y, co.x)
        stave = 0.5 + 0.5 * math.sin(a * 16)
        return lin(mix((0.18, 0.11, 0.06), (0.36, 0.24, 0.13), stave * 0.4 + 0.6 * (0.5 + 0.5 * nz(co, 6, 2))))
    paint(ob, f)
    finish([ob], name, 500)

def gen_locker(name="locker"):
    objs = []
    for i in range(3):
        b = box(0.55, 0.5, 1.9, loc=(i * 0.57 - 0.57, 0, 0.95), name="lk", bevel=0.01)
        def f(co, n, o, i=i):
            c = mix((0.18, 0.24, 0.24), (0.32, 0.38, 0.36), 0.5 + 0.5 * fbm(co, 4.0, i))
            if n.y < -0.7 and 1.45 < co.z < 1.65 and int(co.z * 40) % 2 == 0: c = (0.05, 0.05, 0.05)  # vents
            c = mix(c, (0.35, 0.2, 0.1), max(0.0, 0.5 - co.z) * 0.8)   # rust at the feet
            return lin(c)
        paint(b, f); set_mat(b, "metal"); objs.append(b)
    door = box(0.55, 0.04, 1.8, loc=(0.85, -0.5, 0.95), name="door")   # one hanging open
    door.rotation_euler = (0, 0, -0.9); xform(door)
    paint(door, lambda co, n, o: lin((0.26, 0.32, 0.3))); set_mat(door, "metal"); objs.append(door)
    finish(objs, name, 600)

def gen_pipe_run(name="pipe_run"):
    objs = []
    for k, (z, r) in enumerate([(2.6, 0.16), (3.1, 0.1), (3.4, 0.07)]):
        p = cyl(r, r, 3.0, 10, name="pipe"); place(p, loc=(-1.5, 0.2 + k * 0.08, z), rot=(0, math.pi / 2, 0))
        paint(p, iron_paint); set_mat(p, "metal"); objs.append(p)
        for x in (-1.1, 0.0, 1.1):
            c = cyl(r * 1.35, r * 1.35, 0.12, 10, name="clamp"); place(c, loc=(x - 0.06, 0.2 + k * 0.08, z), rot=(0, math.pi / 2, 0))
            paint(c, iron_paint); set_mat(c, "metal"); objs.append(c)
    valve = cyl(0.18, 0.18, 0.03, 12, name="valve"); place(valve, loc=(0.4, -0.02, 2.6), rot=(math.pi / 2, 0, 0))
    paint(valve, lambda co, n, o: lin((0.5, 0.08, 0.06))); set_mat(valve, "metal"); objs.append(valve)
    # junction box with a dim indicator
    jb = box(0.4, 0.2, 0.5, loc=(-0.8, 0.05, 1.5), name="jb", bevel=0.01); paint(jb, iron_paint); set_mat(jb, "metal"); objs.append(jb)
    led = box(0.06, 0.02, 0.06, loc=(-0.8, -0.06, 1.62), name="led"); paint(led, lambda co, n, o: lin((0.3, 1.0, 0.6))); set_mat(led, "emit"); objs.append(led)
    finish(objs, name, 900)

def gen_lamp_post(name="lamp_post"):
    objs = []
    post = cyl(0.07, 0.05, 3.2, 8, name="post"); paint(post, iron_paint); set_mat(post, "metal"); objs.append(post)
    base = cyl(0.18, 0.12, 0.35, 8, name="base"); paint(base, iron_paint); set_mat(base, "metal"); objs.append(base)
    arm = cyl(0.03, 0.03, 0.6, 6, name="arm"); place(arm, loc=(0, 0, 3.0), rot=(0, math.pi / 2, 0)); paint(arm, iron_paint); set_mat(arm, "metal"); objs.append(arm)
    cage = cyl(0.14, 0.1, 0.32, 6, loc=(0.6, 0, 2.6), name="cage", cap=True); paint(cage, iron_paint); set_mat(cage, "metal")
    m = cage.modifiers.new("w", "WIREFRAME"); m.thickness = 0.02; apply_mods(cage); objs.append(cage)
    roof = cyl(0.2, 0.02, 0.15, 6, loc=(0.6, 0, 2.92), name="roof"); paint(roof, iron_paint); set_mat(roof, "metal"); objs.append(roof)
    glass = cyl(0.11, 0.08, 0.28, 6, loc=(0.6, 0, 2.62), name="glass"); paint(glass, lambda co, n, o: lin((1.0, 0.75, 0.4))); set_mat(glass, "emit"); objs.append(glass)
    hook = cyl(0.012, 0.012, 0.15, 4, loc=(0.6, 0, 2.92), name="hook"); paint(hook, iron_paint); set_mat(hook, "metal"); objs.append(hook)
    finish(objs, name, 900)

def gen_torch(name="torch"):
    """wall sconce: bracket at the origin (wall face at y=+0), flame ~2.4 m up"""
    objs = []
    plate = box(0.2, 0.04, 0.35, loc=(0, 0.02, 2.2), name="plate", bevel=0.01); paint(plate, iron_paint); set_mat(plate, "metal"); objs.append(plate)
    arm = cyl(0.025, 0.025, 0.35, 6, name="arm"); place(arm, loc=(0, 0.0, 2.15), rot=(-1.1, 0, 0)); paint(arm, iron_paint); set_mat(arm, "metal"); objs.append(arm)
    cup = cyl(0.04, 0.09, 0.12, 8, loc=(0, -0.3, 2.3), name="cup"); paint(cup, iron_paint); set_mat(cup, "metal"); objs.append(cup)
    stick = cyl(0.035, 0.03, 0.35, 6, loc=(0, -0.3, 2.3), name="stick"); paint(stick, wood_paint()); objs.append(stick)
    fl = uvsphere(0.08, 8, 6, loc=(0, -0.3, 2.72), name="flame"); fl.scale = (1.0, 1.0, 2.0); xform(fl)
    paint(fl, lambda co, n, o: lin(mix((1.0, 0.45, 0.1), (1.0, 0.85, 0.5), (co.z - 2.6) * 3.0))); set_mat(fl, "emit"); objs.append(fl)
    finish(objs, name, 500)

def gen_wall_lamp(name="wall_lamp"):
    objs = []
    h = box(0.9, 0.18, 0.14, loc=(0, -0.09, 3.2), name="housing", bevel=0.01); paint(h, lambda co, n, o: lin((0.25, 0.27, 0.28))); set_mat(h, "metal"); objs.append(h)
    t = box(0.8, 0.08, 0.06, loc=(0, -0.16, 3.14), name="tube"); paint(t, lambda co, n, o: lin((0.75, 0.92, 1.0))); set_mat(t, "emit"); objs.append(t)
    cage = box(0.84, 0.14, 0.1, loc=(0, -0.14, 3.12), name="cage"); m = cage.modifiers.new("w", "WIREFRAME"); m.thickness = 0.01; apply_mods(cage)
    paint(cage, iron_paint); set_mat(cage, "metal"); objs.append(cage)
    cond = cyl(0.02, 0.02, 3.2, 5, loc=(0.5, -0.03, 0), name="conduit"); paint(cond, iron_paint); set_mat(cond, "metal"); objs.append(cond)
    finish(objs, name, 500)

def gen_dead_log(name="dead_log", seed=9):
    lg = cyl(0.32, 0.26, 3.2, 10, name="log"); place(lg, loc=(-1.6, 0, 0.25), rot=(0, math.pi / 2, 0))
    displace(lg, 0.06, 2.0, seed)
    paint(lg, bark_paint(moss=0.9))
    br = cyl(0.1, 0.03, 1.0, 6, name="br"); place(br, loc=(0.4, 0.1, 0.4), rot=(0.9, 0.4, 0.3)); paint(br, bark_paint(moss=0.5))
    finish([lg, br], name, 600)

def gen_flesh_sac(name="flesh_sac", seed=12):
    rnd = random.Random(seed)
    objs = []
    for i in range(4):
        s = ico(rnd.uniform(0.25, 0.5), 2, loc=(rnd.uniform(-0.4, 0.4), rnd.uniform(-0.4, 0.4), 0.25), name="sac")
        s.scale.z = rnd.uniform(1.0, 1.6); xform(s)
        displace(s, 0.05, 4.0, i)
        paint(s, lambda co, n, o: lin(mix((0.75, 0.55, 0.35), (0.95, 0.85, 0.5), 0.5 + nz(co, 6, 1))))
        set_mat(s, "glow"); objs.append(s)
    base = ico(0.7, 2, loc=(0, 0, -0.15), name="base"); base.scale.z = 0.4; xform(base); displace(base, 0.08, 3.0, 2)
    paint(base, lambda co, n, o: lin(mix((0.45, 0.12, 0.14), (0.25, 0.05, 0.07), 0.5 + nz(co, 4, 3)))); set_mat(base, "flesh"); objs.append(base)
    finish(objs, name, 1100)

def gen_flesh_eye(name="flesh_eye", seed=13):
    lid = ico(0.55, 3, name="lid"); lid.scale = (1.0, 0.8, 0.9); xform(lid); displace(lid, 0.06, 3.0, seed)
    paint(lid, lambda co, n, o: lin(mix((0.5, 0.15, 0.17), (0.3, 0.07, 0.09), 0.5 + nz(co, 4, 1)))); set_mat(lid, "flesh")
    eye = uvsphere(0.38, 14, 10, loc=(0, -0.3, 0.05), name="eye")
    def f(co, n, o):
        d = math.hypot(co.x, co.z - 0.05)
        if n.y < -0.8 and d < 0.08: return (0.0, 0.0, 0.0)
        if n.y < -0.7 and d < 0.17: return lin((0.95, 0.75, 0.2))
        return lin((0.9, 0.86, 0.8))
    paint(eye, f); set_mat(eye, "glass")
    lid.location.z = 0.55; xform(lid); eye.location.z = 0.55; xform(eye)
    finish([lid, eye], name, 1200)

def gen_tendril(name="tendril", seed=14):
    rnd = random.Random(seed)
    nodes = [Vector((0, 0, -0.1))]; radii = [0.35]; edges = []
    for k in range(3):
        a = k / 3 * math.tau + rnd.random()
        prev = 0
        p = Vector((0, 0, 0))
        for i in range(6):
            p = p + Vector((math.cos(a + i * 0.5) * 0.35, math.sin(a + i * 0.5) * 0.35, 0.45))
            nodes.append(p.copy()); radii.append(0.2 * (1 - i / 6) + 0.02); edges.append((prev, len(nodes) - 1)); prev = len(nodes) - 1
    ob = skin_tree(nodes, edges, radii, "tendril", 1)
    displace(ob, 0.03, 4.0, seed)
    paint(ob, lambda co, n, o: lin(mix((0.55, 0.18, 0.2), (0.85, 0.45, 0.4), co.z / 2.8))); set_mat(ob, "flesh")
    finish([ob], name, 900)

def gen_flesh_nodule(name="flesh_nodule", seed=15):
    rnd = random.Random(seed)
    objs = []
    for i in range(3):
        s = ico(rnd.uniform(0.08, 0.18), 1, loc=(rnd.uniform(-0.2, 0.2), rnd.uniform(-0.2, 0.2), 0.02), name="nod")
        s.scale.z = 0.6; xform(s)
        paint(s, lambda co, n, o: lin(mix((0.55, 0.15, 0.18), (0.8, 0.3, 0.3), 0.5 + nz(co, 9, 2)))); set_mat(s, "flesh"); objs.append(s)
    finish(objs, name, 300)

def gen_debris(name="debris", seed=16):
    rnd = random.Random(seed)
    objs = []
    for i in range(6):
        b = box(rnd.uniform(0.08, 0.3), rnd.uniform(0.08, 0.25), rnd.uniform(0.04, 0.12), loc=(rnd.uniform(-0.4, 0.4), rnd.uniform(-0.4, 0.4), 0.04), name="d")
        b.rotation_euler = (rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3), rnd.random() * 3); xform(b)
        paint(b, stone_paint((0.42, 0.43, 0.45), (0.2, 0.2, 0.22), 6.0, i)); objs.append(b)
    for i in range(2):
        pp = box(0.22, 0.3, 0.004, loc=(rnd.uniform(-0.5, 0.5), rnd.uniform(-0.5, 0.5), 0.01), name="paper")
        pp.rotation_euler = (0, 0, rnd.random() * 3); xform(pp)
        paint(pp, lambda co, n, o: lin((0.7, 0.68, 0.6))); objs.append(pp)
    finish(objs, name, 300)

def gen_fence(name="fence", seed=17):
    rnd = random.Random(seed)
    objs = []
    for x in (-1.4, 0.0, 1.4):
        p = box(0.12, 0.12, 1.3, loc=(x, 0, 0.6), name="fp"); p.rotation_euler = (rnd.uniform(-0.08, 0.08), rnd.uniform(-0.08, 0.08), 0); xform(p); objs.append(p)
    for z in (0.45, 0.95):
        r = box(3.0, 0.06, 0.12, loc=(0, -0.08, z + rnd.uniform(-0.05, 0.05)), name="rail"); r.rotation_euler = (0, rnd.uniform(-0.05, 0.05), 0); xform(r); objs.append(r)
    for o in objs: paint(o, wood_paint((0.33, 0.26, 0.18), (0.13, 0.1, 0.07), 10.0, seed))
    finish(objs, name, 300)

# interactables ---------------------------------------------------------------
def gen_chest(name="chest_base"):
    objs = plank_box(1.0, 0.62, 0.5, (0, 0, 0.25), "cb", 4, 3)
    for x in (-0.35, 0.35):
        s = box(0.06, 0.66, 0.54, loc=(x, 0, 0.26), name="strap"); paint(s, iron_paint); set_mat(s, "metal"); objs.append(s)
    finish(objs, name, 500)

def gen_chest_lid(name="chest_lid"):
    """hinge at origin, lid extends toward -y"""
    lid = cyl(0.31, 0.31, 1.0, 10, name="lid"); place(lid, loc=(-0.5, -0.31, 0.0), rot=(0, math.pi / 2, 0))
    for v in lid.data.vertices:
        if v.co.z < 0: v.co.z = 0.0
    paint(lid, wood_paint((0.38, 0.27, 0.15), (0.17, 0.11, 0.07), 14.0, 4))
    objs = [lid]
    for x in (-0.35, 0.35):
        s = cyl(0.33, 0.33, 0.06, 10, name="strap"); place(s, loc=(x - 0.03, -0.31, 0.0), rot=(0, math.pi / 2, 0))
        for v in s.data.vertices:
            if v.co.z < 0: v.co.z = 0.0
        paint(s, iron_paint); set_mat(s, "metal"); objs.append(s)
    lock = box(0.14, 0.06, 0.16, loc=(0, -0.64, 0.0), name="lock", bevel=0.01); paint(lock, lambda co, n, o: lin((0.8, 0.6, 0.2))); set_mat(lock, "metal"); objs.append(lock)
    finish(objs, name, 500)

def gen_shrine(name="shrine"):
    objs = []
    s1 = box(1.5, 1.5, 0.3, loc=(0, 0, 0.15), name="s1", bevel=0.03)
    s2 = box(1.1, 1.1, 0.6, loc=(0, 0, 0.6), name="s2", bevel=0.03)
    s3 = box(1.3, 1.3, 0.12, loc=(0, 0, 0.96), name="s3", bevel=0.02)
    objs += [s1, s2, s3]
    for i in range(4):
        a = i / 4 * math.tau + math.pi / 4
        c = cyl(0.07, 0.05, 0.9, 6, loc=(math.cos(a) * 0.55, math.sin(a) * 0.55, 1.0), name="spike"); objs.append(c)
    for o in objs: paint(o, stone_paint((0.38, 0.37, 0.36), (0.15, 0.14, 0.14), 3.0, 4))
    cand = []
    for i in range(5):
        a = i / 5 * math.tau
        w = cyl(0.03, 0.03, 0.18, 6, loc=(math.cos(a) * 0.4, math.sin(a) * 0.4, 1.02), name="w"); paint(w, lambda co, n, o: lin((0.85, 0.8, 0.65))); set_mat(w, "wax")
        fl = uvsphere(0.02, 5, 3, loc=(math.cos(a) * 0.4, math.sin(a) * 0.4, 1.24), name="fl"); fl.scale.z = 1.8; xform(fl); paint(fl, lambda co, n, o: lin((1.0, 0.7, 0.3))); set_mat(fl, "emit")
        cand += [w, fl]
    finish(objs + cand, name, 900)

def gen_waystone(name="waystone"):
    """extraction stone: a milestone with a carved road-mark and a lantern hook"""
    objs = []
    st = box(0.8, 0.5, 2.6, loc=(0, 0, 1.3), name="ws", bevel=0.09)
    m = st.modifiers.new("s", "SUBSURF"); m.levels = 2; m.subdivision_type = "SIMPLE"; apply_mods(st)
    for v in st.data.vertices:
        if v.co.z > 0.9: v.co.x *= 0.85; v.co.y *= 0.85
    displace(st, 0.06, 1.5, 5)
    def f(co, n, o):
        c = stone_paint((0.44, 0.43, 0.4), (0.17, 0.16, 0.15), 2.0, 5)(co, n, o)
        if n.y < -0.6 and abs(co.x) < 0.22 and 1.5 < co.z < 2.0 and (abs(co.x) < 0.04 or abs(co.z - 1.75) < 0.04): return lin((0.9, 0.7, 0.4))
        return c
    paint(st, f); objs.append(st)
    hk = cyl(0.02, 0.02, 0.4, 4, name="hk"); place(hk, loc=(0.38, 0, 2.05), rot=(0, math.pi / 2, 0)); paint(hk, iron_paint); set_mat(hk, "metal"); objs.append(hk)
    ln = cyl(0.1, 0.08, 0.25, 6, loc=(0.6, 0, 1.75), name="ln"); paint(ln, lambda co, n, o: lin((1.0, 0.75, 0.4))); set_mat(ln, "emit"); objs.append(ln)
    ring = cyl(2.4, 2.4, 0.06, 24, loc=(0, 0, -0.03), name="ring"); paint(ring, stone_paint((0.3, 0.29, 0.27), (0.14, 0.13, 0.12), 2.0, 6)); objs.append(ring)
    for i in range(12):
        a = i / 12 * math.tau
        r = box(0.25, 0.12, 0.08, loc=(math.cos(a) * 2.2, math.sin(a) * 2.2, 0.02), name="rs"); r.rotation_euler = (0, 0, a); xform(r)
        paint(r, lambda co, n, o: lin((0.9, 0.7, 0.4))); set_mat(r, "glow"); objs.append(r)
    finish(objs, name, 1400)

def gen_cage(name="cage"):
    objs = []
    for i in range(12):
        a = i / 12 * math.tau
        b = cyl(0.03, 0.03, 2.3, 5, loc=(math.cos(a) * 1.1, math.sin(a) * 1.1, 0), name="bar"); objs.append(b)
    for z in (0.05, 2.25):
        r = cyl(1.16, 1.16, 0.1, 24, loc=(0, 0, z - 0.05), name="hoop"); objs.append(r)
    top = cyl(1.16, 0.1, 0.5, 12, loc=(0, 0, 2.3), name="dome"); objs.append(top)
    ch = cyl(0.025, 0.025, 3.0, 4, loc=(0, 0, 2.8), name="chain"); objs.append(ch)
    for o in objs: paint(o, iron_paint); set_mat(o, "metal")
    floor = cyl(1.2, 1.2, 0.08, 16, name="fl"); paint(floor, wood_paint()); objs.append(floor)
    finish(objs, name, 1100)

def gen_milepost(name="milepost"):
    objs = []
    post = box(0.3, 0.3, 3.0, loc=(0, 0, 1.4), name="post", bevel=0.03); paint(post, wood_paint((0.3, 0.24, 0.17), (0.12, 0.09, 0.06), 10.0, 1)); objs.append(post)
    for i in range(3):
        a = i * 0.7 - 0.6
        sg = box(1.3, 0.06, 0.28, loc=(0.6, 0, 0), name="sign")
        for v in sg.data.vertices:
            if v.co.x > 1.15: v.co.z *= 0.2   # arrow point
        place(sg, loc=(0, 0, 1.55 + i * 0.42), rot=(0, 0, a))
        paint(sg, wood_paint((0.42, 0.33, 0.2), (0.2, 0.14, 0.09), 9.0, i + 2)); objs.append(sg)
    stones = []
    for i in range(7):
        a = i / 7 * math.tau
        s = ico(0.22, 1, loc=(math.cos(a) * 0.5, math.sin(a) * 0.5, 0.05), name="cairn"); displace(s, 0.04, 4.0, i)
        paint(s, stone_paint()); stones.append(s)
    ln = cyl(0.1, 0.08, 0.25, 6, loc=(0, 0, 2.95), name="ln"); paint(ln, lambda co, n, o: lin((1.0, 0.75, 0.4))); set_mat(ln, "emit")
    rf = cyl(0.16, 0.02, 0.14, 6, loc=(0, 0, 3.2), name="rf"); paint(rf, iron_paint); set_mat(rf, "metal")
    finish(objs + stones + [ln, rf], name, 900)

def gen_board(name="board"):
    objs = []
    for x in (-0.9, 0.9):
        p = box(0.12, 0.12, 2.4, loc=(x, 0, 1.15), name="p"); objs.append(p)
    bd = box(1.9, 0.08, 1.25, loc=(0, 0, 1.55), name="bd"); objs.append(bd)
    rf = box(2.2, 0.5, 0.06, loc=(0, -0.12, 2.35), name="rf"); rf.rotation_euler = (0.35, 0, 0); xform(rf); objs.append(rf)
    for o in objs: paint(o, wood_paint((0.32, 0.23, 0.14), (0.13, 0.09, 0.06), 11.0, 5))
    rnd = random.Random(3)
    notes = []
    for i in range(7):
        n_ = box(rnd.uniform(0.25, 0.38), 0.01, rnd.uniform(0.3, 0.42), loc=(rnd.uniform(-0.7, 0.7), -0.05, rnd.uniform(1.15, 1.95)), name="note")
        n_.rotation_euler = (0, rnd.uniform(-0.15, 0.15), 0); xform(n_)
        paint(n_, lambda co, n, o: lin(mix((0.62, 0.56, 0.42), (0.85, 0.8, 0.66), 0.5 + nz(co, 20, 1)))); notes.append(n_)
    finish(objs + notes, name, 700)

def gen_altar(name="altar"):
    objs = []
    for i, (r, z) in enumerate([(1.6, 0.0), (1.3, 0.2), (1.0, 0.4)]):
        objs.append(cyl(r, r, 0.2, 20, loc=(0, 0, z), name="step"))
    for i in range(6):
        a = i / 6 * math.tau
        objs.append(cyl(0.12, 0.1, 1.4, 6, loc=(math.cos(a) * 1.45, math.sin(a) * 1.45, 0.2), name="ob"))
    for o in objs: paint(o, stone_paint((0.4, 0.39, 0.37), (0.15, 0.14, 0.13), 2.5, 7))
    finish(objs, name, 900)

def gen_breaker(name="breaker"):
    objs = []
    b = box(0.9, 0.35, 1.4, loc=(0, 0, 0.9), name="bx", bevel=0.02); paint(b, lambda co, n, o: lin(mix((0.2, 0.24, 0.26), (0.34, 0.24, 0.16), max(0.0, 0.6 - co.z)))); set_mat(b, "metal"); objs.append(b)
    for x in (-0.25, 0.25):
        objs.append(box(0.08, 0.08, 0.2, loc=(x, -0.2, 1.3), name="b"))
    cond = cyl(0.04, 0.04, 2.5, 6, loc=(0.3, 0.1, 1.5), name="c"); paint(cond, iron_paint); set_mat(cond, "metal"); objs.append(cond)
    for o in objs[1:3]: paint(o, iron_paint); set_mat(o, "metal")
    finish(objs, name, 500)

EXTRA += [gen_tomb, gen_urn, lambda: gen_gravestone("gravestone_0", 21, 0), lambda: gen_gravestone("gravestone_1", 22, 1),
          gen_crate, gen_barrel, gen_locker, gen_pipe_run, gen_lamp_post, gen_torch, gen_wall_lamp, gen_dead_log,
          gen_flesh_sac, gen_flesh_eye, gen_tendril, gen_flesh_nodule, gen_debris, gen_fence,
          gen_chest, gen_chest_lid, gen_shrine, gen_waystone, gen_cage, gen_milepost, gen_board, gen_altar, gen_breaker]

# ------------------------------------------------------------------ refuge buildings (front faces -y = Godot +z)
LOG = (0.30, 0.22, 0.14)
LOG_D = (0.13, 0.09, 0.06)
ROOF = (0.16, 0.13, 0.11)
WIN = (1.0, 0.68, 0.32)

def log_wall(x0, y0, x1, y1, h, r=0.16, seed=0, gaps=()):
    """horizontal logs stacked from (x0,y0) to (x1,y1); gaps: list of (t0,t1,z0,z1) along-wall openings"""
    objs = []
    L = math.hypot(x1 - x0, y1 - y0)
    ang = math.atan2(y1 - y0, x1 - x0)
    n = int(h / (r * 1.8))
    rnd = random.Random(seed)
    for i in range(n):
        z = r + i * r * 1.8
        segs = [(0.0, L)]
        for (t0, t1, z0, z1) in gaps:
            if z0 <= z <= z1:
                ns = []
                for a, b in segs:
                    if t1 <= a or t0 >= b: ns.append((a, b)); continue
                    if t0 > a: ns.append((a, t0))
                    if t1 < b: ns.append((t1, b))
                segs = ns
        for a, b in segs:
            if b - a < 0.2: continue
            ext = 0.25 if (a == 0.0 or b == L) else 0.0
            a2 = a - (ext if a == 0.0 else 0.0); b2 = b + (ext if b == L else 0.0)
            lg = cyl(r * rnd.uniform(0.92, 1.05), r, b2 - a2, 7, name="log", cap=True)
            mid = (a2 + b2) / 2
            place(lg, loc=(x0 + math.cos(ang) * mid - math.cos(ang) * (b2 - a2) / 2 * 0, y0 + math.sin(ang) * mid, z), rot=(0, math.pi / 2, ang))
            # cyl() is built along +z from 0..h; after rotating it lies along the wall starting at its origin, so shift back by half
            lg.location -= Vector((math.cos(ang), math.sin(ang), 0)) * (b2 - a2) / 2; xform(lg)
            objs.append(lg)
    for o in objs: paint(o, wood_paint(LOG, LOG_D, 3.0, seed))
    return objs

def gable_roof(w, d, z, rise, over=0.5, seed=0, rows=7):
    """ridge along x; w along x, d along y"""
    objs = []
    hw = d / 2 + over
    slope = math.atan2(rise, d / 2)
    sl = math.hypot(hw, rise * hw / (d / 2))
    for side in (-1, 1):
        for i in range(rows):
            t = (i + 0.5) / rows
            yy = side * hw * (1 - t)
            zz = z + rise * t * (hw / (d / 2)) - (over / (d / 2)) * rise * (1 - t) * 0
            sh = box(w + over * 2, sl / rows * 1.25, 0.06, loc=(0, 0, 0), name="shingle")
            place(sh, loc=(0, side * (hw - t * hw), z + (t * hw) * math.tan(slope) - over * math.tan(slope) + 0.06 * i * 0.0), rot=(-side * slope, 0, 0))
            for v in sh.data.vertices: v.co.z += (nz(v.co, 1.3, i) * 0.03)
            objs.append(sh)
    for o in objs: paint(o, lambda co, n, o2: lin(mix((0.10, 0.08, 0.07), ROOF, 0.5 + 0.5 * fbm(co, 2.0, seed)) if n.z > -0.3 else (0.05, 0.04, 0.03)))
    # gable ends (triangles)
    for x in (-w / 2, w / 2):
        bm = bmesh.new()
        a = bm.verts.new((x, -d / 2, z)); b = bm.verts.new((x, d / 2, z)); c = bm.verts.new((x, 0, z + rise))
        bm.faces.new((a, b, c))
        g = obj_from_bm(bm, "gable"); m = g.modifiers.new("s", "SOLIDIFY"); m.thickness = 0.2; apply_mods(g)
        paint(g, wood_paint(LOG, LOG_D, 6.0, seed)); objs.append(g)
    ridge = cyl(0.1, 0.1, w + over * 2, 6, name="ridge"); place(ridge, loc=(-w / 2 - over, 0, z + rise + 0.02), rot=(0, math.pi / 2, 0)); paint(ridge, wood_paint()); objs.append(ridge)
    return objs

WINDOWS_LIT = [True]
def window(x, y, z, w=0.8, h=0.9, rot=0.0, lit=None):
    if lit is None: lit = WINDOWS_LIT[0]
    objs = []
    pane = box(w, 0.06, h, loc=(0, 0, 0), name="pane")
    paint(pane, lambda co, n, o: lin(WIN) if lit else lin((0.05, 0.05, 0.06))); set_mat(pane, "glow" if lit else "solid")
    objs.append(pane)
    for (sx, sz, px, pz) in [(w + 0.16, 0.1, 0, h / 2 + 0.05), (w + 0.16, 0.12, 0, -h / 2 - 0.06), (0.08, h, -w / 2 - 0.04, 0), (0.08, h, w / 2 + 0.04, 0), (0.05, h, 0, 0), (w, 0.05, 0, 0)]:
        f = box(sx, 0.1, sz, loc=(px, -0.03, pz), name="frame"); paint(f, wood_paint((0.2, 0.14, 0.09), (0.08, 0.06, 0.04))); objs.append(f)
    for o in objs:
        o.rotation_euler = (0, 0, rot); o.location = (x, y, z); xform(o)
    return objs

def stone_chimney(x, y, h, seed=0):
    c = box(0.8, 0.8, h, loc=(x, y, h / 2), name="chim")
    m = c.modifiers.new("s", "SUBSURF"); m.levels = 1; m.subdivision_type = "SIMPLE"; apply_mods(c)
    displace(c, 0.04, 3.0, seed)
    def f(co, n, o):
        k = (math.floor(co.z / 0.28) + math.floor((co.x + co.y) / 0.4 + (math.floor(co.z / 0.28) % 2) * 0.5)) % 3
        return lin(mix((0.17, 0.16, 0.15), (0.38, 0.36, 0.33), 0.3 + 0.3 * k + 0.2 * nz(co, 5, seed)))
    paint(c, f)
    cap = box(1.0, 1.0, 0.12, loc=(x, y, h), name="ccap"); paint(cap, stone_paint()); return [c, cap]

def gen_lodge(name, tier):
    objs = []
    W, D, H = 10.0, 6.0, 4.0
    door_gap = (W / 2 - 0.75, W / 2 + 0.75, 0, 2.4)
    wins = [(W / 2 - 3.5, W / 2 - 2.5, 1.9, 2.9), (W / 2 + 2.5, W / 2 + 3.5, 1.9, 2.9)]
    objs += log_wall(-W / 2, -D / 2, W / 2, -D / 2, H, seed=1, gaps=[door_gap] + wins)   # front
    objs += log_wall(W / 2, D / 2, -W / 2, D / 2, H, seed=2, gaps=[(W / 2 - 1, W / 2 + 1, 1.9, 2.9)])
    objs += log_wall(-W / 2, D / 2, -W / 2, -D / 2, H, seed=3, gaps=[(D / 2 - 0.5, D / 2 + 0.5, 1.9, 2.9)])
    objs += log_wall(W / 2, -D / 2, W / 2, D / 2, H, seed=4, gaps=[(D / 2 - 0.5, D / 2 + 0.5, 1.9, 2.9)])
    objs += gable_roof(W, D, H, 2.3, 0.6, 5, 8)
    objs += window(-3.0, -D / 2, 2.4, 0.9, 0.9)
    objs += window(3.0, -D / 2, 2.4, 0.9, 0.9)
    objs += window(0, D / 2, 2.4, 1.6, 0.9)
    objs += window(-W / 2, 0, 2.4, 0.9, 0.9, math.pi / 2)
    objs += window(W / 2, 0, 2.4, 0.9, 0.9, math.pi / 2)
    door = box(1.4, 0.1, 2.35, loc=(0, -D / 2 + 0.05, 1.18), name="door"); paint(door, wood_paint((0.22, 0.14, 0.08), (0.08, 0.05, 0.03), 12)); objs.append(door)
    glow = box(1.1, 0.02, 0.25, loc=(0, -D / 2 - 0.02, 2.2), name="transom"); paint(glow, lambda co, n, o: lin(WIN)); set_mat(glow, "glow"); objs.append(glow)
    floor = box(W + 0.6, D + 0.6, 0.3, loc=(0, 0, 0.0), name="sill"); paint(floor, stone_paint()); objs.append(floor)
    objs += stone_chimney(W / 2 - 1.2, D / 2 - 0.6, H + 3.2, 3)
    # candle shelf along the front eave (the eleven-and-one candles sit here in code)
    shelf = box(9.6, 0.4, 0.08, loc=(0, -D / 2 - 0.2, 4.0), name="shelf"); paint(shelf, wood_paint()); objs.append(shelf)
    if tier >= 2:   # porch with posts and a lean-to roof
        for x in (-4.5, -1.5, 1.5, 4.5):
            p_ = cyl(0.12, 0.12, 3.0, 6, loc=(x, -D / 2 - 1.8, 0), name="post"); paint(p_, wood_paint(LOG, LOG_D, 3)); objs.append(p_)
        pr = box(W + 0.6, 2.2, 0.08, loc=(0, -D / 2 - 1.0, 3.25), name="porch"); pr.rotation_euler = (-0.22, 0, 0); xform(pr)
        paint(pr, lambda co, n, o: lin(ROOF)); objs.append(pr)
        deck = box(W, 2.0, 0.18, loc=(0, -D / 2 - 1.0, 0.1), name="deck"); paint(deck, wood_paint((0.3, 0.22, 0.14), (0.12, 0.08, 0.05), 20)); objs.append(deck)
        for x in (-4.3, 4.3):
            l_ = cyl(0.1, 0.08, 0.25, 6, loc=(x, -D / 2 - 1.8, 2.5), name="lan"); paint(l_, lambda co, n, o: lin(WIN)); set_mat(l_, "emit"); objs.append(l_)
    if tier >= 3:   # side wing + banner
        wing = log_wall(-W / 2 - 4.0, -2.0, -W / 2, -2.0, 3.0, seed=7, gaps=[(1.5, 2.5, 1.2, 2.2)])
        wing += log_wall(-W / 2 - 4.0, 2.0, -W / 2 - 4.0, -2.0, 3.0, seed=8)
        wing += log_wall(-W / 2, 2.0, -W / 2 - 4.0, 2.0, 3.0, seed=9)
        objs += wing
        wr = gable_roof(4.0, 4.0, 3.0, 1.4, 0.4, 9, 5)
        for o in wr: o.location.x -= W / 2 + 2.0; xform(o)
        objs += wr
        objs += window(-W / 2 - 2.0, -2.0, 1.7, 0.8, 0.8)
        bn = box(1.0, 0.03, 2.2, loc=(3.5, -D / 2 - 0.15, 2.8), name="banner"); paint(bn, lambda co, n, o: lin((0.45, 0.08, 0.06) if abs(co.x - 3.5) > 0.12 or co.z < 2.0 else (0.9, 0.75, 0.3))); set_mat(bn, "cloth"); objs.append(bn)
    finish(objs, name, 4000)

def gen_forge(name, tier):
    objs = []
    for x, y in [(-1.8, -1.3), (1.8, -1.3), (-1.8, 1.3), (1.8, 1.3)]:
        p_ = cyl(0.14, 0.12, 3.2, 6, loc=(x, y, 0), name="post"); paint(p_, wood_paint(LOG, LOG_D, 3)); objs.append(p_)
    r = gable_roof(4.4, 3.2, 3.2, 1.2, 0.3, 11, 5); objs += [o for o in r if o.name.startswith("shingle") or o.name.startswith("ridge")]
    for o in r:
        if o not in objs: bpy.data.objects.remove(o, do_unlink=True)
    # hearth: stone box with coals + chimney
    hb = box(1.6, 1.2, 0.9, loc=(-1.0, 0.6, 0.45), name="hearth"); m = hb.modifiers.new("s", "SUBSURF"); m.levels = 1; m.subdivision_type = "SIMPLE"; apply_mods(hb)
    displace(hb, 0.03, 4.0, 2); paint(hb, stone_paint((0.36, 0.33, 0.3), (0.14, 0.12, 0.1))); objs.append(hb)
    cb = coals(0.5, 0.92, "fcoal"); cb.location = (-1.0, 0.6, 0); xform(cb); objs.append(cb)
    objs += stone_chimney(-1.0, 1.0, 4.8 if tier >= 2 else 4.0, 5)
    # anvil
    av = box(0.6, 0.22, 0.22, loc=(0.6, -0.2, 0.78), name="anvil"); paint(av, iron_paint); set_mat(av, "metal"); objs.append(av)
    horn = cyl(0.1, 0.0, 0.35, 6, name="horn"); place(horn, loc=(0.9, -0.2, 0.8), rot=(0, math.pi / 2, 0)); paint(horn, iron_paint); set_mat(horn, "metal"); objs.append(horn)
    st = cyl(0.22, 0.26, 0.68, 8, loc=(0.6, -0.2, 0), name="stump"); paint(st, wood_paint()); objs.append(st)
    # quench barrel, tool rack
    br = cyl(0.3, 0.3, 0.7, 10, loc=(1.4, 0.7, 0), name="quench"); paint(br, wood_paint()); objs.append(br)
    wt = cyl(0.27, 0.27, 0.02, 10, loc=(1.4, 0.7, 0.62), name="water"); paint(wt, lambda co, n, o: lin((0.03, 0.04, 0.05))); set_mat(wt, "glass"); objs.append(wt)
    rack = box(1.4, 0.08, 0.08, loc=(0.3, 1.25, 1.8), name="rack"); paint(rack, wood_paint()); objs.append(rack)
    for i in range(4):
        t = box(0.05, 0.02, 0.6, loc=(-0.2 + i * 0.3, 1.2, 1.45), name="tool"); paint(t, iron_paint); set_mat(t, "metal"); objs.append(t)
    if tier >= 2:
        bel = box(0.7, 0.4, 0.25, loc=(-2.1, 0.6, 0.7), name="bellows"); paint(bel, lambda co, n, o: lin((0.3, 0.18, 0.1))); objs.append(bel)
        for i in range(3):
            ing = box(0.3, 0.12, 0.08, loc=(1.6, -0.9 + i * 0.15, 0.05 + i * 0.0), name="ingot"); paint(ing, iron_paint); set_mat(ing, "metal"); objs.append(ing)
    if tier >= 3:
        sg = box(0.9, 0.05, 0.5, loc=(0, -1.75, 2.6), name="sign"); paint(sg, wood_paint((0.4, 0.3, 0.18))); objs.append(sg)
        hm = box(0.4, 0.03, 0.12, loc=(0, -1.8, 2.6), name="sgm"); paint(hm, lambda co, n, o: lin((0.75, 0.6, 0.3))); set_mat(hm, "metal"); objs.append(hm)
    finish(objs, name, 3000)

def gen_tent(name, tier, col=(0.46, 0.42, 0.34)):
    """infirmary: canvas ridge tent with a red cross banner; tiers add beds/crates/lantern"""
    objs = []
    bm = bmesh.new()
    L, Wd, Hh = 4.0 + tier * 0.6, 3.4, 2.4
    pts = []
    for i in range(9):
        x = -L / 2 + L * i / 8
        sag = 0.08 * math.sin(i / 8 * math.pi * 4)
        pts.append((bm.verts.new((x, -Wd / 2, 0.0)), bm.verts.new((x, 0, Hh - sag)), bm.verts.new((x, Wd / 2, 0.0))))
    for i in range(8):
        a, b = pts[i], pts[i + 1]
        bm.faces.new((a[0], b[0], b[1], a[1])); bm.faces.new((a[1], b[1], b[2], a[2]))
    bm.faces.new((pts[-1][0], pts[-1][1], pts[-1][2]))
    tent = obj_from_bm(bm, "tent", "cloth")
    displace(tent, 0.04, 2.0, 3)
    paint(tent, lambda co, n, o: lin(mix(mix((0.3, 0.28, 0.22), col, 0.4 + co.z / Hh * 0.6), (0.25, 0.2, 0.15), max(0.0, 0.4 - co.z) * 1.5)))
    objs.append(tent)
    # open front flaps
    for sgn in (-1, 1):
        f = box(0.04, 1.2, 1.9, loc=(-L / 2 - 0.25, sgn * 0.95, 0.95), name="flap"); f.rotation_euler = (sgn * 0.62, 0, sgn * 0.35); xform(f)
        paint(f, lambda co, n, o: lin(col)); set_mat(f, "cloth"); objs.append(f)
    # interior glow
    gl = box(0.05, 1.6, 1.2, loc=(L / 2 - 0.2, 0, 0.8), name="glow"); paint(gl, lambda co, n, o: lin((1.0, 0.75, 0.45))); set_mat(gl, "glow"); objs.append(gl)
    # banner pole with red cross
    pole = cyl(0.04, 0.04, 3.4, 5, loc=(-L / 2 - 0.6, -1.9, 0), name="pole"); paint(pole, wood_paint()); objs.append(pole)
    bn = box(0.6, 0.03, 0.8, loc=(-L / 2 - 0.3, -1.9, 2.9), name="bn")
    paint(bn, lambda co, n, o: lin((0.85, 0.12, 0.1)) if (abs(co.x + L / 2 + 0.3) < 0.08 or abs(co.z - 2.9) < 0.08) else lin((0.85, 0.82, 0.72))); set_mat(bn, "cloth"); objs.append(bn)
    for i in range(tier):
        bed = box(1.9, 0.75, 0.4, loc=(0.2 + i * 0.0, (-0.9 if i % 2 == 0 else 0.9), 0.2), name="bed"); paint(bed, wood_paint()); objs.append(bed)
        mat_ = box(1.8, 0.7, 0.12, loc=(0.2, (-0.9 if i % 2 == 0 else 0.9), 0.46), name="mat"); paint(mat_, lambda co, n, o: lin((0.7, 0.66, 0.55))); set_mat(mat_, "cloth"); objs.append(mat_)
    if tier >= 2:
        objs += plank_box(0.6, 0.5, 0.5, (-L / 2 - 0.4, 1.8, 0.25), "med", 3, 9)
    for o in objs:   # opening faces -y (the building front): bake, then turn about the world origin
        xform(o); o.rotation_euler = (0, 0, math.pi / 2); xform(o)
    finish(objs, name, 2500)

def gen_workshop(name, tier):
    objs = []
    bench = box(2.6, 0.9, 0.12, loc=(0, 0, 0.95), name="bench"); paint(bench, wood_paint((0.4, 0.3, 0.18), (0.18, 0.12, 0.08), 16)); objs.append(bench)
    for x in (-1.1, 1.1):
        for y in (-0.35, 0.35):
            l_ = box(0.1, 0.1, 0.9, loc=(x, y, 0.45), name="leg"); paint(l_, wood_paint()); objs.append(l_)
    vice = box(0.25, 0.2, 0.2, loc=(1.0, -0.45, 1.1), name="vice"); paint(vice, iron_paint); set_mat(vice, "metal"); objs.append(vice)
    # lumber pile
    for i in range(10):
        pl = box(2.4, 0.22, 0.08, loc=(0.2, 1.4 + (i % 3) * 0.24, 0.05 + (i // 3) * 0.09), name="plank")
        pl.rotation_euler = (0, 0, 0.03 * (i % 2)); xform(pl); paint(pl, wood_paint((0.45, 0.34, 0.2), (0.2, 0.14, 0.08), 18, i)); objs.append(pl)
    # sawhorse with a log
    for x in (-2.0, -1.1):
        for sgn in (-1, 1):
            leg = box(0.07, 0.07, 1.0, loc=(x, sgn * 0.2, 0.45), name="sh"); leg.rotation_euler = (sgn * 0.35, 0, 0); xform(leg); paint(leg, wood_paint()); objs.append(leg)
    lg = cyl(0.2, 0.2, 1.6, 8, name="log"); place(lg, loc=(-2.35, 0, 0.9), rot=(0, math.pi / 2, 0)); paint(lg, bark_paint()); objs.append(lg)
    if tier >= 2:   # lean-to roof
        for x in (-2.6, 2.6):
            p_ = cyl(0.1, 0.1, 2.8, 6, loc=(x, 1.0, 0), name="p"); paint(p_, wood_paint(LOG, LOG_D, 3)); objs.append(p_)
            p2 = cyl(0.1, 0.1, 2.2, 6, loc=(x, -1.0, 0), name="p"); paint(p2, wood_paint(LOG, LOG_D, 3)); objs.append(p2)
        rf = box(5.8, 2.6, 0.08, loc=(0, 0, 2.55), name="rf"); rf.rotation_euler = (0.3, 0, 0); xform(rf); paint(rf, lambda co, n, o: lin(ROOF)); objs.append(rf)
    if tier >= 3:
        wheel = cyl(0.6, 0.6, 0.12, 12, name="wheel"); place(wheel, loc=(2.2, -1.2, 0.6), rot=(math.pi / 2, 0, 0.3)); paint(wheel, wood_paint()); objs.append(wheel)
        objs += plank_box(0.7, 0.7, 0.7, (2.4, 1.4, 0.35), "wcr", 3, 11)
    finish(objs, name, 2200)

def gen_circle(name, tier):
    objs = []
    n = 6 + tier * 2
    for i in range(n):
        a = i / n * math.tau
        h = 1.2 + (i % 3) * 0.35 + tier * 0.2
        s_ = box(0.45, 0.3, h, loc=(math.cos(a) * 2.6, math.sin(a) * 2.6, h / 2 - 0.1), name="st")
        m = s_.modifiers.new("s", "SUBSURF"); m.levels = 1; apply_mods(s_)
        s_.rotation_euler = (0, 0, a); xform(s_)
        displace(s_, 0.06, 2.0, i)
        paint(s_, stone_paint((0.4, 0.39, 0.38), (0.15, 0.14, 0.14), 2.5, i)); objs.append(s_)
    # glyph ring on the ground (emissive inlay)
    for k in range(24):
        a = k / 24 * math.tau
        g = box(0.5, 0.06, 0.02, loc=(math.cos(a) * 1.8, math.sin(a) * 1.8, 0.02), name="glyph"); g.rotation_euler = (0, 0, a + math.pi / 2 + (0.4 if k % 3 == 0 else 0)); xform(g)
        paint(g, lambda co, n, o: lin((0.6, 0.35, 0.95))); set_mat(g, "glow"); objs.append(g)
    alt = cyl(0.5, 0.6, 0.6, 8, name="altar"); paint(alt, stone_paint()); objs.append(alt)
    bowl = cyl(0.3, 0.2, 0.12, 10, loc=(0, 0, 0.6), name="bowl"); paint(bowl, iron_paint); set_mat(bowl, "metal"); objs.append(bowl)
    fl = ico(0.22, 1, loc=(0, 0, 0.75), name="vf"); paint(fl, lambda co, n, o: lin((0.7, 0.45, 1.0))); set_mat(fl, "emit"); objs.append(fl)
    if tier >= 2:
        objs.append(gen_candles_inline((1.2, 0.0)))
        objs.append(gen_candles_inline((-1.2, 0.3)))
    finish(objs, name, 2500)

def gen_candles_inline(at):
    c = cyl(0.03, 0.03, 0.3, 6, loc=(at[0], at[1], 0), name="cw"); paint(c, lambda co, n, o: lin((0.85, 0.8, 0.65))); set_mat(c, "wax")
    return c

def gen_lab(name, tier):
    objs = []
    W, D, H = 3.6, 2.6, 2.6
    objs += log_wall(-W / 2, -D / 2, W / 2, -D / 2, H, 0.12, 21, gaps=[(0.4, 1.4, 0, 2.0), (2.2, 3.1, 1.1, 1.9)])
    objs += log_wall(W / 2, D / 2, -W / 2, D / 2, H, 0.12, 22)
    objs += log_wall(-W / 2, D / 2, -W / 2, -D / 2, H, 0.12, 23)
    objs += log_wall(W / 2, -D / 2, W / 2, D / 2, H, 0.12, 24, gaps=[(1.0, 1.8, 1.1, 1.9)])
    rf = box(W + 0.8, D + 0.8, 0.1, loc=(0, 0, H + 0.2), name="rf"); rf.rotation_euler = (0.15, 0, 0); xform(rf); paint(rf, lambda co, n, o: lin((0.2, 0.22, 0.22))); set_mat(rf, "metal"); objs.append(rf)
    objs += window(W / 2 - 1.15, -D / 2, 1.5, 0.8, 0.7)
    gl = box(0.9, 0.04, 1.9, loc=(-W / 2 + 0.9, -D / 2 + 0.3, 1.0), name="doorglow"); paint(gl, lambda co, n, o: lin((0.4, 1.0, 0.85))); set_mat(gl, "glow"); objs.append(gl)
    # outside table with jars and coiled tubing
    tb = box(1.8, 0.7, 0.08, loc=(0, -D / 2 - 0.9, 0.9), name="tb"); paint(tb, wood_paint()); objs.append(tb)
    for x in (-0.8, 0.8):
        l_ = box(0.07, 0.07, 0.9, loc=(x, -D / 2 - 0.9, 0.45), name="l"); paint(l_, wood_paint()); objs.append(l_)
    for i in range(3 + tier):
        j = cyl(0.1, 0.1, 0.32, 8, loc=(-0.7 + i * 0.32, -D / 2 - 0.9, 0.94), name="jar"); paint(j, lambda co, n, o: lin((0.35, 1.0, 0.85) if co.z < 1.15 else (0.6, 0.7, 0.7))); set_mat(j, "glass"); objs.append(j)
    if tier >= 2:
        tank = cyl(0.45, 0.45, 1.4, 12, loc=(W / 2 + 0.7, 0, 0), name="tank"); paint(tank, lambda co, n, o: lin((0.4, 1.0, 0.8) if 0.3 < co.z < 1.1 else (0.25, 0.25, 0.27))); set_mat(tank, "glass"); objs.append(tank)
    if tier >= 3:
        mast = cyl(0.04, 0.02, 3.0, 5, loc=(-W / 2 + 0.3, D / 2 - 0.3, H), name="mast"); paint(mast, iron_paint); set_mat(mast, "metal"); objs.append(mast)
        tip = uvsphere(0.08, 6, 4, loc=(-W / 2 + 0.3, D / 2 - 0.3, H + 3.0), name="tip"); paint(tip, lambda co, n, o: lin((0.4, 1.0, 0.9))); set_mat(tip, "emit"); objs.append(tip)
    finish(objs, name, 3000)

def gen_kitchen(name, tier):
    objs = []
    # fire pit + cauldron on a tripod
    for i in range(9):
        a = i / 9 * math.tau
        r_ = ico(0.2, 1, loc=(math.cos(a) * 0.7, math.sin(a) * 0.7, 0.08), name="ring"); displace(r_, 0.04, 4.0, i); paint(r_, stone_paint()); objs.append(r_)
    objs.append(coals(0.45, 0.05, "kcoal"))
    for i in range(3):
        a = i / 3 * math.tau
        leg = cyl(0.04, 0.04, 1.9, 5, name="tri"); place(leg, loc=(math.cos(a) * 0.8, math.sin(a) * 0.8, 0), rot=(0, -0.4, a)); paint(leg, wood_paint()); objs.append(leg)
    cd = uvsphere(0.42, 12, 8, loc=(0, 0, 0.75), name="caul"); cd.scale.z = 0.8; xform(cd)
    for v in cd.data.vertices:
        if v.co.z > 0.95: v.co.z = 0.95
    paint(cd, iron_paint); set_mat(cd, "metal"); objs.append(cd)
    stew = cyl(0.36, 0.36, 0.02, 12, loc=(0, 0, 0.93), name="stew"); paint(stew, lambda co, n, o: lin((0.6, 0.38, 0.15))); set_mat(stew, "glow"); objs.append(stew)
    # table + benches
    tb = box(2.2, 0.9, 0.1, loc=(2.2, 0, 0.85), name="tb"); paint(tb, wood_paint((0.38, 0.27, 0.16), (0.16, 0.11, 0.07), 14)); objs.append(tb)
    for x in (1.3, 3.1):
        l_ = box(0.1, 0.8, 0.82, loc=(x, 0, 0.41), name="l"); paint(l_, wood_paint()); objs.append(l_)
    for y in (-0.8, 0.8):
        b_ = box(2.0, 0.3, 0.08, loc=(2.2, y, 0.45), name="bn"); paint(b_, wood_paint()); objs.append(b_)
    for i in range(2 + tier):
        bowl = cyl(0.1, 0.07, 0.06, 8, loc=(1.6 + i * 0.4, (-0.2 if i % 2 else 0.2), 0.9), name="bowl"); paint(bowl, wood_paint((0.5, 0.36, 0.2))); objs.append(bowl)
    if tier >= 2:
        objs += plank_box(0.5, 0.5, 0.5, (-1.4, 1.0, 0.25), "kcr", 3, 13)
        sack = uvsphere(0.3, 8, 5, loc=(-1.4, -1.0, 0.25), name="sack"); sack.scale.z = 1.3; xform(sack); paint(sack, lambda co, n, o: lin((0.55, 0.46, 0.3))); set_mat(sack, "cloth"); objs.append(sack)
    if tier >= 3:
        for k in range(3):
            hm = uvsphere(0.12, 6, 4, loc=(2.2 - 0.6 + k * 0.6, 0.0, 2.2), name="ham"); hm.scale.z = 1.6; xform(hm); paint(hm, lambda co, n, o: lin((0.45, 0.2, 0.12))); objs.append(hm)
        bar = cyl(0.03, 0.03, 2.4, 5, name="bar"); place(bar, loc=(1.0, 0, 2.45), rot=(0, math.pi / 2, 0)); paint(bar, wood_paint()); objs.append(bar)
        for x in (1.0, 3.4):
            pp = cyl(0.06, 0.06, 2.5, 5, loc=(x, 0, 0), name="pp"); paint(pp, wood_paint()); objs.append(pp)
    finish(objs, name, 2500)

def gen_tower(name, tier):
    objs = []
    H = 6.0 + tier * 1.0
    for i in range(4):
        a = i / 4 * math.tau + math.pi / 4
        p_ = cyl(0.16, 0.13, H + 1.0, 6, name="leg"); place(p_, loc=(math.cos(a) * 1.5, math.sin(a) * 1.5, 0), rot=(0.06 * math.sin(a), -0.06 * math.cos(a), 0))
        paint(p_, wood_paint(LOG, LOG_D, 3, i)); objs.append(p_)
    for z in (1.6, 3.6):
        for i in range(4):
            a = i / 4 * math.tau + math.pi / 4; b = a + math.pi / 2
            x0, y0 = math.cos(a) * 1.45, math.sin(a) * 1.45; x1, y1 = math.cos(b) * 1.45, math.sin(b) * 1.45
            L = math.hypot(x1 - x0, y1 - y0)
            br = box(L, 0.08, 0.1, loc=((x0 + x1) / 2, (y0 + y1) / 2, z), name="brace"); br.rotation_euler = (0, 0, math.atan2(y1 - y0, x1 - x0)); xform(br)
            paint(br, wood_paint()); objs.append(br)
    plat = box(3.4, 3.4, 0.2, loc=(0, 0, H), name="plat"); paint(plat, wood_paint((0.32, 0.23, 0.14), (0.13, 0.09, 0.06), 16)); objs.append(plat)
    for i in range(4):
        a = i / 4 * math.tau
        rail = box(3.4, 0.08, 0.9, loc=(math.cos(a) * 1.66, math.sin(a) * 1.66, H + 0.55), name="rail"); rail.rotation_euler = (0, 0, a + math.pi / 2); xform(rail)
        paint(rail, wood_paint()); objs.append(rail)
    rf = cyl(2.6, 0.1, 1.6, 4, loc=(0, 0, H + 2.0), name="roof"); rf.rotation_euler = (0, 0, math.pi / 4); xform(rf); paint(rf, lambda co, n, o: lin(ROOF)); objs.append(rf)
    for i in range(4):
        a = i / 4 * math.tau + math.pi / 4
        p_ = cyl(0.07, 0.07, 2.0, 5, loc=(math.cos(a) * 1.5, math.sin(a) * 1.5, H), name="rp"); paint(p_, wood_paint()); objs.append(p_)
    # ladder
    for sx in (-0.25, 0.25):
        r_ = box(0.06, 0.06, H, loc=(sx, -1.9, H / 2), name="lr"); r_.rotation_euler = (-0.12, 0, 0); xform(r_); paint(r_, wood_paint()); objs.append(r_)
    for k in range(int(H / 0.4)):
        rg = box(0.5, 0.04, 0.04, loc=(0, -1.9 + 0.12 * (k * 0.4 - H / 2) / 1.0 * 0.0 - (k * 0.4 - H / 2) * 0.12, k * 0.4 + 0.3), name="rung"); paint(rg, wood_paint()); objs.append(rg)
    lan = cyl(0.12, 0.1, 0.3, 6, loc=(0, 0, H + 1.3), name="lan"); paint(lan, lambda co, n, o: lin(WIN)); set_mat(lan, "emit"); objs.append(lan)
    if tier >= 3:
        fl = box(0.9, 0.03, 0.55, loc=(0.45, 0, H + 3.6), name="flag"); paint(fl, lambda co, n, o: lin((0.6, 0.1, 0.08))); set_mat(fl, "cloth"); objs.append(fl)
        fp = cyl(0.03, 0.03, 1.2, 4, loc=(0, 0, H + 2.9), name="fp"); paint(fp, wood_paint()); objs.append(fp)
    finish(objs, name, 3000)

def gen_palisade(name="palisade", torch=False):
    """a 4 m run of sharpened stakes along x, centred"""
    rnd = random.Random(31)
    objs = []
    for i in range(12):
        x = -2.0 + i * 0.34 + rnd.uniform(-0.03, 0.03)
        h = rnd.uniform(2.8, 3.5)
        s_ = cyl(0.17, 0.15, h, 7, loc=(x, rnd.uniform(-0.05, 0.05), -0.2), name="stake"); objs.append(s_)
        tip = cyl(0.15, 0.0, 0.45, 7, loc=(x, 0, h - 0.2), name="tip"); objs.append(tip)
    for z in (0.8, 2.1):
        b = box(4.2, 0.1, 0.16, loc=(0, 0.2, z), name="band"); objs.append(b)
    for o in objs: paint(o, wood_paint(LOG, LOG_D, 3.0, 5))
    finish(objs, name, 900)

def gen_well(name="well"):
    objs = []
    for i in range(14):
        a = i / 14 * math.tau
        for k in range(3):
            st = box(0.45, 0.3, 0.26, loc=(math.cos(a + k * 0.2) * 0.95, math.sin(a + k * 0.2) * 0.95, 0.13 + k * 0.27), name="ws")
            st.rotation_euler = (0, 0, a + k * 0.2 + math.pi / 2); xform(st); displace(st, 0.02, 5.0, i * 3 + k)
            paint(st, stone_paint((0.4, 0.38, 0.35), (0.16, 0.15, 0.13), 3.0, i)); objs.append(st)
    water = cyl(0.8, 0.8, 0.02, 14, loc=(0, 0, 0.3), name="water"); paint(water, lambda co, n, o: lin((0.02, 0.03, 0.04))); set_mat(water, "glass"); objs.append(water)
    for x in (-1.0, 1.0):
        p_ = cyl(0.08, 0.08, 2.3, 6, loc=(x, 0, 0), name="p"); paint(p_, wood_paint()); objs.append(p_)
    ax = cyl(0.06, 0.06, 2.1, 6, name="axle"); place(ax, loc=(-1.05, 0, 1.9), rot=(0, math.pi / 2, 0)); paint(ax, wood_paint()); objs.append(ax)
    rf = gable_roof(2.6, 1.8, 2.3, 0.7, 0.2, 33, 3)
    objs += rf
    bk = cyl(0.16, 0.13, 0.28, 8, loc=(0.0, 0.0, 1.2), name="bucket"); paint(bk, wood_paint()); objs.append(bk)
    rope = cyl(0.01, 0.01, 0.55, 4, loc=(0, 0, 1.45), name="rope"); paint(rope, lambda co, n, o: lin((0.5, 0.42, 0.3))); objs.append(rope)
    finish(objs, name, 2000)

def gen_campfire(name="campfire"):
    objs = []
    for i in range(11):
        a = i / 11 * math.tau
        r_ = ico(0.24, 1, loc=(math.cos(a) * 0.95, math.sin(a) * 0.95, 0.1), name="ring"); r_.scale.z = 0.7; xform(r_); displace(r_, 0.05, 4.0, i)
        paint(r_, stone_paint((0.36, 0.34, 0.31), (0.12, 0.11, 0.1), 3.0, i)); objs.append(r_)
    for i in range(6):
        a = i / 6 * math.tau
        lg = cyl(0.09, 0.07, 1.1, 6, name="log"); place(lg, loc=(math.cos(a) * 0.55, math.sin(a) * 0.55, 0.0), rot=(0, -1.0, a + math.pi))
        paint(lg, lambda co, n, o: lin(mix((0.05, 0.03, 0.02), (0.35, 0.2, 0.1), co.z * 1.2))); objs.append(lg)
    objs.append(coals(0.5, 0.04, "cfcoal"))
    # sitting logs
    for i, a in enumerate((0.4, 2.3, 4.2)):
        sl = cyl(0.25, 0.25, 1.6, 8, name="seat"); place(sl, loc=(math.cos(a) * 2.4 - math.sin(a) * 0.8, math.sin(a) * 2.4 + math.cos(a) * 0.8, 0.22), rot=(0, math.pi / 2, a + math.pi / 2))
        displace(sl, 0.03, 3.0, i); paint(sl, bark_paint(moss=0.4)); objs.append(sl)
    finish(objs, name, 1800)

def gen_flame(name="flame"):
    """crossed flame tongues (material "fire": additive shader animates them)"""
    rnd = random.Random(3)
    objs = []
    for i in range(7):
        r = 0.26 - i * 0.022
        c = cyl(r, 0.0, 0.8 + rnd.uniform(0, 0.55), 8, loc=(rnd.uniform(-0.14, 0.14), rnd.uniform(-0.14, 0.14), 0.0), name="tongue", cap=False)
        m = c.modifiers.new("s", "SUBSURF"); m.levels = 1; m.subdivision_type = "SIMPLE"; apply_mods(c)
        for v in c.data.vertices: v.co.x += math.sin(v.co.z * 5 + i) * 0.04
        paint(c, lambda co, n, o: lin((1.0, 0.6, 0.2))); set_mat(c, "fire"); objs.append(c)
    finish(objs, name, 800)

for _t in (1, 2, 3):
    EXTRA.append((lambda t: lambda: gen_lodge("lodge_%d" % t, t))(_t))
    EXTRA.append((lambda t: lambda: gen_forge("forge_%d" % t, t))(_t))
    EXTRA.append((lambda t: lambda: gen_tent("infirmary_%d" % t, t))(_t))
    EXTRA.append((lambda t: lambda: gen_workshop("workshop_%d" % t, t))(_t))
    EXTRA.append((lambda t: lambda: gen_circle("circle_%d" % t, t))(_t))
    EXTRA.append((lambda t: lambda: gen_lab("lab_%d" % t, t))(_t))
    EXTRA.append((lambda t: lambda: gen_kitchen("kitchen_%d" % t, t))(_t))
    EXTRA.append((lambda t: lambda: gen_tower("tower_%d" % t, t))(_t))
EXTRA += [gen_palisade, gen_well, gen_campfire, gen_flame]

# ------------------------------------------------------------------ loot
def gen_loot_sack(name="loot_sack"):
    s_ = uvsphere(0.16, 10, 7, loc=(0, 0, 0.0), name="sack"); s_.scale = (1.0, 0.9, 1.05); xform(s_)
    for v in s_.data.vertices:
        if v.co.z > 0.08: v.co.x *= 0.6; v.co.y *= 0.6
    displace(s_, 0.015, 9.0, 2)
    paint(s_, lambda co, n, o: lin(mix((0.3, 0.22, 0.13), (0.5, 0.4, 0.26), 0.5 + nz(co, 12, 1)))); set_mat(s_, "cloth")
    neck = cyl(0.05, 0.08, 0.08, 8, loc=(0, 0, 0.14), name="neck"); paint(neck, lambda co, n, o: lin((0.45, 0.36, 0.22))); set_mat(neck, "cloth")
    tie = cyl(0.06, 0.06, 0.025, 8, loc=(0, 0, 0.135), name="tie"); paint(tie, lambda co, n, o: lin((0.7, 0.55, 0.2))); set_mat(tie, "metal")
    finish([s_, neck, tie], name, 400)

def gen_coins(name="coins"):
    rnd = random.Random(4)
    objs = []
    for i in range(9):
        c = cyl(0.06, 0.06, 0.015, 10, loc=(rnd.uniform(-0.1, 0.1), rnd.uniform(-0.1, 0.1), i * 0.012), name="coin")
        c.rotation_euler = (rnd.uniform(-0.2, 0.2), rnd.uniform(-0.2, 0.2), 0); xform(c)
        paint(c, lambda co, n, o: lin(mix((0.55, 0.55, 0.6), (0.85, 0.85, 0.9), 0.5 + nz(co, 30, 2)))); set_mat(c, "metal"); objs.append(c)
    finish(objs, name, 400)

def gen_crystal(name="crystal"):
    rnd = random.Random(6)
    objs = []
    for i in range(4):
        c = cyl(0.05, 0.0, rnd.uniform(0.18, 0.32), 6, loc=(rnd.uniform(-0.05, 0.05), rnd.uniform(-0.05, 0.05), -0.1), name="shard")
        c.rotation_euler = (rnd.uniform(-0.5, 0.5), rnd.uniform(-0.5, 0.5), rnd.random() * 3); xform(c)
        paint(c, lambda co, n, o: lin((1.0, 1.0, 1.0))); objs.append(c)
    finish(objs, name, 200)

EXTRA += [gen_loot_sack, gen_coins, gen_crystal]

def gen_house(name, seed):
    """parish house: the lodge shell, unlit (one window burning), no porch"""
    WINDOWS_LIT[0] = False
    rnd = random.Random(seed)
    objs = []
    W, D, H = 8.0, 6.0, 4.0
    objs += log_wall(-W / 2, -D / 2, W / 2, -D / 2, H, seed=seed, gaps=[(W / 2 - 0.7, W / 2 + 0.7, 0, 2.4), (1.0, 2.0, 1.9, 2.9), (W - 2.0, W - 1.0, 1.9, 2.9)])
    objs += log_wall(W / 2, D / 2, -W / 2, D / 2, H, seed=seed + 1)
    objs += log_wall(-W / 2, D / 2, -W / 2, -D / 2, H, seed=seed + 2)
    objs += log_wall(W / 2, -D / 2, W / 2, D / 2, H, seed=seed + 3)
    objs += gable_roof(W, D, H, 3.2, 0.5, seed, 8)
    objs += window(-2.5, -D / 2, 2.4, 0.9, 0.9)
    WINDOWS_LIT[0] = rnd.random() < 0.5
    objs += window(2.5, -D / 2, 2.4, 0.9, 0.9)
    WINDOWS_LIT[0] = True
    door = box(1.3, 0.1, 2.3, loc=(0.4, -D / 2 - 0.3, 1.15), name="door"); door.rotation_euler = (0, 0, 0.9); xform(door)   # every door is open
    paint(door, wood_paint((0.22, 0.14, 0.08), (0.08, 0.05, 0.03), 12)); objs.append(door)
    objs += stone_chimney(-W / 2 + 1.0, D / 2 - 0.6, H + 3.6, seed)
    finish(objs, name, 3000)

EXTRA += [lambda: gen_house("house_0", 41), lambda: gen_house("house_1", 42)]

def gen_note_stand(name="note_stand"):
    objs = []
    st = box(0.08, 0.08, 1.0, loc=(0, 0, 0.45), name="stake"); st.rotation_euler = (0.12, 0, 0); xform(st); paint(st, wood_paint()); objs.append(st)
    pp = box(0.32, 0.01, 0.42, loc=(0, -0.07, 0.75), name="paper"); pp.rotation_euler = (0.12, 0, 0.04); xform(pp)
    def f(co, n, o):
        c = mix((0.6, 0.54, 0.4), (0.86, 0.8, 0.64), 0.5 + nz(co, 25, 1))
        if n.y < -0.5 and int(co.z * 30) % 2 == 0 and abs(co.x) < 0.12: c = mix(c, (0.15, 0.1, 0.08), 0.6)   # lines of writing
        return lin(c)
    paint(pp, f); set_mat(pp, "wax"); objs.append(pp)
    nail = cyl(0.012, 0.012, 0.05, 4, name="nail"); place(nail, loc=(0, -0.08, 0.92), rot=(math.pi / 2, 0, 0)); paint(nail, iron_paint); set_mat(nail, "metal"); objs.append(nail)
    c = cyl(0.03, 0.03, 0.12, 6, loc=(0.18, 0.05, 0.0), name="cw"); paint(c, lambda co, n, o: lin((0.85, 0.8, 0.65))); set_mat(c, "wax"); objs.append(c)
    fl = uvsphere(0.02, 5, 3, loc=(0.18, 0.05, 0.15), name="fl"); fl.scale.z = 1.8; xform(fl); paint(fl, lambda co, n, o: lin((1.0, 0.7, 0.3))); set_mat(fl, "emit"); objs.append(fl)
    finish(objs, name, 300)

EXTRA += [gen_note_stand]


# ------------------------------------------------------------------ v0.5 Night Siege: gates, broken palisade, wards, bell, posts
BRONZE = (0.42, 0.30, 0.14)
SALT = (0.86, 0.85, 0.80)

def splinter_top(ob, z_cut, rnd, jag=0.18):
    """chop a stake at z_cut with a jagged, splintered top (verts above the cut fold down to it)"""
    for v in ob.data.vertices:
        if v.co.z > z_cut:
            v.co.z = z_cut + rnd.uniform(-0.02, 1.0) * jag * (0.5 + 0.5 * math.sin(v.co.x * 40 + v.co.y * 31))

def gouge_paint(base, seed=0, amt=1.0):
    """wood with claw gouges: pale torn wood in parallel diagonal strokes plus dark scorched/wet stains"""
    def f(co, n, o):
        c = base(co, n, o)
        k = math.sin((co.x * 0.8 + co.z) * 14.0 + seed)
        m = nz(co, 2.2, seed)
        if amt > 0 and k > 0.93 and m > 0.05 and 0.6 < co.z < 2.6:
            return lin(mix((0.62, 0.5, 0.36), (0.4, 0.3, 0.2), 0.5 + nz(co, 20, seed)))
        if amt > 0 and nz(co, 1.3, seed + 4) > 0.45 - 0.15 * amt:
            return tuple(x * 0.35 for x in c)
        return c
    return f

def palisade_stakes(rnd, dmg, objs, broken_ix=(), lean_ix=()):
    wp = wood_paint(LOG, LOG_D, 3.0, 5)
    for i in range(12):
        x = -2.0 + i * 0.34 + rnd.uniform(-0.03, 0.03)
        h = rnd.uniform(2.8, 3.5)
        yy = rnd.uniform(-0.05, 0.05)
        if i in broken_ix:
            hb = rnd.uniform(0.35, 1.3)
            s_ = cyl(0.17, 0.16, hb, 7, loc=(x, yy, -0.2), name="stake")
            m = s_.modifiers.new("s", "SUBSURF"); m.levels = 1; m.subdivision_type = "SIMPLE"; apply_mods(s_)
            splinter_top(s_, hb - 0.25, rnd, 0.35)
            paint(s_, gouge_paint(wp, i, dmg)); objs.append(s_)
            if rnd.random() < 0.7:   # the snapped-off top lies in the grass
                top = cyl(0.15, 0.0, 0.45, 6, loc=(0, 0, 0), name="tip")
                lg = cyl(0.16, 0.15, rnd.uniform(0.8, 1.6), 6, name="piece")
                ang = rnd.uniform(-0.7, 0.7)
                place(lg, loc=(x + rnd.uniform(-0.3, 0.3), rnd.choice((-1, 1)) * rnd.uniform(0.6, 1.3), 0.1), rot=(math.pi / 2 + rnd.uniform(-0.1, 0.1), 0, ang))
                paint(lg, gouge_paint(wp, i + 9, dmg)); objs.append(lg)
                bpy.data.objects.remove(top, do_unlink=True)
            continue
        s_ = cyl(0.17, 0.15, h, 7, loc=(0, 0, 0), name="stake")
        tip = cyl(0.15, 0.0, 0.45, 7, loc=(0, 0, h), name="tip")
        tilt = rnd.uniform(0.18, 0.4) * rnd.choice((-1, 1)) if i in lean_ix else 0.0
        for o in (s_, tip):
            xform(o)
            if tilt: o.data.transform(Matrix.Rotation(tilt, 4, 'X') @ Matrix.Rotation(rnd.uniform(-0.1, 0.1), 4, 'Y'))
            o.data.transform(Matrix.Translation((x, yy, -0.2)))
            paint(o, gouge_paint(wp, i, dmg))
        objs += [s_, tip]

def gen_palisade_dmg(name, level):
    """palisade run (same stake layout as gen_palisade) after a night: 1 = clawed and leaning, 2 = smashed open"""
    rnd = random.Random(31)
    objs = []
    if level == 1:
        palisade_stakes(rnd, 0.7, objs, broken_ix=(5,), lean_ix=(4, 6, 9))
        for z, cut in ((0.8, None), (2.1, 0.4)):
            if cut is None:
                b = box(4.2, 0.1, 0.16, loc=(0, 0.2, z), name="band"); paint(b, wood_paint(LOG, LOG_D, 3.0, 5)); objs.append(b)
            else:   # the upper band snapped: two pieces, one sagging
                b1 = box(2.0, 0.1, 0.16, loc=(-1.1, 0.2, z), name="band"); paint(b1, wood_paint(LOG, LOG_D, 3.0, 5)); objs.append(b1)
                b2 = box(1.8, 0.1, 0.16, loc=(1.2, 0.22, z), name="band"); b2.rotation_euler = (0, 0.35, 0); xform(b2); paint(b2, wood_paint(LOG, LOG_D, 3.0, 5)); objs.append(b2)
    else:
        palisade_stakes(rnd, 1.0, objs, broken_ix=(2, 3, 4, 5, 6, 7, 8, 9), lean_ix=(1, 10))
        b = box(1.3, 0.1, 0.16, loc=(-1.5, 0.2, 0.8), name="band"); paint(b, wood_paint(LOG, LOG_D, 3.0, 5)); objs.append(b)
        b = box(1.2, 0.1, 0.16, loc=(1.6, 0.25, 0.55), name="band"); b.rotation_euler = (0, -0.5, 0.2); xform(b); paint(b, wood_paint(LOG, LOG_D, 3.0, 5)); objs.append(b)
        for k in range(10):   # splinters and chips scattered through the breach
            ch = box(rnd.uniform(0.05, 0.12), rnd.uniform(0.3, 0.7), 0.05, loc=(rnd.uniform(-1.4, 1.4), rnd.uniform(-1.4, 1.4), 0.03), name="chip")
            ch.rotation_euler = (0, 0, rnd.uniform(0, math.pi)); xform(ch); paint(ch, lambda co, n, o: lin((0.5, 0.4, 0.28))); objs.append(ch)
    finish(objs, name, 1400)

def gate_leaf(x0, x1, h, rnd, objs, swing=0.0, hinge=None, broken=0):
    """one door leaf of vertical planks with two iron straps and a Z brace (inside face at -y)"""
    parts = []
    w = x1 - x0
    n = max(3, int(w / 0.3))
    for k in range(n):
        if broken and rnd.random() < 0.35 * broken: continue
        px = x0 + (k + 0.5) * w / n
        ph = h * (rnd.uniform(0.35, 0.8) if broken and rnd.random() < 0.6 else 1.0) + rnd.uniform(-0.05, 0.05)
        pl = box(w / n - 0.02, 0.12, ph, loc=(px, 0, ph / 2 + 0.05), name="plank")
        paint(pl, gouge_paint(wood_paint((0.26, 0.18, 0.11), (0.09, 0.06, 0.04), 14, k), k, 0.8 if broken else 0.0)); parts.append(pl)
    for z in (0.7, h - 0.6):
        st = box(w - 0.1, 0.04, 0.12, loc=((x0 + x1) / 2, -0.08, z), name="strap"); paint(st, iron_paint); set_mat(st, "metal"); parts.append(st)
        for k in range(4):
            bolt = uvsphere(0.03, 6, 4, loc=(x0 + 0.15 + k * (w - 0.3) / 3, -0.11, z), name="bolt"); paint(bolt, iron_paint); set_mat(bolt, "metal"); parts.append(bolt)
    if not broken:
        L = math.hypot(w - 0.2, h - 1.3)
        br = box(L, 0.08, 0.14, loc=((x0 + x1) / 2, -0.1, h / 2), name="brace"); br.rotation_euler = (0, -math.atan2(h - 1.3, w - 0.2), 0); xform(br)
        paint(br, wood_paint((0.26, 0.18, 0.11), (0.09, 0.06, 0.04), 10)); parts.append(br)
    if swing and hinge is not None:
        for o in parts:
            o.data.transform(Matrix.Translation(Vector(o.location) - Vector((hinge, 0, 0))))
            o.location = (hinge, 0, 0); o.rotation_euler = (0, 0, swing); xform(o)
    objs += parts

def gen_gate(name, level=0):
    """palisade gate: two heavy posts, lintel with a warding sign, barred double door. 4 m like a palisade run.
    level 1: battered (leaf sprung, bar cracked); 2: smashed in (leaves gone, posts scarred)."""
    rnd = random.Random(77)
    objs = []
    gp = gouge_paint(wood_paint(LOG, LOG_D, 3.0, 8), 3, 0.5 * level)
    for sx in (-1, 1):
        p_ = cyl(0.27, 0.24, 4.4, 8, loc=(sx * 2.0, 0, -0.2), name="post"); displace(p_, 0.03, 2.0, sx + 3); paint(p_, gp); objs.append(p_)
        tip = cyl(0.25, 0.0, 0.5, 8, loc=(sx * 2.0, 0, 4.2), name="ptip"); paint(tip, gp); objs.append(tip)
        # torch cup on the inside face
        cup = cyl(0.05, 0.1, 0.14, 8, loc=(sx * 1.95, -0.34, 3.1), name="cup"); paint(cup, iron_paint); set_mat(cup, "metal"); objs.append(cup)
        arm = box(0.05, 0.3, 0.05, loc=(sx * 1.95, -0.2, 3.05), name="arm"); paint(arm, iron_paint); set_mat(arm, "metal"); objs.append(arm)
        pitch = uvsphere(0.07, 6, 4, loc=(sx * 1.95, -0.34, 3.27), name="pitch"); paint(pitch, lambda co, n, o: lin((0.06, 0.04, 0.03))); objs.append(pitch)
    lt = box(4.9, 0.36, 0.34, loc=(0, 0, 3.85), name="lintel"); displace(lt, 0.02, 3.0, 2); paint(lt, gp); objs.append(lt)
    # a small gable over the lintel so the gate reads as a gate from far away
    for sx in (-1, 1):
        rf = box(2.7, 0.9, 0.07, loc=(sx * 1.2, 0, 4.25), name="roof"); rf.rotation_euler = (0, sx * 0.32, 0); xform(rf); paint(rf, lambda co, n, o: lin(mix((0.1, 0.09, 0.08), (0.2, 0.17, 0.14), 0.5 + nz(co, 6, 1)))); objs.append(rf)
    # the warding sign: a pale board with eleven notches burned in, nailed under the lintel on the outside
    sg = box(1.3, 0.05, 0.42, loc=(0, 0.21, 3.5), name="sign")
    def signp(co, n, o):
        if n.y > 0.5 and 3.38 < co.z < 3.62 and (math.floor((co.x + 0.6) / 0.1) % 2 == 0) and abs(co.x) < 0.55: return lin((0.08, 0.05, 0.04))
        return lin(mix((0.55, 0.5, 0.42), (0.38, 0.33, 0.27), 0.5 + nz(co, 9, 3)))
    paint(sg, signp); objs.append(sg)
    if level == 0:
        gate_leaf(-1.75, 0.0, 3.2, rnd, objs); gate_leaf(0.0, 1.75, 3.2, rnd, objs)
        bar = box(3.9, 0.16, 0.2, loc=(0, -0.28, 1.6), name="bar"); paint(bar, wood_paint((0.3, 0.2, 0.12), (0.1, 0.07, 0.04), 8)); objs.append(bar)
        for sx in (-1.6, 1.6):
            hk = box(0.12, 0.22, 0.34, loc=(sx, -0.22, 1.6), name="hook"); paint(hk, iron_paint); set_mat(hk, "metal"); objs.append(hk)
    elif level == 1:
        gate_leaf(-1.75, 0.0, 3.2, rnd, objs, broken=1)
        gate_leaf(0.0, 1.75, 3.2, rnd, objs, swing=-0.35, hinge=1.75)
        bar = box(1.9, 0.16, 0.2, loc=(-1.0, -0.28, 1.6), name="bar"); paint(bar, wood_paint((0.3, 0.2, 0.12), (0.1, 0.07, 0.04), 8)); objs.append(bar)
        bar2 = box(1.7, 0.16, 0.2, loc=(0.7, -0.6, 0.6), name="bar"); bar2.rotation_euler = (0.2, 0.6, 0.4); xform(bar2); paint(bar2, wood_paint((0.3, 0.2, 0.12), (0.1, 0.07, 0.04), 8)); objs.append(bar2)
    else:
        gate_leaf(-1.75, -0.9, 3.2, rnd, objs, broken=2)
        lf = []
        gate_leaf(-0.9, 0.9, 3.2, rnd, lf, broken=1)
        for o in lf:   # a leaf torn off, lying flat inside the gate
            o.data.transform(Matrix.Translation(Vector(o.location)))
            o.location = (0, 0, 0); o.rotation_euler = (math.pi / 2 - 0.08, 0, 0.3); xform(o)
            o.location = (0.2, -0.6, 0.12); xform(o)
        objs += lf
        for k in range(12):
            ch = box(rnd.uniform(0.05, 0.12), rnd.uniform(0.3, 0.8), 0.05, loc=(rnd.uniform(-1.6, 1.6), rnd.uniform(-1.6, 1.4), 0.03), name="chip")
            ch.rotation_euler = (0, 0, rnd.uniform(0, math.pi)); xform(ch); paint(ch, lambda co, n, o: lin((0.5, 0.4, 0.28))); objs.append(ch)
    finish(objs, name, 2600)

def gen_salt_line(name="salt_line"):
    """a poured arc of salt, ~3.2 m along x, slightly curved toward -y (inside); material 'salt' (sparkle shader in code)"""
    rnd = random.Random(5)
    objs = []
    bm = bmesh.new()
    nx, ny = 40, 5
    vs = []
    for i in range(nx + 1):
        u = i / nx
        x = -1.6 + 3.2 * u
        yc = -0.35 * math.sin(u * math.pi)   # gentle arc
        w = 0.13 * (0.75 + 0.25 * math.sin(u * 23.0) + 0.15 * rnd.random()) * (0.5 + 0.5 * math.sin(u * math.pi) ** 0.3)
        row = []
        for j in range(ny + 1):
            v = j / ny * 2 - 1
            hgt = max(0.0, 1 - v * v) * (0.045 + 0.02 * rnd.random()) * (0.6 + 0.4 * math.sin(u * math.pi) ** 0.5)
            row.append(bm.verts.new((x + rnd.uniform(-0.01, 0.01), yc + v * w, hgt + 0.005)))
        vs.append(row)
    for i in range(nx):
        for j in range(ny):
            bm.faces.new((vs[i][j], vs[i + 1][j], vs[i + 1][j + 1], vs[i][j + 1]))
    ob = obj_from_bm(bm, "salt", "salt")
    paint(ob, lambda co, n, o: lin(mix(SALT, (0.66, 0.64, 0.6), 0.5 + nz(co, 18, 2))))
    objs.append(ob)
    for k in range(26):   # stray grains and a few crystals that catch the light
        u = rnd.random(); x = -1.6 + 3.2 * u; yc = -0.35 * math.sin(u * math.pi)
        g = ico(rnd.uniform(0.012, 0.03), 1, loc=(x + rnd.uniform(-0.1, 0.1), yc + rnd.uniform(-0.22, 0.22), 0.01), name="grain", mat="salt")
        paint(g, lambda co, n, o: lin(SALT)); objs.append(g)
    finish(objs, name, 900)

def gen_caltrops(name="caltrops"):
    """forged four-point caltrops strewn over a ~1.8 x 1.2 m patch"""
    rnd = random.Random(9)
    objs = []
    dirs = [Vector((0, 0, 1)), Vector((0.943, 0, -0.333)), Vector((-0.471, 0.816, -0.333)), Vector((-0.471, -0.816, -0.333))]
    for k in range(26):
        c = Vector((rnd.uniform(-0.9, 0.9), rnd.uniform(-0.6, 0.6), 0.04))
        rotm = Euler((rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3), rnd.uniform(0, math.tau))).to_matrix()
        s = rnd.uniform(0.85, 1.2)
        for d in dirs:
            dd = rotm @ d
            sp = cyl(0.018 * s, 0.0, 0.11 * s, 4, name="spike")
            q = Vector((0, 0, 1)).rotation_difference(dd).to_euler()
            place(sp, loc=c, rot=q)
            paint(sp, iron_paint); set_mat(sp, "metal"); objs.append(sp)
    # a couple of nail-studded boards among them
    for k in range(2):
        bx, by, ang = rnd.uniform(-0.6, 0.6), rnd.uniform(-0.4, 0.4), rnd.uniform(0, math.pi)
        b = box(0.7, 0.14, 0.04, loc=(bx, by, 0.02), name="board"); b.rotation_euler = (0, 0, ang); xform(b)
        paint(b, wood_paint()); objs.append(b)
        for j in range(5):
            nl = cyl(0.008, 0.002, 0.09, 4, loc=(bx + (j - 2) * 0.13 * math.cos(ang), by + (j - 2) * 0.13 * math.sin(ang), 0.03), name="nail")
            paint(nl, iron_paint); set_mat(nl, "metal"); objs.append(nl)
    finish(objs, name, 1200)

def gen_ward_brazier(name="ward_brazier"):
    """a tall iron fire-basket on a staked tripod, banded with a salt-white ward cord; coals glow (flame added in code)"""
    objs = []
    for i in range(3):
        a = i / 3 * math.tau + 0.3
        leg = cyl(0.045, 0.035, 1.75, 6, name="leg")
        place(leg, loc=(math.cos(a) * 0.45, math.sin(a) * 0.45, 0.0), rot=(0, -0.22, a))
        paint(leg, iron_paint); set_mat(leg, "metal"); objs.append(leg)
        ft = box(0.14, 0.14, 0.06, loc=(math.cos(a) * 0.46, math.sin(a) * 0.46, 0.03), name="foot"); paint(ft, iron_paint); set_mat(ft, "metal"); objs.append(ft)
    ring = cyl(0.16, 0.16, 0.06, 10, loc=(0, 0, 1.05), name="ring", cap=False); paint(ring, iron_paint); set_mat(ring, "metal"); objs.append(ring)
    # basket: vertical iron straps flaring out
    for i in range(10):
        a = i / 10 * math.tau
        st = box(0.025, 0.025, 0.55, name="strap")
        st.data.transform(Matrix.Rotation(0.32, 4, 'Y'))
        st.data.transform(Matrix.Translation((0.27, 0, 1.33)))
        st.data.transform(Matrix.Rotation(a, 4, 'Z'))
        paint(st, iron_paint); set_mat(st, "metal"); objs.append(st)
    for z, r in ((1.12, 0.2), (1.58, 0.36)):
        rr = cyl(r, r, 0.04, 12, loc=(0, 0, z), name="hoop", cap=False); paint(rr, iron_paint); set_mat(rr, "metal"); objs.append(rr)
    cord = cyl(0.375, 0.375, 0.035, 14, loc=(0, 0, 1.5), name="cord", cap=False); paint(cord, lambda co, n, o: lin(mix(SALT, (0.6, 0.55, 0.45), 0.5 + nz(co, 30, 1)))); set_mat(cord, "cloth"); objs.append(cord)
    c = coals(0.3, 1.45, "wcoal"); objs.append(c)
    # chalk ward ring on the ground under it
    for i in range(9):
        a = i / 9 * math.tau
        stn = ico(0.07, 1, loc=(math.cos(a) * 0.75, math.sin(a) * 0.75, 0.03), name="stone"); stn.scale.z = 0.6; xform(stn)
        paint(stn, lambda co, n, o: lin(mix((0.6, 0.58, 0.52), (0.35, 0.33, 0.3), 0.5 + nz(co, 8, 2)))); objs.append(stn)
    finish(objs, name, 1200)

def gen_bell_post(name="bell_post"):
    """the refuge bell: an A-frame of rough timber with a small shingle roof, a bronze bell and a pull rope"""
    rnd = random.Random(12)
    objs = []
    wp = wood_paint(LOG, LOG_D, 3.0, 12)
    for sx in (-1, 1):
        for sy in (-1, 1):
            p_ = cyl(0.11, 0.09, 3.9, 6, name="leg"); place(p_, loc=(sx * 0.95, sy * 0.45, 0), rot=(sy * -0.1, sx * 0.17, 0)); paint(p_, wp); objs.append(p_)
        br = box(0.08, 0.9, 0.1, loc=(sx * 0.85, 0, 1.3), name="brace"); paint(br, wp); objs.append(br)
    beam = cyl(0.13, 0.13, 2.2, 7, name="beam"); place(beam, loc=(-1.1, 0, 3.55), rot=(0, math.pi / 2, 0)); paint(beam, wp); objs.append(beam)
    for sy in (-1, 1):
        rf = box(2.6, 0.75, 0.06, loc=(0, sy * 0.33, 4.05), name="roof"); rf.rotation_euler = (sy * -0.55, 0, 0); xform(rf)
        paint(rf, lambda co, n, o: lin(mix((0.09, 0.08, 0.07), (0.2, 0.17, 0.14), 0.5 + 0.5 * math.sin(co.x * 18) * 0.5 + nz(co, 5, 2) * 0.5))); objs.append(rf)
    # bell: lathed profile
    prof = [(0.06, 3.45), (0.2, 3.4), (0.26, 3.2), (0.3, 2.95), (0.38, 2.78), (0.36, 2.74), (0.0, 2.8)]
    bm = bmesh.new()
    seg = 18
    rings = []
    for r, z in prof:
        rings.append([bm.verts.new((math.cos(i / seg * math.tau) * r, math.sin(i / seg * math.tau) * r, z)) for i in range(seg)])
    for a in range(len(rings) - 1):
        for i in range(seg):
            bm.faces.new((rings[a][i], rings[a][(i + 1) % seg], rings[a + 1][(i + 1) % seg], rings[a + 1][i]))
    bell = obj_from_bm(bm, "bell", "metal")
    def bellp(co, n, o):
        c = mix(BRONZE, (0.2, 0.32, 0.26), max(0.0, nz(co, 6, 1)) * 1.2)   # verdigris
        if abs(co.z - 3.05) < 0.02: c = mix(c, (0.6, 0.46, 0.22), 0.6)   # a bright worn band
        return lin(c)
    paint(bell, bellp); objs.append(bell)
    yoke = box(0.34, 0.2, 0.16, loc=(0, 0, 3.47), name="yoke"); paint(yoke, wp); objs.append(yoke)
    clap = uvsphere(0.07, 6, 4, loc=(0, 0, 2.72), name="clap"); paint(clap, iron_paint); set_mat(clap, "metal"); objs.append(clap)
    rope = cyl(0.018, 0.018, 1.75, 5, loc=(0.0, 0.0, 0.95), name="rope"); paint(rope, lambda co, n, o: lin((0.48, 0.4, 0.27))); objs.append(rope)
    knot = uvsphere(0.04, 6, 4, loc=(0.0, 0.0, 0.95), name="knot"); paint(knot, lambda co, n, o: lin((0.48, 0.4, 0.27))); objs.append(knot)
    cleat = box(0.06, 0.05, 0.22, loc=(0.92, -0.38, 1.05), name="cleat"); paint(cleat, iron_paint); set_mat(cleat, "metal"); objs.append(cleat)
    finish(objs, name, 1800)

def gen_post_stand(name="post_stand"):
    """a survivor's post on the wall line: raised plank firing step with a breastwork facing out (+y) and a lantern pole"""
    rnd = random.Random(14)
    objs = []
    for sx in (-0.75, 0.75):
        for sy in (-0.5, 0.5):
            p_ = cyl(0.07, 0.07, 0.6, 6, loc=(sx, sy, 0), name="leg"); paint(p_, wood_paint()); objs.append(p_)
    deck = box(1.8, 1.25, 0.1, loc=(0, 0, 0.62), name="deck"); paint(deck, wood_paint((0.32, 0.23, 0.14), (0.13, 0.09, 0.06), 20)); objs.append(deck)
    for k in range(2):
        stp = box(0.8, 0.32, 0.08, loc=(0, -0.78 - k * 0.3, 0.42 - k * 0.2), name="step"); paint(stp, wood_paint()); objs.append(stp)
    for k in range(6):   # breastwork: thick planks with a gap to shoot through
        x = -0.75 + k * 0.3
        h = 1.15 + rnd.uniform(-0.06, 0.06)
        pl = box(0.27, 0.08, h, loc=(x, 0.62, 0.62 + h / 2), name="plank"); paint(pl, gouge_paint(wood_paint((0.28, 0.2, 0.12), (0.1, 0.07, 0.04), 14, k), k, 0.0)); objs.append(pl)
    rail = box(1.9, 0.12, 0.1, loc=(0, 0.6, 1.62), name="rail"); paint(rail, wood_paint()); objs.append(rail)
    pole = cyl(0.05, 0.04, 2.3, 6, loc=(0.92, 0.5, 0.6), name="pole"); paint(pole, wood_paint()); objs.append(pole)
    arm = box(0.4, 0.04, 0.04, loc=(0.75, 0.5, 2.8), name="arm"); paint(arm, wood_paint()); objs.append(arm)
    lan = cyl(0.09, 0.07, 0.22, 6, loc=(0.6, 0.5, 2.52), name="lan"); paint(lan, lambda co, n, o: lin(WIN)); set_mat(lan, "emit"); objs.append(lan)
    cap = cyl(0.12, 0.02, 0.1, 6, loc=(0.6, 0.5, 2.74), name="lcap"); paint(cap, iron_paint); set_mat(cap, "metal"); objs.append(cap)
    # a bundle of spare stakes and a pail of salt by the step
    for k in range(4):
        sk = cyl(0.04, 0.0, 1.1, 5, name="spare"); place(sk, loc=(-0.95 + k * 0.06, -0.55, 0.2), rot=(0.1, 1.25, 0.1 * k)); paint(sk, wood_paint()); objs.append(sk)
    pail = cyl(0.14, 0.12, 0.26, 8, loc=(0.6, -0.85, 0), name="pail"); paint(pail, wood_paint()); objs.append(pail)
    sl = cyl(0.12, 0.08, 0.06, 8, loc=(0.6, -0.85, 0.24), name="salt"); paint(sl, lambda co, n, o: lin(SALT)); objs.append(sl)
    finish(objs, name, 1400)

def gen_ward_mark(name="ward_mark"):
    """a ward spot: a ring of pale stones around a chalked cross, flat on the ground (~1.3 m)"""
    rnd = random.Random(21)
    objs = []
    for i in range(10):
        a = i / 10 * math.tau + rnd.uniform(-0.1, 0.1)
        r = 0.62 + rnd.uniform(-0.04, 0.04)
        stn = ico(rnd.uniform(0.06, 0.09), 1, loc=(math.cos(a) * r, math.sin(a) * r, 0.02), name="stone"); stn.scale.z = 0.55; xform(stn)
        displace(stn, 0.01, 9, i)
        paint(stn, lambda co, n, o: lin(mix((0.7, 0.68, 0.62), (0.42, 0.4, 0.36), 0.5 + nz(co, 7, 3)))); objs.append(stn)
    for a in (0.25, 0.25 + math.pi / 2):
        ch = box(0.85, 0.06, 0.006, loc=(0, 0, 0.012), name="chalk"); ch.rotation_euler = (0, 0, a); xform(ch)
        paint(ch, lambda co, n, o: lin(mix((0.78, 0.76, 0.7), (0.5, 0.48, 0.44), 0.5 + nz(co, 25, 1)))); set_mat(ch, "chalk"); objs.append(ch)
    finish(objs, name, 500)

def gen_gate_marker(name="gate_marker"):
    """where the night comes in: a crooked stake outside the gate hung with rags, a bone charm and an old lantern"""
    rnd = random.Random(23)
    objs = []
    st = cyl(0.09, 0.06, 2.6, 6, name="stake"); place(st, rot=(0.08, -0.06, 0)); displace(st, 0.02, 3, 1); paint(st, bark_paint(moss=0.3)); objs.append(st)
    cb = cyl(0.04, 0.035, 1.1, 5, name="cross"); place(cb, loc=(-0.55, 0.05, 2.15), rot=(0, math.pi / 2 + 0.12, 0)); paint(cb, bark_paint()); objs.append(cb)
    for k in range(4):   # rags
        rg = box(0.12, 0.02, rnd.uniform(0.35, 0.6), loc=(-0.45 + k * 0.28, 0.06, 1.85), name="rag"); rg.rotation_euler = (0.1, rnd.uniform(-0.2, 0.2), 0); xform(rg)
        for v in rg.data.vertices: v.co.x += math.sin(v.co.z * 9 + k) * 0.03
        paint(rg, lambda co, n, o: lin(mix((0.42, 0.36, 0.3), (0.18, 0.15, 0.13), 0.5 + nz(co, 11, 4)))); set_mat(rg, "cloth"); objs.append(rg)
    for k in range(5):   # a string of finger bones
        bn = cyl(0.012, 0.01, 0.07, 4, loc=(0.38, 0.06, 1.95 - k * 0.08), name="bone"); paint(bn, lambda co, n, o: lin(BONE)); objs.append(bn)
    sk = skull_obj(0.11); sk.location = (0.0, 0.02, 2.72); xform(sk); paint(sk, bone_paint); objs.append(sk)
    lan = cyl(0.08, 0.07, 0.18, 6, loc=(-0.45, 0.06, 1.85), name="lan"); paint(lan, lambda co, n, o: lin((0.4, 0.75, 0.5))); set_mat(lan, "glow"); objs.append(lan)
    finish(objs, name, 900)

EXTRA += [lambda: gen_palisade_dmg("palisade_dmg1", 1), lambda: gen_palisade_dmg("palisade_dmg2", 2),
          lambda: gen_gate("palisade_gate", 0), lambda: gen_gate("palisade_gate_dmg1", 1), lambda: gen_gate("palisade_gate_dmg2", 2),
          gen_salt_line, gen_caltrops, gen_ward_brazier, gen_bell_post, gen_post_stand, gen_ward_mark, gen_gate_marker]

# ======================================================================== v0.7 Ashwick town district (townart)
# Every building faces -y (Godot +z, toward the camera); town.gd turns them to the street.
PLASTER = (0.52, 0.48, 0.42)
PLASTER_D = (0.30, 0.27, 0.23)
BEAM = (0.13, 0.09, 0.07)
SLATE = (0.15, 0.16, 0.18)
SLATE_L = (0.24, 0.25, 0.27)
TSTONE = (0.40, 0.38, 0.35)
TSTONE_D = (0.19, 0.18, 0.17)
SHUT = (0.20, 0.17, 0.14)
CLOCKFACE = (0.82, 0.74, 0.52)

def tsub(ob, lv=2):
    m = ob.modifiers.new("s", "SUBSURF"); m.levels = lv; m.render_levels = lv; m.subdivision_type = "SIMPLE"; apply_mods(ob)
    return ob

def masonry_paint(base=TSTONE, dark=TSTONE_D, seed=0.0, grime=0.7, course=0.34, blk=0.62, streak=0.0):
    def f(co, n, o):
        row = math.floor(co.z / course)
        u = (co.x + co.y) / blk + (row % 2) * 0.5
        k = (math.sin(math.floor(u) * 12.9898 + row * 78.233 + seed) * 43758.5453) % 1.0
        t = 0.35 + 0.4 * k + 0.25 * (0.5 + 0.5 * fbm(co, 2.0, seed))
        c = mix(dark, base, t)
        fu = u - math.floor(u); fz = co.z / course - row
        if fu < 0.06 or fz < 0.08: c = mix(c, (0.08, 0.075, 0.07), 0.55)   # mortar joints (soft, vertex-coloured)
        c = mix(c, (0.05, 0.05, 0.05), max(0.0, 0.9 - co.z) * grime * 0.5)   # rising damp
        if streak > 0: c = mix(c, (0.06, 0.06, 0.07), max(0.0, nz(Vector((co.x * 6, co.y * 6, co.z * 0.3)), 1.0, seed)) * streak)
        return lin(c)
    return f

def plaster_paint(seed=0.0, base=PLASTER, dark=PLASTER_D):
    def f(co, n, o):
        t = 0.5 + 0.5 * fbm(co, 1.3, seed)
        c = mix(dark, base, t)
        c = mix(c, (0.1, 0.09, 0.08), max(0.0, 1.2 - co.z) * 0.45)
        c = mix(c, (0.12, 0.11, 0.1), max(0.0, nz(Vector((co.x * 5, co.y * 5, co.z * 0.25)), 1.0, seed + 3)) * 0.5)   # rain streaks
        return lin(c)
    return f

def beam_paint(seed=0.0):
    return wood_paint((0.2, 0.14, 0.1), (0.06, 0.045, 0.035), 9.0, seed)

def wall(x0, x1, y0, y1, z0, z1, painter, lv=2, name="wall", mat="solid"):
    w = box(x1 - x0, y1 - y0, z1 - z0, loc=((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), name=name, mat=mat)
    tsub(w, lv); paint(w, painter)
    return w

def beam(a, b, t=0.16, d=0.12, seed=0, objs=None):
    """a timber from point a to b (blender coords), proud of the wall by d"""
    a = Vector(a); b = Vector(b); L = (b - a).length
    bm_ = box(t, d, L, name="beam")
    dirn = (b - a).normalized()
    q = Vector((0, 0, 1)).rotation_difference(dirn)
    bm_.rotation_mode = "QUATERNION"; bm_.rotation_quaternion = q; bm_.location = (a + b) / 2; xform(bm_)
    paint(bm_, beam_paint(seed))
    if objs is not None: objs.append(bm_)
    return bm_

def face_xf(objs, rot, loc):
    for o in objs:
        o.rotation_euler = (0, 0, rot); o.location = loc; xform(o)

def twin(x, y, z, w, h, rot=0.0, state="lit", seed=0):
    """town window on a wall plane (wall face at local y=0, outward -y). state: lit | dark | shut (shutters closed, light in the slit) | ajar"""
    objs = []
    lit = state in ("lit", "shut", "ajar")
    pane = box(w, 0.04, h, loc=(0, 0.0, 0), name="pane")
    def pp(co, n, o):
        if not lit: return lin((0.03, 0.03, 0.035))
        k = 0.5 + 0.5 * math.sin(co.x * 9.0 + co.z * 5.0 + seed)
        return lin(mix((0.55, 0.30, 0.10), WIN, 0.55 + 0.45 * k))
    paint(pane, pp); set_mat(pane, "glow" if lit else "glass"); objs.append(pane)
    fr = beam_paint(seed)
    for (sx, sz, px, pz) in [(w + 0.2, 0.12, 0, h / 2 + 0.06), (w + 0.3, 0.1, 0, -h / 2 - 0.05), (0.1, h, -w / 2 - 0.05, 0), (0.1, h, w / 2 + 0.05, 0), (0.05, h, 0, 0), (w, 0.05, 0, h * 0.1)]:
        f = box(sx, 0.12, sz, loc=(px, -0.05, pz), name="frame"); paint(f, fr); objs.append(f)
    sill = box(w + 0.36, 0.22, 0.07, loc=(0, -0.1, -h / 2 - 0.1), name="sill"); paint(sill, stone_paint(TSTONE, TSTONE_D, 3, seed)); objs.append(sill)
    if state in ("shut", "ajar", "dark"):
        sw = w / 2 + 0.02
        for side in (-1, 1):
            sh = box(sw, 0.05, h + 0.1, name="shut")
            if state == "shut":
                place(sh, loc=(side * (sw / 2 + 0.03), -0.16, 0))   # closed, a finger-width of light between them
            elif state == "ajar":
                place(sh, loc=(side * (w / 2 + sw / 2 + 0.06), -0.12, 0), rot=(0, 0, side * 0.25))
            else:
                place(sh, loc=(side * (w / 2 + sw / 2 + 0.06), -0.08, 0))
            def sp(co, n, o, s_=side):
                c = mix((0.07, 0.06, 0.05), SHUT, 0.6 + 0.4 * math.sin(co.z * 30.0))
                if abs((co.z % 0.5) - 0.25) < 0.03: c = mix(c, (0.04, 0.035, 0.03), 0.7)
                return lin(c)
            paint(sh, sp); objs.append(sh)
            for zz in (-h * 0.3, h * 0.3):
                hn = box(0.22, 0.02, 0.04, loc=(side * (w / 2 + 0.02), -0.19 if state == "shut" else -0.1, zz), name="hinge"); paint(hn, iron_paint); set_mat(hn, "metal"); objs.append(hn)
    for o in objs: xform(o)
    # move into place (built around the origin)
    mat_ = Matrix.Translation(Vector((x, y, z))) @ Matrix.Rotation(rot, 4, "Z")
    for o in objs: o.data.transform(mat_)
    return objs

def tdoor(x, y, w=1.2, h=2.3, rot=0.0, seed=0, arch=False, col=(0.2, 0.12, 0.08)):
    objs = []
    d = box(w, 0.1, h, loc=(0, -0.02, h / 2), name="door")
    def dp(co, n, o):
        c = mix(dark_(col), col, 0.55 + 0.45 * math.sin(co.x * 22.0 + nz(co, 3, seed) * 2.0))
        return lin(c)
    paint(d, dp); objs.append(d)
    for (sx, sz, px, pz) in [(w + 0.3, 0.2, 0, h + 0.1), (0.16, h + 0.1, -w / 2 - 0.08, h / 2), (0.16, h + 0.1, w / 2 + 0.08, h / 2)]:
        f = box(sx, 0.18, sz, loc=(px, -0.06, pz), name="dframe"); paint(f, stone_paint(TSTONE, TSTONE_D, 3, seed) if arch else beam_paint(seed)); objs.append(f)
    for zz in (0.5, h - 0.5):
        st = box(w * 0.8, 0.03, 0.08, loc=(-w * 0.05, -0.08, zz), name="strap"); paint(st, iron_paint); set_mat(st, "metal"); objs.append(st)
    ring = cyl(0.06, 0.06, 0.02, 8, name="ring"); place(ring, loc=(w * 0.32, -0.09, 1.1), rot=(math.pi / 2, 0, 0)); paint(ring, iron_paint); set_mat(ring, "metal"); objs.append(ring)
    step = box(w + 0.6, 0.6, 0.16, loc=(0, -0.32, 0.08), name="step"); paint(step, stone_paint(TSTONE, TSTONE_D, 3, seed)); objs.append(step)
    for o in objs: xform(o)
    mat_ = Matrix.Translation(Vector((x, y, 0))) @ Matrix.Rotation(rot, 4, "Z")
    for o in objs: o.data.transform(mat_)
    return objs

def dark_(c, k=0.55):
    return tuple(v * (1 - k) for v in c)

def slab_roof(w, d, z, rise, over=0.45, col=SLATE, coll=SLATE_L, seed=0, gable_paint=None, thick=0.14, rows=10):
    """ridge along x. Two pitched slabs with courses of slates painted in, plus solid gable triangles."""
    objs = []
    half = d / 2 + over
    ang = math.atan2(rise, d / 2)
    L = half / math.cos(ang)
    for side in (-1, 1):
        s = box(w + over * 2, L, thick, name="slab")
        s.location = (0, 0, 0); tsub(s, 2)
        for v in s.data.vertices:
            v.co.z += nz(Vector((v.co.x * 2, v.co.y * 2, 0)), 1.0, seed + side) * 0.025
        place(s, loc=(0, side * (half - L * math.cos(ang) / 2), z + rise - (L / 2) * math.sin(ang) - (over * math.tan(ang)) * 0 ), rot=(-side * ang, 0, 0))
        # fix: shift so the ridge meets at x-axis top
        def rp(co, n, o, s_=side):
            if n.z < -0.2: return lin((0.04, 0.035, 0.03))
            k = (co.z * rows / max(rise, 0.1))
            row = math.floor(k)
            jit = (math.sin(math.floor(co.x / 0.35 + (row % 2) * 0.5) * 7.1 + row * 3.3 + seed) * 43758.5) % 1.0
            c = mix(col, coll, 0.25 + 0.5 * jit)
            if k - row < 0.12: c = dark_(c, 0.5)
            c = mix(c, MOSS, max(0.0, fbm(co, 1.5, seed + 9) - 0.15) * 0.7)
            return lin(c)
        paint(s, rp); objs.append(s)
    for x in (-w / 2, w / 2):
        bm = bmesh.new()
        a = bm.verts.new((x, -d / 2, z)); b = bm.verts.new((x, d / 2, z)); c = bm.verts.new((x, 0, z + rise))
        bm.faces.new((a, b, c))
        g = obj_from_bm(bm, "gable"); m = g.modifiers.new("s", "SOLIDIFY"); m.thickness = 0.3; m.offset = 0.0; apply_mods(g)
        tsub(g, 2)
        paint(g, gable_paint or plaster_paint(seed)); objs.append(g)
    ridge = box(w + over * 2 + 0.1, 0.24, 0.2, loc=(0, 0, z + rise + 0.03), name="ridge"); paint(ridge, lambda co, n, o: lin(dark_(col, 0.3))); objs.append(ridge)
    return objs

def tchimney(x, y, z0, h, seed=0):
    c = box(0.75, 0.75, h, loc=(x, y, z0 + h / 2), name="chim"); tsub(c, 2); displace(c, 0.02, 3.0, seed)
    paint(c, masonry_paint((0.32, 0.22, 0.18), (0.14, 0.1, 0.08), seed, 0.2, 0.22, 0.36)); cap = box(0.9, 0.9, 0.1, loc=(x, y, z0 + h), name="ccap"); paint(cap, stone_paint())
    pots = cyl(0.12, 0.1, 0.35, 6, loc=(x, y, z0 + h + 0.05), name="pot"); paint(pots, lambda co, n, o: lin((0.3, 0.17, 0.1)))
    return [c, cap, pots]

def lantern_hang(x, y, z, objs, scale=1.0):
    """small iron lantern hanging from a hook at (x, y, z) (top), glass is 'emit'"""
    s = scale
    top = cyl(0.13 * s, 0.03 * s, 0.1 * s, 6, loc=(x, y, z - 0.12 * s), name="ltop"); paint(top, iron_paint); set_mat(top, "metal"); objs.append(top)
    gl = cyl(0.09 * s, 0.075 * s, 0.24 * s, 6, loc=(x, y, z - 0.36 * s), name="lgl"); paint(gl, lambda co, n, o: lin((1.0, 0.72, 0.36))); set_mat(gl, "emit"); objs.append(gl)
    cg = cyl(0.105 * s, 0.09 * s, 0.26 * s, 6, loc=(x, y, z - 0.37 * s), name="lcg"); m = cg.modifiers.new("w", "WIREFRAME"); m.thickness = 0.015; apply_mods(cg); paint(cg, iron_paint); set_mat(cg, "metal"); objs.append(cg)
    bt = cyl(0.1 * s, 0.1 * s, 0.04 * s, 6, loc=(x, y, z - 0.4 * s), name="lbt"); paint(bt, iron_paint); set_mat(bt, "metal"); objs.append(bt)

# ---------------------------------------------------------------- the dry fountain
def gen_town_fountain(name="town_fountain"):
    objs = []
    sp = masonry_paint((0.5, 0.48, 0.45), (0.24, 0.23, 0.22), 4.0, 0.2, 0.3, 0.7)
    R = 2.4
    for i in range(8):
        a = (i + 0.5) / 8 * math.tau
        L = 2 * R * math.sin(math.pi / 8) + 0.1
        seg = box(L, 0.42, 0.62, name="rim"); tsub(seg, 1)
        place(seg, loc=(math.cos(a) * R, math.sin(a) * R, 0.31), rot=(0, 0, a + math.pi / 2)); paint(seg, sp); objs.append(seg)
        cap = box(L + 0.06, 0.56, 0.1, name="rimcap"); place(cap, loc=(math.cos(a) * R, math.sin(a) * R, 0.66), rot=(0, 0, a + math.pi / 2)); paint(cap, sp); objs.append(cap)
    floor = cyl(R, R, 0.12, 16, loc=(0, 0, 0.05), name="bfloor"); tsub(floor, 2)
    def fp(co, n, o):   # cracked, dry, black tide-ring where water stood a long time ago
        r = math.hypot(co.x, co.y)
        c = mix((0.16, 0.15, 0.13), (0.3, 0.28, 0.25), 0.5 + 0.5 * fbm(co, 2.5, 5))
        if abs(r - 1.9) < 0.12: c = (0.05, 0.05, 0.05)
        if abs(nz(co, 3.0, 11)) < 0.06: c = dark_(c, 0.6)
        return lin(c)
    paint(floor, fp); objs.append(floor)
    col = cyl(0.34, 0.28, 1.7, 10, loc=(0, 0, 0.1), name="col"); paint(col, sp); objs.append(col)
    ring = cyl(0.42, 0.42, 0.14, 10, loc=(0, 0, 0.2), name="colring"); paint(ring, sp); objs.append(ring)
    # upper bowl (lathed)
    bm = bmesh.new()
    prof = [(0.2, 1.62), (0.6, 1.72), (1.05, 1.92), (1.12, 2.02), (1.0, 2.02), (0.6, 1.88), (0.0, 1.86)]
    segn = 16
    rings = [[bm.verts.new((math.cos(i / segn * math.tau) * r, math.sin(i / segn * math.tau) * r, z)) for i in range(segn)] for r, z in prof]
    for a_ in range(len(rings) - 1):
        for i in range(segn):
            bm.faces.new((rings[a_][i], rings[a_][(i + 1) % segn], rings[a_ + 1][(i + 1) % segn], rings[a_ + 1][i]))
    bowl = obj_from_bm(bm, "bowl")
    def bp(co, n, o):
        c = sp(co, n, o)
        if n.z < -0.3: c = lin(mix((0.06, 0.07, 0.07), (0.2, 0.2, 0.19), 0.5 + nz(co, 4, 2)))   # lime and black water stains under the lip
        return c
    paint(bowl, bp); objs.append(bowl)
    # a small hooded figure on top, hands over its face (the town's saint, nobody remembers which)
    body = cyl(0.26, 0.12, 0.9, 10, loc=(0, 0, 1.9), name="statue"); displace(body, 0.02, 5, 3)
    head = uvsphere(0.15, 10, 6, loc=(0, -0.02, 2.88), name="shead"); head.scale = (1, 1.05, 1.15); xform(head)
    hood = cyl(0.19, 0.08, 0.32, 10, loc=(0, 0.02, 2.75), name="hood")
    arms = box(0.32, 0.16, 0.2, loc=(0, -0.13, 2.78), name="arms"); arms.rotation_euler = (0.4, 0, 0); xform(arms)
    for o in (body, head, hood, arms):
        paint(o, stone_paint((0.46, 0.45, 0.42), (0.2, 0.2, 0.2), 4, 6)); objs.append(o)
    # spout lions worn to stumps, dead leaves in the basin
    for i in range(4):
        a = i / 4 * math.tau
        sp_ = cyl(0.07, 0.05, 0.3, 6, name="spout"); place(sp_, loc=(math.cos(a) * 0.32, math.sin(a) * 0.32, 1.2), rot=(0, math.pi / 2 - 0.3, a)); paint(sp_, iron_paint); set_mat(sp_, "metal"); objs.append(sp_)
    rnd = random.Random(5)
    for k in range(26):
        a = rnd.uniform(0, math.tau); r = math.sqrt(rnd.random()) * 1.9
        lf = box(rnd.uniform(0.08, 0.16), rnd.uniform(0.05, 0.1), 0.01, loc=(math.cos(a) * r, math.sin(a) * r, 0.12), name="leaf")
        lf.rotation_euler = (rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3), rnd.uniform(0, 3)); xform(lf)
        paint(lf, lambda co, n, o: lin(mix((0.25, 0.14, 0.06), (0.45, 0.3, 0.12), rnd.random()))); objs.append(lf)
    finish(objs, name, 2600)

# ---------------------------------------------------------------- the clock tower (stuck at ten past three)
def clock_face(objs, seed=0):
    """a clock dial in the xz plane at y=0 facing -y, centred at the origin; hands at 3:10"""
    parts = []
    dial = cyl(1.05, 1.05, 0.08, 24, name="dial"); place(dial, rot=(math.pi / 2, 0, 0))
    def dp(co, n, o):
        r = math.hypot(co.x, co.z)
        c = mix((0.2, 0.18, 0.12), CLOCKFACE, 0.7 + 0.3 * fbm(co, 4, seed))
        if r > 0.92: c = (0.12, 0.11, 0.09)
        return lin(c)
    paint(dial, dp); set_mat(dial, "glow"); parts.append(dial)
    rim = cyl(1.16, 1.16, 0.1, 24, name="drim"); place(rim, loc=(0, 0.05, 0), rot=(math.pi / 2, 0, 0)); paint(rim, lambda co, n, o: lin((0.3, 0.24, 0.12))); set_mat(rim, "metal"); parts.append(rim)
    for i in range(12):
        a = i / 12 * math.tau
        tk = box(0.06 if i % 3 else 0.1, 0.03, 0.2 if i % 3 else 0.28, name="tick")
        place(tk, loc=(math.sin(a) * 0.78, -0.07, math.cos(a) * 0.78), rot=(0, a, 0)); paint(tk, lambda co, n, o: lin((0.04, 0.035, 0.03))); parts.append(tk)
    for ang, L, w in ((math.radians(95.0), 0.5, 0.07), (math.radians(60.0), 0.78, 0.045)):   # hour at 3:10, minute at 10
        hd = box(w, 0.03, L, name="hand")
        hd.data.transform(Matrix.Translation(Vector((0, 0, L / 2 - 0.08))))
        place(hd, loc=(0, -0.1, 0), rot=(0, ang, 0)); paint(hd, lambda co, n, o: lin((0.03, 0.03, 0.03))); set_mat(hd, "metal"); parts.append(hd)
    hub = cyl(0.07, 0.07, 0.06, 8, name="hub"); place(hub, loc=(0, -0.08, 0), rot=(math.pi / 2, 0, 0)); paint(hub, lambda co, n, o: lin((0.3, 0.24, 0.12))); set_mat(hub, "metal"); parts.append(hub)
    objs += parts
    return parts

def gen_town_clock(name="town_clock"):
    objs = []
    S = 4.2; H = 13.0
    mp = masonry_paint(TSTONE, TSTONE_D, 7.0, 0.8, 0.4, 0.7, 0.5)
    shaft = wall(-S / 2, S / 2, -S / 2, S / 2, 0, H, mp, 3, "shaft"); objs.append(shaft)
    plinth = wall(-S / 2 - 0.3, S / 2 + 0.3, -S / 2 - 0.3, S / 2 + 0.3, 0, 1.0, mp, 2, "plinth"); objs.append(plinth)
    for z in (4.6, 9.2, H):
        sc = box(S + 0.36, S + 0.36, 0.26, loc=(0, 0, z), name="course"); paint(sc, stone_paint(TSTONE, TSTONE_D, 3, z)); objs.append(sc)
    for sx in (-1, 1):   # quoins
        for sy in (-1, 1):
            for k in range(int(H / 0.6)):
                q = box(0.5 if k % 2 else 0.32, 0.32 if k % 2 else 0.5, 0.3, loc=(sx * (S / 2 - 0.08), sy * (S / 2 - 0.08), 0.3 + k * 0.6 + 0.15), name="quoin")
                q.location.x += sx * 0.06; q.location.y += sy * 0.06; xform(q)
                paint(q, stone_paint((0.5, 0.48, 0.44), (0.28, 0.27, 0.25), 4, k)); objs.append(q)
    tdo = tdoor(0, -S / 2, 1.2, 2.5, 0.0, 7, arch=True, col=(0.14, 0.1, 0.08)); objs += tdo
    objs += twin(0, -S / 2 - 0.02, 6.8, 0.4, 1.1, 0.0, "dark", 3)
    # belfry stage: four piers and open arches, the bell visible inside
    B0 = H + 0.13; BH = 3.4
    for sx in (-1, 1):
        for sy in (-1, 1):
            pr = wall(sx * S / 2 - (0.0 if sx < 0 else 0.9), sx * S / 2 + (0.9 if sx < 0 else 0.0), sy * S / 2 - (0.0 if sy < 0 else 0.9), sy * S / 2 + (0.9 if sy < 0 else 0.0), B0, B0 + BH, mp, 2, "pier")
            objs.append(pr)
    for i in range(4):
        a = i / 4 * math.tau
        lin_ = box(S, 0.5, 0.55, name="arch"); tsub(lin_, 1)
        for v in lin_.data.vertices:
            if v.co.z < 0 and abs(v.co.x) < S / 2 - 0.5: v.co.z -= 0.35 * (1 - (v.co.x / (S / 2 - 0.5)) ** 2)
        lin_.data.transform(Matrix.Rotation(a, 4, "Z") @ Matrix.Translation(Vector((0, -S / 2 + 0.25, B0 + BH - 0.27)))); paint(lin_, mp); objs.append(lin_)
        louv = box(S - 1.8, 0.06, 1.6, name="louver")
        louv.data.transform(Matrix.Rotation(a, 4, "Z") @ Matrix.Translation(Vector((0, -S / 2 + 0.6, B0 + 1.1)))); paint(louv, lambda co, n, o: lin((0.06, 0.05, 0.045))); objs.append(louv)
    bellp = [(0.08, 2.5), (0.3, 2.42), (0.4, 2.1), (0.46, 1.7), (0.6, 1.45), (0.0, 1.5)]
    bm = bmesh.new(); segn = 14
    rings = [[bm.verts.new((math.cos(i / segn * math.tau) * r, math.sin(i / segn * math.tau) * r, z + B0 + 0.0)) for i in range(segn)] for r, z in bellp]
    for a_ in range(len(rings) - 1):
        for i in range(segn): bm.faces.new((rings[a_][i], rings[a_][(i + 1) % segn], rings[a_ + 1][(i + 1) % segn], rings[a_ + 1][i]))
    bell = obj_from_bm(bm, "bell", "metal"); paint(bell, lambda co, n, o: lin(mix(BRONZE, (0.18, 0.3, 0.24), max(0.0, nz(co, 5, 2))))); objs.append(bell)
    cornice = box(S + 0.6, S + 0.6, 0.3, loc=(0, 0, B0 + BH + 0.15), name="cornice"); paint(cornice, stone_paint(TSTONE, TSTONE_D, 3, 8)); objs.append(cornice)
    rf = cyl(S * 0.78, 0.05, 5.0, 4, loc=(0, 0, B0 + BH + 0.3), name="spire"); rf.rotation_euler = (0, 0, math.pi / 4); xform(rf)
    def sp(co, n, o):
        k = math.floor(co.z / 0.35)
        c = mix(SLATE, SLATE_L, 0.3 + 0.4 * ((math.sin(k * 3.1 + math.floor((co.x + co.y) / 0.4) * 1.7) * 99.0) % 1.0))
        return lin(c)
    tsub(rf, 2); paint(rf, sp); objs.append(rf)
    vane = cyl(0.03, 0.02, 1.4, 4, loc=(0, 0, B0 + BH + 5.2), name="vane"); paint(vane, iron_paint); set_mat(vane, "metal"); objs.append(vane)
    crow = box(0.7, 0.04, 0.2, loc=(0.1, 0, B0 + BH + 6.3), name="crow"); paint(crow, iron_paint); set_mat(crow, "metal"); objs.append(crow)
    # four dials, all stopped at the same ten past three
    for i in range(4):
        a = i / 4 * math.tau
        parts = clock_face([], i)
        for o in parts:
            o.data.transform(Matrix.Rotation(a, 4, "Z") @ Matrix.Translation(Vector((0, -S / 2 - 0.08, 11.0))))
        objs += parts
    finish(objs, name, 5200)

# ---------------------------------------------------------------- St. Aldric's chapel
def lancet_pane(w, h, lit=True, seed=0):
    """pointed-arch window pane in xz at y=0 (bottom at z=0)"""
    bm = bmesh.new()
    pts = [(-w / 2, 0), (w / 2, 0), (w / 2, h - w * 0.75)]
    for k in range(1, 6):
        t = k / 6.0; ang = t * math.pi
        pts.append((math.cos(ang) * w / 2, h - w * 0.75 + math.sin(ang) * w * 0.75))
    pts.append((-w / 2, h - w * 0.75))
    vs = [bm.verts.new((x, 0, z)) for x, z in pts]
    bm.faces.new(vs)
    ob = obj_from_bm(bm, "lancet"); m = ob.modifiers.new("s", "SOLIDIFY"); m.thickness = 0.05; apply_mods(ob)
    def pp(co, n, o):
        if not lit: return lin((0.03, 0.03, 0.04))
        k = (math.floor(co.x / 0.12) + math.floor(co.z / 0.16)) % 3
        return lin(mix((0.65, 0.25, 0.08), (1.0, 0.7, 0.3), 0.4 + 0.3 * k) if (k != 2) else (0.35, 0.12, 0.08))
    paint(ob, pp); set_mat(ob, "glow" if lit else "glass")
    return ob

def gen_town_chapel(name="town_chapel"):
    objs = []
    W, D, H = 8.4, 15.0, 6.2
    mp = masonry_paint(TSTONE, TSTONE_D, 11.0, 0.9, 0.36, 0.66, 0.6)
    y0 = -D / 2
    objs.append(wall(-W / 2, W / 2, y0, D / 2, 0, H, mp, 3, "nave"))
    objs.append(wall(-W / 2 - 0.25, W / 2 + 0.25, y0 - 0.25, D / 2 + 0.25, 0, 0.7, mp, 2, "plinth"))
    objs += slab_roof(D, W, H, 5.0, 0.5, SLATE, SLATE_L, 2, mp, 0.18, 12)
    for o in objs[-3:]: pass
    # the slabs run along x: rotate the nave roof so its ridge runs along y (front to back)
    roof = objs[2:]
    for o in roof:
        xform(o); o.data.transform(Matrix.Rotation(math.pi / 2, 4, "Z"))
    # buttresses and lancets down both long sides
    for side in (-1, 1):
        for k in range(5):
            yy = y0 + 2.3 + k * 2.8
            bt = box(0.7, 0.6, H - 0.6, loc=(side * (W / 2 + 0.3), yy, (H - 0.6) / 2), name="butt"); tsub(bt, 1)
            for v in bt.data.vertices:
                if v.co.z > 0: v.co.x -= side * 0.25 * (v.co.z / ((H - 0.6) / 2))
            xform(bt); paint(bt, mp); objs.append(bt)
            if k < 4:
                ln = lancet_pane(0.8, 2.6, True, k); place(ln, loc=(side * (W / 2 + 0.03), yy + 1.4, 2.2), rot=(0, 0, math.pi / 2)); objs.append(ln)
                surround = lancet_pane(1.05, 2.8, False, k); place(surround, loc=(side * (W / 2 + 0.01), yy + 1.4, 2.1), rot=(0, 0, math.pi / 2))
                paint(surround, stone_paint((0.48, 0.46, 0.43), (0.25, 0.24, 0.22), 3, k)); set_mat(surround, "solid"); objs.append(surround)
    # front tower with the door and the bell chamber
    T = 3.8; TH = 12.0
    ty = y0 - T / 2 + 0.6
    objs.append(wall(-T / 2, T / 2, ty - T / 2, ty + T / 2, 0, TH, mp, 3, "tower"))
    for z in (H, TH - 3.2, TH):
        sc = box(T + 0.3, T + 0.3, 0.24, loc=(0, ty, z), name="course"); paint(sc, stone_paint(TSTONE, TSTONE_D, 3, z)); objs.append(sc)
    objs += tdoor(0, ty - T / 2, 1.6, 3.0, 0.0, 21, arch=True, col=(0.22, 0.08, 0.06))
    arch = lancet_pane(2.1, 3.7, False, 4); place(arch, loc=(0, ty - T / 2 - 0.01, 0.0)); paint(arch, stone_paint((0.5, 0.48, 0.44), (0.26, 0.25, 0.23), 3, 9)); set_mat(arch, "solid"); objs.append(arch)
    rose = cyl(0.9, 0.9, 0.06, 16, name="rose"); place(rose, loc=(0, ty - T / 2 - 0.03, 6.4), rot=(math.pi / 2, 0, 0))
    def rp(co, n, o):
        a = math.atan2(co.z - 6.4, co.x); r = math.hypot(co.x, co.z - 6.4)
        k = (math.floor(a / (math.tau / 8)) + (1 if r > 0.45 else 0)) % 2
        return lin((1.0, 0.62, 0.25) if k else (0.6, 0.15, 0.1))
    paint(rose, rp); set_mat(rose, "glow"); objs.append(rose)
    rring = cyl(1.05, 1.05, 0.08, 16, name="rring"); place(rring, loc=(0, ty - T / 2 - 0.0, 6.4), rot=(math.pi / 2, 0, 0)); paint(rring, stone_paint((0.5, 0.48, 0.44), (0.26, 0.25, 0.23), 3, 9)); objs.append(rring)
    for i in range(4):   # belfry slits
        a = i / 4 * math.tau
        sl = lancet_pane(0.55, 1.8, False, i)
        sl.data.transform(Matrix.Rotation(a, 4, "Z") @ Matrix.Translation(Vector((0, -T / 2 - 0.03, TH - 2.7))))
        sl.location = (0, ty, 0); xform(sl); objs.append(sl)
    sp = cyl(T * 0.74, 0.04, 9.0, 8, loc=(0, ty, TH + 0.1), name="spire"); sp.rotation_euler = (0, 0, math.pi / 8); xform(sp); tsub(sp, 2)
    def spp(co, n, o):
        k = math.floor(co.z / 0.3)
        return lin(mix(SLATE, SLATE_L, 0.3 + 0.4 * ((math.sin(k * 3.1 + math.floor(math.atan2(co.y - ty, co.x) * 8) * 1.7) * 99.0) % 1.0)))
    paint(sp, spp); objs.append(sp)
    for sx in (-1, 1):
        for sy in (-1, 1):
            pn = cyl(0.25, 0.02, 1.6, 4, loc=(sx * (T / 2 - 0.15), ty + sy * (T / 2 - 0.15), TH + 0.1), name="pinn"); paint(pn, stone_paint()); objs.append(pn)
    cr_v = box(0.1, 0.1, 1.2, loc=(0, ty, TH + 9.5), name="cross"); cr_h = box(0.6, 0.1, 0.1, loc=(0, ty, TH + 9.85), name="crossh")
    for o in (cr_v, cr_h): paint(o, iron_paint); set_mat(o, "metal"); objs.append(o)
    # chancel at the back, lower roof, one round window
    objs.append(wall(-W / 2 + 1.2, W / 2 - 1.2, D / 2 - 0.2, D / 2 + 3.4, 0, H - 1.4, mp, 2, "chancel"))
    cr = slab_roof(3.6, W - 2.4, H - 1.4, 2.6, 0.35, SLATE, SLATE_L, 5, mp, 0.14, 8)
    for o in cr: xform(o); o.data.transform(Matrix.Translation(Vector((0, D / 2 + 1.6, 0))) @ Matrix.Rotation(math.pi / 2, 4, "Z"))
    objs += cr
    finish(objs, name, 7000)

# ---------------------------------------------------------------- The Last Lantern (inn)
def timber_frame(objs, x0, x1, y, z0, z1, seed=0, braces=True, step=1.25):
    """posts, rails and braces proud of a plaster wall that runs along x at y (outward -y)"""
    n = max(2, int(round((x1 - x0) / step)))
    for k in range(n + 1):
        x = x0 + (x1 - x0) * k / n
        beam((x, y - 0.04, z0), (x, y - 0.04, z1), 0.18, 0.1, seed + k, objs)
    for z in (z0 + 0.08, z1 - 0.08):
        beam((x0 - 0.08, y - 0.05, z), (x1 + 0.08, y - 0.05, z), 0.2, 0.12, seed, objs)
    if braces:
        for k in (0, n - 1):
            xa = x0 + (x1 - x0) * k / n; xb = x0 + (x1 - x0) * (k + 1) / n
            if k == 0: beam((xa, y - 0.03, z0 + 0.1), (xb, y - 0.03, z1 - 0.1), 0.14, 0.08, seed + 5, objs)
            else: beam((xb, y - 0.03, z0 + 0.1), (xa, y - 0.03, z1 - 0.1), 0.14, 0.08, seed + 6, objs)

def timber_frame_y(objs, y0, y1, x, z0, z1, side, seed=0, step=1.3):
    n = max(2, int(round((y1 - y0) / step)))
    for k in range(n + 1):
        y = y0 + (y1 - y0) * k / n
        beam((x + side * 0.04, y, z0), (x + side * 0.04, y, z1), 0.18, 0.1, seed + k, objs)
    for z in (z0 + 0.08, z1 - 0.08):
        beam((x + side * 0.05, y0, z), (x + side * 0.05, y1, z), 0.2, 0.12, seed, objs)

def gen_town_inn(name="town_inn"):
    objs = []
    W, D = 11.0, 8.0
    H1, H2 = 3.2, 6.3
    jet = 0.5
    mp = masonry_paint(TSTONE, TSTONE_D, 13.0, 0.9)
    pl = plaster_paint(13.0, (0.56, 0.5, 0.4), (0.3, 0.26, 0.21))
    objs.append(wall(-W / 2, W / 2, -D / 2, D / 2, 0, H1, mp, 3, "ground"))
    objs.append(wall(-W / 2 - 0.15, W / 2 + 0.15, -D / 2 - jet, D / 2, H1, H2, pl, 3, "upper"))
    joists = box(W + 0.3, jet + 0.3, 0.25, loc=(0, -D / 2 - jet / 2 + 0.15, H1), name="jetty"); paint(joists, beam_paint(2)); objs.append(joists)
    for k in range(12):
        jx = -W / 2 + 0.4 + k * (W - 0.8) / 11
        j = box(0.14, jet + 0.2, 0.16, loc=(jx, -D / 2 - jet / 2, H1 - 0.18), name="joist"); paint(j, beam_paint(k)); objs.append(j)
    timber_frame(objs, -W / 2 - 0.15, W / 2 + 0.15, -D / 2 - jet, H1 + 0.12, H2, 3, True, 1.4)
    for side in (-1, 1):
        timber_frame_y(objs, -D / 2 - jet, D / 2, side * (W / 2 + 0.15), H1 + 0.12, H2, side, 4)
    objs += slab_roof(W + 0.3, D + jet, H2, 3.6, 0.5, (0.14, 0.12, 0.11), (0.26, 0.21, 0.17), 13, pl, 0.16, 10)
    for o in objs[-3:]: pass
    roof_shift = Vector((0, -jet / 2, 0))
    # (slab_roof builds around y=0; nudge the whole roof to cover the jetty)
    for o in objs[-5:]: xform(o); o.data.transform(Matrix.Translation(roof_shift))
    # ground floor: big lit bay window, door, small windows; upper: two lit, two shuttered
    objs += tdoor(1.2, -D / 2, 1.4, 2.4, 0.0, 31, col=(0.28, 0.14, 0.07))
    objs += twin(-2.6, -D / 2 - 0.02, 1.6, 2.4, 1.3, 0.0, "lit", 1)
    objs += twin(3.9, -D / 2 - 0.02, 1.6, 1.0, 1.1, 0.0, "lit", 2)
    for i, (x, st) in enumerate([(-4.0, "shut"), (-1.4, "lit"), (1.4, "lit"), (4.0, "ajar")]):
        objs += twin(x, -D / 2 - jet - 0.17, H1 + 1.6, 0.9, 1.1, 0.0, st, 10 + i)
    for side in (-1, 1):
        objs += twin(side * (W / 2 + 0.02), 0.5, 1.6, 0.9, 1.0, side * math.pi / 2, "lit" if side < 0 else "shut", 20 + side)
    objs += tchimney(-W / 2 + 1.2, D / 2 - 1.0, 0, H2 + 4.4, 7)
    objs += tchimney(W / 2 - 1.6, 0.6, 0, H2 + 3.9, 8)
    # the sign: an iron bracket with a painted lantern board, and a real lantern under it
    br = box(1.6, 0.06, 0.06, loc=(-0.2 + 2.1, -D / 2 - 0.8, H1 - 0.3), name="sbr"); br.rotation_euler = (0, 0, math.pi / 2); xform(br)
    br.location = (2.7, -D / 2 - 0.8, H1 - 0.35); xform(br); paint(br, iron_paint); set_mat(br, "metal"); objs.append(br)
    sb = box(1.0, 0.06, 0.75, loc=(2.7, -D / 2 - 1.35, H1 - 0.85), name="signb"); sb.rotation_euler = (0, 0, math.pi / 2); xform(sb)
    def sgp(co, n, o):
        r = math.hypot(co.y - (-D / 2 - 1.35), co.z - (H1 - 0.85))
        c = (0.12, 0.08, 0.05)
        if r < 0.22: c = (0.85, 0.6, 0.25)
        elif r < 0.3: c = (0.25, 0.18, 0.08)
        return lin(c)
    paint(sb, sgp); objs.append(sb)
    for zz in (0.0, 0.0):
        pass
    for sy in (-1, 1):
        ch = cyl(0.008, 0.008, 0.18, 3, loc=(2.7, -D / 2 - 1.35 + sy * 0.4, H1 - 0.47), name="chain"); paint(ch, iron_paint); set_mat(ch, "metal"); objs.append(ch)
    lantern_hang(1.2 - 1.1, -D / 2 - 0.35, 2.95, objs, 1.2)
    hook = box(0.04, 0.4, 0.04, loc=(0.1, -D / 2 - 0.18, 2.98), name="hook"); paint(hook, iron_paint); set_mat(hook, "metal"); objs.append(hook)
    # barrels and a bench by the door
    for (bx, by) in ((4.6, -D / 2 - 0.6), (5.1, -D / 2 - 0.4)):
        b = cyl(0.34, 0.34, 0.85, 10, loc=(bx, by, 0), name="barrel"); paint(b, wood_paint((0.3, 0.2, 0.12), (0.12, 0.08, 0.05), 20)); objs.append(b)
        for z in (0.15, 0.7):
            hp = cyl(0.36, 0.36, 0.06, 10, loc=(bx, by, z), name="hoop"); paint(hp, iron_paint); set_mat(hp, "metal"); objs.append(hp)
    finish(objs, name, 7000)

# ---------------------------------------------------------------- mill on the black stream
def gen_town_mill(name="town_mill"):
    objs = []
    W, D, H = 7.5, 8.0, 5.0
    mp = masonry_paint((0.36, 0.35, 0.33), (0.16, 0.16, 0.15), 17.0, 1.0, 0.3, 0.55, 0.4)
    pl = plaster_paint(17.0, (0.46, 0.43, 0.38), (0.24, 0.22, 0.2))
    objs.append(wall(-W / 2, W / 2, -D / 2, D / 2, 0, H, mp, 3, "base"))
    objs.append(wall(-W / 2 + 0.2, W / 2 - 0.2, -D / 2 + 0.2, D / 2 - 0.2, H, H + 3.0, pl, 3, "loft"))
    timber_frame(objs, -W / 2 + 0.2, W / 2 - 0.2, -D / 2 + 0.2, H, H + 3.0, 5, True, 1.2)
    timber_frame(objs, W / 2 - 0.2, -W / 2 + 0.2, D / 2 - 0.2, H, H + 3.0, 6, False, 1.2)
    for side in (-1, 1): timber_frame_y(objs, -D / 2 + 0.2, D / 2 - 0.2, side * (W / 2 - 0.2), H, H + 3.0, side, 7)
    r = slab_roof(D, W, H + 3.0, 3.4, 0.6, (0.13, 0.12, 0.1), (0.24, 0.2, 0.15), 17, pl, 0.16, 10)
    for o in r: xform(o); o.data.transform(Matrix.Rotation(math.pi / 2, 4, "Z"))
    objs += r
    objs += tdoor(-1.0, -D / 2, 1.5, 2.5, 0.0, 41, col=(0.2, 0.14, 0.09))
    objs += twin(1.8, -D / 2 - 0.02, 2.4, 0.8, 0.9, 0.0, "lit", 4)
    objs += twin(0, -D / 2 + 0.03, H + 1.5, 0.8, 0.9, 0.0, "shut", 5)
    # hoist beam under the gable with a rope and a sack
    hb = box(0.2, 1.6, 0.2, loc=(0, -D / 2 - 0.4, H + 3.5), name="hoist"); paint(hb, beam_paint(3)); objs.append(hb)
    rope = cyl(0.02, 0.02, 2.4, 4, loc=(0, -D / 2 - 1.1, H + 1.1), name="rope"); paint(rope, lambda co, n, o: lin((0.48, 0.4, 0.27))); objs.append(rope)
    sack = uvsphere(0.32, 8, 6, loc=(0, -D / 2 - 1.1, H + 0.8), name="sack"); sack.scale = (1, 0.8, 1.3); xform(sack); paint(sack, lambda co, n, o: lin(mix((0.5, 0.45, 0.36), (0.68, 0.64, 0.55), 0.5 + nz(co, 6, 2)))); set_mat(sack, "cloth"); objs.append(sack)
    # the wheel side (+x): axle housing, wooden chute bringing the stream down over the wheel
    ax = cyl(0.3, 0.3, 0.6, 8, name="axhouse"); place(ax, loc=(W / 2 - 0.1, 0.0, 2.6), rot=(0, math.pi / 2, 0)); paint(ax, beam_paint(9)); objs.append(ax)
    for k in range(3):
        ch = box(0.9, 2.2, 0.08, loc=(W / 2 + 1.1, 3.4 + k * 2.1, 5.3 - k * 0.12), name="chute"); paint(ch, wood_paint((0.2, 0.16, 0.1), (0.05, 0.05, 0.04), 18)); objs.append(ch)
        for sx in (-1, 1):
            cw = box(0.06, 2.2, 0.35, loc=(W / 2 + 1.1 + sx * 0.45, 3.4 + k * 2.1, 5.45 - k * 0.12), name="chw"); paint(cw, beam_paint(k)); objs.append(cw)
        lg = box(0.18, 0.18, 5.2 - k * 0.12, loc=(W / 2 + 1.1 + 0.55, 3.4 + k * 2.1, (5.2 - k * 0.12) / 2), name="trestle"); paint(lg, beam_paint(k + 4)); objs.append(lg)
    # millstones leaning by the door
    for (mx, my, rot) in ((-3.0, -D / 2 - 0.5, 0.3), (-2.4, -D / 2 - 0.9, -0.2)):
        ms = cyl(0.62, 0.62, 0.22, 14, name="mstone"); place(ms, loc=(mx, my, 0.62), rot=(math.pi / 2 - 0.25, 0, rot)); displace(ms, 0.015, 4, 2)
        paint(ms, lambda co, n, o: lin(mix((0.3, 0.3, 0.29), (0.5, 0.49, 0.46), 0.5 + nz(co, 5, 4)))); objs.append(ms)
    for k in range(4):
        s2 = uvsphere(0.3, 8, 6, loc=(2.8 + (k % 2) * 0.55, -D / 2 - 0.6 - (k // 2) * 0.5, 0.25 + (k // 2) * 0.0), name="sack"); s2.scale = (1, 0.8, 0.75); xform(s2)
        paint(s2, lambda co, n, o: lin(mix((0.55, 0.5, 0.41), (0.72, 0.68, 0.6), 0.5 + nz(co, 6, k)))); set_mat(s2, "cloth"); objs.append(s2)
    finish(objs, name, 6000)

def gen_town_mill_wheel(name="town_mill_wheel"):
    """origin on the axle, wheel turns about the x axis (Godot: about local X)"""
    objs = []
    R = 2.7; Wd = 1.0
    wp = wood_paint((0.18, 0.13, 0.09), (0.05, 0.045, 0.04), 14, 3)
    def wet(co, n, o):
        c = wp(co, n, o)
        return tuple(v * 0.6 for v in c)
    for sx in (-1, 1):
        rim = cyl(R, R, 0.12, 24, name="rim", cap=False); place(rim, loc=(sx * Wd / 2 - 0.06, 0, 0), rot=(0, math.pi / 2, 0))
        m = rim.modifiers.new("s", "SOLIDIFY"); m.thickness = 0.22; apply_mods(rim); paint(rim, wet); objs.append(rim)
        for k in range(8):
            a = k / 8 * math.tau
            sp = box(0.1, 0.12, R * 2 - 0.2, name="spoke"); place(sp, loc=(sx * Wd / 2, 0, 0), rot=(a, 0, 0)); paint(sp, wet); objs.append(sp)
    hub = cyl(0.36, 0.36, Wd + 0.2, 10, name="hub"); place(hub, loc=(-(Wd + 0.2) / 2, 0, 0), rot=(0, math.pi / 2, 0)); paint(hub, wet); objs.append(hub)
    axle = cyl(0.14, 0.14, Wd + 1.6, 8, name="axle"); place(axle, loc=(-(Wd + 1.6) / 2 - 0.4, 0, 0), rot=(0, math.pi / 2, 0)); paint(axle, iron_paint); set_mat(axle, "metal"); objs.append(axle)
    for k in range(16):
        a = k / 16 * math.tau
        pd = box(Wd + 0.1, 0.06, 0.6, name="paddle")
        place(pd, loc=(0, math.cos(a) * (R - 0.25), math.sin(a) * (R - 0.25)), rot=(a + math.pi / 2, 0, 0))
        def pp(co, n, o, a_=a):
            c = wet(co, n, o)
            return mix(c, (0.02, 0.03, 0.03), 0.3)   # slime
        paint(pd, pp); objs.append(pd)
    finish(objs, name, 2200)

# ---------------------------------------------------------------- the schoolhouse
def gen_town_school(name="town_school"):
    objs = []
    W, D, H = 10.0, 6.5, 3.8
    pl = plaster_paint(23.0, (0.5, 0.46, 0.38), (0.27, 0.24, 0.2))
    mp = masonry_paint(TSTONE, TSTONE_D, 23.0)
    objs.append(wall(-W / 2, W / 2, -D / 2, D / 2, 0.6, H, pl, 3, "walls"))
    objs.append(wall(-W / 2 - 0.1, W / 2 + 0.1, -D / 2 - 0.1, D / 2 + 0.1, 0, 0.6, mp, 2, "plinth"))
    timber_frame(objs, -W / 2, W / 2, -D / 2, 0.6, H, 23, False, 1.65)
    objs += slab_roof(W, D, H, 2.8, 0.5, (0.17, 0.15, 0.14), (0.28, 0.24, 0.2), 23, pl, 0.14, 9)
    for i, x in enumerate((-3.6, -1.9, 1.9, 3.6)):
        objs += twin(x, -D / 2 - 0.02, 2.2, 0.8, 1.7, 0.0, "lit" if i == 2 else "dark", 30 + i)
    objs += tdoor(0, -D / 2, 1.3, 2.4, 0.0, 51, col=(0.16, 0.2, 0.22))
    # porch hood on brackets
    ph = box(2.4, 1.2, 0.08, loc=(0, -D / 2 - 0.6, 3.05), name="hood"); ph.rotation_euler = (-0.25, 0, 0); xform(ph); paint(ph, lambda co, n, o: lin((0.15, 0.13, 0.12))); objs.append(ph)
    for sx in (-1, 1):
        bk = box(0.1, 0.8, 0.1, loc=(sx * 1.05, -D / 2 - 0.4, 2.75), name="bracket"); bk.rotation_euler = (0.7, 0, 0); xform(bk); paint(bk, beam_paint(sx)); objs.append(bk)
    # bell cupola on the ridge
    cz = H + 2.8
    for sx in (-1, 1):
        for sy in (-1, 1):
            pst = box(0.12, 0.12, 1.1, loc=(sx * 0.45, sy * 0.45, cz + 0.4), name="cpost"); paint(pst, beam_paint()); objs.append(pst)
    cb = box(1.2, 1.2, 0.4, loc=(0, 0, cz), name="cbase"); paint(cb, pl); objs.append(cb)
    croof = cyl(0.95, 0.04, 0.9, 4, loc=(0, 0, cz + 0.95), name="croof"); croof.rotation_euler = (0, 0, math.pi / 4); xform(croof); paint(croof, lambda co, n, o: lin((0.17, 0.15, 0.14))); objs.append(croof)
    bl = cyl(0.12, 0.26, 0.35, 10, loc=(0, 0, cz + 0.35), name="sbell"); paint(bl, lambda co, n, o: lin(BRONZE)); set_mat(bl, "metal"); objs.append(bl)
    # a blackboard nailed by the door with a chalk tally on it
    bb = box(1.0, 0.05, 0.7, loc=(-1.25, -D / 2 - 0.08, 1.55), name="board")
    def bbp(co, n, o):
        if n.y < -0.5 and abs((co.x * 14) % 1.0) < 0.15 and 1.35 < co.z < 1.75 and co.x < -0.95: return lin((0.8, 0.8, 0.75))
        return lin((0.06, 0.08, 0.07))
    tsub(bb, 3); paint(bb, bbp); objs.append(bb)
    objs += tchimney(W / 2 - 1.0, 1.2, 0, H + 3.2, 9)
    finish(objs, name, 4500)

# ---------------------------------------------------------------- shuttered houses
def gen_town_house(name, seed, W=6.4, D=7.0, H1=2.9, H2=6.0, roof=(0.15, 0.13, 0.12), roofl=(0.26, 0.22, 0.18), lit=(1, 0, 0, 1)):
    rnd = random.Random(seed)
    objs = []
    mp = masonry_paint(TSTONE, TSTONE_D, seed)
    pl = plaster_paint(seed, mix(PLASTER, (rnd.random() * 0.6, 0.45, 0.4), 0.25), PLASTER_D)
    objs.append(wall(-W / 2, W / 2, -D / 2, D / 2, 0, H1, mp, 3, "ground"))
    objs.append(wall(-W / 2 - 0.1, W / 2 + 0.1, -D / 2 - 0.35, D / 2, H1, H2, pl, 3, "upper"))
    jt = box(W + 0.2, 0.55, 0.2, loc=(0, -D / 2 - 0.15, H1), name="jetty"); paint(jt, beam_paint(seed)); objs.append(jt)
    timber_frame(objs, -W / 2 - 0.1, W / 2 + 0.1, -D / 2 - 0.35, H1 + 0.1, H2, seed, rnd.random() < 0.6, 1.3)
    for side in (-1, 1): timber_frame_y(objs, -D / 2 - 0.35, D / 2, side * (W / 2 + 0.1), H1 + 0.1, H2, side, seed + 3)
    r = slab_roof(D + 0.35, W + 0.2, H2, 2.8 + rnd.uniform(-0.2, 0.7), 0.45, roof, roofl, seed, pl, 0.15, 9)   # gable to the street
    for o in r: xform(o); o.data.transform(Matrix.Translation(Vector((0, -0.17, 0))) @ Matrix.Rotation(math.pi / 2, 4, "Z"))
    objs += r
    # every door shut; shutters closed with light behind them; one window always lit
    dx = rnd.choice((-1.6, 1.6))
    objs += tdoor(dx, -D / 2, 1.2, 2.3, 0.0, seed, col=rnd.choice(((0.22, 0.1, 0.07), (0.12, 0.15, 0.16), (0.18, 0.16, 0.1))))
    states = ["shut" if l else "dark" for l in lit]
    objs += twin(-dx, -D / 2 - 0.02, 1.6, 1.0, 1.1, 0.0, states[0], seed + 1)
    objs += twin(-1.5, -D / 2 - 0.37, H1 + 1.5, 0.9, 1.1, 0.0, states[1] if states[1] != "dark" else "dark", seed + 2)
    objs += twin(1.5, -D / 2 - 0.37, H1 + 1.5, 0.9, 1.1, 0.0, "lit" if lit[2] else "shut", seed + 3)
    objs += twin(0, -D / 2 - 0.53, H2 + 1.0, 0.6, 0.7, 0.0, "lit" if lit[3] else "dark", seed + 4)   # attic light in the gable
    objs += tchimney(rnd.choice((-1, 1)) * (W / 2 - 1.0), D / 2 - 1.2, 0, H2 + 3.6, seed)
    # a wreath of dried wheat and a rusted number plate
    wr = cyl(0.22, 0.22, 0.06, 10, name="wreath", cap=False); place(wr, loc=(dx, -D / 2 - 0.12, 2.0), rot=(math.pi / 2, 0, 0))
    m = wr.modifiers.new("s", "SOLIDIFY"); m.thickness = 0.08; apply_mods(wr); paint(wr, lambda co, n, o: lin((0.45, 0.36, 0.16))); objs.append(wr)
    finish(objs, name, 4200)

# ---------------------------------------------------------------- street furniture
def gen_town_stall(name="town_stall", seed=61):
    rnd = random.Random(seed)
    objs = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            p_ = box(0.1, 0.1, 2.5 if sy < 0 else 2.1, loc=(sx * 1.3, sy * 0.7, (2.5 if sy < 0 else 2.1) / 2), name="post"); paint(p_, beam_paint(sx + sy)); objs.append(p_)
    ct = box(2.7, 1.2, 0.12, loc=(0, -0.1, 0.95), name="counter"); paint(ct, wood_paint((0.32, 0.23, 0.14), (0.13, 0.09, 0.06), 16)); objs.append(ct)
    fr = box(2.7, 0.06, 0.85, loc=(0, -0.7, 0.5), name="front"); paint(fr, wood_paint((0.28, 0.2, 0.12), (0.1, 0.07, 0.05), 14)); objs.append(fr)
    aw = box(3.0, 1.8, 0.03, loc=(0, -0.05, 2.35), name="awning"); aw.rotation_euler = (-0.24, 0, 0); xform(aw); tsub(aw, 2)
    for v in aw.data.vertices: v.co.z -= 0.08 * math.sin((v.co.x + 1.5) / 3.0 * math.pi * 3) ** 2
    cols = rnd.choice((((0.42, 0.16, 0.12), (0.62, 0.56, 0.46)), ((0.2, 0.26, 0.3), (0.6, 0.56, 0.48)), ((0.3, 0.3, 0.18), (0.55, 0.5, 0.4))))
    paint(aw, lambda co, n, o: lin(mix(cols[0] if (math.floor(co.x / 0.38) % 2) else cols[1], (0.12, 0.1, 0.09), 0.35 + 0.3 * nz(co, 3, seed)))); set_mat(aw, "cloth"); objs.append(aw)
    for k in range(rnd.randint(3, 5)):   # baskets of something that was fruit once
        bx = -1.0 + k * 0.52
        bk = cyl(0.2, 0.16, 0.18, 8, loc=(bx, -0.2, 1.01), name="basket"); paint(bk, lambda co, n, o: lin((0.36, 0.27, 0.15))); objs.append(bk)
        fr2 = uvsphere(0.18, 8, 4, loc=(bx, -0.2, 1.16), name="fruit"); fr2.scale = (1, 1, 0.45); xform(fr2)
        c_ = rnd.choice(((0.2, 0.18, 0.12), (0.28, 0.12, 0.1), (0.24, 0.24, 0.16)))
        paint(fr2, lambda co, n, o, c__=c_: lin(mix(c__, (0.06, 0.05, 0.04), 0.4 + 0.4 * nz(co, 12, 1)))); objs.append(fr2)
    for k in range(2):
        cr = box(0.5, 0.4, 0.4, loc=(1.6 + k * 0.1, 0.5 - k * 0.5, 0.2), name="crate"); cr.rotation_euler = (0, 0, rnd.uniform(-0.3, 0.3)); xform(cr); paint(cr, wood_paint()); objs.append(cr)
    finish(objs, name, 1400)

def gen_town_bench(name="town_bench"):
    objs = []
    for k in range(3):
        sl = box(1.8, 0.12, 0.04, loc=(0, -0.15 + k * 0.14, 0.46), name="slat"); paint(sl, wood_paint((0.3, 0.22, 0.14), (0.1, 0.07, 0.05), 20, k)); objs.append(sl)
    for k in range(2):
        bk = box(1.8, 0.04, 0.12, loc=(0, 0.2, 0.62 + k * 0.18), name="back"); bk.rotation_euler = (0.15, 0, 0); xform(bk); paint(bk, wood_paint((0.3, 0.22, 0.14), (0.1, 0.07, 0.05), 20, k + 3)); objs.append(bk)
    for sx in (-0.75, 0.75):
        lg = box(0.06, 0.5, 0.46, loc=(sx, 0.0, 0.23), name="leg"); paint(lg, iron_paint); set_mat(lg, "metal"); objs.append(lg)
        st = box(0.05, 0.05, 0.85, loc=(sx, 0.22, 0.45), name="upr"); st.rotation_euler = (0.15, 0, 0); xform(st); paint(st, iron_paint); set_mat(st, "metal"); objs.append(st)
    finish(objs, name, 400)

def gen_town_washline(name="town_washline", seed=71):
    """two T-posts 5 m apart along x with a sagging line and pale sheets (cloth sways in the wind shader)"""
    rnd = random.Random(seed)
    objs = []
    for sx in (-2.6, 2.6):
        p_ = box(0.1, 0.1, 2.5, loc=(sx, 0, 1.25), name="post"); paint(p_, beam_paint(sx)); objs.append(p_)
        t_ = box(0.08, 0.7, 0.08, loc=(sx, 0, 2.4), name="tee"); paint(t_, beam_paint(sx + 1)); objs.append(t_)
    for sy in (-0.3, 0.3):
        for k in range(10):
            x0 = -2.6 + k * 0.52; x1 = x0 + 0.52
            z0 = 2.35 - 0.35 * math.sin(math.pi * (x0 + 2.6) / 5.2); z1 = 2.35 - 0.35 * math.sin(math.pi * (x1 + 2.6) / 5.2)
            beam((x0, sy, z0), (x1, sy, z1), 0.015, 0.015, 0, objs)
    x = -2.2
    while x < 1.9:
        w = rnd.uniform(0.6, 1.0); h = rnd.uniform(0.7, 1.3)
        sy = rnd.choice((-0.3, 0.3))
        zt = 2.35 - 0.35 * math.sin(math.pi * (x + w / 2 + 2.6) / 5.2)
        sh = box(w, 0.02, h, loc=(x + w / 2, sy, zt - h / 2), name="sheet"); tsub(sh, 2)
        for v in sh.data.vertices: v.co.y += math.sin(v.co.x * 6 + seed) * 0.04 * (0.5 - v.co.z / h)
        c_ = rnd.choice(((0.74, 0.72, 0.66), (0.62, 0.6, 0.55), (0.5, 0.42, 0.36), (0.32, 0.34, 0.38)))
        paint(sh, lambda co, n, o, c__=c_: lin(mix(c__, (0.25, 0.24, 0.22), max(0.0, nz(co, 4, seed)) * 0.6))); set_mat(sh, "cloth"); objs.append(sh)
        x += w + rnd.uniform(0.1, 0.35)
    finish(objs, name, 900)

def gen_town_arch(name="town_arch"):
    """the town gate: two stone pillars, an iron arch with a blank board (the name is lettered in code) and a hanging lantern. Spans x -2.6..2.6"""
    objs = []
    mp = masonry_paint(TSTONE, TSTONE_D, 81.0, 0.8, 0.32, 0.5)
    for sx in (-1, 1):
        objs.append(wall(sx * 2.6 - 0.4, sx * 2.6 + 0.4, -0.4, 0.4, 0, 3.4, mp, 2, "pier"))
        cap = box(0.95, 0.95, 0.2, loc=(sx * 2.6, 0, 3.5), name="cap"); paint(cap, stone_paint(TSTONE, TSTONE_D, 3, sx)); objs.append(cap)
        ball = uvsphere(0.26, 10, 6, loc=(sx * 2.6, 0, 3.85), name="ball"); paint(ball, stone_paint(TSTONE, TSTONE_D, 3, sx + 2)); objs.append(ball)
    for k in range(16):   # iron arch
        a0 = math.pi * k / 16; a1 = math.pi * (k + 1) / 16
        p0 = (math.cos(a0) * 2.4, 0, 3.4 + math.sin(a0) * 1.3); p1 = (math.cos(a1) * 2.4, 0, 3.4 + math.sin(a1) * 1.3)
        b_ = beam(p0, p1, 0.08, 0.08, 0)
        paint(b_, iron_paint); set_mat(b_, "metal"); objs.append(b_)
    for k in range(5):   # scrolls between the arch and the board
        x = -1.6 + k * 0.8
        s_ = beam((x, 0, 3.6), (x * 0.9, 0, 3.4 + math.sqrt(max(0.0, 1 - (x / 2.4) ** 2)) * 1.3), 0.04, 0.04, 0)
        paint(s_, iron_paint); set_mat(s_, "metal"); objs.append(s_)
    bd = box(3.2, 0.08, 0.55, loc=(0, 0, 3.55), name="board")
    paint(bd, lambda co, n, o: lin(mix((0.16, 0.12, 0.08), (0.3, 0.24, 0.16), 0.5 + nz(co, 8, 3)))); objs.append(bd)
    lantern_hang(0, 0, 3.27, objs, 1.25)
    for sx in (-1, 1):   # gate leaves of iron bars, thrown open and never shut again
        for k in range(7):
            x = sx * (2.2 - k * 0.3)
            bar = box(0.04, 0.04, 2.6, loc=(0, 0, 1.4), name="bar")
            bar.location = (sx * 2.15 - sx * math.cos(1.25) * k * 0.3, -math.sin(1.25) * k * 0.3, 1.4); xform(bar)
            paint(bar, iron_paint); set_mat(bar, "metal"); objs.append(bar)
        for z in (0.3, 2.5):
            r_ = beam((sx * 2.15, 0, z), (sx * 2.15 - sx * math.cos(1.25) * 1.9, -math.sin(1.25) * 1.9, z), 0.05, 0.05, 0)
            paint(r_, iron_paint); set_mat(r_, "metal"); objs.append(r_)
    finish(objs, name, 1800)

def gen_town_grave_cross(name="town_grave_cross", seed=91):
    objs = []
    v = box(0.2, 0.16, 1.6, loc=(0, 0, 0.8), name="cv", bevel=0.02)
    h = box(0.9, 0.16, 0.2, loc=(0, 0, 1.18), name="ch", bevel=0.02)
    ring = cyl(0.34, 0.34, 0.12, 16, name="ring", cap=False); place(ring, loc=(0, 0.06, 1.18), rot=(math.pi / 2, 0, 0))
    m = ring.modifiers.new("s", "SOLIDIFY"); m.thickness = 0.06; apply_mods(ring)
    base = box(0.6, 0.45, 0.25, loc=(0, 0, 0.12), name="cb", bevel=0.02)
    for o in (v, h, ring, base):
        displace(o, 0.015, 5.0, seed); o.rotation_euler = (0.08, -0.12, 0); xform(o)
        paint(o, stone_paint((0.42, 0.42, 0.4), (0.15, 0.16, 0.15), 3.0, seed)); objs.append(o)
    finish(objs, name, 900)

def gen_town_grave_fence(name="town_grave_fence"):
    """a 3 m run of iron railings with spear tips, along x"""
    objs = []
    for k in range(13):
        x = -1.5 + k * 0.25
        b = box(0.03, 0.03, 1.25, loc=(x, 0, 0.62), name="bar"); paint(b, iron_paint); set_mat(b, "metal"); objs.append(b)
        t = cyl(0.04, 0.0, 0.12, 4, loc=(x, 0, 1.25), name="tip"); paint(t, iron_paint); set_mat(t, "metal"); objs.append(t)
    for z in (0.18, 1.05):
        r = box(3.05, 0.04, 0.05, loc=(0, 0, z), name="rail"); paint(r, iron_paint); set_mat(r, "metal"); objs.append(r)
    for sx in (-1.55, 1.55):
        p_ = box(0.1, 0.1, 1.4, loc=(sx, 0, 0.7), name="post"); paint(p_, iron_paint); set_mat(p_, "metal"); objs.append(p_)
        f_ = uvsphere(0.07, 6, 4, loc=(sx, 0, 1.45), name="fin"); paint(f_, iron_paint); set_mat(f_, "metal"); objs.append(f_)
    finish(objs, name, 500)

def gen_town_signpost(name="town_signpost"):
    """the refuge end of the Town Road: a leaning post with an arm pointing along +x (lettered in code)"""
    objs = []
    p_ = cyl(0.1, 0.08, 3.0, 6, name="post"); place(p_, rot=(0.0, 0.05, 0)); displace(p_, 0.02, 3, 2); paint(p_, bark_paint(moss=0.3)); objs.append(p_)
    arm = box(1.5, 0.06, 0.32, loc=(0.6, 0, 2.45), name="arm")
    for v in arm.data.vertices:
        if v.co.x > 0.6: v.co.z *= 0.35   # pointed end
    xform(arm); paint(arm, lambda co, n, o: lin(mix((0.38, 0.32, 0.24), (0.24, 0.2, 0.15), 0.5 + nz(co, 8, 2)))); objs.append(arm)
    lantern_hang(-0.05, -0.25, 2.1, objs, 1.0)
    h_ = box(0.04, 0.3, 0.04, loc=(-0.05, -0.13, 2.12), name="hook"); paint(h_, iron_paint); set_mat(h_, "metal"); objs.append(h_)
    finish(objs, name, 700)

def gen_town_bridge(name="town_bridge"):
    """a plank footbridge 6 m long along x, 1.8 m wide, rails both sides"""
    objs = []
    for k in range(18):
        x = -3.0 + k * 0.34 + 0.17
        z = 0.5 + 0.25 * math.sin(math.pi * (x + 3.0) / 6.0)
        pl = box(0.3, 1.8, 0.08, loc=(x, 0, z), name="plank"); pl.rotation_euler = (0, -math.cos(math.pi * (x + 3) / 6) * 0.25, 0); xform(pl)
        paint(pl, wood_paint((0.26, 0.2, 0.13), (0.09, 0.07, 0.05), 20, k)); objs.append(pl)
    for sy in (-0.85, 0.85):
        for k in range(4):
            x = -2.8 + k * 1.87
            z = 0.5 + 0.25 * math.sin(math.pi * (x + 3.0) / 6.0)
            p_ = box(0.1, 0.1, 1.0 + z, loc=(x, sy, (1.0 + z) / 2), name="post"); paint(p_, beam_paint(k)); objs.append(p_)
        for k in range(6):
            x0 = -3.0 + k; x1 = x0 + 1.0
            z0 = 1.45 + 0.25 * math.sin(math.pi * k / 6); z1 = 1.45 + 0.25 * math.sin(math.pi * (k + 1) / 6)
            beam((x0, sy, z0), (x1, sy, z1), 0.08, 0.08, k, objs)
    finish(objs, name, 1200)

def gen_town_candles(name="town_candles"):
    """the chapel's candle rack: an iron stand with twelve sockets (flames are added in code), ~1.6 m wide"""
    objs = []
    for sx in (-0.75, 0.75):
        lg = box(0.05, 0.5, 0.05, loc=(sx, 0, 0.02), name="foot"); paint(lg, iron_paint); set_mat(lg, "metal"); objs.append(lg)
        st = box(0.04, 0.04, 1.0, loc=(sx, 0, 0.5), name="leg"); paint(st, iron_paint); set_mat(st, "metal"); objs.append(st)
    tr = box(1.7, 0.3, 0.04, loc=(0, 0, 1.0), name="tray"); paint(tr, iron_paint); set_mat(tr, "metal"); objs.append(tr)
    for i in range(12):
        x = -0.77 + i * 0.14
        c = cyl(0.025, 0.025, 0.2 + 0.08 * math.sin(i * 2.3) ** 2, 6, loc=(x, 0, 1.02), name="candle"); paint(c, lambda co, n, o: lin((0.86, 0.82, 0.7))); set_mat(c, "wax"); objs.append(c)
        drip = cyl(0.035, 0.03, 0.04, 6, loc=(x, 0, 1.02), name="drip"); paint(drip, lambda co, n, o: lin((0.8, 0.76, 0.62))); set_mat(drip, "wax"); objs.append(drip)
    finish(objs, name, 900)

def gen_palisade_gate_open(name="palisade_gate_open"):
    """the east gate standing open by day (leaves swung inward, -y), same frame as palisade_gate"""
    rnd = random.Random(77)
    objs = []
    gp = gouge_paint(wood_paint(LOG, LOG_D, 3.0, 8), 3, 0.0)
    for sx in (-1, 1):
        p_ = cyl(0.27, 0.24, 4.4, 8, loc=(sx * 2.0, 0, -0.2), name="post"); displace(p_, 0.03, 2.0, sx + 3); paint(p_, gp); objs.append(p_)
        tip = cyl(0.25, 0.0, 0.5, 8, loc=(sx * 2.0, 0, 4.2), name="ptip"); paint(tip, gp); objs.append(tip)
        cup = cyl(0.05, 0.1, 0.14, 8, loc=(sx * 1.95, -0.34, 3.1), name="cup"); paint(cup, iron_paint); set_mat(cup, "metal"); objs.append(cup)
        arm = box(0.05, 0.3, 0.05, loc=(sx * 1.95, -0.2, 3.05), name="arm"); paint(arm, iron_paint); set_mat(arm, "metal"); objs.append(arm)
        pitch = uvsphere(0.07, 6, 4, loc=(sx * 1.95, -0.34, 3.27), name="pitch"); paint(pitch, lambda co, n, o: lin((0.06, 0.04, 0.03))); objs.append(pitch)
    lt = box(4.9, 0.36, 0.34, loc=(0, 0, 3.85), name="lintel"); displace(lt, 0.02, 3.0, 2); paint(lt, gp); objs.append(lt)
    for sx in (-1, 1):
        rf = box(2.7, 0.9, 0.07, loc=(sx * 1.2, 0, 4.25), name="roof"); rf.rotation_euler = (0, sx * 0.32, 0); xform(rf); paint(rf, lambda co, n, o: lin(mix((0.1, 0.09, 0.08), (0.2, 0.17, 0.14), 0.5 + nz(co, 6, 1)))); objs.append(rf)
    sg = box(1.3, 0.05, 0.42, loc=(0, 0.21, 3.5), name="sign")
    def signp(co, n, o):
        if n.y > 0.5 and 3.38 < co.z < 3.62 and (math.floor((co.x + 0.6) / 0.1) % 2 == 0) and abs(co.x) < 0.55: return lin((0.08, 0.05, 0.04))
        return lin(mix((0.55, 0.5, 0.42), (0.38, 0.33, 0.27), 0.5 + nz(co, 9, 3)))
    paint(sg, signp); objs.append(sg)
    gate_leaf(-1.75, 0.0, 3.2, rnd, objs, swing=-1.35, hinge=-1.75)
    gate_leaf(0.0, 1.75, 3.2, rnd, objs, swing=1.35, hinge=1.75)
    bar = box(3.9, 0.16, 0.2, loc=(2.05, -1.2, 0.1), name="bar"); bar.rotation_euler = (0, 0, math.pi / 2 - 0.1); xform(bar); paint(bar, wood_paint((0.3, 0.2, 0.12), (0.1, 0.07, 0.04), 8)); objs.append(bar)
    finish(objs, name, 2600)

EXTRA += [gen_town_fountain, gen_town_clock, gen_town_chapel, gen_town_inn, gen_town_mill, gen_town_mill_wheel, gen_town_school,
          lambda: gen_town_house("town_house_0", 101, lit=(1, 0, 1, 0)),
          lambda: gen_town_house("town_house_1", 102, 5.6, 7.5, 3.0, 6.4, (0.13, 0.14, 0.16), (0.22, 0.23, 0.26), (0, 1, 0, 1)),
          lambda: gen_town_house("town_house_2", 103, 7.2, 6.6, 2.8, 5.6, (0.17, 0.12, 0.1), (0.3, 0.2, 0.15), (1, 1, 0, 0)),
          gen_town_stall, lambda: gen_town_stall("town_stall_1", 62), gen_town_bench, gen_town_washline, gen_town_arch,
          gen_town_grave_cross, gen_town_grave_fence, gen_town_signpost, gen_town_bridge, gen_town_candles, gen_palisade_gate_open]


# ================================================================== v0.8 Deeper Woods: the Orchard of Hands, the Drowned Mill
HANDSKIN = (0.86, 0.80, 0.72)
HANDSKIN_D = (0.46, 0.40, 0.36)
NAIL = (0.55, 0.44, 0.40)
OBARK = (0.66, 0.64, 0.58)     # pale orchard bark (bleached, like old bone)
OBARK_D = (0.34, 0.32, 0.29)
OLEAF = (0.30, 0.33, 0.20)
OLEAF_T = (0.50, 0.50, 0.30)

def hand_paint(seed=0.0, dirt=0.25):
    def f(co, n, o):
        c = mix(HANDSKIN_D, HANDSKIN, 0.55 + 0.45 * nz(co, 24, seed))
        c = mix(c, (0.62, 0.42, 0.40), max(0.0, nz(co, 9, seed + 3)) * 0.45)    # blotched, bruised
        c = mix(c, (0.16, 0.12, 0.09), max(0.0, nz(co, 6, seed + 7)) * dirt)    # soil
        return lin(c)
    return f

def fist(at, s=1.0, rot=(0, 0, 0), seed=0, hang=True, name="fist"):
    """a small clenched hand, knuckles forward (-y), wrist up (+z) when hanging: ~90 tris"""
    rnd = random.Random(seed)
    objs = []
    hp = hand_paint(seed)
    palm = uvsphere(0.05, 7, 4, name="palm"); palm.scale = (1.0, 0.75, 1.15); xform(palm); objs.append(palm)
    for k in range(4):   # curled fingers: a row of knuckle rolls
        x = (k - 1.5) * 0.024
        fk = cyl(0.016, 0.014, 0.05, 5, name="fing"); place(fk, loc=(x, -0.05, -0.02 + abs(k - 1.5) * 0.004), rot=(math.pi / 2 + 0.3, 0, 0)); objs.append(fk)
    th = cyl(0.015, 0.012, 0.05, 5, name="thumb"); place(th, loc=(0.045, -0.025, -0.01), rot=(0.5, -1.1, 0)); objs.append(th)
    if hang:
        wr = cyl(0.03, 0.012, 0.11, 5, name="stalk"); place(wr, loc=(0, 0.005, 0.045)); objs.append(wr)
    ob = objs[0]
    for o in objs[1:]: pass
    for o in objs:
        paint(o, hp); set_mat(o, "flesh")
    sx = s * rnd.uniform(0.85, 1.15)
    for o in objs:
        o.location = Vector(o.location); 
        o.data.transform(Matrix.Diagonal((sx, sx, sx, 1.0)))
        o.data.transform(Euler(rot).to_matrix().to_4x4())
        o.data.transform(Matrix.Translation(Vector(at)))
    return objs

def open_hand(at, s=1.0, rot=(0, 0, 0), seed=0, arm=0.6, splay=1.0, name="ohand"):
    """an open grasping hand on a forearm rising from the soil (+z), palm facing -y: ~300 tris"""
    rnd = random.Random(seed)
    hp = hand_paint(seed, 0.45)
    objs = []
    fa = cyl(0.055, 0.04, arm, 7, loc=(0, 0, -0.05), name="forearm"); displace(fa, 0.008, 9.0, seed); objs.append(fa)
    palm = uvsphere(0.06, 8, 5, loc=(0, 0, arm + 0.02), name="palm"); palm.scale = (1.0, 0.45, 1.1); xform(palm); objs.append(palm)
    for k in range(4):
        x = (k - 1.5) * 0.026 * splay
        L = 0.085 - abs(k - 1.3) * 0.012
        base = Vector((x, 0, arm + 0.075))
        bend = 0.35 + rnd.uniform(0, 0.35)
        a1 = cyl(0.012, 0.011, L * 0.55, 5, name="f1"); place(a1, loc=base, rot=(-bend * 0.4, (k - 1.5) * 0.15 * splay, 0)); objs.append(a1)
        tip0 = base + Euler((-bend * 0.4, (k - 1.5) * 0.15 * splay, 0)).to_matrix() @ Vector((0, 0, L * 0.55))
        a2 = cyl(0.011, 0.008, L * 0.5, 5, name="f2"); place(a2, loc=tip0, rot=(-bend * 1.2, (k - 1.5) * 0.15 * splay, 0)); objs.append(a2)
        tip1 = tip0 + Euler((-bend * 1.2, (k - 1.5) * 0.15 * splay, 0)).to_matrix() @ Vector((0, 0, L * 0.5))
        nl = uvsphere(0.0085, 5, 3, loc=tip1, name="nail"); objs.append(nl)
    th = cyl(0.014, 0.009, 0.07, 5, name="thumb"); place(th, loc=(0.05, -0.01, arm + 0.0), rot=(-0.5, 0.9, 0)); objs.append(th)
    for o in objs:
        paint(o, hp if o.name[:4] != "nail" else (lambda co, n, ob: lin(NAIL))); set_mat(o, "flesh")
    for o in objs:
        o.data.transform(Matrix.Translation(Vector(o.location))); o.location = (0, 0, 0)
        o.data.transform(Matrix.Diagonal((s, s, s, 1.0)))
        o.data.transform(Euler(rot).to_matrix().to_4x4())
        o.data.transform(Matrix.Translation(Vector(at)))
    return objs

def gen_orchard_tree(name, seed, h=4.6, spread=2.6, fruit=14):
    """a pale, pruned-to-death fruit tree: short bent trunk, wide low crown of crooked limbs, sparse sick leaves,
    and small clenched hands hanging where the apples should be"""
    rnd = random.Random(seed)
    nodes = [Vector((0, 0, -0.3)), Vector((0, 0, 0.4))]; edges = [(0, 1)]; radii = [0.34, 0.26]
    tips = []
    lean = Vector((rnd.uniform(-0.25, 0.25), rnd.uniform(-0.25, 0.25), 1)).normalized()
    top = Vector((0, 0, 0.4)) + lean * h * 0.42
    nodes.append(top); radii.append(0.2); edges.append((1, 2))
    nl = 3 + rnd.randint(0, 1)
    for i in range(nl + 1):
        a = i / (nl + 1) * math.tau + rnd.uniform(-0.3, 0.3)
        d = Vector((math.cos(a), math.sin(a), rnd.uniform(0.55, 0.9))).normalized()
        cur = 2; pos = top.copy(); r = 0.13
        for sgi in range(3):
            d = (d + Vector((rnd.uniform(-.5, .5), rnd.uniform(-.5, .5), rnd.uniform(-.35, .1)))).normalized()
            d.z = max(d.z, -0.1) if sgi < 2 else d.z
            pos = pos + d * (spread * rnd.uniform(0.34, 0.46))
            r *= 0.7
            nodes.append(pos.copy()); radii.append(max(r, 0.025)); edges.append((cur, len(nodes) - 1)); cur = len(nodes) - 1
            if sgi >= 1 and rnd.random() < 0.7:   # twigs off the outer limb
                tw = pos + Vector((rnd.uniform(-.6, .6), rnd.uniform(-.6, .6), rnd.uniform(.1, .5)))
                nodes.append(tw); radii.append(0.02); edges.append((cur, len(nodes) - 1)); tips.append(tw)
        tips.append(pos)
    for i in range(4):   # roots clawing out of the soil
        a = i / 4 * math.tau + rnd.random()
        p1 = Vector((math.cos(a) * 0.6, math.sin(a) * 0.6, -0.1)); p2 = Vector((math.cos(a) * 1.2, math.sin(a) * 1.2, -0.35))
        nodes.append(p1); radii.append(0.12); edges.append((1, len(nodes) - 1))
        nodes.append(p2); radii.append(0.04); edges.append((len(nodes) - 2, len(nodes) - 1))
    tr = skin_tree(nodes, edges, radii, "otrunk", 1)
    displace(tr, 0.05, 3.5, seed)
    def bp(co, n, o):
        t = 0.5 + 0.5 * fbm(co * Vector((4, 4, 0.8)), 1.0, seed)
        c = mix(OBARK_D, OBARK, t)
        if math.sin(co.z * 9.0 + nz(co, 2, seed) * 5.0) > 0.85: c = mix(c, OBARK_D, 0.6)   # scored rings: pruning scars
        c = mix(c, (0.26, 0.30, 0.16), max(0.0, nz(co, 3, seed + 2)) * 0.5 * (1.0 if n.z > 0 else 0.4))   # lichen
        return lin(c)
    paint(tr, bp)
    objs = [tr]
    # sparse leaf cards round the limb ends (foliage shader sways them, double-sided)
    bm = bmesh.new()
    for k, tp in enumerate(tips):
        for j in range(48):
            c = tp + Vector((rnd.gauss(0, .45), rnd.gauss(0, .45), rnd.gauss(0.15, .28)))
            d1 = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-.3, .3))).normalized()
            d2 = d1.cross(Vector((rnd.uniform(-.3, .3), rnd.uniform(-.3, .3), 1))).normalized()
            L = rnd.uniform(.16, .26); W_ = L * .45
            a = bm.verts.new(c - d1 * L * .5); b = bm.verts.new(c + d2 * W_ * .5); e = bm.verts.new(c + d1 * L * .5); f2 = bm.verts.new(c - d2 * W_ * .5)
            bm.faces.new((a, b, e, f2))
    lv = obj_from_bm(bm, "leaves", "foliage")
    def lp(co, n, o):
        c = mix(OLEAF, OLEAF_T, 0.5 + 0.7 * nz(co, 5, seed))
        if nz(co, 7, seed + 9) > 0.3: c = mix(c, (0.52, 0.34, 0.16), 0.75)   # rust-blighted
        return lin(c)
    paint(lv, lp); objs.append(lv)
    # hands hanging below the limbs, fists pointing down
    hang = [t for t in tips]
    for k in range(fruit):
        t = hang[k % len(hang)]
        p = t + Vector((rnd.uniform(-.45, .45), rnd.uniform(-.45, .45), rnd.uniform(-0.55, -0.25)))
        objs += fist(p, rnd.uniform(1.7, 2.2), rot=(rnd.uniform(-.3, .3), rnd.uniform(-.3, .3), rnd.uniform(0, math.tau)), seed=seed * 31 + k)
    finish(objs, name, 3400)

def gen_hand_fruit(name="hand_fruit"):
    """one fallen hand-fruit lying on its side (pickup / ground clutter), ~0.25 m"""
    objs = fist((0, 0, 0.06), 1.5, rot=(math.pi / 2 + 0.2, 0.3, 0.4), seed=5)
    finish(objs, name, 300)

def gen_grasp_hand(name="grasp_hand"):
    """a forearm and open hand reaching up out of the soil (Fx.grasp_patch raises these); origin at soil level"""
    objs = open_hand((0, 0, 0), 1.6, rot=(0.15, 0, 0), seed=3, arm=0.55)
    mound = ico(0.16, 1, loc=(0, 0, -0.04), name="mound"); mound.scale = (1.4, 1.4, 0.4); xform(mound); displace(mound, 0.04, 6.0, 2)
    paint(mound, lambda co, n, o: lin(mix((0.10, 0.08, 0.06), (0.22, 0.18, 0.13), 0.5 + nz(co, 10, 1)))); objs.append(mound)
    finish(objs, name, 700)

def gen_hand_clump(name="hand_clump"):
    """a little knot of fingers poking out of the turf (orchard clutter, reads as 'the soil is full of them')"""
    objs = []
    rnd = random.Random(12)
    for k in range(3):
        a = rnd.uniform(0, math.tau)
        objs += open_hand((math.cos(a) * 0.12, math.sin(a) * 0.12, -0.28), 0.9, rot=(rnd.uniform(-.4, .4), rnd.uniform(-.4, .4), a), seed=40 + k, arm=0.4, splay=0.8)
    finish(objs, name, 600)

def gen_hay_bale(name="hay_bale"):
    b = box(1.2, 0.6, 0.55, loc=(0, 0, 0.27), name="bale", bevel=0.06); tsub(b, 1); displace(b, 0.03, 8.0, 3)
    def hp(co, n, o):
        c = mix((0.36, 0.30, 0.16), (0.62, 0.54, 0.32), 0.5 + 0.5 * nz(co * Vector((1, 1, 6)), 14, 2))
        if abs(co.x) > 0.28 and abs(co.x) < 0.33 or abs(co.x + 0.0) < 0.02: c = (0.22, 0.17, 0.1)   # twine
        if co.z < 0.15: c = mix(c, (0.12, 0.1, 0.07), 0.6)
        return lin(c)
    paint(b, hp)
    finish([b], name, 400)

def gen_orchard_ladder(name="orchard_ladder"):
    """a picker's tripod ladder left standing in the rows"""
    objs = []
    wp = wood_paint((0.36, 0.30, 0.22), (0.14, 0.11, 0.08), 18, 4)
    for sx in (-1, 1):
        r = cyl(0.035, 0.03, 3.2, 5, name="rail"); place(r, loc=(sx * 0.32, 0, 0), rot=(-0.18, sx * -0.08, 0)); paint(r, wp); objs.append(r)
    pole = cyl(0.035, 0.03, 3.1, 5, name="pole"); place(pole, loc=(0, 1.6, 0), rot=(0.33, 0, 0)); paint(pole, wp); objs.append(pole)
    for k in range(8):
        z = 0.3 + k * 0.36
        w = 0.32 - z * 0.04
        rg = cyl(0.022, 0.022, w * 2, 4, name="rung"); place(rg, loc=(-w, z * 0.18, z), rot=(0, math.pi / 2, 0)); paint(rg, wp); objs.append(rg)
    bk = cyl(0.22, 0.18, 0.28, 8, name="basket", loc=(0.45, -0.3, 0)); paint(bk, lambda co, n, o: lin(mix((0.38, 0.28, 0.16), (0.2, 0.14, 0.08), 0.5 + 0.5 * math.sin(co.z * 60)))); objs.append(bk)
    for k in range(4):
        objs += fist((0.45 + (k % 2 - 0.5) * 0.14, -0.3 + (k // 2 - 0.5) * 0.12, 0.3), 1.1, rot=(math.pi / 2, 0, k * 1.3), seed=70 + k, hang=False)
    finish(objs, name, 1200)

def gen_orchard_well(name="orchard_post"):
    """a scarecrow cross-post with a sack hood and a garland of hands (orchard landmark)"""
    objs = []
    wp = wood_paint((0.30, 0.24, 0.18), (0.10, 0.08, 0.06), 10, 2)
    p_ = cyl(0.07, 0.06, 2.8, 6, name="post"); paint(p_, wp); objs.append(p_)
    cb = cyl(0.05, 0.05, 1.8, 6, name="cross"); place(cb, loc=(-0.9, 0, 2.1), rot=(0, math.pi / 2, 0)); paint(cb, wp); objs.append(cb)
    sk = uvsphere(0.22, 8, 6, loc=(0, 0, 2.6), name="sack"); sk.scale = (1, 1, 1.25); xform(sk); displace(sk, 0.03, 7, 1)
    paint(sk, lambda co, n, o: lin(mix((0.42, 0.36, 0.26), (0.2, 0.16, 0.12), 0.5 + nz(co, 12, 4)) if not (n.y < -0.5 and abs(co.x) < 0.1 and 2.55 < co.z < 2.7) else (0.04, 0.03, 0.03)))
    set_mat(sk, "cloth"); objs.append(sk)
    rag = box(0.9, 0.05, 1.0, loc=(0, 0.02, 1.6), name="rag"); tsub(rag, 2)
    for v in rag.data.vertices: v.co.y += 0.05 * math.sin(v.co.x * 9); v.co.z -= 0.15 * (abs(v.co.x) * 0.5) if v.co.z < 0 else 0
    paint(rag, lambda co, n, o: lin(mix((0.30, 0.26, 0.20), (0.14, 0.12, 0.1), 0.5 + nz(co, 6, 2)))); set_mat(rag, "cloth"); objs.append(rag)
    for k in range(7):
        x = -0.85 + k * 0.28
        objs += fist((x, 0, 1.95 - 0.06 * math.sin(k * 0.9) ** 2), 1.3, rot=(0, 0, k * 0.8), seed=90 + k)
    finish(objs, name, 1400)

def gen_farmhouse():
    gen_town_house("farmhouse", 211, W=7.0, D=6.2, H1=2.7, H2=5.0, roof=(0.12, 0.11, 0.09), roofl=(0.22, 0.19, 0.14), lit=(0, 0, 1, 0))

def gen_barn(name="barn"):
    """a sagging plank barn with its doors hanging open (orchard far-ring building, ~8 m)"""
    rnd = random.Random(5)
    objs = []
    W, D, H = 7.5, 9.0, 3.6
    wp = wood_paint((0.30, 0.18, 0.13), (0.10, 0.07, 0.05), 3.0, 7)
    def plank(co, n, o):
        c = wp(co, n, o)
        if math.sin((co.x + co.y) * 9.5) > 0.9: c = tuple(x * 0.4 for x in c)   # gaps between boards
        c = mix(c, (0.08, 0.07, 0.06), max(0.0, 1.0 - co.z) * 0.5)
        return c
    for (x0, x1, y0, y1) in ((-W / 2, W / 2, -D / 2, -D / 2 + 0.15), (-W / 2, W / 2, D / 2 - 0.15, D / 2), (-W / 2, -W / 2 + 0.15, -D / 2, D / 2), (W / 2 - 0.15, W / 2, -D / 2, D / 2)):
        if y1 - y0 < 0.2 and y0 < 0:   # front wall with a doorway
            for (a, b) in ((x0, -1.4), (1.4, x1)):
                objs.append(wall(a, b, y0, y1, 0, H, plank, 2, "wall"))
            objs.append(wall(-1.4, 1.4, y0, y1, 2.9, H, plank, 1, "lintel"))
        else:
            objs.append(wall(x0, x1, y0, y1, 0, H, plank, 2, "wall"))
    # gable ends + roof
    for sy in (-1, 1):
        bm = bmesh.new(); y0 = sy * (D / 2 - 0.08); t = 0.15
        vs = [bm.verts.new((x, y0 + dy, z)) for dy in (-t / 2, t / 2) for (x, z) in ((-W / 2, H), (W / 2, H), (0, H + W * 0.42))]
        bm.faces.new(vs[0:3]); bm.faces.new(vs[3:6][::-1])
        for i in range(3):
            j = (i + 1) % 3
            bm.faces.new((vs[i], vs[j], vs[3 + j], vs[3 + i]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        g = obj_from_bm(bm, "gable"); paint(g, plank); objs.append(g)
    for sx in (-1, 1):
        rf = box(W * 0.62, D + 0.8, 0.1, loc=(sx * W * 0.26, 0, H + W * 0.24), name="roof"); rf.rotation_euler = (0, -sx * 0.66, 0); xform(rf); tsub(rf, 2)
        for v in rf.data.vertices: v.co.z -= 0.25 * math.sin((v.co.y + D / 2) / D * math.pi)   # sagging ridge
        paint(rf, lambda co, n, o: lin(mix((0.10, 0.09, 0.08), (0.20, 0.17, 0.13), 0.5 + nz(co, 4, 9)))); objs.append(rf)
    for sx in (-1, 1):   # doors hanging open on one hinge each
        dr = box(1.35, 0.08, 2.8, loc=(sx * 1.9, -D / 2 - 0.55, 1.4), name="door"); dr.rotation_euler = (0, sx * 0.05, sx * 0.9); xform(dr); paint(dr, plank); objs.append(dr)
    finish(objs, name, 2600)

# ---------------------------------------------------------------- the Drowned Mill
MSTONE = (0.36, 0.37, 0.35)
MSTONE_D = (0.14, 0.16, 0.15)
SLIME = (0.10, 0.16, 0.10)

def wet_wood(light=(0.24, 0.18, 0.12), dark=(0.07, 0.06, 0.05), seed=0, line=0.9):
    wp = wood_paint(light, dark, 9.0, seed)
    def f(co, n, o):
        c = wp(co, n, o)
        if co.z < line: c = mix(c, lin(SLIME), 0.55 * (1.0 - co.z / max(line, 0.01)) + 0.15)   # water-stained up to the old flood line
        return c
    return f

def gen_mill_post(name="mill_post"):
    """a square oak post holding the mill floor above, with knee braces (rooms 'pillar'), ~5 m"""
    objs = []
    wp = wet_wood(seed=3, line=1.3)
    p_ = box(0.42, 0.42, 5.0, loc=(0, 0, 2.5), name="post", bevel=0.03); tsub(p_, 1); displace(p_, 0.012, 6, 1); paint(p_, wp); objs.append(p_)
    for a in range(4):
        ca, sa = math.cos(a * math.pi / 2), math.sin(a * math.pi / 2)
        kb = box(0.16, 0.16, 1.5, name="knee"); place(kb, loc=(ca * 0.45, sa * 0.45, 4.3), rot=(-sa * 0.75, ca * 0.75, 0)); paint(kb, wp); objs.append(kb)
        bm_ = box(0.24, 0.24, 1.6, name="beam"); place(bm_, loc=(ca * 0.8, sa * 0.8, 4.9), rot=(sa * math.pi / 2, -ca * math.pi / 2, 0)); paint(bm_, wp); objs.append(bm_)
    sh = cyl(0.36, 0.36, 0.3, 8, loc=(0, 0, 0), name="shoe"); displace(sh, 0.04, 3, 2); paint(sh, stone_paint(MSTONE, MSTONE_D, 3.0, 2)); objs.append(sh)
    for k in range(3):   # iron straps
        st = box(0.46, 0.46, 0.06, loc=(0, 0, 0.9 + k * 1.3), name="strap"); paint(st, iron_paint); set_mat(st, "metal"); objs.append(st)
    finish(objs, name, 900)

def gen_millstone(name="millstone"):
    """a runner stone (r 0.85) fallen flat, dressed with radial furrows"""
    st = cyl(0.85, 0.85, 0.32, 24, name="stone"); tsub(st, 1)
    hole = cyl(0.14, 0.14, 0.4, 10, loc=(0, 0, -0.04), name="eye")
    bo = st.modifiers.new("b", "BOOLEAN"); bo.object = hole; bo.operation = "DIFFERENCE"; apply_mods(st)
    bpy.data.objects.remove(hole, do_unlink=True)
    displace(st, 0.02, 5, 4)
    def sp(co, n, o):
        c = mix((0.24, 0.24, 0.22), (0.46, 0.45, 0.41), 0.5 + 0.5 * fbm(co, 3.0, 2))
        if n.z > 0.6:
            a = math.atan2(co.y, co.x)
            if math.sin(a * 16 + math.hypot(co.x, co.y) * 3.0) > 0.7: c = mix(c, (0.1, 0.1, 0.09), 0.6)
        c = mix(c, SLIME, max(0.0, nz(co, 4, 1)) * 0.6)
        return lin(c)
    paint(st, sp)
    finish([st], name, 700)

def gen_sacks(name="sacks"):
    rnd = random.Random(8)
    objs = []
    for k in range(5):
        x, y = rnd.uniform(-0.5, 0.5), rnd.uniform(-0.4, 0.4)
        z = 0.22 if k < 3 else 0.6
        s_ = uvsphere(0.3, 8, 6, loc=(x * (1 if k < 3 else 0.4), y, z), name="sack"); s_.scale = (1.0, 0.7, 0.75); s_.rotation_euler = (0, 0, rnd.uniform(0, 3)); xform(s_)
        displace(s_, 0.05, 5.0, k)
        def sk(co, n, o, kk=k):
            c = mix((0.40, 0.34, 0.24), (0.22, 0.18, 0.13), 0.5 + nz(co, 9, kk))
            if co.z < 0.35: c = mix(c, (0.08, 0.10, 0.07), 0.6)   # soaked
            return lin(c)
        paint(s_, sk); set_mat(s_, "cloth"); objs.append(s_)
    finish(objs, name, 900)

def gen_sluice_gate(name="sluice_gate"):
    """a timber sluice gate in a stone-cheeked frame, rack and wheel on top (decor against a wall), 3 m wide"""
    objs = []
    sp = stone_paint(MSTONE, MSTONE_D, 3.0, 5)
    for sx in (-1, 1):
        ch = box(0.6, 0.8, 3.4, loc=(sx * 1.8, 0, 1.7), name="cheek", bevel=0.05); tsub(ch, 1); displace(ch, 0.05, 2.5, sx + 4); paint(ch, sp); objs.append(ch)
    wp = wet_wood(seed=6, line=1.8)
    for k in range(6):
        pl = box(3.0, 0.14, 0.34, loc=(0, 0, 0.2 + k * 0.36), name="board"); displace(pl, 0.01, 7, k); paint(pl, wp); objs.append(pl)
    hd = box(4.2, 0.5, 0.36, loc=(0, 0, 3.5), name="head"); paint(hd, wet_wood(seed=7, line=0)); objs.append(hd)
    for sx in (-0.6, 0.6):
        rk = box(0.1, 0.1, 1.9, loc=(sx, 0.0, 3.3), name="rack"); paint(rk, iron_paint); set_mat(rk, "metal"); objs.append(rk)
    wh = cyl(0.45, 0.45, 0.07, 14, name="wheel", cap=False); place(wh, loc=(0, -0.3, 4.2), rot=(math.pi / 2, 0, 0))
    m = wh.modifiers.new("s", "SOLIDIFY"); m.thickness = 0.05; apply_mods(wh); paint(wh, iron_paint); set_mat(wh, "metal"); objs.append(wh)
    for k in range(4):
        sp_ = box(0.88, 0.04, 0.04, name="spoke"); place(sp_, loc=(0, -0.3, 4.2), rot=(0, k * math.pi / 4, 0)); paint(sp_, iron_paint); set_mat(sp_, "metal"); objs.append(sp_)
    finish(objs, name, 1500)

def gen_sluice_lever(name="sluice_lever"):
    """the interactable: an iron gear housing on a timber block; the arm is 'sluice_lever_arm' (pivot at origin)"""
    objs = []
    blk = box(0.9, 0.7, 0.8, loc=(0, 0, 0.4), name="block", bevel=0.03); paint(blk, wet_wood(seed=9, line=0.5)); objs.append(blk)
    for sx in (-1, 1):
        cheek = box(0.08, 0.5, 0.6, loc=(sx * 0.22, 0, 1.05), name="cheek"); paint(cheek, iron_paint); set_mat(cheek, "metal"); objs.append(cheek)
    gear = cyl(0.3, 0.3, 0.1, 16, name="gear"); place(gear, loc=(-0.05, 0, 1.1), rot=(0, math.pi / 2, 0)); paint(gear, iron_paint); set_mat(gear, "metal"); objs.append(gear)
    for k in range(16):
        a = k / 16 * math.tau
        tt = box(0.1, 0.06, 0.08, name="tooth"); place(tt, loc=(0, math.cos(a) * 0.32, 1.1 + math.sin(a) * 0.32), rot=(a, 0, 0)); paint(tt, iron_paint); set_mat(tt, "metal"); objs.append(tt)
    ch = cyl(0.025, 0.025, 1.0, 5, name="chain", loc=(0.3, 0.3, 0.8)); paint(ch, iron_paint); set_mat(ch, "metal"); objs.append(ch)
    # a little lamp hook so the lever reads from across a dark hall
    lp = box(0.12, 0.12, 0.16, loc=(-0.35, 0.3, 0.88), name="lamp"); paint(lp, lambda co, n, o: lin((1.0, 0.7, 0.35))); set_mat(lp, "glow"); objs.append(lp)
    finish(objs, name, 900)

def gen_sluice_lever_arm(name="sluice_lever_arm"):
    """the lever arm, origin at the pivot, pointing up (+z): rotate about local X to throw it"""
    objs = []
    ar = box(0.08, 0.08, 1.1, loc=(0, 0, 0.5), name="arm"); paint(ar, iron_paint); set_mat(ar, "metal"); objs.append(ar)
    gp = cyl(0.06, 0.06, 0.24, 8, name="grip"); place(gp, loc=(0, 0, 1.05)); paint(gp, lambda co, n, o: lin((0.3, 0.12, 0.08))); objs.append(gp)
    hb = cyl(0.1, 0.1, 0.5, 10, name="hub"); place(hb, loc=(-0.25, 0, 0), rot=(0, math.pi / 2, 0)); paint(hb, iron_paint); set_mat(hb, "metal"); objs.append(hb)
    finish(objs, name, 400)

def gen_walkway(name="walkway"):
    """a raised plank walkway section, 4 m long (local x), 1.4 m wide, deck top at z=0.55, posts to the floor"""
    objs = []
    wp = wet_wood((0.28, 0.21, 0.14), (0.08, 0.06, 0.05), 11, 0.5)
    for k in range(14):
        x = -1.93 + k * 0.297
        pl = box(0.27, 1.4, 0.06, loc=(x, 0, 0.52), name="plank"); pl.rotation_euler = (random.Random(k).uniform(-0.03, 0.03), 0, 0); xform(pl)
        paint(pl, wp); objs.append(pl)
    for sy in (-0.62, 0.62):
        j = box(4.0, 0.12, 0.16, loc=(0, sy, 0.42), name="joist"); paint(j, wp); objs.append(j)
        for sx in (-1.8, 0, 1.8):
            p_ = box(0.14, 0.14, 0.5, loc=(sx, sy, 0.2), name="post"); paint(p_, wp); objs.append(p_)
    for sx in (-1.8, 1.8):   # rope rail on one side
        st = cyl(0.04, 0.035, 0.9, 5, loc=(sx, 0.66, 0.55), name="stanchion"); paint(st, wp); objs.append(st)
    rp = cyl(0.02, 0.02, 3.6, 5, name="rope"); place(rp, loc=(-1.8, 0.66, 1.38), rot=(0, math.pi / 2, 0))
    for v in rp.data.vertices: v.co.z -= 0.12 * math.sin((v.co.x + 1.8) / 3.6 * math.pi)
    paint(rp, lambda co, n, o: lin((0.42, 0.36, 0.24))); objs.append(rp)
    finish(objs, name, 900)

def gen_flume(name="flume"):
    """the mill race carried on trestles: an open timber trough 4 m long, 0.9 m wide, lip at z=1.5 (water drawn in code)"""
    objs = []
    wp = wet_wood((0.26, 0.2, 0.14), (0.07, 0.06, 0.05), 13, 2.0)
    bt = box(4.0, 0.9, 0.08, loc=(0, 0, 1.1), name="bottom"); paint(bt, wp); objs.append(bt)
    for sy in (-0.45, 0.45):
        sd = box(4.0, 0.08, 0.45, loc=(0, sy, 1.3), name="side"); paint(sd, wp); objs.append(sd)
    for sx in (-1.6, 0.0, 1.6):
        for sy in (-0.5, 0.5):
            lg = box(0.12, 0.12, 1.15, loc=(sx, sy * 1.1, 0.55), name="leg"); lg.rotation_euler = (sy * 0.18, 0, 0); xform(lg); paint(lg, wp); objs.append(lg)
        cr = box(0.08, 1.2, 0.1, loc=(sx, 0, 0.6), name="cross"); paint(cr, wp); objs.append(cr)
    # moss and drips hanging off the lip
    for k in range(10):
        x = -1.9 + k * 0.42
        d = cyl(0.03, 0.005, 0.25 + 0.15 * math.sin(k * 2.1) ** 2, 4, name="drip"); place(d, loc=(x, 0.5 * (1 if k % 2 else -1), 1.1), rot=(math.pi, 0, 0))
        paint(d, lambda co, n, o: lin(SLIME)); set_mat(d, "foliage"); objs.append(d)
    finish(objs, name, 900)

def gen_mill_cog(name="mill_cog"):
    """a great wooden pit-wheel cog (wall dressing, r 1.4), origin on the axle, turns about local X"""
    objs = []
    wp = wet_wood((0.26, 0.19, 0.12), (0.08, 0.06, 0.04), 15, 0.0)
    rim = cyl(1.4, 1.4, 0.2, 20, name="rim", cap=False); place(rim, loc=(-0.1, 0, 0), rot=(0, math.pi / 2, 0))
    m = rim.modifiers.new("s", "SOLIDIFY"); m.thickness = 0.2; apply_mods(rim); paint(rim, wp); objs.append(rim)
    for k in range(4):
        sp = box(0.14, 0.16, 2.7, name="arm"); place(sp, rot=(k * math.pi / 4, 0, 0)); paint(sp, wp); objs.append(sp)
    for k in range(28):
        a = k / 28 * math.tau
        t = box(0.16, 0.14, 0.2, name="peg"); place(t, loc=(0, math.cos(a) * 1.5, math.sin(a) * 1.5), rot=(a + math.pi / 2, 0, 0)); paint(t, wp); objs.append(t)
    hub = cyl(0.3, 0.3, 0.4, 8, name="hub"); place(hub, loc=(-0.2, 0, 0), rot=(0, math.pi / 2, 0)); paint(hub, iron_paint); set_mat(hub, "metal"); objs.append(hub)
    finish(objs, name, 1400)

def gen_reeds(name="reeds"):
    """a clump of rushes for the mill's flooded edges"""
    gen_grass(name, 64, 16, 1.2, (0.16, 0.20, 0.10), (0.44, 0.42, 0.22))

def gen_mill_chain(name="mill_chain"):
    """hoist chain hanging from the ceiling with a hook (hangs from z=0 down 3 m: place at ceiling height)"""
    objs = []
    for k in range(16):
        lk = cyl(0.05, 0.05, 0.03, 8, name="link", cap=False); m = lk.modifiers.new("s", "SOLIDIFY"); m.thickness = 0.02; apply_mods(lk)
        place(lk, loc=(0, 0, -0.18 * k - 0.1), rot=(math.pi / 2, 0, (k % 2) * math.pi / 2)); paint(lk, iron_paint); set_mat(lk, "metal"); objs.append(lk)
    hk = cyl(0.12, 0.12, 0.03, 10, name="hook", cap=False); m = hk.modifiers.new("s", "SOLIDIFY"); m.thickness = 0.04; apply_mods(hk)
    place(hk, loc=(0.06, 0, -3.1), rot=(math.pi / 2, 0, 0)); paint(hk, iron_paint); set_mat(hk, "metal"); objs.append(hk)
    finish(objs, name, 700)

EXTRA += [lambda: gen_orchard_tree("orchard_tree_0", 301), lambda: gen_orchard_tree("orchard_tree_1", 302, 5.2, 3.0, 16),
          lambda: gen_orchard_tree("orchard_tree_2", 303, 4.0, 2.3, 11),
          gen_hand_fruit, gen_grasp_hand, gen_hand_clump, gen_hay_bale, gen_orchard_ladder, gen_orchard_well, gen_farmhouse, gen_barn,
          lambda: gen_grass("grass_long", 63, 18, 1.05, (0.34, 0.32, 0.20), (0.70, 0.64, 0.44)),
          gen_mill_post, gen_millstone, gen_sacks, gen_sluice_gate, gen_sluice_lever, gen_sluice_lever_arm, gen_walkway, gen_flume,
          gen_mill_cog, gen_reeds, gen_mill_chain]

def gen_landing(name="landing"):
    """the mill landing woodslogic collides as a frustum: base half 3.3, top half 1.6, top at 0.62 m.
    Cobbled stone ramps on all four sides, a timber deck on top with a mooring bollard and a lamp hook."""
    objs = []
    B, T, Hh = 3.3, 1.6, 0.62
    bm = bmesh.new()
    vb = [bm.verts.new((sx * B, sy * B, 0.0)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    vt = [bm.verts.new((sx * T, sy * T, Hh - 0.08)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((vb[i], vb[j], vt[j], vt[i]))
    bm.faces.new(vt)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    st = obj_from_bm(bm, "ramp"); tsub(st, 3)
    displace(st, 0.03, 3.0, 2)
    def cob(co, n, o):
        u = co.x * 2.6 + (math.floor(co.y * 2.6) % 2) * 0.5; v = co.y * 2.6
        k = (math.sin(math.floor(u) * 12.9898 + math.floor(v) * 78.233) * 43758.5453) % 1.0
        edge = min(abs(u - math.floor(u) - 0.5), abs(v - math.floor(v) - 0.5))
        c = mix(MSTONE_D, MSTONE, 0.35 + 0.5 * k)
        if edge > 0.42: c = mix(c, (0.05, 0.06, 0.05), 0.7)
        c = mix(c, SLIME, max(0.0, nz(co, 3, 2)) * 0.7 * (1.0 - co.z / Hh))
        return lin(c)
    paint(st, cob); objs.append(st)
    wp = wet_wood((0.3, 0.23, 0.15), (0.09, 0.07, 0.05), 17, 0.0)
    for k in range(11):
        x = -T + 0.15 + k * (2 * T - 0.3) / 10
        pl = box(0.28, 2 * T + 0.1, 0.07, loc=(x, 0, Hh - 0.035), name="plank"); pl.rotation_euler = (0.0, random.Random(k).uniform(-0.03, 0.03), 0); xform(pl)
        paint(pl, wp); objs.append(pl)
    for sx in (-1, 1):
        bd = box(2 * T + 0.2, 0.16, 0.14, loc=(0, sx * (T + 0.02), Hh - 0.04), name="edge"); paint(bd, wp); objs.append(bd)
    bo = cyl(0.13, 0.11, 0.7, 8, loc=(T - 0.3, T - 0.3, Hh - 0.05), name="bollard"); paint(bo, wp); objs.append(bo)
    rp = cyl(0.15, 0.15, 0.05, 10, name="coil", cap=False, loc=(T - 0.3, T - 0.3, Hh + 0.35)); m = rp.modifiers.new("s", "SOLIDIFY"); m.thickness = 0.04; apply_mods(rp)
    paint(rp, lambda co, n, o: lin((0.42, 0.36, 0.24))); objs.append(rp)
    finish(objs, name, 1800)

EXTRA += [gen_landing]

# ------------------------------------------------------------------ v0.9 Kindred (kinart): companion kit props
# kin_barricade (Hob's wall, 4.4 m), kin_spike_trap, kin_lookout (lantern pole), kin_jar (Pryce's specimen jar, 0.35 m),
# kin_pie (Ambrose's thrown pie), kin_snare (Wren's noose and stake). Origin on the ground, +y forward in Godot (-y here).
NEWWOOD = (0.46, 0.34, 0.2); NEWWOOD_D = (0.22, 0.15, 0.09)

def fresh_wood(seed=0, grain=14.0):
    def f(co, n, o):
        g = 0.5 + 0.5 * math.sin((co.z * 0.3 + co.x + co.y) * grain + fbm(co, 2.5, seed) * 5.0)
        c = mix(NEWWOOD_D, NEWWOOD, 0.35 + 0.5 * g * (0.6 + 0.4 * nz(co, 3.0, seed)))
        c = mix(c, (0.08, 0.07, 0.05), max(0.0, 0.25 - co.z) * 2.0)   # mud at the foot
        return lin(c)
    return f

def stake(x, y, z0, h, r=0.07, lean=(0, 0), seed=0, name="stake"):
    """a split post with an axe-cut point"""
    st = cyl(r, r * 0.9, h, 6, name=name); pt = cyl(r * 0.9, 0.005, r * 3.2, 6, loc=(0, 0, h), name=name)
    for o in (st, pt):
        displace(o, 0.008, 9, seed)
        place(o, rot=(lean[0], lean[1], seed * 0.7))
        o.location = Vector((x, y, z0)); xform(o)
        paint(o, fresh_wood(seed))
    def tip(co, n, o_, h_=h + z0):
        return lin((0.62, 0.5, 0.34)) if co.z > h_ - 0.02 else lin(mix(NEWWOOD_D, NEWWOOD, 0.5))
    paint(pt, tip)
    return [st, pt]

def gen_kin_barricade(name="kin_barricade"):
    """Hob's hasty wall: five pointed posts, nailed planks, braces behind (4.4 m wide, 1.4 m high, faces -y = Godot +Z)"""
    objs = []
    XS = (-2.1, -1.05, 0.0, 1.05, 2.1)
    for i, x in enumerate(XS):
        objs += stake(x, 0.06, 0.0, 1.25 + (i % 2) * 0.15, 0.08, seed=i)
    rnd = random.Random(4)
    for k in range(4):
        z = 0.25 + k * 0.29
        for half in (-1, 1):
            pl = box(2.3, 0.05, 0.24, loc=(half * 1.08 + rnd.uniform(-0.06, 0.06), -0.04 - (0.012 if half > 0 else 0), z), name="plank", bevel=0.01)
            pl.rotation_euler = (0, rnd.uniform(-0.07, 0.07), 0); xform(pl); displace(pl, 0.006, 7, k)
            paint(pl, fresh_wood(10 + k + half, 22.0)); objs.append(pl)
        for x in XS:   # nail heads
            nh = cyl(0.016, 0.016, 0.02, 6, name="nail"); place(nh, loc=(x, -0.075, z), rot=(math.pi / 2, 0, 0)); paint(nh, iron_paint); set_mat(nh, "metal"); objs.append(nh)
    for sx in (-1.55, 0, 1.55):   # braces behind
        br = box(0.09, 0.09, 1.5, name="brace"); place(br, loc=(sx, 0.45, 0.62), rot=(-0.62, 0, 0)); paint(br, fresh_wood(20 + int(sx))); objs.append(br)
    rp = cyl(0.03, 0.03, 0.4, 6, name="lash"); place(rp, loc=(0, -0.08, 1.2), rot=(0, math.pi / 2, 0)); paint(rp, lambda co, n, o: lin((0.55, 0.47, 0.32))); objs.append(rp)
    finish(objs, name, 1600)

def gen_kin_spike_trap(name="kin_spike_trap"):
    """a board studded with sharpened stakes and iron nails, half sunk in the leaf litter (1.2 m square)"""
    objs = []
    bd = box(1.2, 1.2, 0.07, loc=(0, 0, 0.035), name="board", bevel=0.015); displace(bd, 0.01, 5, 2); paint(bd, fresh_wood(31, 18.0)); objs.append(bd)
    rnd = random.Random(9)
    for ix in range(3):
        for iy in range(3):
            x = (ix - 1) * 0.38 + rnd.uniform(-0.05, 0.05); y = (iy - 1) * 0.38 + rnd.uniform(-0.05, 0.05)
            objs += stake(x, y, 0.04, rnd.uniform(0.14, 0.26), 0.035, lean=(rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3)), seed=ix * 3 + iy)
    for k in range(10):
        a = k / 10 * math.tau
        nl = cyl(0.008, 0.002, 0.12, 4, name="nail"); place(nl, loc=(math.cos(a) * 0.52, math.sin(a) * 0.52, 0.06), rot=(rnd.uniform(-.2, .2), rnd.uniform(-.2, .2), 0))
        paint(nl, iron_paint); set_mat(nl, "metal"); objs.append(nl)
    finish(objs, name, 1400)

def gen_kin_lookout(name="kin_lookout"):
    """a tall lantern pole on a tripod with a crossbar and a hooded lantern at 2.7 m (glow)"""
    objs = []
    po = cyl(0.07, 0.055, 3.0, 7, name="pole"); displace(po, 0.008, 6, 1); paint(po, fresh_wood(41)); objs.append(po)
    for k in range(3):
        a = k / 3 * math.tau
        lg = cyl(0.045, 0.04, 1.6, 6, name="leg"); place(lg, rot=(0, -0.42, a)); lg.location = Vector((math.cos(a) * 0.66, math.sin(a) * 0.66, 0.0)); xform(lg)
        paint(lg, fresh_wood(42 + k)); objs.append(lg)
    cb = box(1.0, 0.07, 0.07, loc=(0, 0, 2.62), name="bar"); paint(cb, fresh_wood(46)); objs.append(cb)
    for sx in (-1, 1):
        ch = cyl(0.008, 0.008, 0.25, 4, loc=(sx * 0.42, 0, 2.38), name="chain"); paint(ch, iron_paint); set_mat(ch, "metal"); objs.append(ch)
        lf = cyl(0.11, 0.09, 0.05, 8, loc=(sx * 0.42, 0, 2.43), name="hood"); paint(lf, iron_paint); set_mat(lf, "metal"); objs.append(lf)
        gl = cyl(0.08, 0.07, 0.18, 8, loc=(sx * 0.42, 0, 2.24), name="flame"); paint(gl, lambda co, n, o: lin((1.0, 0.72, 0.36))); set_mat(gl, "emit"); objs.append(gl)
        bs = cyl(0.1, 0.1, 0.04, 8, loc=(sx * 0.42, 0, 2.2), name="base"); paint(bs, iron_paint); set_mat(bs, "metal"); objs.append(bs)
    rag = box(0.08, 0.01, 0.4, loc=(0, -0.08, 2.88), name="rag"); paint(rag, lambda co, n, o: lin((0.55, 0.2, 0.12))); set_mat(rag, "cloth"); objs.append(rag)
    finish(objs, name, 1400)

def gen_kin_jar(name="kin_jar"):
    """a bell jar caged in brass with a screw lid and a dial: tinted glass (glass), faint cyan core (glow)"""
    objs = []
    gl = cyl(0.17, 0.17, 0.42, 14, loc=(0, 0, 0.05), name="glass", cap=True)
    paint(gl, lambda co, n, o: lin((0.55, 0.72, 0.7))); set_mat(gl, "glass"); objs.append(gl)
    core = uvsphere(0.08, 10, 6, loc=(0, 0, 0.25), name="core"); paint(core, lambda co, n, o: lin((0.45, 0.95, 0.95))); set_mat(core, "emit"); objs.append(core)
    for z in (0.0, 0.47):
        rg = cyl(0.2, 0.2, 0.07, 14, loc=(0, 0, z), name="ring"); paint(rg, lambda co, n, o: lin(mix((0.45, 0.32, 0.12), (0.7, 0.55, 0.25), 0.5 + 0.5 * nz(co, 8)))); set_mat(rg, "metal"); objs.append(rg)
    for k in range(4):
        a = k / 4 * math.tau + 0.4
        bar = cyl(0.012, 0.012, 0.42, 4, loc=(math.cos(a) * 0.185, math.sin(a) * 0.185, 0.06), name="bar"); paint(bar, lambda co, n, o: lin((0.6, 0.46, 0.2))); set_mat(bar, "metal"); objs.append(bar)
    kn = cyl(0.05, 0.04, 0.08, 8, loc=(0, 0, 0.54), name="knob"); paint(kn, lambda co, n, o: lin((0.6, 0.46, 0.2))); set_mat(kn, "metal"); objs.append(kn)
    dl = cyl(0.045, 0.045, 0.02, 10, name="dial"); place(dl, loc=(0, -0.205, 0.035), rot=(math.pi / 2, 0, 0)); paint(dl, lambda co, n, o: lin((0.9, 0.86, 0.72))); objs.append(dl)
    for o in objs: place(o, scale=0.6)   # 0.35 m tall
    finish(objs, name, 900)

def gen_kin_pie(name="kin_pie"):
    """Brother Ambrose's pie: a fat crust in a tin, lattice top (0.3 m)"""
    objs = []
    tn = cyl(0.15, 0.13, 0.05, 14, name="tin"); paint(tn, iron_paint); set_mat(tn, "metal"); objs.append(tn)
    cr = uvsphere(0.15, 14, 7, loc=(0, 0, 0.05), name="crust"); cr.scale = (1, 1, 0.38); xform(cr); displace(cr, 0.008, 12, 3)
    def cp(co, n, o):
        c = mix((0.55, 0.32, 0.12), (0.85, 0.6, 0.3), 0.5 + 0.5 * nz(co, 20))
        if math.sin(co.x * 60) > 0.7 or math.sin(co.y * 60) > 0.7: c = mix(c, (0.95, 0.75, 0.42), 0.5)
        if abs(math.sin((co.x + co.y) * 40)) < 0.08: c = mix(c, (0.35, 0.1, 0.12), 0.6)   # berry showing at the cuts
        return lin(c)
    paint(cr, cp); objs.append(cr)
    finish(objs, name, 500)

def gen_kin_snare(name="kin_snare"):
    """a rope noose laid in a ring, tied off to a driven stake (radius 0.5)"""
    objs = []
    rope = lambda co, n, o: lin(mix((0.36, 0.3, 0.2), (0.62, 0.54, 0.36), 0.5 + 0.5 * math.sin(math.atan2(co.y, co.x) * 60 + co.z * 80)))
    ring = bpy.data.objects.new("ring", bpy.data.meshes.new("ring"))
    bm = bmesh.new(); bmesh.ops.create_circle(bm, cap_ends=False, segments=24, radius=0.48); bm.to_mesh(ring.data); bm.free()
    bpy.context.scene.collection.objects.link(ring)
    sk = ring.modifiers.new("sk", "SKIN")
    for sv in ring.data.skin_vertices[0].data: sv.radius = (0.022, 0.022)
    apply_mods(ring)
    ring.data.materials.append(material("solid"))
    ring.location = (0, 0, 0.03); xform(ring); paint(ring, rope); objs.append(ring)
    tail = cyl(0.02, 0.02, 0.5, 5, name="tail"); place(tail, loc=(0.48, 0, 0.04), rot=(0, math.pi / 2 - 0.1, 0)); paint(tail, rope); objs.append(tail)
    objs += stake(0.98, 0.0, 0.0, 0.35, 0.04, lean=(0, -0.25), seed=7)
    finish(objs, name, 700)

EXTRA += [gen_kin_barricade, gen_kin_spike_trap, gen_kin_lookout, gen_kin_jar, gen_kin_pie, gen_kin_snare]

# ------------------------------------------------------------------ v0.9 Kindred rank-5 keepsakes at the refuge (kinart)
# kin_cos_<sid>: what each survivor adds to their building at bond rank 5 (data/companions.json 'cosmetic').
BRASSC = (0.62, 0.46, 0.2)
brass_paint = lambda co, n, o: lin(mix((0.42, 0.3, 0.12), (0.78, 0.6, 0.3), 0.5 + 0.5 * nz(co, 9)))

def gen_kin_cos_physician(name="kin_cos_physician"):
    """a brass window lamp, always lit (0.45 m)"""
    objs = []
    b = cyl(0.12, 0.1, 0.04, 12, name="base"); paint(b, brass_paint); set_mat(b, "metal"); objs.append(b)
    g = cyl(0.07, 0.08, 0.2, 12, loc=(0, 0, 0.04), name="glass"); paint(g, lambda co, n, o: lin((1.0, 0.76, 0.4))); set_mat(g, "emit"); objs.append(g)
    for k in range(4):
        a = k / 4 * math.tau
        r_ = cyl(0.008, 0.008, 0.22, 4, loc=(math.cos(a) * 0.09, math.sin(a) * 0.09, 0.04), name="rib"); paint(r_, brass_paint); set_mat(r_, "metal"); objs.append(r_)
    t = cyl(0.1, 0.03, 0.1, 12, loc=(0, 0, 0.25), name="cap"); paint(t, brass_paint); set_mat(t, "metal"); objs.append(t)
    h = cyl(0.01, 0.01, 0.12, 4, loc=(0, 0, 0.34), name="ring"); paint(h, brass_paint); set_mat(h, "metal"); objs.append(h)
    finish(objs, name, 500)

FONT5 = {"O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
         "P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
         "E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
         "N": ["10001", "11001", "10101", "10011", "10001", "10001", "10001"]}

def gen_kin_cos_carpenter(name="kin_cos_carpenter"):
    """a carved board over the workshop door: OPEN on both faces (1.4 m wide, hangs from its top edge at z 0)"""
    objs = []
    bd = box(1.4, 0.06, 0.42, loc=(0, 0, -0.3), name="board", bevel=0.02); displace(bd, 0.006, 6, 3); paint(bd, fresh_wood(51, 16.0)); objs.append(bd)
    for sx in (-0.55, 0.55):
        ch = cyl(0.012, 0.012, 0.1, 4, loc=(sx, 0, -0.1), name="chain"); paint(ch, iron_paint); set_mat(ch, "metal"); objs.append(ch)
    px = 0.045
    for face in (-1, 1):
        for li, ch_ in enumerate("OPEN"):
            for r_, row in enumerate(FONT5[ch_]):
                for c_, bit in enumerate(row):
                    if bit != "1": continue
                    x = ((li - 1.5) * 0.3 + (c_ - 2) * px) * -face   # reads left to right from both sides
                    z = -0.3 + (3 - r_) * px
                    pb = box(px * 0.92, 0.012, px * 0.92, loc=(x, face * 0.034, z), name="px"); paint(pb, lambda co, n, o: lin((0.86, 0.74, 0.5))); objs.append(pb)
    finish(objs, name, 2000)

def gen_kin_cos_occultist(name="kin_cos_occultist"):
    """a ring of black candles (radius 1.6) whose flames light at dusk"""
    objs = []
    rnd = random.Random(13)
    for k in range(9):
        a = k / 9 * math.tau
        h = rnd.uniform(0.18, 0.4)
        x, y = math.cos(a) * 1.6, math.sin(a) * 1.6
        c = cyl(0.045, 0.04, h, 8, loc=(x, y, 0), name="candle"); displace(c, 0.004, 20, k)
        paint(c, lambda co, n, o: lin(mix((0.03, 0.03, 0.035), (0.12, 0.1, 0.1), max(0.0, nz(co, 30)))))
        set_mat(c, "wax"); objs.append(c)
        d = cyl(0.06, 0.02, 0.05, 8, loc=(x, y, 0), name="drip"); paint(d, lambda co, n, o: lin((0.05, 0.05, 0.06))); set_mat(d, "wax"); objs.append(d)
        f = cyl(0.018, 0.002, 0.07, 6, loc=(x, y, h), name="flame"); paint(f, lambda co, n, o: lin((1.0, 0.7, 0.32))); set_mat(f, "emit"); objs.append(f)
    finish(objs, name, 900)

def gen_kin_cos_researcher(name="kin_cos_researcher"):
    """a brass orrery on a stand (0.7 m): a sun and five planets on arms, one more than there should be"""
    objs = []
    b = cyl(0.16, 0.2, 0.06, 14, name="foot"); paint(b, lambda co, n, o: lin((0.18, 0.12, 0.08))); objs.append(b)
    p_ = cyl(0.015, 0.015, 0.5, 6, loc=(0, 0, 0.06), name="post"); paint(p_, brass_paint); set_mat(p_, "metal"); objs.append(p_)
    sun = uvsphere(0.07, 12, 8, loc=(0, 0, 0.6), name="sun"); paint(sun, lambda co, n, o: lin((1.0, 0.8, 0.45))); set_mat(sun, "emit"); objs.append(sun)
    rnd = random.Random(21)
    for k in range(5):
        a = rnd.uniform(0, math.tau); r_ = 0.14 + k * 0.07; z = 0.6 + (k - 2) * 0.012
        arm = box(r_, 0.008, 0.008, loc=(math.cos(a) * r_ / 2, math.sin(a) * r_ / 2, z), name="arm"); arm.rotation_euler = (0, 0, a); xform(arm)
        paint(arm, brass_paint); set_mat(arm, "metal"); objs.append(arm)
        col = [(0.55, 0.5, 0.45), (0.7, 0.45, 0.3), (0.35, 0.5, 0.65), (0.75, 0.62, 0.42), (0.35, 0.9, 0.85)][k]
        pl = uvsphere(0.025 + 0.006 * (k % 3), 8, 6, loc=(math.cos(a) * r_, math.sin(a) * r_, z), name="pl")
        paint(pl, lambda co, n, o, c=col: lin(c)); set_mat(pl, "emit" if k == 4 else "metal"); objs.append(pl)
    rg = cyl(0.42, 0.42, 0.012, 24, loc=(0, 0, 0.594), name="ring", cap=False); m = rg.modifiers.new("s", "SOLIDIFY"); m.thickness = 0.01; apply_mods(rg)
    paint(rg, brass_paint); set_mat(rg, "metal"); objs.append(rg)
    finish(objs, name, 1100)

def gen_kin_cos_cook(name="kin_cos_cook"):
    """one more place set at the long table: plate, a steaming bowl, spoon and cup (0.5 m across)"""
    objs = []
    pl = cyl(0.17, 0.15, 0.02, 16, name="plate"); paint(pl, lambda co, n, o: lin((0.82, 0.78, 0.68))); objs.append(pl)
    bw = cyl(0.07, 0.11, 0.07, 14, loc=(0, 0, 0.02), name="bowl", cap=False); m = bw.modifiers.new("s", "SOLIDIFY"); m.thickness = 0.008; apply_mods(bw)
    paint(bw, lambda co, n, o: lin((0.55, 0.36, 0.22))); objs.append(bw)
    st = cyl(0.1, 0.1, 0.005, 14, loc=(0, 0, 0.075), name="stew"); paint(st, lambda co, n, o: lin((0.62, 0.38, 0.18))); set_mat(st, "glow"); objs.append(st)
    sp = box(0.02, 0.18, 0.008, loc=(0.22, 0, 0.005), name="spoon"); paint(sp, iron_paint); set_mat(sp, "metal"); objs.append(sp)
    cu = cyl(0.04, 0.035, 0.09, 10, loc=(-0.22, 0.1, 0), name="cup"); paint(cu, lambda co, n, o: lin((0.5, 0.48, 0.45))); set_mat(cu, "metal"); objs.append(cu)
    finish(objs, name, 600)

def gen_kin_cos_scout(name="kin_cos_scout"):
    """a green pennant on a short pole (for the watchtower top; pole base at origin, 1.6 m)"""
    objs = []
    po = cyl(0.03, 0.025, 1.6, 6, name="pole"); paint(po, fresh_wood(61)); objs.append(po)
    bm = bmesh.new()
    pts = []
    for i in range(9):
        for j in range(3):
            u = i / 8; v = j / 2
            pts.append(bm.verts.new((u * 0.9, 0.04 * math.sin(u * 7.0), 1.55 - v * 0.34 * (1 - u * 0.92) - u * 0.15)))
    for i in range(8):
        for j in range(2):
            a = i * 3 + j
            bm.faces.new((pts[a], pts[a + 3], pts[a + 4], pts[a + 1]))
    fl = obj_from_bm(bm, "flag", "cloth"); m = fl.modifiers.new("s", "SOLIDIFY"); m.thickness = 0.01; apply_mods(fl)
    paint(fl, lambda co, n, o: lin(mix((0.14, 0.32, 0.14), (0.3, 0.52, 0.26), 0.5 + 0.5 * nz(co, 6))))
    objs.append(fl)
    finish(objs, name, 400)

def gen_kin_cos_quartermaster(name="kin_cos_quartermaster"):
    """a fresh ledger lying open on the counter (0.45 m)"""
    objs = []
    for sx in (-1, 1):
        cv = box(0.22, 0.32, 0.015, loc=(sx * 0.115, 0, 0.008), name="cover"); cv.rotation_euler = (0, sx * -0.06, 0); xform(cv)
        paint(cv, lambda co, n, o: lin((0.3, 0.12, 0.08))); objs.append(cv)
        pg = box(0.2, 0.3, 0.025, loc=(sx * 0.11, 0, 0.026), name="pages"); pg.rotation_euler = (0, sx * -0.08, 0); xform(pg)
        def pp(co, n, o, sx=sx):
            c = (0.88, 0.84, 0.72)
            if n.z > 0.5 and abs(co.x - sx * 0.11) < 0.08 and math.sin(co.y * 110) > 0.75: c = (0.35, 0.3, 0.26)
            return lin(c)
        paint(pg, pp); objs.append(pg)
    rb = box(0.008, 0.008, 0.25, loc=(0.02, -0.12, 0.04), name="ribbon"); rb.rotation_euler = (1.4, 0, 0); xform(rb); paint(rb, lambda co, n, o: lin((0.6, 0.15, 0.1))); objs.append(rb)
    finish(objs, name, 300)

EXTRA += [gen_kin_cos_physician, gen_kin_cos_carpenter, gen_kin_cos_occultist, gen_kin_cos_researcher, gen_kin_cos_cook, gen_kin_cos_scout, gen_kin_cos_quartermaster]

# ------------------------------------------------------------------ v1.0.3 motion pass: last model gaps
def gen_shard(name="shard"):
    """a relic shard: a splinter of glowing stone, bent and cracked, held at its foot by a broken iron reliquary
    cap with three prongs and a bound cord (0.42 m, origin at the foot). The glowing splinter is the "emit"
    surface, painted near-white so the game can tint it with the shard's own colour."""
    objs = []
    rnd = random.Random(23)
    # the splinter: a six-sided bipyramid, long and thin, bent a little and chipped
    bm = bmesh.new()
    seg = 6
    rings = [(0.02, 0.0), (0.05, 0.05), (0.11, 0.06), (0.19, 0.038), (0.26, 0.047), (0.35, 0.022), (0.45, 0.0)]
    vs = []
    for z, r in rings:
        row = []
        if r == 0.0:
            row = [bm.verts.new((0.0, 0.0, z))]
        else:
            for k in range(seg):
                a = k / seg * math.tau + (0.3 if len(vs) % 2 else 0.0)
                rr = r * (0.8 + 0.4 * rnd.random())
                row.append(bm.verts.new((math.cos(a) * rr, math.sin(a) * rr * 0.8, z)))
        vs.append(row)
    for i in range(len(vs) - 1):
        a, b = vs[i], vs[i + 1]
        if len(a) == 1:
            for k in range(seg): bm.faces.new((a[0], b[(k + 1) % seg], b[k]))
        elif len(b) == 1:
            for k in range(seg): bm.faces.new((a[k], a[(k + 1) % seg], b[0]))
        else:
            for k in range(seg): bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for v in bm.verts:
        v.co.x += 0.07 * (v.co.z / 0.45) ** 2          # a gentle bend: it was broken off something larger
        v.co.y += 0.012 * math.sin(v.co.z * 31.0)      # and splintered along its length
    sp = obj_from_bm(bm, "splinter", "emit")
    paint(sp, lambda co, n, o: lin(mix((0.62, 0.6, 0.58), (1.0, 0.98, 0.95), 0.5 + 0.5 * nz(co, 18.0, 3.0))))
    objs.append(sp)
    # a dark crust over part of the splinter (it reads as glowing through cracks, not a plastic crystal)
    for k in range(3):
        z = 0.14 + k * 0.08
        cr = ico(0.035, 1, loc=(0.01 + 0.06 * (z / 0.42) ** 2 + (0.03 if k % 2 else -0.03), (-0.035 if k != 1 else 0.035), z), name="crust")
        cr.scale = Vector((0.9, 0.55, 1.6)); xform(cr)
        displace(cr, 0.008, 9, k)
        paint(cr, stone_paint((0.22, 0.2, 0.19), (0.06, 0.055, 0.05), 9.0, k, 0.0)); objs.append(cr)
    # the broken reliquary cap: an iron collar with three prongs gripping the foot
    col = cyl(0.085, 0.07, 0.07, 8, loc=(0, 0, 0.0), name="collar"); paint(col, iron_paint); set_mat(col, "metal"); objs.append(col)
    rim = cyl(0.09, 0.09, 0.018, 8, loc=(0, 0, 0.065), name="rim"); paint(rim, iron_paint); set_mat(rim, "metal"); objs.append(rim)
    for k in range(3):
        a = k / 3 * math.tau + 0.4
        pr = cyl(0.012, 0.006, 0.13, 4, loc=(0, 0, 0), name="prong")
        place(pr, loc=(math.cos(a) * 0.07, math.sin(a) * 0.06, 0.07), rot=(-math.sin(a) * 0.45, math.cos(a) * 0.45, 0))
        paint(pr, iron_paint); set_mat(pr, "metal"); objs.append(pr)
    # bound cord with a loose end
    for k in range(2):
        cd = cyl(0.066, 0.066, 0.012, 8, loc=(0.004, 0, 0.1 + k * 0.022), name="cord"); cd.scale = Vector((1.0, 0.82, 1.0)); xform(cd)
        paint(cd, lambda co, n, o: lin((0.42, 0.18, 0.12))); set_mat(cd, "cloth"); objs.append(cd)
    tail = box(0.012, 0.006, 0.11, loc=(0.06, 0.0, 0.06), name="cordtail"); tail.rotation_euler = (0, 0.35, 0); xform(tail)
    paint(tail, lambda co, n, o: lin((0.42, 0.18, 0.12))); set_mat(tail, "cloth"); objs.append(tail)
    finish(objs, name, 420)

def gen_ws_marker(name="ws_marker"):
    """a wayside marker: a weathered post with a small roofed niche holding a candle, a pale rag tied on,
    and a few stones heaped at its foot (1.25 m). Marks a wayside spot that has no prop of its own."""
    objs = []
    rnd = random.Random(31)
    post = box(0.13, 0.13, 1.0, loc=(0, 0, 0.5), name="post", bevel=0.015)
    for v in post.data.vertices: v.co.x += 0.03 * (v.co.z / 1.0) ** 2   # leaning a little, years of wind
    paint(post, wood_paint((0.28, 0.22, 0.16), (0.09, 0.07, 0.05), 11.0, 2.0)); objs.append(post)
    # the niche: back, floor, two sides and a little gabled roof
    nz0 = 0.98
    for (sx, sy, sz, x, y, z) in [(0.3, 0.03, 0.26, 0.03, 0.07, nz0 + 0.13), (0.3, 0.2, 0.03, 0.03, 0.0, nz0),
                                  (0.03, 0.2, 0.26, -0.11, 0.0, nz0 + 0.13), (0.03, 0.2, 0.26, 0.17, 0.0, nz0 + 0.13)]:
        b = box(sx, sy, sz, loc=(x, y, z), name="niche", bevel=0.005)
        paint(b, wood_paint((0.26, 0.2, 0.15), (0.08, 0.06, 0.05), 13.0, x * 10)); objs.append(b)
    for sgn in (-1, 1):
        rf = box(0.2, 0.28, 0.025, loc=(0.03 + sgn * 0.08, 0.0, nz0 + 0.31), name="roof", bevel=0.004)
        rf.rotation_euler = (0, sgn * 0.62, 0); xform(rf)
        paint(rf, lambda co, n, o: lin(mix((0.1, 0.09, 0.08), (0.24, 0.23, 0.21), 0.5 + 0.5 * nz(co, 12.0, 1.0)))); objs.append(rf)
    # the candle stub, a drip of wax and its flame (emit)
    cd = cyl(0.025, 0.022, 0.07, 6, loc=(0.03, -0.01, nz0 + 0.015), name="candle"); paint(cd, lambda co, n, o: lin((0.82, 0.76, 0.6))); set_mat(cd, "wax"); objs.append(cd)
    fl = ico(0.018, 1, loc=(0.03, -0.01, nz0 + 0.105), name="flame"); fl.scale = Vector((0.8, 0.8, 1.7)); xform(fl)
    paint(fl, lambda co, n, o: lin((1.0, 0.72, 0.35))); set_mat(fl, "emit"); objs.append(fl)
    # a pale rag knotted round the post, its loose end hanging and lifting in the wind
    kn = cyl(0.085, 0.085, 0.04, 8, loc=(0.02, 0, 0.72), name="knot"); kn.scale = Vector((1.0, 1.0, 1.0)); xform(kn)
    paint(kn, lambda co, n, o: lin((0.62, 0.58, 0.5))); set_mat(kn, "cloth"); objs.append(kn)
    bm = bmesh.new(); pts = []
    for i in range(6):
        for j in range(2):
            u = i / 5.0; v = j
            pts.append(bm.verts.new((0.09 + u * 0.08, -0.03 + v * 0.06 + 0.02 * math.sin(u * 5.0), 0.72 - u * 0.36)))
    for i in range(5):
        a = i * 2
        bm.faces.new((pts[a], pts[a + 2], pts[a + 3], pts[a + 1]))
    rag = obj_from_bm(bm, "rag", "cloth"); m = rag.modifiers.new("s", "SOLIDIFY"); m.thickness = 0.006; apply_mods(rag)
    paint(rag, lambda co, n, o: lin(mix((0.45, 0.42, 0.36), (0.7, 0.66, 0.58), 0.5 + 0.5 * nz(co, 10.0, 2.0)))); objs.append(rag)
    # stones heaped at the foot
    for k in range(6):
        a = k / 6 * math.tau + rnd.random() * 0.5
        r = 0.16 + rnd.random() * 0.08
        st = ico(0.07 + rnd.random() * 0.04, 1, loc=(math.cos(a) * r, math.sin(a) * r, 0.04 + (0.05 if k % 3 == 0 else 0.0)), name="stone")
        st.scale = Vector((1.0, 0.85, 0.7)); xform(st)
        displace(st, 0.015, 5, k); paint(st, stone_paint(STONE, STONE_D, 4.0, k, 0.2)); objs.append(st)
    finish(objs, name, 900)

EXTRA += [gen_shard, gen_ws_marker]

if __name__ == "__main__":
    main()
