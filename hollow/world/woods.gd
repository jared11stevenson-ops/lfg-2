class_name Woods
extends Node
## v0.8 Deeper Woods gameplay that lives beside a Dungeon (woodslogic): Grasp patches and hand-fruit (The Orchard of Hands),
## Rising Water with landings and sluice levers (The Drowned Mill), and the six new road modifiers
## (rain, harvest_moon, hungry_ground, short_night, echoes, pilgrims). Visuals go through Fx/Dungeon hooks woodsart provides.

const WADE := 0.3          # water above the feet: wading (slower)
const DEEP := 0.85         # water above the waist: no dodging, spirit drains
const LANDING_TOP := 0.62  # landings ("raised walkways") lift you this far out of the water

var dun                    # the Dungeon
var rng := RandomNumberGenerator.new()
var mods: Array = []

# ---- grasp (orchard + Hungry Ground)
var gcfg := {"radius": 2.2, "delay": 1.0, "root": 1.5, "rearm": 4.5, "dmg": 0.5}
var patches: Array = []    # {pos, r, root, state: armed|charging|holding|rest, t, node, tele, life}
var grasp_seen := false
var grasps := 0            # times the player was rooted (tests / balance log)
var escapes := 0           # times a dodge broke a grasp

# ---- hand-fruit
var fruits: Array = []     # {pos, node}
var fruit_good := 0.7

# ---- water (mill)
var water_on := false
var wcfg := {}
var steps: Array = [0.0]
var step := 0              # current gameplay step
var water_y := 0.0         # gameplay height (mirrored to dun.water_y)
var water_goal := 0.0
var water_rate := 0.3
var rain_step := 0
var drain_t := 0.0         # a sluice holds the water down this long
var boss_floor := -1       # the Millwife's flood: the water is at least this step
var warn_t := -1.0
var warn_to := -1
var p_state := 0           # player's water state: 0 dry, 1 wading, 2 deep
var deep_seen := false
var landings: Array = []   # {pos, top, half, base, body}
var sluices: Array = []    # {it, cd}
var sluice_uses := 0

# ---- modifiers
var elite_mult := 1.0
var echo_chance := 0.0
var extract_bonus := 0.0
var pilgrim: Enemy = null
var pilgrim_following := false
var pilgrim_lost := false
var shades := 0

func setup(d) -> void:
	dun = d
	rng.seed = int(d.road.seed) ^ 0x5eed
	mods = d.road.get("mods", [])
	var b: Dictionary = d.biome
	var run: Dictionary = Game.run
	for m in mods:
		var md: Dictionary = Data.mods.road.get(m, {})
		if md.has("elite"): elite_mult *= float(md.elite)
		if md.has("echo"): echo_chance = maxf(echo_chance, float(md.echo))
		if md.has("dread_rate"): run["dread_rate"] = float(md.dread_rate)
		if md.has("extract_bonus"): extract_bonus += float(md.extract_bonus)
		if md.has("water"): rain_step += int(md.water)
	# grasp patches: the orchard always, Hungry Ground everywhere (x3)
	var gmult := 1.0
	for m in mods: gmult *= float(Data.mods.road.get(m, {}).get("grasp", 1.0))
	if b.has("grasp"): gcfg.merge(b.grasp, true)
	var n_patch := int(b.get("grasp", {}).get("patches", 0))
	if gmult > 1.0: n_patch = maxi(n_patch, 4) * int(gmult)
	if n_patch > 0: _place_patches(n_patch)
	if b.has("fruit"):
		fruit_good = float(b.fruit.get("good", 0.7))
		_place_fruit(int(b.fruit.get("count", 6)))
	if b.has("water"):
		water_on = true
		wcfg = b.water
		steps = wcfg.get("steps", [0.12, 0.5, 0.75, 1.1])
		_place_landings(int(wcfg.get("landings", 4)))
		step = _wanted_step()
		water_y = float(steps[step]); water_goal = water_y
		_push_water(0.0)
	if "pilgrims" in mods: _place_pilgrim()

