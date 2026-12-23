class_name Level extends Node3D
## Base mission: architecture helpers, objective runner with checkpoints, enemy bookkeeping, cutscenes.
signal finished(result: Dictionary)
var id := 0; var start_stage := 0; var stages: Array = []; var si := -1; var enemies: Array = []; var interactables: Array = []; var player: Player; var over := false; var cine := false; var wetness := 0.0; var env: Environment; var boss: Boss; var screens: Array = []; var evid: Array = []; var geo: Node3D; var region: NavigationRegion3D; var ntex: NoiseTexture2D; var nnorm: NoiseTexture2D; var mats := {}; var ub := BoxMesh.new(); var tokens := 0.0; var clock := 0.0; var st := {"kills": 0, "stealth": 0, "shots": 0, "hits": 0, "damage": 0.0}; var rain: GPUParticles3D; var skip := false; var waves: Array = []; var backdrop := false; var combat_t := 0.0; var spawn_yaw := 0.0; var ccam: Camera3D; var ready_ := false
# ---- override points
func build() -> void: pass
func intro() -> void: pass
func outro() -> void: pass
# ---- lifecycle
func _ready() -> void:
	Game.level = self; Game.approval = Game.data.approval; geo = Node3D.new(); add_child(geo); ub.size = Vector3.ONE; _noise(); build(); randomize() # layouts are seeded, fights are not
	for e in evid: _evidence(e)
	_bake(); await get_tree().physics_frame; await get_tree().physics_frame
	if backdrop: ready_ = true; return
	player = Player.new(); player.position = stages[start_stage].get("cp", Vector3.ZERO); player.yaw = stages[start_stage].get("yaw", spawn_yaw); add_child(player); player.rotation.y = player.yaw; player.wet(wetness)
	for i in start_stage: _apply_done(stages[i])
	if start_stage == 0 and not Game.bot: await intro()
	ready_ = true; next(start_stage)
func _noise() -> void:
	var f := FastNoiseLite.new(); f.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; f.frequency = .012; f.fractal_octaves = 5
	ntex = NoiseTexture2D.new(); ntex.width = 512; ntex.height = 512; ntex.seamless = true; ntex.noise = f; ntex.generate_mipmaps = true
	var g := FastNoiseLite.new(); g.frequency = .06; g.fractal_octaves = 4; nnorm = NoiseTexture2D.new(); nnorm.width = 512; nnorm.height = 512; nnorm.seamless = true; nnorm.noise = g; nnorm.as_normal_map = true; nnorm.bump_strength = 6; nnorm.generate_mipmaps = true
func _bake() -> void:
	region = NavigationRegion3D.new(); var nm := NavigationMesh.new(); nm.agent_radius = .5; nm.agent_height = 1.9; nm.agent_max_climb = .4; nm.cell_size = .25; nm.cell_height = .2; nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS; nm.geometry_collision_mask = 1; nm.filter_baking_aabb = nav_box(); nm.region_min_size = 24
	NavigationServer3D.map_set_cell_height(get_world_3d().navigation_map, .2); var src := NavigationMeshSourceGeometryData3D.new(); NavigationServer3D.parse_source_geometry_data(nm, src, geo); NavigationServer3D.bake_from_source_geometry_data(nm, src); region.navigation_mesh = nm; add_child(region)
func nav_box() -> AABB: return AABB(Vector3(-60, -1, -140), Vector3(120, 9, 280))
# ---- materials & architecture
func surf(c: Color, rough := .7, metal := 0.0, o := {}) -> ShaderMaterial:
	var k := "%s%s%s%s" % [c, rough, metal, o]
	if not mats.has(k):
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/surface.gdshader"); m.set_shader_parameter("color", c); m.set_shader_parameter("rough", rough); m.set_shader_parameter("metal", metal); m.set_shader_parameter("ntex", ntex); m.set_shader_parameter("nnorm", nnorm); m.set_shader_parameter("wet", wetness); for p in o: m.set_shader_parameter(p, o[p])
		mats[k] = m
	return mats[k]
