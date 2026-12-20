class_name WoodsVis
extends Node3D
## v0.8 Deeper Woods set dressing (woodsart): the Orchard of Hands (rows of pale fruit trees inside and beyond the
## clearings, farm buildings, long grass, fallen hand-fruit) and the Drowned Mill (turning wheels, flumes and spills,
## hoist chains, timber landings, and the flood sheet whose level the rules drive through Dungeon.set_water_level).
## Built once at the end of Dungeon.build; costs scale with Props.quality like the rest of the woods.

var dun
var kind := ""
var water: MeshInstance3D
var water_mat: ShaderMaterial
var level := 0.0          # visual water height (metres above the floor)
var mark := 0.0           # highest the water has been this run (tide line on walls and props)
var churn := 0.0
var wheels: Array = []    # [Node3D, speed rad/s]
var _tw: Tween
var _rng := RandomNumberGenerator.new()
var _splash_t := 0.0
var _groan_t := 6.0

static func wants(biome_id: String) -> bool:
	return biome_id in ["orchard", "mill"]

func build(d) -> void:
	dun = d
	kind = str(d.road.biome)
	name = "WoodsVis"
	_rng.seed = int(d.road.seed) + 4242
	d.add_child(self)
	match kind:
		"orchard": _orchard()
		"mill": _mill()
	if dun.has_method("_weight_blocked_cells"): dun._weight_blocked_cells()

# ================================================================== the Orchard of Hands
const ROW_DX := 6.0    # tree spacing along a row
const ROW_DZ := 5.0    # spacing between rows

