class_name Refuge
extends Node3D
## The hub: a fenced clearing that visibly grows as survivors are rescued and buildings upgraded.

var player: Player
var npcs: Array = []
var env: Environment
var layout = {"forge": Vector3(-12, 0, -6), "infirmary": Vector3(12, 0, -6), "workshop": Vector3(-13, 0, 8), "circle": Vector3(13, 0, 8), "lab": Vector3(0, 0, -15), "kitchen": Vector3(-6, 0, 12), "tower": Vector3(7, 0, 13), "lodge": Vector3(0, 0, -5)}

var flicker: Array = []
var fire_flame: Node3D
var ground_mat: ShaderMaterial
var mask_img: Image
const MASK_R := 64.0

func build() -> void:
	Game.world = self
	var at = Atmos.new()
	env = at.build(self, Atmos.REFUGE.duplicate())
	_ground()
	for gp in [Vector3(-9, 0, -14), Vector3(10, 0, -16), Vector3(-17, 0, 2), Vector3(18, 0, 5), Vector3(4, 0, -21)]:
		at.godray(self, gp, 16.0, 3.5, Color(0.5, 0.58, 0.78), 0.09)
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
	_dressing()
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

## Ground tiles + a painted mask: the clearing (R) and worn footpaths between the buildings (G).
func _ground() -> void:
	var n = int(MASK_R * 2)
	var img = Image.create(n, n, false, Image.FORMAT_RGBA8)
	var pathv = PackedFloat32Array(); pathv.resize(n * n)
	var fire = Vector2(0, 3)
	var targets = [Vector2(0, 18), Vector2(0, -1.4), Vector2(-4, 3.5), Vector2(3, -1)]
	for sid in Game.profile.survivors:
		var b = Data.survivors[sid].building
		if layout.has(b) and b != "lodge": targets.append(Vector2(layout[b].x, layout[b].z) * 0.85)
	for t in targets: _stamp_path(pathv, n, fire, t, 1.25)
	_stamp_path(pathv, n, Vector2(0, 18), Vector2(0, 30), 1.5)
	for y in n:
		for x in n:
			var wx = x - MASK_R + 0.5; var wz = y - MASK_R + 0.5
			var r = Vector2(wx, wz).length()
			var clear = 1.0 - clampf((r - 22.0) / 7.0, 0.0, 1.0)
			img.set_pixel(x, y, Color(clear, pathv[y * n + x], 0, 1))
	ground_mat = Props.shader_mat("res://shaders/world_ground.gdshader", {
		"litter_tex": Props.tex(Props.LITTER), "pattern": 0,
		"col_mud": Color.html("#251e17"), "col_moss": Color.html("#1e2a15"), "col_litter": Color.html("#4a3018"),
		"col_stone": Color.html("#4a4842"), "col_path": Color.html("#3a2e22"), "litter_amt": 0.55, "moss_amt": 0.55,
		"puddle_amt": 0.4, "pebble_amt": 0.35, "mask_rect": Vector4(-MASK_R, -MASK_R, MASK_R * 2, MASK_R * 2),
		"mask_tex": ImageTexture.create_from_image(img)})
	mask_img = img
	var T = 18.0
	var pm = PlaneMesh.new(); pm.size = Vector2(T, T)
	for ty in range(-4, 4):
		for tx in range(-4, 4):
			var g = MeshInstance3D.new()
			g.mesh = pm
			g.material_override = ground_mat
			g.position = Vector3(tx * T + T / 2, 0, ty * T + T / 2)
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(g)

func _stamp_path(buf: PackedFloat32Array, n: int, a: Vector2, b: Vector2, w: float) -> void:
	var L = a.distance_to(b)
	var steps = int(L / 0.5) + 1
	var wn = FastNoiseLite.new(); wn.frequency = 0.15
	for i in steps + 1:
		var t = float(i) / steps
		var p = a.lerp(b, t)
		var perp = (b - a).normalized().orthogonal()
		p += perp * wn.get_noise_1d(t * L) * 1.2 * sin(t * PI)
		var ww = w * (0.85 + 0.3 * wn.get_noise_1d(t * L + 50.0))
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				var px = int(p.x + MASK_R) + dx; var py = int(p.y + MASK_R) + dy
				if px < 0 or py < 0 or px >= n or py >= n: continue
				var d = Vector2(px - MASK_R + 0.5, py - MASK_R + 0.5).distance_to(p)
				var v = clampf(1.0 - (d - ww * 0.5) / ww, 0.0, 1.0)
				buf[py * n + px] = maxf(buf[py * n + px], v)

func _xf(pos: Vector3, yaw: float, s: Vector3) -> Transform3D:
	return Transform3D(Basis().rotated(Vector3.UP, yaw).scaled(s), pos)

