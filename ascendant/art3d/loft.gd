class_name Loft
extends RefCounted
## Mesh builder for lofted anatomy: a spine curve + per-station superellipse cross-sections.
## All 3D animal parts (torso, neck, skull, limbs, tail, ears) are lofts, so surfaces are continuous,
## smooth-normalled and share one colour/pattern system.

var verts := PackedVector3Array()
var norms := PackedVector3Array()
var cols := PackedColorArray()
var idx := PackedInt32Array()
var bones := PackedInt32Array()       # 4 per vertex (optional skinning)
var weights := PackedFloat32Array()
var skinned := false
var uvs := PackedVector2Array()
static var quality := 1.0     # LOD: 1 = full, 0.45 = mid, 0.2 = distant

static func sgnpow(v: float, e: float) -> float:
	return signf(v) * pow(absf(v), e)

## Catmull-Rom resample of control points -> n points.
static func curve(ctrl: Array, n: int, ease_ends: bool = false) -> Array:
	var out: Array = []
	var m := ctrl.size()
	for k in n:
		var q := float(k) / maxf(n - 1, 1)
		if ease_ends: q = 0.5 - 0.5 * cos(PI * q)      # cluster stations at the ends => round caps
		var f := q * (m - 1)
		var i := mini(int(f), m - 2)
		var t := f - i
		var p0: Vector3 = ctrl[maxi(i - 1, 0)]; var p1: Vector3 = ctrl[i]; var p2: Vector3 = ctrl[i + 1]; var p3: Vector3 = ctrl[mini(i + 2, m - 1)]
		var t2 := t * t; var t3 := t2 * t
		out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	return out

## radii: Array of Vector2(a=lateral half-width, b=vertical half-height) per station (same length as pts).
## sq: squareness exponent per station (2 = ellipse, >2 boxier), yoff: vertical centre offset per station.
## paint: Callable(p: Vector3, n: Vector3, u: float, v: float) -> Color
## bone_fn: optional Callable(u: float) -> Array[[bone, weight], ...] (up to 4)
func add(pts: Array, radii: Array, paint: Callable, ring_n: int = 20, sq: Array = [], yoff: Array = [], up_ref: Vector3 = Vector3.UP, bone_fn: Callable = Callable(), cap_start: bool = true, cap_end: bool = true) -> void:
	var n := pts.size()
	ring_n = maxi(6, int(round(ring_n * quality)))
	var base := verts.size()
	var centers: Array = []
	var cum := PackedFloat32Array(); cum.resize(n)
	for ci in range(1, n): cum[ci] = cum[ci - 1] + (pts[ci] - pts[ci - 1]).length()
	var side_prev := Vector3.ZERO
	for i in n:
		var t: Vector3
		if i == 0: t = pts[1] - pts[0]
		elif i == n - 1: t = pts[n - 1] - pts[n - 2]
		else: t = pts[i + 1] - pts[i - 1]
		t = t.normalized()
		var side: Vector3
		if i == 0:
			var u0 := up_ref
			if absf(t.dot(u0)) > 0.95: u0 = Vector3.RIGHT
			side = t.cross(u0).normalized()
		else:
			# rotation-minimising transport: no frame flips along the loft
			side = (side_prev - t * side_prev.dot(t))
			if side.length() < 1e-5: side = t.cross(Vector3.UP).normalized()
			side = side.normalized()
		side_prev = side
		var up := side.cross(t).normalized()
		var a: float = radii[i].x; var b: float = radii[i].y
		var e: float = 2.0 / (sq[i] if sq.size() > i else 2.0)
		var yo: float = yoff[i] if yoff.size() > i else 0.0
		var uu := float(i) / maxf(n - 1, 1)
		centers.append(pts[i] + up * yo)
		for j in ring_n:
			var th := TAU * j / ring_n
			var cx := cos(th); var sx := sin(th)
			var p: Vector3 = pts[i] + side * (a * sgnpow(cx, e)) + up * (b * sgnpow(sx, e) + yo)
			verts.append(p); norms.append(Vector3.ZERO)
			cols.append(Color.WHITE)
			uvs.append(Vector2(cum[i], float(j) / ring_n * TAU * 0.5 * (a + b)))
			if skinned or bone_fn.is_valid():
				skinned = true
				var bw: Array = bone_fn.call(uu) if bone_fn.is_valid() else [[0, 1.0]]
				for k in 4:
					if k < bw.size(): bones.append(int(bw[k][0])); weights.append(float(bw[k][1]))
					else: bones.append(0); weights.append(0.0)
	# faces with outward-winding enforcement
	for i in n - 1:
		for j in ring_n:
			var j2 := (j + 1) % ring_n
			var a := base + i * ring_n + j; var b := base + i * ring_n + j2
			var c := base + (i + 1) * ring_n + j2; var d := base + (i + 1) * ring_n + j
			var cen: Vector3 = (centers[i] + centers[i + 1]) * 0.5
			_tri(a, b, c, cen); _tri(a, c, d, cen)
	# caps (rounded by tiny end radii; fan closes the hole)
	for cap in 2:
		if (cap == 0 and not cap_start) or (cap == 1 and not cap_end): continue
		var si := 0 if cap == 0 else n - 1
		var cp: Vector3 = centers[si]
		var ci := verts.size()
		verts.append(cp); norms.append(Vector3.ZERO); cols.append(Color.WHITE); uvs.append(Vector2(cum[si], 0.0))
		if skinned:
			var bw2: Array = bone_fn.call(float(si) / maxf(n - 1, 1)) if bone_fn.is_valid() else [[0, 1.0]]
			for k in 4:
				if k < bw2.size(): bones.append(int(bw2[k][0])); weights.append(float(bw2[k][1]))
				else: bones.append(0); weights.append(0.0)
		var outward: Vector3 = (pts[0] - pts[1]) if cap == 0 else (pts[n - 1] - pts[n - 2])
		for j in ring_n:
			var j2 := (j + 1) % ring_n
			var a := base + si * ring_n + j; var b := base + si * ring_n + j2
			_tri_dir(a, b, ci, outward)
	# normals
	for k in range(base, verts.size()): norms[k] = Vector3.ZERO
	for f in range(0, idx.size(), 3):
		var ia := idx[f]; var ib := idx[f + 1]; var ic := idx[f + 2]
		if ia < base and ib < base and ic < base: continue
		var fn := (verts[ic] - verts[ia]).cross(verts[ib] - verts[ia])
		norms[ia] += fn; norms[ib] += fn; norms[ic] += fn
	for k in range(base, verts.size()):
		norms[k] = norms[k].normalized() if norms[k].length() > 1e-9 else Vector3.UP
	# paint
	for i in n:
		for j in ring_n:
			var vi := base + i * ring_n + j
			cols[vi] = paint.call(verts[vi], norms[vi], float(i) / maxf(n - 1, 1), float(j) / ring_n)
	for cap in 2:
		if (cap == 0 and not cap_start) or (cap == 1 and not cap_end): continue
	# cap centre vertices are the last 1-2 appended: colour them like their neighbouring ring
	var extra := verts.size() - (base + n * ring_n)
	if extra > 0:
		var ci2 := base + n * ring_n
		for e2 in extra:
			var from_i := 0 if (e2 == 0 and cap_start) else n - 1
			var src := base + from_i * ring_n
			cols[ci2 + e2] = cols[src]
			norms[ci2 + e2] = ((pts[0] - pts[1]) if (e2 == 0 and cap_start) else (pts[n - 1] - pts[n - 2])).normalized()