# ------------------------------------------------------------------ helpers
func _rooms_for_features(exclude_boss := true) -> Array:
	var out: Array = []
	for r in dun.gen.rooms:
		if r.role == "start" or (exclude_boss and r.role == "boss"): continue
		out.append(r)
	return out

func _fx(fn: String, args: Array):
	var s: Script = Fx
	if s.has_method(fn): return s.callv(fn, args)
	return null

func _hit(amount_mult: float, type := "phys") -> Dictionary:
	var d: float = 10.0 * Data.dmg_scale(dun.area_lvl) * amount_mult * float(Game.run.get("edmg", 1.0))
	return {"dmg": {type: d}, "src": null, "status": {}, "tags": ["enemy", "env"]}

# ------------------------------------------------------------------ grasp
func _place_patches(n: int) -> void:
	var rooms = _rooms_for_features()
	if rooms.is_empty(): return
	for i in n:
		var rm = rooms[rng.randi() % rooms.size()]
		var pos: Vector3 = dun.gen.cell_to_world(dun.gen.random_floor_in(rm, 2))
		pos = dun.clamp_to_floor(pos + Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-2, 2)))
		add_patch(pos, float(gcfg.radius), float(gcfg.root), -1.0)

## A patch of grasping soil. life < 0: permanent (re-arms after each grab); otherwise it withers after `life` seconds.
func add_patch(pos: Vector3, r: float, root: float, life: float = -1.0) -> Dictionary:
	pos.y = 0.0
	var node = _fx("grasp_patch", [pos, r, life])
	if node == null: node = _patch_placeholder(pos, r)
	var p := {"pos": pos, "r": r, "root": root, "state": "armed", "t": 0.0, "node": node, "tele": null, "life": life}
	patches.append(p)
	return p

func _patch_placeholder(pos: Vector3, r: float) -> Node3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = r; cm.bottom_radius = r; cm.height = 0.02; cm.radial_segments = 24
	mi.mesh = cm
	mi.material_override = Models.mat(Color(0.82, 0.74, 0.6, 0.38), 0.9, 0.35, 0.38)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dun.add_child(mi)
	mi.global_position = pos + Vector3(0, 0.03, 0)
	return mi

func _tick_patches(dt: float) -> void:
	var p: Player = dun.player
	if not is_instance_valid(p): return
	var pp := p.global_position
	var dead: Array = []
	for g in patches:
		if g.life > 0.0:
			g.life -= dt
			if g.life <= 0.0 and g.state != "holding":
				dead.append(g); continue
		var inside: bool = p.alive and Vector2(pp.x - g.pos.x, pp.z - g.pos.z).length() < g.r and pp.y < 0.4
		match g.state:
			"armed":
				if inside and p.dodge_t <= 0.0:
					g.state = "charging"; g.t = 0.0
					g.tele = Fx.telegraph_circle(g.pos, g.r, float(gcfg.delay), Color(0.95, 0.85, 0.55))
					Sfx.play_at("grasp", g.pos, -8, 1.2)
					Fx.burst(g.pos + Vector3(0, 0.2, 0), Color(0.85, 0.78, 0.62), 8, 2.0, 0.4)
					if not grasp_seen:
						grasp_seen = true
						Game.msg("Hands stir under you. Move or dodge out!", Color(0.95, 0.85, 0.6))
			"charging":
				if not inside:
					g.state = "armed"; g.t = 0.0
					if is_instance_valid(g.tele): g.tele.queue_free()
				else:
					g.t += dt
					if g.t >= float(gcfg.delay):
						_grab(g, p)
			"holding":
				g.t -= dt
				if p.dodge_t > 0.0 and p.statuses.has("bind"):
					p.clear_status("bind")
					escapes += 1
					Game.msg("You tear free.", Color(0.9, 0.9, 0.75))
					g.state = "rest"; g.t = float(gcfg.rearm)
				elif g.t <= 0.0:
					g.state = "rest"; g.t = float(gcfg.rearm)
			"rest":
				g.t -= dt
				if g.t <= 0.0: g.state = "armed"
	for g in dead:
		patches.erase(g)
		if is_instance_valid(g.node): g.node.queue_free()
		if is_instance_valid(g.tele): g.tele.queue_free()

