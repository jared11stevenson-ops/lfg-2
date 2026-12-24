class_name Place extends Node3D
# An arena or the sanctuary: baked scenery plus sky, lights, fog, fire and weather. Handles day and night at home.
const WEATHER := {"pollen": [150, "#fff2b0", .09, Vector2(.25, .06), 1.5], "dust": [130, "#ffd9a8", .08, Vector2(1.6, -.05), .8], "snow": [420, "#ffffff", .085, Vector2(-.8, -1.1), 1.0], "leaves": [80, "#d8e070", .14, Vector2(.5, -.45), .8], "embers": [200, "#ff9040", .08, Vector2(.4, .9), 4.0]}
const DEN := 4.4
const SPOT := {"bowl": Vector3(-3.4, 0, .2), "trough": Vector3(3.6, 0, .1), "bed": Vector3(DEN, 0, -6), "post": Vector3(7.4, 0, -1.6)}
var kind: String
var c: Dictionary
var env := Environment.new()
var sun := DirectionalLight3D.new()
var back := DirectionalLight3D.new()
var sky: ShaderMaterial
var fire: OmniLight3D
var food := MeshInstance3D.new()
var stones := Node3D.new()
var night := 0.0
var grass: MultiMeshInstance3D
var crowd: Array[MultiMeshInstance3D] = [] # rocks and trees
var far: Array[ShaderMaterial] = []

func _init(k: String) -> void:
	kind = k; c = Data.PLACES[k]; var g: Node3D = (load("res://assets/places/%s.scn" % k) as PackedScene).instantiate(); add_child(g)
	for n in g.get_children():
		var fx: String = n.get_meta("fx", "")
		if fx == "grass": grass = n
		elif fx == "far": far.append(n.mesh.surface_get_material(0))
		elif fx == "flame": _flame(n)
		if n is MultiMeshInstance3D and fx != "grass": crowd.append(n)
		if n is MultiMeshInstance3D: n.custom_aabb = AABB(Vector3(-60, -5, -70), Vector3(120, 40, 90))
	var dome := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 260; sm.height = 520; sm.radial_segments = 32; sm.rings = 20; sky = ShaderMaterial.new(); sky.shader = load("res://shaders/sky.gdshader"); sky.render_priority = -100; sm.material = sky; dome.mesh = sm; dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(dome)
	var d := Vector3(c.sunDir[0], c.sunDir[1], c.sunDir[2]).normalized(); sky.set_shader_parameter("sun_dir", d); sky.set_shader_parameter("clouds", .8 if k == "caldera" else .55)
	for l in [sun, back]: add_child(l)
	sun.look_at_from_position(Vector3(d.x * 14 + 2, 15, 11), Vector3.ZERO); back.look_at_from_position(Vector3(d.x * 20, 9, -14), Vector3.ZERO); sun.shadow_enabled = true; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL; sun.directional_shadow_max_distance = 24; sun.shadow_normal_bias = 1.2; sun.shadow_bias = .05; sun.shadow_blur = 1.2
	env.background_mode = Environment.BG_COLOR; env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED; env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_white = 6.0; env.tonemap_exposure = .94; env.fog_enabled = true; env.fog_density = c.fogD * .42; env.fog_sky_affect = 0
	env.glow_enabled = true; env.glow_intensity = .55; env.glow_strength = 1.0; env.glow_bloom = .02; env.glow_hdr_threshold = 1.0; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE; env.adjustment_enabled = true; env.adjustment_saturation = c.sat * .94; env.adjustment_contrast = 1.05
	_weather()
	if k == "meadow":
		fire = OmniLight3D.new(); fire.position = Vector3(-6.6, 1.2, -2.8); fire.light_color = Color("#ff9040"); fire.omni_range = 11; add_child(fire); add_child(stones); food.position = Vector3(-3.4, .08, .2); add_child(food); set_time(.36)
	else: _light(Color(c.top), Color(c.mid), Color(c.hor), Color(c.sun), Color(c.fog), c.sunI, c.sunI * .75, c.hemi[2], 0)
	set_quality(1)
