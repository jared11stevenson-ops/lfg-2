class_name Massif extends Node3D
## A hill with the roads cut through it, built from one stone (assets/models/hillstone.glb) turned, stretched and sunk into itself.
## The texture is laid on in world space by hill.gdshader, so neighbours share one surface and the joins vanish.
## Ground is 1 m cells: `sd` is metres to the nearest wall (negative inside rock), `top` is how high the rock stands.
const N := 88; const REACH := 31.0; const BANK := 0.32
var f: Forest; var c: Vector3; var sd := PackedFloat32Array(); var top := PackedFloat32Array(); var want := PackedFloat32Array(); var soil := PackedFloat32Array(); var rim := PackedFloat32Array(); var clear_n := PackedFloat32Array(); var count := 0; var mat: ShaderMaterial; var mat2: ShaderMaterial; var stone: MeshInstance3D; var arch := Vector3.INF
func _ix(x: float, z: float) -> int: ## cell under a point, or -1
	var i := int(floor(x - c.x + N * 0.5)); var j := int(floor(z - c.z + N * 0.5)); return j * N + i if i >= 0 and j >= 0 and i < N and j < N else -1
func _at(k: int) -> Vector3: return Vector3(c.x + (k % N) - N * 0.5 + 0.5, 0, c.z + (k / N) - N * 0.5 + 0.5)
func high(x: float, z: float) -> float: var k := _ix(x, z); return top[k] if k >= 0 else 0.0
func dist(x: float, z: float) -> float: ## smooth distance to the wall
	var u := x - c.x + N * 0.5 - 0.5; var v := z - c.z + N * 0.5 - 0.5; var i := int(floor(u)); var j := int(floor(v)); if i < 0 or j < 0 or i >= N - 1 or j >= N - 1: return 9.0
	var a := u - i; var b := v - j; var k := j * N + i; return lerpf(lerpf(sd[k], sd[k + 1], a), lerpf(sd[k + N], sd[k + N + 1], a), b)
func hold(x: float, z: float, r: float) -> Vector2: ## keeps a body out of the rock
	for t in 3:
		var d := dist(x, z); if d >= r: break
		var g := Vector2(dist(x + 0.6, z) - dist(x - 0.6, z), dist(x, z + 0.6) - dist(x, z - 0.6)); g = g.normalized() if g.length_squared() > 0.0001 else Vector2(c.x - x, c.z - z).normalized(); x += g.x * (r - d); z += g.y * (r - d)
	return Vector2(x, z)
static func spread(src: PackedByteArray, val: int) -> PackedFloat32Array: ## metres from each cell to the nearest cell holding val
	var o := PackedFloat32Array(); o.resize(N * N); for k in N * N: o[k] = 0.0 if src[k] == val else 99.0
	for q in 2:
		for jj in N: for ii in N:
			var i := ii if q == 0 else N - 1 - ii; var j := jj if q == 0 else N - 1 - jj; var s := -1 if q == 0 else 1; var k := j * N + i; var m := o[k]; var a := i + s; var b := j + s; var ia := a >= 0 and a < N; var ib := b >= 0 and b < N
			if ia: m = minf(m, o[j * N + a] + 1.0)
			if ib: m = minf(m, o[b * N + i] + 1.0)
			if ia and ib: m = minf(m, o[b * N + a] + 1.414)
			if ib and i - s >= 0 and i - s < N: m = minf(m, o[b * N + i - s] + 1.414)
			o[k] = m
	return o
