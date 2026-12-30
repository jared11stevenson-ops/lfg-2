class_name Massif extends Node3D
## A hill with the roads cut through it, built from one stone (assets/models/hillstone.glb) turned, stretched and sunk into itself.
## The texture is laid on in world space by hill.gdshader, so neighbours share one surface and the joins vanish.
## Ground is 1 m cells: `sd` is metres to the nearest wall (negative inside rock), `top` is how high the rock stands.
const N := 88; const REACH := 31.0; const BANK := 0.32
var f: Forest; var c: Vector3; var sd := PackedFloat32Array(); var top := PackedFloat32Array(); var want := PackedFloat32Array(); var soil := PackedFloat32Array(); var rim := PackedFloat32Array(); var clear_n := PackedFloat32Array(); var wet := PackedFloat32Array(); var mouths := []; var ribs := []; var dip := Vector3.UP; var strike := 0.0; var lay := Basis.IDENTITY; var count := 0; var mat: ShaderMaterial; var mat2: ShaderMaterial; var stone: MeshInstance3D; var arch := Vector3.INF
func _ix(x: float, z: float) -> int: ## cell under a point, or -1
	var i := int(floor(x - c.x + N * 0.5)); var j := int(floor(z - c.z + N * 0.5)); return j * N + i if i >= 0 and j >= 0 and i < N and j < N else -1
func _at(k: int) -> Vector3: return Vector3(c.x + (k % N) - N * 0.5 + 0.5, 0, c.z + (k / N) - N * 0.5 + 0.5)
var low := {} # the ridges out in the wood, by the metre: how high they stand
func high(x: float, z: float) -> float: var k := _ix(x, z); return top[k] if k >= 0 else low.get(Vector2i(roundi(x), roundi(z)), 0.0)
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
			if solid[k] == 1: var p := _at(k); var h := 4.8 + din[k] * 2.3 + nz.get_noise_2d(p.x * 1.7, p.z * 1.7) * 5.0; var foot := 0.3 + rim[k] * lerpf(0.42, 1.5, smoothstep(-0.25, 0.45, nz.get_noise_2d(p.x * 0.8 + 300.0, p.z * 0.8))); want[k] = clampf(minf(minf(minf(h, foot), 11.5 + nz.get_noise_2d(p.z, p.x) * 5.0), 0.4 + gap * 0.7), 0.35, 13.0)
	for j in N: # the same rule for its neighbours either side, because a stone is wider than a cell
		for i in range(1, N - 1): var k := j * N + i; if solid[k] == 1: clear_n[k] = minf(clear_n[k], minf(clear_n[k - 1], clear_n[k + 1]) + 1.0)
	strike = r.randf() * TAU; lay = Basis(Vector3(cos(strike), 0, sin(strike)), 0.17); dip = lay * Vector3.UP; _beds(solid); _drain(solid); _earth(din, dout, solid, nz); _stones(din, solid, r); _spill(r); _strays(r, nz); _ribs(r); finish()
func tilt(p: Vector3) -> float: return -(dip.x * (p.x - c.x) + dip.z * (p.z - c.z)) / dip.y ## height of one bed as it crosses the hill
func _beds(solid: PackedByteArray) -> void: ## hard beds stand as ledges and soft ones wear back, all on the same slant
	for k in N * N: if solid[k] == 1: var t := tilt(_at(k)); var q := (want[k] - t) / 2.3; var fl := floorf(q); want[k] = clampf(lerpf(want[k], (fl + smoothstep(0.5, 0.95, q - fl)) * 2.3 + t, 0.62), 0.35, minf(want[k] + 0.8, 0.4 + clear_n[k] * 0.72))
