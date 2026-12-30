class_name Forest extends Node3D
## Seeded forest: 3x3 zones of 80 m, joined by paths, wrapped at the edges (every road returns).
const Z := 80.0; const HALF := 120.0; const TC := 4.0; const TN := 64; const MS := 260.0
var rng := RandomNumberGenerator.new(); var b: Dictionary; var grid := {}; var mask: Image; var noise_tex: NoiseTexture2D; var zones := []; var nodes: Array = []; var bell := Vector3.ZERO; var density := 1.0; var env: Environment; var sun: DirectionalLight3D; var clear := []
func build(biome: Dictionary, sd: int, kind := "forest") -> void:
	b = biome; rng.seed = sd; density = [0.6, 0.85, 1.0][int(Game.setting("gfx", 1))]; mask = Image.create(260, 260, false, Image.FORMAT_RGB8)
	var kinds := Places.pick(b, rng) if kind == "forest" else ["camp", "ruins", "cabins", "graves", "water", "stones", "deep", "camp"]
	for i in 9: zones.append({"c": Vector3((i % 3 - 1) * Z + (0.0 if i == 4 else rng.randf_range(-14, 14)), 0, (i / 3 - 1) * Z + (0.0 if i == 4 else rng.randf_range(-14, 14))), "kind": "arena" if i == 4 else kinds[i if i < 4 else i - 1]})
	for i in 9: # paths: grid edges, a few dropped
		if i % 3 < 2: _path(zones[i].c, zones[i + 1].c)
		if i < 6 and (rng.randf() < 0.8 or i in [1, 3, 4]): _path(zones[i].c, zones[i + 3].c)
	for i in [1, 3, 5, 7]: _path(zones[i].c, zones[i].c + (zones[i].c - zones[4].c).normalized() * 60)
	_blob(Vector3.ZERO, 21, 2)
	for z in zones: if z.kind != "arena": _blob(z.c, 12 if z.kind != "cut" else 7.5, 2); if z.kind == "water" or z.kind in Places.WET or (b.name.contains("Marsh") and not z.kind in ["yard", "cabins"] and rng.randf() < 0.6): z.w = z.c + Vector3(rng.randf_range(-9, 9), 0, rng.randf_range(12, 18) * (-1.0 if z.kind == "steeple" else 1.0)); _blob(z.w, 8, 1)
	_ground(); _atmos()
	if kind == "forest": _landmarks()
	elif kind == "raid": _raid()
	elif kind == "square": _square()
	else: _siege()
	_scatter()
func _path(a: Vector3, c: Vector3) -> void:
	var m := (a + c) * 0.5 + Vector3(rng.randf_range(-12, 12), 0, rng.randf_range(-12, 12)); var L := int(a.distance_to(c) / 1.2)
	for i in L + 1: var t := float(i) / L; _dab(a.lerp(m, t).lerp(m.lerp(c, t), t), 3.2, 0)
func _blob(c: Vector3, r: float, ch: int) -> void: for i in 7: var a := i * 0.9; _dab(c + Vector3(cos(a), 0, sin(a)) * r * 0.35, r * rng.randf_range(0.6, 0.85), ch)
func _dab(c: Vector3, r: float, ch: int) -> void:
	for y in range(int(c.z - r), int(c.z + r) + 1): for x in range(int(c.x - r), int(c.x + r) + 1):
		var u := x + 130; var v := y + 130; if u < 0 or v < 0 or u >= 260 or v >= 260: continue
		var k := clampf(1.4 - Vector2(x - c.x, y - c.z).length() / r * 1.0, 0, 1); var q := mask.get_pixel(u, v); q[ch] = maxf(q[ch], k); mask.set_pixel(u, v, q)