func box(p: Vector3, s: Vector3, m: Material, solid := true, yaw := 0.0, par: Node3D = null) -> MeshInstance3D:
	var i := MeshInstance3D.new(); i.mesh = ub; i.material_override = m; i.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(s), p); (par if par else geo).add_child(i)
	if solid: collide(p, s, yaw)
	return i
func collide(p: Vector3, s: Vector3, yaw := 0.0) -> void: var b := StaticBody3D.new(); b.collision_layer = 1; var c := CollisionShape3D.new(); var x := BoxShape3D.new(); x.size = s; c.shape = x; b.add_child(c); b.transform = Transform3D(Basis(Vector3.UP, yaw), p); geo.add_child(b)
func cyl(p: Vector3, r: float, l: float, m: Material, solid := false, r2 := -1.0, rot := Vector3.ZERO) -> MeshInstance3D:
	var i := MeshInstance3D.new(); var x := CylinderMesh.new(); x.bottom_radius = r; x.top_radius = r if r2 < 0 else r2; x.height = l; x.radial_segments = 32; i.mesh = x; i.material_override = m; i.position = p; i.rotation = rot; geo.add_child(i); if solid: collide(p, Vector3(r * 1.7, l, r * 1.7))
	return i
func tower(p: Vector3, s: Vector3, wall: Color, lit := .35, o := {}) -> MeshInstance3D:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/facade.gdshader"); m.set_shader_parameter("wall", wall); m.set_shader_parameter("lit", lit); m.set_shader_parameter("seed", fmod(absf(p.x * 3.1 + p.z * 1.7), 50.0)); for k in o: m.set_shader_parameter(k, o[k])
	return box(p + Vector3.UP * s.y * .5, s, m, o.get("solid", true))
func emis(c: Color, e := 3.0) -> StandardMaterial3D: return Fx.glow(c, e, false)
func lamp(p: Vector3, c: Color, e := 4.0, r := 12.0, shadow := false) -> OmniLight3D: var l := OmniLight3D.new(); l.position = p; l.light_color = c; l.light_energy = e; l.omni_range = r; l.shadow_enabled = shadow; l.omni_attenuation = 1.3; l.distance_fade_enabled = true; l.distance_fade_begin = 55; l.distance_fade_length = 15; add_child(l); return l
func spot(p: Vector3, look: Vector3, c: Color, e := 10.0, r := 18.0, ang := 40.0, shadow := true) -> SpotLight3D: var l := SpotLight3D.new(); l.position = p; l.light_color = c; l.light_energy = e; l.spot_range = r; l.spot_angle = ang; l.shadow_enabled = shadow; l.light_volumetric_fog_energy = 2.0; l.distance_fade_enabled = true; l.distance_fade_begin = 60; l.distance_fade_shadow = 45; l.distance_fade_length = 15; add_child(l); l.look_at(look, Vector3.UP if absf((look - p).normalized().y) < .98 else Vector3.RIGHT); return l
func streetlight(p: Vector3, side: float, c := Color(1, .68, .36)) -> void:
	var m := surf(Color(.05, .055, .06), .4, .8); cyl(p + Vector3.UP * 3.2, .07, 6.4, m, false, .05); cyl(p + Vector3.UP * .3, .14, .6, m); box(p + Vector3(side * .9, 6.35, 0), Vector3(1.8, .07, .09), m, false); box(p + Vector3(side * 1.7, 6.3, 0), Vector3(.7, .1, .26), m, false); box(p + Vector3(side * 1.7, 6.24, 0), Vector3(.55, .03, .18), emis(c, 7), false); spot(p + Vector3(side * 1.7, 6.2, 0), p + Vector3(side * 1.9, 0, 0), c, 9, 11, 58); collide(p + Vector3.UP * 1.5, Vector3(.3, 3, .3))