func _drain(solid: PackedByteArray) -> void: ## rain finds its way down, and cuts as it goes
	wet.resize(N * N); var acc := PackedFloat32Array(); acc.resize(N * N); acc.fill(1.0); var ord := []; for k in N * N: if solid[k] == 1: ord.append(k)
	ord.sort_custom(func(a, b): return want[a] > want[b]); var h := want.duplicate()
	for k: int in ord:
		var x := k % N; var z := k / N; if x < 1 or z < 1 or x > N - 2 or z > N - 2: continue
		var to := -1; var best := 0.0
		for q: int in [-1, 1, -N, N, -N - 1, -N + 1, N - 1, N + 1]: var fall := (h[k] - (h[k + q] if solid[k + q] == 1 else 0.0)) / (1.0 if absi(q) in [1, N] else 1.414); if fall > best: best = fall; to = k + q
		if to < 0: continue
		acc[to] += acc[k]; if solid[to] == 0 and acc[k] > 26: mouths.append([k, to, acc[k]])
	for k in N * N: var a := smoothstep(7.0, 45.0, acc[k]) if solid[k] == 1 else 0.0; wet[k] = a; if a > 0: want[k] = maxf(0.35, want[k] - minf(want[k] * 0.4, 2.4 * a))
	for t in 2:
		var o := wet.duplicate(); for j in range(1, N - 1): for i in range(1, N - 1): var k := j * N + i; wet[k] = maxf(o[k] * 0.9, (o[k - 1] + o[k + 1] + o[k - N] + o[k + N]) * 0.25)
	mouths.sort_custom(func(a, b): return a[2] > b[2]); var keep := []
	for m in mouths: if keep.size() < 5 and keep.all(func(o): return _at(o[1]).distance_to(_at(m[1])) > 9.0): keep.append(m)
	mouths = keep
	for m in mouths: # where it comes out it lies about in pools
		var p := _at(m[1]); var g := away(p.x, p.z); p += Vector3(g.x, 0, g.y) * 2.4; f._dab(p, 2.3, 1); f._dab(p + Vector3(g.y, 0, -g.x) * 1.5, 1.5, 1)
		for q in range(-4, 5): for w in range(-4, 5): var k := _ix(p.x + q, p.z + w); if k >= 0: wet[k] = maxf(wet[k], 1.0 - Vector2(q, w).length() / 5.0)
	f.gmat.set_shader_parameter("mask", ImageTexture.create_from_image(f.mask))
func away(x: float, z: float) -> Vector2: ## straight out from the nearest wall
	var g := Vector2(dist(x + 1.0, z) - dist(x - 1.0, z), dist(x, z + 1.0) - dist(x, z - 1.0)); return g.normalized() if g.length_squared() > 0.0001 else Vector2.DOWN
func _earth(din: PackedFloat32Array, dout: PackedFloat32Array, solid: PackedByteArray, nz: FastNoiseLite) -> void: ## soil: a bank against every wall, then slopes that climb as far as the rock lets them
	soil.resize(N * N); var e := PackedFloat32Array(); e.resize(N * N)
	for k in N * N: var p := _at(k); e[k] = minf(want[k] * 0.93, BANK + maxf(0.0, din[k] - 0.6) * (0.75 if want[k] > din[k] * 1.4 + 1.5 else 1.25)) + nz.get_noise_2d(p.x * 3.0, p.z * 3.0) * 0.5 * minf(1.0, din[k] * 0.3) if solid[k] == 1 else BANK * smoothstep(3.2, 0.4, dout[k])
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
			C.append(Color((1.0 - 0.3 * wet[k]) * (1.0 - 0.42 * smoothstep(0.6, 4.0, wall)), 1.0 - smoothstep(0.8, 3.0, wall) * 0.4 * smoothstep(2.2, 1.0, y) - 0.45 * smoothstep(0.55, 0.9, wet[k]), 1.0 - wet[k]))
		if hi < 0.01: continue
		for j in S: for i in S: var k := j * (S + 1) + i; I.append_array([k, k + 1, k + S + 1, k + 1, k + S + 2, k + S + 1])
		var A := []; A.resize(Mesh.ARRAY_MAX); A[Mesh.ARRAY_VERTEX] = V; A[Mesh.ARRAY_NORMAL] = Q; A[Mesh.ARRAY_COLOR] = C; A[Mesh.ARRAY_INDEX] = I; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A)
		var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = f.gmat; mi.position = at; mi.visibility_range_end = 95; mi.set_meta("soil", true); add_child(mi)
