class_name Dungeon
extends Node3D
## A procedurally generated expedition: geometry, props, population, loot, dread, extraction.

var gen: DungeonGen
var biome: Dictionary
var road: Dictionary
var rng = RandomNumberGenerator.new()
var player: Player
var astar: AStarGrid2D
var explored = PackedByteArray()
var boss: Boss
var env: Environment
var exit_node: Interactable
var extract_t = -1.0
var elapsed = 0.0
var tier = 1
var area_lvl = 1
var hunter_spawned = false
var dead_t = -1.0
var finished = false
var markers: Array = []   # {pos, kind}
var boss_room_center = Vector3.ZERO
var base_fog = 0.03
var done_cb: Callable

func build(r: Dictionary) -> void:
	road = r
	biome = Data.biomes[r.biome]
	tier = r.tier
	area_lvl = Data.area_level(tier, Game.profile.cycle)
	Game.world = self
	Game.begin_run(r)
	rng.seed = r.seed
	gen = DungeonGen.new()
	gen.generate(biome, r.seed, 12 + mini(tier / 3, 3))
	explored.resize(gen.w * gen.h)
	explored.fill(0)
	_build_env()
	_build_geometry()
	_build_astar()
	_build_props()
	player = Player.new()
	add_child(player)
	player.global_position = gen.cell_to_world(gen.rooms[gen.start_room].c) + Vector3(2, 0.1, 2)
	player.yaw = 0.0
	_apply_road_mods()
	_populate()
	Sfx.start_drone(biome.drone / 55.0)
	Game.msg("%s — %s" % [r.name, biome.name], Color(0.9, 0.85, 0.7))
	Game.msg(biome.desc, Color(0.7, 0.7, 0.75))

func _apply_road_mods() -> void:
	var run = Game.run
	run.edmg = 1.0; run.espeed = 0.0
	for m in road.mods:
		var md = Data.mods.road[m]
		run.loot_bonus += md.get("loot", 0.0)
		if md.has("dmg"): run.edmg += md.dmg
		if md.has("fog"): base_fog *= md.fog
		if md.has("hunter"): run.dread = 55.0
	player.recalc()

# ------------------------------------------------------------------ environment & geometry
func _build_env() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.01, 0.015)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.html(biome.ambient).lightened(0.45)
	env.ambient_light_energy = biome.ambient_energy * 2.4
	base_fog = biome.fog_density * 0.7
	env.fog_enabled = true
	env.fog_light_color = Color.html(biome.fog)
	env.fog_density = base_fog
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.35; env.glow_hdr_threshold = 1.5; env.glow_bloom = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.85
	env.adjustment_contrast = 1.1
	var we = WorldEnvironment.new()
	we.environment = env
	add_child(we)

func _noise_tex(freq: float, seed_: int, normal: bool) -> NoiseTexture2D:
	var n = FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_CELLULAR if not normal else FastNoiseLite.TYPE_SIMPLEX
	n.frequency = freq
	n.seed = seed_
	var t = NoiseTexture2D.new()
	t.noise = n
	t.seamless = true
	t.width = 256; t.height = 256
	t.as_normal_map = normal
	t.bump_strength = 6.0
	return t

func _surface_mat(c: Color, seed_: int) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = c
	m.albedo_texture = _noise_tex(0.03, seed_, false)
	m.normal_enabled = true
	m.normal_texture = _noise_tex(0.05, seed_ + 3, true)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.18, 0.18, 0.18)
	m.roughness = 0.95
	return m