func car(p: Vector3, yaw: float, tint := Color.WHITE, wreck := false) -> void:
	var i := MeshInstance3D.new(); i.mesh = load("res://assets/chars/car.res"); i.material_override = Humanoid.material(); i.position = p; i.rotation = Vector3(0, yaw, 0); if wreck: i.rotation.z = PI * .97; i.position.y += 1.38
	geo.add_child(i); i.set_instance_shader_parameter("tint", tint); i.set_instance_shader_parameter("wet", wetness); if wreck: i.set_instance_shader_parameter("glow", 0.0)
	collide(p + Vector3.UP * .5, Vector3(1.85, 1.0, 4.4), yaw); collide(p + Basis(Vector3.UP, yaw) * Vector3(0, 1.05, .2), Vector3(1.5, .7, 2.3), yaw)
func barrier(p: Vector3, yaw := 0.0) -> void: box(p + Vector3.UP * .5, Vector3(2.4, 1.0, .32), surf(Color(.42, .41, .39), .85, 0, {"dirt": .9}), true, yaw); box(p + Vector3.UP * .12, Vector3(2.4, .24, .62), surf(Color(.42, .41, .39), .85, 0, {"dirt": .9}), false, yaw); box(p + Vector3.UP * .82, Vector3(2.41, .16, .33), surf(Color(.8, .5, .04), .6, 0, {"stripes": 2.2, "stripe_color": Color(.03, .03, .03)}), false, yaw)
func crate(p: Vector3, s: Vector3, c := Color(.2, .24, .26), yaw := 0.0) -> void: box(p + Vector3.UP * s.y * .5, s, surf(c, .5, .4, {"panel": .6, "dirt": .8}), true, yaw); box(p + Vector3.UP * s.y * .5, s * Vector3(1.03, .08, 1.03), surf(Color(.05, .05, .06), .5, .7), false, yaw)
func label(t: String, p: Vector3, yaw: float, size := 1.0, c := Color.WHITE, e := 2.5, font := "Anton") -> Label3D:
	var l := Label3D.new(); l.text = t; l.font = load("res://assets/fonts/%s.ttf" % font); l.font_size = 128; l.pixel_size = size / 128.0; l.modulate = Color(c.r * e, c.g * e, c.b * e); l.outline_size = 0; l.position = p; l.rotation.y = yaw; l.double_sided = false; l.shaded = false; add_child(l); return l
func neon(t: String, p: Vector3, yaw: float, size: float, c: Color, e := 4.0) -> void: label(t, p, yaw, size, c, e); lamp(p + Basis(Vector3.UP, yaw) * Vector3(0, 0, 1.2), c, 2.5, 9)
func screen(p: Vector3, s: Vector2, yaw: float, ad: String, lk: String, frame := true, light := true) -> ShaderMaterial:
	var i := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = s; i.mesh = q; var m := ShaderMaterial.new(); m.shader = load("res://shaders/screen.gdshader"); m.set_shader_parameter("ad", load("res://assets/posters/%s.png" % ad)); m.set_shader_parameter("leak", load("res://assets/posters/%s.png" % lk)); m.set_shader_parameter("leds", s * 28); i.material_override = m; i.position = p; i.rotation.y = yaw; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(i); var b := Basis(Vector3.UP, yaw)
	if frame: box(p - b * Vector3(0, 0, .2), Vector3(s.x + .4, s.y + .4, .34), surf(Color(.03, .03, .035), .4, .8), false, yaw)
	if light: var l := lamp(p + b * Vector3(0, -s.y * .1, 2.2), {"ad_ballast": Color(1, .65, .35), "ad_glasswing": Color(.5, .9, 1), "ad_marquee": Color(1, .5, .3), "ad_corp": Color(.8, 1, .95), "ad_ins": Color(.4, .65, 1)}[ad], s.x * .8, s.x * 1.7); m.set_meta("l", l)
	screens.append(m); return m
func hack(list: Array) -> void:
	for m in list: m.set_shader_parameter("hack", 0.0); var t := create_tween(); t.tween_method(func(v: float) -> void: m.set_shader_parameter("hack", v), 0.0, 1.0, 1.4); if m.has_meta("l"): t.parallel().tween_property(m.get_meta("l"), "light_color", Color(1, .92, .78), 1.4)