func _grab(g: Dictionary, p: Player) -> void:
	g.state = "holding"; g.t = float(g.root)
	if p.invuln > 0.0:
		g.state = "rest"; g.t = 1.0; return
	if not Enemy.root_ok(p):   # just tore free of another grip: the hands miss this time
		g.state = "rest"; g.t = 1.5; return
	grasps += 1
	Enemy.root(p, float(g.root), null)
	p.take_hit(_hit(float(gcfg.get("dmg", 0.5))))
	hand_burst(g.pos)
	Sfx.play_at("grasp", g.pos, -2)
	Fx.ring(g.pos, g.r, Color(0.95, 0.85, 0.6), 0.35)

func hand_burst(pos: Vector3) -> void:
	if (Fx as Script).has_method("hand_burst"): _fx("hand_burst", [pos])
	else: Fx.burst(pos + Vector3(0, 0.4, 0), Color(0.9, 0.85, 0.72), 18, 4.0, 0.5)

func in_patch(pos: Vector3) -> Dictionary:
	for g in patches:
		if Vector2(pos.x - g.pos.x, pos.z - g.pos.z).length() < g.r: return g
	return {}

# ------------------------------------------------------------------ hand-fruit
func _place_fruit(n: int) -> void:
	var rooms = _rooms_for_features()
	if rooms.is_empty(): return
	for i in n:
		var rm = rooms[rng.randi() % rooms.size()]
		var pos: Vector3 = dun.clamp_to_floor(dun.gen.cell_to_world(dun.gen.random_floor_in(rm, 1)))
		var nd := Node3D.new(); nd.name = "HandFruit"
		dun.add_child(nd)
		nd.global_position = pos
		if ResourceLoader.exists("res://art/props/hand_fruit.glb"):
			Props.add(nd, "hand_fruit", Vector3.ZERO, rng.randf() * TAU, 1.0, false)
		else:
			for k in 3:
				Models.part(nd, "sphere", Vector3(0.2, 0.17, 0.2), Vector3(cos(k * 2.1) * 0.16, 0.1, sin(k * 2.1) * 0.16), Color(0.92, 0.86, 0.74), {"emit": 0.5, "noshadow": true})
		fruits.append({"pos": pos, "node": nd})

func _tick_fruit() -> void:
	var p: Player = dun.player
	if not is_instance_valid(p) or not p.alive: return
	for f in fruits.duplicate():
		if Vector2(p.global_position.x - f.pos.x, p.global_position.z - f.pos.z).length() < 1.3:
			fruits.erase(f)
			if is_instance_valid(f.node): f.node.queue_free()
			eat_fruit(p, rng.randf() < fruit_good)

## Picking up a hand-fruit: mostly a short blessing, sometimes a curse. Returns the effect id.
func eat_fruit(p: Player, good: bool) -> String:
	var id := ""
	Sfx.play("pickup_orb", -4, 0.8)
	if good:
		match rng.randi() % 3:
			0:
				id = "warm_hand"
				p.add_buff("warm_hand", 25.0, [["dmg", "more", 25.0]], [], Color(1, 0.8, 0.5))
				Game.msg("Warm Hand: +25% damage for a while.", Color(1, 0.85, 0.55))
			1:
				id = "open_hand"
				p.heal(p.max_hp * 0.3); p.spirit = minf(p.max_spirit, p.spirit + p.max_spirit * 0.3)
				Game.msg("Open Hand: it lets go of something. You feel mended.", Color(0.7, 1, 0.7))
			_:
				id = "quick_hand"
				p.add_buff("quick_hand", 20.0, [["move", "inc", 20.0]], [], Color(0.8, 1, 0.8))
				Game.msg("Quick Hand: +20% movement for a while.", Color(0.8, 1, 0.8))
	else:
		if rng.randf() < 0.5:
			id = "cold_hand"
			p.add_buff("cold_hand", 12.0, [["move", "inc", -20.0]], [], Color(0.6, 0.7, 0.9))
			Game.msg("Cold Hand: it won't let go of your wrist. Slower for a while.", Color(0.7, 0.75, 1))
		else:
			id = "seed"
			var e: Enemy = dun.spawn_creature("grasper", p.global_position + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3)), dun.area_lvl)
			if e: e.aware = true; e.target = p
			Game.msg("The fruit opens. Something under the soil wants the rest of you.", Color(1, 0.6, 0.5))
	return id