func at(x: float, z: float) -> Color: return mask.get_pixel(clampi(int(x + 130), 0, 259), clampi(int(z + 130), 0, 259))
var gmat: ShaderMaterial
func _ground() -> void:
	noise_tex = NoiseTexture2D.new(); noise_tex.width = 256; noise_tex.height = 256; noise_tex.seamless = true; noise_tex.generate_mipmaps = true; var fn := FastNoiseLite.new(); fn.frequency = 0.016; fn.fractal_octaves = 5; fn.seed = 5; noise_tex.noise = fn
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/ground.gdshader"); m.set_shader_parameter("noise", noise_tex); m.set_shader_parameter("mask", ImageTexture.create_from_image(mask)); m.set_shader_parameter("ember", float(b.ember)); m.set_shader_parameter("tex", load("res://assets/tex/ground_%s.webp" % b.get("ground", "pines"))); m.set_shader_parameter("ntex", load("res://assets/tex/ground_%s_n.webp" % b.get("ground", "pines"))); m.set_shader_parameter("fine", int(Game.setting("gfx", 1)) > 0)
	for k in ["c0", "c1", "path", "water"]: m.set_shader_parameter(k, Color(b[k]))
	gmat = m; var pm := PlaneMesh.new(); pm.size = Vector2(16, 16) # in pieces, because one mesh can only be lit by eight lamps
	var small := PlaneMesh.new(); small.size = Vector2(8, 8); var town: bool = b.get("ground", "") == "town"
	for x in 24: for z in 24: # smaller still where the street lamps stand close together
		var c := Vector3(x * 16 - 184, 0, z * 16 - 184); var fine := town and c.length() < 42
		for k in 4 if fine else 1: var mi := MeshInstance3D.new(); mi.mesh = small if fine else pm; mi.material_override = m; mi.position = c + (Vector3((k % 2) * 8 - 4, 0, (k / 2) * 8 - 4) if fine else Vector3.ZERO); mi.visibility_range_end = 95; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
var air: Air
func _atmos() -> void: air = Air.new(); add_child(air); air.setup(self); env = air.env; sun = air.sun
func prop(n: String, p: Vector3, r := 0.0, rad := 0.0, s := 1.0) -> Node3D:
	var o := Models.inst(n); o.position = p; o.rotation.y = r; o.scale = Vector3.ONE * s; add_child(o); if rad > 0: block(p.x, p.z, rad); clear.append(Vector3(p.x, p.z, maxf(rad, 0.8) + 1.5))
	for m: MeshInstance3D in Models.meshes(o): m.visibility_range_end = 62
	return o
func block(x: float, z: float, r: float, low := false) -> void: ## low: the hero walks round it, the forest's own go over
	for gx in range(int(floor((x - r - 0.5) / TC)), int(floor((x + r + 0.5) / TC)) + 1): for gz in range(int(floor((z - r - 0.5) / TC)), int(floor((z + r + 0.5) / TC)) + 1):
		var k := gx * 1000 + gz; if not grid.has(k): grid[k] = PackedFloat32Array()
		grid[k].append_array(PackedFloat32Array([x, z, -r if low else r]))
func unblock(x: float, z: float) -> void: ## forget whatever was solid at exactly this spot
	for k in grid:
		var a: PackedFloat32Array = grid[k]; var o := PackedFloat32Array(); for i in range(0, a.size(), 3): if absf(a[i] - x) > 0.01 or absf(a[i + 1] - z) > 0.01: o.append_array(a.slice(i, i + 3))
		grid[k] = o
var hill: Massif
func lie(x: float, z: float) -> float: return hill.ground(x, z) if hill else 0.0 ## the soil itself, for feet and roots
func high(x: float, z: float) -> float: return hill.high(x, z) if hill else 0.0
func push(x: float, z: float, r: float, climbs := false) -> Vector2: ## the hill stops the hero and anything placed. The forest's own go over it
	if hill and not climbs and absf(x - hill.c.x) < 44 and absf(z - hill.c.z) < 44: var h := hill.hold(x, z, r); x = h.x; z = h.y
	var c = grid.get(int(floor(x / TC)) * 1000 + int(floor(z / TC)))
	if c != null:
		var i := 0
		while i < c.size():
			if climbs and c[i + 2] < 0: i += 3; continue
			var dx: float = x - c[i]; var dz: float = z - c[i + 1]; var R: float = absf(c[i + 2]) + r; var q := dx * dx + dz * dz
			if q < R * R: q = sqrt(q) + 0.0001; x = c[i] + dx / q * R; z = c[i + 1] + dz / q * R
			i += 3
	if hill and not climbs and absf(x - hill.c.x) < 44 and absf(z - hill.c.z) < 44: return hill.hold(x, z, r) # a boulder may not shove anyone into the cliff
	return Vector2(x, z)
