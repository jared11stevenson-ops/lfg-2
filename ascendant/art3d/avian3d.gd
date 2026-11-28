class_name Avian3D
extends RefCounted
## Procedural 3D bird (perched pose). Same conventions as Quad3D: +X forward, +Y up, +Z right, feet at Y=0, body ~1.0.
## Feathers are individual leaf-shaped lofts layered in rows (coverts, secondaries, primaries, tail fan).

const B_ROOT := 0
const B_BODY := 1
const B_NECK := 2
const B_HEAD := 3
const B_TAIL := 4
const B_WL_UP := 5
const B_WL_HAND := 6
const B_WR_UP := 7
const B_WR_HAND := 8

static func _bc(b: int) -> Callable:
	return func(_u: float) -> Array: return [[b, 1.0]]

static func _col(ph: Dictionary, part: String, tip: float = 0.0) -> Callable:
	var pal: Dictionary = ph["pal"]
	var base: Color = pal["base"]; var belly: Color = pal["belly"]; var dark: Color = pal["dark"]; var acc: Color = pal["accent"]
	var seed_: int = ph.get("seed", 1)
	return func(p: Vector3, n: Vector3, u: float, v: float) -> Color:
		var c := base
		var down := clampf(-n.y * 1.3 - 0.05, 0.0, 1.0)
		c = c.lerp(belly, down * 0.7)
		var soft := 1.0
		# scalloped feather edges: cheap fish-scale pattern in object space
		var sc := absf(sin(p.x * 70.0 + sin(p.y * 40.0) * 1.4)) * absf(sin(p.y * 60.0 + p.z * 25.0))
		c = c.lerp(c.darkened(0.25), smoothstep(0.55, 0.9, sc) * 0.5)
		match part:
			"head":
				c = c.lerp(dark, 0.12)
			"wing":
				c = base.lerp(dark, 0.3 + 0.5 * tip)
				c = c.lerp(acc, 0.35 * tip * tip)
			"tail":
				c = base.lerp(dark, 0.45).lerp(acc, 0.25 * tip)
			"beak":
				c = pal["accent"].lerp(Color(0.12, 0.1, 0.1), 0.65 - 0.3 * u).lightened(0.08 * clampf(n.y, 0.0, 1.0)); soft = 0.0
			"leg":
				c = Color(0.16, 0.13, 0.14).lerp(pal["accent"], 0.18); soft = 0.35
			"claw":
				c = Color(0.82, 0.78, 0.7); soft = 0.0
			"lid":
				c = Color(0.26, 0.23, 0.25).lerp(pal["dark"], 0.4); soft = 0.2
		# glossy sheen on dark plumage: cool highlight on upward faces
		if part in ["wing", "tail", "torso", "head"]:
			c = c.lerp(Color(0.55, 0.7, 1.0), clampf(n.y, 0.0, 1.0) * 0.14)
		c.a = soft
		return c

static func _eye_paint(ph: Dictionary, look: Vector3) -> Callable:
	var iris: Color = Color(0.22, 0.14, 0.1).lerp(ph["pal"]["dark"], 0.3)
	return func(p: Vector3, d: Vector3, u: float, v: float) -> Color:
		var f := d.dot(look)
		var c := Color(0.1, 0.08, 0.08)
		if f > 0.35: c = iris
		if f > 0.8: c = Color(0.02, 0.02, 0.03)
		if d.dot((look + Vector3(0.3, 0.5, 0.0)).normalized()) > 0.955: c = Color(1, 1, 1)
		c.a = 0.0
		return c

## One feather: leaf-shaped, slightly cupped loft from root along dir.
static func _feather(m: Loft, root: Vector3, dir: Vector3, up: Vector3, len: float, wid: float, paint: Callable, bend: float = 0.0, bone: int = 0) -> void:
	var pts: Array = []
	var rad: Array = []
	var d := dir.normalized()
	for i in 6:
		var t := float(i) / 5.0
		pts.append(root + d * len * t + up.normalized() * (bend * len * t * t))
		var w := wid * pow(sin(clampf(t * 0.92 + 0.06, 0.0, 1.0) * PI), 0.7) * (1.0 - 0.25 * t)
		rad.append(Vector2(maxf(w, 0.003), maxf(wid * 0.09, 0.002)))
	m.add(pts, rad, paint, 8, [], [], up.normalized(), _bc(bone), true, true)

