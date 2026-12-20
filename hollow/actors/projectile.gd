class_name Projectile
extends Node3D
## Generic projectile. `deliver` is a Callable(target) that builds & applies the hit.

var dir = Vector3.FORWARD
var speed := 20.0
var life := 1.5
var src: Actor
var team := "player"
var deliver: Callable
var pierce := 0
var bounces := 0          # wall ricochet / target chain count
var chain := 0
var hit_list: Array = []
var hit_radius := 0.4
var color := Color.WHITE
var homing := 0.0
var fork := false
var gravity := 0.0
var vy := 0.0
var on_expire: Callable
var big := 1.0
var trail_light := false
var ground_target := false

func setup(from: Vector3, d: Vector3, col: Color, size: float = 0.14) -> void:
	dir = d.normalized()
	color = col
	var m = MeshInstance3D.new()
	var s = SphereMesh.new()
	s.radius = size; s.height = size * 2; s.radial_segments = 8; s.rings = 4
	m.mesh = s
	m.material_override = Models.mat(col, 0.4, 3.5)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	if trail_light:
		var l = OmniLight3D.new()
		l.light_color = col; l.light_energy = 1.5; l.omni_range = 5.0
		add_child(l)
	Game.world.add_child(self)
	global_position = from
	add_to_group("projectiles")

func _physics_process(dt: float) -> void:
	life -= dt
	if life <= 0.0:
		_expire()
		return
	var old = global_position
	if homing > 0.0:
		var tgt = _nearest_foe(14.0)
		if tgt:
			var want = ((tgt.global_position + Vector3(0, 1.0, 0)) - global_position).normalized()
			dir = dir.lerp(want, clampf(homing * dt, 0, 1)).normalized()
	var newp = old + dir * speed * dt
	if gravity != 0.0:
		vy -= gravity * dt
		newp.y += vy * dt
	# wall test
	var space = get_world_3d().direct_space_state
	var q = PhysicsRayQueryParameters3D.create(old, newp, 1)
	var r = space.intersect_ray(q)
	if not r.is_empty():
		if bounces > 0 and not r.normal.is_zero_approx():
			dir = dir.bounce(r.normal)
			dir.y = 0
			dir = dir.normalized()
			global_position = r.position + r.normal * 0.2
			bounces -= 1
			Fx.burst(global_position, color, 4, 2, 0.3, 0.06)
			hit_list.clear()
			return
		global_position = r.position
		Fx.burst(global_position, color, 6, 3, 0.3, 0.08)
		_expire(true)
		return
	if newp.y < 0.15 and gravity != 0.0:
		global_position = Vector3(newp.x, 0.15, newp.z)
		_expire()
		return
	global_position = newp
	var foes = get_tree().get_nodes_in_group("team_" + ("enemy" if team == "player" else "player"))
	for f in foes:
		if not (f is Actor) or not f.alive or f in hit_list: continue
		var dx: float = f.global_position.x - newp.x
		var dz: float = f.global_position.z - newp.z
		var rr: float = f.radius + hit_radius * big
		if dx * dx + dz * dz <= rr * rr and absf(f.global_position.y + 1.0 - newp.y) < 2.4 * maxf(f.rig.scale_base if f.rig else 1.0, 1.0):
			hit_list.append(f)
			if deliver.is_valid(): deliver.call(f)
			if fork:
				fork = false
				_do_fork(f)
			if chain > 0:
				chain -= 1
				var nx = _nearest_foe(11.0)
				if nx:
					dir = ((nx.global_position + Vector3(0, 1, 0)) - global_position).normalized()
					Fx.beam(global_position, nx.global_position + Vector3(0, 1, 0), color, 0.12, 0.04)
					life = maxf(life, 0.6)
					return
			if pierce > 0:
				pierce -= 1
			else:
				Fx.burst(global_position, color, 6, 3, 0.3, 0.08)
				_expire(true)
			return

func _nearest_foe(rad: float) -> Actor:
	var best: Actor = null
	var bd = rad
	for f in get_tree().get_nodes_in_group("team_" + ("enemy" if team == "player" else "player")):
		if f is Actor and f.alive and not (f in hit_list):
			var d = global_position.distance_to(f.global_position)
			if d < bd:
				bd = d; best = f
	return best

func _do_fork(origin: Actor) -> void:
	for ang in [-0.45, 0.45]:
		var p = Projectile.new()
		p.speed = speed; p.life = 0.6; p.src = src; p.team = team; p.deliver = deliver
		p.hit_list = [origin]
		p.pierce = 0
		p.setup(global_position, dir.rotated(Vector3.UP, ang), color, 0.1)

func _expire(hit: bool = false) -> void:
	if on_expire.is_valid(): on_expire.call(global_position)
	queue_free()
