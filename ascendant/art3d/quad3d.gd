class_name Quad3D
extends RefCounted
## Procedural 3D quadruped (mammal / reptile-like) from phenotype. Model space: +X forward, +Y up, +Z right,
## feet on Y=0, body length ~1.0 (scaled by the caller). Everything is lofted from anatomy parameters.

static func _paint(ph: Dictionary, part: String) -> Callable:
	var pal: Dictionary = ph["pal"]
	var kind: int = ph["pat"]
	var inten: float = ph["pat_i"]
	var seed_: int = ph.get("seed", 1)
	var fur: float = ph["fur"]
	var base: Color = pal["base"]; var belly: Color = pal["belly"]; var dark: Color = pal["dark"]; var acc: Color = pal["accent"]
	return func(p: Vector3, n: Vector3, u: float, v: float) -> Color:
		var c := base
		# counter-shading: lighter belly, darker back (nature's own illustration)
		var down := clampf(-n.y * 1.4 - 0.1, 0.0, 1.0)
		var up := clampf(n.y * 1.2 - 0.3, 0.0, 1.0)
		c = c.lerp(belly, down * 0.85).lerp(dark, up * 0.28)
		var soft := 1.0
		match part:
			"torso", "neck", "tail":
				# organic, noise-warped, soft-edged markings (never geometric)
				var warp := sin(p.x * 17.0 + p.z * 23.0) * 0.05 + sin(p.y * 29.0 + p.x * 11.0) * 0.04
				if kind == 1:
					var s := sin((p.x + warp) * 26.0 + float(seed_ % 7))
					c = c.lerp(dark, smoothstep(0.25, 0.5, s) * (0.45 + 0.4 * inten) * clampf(1.0 - down * 1.5, 0.0, 1.0))
				elif kind == 2:
					var q := sin((p.x + warp) * 31.0 + p.z * 17.0 + float(seed_)) * sin(p.z * 29.0 - p.x * 13.0 + warp * 8.0)
					c = c.lerp(acc.lerp(dark, 0.45), smoothstep(0.42, 0.62, q) * (0.55 + 0.3 * inten) * (1.0 - smoothstep(0.2, 0.6, down)))
				elif kind == 3:
					var m1 := smoothstep(0.3, 0.7, n.y) * smoothstep(-0.2 + warp, 0.0 + warp, p.x + 0.2) * (1.0 - smoothstep(0.08 + warp, 0.2 + warp, p.x))
					c = c.lerp(acc.lerp(base, 0.45), m1 * (0.22 + 0.25 * inten))
				elif kind == 4:
					if part == "tail": c = c.lerp(dark, smoothstep(0.2, 0.45, sin(p.x * 34.0)) * 0.6)
					c = c.lerp(dark, smoothstep(0.7, 0.92, n.y) * 0.45)
			"head":
				# darker facial mask around the eyes, lighter muzzle underside
				if p.x > 0.0 and absf(n.z) > 0.3 and n.y > -0.2 and n.y < 0.5: c = c.lerp(dark, 0.18 + 0.2 * inten)
			"ear_in":
				c = acc.lightened(0.35).lerp(Color(0.95, 0.65, 0.65), 0.5)
				soft = 0.6
			"ear":
				c = base.lerp(dark, 0.25)
			"leg":
				c = c.lerp(dark, 0.22 * smoothstep(0.25, 0.6, u))
				if u > 0.88: c = c.lerp(dark, 0.45)    # darker lower leg/paw
			"paw":
				c = dark.lerp(Color(0.2, 0.14, 0.14), 0.4)
			"nose":
				c = Color(0.12, 0.08, 0.1); soft = 0.0
			"claw":
				c = Color(0.88, 0.84, 0.74); soft = 0.0
			"whisker":
				c = Color(0.95, 0.95, 0.92); soft = 0.0
		c.a = soft
		return c

static func _append_surface(mesh: ArrayMesh, l: Loft) -> void:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = l.verts; arr[Mesh.ARRAY_NORMAL] = l.norms; arr[Mesh.ARRAY_COLOR] = l.cols; arr[Mesh.ARRAY_INDEX] = l.idx
	arr[Mesh.ARRAY_TEX_UV] = l.uvs
	arr[Mesh.ARRAY_BONES] = l.bones; arr[Mesh.ARRAY_WEIGHTS] = l.weights
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

