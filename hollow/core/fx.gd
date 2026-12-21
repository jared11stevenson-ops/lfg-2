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
	l.light_color = color; l.light_energy = energy * (0.5 if reduced_motion() else 1.0); l.omni_range = range_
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

# ------------------------------------------------------------------ v1.0 accessibility
static func _setting(k: String, d = false):
	var tree = Engine.get_main_loop() as SceneTree
	if tree == null: return d
	var g = tree.root.get_node_or_null("/root/Game")
	if g == null: return d
	return g.settings.get(k, d)

static func colour_safe() -> bool:
	return bool(_setting("colour_safe", false))

static func reduced_motion() -> bool:
	return bool(_setting("reduced_motion", false))

## Colour-safe palette: warm danger (red, orange, pink, gold) reads as a strong orange, everything else (poison
## green, frost, void purple) as blue, so no zone depends on telling red from green. Off: the colour as given.
const SAFE_ORANGE := Color(1.0, 0.56, 0.04)
const SAFE_BLUE := Color(0.18, 0.55, 1.0)
static func danger_color(base: Color = Color(1, 0.2, 0.15)) -> Color:
	if not colour_safe(): return base
	var h = base.h
	return SAFE_ORANGE if (h < 0.17 or h > 0.8 or base.s < 0.15) else SAFE_BLUE

