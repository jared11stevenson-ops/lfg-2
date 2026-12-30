class_name ArenaSet
extends Node3D
## Builds a region's look: light, sky, ground, colosseum ring, crowd, set dressing. Everything repeated is a MultiMesh.
var region: Dictionary; var crowd: MultiMeshInstance3D; var env: Environment; var sun: DirectionalLight3D; var crowd_mat: ShaderMaterial; var fires: Array[OmniLight3D] = []; var clock := 0.0
static var cache := {}

static func mesh_of(path: String) -> Mesh:
	if not cache.has(path): var s: Node = load(path).instantiate(); cache[path] = (s.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh; s.free()
	return cache[path]
static func env_mat(group: String, tint: Color, glow: Color, hue := .0) -> ShaderMaterial:
	var m := BugRig.material("env", group).duplicate() as ShaderMaterial; m.set_shader_parameter("tint", Color.WHITE.lerp(tint, .6)); m.set_shader_parameter("hue_color", tint); m.set_shader_parameter("hue_mix", hue); m.set_shader_parameter("glow_color", glow); m.set_shader_parameter("film", 0.0); m.set_shader_parameter("rim", .08); m.set_shader_parameter("glow", 2.2); return m

## A tuft of bent blades: about 90 triangles where the sculpted grass spends 700.
static func tuft() -> Mesh:
	if cache.has("tuft"): return cache.tuft
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var r := RandomNumberGenerator.new(); r.seed = 12; var n := 0
	for b in 11:
		var a := r.randf() * TAU; var out := Vector3(cos(a), 0, sin(a)); var side := Vector3(-out.z, 0, out.x); var ht := r.randf_range(1.2, 2.3); var bend := r.randf_range(.35, .95); var base := out * r.randf_range(.05, .38); var w := r.randf_range(.07, .12); var v := r.randf()
		for s in 5:
			var k := s / 4.0; var c := base + Vector3(0, ht * (k - .28 * bend * k * k), 0) + out * bend * k * k; var hw := w * (1.0 - k * k * .97) * (.75 + .5 * k); var nm := (out * (-.4 - k * bend) + Vector3(0, .5 + k * .4, 0)).normalized()
			for e in 2: st.set_uv(Vector2(e, k)); st.set_uv2(Vector2(v, 0)); st.set_normal((nm + side * (e - .5) * .7).normalized()); st.add_vertex(c + side * hw * (e * 2 - 1))
			if s < 4: for q in [0, 1, 2, 1, 3, 2]: st.add_index(n + q)
			n += 2
	cache.tuft = st.commit(); return cache.tuft
func grass(xfs: Array, tint: Color, wind := .10) -> void:
	if xfs.is_empty(): return
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = tuft(); mm.instance_count = xfs.size(); for i in xfs.size(): mm.set_instance_transform(i, xfs[i])
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/grass.gdshader"); m.set_shader_parameter("tip_col", tint); m.set_shader_parameter("root_col", tint.darkened(.72)); m.set_shader_parameter("wind", wind)
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = m; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n)
func many(key: String, mat: Material, xfs: Array, shadow := true) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh_of("res://assets/env/%s.glb" % key); mm.instance_count = xfs.size()
	for i in xfs.size(): mm.set_instance_transform(i, xfs[i])
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = mat; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n); return n

static func at(a: float, r: float, s := 1.0, y := 0.0, face_in := true, spin := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, a + (PI if face_in else 0.0) + spin) * Basis.from_scale(Vector3.ONE * s), Vector3(sin(a) * r, y, cos(a) * r))

func light(r: Dictionary) -> void:
	region = r; env = Environment.new(); var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var sky := Sky.new(); sky.radiance_size = Sky.RADIANCE_SIZE_128; var pm := ProceduralSkyMaterial.new(); sky.sky_material = pm; pm.sky_top_color = r.sky_top; pm.sky_horizon_color = r.sky_hor; pm.ground_horizon_color = r.sky_hor * .7; pm.ground_bottom_color = r.ground_a; pm.sky_curve = .12; pm.sun_angle_max = 18
	env.background_mode = Environment.BG_SKY; env.sky = sky; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = r.amb; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_exposure = 1.05; env.glow_enabled = true; env.glow_intensity = .55; env.glow_bloom = .04; env.glow_hdr_threshold = 1.1
	if RenderingServer.get_current_rendering_method() == "gl_compatibility": env.tonemap_exposure = .80   # browsers and old phones add light more brightly
	env.fog_enabled = true; env.fog_light_color = r.fog; env.fog_density = r.fog_d; env.fog_sky_affect = .25; env.fog_aerial_perspective = .2
	env.adjustment_enabled = true; env.adjustment_contrast = 1.08; env.adjustment_saturation = 1.06
	sun = DirectionalLight3D.new(); sun.rotation_degrees = r.sun_rot; sun.light_color = r.sun; sun.light_energy = r.sun_e; sun.shadow_enabled = true; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL; sun.directional_shadow_max_distance = 24; sun.shadow_blur = 1.2; add_child(sun)
	var fill := DirectionalLight3D.new(); fill.rotation_degrees = Vector3(-18, r.sun_rot.y + 165, 0); fill.light_color = (r.sky_top as Color).lerp(Color.WHITE, .35); fill.light_energy = r.sun_e * .42; fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY; add_child(fill)

