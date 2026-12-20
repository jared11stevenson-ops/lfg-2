class_name Refuge
extends Node3D
## The hub: a fenced clearing that visibly grows as survivors are rescued and buildings upgraded.

var player: Player
var npcs: Array = []
var env: Environment
var layout = {"forge": Vector3(-12, 0, -6), "infirmary": Vector3(12, 0, -6), "workshop": Vector3(-13, 0, 8), "circle": Vector3(13, 0, 8), "lab": Vector3(0, 0, -15), "kitchen": Vector3(-6, 0, 12), "tower": Vector3(7, 0, 13), "lodge": Vector3(0, 0, -5)}

func build() -> void:
	Game.world = self
	var we = WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.02, 0.04)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.22, 0.3)
	env.ambient_light_energy = 0.7
	env.fog_enabled = true; env.fog_light_color = Color(0.1, 0.1, 0.16); env.fog_density = 0.012
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	we.environment = env
	add_child(we)
	var g = MeshInstance3D.new()
	var pm = PlaneMesh.new(); pm.size = Vector2(120, 120)
	g.mesh = pm
	var m = StandardMaterial3D.new(); m.albedo_color = Color(0.14, 0.15, 0.1); m.roughness = 1.0
	var n = FastNoiseLite.new(); n.frequency = 0.04
	var nt = NoiseTexture2D.new(); nt.noise = n; nt.seamless = true
	m.albedo_texture = nt; m.uv1_triplanar = true; m.uv1_scale = Vector3(0.1, 0.1, 0.1)
	g.material_override = m
	add_child(g)
	var sb = StaticBody3D.new(); sb.collision_layer = 1
	var cs = CollisionShape3D.new(); var bs = BoxShape3D.new(); bs.size = Vector3(120, 1, 120); cs.shape = bs; cs.position.y = -0.5
	sb.add_child(cs); add_child(sb)
	# boundary: invisible ring wall
	var ring = StaticBody3D.new(); ring.collision_layer = 1
	for i in 24:
		var a = TAU * i / 24.0
		var c2 = CollisionShape3D.new(); var b2 = BoxShape3D.new(); b2.size = Vector3(9, 6, 2); c2.shape = b2
		c2.position = Vector3(cos(a), 3, sin(a)) * 26.0; c2.rotation.y = -a + PI / 2
		ring.add_child(c2)
	add_child(ring)
	_build_trees()
	_campfire()
	_build_lodge()
	var wt = Game.btier("wall")
	if wt >= 1: _palisade(wt)
	# interactables
	Interactable.new().setup("milepost", Vector3(0, 0, 18), {})
	Interactable.new().setup("board", Vector3(-4, 0, 3), {})
	for sid in Game.profile.survivors:
		_place_survivor(sid)
	player = Player.new()
	add_child(player)
	player.global_position = Vector3(0, 0.1, 8)
	player.yaw = 0.0
	player.hp = player.max_hp
	player.refill_flasks()
	Sfx.start_drone(0.7)
	Game.msg("The Refuge. Every road leads back here.", Color(0.9, 0.85, 0.7))

func _build_trees() -> void:
	var r = RandomNumberGenerator.new(); r.seed = 5
	for i in 70:
		var a = r.randf() * TAU
		var d = r.randf_range(24.0, 44.0)
		var s = r.randf_range(1.0, 1.9)
		var p = Vector3(cos(a) * d, 0, sin(a) * d)
		Models.part(self, "cyl", Vector3(0.5 * s, 7 * s, 0.5 * s), p + Vector3(0, 3.5 * s, 0), Color(0.07, 0.05, 0.04), {"top": 0.6})
		Models.part(self, "cone", Vector3(3.6 * s, 4 * s, 3.6 * s), p + Vector3(0, 6.5 * s, 0), Color(0.04, 0.08, 0.05))
		Models.part(self, "cone", Vector3(2.6 * s, 3 * s, 2.6 * s), p + Vector3(0, 8.8 * s, 0), Color(0.05, 0.1, 0.06))

func _campfire() -> void:
	var f = Node3D.new(); add_child(f); f.position = Vector3(0, 0, 3)
	for i in 6:
		var a = TAU * i / 6.0
		Models.part(f, "cyl", Vector3(0.25, 1.0, 0.25), Vector3(cos(a) * 0.5, 0.3, sin(a) * 0.5), Color(0.2, 0.12, 0.06), {"rot": Vector3(sin(a) * 0.9, 0, -cos(a) * 0.9)})
	Models.part(f, "sphere", Vector3(0.7, 1.3, 0.7), Vector3(0, 0.8, 0), Color(1, 0.55, 0.15), {"emit": 4.0, "noshadow": true})
	var l = OmniLight3D.new(); l.light_color = Color(1, 0.65, 0.3); l.light_energy = 3.0; l.omni_range = 22.0; l.position.y = 1.5; l.shadow_enabled = true
	f.add_child(l)
	var cp = CPUParticles3D.new(); cp.amount = 20; cp.lifetime = 1.2; cp.direction = Vector3.UP; cp.spread = 20; cp.initial_velocity_min = 1; cp.initial_velocity_max = 2.5; cp.gravity = Vector3(0, 1, 0)
	var sm = SphereMesh.new(); sm.radius = 0.06; sm.height = 0.12; sm.material = Models.mat(Color(1, 0.6, 0.2), 0.5, 3.0); cp.mesh = sm; cp.position.y = 1.0
	f.add_child(cp)

