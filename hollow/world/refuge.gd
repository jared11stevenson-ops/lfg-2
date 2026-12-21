class_name Refuge
extends Node3D
## The hub: a fenced clearing that visibly grows as survivors are rescued and buildings upgraded.

var player: Player
var npcs: Array = []
var env: Environment
var layout = {"forge": Vector3(-12, 0, -6), "infirmary": Vector3(12, 0, -6), "workshop": Vector3(-13, 0, 8), "circle": Vector3(13, 0, 8), "lab": Vector3(0, 0, -15), "kitchen": Vector3(-6, 0, 12), "tower": Vector3(7, 0, 13), "lodge": Vector3(0, 0, -5)}

var flicker: Array = []
var windows: Array = []     # lodge window lights (brighten at night)
var light_mul := 1.0        # torches and building glows flare up after dusk
var fire_flame: Node3D
var ground_mat: ShaderMaterial
var mask_img: Image
const MASK_R := 64.0

func build() -> void:
	Game.world = self
	var at = Atmos.new()
	atmos = at
	env = at.build(self, Atmos.REFUGE.duplicate())
	Models.ashen_grade(env, self)   # v0.95 Ashen colour grade (style)
	_ground()
	for gp in [Vector3(-9, 0, -14), Vector3(10, 0, -16), Vector3(-17, 0, 2), Vector3(18, 0, 5), Vector3(4, 0, -21)]:
		at.godray(self, gp, 16.0, 3.5, Color(0.5, 0.58, 0.78), 0.09)
	var sb = StaticBody3D.new(); sb.collision_layer = 1
	var cs = CollisionShape3D.new(); var bs = BoxShape3D.new(); bs.size = Vector3(120, 1, 120); cs.shape = bs; cs.position.y = -0.5
	sb.add_child(cs); add_child(sb)
	# boundary: invisible ring wall
	# (v0.5: the ring opens a corridor behind each siege gate, closed again a few metres further out)
	var ring = StaticBody3D.new(); ring.collision_layer = 1
	for i in 48:
		var a = TAU * i / 48.0
		var near_gate = false
		for ga in GATE_ANGLES:
			if absf(angle_difference(a, ga)) < 0.1: near_gate = true
		if near_gate: continue
		var c2 = CollisionShape3D.new(); var b2 = BoxShape3D.new(); b2.size = Vector3(4.6, 6, 2); c2.shape = b2
		c2.position = Vector3(cos(a), 3, sin(a)) * 26.0; c2.rotation.y = -a + PI / 2
		ring.add_child(c2)
	for ga in GATE_ANGLES:
		var c3 = CollisionShape3D.new(); var b3 = BoxShape3D.new(); b3.size = Vector3(9, 6, 2); c3.shape = b3
		c3.position = Vector3(cos(ga), 3, sin(ga)) * 31.5; c3.rotation.y = -ga + PI / 2
		ring.add_child(c3)
		for sd in [-1.0, 1.0]:   # corridor side walls
			var c4 = CollisionShape3D.new(); var b4 = BoxShape3D.new(); b4.size = Vector3(1.2, 6, 6.0); c4.shape = b4
			var g = Vector3(cos(ga), 0, sin(ga)); var tn = Vector3(-g.z, 0, g.x)
			c4.position = g * 28.6 + tn * sd * 3.6 + Vector3(0, 3, 0); c4.rotation.y = -ga + PI / 2
			ring.add_child(c4)
	add_child(ring)
	_build_trees()
	_campfire()
	_build_lodge()
	var wt = Game.btier("wall")
	if wt >= 1: _palisade(wt)
	_dressing()
	_town_road()
	_siege_dressing(wt)
	# interactables
	Interactable.new().setup("milepost", Vector3(0, 0, 18), {})
	var board_it = Interactable.new().setup("board", Vector3(-4, 0, 3), {})
	board_it.prompt = "Read the Notice Board"   # v0.7: bounties (and the codex)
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
	Warmup.refuge(self)   # v1.0.2 tech: compile shaders/pipelines (kit, effects, siege creatures) behind a black cover

