class_name Crab3D
extends RefCounted
## Procedural 3D deep-sea crab: wide pale carapace, two chelipeds (one crusher), 4 walking legs per side, eyestalks.
## +X forward, +Z right, feet at Y=0. Skeleton: root, body, 2 claws x 3 bones, 8 legs x 3 bones = 32 bones.
const B_ROOT := 0
const B_BODY := 1
const B_CL0 := 2        # claw s: 2+3s .. 4+3s (s 0 = left, 1 = right): arm, palm, finger
const B_LEG0 := 8       # leg k (0..7): 8+3k .. 10+3k ; k 0-3 left front->back, 4-7 right
const BONE_COUNT := 32

static func _bc(b: int) -> Callable:
	return func(_u: float) -> Array: return [[b, 1.0]]

static func _col(ph: Dictionary, part: String) -> Callable:
	var pal: Dictionary = ph["pal"]
	var base: Color = pal["base"]; var dark: Color = pal["dark"]; var acc: Color = pal["accent"]; var belly: Color = pal["belly"]
	var seed_: int = ph.get("seed", 1)
	return func(p: Vector3, n: Vector3, u: float, v: float) -> Color:
		var c := base
		var soft := 0.75
		match part:
			"shell":
				c = base.lerp(belly, clampf(-n.y, 0.0, 1.0) * 0.7)
				var gr := smoothstep(0.6, 0.95, sin(p.x * 38.0) * sin(p.z * 30.0 + 1.0))             # granulation
				c = c.lerp(c.lightened(0.2), gr * 0.3)
				c = c.lerp(dark, smoothstep(0.55, 0.9, absf(sin((p.x - 0.02) * 22.0 + absf(p.z) * 7.0))) * 0.25 * clampf(n.y, 0.0, 1.0))   # carapace grooves
				if ph["pat"] != 0 and sin(p.z * 30.0 + float(seed_)) > 0.75: c = c.lerp(acc, 0.35 * ph["pat_i"])
			"claw": c = base.lerp(acc, 0.12).darkened(0.06); c = c.lerp(c.lightened(0.2), smoothstep(0.6, 0.95, absf(sin(p.x * 70.0 + p.z * 40.0))) * 0.2); soft = 0.65
			"tip": c = acc.darkened(0.3); soft = 0.3
			"leg":
				c = base.lerp(dark, 0.3)
				c = c.lerp(acc, smoothstep(0.8, 0.95, sin(u * 40.0)) * 0.2)
				c = c.lerp(Color(0.8, 0.8, 0.9), clampf(n.y * 1.4 - 0.9, 0.0, 1.0) * 0.1)
			"eye": c = Color(0.85, 0.88, 0.95); soft = 0.0                                       # pale deep-sea eyes
			"pupil": c = Color(0.02, 0.02, 0.04); soft = 0.0
		c.a = soft
		return c