func _build_lodge() -> void:
	var t = Game.btier("lodge")
	var c = Vector3(0, 0, -5)
	var wood = Color(0.25, 0.17, 0.1)
	var sb = StaticBody3D.new(); sb.collision_layer = 1; add_child(sb); sb.position = c
	var cs = CollisionShape3D.new(); var bs = BoxShape3D.new(); bs.size = Vector3(10, 4, 6); cs.shape = bs; cs.position.y = 2; sb.add_child(cs)
	Models.part(sb, "box", Vector3(10, 4, 6), Vector3(0, 2, 0), wood)
	Models.part(sb, "prism", Vector3(11, 2.5, 7), Vector3(0, 5.2, 0), Color(0.12, 0.09, 0.07))
	Models.part(sb, "box", Vector3(1.4, 2.4, 0.2), Vector3(0, 1.2, 3.05), Color(0.08, 0.05, 0.03))
	for i in 3: Models.part(sb, "box", Vector3(1.0, 0.9, 0.1), Vector3(-3 + i * 3, 2.4, 3.05), Color(1, 0.75, 0.35), {"emit": 1.5})
	# the eleven-and-one candles
	for i in 12:
		Models.part(sb, "cyl", Vector3(0.08, 0.3, 0.08), Vector3(-4.4 + i * 0.8, 4.15, 3.2), Color(0.9, 0.85, 0.7), {})
		Models.part(sb, "sphere", Vector3(0.08, 0.12, 0.08), Vector3(-4.4 + i * 0.8, 4.4, 3.2), Color(1, 0.8, 0.4), {"emit": 3.0 + (3.0 if i == 11 and Game.profile.cycle > 0 else 0.0), "noshadow": true})

func _palisade(tier: int) -> void:
	for i in 40:
		var a = TAU * i / 40.0
		if absf(a - PI / 2) < 0.2: continue
		var p = Vector3(cos(a), 0, sin(a)) * 22.0
		var h = 3.0 + (i % 3) * 0.4
		Models.part(self, "cone", Vector3(0.6, h, 0.6), p + Vector3(0, h / 2, 0), Color(0.22, 0.15, 0.09), {"top": 0.5})
		if tier >= 3 and i % 5 == 0:
			var l = OmniLight3D.new(); l.light_color = Color(1, 0.7, 0.3); l.light_energy = 1.2; l.omni_range = 8.0; l.position = p + Vector3(0, 3.5, 0); add_child(l)

func _place_survivor(sid: String) -> void:
	var s = Data.survivors[sid]
	var pos = layout.get(s.building, Vector3(-3, 0, 6))
	if sid == "quartermaster": pos = Vector3(3, 0, -1)
	# building prop
	_building_prop(s.building, pos)
	var rig = Models.build({"rig": "humanoid", "scale": 1.0, "skin": "#c8a888", "cloth": s.color, "hair": "#3a2a1a", "eyes": "#201010"})
	add_child(rig)
	rig.position = pos + Vector3(2.0, 0, 1.5)
	rig.rotation.y = randf() * TAU
	npcs.append({"rig": rig, "home": rig.position, "t": randf() * 5.0, "dir": Vector3.ZERO})
	var kind = "stash" if sid == "quartermaster" else "station"
	Interactable.new().setup(kind, rig.position, {"sid": sid})