func _strays(r: RandomNumberGenerator, nz: FastNoiseLite) -> void: ## the hill does not stop, it thins out
	for i in 420:
		var a := r.randf() * TAU; var q := REACH - 6.0 + 26.0 * r.randf() * r.randf(); var p := c + Vector3(cos(a), 0, sin(a)) * q; var m := f.at(p.x, p.z); var d := dist(p.x, p.z)
		if d < 0.8 or maxf(m.r, maxf(m.g, m.b)) > 0.25 or nz.get_noise_2d(p.x * 1.4, p.z * 1.4) < 0.02 + (q - REACH) * 0.012 or maxf(absf(p.x), absf(p.z)) > 118: continue
		var s := r.randf_range(0.25, 0.7) if r.randf() < 0.72 else r.randf_range(0.8, 1.9) * clampf(1.4 - (q - REACH) * 0.05, 0.4, 1.0)
		_add(Transform3D(turn(r, Vector3(s * 1.25, s * r.randf_range(0.6, 1.0), s), 0.4), Vector3(p.x, s * r.randf_range(-0.25, 0.2), p.z)), ["hillstone", "k_slab", "k_round"][r.randi() % 3]); if s > 0.75 and d > s + 1.4: f.block(p.x, p.z, s * 0.95)
func turn(r: RandomNumberGenerator, half: Vector3, lean := 0.16) -> Basis: ## a loose stone: one of the ways it can sit, stretched, then leaned and spun
	var q := Basis.IDENTITY.rotated(Vector3.RIGHT, (r.randi() % 4) * PI / 2).rotated(Vector3.UP, (r.randi() % 4) * PI / 2).rotated(Vector3.BACK, (r.randi() % 2) * PI / 2)
	return Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-lean, lean)) * Basis(Vector3.BACK, r.randf_range(-lean, lean)) * Basis.from_scale(half) * q
func joint(a: float) -> float: ## rock splits along two directions at right angles. The nearest one, mostly
	var q := roundf((a - strike) / (PI / 2)) * PI / 2 + strike; return q + angle_difference(q, a) * 0.35
func bedded(r: RandomNumberGenerator, half: Vector3, yaw: float, any := true) -> Basis: ## a stone still where it was laid: on the slant, square to the joints
	return lay * Basis(Vector3.UP, yaw + r.randf_range(-0.07, 0.07)) * Basis.from_scale(half) * (Basis(Vector3.RIGHT, (r.randi() % 2) * PI) * Basis(Vector3.UP, (r.randi() % 2) * PI) if any else Basis.IDENTITY)