func setup(forest: Forest, at: Vector3) -> void:
	f = forest; c = at.floor(); var r := f.rng; var nz := FastNoiseLite.new(); nz.seed = r.randi(); nz.frequency = 0.055; var solid := PackedByteArray(); solid.resize(N * N); var outer := PackedByteArray(); outer.resize(N * N)
	for k in N * N: var p := _at(k); var m := f.at(p.x, p.z); var a := atan2(p.z - c.z, p.x - c.x); var ragged := nz.get_noise_2d(cos(a) * 34.0 + 90.0, sin(a) * 34.0) * 17.0 + nz.get_noise_2d(p.x * 1.6, p.z * 1.6) * 7.0; outer[k] = 1 if p.distance_to(c) > REACH + clampf(ragged, -9.0, 10.0) else 0; solid[k] = 1 if maxf(m.r, maxf(m.g, m.b)) < 0.06 and outer[k] == 0 and maxf(absf(p.x), absf(p.z)) < 126.0 else 0
	var din := spread(solid, 0)
	for k in N * N: # crumbs of rock standing alone in the road
		if solid[k] == 0 or din[k] >= 1.5: continue
		var near := 0; for a in [-1, 1, -N, N]: near += solid[clampi(k + a, 0, N * N - 1)]
		if near < 2: solid[k] = 0
	var roomy := spread(solid, 1); for k in N * N: roomy[k] = 1.0 if roomy[k] >= 2.0 else 0.0
	var wide := PackedByteArray(); wide.resize(N * N); for k in N * N: wide[k] = int(roomy[k])
	roomy = spread(wide, 1); for k in N * N: if solid[k] == 0 and roomy[k] > 2.0: solid[k] = 1 # clefts too tight to stand in are filled
	din = spread(solid, 0); var dout := spread(solid, 1); sd.resize(N * N); want.resize(N * N); top.resize(N * N); clear_n.resize(N * N)
	for k in N * N: sd[k] = dout[k] - 0.5 if solid[k] == 0 else 0.5 - din[k]
	var s2 := sd.duplicate(); for j in range(1, N - 1): for i in range(1, N - 1): var k := j * N + i; s2[k] = (sd[k] * 4 + (sd[k - 1] + sd[k + 1] + sd[k - N] + sd[k + N]) * 2 + sd[k - N - 1] + sd[k - N + 1] + sd[k + N - 1] + sd[k + N + 1]) / 16.0
	sd = s2; rim = spread(outer, 1)
	for i in N: # rock south of open ground may only climb as steeply as the camera looks down, so it never hides a fight
		var gap := 99.0
		for j in N:
			var k := j * N + i; gap = 0.0 if solid[k] == 0 else gap + 1.0; clear_n[k] = gap
			if solid[k] == 1: var p := _at(k); var h := 3.2 + din[k] * 1.9 + nz.get_noise_2d(p.x * 1.7, p.z * 1.7) * 5.0; var foot := 0.3 + rim[k] * lerpf(0.42, 1.5, smoothstep(-0.25, 0.45, nz.get_noise_2d(p.x * 0.8 + 300.0, p.z * 0.8))); want[k] = clampf(minf(minf(minf(h, foot), 10.5 + nz.get_noise_2d(p.z, p.x) * 5.0), 0.4 + gap * 0.7), 0.35, 13.0)
	for j in N: # the same rule for its neighbours either side, because a stone is wider than a cell
		for i in range(1, N - 1): var k := j * N + i; if solid[k] == 1: clear_n[k] = minf(clear_n[k], minf(clear_n[k - 1], clear_n[k + 1]) + 1.0)
	_earth(din, dout, solid, nz); _stones(din, solid, r); _strays(r, nz); finish()
func _earth(din: PackedFloat32Array, dout: PackedFloat32Array, solid: PackedByteArray, nz: FastNoiseLite) -> void: ## soil: a bank against every wall, then slopes that climb as far as the rock lets them
	soil.resize(N * N); var e := PackedFloat32Array(); e.resize(N * N)
	for k in N * N: var p := _at(k); e[k] = minf(want[k] * 0.93, BANK + din[k] * 1.25) + nz.get_noise_2d(p.x * 3.0, p.z * 3.0) * 0.5 * minf(1.0, din[k] * 0.3) if solid[k] == 1 else BANK * smoothstep(3.2, 0.4, dout[k])
	for t in 4:
		soil = e.duplicate(); for j in range(1, N - 1): for i in range(1, N - 1): var k := j * N + i; if solid[k] == 1: e[k] = (soil[k] * 2.0 + soil[k - 1] + soil[k + 1] + soil[k - N] + soil[k + N]) / 6.0
	soil = e