func _landmarks() -> void:
	prop("shrine", Vector3(0, 0, -7), 0, 2.2); bell = Vector3(0, 0, -7); for i in 6: var a := i * TAU / 6 + 0.3; prop("pillar", Vector3(cos(a), 0, sin(a)) * 21.5, a, 0.6)
	for z in zones: if z.kind == "cut": hill = Massif.new(); add_child(hill); hill.setup(self, z.c)
	for z in zones:
		var c: Vector3 = z.c; if Db.t.places.has(z.kind): Places.build(self, z); continue
		match z.kind:
			"camp": litter(c, ["crate", "barrel", "crate", "bucket", "lantern", "barrel", "log"], 5, 9); prop("camp", c + Vector3(3, 0, 0), rng.randf() * TAU, 1.0); prop("cart", c + Vector3(-5, 0, 4), rng.randf() * TAU, 1.0); prop("camp", c + Vector3(-4, 0, -5), rng.randf() * TAU, 1.0)
			"ruins":
				prop("statue", c, rng.randf() * TAU, 1.1, 1.2); litter(c, ["rock0", "rock1", "roots", "barrel"], 8, 11)
				for i in 5: var a := i * 1.25 + rng.randf(); prop("ruin", c + Vector3(cos(a), 0, sin(a)) * rng.randf_range(6, 10), -a + PI / 2, 1.6); prop("pillar", c + Vector3(cos(a + 0.6), 0, sin(a + 0.6)) * 6, a, 0.6)
			"cabins":
				litter(c, ["barrel", "crate", "bucket", "stump", "log", "crate", "fence", "fence"], 5, 10)
				for i in 2: var a := i * PI + rng.randf(); var p := c + Vector3(cos(a), 0, sin(a)) * 8; prop("cabin", p, atan2(c.x - p.x, c.z - p.z), 2.3)
			"graves":
				prop("statue", c + Vector3(0, 0, -7), 0, 1.0, 1.35); litter(c, ["lantern", "lantern", "stump", "fence", "fence", "fence"], 7, 10)
				for i in 11: prop("grave", c + Vector3((i % 4 - 1.5) * 3.2, 0, (i / 4 - 1) * 3.6), rng.randf_range(-0.2, 0.2), 0.4)
			"stones": for i in 8: var a := i * TAU / 8; prop("rock0", c + Vector3(cos(a), 0, sin(a)) * 8, a, 1.0, rng.randf_range(1.2, 1.9))
			"deep": litter(c, ["log", "roots", "stump", "stump", "rock2", "rock3"], 4, 10)
			"water": litter(c, ["log", "bucket", "cart", "rock1"], 6, 10)
	# loot nodes
	var pool: Array = b.nodes
	for i in 46:
		var p := _free(8); var k: String = pool[rng.randi() % pool.size()]
		if k != "fish": _node(k, p)
	for z in zones: if z.has("w"): for i in 2: _node("fish", z.w + Vector3(i * 4 - 2, 0, rng.randf_range(-2, 2)))
	for i in 5: _node("deer", _free(20))
	for i in 5: _node("relic", _free(20))
	for i in 5: _node("chest", zones[[0, 1, 2, 3, 5, 6, 7, 8][rng.randi() % 8]].c + Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6)))
	var ns := 2 + (1 if rng.randf() < 0.5 + TownSim.crew("scout") * 0.3 else 0) + (1 if rng.randf() < 0.25 else 0)
	for z in zones: if z.kind == "cabins" and ns > 0: ns -= 1; nodes.append({"k": "cabin", "p": z.c + Vector3(0, 0, 0), "done": false, "node": prop("cage", z.c, 0, 1.1)})
	for i in ns: _node("cage", _free(25))
	_hollows(); _events()
	for q in [["den", 0.8, 1.0], ["vault", 0.65, 0.9]]: if rng.randf() < q[1]: var p := _free(34); nodes.append({"k": q[0], "p": p + Vector3(0, 0, 1.6), "done": false, "node": null}); prop(q[0], p, 0, q[2])
