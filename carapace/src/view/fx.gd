class_name Fx
extends Node3D
## Pooled one-shot effects.
static var quads := {}
static func quad(tex: String, s: float, add := true) -> QuadMesh:
	var id := "%s%s%s" % [tex, s, add]
	if not quads.has(id):
		var q := QuadMesh.new(); q.size = Vector2(s, s); var m := StandardMaterial3D.new(); m.albedo_texture = load("res://assets/tex/%s.png" % tex); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.vertex_color_use_as_albedo = true; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true; m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if add: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		q.material = m; quads[id] = q
	return quads[id]
var pools := {}; var rings: Array = []
func _ready() -> void:
	for d in [["spark", 7, 26, .45, "soft", .10, true], ["dust", 8, 12, .9, "smoke", 1.1, false], ["blood", 5, 22, .6, "soft", .12, false], ["petal", 3, 60, 1.0, "star", .30, true], ["star", 5, 1, .16, "star", 1.9, true]]:
		var a := []
		for i in d[1]:
			var p := CPUParticles3D.new(); p.emitting = false; p.one_shot = true; p.explosiveness = 1.0; p.amount = d[2]; p.lifetime = d[3]; p.mesh = quad(d[4], d[5], d[6]); p.direction = Vector3.UP; p.scale_amount_min = .5; p.scale_amount_max = 1.2
			var g := Gradient.new(); g.set_color(0, Color.WHITE); g.set_color(1, Color(1, 1, 1, 0)); p.color_ramp = g
			match d[0]:
				"spark": p.spread = 70; p.initial_velocity_min = 3; p.initial_velocity_max = 9; p.gravity = Vector3(0, -12, 0)
				"dust": p.spread = 80; p.initial_velocity_min = .6; p.initial_velocity_max = 2.2; p.gravity = Vector3(0, .3, 0); p.damping_min = 2; p.damping_max = 3; p.angle_max = 360
				"blood": p.spread = 40; p.initial_velocity_min = 2; p.initial_velocity_max = 6; p.gravity = Vector3(0, -13, 0)
				"petal": p.spread = 180; p.initial_velocity_min = 2; p.initial_velocity_max = 8; p.gravity = Vector3(0, -2, 0); p.damping_min = 3; p.damping_max = 5; p.angle_max = 360
				"star": p.initial_velocity_max = 0; p.gravity = Vector3.ZERO; p.angle_max = 360; p.scale_amount_min = .9
			add_child(p); a.append(p)
		pools[d[0]] = {"a": a, "i": 0}
	for i in 5:
		var m := MeshInstance3D.new(); var q := PlaneMesh.new(); q.size = Vector2.ONE; m.mesh = q; var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/ring.gdshader"); m.material_override = sm; m.visible = false; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m); rings.append({"n": m, "t": 9.0, "d": .4})
func burst(k: String, p: Vector3, c: Color, dir := Vector3.UP, s := 1.0) -> void:
	var P: Dictionary = pools[k]; var n: CPUParticles3D = P.a[P.i % P.a.size()]; P.i += 1; n.position = p; n.color = c; n.direction = dir; n.scale = Vector3.ONE * s; n.restart()
func ring(p: Vector3, c: Color, size: float, d := .4, upright := Vector3.ZERO) -> void:
	var b: Dictionary = rings[0]; for r in rings: if r.t / r.d > b.t / b.d: b = r
	b.t = 0.0; b.d = d; b.n.visible = true; b.n.position = p; b.n.scale = Vector3.ONE * size; b.n.basis = (Basis.IDENTITY if upright == Vector3.ZERO else Basis(Quaternion(Vector3.UP, upright.normalized()))) * Basis.from_scale(Vector3.ONE * size); b.n.material_override.set_shader_parameter("color", c)
func _process(dt: float) -> void:
	for r in rings: if r.n.visible: r.t += dt; r.n.material_override.set_shader_parameter("t", minf(1, r.t / r.d)); if r.t >= r.d: r.n.visible = false