func _build_geometry() -> void:
	var cs = DungeonGen.CELL
	var W = gen.w * cs; var H = gen.h * cs
	# floor
	var fl = MeshInstance3D.new()
	var pm = PlaneMesh.new(); pm.size = Vector2(W, H)
	fl.mesh = pm
	fl.material_override = _surface_mat(Color.html(biome.floor), 11)
	fl.position = Vector3(W / 2, 0, H / 2)
	add_child(fl)
	# walls from boundary edges
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wh = 5.0 if gen.layout == "rooms" else 4.5
	var cave = gen.layout == "cave"
	for y in gen.h:
		for x in gen.w:
			if gen.grid[gen.idx(x, y)] == 0: continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx = x + d.x; var ny = y + d.y
				if gen.is_floor(nx, ny): continue
				# edge endpoints (a -> b), wall facing into floor cell (x,y)
				var a: Vector2; var b: Vector2; var nrm: Vector3
				if d == Vector2i(1, 0): a = Vector2(x + 1, y + 1); b = Vector2(x + 1, y); nrm = Vector3(-1, 0, 0)
				elif d == Vector2i(-1, 0): a = Vector2(x, y); b = Vector2(x, y + 1); nrm = Vector3(1, 0, 0)
				elif d == Vector2i(0, 1): a = Vector2(x, y + 1); b = Vector2(x + 1, y + 1); nrm = Vector3(0, 0, -1)
				else: a = Vector2(x + 1, y); b = Vector2(x, y); nrm = Vector3(0, 0, 1)
				var pa = _vert(a, cave) * cs; var pb = _vert(b, cave) * cs
				var ha = wh + (_hash2(a) * 1.5 if cave else 0.0); var hb = wh + (_hash2(b) * 1.5 if cave else 0.0)
				var v0 = Vector3(pa.x, 0, pa.y); var v1 = Vector3(pb.x, 0, pb.y)
				var v2 = Vector3(pb.x, hb, pb.y); var v3 = Vector3(pa.x, ha, pa.y)
				st.set_normal(nrm)
				for v in [v0, v1, v2, v0, v2, v3]:
					st.set_uv(Vector2(v.x, v.y) * 0.2); st.add_vertex(v)
	var wm = st.commit()
	var wi = MeshInstance3D.new()
	wi.mesh = wm
	wi.material_override = _surface_mat(Color.html(biome.wall).lightened(0.15), 23)
	wi.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	add_child(wi)
	var body = StaticBody3D.new()
	body.collision_layer = 1; body.collision_mask = 0
	var cshape = CollisionShape3D.new()
	cshape.shape = wm.create_trimesh_shape()
	body.add_child(cshape)
	add_child(body)
	# floor collision (flat)
	var fb = StaticBody3D.new()
	var fc = CollisionShape3D.new()
	var bs = BoxShape3D.new(); bs.size = Vector3(W, 1, H)
	fc.shape = bs; fc.position = Vector3(W / 2, -0.5, H / 2)
	fb.add_child(fc); add_child(fb)
	# wall cap so the void above walls is not visible: dark slab ring (cheap): one big dark plane at wall height
	var cap = MeshInstance3D.new()
	var cp = PlaneMesh.new(); cp.size = Vector2(W + 40, H + 40)
	cap.mesh = cp
	cap.position = Vector3(W / 2, wh + 0.1, H / 2)
	cap.material_override = Models.mat(Color(0.01, 0.01, 0.015), 1.0)
	cap.rotation.x = PI
	add_child(cap)

func _hash2(p: Vector2) -> float:
	return fposmod(sin(p.x * 12.9898 + p.y * 78.233) * 43758.5453, 1.0)

func _vert(p: Vector2, jitter: bool) -> Vector2:
	if not jitter: return p
	return p + Vector2(_hash2(p) - 0.5, _hash2(p + Vector2(7, 3)) - 0.5) * 0.7

func _build_astar() -> void:
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, gen.w, gen.h)
	astar.cell_size = Vector2(1, 1)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for y in gen.h:
		for x in gen.w:
			if not gen.is_floor(x, y): astar.set_point_solid(Vector2i(x, y), true)
			else:
				var near = false
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if not gen.is_floor(x + d.x, y + d.y): near = true
				if near: astar.set_point_weight_scale(Vector2i(x, y), 3.0)

func find_path(from: Vector3, to: Vector3) -> Array:
	var a = gen.world_to_cell(from); var b = gen.world_to_cell(to)
	if not gen.is_floor(a.x, a.y) or not gen.is_floor(b.x, b.y): return []
	var ids = astar.get_id_path(a, b)
	var out = []
	for i in range(1, ids.size()): out.append(gen.cell_to_world(ids[i]))
	return out

func path_dir() -> void:
	pass

func clamp_to_floor(p: Vector3) -> Vector3:
	var c = gen.world_to_cell(p)
	if gen.is_floor(c.x, c.y): return p
	for r in range(1, 8):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if gen.is_floor(c.x + dx, c.y + dy): return gen.cell_to_world(Vector2i(c.x + dx, c.y + dy))
	return p