func _hollows() -> void: ## three trees with doors in them. One is always a lair
	var K: Array = ["lair", "lair" if rng.randf() < 0.5 else "portal", ["place", "place", "portal", "lair"][rng.randi() % 4]]
	for k in K: var p := _free(46); nodes.append({"k": "hollow", "in": k, "p": p + Vector3(0, 0, 1.4), "done": false, "node": null}); var n := prop("hollow", p, 0, 1.7); var l := OmniLight3D.new(); l.light_color = Color("ffa050"); l.light_energy = 3.2; l.omni_range = 8; l.position = Vector3(0, 1.6, 2.0); l.distance_fade_enabled = true; l.distance_fade_begin = 40; l.distance_fade_length = 10; n.add_child(l)
func _events() -> void: ## three of the five kinds of trouble
	var E := ["ev_shrine", "ev_caravan", "ev_hunt", "ev_chest", "ev_lamps"]; var M := {"ev_shrine": "pillar", "ev_caravan": "cart", "ev_hunt": "camp", "ev_chest": "chest", "ev_lamps": "lamp"}
	for i in range(4, 0, -1): var j := rng.randi() % (i + 1); var x = E[i]; E[i] = E[j]; E[j] = x
	for i in 3:
		var p := _free(30); nodes.append({"k": E[i], "p": p, "done": false, "node": null}); var n := prop(M[E[i]], p + Vector3(0, 0, -1.3), 0, 0.8)
		if E[i] == "ev_chest": n.scale = Vector3.ONE * 1.6
		if E[i] in ["ev_shrine", "ev_lamps"]: var l := OmniLight3D.new(); l.light_color = Color(1, 0.12, 0.1) if E[i] == "ev_shrine" else Color(0.4, 0.55, 1); l.light_energy = 3.0; l.omni_range = 7; l.position.y = 1.6; n.add_child(l)
func litter(c: Vector3, what: Array, r0: float, r1: float) -> void: ## the clutter people and time leave round a place
	for i in what.size():
		var a: float = i * TAU / what.size() + rng.randf_range(-0.3, 0.3); var p := c + Vector3(cos(a), 0, sin(a)) * rng.randf_range(r0, r1); if at(p.x, p.z).g > 0.3 or push(p.x, p.z, 0.8).distance_to(Vector2(p.x, p.z)) > 0.01: continue
		var n: String = what[i]; prop(n, p, rng.randf() * TAU if n != "fence" else -a + PI / 2, {"crate": 0.5, "barrel": 0.5, "stump": 0.7, "log": 0.5, "rock2": 1.4, "rock3": 1.4, "roots": 1.1, "rock0": 0.9, "rock1": 0.9, "cart": 1.0}.get(n, 0.0))
