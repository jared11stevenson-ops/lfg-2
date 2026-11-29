class_name Bat3D
extends RefCounted
## Procedural 3D bat: furred body, big ears, long leathery wings (arm + hand bones, finger ribs, membrane panels).
## +X forward, +Y up, +Z right. Hovers at Y ~ 0.42. Skeleton: root, body, head, wingL 3 bones, wingR 3 bones.
const B_ROOT := 0
const B_BODY := 1
const B_HEAD := 2
const B_WL := 3      # upper arm, forearm, hand  (3,4,5)
const B_WR := 6      # (6,7,8)
const BONE_COUNT := 9
const H := 0.42

static func _bc(b: int) -> Callable:
	return func(_u: float) -> Array: return [[b, 1.0]]

static func _col(ph: Dictionary, part: String) -> Callable:
	var pal: Dictionary = ph["pal"]
	var base: Color = pal["base"]; var belly: Color = pal["belly"]; var dark: Color = pal["dark"]; var acc: Color = pal["accent"]
	return func(p: Vector3, n: Vector3, u: float, v: float) -> Color:
		var c := base
		var soft := 1.0
		match part:
			"fur":
				c = c.lerp(belly.darkened(0.1), clampf(-n.y, 0.0, 1.0) * 0.6)
				c = c.lerp(c.lightened(0.15), smoothstep(0.55, 0.95, absf(sin(p.x * 90.0 + p.z * 60.0 + p.y * 40.0))) * 0.25)       # fur tufts
				soft = 0.45
			"membrane":
				c = dark.lerp(base, 0.3).lerp(acc, 0.1)
				c = c.lerp(c.darkened(0.2), smoothstep(0.6, 0.95, absf(sin(p.x * 25.0 + p.z * 9.0))) * 0.3)   # vein shadows
				soft = 0.7
			"bone": c = dark.lightened(0.05); soft = 0.6
			"ear": c = base.lerp(acc, 0.25).lerp(dark, 0.15); soft = 0.6
			"nose": c = acc.darkened(0.35); soft = 0.2
			"eye": c = Color(0.02, 0.02, 0.03); soft = 0.0
		c.a = soft
		return c