func terminal(p: Vector3, yaw: float, text := "HIJACK BROADCAST", hold := 2.2) -> Dictionary:
	var n := Node3D.new(); add_child(n); n.position = p; n.rotation.y = yaw; var dk := surf(Color(.04, .045, .05), .4, .7, {"panel": .4}); box(p + Vector3.UP * .55, Vector3(.7, 1.1, .45), dk, true, yaw); var b := Basis(Vector3.UP, yaw); box(p + Vector3.UP * 1.25 + b * Vector3(0, 0, -.05), Vector3(.62, .42, .06), dk, false, yaw)
	var sc := box(p + Vector3.UP * 1.25 + b * Vector3(0, 0, -.015), Vector3(.55, .35, .01), emis(Color(.1, .9, .75), 2.4), false, yaw); var l := lamp(p + Vector3.UP * 1.4 + b * Vector3(0, 0, .6), Color(.1, 1, .8), 1.4, 3.5); cyl(p + Vector3.UP * 1.9, .015, 1.0, dk)
	var d := {"node": n, "text": text, "hold": hold, "t": 0.0, "done": false, "on": false, "cb": func() -> void: pass, "scr": sc, "light": l}; interactables.append(d); return d
func statue(who: String, p: Vector3, yaw: float, s: float, hl: Vector3, hr: Vector3) -> Humanoid: var h := Humanoid.new().setup(who); add_child(h); h.position = p; h.rotation.y = yaw; h.scale = Vector3.ONE * s; h.param("gold", 1.0); h.aim_dir = Basis(Vector3.UP, yaw) * Vector3(0, .15, -1); h.hand_w = 1; h.pose_hands(hl, hr); h.t = 0; h._process(.001); h.set_process(false); return h
func environment(o: Dictionary) -> void:
	env = Environment.new(); var sky := Sky.new(); var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/sky.gdshader"); for k in o.get("sky", {}): sm.set_shader_parameter(k, o.sky[k])
	sky.sky_material = sm; sky.radiance_size = Sky.RADIANCE_SIZE_128; sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL; env.sky = sky; env.background_mode = Environment.BG_SKY; env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = o.get("amb", Color(.3, .4, .6)); env.ambient_light_energy = o.get("amb_e", .4); env.ambient_light_sky_contribution = .3; env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = o.get("exp", 1.25)
	env.glow_enabled = true; env.glow_intensity = .55; env.glow_bloom = .04; env.glow_hdr_threshold = 1.1; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN; env.ssr_max_steps = 64; env.ssr_fade_in = .1; env.ssr_fade_out = 1.5; env.ssao_radius = 1.2; env.ssao_intensity = 2.2; env.volumetric_fog_density = o.get("fog", .018); env.volumetric_fog_albedo = o.get("fog_c", Color(.65, .72, .85)); env.volumetric_fog_length = 70; env.volumetric_fog_ambient_inject = .25; env.fog_light_color = o.get("amb", Color(.1, .12, .18)); env.fog_density = .006
	env.adjustment_enabled = true; env.adjustment_contrast = 1.08; env.adjustment_saturation = o.get("sat", 1.12); Game.tune(env); var w := WorldEnvironment.new(); w.environment = env; add_child(w)
	if o.has("sun"): var l := DirectionalLight3D.new(); l.rotation_degrees = o.sun; l.light_color = o.get("sun_c", Color.WHITE); l.light_energy = o.get("sun_e", .3); l.shadow_enabled = true; l.directional_shadow_max_distance = 70; add_child(l)
