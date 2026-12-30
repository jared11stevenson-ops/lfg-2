class_name Air extends Node3D
## Everything between the ground and the camera: light, sky, fog, weather and ray tracing. Moods change with the phase of a run.
const WEATHER := {"pines": ["clear", "rain", "leaves", "rain", "clear"], "marsh": ["rain", "fog", "clear", "rain"], "ashen": ["ash", "embers", "ash"], "town": ["clear", "rain", "leaves"]}
var f: Forest; var env: Environment; var sun: DirectionalLight3D; var sky: DirectionalLight3D; var fill: OmniLight3D; var g := 1; var weather := "clear"; var wetness := 0.0; var dim := 0.0; var dusk := 0.0; var base := {}; var m := {}; var drops: GPUParticles3D; var bolt := 9.0; var bolt_l := 0.0; var rtq: MeshInstance3D; var shafts: Array = []; var snd := 0.0
static func ray() -> bool: return int(Game.setting("rt", 1)) == 1 and int(Game.setting("gfx", 1)) >= 1 and not tired
static var tired := false ## set when this phone cannot keep up, until the game is restarted or the setting is touched
const FILL := 1.15; const SKY := 0.9
func setup(fo: Forest) -> void:
	f = fo; g = int(Game.setting("gfx", 1)); var b := f.b; var rng := f.rng; dusk = rng.randf(); var town: bool = b.get("ground", "") == "town"; var key := "town" if town else ("ashen" if b.ember else ("marsh" if b.name.contains("Marsh") else "pines")); var W: Array = WEATHER[key]; weather = W[rng.randi() % W.size()]; if b.has("weather"): weather = b.weather
	if OS.has_environment("WEATHER"): weather = OS.get_environment("WEATHER")
	var fogc := Color(b.fog).lerp(Color("5a4048"), dusk * 0.35); if weather == "rain": fogc = fogc.lerp(Color("39434f"), 0.35)
	var we := WorldEnvironment.new(); env = Environment.new(); we.environment = env; add_child(we); env.background_mode = Environment.BG_COLOR; env.background_color = fogc * 0.75
	# light from the whole sky. A Sky resource ignored every change of strength, so nights and bosses never dimmed. It is made of two plain things: a steady fill, and a soft lamp overhead on the side away from the sun
	var amb := Color(b.amb); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = amb.lerp(Color(b.c1), 0.3); env.ambient_light_sky_contribution = 0.0; env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true; env.fog_light_color = fogc; env.fog_mode = Environment.FOG_MODE_DEPTH; env.fog_density = 1.0; env.fog_depth_curve = 0.9; env.fog_sky_affect = 1.0; env.fog_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 1.75; env.glow_enabled = g >= 1; env.glow_intensity = 0.6; env.glow_bloom = 0.05; env.adjustment_enabled = true; env.adjustment_saturation = 1.04; env.adjustment_contrast = 1.1; env.adjustment_color_correction = _grade(key)
	sun = DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-46 + dusk * 16, 40 + rng.randf() * 60, 0); sun.shadow_enabled = g >= 1; sun.shadow_opacity = 0.86; sun.shadow_blur = 1.5; add_child(sun)
	sky = DirectionalLight3D.new(); sky.rotation_degrees = Vector3(-58, sun.rotation_degrees.y + 165, 0); sky.light_color = amb.lightened(0.15); sky.light_specular = 0.25; sky.shadow_enabled = false; sky.visible = g >= 1; add_child(sky)
	if g >= 2: sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; sun.directional_shadow_max_distance = 58; sun.directional_shadow_split_1 = 0.42; sun.directional_shadow_blend_splits = true
	else: sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL; sun.directional_shadow_max_distance = 42
	RenderingServer.directional_shadow_atlas_set_size(4096 if g >= 2 else 2048, true); RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][g])
	base = {"sun": Color(b.sun).lerp(Color("ffa878"), dusk * 0.5), "sun_e": b.sun_e * 1.25 * {"rain": 0.62, "fog": 0.7}.get(weather, 1.0), "amb": b.amb_e * lerpf(1.35, 1.1, dusk), "near": 17.0, "far": 1.15 / b.fogd * {"fog": 0.72, "rain": 0.9}.get(weather, 1.0), "fog": fogc, "cloud": 0.34 if weather != "fog" else 0.16, "wet": {"rain": 1.0, "fog": 0.3}.get(weather, 0.0)}; m = base.duplicate(); wetness = base.wet
	if g >= 1: fill = OmniLight3D.new(); fill.omni_range = 8.5; fill.light_energy = 1.5; fill.light_color = Color("ffd2a0"); fill.omni_attenuation = 1.3; fill.light_specular = 0.3; add_child(fill) # a little warmth that goes where the hero goes
	for i in 2 if g >= 1 else 1:
		var mm := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(300, 300); mm.mesh = pm; mm.position.y = 0.55 + i * 0.75; mm.material_override = _mist(Color(fogc.lightened(0.15), 0.22 if weather == "fog" else 0.13)); mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mm)
	if g >= 1 and weather != "rain":
		var q := QuadMesh.new(); q.size = Vector2(3.6, 17); var sh := _mist(Color(base.sun, 0.085)); sh.set_shader_parameter("shaft", 1.0); shafts.append(sh)
		for i in 46: var s := MeshInstance3D.new(); s.mesh = q; s.material_override = sh; s.position = Vector3(rng.randf_range(-115, 115), 7.0, rng.randf_range(-115, 115)); s.rotation_degrees = Vector3(0, 0, 24); s.scale.x = rng.randf_range(0.5, 1.8); s.visibility_range_end = 45; s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(s)
	if ray(): _rays()
	_apply(); tick(0.0)