# ------------------------------------------------------------------ props
func _multi(mesh: Mesh, mat: Material, xf: Array) -> void:
	if xf.is_empty(): return
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size(): mm.set_instance_transform(i, xf[i])
	var mi = MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	add_child(mi)

func _cyl(tr: float, br: float, h: float) -> CylinderMesh:
	var c = CylinderMesh.new(); c.top_radius = tr; c.bottom_radius = br; c.height = h; c.radial_segments = 7
	return c

func _build_props() -> void:
	var cs = DungeonGen.CELL
	var pr = RandomNumberGenerator.new(); pr.seed = road.seed + 99
	var trunks = []; var can1 = []; var can2 = []; var rocks = []; var bones = []; var slabs = []; var glowy = []
	var is_wood = biome.props.has("tree")
	for y in gen.h:
		for x in gen.w:
			var f = gen.is_floor(x, y)
			if not f:
				var near = false
				for dy in range(-2, 3):
					for dx in range(-2, 3):
						if gen.is_floor(x + dx, y + dy): near = true
				if near and is_wood and pr.randf() < 0.8:
					var s = pr.randf_range(1.1, 2.0)
					var pos = Vector3((x + pr.randf()) * cs, 0, (y + pr.randf()) * cs)
					var b = Basis().rotated(Vector3.UP, pr.randf() * TAU).scaled(Vector3(s, s * pr.randf_range(1.0, 1.5), s))
					trunks.append(Transform3D(b, pos + Vector3(0, 3.5 * s, 0)))
					can1.append(Transform3D(b, pos + Vector3(0, 6.2 * s, 0)))
					can2.append(Transform3D(b, pos + Vector3(0, 8.2 * s, 0)))
				elif near and not is_wood and pr.randf() < 0.07:
					var pos2 = Vector3((x + 0.5) * cs, 0, (y + 0.5) * cs)
					slabs.append(Transform3D(Basis().rotated(Vector3.UP, pr.randf() * TAU).scaled(Vector3(1, pr.randf_range(0.8, 1.6), 1)), pos2 + Vector3(0, 1.2, 0)))
			else:
				var r = pr.randf()
				var pos3 = Vector3((x + pr.randf()) * cs, 0, (y + pr.randf()) * cs)
				if r < 0.045:
					var s2 = pr.randf_range(0.3, 0.9)
					rocks.append(Transform3D(Basis().rotated(Vector3.UP, pr.randf() * TAU).scaled(Vector3(s2, s2 * 0.7, s2)), pos3 + Vector3(0, s2 * 0.3, 0)))
				elif r < 0.07:
					bones.append(Transform3D(Basis().rotated(Vector3.UP, pr.randf() * TAU), pos3 + Vector3(0, 0.08, 0)))
				elif r < 0.085 and biome.props.has("eye") or r < 0.085 and biome.props.has("sac"):
					glowy.append(Transform3D(Basis().scaled(Vector3.ONE * pr.randf_range(0.5, 1.2)), pos3 + Vector3(0, 0.3, 0)))
	var wall_col = Color.html(biome.wall)
	_multi(_cyl(0.18, 0.3, 7.0), Models.mat(Color(0.08, 0.06, 0.05)), trunks)
	var leaf = Color(0.04, 0.09, 0.05)
	var cone1 = CylinderMesh.new(); cone1.top_radius = 0.0; cone1.bottom_radius = 2.0; cone1.height = 4.0; cone1.radial_segments = 7
	var cone2 = CylinderMesh.new(); cone2.top_radius = 0.0; cone2.bottom_radius = 1.4; cone2.height = 3.2; cone2.radial_segments = 7
	_multi(cone1, Models.mat(leaf), can1)
	_multi(cone2, Models.mat(leaf.lightened(0.05)), can2)
	var sm = SphereMesh.new(); sm.radius = 0.6; sm.height = 1.0; sm.radial_segments = 6; sm.rings = 3
	_multi(sm, Models.mat(Color.html(biome.floor).lightened(0.12)), rocks)
	var bm = BoxMesh.new(); bm.size = Vector3(0.7, 0.08, 0.12)
	_multi(bm, Models.mat(Color(0.8, 0.78, 0.7)), bones)
	var slab = BoxMesh.new(); slab.size = Vector3(1.2, 2.4, 0.5)
	_multi(slab, Models.mat(wall_col.lightened(0.2)), slabs)
	var gm = SphereMesh.new(); gm.radius = 0.4; gm.height = 0.7; gm.radial_segments = 8; gm.rings = 4
	_multi(gm, Models.mat(Color(0.8, 0.3, 0.4), 0.3, 1.2), glowy)
	# braziers in rooms (the lit places)
	var lights = 0
	for r in gen.rooms:
		if r.role == "start": continue
		var n = 2 if r.role in ["boss", "shrine", "treasure"] else 1
		for i in n:
			if lights > 22: break
			lights += 1
			var c = gen.cell_to_world(gen.random_floor_in(r, 1))
			_brazier(c)
	# start light
	_brazier(gen.cell_to_world(gen.rooms[gen.start_room].c) + Vector3(-3, 0, 0))
	# pillars / statues with collision in rooms
	if gen.layout == "rooms" or biome.props.has("statue"):
		for r in gen.rooms:
			if r.role in ["start"]: continue
			for k in 3:
				var c2 = gen.random_floor_in(r, 2)
				var wp = gen.cell_to_world(c2)
				if r.role == "boss" and wp.distance_to(gen.cell_to_world(r.c)) < 5.0: continue
				_pillar(wp)