## Ground tiles + a painted mask: the clearing (R) and worn footpaths between the buildings (G).
func _ground() -> void:
	var n = int(MASK_R * 2)
	var img = Image.create(n, n, false, Image.FORMAT_RGBA8)
	var pathv = PackedFloat32Array(); pathv.resize(n * n)
	var fire = Vector2(0, 3)
	var targets = [Vector2(0, 18), Vector2(0, -1.4), Vector2(-4, 3.5), Vector2(3, -1)]
	targets.append(Vector2(cos(GATE_ANGLES[0]), sin(GATE_ANGLES[0])) * 20.5)   # v0.7: the Town Road to the east gate
	for sid in Game.profile.survivors:
		var b = Data.survivors[sid].building
		if layout.has(b) and b != "lodge": targets.append(Vector2(layout[b].x, layout[b].z) * 0.85)
	for t in targets: _stamp_path(pathv, n, fire, t, 1.25)
	_stamp_path(pathv, n, Vector2(0, 18), Vector2(0, 30), 1.5)
	_stamp_path(pathv, n, Vector2(cos(GATE_ANGLES[0]), sin(GATE_ANGLES[0])) * 20.0, Vector2(cos(GATE_ANGLES[0]), sin(GATE_ANGLES[0])) * 32.0, 1.6)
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
		var in_gate = false
		for ga in GATE_ANGLES:
			if absf(angle_difference(a, ga)) < 0.13 and d < 36.0: in_gate = true
		if in_gate: continue   # v0.5: a trodden lane out of the trees to each siege gate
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
		if _on_path(p) or _near_ward_spot(p, 1.8): continue
		st.append(_xf(p, r.randf() * TAU, Vector3.ONE * r.randf_range(0.7, 1.2)))
	for i in 50:
		var a = r.randf() * TAU; var d = r.randf_range(10.0, 34.0)
		var p = Vector3(cos(a) * d, 0, sin(a) * d)
		if _on_path(p) or _near_ward_spot(p, 1.4): continue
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

func _near_ward_spot(p: Vector3, r: float) -> bool:
	for w in WARD_SPOTS:
		if Vector2(p.x - w.x, p.z - w.z).length() < r: return true
	return false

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
		windows.append(wl)
	# the eleven-and-one candles
	for i in 12:
		Models.part(sb, "cyl", Vector3(0.08, 0.3, 0.08), Vector3(-4.4 + i * 0.8, 4.19, 3.2), Color(0.9, 0.85, 0.7), {})
		Models.part(sb, "sphere", Vector3(0.08, 0.12, 0.08), Vector3(-4.4 + i * 0.8, 4.44, 3.2), (Endless.candle_color() if i == 11 and Game.profile.cycle > 0 else Color(1, 0.8, 0.4)), {"emit": 3.0 + (3.0 if i == 11 and Game.profile.cycle > 0 else 0.0), "noshadow": true})

func _palisade(tier: int) -> void:
	var segs = 34
	var gate_ix = {}
	for gi in gate_count(): gate_ix[GATE_SEG[gi]] = gi
	for i in segs:
		var a = TAU * (i + 0.5) / segs
		var road = absf(a - PI / 2) < 0.16
		var p = Vector3(cos(a), 0, sin(a)) * 22.5
		var sg = Segment.new()
		sg.angle = a
		sg.is_gate = gate_ix.has(i)
		sg.is_road = road
		add_child(sg)
		sg.position = p
		sg.rotation.y = -a + PI / 2 + PI
		sg.setup()
		segments.append(sg)
		if sg.is_gate: _gate_torches(sg)
		if tier >= 3 and i % 4 == 0 and not sg.is_gate and not road:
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
		if not is_instance_valid(f[0]): continue   # (ward braziers come and go)
		var l: OmniLight3D = f[0]
		l.light_energy = f[1] * light_mul * (0.85 + 0.1 * sin(t * 8.0 + f[2]) + 0.05 * sin(t * 21.0 + f[2] * 2.0))
	if fire_flame:
		fire_flame.scale = Vector3(1.0 + 0.08 * sin(t * 11.0), 0.9 + 0.2 * sin(t * 7.3) + 0.08 * sin(t * 17.0), 1.0 + 0.08 * cos(t * 9.0)) * 1.7 * (1.0 + 0.22 * tod)
		fire_flame.rotation.y = t * 0.7
	_siege_process(t)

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
	npcs.append({"rig": rig, "home": rig.position, "day_home": rig.position, "sid": sid, "t": randf() * 5.0, "dir": Vector3.ZERO})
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
		"board":
			if m.has_method("open_board"): m.open_board()   # v0.7: the notice board (bounties; it has a Codex button)
			else: m.open_codex()
		"town_gate":
			if m.has_method("on_town_interact"): m.on_town_interact(it)
			elif m.has_method("go_town"): m.go_town()

