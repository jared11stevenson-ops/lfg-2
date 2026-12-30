class_name Fx extends Node3D
## Pooled effects in four MultiMeshes. After spawn everything animates on the GPU; pools are fixed so particles are capped.
var quads: MultiMesh; var sparks: MultiMesh; var beams: MultiMesh; var orbs: MultiMesh; var qi := 0; var si := 0; var bi := 0; var on := 0
var time := 0.0; var numbers: Array = []; var shake := 0.0; var density := 1.0; var plain := false ## plain: no coloured discs over the fight, only dust, light and blood
func _mm(mesh: Mesh, n: int, sh: String, custom := true) -> MultiMesh:
	var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_colors = true; m.use_custom_data = custom; m.mesh = mesh; m.instance_count = n
	for i in n: m.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -50, 0))); if custom: m.set_instance_custom_data(i, Color(-99, 0.01, 0, 0))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = m; mi.custom_aabb = AABB(Vector3(-400, -60, -400), Vector3(800, 160, 800)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/%s.gdshader" % sh); mi.material_override = mat; add_child(mi); return m
func _ready() -> void:
	density = [0.35, 0.7, 1.0][int(Game.setting("gfx", 1))]
	var p := PlaneMesh.new(); p.size = Vector2(2, 2); quads = _mm(p, 200, "fx"); var q := QuadMesh.new(); q.size = Vector2(2, 2); sparks = _mm(q, 512, "spark")
	var c := CylinderMesh.new(); c.top_radius = 0.7; c.bottom_radius = 1; c.height = 1; c.cap_top = false; c.cap_bottom = false; c.radial_segments = 12; c.rings = 1; beams = _mm(c, 48, "beam"); orbs = _mm(q, 260, "orb", false); scars = _mm(p, 180, "scar"); smokes = _mm(q, 160, "smoke"); _lights()
var scars: MultiMesh; var ci := 0; var smokes: MultiMesh; var mi_ := 0; var lamps: Array = []; var li := 0
func _lights() -> void: ## three lights shared by everything that flashes
	for i in 3 if Game.setting("gfx", 1) >= 1 else 0: var l := OmniLight3D.new(); l.omni_range = 9; l.light_energy = 0; l.visible = false; add_child(l); lamps.append(l)
func flash(p: Vector3, col: Color, e: float, r := 9.0) -> void: ## blows and spells throw their colour on whatever is round them
	if lamps.is_empty(): return
	var l: OmniLight3D = lamps[li]; li = (li + 1) % lamps.size(); l.position = p + Vector3(0, 1.8, 0); l.light_color = Color(maxf(col.r, 0.05), maxf(col.g, 0.05), maxf(col.b, 0.05)); l.light_energy = e * 0.6; l.omni_range = r; l.visible = true
func scar(p: Vector3, r: float, col: Color, kind: int, dur: float, yaw := -1.0) -> void: ## marks on the ground, oldest replaced first
	scars.set_instance_transform(ci, Transform3D(Basis(Vector3.UP, yaw if yaw != -1.0 else randf() * TAU) * Basis().scaled(Vector3(r, 1, r)), Vector3(p.x, lie(p) + 0.035 + ci * 0.0001, p.z))); scars.set_instance_color(ci, col); scars.set_instance_custom_data(ci, Color(time, dur, kind, randf() * 40)); ci = (ci + 1) % 180
func puff(p: Vector3, col: Color, n := 4, size := 0.9, life := 0.9, spd := 1.2) -> void: ## painted smoke and dust
	for i in maxi(1, int(n * density)):
		smokes.set_instance_transform(mi_, Transform3D(Basis(), Vector3(p.x, maxf(p.y, 0.25), p.z))); smokes.set_instance_color(mi_, Color(col, size)); smokes.set_instance_custom_data(mi_, Color(time, life * randf_range(0.7, 1.25), randf() * 50, spd)); mi_ = (mi_ + 1) % 160
func tick(d: float) -> void:
	for l: OmniLight3D in lamps: if l.visible: l.light_energy *= 1.0 - minf(1, d * 7); l.visible = l.light_energy > 0.08
	time += d; RenderingServer.global_shader_parameter_set("fx_time", time); shake = maxf(0, shake - d * 3.2)
	for i in range(numbers.size() - 1, -1, -1): numbers[i].t += d; if numbers[i].t > 0.7: numbers.remove_at(i)
func lie(p: Vector3) -> float: var r := get_parent() as Run; return r.forest.hill.ground(p.x, p.z) if r and r.forest is Forest and r.forest.hill else 0.0 ## marks and warnings follow the soil
func _q(p: Vector3, yaw: float, sx: float, sz: float, col: Color, dur: float, kind: float, w := 0.0) -> void:
	quads.set_instance_transform(qi, Transform3D(Basis(Vector3.UP, yaw) * Basis().scaled(Vector3(sx, 1, sz)), Vector3(p.x, p.y + lie(p) + 0.06 + qi * 0.0004, p.z))); quads.set_instance_color(qi, col); quads.set_instance_custom_data(qi, Color(time, dur, kind, w)); qi = (qi + 1) % 200
func slash(p: Vector3, yaw: float, r: float, half: float, col: Color, dur := 0.26) -> void:
	if plain: col = col.lerp(Color(0.8, 0.76, 0.7), 0.6) * 0.42; dur *= 0.7
	_q(p + Vector3(0, 0.95, 0), yaw, r, r, col, dur, 0, half)
func ring(p: Vector3, r: float, col: Color, dur := 0.45) -> void:
	if plain: scar(p, r * 0.8, Color(0.34, 0.3, 0.26).lerp(col, 0.12), 2, 0.9); burst(p + Vector3.UP * 0.2, Color(0.4, 0.34, 0.28), mini(14, 4 + int(r)), 4 + r, 0.5); if r >= 3.0: flash(p, col, 1.6, minf(14, r * 1.6))
	puff(p, Color(0.20, 0.18, 0.17).lerp(col, 0.12), mini(12, 4 + int(r * 1.5)), 0.32 + r * 0.06, 0.8, r * 0.75)
	if plain: return
	_q(p, 0, r, r, col, dur, 1); if r >= 3.0: flash(p, col, 0.9, minf(14, r * 1.6))
func tele_circle(p: Vector3, r: float, dur: float, col := Color(1, 0.12, 0.08)) -> void: _q(p, 0, r, r, col, dur, 2)
func tele_line(p: Vector3, dir: Vector3, l: float, w: float, dur: float, col := Color(1, 0.12, 0.08)) -> void: _q(p + dir * l * 0.5, atan2(dir.x, dir.z), w, l * 0.5, col, dur, 3)
func tele_cone(p: Vector3, yaw: float, r: float, half: float, dur: float, col := Color(1, 0.12, 0.08)) -> void: _q(p, yaw, r, r, col, dur, 6, half)
func thrust(p: Vector3, yaw: float, l: float, w: float, col: Color, dur := 0.24) -> void: _q(p + Vector3(sin(yaw) * l * 0.5, 0.95, cos(yaw) * l * 0.5), yaw, w, l * 0.5, col, dur, 7)
func glow(p: Vector3, r: float, col: Color, dur := 0.3) -> void: _q(p, 0, r, r, col * (0.35 if plain else 1.0), dur, 4)
func pool(p: Vector3, r: float, col: Color, dur: float) -> void: _q(p, 0, r, r, col, dur, 5)
func beam(p: Vector3, r: float, h: float, col: Color, dur := 0.5) -> void:
	if r >= 0.5: flash(p, col, 1.1 + r * 0.35); if r >= 0.6: puff(p, Color(0.16, 0.14, 0.14).lerp(col, 0.15), 5, 0.35 + r * 0.15, 1.0, r)
	if r >= 0.8 and h < 12: scar(p, r * 1.5, Color(0.015, 0.012, 0.01), 1, 26)
	beams.set_instance_transform(bi, Transform3D(Basis().scaled(Vector3(r, h, r)), p + Vector3(0, h * 0.5, 0))); beams.set_instance_color(bi, col); beams.set_instance_custom_data(bi, Color(time, dur, 0, 0)); bi = (bi + 1) % 48
func burst(p: Vector3, col: Color, n := 6, spd := 7.0, life := 0.45, size := 1.0) -> void:
	for i in maxi(1, int(n * density)):
		sparks.set_instance_transform(si, Transform3D(Basis(), p)); sparks.set_instance_color(si, Color(col, size)); sparks.set_instance_custom_data(si, Color(time, life * randf_range(0.6, 1.2), randf() * 50, spd)); si = (si + 1) % 512
func number(p: Vector3, v: float, crit := false, col := Color.WHITE) -> void:
	var show_: int = Game.setting("nums", 1); if show_ == 2 and (numbers.size() < 40 or crit) or show_ == 1 and crit and numbers.size() < 8: numbers.append({"p": p + Vector3(randf_range(-0.4, 0.4), 2.0, 0), "v": str(int(v)), "t": 0.0, "c": crit, "col": col})
func add_shake(v: float) -> void: shake = minf(1.0, maxf(shake, v))
var cords: MultiMesh; var cn := 0
func cord(a: Vector3, b: Vector3, w: float, col: Color) -> void: ## a rope, a chain or a line of light between two points, drawn for this frame only
	if cords == null:
		var c := CylinderMesh.new(); c.top_radius = 0.5; c.bottom_radius = 0.5; c.height = 1; c.radial_segments = 5; c.rings = 1; c.cap_top = false; c.cap_bottom = false; var mt := StandardMaterial3D.new(); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.vertex_color_use_as_albedo = true; c.material = mt
		cords = MultiMesh.new(); cords.transform_format = MultiMesh.TRANSFORM_3D; cords.use_colors = true; cords.mesh = c; cords.instance_count = 160; var mi := MultiMeshInstance3D.new(); mi.multimesh = cords; mi.custom_aabb = AABB(Vector3(-400, -60, -400), Vector3(800, 160, 800)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
	var y := b - a; var l := y.length(); if cn >= 160 or l < 0.05: return
	y /= l; var x := (y.cross(Vector3.UP) if absf(y.y) < 0.95 else Vector3.RIGHT).normalized(); cords.set_instance_transform(cn, Transform3D(Basis(x * w, y * l, x.cross(y) * w), (a + b) * 0.5)); cords.set_instance_color(cn, col); cn += 1
func orb_begin() -> void: on = 0; cn = 0
func orb(p: Vector3, s: float, col: Color) -> void: if on < 260: orbs.set_instance_transform(on, Transform3D(Basis().scaled(Vector3.ONE * s), p)); orbs.set_instance_color(on, col); on += 1
func orb_end() -> void:
	orbs.visible_instance_count = on; if cords: cords.visible_instance_count = cn