func _mist(c: Color) -> ShaderMaterial: var q := ShaderMaterial.new(); q.shader = load("res://shaders/mist%s.gdshader" % ("_soft" if g >= 1 else "")); q.set_shader_parameter("col", c); q.set_shader_parameter("noise", f.noise_tex); return q
func _grade(k: String) -> GradientTexture1D: ## each forest has its own film stock: [shadows, middle, lights]
	var c: Array = {"pines": ["030611", "7c8288", "fff6e6"], "marsh": ["030a08", "7a8578", "fbf7da"], "ashen": ["0c0405", "8a7e78", "fff0d8"], "town": ["050612", "84807e", "fff3dc"]}[k]; var gr := Gradient.new(); gr.offsets = [0.0, 0.5, 1.0]; gr.colors = [Color(c[0]), Color(c[1]), Color(c[2])]; var t := GradientTexture1D.new(); t.gradient = gr; t.width = 256; return t
func _rays() -> void: ## the ray traced pass over the whole view, and mirrors laid over every pool and puddle
	rtq = MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(2, 2); rtq.mesh = q; rtq.extra_cull_margin = 16384; rtq.custom_aabb = AABB(Vector3(-400, -100, -400), Vector3(800, 300, 800)); rtq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var mt := ShaderMaterial.new(); mt.shader = load("res://shaders/rt.gdshader"); mt.set_shader_parameter("rays", 6 if g >= 2 else 4); mt.set_shader_parameter("walk", 4 if g >= 2 else 3); mt.set_shader_parameter("reach", 9 if g >= 2 else 6); mt.render_priority = -100; rtq.material_override = mt; add_child(rtq)
	var w := ShaderMaterial.new(); w.shader = load("res://shaders/water.gdshader"); w.render_priority = -90; for k in ["tex", "noise", "mask"]: w.set_shader_parameter(k, f.gmat.get_shader_parameter(k))
	w.set_shader_parameter("sky", (base.fog as Color).lerp(Color(f.b.amb), 0.5)); w.set_shader_parameter("steps", 18 if g >= 2 else 11); var pm := PlaneMesh.new(); pm.size = Vector2(20, 20)
	for x in 13: for z in 13:
		var any := false; for u in 6: for v in 6: var c := f.mask.get_pixel(mini(259, x * 20 + u * 4), mini(259, z * 20 + v * 4)); any = any or maxf(c.r, maxf(c.g, c.b)) > 0.3
		if any: var mi := MeshInstance3D.new(); mi.mesh = pm; mi.material_override = w; mi.position = Vector3(x * 20 - 120, 0.022, z * 20 - 120); mi.visibility_range_end = 50; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi); mirrors.append(mi)
