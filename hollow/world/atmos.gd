class_name Atmos
extends Node3D
## Per-place atmosphere: sky, fog, moonlight, colour grade, glow, ground mist and drifting particles.
## Built from a "vis" dictionary (data/biomes.json visual keys, or REFUGE below). Follows the player.

const REFUGE := {
	"sky": true, "zenith": "#05070d", "horizon": "#1a1d26", "cloud": "#1c1f2a", "moon": "#c8d2e6", "moon_energy": 7.0, "clouds": 0.5,
	"fog": "#151a24", "fog_density": 0.018, "fog_height": 1.2, "fog_height_density": 0.25, "fog_sun": "#4a5670",
	"ambient": "#3a4258", "ambient_energy": 0.55, "moonlight": "#8fa2c8", "moonlight_energy": 0.42,
	"exposure": 1.1, "brightness": 1.0, "contrast": 1.12, "saturation": 0.9, "glow": 0.55,
	"particles": "embers", "mist": "#5a6478", "mist_density": 0.14,
	"moss": "#26321a", "moss_amt": 0.3, "wet": 0.25, "wind": 0.6
}

## v0.5 refuge time of day keyframes (Refuge.set_time_of_day): the refuge's usual look is t = 0; dusk (or dawn on the
## way back down) peaks at t = 0.4; t = 1 is a siege night: darker sky and a brighter cold moon, but the ground stays
## readable on a phone (more blue ambient, not less light).
const DUSK := {"zenith": "#0e0c1e", "horizon": "#5a2a1e", "cloud": "#40242a", "moon": "#f0c8a0", "moon_energy": 5.0,
	"fog": "#2a1c1e", "fog_density": 0.019, "ambient": "#4c3a46", "ambient_energy": 0.62, "moonlight": "#e09060", "moonlight_energy": 0.55,
	"exposure": 1.12, "saturation": 0.98, "contrast": 1.12, "glow": 0.6, "mist": "#6a4e54", "clouds": 0.6}
const NIGHT := {"zenith": "#020409", "horizon": "#101a30", "cloud": "#141c30", "moon": "#dce8ff", "moon_energy": 11.0,
	"fog": "#1e2b48", "fog_density": 0.011, "ambient": "#4a5c92", "ambient_energy": 0.82, "moonlight": "#94b0ec", "moonlight_energy": 0.72,
	"exposure": 1.32, "saturation": 0.84, "contrast": 1.16, "glow": 0.72, "mist": "#40527a", "clouds": 0.42}
const DAWN := {"zenith": "#1c2644", "horizon": "#94685a", "cloud": "#5e4652", "moon": "#f6e6d6", "moon_energy": 4.0,
	"fog": "#3c3642", "fog_density": 0.019, "ambient": "#5e5868", "ambient_energy": 0.74, "moonlight": "#f4bc8c", "moonlight_energy": 0.66,
	"exposure": 1.16, "saturation": 0.96, "contrast": 1.1, "glow": 0.6, "mist": "#8e7c84", "clouds": 0.55}
var _tod := -1.0
var _tod_dawn := false
var _sky_mat: ShaderMaterial
var _mist_mats: Array = []

var env: Environment
var moon: DirectionalLight3D
var parts: GPUParticles3D
var mist: Node3D
var v: Dictionary

static func vis_for(biome: Dictionary) -> Dictionary:
	var base = REFUGE.duplicate()
	for k in biome.get("vis", {}): base[k] = biome.vis[k]
	return base

