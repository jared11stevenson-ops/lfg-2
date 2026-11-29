class_name Turtle3D
extends RefCounted
## Procedural 3D alligator snapping turtle: three-keeled spiked carapace, massive head with a hooked beak and a pink worm-like
## tongue lure, thick paddle legs, long ridged tail. +X forward, feet on Y=0. Skeleton: root, body, head, jaw, tongue, 4 legs x2, tail x2.
const B_ROOT := 0
const B_BODY := 1
const B_HEAD := 2
const B_JAW := 3
const B_TONGUE := 4
const B_LEG0 := 5          # leg k: 5+2k (upper), 6+2k (paddle); k: FR, FL, HR, HL
const B_TAIL0 := 13
const B_TAIL1 := 14
const BONE_COUNT := 15

static func _bc(b: int) -> Callable:
	return func(_u: float) -> Array: return [[b, 1.0]]

static func _col(ph: Dictionary, part: String) -> Callable:
	var pal: Dictionary = ph["pal"]
	var base: Color = pal["base"]; var dark: Color = pal["dark"]; var acc: Color = pal["accent"]; var belly: Color = pal["belly"]
	return func(p: Vector3, n: Vector3, u: float, v: float) -> Color:
		var c := base
		var soft := 0.7
		match part:
			"shell":
				var scute := smoothstep(0.5, 0.95, absf(sin(p.x * 24.0)) * absf(sin(p.z * 22.0 + 0.5)))
				c = base.lerp(dark, 0.35).lerp(c.lightened(0.1), scute * 0.4)                         # mossy, ridged scutes
				c = c.lerp(acc.darkened(0.2), smoothstep(0.8, 1.0, sin(p.x * 9.0 + p.z * 7.0)) * 0.25 * ph["pat_i"])
			"keel": c = dark.darkened(0.15); soft = 0.4
			"skin": c = base.lerp(dark, 0.5).lerp(belly, clampf(-n.y, 0.0, 1.0) * 0.3)
			"plastron": c = belly.lerp(base, 0.4); soft = 0.8
			"beak": c = dark.darkened(0.25); soft = 0.3
			"tongue": c = Color(1.0, 0.55, 0.62); soft = 0.25
			"claw": c = Color(0.18, 0.15, 0.12); soft = 0.2
			"eye": c = Color(0.9, 0.78, 0.35) if (n.x > 0.2) else Color(0.03, 0.03, 0.03); soft = 0.0
		c.a = soft
		return c