static func _belly_paint(ph: Dictionary) -> Callable:
	var b: Color = ph["pal"]["belly"]
	return func(p: Vector3, n: Vector3, u: float, v: float) -> Color:
		var c := b
		c.a = 1.0
		return c

static func _eye_paint(ph: Dictionary, look: Vector3) -> Callable:
	var iris: Color = ph["pal"]["dark"].lerp(ph["pal"]["eye"], 0.22).lerp(Color(0.25, 0.14, 0.08), 0.35).darkened(0.1)
	var sclera: Color = Color(0.2, 0.15, 0.14).lerp(ph["pal"]["dark"], 0.3)
	return func(p: Vector3, d: Vector3, u: float, v: float) -> Color:
		var f := d.dot(look)           # 1 = looking straight out of the eye
		var c := sclera                # rodent/mammal eyes: mostly dark, tiny sclera
		if f > 0.2: c = iris.lerp(sclera, smoothstep(0.55, 0.2, f))
		if f > 0.45: c = iris.lightened(0.1 * smoothstep(0.45, 0.8, f))
		if f > 0.86: c = Color(0.02, 0.015, 0.025)                  # pupil
		if d.dot((look + Vector3(0.3, 0.5, 0.0)).normalized()) > 0.955: c = Color(1, 1, 1)   # catchlight
		c.a = 0.0
		return c


# Bone layout (quadruped). Rest poses are joint positions in model space; all bone rest bases are identity.
const B_ROOT := 0
const B_SP0 := 1      # hips
const B_SP1 := 2
const B_SP2 := 3      # chest
const B_NECK := 4
const B_HEAD := 5
const B_TAIL0 := 6
const B_TAIL1 := 7
const B_TAIL2 := 8
const B_SCAP0 := 9    # right/left shoulder blade (slides on the ribcage; front legs hang from it)
const B_SCAP1 := 10
const B_LEG0 := 11    # then per leg 3 bones: upper, lower, paw  (legs: FR, FL, HR, HL)
const BONE_COUNT := 23

## Leg skinning: top of the limb is shared with the body bone (no tearing at the hip), then upper -> lower -> paw.
## Joint positions along the (cosine-eased) leg loft: knee at control point 2 of 6, ankle at 4 of 6.
const KNEE_U := 0.436
const ANKLE_U := 0.705
static func _leg_bf(anchor: int, lb: int, anchor2: int = -1) -> Callable:
	return func(u: float) -> Array:
		var fa := 0.115
		if u < 0.26:
			var w := smoothstep(0.0, 0.26, u)
			if anchor2 >= 0:      # shoulder: top of the limb is shared between scapula and ribcage so it cannot shear off the torso
				var top := 1.0 - w * 0.92
				return [[anchor, top * 0.5], [anchor2, top * 0.5], [lb, w * 0.92]]
			return [[anchor, 1.0 - w * 0.92], [lb, w * 0.92]]
		if u < KNEE_U - fa: return [[lb, 1.0]]
		if u < KNEE_U + fa:
			var w2 := smoothstep(KNEE_U - fa, KNEE_U + fa, u)
			return [[lb, 1.0 - w2], [lb + 1, w2]]
		if u < ANKLE_U - fa: return [[lb + 1, 1.0]]
		if u < ANKLE_U + fa:
			var w3 := smoothstep(ANKLE_U - fa, ANKLE_U + fa, u)
			return [[lb + 1, 1.0 - w3], [lb + 2, w3]]
		return [[lb + 2, 1.0]]

static func _bf_const(b: int) -> Callable:
	return func(u: float) -> Array: return [[b, 1.0]]