func _physics_process(dt: float) -> void:
	for n in npcs:
		n.t -= dt
		if n.t <= 0.0:
			n.t = randf_range(2, 6)
			n.dir = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() if randf() < 0.4 else Vector3.ZERO
		var rig: Rig = n.rig
		if (rig.position - n.home).length() > 2.5: n.dir = (n.home - rig.position).normalized()
		var spd = 2.6 if (rig.position - n.home).length() > 3.0 else 0.8   # hurrying to a post (or back)
		rig.position += n.dir * spd * dt
		if n.dir.length() > 0.1: rig.rotation.y = lerp_angle(rig.rotation.y, atan2(-n.dir.x, -n.dir.z), dt * 4.0)
		rig.tick(dt, spd if n.dir.length() > 0.1 else 0.0, 5.0)

## Summons during a night siege (boss coffins, creature summons, the player's own allies).
func spawn_creature(cid: String, pos: Vector3, lvl: int, team: String = "enemy") -> Enemy:
	var sg = Siege.current
	if sg == null or not Data.creatures.has(cid): return null
	var e := Enemy.new()
	add_child(e)
	if team == "enemy":
		e.siege = sg
		e.siege_gate = 0
	e.setup(cid, lvl, team, pos)
	e.aware = true
	if team == "enemy":
		e.died.connect(sg._on_enemy_died)
		sg.enemies.append(e)
	return e

func on_player_death() -> void:
	pass
func on_enemy_killed(e) -> void:
	pass
func find_path(a: Vector3, b: Vector3) -> Array:
	return []


# ======================================================================== v0.5 Night Siege (world side)
## Contract with core/siege.gd (docs/plans/v0.5.md): set_time_of_day, gate_points, palisade_segments, hearth_point,
## ward_spots, place_ward, clear_wards, post_points. Extras: show_ward_spots, man_posts, night_music, set_dawn.

## Palisade segment indices used as gates (east, west, north; the road south has its own barricade) and their angles.
const GATE_SEG := [0, 17, 25]
const GATE_ANGLES := [TAU * 0.5 / 34.0, TAU * 17.5 / 34.0, TAU * 25.5 / 34.0]
const HEARTH := Vector3(0, 0, 3)
## Marked ward places: three on each gate approach, a pair at the road barricade, two by the fire, two on the flanks.
const WARD_SPOTS := [Vector3(18.4, 0, 3.0), Vector3(18.4, 0, -2.6), Vector3(14.6, 0, 0.3),
	Vector3(-18.4, 0, 3.2), Vector3(-18.4, 0, -2.4), Vector3(-14.6, 0, 0.5),
	Vector3(3.4, 0, -18.6), Vector3(-3.4, 0, -18.6), Vector3(7.2, 0, -11.6), Vector3(-7.2, 0, -11.6),
	Vector3(3.6, 0, 17.6), Vector3(-3.8, 0, 17.4), Vector3(-3.4, 0, 7.0), Vector3(3.6, 0, 6.6),
	Vector3(19.0, 0, -8.6), Vector3(-19.2, 0, -8.4)]

var atmos: Atmos
var tod := 0.0                 # 0 = the refuge's usual evening .. 1 = deep siege night
var dawn := false              # palette for the way back down (set automatically when t falls from night)
var night_music := ""          # "" | "siege" | "knocker": Sfx plays mus_<key> in the refuge while set
var segments: Array[Node3D] = []
var _gate_fx: Array = []       # [{light, flames: [...]}] per gate, lit after dusk
var _night_nodes: Array = []   # dressing that only stands on siege nights (posts, ward marks, gate markers, road barricade)
var _spot_marks: Array = []    # [mark node, glow mesh] per ward spot
var _wards := {}               # spot index -> ward node
var _posts := {}               # survivor id -> Vector3
var _manned := false
var _spots_lit := false
var _spots_forced := false
var _bell: Node3D
var _salt_mat: ShaderMaterial
var _glow_mat: ShaderMaterial

