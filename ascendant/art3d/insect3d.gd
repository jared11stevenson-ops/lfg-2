class_name Insect3D
extends RefCounted
## Procedural 3D insect (ant/beetle-like). +X forward, +Y up, +Z right, feet at Y=0, body ~1.0 long.
## Skeleton: root, abdomen, thorax, head, 2 antennae x 2 bones, 6 legs x 3 bones.
const B_ROOT := 0
const B_ABD := 1
const B_THX := 2
const B_HEAD := 3
const B_ANT := 4       # 4,5 left; 6,7 right
const B_LEG0 := 8      # leg k: 8+3k .. 10+3k ; k 0-2 left front->back, 3-5 right
static func _bc(b: int) -> Callable:
	return func(_u: float) -> Array: return [[b, 1.0]]

static func _col(ph: Dictionary, part: String) -> Callable:
	var pal: Dictionary = ph["pal"]
	var base: Color = pal["base"]; var dark: Color = pal["dark"]; var acc: Color = pal["accent"]
	return func(p: Vector3, n: Vector3, u: float, v: float) -> Color:
		var c := base
		var soft := 0.2        # hard chitin: gloss, no fur fuzz
		match part:
			"abd":
				# segmented plates: soft banding + glossy highlight
				var band := smoothstep(0.7, 0.95, sin(p.x * 46.0))
				c = c.lerp(dark, band * 0.4)
				c = c.lerp(acc, smoothstep(0.55, 0.9, sin(p.x * 18.0 + 1.0)) * clampf(n.y, 0.0, 1.0) * 0.3 * ph["pat_i"])
			"thx": c = base.lerp(dark, 0.1)
			"head": c = base.lerp(dark, 0.18)
			"leg": c = base.lerp(dark, 0.32)
			"mand": c = Color(0.2, 0.12, 0.08).lerp(acc, 0.15); soft = 0.0
			"eye": c = Color(0.04, 0.04, 0.06); soft = 0.0
			"ant": c = dark.darkened(0.1)
		# glossy specular band (chitin)
		c = c.lerp(Color(0.9, 0.95, 1.0), pow(clampf(n.y, 0.0, 1.0), 6.0) * 0.38)
		c.a = soft
		return c