func _stones(din: PackedFloat32Array, solid: PackedByteArray, r: RandomNumberGenerator) -> void:
	var at := []; var ks := []; for k in N * N: if solid[k] == 1: ks.append([din[k] + r.randf() * 1.2, k])
	ks.sort_custom(func(a, b): return a[0] > b[0])
	for q in ks:
		var k: int = q[1]; var p := _at(k) + Vector3(r.randf_range(-0.4, 0.4), 0, r.randf_range(-0.4, 0.4)); var bare := want[k] - soil[k] > 1.0 or steep(k) > 1.1
		if not bare and (r.randf() < 0.5 or sin((dip.x * p.x + dip.z * p.z) * 9.0) + r.randf_range(-0.4, 0.4) < 0.55): continue # outcrops come up in lines, where one hard bed meets the air
		var w := clampf(din[k] * 0.55 + 0.6, 1.0, 2.7) * (1.0 if bare else 0.75); var ok := true
		for o in at: if Vector2(o[0].x - p.x, o[0].z - p.z).length() < 0.6 * minf(o[1], w * 1.5) + 0.42 * w: ok = false; break
		if not ok: continue
		at.append([p, w]); var g := away(p.x, p.z); var yaw := joint(atan2(g.x, g.y)); var h := maxf(want[k], soil[k] + 0.4) if bare else soil[k] + r.randf_range(0.1, 0.45)
		if not bare: _add(Transform3D(bedded(r, Vector3(w * 1.3, r.randf_range(0.35, 0.6), w), yaw), Vector3(p.x, h - 0.3, p.z)), "k_slab"); continue
		var tall := h - soil[k] * 0.4
		if din[k] < 3.0 and tall > 2.2 and r.randf() < 0.72: # a face, looking out, with a block behind it to be the rest of the hill
			var half := Vector3(w * 1.35 + 0.35, tall * 0.56, 1.0); _add(Transform3D(bedded(r, half, yaw, false), Vector3(p.x + sin(yaw) * 0.35, h - half.y * 0.95, p.z + cos(yaw) * 0.35)), "k_face%d" % (r.randi() % 2))
			_add(Transform3D(bedded(r, Vector3(w * 1.05, tall * 0.5, 0.9), yaw), Vector3(p.x - sin(yaw) * 0.9, h - tall * 0.5 - 0.25, p.z - cos(yaw) * 0.9)))
		else: var half := Vector3(w * r.randf_range(0.95, 1.25), maxf(tall * 0.55, w * 0.45), w * r.randf_range(0.9, 1.15)); _add(Transform3D(bedded(r, half, yaw), Vector3(p.x, h - half.y * 0.95, p.z)))
		if tall > 1.8 and r.randf() < 0.7: var th := r.randf_range(0.22, 0.42); _add(Transform3D(bedded(r, Vector3(w * 1.3, th, w * 1.1), yaw), Vector3(p.x + g.x * 0.3, h - th * 0.3, p.z + g.y * 0.3)), "k_slab") # the hard bed on top, standing out a little
		if w > 1.5 and din[k] > 1.2: # what has split off and still lies on top
			for q2 in 1 + r.randi() % 3: var s := w * r.randf_range(0.2, 0.46); var o := Vector2.from_angle(r.randf() * TAU) * w * r.randf_range(0.1, 0.75); _add(Transform3D(bedded(r, Vector3(s * 1.25, s * r.randf_range(0.45, 0.9), s), yaw + r.randf_range(-0.4, 0.4)), Vector3(p.x + o.x, h + s * 0.12, p.z + o.y)), "hillstone" if r.randf() < 0.6 else "k_slab")
			if r.randf() < 0.4: var s := r.randf_range(0.4, 0.8); var o := Vector2.from_angle(r.randf() * TAU) * w * 0.6; _add(Transform3D(Basis(Vector3.UP, r.randf() * TAU) * Basis.from_scale(Vector3(s, s * 0.6, s)), Vector3(p.x + o.x, h - 0.05, p.z + o.y)), "k_scree")
		if tall > 4.0: var y := h - tall * r.randf_range(0.4, 0.62); _add(Transform3D(bedded(r, Vector3(w * 1.25, 0.26, 1.0), yaw), Vector3(p.x + g.x * 0.55, y, p.z + g.y * 0.55)), "k_slab")
	_arch(r)
func finish() -> void: _heights(); _show(); _apron()
func relief(x: float, z: float) -> float: ## how much rock stands over this spot
	var g := away(x, z); var k := _ix(x - g.x * 2.5, z - g.y * 2.5); return want[k] if k >= 0 and sd[k] < 0 else 0.0