var eye: Node3D; var mirrors: Array = []
func rest() -> void: ## put the rays away in the middle of a run
	if rtq: rtq.queue_free(); rtq = null
	for q in mirrors: q.queue_free()
	mirrors.clear()
func fall(cam: Node3D) -> void: ## rain, ash or leaves, travelling with the camera
	if not weather in ["rain", "ash", "leaves"] or g < 1: return
	var rain := weather == "rain"; if rain: var a := AudioStreamPlayer.new(); var st := load("res://assets/audio/rain.ogg") as AudioStreamOggVorbis; st.loop = true; a.stream = st; a.volume_db = linear_to_db(maxf(0.001, Game.setting("sfx", 0.9))) - 13.0; add_child(a); a.play()
	var p := GPUParticles3D.new(); drops = p; p.amount = ({"rain": 380, "ash": 130, "leaves": 34}[weather] as int) * (2 if g >= 2 and rain else 1); p.lifetime = 0.42 if rain else 7.0; p.preprocess = p.lifetime; p.local_coords = false; p.visibility_aabb = AABB(Vector3(-24, -24, -28), Vector3(48, 40, 48)); p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new(); pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = Vector3(17, 1.0, 13); pm.direction = Vector3(0.12, -1, 0.04); pm.spread = 2.0 if rain else 25.0; pm.gravity = Vector3.ZERO; pm.initial_velocity_min = 17.0 if rain else 1.0; pm.initial_velocity_max = 21.0 if rain else 1.8; pm.scale_min = 0.6; pm.scale_max = 1.3
	if not rain: pm.turbulence_enabled = true; pm.turbulence_noise_strength = 1.4; pm.turbulence_noise_scale = 4.0; pm.angle_min = 0; pm.angle_max = 360; pm.angular_velocity_min = -140; pm.angular_velocity_max = 140
	var q := QuadMesh.new(); q.size = Vector2(0.014, 0.6) if rain else (Vector2.ONE * (0.055 if weather == "ash" else 0.16)); var mt := StandardMaterial3D.new(); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mt.albedo_color = {"rain": Color(0.62, 0.7, 0.85, 0.26), "ash": Color(0.5, 0.47, 0.46, 0.65), "leaves": Color(0.42, 0.26, 0.1, 0.95)}[weather]; mt.cull_mode = BaseMaterial3D.CULL_DISABLED; mt.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y if rain else BaseMaterial3D.BILLBOARD_PARTICLES; mt.billboard_keep_scale = true
	if weather == "leaves": var im := GradientTexture2D.new(); im.width = 32; im.height = 32; im.fill = GradientTexture2D.FILL_RADIAL; im.fill_from = Vector2(0.5, 0.5); im.fill_to = Vector2(0.72, 0.15); var gr := Gradient.new(); gr.offsets = [0.0, 0.9, 1.0]; gr.colors = [Color.WHITE, Color(0.7, 0.7, 0.7), Color(1, 1, 1, 0)]; im.gradient = gr; mt.albedo_texture = im
	q.material = mt; p.draw_pass_1 = q; p.process_material = pm; p.top_level = true; cam.add_child(p); eye = cam
