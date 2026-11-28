class_name Spider3D
extends RefCounted
## Procedural 3D spider. +X forward, +Y up, +Z right, feet at Y=0, body ~1.0 long.
## Skeleton: root, abdomen, thorax, head + 8 legs x 3 bones (coxa/femur, tibia, tarsus) = 27 bones.
const B_ROOT := 0
const B_ABD := 1
const B_THX := 2
const B_HEAD := 3
const B_LEG0 := 4     # leg k (0..7): bones 4+3k .. 6+3k ; k 0-3 = left front->back, 4-7 = right

static func _bc(b: int) -> Callable:
	return func(_u: float) -> Array: return [[b, 1.0]]

static func _col(ph: Dictionary, part: String) -> Callable:
	var pal: Dictionary = ph["pal"]
	var base: Color = pal["base"]; var dark: Color = pal["dark"]; var acc: Color = pal["accent"]; var belly: Color = pal["belly"]
	var seed_: int = ph.get("seed", 1)
	return func(p: Vector3, n: Vector3, u: float, v: float) -> Color:
		var c := base
		var soft := 0.9
		match part:
			"abd":
				# dorsal chevrons / hourglass mark, soft-edged
				var chev := sin((p.x * 22.0) + absf(p.z) * 16.0)
				c = c.lerp(acc, smoothstep(0.55, 0.9, chev) * clampf(n.y, 0.0, 1.0) * (0.45 + 0.4 * ph["pat_i"]))
				c = c.lerp(dark, clampf(-n.y * 1.2, 0.0, 1.0) * 0.5)
			"thx": c = base.lerp(dark, 0.25)
			"leg":
				c = base.lerp(dark, 0.3)
				if sin(p.x * 80.0 + p.z * 80.0 + float(seed_)) > 0.7 and absf(sin(u * 40.0)) > 0.5: c = c.lerp(acc, 0.25)
				c = c.lerp(c.lightened(0.25), smoothstep(0.75, 0.95, absf(sin(p.x * 130.0 + p.z * 90.0 + p.y * 60.0))) * 0.35)    # bristles
			"fang": c = Color(0.18, 0.1, 0.08); soft = 0.0
			"eye": c = Color(0.03, 0.03, 0.05); soft = 0.0
			"pad": c = dark.darkened(0.2)
		# bristle sheen
		c = c.lerp(Color(0.7, 0.75, 0.95), clampf(n.y * 1.4 - 0.9, 0.0, 1.0) * 0.12)
		c.a = soft
		return c

