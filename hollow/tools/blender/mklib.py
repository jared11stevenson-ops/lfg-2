# mklib: tiny modelling kit for ASHWICK characters (Blender 4.0, no numpy, own GLB writer).
# All public helpers take GODOT coordinates (Y up, -Z forward). Blender is only used for the heavy lifting:
# metaball polygonisation, Skin modifier, Displace/Smooth/Decimate/Bevel/Subsurf, BVH ray casts for AO.
import bpy, bmesh, math, struct, json, random
from mathutils import Vector, Matrix, Euler, Quaternion, noise
from mathutils.bvhtree import BVHTree

MB_K = 1.0 / 0.575          # metaball radius -> visible radius factor (stiffness 2, threshold 0.6)
C = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))   # godot -> blender
CI = C.transposed()

def B(v): return Vector((v[0], -v[2], v[1]))
def G(v): return Vector((v[0], v[2], -v[1]))
def V(x, y=None, z=None):
    if y is None: return Vector(x)
    return Vector((x, y, z))

def srgb2lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

def hexc(h, mul=1.0):
    h = h.lstrip('#')
    r, g, b = int(h[0:2], 16) / 255.0, int(h[2:4], 16) / 255.0, int(h[4:6], 16) / 255.0
    return (r * mul, g * mul, b * mul)          # kept in sRGB, converted at write time

def mix(a, b, t): return tuple(a[i] * (1 - t) + b[i] * t for i in range(3))
def mul(a, k): return tuple(min(1.0, x * k) for x in a)
def dark(a, k): return tuple(x * (1 - k) for x in a)
def light(a, k): return tuple(x + (1 - x) * k for x in a)
def clamp(x, a=0.0, b=1.0): return max(a, min(b, x))
def smooth(e0, e1, x):
    t = clamp((x - e0) / (e1 - e0)) if e1 != e0 else 0.0
    return t * t * (3 - 2 * t)

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def _link(o):
    bpy.context.scene.collection.objects.link(o)
    return o

def _eval_mesh(o):
    dg = bpy.context.evaluated_depsgraph_get()
    return bpy.data.meshes.new_from_object(o.evaluated_get(dg))

_uid = [0]
def _name(p):
    _uid[0] += 1
    return "%s%dx" % (p, _uid[0])   # unique family name, no dots (metaball families fuse by name prefix)

# ------------------------------------------------------------------ material zones (round 4)
# Every vertex carries a zone id (TEXCOORD_0.x) the character shader turns into procedural surface detail:
Z_SKIN, Z_CLOTH, Z_LEATHER, Z_METAL, Z_HAIR, Z_BONE, Z_SMOOTH, Z_WOOD = range(8)
ZC = {}           # colour (rounded sRGB tuple) -> zone, filled per model by the generator
ZDEF = [Z_SKIN]   # fallback zone for organic shells
def zkey(c): return (round(c[0], 3), round(c[1], 3), round(c[2], 3))
def zreg(c, z):
    if c is not None and not callable(c): ZC[zkey(c)] = z
def zreset(default=Z_SKIN):
    ZC.clear(); ZDEF[0] = default
def _zone_of(c, fallback):
    if c is None or callable(c): return fallback
    return ZC.get(zkey(c), fallback)
def _shell_zone(mat, gloss, zone):
    if zone is not None: return zone
    if mat == 'metal': return Z_METAL
    if mat == 'glow': return Z_SMOOTH
    if gloss >= .85: return Z_SMOOTH
    return None

# ------------------------------------------------------------------ elements
# ball(c, r)  ell(c, (ax, ay, az), rot=(rx,ry,rz))  seg(a, b, r, r2=None)
def ball(c, r, col=None, **kw): return dict(t='ball', c=V(c), r=r, col=col, **kw)
def ell(c, ax, col=None, rot=None, **kw): return dict(t='ell', c=V(c), ax=V(ax), col=col, rot=rot, **kw)
def seg(a, b, r, col=None, r2=None, **kw): return dict(t='seg', a=V(a), b=V(b), r=r, r2=r2, col=col, **kw)

