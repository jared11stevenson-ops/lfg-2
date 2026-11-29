class_name Medusa3D
extends RefCounted
## Procedural 3D jellyfish: domed bell with radial canals and a lip, frilled oral arms, fine trailing tentacles.
## Skeleton: root, bell (pulse = scale), 4 oral arms x 2 bones, 6 tentacles x 3 bones. Floats at Y ~ 0.45.
const B_ROOT := 0
const B_BELL := 1
const B_ARM0 := 2        # arm k: 2+2k, 3+2k   (k 0..3)
const B_TEN0 := 10       # tentacle k: 10+3k .. 12+3k (k 0..5)
const N_ARM := 4
const N_TEN := 6
const BONE_COUNT := 28

static func _col(ph: Dictionary, part: String) -> Callable:
	var pal: Dictionary = ph["pal"]
	var base: Color = pal["base"].lerp(Color(0.8, 0.88, 1.0), 0.22).darkened(0.08)
	var belly: Color = pal["belly"]; var dark: Color = pal["dark"]; var acc: Color = pal["accent"]
	return func(p: Vector3, n: Vector3, u: float, v: float) -> Color:
		var c := base
		var soft := 0.85
		match part:
			"bell":
				var ang := atan2(p.z, p.x)
				var canal := smoothstep(0.9, 1.0, absf(sin(ang * 4.0)))
				c = c.lerp(acc, canal * 0.35 * (1.0 - clampf(u, 0.0, 1.0) * 0.3))
				c = c.lerp(belly, clampf(u, 0.0, 1.0) * 0.4)                       # rim paler
				c = c.lerp(c.lightened(0.25), clampf(n.y, 0.0, 1.0) * 0.5)         # glassy top highlight
			"lip": c = acc.lerp(base, 0.3); soft = 0.6
			"arm": c = base.lerp(acc, 0.3).lightened(0.12); soft = 0.8
			"ten": c = acc.lerp(dark, 0.25).lerp(base, 0.3); soft = 0.5
			"core": c = acc.lightened(0.15); soft = 0.6
		c.a = soft
		return c