func steep(k: int) -> float: var x := k % N; var z := k / N; return 0.0 if x < 1 or z < 1 or x > N - 2 or z > N - 2 else Vector2(soil[k + 1] - soil[k - 1], soil[k + N] - soil[k - N]).length() * 0.5
func ground(x: float, z: float) -> float: ## the lie of the soil, smooth, for feet and roots
	var u := x - c.x + N * 0.5 - 0.5; var v := z - c.z + N * 0.5 - 0.5; var i := int(floor(u)); var j := int(floor(v)); if i < 0 or j < 0 or i >= N - 1 or j >= N - 1: return 0.0
	var a := u - i; var b := v - j; var k := j * N + i; return maxf(0.0, lerpf(lerpf(soil[k], soil[k + 1], a), lerpf(soil[k + N], soil[k + N + 1], a), b))
func _apron() -> void: ## the forest floor, lifted: same material as the flat ground, so there is no seam. Vertex colour: r shade, g 1 = no scree
	var S := 11
	for cc in (N / S) * (N / S):
		var ci: int = cc % (N / S); var cj: int = cc / (N / S)
		var V := PackedVector3Array(); var Q := PackedVector3Array(); var C := PackedColorArray(); var I := PackedInt32Array(); var hi := 0.0; var at := Vector3(c.x - N * 0.5 + 0.5 + ci * S + S * 0.5, 0, c.z - N * 0.5 + 0.5 + cj * S + S * 0.5)
		for j in S + 1: for i in S + 1:
			var x := mini(ci * S + i, N - 1); var z := mini(cj * S + j, N - 1); var k := z * N + x; var y := soil[k]; hi = maxf(hi, y); V.append(Vector3(i - S * 0.5, y if y > 0.004 else -0.04, j - S * 0.5))
			var l := soil[k - 1] if x > 0 else y; var r := soil[k + 1] if x < N - 1 else y; var u := soil[k - N] if z > 0 else y; var d := soil[k + N] if z < N - 1 else y; Q.append(Vector3(l - r, 2.0, u - d).normalized())
			var wall := 0.0; for q: int in [-2, 2, -2 * N, 2 * N]: wall = maxf(wall, top[clampi(k + q, 0, N * N - 1)] - y)
			C.append(Color(1.0 - 0.42 * smoothstep(0.6, 4.0, wall), 1.0 - smoothstep(0.8, 3.0, wall) * 0.4 * smoothstep(2.2, 1.0, y), 1))
		if hi < 0.01: continue
		for j in S: for i in S: var k := j * (S + 1) + i; I.append_array([k, k + 1, k + S + 1, k + 1, k + S + 2, k + S + 1])
		var A := []; A.resize(Mesh.ARRAY_MAX); A[Mesh.ARRAY_VERTEX] = V; A[Mesh.ARRAY_NORMAL] = Q; A[Mesh.ARRAY_COLOR] = C; A[Mesh.ARRAY_INDEX] = I; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A)
		var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = f.gmat; mi.position = at; mi.visibility_range_end = 95; mi.set_meta("soil", true); add_child(mi)
func _strays(r: RandomNumberGenerator, nz: FastNoiseLite) -> void: ## the hill does not stop, it thins out
	for i in 420:
		var a := r.randf() * TAU; var q := REACH - 6.0 + 26.0 * r.randf() * r.randf(); var p := c + Vector3(cos(a), 0, sin(a)) * q; var m := f.at(p.x, p.z); var d := dist(p.x, p.z)
		if d < 0.8 or maxf(m.r, maxf(m.g, m.b)) > 0.25 or nz.get_noise_2d(p.x * 1.4, p.z * 1.4) < 0.02 + (q - REACH) * 0.012 or maxf(absf(p.x), absf(p.z)) > 118: continue
		var s := r.randf_range(0.25, 0.7) if r.randf() < 0.72 else r.randf_range(0.8, 1.9) * clampf(1.4 - (q - REACH) * 0.05, 0.4, 1.0)
		_add(Transform3D(turn(r, Vector3(s * 1.25, s * r.randf_range(0.6, 1.0), s), 0.4), Vector3(p.x, s * r.randf_range(-0.25, 0.2), p.z))); if s > 0.75 and d > s + 1.4: f.block(p.x, p.z, s * 0.95)