def _rotmat(rot):
    return Euler(rot, 'YXZ').to_matrix() if rot else Matrix.Identity(3)

def _el_dist(e, p):
    if e['t'] == 'ball':
        return (p - e['c']).length - e['r']
    if e['t'] == 'ell':
        q = p - e['c']
        if e.get('rot'): q = _rotmat(e['rot']).transposed() @ q
        ax = e['ax']
        k = Vector((q.x / ax.x, q.y / ax.y, q.z / ax.z)).length
        return (k - 1.0) * min(ax)
    a, b = e['a'], e['b']
    ab = b - a
    t = clamp((p - a).dot(ab) / max(ab.length_squared, 1e-9))
    r = e['r'] if e.get('r2') is None else e['r'] + (e['r2'] - e['r']) * t
    return (p - (a + ab * t)).length - r

def _add_mb(mb, e):
    neg = e.get('neg', False)
    st = e.get('stiff', 2.0)
    if e['t'] == 'ball':
        el = mb.elements.new(type='BALL'); el.co = B(e['c']); el.radius = e['r'] * MB_K
    elif e['t'] == 'ell':
        el = mb.elements.new(type='ELLIPSOID'); el.co = B(e['c']); el.radius = MB_K
        ax = e['ax']; el.size_x, el.size_y, el.size_z = ax.x, ax.z, ax.y
        if e.get('rot'):
            el.rotation = (C @ _rotmat(e['rot']) @ CI).to_quaternion()
    else:
        a, b = e['a'], e['b']
        d = b - a; L = d.length
        r = e['r'] if e.get('r2') is None else (e['r'] + e['r2']) * 0.5
        el = mb.elements.new(type='ELLIPSOID'); el.co = B((a + b) * 0.5); el.radius = MB_K
        el.size_x, el.size_y, el.size_z = r, r * e.get('flat', 1.0), L * 0.5 + r * 0.35
        if L > 1e-6:
            el.rotation = Vector((0, 0, 1)).rotation_difference(B(d).normalized())
        if e.get('r2') is not None and abs(e['r'] - e['r2']) > 0.004:
            # taper: add an extra ball at each end sized to the end radius
            for pt, rr in ((a, e['r']), (b, e['r2'])):
                el2 = mb.elements.new(type='BALL'); el2.co = B(pt); el2.radius = rr * MB_K * 0.92; el2.stiffness = st
    el.stiffness = st
    el.use_negative = neg

# ------------------------------------------------------------------ shells
class Shell:
    def __init__(self, mat='body'):
        self.pos = []; self.nrm = []; self.col = []; self.tris = []; self.mat = mat
        self.ao = True; self.gloss = 0.0; self.zone = []; self.cav = []

def _shell_from_mesh(me, mat, smooth_angle=None):
    s = Shell(mat)
    me.calc_loop_triangles()
    if smooth_angle is None:
        for p in me.polygons: p.use_smooth = True
        vmap = {}
        for lt in me.loop_triangles:
            idx = []
            for vi in lt.vertices:
                if vi not in vmap:
                    vmap[vi] = len(s.pos)
                    s.pos.append(G(me.vertices[vi].co)); s.nrm.append(G(me.vertices[vi].normal))
                idx.append(vmap[vi])
            s.tris.append((idx[0], idx[1], idx[2]))   # glTF wants CCW, same as Blender
    else:
        for p in me.polygons: p.use_smooth = True
        cn = None
        if hasattr(me, 'set_sharp_from_angle'):
            me.set_sharp_from_angle(angle=smooth_angle); cn = me.corner_normals
        else:
            me.use_auto_smooth = True; me.auto_smooth_angle = smooth_angle
            me.calc_normals_split()
        vmap = {}
        for lt in me.loop_triangles:
            idx = []
            for k, li in enumerate(lt.loops):
                vi = lt.vertices[k]
                n = (cn[li].vector if cn is not None else me.loops[li].normal)
                key = (vi, round(n.x, 3), round(n.y, 3), round(n.z, 3))
                if key not in vmap:
                    vmap[key] = len(s.pos)
                    s.pos.append(G(me.vertices[vi].co)); s.nrm.append(G(n).normalized())
                idx.append(vmap[key])
            s.tris.append((idx[0], idx[1], idx[2]))
    return s