func _orchard() -> void:
	var gen = dun.gen
	var cs: float = DungeonGen.CELL
	var fd: Dictionary = dun._floor_dist(6)
	var trees := ["orchard_tree_0", "orchard_tree_1", "orchard_tree_2"]
	var near := {}; var far := {}
	var fallen: Array = []
	# farm buildings first (rows keep clear of them): a farmhouse and a barn or two on the far ring, facing the clearing
	var buildings: Array = []
	var want_b := 3
	var tries := 0
	while buildings.size() < want_b and tries < 400:
		tries += 1
		var x := _rng.randi_range(-3, gen.w + 2); var y := _rng.randi_range(-3, gen.h + 2)
		if fd.get(Vector2i(x, y), 99) != 3: continue
		var bp := Vector3((x + 0.5) * cs, 0, (y + 0.5) * cs)
		var ok := true
		for b in buildings:
			if b.distance_to(bp) < 30.0: ok = false
		if not ok: continue
		buildings.append(bp)
		var nm: String = "farmhouse" if buildings.size() == 1 else "barn"
		Props.multi(dun, nm, [Transform3D(Basis().rotated(Vector3.UP, dun._face_floor(x, y)), bp)], 30.0, 90.0, true)
		# a lit window and a hay bale or two by the door
		var face: float = dun._face_floor(x, y)
		var fwd := Vector3(sin(face), 0, cos(face))
		Props.add(dun, "hay_bale", bp + fwd * 5.0 + fwd.cross(Vector3.UP) * 2.0, face + 0.3)
	# rows of trees: a regular grid (every row slightly bent, every tree a little off its mark), never on the floor
	var W: float = gen.w * cs; var H: float = gen.h * cs
	var gz := -18.0
	var row := 0
	while gz < H + 18.0:
		var off := fmod(row * 2.3, ROW_DX)
		var gx := -18.0 + off
		while gx < W + 18.0:
			var p := Vector3(gx + _rng.randf_range(-0.5, 0.5), -0.1, gz + sin(gx * 0.05 + row) * 0.6 + _rng.randf_range(-0.4, 0.4))
			gx += ROW_DX
			var c: Vector2i = gen.world_to_cell(p)
			var d: int = fd.get(c, 99)
			if d == 0 or d > 5: continue
			if gen.is_floor(c.x, c.y): continue
			var clear := true
			for b in buildings:
				if Vector2(b.x - p.x, b.z - p.z).length() < 9.0: clear = false
			if not clear: continue
			if d >= 4 and _rng.randf() > Props.qv(0.35, 0.6, 0.9): continue
			var nm: String = trees[_rng.randi() % trees.size()]
			var s := _rng.randf_range(0.9, 1.2)
			var xf := Transform3D(Basis().rotated(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.95, 1.15), s)), p)
			var dst: Dictionary = near if d <= 2 else far
			if not dst.has(nm): dst[nm] = []
			dst[nm].append(xf)
			if d <= 2 and _rng.randf() < 0.6:
				for k in _rng.randi_range(1, 3):
					var fp := p + Vector3(_rng.randf_range(-2.0, 2.0), 0.1, _rng.randf_range(-2.0, 2.0))
					fallen.append(Transform3D(Basis().rotated(Vector3.UP, _rng.randf() * TAU), fp))
		gz += ROW_DZ
		row += 1
	# rows continue through the big clearings: trees on the same grid, with a trunk collider, never crowding a door
	for r in gen.rooms:
		if r.role == "start" or r.r < 5: continue
		var ctr: Vector3 = gen.cell_to_world(r.c)
		var keep := 9.0 if r.role == "boss" else 5.0
		var x0 = ctr.x - r.r * cs; var x1 = ctr.x + r.r * cs
		var z0 = ctr.z - r.r * cs; var z1 = ctr.z + r.r * cs
		var zz := ceilf(z0 / ROW_DZ) * ROW_DZ
		while zz < z1:
			var rr := int(roundf(zz / ROW_DZ))
			var xx := ceilf(x0 / ROW_DX) * ROW_DX + fmod(rr * 2.3, ROW_DX)
			while xx < x1:
				var p := Vector3(xx + _rng.randf_range(-0.3, 0.3), -0.1, zz)
				xx += ROW_DX
				if Vector2(p.x - ctr.x, p.z - ctr.z).length() < keep: continue
				if not _interior(p, 2): continue
				var nm2: String = trees[_rng.randi() % trees.size()]
				var s2 := _rng.randf_range(0.85, 1.05)
				var xf2 := Transform3D(Basis().rotated(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s2, s2, s2)), p)
				if not near.has(nm2): near[nm2] = []
				near[nm2].append(xf2)
				dun._collide(nm2, xf2, 0.09, 2.0)
				for k in 2:
					fallen.append(Transform3D(Basis().rotated(Vector3.UP, _rng.randf() * TAU), p + Vector3(_rng.randf_range(-1.8, 1.8), 0.1, _rng.randf_range(-1.8, 1.8))))
			zz += ROW_DZ
	for nm in near: Props.multi(dun, nm, near[nm], 30.0, 70.0, true)
	for nm in far: Props.multi(dun, nm, far[nm], 30.0, 62.0, false)
	Props.multi(dun, "hand_fruit", fallen, 20.0, 30.0, false)
	# scarecrow cross-posts at a few room edges: landmarks you can steer by
	var posts := 0
	for r in gen.rooms:
		if posts >= 4 or r.role in ["start", "boss"]: continue
		var c2 = gen.random_floor_in(r, 1)
		var wd: Vector2i = dun._near_wall_dir(c2.x, c2.y)
		if wd == Vector2i.ZERO: continue
		var pp: Vector3 = gen.cell_to_world(c2) + Vector3(wd.x, 0, wd.y) * cs * 0.32
		var xf3 := Transform3D(Basis().rotated(Vector3.UP, atan2(-wd.x, -wd.y)), pp)
		Props.add_xf(dun, "orchard_post", xf3)
		dun._collide("orchard_post", xf3, 0.25, 2.0)
		posts += 1

## Is p at least `margin` cells inside the walkable area?
func _interior(p: Vector3, margin: int) -> bool:
	var c: Vector2i = dun.gen.world_to_cell(p)
	for dy in range(-margin, margin + 1):
		for dx in range(-margin, margin + 1):
			if not dun.gen.is_floor(c.x + dx, c.y + dy): return false
	return true