func _brazier(pos: Vector3) -> void:
	var n = Node3D.new()
	add_child(n)
	n.global_position = pos
	Models.part(n, "cyl", Vector3(0.5, 0.9, 0.5), Vector3(0, 0.45, 0), Color(0.15, 0.13, 0.12), {"top": 1.4})
	Models.part(n, "sphere", Vector3(0.4, 0.55, 0.4), Vector3(0, 1.1, 0), Color.html(biome.light), {"emit": 4.0, "noshadow": true})
	var l = OmniLight3D.new()
	l.light_color = Color.html(biome.light); l.light_energy = 1.6; l.omni_range = 11.0; l.position.y = 1.5; l.omni_attenuation = 1.2
	n.add_child(l)

func _pillar(pos: Vector3) -> void:
	var sb = StaticBody3D.new()
	sb.collision_layer = 1
	add_child(sb)
	sb.global_position = pos
	var cs = CollisionShape3D.new()
	var sh = CylinderShape3D.new(); sh.radius = 0.7; sh.height = 5.0
	cs.shape = sh; cs.position.y = 2.5
	sb.add_child(cs)
	if biome.props.has("statue") and rng.randf() < 0.6:
		var rg = Models.build({"rig": "humanoid", "scale": 1.15, "skin": "#8a8a86", "cloth": "#77777a", "stone": true, "eyes": "#222222"})
		sb.add_child(rg)
		rg.rotation.y = rng.randf() * TAU
		Models.part(sb, "box", Vector3(1.0, 0.5, 1.0), Vector3(0, 0.25, 0), Color(0.3, 0.3, 0.3))
	else:
		Models.part(sb, "cyl", Vector3(1.3, 5.0, 1.3), Vector3(0, 2.5, 0), Color.html(biome.wall).lightened(0.25), {"top": 0.85})
		Models.part(sb, "box", Vector3(1.8, 0.35, 1.8), Vector3(0, 0.18, 0), Color.html(biome.wall).lightened(0.35))

# ------------------------------------------------------------------ population
func spawn_creature(cid: String, pos: Vector3, lvl: int, team: String = "enemy") -> Enemy:
	var e = Enemy.new()
	add_child(e)
	e.setup(cid, lvl, team, clamp_to_floor(pos))
	return e

func _pick_creature(pool: Dictionary) -> String:
	var total = 0.0
	for k in pool: total += pool[k]
	var r = rng.randf() * total
	for k in pool:
		r -= pool[k]
		if r <= 0.0: return k
	return pool.keys()[0]

func _pack_size(cid: String) -> int:
	var d = Data.creatures[cid]
	if "elite" in d.tags: return 1
	var hp = d.hp
	if hp < 30: return rng.randi_range(4, 7)
	if hp < 80: return rng.randi_range(2, 5)
	if hp < 160: return rng.randi_range(1, 3)
	return 1