# ------------------------------------------------------------------ water
func _place_landings(n: int) -> void:
	var rooms: Array = []
	for r in dun.gen.rooms:   # rooms with nothing set at the centre (shrines, cages, elites and quest marks stay clear)
		if r.role in ["fight", "ambush"]: rooms.append(r)
	if rooms.is_empty(): rooms = _rooms_for_features()
	# spread them out: sort by distance from start and take an even spread
	var sc: Vector3 = dun.gen.cell_to_world(dun.gen.rooms[dun.gen.start_room].c)
	rooms.sort_custom(func(a, b): return dun.gen.cell_to_world(a.c).distance_to(sc) < dun.gen.cell_to_world(b.c).distance_to(sc))
	var take := mini(n, rooms.size())
	for i in take:
		var rm = rooms[int(float(i) / maxf(1.0, take) * rooms.size())]
		add_landing(dun.gen.cell_to_world(rm.c) + Vector3(2.5, 0, -2.5), true)
	# the boss room: three landings ringed round the arena, each with a sluice
	if dun.boss_room_center != Vector3.ZERO:
		for k in 3:
			var ang := TAU * k / 3.0 + 0.6
			add_landing(dun.boss_room_center + Vector3(cos(ang), 0, sin(ang)) * 6.5, true)

## A raised stone landing: a walkable frustum (top LANDING_TOP m), with a sluice lever on top.
func add_landing(pos: Vector3, with_sluice: bool) -> Dictionary:
	pos = dun.clamp_to_floor(pos); pos.y = 0.0
	var top := LANDING_TOP; var half := 1.6; var base := 3.3
	var body := StaticBody3D.new()
	body.name = "Landing"
	body.collision_layer = 16; body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shp := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	for s in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		pts.append(Vector3(s.x * base, 0.0, s.y * base))
		pts.append(Vector3(s.x * half, top, s.y * half))
	shp.points = pts
	cs.shape = shp
	body.add_child(cs)
	dun.add_child(body)
	body.global_position = pos
	# placeholder stone (woodsart replaces the child named LandingVis)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b0 = [Vector3(-base, 0, -base), Vector3(base, 0, -base), Vector3(base, 0, base), Vector3(-base, 0, base)]
	var t0 = [Vector3(-half, top, -half), Vector3(half, top, -half), Vector3(half, top, half), Vector3(-half, top, half)]
	for i in 4:
		var j := (i + 1) % 4
		for v in [b0[i], t0[j], t0[i], b0[i], b0[j], t0[j]]: st.add_vertex(v)
	for v in [t0[0], t0[2], t0[1], t0[0], t0[3], t0[2]]: st.add_vertex(v)
	st.generate_normals()
	var vis := MeshInstance3D.new(); vis.name = "LandingVis"
	vis.mesh = st.commit()
	vis.material_override = Models.mat(Color(0.36, 0.37, 0.35), 0.9)
	body.add_child(vis)
	var l := {"pos": pos, "top": top, "half": half, "base": base, "body": body}
	landings.append(l)
	if "landings" in dun: dun.landings.append(l)
	if with_sluice: add_sluice(pos + Vector3(0, top, 0))
	return l

func add_sluice(pos: Vector3) -> Interactable:
	var it: Interactable = Interactable.new().setup("sluice", pos, {})
	it.prompt = "Throw the Sluice"
	it.radius = 3.4   # reachable from the top of the landing and its upper slope
	if ResourceLoader.exists("res://art/props/sluice_lever.glb"):
		Props.add(it, "sluice_lever", Vector3.ZERO, 0.0)
		if ResourceLoader.exists("res://art/props/sluice_lever_arm.glb"):
			var arm = Props.add(it, "sluice_lever_arm", Vector3(0, 1.1, 0), 0.0)
			arm.rotation.x = -0.6
			it.set_meta("arm", arm)
	else:
		Models.part(it, "box", Vector3(0.35, 0.9, 0.35), Vector3(0, 0.45, 0), Color(0.3, 0.27, 0.22))
		Models.part(it, "box", Vector3(0.07, 0.7, 0.07), Vector3(0, 1.1, 0.15), Color(0.7, 0.2, 0.15), {"rot": Vector3(0.5, 0, 0), "emit": 0.8})
	sluices.append({"it": it, "cd": 0.0})
	if "markers" in dun: dun.markers.append({"pos": pos, "kind": "sluice"})
	return it