# ================================================================== the Drowned Mill
func _mill() -> void:
	var gen = dun.gen
	var cs: float = DungeonGen.CELL
	# the flood sheet (gameplay level arrives through set_water_level; it starts at whatever the rules hold)
	var W: float = gen.w * cs; var H: float = gen.h * cs
	water = MeshInstance3D.new(); water.name = "Flood"
	var pm := PlaneMesh.new(); pm.size = Vector2(W + 24.0, H + 24.0)
	water.mesh = pm
	water_mat = Props.shader_mat("res://shaders/world_flood.gdshader", {
		"mask_tex": dun.ground_mat.get_shader_parameter("mask_tex"), "mask_rect": Vector4(0, 0, W, H), "depth": 0.0})
	water.material_override = water_mat
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.extra_cull_margin = 4.0
	add_child(water)
	water.position = Vector3(W / 2.0, 0.02, H / 2.0)
	var wy: float = float(dun.get("water_y")) if dun.get("water_y") != null else 0.0
	_apply_level(maxf(wy, 0.06))
	# wheels: the great wheel in the boss hall, lesser wheels in a few rooms, each half sunk against a wall
	var placed := 0
	var rooms: Array = gen.rooms.duplicate()
	rooms.sort_custom(func(a, b): return a.r > b.r)
	for r in rooms:
		if r.role == "boss":
			_wheel_in(r, 1.45, 0.32)
	for r in rooms:
		if placed >= Props.qv(2, 3, 4) or r.role in ["start", "boss"]: continue
		if _wheel_in(r, 1.0, 0.5): placed += 1
	# races: timber flumes on trestles along the walls, spilling into the flood
	var fl := 0
	for r in rooms:
		if fl >= Props.qv(2, 3, 4) or r.role in ["start", "boss"]: continue
		if _flume_in(r): fl += 1
	# hoist chains from the ceiling and a sluice gate set into the walls of a few rooms
	for r in gen.rooms:
		if r.role == "start": continue
		for k in (2 if r.r >= 5 else 1):
			if _rng.randf() < 0.55:
				var cp: Vector3 = gen.cell_to_world(gen.random_floor_in(r, 1)) + Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1))
				Props.add(dun, "mill_chain", Vector3(cp.x, 4.95, cp.z), _rng.randf() * TAU, _rng.randf_range(0.8, 1.15), false)
	# timber landings over the woodslogic colliders
	_dress_landings()

## A mill wheel half sunk against one wall of room r, axle into the wall; collider on the part that stands in the room.
func _wheel_in(r: Dictionary, s: float, speed: float) -> bool:
	var gen = dun.gen
	var cs: float = DungeonGen.CELL
	for t in 30:
		var c = gen.random_floor_in(r, 0)
		var wd: Vector2i = dun._near_wall_dir(c.x, c.y)
		if wd == Vector2i.ZERO: continue
		# need a straight run of wall either side so the wheel doesn't poke through a corner
		var side := Vector2i(wd.y, wd.x)
		if not (gen.is_floor(c.x + side.x, c.y + side.y) and gen.is_floor(c.x - side.x, c.y - side.y)): continue
		if gen.is_floor(c.x + side.x + wd.x, c.y + side.y + wd.y) or gen.is_floor(c.x - side.x + wd.x, c.y - side.y + wd.y): continue
		var p: Vector3 = gen.cell_to_world(c) + Vector3(wd.x, 0, wd.y) * (cs * 0.5 - 0.75 * s)
		if p.distance_to(dun.boss_room_center) < 7.0 and r.role != "boss": continue
		var piv := Node3D.new(); piv.name = "Wheel"
		add_child(piv)
		piv.position = p + Vector3(0, 1.85 * s, 0)
		piv.rotation.y = atan2(-float(wd.y), float(wd.x))   # local X (the axle) points into the wall
		var w := Props.add(piv, "town_mill_wheel", Vector3.ZERO, 0.0, s, true)
		if w == null:
			piv.queue_free()
			return false
		wheels.append([w, speed * (1.0 if _rng.randf() < 0.5 else -1.0)])
		# a sheet of water spilling off the top of the wheel into the flood
		_fall(piv, Vector3(0.0, 2.2 * s, 2.6 * s), 1.0 * s, 4.0 * s, PI * 0.5)
		var xf := Transform3D(Basis().rotated(Vector3.UP, piv.rotation.y), p)
		dun._collide("town_mill_wheel", xf.scaled_local(Vector3(s, s, s)), 0.75, 1.5)
		return true
	return false