func build(parent: Node3D, vis: Dictionary) -> Environment:
	v = vis
	Props.refresh_quality()
	parent.add_child(self)
	# phone budget: coarser LOD switching on lower quality (pixels of error allowed per LOD step)
	var vp = parent.get_viewport()
	if vp: vp.mesh_lod_threshold = Props.qv(4.0, 2.0, 1.0)
	Props.set_globals(Color.html(v.moss), v.moss_amt, v.wet, v.wind)
	env = Environment.new()
	var outdoor: bool = v.get("sky", true)
	var sm = ShaderMaterial.new()
	sm.shader = load("res://shaders/world_sky.gdshader")
	sm.set_shader_parameter("noise_tex", Props.tex(Props.NOISE))
	sm.set_shader_parameter("zenith_col", Color.html(v.zenith))
	sm.set_shader_parameter("horizon_col", Color.html(v.horizon))
	sm.set_shader_parameter("ground_col", Color.html(v.fog).darkened(0.5))
	sm.set_shader_parameter("cloud_col", Color.html(v.cloud))
	sm.set_shader_parameter("moon_col", Color.html(v.moon))
	sm.set_shader_parameter("moon_energy", v.moon_energy)
	sm.set_shader_parameter("cloud_amt", v.clouds)
	_sky_mat = sm
	var sky = Sky.new()
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.sky = sky
	env.background_mode = Environment.BG_SKY if outdoor else Environment.BG_COLOR
	env.background_color = Color.html(v.fog).darkened(0.3)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.html(v.ambient)
	env.ambient_light_energy = v.ambient_energy
	# indoors there is no sky: reflect the ambient colour so metal and wet stone are not black
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY if outdoor else Environment.REFLECTION_SOURCE_BG
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = v.exposure
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color.html(v.fog)
	env.fog_light_energy = 1.0
	env.fog_density = v.fog_density
	env.fog_sky_affect = 0.35 if outdoor else 1.0
	env.fog_height = v.fog_height
	env.fog_height_density = v.fog_height_density
	env.fog_sun_scatter = 0.25
	env.fog_aerial_perspective = 0.0
	env.glow_enabled = true
	env.glow_intensity = v.glow
	env.glow_strength = 0.9
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.set_glow_level(0, 0.0); env.set_glow_level(1, 0.6); env.set_glow_level(2, 1.0); env.set_glow_level(3, 0.8); env.set_glow_level(4, 0.4)
	env.adjustment_enabled = true
	env.adjustment_brightness = v.brightness
	env.adjustment_contrast = v.contrast
	env.adjustment_saturation = v.saturation
	var we = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# moonlight: the only shadowed directional light
	moon = DirectionalLight3D.new()
	moon.light_color = Color.html(v.moonlight)
	moon.light_energy = v.moonlight_energy
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if Props.quality == 0 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_max_distance = Props.qv(24.0, 34.0, 50.0)
	moon.directional_shadow_fade_start = 0.75
	moon.shadow_blur = 1.5
	moon.light_angular_distance = 0.6
	moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(moon)
	moon.look_at_from_position(Vector3.ZERO, Vector3(0.35, -0.42, 0.84), Vector3.UP)
	if not outdoor:
		# indoors the ceiling would shadow everything: the "moon" becomes a soft unshadowed fill from above
		moon.shadow_enabled = false
		moon.look_at_from_position(Vector3.ZERO, Vector3(0.3, -0.85, 0.42), Vector3.UP)
	_build_mist()
	_build_particles(v.get("particles", "dust"))
	# QA r4 light policy for every light this world adds from now on (and the few already there)
	get_tree().node_added.connect(_on_node_added)
	for n in parent.find_children("*", "Light3D", true, false): _tune_light(n)
	return env

## QA r4 phone light policy. The refuge has 24 omni lights and a pines fight ~30; on the Mobile renderer
## every mesh loops over up to 8 of them per pixel (turning all of them off cut the refuge's GPU time by a
## third). Lights now fade out and are culled past a quality distance (scaled up for big lights such as
## the campfire), and on Low no omni/spot light casts shadows. The player's lantern is left alone.
func _on_node_added(n: Node) -> void:
	if n is Light3D: _tune_light.call_deferred(n)