func turn(r: RandomNumberGenerator, half: Vector3, lean := 0.16) -> Basis: ## one of the stone's 24 ways to sit, stretched, then leaned and spun
	var q := Basis.IDENTITY.rotated(Vector3.RIGHT, (r.randi() % 4) * PI / 2).rotated(Vector3.UP, (r.randi() % 4) * PI / 2).rotated(Vector3.BACK, (r.randi() % 2) * PI / 2)
	return Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-lean, lean)) * Basis(Vector3.BACK, r.randf_range(-lean, lean)) * Basis.from_scale(half) * q
func _stones(din: PackedFloat32Array, solid: PackedByteArray, r: RandomNumberGenerator) -> void:
	var at := []; var ks := []; for k in N * N: if solid[k] == 1: ks.append([din[k] + r.randf() * 1.2, k])
	ks.sort_custom(func(a, b): return a[0] > b[0]) # great blocks in the heart first, then the faces, then the rubble
	for q in ks:
		var k: int = q[1]; var p := _at(k) + Vector3(r.randf_range(-0.4, 0.4), 0, r.randf_range(-0.4, 0.4)); var w := clampf(din[k] * 0.62 + 0.45, 0.95, 3.1); var ok := true
		for o in at: if Vector2(o[0].x - p.x, o[0].z - p.z).length() < 0.62 * minf(o[1], w * 1.5) + 0.42 * w: ok = false; break
		if not ok: continue
		var bare := want[k] - soil[k] > 1.1 or steep(k) > 1.15 # a face: it has to be rock. Elsewhere the soil holds and only an outcrop shows
		if not bare and (r.randf() < 0.45 or sin(p.x * 0.31 + 1.3) * sin(p.z * 0.27 + c.x) + r.randf_range(-0.35, 0.35) < 0.22): continue
		var h := maxf(want[k] * r.randf_range(0.86, 1.08), soil[k] + 0.5) if bare else minf(soil[k] + r.randf_range(0.15, 0.9), want[k] + 0.5); w *= 1.0 if bare else r.randf_range(0.6, 0.95); var half := Vector3(w * r.randf_range(0.95, 1.35), maxf(h * 0.56, w * 0.5), w * r.randf_range(0.95, 1.35)); var y := h - half.y * 0.93; at.append([p, w]); var t := Transform3D(turn(r, half), Vector3(p.x, y, p.z)); _add(t)
		for e in 2 if h > 3.0 and bare else 0: var s := w * r.randf_range(0.36, 0.66); _add(Transform3D(turn(r, Vector3(s * 1.25, s * 0.62, s), 0.22), Vector3(p.x + r.randf_range(-w, w) * 0.8, h * r.randf_range(0.45, 0.8), p.z + r.randf_range(-w if clear_n[k] > 12 else 0.2, w) * 0.8))) # a ledge, so no face is one smooth slab
	for i in 170: # what has fallen off
		var p := c + Vector3(r.randf_range(-REACH, REACH), 0, r.randf_range(-REACH, REACH)); var d := dist(p.x, p.z); if d < 0.0 or d > 1.7: continue
		var s := r.randf_range(0.16, 0.5) * (1.25 - d * 0.4); _add(Transform3D(turn(r, Vector3(s * 1.3, s, s * 1.2), 0.5), p + Vector3.UP * s * 0.35))
	_arch(r)