func _spawn_pack(room: Dictionary, count_mult: float = 1.0) -> void:
	var pool = biome.creatures.duplicate()
	if "anomalous" in road.mods:
		for k in ["weeping_statue", "averted_face", "doppel", "unlit"]: pool[k] = pool.get(k, 0) + 6
	var cid = _pick_creature(pool)
	var n = maxi(1, int(round(_pack_size(cid) * count_mult)))
	if "blood_moon" in road.mods: n = int(ceil(n * 1.4))
	var center = gen.cell_to_world(gen.random_floor_in(room, 2))
	for i in n:
		var e = spawn_creature(cid, center + Vector3(rng.randf_range(-2.5, 2.5), 0, rng.randf_range(-2.5, 2.5)), area_lvl + rng.randi_range(-1, 1))
		e.home = center
		if cid == "mimic": pass
		var ec = 0.07 + tier * 0.012
		if "elite" not in e.tags and rng.randf() < ec:
			var mods = Data.mods.elite.keys()
			var picks = [mods[rng.randi() % mods.size()]]
			if tier >= 4 and rng.randf() < 0.5:
				var m2 = mods[rng.randi() % mods.size()]
				if m2 not in picks: picks.append(m2)
			e.make_elite(picks)

func _populate() -> void:
	var rooms = gen.rooms
	var unres = []
	for sid in Data.survivors:
		if not Game.has_survivor(sid): unres.append(sid)
	for r in rooms:
		var c = gen.cell_to_world(r.c)
		match r.role:
			"fight": _spawn_pack(r); if rng.randf() < 0.6: _spawn_pack(r)
			"ambush": _spawn_pack(r, 1.5); _spawn_pack(r, 1.0)
			"elite":
				_spawn_pack(r)
				var cid = _pick_creature(biome.creatures)
				var e = spawn_creature(cid, c, area_lvl + 1)
				e.make_elite([Data.mods.elite.keys()[rng.randi() % Data.mods.elite.size()]])
			"treasure":
				var nch = 1 + (Data.mods.road.bountiful.chests if "bountiful" in road.mods else 0)
				for i in nch:
					var cpos = gen.cell_to_world(gen.random_floor_in(r, 2))
					if biome.creatures.has("mimic") and rng.randf() < 0.35:
						var m = spawn_creature("mimic", cpos, area_lvl)
						m.home = cpos
					else:
						Interactable.new().setup("chest", cpos, {})
				_spawn_pack(r, 0.7)
			"shrine":
				var ids = Data.mods.shrine.keys()
				Interactable.new().setup("shrine", c, {"id": ids[rng.randi() % ids.size()]})
				_spawn_pack(r, 0.8)
			"lore":
				Interactable.new().setup("note", gen.cell_to_world(gen.random_floor_in(r, 2)), {"id": _pick_note()})
				_spawn_pack(r, 0.6)
			"captive":
				var pick = ""
				for sid in unres:
					if Data.survivors[sid].get("biome", "") == biome.lore or Data.survivors[sid].get("biome", "") == road.biome: pick = sid
				if pick == "" and not unres.is_empty() and rng.randf() < 0.6: pick = unres[0]
				if pick != "":
					Interactable.new().setup("cage", c, {"sid": pick})
					_spawn_pack(r, 1.3); _spawn_pack(r, 1.0)
				else:
					_spawn_pack(r)
			"boss":
				boss_room_center = c
				var bid = biome.bosses[rng.randi() % biome.bosses.size()]
				boss = Boss.new()
				add_child(boss)
				boss.setup_boss(bid, area_lvl + 2, c)
				for k in 3: _spawn_notes_decor(c, k)
			"start":
				exit_node = Interactable.new().setup("exit", c + Vector3(0, 0, -2), {})
	# stray notes
	for i in 2:
		var rr = rooms[rng.randi() % rooms.size()]
		if rr.role not in ["boss", "start"]:
			Interactable.new().setup("note", gen.cell_to_world(gen.random_floor_in(rr, 2)), {"id": _pick_note()})

func _spawn_notes_decor(c: Vector3, k: int) -> void:
	pass

func _pick_note() -> String:
	var cand = []
	for id in Data.codex_order:
		var e = Data.codex[id]
		if e.kind == "note" and (e.biome == biome.lore or e.biome == "any" or e.biome == road.biome) and not (id in Game.profile.codex):
			cand.append(id)
	if cand.is_empty():
		for id in Data.codex_order:
			if Data.codex[id].kind == "artifact" and not (id in Game.profile.codex): cand.append(id)
	if cand.is_empty(): return "g_milestone"
	return cand[rng.randi() % cand.size()]