func use_sluice(it: Interactable) -> bool:
	for s in sluices:
		if s.it != it: continue
		if s.cd > 0.0: return false
		s.cd = float(wcfg.get("sluice_cd", 35.0))
		it.mark_used()
		_swing_arm(it, 0.6)
		drain_t = float(wcfg.get("sluice_drain", 40.0))
		sluice_uses += 1
		Sfx.play("sluice")
		Fx.ring(it.global_position, 4.0, Color(0.6, 0.85, 1.0), 0.6)
		Game.msg("The sluice gate grinds open. The water falls away — for now.", Color(0.7, 0.9, 1))
		var b = dun.boss
		if b and is_instance_valid(b) and b.alive and b.active and b.has_method("on_sluice"): b.on_sluice()
		_update_step(true)
		return true
	return false

func _swing_arm(it: Interactable, to: float) -> void:
	var arm = it.get_meta("arm") if it.has_meta("arm") else null
	if arm and is_instance_valid(arm):
		var tw = arm.create_tween()
		tw.tween_property(arm, "rotation:x", to, 0.45).set_trans(Tween.TRANS_BACK)

func _wanted_step() -> int:
	var dread: float = float(Game.run.get("dread", 0.0))
	var th: Array = wcfg.get("dread", [0, 28, 58, 88])
	var s := 0
	for i in th.size():
		if dread >= float(th[i]): s = i
	s = mini(s + rain_step, steps.size() - 1)
	if boss_floor >= 0: s = maxi(s, boss_floor)
	if drain_t > 0.0: s = maxi(0, s - 2)
	return clampi(s, 0, steps.size() - 1)

## Re-evaluates the level. Rises are warned (wcfg.warn seconds) before they start; falls start at once.
func _update_step(force := false) -> void:
	var want := _wanted_step()
	if want == step:
		warn_t = -1.0; return
	if want < step:
		warn_t = -1.0
		_set_step(want)
		return
	if warn_t < 0.0 or warn_to != want:
		warn_to = want
		warn_t = 0.0 if force else float(wcfg.get("warn", 3.0))
		if warn_t > 0.0:
			Game.msg("The water is rising...", Color(0.6, 0.85, 1.0))
			Sfx.play("wheel_groan", -4)

func _set_step(s: int) -> void:
	step = s
	water_goal = float(steps[s])
	var rise := float(wcfg.get("rise", 3.0))
	water_rate = absf(water_goal - water_y) / maxf(rise, 0.1)
	_push_water(rise)
	if s >= steps.size() - 1: Game.msg("The flood is above your waist. Get onto a landing or throw a sluice!", Color(0.5, 0.8, 1.0))

func _push_water(dur: float) -> void:
	if "water_y" in dun: dun.water_y = water_y
	if dun.has_method("set_water_level"): dun.set_water_level(water_goal, dur)

## Instantly sets the level (tests and the boss flood): step index.
func force_step(s: int) -> void:
	_set_step(clampi(s, 0, steps.size() - 1))
	water_y = water_goal
	if "water_y" in dun: dun.water_y = water_y

func depth_at(pos: Vector3) -> float:
	if not water_on: return 0.0
	return water_y - pos.y

## The Millwife: the water is at least `s` (and re-evaluated at once).
func boss_flood(s: int) -> void:
	if not water_on: return
	boss_floor = clampi(s, 0, steps.size() - 1)
	_update_step(true)

