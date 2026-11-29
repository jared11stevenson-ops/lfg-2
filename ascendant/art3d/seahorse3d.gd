class_name Seahorse3D
extends RefCounted
## Procedural 3D seahorse: upright S-curved bony trunk, horse-like head with a tubular snout and coronet, rippling dorsal fin,
## prehensile tail curled in a spiral. Floats; the tail bones curl and uncurl. Skeleton: root, trunk, head, 3 tail bones, fin.
const B_ROOT := 0
const B_TRUNK := 1
const B_HEAD := 2
const B_T0 := 3
const B_T1 := 4
const B_T2 := 5
const B_FIN := 6
const BONE_COUNT := 7

static func _bc(b: int) -> Callable:
	return func(_u: float) -> Array: return [[b, 1.0]]

static func _col(ph: Dictionary, part: String) -> Callable:
	var pal: Dictionary = ph["pal"]
	var base: Color = pal["base"]; var belly: Color = pal["belly"]; var dark: Color = pal["dark"]; var acc: Color = pal["accent"]
	return func(p: Vector3, n: Vector3, u: float, v: float) -> Color:
		var c := base
		var soft := 0.7
		match part:
			"trunk":
				var ring := smoothstep(0.55, 0.95, absf(sin(p.y * 46.0)))                    # bony plate rings
				c = c.lerp(dark, ring * 0.45)
				c = c.lerp(belly, clampf(-n.x * 1.2, 0.0, 1.0) * 0.5)
				c = c.lerp(acc, smoothstep(0.7, 1.0, sin(p.y * 17.0 + p.z * 11.0)) * ph["pat_i"] * 0.4)
			"tail":
				c = base.lerp(dark, 0.25 + 0.3 * smoothstep(0.6, 0.95, absf(sin(p.y * 40.0 + p.x * 40.0))))
			"head": c = base.lerp(belly, 0.15)
			"fin": c = acc.lerp(base, 0.4); soft = 0.35
			"spine": c = acc.darkened(0.15); soft = 0.4
			"eye": c = Color(0.02, 0.02, 0.03); soft = 0.0
			"ring": c = Color(0.95, 0.85, 0.5); soft = 0.2
		c.a = soft
		return c