func finish() -> void: _heights(); _show(); _apron()
func _arch(r: RandomNumberGenerator) -> void: ## one road goes under a bridge of the same stone
	var best := INF
	for i in 72:
		var a := i * TAU / 72
		for q: float in [15.0, 17.0, 19.0]:
			var p := c + Vector3(cos(a), 0, sin(a)) * q; var d := dist(p.x, p.z); if d < 2.6 or d > 5.5: continue
			var s := absf(wrapf(a + PI / 2, -PI, PI)) - d * 0.12; if s < best: best = s; arch = p
	if arch == Vector3.INF: return
	var out := (arch - c).normalized(); var side := Vector3(-out.z, 0, out.x); var l := 0.0; var m := 0.0
	while l < 7 and dist(arch.x + side.x * l, arch.z + side.z * l) > 0.2: l += 0.25
	while m < 7 and dist(arch.x - side.x * m, arch.z - side.z * m) > 0.2: m += 0.25
	arch += side * (l - m) * 0.5; var w := (l + m) * 0.5; var face := Basis(Vector3.UP, atan2(-side.z, side.x)); var o := []
	for k: float in [-1.0, 1.0]: _add(Transform3D(face * Basis(Vector3.BACK, 0.16 * k) * Basis.from_scale(Vector3(1.7, 3.9, 1.9)), arch + side * k * (w + 1.3) + Vector3.UP * 2.9))
	for k: float in [-1.0, 0.0, 1.0]: o.append(Transform3D(face * Basis(Vector3.BACK, -0.34 * k) * Basis.from_scale(Vector3(w * 0.52 + 0.7, 1.0 + 0.25 * absf(k), 1.5)) * Basis(Vector3.UP, PI * absf(k)), arch + side * k * w * 0.72 + Vector3.UP * (6.6 - 0.75 * absf(k))))
	_draw(o, true)
var all: Array[Transform3D] = []
func _add(t: Transform3D) -> void: all.append(t)
func _heights() -> void: ## where feet go: the highest point of any stone over each cell
	var vs := Models.mesh("hillstone").surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array; var few := PackedVector3Array(); for i in range(0, vs.size(), 2): few.append(vs[i])
	for t in all:
		for v in t * few: var k := _ix(v.x, v.z); if k >= 0 and v.y > top[k]: top[k] = v.y
	var o := top.duplicate()
	for k in N * N:
		if sd[k] > 0.4: o[k] = maxf(0.0, soil[k]); continue
		var s := 0.0; var n := 0; for a in [0, -1, 1, -N, N]: var q := clampi(k + a, 0, N * N - 1); if top[q] > 0.3: s += top[q]; n += 1
		o[k] = maxf(s / n if n > 0 else 0.0, soil[k])
	top = o
func _show() -> void: ## one mesh, one material, drawn in patches of 18 m so the camera only pays for what it sees
	var ch := {}
	for t in all:
		var k := Vector2i(int(floor(t.origin.x / 18)), int(floor(t.origin.z / 18)))
		if not ch.has(k): ch[k] = []
		ch[k].append(t)
	for k in ch: _draw(ch[k], false)
func surface(over: bool) -> ShaderMaterial:
	if mat == null:
		mat = ShaderMaterial.new(); mat.shader = load("res://shaders/hill.gdshader"); mat.set_shader_parameter("tex", load("res://assets/tex/hill.webp")); mat.set_shader_parameter("stone", Color(f.b.get("hill", "7c7a78"))); mat.set_shader_parameter("moss", 0.0 if f.b.ember else 1.0); mat.set_shader_parameter("earth", Color(f.b.path))
		for q in ["noise", "c0", "c1"]: mat.set_shader_parameter(q, f.gmat.get_shader_parameter(q))
		mat.set_shader_parameter("floor_tex", f.gmat.get_shader_parameter("tex")); mat2 = mat.duplicate(); mat2.shader = load("res://shaders/hill_over.gdshader")
	return mat2 if over else mat
func _draw(ts: Array, over: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = Models.mesh("hillstone"); mm.instance_count = ts.size(); count += ts.size(); for i in ts.size(): mm.set_instance_transform(i, ts[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = surface(over); mi.visibility_range_end = 64; add_child(mi); return mi
func rumble(v: float) -> void: for m in [mat, mat2]: m.set_shader_parameter("stir", v)