func _tick_water(dt: float) -> void:
	drain_t = maxf(0.0, drain_t - dt)
	for s in sluices:
		if s.cd > 0.0:
			s.cd -= dt
			if s.cd <= 0.0 and is_instance_valid(s.it):
				s.it.used = false; s.it.prompt = "Throw the Sluice"
				_swing_arm(s.it, -0.6)
				if s.it._light: s.it._light.light_energy = 1.0
	if Engine.get_physics_frames() % 15 == 0: _update_step()
	if warn_t >= 0.0:
		warn_t -= dt
		if warn_t < 0.0 and warn_to > step: _set_step(warn_to)
	if water_y != water_goal:
		water_y = move_toward(water_y, water_goal, maxf(water_rate, 0.05) * dt)
		if "water_y" in dun: dun.water_y = water_y
	_water_player(dt)
	if Engine.get_physics_frames() % 10 == 0: _water_enemies()

func _water_player(dt: float) -> void:
	var p: Player = dun.player
	if not is_instance_valid(p) or not p.alive: return
	var dep := depth_at(p.global_position)
	var st := 2 if dep >= DEEP else (1 if dep >= WADE else 0)
	if st != p_state:
		p_state = st
		p.buffs = p.buffs.filter(func(b): return b.id != "water")
		if st == 1: p.buffs.append({"id": "water", "t": 9999.0, "dur": 9999.0, "mods": [["move", "inc", -25.0]], "flags": [], "color": Color(0.6, 0.8, 1.0)})
		elif st == 2: p.buffs.append({"id": "water", "t": 9999.0, "dur": 9999.0, "mods": [["move", "inc", -45.0]], "flags": [], "color": Color(0.4, 0.6, 1.0)})
		p.recalc()
		if st >= 1: Sfx.play_at("splash", p.global_position, -6)
		if st == 2 and not deep_seen:
			deep_seen = true
			Game.msg("Deep water: you can't dodge, and it drains your spirit. Climb a landing or throw a sluice.", Color(0.6, 0.85, 1.0))
	if st == 2:
		p.dodge_cd = maxf(p.dodge_cd, 0.12)
		p.spirit = maxf(0.0, p.spirit - 6.0 * dt)
		if p.spirit <= 0.0 and Engine.get_physics_frames() % 30 == 0:
			p.take_hit({"dmg": {"phys": p.max_hp * 0.02}, "src": null, "status": {}, "tags": ["enemy", "env"], "is_dot": true})

func _water_enemies() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if not (e is Enemy) or not e.alive: continue
		var dep := depth_at(e.global_position)
		if "aquatic" in e.tags:
			e.water_mult = float(e.def.get("water_speed", 1.0)) if dep >= WADE else 1.0
		elif "flying" in e.tags or e is Boss:
			e.water_mult = 1.0
		else:
			e.water_mult = 0.55 if dep >= DEEP else (0.75 if dep >= WADE else 1.0)

func nearest_landing(pos: Vector3) -> Dictionary:
	var best := {}; var bd := 1e9
	for l in landings:
		var d: float = Vector2(pos.x - l.pos.x, pos.z - l.pos.z).length()
		if d < bd: bd = d; best = l
	return best

func nearest_ready_sluice(pos: Vector3) -> Interactable:
	var best: Interactable = null; var bd := 1e9
	for s in sluices:
		if s.cd > 0.0 or not is_instance_valid(s.it): continue
		var d: float = pos.distance_to(s.it.global_position)
		if d < bd: bd = d; best = s.it
	return best

# ------------------------------------------------------------------ modifiers
func on_enemy_killed(e: Enemy) -> void:
	if pilgrim != null and e == pilgrim: return
	if echo_chance <= 0.0 or e.team != "enemy" or e is Boss or e.has_meta("shade"): return
	if e.cid in ["blood_coffin", "tallyman", "mimic", "pilgrim"] or e.life_time > 0.0: return
	if rng.randf() >= echo_chance: return
	var cid: String = e.cid; var pos: Vector3 = e.global_position; var lvl: int = e.level
	var wr = weakref(self)
	get_tree().create_timer(1.4).timeout.connect(func():
		var me = wr.get_ref()
		if me == null or not is_instance_valid(me.dun) or me.dun.finished: return
		me.spawn_shade(cid, pos, lvl))

