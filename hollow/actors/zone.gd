class_name Zone
extends Node3D
## Persistent / delayed area effect. Modes: "tick" (damages foes inside every `tick`), "delayed" (one hit after `delay`),
## "trap" (waits for a foe, then bursts), "heal" (heals allies).

var mode = "tick"
var radius := 3.0
var dur := 5.0
var delay := 0.0
var tick := 0.5
var team := "player"        # team that OWNS the zone (harms the opposite team)
var deliver: Callable
var color := Color(1, 0.4, 0.2)
var slow := 0.0
var bind_on_enter := false
var src: Actor
var _t := 0.0
var _tick_t := 0.0
var _fired := false
var _disc: MeshInstance3D
var _light: OmniLight3D
var vfx := "disc"
var life_trap := 30.0
var light_energy := 0.0
var sound := ""
var burst_once := true
var heal_pct := 0.0
var on_fire: Callable
var visible_tele := true
var triggers := 1
var ward := 0.0   # QA r4: the owner standing inside takes this much less damage (Binding Circle)

func start(pos: Vector3) -> void:
	Game.world.add_child(self)
	global_position = Vector3(pos.x, 0.0, pos.z)
	add_to_group("zones")
	_disc = MeshInstance3D.new()
	var c = CylinderMesh.new()
	c.top_radius = 1.0; c.bottom_radius = 1.0; c.height = 0.05; c.radial_segments = 24
	_disc.mesh = c
	_disc.scale = Vector3(radius, 1, radius)
	_disc.position.y = 0.05
	_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var a = 0.25 if mode != "delayed" else 0.18
	_disc.material_override = Models.mat(Color(color, a), 0.5, 1.4, a)
	if mode == "trap": _disc.scale = Vector3(0.45, 1, 0.45)
	add_child(_disc)
	if mode == "delayed":
		var fill = MeshInstance3D.new()
		fill.mesh = c
		fill.material_override = Models.mat(Color(color, 0.5), 0.5, 2.0, 0.5)
		fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fill.position.y = 0.07
		fill.scale = Vector3(0.05, 1, 0.05)
		add_child(fill)
		var tw = fill.create_tween()
		tw.tween_property(fill, "scale", Vector3(radius, 1, radius), maxf(delay, 0.05))
	if light_energy > 0.0:
		_light = Fx.fx_light(self, color, light_energy, radius * 2.5 + 3.0)   # budgeted (QA r4)
		if _light: _light.position.y = 1.2
	if mode == "tick" or mode == "heal":
		var p = CPUParticles3D.new()
		p.amount = int(clampf(radius * 6.0, 8, 60))
		p.lifetime = 1.4
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = radius * 0.8
		p.direction = Vector3.UP
		p.spread = 15.0
		p.initial_velocity_min = 0.4; p.initial_velocity_max = 1.2
		p.gravity = Vector3(0, 0.2, 0)
		var m = SphereMesh.new(); m.radius = 0.08; m.height = 0.16; m.radial_segments = 4; m.rings = 2
		m.material = Models.mat(color, 0.5, 2.5)
		p.mesh = m
		p.position.y = 0.2
		add_child(p)

func _physics_process(dt: float) -> void:
	_t += dt
	if _light and mode == "tick":
		_light.light_energy = light_energy * (0.8 + 0.2 * sin(_t * 9.0))
	match mode:
		"delayed":
			if not _fired and _t >= delay:
				_fired = true
				_burst()
				queue_free()
		"trap":
			if _t > life_trap:
				queue_free(); return
			if _t < 0.6: return
			for f in _foes():
				if flat(f.global_position) <= radius * 0.6 + f.radius:
					_burst()
					triggers -= 1
					if triggers <= 0:
						queue_free()
					else:
						_t = 0.3
					return
		"tick", "heal":
			if _t >= dur:
				queue_free(); return
			if _t < delay: return
			_tick_t += dt
			if mode == "heal":
				var tgts = get_tree().get_nodes_in_group("team_" + team)
				for f in tgts:
					if f is Actor and f.alive and flat(f.global_position) <= radius:
						f.hp = minf(f.max_hp, f.hp + f.max_hp * heal_pct * dt)
			if ward > 0.0 and src is Player and is_instance_valid(src) and src.alive and flat(src.global_position) <= radius:
				src.ward_pct = ward
				src.ward_until = Time.get_ticks_msec() + 250
			if _tick_t >= tick:
				_tick_t = 0.0
				for f in _foes():
					if flat(f.global_position) <= radius + f.radius * 0.5:
						if deliver.is_valid(): deliver.call(f)
						if slow > 0.0: f.apply_status("chill", 0.6, 0.0, src)
						if bind_on_enter and randf() < 0.5: f.apply_status("bind", 0.8, 0.0, src)

func flat(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()

func _foes() -> Array:
	return get_tree().get_nodes_in_group("team_" + ("enemy" if team == "player" else "player")).filter(func(a): return a is Actor and a.alive)

func _burst() -> void:
	Fx.ring(global_position, radius, color, 0.35)
	Fx.burst(global_position + Vector3(0, 0.3, 0), color, 14, 5.0, 0.5)
	if light_energy > 0.0 or mode == "delayed":
		Fx.light_flash(global_position + Vector3(0, 1.5, 0), color, 3.0, radius * 3.0, 0.3)
	if sound != "": Sfx.play_at(sound, global_position)
	if vfx == "pillar": Fx.pillar(global_position, radius * 0.7, color, 0.5)
	for f in _foes():
		if flat(f.global_position) <= radius + f.radius * 0.5:
			if deliver.is_valid(): deliver.call(f)
	if on_fire.is_valid(): on_fire.call(global_position)
