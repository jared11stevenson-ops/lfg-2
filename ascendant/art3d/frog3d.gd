class_name Frog3D
extends RefCounted
## Procedural 3D frog/toad (sitting pose). +X forward, +Y up, +Z right, feet on Y=0, body ~1.0 long.
## Skeleton: root, body, head, throat (scale pulse = breathing), 4 legs x (upper, lower, foot).
const B_ROOT := 0
const B_BODY := 1
const B_HEAD := 2
const B_THROAT := 3
const B_HL := 4     # hind left: up, low, foot  (4,5,6)
const B_HR := 7     # hind right (7,8,9)
const B_FL := 10    # front left (10,11,12)
const B_FR := 13    # front right (13,14,15)
const BONES := 16

static func _bc(b: int) -> Callable:
	return func(_u: float) -> Array: return [[b, 1.0]]

static func _col(ph: Dictionary, part: String) -> Callable:
	var pal: Dictionary = ph["pal"]
	var base: Color = pal["base"]; var belly: Color = pal["belly"]; var dark: Color = pal["dark"]; var acc: Color = pal["accent"]
	var seed_: int = ph.get("seed", 1)
	var warty: float = ph["armor"] + ph["toxin"] * 0.5
	return func(p: Vector3, n: Vector3, u: float, v: float) -> Color:
		var c := base
		var soft := 0.5
		var down := clampf(-n.y * 1.3 - 0.1, 0.0, 1.0)
		c = c.lerp(belly, down * 0.9)
		# mottled blotches: two octaves of warped sine noise, soft edges
		var q := sin(p.x * 23.0 + sin(p.z * 17.0) * 1.3 + float(seed_)) * sin(p.z * 19.0 + p.x * 11.0) + 0.5 * sin(p.x * 47.0 + p.y * 31.0)
		var blotch := smoothstep(0.25, 0.7, q) * clampf(1.0 - down * 1.4, 0.0, 1.0)
		c = c.lerp(dark.lerp(acc, 0.25), blotch * (0.45 + 0.4 * ph["pat_i"]))
		if warty > 0.3:
			var wt := sin(p.x * 60.0) * sin(p.z * 60.0 + p.y * 20.0)
			c = c.lerp(c.darkened(0.2), smoothstep(0.6, 0.95, wt) * warty * 0.5)
		match part:
			"leg": c = c.lerp(dark, 0.18); soft = 0.4
			"web": c = base.lerp(acc, 0.3).lightened(0.05); soft = 0.2
			"throat": c = belly.lerp(acc, 0.25); soft = 0.4
			"nose", "mouth": c = Color(0.1, 0.07, 0.07); soft = 0.0
			"lid": c = base.lerp(dark, 0.3); soft = 0.4
		# wet skin: cool specular-like sheen on upward faces
		c = c.lerp(Color(0.85, 0.95, 1.0), clampf(n.y * 1.5 - 0.95, 0.0, 1.0) * 0.18)
		c.a = soft
		return c

static func _interp(stops: Array, t: float) -> float:
	for i in stops.size() - 1:
		if t <= stops[i + 1][0]:
			var k: float = (t - stops[i][0]) / maxf(stops[i + 1][0] - stops[i][0], 1e-5)
			return lerpf(stops[i][1], stops[i + 1][1], smoothstep(0.0, 1.0, k))
	return stops[stops.size() - 1][1]

static func _eye_paint(ph: Dictionary, look: Vector3) -> Callable:
	var iris: Color = Color(0.62, 0.48, 0.2).lerp(ph["pal"]["base"], 0.35)
	return func(p: Vector3, d: Vector3, u: float, v: float) -> Color:
		var f := d.dot(look)
		var c := iris.darkened(0.25)
		if f > 0.3: c = iris
		# horizontal slit pupil
		var up := absf(d.cross(look).y)
		var lat := d - look * f
		if f > 0.72 and absf(lat.y) < 0.09 and absf(lat.z) < 0.4: c = Color(0.02, 0.02, 0.03)
		if d.dot((look + Vector3(0.2, 0.55, 0.0)).normalized()) > 0.96: c = Color(1, 1, 1)
		c.a = 0.0
		return c