_texcache = {}
def _tex(kind, scale, extra=None):
    key = (kind, round(scale, 4), str(extra))
    if key in _texcache: return _texcache[key]
    t = bpy.data.textures.new(_name('tx'), type=kind)
    if hasattr(t, 'noise_scale'): t.noise_scale = scale
    if kind == 'VORONOI':
        t.distance_metric = 'DISTANCE'; t.color_mode = 'INTENSITY'
    if kind == 'MUSGRAVE':
        t.musgrave_type = 'RIDGED_MULTIFRACTAL' if extra == 'ridge' else 'FBM'
    if kind == 'CLOUDS':
        t.noise_depth = 3
    _texcache[key] = t
    return t

def _apply_mods(o, disp=None, smooth_iter=0, tris=None, bevel=None, subsurf=0, solid=0.0, stretch=None, weld=False, sym=False):
    if weld:
        m = o.modifiers.new('wd', 'WELD'); m.merge_threshold = 0.0005
    if bevel:
        m = o.modifiers.new('bv', 'BEVEL'); m.width = bevel; m.segments = 2; m.limit_method = 'ANGLE'
    if subsurf:
        m = o.modifiers.new('ss', 'SUBSURF'); m.levels = subsurf; m.render_levels = subsurf
    if solid:
        m = o.modifiers.new('so', 'SOLIDIFY'); m.thickness = solid; m.offset = 0.0
    for d in (disp or []):
        kind, scale, strength = d[0], d[1], d[2]
        m = o.modifiers.new('dp', 'DISPLACE')
        m.texture = _tex(kind, scale, d[3] if len(d) > 3 else None)
        m.strength = strength; m.mid_level = 0.5
        if stretch is not None:
            emp = bpy.data.objects.new(_name('em'), None); _link(emp)
            emp.scale = B(stretch)
            emp.scale = Vector((abs(emp.scale.x), abs(emp.scale.y), abs(emp.scale.z)))
            m.texture_coords = 'OBJECT'; m.texture_coords_object = emp
        else:
            m.texture_coords = 'GLOBAL'
    if smooth_iter:
        m = o.modifiers.new('sm', 'SMOOTH'); m.iterations = smooth_iter; m.factor = 0.5
    if tris:
        dg = bpy.context.evaluated_depsgraph_get()
        me = o.evaluated_get(dg).data
        me.calc_loop_triangles()
        n = len(me.loop_triangles)
        if n > tris:
            m = o.modifiers.new('dc', 'DECIMATE'); m.ratio = tris / float(n); m.use_collapse_triangulate = True
            if sym: m.use_symmetry = True; m.symmetry_axis = 'X'   # mirrored collapse: faces stay symmetric

def organic(els, res=0.022, tris=1200, disp=None, smooth_iter=1, mat='body', stretch=None, threshold=0.6, painter=None, gloss=0.0, sym=False, zone=None):
    """Fused organic shell from metaball elements; vertex colours from the nearest element."""
    mb = bpy.data.metaballs.new(_name('mbd'))
    mb.resolution = mb.render_resolution = res; mb.threshold = threshold
    for e in els: _add_mb(mb, e)
    mo = _link(bpy.data.objects.new(_name('mb'), mb))
    me0 = _eval_mesh(mo)
    bpy.data.objects.remove(mo); bpy.data.metaballs.remove(mb)
    if len(me0.vertices) == 0:
        return None
    o = _link(bpy.data.objects.new(_name('om'), me0))
    _apply_mods(o, disp=disp, smooth_iter=smooth_iter, tris=tris, stretch=stretch, sym=sym)
    me = _eval_mesh(o)
    bpy.data.objects.remove(o)
    s = _shell_from_mesh(me, mat)
    pos_els = [e for e in els if not e.get('neg') and e.get('col') is not None]
    for i, p in enumerate(s.pos):
        best = None; bd = 1e9; second = None; sd = 1e9
        for e in pos_els:
            d = _el_dist(e, p) - e.get('prio', 0.0)
            if d < bd: second, sd = best, bd; best, bd = e, d
            elif d < sd: second, sd = e, d
        c = _ecol(best, p, s.nrm[i]) if best else (0.5, 0.5, 0.5)
        if second is not None and second['col'] is not best['col']:
            bw = best.get('blend', 0.012)
            t = 0.5 * (1.0 - smooth(0.0, bw, sd - bd))
            if t > 0.001: c = mix(c, _ecol(second, p, s.nrm[i]), t)
        zf = _shell_zone(mat, gloss, zone)
        if zf is None:
            zf = best.get('z', _zone_of(best['col'], ZDEF[0])) if best else ZDEF[0]
        if painter: c = painter(p, s.nrm[i], c)
        s.col.append(c)
        s.zone.append(_zone_of(c, zf) if zone is None else zone)
    s.gloss = gloss
    return s