func _tune_light(n: Node) -> void:
	if not is_instance_valid(n) or not n.is_inside_tree(): return
	if not (n is OmniLight3D or n is SpotLight3D): return
	if n.get_viewport() != get_viewport(): return   # dialogue portraits / backdrops render in their own viewport
	if n.get_parent() is Player: return              # the lantern
	var rng: float = n.omni_range if n is OmniLight3D else n.spot_range
	n.distance_fade_enabled = true
	n.distance_fade_begin = maxf(Props.qv(13.0, 19.0, 30.0), rng * 1.4)
	n.distance_fade_length = Props.qv(4.0, 6.0, 8.0)
	n.distance_fade_shadow = n.distance_fade_begin * 0.7
	if Props.quality == 0: n.shadow_enabled = false

func _build_mist() -> void:
	if v.get("mist_density", 0.0) <= 0.0: return
	mist = Node3D.new()
	add_child(mist)
	var m = ShaderMaterial.new()
	m.shader = load("res://shaders/world_mist.gdshader")
	m.set_shader_parameter("noise_tex", Props.tex(Props.NOISE))
	m.set_shader_parameter("mist_col", Color.html(v.mist))
	for i in Props.qv(1, 2, 3):
		var mi = MeshInstance3D.new()
		var pm = PlaneMesh.new(); pm.size = Vector2(110, 110)
		mi.mesh = pm
		var mm = m.duplicate()
		mm.set_shader_parameter("density", v.mist_density * [1.0, 0.7, 0.45][i] * Props.qv(1.6, 1.15, 1.0))
		mm.set_shader_parameter("speed", 0.012 + i * 0.01)
		mi.material_override = mm
		_mist_mats.append(mm)
		mi.position.y = 0.25 + i * 0.55
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mist.add_child(mi)