## Smooth blend along a chain: stops = [[u, bone], ...] ascending; weights cross-fade over `fade` around each boundary.
static func _bf_chain(stops: Array, fade: float = 0.12) -> Callable:
	return func(u: float) -> Array:
		var out: Array = []
		for i in stops.size():
			var lo: float = stops[i][0]
			var hi: float = stops[i + 1][0] if i + 1 < stops.size() else 99.0
			var w := 0.0
			if u >= lo and u < hi: w = 1.0
			# cross-fade near boundaries
			if i + 1 < stops.size():
				var edge: float = hi
				var d := (u - (edge - fade)) / (2.0 * fade)
				if u >= edge - fade and u < edge + fade:
					out.append([stops[i][1], 1.0 - clampf(d, 0.0, 1.0)])
					out.append([stops[i + 1][1], clampf(d, 0.0, 1.0)])
					return out
			if w > 0.0: return [[stops[i][1], 1.0]]
		return [[stops[stops.size() - 1][1], 1.0]]

static func _spread(v: float, mean: float, k: float) -> float:
	return mean + (v - mean) * k

static func _interp(stops: Array, t: float) -> float:
	for i in stops.size() - 1:
		if t <= stops[i + 1][0]:
			var k: float = (t - stops[i][0]) / maxf(stops[i + 1][0] - stops[i][0], 1e-5)
			return lerpf(stops[i][1], stops[i + 1][1], smoothstep(0.0, 1.0, k))
	return stops[stops.size() - 1][1]

