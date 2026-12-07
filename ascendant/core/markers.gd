class_name Markers
extends RefCounted
## What is worth pointing at: the edge-of-screen arrows. Returns [{pos, kind, label}] sorted nearest first, within RANGE of the player.
const RANGE := 1500.0
static func compute(play: PlayScene) -> Array:
	var out: Array = []
	var p: Critter = play.player
	if not is_instance_valid(p) or play.backdrop: return out
	if p.is_adult() and p.mate_cd <= 0.0:
		for m in play.mate_candidates(p): if is_instance_valid(m): out.append({"pos": m.position, "kind": "mate", "label": "mate"})
	for civ in play.sim.civs:
		for s in civ["structures"]:
			if s["state"] == "ruin":
				var rp := Vector2(s["tile"].x * 32.0 + 16.0, s["tile"].y * 32.0 + 16.0)
				if not play.searched.has(str(s["tile"])): out.append({"pos": rp, "kind": "ruin", "label": "ruin"})
	for c in play.critters:
		var o: Critter = c
		if not is_instance_valid(o) or o == p: continue
		if o.civ_id >= 0 and o.sp != p.sp: out.append({"pos": o.position, "kind": "people", "label": "people"})
		elif o.carniv >= 0.5 and o.sp != p.sp and o.mass >= p.mass * 0.6: out.append({"pos": o.position, "kind": "threat", "label": "danger"})
	if p.energy < 0.4:
		for cc in play.carcasses: if is_instance_valid(cc): out.append({"pos": cc.position, "kind": "food", "label": "food"})
	out = out.filter(func(m): return p.position.distance_to(m["pos"]) <= (900.0 if m["kind"] == "threat" else RANGE))
	out.sort_custom(func(a, b): return p.position.distance_to(a["pos"]) < p.position.distance_to(b["pos"]))
	var per := {"mate": 2, "ruin": 2, "people": 2, "threat": 3, "food": 2}; var seen := {}; var kept: Array = []
	for m in out:
		var k := str(m["kind"]); seen[k] = int(seen.get(k, 0)) + 1
		if seen[k] <= int(per.get(k, 2)): kept.append(m)
	return kept

static func color(kind: String) -> Color:
	match kind:
		"mate": return Color(1.0, 0.6, 0.8)
		"ruin": return Color(0.75, 0.6, 1.0)
		"people": return Color(1.0, 0.82, 0.35)
		"threat": return Color(1.0, 0.35, 0.3)
		"food": return Color(0.6, 0.95, 0.5)
	return Color.WHITE

## Where on the screen edge does an off-screen world point sit? Returns {pos, angle} or {} when it is on screen. `ins` = notch insets (left, top, right, bottom): the arrows stay inside the safe rectangle.
static func edge(world_pos: Vector2, cam_pos: Vector2, zoom: float, view: Vector2, margin: float = 36.0, ins: Vector4 = Vector4.ZERO) -> Dictionary:
	var rel := (world_pos - cam_pos) * zoom
	var c := view * 0.5
	var lo := Vector2(maxf(margin, ins.x + 20.0), maxf(margin, ins.y + 20.0))
	var hi := view - Vector2(maxf(margin, ins.z + 20.0), maxf(margin, ins.w + 20.0))
	var p := c + rel
	if p.x >= lo.x and p.x <= hi.x and p.y >= lo.y and p.y <= hi.y: return {}
	var t := INF          # how far along the ray from the screen centre the safe rectangle's border lies
	if rel.x > 0.0: t = minf(t, (hi.x - c.x) / rel.x)
	elif rel.x < 0.0: t = minf(t, (lo.x - c.x) / rel.x)
	if rel.y > 0.0: t = minf(t, (hi.y - c.y) / rel.y)
	elif rel.y < 0.0: t = minf(t, (lo.y - c.y) / rel.y)
	return {"pos": c + rel * t, "angle": rel.angle()}

## An arrow that would land on a panel (the potential-mate box at the top of the screen) sits just below it instead, same direction, so it never covers the panel's text.
static func clear_of(pos: Vector2, avoid: Rect2, pad: float = 14.0) -> Vector2:
	if avoid.size == Vector2.ZERO or not avoid.grow(pad).has_point(pos): return pos
	return Vector2(pos.x, avoid.end.y + pad + 6.0)
