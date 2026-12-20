class_name Fx
extends RefCounted
## Static helpers for transient visuals: numbers, bursts, rings, telegraphs, beams.

static var _flat_mesh: CylinderMesh
static var _quad_mesh: BoxMesh

static func root() -> Node:
	return Game.world

## QA r4 phone light budget for short-lived lights (spell flashes, pillars, projectile glows, zone glows,
## death flashes, elite halos). Each is one more light in the per-object loop of every mesh it touches;
## a busy fight had 10-15 of them. Over the cap an effect keeps its emissive mesh and glow, it just
## doesn't light the room. Low 2, Medium 5, High 10 at once.
const LIGHT_CAP := [2, 5, 10]
static func light_ok() -> bool:
	var tree = Engine.get_main_loop() as SceneTree
	if tree == null: return false
	return tree.get_node_count_in_group("fx_light") < LIGHT_CAP[clampi(Props.quality, 0, 2)]

## A budgeted, unshadowed omni light under `parent` (null when over budget).
static func fx_light(parent: Node, color: Color, energy: float, range_: float) -> OmniLight3D:
	if parent == null or not light_ok(): return null
	var l = OmniLight3D.new()
	l.light_color = color; l.light_energy = energy; l.omni_range = range_
	l.shadow_enabled = false
	l.add_to_group("fx_light")
	parent.add_child(l)
	return l

static var _num_stack := 0.0
static var _num_t := 0

