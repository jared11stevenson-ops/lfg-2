class_name Fx
extends RefCounted
## Static helpers for transient visuals: numbers, bursts, rings, telegraphs, beams.

static var _flat_mesh: CylinderMesh
static var _quad_mesh: BoxMesh

static func root() -> Node:
	return Game.world

static func number(pos: Vector3, text: String, color: Color, size: float = 0.012) -> void:
	var r = root()
	if r == null: return
	var l = Label3D.new()
	l.text = text
	l.modulate = color
	l.font_size = 64
	l.pixel_size = size
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.outline_size = 14
	l.outline_modulate = Color(0, 0, 0, 0.9)
	l.render_priority = 5
	r.add_child(l)
	l.global_position = pos + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3))
	var tw = l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "global_position:y", pos.y + 1.2, 0.8)
	tw.tween_property(l, "modulate:a", 0.0, 0.8).set_delay(0.3)
	tw.chain().tween_callback(l.queue_free)

static func burst(pos: Vector3, color: Color, count: int = 12, speed: float = 4.0, life: float = 0.5, size: float = 0.12, grav: float = -6.0) -> void:
	var r = root()
	if r == null: return
	var p = CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.amount = count
	p.lifetime = life
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, grav, 0)
	var m = SphereMesh.new()
	m.radius = size; m.height = size * 2; m.radial_segments = 5; m.rings = 3
	m.material = Models.mat(color, 0.5, 2.5)
	p.mesh = m
	p.scale_amount_min = 0.5
	r.add_child(p)
	p.global_position = pos
	p.emitting = true
	var tw = p.create_tween()
	tw.tween_interval(life + 0.2)
	tw.tween_callback(p.queue_free)

static func ring(pos: Vector3, radius: float, color: Color, dur: float = 0.4, height: float = 0.15) -> void:
	var r = root()
	if r == null: return
	var m = MeshInstance3D.new()
	var c = CylinderMesh.new()
	c.top_radius = 1.0; c.bottom_radius = 1.0; c.height = height; c.radial_segments = 24
	m.mesh = c
	m.material_override = Models.mat(Color(color, 0.55), 0.5, 2.0, 0.55)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.add_child(m)
	m.global_position = Vector3(pos.x, pos.y + 0.1, pos.z)
	m.scale = Vector3(0.1, 1, 0.1)
	var tw = m.create_tween()
	tw.set_parallel(true)
	tw.tween_property(m, "scale", Vector3(radius, 1, radius), dur).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "transparency", 1.0, dur)
	tw.chain().tween_callback(m.queue_free)

static func pillar(pos: Vector3, radius: float, color: Color, dur: float = 0.5, height: float = 14.0) -> void:
	var r = root()
	if r == null: return
	var m = MeshInstance3D.new()
	var c = CylinderMesh.new()
	c.top_radius = 1.0; c.bottom_radius = 1.0; c.height = height; c.radial_segments = 16
	m.mesh = c
	m.material_override = Models.mat(Color(color, 0.6), 0.5, 3.0, 0.6)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.add_child(m)
	m.global_position = Vector3(pos.x, pos.y + height / 2.0, pos.z)
	m.scale = Vector3(radius, 1, radius)
	var l = OmniLight3D.new()
	l.light_color = color; l.light_energy = 4.0; l.omni_range = radius * 3.0
	m.add_child(l)
	var tw = m.create_tween()
	tw.set_parallel(true)
	tw.tween_property(m, "scale", Vector3(radius * 0.2, 1, radius * 0.2), dur)
	tw.tween_property(m, "transparency", 1.0, dur)
	tw.chain().tween_callback(m.queue_free)

## Ground telegraph: returns the node; caller frees (or it self-frees after dur).
static func telegraph_circle(pos: Vector3, radius: float, dur: float, color: Color = Color(1, 0.2, 0.15)) -> Node3D:
	var r = root()
	if r == null: return null
	var n = Node3D.new()
	var base = MeshInstance3D.new()
	var c = CylinderMesh.new()
	c.top_radius = 1.0; c.bottom_radius = 1.0; c.height = 0.04; c.radial_segments = 28
	base.mesh = c
	base.material_override = Models.mat(Color(color, 0.22), 0.5, 1.2, 0.22)
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(base)
	var fill = MeshInstance3D.new()
	fill.mesh = c
	fill.material_override = Models.mat(Color(color, 0.5), 0.5, 2.0, 0.5)
	fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fill.position.y = 0.03
	n.add_child(fill)
	r.add_child(n)
	n.global_position = Vector3(pos.x, pos.y + 0.06, pos.z)
	base.scale = Vector3(radius, 1, radius)
	fill.scale = Vector3(0.05, 1, 0.05)
	var tw = n.create_tween()
	tw.tween_property(fill, "scale", Vector3(radius, 1, radius), dur)
	tw.tween_callback(n.queue_free)
	return n

static func telegraph_line(pos: Vector3, dir: Vector3, length: float, width: float, dur: float, color: Color = Color(1, 0.2, 0.15)) -> Node3D:
	var r = root()
	if r == null: return null
	var n = Node3D.new()
	var base = MeshInstance3D.new()
	var b = BoxMesh.new()
	b.size = Vector3(width, 0.04, length)
	base.mesh = b
	base.position = Vector3(0, 0, -length / 2.0)
	base.material_override = Models.mat(Color(color, 0.22), 0.5, 1.2, 0.22)
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(base)
	var fill = MeshInstance3D.new()
	fill.mesh = b
	fill.material_override = Models.mat(Color(color, 0.5), 0.5, 2.0, 0.5)
	fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fill.position = Vector3(0, 0.02, 0)
	n.add_child(fill)
	r.add_child(n)
	n.global_position = Vector3(pos.x, pos.y + 0.06, pos.z)
	n.look_at(n.global_position + Vector3(dir.x, 0, dir.z), Vector3.UP)
	fill.scale = Vector3(1, 1, 0.02)
	fill.position.z = 0.0
	var tw = n.create_tween()
	tw.set_parallel(true)
	tw.tween_property(fill, "scale:z", 1.0, dur)
	tw.tween_property(fill, "position:z", -length / 2.0, dur)
	tw.chain().tween_callback(n.queue_free)
	return n

static func beam(from: Vector3, to: Vector3, color: Color, dur: float = 0.15, width: float = 0.08) -> void:
	var r = root()
	if r == null: return
	var m = MeshInstance3D.new()
	var b = BoxMesh.new()
	var d = from.distance_to(to)
	b.size = Vector3(width, width, maxf(d, 0.01))
	m.mesh = b
	m.material_override = Models.mat(color, 0.4, 4.0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.add_child(m)
	m.global_position = (from + to) * 0.5
	if d > 0.01:
		m.look_at(to, Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT)
	var tw = m.create_tween()
	tw.tween_property(m, "scale", Vector3(0.1, 0.1, 1.0), dur)
	tw.tween_callback(m.queue_free)

static func light_flash(pos: Vector3, color: Color, energy: float = 3.0, range_: float = 8.0, dur: float = 0.3) -> void:
	var r = root()
	if r == null: return
	var l = OmniLight3D.new()
	l.light_color = color; l.light_energy = energy; l.omni_range = range_
	r.add_child(l)
	l.global_position = pos
	var tw = l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, dur)
	tw.tween_callback(l.queue_free)

static func shake(amount: float) -> void:
	if Game.player and Game.player.has_method("add_shake"):
		Game.player.add_shake(amount)