const SAFE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 col : source_color = vec4(1.0, 0.56, 0.04, 1.0);
uniform float alpha = 0.5;
uniform int shape = 0;            // 0 disc (unit radius in mesh space), 1 box
uniform vec2 half_size = vec2(1.0);
uniform float rim_w = 0.16;       // metres (box) or fraction of the radius (disc)
uniform float stripes = 1.0;      // 1 striped, 0 rim only
varying vec3 lp;
varying vec3 wp;
void vertex() { lp = VERTEX; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float st = step(0.5, fract((wp.x + wp.z) * 1.35 - TIME * 0.6)) * stripes;
	float edge;
	if (shape == 0) edge = smoothstep(1.0 - rim_w, 1.0 - rim_w * 0.5, length(lp.xz));
	else { vec2 d = half_size - abs(lp.xz); edge = 1.0 - smoothstep(rim_w * 0.5, rim_w, min(d.x, d.y)); }
	vec3 c = mix(col.rgb, col.rgb * 0.18, st * 0.75);
	ALBEDO = mix(c, vec3(1.0, 0.97, 0.9), edge * 0.85);
	ALPHA = clamp(max(alpha * (1.0 - st * 0.35), edge * 0.95), 0.0, 1.0);
}
"""
static var _safe_shader: Shader
## The striped, rimmed material colour-safe telegraphs use (shape 0 = unit disc mesh, 1 = box of `half` extents).
static func safe_pattern(color: Color = SAFE_ORANGE, alpha: float = 0.5, shape: int = 0, half: Vector2 = Vector2.ONE, striped: bool = true) -> ShaderMaterial:
	if _safe_shader == null:
		_safe_shader = Shader.new(); _safe_shader.code = SAFE_SHADER
	var m = ShaderMaterial.new(); m.shader = _safe_shader
	m.set_shader_parameter("col", color)
	m.set_shader_parameter("alpha", alpha)
	m.set_shader_parameter("shape", shape)
	m.set_shader_parameter("half_size", half)
	m.set_shader_parameter("rim_w", 0.14 if shape == 0 else 0.22)
	m.set_shader_parameter("stripes", 1.0 if striped else 0.0)
	return m

## Ground telegraph: returns the node; caller frees (or it self-frees after dur).
## Colour-safe: the zone takes the blue-orange palette, the full area is striped with a bright rim, and the filling
## disc gets its own rim so the timing reads without colour.
static func telegraph_circle(pos: Vector3, radius: float, dur: float, color: Color = Color(1, 0.2, 0.15)) -> Node3D:
	var r = root()
	if r == null: return null
	var safe = colour_safe()
	color = danger_color(color)
	var n = Node3D.new()
	n.set_meta("colour_safe", safe)
	var base = MeshInstance3D.new()
	var c = CylinderMesh.new()
	c.top_radius = 1.0; c.bottom_radius = 1.0; c.height = 0.04; c.radial_segments = 28
	base.mesh = c
	base.material_override = safe_pattern(color, 0.34, 0) if safe else Models.mat(Color(color, 0.22), 0.5, 1.2, 0.22)
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(base)
	var fill = MeshInstance3D.new()
	fill.mesh = c
	fill.material_override = safe_pattern(color, 0.42, 0, Vector2.ONE, false) if safe else Models.mat(Color(color, 0.5), 0.5, 2.0, 0.5)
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
	var safe = colour_safe()
	color = danger_color(color)
	var n = Node3D.new()
	n.set_meta("colour_safe", safe)
	var base = MeshInstance3D.new()
	var b = BoxMesh.new()
	b.size = Vector3(width, 0.04, length)
	base.mesh = b
	base.position = Vector3(0, 0, -length / 2.0)
	base.material_override = safe_pattern(color, 0.34, 1, Vector2(width, length) * 0.5) if safe else Models.mat(Color(color, 0.22), 0.5, 1.2, 0.22)
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(base)
	var fill = MeshInstance3D.new()
	fill.mesh = b
	fill.material_override = safe_pattern(color, 0.42, 1, Vector2(width, length) * 0.5, false) if safe else Models.mat(Color(color, 0.5), 0.5, 2.0, 0.5)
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
	if reduced_motion(): return
	if Game.player and Game.player.has_method("add_shake"):
		Game.player.add_shake(amount)


# ------------------------------------------------------------------ v0.6 mastery transforms (relicart)
## Every effect below is one or two draws (an ArrayMesh built per call, one additive material) plus at most one
## budgeted fx_light; particle counts scale with Props.quality (Low/Medium/High).

static func _q() -> int:
	return clampi(Props.quality, 0, 2)

## Fresh additive unshaded material (per effect, so its alpha can fade without touching other effects).
static func _glow_mat(color: Color, alpha: float = 1.0, energy: float = 1.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(color.r * energy, color.g * energy, color.b * energy, alpha)
	m.disable_receive_shadows = true
	return m

static func _mi(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh; mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

## Ribbon quads (two crossed planes per segment) along a polyline; widths per point, colours per point.
static func _ribbon(pts: PackedVector3Array, widths: PackedFloat32Array, cols: PackedColorArray, flat := false) -> ArrayMesh:
	var v := PackedVector3Array(); var c := PackedColorArray(); var idx := PackedInt32Array()
	var planes := [Vector3.UP] if flat else [Vector3.UP, Vector3.ZERO]
	for pl in planes:
		var base := v.size()
		for i in pts.size():
			var d: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
			var side: Vector3
			if pl == Vector3.UP: side = d.cross(Vector3.UP).normalized()
			else: side = Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT
			if side.length() < 0.01: side = Vector3.RIGHT
			v.append(pts[i] + side * widths[i] * 0.5); v.append(pts[i] - side * widths[i] * 0.5)
			c.append(cols[i]); c.append(cols[i])
		for i in pts.size() - 1:
			var a := base + i * 2
			idx.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_COLOR] = c; arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am

## Vertical glow sheet standing on a polyline: bright at the foot, fading to nothing at `h` (scaled by local width).
static func _curtain(pts: PackedVector3Array, widths: PackedFloat32Array, h: float) -> ArrayMesh:
	var v := PackedVector3Array(); var c := PackedColorArray(); var idx := PackedInt32Array()
	for i in pts.size():
		var hh := h * clampf(widths[i] * 2.2, 0.2, 1.0)
		v.append(pts[i]); v.append(pts[i] + Vector3(0, hh, 0))
		c.append(Color(1, 1, 1, 0.9)); c.append(Color(1, 1, 1, 0))
	for i in pts.size() - 1:
		var a := i * 2
		idx.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_COLOR] = c; arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am

static func _sparks(pos: Vector3, color: Color, count: int, up: float = 3.0, life: float = 0.7, size: float = 0.05, box := Vector3.ZERO) -> void:
	var r = root()
	if r == null or count <= 0: return
	var p := CPUParticles3D.new(); p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false; p.one_shot = true; p.amount = count; p.lifetime = life; p.explosiveness = 0.85
	p.direction = Vector3.UP; p.spread = 30.0
	p.initial_velocity_min = up * 0.4; p.initial_velocity_max = up
	p.gravity = Vector3(0, -2.0, 0); p.damping_min = 0.5; p.damping_max = 1.5
	if box != Vector3.ZERO:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = box
	var sc := Curve.new(); sc.add_point(Vector2(0, 1)); sc.add_point(Vector2(1, 0))
	p.scale_amount_curve = sc
	var m := QuadMesh.new(); m.size = Vector2(size, size * 2.6)
	var mat := _glow_mat(color, 1.0, 2.6)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.material = mat
	p.mesh = m
	r.add_child(p)
	p.global_position = pos
	p.emitting = true
	var tw = p.create_tween()
	tw.tween_interval(life + 0.3)
	tw.tween_callback(p.queue_free)

## Ground fissure from a to b: a jagged glowing crack tears open along the line (fast), glows, then cools over `dur`.
## Readable from the chase camera: bright core, dark scorched rim, embers rising along it.
static func fissure(a: Vector3, b: Vector3, color: Color, dur: float = 1.2) -> Node3D:
	var r = root()
	if r == null: return null
	var L := Vector2(b.x - a.x, b.z - a.z).length()
	if L < 0.05: return null
	var n := int(clampf(L * 2.2, 5, 18))
	var rng := RandomNumberGenerator.new(); rng.seed = int(a.x * 131.0 + a.z * 71.0 + L * 17.0)
	var core := PackedVector3Array(); var w := PackedFloat32Array(); var cc := PackedColorArray()
	var rim_w := PackedFloat32Array(); var rc := PackedColorArray()
	for i in n + 1:
		var t := float(i) / n
		var jag := 0.0 if (i == 0 or i == n) else rng.randf_range(-0.22, 0.22)
		core.append(Vector3(t * L, 0.035, jag))
		var wid := 0.5 * sin(PI * clampf(t * 1.1 + 0.05, 0, 1)) + 0.08
		w.append(wid); cc.append(Color(1, 1, 1, 1))
		rim_w.append(wid * 3.2 + 0.25); rc.append(Color(0.25, 0.25, 0.25, 1))
	var node := Node3D.new()
	r.add_child(node)
	node.global_position = a
	node.rotation.y = atan2(-(b.z - a.z), b.x - a.x)
	var rim_mat := StandardMaterial3D.new()   # scorched rim: dark, alpha-blended (not additive), reads on light ground
	rim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rim_mat.albedo_color = Color(0.04, 0.02, 0.01, 0.75)
	rim_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rim := _mi(_ribbon(core, rim_w, rc, true), rim_mat)
	rim.position.y = -0.01
	node.add_child(rim)
	var mat := _glow_mat(color, 1.0, 2.4)
	var crack := _mi(_ribbon(core, w, cc, true), mat)
	node.add_child(crack)
	var curtain_mat := _glow_mat(color, 0.7, 1.4)
	node.add_child(_mi(_curtain(core, w, 0.55), curtain_mat))
	node.scale = Vector3(0.05, 1, 1)
	var l := fx_light(node, color, 2.5, maxf(3.0, L * 0.7))
	if l: l.position = Vector3(L * 0.5, 0.5, 0)
	_sparks((a + b) * 0.5 + Vector3(0, 0.1, 0), color, [5, 9, 16][_q()], 2.6, 0.8, 0.05, Vector3(L * 0.45, 0.05, 0.2))
	var tw := node.create_tween()
	tw.tween_property(node, "scale:x", 1.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(maxf(0.0, dur * 0.45))
	tw.set_parallel(true)
	tw.tween_property(mat, "albedo_color:a", 0.0, maxf(0.15, dur * 0.55))
	tw.tween_property(rim_mat, "albedo_color:a", 0.0, maxf(0.15, dur * 0.55))
	tw.tween_property(curtain_mat, "albedo_color:a", 0.0, maxf(0.12, dur * 0.35))
	if l: tw.tween_property(l, "light_energy", 0.0, maxf(0.15, dur * 0.4))
	tw.chain().tween_callback(node.queue_free)
	return node

## Stones (or motes) circling `node` at chest height. Returns the spinning holder; its children are the stones
## (read their global_position for hits). dur <= 0 keeps it until the caller frees it.
static func orbit(node: Node3D, count: int, radius: float, color: Color, dur: float = 4.0) -> Node3D:
	if node == null or not is_instance_valid(node): return null
	var holder := Node3D.new()
	holder.name = "orbit"
	node.add_child(holder)
	holder.position = Vector3(0, 1.15, 0)
	var stone_m := Models.mat(color.darkened(0.15), 0.6, 2.2)
	var sm := SphereMesh.new(); sm.radius = 0.12; sm.height = 0.2; sm.radial_segments = 6; sm.rings = 3
	var trail_mat := _glow_mat(color, 0.55, 1.4)
	# one faint ring ribbon traces the path (cheap, makes the orbit readable when the stones are small on a phone)
	var rp := PackedVector3Array(); var rw := PackedFloat32Array(); var rc := PackedColorArray()
	for i in 33:
		var a := float(i) / 32.0 * TAU
		rp.append(Vector3(cos(a) * radius, 0, sin(a) * radius)); rw.append(0.04 + radius * 0.012); rc.append(Color(1, 1, 1, 0.5 + 0.5 * sin(a * float(maxi(count, 1)))))
	holder.add_child(_mi(_ribbon(rp, rw, rc, true), trail_mat))
	for i in maxi(count, 1):
		var a := float(i) / maxi(count, 1) * TAU
		var s := _mi(sm, stone_m)
		s.position = Vector3(cos(a) * radius, 0.08 * sin(a * 2.0), sin(a) * radius)
		s.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
		holder.add_child(s)
	holder.scale = Vector3.ONE * 0.2
	var tw := holder.create_tween()
	tw.tween_property(holder, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var spin := holder.create_tween().set_loops()
	spin.tween_property(holder, "rotation:y", -TAU, 0.9).as_relative()
	if dur > 0.0:
		var end := holder.create_tween()
		end.tween_interval(dur)
		end.tween_property(holder, "scale", Vector3.ONE * 0.05, 0.18)
		end.tween_callback(func():
			spin.kill()
			holder.queue_free())
	return holder

static var _echo_mat: StandardMaterial3D

## A pale ghost of the caster in its current pose, appearing after `delay` s: it flares in, drifts a step forward
## and fades (the "echo" that repeats a strike). Merged skinned rigs are snapshotted through their skeleton.
static func echo(rig_or_node: Node3D, delay: float = 0.0, color: Color = Color(0.65, 0.85, 1.0)) -> void:
	var r = root()
	if r == null or rig_or_node == null or not is_instance_valid(rig_or_node): return
	if delay > 0.0:
		var tree = Engine.get_main_loop() as SceneTree
		tree.create_timer(delay, false).timeout.connect(func(): echo(rig_or_node, 0.0, color))
		return
	var holder := Node3D.new()
	r.add_child(holder)
	var mat := _glow_mat(color, 0.62, 1.15)
	mat.vertex_color_use_as_albedo = false
	var done := {}
	var n := 0
	for mi in rig_or_node.find_children("*", "MeshInstance3D", true, false):
		if not mi.visible or mi.mesh == null or not mi.is_visible_in_tree(): continue
		if mi.get_parent() and mi.get_parent().name == "orbit": continue
		var sk = mi.get_parent()
		if mi.skin != null and sk is Skeleton3D:
			if done.has(sk): continue
			done[sk] = true
			var dup: Node3D = sk.duplicate(0)
			holder.add_child(dup)
			dup.global_transform = sk.global_transform
			for c in dup.find_children("*", "MeshInstance3D", true, false):
				c.material_override = mat; c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				c.lod_bias = 0.25
		else:
			var g := _mi(mi.mesh, mat)
			holder.add_child(g)
			g.global_transform = mi.global_transform
		n += 1
		if n > 28: break
	var fwd: Vector3 = -rig_or_node.global_transform.basis.z.normalized()
	var start := holder.global_position
	var tw := holder.create_tween()
	tw.set_parallel(true)
	tw.tween_property(holder, "global_position", start + fwd * 0.6, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.5).set_delay(0.08)
	tw.chain().tween_callback(holder.queue_free)
	ring(rig_or_node.global_position, 1.4, color, 0.35)

## Chain arc a -> b: a jagged bolt that re-forks twice in ~0.2 s, plus a spark pop at b.
static func arc(a: Vector3, b: Vector3, color: Color = Color(0.6, 0.8, 1.0)) -> void:
	var r = root()
	if r == null: return
	var node := Node3D.new()
	r.add_child(node)
	var mat := _glow_mat(color, 1.0, 2.6)
	var mi := _mi(_arc_mesh(a, b), mat)
	node.add_child(mi)
	var l := fx_light(node, color, 2.0, 4.0)
	if l: l.global_position = b + Vector3(0, 0.3, 0)
	_sparks(b, color, [3, 5, 8][_q()], 2.5, 0.35, 0.04)
	var tw := node.create_tween()
	for k in 2:
		tw.tween_interval(0.06)
		tw.tween_callback(func():
			if is_instance_valid(mi): mi.mesh = _arc_mesh(a, b))
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.12)
	tw.tween_callback(node.queue_free)

static func _arc_mesh(a: Vector3, b: Vector3) -> ArrayMesh:
	var d := b - a
	var n := clampi(int(d.length() * 2.0) + 3, 4, 12)
	var side := d.cross(Vector3.UP).normalized()
	if side.length() < 0.1: side = Vector3.RIGHT
	var up := side.cross(d).normalized()
	var pts := PackedVector3Array(); var w := PackedFloat32Array(); var c := PackedColorArray()
	for i in n + 1:
		var t := float(i) / n
		var off := Vector3.ZERO if (i == 0 or i == n) else (side * randf_range(-0.35, 0.35) + up * randf_range(-0.3, 0.3)) * sin(PI * t)
		pts.append(a + d * t + off); w.append(0.09 * (1.0 - 0.4 * t) + 0.03); c.append(Color(1, 1, 1, 1))
	return _ribbon(pts, w, c)

## A fan of `count` streaks from pos spread over spread_deg around dir (Five Stones, fanned shots): flicks out, fades.
static func fan_trail(pos: Vector3, dir: Vector3, spread_deg: float, count: int, color: Color, length: float = 5.0) -> void:
	var r = root()
	if r == null: return
	dir.y = 0
	if dir.length() < 0.01: dir = Vector3.FORWARD
	dir = dir.normalized()
	var v := PackedVector3Array(); var cc := PackedColorArray(); var idx := PackedInt32Array()
	count = maxi(count, 1)
	for i in count:
		var t := 0.5 if count == 1 else float(i) / (count - 1)
		var ang := deg_to_rad(-spread_deg * 0.5 + spread_deg * t)
		var d := dir.rotated(Vector3.UP, ang)
		var side := d.cross(Vector3.UP).normalized()
		var segs := 6
		for k in segs + 1:
			var s := float(k) / segs
			var p := d * (0.3 + s * length) + Vector3(0, -0.15 * s * s, 0)
			var wd := 0.16 * (1.0 - s) + 0.02
			var a := Color(1, 1, 1, (1.0 - s) * (0.4 + 0.6 * sin(PI * minf(1.0, s * 3.0))))
			for pl in [side, Vector3.UP]:
				v.append(p + pl * wd); v.append(p - pl * wd)
				cc.append(a); cc.append(a)
		var base := i * (segs + 1) * 4
		for k in segs:
			var q0 := base + k * 4; var q1 := q0 + 4
			idx.append_array([q0, q0 + 1, q1, q0 + 1, q1 + 1, q1])
			idx.append_array([q0 + 2, q0 + 3, q1 + 2, q0 + 3, q1 + 3, q1 + 2])
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_COLOR] = cc; arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := _glow_mat(color, 1.0, 2.2)
	var mi := _mi(am, mat)
	r.add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3.ONE * 0.15
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.28)
	tw.tween_callback(mi.queue_free)

## Mastery rank-up (and branch chosen): a short gilt column, a ground ring, sparks rising, a brief glow.
static func rank_up(pos: Vector3, color: Color = Color(1.0, 0.8, 0.35)) -> void:
	var r = root()
	if r == null: return
	var node := Node3D.new()
	r.add_child(node)
	node.global_position = pos
	# column: an open cylinder whose alpha fades towards the top (vertex colour)
	var v := PackedVector3Array(); var cc := PackedColorArray(); var idx := PackedInt32Array()
	var seg := 18
	for k in seg + 1:
		var a := float(k) / seg * TAU
		for j in 2:
			v.append(Vector3(cos(a) * 0.8, j * 3.0, sin(a) * 0.8)); cc.append(Color(1, 1, 1, 0.9 - 0.9 * j))
	for k in seg:
		var q := k * 2
		idx.append_array([q, q + 2, q + 1, q + 1, q + 2, q + 3])
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_COLOR] = cc; arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := _glow_mat(color, 0.32, 1.3)
	var col := _mi(am, mat)
	node.add_child(col)
	col.scale = Vector3(0.4, 0.2, 0.4)
	var tw := col.create_tween()
	tw.set_parallel(true)
	tw.tween_property(col, "scale", Vector3(1.0, 1.0, 1.0), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(col, "scale:x", 0.25, 0.5).set_delay(0.35)
	tw.tween_property(col, "scale:z", 0.25, 0.5).set_delay(0.35)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.55).set_delay(0.3)
	# halo of motes circling up the column
	var halo := Node3D.new(); node.add_child(halo)
	var hm := _glow_mat(color, 1.0, 3.0); hm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var qm := QuadMesh.new(); qm.size = Vector2(0.09, 0.09)
	var nh: int = [3, 5, 7][_q()]
	for i in nh:
		var a := float(i) / nh * TAU
		var m := _mi(qm, hm); m.position = Vector3(cos(a) * 0.65, 0.3, sin(a) * 0.65); halo.add_child(m)
	var th := halo.create_tween(); th.set_parallel(true)
	th.tween_property(halo, "position:y", 2.6, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	th.tween_property(halo, "rotation:y", TAU * 0.8, 0.85)
	th.tween_property(halo, "scale", Vector3(0.4, 1, 0.4), 0.85)
	th.tween_property(hm, "albedo_color:a", 0.0, 0.35).set_delay(0.5)
	ring(pos, 1.7, color, 0.5)
	_sparks(pos + Vector3(0, 0.2, 0), color, [6, 12, 20][_q()], 4.5, 0.9, 0.035, Vector3(0.45, 0.1, 0.45))
	light_flash(pos + Vector3(0, 1.4, 0), color, 3.0, 6.0, 0.6)
	var end := node.create_tween()
	end.tween_interval(1.0)
	end.tween_callback(node.queue_free)

# ------------------------------------------------------------------ v0.8 Deeper Woods (woodsart)
static var _grasp_tex: Texture2D
## Radial churned-soil splat with a pale, broken rim: reads as "this ground is turned over and something is under it".
static func _grasp_disc() -> Texture2D:
	if _grasp_tex: return _grasp_tex
	var n := 96
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var nz := FastNoiseLite.new(); nz.frequency = 0.09; nz.seed = 7
	for y in n:
		for x in n:
			var dx := (x - n / 2.0) / (n / 2.0); var dy := (y - n / 2.0) / (n / 2.0)
			var r := sqrt(dx * dx + dy * dy)
			var k := nz.get_noise_2d(x, y) * 0.5 + 0.5
			var a := clampf((1.0 - smoothstep(0.82, 1.0, r + (k - 0.5) * 0.18)), 0.0, 1.0)
			var rim := clampf(1.0 - absf(r - 0.86 + (k - 0.5) * 0.08) / 0.045, 0.0, 1.0)
			var furrow := 0.5 + 0.5 * sin((dx * 0.8 + dy) * 22.0 + k * 4.0)
			var c := Color(0.13, 0.1, 0.075).lerp(Color(0.24, 0.19, 0.14), furrow * k)
			c = c.lerp(Color(0.86, 0.8, 0.68), rim * 0.85)
			img.set_pixel(x, y, Color(c, a * (0.72 + 0.28 * rim)))
	img.generate_mipmaps()
	_grasp_tex = ImageTexture.create_from_image(img)
	return _grasp_tex

## A grasp patch: churned soil with a pale marked rim and fingers stirring in it. dur <= 0: lives until the caller frees it.
static func grasp_patch(pos: Vector3, radius: float, dur: float = -1.0) -> Node3D:
	var r = root()
	if r == null: return null
	var n := Node3D.new(); n.name = "GraspPatch"
	r.add_child(n)
	n.global_position = Vector3(pos.x, 0.0, pos.z)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(2, 2)
	mi.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _grasp_disc()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.95
	mat.emission_enabled = true; mat.emission = Color(0.55, 0.46, 0.32); mat.emission_energy_multiplier = 0.25   # the rim stays readable in the dark
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	mi.position.y = 0.035
	mi.rotation.y = randf() * TAU
	mi.scale = Vector3(radius, 1, radius)
	# fingers poking up through the turf, curling and uncurling
	var cnt: int = [3, 5, 7][_q()]
	for i in cnt:
		var a: float = TAU * i / cnt + randf_range(-0.4, 0.4)
		var d := radius * randf_range(0.2, 0.75)
		var h := Props.add(n, "hand_clump" if i % 2 == 0 else "grasp_hand", Vector3(cos(a) * d, -0.25, sin(a) * d), randf() * TAU, randf_range(0.55, 0.85), false)
		if h == null: continue
		var tw := h.create_tween().set_loops()
		var up := randf_range(-0.12, 0.02)
		tw.tween_property(h, "position:y", up, randf_range(0.6, 1.1)).set_trans(Tween.TRANS_SINE)
		tw.tween_property(h, "position:y", -0.32, randf_range(0.7, 1.3)).set_trans(Tween.TRANS_SINE)
	mi.scale = Vector3(radius * 0.3, 1, radius * 0.3)
	var tw2 := mi.create_tween()
	tw2.tween_property(mi, "scale", Vector3(radius, 1, radius), 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	if dur > 0.0:
		var tw3 := n.create_tween()
		tw3.tween_interval(maxf(dur - 0.6, 0.0))
		tw3.tween_property(mat, "albedo_color:a", 0.0, 0.6)
		tw3.tween_callback(n.queue_free)
	return n

## Hands erupt from the ground: forearms shoot up, clutch, and drag back down (grasp trigger, grasper surfacing).
static func hand_burst(pos: Vector3) -> void:
	var r = root()
	if r == null: return
	var n := Node3D.new(); n.name = "HandBurst"
	r.add_child(n)
	n.global_position = Vector3(pos.x, 0.0, pos.z)
	var cnt: int = [3, 4, 6][_q()]
	for i in cnt:
		var a: float = TAU * i / cnt + randf_range(-0.3, 0.3)
		var d := randf_range(0.25, 0.9)
		var h := Props.add(n, "grasp_hand", Vector3(cos(a) * d, -1.4, sin(a) * d), a + PI * 0.5, randf_range(1.3, 1.75), false)
		if h == null: continue
		h.rotation.x = randf_range(-0.35, 0.35); h.rotation.z = randf_range(-0.35, 0.35)
		var tw := h.create_tween()
		tw.tween_interval(randf() * 0.12)
		tw.tween_property(h, "position:y", randf_range(-0.05, 0.15), 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tw.tween_interval(0.55)
		tw.tween_property(h, "position:y", -1.5, 0.45).set_ease(Tween.EASE_IN)
	dust(pos, 8, 0.9)
	burst(pos + Vector3(0, 0.2, 0), Color(0.24, 0.19, 0.13), [6, 10, 14][_q()], 3.0, 0.55, 0.09, -9.0)
	decal(pos, Color(0.16, 0.12, 0.09), 1.1)
	Sfx.play_at("grasp", pos, -2.0)
	var t := n.create_tween(); t.tween_interval(1.5); t.tween_callback(n.queue_free)

## Water thrown up where something heavy hits the flood (or the flood surges): a spray ring and droplets.
static func splash(pos: Vector3, size: float = 1.0) -> void:
	var r = root()
	if r == null: return
	burst(pos + Vector3(0, 0.05, 0), Color(0.62, 0.7, 0.68), int([5, 8, 12][_q()] * size), 2.6 * size, 0.6, 0.06 * size, -9.0)
	ring(pos, 1.2 * size, Color(0.7, 0.8, 0.78), 0.5, 0.05)

# ------------------------------------------------------------------ v0.9 Kindred (kinart): companion kits
## Every kit effect is a few draws (procedural glyph quads, ribbons, CPUParticles scaled by Props.quality) and at most
## one budgeted light. Effects that return a node free themselves after `dur` (fading out); a caller may free them
## earlier (check is_instance_valid first). kin_revive_beam and kin_downed live until the caller frees them.
## None of them play sounds: the companion code plays the ability's sfx id.
const KIN_HEAL := Color(0.75, 1.0, 0.8)
const KIN_WARM := Color(1.0, 0.74, 0.4)
const KIN_HEX := Color(0.66, 0.3, 1.0)
const KIN_CYAN := Color(0.35, 0.95, 1.0)
const KIN_GOLD := Color(1.0, 0.82, 0.35)
static var _kin_tex := {}

static func _kin_seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return p.distance_to(a + ab * t)

## Procedural white glyphs (cached): hex sigil, hunter's mark, chalk triage cross, salt ring, page.
static func _kin_glyph(kind: String) -> Texture2D:
	if _kin_tex.has(kind): return _kin_tex[kind]
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var nz := FastNoiseLite.new(); nz.frequency = 0.18; nz.seed = kind.hash() & 0xffff
	var tri: Array = []
	for k in 3:
		var a := -PI * 0.5 + k * TAU / 3.0 + PI   # point-down triangle
		tri.append(Vector2(cos(a), sin(a)) * 0.66)
	for y in n:
		for x in n:
			var p := Vector2((x + 0.5) / n * 2.0 - 1.0, (y + 0.5) / n * 2.0 - 1.0)
			var r := p.length()
			var a := 0.0
			match kind:
				"hex":
					a = maxf(a, 1.0 - absf(r - 0.84) / 0.045)
					for k in 3: a = maxf(a, 1.0 - _kin_seg(p, tri[k], tri[(k + 1) % 3]) / 0.04)
					a = maxf(a, 1.0 - absf(r - 0.18) / 0.035)
					var ang := atan2(p.y, p.x)
					if r > 0.9 and r < 0.99 and absf(sin(ang * 6.0)) < 0.12: a = 1.0
					a = maxf(a, 1.0 - absf(r - 0.7) / 0.014) * (1.0 if r < 0.95 else 0.0) if a < 0.3 else a
				"mark":
					a = maxf(a, 1.0 - absf(r - 0.56) / 0.05)
					if r > 0.28 and r < 0.98 and (absf(p.x) < 0.045 or absf(p.y) < 0.045): a = 1.0
					a = maxf(a, 1.0 - r / 0.09)
					a = maxf(a, (1.0 - absf(r - 0.86) / 0.025) * (1.0 if absf(absf(p.x) - absf(p.y)) < 0.35 else 0.0))
				"triage":
					var k := nz.get_noise_2d(x * 2.0, y * 2.0) * 0.5 + 0.5
					var c := 1.0 - absf(r - 0.9) / 0.04
					if (absf(p.x) < 0.13 and absf(p.y) < 0.5) or (absf(p.y) < 0.13 and absf(p.x) < 0.5):
						var edge := minf(0.5 - maxf(absf(p.x), absf(p.y)), 0.13 - minf(absf(p.x), absf(p.y)))
						c = maxf(c, 1.0 if edge < 0.035 else 0.35)
					a = clampf(c, 0, 1) * (0.45 + 0.55 * k) * (1.0 if k > 0.22 else 0.3)
				"salt":
					var k := nz.get_noise_2d(x * 5.0, y * 5.0) * 0.5 + 0.5
					var band := clampf(1.0 - absf(r - 0.91) / 0.07, 0, 1)
					a = band * (1.0 if k > 0.38 else 0.25)
					if r < 0.84 and k > 0.83: a = maxf(a, 0.35)
				"page":
					if absf(p.x) < 0.7 and absf(p.y) < 0.9:
						a = 1.0
						if absf(p.x) < 0.55 and absf(p.y) < 0.75 and fmod(p.y + 1.0, 0.16) < 0.04: a = 0.55
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_kin_tex[kind] = t
	return t

static func _kin_glyph_mat(kind: String, color: Color, add := true, energy := 2.2) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if add: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = _kin_glyph(kind)
	m.albedo_color = Color(color.r * energy, color.g * energy, color.b * energy, 1.0) if add else color
	m.disable_receive_shadows = true
	return m

## A flat glyph on the ground (radius r) under `parent` at local `pos`.
static func _kin_ground(parent: Node, kind: String, pos: Vector3, r: float, color: Color, add := true) -> MeshInstance3D:
	var pm := PlaneMesh.new(); pm.size = Vector2(2, 2)
	var mi := _mi(pm, _kin_glyph_mat(kind, color, add, 1.6))
	parent.add_child(mi)
	mi.position = pos + Vector3(0, 0.04, 0)
	mi.scale = Vector3(r, 1, r)
	return mi

## Head height of an actor/rig (rig scale aware).
static func _kin_head(t: Node3D) -> float:
	var s := 1.0
	var rg = t.get("rig") if t else null
	if rg is Node3D: s = (rg as Node3D).scale.y
	elif t: s = t.scale.y
	return 2.35 * maxf(s, 0.5)

## Fade a material's alpha to 0 and free `node` after `dur` (the last `fade` seconds fade).
static func _kin_expire(node: Node, mats: Array, dur: float, fade := 0.5) -> void:
	if dur <= 0.0: return
	var tw := node.create_tween()
	tw.tween_interval(maxf(dur - fade, 0.0))
	var first := true
	for m in mats:
		if not (m is StandardMaterial3D): continue
		if first: tw.tween_property(m, "albedo_color:a", 0.0, fade)
		else: tw.parallel().tween_property(m, "albedo_color:a", 0.0, fade)
		first = false
	tw.tween_callback(node.queue_free)

## Point along a thrown arc (height h at the middle).
static func _kin_arc(a: Vector3, b: Vector3, t: float, h: float) -> Vector3:
	return a.lerp(b, t) + Vector3(0, 4.0 * h * t * (1.0 - t), 0)

## Throw a mesh along an arc over `dur`, spinning; calls `done` on landing.
static func _kin_throw(mesh_node: Node3D, a: Vector3, b: Vector3, h: float, dur: float, spin: Vector3, done: Callable) -> void:
	var r = root()
	r.add_child(mesh_node)
	mesh_node.global_position = a
	var tw := mesh_node.create_tween()
	tw.tween_method(func(t: float):
		if is_instance_valid(mesh_node):
			mesh_node.global_position = _kin_arc(a, b, t, h)
			mesh_node.rotation = spin * t, 0.0, 1.0, dur)
	tw.tween_callback(func():
		if done.is_valid(): done.call()
		mesh_node.queue_free())

## Healer: a bandage roll arcs to the target, trailing linen, and wraps it in a soft white glow.
static func kin_bandage(from: Vector3, to: Vector3) -> void:
	var r = root()
	if r == null: return
	var roll := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.07; cm.bottom_radius = 0.07; cm.height = 0.12; cm.radial_segments = 10; cm.rings = 1
	cm.material = Models.mat(Color(0.92, 0.9, 0.82), 0.8, 0.6)
	roll.mesh = cm; roll.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var holder := Node3D.new(); holder.add_child(roll)
	# the linen streamer: a ribbon along the flight path that fades as the roll passes
	var pts := PackedVector3Array(); var ws := PackedFloat32Array(); var cs := PackedColorArray()
	var h := clampf(from.distance_to(to) * 0.22, 0.5, 2.0)
	for i in 13:
		var t := float(i) / 12.0
		pts.append(_kin_arc(from, to, t, h)); ws.append(0.07); cs.append(Color(1, 1, 1, 0.2 + 0.6 * t))
	var smat := _glow_mat(Color(0.95, 0.95, 0.88), 0.0, 1.0)
	var streak := _mi(_ribbon(pts, ws, cs), smat)
	r.add_child(streak)
	var tw := streak.create_tween()
	tw.tween_property(smat, "albedo_color:a", 0.75, 0.15)
	tw.tween_property(smat, "albedo_color:a", 0.0, 0.6)
	tw.tween_callback(streak.queue_free)
	_kin_throw(holder, from, to, h, 0.5, Vector3(TAU * 3.0, TAU * 0.5, 0), func(): _kin_wrap(to, Color(0.95, 0.95, 0.88)))

## A loose helix of light winding up the target (bandage wrap / healing).
static func _kin_wrap(pos: Vector3, color: Color) -> void:
	var r = root()
	if r == null: return
	var pts := PackedVector3Array(); var ws := PackedFloat32Array(); var cs := PackedColorArray()
	var g := pos - Vector3(0, maxf(pos.y - 0.0, 0.0) * 0.0, 0)
	for i in 41:
		var t := float(i) / 40.0
		var a := t * TAU * 2.6
		pts.append(Vector3(cos(a) * 0.48, 0.15 + t * 1.7, sin(a) * 0.48)); ws.append(0.13 * sin(PI * t) + 0.02); cs.append(Color(1, 1, 1, sin(PI * t)))
	var mat := _glow_mat(color, 0.9, 1.6)
	var mi := _mi(_ribbon(pts, ws, cs, false), mat)
	r.add_child(mi)
	mi.global_position = Vector3(g.x, pos.y - 1.0 if pos.y > 0.8 else pos.y, g.z)
	mi.scale = Vector3(1.4, 0.3, 1.4)
	var tw := mi.create_tween(); tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(0.75, 1.0, 0.75), 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mi, "rotation:y", TAU * 0.6, 0.9)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.5).set_delay(0.4)
	tw.chain().tween_callback(mi.queue_free)
	_sparks(mi.global_position + Vector3(0, 0.6, 0), KIN_HEAL, [4, 7, 12][_q()], 2.2, 0.9, 0.035, Vector3(0.4, 0.4, 0.4))
	light_flash(mi.global_position + Vector3(0, 1.0, 0), Color(0.9, 1.0, 0.9), 1.6, 4.0, 0.4)

## Healer: smelling salts: a sharp white-green puff at the head and a quick speed shimmer.
static func kin_salts(target: Node3D) -> void:
	if target == null or not is_instance_valid(target): return
	var hp := target.global_position + Vector3(0, _kin_head(target) - 0.6, 0)
	burst(hp, Color(0.85, 1.0, 0.85), [6, 10, 14][_q()], 2.4, 0.4, 0.05, 1.5)
	_sparks(hp, Color(0.7, 1.0, 0.75), [4, 6, 10][_q()], 3.0, 0.5, 0.03, Vector3(0.15, 0.1, 0.15))
	ring(target.global_position, 1.1, Color(0.7, 1.0, 0.75), 0.35, 0.08)
	var rg = target.get("rig")
	afterimage(rg if rg is Node3D else target, Color(0.6, 1.0, 0.7))
	# three speed streaks swept back from the shoulders
	var r = root()
	if r == null: return
	for k in 3:
		var y := 0.6 + k * 0.45
		var o := target.global_position + Vector3(0, y, 0)
		var back := -target.global_transform.basis.z * -1.0
		beam(o + back * 0.2 + Vector3((k - 1) * 0.25, 0, 0), o + back * 1.3 + Vector3((k - 1) * 0.3, 0, 0), Color(0.7, 1.0, 0.8), 0.25, 0.035)

## Healer: a chalked cross and ring on the ground with warm motes rising for dur seconds.
static func kin_triage(pos: Vector3, radius: float, dur: float) -> Node3D:
	var r = root()
	if r == null: return null
	var n := Node3D.new(); n.name = "KinTriage"
	r.add_child(n); n.global_position = pos
	var g := _kin_ground(n, "triage", Vector3.ZERO, radius, Color(0.75, 0.68, 0.55), true)
	var gm: StandardMaterial3D = g.material_override
	g.scale = Vector3(radius * 0.2, 1, radius * 0.2)
	var tw := g.create_tween()
	tw.tween_property(g, "scale", Vector3(radius, 1, radius), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var p := CPUParticles3D.new(); p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount = [6, 12, 20][_q()]; p.lifetime = 1.8
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE; p.emission_sphere_radius = radius * 0.8
	p.direction = Vector3.UP; p.spread = 10.0; p.gravity = Vector3(0, 0.6, 0)
	p.initial_velocity_min = 0.2; p.initial_velocity_max = 0.6
	var sc := Curve.new(); sc.add_point(Vector2(0, 0)); sc.add_point(Vector2(0.3, 1)); sc.add_point(Vector2(1, 0))
	p.scale_amount_curve = sc
	var qm := QuadMesh.new(); qm.size = Vector2(0.07, 0.07)
	var pm := _glow_mat(KIN_WARM, 1.0, 2.0); pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.material = pm; p.mesh = qm
	n.add_child(p); p.position = Vector3(0, 0.1, 0); p.scale = Vector3(1, 0.05, 1)
	p.emitting = true
	var l := fx_light(n, KIN_WARM, 1.2, radius * 1.8)
	if l: l.position = Vector3(0, 1.0, 0)
	ring(pos, radius, KIN_WARM, 0.45, 0.08)
	_kin_expire(n, [gm, pm], dur, 0.6)
	if l and dur > 0.0:
		var lt := l.create_tween(); lt.tween_interval(maxf(dur - 0.6, 0.0)); lt.tween_property(l, "light_energy", 0.0, 0.5)
	return n

## Cook: a pie arcs from `from` to `to` and bursts into a warm splash of `radius`.
static func kin_pie(from: Vector3, to: Vector3, radius: float) -> void:
	var r = root()
	if r == null: return
	var holder := Node3D.new()
	var pie := Props.add(holder, "kin_pie", Vector3.ZERO, 0.0, 1.3, false)
	var h := clampf(from.distance_to(to) * 0.3, 0.8, 2.6)
	_kin_throw(holder, from, to, h, 0.45, Vector3(0.6, TAU * 1.5, 0.3), func(): _kin_splash(to, radius))

static func _kin_splash(pos: Vector3, radius: float) -> void:
	var g := Vector3(pos.x, pos.y - 0.0, pos.z)
	burst(g + Vector3(0, 0.15, 0), Color(0.55, 0.12, 0.16), [6, 10, 16][_q()], 4.0, 0.6, 0.07, -9.0)   # berry
	burst(g + Vector3(0, 0.15, 0), Color(0.86, 0.6, 0.3), [5, 8, 12][_q()], 3.4, 0.65, 0.08, -9.0)    # crust
	ring(g, radius, KIN_WARM, 0.45, 0.1)
	ring(g, radius * 0.6, Color(1.0, 0.9, 0.6), 0.35, 0.06)
	decal(g, Color(0.4, 0.1, 0.12), radius * 0.45)
	_sparks(g + Vector3(0, 0.2, 0), Color(1.0, 0.86, 0.5), [6, 10, 16][_q()], 2.6, 1.0, 0.04, Vector3(radius * 0.6, 0.1, radius * 0.6))
	light_flash(g + Vector3(0, 1.0, 0), KIN_WARM, 2.0, radius * 2.4, 0.45)

## Cook: a small steaming pot with blue-white steam for dur seconds; a faint ring marks the zone.
static func kin_broth(pos: Vector3, radius: float, dur: float) -> Node3D:
	var r = root()
	if r == null: return null
	var n := Node3D.new(); n.name = "KinBroth"
	r.add_child(n); n.global_position = pos
	var pot := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.26; cm.bottom_radius = 0.2; cm.height = 0.3; cm.radial_segments = 12; cm.rings = 1
	cm.material = Models.mat(Color(0.12, 0.12, 0.13), 0.5, 0.0, 1.0, 0.6)
	pot.mesh = cm; n.add_child(pot); pot.position = Vector3(0, 0.15, 0)
	var top := MeshInstance3D.new()
	var tm := CylinderMesh.new(); tm.top_radius = 0.23; tm.bottom_radius = 0.23; tm.height = 0.01; tm.radial_segments = 12
	tm.material = Models.mat(Color(0.72, 0.85, 0.9), 0.3, 1.2)
	top.mesh = tm; n.add_child(top); top.position = Vector3(0, 0.29, 0)
	var g := _kin_ground(n, "salt", Vector3.ZERO, radius, Color(0.7, 0.85, 1.0), true)
	var gm: StandardMaterial3D = g.material_override
	gm.albedo_color = Color(0.5, 0.65, 0.8, 0.55)
	var p := CPUParticles3D.new(); p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount = [5, 9, 14][_q()]; p.lifetime = 2.2
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = 0.15
	p.direction = Vector3.UP; p.spread = 14.0; p.gravity = Vector3(0, 0.35, 0)
	p.initial_velocity_min = 0.35; p.initial_velocity_max = 0.8
	p.damping_min = 0.2; p.damping_max = 0.4
	var sc := Curve.new(); sc.add_point(Vector2(0, 0.3)); sc.add_point(Vector2(0.4, 1.0)); sc.add_point(Vector2(1, 1.6))
	p.scale_amount_curve = sc
	var gr := Gradient.new(); gr.set_color(0, Color(1, 1, 1, 0.0)); gr.add_point(0.2, Color(1, 1, 1, 0.5)); gr.set_color(gr.get_point_count() - 1, Color(1, 1, 1, 0.0))
	p.color_ramp = gr
	var qm := QuadMesh.new(); qm.size = Vector2(0.45, 0.45)
	var pm := StandardMaterial3D.new(); pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; pm.vertex_color_use_as_albedo = true
	pm.albedo_texture = _splat(); pm.albedo_color = Color(0.85, 0.92, 1.0, 0.6)
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.material = pm; p.mesh = qm
	n.add_child(p); p.position = Vector3(0, 0.32, 0); p.emitting = true
	n.scale = Vector3(0.2, 0.2, 0.2)
	var tw := n.create_tween(); tw.tween_property(n, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	dust(pos, 4, 0.5)
	_kin_expire(n, [gm, pm], dur, 0.6)
	return n

## Builder: dust and wood chips along the wall line as it drops (the wall itself is prop "kin_barricade").
static func kin_barricade(pos: Vector3, yaw: float, width: float) -> void:
	var side := Vector3(cos(yaw), 0, -sin(yaw))
	var cnt: int = [3, 4, 6][_q()]
	for k in cnt:
		var t := (float(k) / maxf(cnt - 1, 1) - 0.5) * width
		dust(pos + side * t, 5, 0.8)
	burst(pos + Vector3(0, 0.5, 0), Color(0.55, 0.42, 0.26), [6, 10, 16][_q()], 4.0, 0.6, 0.05, -10.0)
	_sparks(pos + Vector3(0, 0.2, 0), Color(0.75, 0.6, 0.4), [4, 6, 10][_q()], 3.0, 0.6, 0.035, Vector3(width * 0.45, 0.1, 0.15))
	shake(0.18)

## Builder: nails snapping up and splinters.
static func kin_spike_trap(pos: Vector3) -> void:
	_sparks(pos + Vector3(0, 0.1, 0), Color(0.9, 0.9, 1.0), [5, 8, 12][_q()], 5.0, 0.35, 0.025, Vector3(0.5, 0.02, 0.5))
	burst(pos + Vector3(0, 0.2, 0), Color(0.5, 0.38, 0.24), [5, 8, 12][_q()], 3.0, 0.5, 0.04, -12.0)
	ring(pos, 0.9, Color(0.85, 0.8, 0.7), 0.25, 0.05)
	dust(pos, 4, 0.5)

## Builder: the lookout's lamps flare as the post goes up; a wide warm ring shows the light reaching out.
static func kin_lookout(pos: Vector3) -> void:
	var lamp := pos + Vector3(0, 2.3, 0)
	light_flash(lamp, KIN_WARM, 4.0, 12.0, 0.8)
	_sparks(lamp, KIN_WARM, [5, 9, 14][_q()], 2.0, 0.9, 0.04, Vector3(0.5, 0.1, 0.1))
	burst(lamp, Color(1.0, 0.85, 0.5), [4, 6, 10][_q()], 1.6, 0.5, 0.05, 1.0)
	ring(pos, 6.0, KIN_WARM, 0.9, 0.05)
	dust(pos, 5, 0.6)

## Scout: the snare's noose snapping shut, a glint, a puff of leaves.
static func kin_snare(pos: Vector3) -> void:
	var r = root()
	if r == null: return
	var m := MeshInstance3D.new()
	var c := TorusMesh.new(); c.inner_radius = 0.92; c.outer_radius = 1.0; c.rings = 24; c.ring_segments = 4
	m.mesh = c
	var mat := _glow_mat(Color(0.95, 0.85, 0.6), 1.0, 1.4)
	m.material_override = mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.add_child(m)
	m.global_position = pos + Vector3(0, 0.08, 0)
	m.scale = Vector3(0.75, 0.6, 0.75)
	var tw := m.create_tween()
	tw.tween_property(m, "scale", Vector3(0.12, 1.4, 0.12), 0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.25)
	tw.tween_callback(m.queue_free)
	_sparks(pos + Vector3(0, 0.3, 0), Color(1, 1, 0.9), [2, 3, 5][_q()], 1.5, 0.3, 0.06)
	burst(pos + Vector3(0, 0.15, 0), Color(0.32, 0.3, 0.16), [4, 6, 10][_q()], 2.4, 0.5, 0.045, -8.0)
	dust(pos, 3, 0.4)

## A billboard glyph floating over a target's head (parented), rotating slowly; frees itself after dur.
static func _kin_over_head(target: Node3D, kind: String, color: Color, size: float, dur: float) -> Node3D:
	if target == null or not is_instance_valid(target): return null
	var n := Node3D.new(); n.name = "KinGlyph"
	target.add_child(n)
	n.position = Vector3(0, _kin_head(target) / maxf(target.scale.y, 0.01), 0)
	var qm := QuadMesh.new(); qm.size = Vector2(size, size)
	var mat := _kin_glyph_mat(kind, color, true, 2.4)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.no_depth_test = true; mat.render_priority = 2
	var q := _mi(qm, mat); n.add_child(q)
	q.scale = Vector3(2.2, 2.2, 2.2)
	var tw := q.create_tween()
	tw.tween_property(q, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var bob := n.create_tween().set_loops()
	bob.tween_property(n, "position:y", n.position.y + 0.12, 0.7).set_trans(Tween.TRANS_SINE)
	bob.tween_property(n, "position:y", n.position.y, 0.7).set_trans(Tween.TRANS_SINE)
	_kin_expire(n, [mat], dur, 0.4)
	return n

## Curser: a violet brand sigil over the target's head for dur seconds; a hex mark burns at its feet on cast.
static func kin_hex(target: Node3D, dur: float) -> Node3D:
	if target == null or not is_instance_valid(target): return null
	var n := _kin_over_head(target, "hex", KIN_HEX, 0.75, dur)
	var r = root()
	if r:
		var g := _kin_ground(r, "hex", target.global_position, 1.1, KIN_HEX, true)
		var gm: StandardMaterial3D = g.material_override
		var tw := g.create_tween(); tw.set_parallel(true)
		tw.tween_property(g, "rotation:y", 1.2, 0.8)
		tw.tween_property(gm, "albedo_color:a", 0.0, 0.8).set_delay(0.2)
		tw.chain().tween_callback(g.queue_free)
	_sparks(target.global_position + Vector3(0, 1.0, 0), KIN_HEX, [4, 7, 12][_q()], 2.0, 0.7, 0.04, Vector3(0.35, 0.6, 0.35))
	return n

## Curser: a white salt ring on the ground with faint glitter for dur seconds.
static func kin_salt_circle(pos: Vector3, radius: float, dur: float) -> Node3D:
	var r = root()
	if r == null: return null
	var n := Node3D.new(); n.name = "KinSalt"
	r.add_child(n); n.global_position = pos
	var g := _kin_ground(n, "salt", Vector3.ZERO, radius, Color(0.92, 0.92, 0.88, 0.95), false)
	var gm: StandardMaterial3D = g.material_override
	gm.emission_enabled = true; gm.emission = Color(0.55, 0.55, 0.6); gm.emission_energy_multiplier = 0.6
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	g.rotation.y = randf() * TAU
	# poured: the ring sweeps round from nothing
	g.scale = Vector3(radius * 0.92, 1, radius * 0.92)
	var p := CPUParticles3D.new(); p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount = [6, 12, 20][_q()]; p.lifetime = 1.2
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING; p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = radius * 0.91; p.emission_ring_inner_radius = radius * 0.86; p.emission_ring_height = 0.02
	p.direction = Vector3.UP; p.spread = 20.0; p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.05; p.initial_velocity_max = 0.25
	var sc := Curve.new(); sc.add_point(Vector2(0, 0)); sc.add_point(Vector2(0.5, 1)); sc.add_point(Vector2(1, 0))
	p.scale_amount_curve = sc
	var qm := QuadMesh.new(); qm.size = Vector2(0.06, 0.06)
	var pm := _glow_mat(Color(0.9, 0.95, 1.0), 1.0, 2.6); pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.material = pm; p.mesh = qm
	n.add_child(p); p.position = Vector3(0, 0.08, 0); p.emitting = true
	ring(pos, radius, Color(0.9, 0.92, 1.0), 0.4, 0.06)
	_kin_expire(n, [gm, pm], dur, 0.8)
	return n

## Curser: a dark ribbon of whispered letters drifting from `from` to the target, then a shudder of shadow on it.
static func kin_whisper(from: Vector3, target: Node3D) -> void:
	var r = root()
	if r == null or target == null or not is_instance_valid(target): return
	var to := target.global_position + Vector3(0, _kin_head(target) - 0.7, 0)
	var letters := "aeiounsrhtlmwvyqx"
	var cnt: int = [5, 8, 12][_q()]
	var side := (to - from).cross(Vector3.UP).normalized()
	for i in cnt:
		var l := Label3D.new()
		l.text = letters[randi() % letters.length()]
		l.font_size = 72; l.pixel_size = 0.0045; l.outline_size = 18
		l.modulate = Color(0.1, 0.02, 0.14, 0.0); l.outline_modulate = Color(0.55, 0.25, 0.85, 0.0)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true
		l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.add_child(l)
		var wob := randf_range(-0.6, 0.6); var lift := randf_range(0.2, 0.7); var ph := randf() * TAU
		var tw := l.create_tween()
		tw.tween_interval(i * 0.06)
		tw.tween_method(func(t: float):
			if not is_instance_valid(l): return
			var tt := t
			var dst := to
			if is_instance_valid(target): dst = target.global_position + Vector3(0, _kin_head(target) - 0.7, 0)
			l.global_position = from.lerp(dst, tt) + side * sin(tt * PI * 2.0 + ph) * wob * (1.0 - tt) + Vector3(0, sin(tt * PI) * lift, 0)
			var a := clampf(minf(tt * 5.0, (1.0 - tt) * 4.0), 0.0, 1.0)
			l.modulate.a = a; l.outline_modulate.a = a * 0.9, 0.0, 1.0, 0.8)
		tw.tween_callback(l.queue_free)
	var t2 := r.create_tween()
	t2.tween_interval(0.8 + cnt * 0.06)
	t2.tween_callback(func():
		if is_instance_valid(target):
			burst(target.global_position + Vector3(0, 1.3, 0), Color(0.12, 0.04, 0.18), [5, 8, 12][_q()], 2.5, 0.6, 0.09, 1.0)
			ring(target.global_position, 1.4, KIN_HEX, 0.4, 0.08))

## Anomaly specialist: an expanding cyan stun ring with a ripple.
static func kin_tuning_ring(pos: Vector3, radius: float) -> void:
	var r = root()
	if r == null: return
	for k in 3:
		var t := r.create_tween()
		t.tween_interval(k * 0.11)
		t.tween_callback(func(): ring(pos, radius * (1.0 - k * 0.18), KIN_CYAN, 0.5 + k * 0.08, 0.35 - k * 0.1))
	# a short shimmer column at the fork
	var cm := CylinderMesh.new(); cm.top_radius = 0.4; cm.bottom_radius = 0.6; cm.height = 2.0; cm.radial_segments = 14; cm.rings = 1; cm.cap_top = false; cm.cap_bottom = false
	var mat := _glow_mat(KIN_CYAN, 0.16, 1.0)
	var col := _mi(cm, mat); r.add_child(col); col.global_position = pos + Vector3(0, 1.0, 0)
	var tw := col.create_tween(); tw.set_parallel(true)
	tw.tween_property(col, "scale", Vector3(2.2, 0.4, 2.2), 0.35)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.35)
	tw.chain().tween_callback(col.queue_free)
	_sparks(pos + Vector3(0, 0.3, 0), KIN_CYAN, [4, 8, 12][_q()], 3.0, 0.5, 0.03, Vector3(radius * 0.4, 0.1, radius * 0.4))
	light_flash(pos + Vector3(0, 1.0, 0), KIN_CYAN, 2.5, radius * 2.0, 0.4)

## Anomaly specialist: a flutter of pages and a soft blue glow; a wide pulse marks the map being read.
static func kin_field_notes(pos: Vector3) -> void:
	var r = root()
	if r == null: return
	var qm := QuadMesh.new(); qm.size = Vector2(0.16, 0.2)
	var cnt: int = [4, 7, 10][_q()]
	for i in cnt:
		var mat := _kin_glyph_mat("page", Color(0.95, 0.93, 0.85), false)
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var pg := _mi(qm, mat); r.add_child(pg)
		var o := pos + Vector3(0, 1.3, 0)
		pg.global_position = o
		var a := randf() * TAU; var d := randf_range(0.5, 1.4)
		var dst := o + Vector3(cos(a) * d, randf_range(0.4, 1.3), sin(a) * d)
		var tw := pg.create_tween(); tw.set_parallel(true)
		tw.tween_property(pg, "global_position", dst, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(pg, "rotation", Vector3(randf_range(-3, 3), randf_range(-6, 6), randf_range(-3, 3)), 1.2)
		tw.tween_property(pg, "global_position:y", dst.y - 1.0, 0.7).set_delay(0.5).set_trans(Tween.TRANS_SINE)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.4).set_delay(0.8)
		tw.chain().tween_callback(pg.queue_free)
	ring(pos, 14.0, Color(0.5, 0.7, 1.0), 1.1, 0.06)
	ring(pos, 2.0, Color(0.6, 0.8, 1.0), 0.5, 0.1)
	light_flash(pos + Vector3(0, 1.4, 0), Color(0.55, 0.7, 1.0), 2.0, 7.0, 0.7)

## Anomaly specialist: the creature at target_pos is drawn in a stream of light into a glass jar at `from`.
static func kin_jar(from: Vector3, target_pos: Vector3) -> void:
	var r = root()
	if r == null: return
	var n := Node3D.new(); n.name = "KinJar"
	r.add_child(n); n.global_position = from
	var jar := Props.add(n, "kin_jar", Vector3.ZERO, randf() * TAU, 1.6, false)
	n.scale = Vector3(0.05, 0.05, 0.05)
	var tw := n.create_tween()
	tw.tween_property(n, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.95)
	tw.tween_property(n, "scale", Vector3(0.05, 0.05, 0.05), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(n.queue_free)
	# a stream of motes spiralling from the creature into the jar mouth
	var mouth := from + Vector3(0, 0.55, 0)
	var src := target_pos + Vector3(0, 0.9, 0)
	var qm := QuadMesh.new(); qm.size = Vector2(0.12, 0.12)
	var mm := _glow_mat(Color(0.6, 1.0, 0.75), 1.0, 2.6); mm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var cnt: int = [6, 10, 16][_q()]
	for i in cnt:
		var q := _mi(qm, mm); r.add_child(q); q.global_position = src
		var ph := randf() * TAU; var rr := randf_range(0.2, 0.55)
		var t := q.create_tween()
		t.tween_interval(0.12 + i * 0.035)
		t.tween_method(func(k: float):
			if not is_instance_valid(q): return
			var e := k * k
			q.global_position = src.lerp(mouth, e) + Vector3(cos(ph + k * 9.0), 0.0, sin(ph + k * 9.0)) * rr * (1.0 - e)
			q.scale = Vector3.ONE * (1.0 - 0.7 * e), 0.0, 1.0, 0.45)
		t.tween_callback(q.queue_free)
	burst(src, Color(0.6, 1.0, 0.75), [4, 6, 10][_q()], 2.0, 0.35, 0.06, 0.0)
	var t2 := n.create_tween()
	t2.tween_interval(0.12 + cnt * 0.035 + 0.45)
	t2.tween_callback(func():
		light_flash(mouth, Color(0.75, 1.0, 0.85), 3.0, 5.0, 0.35)
		burst(mouth, Color(0.85, 1.0, 0.9), [5, 8, 12][_q()], 2.4, 0.3, 0.05, 0.0)
		ring(from, 0.9, Color(0.7, 1.0, 0.8), 0.3, 0.1))

## Scout: arrows arc up from `from` and rain onto a circle of `radius` around `to`.
static func kin_volley(from: Vector3, to: Vector3, radius: float, count: int) -> void:
	var r = root()
	if r == null: return
	count = clampi(count, 1, [5, 8, 12][_q()])
	var shaft := BoxMesh.new(); shaft.size = Vector3(0.025, 0.025, 0.75)
	shaft.material = Models.mat(Color(0.5, 0.36, 0.2), 0.8)
	var fl := BoxMesh.new(); fl.size = Vector3(0.09, 0.005, 0.14)
	fl.material = Models.mat(Color(0.9, 0.88, 0.82), 0.9, 0.3)
	var trail_mat := _glow_mat(Color(0.95, 0.9, 0.75), 0.5, 1.2)
	for i in count:
		var a := randf() * TAU; var d := sqrt(randf()) * radius
		var dst := to + Vector3(cos(a) * d, 0, sin(a) * d)
		var ar := Node3D.new(); r.add_child(ar)
		var s := MeshInstance3D.new(); s.mesh = shaft; ar.add_child(s); s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var f := MeshInstance3D.new(); f.mesh = fl; ar.add_child(f); f.position = Vector3(0, 0, 0.32)
		var f2 := MeshInstance3D.new(); f2.mesh = fl; ar.add_child(f2); f2.position = Vector3(0, 0, 0.32); f2.rotation.z = PI * 0.5
		var gl := _mi(BoxMesh.new(), trail_mat); (gl.mesh as BoxMesh).size = Vector3(0.03, 0.03, 1.4); ar.add_child(gl); gl.position = Vector3(0, 0, 0.9)
		var st := from + Vector3(randf_range(-0.2, 0.2), 1.4, randf_range(-0.2, 0.2))
		var h := 3.2 + randf() * 1.2
		ar.global_position = st; ar.visible = false
		var dur := 0.7 + randf() * 0.15
		var tw := ar.create_tween()
		tw.tween_interval(i * 0.06)
		tw.tween_callback(func(): ar.visible = true)
		tw.tween_method(func(t: float):
			if not is_instance_valid(ar): return
			var p := _kin_arc(st, dst, t, h)
			var p2 := _kin_arc(st, dst, minf(t + 0.02, 1.0), h)
			ar.global_position = p
			if p2.distance_to(p) > 0.001: ar.look_at(p2 + (p2 - p) * 0.0, Vector3.UP if absf((p2 - p).normalized().y) < 0.98 else Vector3.RIGHT)
			ar.rotate_object_local(Vector3.UP, PI), 0.0, 1.0, dur)
		tw.tween_callback(func():
			gl.queue_free()
			dust(dst, 2, 0.35))
		tw.tween_interval(0.7)
		tw.tween_property(ar, "scale", Vector3(0.01, 0.01, 0.01), 0.15)
		tw.tween_callback(ar.queue_free)
	var t2 := r.create_tween(); t2.tween_interval(0.75); t2.tween_callback(func(): ring(to, radius, Color(0.95, 0.9, 0.75), 0.35, 0.05))

## Scout: a gold hunter's mark over the target for dur seconds.
static func kin_mark(target: Node3D, dur: float) -> Node3D:
	if target == null or not is_instance_valid(target): return null
	var n := _kin_over_head(target, "mark", KIN_GOLD, 0.8, dur)
	if n:
		var spin := n.get_child(0).create_tween().set_loops()
		spin.tween_property(n.get_child(0), "rotation:z", TAU, 4.0).from(0.0)
	ring(target.global_position, 1.3, KIN_GOLD, 0.4, 0.08)
	return n

## Bruiser: a translucent bronze shield arc in front of the bruiser for dur seconds (parented, follows him).
static func kin_shield_wall(node: Node3D, dur: float) -> Node3D:
	if node == null or not is_instance_valid(node): return null
	var n := Node3D.new(); n.name = "KinShieldWall"
	node.add_child(n)
	var col := Color(1.0, 0.68, 0.3)
	var v := PackedVector3Array(); var cc := PackedColorArray(); var idx := PackedInt32Array()
	var seg := 16; var rows := 5; var R := 1.25; var H := 2.1; var arc := deg_to_rad(150.0)
	for j in rows + 1:
		for k in seg + 1:
			var a := -arc * 0.5 + arc * float(k) / seg
			var y := H * float(j) / rows
			var bulge := 1.0 + 0.08 * sin(PI * float(j) / rows)
			v.append(Vector3(sin(a) * R * bulge, y, -cos(a) * R * bulge))
			var edge := 1.0 - absf(float(k) / seg - 0.5) * 2.0
			var band := 0.55 if (j % 2 == 0) else 0.3
			var rib := 0.6 if (k % 4 == 0) else 0.0
			cc.append(Color(1, 1, 1, (0.15 + band * 0.6 + rib) * clampf(edge * 3.0, 0, 1) * (1.0 - float(j) / rows) ** 1.3))
	for j in rows:
		for k in seg:
			var q := j * (seg + 1) + k
			idx.append_array([q, q + 1, q + seg + 1, q + 1, q + seg + 2, q + seg + 1])
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_COLOR] = cc; arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := _glow_mat(col, 0.45, 1.5)
	var mi := _mi(am, mat); n.add_child(mi)
	var g := _kin_ground(n, "salt", Vector3.ZERO, 1.3, col, true)
	var gm: StandardMaterial3D = g.material_override
	n.scale = Vector3(0.3, 0.05, 0.3)
	var tw := n.create_tween()
	tw.tween_property(n, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var pulse := mi.create_tween().set_loops()
	pulse.tween_property(mat, "albedo_color:a", 0.3, 0.5).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(mat, "albedo_color:a", 0.5, 0.5).set_trans(Tween.TRANS_SINE)
	ring(node.global_position, 2.6, col, 0.4, 0.15)
	dust(node.global_position, 6, 0.9)
	if dur > 0.0:
		var e := n.create_tween()
		e.tween_interval(maxf(dur - 0.4, 0.0))
		e.tween_callback(pulse.kill)
		e.tween_property(mat, "albedo_color:a", 0.0, 0.4)
		e.parallel().tween_property(gm, "albedo_color:a", 0.0, 0.4)
		e.tween_callback(n.queue_free)
	return n

## Bruiser: sparks fly off the player's weapon with an orange flash (Temper).
static func kin_temper(target: Node3D) -> void:
	if target == null or not is_instance_valid(target): return
	var fwd := -target.global_transform.basis.z
	var p := target.global_position + Vector3(0, 1.15, 0) + fwd * 0.35 + target.global_transform.basis.x * 0.3
	var r = root()
	if r == null: return
	var qm := QuadMesh.new(); qm.size = Vector2(0.9, 0.9)
	var mat := _kin_glyph_mat("mark", Color(1.0, 0.6, 0.25), true, 3.0)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var star := _mi(qm, mat); r.add_child(star); star.global_position = p
	star.scale = Vector3(0.3, 0.3, 0.3)
	var tw := star.create_tween(); tw.set_parallel(true)
	tw.tween_property(star, "scale", Vector3(1.3, 1.3, 1.3), 0.25).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(star, "rotation:z", 0.8, 0.3)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.3).set_delay(0.08)
	tw.chain().tween_callback(star.queue_free)
	_sparks(p, Color(1.0, 0.6, 0.2), [8, 14, 22][_q()], 4.5, 0.6, 0.03, Vector3(0.1, 0.1, 0.1))
	burst(p, Color(1.0, 0.7, 0.3), [4, 6, 10][_q()], 3.5, 0.3, 0.035, -8.0)
	light_flash(p, Color(1.0, 0.6, 0.25), 3.5, 5.0, 0.3)

## Bruiser: the ground cracks in a fan in front of him and dust is thrown up.
static func kin_hammer_crack(pos: Vector3, dir: Vector3, radius: float) -> void:
	dir.y = 0
	if dir.length() < 0.01: dir = Vector3.FORWARD
	dir = dir.normalized()
	var col := Color(0.55, 0.3, 0.14)
	var n: int = [2, 3, 4][_q()]
	for k in n:
		var a := deg_to_rad(-40.0 + 80.0 * float(k) / maxf(n - 1, 1)) + randf_range(-0.1, 0.1)
		var d := dir.rotated(Vector3.UP, a)
		fissure(pos + d * 0.3, pos + d * radius * randf_range(0.75, 1.0), col, 0.9)
	for k in 3:
		dust(pos + dir * radius * (0.3 + k * 0.3), 5, 0.9)
	burst(pos + dir * 0.6 + Vector3(0, 0.2, 0), Color(0.35, 0.3, 0.26), [5, 8, 12][_q()], 4.5, 0.6, 0.07, -12.0)
	ring(pos + dir * 0.5, radius * 0.7, Color(0.85, 0.7, 0.5), 0.3, 0.06)
	decal(pos + dir * 0.6, Color(0.1, 0.08, 0.06), radius * 0.45)
	shake(0.3)

## Revive: a warm beam between the reviver and the downed companion with motes travelling along it (caller frees it).
static func kin_revive_beam(from: Node3D, to: Node3D) -> Node3D:
	var r = root()
	if r == null or from == null or to == null: return null
	var n := Node3D.new(); n.name = "KinReviveBeam"
	r.add_child(n)
	var bm := BoxMesh.new(); bm.size = Vector3(0.12, 0.12, 1.0)
	var mat := _glow_mat(KIN_WARM, 0.7, 1.8)
	var core := _mi(bm, mat); n.add_child(core)
	var bm2 := BoxMesh.new(); bm2.size = Vector3(0.36, 0.36, 1.0)
	var mat2 := _glow_mat(KIN_WARM, 0.18, 1.2)
	var halo := _mi(bm2, mat2); n.add_child(halo)
	var qm := QuadMesh.new(); qm.size = Vector2(0.1, 0.1)
	var mm := _glow_mat(Color(1.0, 0.9, 0.6), 1.0, 2.6); mm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var motes: Array = []
	for i in [2, 4, 6][_q()]:
		var q := _mi(qm, mm); n.add_child(q); motes.append(q)
	var l := fx_light(n, KIN_WARM, 1.4, 4.0)
	var clock := [0.0]
	var upd := func(_t: float):
		if not is_instance_valid(from) or not is_instance_valid(to) or not is_instance_valid(n): return
		clock[0] += 1.0 / 60.0
		var a := from.global_position + Vector3(0, 1.1, 0)
		var b := to.global_position + Vector3(0, 0.45, 0)
		var mid := (a + b) * 0.5
		var L := maxf(a.distance_to(b), 0.05)
		n.global_position = mid
		if L > 0.06:
			var up := Vector3.UP if absf((b - a).normalized().y) < 0.98 else Vector3.RIGHT
			core.look_at(b, up); halo.look_at(b, up)
		var w := 1.0 + 0.25 * sin(clock[0] * 9.0)
		core.scale = Vector3(w, w, L); halo.scale = Vector3(w, w, L)
		for i in motes.size():
			var k := fmod(clock[0] * 0.7 + float(i) / motes.size(), 1.0)
			motes[i].global_position = a.lerp(b, k) + Vector3(0, sin(k * PI) * 0.25, 0)
		if l: l.global_position = mid
	var tw := n.create_tween().set_loops()
	tw.tween_method(upd, 0.0, 1.0, 1.0 / 60.0)
	upd.call(0.0)
	return n

## Downed: a faint pulsing red ring under the companion (parented; caller frees it).
static func kin_downed(node: Node3D) -> Node3D:
	if node == null or not is_instance_valid(node): return null
	var n := Node3D.new(); n.name = "KinDowned"
	node.add_child(n)
	var g := _kin_ground(n, "salt", Vector3.ZERO, 1.1, Color(1.0, 0.18, 0.12), true)
	var gm: StandardMaterial3D = g.material_override
	var m := MeshInstance3D.new()
	var c := TorusMesh.new(); c.inner_radius = 0.9; c.outer_radius = 1.0; c.rings = 28; c.ring_segments = 4
	m.mesh = c
	var mat := _glow_mat(Color(1.0, 0.2, 0.15), 0.6, 1.4)
	m.material_override = mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(m); m.position = Vector3(0, 0.06, 0); m.scale = Vector3(0.9, 0.2, 0.9)
	var tw := n.create_tween().set_loops()
	tw.set_parallel(true)
	tw.tween_property(m, "scale", Vector3(1.35, 0.2, 1.35), 1.0).from(Vector3(0.5, 0.2, 0.5))
	tw.tween_property(mat, "albedo_color:a", 0.0, 1.0).from(0.8)
	tw.tween_property(gm, "albedo_color:a", 0.25, 0.5).from(0.7)
	return n

## Bond rank-up: the mastery column plus two motes spiralling up and meeting (two people, one road).
static func kin_rank_up(pos: Vector3, color: Color = KIN_GOLD) -> void:
	rank_up(pos, color)
	var r = root()
	if r == null: return
	for s in [0.0, PI]:
		var pts := PackedVector3Array(); var ws := PackedFloat32Array(); var cs := PackedColorArray()
		for i in 31:
			var t := float(i) / 30.0
			var a: float = s + t * TAU * 1.5
			var rr := 1.0 - t * 0.9
			pts.append(Vector3(cos(a) * rr, t * 2.8, sin(a) * rr)); ws.append(0.09 * (1.0 - t) + 0.02); cs.append(Color(1, 1, 1, sin(PI * minf(t * 1.2, 1.0))))
		var mat := _glow_mat(color, 0.0, 1.8)
		var mi := _mi(_ribbon(pts, ws, cs), mat); r.add_child(mi); mi.global_position = pos
		var tw := mi.create_tween(); tw.set_parallel(true)
		tw.tween_property(mat, "albedo_color:a", 0.9, 0.25)
		tw.tween_property(mi, "rotation:y", TAU * 0.5, 1.2)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.5).set_delay(0.7)
		tw.chain().tween_callback(mi.queue_free)
	var star := r.create_tween(); star.tween_interval(0.7)
	star.tween_callback(func(): burst(pos + Vector3(0, 2.8, 0), color, [6, 10, 16][_q()], 3.0, 0.6, 0.05, -2.0))