## A run of palisade (or a gate) that creatures can break. set_damage(frac): frac is damage taken, 0 = whole,
## 1 = broken (mesh swaps through two damage states; at 1 the collision goes and a gap opens). hp_frac = 1 - damage.
class Segment extends StaticBody3D:
	var hp_frac := 1.0
	var angle := 0.0
	var is_gate := false
	var is_road := false     # the barricade across the road south: only stands on siege nights
	var broken := false
	var mesh: MeshInstance3D
	var shape: CollisionShape3D
	var _state := -1
	func setup() -> void:
		collision_layer = 1
		add_to_group("palisade")
		shape = CollisionShape3D.new()
		var bs = BoxShape3D.new(); bs.size = Vector3(4.1, 3.4, 0.6)
		shape.shape = bs; shape.position = Vector3(0, 1.7, 0)
		add_child(shape)
		mesh = MeshInstance3D.new()
		add_child(mesh)
		_apply()
		if is_road: set_standing(false)
	func base_name() -> String:
		return "palisade_gate" if is_gate else "palisade"
	func set_damage(frac: float) -> void:
		var d = clampf(frac, 0.0, 1.0)
		var was = 1.0 - hp_frac
		hp_frac = 1.0 - d
		if d > was + 0.001 and visible:
			# struck: the timber shudders
			var tw = create_tween()
			mesh.position = Vector3.ZERO
			tw.tween_property(mesh, "position", Vector3(randf_range(-0.06, 0.06), 0, randf_range(-0.08, 0.08)), 0.05)
			tw.tween_property(mesh, "position", Vector3.ZERO, 0.12)
		_apply()
	func _apply() -> void:
		var d = 1.0 - hp_frac
		var st = 0 if d < 0.34 else (1 if d < 0.999 else 2)
		broken = st == 2
		shape.disabled = broken or not visible or (opened and st == 0)
		var key = st + (10 if opened and st == 0 else 0)
		if key == _state: return
		_state = key
		mesh.mesh = Props.mesh("palisade_gate_open" if key == 10 else base_name() + ("" if st == 0 else "_dmg%d" % st))
	## v0.7: the east gate stands open by day (the Town Road); barred whenever the refuge's day turns
	var opened := false
	func set_open(on: bool) -> void:
		if not is_gate or on == opened: return
		opened = on
		_apply()
	func set_standing(on: bool) -> void:
		visible = on
		shape.disabled = broken or not on

func gate_count() -> int:
	return 3 if Game.btier("wall") >= 2 else 2

# ---------------------------------------------------------------- contract
func set_time_of_day(t: float) -> void:
	t = clampf(t, 0.0, 1.0)
	if t < tod - 0.001 and tod > 0.6: dawn = true      # coming back down from deep night: dawn palette
	elif t > tod + 0.001 and tod < 0.05: dawn = false  # going up from the evening: dusk palette
	if t <= 0.001: dawn = false
	tod = t
	if atmos: atmos.set_tod(t, dawn)
	light_mul = 1.0 + 0.75 * t
	for wl in windows:
		if is_instance_valid(wl): wl.light_energy = 1.0 + 1.6 * t
	Props.night_glow(t)
	var on = t > 0.02
	for n in _night_nodes:
		if is_instance_valid(n):
			if n is Segment: n.set_standing(on)
			else: n.visible = on
	for g in _gate_fx:
		var lit = t > 0.15
		for f in g.flames: f.visible = lit
		if g.light: g.light.visible = lit
	_set_town_gate(t <= 0.02)
	if t > 0.55 and not _manned: man_posts(true)
	elif t < 0.25 and _manned: man_posts(false)

func set_dawn(on: bool) -> void:
	dawn = on
	if atmos: atmos.set_tod(tod, dawn)

func gate_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for gi in gate_count():
		var a: float = GATE_ANGLES[gi]
		out.append(Vector3(cos(a), 0, sin(a)) * 29.0)
	return out

func palisade_segments() -> Array[Node3D]:
	return segments

func hearth_point() -> Vector3:
	return HEARTH

func ward_spots() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for v in WARD_SPOTS: out.append(v)
	return out

func post_points() -> Dictionary:
	return _posts.duplicate()