static func build(ph: Dictionary) -> Dictionary:
	var L: float = ph["L"]
	var ll: float = clampf(ph["limb_len"] / L * 1.5, 0.3, 0.55)
	var H := ll * 0.45 + 0.04
	var m := Loft.new(); m.skinned = true
	var rest: Array = []; rest.resize(8 + 18)
	# gaster (abdomen): glossy ovoid with a pedicel (waist) joining the thorax
	var ap: Array = Loft.curve([Vector3(-0.52, H + 0.02, 0), Vector3(-0.34, H + 0.05, 0), Vector3(-0.18, H + 0.03, 0), Vector3(-0.1, H + 0.0, 0)], 12, true)
	var ar: Array = []
	for i in ap.size():
		var t := float(i) / (ap.size() - 1)
		var prof := pow(sin(clampf(0.03 + t * 0.94, 0.0, 1.0) * PI), 0.62) * (1.0 - 0.3 * pow(t, 2.0))
		var R: float = (0.15 + 0.04 * ph["armor"]) * prof
		ar.append(Vector2(maxf(R * 0.92, 0.004), maxf(R, 0.004)))
	m.add(ap, ar, _col(ph, "abd"), 22, [], [], Vector3.UP, _bc(B_ABD))
	# pedicel + thorax (mesosoma): narrow waist, humped back
	var tp: Array = Loft.curve([Vector3(-0.12, H, 0), Vector3(-0.04, H + 0.01, 0), Vector3(0.1, H + 0.04, 0), Vector3(0.2, H + 0.025, 0)], 12, true)
	var tr: Array = []
	for i in tp.size():
		var t := float(i) / (tp.size() - 1)
		var R: float = lerpf(0.02, 0.075, smoothstep(0.0, 0.35, t)) * (1.0 - 0.15 * pow(t, 3.0)) * (0.9 + 0.2 * sin(t * PI))
		tr.append(Vector2(maxf(R, 0.004), maxf(R * 1.05, 0.004)))
	m.add(tp, tr, _col(ph, "thx"), 18, [], [], Vector3.UP, _bc(B_THX))
	# head: slightly flattened capsule
	var hp: Array = Loft.curve([Vector3(0.18, H + 0.03, 0), Vector3(0.27, H + 0.035, 0), Vector3(0.36, H + 0.025, 0), Vector3(0.42, H + 0.01, 0)], 10, true)
	var hrr: Array = []
	var hs: float = clampf(ph["head_r"] / L * 2.1, 0.095, 0.15)
	for i in hp.size():
		var t := float(i) / (hp.size() - 1)
		var prof := pow(sin(clampf(0.06 + t * 0.88, 0.0, 1.0) * PI), 0.55)
		hrr.append(Vector2(maxf(hs * prof, 0.004), maxf(hs * 0.88 * prof, 0.004)))
	m.add(hp, hrr, _col(ph, "head"), 18, [], [], Vector3.UP, _bc(B_HEAD))
	var hc := Vector3(0.3, H + 0.035, 0)
	for s in [-1, 1]:
		# compound eyes on the sides of the head
		m.add_sphere(hc + Vector3(0.03, 0.012, s * hs * 0.82), Vector3(0.026, 0.03, 0.02) * (0.8 + 0.6 * ph["eye_size"]), _col(ph, "eye"), 8, 12, B_HEAD)
		# mandibles: curved toothed jaws sized by bite
		var mb := Vector3(0.41, H + 0.0, s * 0.03)
		var ml: float = 0.05 + 0.07 * clampf(ph["bite"] / 2.0, 0.0, 1.0)
		m.add([mb, mb + Vector3(ml * 0.6, -0.004, s * ml * 0.1), mb + Vector3(ml, 0.0, -s * ml * 0.4)], [Vector2(0.014, 0.012), Vector2(0.011, 0.01), Vector2(0.003, 0.003)], _col(ph, "mand"), 6, [], [], Vector3.UP, _bc(B_HEAD))
	# antennae: elbowed, 2 segments (scape long, funiculus bent), each with its own bone
	var parent: Array = [-1, 0, 0, 2]
	var names: Array = ["root", "abdomen", "thorax", "head"]
	for s in [-1, 1]:
		var ab: int = B_ANT + (0 if s < 0 else 2)
		var a0 := Vector3(0.4, H + 0.05, s * 0.035)
		var a1 := a0 + Vector3(0.14, 0.09, s * 0.08)
		var a2 := a1 + Vector3(0.17, 0.0, s * 0.06)
		rest[ab] = a0; rest[ab + 1] = a1
		parent.append(B_HEAD); parent.append(ab)
		names.append("antL%d" % (ab)); names.append("antL%d" % (ab + 1))
		var ap2: Array = Loft.curve([a0, (a0 + a1) * 0.5, a1, (a1 + a2) * 0.5 + Vector3(0, -0.02, 0), a2 + Vector3(0, -0.05, 0)], 12, true)
		var arr_: Array = []
		for i in ap2.size():
			var t := float(i) / (ap2.size() - 1)
			arr_.append(Vector2(0.007 * (1.0 - 0.45 * t), 0.007 * (1.0 - 0.45 * t)))
		m.add(ap2, arr_, _col(ph, "ant"), 6, [], [], Vector3.UP, func(u): return [[ab, 1.0 - smoothstep(0.35, 0.5, u)], [ab + 1, smoothstep(0.35, 0.5, u)]])
	# legs: 3 pairs, tripod stance; coxa out, femur up and out, tibia down to a tiny claw
	var thick: float = 0.015 + 0.006 * ph["strength"]
	for k in 6:
		var side := -1 if k < 3 else 1
		var idx := k % 3
		var rp := Vector3(0.14 - 0.1 * idx, H - 0.01, side * 0.04)
		var fx: float = [0.6, 0.0, -0.75][idx]
		var knee := rp + Vector3(fx * ll * 0.35, ll * 0.5, side * ll * 0.55)
		var foot := Vector3(rp.x + fx * ll * 0.9, 0.006, side * ll * 1.0)
		var bb: int = B_LEG0 + 3 * k
		rest[bb] = rp; rest[bb + 1] = knee; rest[bb + 2] = rp.lerp(foot, 0.45) + Vector3(0, ll * 0.15, 0)
		parent.append(B_THX); parent.append(bb); parent.append(bb + 1)
		names.append("L%d_a" % k); names.append("L%d_b" % k); names.append("L%d_c" % k)
		var lp: Array = Loft.curve([rp, rp + (knee - rp) * 0.55, knee, (knee + foot) * 0.5 + Vector3(0, 0.02, 0), foot], 16, true)
		var lr_: Array = []
		for i in lp.size():
			var t := float(i) / (lp.size() - 1)
			var th: float = thick * (1.7 - 1.1 * pow(t, 0.7)) * (1.0 + 0.35 * exp(-pow((t - 0.5) / 0.09, 2.0)))
			lr_.append(Vector2(maxf(th, 0.003), maxf(th, 0.003)))
		m.add(lp, lr_, _col(ph, "leg"), 8, [], [], Vector3.UP, func(u): return [[B_THX, 1.0 - smoothstep(0.0, 0.2, u)], [bb, smoothstep(0.0, 0.2, u) * (1.0 - smoothstep(0.38, 0.52, u))], [bb + 1, smoothstep(0.38, 0.52, u) * (1.0 - smoothstep(0.68, 0.82, u))], [bb + 2, smoothstep(0.68, 0.82, u)]])
	rest[B_ROOT] = Vector3(0, H, 0); rest[B_ABD] = Vector3(-0.15, H + 0.03, 0); rest[B_THX] = Vector3(0.04, H + 0.02, 0); rest[B_HEAD] = Vector3(0.24, H + 0.03, 0)
	return {"mesh": m.to_mesh(), "ink": ph["pal"]["ink"], "height": H + 0.2, "errors": m.validate(), "tris": m.idx.size() / 3, "rest": rest, "parent": parent, "names": names, "anim": "insect"}