func _build_particles(kind: String) -> void:
	if kind == "" or kind == "none": return
	parts = GPUParticles3D.new()
	var pm = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(18, 4, 18)
	var col = Color(1, 1, 1)
	var size = 0.04
	var emit = 1.0
	parts.amount = 160
	parts.lifetime = 8.0
	match kind:
		"embers":
			col = Color(1.0, 0.55, 0.2); size = 0.035; emit = 4.0
			pm.direction = Vector3(0, 1, 0); pm.spread = 40; pm.initial_velocity_min = 0.2; pm.initial_velocity_max = 0.6
			pm.gravity = Vector3(0.15, 0.12, 0.05); parts.amount = 90
		"ash":
			col = Color(0.55, 0.55, 0.58); size = 0.03; emit = 0.0
			pm.direction = Vector3(0.3, -1, 0.1); pm.spread = 30; pm.initial_velocity_min = 0.2; pm.initial_velocity_max = 0.5
			pm.gravity = Vector3(0.1, -0.15, 0.05)
		"spores":
			col = Color(1.0, 0.45, 0.4); size = 0.045; emit = 2.5
			pm.direction = Vector3(0, 1, 0); pm.spread = 180; pm.initial_velocity_min = 0.05; pm.initial_velocity_max = 0.2
			pm.gravity = Vector3(0, 0.03, 0); pm.turbulence_enabled = true; pm.turbulence_noise_strength = 0.6; pm.turbulence_noise_scale = 3.0
		"fireflies":
			col = Color(0.75, 1.0, 0.45); size = 0.05; emit = 5.0; parts.amount = 60
			pm.direction = Vector3(0, 1, 0); pm.spread = 180; pm.initial_velocity_min = 0.1; pm.initial_velocity_max = 0.3
			pm.gravity = Vector3.ZERO; pm.turbulence_enabled = true; pm.turbulence_noise_strength = 1.2; pm.turbulence_noise_scale = 2.0
			pm.emission_box_extents = Vector3(18, 1.5, 18)
		"seeds":   # v0.8 orchard: pale fluff and blossom drifting low between the rows
			col = Color(0.92, 0.88, 0.78); size = 0.04; emit = 0.9; parts.amount = 120
			pm.direction = Vector3(1, 0.2, 0.3); pm.spread = 60; pm.initial_velocity_min = 0.15; pm.initial_velocity_max = 0.45
			pm.gravity = Vector3(0.12, -0.03, 0.05); pm.turbulence_enabled = true; pm.turbulence_noise_strength = 0.8; pm.turbulence_noise_scale = 2.5
			pm.emission_box_extents = Vector3(18, 2.5, 18)
		"rain":    # v0.8 Rain road modifier: slanted fast streaks round the player
			col = Color(0.7, 0.75, 0.82); size = 0.016; emit = 0.7; parts.amount = 420; parts.lifetime = 1.1
			pm.direction = Vector3(0.15, -1, 0.05); pm.spread = 3; pm.initial_velocity_min = 9.0; pm.initial_velocity_max = 12.0
			pm.gravity = Vector3(0, -9.0, 0); pm.emission_box_extents = Vector3(16, 1.0, 16)
			pm.scale_min = 0.8; pm.scale_max = 1.3
		"drip":    # v0.8 mill: water dripping from the floor above, fast thin streaks
			col = Color(0.7, 0.82, 0.85); size = 0.018; emit = 1.2; parts.amount = 110; parts.lifetime = 1.6
			pm.direction = Vector3(0, -1, 0); pm.spread = 2; pm.initial_velocity_min = 2.5; pm.initial_velocity_max = 4.0
			pm.gravity = Vector3(0, -6.0, 0); pm.emission_box_extents = Vector3(16, 0.5, 16)
			pm.scale_min = 0.6; pm.scale_max = 1.2
		"dust":
			col = Color(0.75, 0.8, 0.85); size = 0.025; emit = 0.6
			pm.direction = Vector3(1, 0, 0); pm.spread = 180; pm.initial_velocity_min = 0.02; pm.initial_velocity_max = 0.1
			pm.gravity = Vector3(0, -0.01, 0); pm.turbulence_enabled = true; pm.turbulence_noise_strength = 0.3
	# fade in/out over life
	var g = Gradient.new()
	g.set_color(0, Color(col, 0.0)); g.set_color(1, Color(col, 0.0))
	g.add_point(0.2, Color(col, 1.0)); g.add_point(0.8, Color(col, 1.0))
	var gt = GradientTexture1D.new(); gt.gradient = g
	pm.color_ramp = gt
	if kind == "fireflies":
		var ac = Curve.new(); ac.add_point(Vector2(0, 0.2)); ac.add_point(Vector2(0.3, 1)); ac.add_point(Vector2(0.5, 0.1)); ac.add_point(Vector2(0.8, 1)); ac.add_point(Vector2(1, 0))
		var ct = CurveTexture.new(); ct.curve = ac; pm.scale_curve = ct
	parts.amount = maxi(16, int(parts.amount * Props.qv(0.4, 0.7, 1.0)))
	parts.process_material = pm
	var qm = QuadMesh.new(); qm.size = Vector2(size, size) * 2.0
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1, 1, 1)
	var rt = GradientTexture2D.new()
	var rg = Gradient.new(); rg.set_color(0, Color(1, 1, 1, 1)); rg.set_color(1, Color(1, 1, 1, 0))
	rt.gradient = rg; rt.fill = GradientTexture2D.FILL_RADIAL; rt.fill_from = Vector2(0.5, 0.5); rt.fill_to = Vector2(1.0, 0.5); rt.width = 32; rt.height = 32
	mat.albedo_texture = rt
	if emit > 0.0:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.albedo_color = Color(emit, emit, emit)
	if kind in ["rain", "drip"]:   # streaks, not motes: tall quads that stay upright and face the camera round Y
		qm.size = Vector2(size * 2.0, size * (26.0 if kind == "rain" else 14.0))
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		mat.billboard_keep_scale = true
		pm.particle_flag_align_y = false
	qm.material = mat
	parts.draw_pass_1 = qm
	parts.visibility_aabb = AABB(Vector3(-22, -6, -22), Vector3(44, 14, 44))
	parts.local_coords = false
	parts.preprocess = 6.0
	parts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(parts)