func place_ward(kind: String, idx: int) -> Node3D:
	if idx < 0 or idx >= WARD_SPOTS.size(): return null
	flicker = flicker.filter(func(f): return is_instance_valid(f[0]))
	if _wards.has(idx) and is_instance_valid(_wards[idx]): _wards[idx].queue_free()
	var pos: Vector3 = WARD_SPOTS[idx]
	var a = atan2(pos.z, pos.x)
	var n = Node3D.new()
	n.name = "ward_%s_%d" % [kind, idx]
	n.add_to_group("wards")
	n.set_meta("kind", kind); n.set_meta("idx", idx)
	add_child(n)
	n.position = pos
	n.rotation.y = -a + PI / 2 + PI   # long axis across the approach, like the palisade
	match kind:
		"salt":
			var mi = Props.add(n, "salt_line", Vector3.ZERO, 0.0, 1.0, false)
			mi.material_override = _salt_material()
		"caltrops":
			Props.add(n, "caltrops", Vector3.ZERO, 0.0, 1.0, false)
		"brazier":
			Props.add(n, "ward_brazier", Vector3.ZERO, 0.0, 1.0, true)
			var fl = Props.add(n, "flame", Vector3(0, 1.48, 0), 0.0, 0.55, false)
			fl.set_meta("flame", true)
			var l = Fx.fx_light(n, Color(1.0, 0.66, 0.32), 2.6, 8.5)   # phone light budget: no light when over the cap
			if l:
				l.position = Vector3(0, 2.0, 0)
				flicker.append([l, 2.6, float(idx) * 1.7])
		_:
			Props.add(n, "ward_mark", Vector3.ZERO)
	# set down with a little weight
	n.scale = Vector3(1.0, 0.2, 1.0)
	var tw = n.create_tween()
	tw.tween_property(n, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_wards[idx] = n
	_update_spot(idx)
	return n

func clear_wards() -> void:
	flicker = flicker.filter(func(f): return is_instance_valid(f[0]) and not f[0].get_parent().is_in_group("wards"))
	for k in _wards.keys():
		var n = _wards[k]
		if is_instance_valid(n): n.queue_free()
	_wards.clear()
	for i in _spot_marks.size(): _update_spot(i)

# ---------------------------------------------------------------- extras for the siege helper
## Pulse the empty ward spots (prep / build mode).
func show_ward_spots(on: bool) -> void:
	_spots_forced = on
	_set_spots_lit(on)

func _set_spots_lit(on: bool) -> void:
	if on == _spots_lit: return
	_spots_lit = on
	for i in _spot_marks.size(): _update_spot(i)

func ward_at(idx: int) -> Node3D:
	var n = _wards.get(idx)
	return n if is_instance_valid(n) else null

## Survivors walk to their posts on the wall (on) or back to their workplaces (off). Automatic with time of day.
func man_posts(on: bool) -> void:
	_manned = on
	for n in npcs:
		n.home = _posts.get(n.sid, n.day_home) if on else n.day_home
		n.t = 0.0

## Toll the refuge bell: the bell swings (the sound is the siege helper's Sfx call, "siege_bell").
func ring_bell() -> void:
	if not is_instance_valid(_bell): return
	var tw = _bell.create_tween()
	for k in 3:
		tw.tween_property(_bell, "rotation:z", 0.22, 0.35).set_trans(Tween.TRANS_SINE)
		tw.tween_property(_bell, "rotation:z", -0.18, 0.4).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_bell, "rotation:z", 0.0, 0.6).set_trans(Tween.TRANS_SINE)

func bell_point() -> Vector3:
	return BELL_POS

# ---------------------------------------------------------------- building it
const BELL_POS := Vector3(8.6, 0, 2.2)