func probe(p: Vector3, s: Vector3, inside := false) -> void: var r := ReflectionProbe.new(); r.position = p; r.size = s; r.interior = inside; r.box_projection = inside; r.ambient_mode = ReflectionProbe.AMBIENT_DISABLED; r.intensity = .8; add_child(r)
func make_rain() -> void:
	rain = GPUParticles3D.new(); var pm := ParticleProcessMaterial.new(); pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = Vector3(16, 1, 16); pm.direction = Vector3(.06, -1, .03); pm.spread = 1.5; pm.initial_velocity_min = 19; pm.initial_velocity_max = 24; pm.gravity = Vector3.ZERO; pm.particle_flag_align_y = true; var q := QuadMesh.new(); q.size = Vector2(.009, .62); var m := Fx.glow(Color(.6, .75, 1, .16), .8).duplicate(); m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y; q.material = m; rain.draw_pass_1 = q; rain.process_material = pm; rain.amount = 2600; rain.lifetime = .75; rain.local_coords = false; rain.visibility_aabb = AABB(Vector3(-20, -20, -20), Vector3(40, 40, 40)); add_child(rain)
# ---- spawns
func spawn(t: String, p: Vector3, o := {}) -> Enemy:
	var e := Enemy.new(); e.type = t; e.position = p; e.rotation.y = o.get("yaw", 0.0); e.patrol = o.get("patrol", []); e.stage = si; add_child(e); enemies.append(e); if o.get("alert", false): e.go_alert(false)
	return e
func alive(s := -99) -> int:
	var n := 0
	for e in enemies: if is_instance_valid(e) and not e.dead and not e is Boss and (s == -99 or e.stage == s): n += 1
	return n
func token() -> bool:
	if clock < tokens: return false
	tokens = clock + Game.diff(.75, .42, .25); return true
func on_kill(e: Node3D, k: String) -> void:
	st.kills += 1; if k == "melee" and not e.alert: st.stealth += 1
	if is_instance_valid(player): player.focus = minf(1, player.focus + .16)
	if e is Enemy and randf() < (.6 if player.hp < 50 else .38) and e.type != "drone": pickup(e.global_position, "health" if player.hp < player.max_hp * .55 and randf() < .65 else "ammo")
func pickup(p: Vector3, kind: String) -> void:
	var a := Area3D.new(); a.collision_layer = 0; a.collision_mask = 2; var c := CollisionShape3D.new(); var s := SphereShape3D.new(); s.radius = .9; c.shape = s; a.add_child(c); var col: Color = {"health": Color(1, .2, .2), "ammo": Color(1, .72, .2), "gren": Color(1, .25, .6)}[kind]
	var i := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(.36, .2, .24); i.mesh = b; i.material_override = WeaponMesh.mat(Color(.08, .08, .09), .5, .4); a.add_child(i); var j := MeshInstance3D.new(); var b2 := BoxMesh.new(); b2.size = Vector3(.37, .05, .25); j.mesh = b2; j.material_override = emis(col, 4); a.add_child(j); add_child(a); a.global_position = p + Vector3.UP * .2; var l := OmniLight3D.new(); l.light_color = col; l.light_energy = 1; l.omni_range = 2.2; l.position.y = .4; a.add_child(l)
	a.body_entered.connect(func(bd: Node3D) -> void:
		if bd != player: return
		match kind:
			"health":
				if player.hp >= player.max_hp: return
				player.heal(40); Game.toast.emit("+40 HEALTH")
			"ammo": for w in player.owned: player.res[w] = mini(Player.W[w].res, player.res[w] + [48, 8, 3][w])
		if kind == "ammo": player.grenades = mini(player.max_gren, player.grenades + (1 if randf() < .4 else 0)); Game.toast.emit("AMMUNITION")
		Audio.ui("pickup"); a.queue_free())
func _evidence(e: Dictionary) -> void:
	if e.id in Game.data.evidence or e.id in Game.mission_evidence: return
	var n := Node3D.new(); add_child(n); n.position = e.pos; var i := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(.32, .03, .42); i.mesh = b; i.material_override = WeaponMesh.mat(Color(.8, .62, .3), 0, .6, .5); i.position.y = .05; n.add_child(i); var l := OmniLight3D.new(); l.light_color = Color(1, .8, .4); l.light_energy = 1.6; l.omni_range = 2.6; l.position.y = .5; n.add_child(l)
	interactables.append({"node": n, "text": "TAKE EVIDENCE", "hold": .35, "t": 0.0, "done": false, "on": true, "evidence": true, "cb": func() -> void: Game.mission_evidence.append(e.id); Game.set_approval(Game.approval - 1.5); Audio.ui("pickup"); n.queue_free(); if Game.hud: Game.hud.evidence(e.title, e.text)})