func _spill(r: RandomNumberGenerator) -> void: ## what has come down lies under where it came from: the fine stuff close in, the big ones rolled furthest
	for k in N * N:
		if sd[k] < -0.6 or sd[k] > 4.6: continue
		var p := _at(k) + Vector3(r.randf_range(-0.5, 0.5), 0, r.randf_range(-0.5, 0.5)); var up := relief(p.x, p.z); if up < 1.6: continue
		var road := f.at(p.x, p.z).r; var y := ground(p.x, p.z); var loose := clampf(up / 7.0, 0.2, 1.0)
		if sd[k] < 1.5 and r.randf() < 0.30 * loose: var s := r.randf_range(0.55, 1.05); _add(Transform3D(Basis(Vector3.UP, r.randf() * TAU) * Basis.from_scale(Vector3(s, s * 0.8, s)), Vector3(p.x, y - 0.06, p.z)), "k_scree")
		elif sd[k] > 0.8 and road < 0.55 and r.randf() < 0.06 * loose: var s := r.randf_range(0.28, 0.42) + sd[k] * 0.09; _add(Transform3D(turn(r, Vector3(s * 1.2, s * 0.85, s), 0.5), Vector3(p.x, y + s * 0.2, p.z)), "hillstone" if r.randf() < 0.6 else "k_slab")
	for m in mouths: # and what the water carried has had its corners worn off
		var p := _at(m[1]); var g := away(p.x, p.z)
		for i in 16:
			var o := Vector2(r.randf_range(0.2, 5.5), 0); var q := p + Vector3(g.x, 0, g.y) * o.x + Vector3(g.y, 0, -g.x) * r.randfn(0, 0.5 + o.x * 0.42); if dist(q.x, q.z) < 0.1: continue
			var s := r.randf_range(0.14, 0.34) * (1.25 - o.x * 0.1); _add(Transform3D(turn(r, Vector3(s * 1.2, s * 0.7, s), 0.3), Vector3(q.x, ground(q.x, q.z) + s * 0.15, q.z)), "k_round")
	for k in N * N: # boulders left in the beds of the streams
		if wet[k] > 0.55 and sd[k] < -0.5 and r.randf() < 0.22: var p := _at(k); var s := r.randf_range(0.22, 0.6); _add(Transform3D(turn(r, Vector3(s * 1.2, s * 0.75, s), 0.3), Vector3(p.x, soil[k] + s * 0.2, p.z)), "k_round")
func _ribs(r: RandomNumberGenerator) -> void: ## the same beds come up again all through the wood, on the same line
	var along := Vector3(cos(strike), 0, sin(strike)); var over := Vector3(-along.z, 0, along.x); var made := 0
	for t in 70:
		if made >= 13: break
		var p := Vector3(r.randf_range(-108, 108), 0, r.randf_range(-108, 108)); if p.length() < 34 or p.distance_to(c) < 48 or f.zones.any(func(z): return z.c.distance_to(p) < 17): continue
		made += 1; var L := r.randf_range(7, 17); var big := r.randf_range(0.7, 1.5); var x := -L; var gap := r.randf_range(4, 6); ribs.append(p)
		while x < L:
			gap -= 1.7; if gap < 0: gap = r.randf_range(5, 8); x += 3.4 # nothing in a wood runs unbroken, and the horde has to get through
			var e := 1.0 - absf(x) / L; var s := big * (0.45 + 0.75 * sqrt(e)); var q := p + along * x + over * (sin(x * 0.35 + t) * 1.1); x += s * r.randf_range(1.2, 2.0); var m := f.at(q.x, q.z); if maxf(m.r, maxf(m.g, m.b)) > 0.1 or r.randf() < 0.14: continue
			_add(Transform3D(lay * Basis(over.normalized().cross(Vector3.UP), 0.35) * Basis(Vector3.UP, -strike) * Basis.from_scale(Vector3(s * 1.35, s * 0.62, s * 0.8)), q + Vector3.UP * s * 0.12), "hillstone" if r.randf() < 0.55 else "k_slab"); f.block(q.x, q.z, s * 0.85, true)
			for i in range(-2, 3): for j in range(-2, 3): var v := Vector2i(roundi(q.x) + i, roundi(q.z) + j); if Vector2(v.x - q.x, v.y - q.z).length() < s * 1.1: low[v] = maxf(low.get(v, 0.0), s * 0.6)
			if r.randf() < 0.6: var u := q - over * r.randf_range(1.0, 2.2) * s; var z := r.randf_range(0.5, 0.9) * s; _add(Transform3D(Basis(Vector3.UP, r.randf() * TAU) * Basis.from_scale(Vector3(z, z * 0.7, z)), u - Vector3.UP * 0.05), "k_scree")
			if r.randf() < 0.25: var u := q + over * r.randf_range(1.5, 3.5); var z := r.randf_range(0.2, 0.5); _add(Transform3D(turn(r, Vector3(z * 1.2, z, z), 0.4), u + Vector3.UP * z * 0.1), "k_round" if r.randf() < 0.5 else "hillstone")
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
var all := {} # which stone: where it goes
func _add(t: Transform3D, kind := "hillstone") -> void: (all.get_or_add(kind, []) as Array).append(t)
func _heights() -> void: ## where feet go: the highest point of any stone over each cell
	for kind: String in all:
		if kind == "k_scree": continue
		var vs := Models.mesh(kind).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array; var few := PackedVector3Array(); for i in range(0, vs.size(), 2 if vs.size() < 330 else 3): few.append(vs[i])
		for t: Transform3D in all[kind]:
			if _ix(t.origin.x, t.origin.z) < 0: continue
			for v in t * few: var k := _ix(v.x, v.z); if k >= 0 and v.y > top[k]: top[k] = v.y
	var o := top.duplicate()
	for k in N * N:
		if sd[k] > 0.4: o[k] = maxf(0.0, soil[k]); continue
		var s := 0.0; var n := 0; for a in [0, -1, 1, -N, N]: var q := clampi(k + a, 0, N * N - 1); if top[q] > 0.3: s += top[q]; n += 1
		o[k] = maxf(s / n if n > 0 else 0.0, soil[k])
	top = o