## A flume on trestles along a wall, with running water in it and a spill at one end.
func _flume_in(r: Dictionary) -> bool:
	var gen = dun.gen
	var cs: float = DungeonGen.CELL
	for t in 20:
		var c = gen.random_floor_in(r, 0)
		var wd: Vector2i = dun._near_wall_dir(c.x, c.y)
		if wd == Vector2i.ZERO: continue
		var along := Vector2i(wd.y, wd.x)
		if not (gen.is_floor(c.x + along.x, c.y + along.y) and gen.is_floor(c.x - along.x, c.y - along.y)): continue
		var p: Vector3 = gen.cell_to_world(c) + Vector3(wd.x, 0, wd.y) * (cs * 0.5 - 0.55)
		var yaw := atan2(-float(along.y), float(along.x))
		var piv := Node3D.new(); piv.name = "Flume"
		add_child(piv)
		piv.position = p; piv.rotation.y = yaw
		Props.add(piv, "flume", Vector3.ZERO, 0.0, 1.0, true)
		# running water in the trough
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new(); qm.size = Vector2(0.8, 4.0); qm.orientation = PlaneMesh.FACE_Y
		q.mesh = qm
		var m := Props.shader_mat("res://shaders/world_fall.gdshader", {"speed": 0.7, "alpha_mul": 0.9, "col": Color(0.42, 0.5, 0.48)})
		q.material_override = m
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piv.add_child(q)
		q.position = Vector3(0, 1.36, 0); q.rotation.y = PI * 0.5
		# and the spill off the end
		_fall(piv, Vector3(2.02, 1.35, 0), 0.8, 1.35, PI * 0.5)
		var xf := Transform3D(Basis().rotated(Vector3.UP, yaw), p)
		dun._collide("flume", xf, 0.9, 1.4)
		return true
	return false

## A falling sheet of water: top at `top` (local to parent), width w, height h, facing yaw.
func _fall(parent: Node3D, top: Vector3, w: float, h: float, yaw: float) -> void:
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new(); qm.size = Vector2(w, h)
	q.mesh = qm
	q.material_override = Props.shader_mat("res://shaders/world_fall.gdshader", {"speed": 1.4, "alpha_mul": 0.75})
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(q)
	q.position = top - Vector3(0, h * 0.5, 0)
	q.rotation.y = yaw

func _dress_landings() -> void:
	var ls = dun.get("landings")
	if not (ls is Array): return
	for l in ls:
		var body = l.get("body")
		if not is_instance_valid(body): continue
		var ph = body.get_node_or_null("LandingVis")
		if ph: ph.queue_free()
		Props.add(body, "landing", Vector3.ZERO, _rng.randf_range(-0.04, 0.04) + PI * 0.5 * (_rng.randi() % 4), 1.0, true)

# ------------------------------------------------------------------ water level (the visual half of Rising Water)
## Tween the flood to y over dur seconds. Surges throw spray at the walls near the player.
func set_level(y: float, dur: float = 2.0) -> void:
	if water == null: return
	if _tw and _tw.is_valid(): _tw.kill()
	var rising := y > level + 0.05
	churn = 1.0 if rising else 0.35
	_tw = create_tween()
	_tw.tween_method(_apply_level, level, maxf(y, 0.04), maxf(dur, 0.05)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tw.tween_property(self, "churn", 0.0, 2.5)
	if rising:
		Sfx.play("splash", -2.0)
		_splash_t = dur

func _apply_level(y: float) -> void:
	level = y
	mark = maxf(mark, y)
	if water:
		water.position.y = y
		water_mat.set_shader_parameter("depth", y)
	Props.set_flood(y, mark, true)

func surface_at(_xz: Vector3) -> float:
	return level

func _process(dt: float) -> void:
	if water_mat: water_mat.set_shader_parameter("churn", churn)
	for w in wheels:
		var n: Node3D = w[0]
		if is_instance_valid(n): n.rotation.x += w[1] * (1.0 + churn * 1.5) * dt
	# the nearest wheel groans on its axle now and then (more often while the flood is moving)
	_groan_t -= dt * (1.0 + churn * 2.0)
	if _groan_t <= 0.0 and not wheels.is_empty():
		_groan_t = _rng.randf_range(9.0, 16.0)
		var pl = Game.player
		if is_instance_valid(pl):
			var best: Node3D = null; var bd := 30.0
			for w in wheels:
				if is_instance_valid(w[0]):
					var dd: float = w[0].global_position.distance_to(pl.global_position)
					if dd < bd: bd = dd; best = w[0]
			if best: Sfx.play_id_at("mill_creak", best.global_position, -4.0)
	# while the water climbs, spray breaks against the walls round the player
	if _splash_t > 0.0:
		_splash_t -= dt
		var p = Game.player
		if is_instance_valid(p) and _rng.randf() < dt * 3.0:
			var a := _rng.randf() * TAU
			Fx.splash(Vector3(p.global_position.x + cos(a) * 5.0, level, p.global_position.z + sin(a) * 5.0), 0.8)

func _exit_tree() -> void:
	if kind == "mill": Props.set_flood(0.0, 0.0, false)
