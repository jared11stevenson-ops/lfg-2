# Noah, stages 1-2: aged sculpt on a CC0 anatomical base (Blender Studio Human Base Meshes), garments draped by cloth simulation.
#   python noah_build.py base.blend outdir [--quick] [young | woman]
import sys, os; sys.path.insert(0, os.path.dirname(__file__)); from common import *
import bmesh; from scipy.spatial import ConvexHull; from mathutils.bvhtree import BVHTree; from mathutils import noise as mn
src, D = sys.argv[1:3]; WOMAN = 'woman' in sys.argv; AGE = .12 if WOMAN or 'young' in sys.argv else 1; sc = reset(); ops = bpy.ops; link = sc.collection.objects.link
def sel(*o): ops.object.select_all(action='DESELECT'); [x.select_set(True) for x in o]; bpy.context.view_layer.objects.active = o[-1]
def get(me, a='co'): v = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get(a, v); return v.reshape(-1, 3)
def put(me, v): me.vertices.foreach_set('co', v.astype(np.float32).ravel()); me.update()
sm = lambda a, b, t: (lambda t: t * t * (3 - 2 * t))(np.clip((t - a) / (b - a), 0, 1)); ball = lambda c, p, r: np.exp(-(((p - np.array(c)) / np.array(r)) ** 2).sum(1)); two = lambda c, p, r: ball(c, p, r) + ball((-c[0], c[1], c[2]), p, r)
with bpy.data.libraries.load(src) as (a, b): b.objects = ['GEO-body_male_realistic', 'GEO-body_male_realistic.eye.L'] + (['GEO-body_female_realistic'] if WOMAN else [])
o, eye = b.objects[:2]; [link(x) for x in b.objects]; eye.parent = None; ec = eye.location.copy() - o.location; er = max(eye.dimensions) / 2; bpy.context.view_layer.update(); eb = [eye.matrix_world @ Vector(c) for c in eye.bound_box]; ec = sum(eb, Vector()) / 8 - o.location; er = (max(c.x for c in eb) - min(c.x for c in eb)) / 2; bpy.data.objects.remove(eye); print('eye', ec[:], er)
if WOMAN: # the two bases share one topology: her face and slighter build, his joints, so one skeleton serves everyone
    f = b.objects[2]; mv, fv = get(o.data), get(f.data); print('same order', float(np.linalg.norm(mv - fv, axis=1).max())); z = mv[:, 2]; hd = sm(1.36, 1.45, z) * (np.abs(mv[:, 0]) < .14); fv[:, 2] += .0393 * hd; w = np.maximum(hd, .75 * sm(.55, .8, z) * sm(.24, .17, np.abs(mv[:, 0]))); put(f.data, mv * (1 - w[:, None]) + fv * w[:, None]); bpy.data.objects.remove(o); o = f
def level(n): o.modifiers[0].levels = n; o.modifiers[0].show_viewport = n > 0; dg = bpy.context.evaluated_depsgraph_get(); dg.update(); return bpy.data.meshes.new_from_object(o.evaluated_get(dg))
def age(me): # six centuries in the sun: hollow cheeks and temples, heavy brow, bags, bigger nose and ears, lean neck
    p = get(me); n = get(me, 'normal'); d = -.0045 * two((.055, -.115, 1.522), p, (.017, .03, .018)) - .003 * two((.068, -.085, 1.605), p, (.016, .03, .018)) + .0026 * two((.03, -.143, 1.594), p, (.022, .015, .007)) + .0018 * two((.034, -.13, 1.557), p, (.014, .02, .005)) - .0014 * two((.034, -.13, 1.549), p, (.015, .02, .004)) + .0022 * two((.056, -.11, 1.556), p, (.014, .03, .009)) + .0026 * ball((0, -.166, 1.537), p, (.014, .02, .011)) + .0022 * ball((0, -.15, 1.562), p, (.007, .02, .011)) + .0018 * two((.017, -.15, 1.533), p, (.007, .015, .007)) - .0012 * ball((0, -.16, 1.5), p, (.022, .02, .006)) + .002 * two((.086, -.03, 1.56), p, (.01, .03, .03)) - .003 * two((.035, -.07, 1.43), p, (.012, .03, .03))
    fold = np.minimum(np.abs(np.abs(p[:, 0]) - (.020 + (1.545 - p[:, 2]) * .42)), 1); d += -.0018 * np.exp(-(fold / .0022) ** 2) * sm(1.492, 1.505, p[:, 2]) * sm(1.55, 1.54, p[:, 2]) * (p[:, 1] < -.1)
    d = d * AGE; p = p + n * d[:, None]; lid = two((.034, -.128, 1.583), p, (.02, .02, .0045)); p[:, 2] -= AGE * .0022 * lid * (p[:, 1] < -.1); lobe = two((.087, -.03, 1.53), p, (.01, .02, .014)); p[:, 2] -= AGE * .005 * lobe; put(me, p); return me