func _show() -> void: ## one mesh, one material, drawn in patches of 18 m so the camera only pays for what it sees
	for kind: String in all:
		var ch := {}; var size := 18.0 if kind in ["hillstone", "k_slab"] else 28.0
		for t: Transform3D in all[kind]:
			var k := Vector2i(int(floor(t.origin.x / size)), int(floor(t.origin.z / size)))
			if not ch.has(k): ch[k] = []
			ch[k].append(t)
		for k in ch: var mi := _draw(ch[k], false, kind); if kind == "k_scree" or kind == "k_round": mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 40
	var crown := top.duplicate() # how high the land stands around each spot, for how much sky it loses
	for t in 3:
		var o := crown.duplicate(); for j in range(2, N - 2): for i in range(2, N - 2): var k := j * N + i; crown[k] = (o[k] * 2.0 + o[k - 2] + o[k + 2] + o[k - 2 * N] + o[k + 2 * N]) / 6.0
	var im := Image.create(N, N, false, Image.FORMAT_RGBAH); for k in N * N: var p := _at(k); im.set_pixel(k % N, k / N, Color(maxf(0.0, soil[k]), wet[k], f.at(p.x, p.z).r, crown[k]))
	var lt := ImageTexture.create_from_image(im); for m: ShaderMaterial in [surface(false), surface(true)]: m.set_shader_parameter("land", lt); m.set_shader_parameter("land_o", Vector2(c.x - N * 0.5, c.z - N * 0.5)); m.set_shader_parameter("dip", dip)
func surface(over: bool) -> ShaderMaterial:
	if mat == null:
		mat = ShaderMaterial.new(); mat.shader = load("res://shaders/hill.gdshader"); mat.set_shader_parameter("tex", load("res://assets/tex/hill.webp")); mat.set_shader_parameter("ntex", load("res://assets/tex/hill_n.webp")); mat.set_shader_parameter("fine", int(Game.setting("gfx", 1)) > 0); mat.set_shader_parameter("stone", Color(f.b.get("hill", "7c7a78"))); mat.set_shader_parameter("moss", 0.0 if f.b.ember else 1.0); mat.set_shader_parameter("earth", Color(f.b.path))
		for q in ["noise", "c0", "c1"]: mat.set_shader_parameter(q, f.gmat.get_shader_parameter(q))
		mat.set_shader_parameter("floor_tex", f.gmat.get_shader_parameter("tex")); mat2 = mat.duplicate(); mat2.shader = load("res://shaders/hill_over.gdshader")
	return mat2 if over else mat
func _draw(ts: Array, over: bool, kind := "hillstone") -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = Models.mesh(kind); mm.instance_count = ts.size(); count += ts.size(); for i in ts.size(): mm.set_instance_transform(i, ts[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = surface(over); mi.visibility_range_end = 64; add_child(mi); return mi
func glow(c: Color) -> void: if mat: for m: ShaderMaterial in [mat, mat2]: m.set_shader_parameter("bounce", Vector3(c.r, c.g, c.b))
func rumble(v: float) -> void: for m in [mat, mat2]: m.set_shader_parameter("stir", v)
