class_name TitleBackdrop
extends Node3D
## Moody 3D backdrop for the title and class-select screens: a fog-drowned road under a sick
## moon, dead trees, the milepost and a guttering lantern, the town's lit windows far off, and
## (on class select) the chosen calling standing in the lantern light.

var cam: Camera3D
var lantern: OmniLight3D
var hero: Node3D = null
var hero_cid := ""
var t := 0.0
var mode := "title"
var _cam_from := Transform3D()
var _cam_to := Transform3D()
var _cam_k := 1.0

const HERO_POS := Vector3(1.3, 0, -5.0)

func _ready() -> void:
	var we = WorldEnvironment.new()
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.035, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.34, 0.46)
	env.ambient_light_energy = 0.55
	env.fog_enabled = true
	env.fog_light_color = Color(0.16, 0.17, 0.24)
	env.fog_density = 0.045
	env.fog_sky_affect = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.1
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.12
	Models.ashen_grade(env, self)   # v1.0.2: the house Ashen grade (cool muted skin, not warm orange)
	we.environment = env
	add_child(we)
	# moon
	var moon = DirectionalLight3D.new()
	moon.light_color = Color(0.62, 0.7, 0.95)
	moon.light_energy = 0.55
	moon.rotation_degrees = Vector3(-28, 150, 0)
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 40.0
	add_child(moon)
	var disc = MeshInstance3D.new()
	var sm = SphereMesh.new(); sm.radius = 3.2; sm.height = 6.4
	disc.mesh = sm
	var mm = StandardMaterial3D.new(); mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.albedo_color = Color(0.85, 0.86, 0.72); mm.disable_fog = true
	disc.material_override = mm
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.position = Vector3(40, 26, -70)
	add_child(disc)
	var halo = MeshInstance3D.new()
	var hq = QuadMesh.new(); hq.size = Vector2(30, 30)
	var hm = StandardMaterial3D.new(); hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; hm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; hm.disable_fog = true
	var hg = GradientTexture2D.new(); var hgr = Gradient.new()
	hgr.set_color(0, Color(0.75, 0.78, 0.6, 0.55)); hgr.set_color(1, Color(0, 0, 0, 0))
	hg.gradient = hgr; hg.fill = GradientTexture2D.FILL_RADIAL; hg.fill_from = Vector2(0.5, 0.5); hg.fill_to = Vector2(1.0, 0.5)
	hm.albedo_texture = hg
	halo.material_override = hm; halo.mesh = hq
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.position = disc.position + Vector3(0, 0, 2)
	add_child(halo)
	# ground + road
	var g = MeshInstance3D.new()
	var pm = PlaneMesh.new(); pm.size = Vector2(200, 200)
	g.mesh = pm
	var gm = StandardMaterial3D.new(); gm.albedo_color = Color(0.11, 0.12, 0.09); gm.roughness = 1.0
	var n = FastNoiseLite.new(); n.frequency = 0.05
	var nt = NoiseTexture2D.new(); nt.noise = n; nt.seamless = true
	gm.albedo_texture = nt; gm.uv1_triplanar = true; gm.uv1_scale = Vector3(0.08, 0.08, 0.08)
	g.material_override = gm
	add_child(g)
	var road = MeshInstance3D.new()
	var rm = PlaneMesh.new(); rm.size = Vector2(4.2, 140)
	road.mesh = rm
	var rmat = StandardMaterial3D.new(); rmat.albedo_color = Color(0.24, 0.2, 0.16); rmat.roughness = 0.95
	var n2 = FastNoiseLite.new(); n2.frequency = 0.15
	var nt2 = NoiseTexture2D.new(); nt2.noise = n2; nt2.seamless = true
	rmat.albedo_texture = nt2; rmat.uv1_triplanar = true; rmat.uv1_scale = Vector3(0.3, 0.3, 0.3)
	road.material_override = rmat
	road.position = Vector3(0, 0.01, -60)
	add_child(road)
	# props (authored meshes when present; missing ones simply don't appear)
	var rng = RandomNumberGenerator.new(); rng.seed = 1977
	for i in 34:
		var side = -1.0 if i % 2 == 0 else 1.0
		var z = -4.0 - i * 3.6 + rng.randf_range(-1.2, 1.2)
		var x = side * rng.randf_range(4.5, 16.0)
		var nm = ["dead_tree_0", "dead_tree_1", "dead_tree_2", "pine_0", "pine_1"][rng.randi() % 5]
		Props.add(self, nm, Vector3(x, 0, z), rng.randf() * TAU, rng.randf_range(0.9, 1.6))
	for i in 8:
		Props.add(self, ["gravestone_0", "gravestone_1"][i % 2], Vector3(5.5 + rng.randf() * 3.0, 0, -11 - i * 1.7), rng.randf_range(-0.4, 0.4), 0.9)
	Props.add(self, "milepost", Vector3(3.6, 0, -10.0), -0.4, 1.1)
	Props.add(self, "fence", Vector3(-3.4, 0, -12.0), 1.57, 1.0)
	Props.add(self, "fence", Vector3(-3.4, 0, -16.0), 1.57, 1.0)
	Props.add(self, "standing_stone", Vector3(-5.5, 0, -24.0), 0.3, 1.2)
	Props.add(self, "lamp_post", Vector3(2.7, 0, -6.2), 0.0, 1.0)
	lantern = OmniLight3D.new()
	lantern.light_color = Color(1.0, 0.62, 0.3)
	lantern.light_energy = 4.5
	lantern.omni_range = 12.0
	lantern.shadow_enabled = false
	lantern.position = Vector3(2.7, 2.6, -6.2)
	add_child(lantern)
	# the town far down the road: dark gables with a few burning windows
	for i in 9:
		var hx = (i - 4) * 4.2 + rng.randf_range(-1, 1)
		var hz = -58.0 - rng.randf() * 8.0
		var h = rng.randf_range(4.0, 7.5)
		Models.part(self, "box", Vector3(3.4, h, 3.0), Vector3(hx, h * 0.5, hz), Color(0.05, 0.05, 0.07), {})
		Models.part(self, "prism", Vector3(3.6, 2.0, 3.1), Vector3(hx, h + 1.0, hz), Color(0.05, 0.05, 0.07), {})
		if rng.randf() < 0.7:
			Models.part(self, "box", Vector3(0.6, 0.8, 0.05), Vector3(hx + rng.randf_range(-0.9, 0.9), h * 0.6, hz + 1.53), Color(1, 0.75, 0.35), {"emit": 6.0})
	# drifting ground mist
	var mist = CPUParticles3D.new()
	mist.amount = 26; mist.lifetime = 9.0; mist.preprocess = 9.0
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(14, 0.3, 20)
	mist.direction = Vector3(1, 0, 0); mist.spread = 20.0
	mist.initial_velocity_min = 0.2; mist.initial_velocity_max = 0.5
	mist.gravity = Vector3.ZERO
	var qm = QuadMesh.new(); qm.size = Vector2(7, 2.2)
	var mmat = StandardMaterial3D.new()
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmat.albedo_color = Color(0.55, 0.58, 0.7, 0.07)
	mmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var grad = GradientTexture2D.new()
	var gr = Gradient.new(); gr.set_color(0, Color(1, 1, 1, 1)); gr.set_color(1, Color(1, 1, 1, 0))
	grad.gradient = gr; grad.fill = GradientTexture2D.FILL_RADIAL; grad.fill_from = Vector2(0.5, 0.5); grad.fill_to = Vector2(1.0, 0.5)
	mmat.albedo_texture = grad
	qm.material = mmat
	mist.mesh = qm
	mist.position = Vector3(0, 0.6, -18)
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mist)
	cam = Camera3D.new()
	cam.fov = 48
	add_child(cam)
	cam.current = true
	_cam_to = _title_xf(); cam.transform = _cam_to; _cam_from = _cam_to