func _build_trees() -> void:
	var r = RandomNumberGenerator.new(); r.seed = 5
	var names = ["pine_0", "pine_1", "pine_2", "pine_0", "pine_1", "dead_tree_0", "dead_tree_1", "dead_tree_2"]
	var xs := {}
	var xf_far := {}
	var cards: Array = []
	for i in 190:
		var a = r.randf() * TAU
		var d = r.randf_range(27.0, 58.0)
		if absf(a - PI / 2) < 0.12 and d < 40.0: continue   # the road south stays open
		var s = r.randf_range(0.9, 1.6)
		var nm: String = names[r.randi() % names.size()]
		var xf = _xf(Vector3(cos(a) * d, -0.1, sin(a) * d), r.randf() * TAU, Vector3(s, s * r.randf_range(0.95, 1.3), s))
		if d > 36.0 and d <= 40.0:
			if not xf_far.has(nm): xf_far[nm] = []
			xf_far[nm].append(xf)
			continue
		if d > 40.0:
			# back rows: half as many real trees (no shadows), the rest as baked cards
			if r.randf() < Props.qv(0.35, 0.5, 0.7):
				if not xf_far.has(nm): xf_far[nm] = []
				xf_far[nm].append(xf)
			else: cards.append([xf.origin, Props.CARD_COL.get(nm, 0), s])
			continue
		if not xs.has(nm): xs[nm] = []
		xs[nm].append(xf)
	for nm in xs: Props.multi(self, nm, xs[nm], 20.0, 0.0, true)
	for nm in xf_far: Props.multi(self, nm, xf_far[nm], 20.0, 0.0, false)
	# a far ring of cards so the clearing sits inside a forest, not on an island
	for i in Props.qv(90, 140, 200):
		var a2 = r.randf() * TAU
		var d2 = r.randf_range(58.0, 80.0)
		var c2 = ["pine_0", "pine_1", "pine_2", "pine_0", "dead_tree_0"][r.randi() % 5]
		cards.append([Vector3(cos(a2) * d2, 0, sin(a2) * d2), Props.CARD_COL[c2], r.randf_range(1.0, 1.6)])
	Props.cards(self, cards, 40.0, 0.0)
	# cleared ground: stumps where the refuge cut its timber, undergrowth at the treeline
	var st = []; var rocks = []; var grass = []; var fern = []; var mush = []
	for i in 40:
		var a = r.randf() * TAU; var d = r.randf_range(15.0, 25.0)
		var p = Vector3(cos(a) * d, 0, sin(a) * d)
		if _on_path(p): continue
		st.append(_xf(p, r.randf() * TAU, Vector3.ONE * r.randf_range(0.7, 1.2)))
	for i in 50:
		var a = r.randf() * TAU; var d = r.randf_range(10.0, 34.0)
		var p = Vector3(cos(a) * d, 0, sin(a) * d)
		if _on_path(p): continue
		var s2 = r.randf_range(0.3, 0.9)
		rocks.append(_xf(p, r.randf() * TAU, Vector3(s2, s2 * 0.8, s2)))
	for i in int(1400 * Props.qv(0.45, 0.75, 1.0)):
		var a = r.randf() * TAU; var d = sqrt(r.randf()) * 36.0
		var p = Vector3(cos(a) * d, 0, sin(a) * d)
		if _on_path(p) or d < 6.0: continue
		var keep = clampf((d - 8.0) / 14.0, 0.15, 1.0)
		if r.randf() > keep: continue
		var sc = r.randf_range(0.7, 1.4)
		var xf = _xf(p, r.randf() * TAU, Vector3(sc, sc * r.randf_range(0.8, 1.3), sc))
		if d > 22.0 and r.randf() < 0.35: fern.append(xf)
		elif r.randf() < 0.03: mush.append(xf)
		else: grass.append(xf)
	Props.multi(self, "stump", st, 24.0, 0.0, true)
	Props.multi(self, "rock_%d" % 0, rocks.slice(0, rocks.size() / 2), 24.0, 0.0, Props.quality == 2)
	Props.multi(self, "rock_%d" % 2, rocks.slice(rocks.size() / 2), 24.0, 0.0, Props.quality == 2)
	Props.multi(self, "grass", grass, 16.0, 40.0, false)
	Props.multi(self, "fern", fern, 16.0, 40.0, false)
	Props.multi(self, "mushrooms", mush, 16.0, 30.0, false)

func _on_path(p: Vector3) -> bool:
	var img: Image = mask_img
	var x = int(p.x + MASK_R); var y = int(p.z + MASK_R)
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height(): return false
	return img.get_pixel(x, y).g > 0.2