## Refuge time of day: t 0 (this place's own look) .. 0.4 (dusk, or dawn) .. 1 (siege night).
func set_tod(t: float, is_dawn: bool = false) -> void:
	t = clampf(t, 0.0, 1.0)
	if absf(t - _tod) < 0.004 and is_dawn == _tod_dawn: return   # the sky's radiance only recomputes on a real change
	_tod = t; _tod_dawn = is_dawn
	var mid: Dictionary = DAWN if is_dawn else DUSK
	var a: Dictionary; var b: Dictionary; var k: float
	if t <= 0.4:
		a = v; b = mid; k = smoothstep(0.0, 0.4, t)
	else:
		a = mid; b = NIGHT; k = smoothstep(0.4, 1.0, t)
	var C = func(key): return Color.html(a.get(key, v.get(key))).lerp(Color.html(b.get(key, v.get(key))), k)
	var F = func(key): return lerpf(float(a.get(key, v.get(key))), float(b.get(key, v.get(key))), k)
	if _sky_mat:
		_sky_mat.set_shader_parameter("zenith_col", C.call("zenith"))
		_sky_mat.set_shader_parameter("horizon_col", C.call("horizon"))
		_sky_mat.set_shader_parameter("cloud_col", C.call("cloud"))
		_sky_mat.set_shader_parameter("moon_col", C.call("moon"))
		_sky_mat.set_shader_parameter("moon_energy", F.call("moon_energy"))
		_sky_mat.set_shader_parameter("cloud_amt", F.call("clouds"))
		_sky_mat.set_shader_parameter("ground_col", (C.call("fog") as Color).darkened(0.5))
	env.background_color = (C.call("fog") as Color).darkened(0.3)
	env.ambient_light_color = C.call("ambient")
	env.ambient_light_energy = F.call("ambient_energy")
	env.fog_light_color = C.call("fog")
	env.fog_density = F.call("fog_density")
	env.tonemap_exposure = F.call("exposure")
	env.adjustment_contrast = F.call("contrast")
	env.adjustment_saturation = F.call("saturation")
	env.glow_intensity = F.call("glow")
	if moon:
		moon.light_color = C.call("moonlight")
		moon.light_energy = F.call("moonlight_energy")
		# dusk and dawn light comes in low and long; night rides higher
		var low = 1.0 - absf(t - 0.4) / 0.6 if t > 0.0 else 0.0
		low = clampf(low, 0.0, 1.0)
		var dir = Vector3(0.35, -0.42, 0.84).lerp(Vector3(-0.55 if not is_dawn else 0.62, -0.24, 0.8), low * 0.8).normalized()
		moon.look_at_from_position(Vector3.ZERO, dir, Vector3.UP)
		if _sky_mat: _sky_mat.set_shader_parameter("moon_dir", -dir)
	for mm in _mist_mats: mm.set_shader_parameter("mist_col", C.call("mist"))

## A leaning shaft of light (moonlight through the canopy, or a beam from a ceiling crack).
func godray(parent: Node3D, pos: Vector3, h: float = 14.0, w: float = 3.0, col: Color = Color(0.55, 0.62, 0.8), intensity: float = 0.12) -> void:
	var mi = MeshInstance3D.new()
	var q = QuadMesh.new(); q.size = Vector2(1, 1); q.center_offset = Vector3(0, 0.5, 0)
	mi.mesh = q
	var m = ShaderMaterial.new()
	m.shader = load("res://shaders/world_godray.gdshader")
	m.set_shader_parameter("noise_tex", Props.tex(Props.NOISE))
	m.set_shader_parameter("ray_col", col)
	m.set_shader_parameter("intensity", intensity)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = h
	parent.add_child(mi)
	mi.position = pos
	mi.scale = Vector3(w, h, 1)

func _process(_dt: float) -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p): return
	var pos: Vector3 = p.global_position
	if parts: parts.global_position = pos + Vector3(0, 4.4 if v.get("particles", "") == "drip" else (7.0 if v.get("particles", "") == "rain" else 2.0), 0)
	if mist: mist.global_position = Vector3(pos.x, 0.0, pos.z)
