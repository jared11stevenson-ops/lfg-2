class_name Worm3D
extends RefCounted
## Procedural 3D glow worm: segmented larva (chain of bone-driven segments), small head with mandibles, luminous tail.
## +X forward, crawling on Y=0. Skeleton: root + 9 segment bones (head = 0 ... tail = 8). Glow = light handled by Animal3D.
const B_ROOT := 0
const B_SEG0 := 1
const N_SEG := 9
const BONE_COUNT := 10

static func _col(ph: Dictionary, part: String, glow_k: float = 0.0) -> Callable:
	var pal: Dictionary = ph["pal"]
	var base: Color = pal["base"].lerp(pal["belly"], 0.25); var dark: Color = pal["dark"]; var acc: Color = pal["accent"]
	return func(p: Vector3, n: Vector3, u: float, v: float) -> Color:
		var c := base
		var soft := 0.7
		match part:
			"seg":
				c = c.lerp(dark, clampf(n.y, 0.0, 1.0) * 0.25)
				c = c.lerp(c.lightened(0.15), clampf(-n.y, 0.0, 1.0) * 0.4)
				c = c.lerp(acc, smoothstep(0.7, 1.0, absf(sin(p.x * 55.0))) * 0.12)            # segment creases
			"glow":
				c = Color(0.72, 1.0, 0.45).lerp(base, 1.0 - glow_k).lightened(0.2 * glow_k)
				soft = 0.2
			"head": c = dark.lerp(base, 0.4); soft = 0.7
			"jaw": c = dark.darkened(0.2); soft = 0.2
			"eye": c = Color(0.02, 0.02, 0.03); soft = 0.0
		c.a = soft
		return c

static func build(ph: Dictionary) -> Dictionary:
	var L: float = ph["L"]
	var R: float = clampf(ph["W"] / L * 0.55, 0.045, 0.1)           # segment radius
	var glow: float = ph["glow"]
	var m := Loft.new(); m.skinned = true
	var rest: Array = []; rest.resize(BONE_COUNT)
	rest[B_ROOT] = Vector3(0, R, 0)
	var parent: Array = [-1]
	var names: Array = ["root"]
	var seg_len := 0.9 / N_SEG
	for i in N_SEG:
		var x := 0.45 - (i + 0.5) * seg_len
		var f := float(i) / (N_SEG - 1)
		var r: float = R * (0.55 + 0.75 * sin(clampf(f * 0.95 + 0.06, 0.0, 1.0) * PI) ) * (1.0 - 0.12 * f)
		var tailseg := i >= N_SEG - 2
		var part := "glow" if tailseg else "seg"
		m.add_sphere(Vector3(x, R * 0.95, 0), Vector3(seg_len * 0.62, r, r * 1.05), _col(ph, part, glow), 8, 12, B_SEG0 + i)
		rest[B_SEG0 + i] = Vector3(x, R * 0.95, 0)
		parent.append(B_ROOT if i == 0 else B_SEG0 + i - 1)
		names.append("seg%d" % i)
	# head capsule on seg0 with mandibles + two tiny eyes
	var hp := Vector3(0.45 + seg_len * 0.15, R * 0.98, 0)
	m.add_sphere(hp, Vector3(seg_len * 0.55, R * 0.55, R * 0.55), _col(ph, "head"), 8, 12, B_SEG0)
	for s in [-1, 1]:
		m.add([hp + Vector3(seg_len * 0.4, -R * 0.15, s * R * 0.2), hp + Vector3(seg_len * 0.95, -R * 0.2, s * R * 0.08)], [Vector2(R * 0.12, R * 0.12), Vector2(R * 0.02, R * 0.02)], _col(ph, "jaw"), 5, [], [], Vector3.UP, func(_u): return [[B_SEG0, 1.0]])
		m.add_sphere(hp + Vector3(seg_len * 0.25, R * 0.3, s * R * 0.32), Vector3.ONE * R * 0.09, _col(ph, "eye"), 5, 7, B_SEG0)
	var tail_pos := Vector3(-0.45, R, 0)
	return {"mesh": m.to_mesh(), "ink": ph["pal"]["ink"], "height": R * 2.4, "errors": m.validate(), "tris": m.idx.size() / 3, "rest": rest, "parent": parent, "names": names, "anim": "worm", "light_pos": tail_pos, "light_color": Color(0.7, 1.0, 0.45)}
