class_name Fish3D
extends RefCounted
## Procedural 3D fish: laterally-compressed spindle body, fins as thin lofts, lunate tail, gill cover, scales.
## Skeleton: root + 5 spine bones (swim undulation) + 2 pectoral fin bones. Floats at Y ~ 0.3 (water-plane agnostic).
const B_ROOT := 0
const B_S0 := 1   # head (least motion)
const B_S1 := 2
const B_S2 := 3
const B_S3 := 4
const B_S4 := 5   # tail peduncle
const B_PL := 6
const B_PR := 7

static func _chain(u: float) -> Array:
	var f := clampf(u, 0.0, 1.0) * 4.0
	var i := mini(int(f), 3)
	var w := f - i
	return [[B_S0 + i, 1.0 - w], [B_S0 + i + 1, w]]

static func _bone_for(u: float) -> Callable:
	return func(_u: float) -> Array: return _chain(u)

static func _col(ph: Dictionary, part: String) -> Callable:
	var pal: Dictionary = ph["pal"]
	var base: Color = pal["base"]; var belly: Color = pal["belly"]; var dark: Color = pal["dark"]; var acc: Color = pal["accent"]
	return func(p: Vector3, n: Vector3, u: float, v: float) -> Color:
		var c := base
		var soft := 1.0
		match part:
			"body":
				var down := clampf(-n.y * 1.5 - 0.1, 0.0, 1.0)
				c = c.lerp(belly, down)                                         # counter-shaded silver belly
				c = c.lerp(dark, clampf(n.y * 1.4 - 0.2, 0.0, 1.0) * 0.5)        # darker back
				# diamond scale mesh
				var sc := absf(sin(p.x * 55.0 + p.y * 40.0)) * absf(sin(p.x * 55.0 - p.y * 40.0 + p.z * 10.0))
				c = c.lerp(c.lightened(0.18), smoothstep(0.5, 0.95, sc) * 0.35)
				# lateral line
				if absf(p.y - 0.3) < 0.012 and absf(n.z) > 0.6: c = c.lerp(acc, 0.55)
				# pattern from genes
				if ph["pat"] == 1 and sin(p.x * 40.0) > 0.4 and n.y > -0.2: c = c.lerp(dark, 0.45)
				soft = 0.6
			"fin":
				c = acc.lerp(base, 0.55).lerp(dark, 0.15); soft = 0.35
				var ray := smoothstep(0.55, 0.9, absf(sin(p.z * 160.0 + p.y * 160.0 + p.x * 40.0)))      # fin rays
				c = c.lerp(dark, ray * 0.3).lerp(base, smoothstep(0.0, 0.3, 0.3 - v * 0.0) * 0.0)
				c = c.lerp(dark, clampf(v, 0.0, 1.0) * 0.25)
			"gill":
				c = belly.lerp(base, 0.35).lightened(0.05); soft = 0.5
		c.a = soft
		return c

static func _eye_paint(ph: Dictionary, look: Vector3) -> Callable:
	var iris: Color = ph["pal"]["dark"].lerp(Color(0.75, 0.6, 0.3), 0.45)
	return func(p: Vector3, d: Vector3, u: float, v: float) -> Color:
		var f := d.dot(look)
		var c := Color(0.1, 0.09, 0.1)
		if f > 0.3: c = iris
		if f > 0.72: c = Color(0.02, 0.02, 0.03)
		if d.dot((look + Vector3(0.3, 0.5, 0.0)).normalized()) > 0.95: c = Color(1, 1, 1)
		c.a = 0.0
		return c

static func _fin(m: Loft, root: Vector3, dir: Vector3, up: Vector3, len: float, wid: float, ph: Dictionary, bone: int, rays: bool = true) -> void:
	var pts: Array = []; var rad: Array = []
	var d := dir.normalized()
	for i in 7:
		var t := float(i) / 6.0
		pts.append(root + d * len * t + up * (0.012 * sin(t * PI)))
		var w := wid * pow(sin(clampf(t * 0.9 + 0.08, 0.0, 1.0) * PI), 0.6) * (1.0 - 0.3 * t)
		rad.append(Vector2(maxf(w, 0.004), 0.003))
	m.add(pts, rad, _col(ph, "fin"), 6, [], [], up, func(_u): return [[bone, 1.0]], true, true)