static func build(ph: Dictionary) -> Dictionary:
	var L: float = ph["L"]
	var legs_len: float = clampf(ph["limb_len"] / L * 1.2, 0.22, 0.38)
	var Wc: float = clampf(ph["W"] / L * 2.0, 0.26, 0.42)         # carapace half-width
	var H := legs_len * 0.36 + 0.05                                # body centre height
	var m := Loft.new(); m.skinned = true
	var rest: Array = []; rest.resize(BONE_COUNT)
	# carapace: wide flat-domed ellipsoid + raised ridge ("gastric region") + underbelly plate
	m.add_sphere(Vector3(0.0, H, 0), Vector3(0.32, 0.11 + 0.03 * ph["armor"], Wc), _col(ph, "shell"), 14, 22, B_BODY)
	m.add_sphere(Vector3(0.02, H + 0.05, 0), Vector3(0.2, 0.08, Wc * 0.6), _col(ph, "shell"), 10, 16, B_BODY)
	m.add_sphere(Vector3(0.0, H - 0.05, 0), Vector3(0.24, 0.05, Wc * 0.85), _col(ph, "leg"), 8, 12, B_BODY)
	# lateral spines on the carapace edge (more armour -> more spines)
	if Loft.quality >= 0.5:
		for s in [-1, 1]:
			for i in 3 + int(3 * ph["armor"]):
				var x := 0.22 - i * 0.1
				var zb := Wc * sqrt(maxf(1.0 - pow(x / 0.32, 2.0), 0.0))
				m.add([Vector3(x, H + 0.02, s * zb * 0.98), Vector3(x - 0.01, H + 0.045, s * (zb + 0.03))], [Vector2(0.014, 0.014), Vector2(0.003, 0.003)], _col(ph, "claw"), 6, [], [], Vector3.UP, _bc(B_BODY))
	# eyestalks
	for s in [-1, 1]:
		var b := Vector3(0.3, H + 0.07, s * 0.07)
		var t := b + Vector3(0.06, 0.05, s * 0.03)
		m.add([b, t], [Vector2(0.012, 0.012), Vector2(0.01, 0.01)], _col(ph, "leg"), 6, [], [], Vector3.UP, _bc(B_BODY))
		m.add_sphere(t, Vector3.ONE * (0.018 + 0.012 * ph["eye_size"]), _col(ph, "eye"), 8, 10, B_BODY)
		m.add_sphere(t + Vector3(0.012, 0.004, s * 0.003), Vector3.ONE * 0.008, _col(ph, "pupil"), 6, 8, B_BODY)
	# mouthparts (maxillipeds) under the front edge
	m.add_sphere(Vector3(0.3, H - 0.05, 0), Vector3(0.05, 0.03, 0.09), _col(ph, "tip"), 8, 10, B_BODY)
	# chelipeds: arm -> elbow -> palm with a fixed finger and a movable dactyl; one crusher larger than the other
	var parent: Array = [-1, 0]
	var names: Array = ["root", "body"]
	for s in 2:
		var side := -1 if s == 0 else 1
		var big := 1.0 if ((int(ph.get("seed", 1)) % 2 == 0) == (side > 0)) else 0.72
		var cb: int = B_CL0 + 3 * s
		var sh := Vector3(0.27, H, side * Wc * 0.55)
		var el := Vector3(0.38, H + 0.04, side * (Wc * 0.55 + 0.1))
		var wr := Vector3(0.48, H + 0.01, side * (Wc * 0.55 + 0.1))
		var ph_c := Vector3(0.56, H, side * (Wc * 0.55 + 0.08))       # palm centre
		var pr: float = 0.095 * big * (1.0 + 0.3 * ph["strength"])
		rest[cb] = sh; rest[cb + 1] = el; rest[cb + 2] = ph_c + Vector3(pr * 0.7, 0, 0)
		parent.append(B_BODY); parent.append(cb); parent.append(cb + 1)
		names.append("C%d_arm" % s); names.append("C%d_palm" % s); names.append("C%d_dactyl" % s)
		var ap: Array = Loft.curve([sh, (sh + el) * 0.5 + Vector3(0, 0.02, 0), el, wr], 10, true)
		var arad: Array = []
		for i in ap.size(): arad.append(Vector2(0.045 + 0.015 * big, 0.04 + 0.012 * big))
		m.add(ap, arad, _col(ph, "claw"), 10, [], [], Vector3.UP, func(u): return [[B_BODY, 1.0 - smoothstep(0.0, 0.2, u)], [cb, smoothstep(0.0, 0.2, u) * (1.0 - smoothstep(0.5, 0.7, u))], [cb + 1, smoothstep(0.5, 0.7, u)]])
		m.add_sphere(el, Vector3.ONE * 0.036, _col(ph, "claw"), 8, 10, cb + 1)
		m.add_sphere(ph_c, Vector3(pr * 1.1, pr * 0.8, pr * 0.9), _col(ph, "claw"), 10, 14, cb + 1)
		# fixed finger (inner side) and dactyl (outer side), both tapering curved tips
		for fi in 2:
			var z0: float = -side * pr * 0.35 if fi == 0 else side * pr * 0.35
			var fb: int = cb + 1 if fi == 0 else cb + 2
			var bend: float = (-side if fi == 0 else side) * pr * 0.25
			var f0 := ph_c + Vector3(pr * 0.7, 0, z0)
			var fp: Array = Loft.curve([f0, f0 + Vector3(pr * 0.9, 0, z0 * 0.2 + bend * 0.2), f0 + Vector3(pr * 1.7, 0, bend)], 8, true)
			var frd: Array = []
			for i in fp.size():
				var t := float(i) / (fp.size() - 1)
				frd.append(Vector2(maxf(pr * 0.34 * (1.0 - 0.85 * t), 0.004), maxf(pr * 0.38 * (1.0 - 0.8 * t), 0.004)))
			m.add(fp, frd, _col(ph, "tip") if false else _col(ph, "claw"), 8, [], [], Vector3.UP, _bc(fb))
			m.add_sphere(f0 + Vector3(pr * 1.7, 0, bend), Vector3.ONE * pr * 0.06, _col(ph, "tip"), 4, 6, fb)
	# legs: coxa out, merus up and out, carpus/propodus down to a pointed dactyl on the ground
	var thick: float = 0.022 + 0.01 * ph["strength"]
	for k in 8:
		var side := -1 if k < 4 else 1
		var idx := k % 4
		var root_p := Vector3(0.14 - 0.1 * idx, H - 0.01, side * Wc * 0.8)
		var spread := (idx - 1.5) * 0.09
		var knee := root_p + Vector3(spread * 0.5, legs_len * 0.55, side * legs_len * 0.55)
		var ankle := root_p + Vector3(spread, legs_len * 0.2, side * legs_len * 1.05)
		var foot := Vector3(root_p.x + spread * 1.8, 0.008, side * (Wc * 0.8 + legs_len * 1.35))
		var bb: int = B_LEG0 + 3 * k
		rest[bb] = root_p; rest[bb + 1] = knee; rest[bb + 2] = ankle
		parent.append(B_BODY); parent.append(bb); parent.append(bb + 1)
		names.append("L%d_a" % k); names.append("L%d_b" % k); names.append("L%d_c" % k)
		var lp: Array = Loft.curve([root_p, (root_p + knee) * 0.5 + Vector3(0, 0.02, 0), knee, (knee + ankle) * 0.5, ankle, foot], 16, true)
		var lr_: Array = []
		for i in lp.size():
			var t := float(i) / (lp.size() - 1)
			var th: float = thick * (1.3 - 0.95 * pow(t, 0.7)) * (1.0 + 0.35 * exp(-pow((t - 0.38) / 0.1, 2.0)))
			lr_.append(Vector2(maxf(th * 0.9, 0.004), maxf(th * 1.15, 0.004)))      # leg slightly flattened (blade-like)
		m.add(lp, lr_, _col(ph, "leg"), 8, [], [], Vector3.UP, func(u): return [[B_BODY, 1.0 - smoothstep(0.0, 0.16, u)], [bb, smoothstep(0.0, 0.16, u) * (1.0 - smoothstep(0.34, 0.5, u))], [bb + 1, smoothstep(0.34, 0.5, u) * (1.0 - smoothstep(0.66, 0.8, u))], [bb + 2, smoothstep(0.66, 0.8, u)]])
		m.add_sphere(knee, Vector3.ONE * thick * 1.2, _col(ph, "leg"), 6, 8, bb)
	rest[B_ROOT] = Vector3(0, H, 0); rest[B_BODY] = Vector3(0, H, 0)
	return {"mesh": m.to_mesh(), "ink": ph["pal"]["ink"], "height": H + 0.12, "errors": m.validate(), "tris": m.idx.size() / 3, "rest": rest, "parent": parent, "names": names, "anim": "crab"}