def _ecol(e, p, n):
    c = e['col']
    return c(p, n) if callable(c) else c

def hard(verts, faces, col, mat='body', smooth_angle=0.7, bevel=None, subsurf=0, disp=None, solid=0.0, tris=None, xf=None, painter=None, gloss=0.0, smooth_iter=0, stretch=None, zone=None):
    """Hard-surface / prop shell from python verts (godot) + faces."""
    me = bpy.data.meshes.new(_name('hm'))
    vb = [B(xf @ V(v)) if xf else B(v) for v in verts]
    me.from_pydata(vb, [], faces); me.update()
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    o = _link(bpy.data.objects.new(_name('ho'), me))
    _apply_mods(o, disp=disp, smooth_iter=smooth_iter, tris=tris, bevel=bevel, subsurf=subsurf, solid=solid, stretch=stretch)
    me2 = _eval_mesh(o)
    bpy.data.objects.remove(o)
    s = _shell_from_mesh(me2, mat, smooth_angle if smooth_angle is not None else None)
    zf = _shell_zone(mat, gloss, zone)
    if zf is None: zf = _zone_of(col, ZDEF[0])
    for i, p in enumerate(s.pos):
        c = col(p, s.nrm[i]) if callable(col) else col
        if painter: c = painter(p, s.nrm[i], c)
        s.col.append(c)
        s.zone.append(_zone_of(c, zf) if zone is None else zone)
    s.gloss = gloss
    return s

def skin(points, edges, radii, col, mat='body', subsurf=2, disp=None, tris=None, smooth_angle=None, painter=None, gloss=0.0, zone=None):
    """Skin-modifier shell over a vertex skeleton (horns, antlers, tails, tentacles, claws)."""
    me = bpy.data.meshes.new(_name('sk'))
    me.from_pydata([B(p) for p in points], edges, []); me.update()
    o = _link(bpy.data.objects.new(_name('so'), me))
    sm = o.modifiers.new('skin', 'SKIN'); sm.use_smooth_shade = True; sm.branch_smoothing = 0.5
    sv = me.skin_vertices[0].data
    for i, r in enumerate(radii):
        rr = r if isinstance(r, (tuple, list)) else (r, r)
        sv[i].radius = rr
        sv[i].use_root = (i == 0)
    _apply_mods(o, disp=disp, subsurf=subsurf, tris=tris)
    me2 = _eval_mesh(o)
    bpy.data.objects.remove(o)
    s = _shell_from_mesh(me2, mat, smooth_angle)
    zf = _shell_zone(mat, gloss, zone)
    if zf is None: zf = _zone_of(col, ZDEF[0])
    for i, p in enumerate(s.pos):
        c = col(p, s.nrm[i]) if callable(col) else col
        if painter: c = painter(p, s.nrm[i], c)
        s.col.append(c)
        s.zone.append(_zone_of(c, zf) if zone is None else zone)
    s.gloss = gloss
    return s