static func build(ph: Dictionary) -> Dictionary:
	var L: float = ph["L"]
	var R: float = clampf(ph["W"] / L * 2.1, 0.22, 0.4)           # bell radius
	var Hb: float = R * 0.82                                       # bell height
	var H := 0.55                                                  # rim height
	var tl: float = clampf(ph["tail_len"] / L, 0.2, 0.85) * 1.3    # tentacle length
	var m := Loft.new(); m.skinned = true
	var rest: Array = []; rest.resize(BONE_COUNT)
	rest[B_ROOT] = Vector3(0, H, 0); rest[B_BELL] = Vector3(0, H, 0)
	# bell: apex -> rim, hemisphere-ish profile flattened by Hb/R
	var N := 14
	var bp: Array = []; var br: Array = []
	for i in N:
		var t := float(i) / (N - 1)
		bp.append(Vector3(0, H + Hb * (1.0 - t), 0))
		var r := R * sqrt(maxf(1.0 - pow(1.0 - t, 2.0), 0.0)) * (1.0 + 0.05 * sin(t * PI))
		br.append(Vector2(maxf(r, 0.004), maxf(r, 0.004)))
	m.add(bp, br, _col(ph, "bell"), 28, [], [], Vector3.RIGHT, func(_u): return [[B_BELL, 1.0]], true, false)
	# rim lip: thin ring (flattened loft around the rim)
	var lp: Array = []; var lr: Array = []
	for i in 3:
		lp.append(Vector3(0, H + 0.012 - i * 0.012, 0)); lr.append(Vector2(R * (1.02 - 0.02 * i), R * (1.02 - 0.02 * i)))
	m.add(lp, lr, _col(ph, "lip"), 28, [], [], Vector3.RIGHT, func(_u): return [[B_BELL, 1.0]])
	# central manubrium (stalk under the bell) carrying the oral arms
	m.add([Vector3(0, H + Hb * 0.35, 0), Vector3(0, H - 0.01, 0), Vector3(0, H - 0.07, 0)], [Vector2(R * 0.18, R * 0.18), Vector2(R * 0.14, R * 0.14), Vector2(R * 0.08, R * 0.08)], _col(ph, "core"), 12, [], [], Vector3.RIGHT, func(_u): return [[B_BELL, 1.0]])
	# oral arms: frilled ribbons, 2 bones each (they trail and ripple)
	for k in N_ARM:
		var a := TAU * (k + 0.5) / N_ARM
		var d := Vector3(cos(a), 0, sin(a))
		var o := Vector3(0, H - 0.05, 0) + d * R * 0.1
		var ab: int = B_ARM0 + 2 * k
		var seg := tl * 0.4
		var pts: Array = [o, o + d * R * 0.08 + Vector3(0, -seg * 0.4, 0), o + d * R * 0.12 + Vector3(0, -seg * 0.75, 0), o + d * R * 0.1 + Vector3(0, -seg, 0)]
		var cp: Array = Loft.curve(pts, 10, true)
		var rad: Array = []
		for i in cp.size():
			var t := float(i) / (cp.size() - 1)
			var w := R * 0.24 * (1.0 + 0.35 * sin(t * 18.0)) * (1.0 - 0.7 * t)            # ruffled frill
			rad.append(Vector2(maxf(w, 0.004), maxf(w * 0.18, 0.003)))
		m.add(cp, rad, _col(ph, "arm"), 8, [], [], Vector3.UP, Quad3D._bf_chain([[0.0, B_BELL], [0.12, ab], [0.55, ab + 1]], 0.12))
		rest[ab] = o; rest[ab + 1] = o + d * R * 0.12 + Vector3(0, -seg * 0.55, 0)
	# marginal tentacles: long, fine, thin radii, hang from the rim
	for k in N_TEN:
		var a := TAU * (k + 0.25) / N_TEN
		var d := Vector3(cos(a), 0, sin(a))
		var o := Vector3(0, H, 0) + d * R * 0.98
		var tb: int = B_TEN0 + 3 * k
		var len := tl * (0.85 + 0.3 * float((k * 7) % 5) / 4.0)
		var pts: Array = [o, o + d * 0.01 + Vector3(0, -len * 0.33, 0), o + d * 0.015 + Vector3(0, -len * 0.66, 0), o + d * 0.012 + Vector3(0, -len, 0)]
		var cp: Array = Loft.curve(pts, 10, true)
		var rad: Array = []
		for i in cp.size():
			var t := float(i) / (cp.size() - 1)
			var w := 0.010 * (1.0 - 0.8 * t)
			rad.append(Vector2(maxf(w, 0.0025), maxf(w, 0.0025)))
		m.add(cp, rad, _col(ph, "ten"), 6, [], [], Vector3.UP, Quad3D._bf_chain([[0.0, B_BELL], [0.1, tb], [0.38, tb + 1], [0.7, tb + 2]], 0.1))
		rest[tb] = o; rest[tb + 1] = o + Vector3(0, -len * 0.4, 0); rest[tb + 2] = o + Vector3(0, -len * 0.75, 0)
	var parent: Array = [-1, 0]
	var names: Array = ["root", "bell"]
	for k in N_ARM:
		parent.append(B_BELL); parent.append(B_ARM0 + 2 * k)
		names.append("arm%d_a" % k); names.append("arm%d_b" % k)
	for k in N_TEN:
		parent.append(B_BELL); parent.append(B_TEN0 + 3 * k); parent.append(B_TEN0 + 3 * k + 1)
		names.append("ten%d_a" % k); names.append("ten%d_b" % k); names.append("ten%d_c" % k)
	return {"mesh": m.to_mesh(), "ink": ph["pal"]["ink"], "height": H + Hb, "errors": m.validate(), "tris": m.idx.size() / 3, "rest": rest, "parent": parent, "names": names, "anim": "medusa", "glass": true}