static func build(ph: Dictionary) -> Dictionary:
	var L: float = ph["L"]
	var el: float = clampf(ph.get("stretch", 1.0), 0.85, 3.3)
	var W: float = clampf(ph["W"] / L * 0.9 / pow(el, 1.6), 0.03 if el > 1.8 else 0.06, 0.22)        # elongated fish (pike) are slimmer, not just longer
	var H := 0.32                                    # swim height
	var m := Loft.new(); m.skinned = true
	# body: x from nose (+0.5) to tail peduncle (-0.34)
	var ribbon: bool = el > 1.8                                           # oarfish: a long silver ribbon with a crimson crest
	var nose_x := 0.5 + 0.06 * (el - 1.0) * 3.0
	var N := 24 if not ribbon else 40
	var pts: Array = []; var rad: Array = []
	var st: float = clampf(ph.get("stretch", 1.0), 0.85, 3.3)
	for i in N:
		var t := 0.5 - 0.5 * cos(PI * float(i) / (N - 1))       # 0 = nose
		pts.append(Vector3(lerpf(nose_x, -0.34 * st, t), H + 0.012 * sin(t * PI), 0))
		var prof := pow(sin(clampf(0.03 + t * 0.94, 0.0, 1.0) * PI), 0.7) if t < 0.62 else lerpf(pow(sin(clampf(0.03 + 0.62 * 0.94, 0, 1) * PI), 0.7), 0.1, smoothstep(0.62, 1.0, t))
		prof = maxf(prof, 0.04)
		rad.append(Vector2(W * 0.5 * prof, W * 1.15 * prof))     # compressed laterally, deep vertically
	m.add(pts, rad, _col(ph, "body"), 22, [], [], Vector3.UP, func(u): return _chain(u))
	# gill cover: shallow shell behind the eye
	var gc: Array = Loft.curve([Vector3(nose_x - 0.2, H + W * 0.5, W * 0.38), Vector3(nose_x - 0.24, H, W * 0.42), Vector3(nose_x - 0.2, H - W * 0.55, W * 0.34)], 6)
	for s in [-1, 1]:
		var gp: Array = []
		for q in gc: gp.append(Vector3(q.x, q.y, q.z * s))
		m.add(gp, [Vector2(0.01, 0.014), Vector2(0.014, 0.02), Vector2(0.008, 0.01), Vector2(0.006, 0.008), Vector2(0.004, 0.005), Vector2(0.003, 0.003)], _col(ph, "gill"), 8, [], [], Vector3.UP, func(_u): return [[B_S0, 1.0]], true, true)
	# eyes (big, lateral)
	for s in [-1, 1]:
		var look := Vector3(0.3, 0.1, s * 0.95).normalized()
		var ec := Vector3(nose_x - 0.1, H + W * 0.22, s * W * 0.46)
		m.add_sphere(ec, Vector3.ONE * minf(W * (0.14 + 0.08 * ph["eye_size"]), 0.05), _eye_paint(ph, look), 12, 16, B_S0)
	# mouth line
	m.add([Vector3(nose_x - 0.015, H - W * 0.1, 0.0), Vector3(nose_x - 0.08, H - W * 0.16, W * 0.3)], [Vector2(0.004, 0.004), Vector2(0.004, 0.004)], func(p, n, u, v): return Color(0.1, 0.06, 0.07, 0.0), 5, [], [], Vector3.UP, func(_u): return [[B_S0, 1.0]])
	# dorsal fin (vertical sail), anal fin, pelvic pair, pectoral pair (own bones), lunate tail
	var fin_len := 0.3
	if ribbon:
		var dp: Array = []; var drd: Array = []
		for i in 24:
			var f := float(i) / 23.0
			var x := lerpf(nose_x - 0.08, -0.34 * st + 0.05, f)
			var h: float = (0.03 * (1.0 + 1.4 * exp(-pow(f / 0.08, 2.0)))) * (1.0 - 0.4 * f)         # taller crest over the head
			dp.append(Vector3(x, H + W * 0.9 + h, 0)); drd.append(Vector2(maxf(h, 0.01), 0.004))
		m.add(dp, drd, _col(ph, "fin"), 6, [], [], Vector3.BACK, func(u): return _chain(u), true, true)
	else:
		_fin(m, Vector3(0.1, H + W * 1.1, 0), Vector3(-1, 0.25, 0), Vector3.BACK, fin_len, W * 0.7, ph, B_S1)
	_fin(m, Vector3(-0.12, H - W * 1.0, 0), Vector3(-1, -0.3, 0), Vector3.BACK, 0.16, W * 0.5, ph, B_S2)
	for s in [-1, 1]:
		_fin(m, Vector3(nose_x - 0.32, H - W * 0.4, s * W * 0.4), Vector3(-0.8, -0.35, s * 0.5), Vector3.UP, 0.16, W * 0.55, ph, B_PL if s > 0 else B_PR)
		_fin(m, Vector3(0.02, H - W * 0.95, s * W * 0.2), Vector3(-0.7, -0.5, s * 0.35), Vector3.UP, 0.1, W * 0.25, ph, B_S1)
	var tail_root := Vector3(-0.34 * st, H, 0)
	var tl: float = 0.2 + 0.25 * ph["tail_len"] / L
	for lobe in [-1, 1]:
		_fin(m, tail_root, Vector3(-0.55, lobe * 0.85, 0), Vector3.BACK, tl, W * 0.55, ph, B_S4)
	var blen := nose_x + 0.34 * st
	var rest: Array = [Vector3(0, H, 0), Vector3(nose_x - 0.14 * blen, H, 0), Vector3(nose_x - 0.45 * blen, H, 0), Vector3(nose_x - 0.71 * blen, H, 0), Vector3(nose_x - 0.9 * blen, H, 0), Vector3(-0.34 * st, H, 0), Vector3(nose_x - 0.32, H - W * 0.4, W * 0.4), Vector3(nose_x - 0.32, H - W * 0.4, -W * 0.4)]
	var parent: Array = [-1, 0, 1, 2, 3, 4, 2, 2]
	var names: Array = ["root", "s0", "s1", "s2", "s3", "s4", "pect_L", "pect_R"]
	return {"mesh": m.to_mesh(), "ink": ph["pal"]["ink"], "height": H + W * 1.3, "errors": m.validate(), "tris": m.idx.size() / 3, "rest": rest, "parent": parent, "names": names, "anim": "fish"}