func ground(size := 90.0, kind := -1.0) -> void:
	var g := MeshInstance3D.new(); var p := PlaneMesh.new(); p.size = Vector2(size, size); g.mesh = p; var m := ShaderMaterial.new(); m.shader = load("res://shaders/ground.gdshader")
	m.set_shader_parameter("g_nrm", load("res://assets/tex/ground_nrm.png")); m.set_shader_parameter("g_mask", load("res://assets/tex/ground_mask.png")); m.set_shader_parameter("col_a", region.ground_a); m.set_shader_parameter("col_b", region.ground_b); m.set_shader_parameter("kind", kind); m.set_shader_parameter("accent", (region.flora as Color).lerp(Color("5a5a30"), .45).darkened(.25)); m.set_shader_parameter("seam", region.ember); g.material_override = m; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(g)

func build_arena(r: Dictionary, lair := -1) -> void:   # lair: the titan that lives here, or -1
	if lair >= 0: r = r.duplicate(); r.merge(Titans.LAIR[lair], true)
	light(r); ground(90.0, {"rotwood": 0.0, "ossuary": 1.0, "gloamcap": 2.0, "amber": 3.0}[r.key]); var rng := RandomNumberGenerator.new(); rng.seed = 11; var stone := env_mat("stone", r.stone, r.ember); var flora := env_mat("flora", r.flora, r.ember, .35); var bone := env_mat("flora", Color("e9dcc0"), r.ember)
	var N := 26; var bays := []; var gates := []
	for i in N: var a := TAU * i / N; (gates if i in [0, N / 2] else bays).append(at(a, 16.9, 1.04))
	match r.key:   # every region built its pit out of what it had
		"rotwood": var lm := env_mat("timber", Color("d8c8a8"), r.ember); lm.set_shader_parameter("glow", .7); many("log_bay", lm, bays, false)
		"ossuary": many("bone_bay", env_mat("bone", Color("f0e2c4"), r.ember), bays, false)
		"gloamcap": var cm := env_mat("cavern", Color("b8c8e0"), r.ember); cm.set_shader_parameter("glow", .9); many("cave_bay", cm, bays, false)
		_: many("colosseum_bay", stone, bays, false)
	many("beetle_gate", stone, gates, false)
	var xs := []
	for i in 6: var a := TAU * (i + .5) / 6; xs.append(at(a, 14.6, .92, 0, false, rng.randf() * TAU))
	many("brazier", stone, xs)
	for x: Transform3D in xs: _fire(x.origin + Vector3(0, 1.35, 0), r.ember)
	xs = []; for i in 7: xs.append(at(rng.randf() * TAU, rng.randf_range(13.9, 15.2), rng.randf_range(.25, .6), 0, false, rng.randf() * TAU))
	many("boulder", stone, xs)
	match r.key:
		"rotwood": many("root_arch", env_mat("flora", Color("8a6a4a"), r.ember, .85), _ring(5, 22, 3.6, rng)); many("grass_blades", flora, _ring(26, 15.4, .8, rng, .8) + _ring(24, 24, 3.4, rng, 3.0), false); many("giant_mushroom", env_mat("flora", Color("d8925a"), r.ember), _ring(5, 21, 2.6, rng, 1.5), false)
		"ossuary": many("rib_bones", bone, _ring(6, 25, 5.2, rng, 2.0), false); many("broken_column", stone, _ring(8, 15.0, .8, rng, .3)); many("grass_blades", flora, _ring(10, 15.3, .55, rng, .5), false)
		"gloamcap": many("giant_mushroom", env_mat("flora", Color("7f9be0"), r.ember), _ring(12, 15.6, .9, rng, .6) + _ring(9, 23, 4.0, rng, 3.0), false); many("broken_column", stone, _ring(5, 14.9, .8, rng, .3)); many("grass_blades", flora, _ring(16, 15.4, .7, rng, .6), false)
		"amber": many("amber_cluster", flora, _ring(12, 15.2, .75, rng, .5) + _ring(8, 23, 4.2, rng, 2.5), false); many("broken_column", stone, _ring(6, 15.0, .9, rng, .2))
	if lair >= 0:   # nobody watches these. The floor has been pushed up from below and everything grows bigger.
		xs = []; for i in 20: var a := TAU * i / 20.0 + rng.randf() * .2; xs.append(Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, rng.randf_range(-.9, -.4)) * Basis.from_scale(Vector3(rng.randf_range(.7, 1.3), rng.randf_range(.35, .6), rng.randf_range(.9, 1.6))), Vector3(sin(a), 0, cos(a)) * rng.randf_range(13.5, 14.6)))
		many("boulder", stone, xs)
		var dim := func(m: ShaderMaterial) -> ShaderMaterial: m.set_shader_parameter("glow", .7); return m   # at this size full glow is a searchlight
		match r.key:
			"rotwood": many("root_arch", dim.call(env_mat("flora", Color("6a4c34"), r.ember, .9)), _ring(6, 18.6, 7.0, rng, 1.0))
			"ossuary": many("rib_bones", bone, _ring(7, 18.8, 8.5, rng, 1.0), false)
			"gloamcap": many("giant_mushroom", dim.call(env_mat("flora", Color("6f8fe8"), r.ember)), _ring(9, 19.0, 6.5, rng, 1.5), false)
			"amber": many("amber_cluster", dim.call(env_mat("flora", Color("c98a4a"), r.ember)), _ring(9, 18.8, 5.5, rng, 1.0), false)
		_motes(r); return
	_crowd(rng); _motes(r)