# ---- combat services
func stat(k: String, v: float) -> void: st[k] += v
func make_noise(p: Vector3, r: float) -> void: for e in enemies: if is_instance_valid(e) and not e.dead and e.global_position.distance_to(p) < r: e.hear(p)
func floor_at(p: Vector3) -> float: var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * .5, p + Vector3.DOWN * 30, 1)); return r.position.y if r else 0.0
func feedback_blast(p: Vector3, r: float) -> void:
	Fx.explosion(p, Color(1, .25, .6), r); Fx.ring(p + Vector3.UP * .5, Color(1, .4, .8), r, .6); Audio.at("zap", p, 5); Audio.at("boom", p, -4); Game.shake(.35); make_noise(p, 24)
	for e in enemies.duplicate(): if is_instance_valid(e) and not e.dead and e.global_position.distance_to(p) < r + (1.0 if e is Boss else 0.0): e.hurt(55, p, e.global_position + Vector3.UP * 1.2, "feedback")
# ---- objectives
func next(i: int) -> void:
	if over: return
	si = i
	if i >= stages.size(): _win(); return
	var s: Dictionary = stages[i]
	for l in s.get("say", []): Game.say(l[0], l[1])
	for x in s.get("spawn", []): spawn(x[0], x[1], x[2] if x.size() > 2 else {})
	waves = s.get("waves", []).duplicate()
	for t in s.get("terms", []): t.on = true; t.cb = func() -> void: _hijacked(t, s)
	if s.type == "boss": _boss(s)
	if s.has("begin"): s.begin.call()
	if Game.hud: Game.hud.objective(s.text)
func _hijacked(t: Dictionary, s: Dictionary) -> void:
	t.scr.material_override = emis(Color(1, .25, .15), 3); t.light.light_color = Color(1, .3, .2); Audio.ui("hijack"); hack(t.get("screens", [])); if t.has("say"): Game.say(t.say[0], t.say[1])
	if s.type == "boss":
		if is_instance_valid(boss): boss.collapse()
	else: Game.set_approval(Game.approval - 5); Audio.ui("stinger", -8)
	if Game.hud: Game.hud.glitch = 1.0
func _apply_done(s: Dictionary) -> void:
	if s.type == "boss": return
	for t in s.get("terms", []): t.done = true; t.scr.material_override = emis(Color(1, .25, .15), 3); for m in t.get("screens", []): m.set_shader_parameter("hack", 1.0)
	if s.has("skip"): s.skip.call()
	Game.approval -= 5.0 * s.get("terms", []).size()
func complete() -> void:
	var s: Dictionary = stages[si]; if s.has("done"): s.done.call()
	Audio.ui("ui_ok"); next(si + 1)
func target() -> Vector3: ## where the marker (and the test bot) should go
	if si < 0 or si >= stages.size(): return Vector3.INF
	var s: Dictionary = stages[si]
	if s.type == "go": return s.pos
	var b := Vector3.INF
	for t in s.get("terms", []): if not t.done and (s.type != "boss" or (is_instance_valid(boss) and boss.up)) and (b == Vector3.INF or player.global_position.distance_to(t.node.global_position) < player.global_position.distance_to(b)): b = t.node.global_position + Vector3.UP
	return b
func _boss(s: Dictionary) -> void:
	boss = Boss.new(); boss.type = s.boss; boss.position = s.at; boss.arena = s.arena; boss.arad = s.get("rad", 18.0); boss.rotation.y = s.get("face", PI); add_child(boss); enemies.append(boss); Audio.music("boss")
	if not Game.bot and s.has("cine"): await play(s.cine)
	if Game.hud: Game.hud.title(Boss.T[s.boss].name, Boss.T[s.boss].sub); Audio.ui("stinger")
	if is_instance_valid(boss): boss.active = true; boss.cool = 1.5