static func build(ph: Dictionary) -> Dictionary:
	var m := Loft.new(); m.skinned = true
	var rest: Array = []; rest.resize(BONE_COUNT)
	var Wd: float = clampf(ph["W"] / ph["L"] * 1.6, 0.26, 0.4)           # shell half-width
	var SH := 0.2                                                          # shell height
	var gy := 0.11                                                         # clearance under the shell
	# carapace dome + plastron
	m.add_sphere(Vector3(-0.02, gy + SH * 0.5, 0), Vector3(0.42, SH, Wd), _col(ph, "shell"), 14, 22, B_BODY)
	m.add_sphere(Vector3(-0.02, gy + 0.02, 0), Vector3(0.36, 0.07, Wd * 0.85), _col(ph, "plastron"), 8, 14, B_BODY)
	# three keels of spiked scutes
	for r in [-1, 0, 1]:
		for k in 7:
			var x: float = 0.3 - k * 0.1 - absf(r) * 0.03
			var z: float = r * Wd * 0.42
			var top: float = gy + SH * (1.0 - pow(absf(z) / Wd, 2.0) * 0.7) * (1.0 - pow(absf(x + 0.02) / 0.42, 2.0) * 0.55) + (0.0 if r != 0 else 0.015)
			var base := Vector3(x, top - 0.015, z)
			m.add([base, base + Vector3(-0.012, 0.035 + 0.012 * (1 if r == 0 else 0), 0)], [Vector2(0.018, 0.016), Vector2(0.002, 0.002)], _col(ph, "keel"), 6, [], [], Vector3.UP, _bc(B_BODY))
	# neck + head: broad, triangular, with a heavy hooked beak
	var hc := Vector3(0.52, gy + 0.08, 0)
	var neck: Array = Loft.curve([Vector3(0.3, gy + 0.08, 0), Vector3(0.42, gy + 0.08, 0), hc], 8, true)
	m.add(neck, [Vector2(0.075, 0.07), Vector2(0.08, 0.075), Vector2(0.09, 0.08), Vector2(0.09, 0.08), Vector2(0.09, 0.08), Vector2(0.09, 0.08), Vector2(0.09, 0.08), Vector2(0.09, 0.08)], _col(ph, "skin"), 12, [], [], Vector3.UP, func(u): return [[B_BODY, 1.0 - smoothstep(0.2, 0.7, u)], [B_HEAD, smoothstep(0.2, 0.7, u)]])
	m.add_sphere(hc + Vector3(0.05, 0.0, 0.0), Vector3(0.12, 0.085, 0.1), _col(ph, "skin"), 10, 14, B_HEAD)
	m.add_sphere(hc + Vector3(0.14, 0.01, 0.0), Vector3(0.07, 0.05, 0.065), _col(ph, "beak"), 8, 12, B_HEAD)                       # upper beak
	m.add([hc + Vector3(0.18, 0.0, 0.0), hc + Vector3(0.215, -0.03, 0.0)], [Vector2(0.018, 0.018), Vector2(0.004, 0.004)], _col(ph, "beak"), 5, [], [], Vector3.UP, _bc(B_HEAD))   # the hook
	m.add_sphere(hc + Vector3(0.12, -0.035, 0.0), Vector3(0.085, 0.032, 0.07), _col(ph, "beak"), 8, 12, B_JAW)                     # lower jaw
	for s in [-1, 1]:
		m.add_sphere(hc + Vector3(0.07, 0.05, s * 0.075), Vector3.ONE * 0.022, _col(ph, "eye"), 6, 8, B_HEAD)
		for k in 2: m.add_sphere(hc + Vector3(-0.02 + k * 0.05, 0.075, s * (0.06 + 0.012 * k)), Vector3(0.012, 0.02, 0.012), _col(ph, "keel"), 4, 6, B_HEAD)   # head spikes
	# worm-like tongue lure on the jaw
	var tl: Array = Loft.curve([hc + Vector3(0.06, -0.02, 0), hc + Vector3(0.1, -0.025, 0.01), hc + Vector3(0.14, -0.02, -0.01), hc + Vector3(0.16, -0.03, 0)], 8, true)
	var tlr: Array = []
	for i in tl.size(): tlr.append(Vector2(0.011 * (1.0 - 0.4 * float(i) / (tl.size() - 1)), 0.011))
	m.add(tl, tlr, _col(ph, "tongue"), 6, [], [], Vector3.UP, _bc(B_TONGUE))
	# four thick legs (upper + paddle foot with claws)
	var legs := [[0.22, 1], [0.22, -1], [-0.24, 1], [-0.24, -1]]
	for k in 4:
		var hx: float = legs[k][0]; var s: int = legs[k][1]
		var hip := Vector3(hx, gy + 0.07, s * Wd * 0.75)
		var foot := Vector3(hx + 0.03, 0.02, s * (Wd * 0.95))
		var lb := B_LEG0 + 2 * k
		rest[lb] = hip; rest[lb + 1] = hip.lerp(foot, 0.6)
		var lp: Array = [hip, hip.lerp(foot, 0.55) + Vector3(0, 0.02, s * 0.02), foot]
		m.add(lp, [Vector2(0.07, 0.065), Vector2(0.06, 0.055), Vector2(0.065, 0.03)], _col(ph, "skin"), 10, [], [], Vector3.UP, func(u): return [[lb, 1.0 - smoothstep(0.35, 0.75, u)], [lb + 1, smoothstep(0.35, 0.75, u)]])
		for c in 3: m.add([foot + Vector3(0.03, 0.0, (c - 1) * 0.025), foot + Vector3(0.065, -0.005, (c - 1) * 0.035)], [Vector2(0.009, 0.009), Vector2(0.002, 0.002)], _col(ph, "claw"), 5, [], [], Vector3.UP, _bc(lb + 1))
	# long ridged tail
	var tail: Array = Loft.curve([Vector3(-0.35, gy + 0.1, 0), Vector3(-0.5, gy + 0.07, 0), Vector3(-0.65, gy + 0.03, 0), Vector3(-0.78, gy + 0.01, 0)], 12, true)
	var trad: Array = []
	for i in tail.size(): trad.append(Vector2(maxf(0.055 * (1.0 - 0.75 * float(i) / (tail.size() - 1)), 0.008), maxf(0.05 * (1.0 - 0.7 * float(i) / (tail.size() - 1)), 0.008)))
	m.add(tail, trad, _col(ph, "skin"), 10, [], [], Vector3.UP, Quad3D._bf_chain([[0.0, B_BODY], [0.25, B_TAIL0], [0.6, B_TAIL1]], 0.15))
	for k in 5:
		var tb: Vector3 = tail[1 + k * 2]
		m.add([tb + Vector3(0, 0.03, 0), tb + Vector3(-0.01, 0.07, 0)], [Vector2(0.014, 0.014), Vector2(0.002, 0.002)], _col(ph, "keel"), 5, [], [], Vector3.UP, Quad3D._bf_chain([[0.0, B_BODY], [0.25, B_TAIL0], [0.6, B_TAIL1]], 0.15) if false else _bc(B_TAIL0))
	rest[B_ROOT] = Vector3(0, gy + 0.1, 0); rest[B_BODY] = Vector3(0, gy + 0.1, 0)
	rest[B_HEAD] = Vector3(0.4, gy + 0.08, 0); rest[B_JAW] = hc + Vector3(0.02, -0.03, 0); rest[B_TONGUE] = hc + Vector3(0.06, -0.02, 0)
	rest[B_TAIL0] = tail[tail.size() / 4]; rest[B_TAIL1] = tail[tail.size() * 3 / 5]
	var parent: Array = [-1, 0, 1, 2, 3]
	var names: Array = ["root", "body", "head", "jaw", "tongue"]
	for k in 4:
		parent.append(B_BODY); parent.append(B_LEG0 + 2 * k)
		names.append("L%d_up" % k); names.append("L%d_pad" % k)
	parent.append(B_BODY); parent.append(B_TAIL0)
	names.append("tail0"); names.append("tail1")
	return {"mesh": m.to_mesh(), "ink": ph["pal"]["ink"], "height": gy + SH + 0.05, "errors": m.validate(), "tris": m.idx.size() / 3, "rest": rest, "parent": parent, "names": names, "anim": "turtle"}