static func build(ph: Dictionary) -> Dictionary:
	var L: float = ph["L"]
	var stock: float = clampf((ph["W"] / L - 0.17) / 0.07, 0.0, 1.0)          # 0 = slim frog, 1 = stocky toad
	var W: float = clampf(ph["W"] / L * 1.25 * lerpf(0.9, 1.3, stock), 0.15, 0.36)
	var BH: float = lerpf(0.12, 0.27, stock)                                    # body height
	var LS: float = lerpf(1.4, 0.62, stock) * clampf(ph["limb_len"] / L / 0.3, 0.8, 1.2)   # hind-leg length: long frog, short toad
	var H := 0.12 + BH * 0.45
	var m := Loft.new(); m.skinned = true
	var rest: Array = []; rest.resize(BONES)
	# ---------------------------------------------------------------- body + head as ONE continuous loft (no seam)
	var tp: Array = Loft.curve([Vector3(-0.35, H + 0.0, 0), Vector3(-0.2, H + 0.05, 0), Vector3(0.0, H + 0.1, 0), Vector3(0.2, H + 0.12, 0), Vector3(0.36, H + 0.1, 0), Vector3(0.52, H + 0.05, 0)], 26, true)
	var tr: Array = []; var toff: Array = []
	var stops := [[0.0, 0.0], [0.06, 0.55], [0.22, 1.0], [0.5, 0.86], [0.62, 0.74], [0.8, 0.62], [0.95, 0.3], [1.0, 0.1]]
	for i in tp.size():
		var t := 0.5 - 0.5 * cos(PI * float(i) / (tp.size() - 1))
		var f := _interp(stops, t)
		var hh := lerpf(BH, 0.075, smoothstep(0.55, 0.95, t))              # tall body, flat head
		tr.append(Vector2(maxf(W * f * (1.0 if t < 0.55 else lerpf(1.0, 0.9, (t - 0.55) / 0.45)), 0.004), maxf(hh * f, 0.004)))
		toff.append(-0.02 * f)
	m.add(tp, tr, _col(ph, "body"), 26, [], toff, Vector3.UP, func(u): return [[B_BODY, 1.0 - smoothstep(0.35, 0.55, u)], [B_HEAD, smoothstep(0.35, 0.55, u)]])
	var head_c := Vector3(0.28, H + 0.1, 0)
	# eyes: bulging domes on top-sides with lids
	var er: float = 0.062 + 0.035 * ph["eye_size"]
	for s in [-1, 1]:
		var ec := Vector3(0.3, H + 0.16, s * W * 0.55)
		var look := Vector3(0.25, 0.55, s * 0.8).normalized()
		m.add_sphere(ec - look * er * 0.2, Vector3.ONE * er * 1.2, _col(ph, "lid"), 10, 14, B_HEAD)
		m.add_sphere(ec + look * er * 0.15, Vector3.ONE * er, _eye_paint(ph, look), 14, 18, B_HEAD)
		# tympanum (round ear disc behind the eye)
		m.add_sphere(Vector3(0.18, H + 0.1, s * W * 0.92), Vector3(0.03, 0.04, 0.012), _col(ph, "lid"), 6, 10, B_HEAD)
	# nostrils + wide mouth line
	for s in [-1, 1]:
		m.add_sphere(Vector3(0.47, H + 0.09, s * 0.035), Vector3(0.01, 0.008, 0.01), _col(ph, "nose"), 5, 8, B_HEAD)
		pass   # mouth line removed: floating geometry read as a black bar; the head shading carries the lip line
	# throat sac (pulses when breathing)
	m.add_sphere(Vector3(0.3, H - 0.04, 0), Vector3(0.1, 0.06, 0.12), _col(ph, "throat"), 10, 14, B_THROAT)
	# ---------------------------------------------------------------- hind legs: folded Z, long webbed feet
	var llen := clampf(ph["limb_len"] / L * 1.6, 0.25, 0.5)
	for s in [-1, 1]:
		var base_b: int = B_HL if s < 0 else B_HR
		var hip := Vector3(-0.24, H + 0.06, s * W * 0.62)
		var knee := hip + Vector3(0.24 * LS, -0.06 * LS, s * 0.1 * LS + s * (W * 0.38))
		var ankle := hip + Vector3(0.04 * LS, -(H + 0.0) * 0.8, s * (0.17 * LS + W * 0.38))
		ankle.y = 0.05
		var foot := Vector3(hip.x + 0.32 * LS, 0.012, s * (W + 0.2 * LS))
		rest[base_b] = hip; rest[base_b + 1] = knee; rest[base_b + 2] = ankle
		var lp: Array = Loft.curve([hip + Vector3(0.02, 0.0, -s * 0.05), hip, knee, ankle, foot], 16, true)
		var lrr: Array = []
		for i in lp.size():
			var t := float(i) / (lp.size() - 1)
			var th := 0.07 * (1.0 - 0.72 * smoothstep(0.0, 0.8, t)) + 0.085 * exp(-pow((t - 0.16) / 0.15, 2.0))
			lrr.append(Vector2(maxf(th * (1.0 + 0.5 * smoothstep(0.85, 1.0, t)), 0.004), maxf(th * (1.0 - 0.3 * smoothstep(0.85, 1.0, t)), 0.004)))
		m.add(lp, lrr, _col(ph, "leg"), 14, [], [], Vector3.UP, func(u): return [[B_BODY, 1.0 - smoothstep(0.0, 0.25, u)], [base_b, smoothstep(0.0, 0.25, u) * (1.0 - smoothstep(0.4, 0.55, u))], [base_b + 1, smoothstep(0.4, 0.55, u) * (1.0 - smoothstep(0.75, 0.9, u))], [base_b + 2, smoothstep(0.75, 0.9, u)]])
		# four long toes with webbing between them
		var toe_tips: Array = []
		for ti in 4:
			var ang := (ti - 1.5) * 0.3
			var tip := foot + Vector3(0.2 + 0.03 * (1.0 - absf(ti - 1.5) / 1.5), 0.0, s * 0.0 + (ti - 1.5) * 0.06 * -s * 1.0)
			toe_tips.append(tip)
			m.add([foot, (foot + tip) * 0.5, tip], [Vector2(0.012, 0.009), Vector2(0.01, 0.008), Vector2(0.008, 0.007)], _col(ph, "leg"), 6, [], [], Vector3.UP, _bc(base_b + 2))
		for ti in 3:   # webbing: thin fan between neighbouring toes
			var a1: Vector3 = toe_tips[ti]; var a2: Vector3 = toe_tips[ti + 1]
			var mid := (a1 + a2) * 0.5
			m.add([foot + Vector3(0.02, 0.003, 0), (foot + mid) * 0.5 + Vector3(0, 0.002, 0), mid], [Vector2(0.01, 0.002), Vector2(0.04, 0.002), Vector2(0.04, 0.002)], _col(ph, "web"), 8, [], [], Vector3.UP, _bc(base_b + 2))
	# ---------------------------------------------------------------- forelegs: short, angled in, four fingers
	for s in [-1, 1]:
		var base_f: int = B_FL if s < 0 else B_FR
		var sh := Vector3(0.12, H + 0.0, s * W * 0.7)
		var el := Vector3(0.1, H - 0.1, s * (W + 0.1))
		var wr := Vector3(0.2, 0.04, s * (W + 0.06))
		var fp := Vector3(0.26, 0.012, s * (W + 0.04))
		rest[base_f] = sh; rest[base_f + 1] = el; rest[base_f + 2] = wr
		var fpts: Array = Loft.curve([sh + Vector3(0, 0.03, -s * 0.04), sh, el, wr, fp], 12, true)
		var frr: Array = []
		for i in fpts.size():
			var t := float(i) / (fpts.size() - 1)
			var th := 0.04 * (1.0 - 0.55 * smoothstep(0.0, 0.8, t)) + 0.02 * exp(-pow((t - 0.15) / 0.12, 2.0))
			frr.append(Vector2(maxf(th, 0.004), maxf(th * 0.95, 0.004)))
		m.add(fpts, frr, _col(ph, "leg"), 12, [], [], Vector3.UP, func(u): return [[B_BODY, 1.0 - smoothstep(0.0, 0.25, u)], [base_f, smoothstep(0.0, 0.25, u) * (1.0 - smoothstep(0.4, 0.55, u))], [base_f + 1, smoothstep(0.4, 0.55, u) * (1.0 - smoothstep(0.75, 0.9, u))], [base_f + 2, smoothstep(0.75, 0.9, u)]])
		for ti in 4:
			var tip := fp + Vector3(0.07, 0.0, (ti - 1.5) * 0.028)
			m.add([fp, tip], [Vector2(0.009, 0.007), Vector2(0.007, 0.006)], _col(ph, "leg"), 5, [], [], Vector3.UP, _bc(base_f + 2))
	rest[B_ROOT] = Vector3(0, H, 0); rest[B_BODY] = Vector3(0, H, 0); rest[B_HEAD] = Vector3(0.14, H + 0.06, 0); rest[B_THROAT] = Vector3(0.3, H - 0.04, 0)
	var parent: Array = [-1, 0, 1, 1, 1, 4, 5, 1, 7, 8, 1, 10, 11, 1, 13, 14]
	var names: Array = ["root", "body", "head", "throat", "HL_up", "HL_low", "HL_foot", "HR_up", "HR_low", "HR_foot", "FL_up", "FL_low", "FL_foot", "FR_up", "FR_low", "FR_foot"]
	return {"mesh": m.to_mesh(), "ink": ph["pal"]["ink"], "height": H + 0.3, "errors": m.validate(), "tris": m.idx.size() / 3, "rest": rest, "parent": parent, "names": names, "anim": "frog"}