func want(r: Run) -> Dictionary: ## how it should look right now
	var o := base.duplicate(); if r == null or r.mode == "siege": return o
	match r.phase:
		Run.P.LOOT: o.sun = (base.sun as Color).lerp(Color("ffd9a0"), 0.4); o.sun_e = base.sun_e * 1.3; o.amb = base.amb * 1.15; o.far = base.far * 1.25; o.near = 20.0; o.cloud = base.cloud * 0.7; if r.timer < 60: var k := 1.0 - r.timer / 60.0; o.sun = (o.sun as Color).lerp(Color("ff7a4a"), 0.6 * k); o.sun_e *= 1.0 - 0.3 * k; o.far = lerpf(o.far, base.far * 0.85, k)
		Run.P.BOSS: var c: Color = r.boss.col if r.boss else Color.WHITE; o.sun = (base.sun as Color).lerp(c.lightened(0.45), 0.3); o.sun_e = base.sun_e * 0.95; o.amb = base.amb * 0.82; o.fog = (base.fog as Color).lerp(c * 0.3, 0.28); o.near = 15.0; o.far = base.far * 0.8; o.cloud = 0.45
		Run.P.DONE: o.sun = Color("ffd2a0"); o.sun_e = base.sun_e * 1.5; o.amb = base.amb * 1.3; o.fog = (base.fog as Color).lerp(Color("b08a70"), 0.35); o.far = base.far * 1.4; o.near = 22.0; o.cloud = 0.12; o.wet = base.wet * 0.5
		Run.P.DEAD: o.sun_e = base.sun_e * 0.4; o.amb = base.amb * 0.5; o.far = base.far * 0.6
	return o
func _apply() -> void:
	sun.light_color = m.sun; sun.light_energy = m.sun_e * (1.0 - 0.85 * dim) + bolt_l * 5.0; env.ambient_light_energy = (m.amb * (1.0 - 0.72 * dim) + bolt_l * 1.2) * FILL * (1.5 if g < 1 else 1.0); sky.light_energy = m.amb * (1.0 - 0.72 * dim) * SKY + bolt_l; env.fog_depth_begin = m.near; env.fog_depth_end = m.far; env.fog_light_color = m.fog; env.background_color = (m.fog as Color) * 0.75; if fill: fill.light_energy = 1.5 + 1.0 * dim
	RenderingServer.global_shader_parameter_set("wet", wetness); RenderingServer.global_shader_parameter_set("cloud", m.cloud); var mc := ((m.sun as Color).lerp(Color(f.b.get("rim", "8fb0ff")), 0.6)).srgb_to_linear(); RenderingServer.global_shader_parameter_set("moon", Vector3(mc.r, mc.g, mc.b) * 1.15 * (1.0 - 0.4 * dim))
	if f.hill: f.hill.glow((m.sun as Color).srgb_to_linear() * Color(f.b.path).srgb_to_linear() * sun.light_energy * 1.1)
	if rtq: rtq.material_override.set_shader_parameter("sun", sun.global_basis.z if sun.is_inside_tree() else sun.basis.z)
func tick(d: float, r: Run = null) -> void:
	var w := want(r); var k := minf(1.0, d * 0.9)
	for q in m: m[q] = (m[q] as Color).lerp(w[q], k) if m[q] is Color else lerpf(m[q], w[q], k)
	wetness = m.wet; bolt_l = maxf(0.0, bolt_l - d * 4.0)
	if weather == "rain" and d > 0:
		bolt -= d; if bolt <= 0: bolt = randf_range(14, 34); bolt_l = 1.0; if is_inside_tree(): get_tree().create_timer(0.14).timeout.connect(func(): if is_instance_valid(self): bolt_l = 0.7); get_tree().create_timer(randf_range(0.5, 1.6)).timeout.connect(func(): Sfx.play("thunder", -5, 0.12))
	if drops and eye: drops.global_position = Vector3(eye.global_position.x, minf(7.5, eye.global_position.y - 4.0), eye.global_position.z - 11.0)
	if drops and r: drops.visible = not r.dv.inside() # no weather inside a tree
	if drops and r and r.phase == Run.P.DONE and drops.emitting: drops.emitting = false
	if fill: fill.position = (r.hero.pos if r else (get_parent().get_parent().pos if get_parent().get_parent() is Hub else Vector3(0, -50, 0))) + Vector3(0.6, 2.6, 1.6)
	_apply()