func boss_phase(ph: int) -> void:
	var s: Dictionary = stages[si]; for q in [["health", 5.0], ["ammo", -5.0]]: pickup(NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, s.arena + Vector3(q[1], 0, 6)), q[0])
	for x in s.get("adds", [[], [], []])[ph]: spawn(x[0], x[1], {"alert": true})
	if s.terms.all(func(t: Dictionary) -> bool: return t.done): s.terms[0].done = false; s.terms[0].t = 0.0; s.terms[0].scr.material_override = emis(Color(.1, .9, .75), 2.4)
func boss_dead(_b: Boss) -> void:
	Game.set_approval(Game.approval - 8); for e in enemies.duplicate(): if is_instance_valid(e) and not e.dead: e.hurt(9999, e.global_position + Vector3.FORWARD, e.global_position + Vector3.UP, "fall")
	Audio.music("menu"); await get_tree().create_timer(3.2, false).timeout; if not over: complete()
func _win() -> void:
	over = true; player.active = false; if not Game.bot: await outro()
	Game.data.approval = Game.approval; for e in Game.mission_evidence: if not e in Game.data.evidence: Game.data.evidence.append(e); Game.data.points += 1
	Game.data.points += 1 if not Game.data.best.has(str(id)) else 0; st["time"] = clock; st["acc"] = st.hits / maxf(1, st.shots); st["evidence"] = Game.mission_evidence.size(); Game.data.best[str(id)] = {"time": clock, "kills": st.kills}; Game.data.unlocked = maxi(int(Game.data.unlocked), id + 1); Game.save_all(); finished.emit(st)
func player_died() -> void: over = true; await get_tree().create_timer(2.6, false).timeout; finished.emit({"dead": true, "stage": si})
func _physics_process(dt: float) -> void:
	clock += dt; if backdrop: return
	enemies = enemies.filter(func(e: Variant) -> bool: return is_instance_valid(e))
	var hot := 0.0; for e in enemies: if not e.dead and e.alert: hot = 1.0
	combat_t = 3.0 if hot > 0 else combat_t - dt; Audio.heat = move_toward(Audio.heat, 1.0 if combat_t > 0 else 0.0, dt * .7)
	if over or not ready_ or si < 0 or si >= stages.size() or player.dead: return
	var s: Dictionary = stages[si]
	match s.type:
		"go": if player.global_position.distance_to(s.pos) < s.get("r", 3.5): complete()
		"clear":
			if alive(si) == 0:
				if waves.is_empty(): complete()
				else:
					for x in waves.pop_front(): spawn(x[0], x[1], {"alert": true})
		"hijack": if s.terms.all(func(t: Dictionary) -> bool: return t.done): complete()
func _process(_d: float) -> void: if rain and is_instance_valid(Game.cam): var c := get_viewport().get_camera_3d(); if c: rain.global_position = c.global_position + Vector3(0, 9, 0) - c.global_basis.z * 7
# ---- cutscenes: [{a: from, b: to, la: look from, lb: look to, t: secs, say: [who, text], fov}]
func play(shots: Array) -> void:
	cine = true; skip = false; if player: player.active = false
	if Game.hud: Game.hud.letterbox = true
	var c := Camera3D.new(); add_child(c); ccam = c; c.current = true
	for s in shots:
		if s.has("say"): Game.say(s.say[0], s.say[1], s.t)
		if s.has("run"): s.run.call()
		var t := 0.0
		while t < s.t and not skip: var k := smoothstep(0, 1, t / s.t); c.global_position = s.a.lerp(s.b, k); c.look_at(s.la.lerp(s.get("lb", s.la), k)); c.fov = s.get("fov", 45.0); await get_tree().process_frame; t += get_process_delta_time()
		if skip: break
	c.queue_free(); cine = false; if player: player.cam.current = true; player.active = true
	if Game.hud: Game.hud.letterbox = false
