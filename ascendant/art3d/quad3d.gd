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
					c = c.lerp(acc, m1 * (0.3 + 0.35 * inten))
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

static func _eye_paint(ph: Dictionary, look: Vector3) -> Callable:
	var iris: Color = ph["pal"]["eye"].lerp(ph["pal"]["base"].lightened(0.25), 0.4)
	return func(p: Vector3, d: Vector3, u: float, v: float) -> Color:
		var f := d.dot(look)           # 1 = looking straight out of the eye
		var c := Color(0.93, 0.9, 0.82)
		if f > 0.55: c = iris.darkened(0.12 * (1.0 - f))
		if f > 0.82: c = Color(0.04, 0.03, 0.06)
		if d.dot((look + Vector3(0.25, 0.4, 0.0)).normalized()) > 0.965: c = Color(1, 1, 1)   # catchlight
		c.a = 0.0
		return c

## Returns {mesh: ArrayMesh, ink: Color, height: float, errors: Array}
static func build(ph: Dictionary) -> Dictionary:
	var L: float = ph["L"]
	var W: float = ph["W"] / L                      # half-width (relative to body length 1.0)
	var reptile: bool = ph["bp"] == Genome.BP.REPTILE
	var leg: float = clampf(ph["limb_len"] / L * 0.8, 0.09, 0.3)
	if reptile: leg *= 0.5
	var bh: float = W * (1.0 if not reptile else 0.7)   # half height of torso
	var clear: float = leg * 0.55                        # belly clearance
	var H: float = clear + bh                            # torso centre height
	var hr: float = maxf(clampf(ph["head_r"] / L, 0.08, 0.2), W * 0.78)
	var fur: float = ph["fur"]
	var m := Loft.new()
	# ---------------------------------------------------------------- torso: egg-shaped, arched back
	var st: float = clampf(ph.get("stretch", 1.0), 0.85, 1.35)
	var TX0 := -0.3 * st; var TX1 := 0.16
	var tp: Array = []
	var N := 20
	for i in N:
		var t := 0.5 - 0.5 * cos(PI * float(i) / (N - 1))
		tp.append(Vector3(lerpf(TX0, TX1, t), H + bh * 0.16 * sin(t * PI) + (bh * 0.1 * t), 0))
	var tr: Array = []; var tsq: Array = []; var toff: Array = []
	for i in N:
		var t := 0.5 - 0.5 * cos(PI * float(i) / (N - 1))
		var prof: float
		if t < 0.5: prof = pow(sin(t * PI), 0.62)
		else: prof = 1.0 - 0.15 * (t - 0.5) * 2.0       # no front taper: the torso end is buried inside the head
		var a := W * prof * (1.0 + 0.1 * (1.0 - t))
		var b := bh * prof * (1.0 + 0.06 * (1.0 - t))
		if i == 0: a = maxf(a, 0.003); b = maxf(b, 0.003)
		tr.append(Vector2(maxf(a, 0.003), maxf(b, 0.003))); tsq.append(2.0); toff.append(-bh * 0.1 * prof)
	m.add(tp, tr, _paint(ph, "torso"), 24, tsq, toff)
	# ---------------------------------------------------------------- head, blended into the shoulders
	var snout_len: float = hr * (0.45 + 0.95 * ph["snout"])
	var hx0 := 0.04                                  # starts well inside the chest
	var skull_x := 0.22 + hr * 0.5
	var hy: float = H + bh * 0.3
	var hp: Array = Loft.curve([Vector3(hx0, H + bh * 0.08, 0), Vector3(0.14, H + bh * 0.12, 0), Vector3(skull_x - hr * 0.5, hy, 0), Vector3(skull_x + hr * 0.3, hy - hr * 0.05, 0), Vector3(skull_x + hr * 0.9 + snout_len * 0.4, hy - hr * 0.28, 0), Vector3(skull_x + hr * 0.95 + snout_len, hy - hr * 0.42, 0)], 20, true)
	var hrad: Array = []; var hsq: Array = []
	for i in hp.size():
		var t := float(i) / (hp.size() - 1)
		var a: float; var b: float
		var chest_a := W * 0.84; var chest_b := bh * 0.86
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
	m.add(hp, hrad, _paint(ph, "head"), 22, hsq, [], Vector3.UP, Callable(), false, true)
	var head_c: Vector3 = hp[int((hp.size() - 1) * 0.5)]
	var nose_p: Vector3 = hp[hp.size() - 1]
	m.add_sphere(nose_p + Vector3(hr * 0.04, hr * 0.02, 0), Vector3(hr * 0.18, hr * 0.15, hr * 0.2), _paint(ph, "nose"), 8, 10)
	for s in [-1, 1]:
		var ec: Vector3 = head_c + Vector3(hr * 0.38, hr * 0.26, s * hr * 0.82)
		var look := Vector3(0.45, 0.15, s * 0.88).normalized()
		m.add_sphere(ec, Vector3.ONE * hr * (0.15 + 0.1 * ph["eye_size"]), _eye_paint(ph, look), 10, 14)
	# ears: rounded cups (vole/mole) to tall blades (hare) - size and roundness from the ear gene
	var er: float = ph["ear"]
	for s in [-1, 1]:
		var eb := head_c + Vector3(-hr * 0.42, hr * 0.7, s * hr * 0.52)
		var eh: float = hr * (0.38 + 1.9 * er)
		var ew: float = hr * (0.34 + 0.34 * er)
		var ep: Array = Loft.curve([eb, eb + Vector3(-eh * 0.1, eh * 0.5, s * eh * 0.22), eb + Vector3(-eh * 0.2, eh * 1.0, s * eh * 0.42)], 8)
		var erad: Array = []
		for i in ep.size():
			var t := float(i) / (ep.size() - 1)
			var rr := ew * pow(maxf(1.0 - pow(t, 2.6), 0.0), 0.55)
			erad.append(Vector2(maxf(rr, 0.004), maxf(rr * (0.22 if er > 0.5 else 0.3) , 0.003)))
		m.add(ep, erad, _paint(ph, "ear"), 14, [], [], Vector3(1, 0, 0), Callable(), false, true)
		# inner ear: slightly smaller loft nudged forward so the pink face shows
		var ep2: Array = []
		for q in ep: ep2.append(q + Vector3(hr * 0.045, 0.0, 0.0))
		var erad2: Array = []
		for r_ in erad: erad2.append(Vector2(r_.x * 0.66, r_.y * 0.6))
		m.add(ep2, erad2, _paint(ph, "ear_in"), 12, [], [], Vector3(1, 0, 0), Callable(), false, true)
	# ---------------------------------------------------------------- legs: haunch/shoulder mass + tapered limb
	var lr: float = clampf(ph["limb_w"] / L * 1.15, 0.02, 0.05) * (1.0 + 0.35 * ph["armor"])
	var legs := [[0.1, 1], [0.1, -1], [-0.18 * st, 1], [-0.18 * st, -1]]
	for k in 4:
		var hx: float = legs[k][0]; var s: int = legs[k][1]
		var front := hx > 0.0
		var zz := s * W * (0.6 if not reptile else 1.05)
		var hip := Vector3(hx, clear + bh * 0.95, zz)
		var pts: Array
		if reptile:
			pts = [hip, hip + Vector3(0, -leg * 0.1, s * leg * 0.9), hip + Vector3(0.02, -leg * 0.7, s * leg * 1.15), Vector3(hx + 0.07, 0.012, zz + s * leg * 1.2)]
		elif front:
			pts = [hip + Vector3(0, -bh * 0.15, 0), hip + Vector3(-0.012, -bh * 0.55, 0), Vector3(hx - 0.035, clear + leg * 0.3, zz + s * 0.006), Vector3(hx + 0.0, clear * 0.5 + leg * 0.08, zz + s * 0.006), Vector3(hx + 0.035, 0.014, zz + s * 0.006), Vector3(hx + 0.085, 0.01, zz + s * 0.006)]
		else:
			pts = [hip + Vector3(0.0, -bh * 0.15, 0), hip + Vector3(0.02, -bh * 0.6, 0), Vector3(hx + 0.045, clear + leg * 0.28, zz + s * 0.006), Vector3(hx - 0.05, clear * 0.5 + leg * 0.1, zz + s * 0.006), Vector3(hx - 0.02, 0.014, zz + s * 0.006), Vector3(hx + 0.065, 0.01, zz + s * 0.006)]
		var lp: Array = Loft.curve(pts, 14, true)
		var lrad: Array = []; var lsq: Array = []
		for i in lp.size():
			var t := float(i) / (lp.size() - 1)
			var drum := (1.0 - smoothstep(0.0, 0.55, t))
			var thick: float = lr * (1.0 + (0.55 * ph["burrow"] if front else 0.0)) * lerpf(1.5, 0.62, smoothstep(0.0, 0.8, t)) + (W * (0.34 if not front else 0.26) * drum * drum if not reptile else 0.0)
			var paw := smoothstep(0.74, 0.92, t)
			var domed := pow(clampf(t / 0.2, 0.02, 1.0), 0.55)      # rounded top: the limb starts as a dome buried in the body
			lrad.append(Vector2(thick * (1.0 + 0.55 * paw) * domed, thick * (1.0 - 0.5 * paw) * domed))
			lsq.append(2.0)
		lrad[lrad.size() - 1] = lrad[lrad.size() - 1] * 0.3
		m.add(lp, lrad, _paint(ph, "leg"), 14, lsq)
		var toe: Vector3 = lp[lp.size() - 1]
		var cl: float = 0.01 + (0.07 if front else 0.03) * ph["burrow"]
		for c in 3:
			var off := (c - 1) * lr * 0.62
			m.add([toe + Vector3(-0.004, 0.003, off), toe + Vector3(cl * 0.9, 0.0, off * 1.2)], [Vector2(lr * 0.2, lr * 0.16), Vector2(lr * 0.02, lr * 0.02)], _paint(ph, "claw"), 6)
	# ---------------------------------------------------------------- tail
	var tl: float = clampf(ph["tail_len"] / L, 0.08, 0.9)
	var rump := Vector3(TX0 + 0.03, H + bh * 0.02, 0)
	var tail_pts: Array = Loft.curve([rump, rump + Vector3(-tl * 0.3, bh * 0.1, 0), rump + Vector3(-tl * 0.65, bh * 0.05 + tl * 0.12, 0), rump + Vector3(-tl, tl * 0.1, 0)], 12, true)
	var trad: Array = []
	var paddle: bool = ph["aqua"] > 0.72
	for i in tail_pts.size():
		var t := float(i) / (tail_pts.size() - 1)
		var base_r := W * 0.3 * (1.0 - 0.72 * t)
		if fur > 0.6: base_r = W * 0.42 * (0.8 + 0.45 * sin(t * PI)) * (1.0 - 0.5 * t * t)
		var a := base_r; var b := base_r
		if paddle: a = W * (0.2 + 0.55 * sin(clampf(t * 0.9 + 0.1, 0, 1) * PI)); b = W * 0.1 * (1.0 - 0.4 * t)
		trad.append(Vector2(maxf(a, 0.004), maxf(b, 0.004)))
	trad[trad.size() - 1] = trad[trad.size() - 1] * 0.3
	m.add(tail_pts, trad, _paint(ph, "tail"), 14)
	# ---------------------------------------------------------------- whiskers (fine, short, curved)
	if ph["snout"] > 0.2 and not reptile:
		for s in [-1, 1]:
			for w in 3:
				var o := nose_p + Vector3(-hr * 0.5, hr * (0.08 - 0.09 * w), s * hr * 0.4)
				var tip := o + Vector3(hr * 0.25, hr * (0.03 - 0.16 * w), s * hr * (0.95 + 0.15 * w))
				m.add([o, (o + tip) * 0.5 + Vector3(0, hr * 0.1, 0), tip], [Vector2(hr * 0.012, hr * 0.012), Vector2(hr * 0.008, hr * 0.008), Vector2(hr * 0.003, hr * 0.003)], _paint(ph, "whisker"), 5)
	return {"mesh": m.to_mesh(), "ink": ph["pal"]["ink"], "height": H + bh, "errors": m.validate(), "tris": m.idx.size() / 3}
