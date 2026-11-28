class_name Mollusc3D
extends RefCounted
## Procedural 3D snail: muscular foot with a pedal wave, retractable eyestalks, logarithmic-spiral shell.
## +X forward, feet on Y=0. Skeleton: root, foot0..2 (rear->front chain), head, 2 eyestalks, shell.
const B_ROOT := 0
const B_F1 := 1        # mid foot (hub of the foot chain)
const B_F0 := 2        # rear of foot
const B_F2 := 3        # front of foot
const B_HEAD := 4
const B_STL := 5
const B_STR := 6
const B_SHELL := 7
const BONE_COUNT := 8

static func _col(ph: Dictionary, part: String) -> Callable:
	var pal: Dictionary = ph["pal"]
	var skin: Color = pal["belly"].lerp(pal["base"], 0.35)
	var shell: Color = pal["accent"].lerp(pal["base"], 0.35)
	var dark: Color = pal["dark"]
	return func(p: Vector3, n: Vector3, u: float, v: float) -> Color:
		var c := skin
		var soft := 0.9
		match part:
			"foot":
				c = skin.lerp(skin.darkened(0.15), clampf(n.y * 0.8, 0.0, 1.0))
				c = c.lerp(c.lightened(0.15), smoothstep(0.6, 0.95, absf(sin(p.x * 60.0 + p.z * 25.0))) * 0.25)      # skin tubercles
				if n.y < -0.5: c = skin.lightened(0.15)
			"shell":
				c = shell
				c = c.lerp(dark, smoothstep(0.55, 0.95, sin(u * 60.0)) * (0.2 + 0.5 * ph["pat_i"]) * (1.0 if ph["pat"] != 0 else 0.35))      # growth bands
				c = c.lerp(c.lightened(0.25), clampf(n.y, 0.0, 1.0) * 0.4)
				soft = 0.55
			"stalk": c = skin.lerp(dark, 0.15)
			"eye": c = Color(0.02, 0.02, 0.03); soft = 0.0
		c.a = soft
		return c

static func build(ph: Dictionary) -> Dictionary:
	var L: float = ph["L"]
	var W: float = clampf(ph["W"] / L * 1.5, 0.08, 0.18)           # foot half-width
	var m := Loft.new(); m.skinned = true
	var rest: Array = []; rest.resize(BONE_COUNT)
	var Hf := W * 0.55                                             # foot height
	# foot: long flat ribbon with a slightly raised head end and a tapered tail
	var N := 18
	var fp: Array = []; var fr: Array = []
	for i in N:
		var t := float(i) / (N - 1)                                # 0 = head
		fp.append(Vector3(lerpf(0.5, -0.5, t), Hf * (1.0 + 0.25 * (1.0 - t)), 0))
		var prof := pow(sin(clampf(0.03 + t * 0.94, 0.0, 1.0) * PI), 0.55) * (1.0 - 0.35 * t * t)
		fr.append(Vector2(maxf(W * prof, 0.004), maxf(Hf * (0.55 + 0.35 * (1.0 - t)) * prof, 0.004)))
	m.add(fp, fr, _col(ph, "foot"), 20, [], [], Vector3.UP, func(u): return [[B_F2, 1.0 - smoothstep(0.15, 0.4, u)], [B_F1, smoothstep(0.15, 0.4, u) * (1.0 - smoothstep(0.5, 0.75, u))], [B_F0, smoothstep(0.5, 0.75, u)]])
	# head bump + eyestalks + lip tentacles
	var hc := Vector3(0.44, Hf * 1.5, 0)
	m.add_sphere(hc, Vector3(W * 0.7, W * 0.55, W * 0.7), _col(ph, "foot"), 10, 14, B_HEAD)
	for s in [-1, 1]:
		var base := hc + Vector3(-0.02, W * 0.3, s * W * 0.35)
		var tip := base + Vector3(0.1, W * 1.5, s * W * 0.55)
		var sb: int = B_STL if s < 0 else B_STR
		var cp: Array = Loft.curve([base, base + (tip - base) * 0.5 + Vector3(0.02, 0, 0), tip], 8, true)
		var rad: Array = []
		for i in cp.size():
			rad.append(Vector2(W * 0.09 * (1.0 - 0.25 * float(i) / (cp.size() - 1)), W * 0.09 * (1.0 - 0.25 * float(i) / (cp.size() - 1))))
		m.add(cp, rad, _col(ph, "stalk"), 8, [], [], Vector3.BACK, func(u): return [[B_HEAD, 1.0 - smoothstep(0.0, 0.3, u)], [sb, smoothstep(0.0, 0.3, u)]])
		m.add_sphere(tip, Vector3.ONE * W * 0.16, _col(ph, "eye"), 8, 10, sb)
		rest[sb] = base
	for s in [-1, 1]:         # short lip tentacles
		var b2 := hc + Vector3(W * 0.55, -W * 0.2, s * W * 0.3)
		m.add([b2, b2 + Vector3(0.06, -W * 0.1, s * W * 0.25)], [Vector2(W * 0.07, W * 0.07), Vector2(W * 0.03, W * 0.03)], _col(ph, "stalk"), 6, [], [], Vector3.UP, func(_u): return [[B_HEAD, 1.0]])
	# shell: logarithmic spiral in the x-y plane, tube radius proportional to spiral radius (coiled cone)
	var r0: float = clampf(0.16 + 0.08 * ph["armor"], 0.14, 0.26)
	var cx := -0.1; var cy := Hf * 1.3 + r0 * 1.15
	var k_ := 0.16
	var turns := 2.3
	var sp: Array = []; var sr: Array = []
	var SN := 44
	for i in SN:
		var th := float(i) / (SN - 1) * TAU * turns
		var r := r0 * exp(-k_ * th)
		var ang := -PI * 0.5 - 0.3 - th                           # aperture at the bottom-front, coiling clockwise (side view)
		sp.append(Vector3(cx + cos(ang) * r, cy + sin(ang) * r, 0.01 * th))
		var tr := maxf(r * 0.38, 0.006)
		sr.append(Vector2(tr, tr))
	m.add(sp, sr, _col(ph, "shell"), 18, [], [], Vector3.BACK, func(_u): return [[B_SHELL, 1.0]], true, true)
	rest[B_ROOT] = Vector3(0, Hf, 0); rest[B_F0] = Vector3(-0.4, Hf, 0); rest[B_F1] = Vector3(-0.05, Hf, 0); rest[B_F2] = Vector3(0.3, Hf, 0)
	rest[B_HEAD] = hc; rest[B_SHELL] = Vector3(cx, cy, 0)
	var parent: Array = [-1, 0, 1, 1, 3, 4, 4, 1]
	var names: Array = ["root", "foot1", "foot0", "foot2", "head", "stalkL", "stalkR", "shell"]
	return {"mesh": m.to_mesh(), "ink": ph["pal"]["ink"], "height": cy + r0 * 1.4, "errors": m.validate(), "tris": m.idx.size() / 3, "rest": rest, "parent": parent, "names": names, "anim": "mollusc"}