# ------------------------------------------------------------------ python primitive generators (godot coords)
def lathe(profile, seg=16, y_axis=True, cap=True):
    """profile: [(radius, y), ...] bottom->top around +Y."""
    verts = []; faces = []
    n = len(profile)
    for (r, y) in profile:
        for k in range(seg):
            a = k / seg * math.tau
            verts.append((math.cos(a) * r, y, math.sin(a) * r))
    for i in range(n - 1):
        for k in range(seg):
            a = i * seg + k; b = i * seg + (k + 1) % seg
            faces.append((a, b, b + seg, a + seg))
    if cap:
        if profile[0][0] > 1e-4:
            verts.append((0, profile[0][1], 0)); c0 = len(verts) - 1
            for k in range(seg): faces.append((c0, (k + 1) % seg, k))
        if profile[-1][0] > 1e-4:
            verts.append((0, profile[-1][1], 0)); c1 = len(verts) - 1
            base = (n - 1) * seg
            for k in range(seg): faces.append((c1, base + k, base + (k + 1) % seg))
    return verts, faces

def box(sx, sy, sz, c=(0, 0, 0)):
    x, y, z = sx / 2, sy / 2, sz / 2
    v = [(-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z), (-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z)]
    v = [(a + c[0], b + c[1], d + c[2]) for a, b, d in v]
    f = [(0, 1, 2, 3), (5, 4, 7, 6), (4, 0, 3, 7), (1, 5, 6, 2), (3, 2, 6, 7), (4, 5, 1, 0)]
    return v, f

def extrude_profile(pts2d, depth, plane='xy'):
    """Closed 2D outline (x,y) extruded along z by depth (centred)."""
    n = len(pts2d); verts = []; faces = []
    for z in (-depth / 2, depth / 2):
        for (x, y) in pts2d: verts.append((x, y, z))
    faces.append(tuple(range(n - 1, -1, -1)))
    faces.append(tuple(range(n, 2 * n)))
    for i in range(n):
        j = (i + 1) % n
        faces.append((i, j, n + j, n + i))
    return verts, faces

def merge(*parts):
    verts = []; faces = []
    for v, f in parts:
        o = len(verts); verts += list(v); faces += [tuple(i + o for i in ff) for ff in f]
    return verts, faces

def xform(vf, m=None, t=(0, 0, 0), s=None):
    v, f = vf
    out = []
    for p in v:
        q = V(p)
        if s is not None: q = Vector((q.x * s[0], q.y * s[1], q.z * s[2]))
        if m is not None: q = m @ q
        out.append(tuple(q + V(t)))
    return out, f

def rot(rx=0.0, ry=0.0, rz=0.0):
    return Euler((rx, ry, rz), 'YXZ').to_matrix()

def uvsphere(r, c=(0, 0, 0), seg=10, rings=7, sc=(1, 1, 1)):
    prof = []
    for i in range(rings + 1):
        a = -math.pi / 2 + math.pi * i / rings
        prof.append((max(math.cos(a) * r, 0.0), math.sin(a) * r))
    v, f = lathe(prof, seg, cap=False)
    return xform((v, f), t=c, s=sc)

# ------------------------------------------------------------------ baking: AO, cavity, grime
_DIRS = None
def _hemi_dirs(n=14):
    global _DIRS
    if _DIRS is None:
        rnd = random.Random(7); out = []
        for i in range(n):
            u = (i + 0.5) / n; ph = i * 2.39996
            r = math.sqrt(u); out.append((r * math.cos(ph), r * math.sin(ph), math.sqrt(max(0.0, 1 - u))))
        _DIRS = out
    return _DIRS