static func build(ph: Dictionary) -> Dictionary:
	var L: float = ph["L"]
	var legs_len: float = clampf(ph["limb_len"] / L * 1.2, 0.3, 0.52)
	var H := legs_len * 0.32 + 0.06
	var m := Loft.new(); m.skinned = true
	var rest: Array = []; rest.resize(4 + 24)
	# abdomen: big teardrop, tapered rear, slight upward tilt
	var ap: Array = Loft.curve([Vector3(-0.5, H + 0.04, 0), Vector3(-0.32, H + 0.1, 0), Vector3(-0.12, H + 0.07, 0), Vector3(0.02, H + 0.03, 0)], 14, true)
	var ar: Array = []
	for i in ap.size():
		var t := float(i) / (ap.size() - 1)
		var prof := pow(sin(clampf(0.03 + t * 0.95, 0.0, 1.0) * PI), 0.65) * (1.0 - 0.25 * t)
		var R: float = (0.17 + 0.05 * ph["armor"]) * prof
		ar.append(Vector2(maxf(R, 0.004), maxf(R * 0.92, 0.004)))
	m.add(ap, ar, _col(ph, "abd"), 22, [], [], Vector3.UP, _bc(B_ABD))
	# thorax + head
	var tp: Array = Loft.curve([Vector3(-0.04, H + 0.02, 0), Vector3(0.1, H + 0.04, 0), Vector3(0.24, H + 0.045, 0), Vector3(0.34, H + 0.03, 0)], 12, true)
	var tr: Array = []
	for i in tp.size():
		var t := float(i) / (tp.size() - 1)
		var prof := pow(sin(clampf(0.04 + t * 0.9, 0.0, 1.0) * PI), 0.55)
		tr.append(Vector2(maxf(0.1 * prof, 0.004), maxf(0.075 * prof, 0.004)))
	m.add(tp, tr, _col(ph, "thx"), 20, [], [], Vector3.UP, func(u): return [[B_THX, 1.0 - smoothstep(0.55, 0.8, u)], [B_HEAD, smoothstep(0.55, 0.8, u)]])
	# eyes: 8 beads in two rows (large middle pair)
	var e0 := Vector3(0.325, H + 0.075, 0)
	var rows := [[0.0, 0.0, 0.016], [0.034, 0.0, 0.016], [0.0, 0.05, 0.011], [0.0, -0.05, 0.011], [-0.034, 0.075, 0.012], [-0.034, -0.075, 0.012], [-0.07, 0.055, 0.01], [-0.07, -0.055, 0.01]]
	for r in rows:
		var rr_: float = r[2]
		m.add_sphere(e0 + Vector3(r[0] * 0.2 + 0.015, 0.012 - absf(r[0]) * 0.1, r[1] * 0.45), Vector3.ONE * rr_ * 1.5, _col(ph, "eye"), 8, 10, B_HEAD)
	# chelicerae + fangs
	for s in [-1, 1]:
		var c0 := Vector3(0.36, H + 0.0, s * 0.03)
		m.add([c0, c0 + Vector3(0.03, -0.03, s * 0.005), c0 + Vector3(0.04, -0.07, -s * 0.004)], [Vector2(0.026, 0.026), Vector2(0.02, 0.02), Vector2(0.006, 0.006)], _col(ph, "fang"), 8, [], [], Vector3.UP, _bc(B_HEAD))
		var pp := Vector3(0.35, H + 0.01, s * 0.075)           # pedipalps
		m.add([pp, pp + Vector3(0.07, -0.03, s * 0.02), pp + Vector3(0.12, -0.06, s * 0.012)], [Vector2(0.013, 0.013), Vector2(0.015, 0.015), Vector2(0.01, 0.01)], _col(ph, "leg"), 6, [], [], Vector3.UP, _bc(B_HEAD))
	# legs: coxa out and up, femur arching high, tibia down, tarsus to the ground
	var parent: Array = [-1, 0, 0, 2]
	var names: Array = ["root", "abdomen", "thorax", "head"]
	var thick: float = 0.017 + 0.01 * ph["strength"]
	for k in 8:
		var side := -1 if k < 4 else 1
		var idx := k % 4
		var ang := lerpf(0.75, -0.65, float(idx) / 3.0) + (0.0)       # front legs sweep forward, back legs trail
		var root_p := Vector3(0.16 - 0.065 * idx, H + 0.03, side * 0.075)
		var out := Vector3(sin(ang * 0.0) * 0.0, 0.0, float(side))
		var dir_xz := Vector3(cos(ang), 0.0, side * sin(absf(ang) * 0.0 + 1.0) * 0.0)
		var fwd := Vector3((0.9 if idx == 0 else (0.38 if idx == 1 else (-0.3 if idx == 2 else -0.95))), 0.0, 0.0)
		var knee := root_p + Vector3(fwd.x * legs_len * 0.6, legs_len * 0.55, side * legs_len * 0.55)
		var ankle := root_p + Vector3(fwd.x * legs_len * 1.2, legs_len * 0.2, side * legs_len * 1.05)
		var foot := Vector3(root_p.x + fwd.x * legs_len * 1.45, 0.008, side * legs_len * 1.2)
		var bb: int = B_LEG0 + 3 * k
		rest[bb] = root_p; rest[bb + 1] = knee; rest[bb + 2] = ankle
		parent.append(B_THX); parent.append(bb); parent.append(bb + 1)
		names.append("L%d_a" % k); names.append("L%d_b" % k); names.append("L%d_c" % k)
		var lp: Array = Loft.curve([root_p, root_p + (knee - root_p) * 0.5 + Vector3(0, 0.04, 0), knee, (knee + ankle) * 0.5 + Vector3(0, 0.0, 0), ankle, foot], 18, true)
		var lr_: Array = []
		for i in lp.size():
			var t := float(i) / (lp.size() - 1)
			var th: float = thick * (1.55 - 1.2 * pow(t, 0.8)) * (1.0 + 0.3 * exp(-pow((t - 0.4) / 0.08, 2.0))) * (1.0 + 0.2 * sin(float(k) * 1.3))
			lr_.append(Vector2(maxf(th, 0.004), maxf(th, 0.004)))
		m.add(lp, lr_, _col(ph, "leg"), 8, [], [], Vector3.UP, func(u): return [[B_THX, 1.0 - smoothstep(0.0, 0.18, u)], [bb, smoothstep(0.0, 0.18, u) * (1.0 - smoothstep(0.36, 0.5, u))], [bb + 1, smoothstep(0.36, 0.5, u) * (1.0 - smoothstep(0.68, 0.8, u))], [bb + 2, smoothstep(0.68, 0.8, u)]])
		m.add_sphere(knee, Vector3.ONE * thick * 1.2, _col(ph, "leg"), 6, 8, bb)
	rest[B_ROOT] = Vector3(0, H, 0); rest[B_ABD] = Vector3(-0.1, H + 0.05, 0); rest[B_THX] = Vector3(0.1, H + 0.03, 0); rest[B_HEAD] = Vector3(0.3, H + 0.04, 0)
	return {"mesh": m.to_mesh(), "ink": ph["pal"]["ink"], "height": H + legs_len * 0.5, "errors": m.validate(), "tris": m.idx.size() / 3, "rest": rest, "parent": parent, "names": names, "anim": "spider"}