func _siege_dressing(tier: int) -> void:
	# the bell that calls the night (always there: it is how the refuge says "close the gates")
	var bp = Node3D.new(); add_child(bp); bp.position = BELL_POS; bp.rotation.y = 0.5
	Props.add(bp, "bell_post", Vector3.ZERO)
	_bell = bp
	var sb = StaticBody3D.new(); sb.collision_layer = 1; bp.add_child(sb)
	for sx in [-0.95, 0.95]:
		var cs = CollisionShape3D.new(); var bs = BoxShape3D.new(); bs.size = Vector3(0.3, 3.5, 1.2); cs.shape = bs; cs.position = Vector3(sx, 1.75, 0); sb.add_child(cs)
	# gate markers out in the treeline: where the night comes from
	for gi in gate_count():
		var a: float = GATE_ANGLES[gi]
		var g = Vector3(cos(a), 0, sin(a)); var tn = Vector3(-g.z, 0, g.x)
		for sd in [-1.0, 1.0]:
			var m = Props.add(self, "gate_marker", g * 27.6 + tn * sd * 2.6, -a + PI / 2 + (0.3 * sd), 1.0, true)
			m.visible = false
			_night_nodes.append(m)
	# ward spots (chalk and stone rings) with a pulsing ring for build mode
	for i in WARD_SPOTS.size():
		var pos: Vector3 = WARD_SPOTS[i]
		var mk = Props.add(self, "ward_mark", pos, randf() * TAU, 1.0, false)
		mk.visible = false
		_night_nodes.append(mk)
		var gl = MeshInstance3D.new()
		var cm = PlaneMesh.new(); cm.size = Vector2(1.9, 1.9)
		gl.mesh = cm
		gl.material_override = _spot_glow_material()
		gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gl.position = pos + Vector3(0, 0.04, 0)
		gl.visible = false
		add_child(gl)
		_spot_marks.append([mk, gl])
	# survivors' posts on the wall line
	_posts = {}
	var used: Array = []
	for sid in Game.profile.survivors:
		var b: String = Data.survivors[sid].building
		var bpos: Vector3 = layout.get(b, Vector3(3, 0, -1))
		var pp: Vector3
		var stand = true
		if b == "tower":
			var to_fire = (HEARTH - bpos).normalized()
			pp = bpos + to_fire * 2.4; stand = false     # the scout climbs the watchtower's foot
		elif b == "lodge":
			pp = Vector3(2.4, 0, 0.4); stand = false     # the quartermaster keeps the hearth
		else:
			var a = atan2(bpos.z, bpos.x)
			for u in used:
				if absf(angle_difference(a, u)) < 0.3: a += 0.32
			used.append(a)
			pp = Vector3(cos(a), 0, sin(a)) * 17.6
		_posts[sid] = pp
		if stand:
			var a2 = atan2(pp.z, pp.x)
			var ps = Props.add(self, "post_stand", pp + Vector3(cos(a2), 0, sin(a2)) * 0.9, -a2 + PI / 2 + PI, 1.0, true)
			ps.visible = false
			_night_nodes.append(ps)
	# the road barricade (a palisade run across the road: the milepost is shut until dawn)
	if tier >= 1:
		for sg in segments:
			if sg.is_road: _night_nodes.append(sg)

func _gate_torches(sg: Node3D) -> void:
	var fl: Array = []
	for sx in [-1.95, 1.95]:
		# torch cups sit on the inside face of the gate posts (gate-local -z in Godot = Blender +y... inside is +z)
		var f = Props.add(sg, "flame", Vector3(sx, 3.22, 0.34), 0.0, 0.45, false)
		f.visible = false
		fl.append(f)
	var l: OmniLight3D = null
	if Props.quality > 0:
		l = OmniLight3D.new(); l.light_color = Color(1, 0.6, 0.28); l.light_energy = 3.0; l.omni_range = 9.5; l.omni_attenuation = 1.2
		sg.add_child(l); l.position = Vector3(0, 3.2, 1.0); l.visible = false
		flicker.append([l, 3.0, sg.angle * 5.0])
	_gate_fx.append({"light": l, "flames": fl})

func _update_spot(i: int) -> void:
	if i < 0 or i >= _spot_marks.size(): return
	var filled = _wards.has(i) and is_instance_valid(_wards[i])
	_spot_marks[i][1].visible = _spots_lit and not filled

func _siege_process(t: float) -> void:
	var sc = Siege.current
	_set_spots_lit(_spots_forced or (sc != null and is_instance_valid(sc) and sc.in_prep()))
	if _spots_lit and _glow_mat:
		_glow_mat.set_shader_parameter("pulse", 0.6 + 0.4 * sin(t * 4.0))
	if tod > 0.15:
		for g in _gate_fx:
			for f in g.flames:
				f.scale = Vector3(1.0 + 0.1 * sin(t * 13.0 + f.position.x), 1.0 + 0.25 * sin(t * 9.0 + f.position.x * 3.0), 1.0) * 0.45 * (0.9 + 0.3 * tod)

func _salt_material() -> ShaderMaterial:
	if _salt_mat: return _salt_mat
	var sh = Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;