def bake(shells, ao_dist=0.22, ao_k=0.8, cav_k=1.6, floor_ao=True, grime=0.18, seed=1, height=2.0):
    """shells: list of Shell in world (assembled) coords. Multiplies AO + cavity + grime into colours."""
    allv = []; allt = []
    for s in shells:
        if s.mat == 'glow': continue
        o = len(allv); allv += s.pos; allt += [(a + o, b + o, c + o) for a, b, c in s.tris]
    tree = BVHTree.FromPolygons(allv, allt, all_triangles=True) if allt else None
    dirs = _hemi_dirs()
    for s in shells:
        if s.mat == 'glow':
            continue
        # neighbour lists for cavity
        nb = [set() for _ in s.pos]
        for a, b, c in s.tris:
            nb[a].update((b, c)); nb[b].update((a, c)); nb[c].update((a, b))
        newc = []
        for i, p in enumerate(s.pos):
            n = s.nrm[i]
            occ = 0.0
            if tree and s.ao:
                t1 = n.orthogonal().normalized(); t2 = n.cross(t1)
                org = p + n * 0.006
                for dx, dy, dz in dirs:
                    d = (t1 * dx + t2 * dy + n * dz)
                    hit = tree.ray_cast(org, d, ao_dist)
                    if hit[0] is not None:
                        occ += 1.0 - hit[3] / ao_dist * 0.6
                occ /= len(dirs)
            ao = 1.0 - ao_k * getattr(s, 'ao_mul', 1.0) * occ
            if floor_ao:
                ao *= 0.62 + 0.38 * smooth(0.0, 0.35, p.y)
            # cavity: neighbours above tangent plane => concave
            cv = 0.0
            for j in nb[i]:
                d = s.pos[j] - p
                L = d.length
                if L > 1e-6: cv += n.dot(d) / L
            cv = cv / max(1, len(nb[i]))
            cav = 1.0 - clamp(cv * cav_k * getattr(s, 'cav_mul', 1.0), -0.25, 0.55)
            s.cav.append(clamp(0.5 + cv * 2.2 - occ * 0.5, 0.0, 1.0))   # shader: <.5 convex edge (wear), >.5 crease/occluded
            # grime: low-frequency noise + top-light gradient
            nz = noise.noise(p * 7.0 + Vector((seed, seed * 2, 0))) * 0.5 + noise.noise(p * 23.0) * 0.25
            g = 1.0 + grime * 0.4 * getattr(s, 'grime_mul', 1.0) * nz
            # v0.95 Ashen painted look: vertical value gradient (dark feet -> lighter shoulders/head),
            # brighter top-facing planes, painted highlight on convex top edges, cool-tinted occlusion.
            grad = (0.68 + 0.38 * smooth(0.0, height * 0.85, p.y)) if floor_ao else (0.9 + 0.12 * smooth(-height * .5, height * .5, p.y))
            top = grad * (0.93 + 0.09 * smooth(-0.4, 0.8, n.y))
            if cv < 0.0 and n.y > 0.2:
                top *= 1.0 + min(0.22, -cv * 2.2) * smooth(0.2, 0.9, n.y)
            k = clamp(ao * cav * g * top, 0.16, 1.25)
            c = s.col[i]
            cool = clamp(occ * 1.4 + max(0.0, cv) * 1.5)
            newc.append((clamp(c[0] * k * (1.0 - 0.1 * cool)), clamp(c[1] * k * (1.0 - 0.03 * cool)), clamp(c[2] * k * (1.0 + 0.05 * cool))))
        s.col = newc

# ------------------------------------------------------------------ GLB writer
MATS = ['body', 'glow', 'metal', 'cloth', 'ghost']