func _campfire() -> void:
	var f = Node3D.new(); add_child(f); f.position = Vector3(0, 0, 3)
	Props.add(f, "campfire", Vector3.ZERO)
	fire_flame = Props.add(f, "flame", Vector3(0, 0.05, 0), 0.0, 1.0, false)
	var l = OmniLight3D.new(); l.light_color = Color(1, 0.62, 0.28); l.light_energy = 5.0; l.omni_range = Props.qv(17.0, 13.0, 17.0); l.position.y = 1.4
	# the fire's moving shadows are the hub's signature, but a cube shadow is 6 passes: 2 on medium, none on low
	l.shadow_enabled = Props.quality > 0
	l.omni_shadow_mode = OmniLight3D.SHADOW_CUBE if Props.quality == 2 else OmniLight3D.SHADOW_DUAL_PARABOLOID
	l.omni_attenuation = 1.3
	f.add_child(l)
	flicker.append([l, 5.0, 0.0])
	var cp = CPUParticles3D.new(); cp.amount = 28; cp.lifetime = 2.2; cp.direction = Vector3.UP; cp.spread = 18; cp.initial_velocity_min = 1; cp.initial_velocity_max = 2.4; cp.gravity = Vector3(0.2, 0.6, 0)
	cp.scale_amount_min = 0.5; cp.scale_amount_max = 1.2
	cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm = SphereMesh.new(); sm.radius = 0.03; sm.height = 0.06; sm.radial_segments = 6; sm.rings = 3; sm.material = Models.mat(Color(1, 0.6, 0.2), 0.5, 6.0); cp.mesh = sm; cp.position.y = 0.9
	f.add_child(cp)

func _build_lodge() -> void:
	var t = clampi(Game.btier("lodge"), 1, 3)
	var c = Vector3(0, 0, -5)
	var sb = StaticBody3D.new(); sb.collision_layer = 1; add_child(sb); sb.position = c
	var cs = CollisionShape3D.new(); var bs = BoxShape3D.new(); bs.size = Vector3(10, 4, 6); cs.shape = bs; cs.position.y = 2; sb.add_child(cs)
	Props.add(sb, "lodge_%d" % t, Vector3.ZERO)
	# warm light spilling from the windows and door
	for x in [-3.0, 3.0]:
		var wl = OmniLight3D.new(); wl.light_color = Color(1, 0.68, 0.35); wl.light_energy = 1.0; wl.omni_range = 5.5; wl.position = Vector3(x, 2.3, 3.9); sb.add_child(wl)
	# the eleven-and-one candles
	for i in 12:
		Models.part(sb, "cyl", Vector3(0.08, 0.3, 0.08), Vector3(-4.4 + i * 0.8, 4.19, 3.2), Color(0.9, 0.85, 0.7), {})
		Models.part(sb, "sphere", Vector3(0.08, 0.12, 0.08), Vector3(-4.4 + i * 0.8, 4.44, 3.2), Color(1, 0.8, 0.4), {"emit": 3.0 + (3.0 if i == 11 and Game.profile.cycle > 0 else 0.0), "noshadow": true})

func _palisade(tier: int) -> void:
	var segs = 34
	for i in segs:
		var a = TAU * (i + 0.5) / segs
		if absf(a - PI / 2) < 0.16: continue
		var p = Vector3(cos(a), 0, sin(a)) * 22.5
		Props.add(self, "palisade", p, -a + PI / 2 + PI, 1.0, true)
		if tier >= 3 and i % 4 == 0:
			var q = Vector3(cos(a), 0, sin(a)) * 21.3
			Props.add(self, "lamp_post", q, -a + PI, 1.0, true)
			if Props.quality > 0:
				var l = OmniLight3D.new(); l.light_color = Color(1, 0.7, 0.3); l.light_energy = 1.2; l.omni_range = 8.0
				add_child(l); l.position = q + Vector3(-cos(a) * 0.6, 2.6, -sin(a) * 0.6)
				flicker.append([l, 1.2, float(i)])