func _building_prop(b: String, pos: Vector3) -> void:
	var t = Game.btier(b)
	var n = Node3D.new(); add_child(n); n.position = pos
	match b:
		"forge":
			Models.part(n, "box", Vector3(1.4, 0.9, 0.8), Vector3(0, 0.45, 0), Color(0.2, 0.2, 0.22))
			Models.part(n, "box", Vector3(0.9, 0.3, 0.5), Vector3(0, 1.0, 0), Color(0.3, 0.3, 0.33), {"metal": 0.7})
			Models.part(n, "sphere", Vector3(0.7, 0.4, 0.7), Vector3(-1.6, 0.7, 0), Color(1, 0.4, 0.1), {"emit": 3.0 + t})
			_glow(n, Color(1, 0.4, 0.15))
		"infirmary":
			Models.part(n, "prism", Vector3(3.5, 2.2, 3.0), Vector3(0, 1.1, 0), Color(0.75, 0.75, 0.7))
			Models.part(n, "box", Vector3(0.6, 0.12, 0.2), Vector3(0, 1.2, 1.55), Color(0.8, 0.1, 0.1), {"emit": 1.0})
		"workshop":
			Models.part(n, "box", Vector3(2.6, 0.9, 1.2), Vector3(0, 0.45, 0), Color(0.35, 0.24, 0.14))
			for i in 4: Models.part(n, "box", Vector3(2.0, 0.12, 0.3), Vector3(1.8, 0.2 + i * 0.14, 1.2), Color(0.45, 0.32, 0.18))
		"circle":
			for i in 8:
				var a = TAU * i / 8.0
				Models.part(n, "box", Vector3(0.4, 1.3, 0.3), Vector3(cos(a) * 2.2, 0.65, sin(a) * 2.2), Color(0.3, 0.3, 0.32))
			Models.part(n, "cyl", Vector3(3.6, 0.05, 3.6), Vector3(0, 0.03, 0), Color(0.5, 0.2, 0.7, 0.4), {"emit": 1.5, "alpha": 0.4, "noshadow": true})
			_glow(n, Color(0.6, 0.3, 0.9))
		"lab":
			Models.part(n, "box", Vector3(3.0, 1.0, 1.2), Vector3(0, 0.5, 0), Color(0.25, 0.28, 0.3))
			for i in 4: Models.part(n, "cyl", Vector3(0.25, 0.5, 0.25), Vector3(-1.0 + i * 0.7, 1.3, 0), Color(0.3, 0.9, 0.8, 0.6), {"emit": 2.0, "alpha": 0.6})
			_glow(n, Color(0.3, 0.9, 0.8))
		"kitchen":
			Models.part(n, "cyl", Vector3(1.0, 0.8, 1.0), Vector3(0, 0.5, 0), Color(0.12, 0.12, 0.12), {"top": 1.2})
			Models.part(n, "sphere", Vector3(0.6, 0.2, 0.6), Vector3(0, 0.95, 0), Color(0.8, 0.5, 0.2), {"emit": 1.0})
			_glow(n, Color(1, 0.6, 0.3))
		"tower":
			for i in 4:
				var a2 = TAU * i / 4.0 + PI / 4
				Models.part(n, "cyl", Vector3(0.3, 7.0, 0.3), Vector3(cos(a2), 3.5, sin(a2)), Color(0.25, 0.17, 0.1))
			Models.part(n, "box", Vector3(3.0, 0.3, 3.0), Vector3(0, 7.0, 0), Color(0.3, 0.2, 0.12))
			_glow(n, Color(1, 0.8, 0.4))

func _glow(n: Node3D, c: Color) -> void:
	var l = OmniLight3D.new(); l.light_color = c; l.light_energy = 1.4; l.omni_range = 9.0; l.position.y = 1.5; n.add_child(l)

func nearest_interactable() -> Interactable:
	var best: Interactable = null; var bd = 1e9
	for n in get_tree().get_nodes_in_group("interactables"):
		var it: Interactable = n
		if it.prompt == "": continue
		var d = Vector2(it.global_position.x - player.global_position.x, it.global_position.z - player.global_position.z).length()
		if d < it.radius and d < bd: bd = d; best = it
	return best

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("interact") and not Game.paused_ui and is_instance_valid(player):
		var it = nearest_interactable()
		if it: it.use(player)

func on_interact(it: Interactable, p: Player) -> void:
	var m = get_tree().get_first_node_in_group("main")
	match it.kind:
		"milepost": m.open_roads()
		"stash": m.open_station("quartermaster")
		"station": m.open_station(it.data.sid)
		"board": m.open_codex()

func _physics_process(dt: float) -> void:
	for n in npcs:
		n.t -= dt
		if n.t <= 0.0:
			n.t = randf_range(2, 6)
			n.dir = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() if randf() < 0.4 else Vector3.ZERO
		var rig: Rig = n.rig
		if (rig.position - n.home).length() > 2.5: n.dir = (n.home - rig.position).normalized()
		rig.position += n.dir * 0.8 * dt
		if n.dir.length() > 0.1: rig.rotation.y = lerp_angle(rig.rotation.y, atan2(-n.dir.x, -n.dir.z), dt * 4.0)
		rig.tick(dt, 0.8 if n.dir.length() > 0.1 else 0.0, 5.0)

func spawn_creature(cid: String, pos: Vector3, lvl: int, team: String = "enemy") -> Enemy:
	return null

func on_player_death() -> void:
	pass
func on_enemy_killed(e) -> void:
	pass
func find_path(a: Vector3, b: Vector3) -> Array:
	return []