# ------------------------------------------------------------------ frame loop
func _physics_process(dt: float) -> void:
	if finished or not is_instance_valid(player): return
	elapsed += dt
	var run = Game.run
	if run.is_empty(): return
	run.elapsed = elapsed
	run.dread = minf(120.0, run.dread + dt * 0.16)
	_sleep_and_triggers()
	_reveal()
	_dread_effects(dt)
	_extract_tick(dt)
	if player.alive == false and dead_t >= 0.0:
		dead_t += dt
		if dead_t > 2.5: _finish(false)
	var f = clampf(run.dread / 100.0, 0.0, 1.0)
	if env: env.fog_density = base_fog * (1.0 + f * 0.9) * (1.0 + (1.0 if boss and boss.phases[maxi(boss.phase_idx, 0)].get("fog", false) else 0.0))

func _sleep_and_triggers() -> void:
	if Engine.get_physics_frames() % 20 != 0: return
	var pp = player.global_position
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Enemy and not (e is Boss):
			e.asleep = e.alive and e.global_position.distance_to(pp) > 60.0
	if boss and not boss.active and boss.alive and boss.global_position.distance_to(pp) < 17.0:
		boss.activate()

func _reveal() -> void:
	if Engine.get_physics_frames() % 10 != 0: return
	var c = gen.world_to_cell(player.global_position)
	for dy in range(-8, 9):
		for dx in range(-8, 9):
			if dx * dx + dy * dy <= 64:
				var x = c.x + dx; var y = c.y + dy
				if x >= 0 and y >= 0 and x < gen.w and y < gen.h: explored[gen.idx(x, y)] = 1

func _dread_effects(dt: float) -> void:
	var run = Game.run
	if run.dread >= 100.0 and not hunter_spawned and not run.boss_dead:
		hunter_spawned = true
		var pos = clamp_to_floor(player.global_position + Vector3(-sin(player.yaw), 0, -cos(player.yaw)) * -18.0)
		var h = spawn_creature("tallyman", pos, area_lvl + 3)
		h.aware = true; h.target = player
		h.tags.append("boss_like")
		Game.msg("THE TALLYMAN IS COUNTING YOU.", Color(1, 0.4, 0.2))
		Sfx.play("bell")
		run.hunter = true
	elif run.dread >= 70.0 and not run.get("warned", false):
		run.warned = true
		Game.msg("Dread rises. Something is walking the road toward you.", Color(0.9, 0.6, 0.4))

func _extract_tick(dt: float) -> void:
	if extract_t < 0.0: return
	var near_enemy = false
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Enemy and e.alive and e.aware and e.global_position.distance_to(player.global_position) < 9.0 and not (e is Boss and not e.active): near_enemy = true
	var node = exit_node if not (boss and not boss.alive and player.global_position.distance_to(boss_room_center) < 40.0) else exit_node
	if near_enemy or player.global_position.distance_to(_extract_origin) > 4.0:
		extract_t = -1.0
		Game.msg("Extraction interrupted.", Color(1, 0.6, 0.4))
		return
	extract_t += dt
	if extract_t >= 3.5: _finish(true)

var _extract_origin = Vector3.ZERO

# ------------------------------------------------------------------ interaction
func nearest_interactable() -> Interactable:
	var best: Interactable = null
	var bd = 1e9
	for n in get_tree().get_nodes_in_group("interactables"):
		var it: Interactable = n
		if it.prompt == "": continue
		var d = Vector2(it.global_position.x - player.global_position.x, it.global_position.z - player.global_position.z).length()
		if d < it.radius and d < bd: bd = d; best = it
	return best

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("interact") and not Game.paused_ui and is_instance_valid(player) and player.alive:
		var it = nearest_interactable()
		if it: it.use(player)

func on_interact(it: Interactable, p: Player) -> void:
	match it.kind:
		"chest":
			it.mark_used()
			Sfx.play("door")
			var n = rng.randi_range(1, 3) + (1 if "bountiful" in road.mods else 0)
			for i in n: _drop_item(it.global_position, area_lvl + 1, rng.randf() < 0.3)
			Loot.drop(it.global_position, "silver", int((8 + area_lvl * 3) * rng.randf_range(0.8, 1.6)))
			_drop_mat(it.global_position, 2)
		"note":
			it.mark_used()
			var e = Data.codex[it.data.id]
			Game.unlock_codex(it.data.id)
			Game.run.notes += 1
			_show_text(e.title, e.text)
		"shrine":
			_shrine(it)
		"cage":
			it.mark_used()
			var sid = it.data.sid
			Game.rescue(sid)
			Game.run.rescued = sid
			var sv = Data.survivors[sid]
			_show_text(sv.name + " — " + sv.role, "\"" + sv.lines[0] + "\"\n\n" + sv.desc + "\n\nThey will be waiting at the refuge.")
		"breaker":
			it.mark_used()
			if boss: boss.restore_light()
		"exit", "altar_exit":
			if extract_t < 0.0:
				extract_t = 0.0
				_extract_origin = p.global_position
				Game.msg("Hold still. The road is opening...", Color(1, 0.85, 0.5))
				Sfx.play("bell", -6)

