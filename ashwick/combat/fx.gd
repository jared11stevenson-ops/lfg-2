class_name Fx extends Node3D
## Pooled effects in four MultiMeshes. After spawn everything animates on the GPU; pools are fixed so particles are capped.
var quads: MultiMesh; var sparks: MultiMesh; var beams: MultiMesh; var orbs: MultiMesh; var qi := 0; var si := 0; var bi := 0; var on := 0
var time := 0.0; var numbers: Array = []; var shake := 0.0; var density := 1.0
func _mm(mesh: Mesh, n: int, sh: String, custom := true) -> MultiMesh:
	var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_colors = true; m.use_custom_data = custom; m.mesh = mesh; m.instance_count = n
	for i in n: m.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -50, 0))); if custom: m.set_instance_custom_data(i, Color(-99, 0.01, 0, 0))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = m; mi.custom_aabb = AABB(Vector3(-400, -60, -400), Vector3(800, 160, 800)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/%s.gdshader" % sh); mi.material_override = mat; add_child(mi); return m
func _ready() -> void:
	density = [0.35, 0.7, 1.0][int(Game.setting("gfx", 1))]
	var p := PlaneMesh.new(); p.size = Vector2(2, 2); quads = _mm(p, 200, "fx"); var q := QuadMesh.new(); q.size = Vector2(2, 2); sparks = _mm(q, 512, "spark")
	var c := CylinderMesh.new(); c.top_radius = 0.7; c.bottom_radius = 1; c.height = 1; c.cap_top = false; c.cap_bottom = false; c.radial_segments = 12; c.rings = 1; beams = _mm(c, 48, "beam"); orbs = _mm(q, 260, "orb", false)
func tick(d: float) -> void:
	time += d; RenderingServer.global_shader_parameter_set("fx_time", time); shake = maxf(0, shake - d * 3.2)
	for i in range(numbers.size() - 1, -1, -1): numbers[i].t += d; if numbers[i].t > 0.7: numbers.remove_at(i)
func _q(p: Vector3, yaw: float, sx: float, sz: float, col: Color, dur: float, kind: float, w := 0.0) -> void:
	quads.set_instance_transform(qi, Transform3D(Basis(Vector3.UP, yaw) * Basis().scaled(Vector3(sx, 1, sz)), Vector3(p.x, p.y + 0.06 + qi * 0.0004, p.z))); quads.set_instance_color(qi, col); quads.set_instance_custom_data(qi, Color(time, dur, kind, w)); qi = (qi + 1) % 200
func slash(p: Vector3, yaw: float, r: float, half: float, col: Color, dur := 0.26) -> void: _q(p + Vector3(0, 0.95, 0), yaw, r, r, col, dur, 0, half)
func ring(p: Vector3, r: float, col: Color, dur := 0.45) -> void: _q(p, 0, r, r, col, dur, 1)
func tele_circle(p: Vector3, r: float, dur: float, col := Color(1, 0.12, 0.08)) -> void: _q(p, 0, r, r, col, dur, 2)
func tele_line(p: Vector3, dir: Vector3, l: float, w: float, dur: float, col := Color(1, 0.12, 0.08)) -> void: _q(p + dir * l * 0.5, atan2(dir.x, dir.z), w, l * 0.5, col, dur, 3)
func tele_cone(p: Vector3, yaw: float, r: float, half: float, dur: float, col := Color(1, 0.12, 0.08)) -> void: _q(p, yaw, r, r, col, dur, 6, half)
func thrust(p: Vector3, yaw: float, l: float, w: float, col: Color, dur := 0.24) -> void: _q(p + Vector3(sin(yaw) * l * 0.5, 0.95, cos(yaw) * l * 0.5), yaw, w, l * 0.5, col, dur, 7)
func glow(p: Vector3, r: float, col: Color, dur := 0.3) -> void: _q(p, 0, r, r, col, dur, 4)
func pool(p: Vector3, r: float, col: Color, dur: float) -> void: _q(p, 0, r, r, col, dur, 5)
func beam(p: Vector3, r: float, h: float, col: Color, dur := 0.5) -> void:
	beams.set_instance_transform(bi, Transform3D(Basis().scaled(Vector3(r, h, r)), p + Vector3(0, h * 0.5, 0))); beams.set_instance_color(bi, col); beams.set_instance_custom_data(bi, Color(time, dur, 0, 0)); bi = (bi + 1) % 48
func burst(p: Vector3, col: Color, n := 6, spd := 7.0, life := 0.45, size := 1.0) -> void:
	for i in maxi(1, int(n * density)):
		sparks.set_instance_transform(si, Transform3D(Basis(), p)); sparks.set_instance_color(si, Color(col, size)); sparks.set_instance_custom_data(si, Color(time, life * randf_range(0.6, 1.2), randf() * 50, spd)); si = (si + 1) % 512
func number(p: Vector3, v: float, crit := false, col := Color.WHITE) -> void:
	var show_: int = Game.setting("nums", 1); if show_ == 2 and (numbers.size() < 40 or crit) or show_ == 1 and crit and numbers.size() < 8: numbers.append({"p": p + Vector3(randf_range(-0.4, 0.4), 2.0, 0), "v": str(int(v)), "t": 0.0, "c": crit, "col": col})
func add_shake(v: float) -> void: shake = minf(1.0, maxf(shake, v))
func orb_begin() -> void: on = 0
func orb(p: Vector3, s: float, col: Color) -> void: if on < 260: orbs.set_instance_transform(on, Transform3D(Basis().scaled(Vector3.ONE * s), p)); orbs.set_instance_color(on, col); on += 1
func orb_end() -> void: orbs.visible_instance_count = on