static func build(ph: Dictionary) -> Dictionary:
	var m := Loft.new(); m.skinned = true
	var rest: Array = []; rest.resize(BONE_COUNT)
	var Hh := 0.12            # float height of the tail tip above the ground plane
	var R: float = clampf(ph["W"] / ph["L"] * 0.5, 0.05, 0.09)
	# trunk: head at the top, belly bulge, tapering to the tail
	var trunk: Array = Loft.curve([Vector3(0.1, 0.9, 0), Vector3(0.04, 0.78, 0), Vector3(0.0, 0.62, 0), Vector3(0.0, 0.46, 0), Vector3(-0.05, 0.32, 0), Vector3(-0.1, 0.22, 0)], 22, true)
	var trad: Array = []
	for i in trunk.size():
		var t := float(i) / (trunk.size() - 1)
		var prof := 0.6 + 0.7 * sin(clampf(t * 1.1, 0.0, 1.0) * PI * 0.85) - 0.45 * t * t
		trad.append(Vector2(maxf(R * prof * 0.9, 0.008), maxf(R * prof, 0.008)))
	m.add(trunk, trad, _col(ph, "trunk"), 16, [], [], Vector3.BACK, func(u): return [[B_HEAD, 1.0 - smoothstep(0.1, 0.22, u)], [B_TRUNK, smoothstep(0.1, 0.22, u) * (1.0 - smoothstep(0.85, 1.0, u))], [B_T0, smoothstep(0.85, 1.0, u)]], true, false)
	# head: angled forward, with a long tubular snout and a coronet
	var hc := Vector3(0.13, 0.92, 0)
	m.add_sphere(hc, Vector3(R * 1.25, R * 1.1, R * 1.0), _col(ph, "head"), 10, 14, B_HEAD)
	var snl: float = 0.07 + 0.08 * ph["snout"]
	m.add([hc + Vector3(R * 0.8, -R * 0.1, 0), hc + Vector3(R * 0.8 + snl * 0.5, -R * 0.18, 0), hc + Vector3(R * 0.8 + snl, -R * 0.2, 0)], [Vector2(R * 0.55, R * 0.5), Vector2(R * 0.32, R * 0.3), Vector2(R * 0.28, R * 0.26)], _col(ph, "head"), 10, [], [], Vector3.UP, _bc(B_HEAD))
	for k in 3:
		var cb := hc + Vector3(-R * 0.4 + k * R * 0.35, R * 0.95, 0)
		m.add([cb, cb + Vector3(-0.005, 0.03 + 0.01 * k, 0)], [Vector2(0.008, 0.008), Vector2(0.002, 0.002)], _col(ph, "spine"), 5, [], [], Vector3.UP, _bc(B_HEAD))
	for s in [-1, 1]:
		m.add_sphere(hc + Vector3(R * 0.55, R * 0.25, s * R * 0.85), Vector3.ONE * R * 0.34, _col(ph, "ring"), 8, 10, B_HEAD)
		m.add_sphere(hc + Vector3(R * 0.62, R * 0.25, s * R * 1.0), Vector3.ONE * R * 0.2, _col(ph, "eye"), 6, 8, B_HEAD)
	# dorsal fin: a thin fan on the back of the trunk
	var fp: Array = []; var frd: Array = []
	for i in 8:
		var f := float(i) / 7.0
		fp.append(Vector3(-R * 1.1, lerpf(0.72, 0.5, f), 0))
		frd.append(Vector2(0.004, 0.045 * sin(f * PI) + 0.01))
	m.add(fp, frd, _col(ph, "fin"), 6, [], [], Vector3.RIGHT, _bc(B_FIN), true, true)
	# pectoral fin buds
	for s in [-1, 1]:
		m.add([Vector3(0.0, 0.7, s * R * 0.9), Vector3(-0.02, 0.69, s * (R * 0.9 + 0.04))], [Vector2(0.006, 0.02), Vector2(0.003, 0.012)], _col(ph, "fin"), 5, [], [], Vector3.UP, _bc(B_TRUNK))
	# prehensile tail: tightening spiral behind and below the trunk (the animal grips a holdfast)
	var tp: Array = [Vector3(-0.1, 0.22, 0)]
	var turns := 1.3
	var cx := -0.2; var cy := 0.12
	for k in 22:
		var f := float(k) / 21.0
		var ang := PI * 0.1 + f * TAU * turns
		var rr := 0.13 * (1.0 - 0.78 * f)
		tp.append(Vector3(cx + cos(ang) * rr + 0.03, cy - sin(ang) * rr + 0.04, 0))
	var tc: Array = Loft.curve(tp, 40, true)
	var trd: Array = []
	for i in tc.size():
		var t := float(i) / (tc.size() - 1)
		var w := maxf(R * 0.55 * (1.0 - 0.85 * t), 0.004)
		trd.append(Vector2(w, w))
	m.add(tc, trd, _col(ph, "tail"), 10, [], [], Vector3.BACK, Quad3D._bf_chain([[0.0, B_T0], [0.35, B_T1], [0.7, B_T2]], 0.12), false, true)
	rest[B_ROOT] = Vector3(0, 0.5, 0); rest[B_TRUNK] = Vector3(0.0, 0.55, 0); rest[B_HEAD] = Vector3(0.1, 0.84, 0)
	rest[B_T0] = Vector3(-0.1, 0.22, 0); rest[B_T1] = tc[tc.size() / 3]; rest[B_T2] = tc[2 * tc.size() / 3]
	rest[B_FIN] = Vector3(-R * 1.1, 0.62, 0)
	var parent: Array = [-1, 0, 1, 1, 3, 4, 1]
	var names: Array = ["root", "trunk", "head", "tail0", "tail1", "tail2", "fin"]
	return {"mesh": m.to_mesh(), "ink": ph["pal"]["ink"], "height": 1.0 + Hh, "errors": m.validate(), "tris": m.idx.size() / 3, "rest": rest, "parent": parent, "names": names, "anim": "seahorse", "scale": 0.55}
