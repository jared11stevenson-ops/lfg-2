extends Node
## Short-lived visual effects. All meshes and particle materials are built once and shared.
var spark: ParticleProcessMaterial; var smoke_tex: GradientTexture2D; var cache := {}; var headless := false
func _ready() -> void:
	headless = DisplayServer.get_name() == "headless"; smoke_tex = GradientTexture2D.new(); smoke_tex.fill = GradientTexture2D.FILL_RADIAL; smoke_tex.fill_from = Vector2(.5, .5); smoke_tex.fill_to = Vector2(.5, 0); var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0)); smoke_tex.gradient = g
func glow(c: Color, e := 4.0, add := true) -> StandardMaterial3D:
	var k := "%s%s%s" % [c, e, add]
	if not cache.has(k):
		var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(c.r * e, c.g * e, c.b * e, c.a); m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if add: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cache[k] = m
	return cache[k]
func ok() -> bool: return not headless and is_instance_valid(Game.level)
func node(n: Node3D, p: Vector3, life: float) -> void: Game.level.add_child(n); n.global_position = p; get_tree().create_timer(life, false).timeout.connect(n.queue_free)
func tracer(a: Vector3, b: Vector3, c: Color, w := .018, life := .07) -> void:
	if not ok() or a.distance_to(b) < .1: return
	var m := MeshInstance3D.new(); var x := BoxMesh.new(); x.size = Vector3(w, w, 1); m.mesh = x; m.material_override = glow(c, 5.0); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; node(m, (a + b) * .5, life + .05)
	m.look_at(b, Vector3.UP if absf((b - a).normalized().y) < .98 else Vector3.RIGHT); m.scale = Vector3(1, 1, a.distance_to(b)); var t := m.create_tween(); t.tween_property(m, "scale", Vector3(.01, .01, a.distance_to(b)), life)
func light(p: Vector3, c: Color, e := 4.0, r := 6.0, life := .08) -> void:
	if not ok(): return
	var l := OmniLight3D.new(); l.light_color = c; l.light_energy = e; l.omni_range = r; node(l, p, life + .02); l.create_tween().tween_property(l, "light_energy", 0.0, life)
func burst(p: Vector3, n: Vector3, c: Color, count := 14, speed := 6.0, size := .03, life := .5, grav := 12.0, energy := 5.0) -> void:
	if not ok(): return
	var q := GPUParticles3D.new(); var pm := ParticleProcessMaterial.new(); pm.direction = n; pm.spread = 50; pm.initial_velocity_min = speed * .3; pm.initial_velocity_max = speed; pm.gravity = Vector3(0, -grav, 0); pm.scale_min = .4; pm.scale_max = 1.2; pm.damping_min = 1; pm.damping_max = 3; pm.particle_flag_align_y = true
	var sc := CurveTexture.new(); var cu := Curve.new(); cu.add_point(Vector2(0, 1)); cu.add_point(Vector2(1, 0)); sc.curve = cu; pm.scale_curve = sc
	var b := BoxMesh.new(); b.size = Vector3(size * .4, size * 2.4, size * .4); b.material = glow(c, energy, energy > 1); q.draw_pass_1 = b; q.process_material = pm; q.amount = count; q.lifetime = life; q.one_shot = true; q.explosiveness = .95; node(q, p, life + .3); q.emitting = true
func smoke(p: Vector3, c: Color, count := 12, size := 1.4, life := 1.4, speed := 1.6) -> void:
	if not ok(): return
	var q := GPUParticles3D.new(); var pm := ParticleProcessMaterial.new(); pm.direction = Vector3.UP; pm.spread = 80; pm.initial_velocity_min = speed * .4; pm.initial_velocity_max = speed; pm.gravity = Vector3(0, .6, 0); pm.scale_min = .5; pm.scale_max = 1.3; pm.angle_max = 360; pm.damping_min = .8; pm.damping_max = 1.6; pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; pm.emission_sphere_radius = size * .3
	var gt := GradientTexture1D.new(); var g := Gradient.new(); g.set_color(0, c); g.set_color(1, Color(c, 0)); gt.gradient = g; pm.color_ramp = gt
	var m := QuadMesh.new(); m.size = Vector2.ONE * size; var k := "smoke"
	if not cache.has(k): var s := StandardMaterial3D.new(); s.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; s.billboard_keep_scale = true; s.vertex_color_use_as_albedo = true; s.albedo_texture = smoke_tex; s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.roughness = 1; s.proximity_fade_enabled = true; s.proximity_fade_distance = .6; cache[k] = s
	m.material = cache[k]; q.draw_pass_1 = m; q.process_material = pm; q.amount = count; q.lifetime = life; q.one_shot = true; q.explosiveness = .9; node(q, p, life + .3); q.emitting = true
func ring(p: Vector3, c: Color, r := 6.0, life := .5, th := .25) -> void:
	if not ok(): return
	var m := MeshInstance3D.new(); var t := TorusMesh.new(); t.inner_radius = 1 - th * .5; t.outer_radius = 1; t.rings = 48; t.ring_segments = 6; m.mesh = t; var mat: StandardMaterial3D = glow(c, 3.0).duplicate(); m.material_override = mat; node(m, p, life + .05); m.scale = Vector3(.2, .3, .2)
	var w := m.create_tween().set_parallel(); w.tween_property(m, "scale", Vector3(r, .5, r), life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC); w.tween_property(mat, "albedo_color:a", 0.0, life)
func muzzle(p: Vector3, d: Vector3, c := Color(1, .7, .35)) -> void: light(p, c, 5, 7, .06); burst(p, d, c, 5, 5, .025, .12, 0); tracer(p, p + d * .35, c, .09, .04)
func impact(p: Vector3, n: Vector3) -> void: burst(p, n, Color(1, .65, .3), 8, 5, .018, .35); smoke(p + n * .08, Color(.4, .4, .42, .35), 3, .35, .6, .7)
func blood(p: Vector3, d: Vector3) -> void: burst(p, d + Vector3.UP * .3, Color(.22, .008, .006), 12, 3.6, .035, .5, 12, 1.0)
func explosion(p: Vector3, c := Color(1, .55, .2), r := 5.0) -> void: light(p + Vector3.UP * .5, c, 14, r * 3, .35); burst(p, Vector3.UP, c, 46, r * 2.4, .06, .8); ring(p + Vector3.UP * .2, c, r, .45); smoke(p, Color(.13, .12, .12, .75), 14, r * .5, 2.0, r * .5)