func _flame(n: Node3D) -> void:
	var q := QuadMesh.new(); var s: float = n.get_meta("size", 1.0); q.size = Vector2(1.0, 1.7) * s; var m := ShaderMaterial.new(); m.shader = load("res://shaders/flame.gdshader"); m.set_shader_parameter("seed", randf()); q.material = m; var i := MeshInstance3D.new(); i.mesh = q; i.position = n.position; if kind != "meadow": i.position.y += .1
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(i)
func _weather() -> void:
	var w: Array = WEATHER[c.weather]; var q := QuadMesh.new(); q.size = Vector2(2, 2); var m := ShaderMaterial.new(); m.shader = load("res://shaders/weather.gdshader"); var k: Color = Color(w[1]).srgb_to_linear() * float(w[4]); m.set_shader_parameter("col", Vector3(k.r, k.g, k.b)); m.set_shader_parameter("size", w[2] * .5); m.set_shader_parameter("vel", w[3]); q.material = m
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = q; mm.instance_count = w[0]; for i in w[0]: mm.set_instance_transform(i, Transform3D(Basis(), Vector3(randf() * 36, randf() * 12, randf() * 26)))
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.custom_aabb = AABB(Vector3(-40, -5, -40), Vector3(80, 40, 80)); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n)
func _light(top: Color, mid: Color, hor: Color, s: Color, fog: Color, si: float, bi: float, hi: float, n: float) -> void:
	for a in [["top", top], ["mid", mid], ["hor", hor], ["sun", s], ["night", n]]: sky.set_shader_parameter(a[0], a[1])
	env.fog_light_color = fog; env.background_color = hor; sun.light_color = s; back.light_color = s; sun.light_energy = si / PI; back.light_energy = bi / PI
	var a := Color(c.hemi[0]).srgb_to_linear() * (hi / PI); var b := Color(c.hemi[1]).srgb_to_linear() * (hi / PI); RenderingServer.global_shader_parameter_set("hemi_sky", Vector3(a.r, a.g, a.b)); RenderingServer.global_shader_parameter_set("hemi_ground", Vector3(b.r, b.g, b.b)); night = n
# tod runs 0..1 and .5 is noon.
func set_time(tod: float) -> void:
	var e := sin((tod - .25) * TAU); var n := smoothstep(.02, -.32, e) if e < .02 else 0.0; n = clampf((.02 - e) / .34, 0, 1); n = n * n * (3 - 2 * n); var k := clampf((.55 - e) / .43, 0, 1); k = k * k * (3 - 2 * k) * (1 - n)
	var m := func(a: String, dusk: String, dark: String) -> Color: return Color(a).lerp(Color(dusk), k).lerp(Color(dark), n)
	_light(m.call(c.top, "#2f4a6a", "#050d18"), m.call(c.mid, "#d98a5c", "#0f2434"), m.call(c.hor, "#ffb45c", "#27485a"), m.call(c.sun, "#ff9450", "#8fb8d8"), m.call(c.fog, "#d89a6c", "#142a36"), lerpf(c.sunI, 1.5, n), lerpf(2.6, 1.3, n), lerpf(1.5, 1.0, n), n)
	for f in far: f.set_shader_parameter("tint", Vector3.ONE.lerp(Vector3(1.0, .72, .55), k).lerp(Vector3(.08, .13, .18), n))
	if fire: fire.light_energy = 5.0 * n * (1 + sin(Time.get_ticks_msec() * .011) * .08) + .3
func set_food(k: String) -> void: food.mesh = load("res://assets/places/item_%s.res" % k) if k else null; food.scale = Vector3.ONE
func set_stones(list: Array) -> void:
	for n in stones.get_children(): n.queue_free()
	var L := list.slice(-9)
	for i in L.size(): var m := MeshInstance3D.new(); m.mesh = load("res://assets/places/item_stone.res"); m.scale = Vector3(.3, .62, .16); m.position = Vector3(-9.4 + (i % 3) * 1.1, .1, -4.6 - (i / 3) * 1.1); m.rotation.y = .3 + i * .2; stones.add_child(m)
# 0 low, 1 medium, 2 high
func set_quality(q: int) -> void:
	env.glow_enabled = q > 0; if grass: grass.multimesh.visible_instance_count = int(grass.multimesh.instance_count * [.25, .5, 1.0][q])
	for n in crowd: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if q == 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