func _title_xf() -> Transform3D:
	var tr = Transform3D(Basis(), Vector3(-1.0, 1.7, 3.0))
	return tr.looking_at(Vector3(1.0, 2.6, -30), Vector3.UP)

func _class_xf() -> Transform3D:
	var tr = Transform3D(Basis(), HERO_POS + Vector3(0.0, 1.2, 4.5))
	return tr.looking_at(HERO_POS + Vector3(-1.6, 1.15, 0), Vector3.UP)

func set_mode(m: String) -> void:
	mode = m
	_cam_from = cam.transform
	_cam_to = _class_xf() if m == "class" else _title_xf()
	_cam_k = 0.0

func show_class(cid: String) -> void:
	if cid == hero_cid: return
	hero_cid = cid
	if hero and is_instance_valid(hero): hero.queue_free()
	var eqp = {}
	var cl: Dictionary = Data.classes[cid]
	var r = RandomNumberGenerator.new(); r.seed = 7
	if str(cl.get("weapon", "")) != "": eqp["weapon"] = Items.make_base(cl.weapon, 1, r)
	if str(cl.get("offhand", "")) != "": eqp["offhand"] = Items.make_base(cl.offhand, 1, r)
	hero = Models.player_rig(cid, eqp)
	add_child(hero)
	hero.position = HERO_POS
	hero.rotation.y = PI + 0.35
	# a soft key light so the calling reads against the fog
	var key = hero.get_node_or_null("KeyLight")
	if key == null:
		key = OmniLight3D.new(); key.name = "KeyLight"
		key.light_color = Color(1.0, 0.8, 0.6); key.light_energy = 0.9; key.omni_range = 5.0
		key.position = Vector3(1.6, 2.4, -2.4)
		hero.add_child(key)
		var rim = OmniLight3D.new(); rim.light_color = Color(0.45, 0.6, 1.0); rim.light_energy = 2.0; rim.omni_range = 4.0
		rim.position = Vector3(-1.4, 2.0, 1.4)
		hero.add_child(rim)

func _process(dt: float) -> void:
	t += dt
	if lantern:
		lantern.light_energy = 4.5 * (1.0 + sin(t * 11.0) * 0.05 + sin(t * 27.0) * 0.04 + (sin(t * 1.3) * 0.08))
	if _cam_k < 1.0:
		_cam_k = minf(1.0, _cam_k + dt * 1.4)
		var k = 1.0 - pow(1.0 - _cam_k, 3.0)
		cam.transform = _cam_from.interpolate_with(_cam_to, k)
	else:
		# slow breathing drift
		var base = _cam_to
		cam.transform = base.translated(Vector3(sin(t * 0.21) * 0.12, sin(t * 0.33) * 0.05, 0))
	if hero and is_instance_valid(hero):
		if hero.has_method("tick"): hero.tick(dt, 0.0)
		hero.rotation.y = PI + 0.35 + sin(t * 0.4) * 0.08