def write_glb(path, nodes, linear=True):
    """nodes: list of (name, [Shell], offset Vector to subtract (pivot world pos))."""
    bin_ = bytearray(); views = []; accs = []; meshes = []; gnodes = []
    used_mats = []
    def view(data, target=None):
        while len(bin_) % 4: bin_.append(0)
        off = len(bin_); bin_.extend(data)
        v = {"buffer": 0, "byteOffset": off, "byteLength": len(data)}
        if target: v["target"] = target
        views.append(v); return len(views) - 1
    def acc(vi, ctype, count, typ, mn=None, mx=None):
        a = {"bufferView": vi, "componentType": ctype, "count": count, "type": typ}
        if mn is not None: a["min"] = mn; a["max"] = mx
        accs.append(a); return len(accs) - 1
    for name, shells, off in nodes:
        groups = {}
        for s in shells:
            if s is None or not s.tris: continue
            # round 4: one surface per node; zones carry the material variation. Only glow stays apart.
            groups.setdefault('glow' if s.mat == 'glow' else ('ghost' if s.mat == 'ghost' else 'body'), []).append(s)
        if not groups: continue
        prims = []
        for mat, ss in groups.items():
            P = []; N = []; Cc = []; I = []; UV = []
            for s in ss:
                o = len(P)
                for i, p in enumerate(s.pos):
                    z = s.zone[i] if i < len(s.zone) else ZDEF[0]
                    UV.append(((z + 0.5) / 8.0, s.cav[i] if i < len(s.cav) else 0.5))
                    P.append(p - off); N.append(s.nrm[i]); c = s.col[i]
                    if linear: c = tuple(srgb2lin(x) for x in c)
                    Cc.append((c[0], c[1], c[2], s.gloss))
                I += [(a + o, b + o, c + o) for a, b, c in s.tris]
            pb = b''.join(struct.pack('<3f', p.x, p.y, p.z) for p in P)
            nb = b''.join(struct.pack('<3f', n.x, n.y, n.z) for n in N)
            cb = b''.join(struct.pack('<4f', *c) for c in Cc)
            ub = b''.join(struct.pack('<2f', *u) for u in UV)
            big = len(P) > 65535
            ib = b''.join(struct.pack('<3I' if big else '<3H', *t) for t in I)
            mn = [min(p[k] for p in P) for k in range(3)]; mx = [max(p[k] for p in P) for k in range(3)]
            pa = acc(view(pb, 34962), 5126, len(P), "VEC3", mn, mx)
            na = acc(view(nb, 34962), 5126, len(N), "VEC3")
            ca = acc(view(cb, 34962), 5126, len(Cc), "VEC4")
            ua = acc(view(ub, 34962), 5126, len(UV), "VEC2")
            ia = acc(view(ib, 34963), 5125 if big else 5123, len(I) * 3, "SCALAR")
            if mat not in used_mats: used_mats.append(mat)
            prims.append({"attributes": {"POSITION": pa, "NORMAL": na, "COLOR_0": ca, "TEXCOORD_0": ua}, "indices": ia, "material": used_mats.index(mat)})
        meshes.append({"name": name, "primitives": prims})
        gnodes.append({"name": name, "mesh": len(meshes) - 1})
    while len(bin_) % 4: bin_.append(0)
    j = {"asset": {"version": "2.0", "generator": "ashwick-mklib"}, "scene": 0,
         "scenes": [{"nodes": list(range(len(gnodes)))}], "nodes": gnodes, "meshes": meshes,
         "materials": [{"name": m, "pbrMetallicRoughness": {"baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0.0, "roughnessFactor": 0.8}} for m in used_mats],
         "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(bin_)}]}
    js = json.dumps(j, separators=(',', ':')).encode()
    while len(js) % 4: js += b' '
    total = 12 + 8 + len(js) + 8 + len(bin_)
    with open(path, 'wb') as f:
        f.write(struct.pack('<4sII', b'glTF', 2, total))
        f.write(struct.pack('<I4s', len(js), b'JSON')); f.write(js)
        f.write(struct.pack('<I4s', len(bin_), b'BIN\x00')); f.write(bin_)
    ntri = sum(len(s.tris) for _, ss, _ in nodes for s in ss if s)
    return ntri

def cleanup():
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    for m in list(bpy.data.meshes): bpy.data.meshes.remove(m)

def arc_lathe(profile, seg, a0, a1):
    """Open lathe arc (no caps) from angle a0 to a1 around +Y. profile: [(radius, y), ...]."""
    verts = []; faces = []; n = len(profile)
    for (r, y) in profile:
        for k in range(seg + 1):
            a = a0 + (a1 - a0) * k / seg
            verts.append((math.cos(a) * r, y, math.sin(a) * r))
    for i in range(n - 1):
        for k in range(seg):
            a = i * (seg + 1) + k
            faces.append((a, a + 1, a + seg + 2, a + seg + 1))
    return verts, faces