func _ring(n: int, rad: float, s: float, rng: RandomNumberGenerator, jr := 1.0) -> Array:
	var o := []; for i in n: o.append(at(TAU * (i + rng.randf_range(-.35, .35)) / n + .2, rad + rng.randf_range(-jr, jr) * .5, s * rng.randf_range(.75, 1.25), 0, false, rng.randf() * TAU))
	return o

func swarm_material(a: Color, b: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/swarm.gdshader"); for t in ["col", "orm", "nrm"]: m.set_shader_parameter("tex_" + t, load("res://assets/bugs/miteling_%s.png" % t))
	m.set_shader_parameter("team_a", a); m.set_shader_parameter("team_b", b); return m

func _crowd(rng: RandomNumberGenerator) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = mesh_of("res://assets/bugs/miteling.glb"); mm.instance_count = 150
	for i in 150: var a := rng.randf() * TAU; mm.set_instance_transform(i, at(a, 17.3 + rng.randf() * .5, rng.randf_range(1.0, 1.5), 2.76, true, rng.randf_range(-.4, .4))); mm.set_instance_custom_data(i, Color(rng.randf() * TAU, .5, 0, float(rng.randi() % 2)))
	crowd = MultiMeshInstance3D.new(); crowd.multimesh = mm; crowd_mat = swarm_material(region.ember, region.fog); crowd_mat.set_shader_parameter("crowd", 1.0); crowd.material_override = crowd_mat; crowd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(crowd)

func _fire(p: Vector3, c: Color) -> void:
	if fires.size() < 4: var l := OmniLight3D.new(); l.position = p + Vector3(0, .6, 0); l.light_color = c; l.light_energy = 2.2; l.omni_range = 7.5; l.omni_attenuation = 1.4; add_child(l); fires.append(l)
	var q := CPUParticles3D.new(); q.position = p; q.amount = 14; q.lifetime = .8; q.mesh = Fx.quad("flame", .75); q.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; q.emission_sphere_radius = .2; q.direction = Vector3.UP; q.spread = 8; q.gravity = Vector3(0, 2.0, 0); q.initial_velocity_min = .5; q.initial_velocity_max = 1.1
	var cv := Curve.new(); cv.add_point(Vector2(0, .7)); cv.add_point(Vector2(.3, 1)); cv.add_point(Vector2(1, .1)); q.scale_amount_curve = cv; var g := Gradient.new(); g.set_color(0, Color(c.lerp(Color.WHITE, .5), .0)); g.add_point(.2, Color(c * 1.5, .8)); g.set_color(g.get_point_count() - 1, Color(c.darkened(.6), 0)); q.color_ramp = g; add_child(q)

func _motes(r: Dictionary) -> void:
	var q := CPUParticles3D.new(); q.amount = 46; q.lifetime = 7; q.preprocess = 7; q.mesh = Fx.quad("soft", .06); q.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; q.emission_box_extents = Vector3(13, 3, 13); q.position.y = 3; q.gravity = Vector3(.15, .05, 0); q.initial_velocity_min = .1; q.initial_velocity_max = .5; q.spread = 180; q.color = Color((r.ember as Color).lerp(Color.WHITE, .3), .7); add_child(q)

func _process(d: float) -> void:
	clock += d; for i in fires.size(): fires[i].light_energy = 2.0 + .7 * sin(clock * 11 + i * 2) * sin(clock * 7.3 + i)