func motes(cam: Node3D) -> void: ## embers, fireflies or dust that travel with the camera
	air.fall(cam)
	if Game.setting("gfx", 1) < 1 and not b.ember: return
	var g := GPUParticles3D.new(); g.amount = 90 if b.ember else 44; g.lifetime = 7; g.preprocess = 7; g.local_coords = false; g.visibility_aabb = AABB(Vector3(-20, -14, -24), Vector3(40, 28, 40)); g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new(); pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = Vector3(15, 2.5, 11); pm.gravity = Vector3(0.25, 0.32, 0) if b.ember else Vector3(0.05, 0.02, 0); pm.initial_velocity_min = 0.1; pm.initial_velocity_max = 0.5; pm.spread = 180; pm.turbulence_enabled = true; pm.turbulence_noise_strength = 0.6; pm.turbulence_noise_scale = 3.0; pm.scale_min = 0.4; pm.scale_max = 1.2
	var c := Color("ff7a2a") if b.ember else Color(b.get("mote", "cfe08a")); var gr := Gradient.new(); gr.offsets = [0.0, 0.2, 0.45, 0.6, 0.8, 1.0]; gr.colors = [Color(c, 0), c, Color(c, 0.25), c, Color(c, 0.4), Color(c, 0)]; var gt := GradientTexture1D.new(); gt.gradient = gr; pm.color_ramp = gt; g.process_material = pm
	var q := QuadMesh.new(); q.size = Vector2.ONE * (0.075 if b.ember else 0.09); var mt := StandardMaterial3D.new(); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; mt.billboard_keep_scale = true; mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; mt.vertex_color_use_as_albedo = true; mt.disable_fog = true
	var rt := GradientTexture2D.new(); rt.width = 32; rt.height = 32; rt.fill = GradientTexture2D.FILL_RADIAL; rt.fill_from = Vector2(0.5, 0.5); rt.fill_to = Vector2(0.5, 0.0); var g2 := Gradient.new(); g2.colors = [Color.WHITE, Color(1, 1, 1, 0)]; rt.gradient = g2; mt.albedo_texture = rt; q.material = mt; g.draw_pass_1 = q
	cam.add_child(g); g.position = Vector3(0, -1.5, -19)
func _free(m: float) -> Vector3:
	for t in 30: var p := Vector3(rng.randf_range(-112, 112), 0, rng.randf_range(-112, 112)); var q := at(p.x, p.z); if q.g < 0.3 and p.length() > 24 and push(p.x, p.z, 1.2).distance_to(Vector2(p.x, p.z)) < 0.01 and nodes.all(func(o): return o.p.distance_to(p) > m * 0.6): return p
	return Vector3(rng.randf_range(-100, 100), 0, 30)
func _node(k: String, p: Vector3) -> void:
	var o: Node3D
	if k == "deer":
		var ac := Actor.new(); add_child(ac); ac.setup("deer", 0.95); ac.position = p; ac.rotation.y = rng.randf() * TAU; o = ac
		for m: MeshInstance3D in ac.parts: m.visibility_range_end = 60
	else: o = prop(k, p, rng.randf() * TAU, 1.0 if k == "cage" else 0.0)
	nodes.append({"k": k, "p": p, "done": false, "node": o})
func _raid() -> void:
	for i in 7: var a := i * TAU / 7; prop(["camp", "b_storehouse", "camp", "b_bunkhouse", "camp", "b_workshop", "cart"][i], Vector3(cos(a), 0, sin(a)) * 17, atan2(-cos(a), -sin(a)), 2.4)
	prop("bonfire", Vector3.ZERO, 0, 0.8); for i in 6: _node(["wood", "iron", "cloth", "chest", "salt", "chest"][i], Vector3(cos(i * 1.05), 0, sin(i * 1.05)) * 9)
func _siege() -> void:
	for i in range(-6, 7): if i != 0: prop(Models.tier("b_walls", TownSim.lvl("walls")), Vector3(i * 4.6, 0, -14), 0, 0.0); for k in 3: block(i * 4.6 + (k - 1) * 1.6, -14, 1.0)
	prop("gate", Vector3(0, 0, -14), 0, 0); for k in 3: block((k - 1) * 1.7, -14.2, 1.1)
	prop(Models.tier("b_chapel", TownSim.lvl("chapel")), Vector3(-9, 0, -27), 0); prop(Models.tier("b_tavern", TownSim.lvl("tavern")), Vector3(9, 0, -26), 0); prop(Models.tier("b_bunkhouse", TownSim.lvl("bunkhouse")), Vector3(22, 0, -25), 0); for x in [-14.0, 14.0]: if TownSim.lvl("watchtower") > 0: prop("b_watchtower", Vector3(x, 0, -17), 0, 1.4)
	for x in [-17.5, -7.5, 7.5, 17.5]: prop("bonfire", Vector3(x, 0, -12), 0, 0.5)
