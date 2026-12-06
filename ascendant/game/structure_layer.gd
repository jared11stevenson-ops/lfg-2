class_name StructureLayer
extends Node2D
## Draws every civilization's structures (living and ruined) that are in view.
var world: GameWorld
var cam: Camera2D
var t := 0.0
var _since := 1.0
var _drawn_at := Vector2(1.0e9, 1.0e9)
const FULL_DETAIL := 60        # structures drawn in full per frame (nearest to the camera)
var last_count := 0
func _process(dt: float) -> void:
	t += dt
	# redraw at ~12 Hz, or at once if the camera has moved far enough that the margin around the last drawn area would run out
	_since += dt
	var cc := cam.get_screen_center_position() if cam else Vector2.ZERO
	var interval := (0.083 if last_count <= FULL_DETAIL else 0.2) * Quality.layer_slow()          # crowded views redraw more slowly; less often again when the phone is struggling
	if _since >= interval or cc.distance_squared_to(_drawn_at) > (3600.0 if last_count <= FULL_DETAIL else 10000.0):
		_since = 0.0; _drawn_at = cc
		queue_redraw()
static var draw_us := 0
static var draws := 0
static var drawn_structs := 0
static var scanned := 0
func _draw() -> void:
	if world == null or cam == null: return
	var _t0 := Time.get_ticks_usec()
	var vp := get_viewport_rect().size / cam.zoom
	var c := cam.get_screen_center_position()
	var rect := Rect2(c - vp * 0.5 - Vector2(120, 120), vp + Vector2(240, 240))
	# gather what is in view, then draw the nearest ones in full detail and the rest as simple marks: a dense city can have hundreds of structures in view,
	# and the full procedural drawing of each costs ~0.3 ms of script
	var cand: Array = []
	var wide := rect.grow(float(GameWorld.TILE * GameWorld.TPR))
	for civ in world.sim.civs:
		# skip peoples whose lands are nowhere near the view (cheap region test before scanning their structures)
		var near := false
		for rr in civ["regions"]:
			if wide.has_point(world.region_center(rr)): near = true; break
		if not near: continue
		var palc: Dictionary = {}
		var i := 0
		for s in civ["structures"]:
			i += 1
			var p := Vector2(s["tile"].x * GameWorld.TILE + 16.0, s["tile"].y * GameWorld.TILE + 16.0)
			if not rect.has_point(p): continue
			if palc.is_empty(): palc = Ink.palette(civ["g"][Genome.IDX["hue"]], civ["g"][Genome.IDX["sat"]], civ["g"][Genome.IDX["val"]], civ["g"][Genome.IDX["acc_hue"]], 0.5)
			cand.append([c.distance_squared_to(p), p, s, palc, civ["id"] * 1000 + i])
	last_count = cand.size()
	if cand.size() > FULL_DETAIL:
		cand.sort_custom(func(x, y): return x[0] < y[0])
	for k in cand.size():
		var e: Array = cand[k]
		var p2: Vector2 = e[1]
		if k < FULL_DETAIL:
			draw_set_transform(p2, 0.0, Vector2.ONE)
			StructureArt.draw(self, e[2], e[3], t, GameWorld.TILE, e[4])
			drawn_structs += 1
		else:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var pal2: Dictionary = e[3]
			var st2: Dictionary = e[2]
			var ruin: bool = st2["state"] != "alive"
			var col: Color = (pal2["base"] as Color).darkened(0.35 if ruin else 0.0)
			match String(st2["kind"]):
				"farm": draw_rect(Rect2(p2 - Vector2(12, 12), Vector2(24, 24)), Color(col.r, col.g, col.b, 0.22))
				"road": draw_circle(p2, 2.5, Color(col.r, col.g, col.b, 0.55))
				_:
					draw_rect(Rect2(p2 - Vector2(6, 6), Vector2(12, 12)), (pal2["ink"] as Color))
					draw_rect(Rect2(p2 - Vector2(4.5, 4.5), Vector2(9, 9)), col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_us += Time.get_ticks_usec() - _t0; draws += 1