## Lived-in clutter: lamps along the road, the well, stores by the lodge, a woodpile, fencing at the edge.
func _dressing() -> void:
	for lp in [[Vector3(3.4, 0, 11.0), 0.0], [Vector3(-3.2, 0, 15.5), PI], [Vector3(6.5, 0, -1.0), PI * 0.5], [Vector3(-6.5, 0, 6.5), -PI * 0.5]]:
		var pos: Vector3 = lp[0]
		Props.add(self, "lamp_post", pos, lp[1])
		var l = OmniLight3D.new(); l.light_color = Color(1, 0.72, 0.38); l.light_energy = 1.4; l.omni_range = 9.0; l.omni_attenuation = 1.4
		add_child(l); l.position = pos + Basis().rotated(Vector3.UP, lp[1]) * Vector3(0.6, 2.6, 0)
		flicker.append([l, 1.4, pos.x])
	Props.add(self, "well", Vector3(-7.0, 0, -0.5), 0.4)
	for c in [[Vector3(5.8, 0, -2.6), "barrel", 0.3], [Vector3(6.6, 0, -3.4), "barrel", 1.2], [Vector3(-5.8, 0, -2.7), "crate", 0.2],
			[Vector3(-6.4, 0, -3.8), "barrel", 2.0], [Vector3(3.9, 0, -0.2), "crate", -0.4], [Vector3(-3.0, 0, 4.4), "candles", 0.0]]:
		Props.add(self, c[1], c[0], c[2])
	for i in 7:
		var a = PI * 0.62 + i * 0.13
		Props.add(self, "fence", Vector3(cos(a), 0, sin(a)) * 19.0, -a + PI / 2, 1.0, true)
	for i in 6:
		var a = PI * 0.38 - i * 0.13
		Props.add(self, "fence", Vector3(cos(a), 0, sin(a)) * 19.0, -a + PI / 2, 1.0, true)
	Props.add(self, "dead_log", Vector3(-9.0, 0, 13.5), 0.6)
	Props.add(self, "gravestone_1", Vector3(16.5, 0, -11.0), -0.8)
	Props.add(self, "gravestone_0", Vector3(17.6, 0, -9.4), -1.0)
	Props.add(self, "gravestone_0", Vector3(15.2, 0, -12.6), -0.6)

func _process(_dt: float) -> void:
	var t = Time.get_ticks_msec() * 0.001
	for f in flicker:
		var l: OmniLight3D = f[0]
		if is_instance_valid(l): l.light_energy = f[1] * (0.85 + 0.1 * sin(t * 8.0 + f[2]) + 0.05 * sin(t * 21.0 + f[2] * 2.0))
	if fire_flame:
		fire_flame.scale = Vector3(1.0 + 0.08 * sin(t * 11.0), 0.9 + 0.2 * sin(t * 7.3) + 0.08 * sin(t * 17.0), 1.0 + 0.08 * cos(t * 9.0)) * 1.7
		fire_flame.rotation.y = t * 0.7

func _place_survivor(sid: String) -> void:
	var s = Data.survivors[sid]
	var pos = layout.get(s.building, Vector3(-3, 0, 6))
	if sid == "quartermaster": pos = Vector3(3, 0, -1)
	# building prop
	_building_prop(s.building, pos)
	var rig = Models.build({"rig": "humanoid", "scale": 1.0, "skin": "#c8a888", "cloth": s.color, "hair": "#3a2a1a", "eyes": "#201010"})
	add_child(rig)
	rig.position = pos + Vector3(2.0, 0, 1.5)
	if sid != "quartermaster":
		# stand in front of the workplace, on the side facing the fire (buildings face the fire)
		var to_fire = (Vector3(0, 0, 3) - pos).normalized()
		rig.position = pos + to_fire * (4.2 if s.building == "infirmary" else 3.4) + to_fire.cross(Vector3.UP) * 1.2
	rig.rotation.y = randf() * TAU
	npcs.append({"rig": rig, "home": rig.position, "t": randf() * 5.0, "dir": Vector3.ZERO})
	var kind = "stash" if sid == "quartermaster" else "station"
	Interactable.new().setup(kind, rig.position, {"sid": sid})

func _building_prop(b: String, pos: Vector3) -> void:
	var t = clampi(Game.btier(b), 1, 3)
	var n = Node3D.new(); add_child(n); n.position = pos
	var to_fire = Vector3(0, 0, 3) - pos
	n.rotation.y = atan2(to_fire.x, to_fire.z)
	if b == "lodge": return
	Props.add(n, "%s_%d" % [b, t], Vector3.ZERO)
	match b:
		"forge": _glow(n, Color(1, 0.45, 0.15), Vector3(0.8, 1.2, -0.6))
		"circle": _glow(n, Color(0.6, 0.3, 0.9), Vector3(0, 1.0, 0))
		"lab": _glow(n, Color(0.3, 0.9, 0.8), Vector3(0, 1.4, 1.8))
		"kitchen": _glow(n, Color(1, 0.6, 0.3), Vector3(0, 0.8, 0))
		"tower": _glow(n, Color(1, 0.8, 0.4), Vector3(0, 8.0, 0))
		"infirmary": _glow(n, Color(1, 0.75, 0.45), Vector3(-2.6, 1.4, 0))
		"workshop": _glow(n, Color(1, 0.75, 0.45), Vector3(0, 2.0, 0))

func _glow(n: Node3D, c: Color, at: Vector3 = Vector3(0, 1.5, 0)) -> void:
	var l = OmniLight3D.new(); l.light_color = c; l.light_energy = 1.5; l.omni_range = 9.0; l.position = at; n.add_child(l)
	flicker.append([l, 1.5, n.position.x])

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