func _tri(a: int, b: int, c: int, centre: Vector3) -> void:
	var n := (verts[b] - verts[a]).cross(verts[c] - verts[a])
	var cen := (verts[a] + verts[b] + verts[c]) / 3.0
	# Godot front faces are CLOCKWISE: emit order so the right-hand normal points inward
	if n.dot(cen - centre) > 0.0: idx.append_array([a, c, b])
	else: idx.append_array([a, b, c])

func _tri_dir(a: int, b: int, c: int, outward: Vector3) -> void:
	var n := (verts[b] - verts[a]).cross(verts[c] - verts[a])
	if n.dot(outward) > 0.0: idx.append_array([a, c, b])
	else: idx.append_array([a, b, c])

## UV-sphere with its own paint callback (eyes, nose, paw pads, claws as cones via add()).
func add_sphere(c: Vector3, r: Vector3, paint: Callable, rings: int = 12, segs: int = 16, bone: int = -1) -> void:
	rings = maxi(4, int(round(rings * quality))); segs = maxi(6, int(round(segs * quality)))
	var base := verts.size()
	for i in rings + 1:
		var ph := PI * i / rings
		for j in segs:
			var th := TAU * j / segs
			var d := Vector3(sin(ph) * cos(th), cos(ph), sin(ph) * sin(th))
			verts.append(c + Vector3(d.x * r.x, d.y * r.y, d.z * r.z))
			norms.append(Vector3(d.x / r.x, d.y / r.y, d.z / r.z).normalized())
			cols.append(paint.call(c + Vector3(d.x * r.x, d.y * r.y, d.z * r.z), d, float(i) / rings, float(j) / segs))
			uvs.append(Vector2(float(i) / rings * PI * r.y, float(j) / segs * TAU * r.x))
			if skinned:
				bones.append(maxi(bone, 0)); bones.append(0); bones.append(0); bones.append(0)
				weights.append(1.0); weights.append(0.0); weights.append(0.0); weights.append(0.0)
	for i in rings:
		for j in segs:
			var j2 := (j + 1) % segs
			var a := base + i * segs + j; var b := base + i * segs + j2
			var cc := base + (i + 1) * segs + j2; var dd := base + (i + 1) * segs + j
			_tri(a, b, cc, c); _tri(a, cc, dd, c)

## Optional ground plane: vertices below it are flattened onto it, so soles rest flat on the ground whatever the genome does to limb thickness.
var floor_y := -1.0e9

func to_mesh() -> ArrayMesh:
	if floor_y > -1.0e8:
		for i in verts.size():
			if verts[i].y < floor_y: verts[i].y = floor_y
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	arr[Mesh.ARRAY_TEX_UV] = uvs
	if skinned:
		arr[Mesh.ARRAY_BONES] = bones
		arr[Mesh.ARRAY_WEIGHTS] = weights
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

## Structural validation used by the model gate (no NaN, unit normals, closed index range, triangle budget).
func validate(max_tris: int = 20000) -> Array:
	var errs := []
	for v in verts:
		if not (is_finite(v.x) and is_finite(v.y) and is_finite(v.z)): errs.append("non-finite vertex"); break
	for nn in norms:
		if absf(nn.length() - 1.0) > 0.05: errs.append("non-unit normal"); break
	for i in idx:
		if i < 0 or i >= verts.size(): errs.append("index out of range"); break
	if idx.size() / 3 > max_tris: errs.append("triangle budget exceeded (%d)" % (idx.size() / 3))
	return errs