func _show_text(t: String, body: String) -> void:
	var m = get_tree().get_first_node_in_group("main")
	if m: m.show_text(t, body)

func _shrine(it: Interactable) -> void:
	var sd = Data.mods.shrine[it.data.id]
	var m = get_tree().get_first_node_in_group("main")
	if m == null: return
	m.confirm(sd.name, sd.desc + "\n\nAccept the bargain?", func():
		it.mark_used()
		_apply_shrine(it.data.id, it.global_position))

func _apply_shrine(id: String, pos: Vector3) -> void:
	var run = Game.run
	match id:
		"blood": player.hp = maxf(1.0, player.hp - player.max_hp * 0.25); run.dmg_bonus *= 1.3; player.recalc()
		"greed": run.edmg *= 1.25; run.loot_bonus += 0.5
		"dread": run.dread = minf(110.0, run.dread + 30.0); for i in 3: _drop_item(pos, area_lvl + 2, true)
		"mending": player.hp = player.max_hp; player.spirit = player.max_spirit; player.flask_charges = player.flask_max; player.spirit_charges = player.spirit_max
		"haste": run.espeed += 0.1; player.stats.push(["move", "inc", 15.0]); player.buffs.append({"id": "haste_shrine", "t": 9999.0, "dur": 9999.0, "mods": [["move", "inc", 15.0]], "flags": [], "color": Color.WHITE}); player.recalc()
		"anomaly":
			for i in 3: spawn_creature(["weeping_statue", "doppel", "unlit"][rng.randi() % 3], pos + Vector3(rng.randf_range(-8, 8), 0, rng.randf_range(-8, 8)), area_lvl).aware = true
			for i in 2: _drop_item(pos, area_lvl + 2, true)
			_drop_mat(pos, 3, "residue")
	Fx.ring(pos, 5.0, Color(1, 0.8, 0.4), 0.6)
	Sfx.play("holy")

# ------------------------------------------------------------------ loot
func _drop_mat(pos: Vector3, n: int, forced: String = "") -> void:
	var opts = {"pines": ["timber", "timber", "iron"], "crypt": ["cloth", "salt", "iron"], "flesh": ["ichor", "ichor", "salt"], "site": ["iron", "iron", "residue"], "barrow": ["salt", "iron", "timber"], "parish": ["timber", "cloth", "iron", "residue"]}[road.biome]
	var id = forced if forced != "" else opts[rng.randi() % opts.size()]
	Loot.drop(pos, "mat", [id, n + rng.randi() % 2])

func _drop_item(pos: Vector3, ilvl: int, good: bool = false) -> void:
	var run = Game.run
	var mf = player.stats.i("mf") + run.loot_bonus * 100.0
	var rar = Items.roll_rarity(rng, 0.0, mf)
	if good and rar in ["normal", "magic"]: rar = "rare"
	Loot.drop(pos, "item", Items.generate(ilvl, rng, rar, mf))