static func build(ph: Dictionary) -> Dictionary:
	var L: float = ph["L"]
	var W: float = clampf(ph["W"] / L * 0.95, 0.1, 0.22)
	var bh: float = W * 1.05
	var leg: float = clampf(ph["limb_len"] / L * 0.85, 0.12, 0.3)
	var H: float = leg + bh * 0.85
	var hr: float = clampf(ph["head_r"] / L * 0.72, 0.065, 0.13)
	var m := Loft.new()
	m.skinned = true
	# ---------------------------------------------------------------- torso (tilted egg with keel)
	var tp: Array = Loft.curve([Vector3(-0.3, H - bh * 0.22, 0), Vector3(-0.12, H - bh * 0.05, 0), Vector3(0.05, H + bh * 0.04, 0), Vector3(0.2, H + bh * 0.16, 0)], 16, true)
	var tr: Array = []; var toff: Array = []
	for i in tp.size():
		var t := float(i) / (tp.size() - 1)
		var prof := pow(sin(clampf(0.04 + t * 0.9, 0.0, 1.0) * PI), 0.6)
		tr.append(Vector2(maxf(W * prof * (0.8 + 0.3 * t), 0.004), maxf(bh * prof * (0.9 + 0.1 * t), 0.004)))
		toff.append(-bh * 0.14 * sin(t * PI))       # keel
	m.add(tp, tr, _col(ph, "torso"), 22, [], toff, Vector3.UP, _bc(B_BODY))
	# ---------------------------------------------------------------- neck + head
	var hy := H + bh * 0.62 + hr * 1.2
	var hx := 0.24
	var np: Array = Loft.curve([Vector3(0.12, H + bh * 0.15, 0), Vector3(0.2, H + bh * 0.5, 0), Vector3(hx - 0.02, hy - hr * 0.6, 0), Vector3(hx + 0.02, hy, 0)], 14, true)
	var nr: Array = []
	for i in np.size():
		var t := float(i) / (np.size() - 1)
		var a := lerpf(W * 0.78, hr * 0.92, smoothstep(0.0, 1.0, t))
		nr.append(Vector2(a, a * 0.98))
	m.add(np, nr, _col(ph, "head"), 18, [], [], Vector3.UP, func(u): return [[B_BODY, 1.0 - smoothstep(0.0, 0.5, u)], [B_NECK, smoothstep(0.0, 0.5, u) * (1.0 - smoothstep(0.35, 1.0, u))], [B_HEAD, smoothstep(0.35, 1.0, u)]], false, false)
	var head_c := Vector3(hx + 0.02, hy, 0)
	m.add_sphere(head_c, Vector3(hr * 1.08, hr * 0.98, hr * 0.96), _col(ph, "head"), 14, 20, B_HEAD)
	# beak: upper (curved, hooked tip) + lower mandible; length from snout gene
	var bl: float = hr * (1.05 + 1.5 * ph["snout"])
	var bt: float = hr * (0.5 + 0.2 * ph["snout"])
	var bs := head_c + Vector3(hr * 0.8, -hr * 0.12, 0)
	var up_pts: Array = Loft.curve([bs, bs + Vector3(bl * 0.5, bt * 0.05, 0), bs + Vector3(bl, -bt * 0.18, 0)], 8, true)
	var up_r: Array = []
	for i in up_pts.size():
		var t := float(i) / (up_pts.size() - 1)
		up_r.append(Vector2(maxf(bt * (1.0 - 0.9 * pow(t, 1.3)) * 0.8, 0.003), maxf(bt * (1.0 - 0.8 * pow(t, 1.1)) * 0.62, 0.003)))
	m.add(up_pts, up_r, _col(ph, "beak"), 12, [2.4, 2.4, 2.4, 2.4, 2.4, 2.4, 2.4, 2.4], [], Vector3.UP, _bc(B_HEAD))
	var lo_pts: Array = Loft.curve([bs + Vector3(0, -bt * 0.5, 0), bs + Vector3(bl * 0.46, -bt * 0.55, 0), bs + Vector3(bl * 0.88, -bt * 0.45, 0)], 7, true)
	var lo_r: Array = []
	for i in lo_pts.size():
		var t := float(i) / (lo_pts.size() - 1)
		lo_r.append(Vector2(maxf(bt * (0.85 - 0.8 * pow(t, 1.4)) * 0.7, 0.003), maxf(bt * (0.55 - 0.5 * t) * 0.6, 0.003)))
	m.add(lo_pts, lo_r, _col(ph, "beak"), 10, [], [], Vector3.UP, _bc(B_HEAD))
	# eyes with a bare-skin ring and a heavy brow
	var er := hr * 0.2
	for s in [-1, 1]:
		var dirv := Vector3(0.45, 0.28, s * 0.84).normalized()
		var surf := head_c + Vector3(dirv.x * hr * 1.0, dirv.y * hr * 0.92, dirv.z * hr * 0.9)
		m.add_sphere(surf - dirv * er * 0.4, Vector3.ONE * er * 1.5, _col(ph, "lid"), 10, 14, B_HEAD)
		m.add_sphere(surf + dirv * er * 0.1, Vector3.ONE * er, _eye_paint(ph, dirv), 12, 16, B_HEAD)
		m.add_sphere(surf + Vector3(-er * 0.05, er * 1.25, 0) , Vector3(er * 1.3, er * 0.4, er * 1.2), _col(ph, "head"), 8, 12, B_HEAD)
	# ---------------------------------------------------------------- wings: folded, layered rows over the flank.
	# Every feather owns a bone, so the animation can fan the wing out into a continuous surface.
	var feathers: Array = []
	for s in [-1, 1]:
		var shoulder := Vector3(0.08, H + bh * 0.2, s * W * 0.98)
		m.add_sphere(shoulder + Vector3(-0.06, -bh * 0.1, -s * W * 0.15), Vector3(0.1, bh * 0.55, W * 0.36), _col(ph, "wing", 0.0), 10, 16, B_WL_UP if s > 0 else B_WR_UP)   # shoulder mass
		var arm_pts: Array = Loft.curve([shoulder + Vector3(0.0, 0.0, 0.0), shoulder + Vector3(-0.1, -bh * 0.05, 0.0), shoulder + Vector3(-0.22, -bh * 0.1, 0.0), shoulder + Vector3(-0.34, -bh * 0.18, 0.0)], 8, true)
		var arm_rad: Array = []
		for ai in arm_pts.size():
			var at := float(ai) / (arm_pts.size() - 1)
			var ar := 0.03 * (1.0 - 0.7 * at)
			arm_rad.append(Vector2(ar * 1.3, ar))
		m.add(arm_pts, arm_rad, _col(ph, "wing", 0.2), 10, [], [], Vector3.UP, _bc(B_WL_UP if s > 0 else B_WR_UP))
		for row in 3:
			var cnt := 5 + row
			for f in cnt:
				var k := float(f) / (cnt - 1)
				var root := shoulder + Vector3(-0.02 - 0.12 * k, -bh * 0.1 * k - bh * 0.18 * row * 0.5, s * W * (0.0 + 0.02 * row))
				var length: float = (0.2 + 0.1 * row + 0.12 * k) * (1.0 + 0.1 * ph["wing"])
				var dir := Vector3(-1.0, -0.1 - 0.04 * row - 0.1 * (1.0 - k), -s * (0.02 + 0.02 * row) + s * 0.03 * k)
				var bi: int = 9 + feathers.size()
				_feather(m, root, dir, Vector3(0, 1, s * 0.2), length, 0.048 + 0.012 * row, _col(ph, "wing", float(row) / 2.0 * 0.6 + k * 0.4), 0.03, bi)
				feathers.append({"bone": bi, "rest": root, "row": row, "k": k, "side": s, "shoulder": shoulder})
	# ---------------------------------------------------------------- tail fan
	var tb := Vector3(-0.3, H - bh * 0.2, 0)
	var tcount := 9
	for f in tcount:
		var k := float(f) / (tcount - 1) - 0.5
		var tl := clampf(ph["tail_len"] / L, 0.12, 0.6) * 0.95
		_feather(m, tb + Vector3(0, 0.002 * f, k * 0.03), Vector3(-1.0, -0.18 - 0.1 * absf(k), k * 0.55), Vector3(0, 1, 0), tl, 0.038, _col(ph, "tail", absf(k) + 0.3), 0.03, B_TAIL)
	# ---------------------------------------------------------------- legs and feet
	for s in [-1, 1]:
		var hip := Vector3(-0.04, H - bh * 0.85, s * W * 0.5)
		m.add_sphere(hip + Vector3(0, bh * 0.2, 0), Vector3(0.05, bh * 0.5, W * 0.3), _col(ph, "torso"), 10, 14, B_BODY)   # thigh feathers
		var kn := hip + Vector3(0.02, -leg * 0.5, 0)
		var ank := Vector3(0.0, leg * 0.5, hip.z)
		var foot := Vector3(0.02, 0.012, hip.z)
		var lp: Array = Loft.curve([hip + Vector3(0, -bh * 0.1, 0), kn, ank, foot], 10, true)
		var lr_: Array = []
		for i in lp.size():
			var t := float(i) / (lp.size() - 1)
			var r := 0.014 * (1.0 - 0.35 * t) * (1.0 + 0.5 * (1.0 - smoothstep(0.0, 0.25, t)))
			lr_.append(Vector2(r * 0.8, r))
		m.add(lp, lr_, _col(ph, "leg"), 8, [], [], Vector3.UP, _bc(B_ROOT))
		for toe in 3:
			var ang := (toe - 1) * 0.5
			var tp2: Array = [foot, foot + Vector3(cos(ang) * 0.06, 0.0, sin(ang) * 0.05 * s + 0.0), foot + Vector3(cos(ang) * 0.1, 0.004, sin(ang) * 0.09 * s)]
			m.add(tp2, [Vector2(0.007, 0.006), Vector2(0.006, 0.005), Vector2(0.004, 0.004)], _col(ph, "leg"), 6, [], [], Vector3.UP, _bc(B_ROOT))
			m.add([tp2[2], tp2[2] + Vector3(0.018, -0.004, 0)], [Vector2(0.004, 0.004), Vector2(0.001, 0.001)], _col(ph, "claw"), 5, [], [], Vector3.UP, _bc(B_ROOT))
		m.add([foot, foot + Vector3(-0.05, 0.004, 0)], [Vector2(0.007, 0.006), Vector2(0.004, 0.004)], _col(ph, "leg"), 6, [], [], Vector3.UP, _bc(B_ROOT))
	var mesh := m.to_mesh()
	var rest: Array = [Vector3(0, H, 0), Vector3(0, H, 0), Vector3(0.12, H + bh * 0.15, 0), Vector3(hx, hy - hr * 0.3, 0), Vector3(-0.3, H - bh * 0.2, 0),
		Vector3(0.08, H + bh * 0.2, W * 0.98), Vector3(-0.02, H + bh * 0.1, W * 1.0), Vector3(0.08, H + bh * 0.2, -W * 0.98), Vector3(-0.02, H + bh * 0.1, -W * 1.0)]
	var parent: Array = [-1, 0, 1, 2, 1, 1, 5, 1, 7]
	var names: Array = ["root", "body", "neck", "head", "tail", "wingL_up", "wingL_hand", "wingR_up", "wingR_hand"]
	for fd in feathers:
		rest.append(fd["rest"]); parent.append(B_BODY); names.append("feather%d" % fd["bone"])
	return {"mesh": mesh, "ink": ph["pal"]["ink"], "height": hy + hr + 0.12, "errors": m.validate(), "tris": m.idx.size() / 3, "rest": rest, "parent": parent, "names": names, "anim": "bird", "feathers": feathers}