func spawn_shade(cid: String, pos: Vector3, lvl: int) -> Enemy:
	var d: Dictionary = Data.creatures[cid].duplicate(true)
	d.model = (d.get("model", {}) as Dictionary).duplicate(true)
	d.model["ghost"] = true
	if not d.model.has("id"): d.model["id"] = cid
	d["lootw"] = 0; d["revive"] = 0.0; d["xp"] = float(d.get("xp", 5)) * 0.5
	d["name"] = "Shade of " + str(d.get("name", cid))
	var s := Enemy.new()
	dun.add_child(s)
	s.setup(cid, lvl, "enemy", dun.clamp_to_floor(pos), {"def": d, "hp_mult": 0.45})
	dun._collide_with_props(s)
	s.set_meta("shade", true)
	s.aware = true; s.target = dun.player
	shades += 1
	Fx.burst(pos + Vector3(0, 1, 0), Color(0.6, 0.75, 1.0), 16, 3.0, 0.6)
	Sfx.play_at("void", pos, -6, 0.7)
	return s

func _place_pilgrim() -> void:
	var rooms = _rooms_for_features()
	if rooms.is_empty(): return
	var sc: Vector3 = dun.gen.cell_to_world(dun.gen.rooms[dun.gen.start_room].c)
	rooms.sort_custom(func(a, b): return dun.gen.cell_to_world(a.c).distance_to(sc) < dun.gen.cell_to_world(b.c).distance_to(sc))
	var rm = rooms[int(rooms.size() * 0.4)]
	var pos: Vector3 = dun.gen.cell_to_world(rm.c)
	pilgrim = dun.spawn_creature("pilgrim", pos, dun.area_lvl, "player")
	pilgrim.regen_pct = 0.01
	pilgrim.home = pos
	if "markers" in dun: dun.markers.append({"pos": pos, "kind": "pilgrim"})

func _tick_pilgrim() -> void:
	if pilgrim == null: return
	if not is_instance_valid(pilgrim) or not pilgrim.alive:
		if not pilgrim_lost:
			pilgrim_lost = true
			Game.msg("The pilgrim has stopped walking.", Color(0.8, 0.6, 0.5))
		return
	var p: Player = dun.player
	if not pilgrim_following and is_instance_valid(p) and pilgrim.dist_to(p) < 4.5:
		pilgrim_following = true
		pilgrim.owner_actor = p
		Game.msg("The pilgrim falls in behind you. 'Are you walking home too?' Bring them to the waystone.", Color(0.95, 0.9, 0.7))

func pilgrim_safe() -> bool:
	return pilgrim != null and is_instance_valid(pilgrim) and pilgrim.alive and pilgrim_following and is_instance_valid(dun.player) and pilgrim.dist_to(dun.player) < 22.0

## Called by the Dungeon just before the run is settled.
func on_finish(ok: bool) -> void:
	if not ok: return
	var run: Dictionary = Game.run
	if extract_bonus > 0.0:
		run.silver = int(run.get("silver", 0) * (1.0 + extract_bonus)) + 20
		var it = Items.generate(dun.area_lvl + 1, rng, "rare", 0.0)
		if not it.is_empty() and Game.add_item(it): pass
		Game.msg("Home before the night ran out: more silver, and a rare find.", Color(1, 0.85, 0.5))
	if pilgrim_safe():
		run.silver = int(run.get("silver", 0)) + 40 + dun.area_lvl * 6
		var it2 = Items.generate(dun.area_lvl + 2, rng, "rare", 0.0)
		if not it2.is_empty(): Game.add_item(it2)
		Game.add_mats({"salt": 2, "cloth": 2})
		Game.msg("The pilgrim presses something into your hand at the waystone, and walks on down a road you can't see.", Color(0.95, 0.9, 0.7))
		run["pilgrim_home"] = true

# ------------------------------------------------------------------ frame
func _physics_process(dt: float) -> void:
	if dun == null or dun.finished or Game.run.is_empty(): return
	if not patches.is_empty(): _tick_patches(dt)
	if not fruits.is_empty() and Engine.get_physics_frames() % 6 == 0: _tick_fruit()
	if water_on: _tick_water(dt)
	if pilgrim != null and Engine.get_physics_frames() % 10 == 0: _tick_pilgrim()