func _square() -> void: ## the middle of Ashwick, as the player has built it, on its last night
	_blob(Vector3.ZERO, 40, 2); prop("b_well", Vector3.ZERO, 0, 1.4, 1.05)
	for k: String in Hub.SLOTS: if TownSim.lvl(k) > 0 and not k in ["well", "farm", "walls", "graveyard"]: var p := Vector3(Hub.SLOTS[k][0], 0, Hub.SLOTS[k][1]) * 1.12; prop(Models.tier(Db.t.buildings[k].model, TownSim.lvl(k)), p, atan2(-p.x, -p.z), {"stage": 2.6, "watchtower": 1.7}.get(k, 3.1), 1.06)
	for q in [["cart", 6, 6, 1.0], ["barrel", 4.6, -4.2, 0.5], ["crate", -5.4, -3.6, 0.6], ["crate", -6.2, 5.2, 0.6], ["cart", -8, 1, 1.0], ["barrel", 7.8, 0.6, 0.5], ["bonfire", 3.5, 8.5, 0.6], ["bonfire", -3.2, -7.2, 0.6], ["statue", 0, -9.5, 0.8]]: prop(q[0], Vector3(q[1], 0, q[2]), q[1] * 0.7, q[3])
const SMALL := ["rock0", "rock1", "bush", "bush", "bush", "stump", "fern", "pebbles", "pebbles"]; const SOFT := ["grass", "grass1", "bush", "fern", "flowers"]; const BIG := ["rock2", "rock3", "log", "roots", "stump"]
func _scatter() -> void: # chunked MultiMeshes: frustum + distance culled, grass drops out early (LOD)
	var ch := {}
	var put := func(n: String, p: Vector3, s: float):
		var k := "%s|%d|%d" % [n, floori(p.x / 40), floori(p.z / 40)]
		if not ch.has(k): ch[k] = []
		ch[k].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.85, 1.2), s)), p))
	var fn := FastNoiseLite.new(); fn.seed = rng.randi(); fn.frequency = 0.022; var g := 5.2; var cnt := int(290 / g)
	for i in cnt: for j in cnt:
		var p := Vector3(-145 + i * g + rng.randf_range(-1.9, 1.9), 0, -145 + j * g + rng.randf_range(-1.9, 1.9)); var out := absf(p.x) > HALF or absf(p.z) > HALF; var m := at(p.x, p.z) if not out else Color.BLACK
		if m.r > 0.25 or m.g > 0.2 or m.b > 0.15 or not _open(p): continue
		if hill and hill.dist(p.x, p.z) < 0.8:
			var k := hill._ix(p.x, p.z); if k >= 0 and hill.top[k] - hill.soil[k] < 0.7 and hill.clear_n[k] > 4 and rng.randf() < 0.8: put.call(b.trees[rng.randi() % b.trees.size()], Vector3(p.x, hill.ground(p.x, p.z) - 0.25, p.z), rng.randf_range(0.6, 1.05) * clampf(hill.clear_n[k] / 9.0, 0.6, 1.0)) # the wood goes on up the slope
			continue
		var v := fn.get_noise_2d(p.x, p.z)
		if out or v > -0.05: if out or rng.randf() < 0.72: var s := rng.randf_range(0.8, 1.35); put.call(b.trees[rng.randi() % b.trees.size()], p, s); block(p.x, p.z, 0.42 * s)
		if v > -0.05 and not out and rng.randf() < 0.5 and not b.ember: for q in 3: var a := rng.randf() * TAU; put.call(["fern", "bush", "pebbles", "grass1", "fern", "grass1", "pebbles", "bush", "mushroom"][rng.randi() % 9], p + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.6, 1.5), rng.randf_range(0.5, 1.0)) # things gather at the foot of a tree
		if not out and v < 0.1 and rng.randf() < 0.16: var s := rng.randf_range(0.5, 1.2); put.call(SMALL[rng.randi() % SMALL.size()], p + Vector3(1.6, 0, 1), s)
		elif not out and rng.randf() < 0.05: var n: String = BIG[rng.randi() % BIG.size()]; var s := rng.randf_range(0.8, 1.25); put.call(n, p, s); block(p.x, p.z, {"log": 0.5, "roots": 0.9, "stump": 0.7}.get(n, 1.3) * s)
	for i in int(8000 * density):
		var p := Vector3(rng.randf_range(-124, 124), 0, rng.randf_range(-124, 124)); var m := at(p.x, p.z); if m.r >= 0.4 or m.g >= 0.3 or fn.get_noise_2d(p.x * 3.0, p.z * 3.0) <= -0.12: continue
		p.y = lie(p.x, p.z) - 0.03; if hill and high(p.x, p.z) > p.y + 0.5: continue
		var z := rng.randf(); put.call("fern" if z < b.get("ferns", 0.1) * 0.6 else ("flowers" if z > 0.985 else ("grass1" if z > 0.8 else "grass")), p, rng.randf_range(0.8, 1.6))
	if hill and not b.ember: for i in int(3400 * density): # what grows on the hill
		var p := hill.c + Vector3(rng.randf_range(-42, 42), 0, rng.randf_range(-42, 42)); var h := high(p.x, p.z); if h < 0.12 or at(p.x, p.z).r > 0.3 or fn.get_noise_2d(p.x * 4.0, p.z * 4.0) < -0.05: continue
		var k := hill._ix(p.x, p.z); var dip := 0.0; for q in [-1, 1, -Massif.N, Massif.N]: dip = maxf(dip, absf(hill.top[clampi(k + q, 0, hill.top.size() - 1)] - h))
		if dip > 0.8: continue # only on the flats: nothing hangs off a cliff
		p.y = lie(p.x, p.z) - 0.04 if h - lie(p.x, p.z) < 0.4 else h - 0.12 - dip * 0.35; put.call(("fern" if hill.wet[k] > 0.3 and rng.randf() < 0.6 else ["grass", "grass", "grass1", "grass", "fern", "grass1", "bush", "grass", "fern", "pebbles"][rng.randi() % 10]), p, rng.randf_range(0.55, 1.15))
	var mats := {}
	for k: String in ch:
		var n: String = k.split("|")[0]; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = Models.mesh(n); mm.instance_count = ch[k].size(); for i in ch[k].size(): mm.set_instance_transform(i, ch[k][i])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; var tree: bool = n in b.trees
		if not mats.has(n):
			var soft: bool = n in SOFT; var scan := Models.scan_tex(n) != null; var m: ShaderMaterial = Models.scan(n).duplicate() if scan else Models.surface({"sway": 1.0 if tree or soft else 0.0}); m.set_shader_parameter("occlude", 1.0 if tree or n in BIG else 0.0); m.set_shader_parameter("moss", 0.0 if b.ember else 0.85)
			if soft: m.set_shader_parameter("dull", b.get("dry", 0.35) * 0.5); m.set_shader_parameter("hue", Color(b.get("leaf", "b8c4a8")).lerp(Color.WHITE, 0.55) * 1.0)
			elif tree: m.set_shader_parameter("dull", 0.0)
			else: m.set_shader_parameter("dull", 0.35); m.set_shader_parameter("hue", Color(b.get("stone", "ffffff")))
			mats[n] = m
		mi.material_override = mats[n]; mi.visibility_range_end = 56 if tree else (34 if n in ["grass", "grass1", "flowers", "pebbles", "mushroom", "fern"] else 50); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if tree or n in BIG else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
func _open(p: Vector3) -> bool:
	for c: Vector3 in clear: if Vector2(p.x - c.x, p.z - c.y).length_squared() < c.z * c.z: return false
	return true