static func build(ph: Dictionary) -> Dictionary:
	var L: float = ph["L"]
	var span: float = clampf(0.55 + 0.7 * ph["wing"], 0.7, 1.25)        # half-span
	var bw: float = clampf(ph["W"] / L * 1.2, 0.08, 0.14)
	var m := Loft.new(); m.skinned = true
	var rest: Array = []; rest.resize(BONE_COUNT)
	rest[B_ROOT] = Vector3(0, H, 0); rest[B_BODY] = Vector3(0, H, 0); rest[B_HEAD] = Vector3(0.26, H + 0.03, 0)
	# body: compact furry teardrop; head with short muzzle
	var N := 14
	var bp: Array = []; var br: Array = []
	for i in N:
		var t := float(i) / (N - 1)
		bp.append(Vector3(lerpf(-0.26, 0.24, t), H + 0.02 * sin(t * PI), 0))
		var prof := pow(sin(clampf(0.05 + t * 0.9, 0.0, 1.0) * PI), 0.6)
		br.append(Vector2(maxf(bw * prof, 0.004), maxf(bw * 0.85 * prof, 0.004)))
	m.add(bp, br, _col(ph, "fur"), 18, [], [], Vector3.UP, func(u): return [[B_BODY, 1.0 - smoothstep(0.7, 0.95, u)], [B_HEAD, smoothstep(0.7, 0.95, u)]])
	var hc := Vector3(0.3, H + 0.04, 0)
	var hr: float = clampf(ph["head_r"] / L * 1.1, 0.06, 0.1)
	m.add_sphere(hc, Vector3(hr * 1.1, hr, hr), _col(ph, "fur"), 12, 16, B_HEAD)
	m.add_sphere(hc + Vector3(hr * 0.95, -hr * 0.2, 0), Vector3(hr * 0.5, hr * 0.38, hr * 0.5), _col(ph, "fur"), 8, 12, B_HEAD)
	m.add_sphere(hc + Vector3(hr * 1.4, -hr * 0.15, 0), Vector3(hr * 0.16, hr * 0.12, hr * 0.2), _col(ph, "nose"), 6, 8, B_HEAD)
	for s in [-1, 1]:
		m.add_sphere(hc + Vector3(hr * 0.5, hr * 0.25, s * hr * 0.6), Vector3.ONE * hr * 0.16, _col(ph, "eye"), 6, 8, B_HEAD)
		# huge ears: flat tall leaf lofts (echolocation)
		var eh: float = hr * (1.0 + 0.9 * ph["ear"])
		var eb := hc + Vector3(-hr * 0.2, hr * 0.7, s * hr * 0.5)
		var ep: Array = Loft.curve([eb, eb + Vector3(-eh * 0.1, eh * 0.55, s * eh * 0.25), eb + Vector3(-eh * 0.15, eh, s * eh * 0.4)], 8)
		var erd: Array = []
		for i in ep.size():
			var t := float(i) / (ep.size() - 1)
			erd.append(Vector2(maxf(hr * 0.8 * pow(maxf(1.0 - pow(t, 2.2), 0.0), 0.5), 0.004), maxf(hr * 0.06, 0.003)))
		m.add(ep, erd, _col(ph, "ear"), 10, [], [], Vector3(1, 0, 0), _bc(B_HEAD), true, true)
	# wings: bones along +/-Z. arm -> forearm -> hand; membrane panels hang behind the bones; finger ribs fan to the trailing edge
	var parent: Array = [-1, 0, 1]
	var names: Array = ["root", "body", "head"]
	for s in [-1, 1]:
		var wb: int = B_WL if s < 0 else B_WR
		var sh := Vector3(0.06, H + 0.02, s * bw * 0.8)
		var el := sh + Vector3(-0.02, 0.03, s * span * 0.32)
		var wr := el + Vector3(-0.04, 0.0, s * span * 0.32)
		var tip := wr + Vector3(-0.06, -0.02, s * span * 0.36)
		rest[wb] = sh; rest[wb + 1] = el; rest[wb + 2] = wr
		parent.append(B_BODY); parent.append(wb); parent.append(wb + 1)
		names.append("W%d_arm" % s); names.append("W%d_fore" % s); names.append("W%d_hand" % s)
		var wbf := func(u: float) -> Array:
			# long overlapping cross-fades down the wing: neighbouring bones never pull a thin membrane apart
			var w_body := 1.0 - smoothstep(0.0, 0.3, u)
			var w_arm := smoothstep(0.0, 0.3, u) * (1.0 - smoothstep(0.25, 0.6, u))
			var w_fore := smoothstep(0.25, 0.6, u) * (1.0 - smoothstep(0.55, 0.9, u))
			var w_hand := smoothstep(0.55, 0.9, u)
			return [[B_BODY, w_body], [wb, w_arm], [wb + 1, w_fore], [wb + 2, w_hand]]
		# arm bones (thin tube)
		var ap: Array = Loft.curve([sh, el, wr, tip], 14, true)
		var ard: Array = []
		for i in ap.size(): ard.append(Vector2(0.012 * (1.0 - 0.5 * float(i) / (ap.size() - 1)), 0.012 * (1.0 - 0.5 * float(i) / (ap.size() - 1))))
		m.add(ap, ard, _col(ph, "bone"), 6, [], [], Vector3.UP, wbf)
		# membrane: an inner panel (shoulder -> wrist, with camber) plus three hand panels fanning from the wrist to separate finger tips,
		# so the trailing edge is scalloped between fingers instead of one rigid plank
		var mp: Array = []; var mrd: Array = []
		for i in 9:
			var f := float(i) / 8.0
			var base_pt: Vector3 = sh.lerp(wr, f) + Vector3(0, 0.025 * sin(f * PI) - 0.015 * f, 0)
			var chord: float = (0.2 - 0.06 * f) * (0.9 + 0.3 * ph["wing"])
			mp.append(base_pt + Vector3(-chord, 0, 0))
			mrd.append(Vector2(maxf(chord, 0.004), 0.004))
		m.add(mp, mrd, _col(ph, "membrane"), 8, [], [], Vector3.UP, wbf, true, true)
		for k in 3:
			var fa := float(k) / 2.0
			var tipk := wr + Vector3(-0.1 - 0.12 * fa, -0.015 - 0.01 * fa, s * span * (0.34 - 0.2 * fa))
			var pp: Array = []; var prd: Array = []
			for i in 7:
				var f2 := float(i) / 6.0
				var pt := wr.lerp(tipk, f2) + Vector3(0, -0.012 * sin(f2 * PI), 0)
				var ch: float = (0.12 - 0.09 * f2) * (0.9 + 0.3 * ph["wing"])
				pp.append(pt + Vector3(-ch * 0.5, 0, 0))
				prd.append(Vector2(maxf(ch * 0.5, 0.004), 0.004))
			m.add(pp, prd, _col(ph, "membrane"), 6, [], [], Vector3.UP, _bc(wb + 2), true, true)
		# finger ribs fanning back from the wrist
		for k in 3:
			var fa := float(k) / 2.0
			var fp: Array = [wr, wr + Vector3(-0.1 - 0.06 * fa, -0.01, s * span * (0.18 - 0.1 * fa)), wr + Vector3(-0.2 - 0.1 * fa, -0.02, s * span * (0.26 - 0.2 * fa))]
			m.add(Loft.curve(fp, 8, true), [Vector2(0.007, 0.007), Vector2(0.005, 0.005), Vector2(0.003, 0.003), Vector2(0.003, 0.003), Vector2(0.003, 0.003), Vector2(0.003, 0.003), Vector2(0.003, 0.003), Vector2(0.003, 0.003)].slice(0, 8), _col(ph, "bone"), 5, [], [], Vector3.UP, _bc(wb + 2))
	return {"mesh": m.to_mesh(), "ink": ph["pal"]["ink"], "height": H + 0.2, "errors": m.validate(), "tris": m.idx.size() / 3, "rest": rest, "parent": parent, "names": names, "anim": "bat"}