func on_enemy_killed(e: Enemy) -> void:
	var run = Game.run
	if run.is_empty(): return
	run.kills += 1
	run.dread = minf(120.0, run.dread + 0.25)
	var elite = "elite" in e.tags
	Game.grant_xp(e.xp_value * (1.0 + 0.04 * (e.level - player.level)) * 1.0)
	var pos = e.global_position
	var bonus = 1.0 + run.loot_bonus + player.stats.i("mf") / 100.0
	var lw = e.def.get("lootw", 1.0)
	if lw <= 0.0: return
	if rng.randf() < 0.45 * minf(lw, 2.0): Loot.drop(pos, "silver", int((2 + e.level * 1.1) * rng.randf_range(0.6, 1.5) * (3 if elite else 1) * (1.0 + (Data.mods.road.hollow.silver if "hollow" in road.mods else 0.0))))
	if rng.randf() < 0.14 * lw: _drop_mat(pos, 1)
	if rng.randf() < (0.09 * lw * bonus + (0.7 if elite else 0.0)): _drop_item(pos, e.level + (2 if elite else 0), elite)
	if rng.randf() < 0.025 * bonus * (3 if elite else 1): Loot.drop(pos, "item", Items.random_verse(rng))
	if rng.randf() < 0.012 * bonus * (3 if elite else 1):
		var t = Items.random_tome(rng, Game.ch().known)
		if not t.is_empty(): Loot.drop(pos, "item", t)
	if rng.randf() < 0.07: Loot.drop(pos, "orb", 1)
	if e.cid == "tallyman":
		run.dread = 30.0; hunter_spawned = false
		for i in 3: _drop_item(pos, e.level + 3, true)
		Game.msg("The Tallyman falls. The count resets — for now.", Color(1, 0.8, 0.5))

func on_boss_killed(b: Boss) -> void:
	var run = Game.run
	run.boss_dead = true
	var pos = b.global_position
	Game.profile.bosses[b.bid] = Game.profile.bosses.get(b.bid, 0) + 1
	Game.unlock_codex(b.bdef.lore)
	var seal = b.bdef.get("seal", "")
	if seal != "" and not (seal in Game.profile.seals):
		Game.profile.seals.append(seal)
		Game.msg("A Seal is taken: " + seal.replace("seal_", "").capitalize(), Color(1, 0.85, 0.4))
	Game.grant_xp(b.xp_value)
	for i in 3: _drop_item(pos + Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-2, 2)), b.level + 3, true)
	var drops = b.bdef.drops
	if rng.randf() < 0.75:
		var u = Items.random_unique(b.level, rng, drops)
		if not u.is_empty(): Loot.drop(pos, "item", u)
	if rng.randf() < 0.3:
		var ks = Data.items.set_pieces.keys()
		Loot.drop(pos, "item", Items.make_set_piece(ks[rng.randi() % ks.size()], rng))
	Loot.drop(pos, "silver", 40 + b.level * 12)
	_drop_mat(pos, 4); _drop_mat(pos, 3)
	var ex = Interactable.new().setup("altar_exit", pos + Vector3(0, 0, 4), {})
	if b.bid == "tally_keeper":
		Game.profile.cycle += 1
		Game.profile.ended = true
		Game.msg("The road is open. It leads to the lodge. A new candle burns.", Color(1, 0.85, 0.5))
	Game.msg("%s is defeated." % b.bdef.name, Color(1, 0.9, 0.6))

# ------------------------------------------------------------------ end of run
func on_player_death() -> void:
	dead_t = 0.0
	Game.msg("YOU DIED", Color(1, 0.2, 0.2))

func _finish(ok: bool) -> void:
	if finished: return
	finished = true
	Sfx.stop_drone()
	var summary = Game.end_run_success() if ok else Game.end_run_death()
	summary["ok"] = ok
	if done_cb.is_valid(): done_cb.call(summary)

func minimap_image() -> Image:
	var img = Image.create(gen.w, gen.h, false, Image.FORMAT_RGBA8)
	for y in gen.h:
		for x in gen.w:
			if explored[gen.idx(x, y)] == 1 and gen.is_floor(x, y): img.set_pixel(x, y, Color(0.45, 0.45, 0.5, 0.9))
			elif explored[gen.idx(x, y)] == 1: img.set_pixel(x, y, Color(0.1, 0.1, 0.12, 0.7))
			else: img.set_pixel(x, y, Color(0, 0, 0, 0))
	return img

func boss_fog(on: bool) -> void:
	pass
func boss_dark(on: bool) -> void:
	player.lantern_dim = 0.5 if on else 1.0
	env.ambient_light_energy = biome.ambient_energy * 2.4 * (0.2 if on else 1.0)
func boss_moon(on: bool) -> void:
	env.ambient_light_color = Color(0.5, 0.3, 0.4) if on else Color.html(biome.ambient)
	env.ambient_light_energy = biome.ambient_energy * 2.4 * (1.8 if on else 1.0)
func spawn_breaker(pos: Vector3, b: Boss) -> Interactable:
	return Interactable.new().setup("breaker", pos, {})