uniform float glint = 1.0;
varying vec3 wpos;
float h(vec3 p) { return fract(sin(dot(floor(p), vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	ALBEDO = COLOR.rgb * 0.95;
	ROUGHNESS = 0.35;
	SPECULAR = 0.8;
	// salt crystals: tiny facets that wink as the view moves over them
	vec3 cell = wpos * 55.0;
	float r = h(cell);
	vec3 cdir = normalize(vec3(h(cell + 1.3) - 0.5, 1.0, h(cell + 2.7) - 0.5));
	float facing = pow(max(dot(reflect(-VIEW, NORMAL), (VIEW_MATRIX * vec4(cdir, 0.0)).xyz), 0.0), 24.0);
	float spark = step(0.86, r) * facing;
	EMISSION = vec3(0.9, 0.95, 1.0) * (spark * 3.5 * glint + 0.06);
}"""
	_salt_mat = ShaderMaterial.new(); _salt_mat.shader = sh
	return _salt_mat

func _spot_glow_material() -> ShaderMaterial:
	if _glow_mat: return _glow_mat
	var sh = Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float pulse = 1.0;
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float ring = smoothstep(0.62, 0.86, d) * smoothstep(1.0, 0.88, d);
	float fill = (1.0 - smoothstep(0.0, 0.85, d)) * 0.12;
	ALBEDO = vec3(0.95, 0.8, 0.45) * (ring * 1.6 + fill) * pulse;
	ALPHA = 1.0;
}"""
	_glow_mat = ShaderMaterial.new(); _glow_mat.shader = sh
	return _glow_mat

func _exit_tree() -> void:
	Props.night_glow(0.0)


# ======================================================================== v0.7 The Town Road (townart)
## The east siege gate doubles as the way into Ashwick proper: open by day, barred the moment dusk begins.
## Beyond it, in the gate corridor, an iron arch lettered ASHWICK and the "town_gate" Interactable (main.on_town_interact).
var _town_it: Interactable
var _town_nodes: Array = []

func _town_road() -> void:
	var a: float = GATE_ANGLES[0]
	var g = Vector3(cos(a), 0, sin(a)); var tn = Vector3(-g.z, 0, g.x)
	var yaw = atan2(-g.x, -g.z)   # the arch's front (+z) faces back toward the fire
	var ap = g * 30.0
	Props.add(self, "town_arch", ap, yaw)
	var lb = Label3D.new()
	lb.text = "ASHWICK"; lb.font_size = 72; lb.pixel_size = 0.007; lb.outline_size = 8
	lb.modulate = Color(0.78, 0.72, 0.6); lb.outline_modulate = Color(0.06, 0.05, 0.04)
	lb.position = ap + Vector3(0, 3.56, 0) - g * 0.06; lb.rotation.y = yaw
	add_child(lb)
	var l = OmniLight3D.new(); l.light_color = Color(1.0, 0.72, 0.38); l.light_energy = 2.2; l.omni_range = 11.0
	add_child(l); l.position = ap + Vector3(0, 2.8, 0) - g * 0.8
	flicker.append([l, 2.2, 3.3])
	var gl = OmniLight3D.new(); gl.light_color = Color(1.0, 0.7, 0.4); gl.light_energy = 1.1; gl.omni_range = 7.0   # a lantern on the open gate post
	add_child(gl); gl.position = g * 21.6 + tn * 2.2 + Vector3(0, 2.6, 0)
	flicker.append([gl, 1.1, 5.1])
	Props.add(self, "town_signpost", g * 24.2 + tn * 2.6, yaw + PI / 2, 0.9)
	_town_it = Interactable.new().setup("town_gate", g * 28.4, {})
	_town_it.prompt = "Take the Town Road to Ashwick"
	_town_it.radius = 3.0
	_set_town_gate(tod <= 0.02)

func _set_town_gate(open: bool) -> void:
	for sg in segments:
		if is_instance_valid(sg) and sg.is_gate and absf(angle_difference(sg.angle, GATE_ANGLES[0])) < 0.15:
			sg.set_open(open)
	if is_instance_valid(_town_it): _town_it.prompt = "Take the Town Road to Ashwick" if open else ""

## Where the player stands when they come back from the town (just inside the east gate, facing the fire).
func town_gate_point() -> Vector3:
	var a: float = GATE_ANGLES[0]
	return Vector3(cos(a), 0, sin(a)) * 20.0 + Vector3(0, 0.1, 0)