## Returns {mesh: ArrayMesh, ink: Color, height: float, errors: Array, rest: Array, parent: Array, names: Array}
static func build(ph: Dictionary) -> Dictionary:
	var L: float = ph["L"]
	var W: float = clampf(_spread(ph["W"] / L, 0.18, 2.2), 0.09, 0.27)      # half-width (relative to body length 1.0); spread so species differ clearly
	var reptile: bool = ph["bp"] == Genome.BP.REPTILE
	var leg: float = clampf(_spread(ph["limb_len"] / L, 0.26, 2.7), 0.08, 0.4)
	if reptile: leg *= 0.5
	var bh: float = W * (1.0 if not reptile else 0.7)   # half height of torso
	var clear: float = leg * 0.55                        # belly clearance
	var H: float = clear + bh                            # torso centre height
	var hr: float = maxf(clampf(_spread(ph["head_r"] / L, 0.123, 2.0), 0.075, 0.2), W * 0.7)
	var fur: float = ph["fur"]
	var m := Loft.new()
	m.skinned = true
	m.floor_y = 0.0
	var fine := Loft.new()      # hairline parts (whiskers): own surface, no ink hull
	fine.skinned = true
	var rest: Array = []; rest.resize(BONE_COUNT)
	# ---------------------------------------------------------------- torso: egg-shaped, arched back
	var st: float = clampf(ph.get("stretch", 1.0), 0.85, 1.35)
	var TX0 := -0.3 * st; var TX1 := 0.16
	var tp: Array = []
	var N := 20
	for i in N:
		var t := 0.5 - 0.5 * cos(PI * float(i) / (N - 1))
		tp.append(Vector3(lerpf(TX0, TX1, t), H + bh * 0.16 * sin(t * PI) + (bh * 0.1 * t), 0))
	var tr: Array = []; var tsq: Array = []; var toff: Array = []
	var stops := [[0.0, 0.0], [0.05, 0.5], [0.18, 0.97], [0.46, 0.91], [0.72, 1.02], [1.0, 0.7]]     # hips -> waist -> ribcage -> chest
	for i in N:
		var t := 0.5 - 0.5 * cos(PI * float(i) / (N - 1))
		var prof := _interp(stops, t)
		var hip_t := (-0.18 * st - TX0) / (TX1 - TX0); var sh_t := (0.1 - TX0) / (TX1 - TX0)
		var bulge := 0.16 * exp(-pow((t - hip_t) / 0.11, 2.0)) + 0.1 * exp(-pow((t - sh_t) / 0.1, 2.0))
		var a := W * prof * (1.0 + 0.06 * (1.0 - t) + bulge)
		var b := bh * prof * (1.0 + 0.04 * (1.0 - t)) * (1.0 if t > 0.1 else 1.0)
		tr.append(Vector2(maxf(a, 0.003), maxf(b, 0.003))); tsq.append(2.0)
		toff.append(-bh * 0.1 * prof + bh * 0.04 * exp(-pow((t - 0.72) / 0.16, 2.0)))       # sagging belly, raised withers
	var tsplit0 := (-0.1 * st - TX0) / (TX1 - TX0); var tsplit1 := (0.08 - TX0) / (TX1 - TX0)
	m.add(tp, tr, _paint(ph, "torso"), 24, tsq, toff, Vector3.UP, _bf_chain([[0.0, B_SP0], [tsplit0, B_SP1], [tsplit1, B_SP2]], 0.2))
	# ---------------------------------------------------------------- head, blended into the shoulders
	var snout_len: float = hr * (0.3 + 1.6 * ph["snout"])
	var hx0 := 0.04                                  # starts well inside the chest
	var skull_x := 0.22 + hr * 0.5
	var hy: float = H + bh * 0.3
	var hp: Array = Loft.curve([Vector3(hx0, H + bh * 0.14, 0), Vector3(0.14, H + bh * 0.24, 0), Vector3(skull_x - hr * 0.5, hy, 0), Vector3(skull_x + hr * 0.3, hy - hr * 0.05, 0), Vector3(skull_x + hr * 0.9 + snout_len * 0.4, hy - hr * 0.28, 0), Vector3(skull_x + hr * 0.95 + snout_len, hy - hr * 0.42, 0)], 20, true)
	var hrad: Array = []; var hsq: Array = []
	for i in hp.size():
		var t := float(i) / (hp.size() - 1)
		var a: float; var b: float
		var chest_a := W * 0.78; var chest_b := bh * 0.9
		if t < 0.34:
			var k := smoothstep(0.0, 1.0, t / 0.34)
			a = lerpf(chest_a, hr * 0.98, k); b = lerpf(chest_b, hr * 0.98, k)
		elif t < 0.62:
			var k2 := (t - 0.34) / 0.28
			a = hr * (0.98 + 0.05 * sin(k2 * PI)); b = hr * (0.98 + 0.03 * sin(k2 * PI)) * lerpf(1.0, 0.92, k2)
		else:
			var k3 := (t - 0.62) / 0.38
			var tap := 1.0 - pow(k3, 1.5)
			a = hr * lerpf(0.2, 0.96, tap) * (0.9 + 0.1 * tap); b = hr * lerpf(0.18, 0.88, tap)
		if i == hp.size() - 1: a = maxf(a * 0.5, 0.004); b = maxf(b * 0.5, 0.004)
		hrad.append(Vector2(a, b)); hsq.append(2.0)
	m.add(hp, hrad, _paint(ph, "head"), 22, hsq, [], Vector3.UP, _bf_chain([[0.0, B_SP2], [0.2, B_NECK], [0.45, B_HEAD]], 0.2), false, true)
	var head_c: Vector3 = hp[int((hp.size() - 1) * 0.5)]
	var nose_p: Vector3 = hp[hp.size() - 1]
	var dk := Color(0.1, 0.07, 0.09)
	var hard := func(col: Color) -> Callable:
		return func(p: Vector3, d: Vector3, u: float, v: float) -> Color:
			var c := col
			c = c.lerp(Color(1, 1, 1), clampf(d.y * 1.6 - 0.9, 0.0, 1.0) * 0.55)   # moist highlight on top of nose/lid
			c.a = 0.0
			return c
	# nose pad (heart-ish: wide, slightly flat) with two nostrils
	m.add_sphere(nose_p + Vector3(hr * 0.02, hr * 0.03, 0), Vector3(hr * 0.24, hr * 0.17, hr * 0.27), hard.call(Color(0.2, 0.12, 0.14).lerp(ph["pal"]["accent"], 0.15)), 10, 14, B_HEAD)
	for s2 in ([-1, 1] if Loft.quality >= 0.7 else []):
		m.add_sphere(nose_p + Vector3(hr * 0.2, hr * 0.03, s2 * hr * 0.1), Vector3(hr * 0.06, hr * 0.045, hr * 0.07), hard.call(Color(0.03, 0.02, 0.03)), 6, 8, B_HEAD)
	# muzzle volume: whisker pads + cheek puffs (the bulge that makes a rodent/lagomorph face read as a face)
	for s2 in ([-1, 1] if Loft.quality >= 0.5 else []):
		var pad := nose_p + Vector3(-hr * 0.55, -hr * 0.16, s2 * hr * 0.3)
		m.add_sphere(pad, Vector3(hr * 0.4, hr * 0.3, hr * 0.3), _paint(ph, "head"), 10, 14, B_HEAD)
	m.add_sphere(nose_p + Vector3(-hr * 0.5, -hr * 0.42, 0.0), Vector3(hr * 0.42, hr * 0.2, hr * 0.38), _paint(ph, "head").call(Vector3(0, -1, 0), Vector3(0, -1, 0), 0.0, 0.0) if false else _belly_paint(ph), 8, 12, B_HEAD)   # chin
	# mouth line: a thin dark curve from under the nose, splitting and sweeping back along each side
	for s2 in ([-1, 1] if Loft.quality >= 0.7 else []):
		var mp0 := nose_p + Vector3(-hr * 0.05, -hr * 0.2, s2 * hr * 0.02)
		var mp1 := nose_p + Vector3(-hr * 0.35, -hr * 0.3, s2 * hr * 0.26)
		var mp2 := nose_p + Vector3(-hr * 0.8, -hr * 0.25, s2 * hr * 0.42)
		m.add([mp0, mp1, mp2], [Vector2(hr * 0.022, hr * 0.022), Vector2(hr * 0.026, hr * 0.026), Vector2(hr * 0.014, hr * 0.014)], hard.call(dk), 6, [], [], Vector3.UP, _bf_const(B_HEAD))
	# eyes: socket (dark rim), eyeball, upper lid -> an actual expressive eye instead of a dot
	var er_: float = hr * (0.17 + 0.08 * ph["eye_size"])
	var ei := int((hp.size() - 1) * 0.55)               # station whose true cross-section we sit the eye on
	var ecen: Vector3 = hp[ei]
	var ea: float = hrad[ei].x; var eb_: float = hrad[ei].y
	for s2 in [-1, 1]:
		var ang := 0.55
		var surf := ecen + Vector3(0.0, eb_ * sin(ang), s2 * ea * cos(ang))
		var outn := Vector3(0.12, sin(ang) / maxf(eb_, 0.001), s2 * cos(ang) / maxf(ea, 0.001)).normalized()
		var look := outn
		var ec: Vector3 = surf + outn * er_ * 0.05
		if Loft.quality >= 0.5: m.add_sphere(surf - outn * er_ * 0.55, Vector3.ONE * er_ * 1.12, hard.call(ph["pal"]["dark"].darkened(0.35)), 10, 14, B_HEAD)   # socket: only a thin rim shows
		m.add_sphere(ec, Vector3.ONE * er_, _eye_paint(ph, look), 14, 18, B_HEAD)
		if Loft.quality >= 0.5: m.add_sphere(ec + Vector3(-er_ * 0.08, er_ * 1.22, 0), Vector3(er_ * 1.0, er_ * 0.16, er_ * 1.0), _paint(ph, "head"), 8, 14, B_HEAD)   # thin raised lid: alert, calm brow
	# ears: rounded cups (vole/mole) to tall blades (hare) - size and roundness from the ear gene
	var er: float = ph["ear"]
	for s in ([-1, 1] if er > 0.06 else []):
		var eb := head_c + Vector3(-hr * 0.12, hr * 0.74, s * hr * 0.6)
		var eh: float = hr * (0.38 + 1.9 * er)
		var ew: float = hr * (0.34 + 0.34 * er)
		var ep: Array = Loft.curve([eb, eb + Vector3(-eh * 0.1, eh * 0.5, s * eh * 0.22), eb + Vector3(-eh * 0.2, eh * 1.0, s * eh * 0.42)], 8)
		var erad: Array = []
		for i in ep.size():
			var t := float(i) / (ep.size() - 1)
			var rr := ew * pow(maxf(1.0 - pow(t, 2.6), 0.0), 0.55)
			erad.append(Vector2(maxf(rr, 0.004), maxf(rr * (0.22 if er > 0.5 else 0.3) , 0.003)))
		m.add(ep, erad, _paint(ph, "ear"), 14, [], [], Vector3(1, 0, 0), _bf_const(B_HEAD), false, true)
		# inner ear: slightly smaller loft nudged forward so the pink face shows
		var ep2: Array = []
		for q in ep: ep2.append(q + Vector3(hr * 0.045, 0.0, 0.0))
		var erad2: Array = []
		for r_ in erad: erad2.append(Vector2(r_.x * 0.66, r_.y * 0.6))
		m.add(ep2, erad2, _paint(ph, "ear_in"), 12, [], [], Vector3(1, 0, 0), _bf_const(B_HEAD), false, true)
	# ---------------------------------------------------------------- legs: thigh -> knee -> shin -> hock/wrist -> slender metatarsus -> paw
	var lr: float = clampf(ph["limb_w"] / L * 0.9, 0.015, 0.036) * (1.0 + 0.35 * ph["armor"])
	var legs := [[0.1, 1], [0.1, -1], [-0.18 * st, 1], [-0.18 * st, -1]]
	for k in 4:
		var hx: float = legs[k][0]; var s: int = legs[k][1]
		var front := hx > 0.0
		var zz := s * W * (0.5 if not reptile else 1.05)
		var hip := Vector3(hx, clear + bh * 1.05, zz * 0.6)
		var pts: Array
		if reptile:
			pts = [hip, hip + Vector3(0, -leg * 0.1, s * leg * 0.9), hip + Vector3(0.02, -leg * 0.7, s * leg * 1.15), Vector3(hx + 0.07, 0.012, zz + s * leg * 1.2)]
		elif front:
			pts = [hip + Vector3(0, -bh * 0.1, 0), hip + Vector3(-0.012, -bh * 0.5, (zz - hip.z) * 0.5), Vector3(hx - 0.04, clear + leg * 0.46, zz + s * 0.006), Vector3(hx + 0.012, clear * 0.35 + leg * 0.15, zz + s * 0.006), Vector3(hx + 0.03, 0.016, zz + s * 0.006), Vector3(hx + 0.09, 0.01, zz + s * 0.006)]
		else:
			pts = [hip + Vector3(0.0, -bh * 0.1, 0), hip + Vector3(0.025, -bh * 0.55, (zz - hip.z) * 0.5), Vector3(hx + 0.065, clear + leg * 0.5, zz + s * 0.006), Vector3(hx - 0.055, clear * 0.4 + leg * 0.2, zz + s * 0.006), Vector3(hx - 0.03, 0.016, zz + s * 0.006), Vector3(hx + 0.06, 0.01, zz + s * 0.006)]
		var lp: Array = Loft.curve(pts, 16, true)
		var lrad: Array = []; var lsq: Array = []
		for i in lp.size():
			var t := float(i) / (lp.size() - 1)
			var taper := lerpf(1.7, 0.62, smoothstep(0.0, 0.62, t))            # strong upper limb tapering to a slim shin
			var knee_b := 0.42 * exp(-pow((t - 0.42) / 0.075, 2.0))              # knee / elbow
			var hock_b := 0.5 * exp(-pow((t - 0.64) / 0.06, 2.0))               # hock / wrist
			var thick: float = lr * (1.0 + (1.0 * ph["burrow"] if front else 0.0)) * (taper + knee_b + hock_b)
			var drum := 1.0 - smoothstep(0.0, 0.5, t)
			thick += (W * (0.07 if not front else 0.05) * drum * drum) if not reptile else 0.0
			var paw := smoothstep(0.82, 0.95, t)
			var domed := pow(clampf(t / 0.3, 0.02, 1.0), 0.6)
			lrad.append(Vector2(thick * (1.0 + 0.7 * paw) * domed, thick * (1.0 - 0.45 * paw) * domed))
			lsq.append(2.0)
		lrad[lrad.size() - 1] = lrad[lrad.size() - 1] * 0.3
		for li in lrad.size():      # a limb section may never reach below the ground plane
			var ry: float = lrad[li].y
			lrad[li] = Vector2(lrad[li].x, minf(ry, maxf(lp[li].y + 0.004, 0.004)))
		var lb: int = B_LEG0 + k * 3
		var anchor_bone: int = (B_SCAP0 + (0 if s > 0 else 1)) if front else B_SP0
		rest[lb] = hip
		rest[lb + 1] = pts[maxi(pts.size() - 4, 1)] if not reptile else pts[1]
		rest[lb + 2] = pts[pts.size() - 2]
		m.add(lp, lrad, _paint(ph, "leg"), 20, lsq, [], Vector3.UP, _leg_bf(anchor_bone, lb, B_SP2 if front else -1))
		var toe: Vector3 = lp[lp.size() - 1]
		m.add_sphere(lp[lp.size() - 2] + Vector3(0.018, 0.0, 0.0), Vector3(0.036, 0.016, lr * 1.5), _paint(ph, "paw"), 8, 12, lb + 2)      # real paw: broad pad under the toes
		if Loft.quality >= 0.5:
			var cl: float = 0.01 + (0.07 if front else 0.03) * ph["burrow"]
			for c in 3:
				var off := (c - 1) * lr * 0.62
				m.add([toe + Vector3(-0.004, 0.003, off), toe + Vector3(cl * 0.9, 0.0, off * 1.2)], [Vector2(lr * 0.2, lr * 0.16), Vector2(lr * 0.02, lr * 0.02)], _paint(ph, "claw"), 6, [], [], Vector3.UP, _bf_const(lb + 2))
	# ---------------------------------------------------------------- quills (porcupine and any mammal lineage whose armour evolves high)
	var qk: float = ph["quills"]
	if qk > 0.25 and Loft.quality >= 0.5:
		var nq := int((24 + 26 * qk) * (1.0 if Loft.quality >= 0.9 else 0.5))
		var qrng := RandomNumberGenerator.new(); qrng.seed = int(ph.get("seed", 1)) * 7919 + 13
		for i in nq:
			var f := 0.12 + 0.88 * float(i) / (nq - 1)
			var x := lerpf(TX0, TX1, f)
			var zz := qrng.randf_range(-1.0, 1.0)
			var y0 := H + bh * (0.85 + 0.15 * sin(f * PI)) * sqrt(maxf(1.0 - zz * zz, 0.15)) + bh * 0.1 * f
			var base := Vector3(x, y0, zz * W * 0.8)
			var dir := Vector3(-0.55 - 0.2 * qrng.randf(), 0.9, zz * 0.9).normalized()
			var ql: float = (0.07 + 0.07 * qk) * qrng.randf_range(0.75, 1.2)
			var qb: int = B_SP0 if x < -0.1 * st else (B_SP1 if x < 0.08 else B_SP2)
			m.add([base - dir * 0.01, base + dir * ql * 0.55, base + dir * ql], [Vector2(0.007, 0.007), Vector2(0.005, 0.005), Vector2(0.0012, 0.0012)], _paint(ph, "claw"), 5, [], [], Vector3.UP, _bf_const(qb))
	# ---------------------------------------------------------------- tail
	var tl: float = clampf(ph["tail_len"] / L, 0.08, 0.9)
	var rump := Vector3(TX0 + 0.03, H + bh * 0.02, 0)
	var plume: bool = fur > 0.7 and ph["climb"] > 0.6          # squirrel-style plume, curled up over the back
	if plume: tl = minf(tl, 0.58)
	var tail_pts: Array
	if plume:
		tail_pts = Loft.curve([rump, rump + Vector3(-tl * 0.18, bh * 0.3, 0), rump + Vector3(-tl * 0.3, bh * 0.3 + tl * 0.42, 0), rump + Vector3(tl * 0.02, bh * 0.35 + tl * 0.72, 0)], 14, true)
	else:
		tail_pts = Loft.curve([rump, rump + Vector3(-tl * 0.3, bh * 0.1, 0), rump + Vector3(-tl * 0.65, bh * 0.05 + tl * 0.12, 0), rump + Vector3(-tl, tl * 0.1, 0)], 12, true)
	var trad: Array = []
	var paddle: bool = ph["aqua"] > 0.8 and ph["fur"] > 0.5
	for i in tail_pts.size():
		var t := float(i) / (tail_pts.size() - 1)
		var base_r := W * 0.3 * (1.0 - 0.72 * t)
		if plume: base_r = W * (0.3 + 0.55 * sin(clampf(t * 1.05, 0.0, 1.0) * PI * 0.85)) * (1.0 - 0.2 * t * t)
		elif fur > 0.6: base_r = W * 0.42 * (0.8 + 0.45 * sin(t * PI)) * (1.0 - 0.5 * t * t)
		var a := base_r; var b := base_r
		if paddle: a = W * (0.2 + 0.55 * sin(clampf(t * 0.9 + 0.1, 0, 1) * PI)); b = W * 0.17 * (1.0 - 0.3 * t)
		trad.append(Vector2(maxf(a, 0.004), maxf(b, 0.004)))
	trad[trad.size() - 1] = trad[trad.size() - 1] * 0.3
	rest[B_TAIL0] = tail_pts[0]; rest[B_TAIL1] = tail_pts[tail_pts.size() / 3]; rest[B_TAIL2] = tail_pts[2 * tail_pts.size() / 3]
	m.add(tail_pts, trad, _paint(ph, "tail"), 14, [], [], Vector3.UP, _bf_chain([[0.0, B_TAIL0], [0.33, B_TAIL1], [0.66, B_TAIL2]], 0.12))
	# ---------------------------------------------------------------- whiskers (rooted on the whisker pads, un-outlined)
	if ph["snout"] > 0.2 and not reptile and Loft.quality >= 0.5:
		for s in [-1, 1]:
			for w in 3:
				var o := nose_p + Vector3(-hr * 0.55 + hr * 0.07 * (w % 2), hr * (-0.04 - 0.08 * w), s * hr * 0.5)
				var tip := o + Vector3(hr * (0.42 - 0.05 * w), hr * (0.06 - 0.16 * w), s * hr * (0.8 + 0.1 * w))
				var mid := (o + tip) * 0.5 + Vector3(hr * 0.08, hr * 0.09, 0)
				fine.add([o, mid, tip], [Vector2(hr * 0.006, hr * 0.006), Vector2(hr * 0.0045, hr * 0.0045), Vector2(hr * 0.0015, hr * 0.0015)], _paint(ph, "whisker"), 4, [], [], Vector3.UP, _bf_const(B_HEAD))
	rest[B_SCAP0] = Vector3(0.1, H + bh * 0.62, W * 0.3); rest[B_SCAP1] = Vector3(0.1, H + bh * 0.62, -W * 0.3)
	rest[B_ROOT] = Vector3(0.0, H, 0.0)
	rest[B_SP0] = Vector3(-0.2 * st, H, 0.0); rest[B_SP1] = Vector3(-0.02, H, 0.0); rest[B_SP2] = Vector3(0.14, H + bh * 0.1, 0.0)
	rest[B_NECK] = Vector3(0.2, H + bh * 0.2, 0.0); rest[B_HEAD] = Vector3(skull_x - hr * 0.3, hy, 0.0)
	var parent: Array = [-1, 0, 1, 2, 3, 4, 1, 6, 7, B_SP2, B_SP2]
	var names: Array = ["root", "spine0", "spine1", "spine2", "neck", "head", "tail0", "tail1", "tail2", "scapR", "scapL"]
	var legn := ["FR", "FL", "HR", "HL"]
	for k in 4:
		var front2: bool = k < 2
		parent.append((B_SCAP0 + k) if front2 else B_SP0); parent.append(B_LEG0 + k * 3); parent.append(B_LEG0 + k * 3 + 1)
		names.append(legn[k] + "_upper"); names.append(legn[k] + "_lower"); names.append(legn[k] + "_paw")
	var mesh := m.to_mesh()
	if fine.verts.size() > 0: _append_surface(mesh, fine)
	return {"mesh": mesh, "ink": ph["pal"]["ink"], "height": H + bh, "errors": m.validate(), "tris": m.idx.size() / 3, "rest": rest, "parent": parent, "names": names, "clear": clear, "leg": leg}