hi = bpy.data.objects.new('skin_hi', age(level(2))); mid = bpy.data.objects.new('mid', age(level(1))); low = bpy.data.objects.new('skin', age(level(0))); [link(x) for x in (hi, mid, low)]; bpy.data.objects.remove(o)
# ---- tunic pattern: the body blown up, joined to a wide skirt and sleeves, opened at neck, wrists and hem
def tube(name, rings, seg=96): # rings: centre, half-width x, half-depth y, axis tilt handled by explicit points
    vs, fs = [], []
    for R in rings: vs += R
    m = len(rings[0])
    for i in range(len(rings) - 1):
        for j in range(m): k = (j + 1) % m; fs.append((i * m + j, i * m + k, (i + 1) * m + k, (i + 1) * m + j))
    fs += [tuple(range(m))[::-1], tuple(range((len(rings) - 1) * m, len(rings) * m))]; me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); ob = bpy.data.objects.new(name, me); link(ob); return ob
def ring(c, ax, bx, r1, r2, seg=72, wob=0, k=9): return [tuple(Vector(c) + (Vector(ax) * math.cos(t) * r1 + Vector(bx) * math.sin(t) * r2) * (1 + wob * math.sin(k * t))) for t in np.linspace(0, math.tau, seg, endpoint=False)]
X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)
def shell(name, off, zneck, hem, skirt, sleeve, arm_end, vox):
    b = mid.copy(); b.data = mid.data.copy(); link(b); p = get(b.data); n = get(b.data, 'normal'); put(b.data, p + n * off); bm = bmesh.new(); bm.from_mesh(b.data); bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z > 1.47 or v.co.z < .8 or abs(v.co.x) > arm_end], context='VERTS'); bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0); bm.to_mesh(b.data); bm.free()
    parts = [b, tube('sk', [ring((0, -.02, z), X, Y, r1, r2, wob=w) for z, r1, r2, w in skirt])]
    for s in (1, -1):
        if sleeve: P = [Vector((s * x, y, z)) for x, y, z, _ in sleeve]; ax = (P[-1] - P[0]).normalized(); u = ax.cross(Vector(Y)).normalized(); v = ax.cross(u).normalized(); R = [ring(p, u, v, r[3], r[3] * .9) for p, r in zip(P, sleeve)]; parts.append(tube('sl', R if s > 0 else R))
    for q in parts[1:]: bm = bmesh.new(); bm.from_mesh(q.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(q.data); bm.free()
    sel(*parts[1:], b); ops.object.join(); b.name = name; r = b.modifiers.new('r', 'REMESH'); r.mode = 'VOXEL'; r.voxel_size = vox; ops.object.modifier_apply(modifier='r'); s = b.modifiers.new('s', 'SMOOTH'); s.factor = .5; s.iterations = 6; ops.object.modifier_apply(modifier='s'); return b
def cut(b, kill):
    bm = bmesh.new(); bm.from_mesh(b.data); bmesh.ops.delete(bm, geom=[f for f in bm.faces if kill(f.calc_center_median())], context='FACES'); 
    seen, best = set(), []
    for v in bm.verts: # keep the outer shell only
        if v in seen: continue
        st, comp = [v], []; seen.add(v)
        while st:
            x = st.pop(); comp.append(x)
            for e in x.link_edges:
                w = e.other_vert(x)
                if w not in seen: seen.add(w); st.append(w)
        if len(comp) > len(best): best = comp
    keep = set(best); bmesh.ops.delete(bm, geom=[v for v in bm.verts if v not in keep], context='VERTS'); 
    rim = [v for v in bm.verts if v.is_boundary] # the cut follows the voxel grid; relax it into a clean hem
    for _ in range(14):
        new = {v: (v.co + sum((e.other_vert(v).co for e in v.link_edges if e.is_boundary), Vector()) / 2) / 2 for v in rim if sum(e.is_boundary for e in v.link_edges) == 2}
        for v, c in new.items(): v.co = c
    for _ in range(6): bmesh.ops.smooth_vert(bm, verts=[v for v in bm.verts if not v.is_boundary and any(e.other_vert(v).is_boundary for e in v.link_edges)], factor=.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bm.to_mesh(b.data); bm.free(); b.data.polygons.foreach_set('use_smooth', [True] * len(b.data.polygons)); return b
wr = Vector((.315, -.05, 1.01)); el = Vector((.20, .0, 1.27)); axd = (wr - el).normalized()
tun = shell('tunic_hi', .016, 1.43, .3, [(1.12, .19, .15, 0), (1.0, .2, .16, .02), (.8, .235, .185, .05), (.5, .275, .22, .07), (.24, .30, .25, .08)], [(.17, .012, 1.325, .08), (.23, 0, 1.21, .085), (.30, -.02, 1.07, .09), (.365, -.065, .92, .1)], .33, .0105)
cut(tun, lambda c: c.z < .27 or abs(c.x) > .2 and c.z > .82 and not (AGE < 1 and c.z < .96 and (c.x / .235) ** 2 + ((c.y + .02) / .185) ** 2 < 1.12) and (Vector((abs(c.x), c.y, c.z)) - wr).dot(axd) > .0 or c.z > 1.447 - .35 * max(0, -c.y - .02) or (c.y < 0 and abs(c.x) < .02 + .0 * c.z and c.z > 1.31 + abs(c.x) * 4))
def collide(ob, th=.004): m = ob.modifiers.new('c', 'COLLISION'); ob.collision.thickness_outer = th; ob.collision.cloth_friction = 12
def drape(ob, frames, waist=None, mass=.25, bend=.6, selfc=False, pin=None):
    m = ob.modifiers.new('cl', 'CLOTH'); s = m.settings; s.quality = 6; s.mass = mass; s.tension_stiffness = s.compression_stiffness = 18; s.shear_stiffness = 6; s.bending_stiffness = bend; s.air_damping = 2; c = m.collision_settings; c.distance_min = .005; c.collision_quality = 3; c.use_self_collision = selfc; c.self_distance_min = .004
    if waist: g = ob.vertex_groups.new(name='w'); p = get(ob.data); w = np.exp(-((p[:, 2] - waist) / .028) ** 2) * (np.abs(p[:, 0]) < .23); [g.add([int(i)], float(w[i]), 'REPLACE') for i in np.nonzero(w > .03)[0]]; s.vertex_group_shrink = 'w'; s.shrink_min = 0; s.shrink_max = .42
    if pin is not None: g = ob.vertex_groups.new(name='p'); p = get(ob.data); w = pin(p); [g.add([int(i)], float(w[i]), 'REPLACE') for i in np.nonzero(w > .02)[0]]; s.vertex_group_mass = 'p'
    m.point_cache.frame_start = 1; m.point_cache.frame_end = frames
    for f in range(1, frames + 1): sc.frame_set(f)
    sel(ob); ops.object.modifier_apply(modifier='cl'); ob.vertex_groups.clear()
collide(mid); print('tunic', len(tun.data.vertices)); drape(tun, 46, waist=1.03, pin=lambda p: .9 * (p[:, 2] > 1.425)); collide(tun, .003)
# ---- sash: wrapped around the gathered waist, knotted, two hanging ends
bvh = BVHTree.FromObject(tun, bpy.context.evaluated_depsgraph_get()); M = 72; vs, fs = [], []; prof = [(-.034, .001), (-.03, .006), (-.012, .0085), (.004, .006), (.014, .009), (.03, .006), (.034, .001)]; c0 = Vector((0, -.03, 1.03))
for j in range(M):
    t = math.tau * j / M; dr = Vector((math.sin(t), -math.cos(t), 0)); hits = [bvh.ray_cast(c0 + Vector((0, 0, z)), dr) for z in (-.025, 0, .025)]; r = max([h[3] for h in hits if h[0]] or [.13]); r = min(r, 1 / math.hypot(math.sin(t) / .185, math.cos(t) / .175)); tilt = .008 * math.cos(t); vs += [tuple(c0 + dr * (r + e) + Vector((0, 0, z - tilt))) for z, e in prof]
q = len(prof)
for j in range(M): k = (j + 1) % M; fs += [(j * q + i, k * q + i, k * q + i + 1, j * q + i + 1) for i in range(q - 1)]
fr = c0 + Vector((0, 0, 0)); fy = min(v[1] for v in vs) - .003
for s, L, x in ((1, .26, .012), (-1, .21, -.018)):
    b = len(vs); n = 9
    for i in range(n):
        u = i / (n - 1); z = 1.03 - L * u; y = min(fy, *[(h[0].y - .007 if h[0] else fy) for h in [bvh.ray_cast(Vector((x, -.6, z)), Vector((0, 1, 0)))]]) if u > .1 else fy; w = .013 + .010 * u; xx = x + s * .02 * u; vs += [(xx - w, y, z), (xx, y - .004, z), (xx + w, y, z)]
    for i in range(n - 1): fs += [(b + i * 3, b + i * 3 + 1, b + i * 3 + 4, b + i * 3 + 3), (b + i * 3 + 1, b + i * 3 + 2, b + i * 3 + 5, b + i * 3 + 4)]
me = bpy.data.meshes.new('sash'); me.from_pydata(vs, [], fs); sash = bpy.data.objects.new('sash', me); link(sash); ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=8, radius=.021, location=(0, fy - .004, 1.03)); kn = bpy.context.object; kn.scale = (1.15, .7, .9); ops.object.transform_apply(scale=True, location=True); sel(kn, sash); ops.object.join(); sash.data.polygons.foreach_set('use_smooth', [True] * len(sash.data.polygons))
collide(sash, .004)
if WOMAN: # a veil: the head and shoulders blown up, flared, opened at the face and draped
    bb = mid.copy(); bb.data = mid.data.copy(); link(bb); p = get(bb.data); n = get(bb.data, 'normal'); put(bb.data, p + n * .020); bm = bmesh.new(); bm.from_mesh(bb.data); bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < 1.24 or abs(v.co.x) > .22], context='VERTS'); bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0); bm.to_mesh(bb.data); bm.free()
    q = tube('vl', [ring((0, y, z), X, Y, r1, r2, wob=w) for y, z, r1, r2, w in ((-.045, 1.66, .070, .085, 0), (-.035, 1.58, .108, .118, 0), (-.01, 1.46, .125, .115, .01), (0, 1.36, .180, .128, .02), (0, 1.24, .205, .140, .04), (0, 1.02, .215, .150, .06))]); bm = bmesh.new(); bm.from_mesh(q.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(q.data); bm.free(); sel(q, bb); ops.object.join(); bb.name = 'mantle_hi'; r = bb.modifiers.new('r', 'REMESH'); r.mode = 'VOXEL'; r.voxel_size = .0095; ops.object.modifier_apply(modifier='r'); s = bb.modifiers.new('s', 'SMOOTH'); s.factor = .5; s.iterations = 8; ops.object.modifier_apply(modifier='s'); man = bb
    cut(man, lambda c: c.z < 1.06 + .10 * max(0, -c.y / .2) or (c.y < -.035 and ((c.x / .073) ** 2 + ((c.z - 1.555) / .092) ** 2 < 1 or c.z < 1.53 and abs(c.x) < .066 + .10 * max(0, 1.44 - c.z)))); drape(man, 44, bend=.5, mass=.18, pin=lambda p: .85 * sm(1.60, 1.66, p[:, 2]) * (p[:, 1] < .05))
else: man = shell('mantle_hi', .042, 1.44, .3, [(1.15, .235, .19, 0), (.95, .245, .2, .03), (.7, .275, .23, .05), (.36, .31, .27, .07)], [(.17, .012, 1.335, .1), (.23, 0, 1.23, .115)], .2, .012)
if not WOMAN: cut(man, lambda c: c.z < .40 or abs(c.x) > .225 + max(0, 1.12 - c.z) * .2 and c.z > .98 or c.z > 1.435 - .3 * max(0, -c.y) or (c.y < -.02 and abs(c.x) < .055 + .02 * (1.42 - c.z)))
print('mantle', len(man.data.vertices)); WOMAN or drape(man, 40, bend=1.2, pin=lambda p: .8 * ((p[:, 2] > 1.40) & (np.abs(p[:, 0]) < .13)))
for g in (tun, man): s = g.modifiers.new('s', 'SUBSURF'); s.levels = 1; sel(g); ops.object.modifier_apply(modifier='s')
# ---- sandals: soles from the foot's own outline, straps from slices through it
mp = get(mid.data); vs, fs = [], []
def band(P, w): # closed strap through points P (3D loop), width vector w
    b = len(vs); m = len(P); [vs.extend([tuple(Vector(p) - Vector(w)), tuple(Vector(p) + Vector(w))]) for p in P]; fs.extend([(b + 2 * i, b + 2 * ((i + 1) % m), b + 2 * ((i + 1) % m) + 1, b + 2 * i + 1) for i in range(m)])
def hull2(Q, off): h = Q[ConvexHull(Q).vertices]; c = h.mean(0); per = np.vstack([h, h[:1]]); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(per, axis=0), axis=1))]; t = np.linspace(0, L[-1], 25)[:-1]; R = np.stack([np.interp(t, L, per[:, i]) for i in (0, 1)], 1); dd = R - c; return R + dd / np.linalg.norm(dd, axis=1, keepdims=True) * off
for s in (1, -1):
    F = mp[(mp[:, 0] * s > 0) & (mp[:, 2] < .2)]; zb = F[:, 2].min(); O = hull2(F[F[:, 2] < zb + .03][:, :2], .006); b = len(vs); m = len(O)
    for z in (zb - .012, zb + .004): vs += [(x, y, z) for x, y in O]
    fs += [(b + i, b + (i + 1) % m, b + m + (i + 1) % m, b + m + i) for i in range(m)] + [tuple(range(b, b + m))[::-1], tuple(range(b + m, b + 2 * m))]; y0, y1 = O[:, 1].min(), O[:, 1].max(); ln = y1 - y0
    for fr_, w in ((.26, .010), (.46, .009)): y = y0 + ln * fr_; q_ = F[(abs(F[:, 1] - y) < .008) & (F[:, 2] < .14)][:, [0, 2]]; H = hull2(q_, .003); band([(x, y, z) for x, z in H], (0, w, 0))
    q_ = F[(abs(F[:, 2] - zb - .1) < .01)][:, :2]; H = hull2(q_, .003); band([(x, y, zb + .1) for x, y in H], (0, 0, .008))