## Floating damage number: pops in, arcs sideways and falls; crits are larger, gold-rimmed and punchier.
static func number(pos: Vector3, text: String, color: Color, size: float = 0.012) -> void:
	var r = root()
	if r == null: return
	var crit = size >= 0.0135
	var on_player = false
	if Game.player and is_instance_valid(Game.player):
		var pp = Game.player.global_position
		on_player = Vector2(pos.x - pp.x, pos.z - pp.z).length() < 0.3 and absf(pos.y - pp.y - 2.1) < 0.5
	if on_player and text.is_valid_int() and not text.begins_with("+"):
		color = color.lerp(Color(1, 0.25, 0.2), 0.6); size *= 0.85; crit = false
	var l = Label3D.new()
	l.text = text + ("!" if crit and text.is_valid_int() and not text.begins_with("+") else "")
	l.modulate = color.lerp(Color(1, 0.86, 0.4), 0.35) if crit else color
	l.font_size = 72 if crit else 60
	l.font = UiTheme.bold()
	l.pixel_size = size * (1.25 if crit else 1.0)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = false
	l.outline_size = 18 if crit else 12
	l.outline_modulate = Color(0.35, 0.05, 0.0, 0.95) if crit else Color(0, 0, 0, 0.9)
	l.render_priority = 6 if crit else 5
	r.add_child(l)
	# fan successive numbers out so bursts of hits stay readable
	var now = Time.get_ticks_msec()
	if now - _num_t > 400: _num_stack = 0.0
	_num_t = now
	_num_stack += 1.0
	var side = (1.0 if int(_num_stack) % 2 == 0 else -1.0) * (0.25 + randf() * 0.35)
	var start = pos + Vector3(randf_range(-0.2, 0.2), fmod(_num_stack, 4.0) * 0.18, randf_range(-0.2, 0.2))
	l.global_position = start
	l.scale = Vector3.ONE * 0.3
	var dur = 0.95 if crit else 0.75
	var tw = l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "scale", Vector3.ONE * (1.4 if crit else 1.15), 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(l, "scale", Vector3.ONE * (1.0 if crit else 0.85), 0.18)
	var tw2 = l.create_tween()
	tw2.set_parallel(true)
	tw2.tween_property(l, "global_position:x", start.x + side, dur)
	tw2.tween_property(l, "global_position:y", start.y + (1.1 if crit else 0.8), dur * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw2.chain().tween_property(l, "global_position:y", start.y + 0.25, dur * 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var tw3 = l.create_tween()
	tw3.tween_interval(dur * 0.55)
	tw3.tween_property(l, "modulate:a", 0.0, dur * 0.45)
	tw3.tween_callback(l.queue_free)

## Directional spray of blood / ichor (glowing for demons, anomalies, myths).
static func spray(pos: Vector3, dir: Vector3, color: Color, count: int = 10, glow: bool = false) -> void:
	var r = root()
	if r == null: return
	var p = CPUParticles3D.new(); p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false; p.one_shot = true
	p.amount = count; p.lifetime = 0.55; p.explosiveness = 0.95
	p.direction = (dir + Vector3(0, 0.6, 0)).normalized()
	p.spread = 38.0
	p.initial_velocity_min = 2.5; p.initial_velocity_max = 6.5
	p.gravity = Vector3(0, -14.0, 0)
	p.scale_amount_min = 0.4; p.scale_amount_max = 1.2
	var sc = Curve.new(); sc.add_point(Vector2(0, 1)); sc.add_point(Vector2(1, 0.2))
	p.scale_amount_curve = sc
	var m = SphereMesh.new()
	m.radius = 0.055; m.height = 0.16; m.radial_segments = 5; m.rings = 3
	m.material = Models.mat(color, 0.35, 2.2 if glow else 0.25)
	p.mesh = m
	p.particle_flag_align_y = true
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.add_child(p)
	p.global_position = pos
	p.emitting = true
	var tw = p.create_tween()
	tw.tween_interval(0.8)
	tw.tween_callback(p.queue_free)

static var _decals := []
static var _splat_tex: Texture2D

static func _splat() -> Texture2D:
	if _splat_tex: return _splat_tex
	var n = 96
	var img = Image.create(n, n, false, Image.FORMAT_RGBA8)
	var fn = FastNoiseLite.new(); fn.frequency = 0.06; fn.seed = 11
	var rng = RandomNumberGenerator.new(); rng.seed = 5
	var drops = []
	for i in 9:
		var a = rng.randf() * TAU
		drops.append([Vector2(cos(a), sin(a)) * rng.randf_range(0.55, 0.9), rng.randf_range(0.05, 0.12)])
	for y in n:
		for x in n:
			var p = Vector2(x, y) / n * 2.0 - Vector2.ONE
			var d = p.length()
			var edge = 0.5 + fn.get_noise_2d(x, y) * 0.35
			var al = clampf((edge - d) * 6.0, 0.0, 1.0)
			for dr in drops:
				al = maxf(al, clampf((dr[1] - p.distance_to(dr[0])) * 30.0, 0.0, 1.0))
			var shade = 0.75 + 0.25 * (1.0 - d)
			img.set_pixel(x, y, Color(shade, shade, shade, al))
	_splat_tex = ImageTexture.create_from_image(img)
	return _splat_tex

## Splatter on the ground that fades over a few seconds (capped count).
static func decal(pos: Vector3, color: Color, radius: float = 1.0) -> void:
	var r = root()
	if r == null: return
	_decals = _decals.filter(func(d): return is_instance_valid(d))
	if _decals.size() > 14:
		_decals[0].queue_free(); _decals.remove_at(0)
	var mi = MeshInstance3D.new()
	var pm = PlaneMesh.new(); pm.size = Vector2(2, 2)
	mi.mesh = pm
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(color.darkened(0.25), 0.9)
	mat.albedo_texture = _splat()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.35
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.add_child(mi)
	mi.global_position = Vector3(pos.x, pos.y + 0.03, pos.z)
	mi.rotation.y = randf() * TAU
	mi.scale = Vector3(radius * 0.25, 1, radius * 0.25)
	_decals.append(mi)
	var tw = mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(radius, 1, radius), 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_interval(7.0)
	tw.tween_property(mat, "albedo_color:a", 0.0, 2.0)
	tw.tween_callback(mi.queue_free)

## A single rising ember / soul mote.
static func ember(pos: Vector3, color: Color) -> void:
	var r = root()
	if r == null: return
	var mi = MeshInstance3D.new()
	var s = SphereMesh.new(); s.radius = 0.04; s.height = 0.08; s.radial_segments = 4; s.rings = 2
	mi.mesh = s
	mi.material_override = Models.mat(color, 0.5, 4.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.add_child(mi)
	mi.global_position = pos
	var tw = mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "global_position", pos + Vector3(randf_range(-0.3, 0.3), randf_range(1.0, 2.0), randf_range(-0.3, 0.3)), 0.9)
	tw.tween_property(mi, "scale", Vector3.ONE * 0.1, 0.9)
	tw.chain().tween_callback(mi.queue_free)

## Soft dust puff at the feet (footsteps, dodges, landings).
static func dust(pos: Vector3, count: int = 5, spread: float = 0.6) -> void:
	var r = root()
	if r == null: return
	var p = CPUParticles3D.new(); p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false; p.one_shot = true
	p.amount = count; p.lifetime = 0.7; p.explosiveness = 0.9
	p.direction = Vector3.UP; p.spread = 80.0
	p.initial_velocity_min = 0.3 * spread; p.initial_velocity_max = 1.2 * spread
	p.gravity = Vector3(0, 0.4, 0)
	p.damping_min = 1.5; p.damping_max = 2.5
	var sc = Curve.new(); sc.add_point(Vector2(0, 0.4)); sc.add_point(Vector2(1, 1.4))
	p.scale_amount_curve = sc
	var m = SphereMesh.new(); m.radius = 0.09; m.height = 0.14; m.radial_segments = 6; m.rings = 3
	m.material = Models.mat(Color(0.42, 0.38, 0.34, 0.35), 1.0, 0.0, 0.35)
	p.mesh = m
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.add_child(p)
	p.global_position = pos + Vector3(0, 0.08, 0)
	p.emitting = true
	var tw = p.create_tween()
	tw.tween_interval(0.9)
	tw.tween_callback(p.queue_free)

static var _ghost_mat: StandardMaterial3D

## Translucent copy of a rig's meshes left behind (dodge afterimage).
static func afterimage(rig: Node3D, color: Color) -> void:
	var r = root()
	if r == null or rig == null or not is_instance_valid(rig): return
	var holder = Node3D.new()
	r.add_child(holder)
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(color, 0.32)
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var n = 0
	for mi in rig.find_children("*", "MeshInstance3D", true, false):
		if not mi.visible or mi.mesh == null: continue
		var g = MeshInstance3D.new()
		g.mesh = mi.mesh
		g.material_override = mat
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(g)
		g.global_transform = mi.global_transform
		n += 1
		if n > 48: break
	var tw = holder.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.32)
	tw.tween_callback(holder.queue_free)

static var _hs_until := 0

## Global hit-stop: time nearly freezes for `dur` real seconds.
static func hitstop(dur: float) -> void:
	if Game.autotest or Engine.time_scale < 0.99 and Time.get_ticks_msec() < _hs_until: return
	var tree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.paused: return
	_hs_until = Time.get_ticks_msec() + int(dur * 1000.0)
	Engine.time_scale = 0.06
	tree.create_timer(dur, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)

static func burst(pos: Vector3, color: Color, count: int = 12, speed: float = 4.0, life: float = 0.5, size: float = 0.12, grav: float = -6.0) -> void:
	var r = root()
	if r == null: return
	var p = CPUParticles3D.new(); p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	var c = TorusMesh.new()
	c.inner_radius = 0.86; c.outer_radius = 1.0; c.rings = 32; c.ring_segments = 4
	m.mesh = c
	m.material_override = Models.mat(Color(color, 0.7), 0.5, 1.2, 0.7)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.add_child(m)
	m.global_position = Vector3(pos.x, pos.y + 0.1, pos.z)
	m.scale = Vector3(0.1, 0.15, 0.1)
	var tw = m.create_tween()
	tw.set_parallel(true)
	tw.tween_property(m, "scale", Vector3(radius, 0.15, radius), dur).set_ease(Tween.EASE_OUT)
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
	fx_light(m, color, 4.0, radius * 3.0)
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
	var l = fx_light(r, color, energy, range_)
	if l == null: return
	l.global_position = pos
	var tw = l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, dur)
	tw.tween_callback(l.queue_free)

static func shake(amount: float) -> void:
	if Game.player and Game.player.has_method("add_shake"):
		Game.player.add_shake(amount)