me = bpy.data.meshes.new('sandal'); me.from_pydata(vs, [], fs); sand = bpy.data.objects.new('sandal', me); link(sand); bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
np.savez(D + '/eye.npz', c=np.array(ec), r=er); [ob.modifiers.clear() for ob in (mid, tun, sash)]
C = dict(skin_hi=(.42, .27, .18), tunic_hi=(.62, .55, .43), mantle_hi=(.3, .14, .09), sash=(.35, .27, .14), sandal=(.17, .09, .05)); low.hide_render = mid.hide_render = True
for n, c in C.items(): x = bpy.data.objects[n]; x.data.materials.clear(); x.data.materials.append(clay(c, .85)); [setattr(m_, 'use_backface_culling', False) for m_ in x.data.materials]
ops.wm.save_as_mainfile(filepath=D + '/noah0.blend'); '--quick' in sys.argv and sys.exit(0); light(sc); sc.render.threads_mode = 'FIXED'; sc.render.threads = 3
for n, a in (('f', 0), ('q', 40), ('b', 180)): shot(sc, D + f'/n0_{n}.png', (0, 0, .86), a, 3, dist=6, fov=18, size=(420, 760), spp=8)
shot(sc, D + '/n0_h.png', (0, -.06, 1.55), 28, 2, dist=2, fov=10, size=(560, 760), spp=10)
