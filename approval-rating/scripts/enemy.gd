class_name Enemy extends CharacterBody3D
const T := {
	"guard": {"hp": 75.0, "spd": 3.5, "near": 7.0, "far": 15.0, "dmg": 8.0, "burst": 4, "gap": .12, "cool": 1.7, "snd": "enemy_shot", "vel": 34.0, "h": 1.84, "r": .34},
	"heavy": {"hp": 300.0, "spd": 2.1, "near": 3.0, "far": 9.0, "dmg": 6.0, "burst": 1, "gap": .1, "cool": 2.1, "snd": "shotgun", "vel": 27.0, "h": 2.05, "r": .5},
	"sidekick": {"hp": 130.0, "spd": 5.4, "near": 1.6, "far": 2.2, "dmg": 17.0, "burst": 1, "gap": .1, "cool": 1.1, "snd": "dash", "vel": 0.0, "h": 1.78, "r": .34},
	"drone": {"hp": 45.0, "spd": 5.0, "near": 6.0, "far": 12.0, "dmg": 6.0, "burst": 3, "gap": .16, "cool": 2.2, "snd": "enemy_shot", "vel": 30.0, "h": .7, "r": .42}}
var type := "guard"; var d: Dictionary; var h: Humanoid; var body: Node3D; var hp := 1.0; var mhp := 1.0; var dead := false; var alert := false; var aware := 0.0; var patrol: Array = []; var pi := 0; var wait := 0.0
var stagger := 0.0; var goal := Vector3.ZERO; var re := 0.0; var cool := 1.0; var shots := 0; var gap := 0.0; var tele := 0.0; var dash := 0.0; var dash_v := Vector3.ZERO; var dash_hit := false; var agent: NavigationAgent3D; var stage := -1; var los := false; var los_t := 0.0; var lost := 0.0; var home := Vector3.ZERO; var bob := randf() * 9; var laser: MeshInstance3D; var light: OmniLight3D; var gone := 0.0; var home_yaw := 0.0
func _ready() -> void:
	d = T[type]; collision_layer = 4; collision_mask = 1 | 2 | 4; hp = d.hp * Game.diff(.8, 1.0, 1.25); mhp = hp; var s := CollisionShape3D.new()
	if type == "drone": var sp := SphereShape3D.new(); sp.radius = d.r; s.shape = sp; _drone_mesh()
	else:
		var c := CapsuleShape3D.new(); c.radius = d.r; c.height = d.h; s.shape = c; s.position.y = d.h / 2; h = Humanoid.new().setup(type); add_child(h); h.param("wet", Game.level.wetness)
		if type != "sidekick": h.armed = true; h.weapon = WeaponMesh.make(3 if type == "guard" else 1); h.add_child(h.weapon); if type == "heavy": h.weapon.scale = Vector3.ONE * 1.25
		h.footstep.connect(func() -> void: Audio.at("step%d" % (randi() % 3), global_position, -8 if type != "heavy" else 0))
		agent = NavigationAgent3D.new(); agent.path_desired_distance = .6; agent.target_desired_distance = .7; agent.radius = d.r; add_child(agent)
	add_child(s); home = global_position; home_yaw = rotation.y; goal = home; floor_snap_length = .4; floor_max_angle = deg_to_rad(63)
	if type == "sidekick": light = OmniLight3D.new(); light.light_color = Color(.8, .3, 1); light.light_energy = 1.2; light.omni_range = 4; light.position.y = 1.2; add_child(light)
func _drone_mesh() -> void:
	body = Node3D.new(); add_child(body); var b := func(m: Mesh, p: Vector3, mt: Material, r := Vector3.ZERO) -> void: var i := MeshInstance3D.new(); i.mesh = m; i.position = p; i.material_override = mt; i.rotation = r; body.add_child(i)
	var wh := WeaponMesh.mat(Color(.7, .72, .74), .2, .3); var dk := WeaponMesh.mat(Color(.03, .03, .035)); var sp := SphereMesh.new(); sp.radius = .24; sp.height = .36; b.call(sp, Vector3.ZERO, wh); var c := CylinderMesh.new(); c.top_radius = .11; c.bottom_radius = .13; c.height = .16; b.call(c, Vector3(0, -.02, -.22), dk, Vector3(PI / 2, 0, 0)); var ln := SphereMesh.new(); ln.radius = .075; ln.height = .15; b.call(ln, Vector3(0, -.02, -.28), WeaponMesh.mat(Color(1, .15, .1), 0, .2, 6))
	for g in [-1, 1]:
		for z in [-1, 1]: var tm := TorusMesh.new(); tm.inner_radius = .13; tm.outer_radius = .165; b.call(tm, Vector3(g * .34, .05, z * .26), dk); var ar := BoxMesh.new(); ar.size = Vector3(.2, .03, .04); b.call(ar, Vector3(g * .2, .05, z * .2), dk); var pr := CylinderMesh.new(); pr.top_radius = .125; pr.bottom_radius = .125; pr.height = .004; b.call(pr, Vector3(g * .34, .06, z * .26), Fx.glow(Color(.5, .7, .8, .15), .4))
	var l := SpotLight3D.new(); l.light_color = Color(1, .3, .2); l.light_energy = 5; l.spot_range = 14; l.spot_angle = 18; l.position.z = -.3; l.rotation.x = -.3; body.add_child(l)
func is_head(p: Vector3) -> bool: return type != "drone" and p.y > global_position.y + d.h * .83
func can_takedown() -> bool:
	if type == "heavy" and stagger <= 0 and alert: return false
	return stagger > .1 or (not alert and aware < 1) or hp < mhp * .22
func hurt(dm: float, from: Vector3, p := Vector3.ZERO, k := "gun") -> void:
	if dead: return
	if type == "heavy" and k == "gun" and stagger <= 0 and alert and not is_head(p) and (from - global_position).normalized().dot(-global_basis.z) > .35: dm *= .55; Audio.at("shield", p, -10); Fx.burst(p, (from - p).normalized(), Color(1, .8, .4), 4, 5, .02, .2)
	elif type != "drone": Fx.blood(p, (p - from).normalized() * .5 + Vector3.UP * .2)
	else: Fx.burst(p, Vector3.UP, Color(1, .7, .3), 6, 4, .02, .3)
	if not alert and k != "melee": dm *= 2.0
	hp -= dm; Audio.at("hit", p, -6); if h: h.hit_flash()
	if hp <= 0: die(from, k); return
	if k == "feedback": stagger = 3.2; shots = 0; tele = 0
	elif dm > mhp * .3 and type != "heavy": stagger = maxf(stagger, .55)
	go_alert()
func die(from: Vector3, k: String) -> void:
	dead = true; collision_layer = 0; collision_mask = 0; Game.level.on_kill(self, k); if light: light.queue_free()
	var dir := (global_position - from); dir.y = 0; dir = dir.normalized()
	if h: h.die(dir * (6.5 if k in ["rail", "feedback"] else 3.6) + Vector3.UP * 1.6, global_position.y)
	else: Fx.explosion(global_position, Color(1, .5, .2), 1.6); Audio.at("boom", global_position, -7, .2); body.visible = false
func go_alert(chain := true) -> void:
	if alert or dead: return
	alert = true; aware = 1; cool = randf_range(.5, 1.4); if chain: Audio.at("alert", global_position, -2)
	if chain: for e in Game.level.enemies: if is_instance_valid(e) and e != self and not e.dead and e.global_position.distance_to(global_position) < 17: e.go_alert(false)
func hear(p: Vector3) -> void: if not alert and not dead: aware = 1.0; go_alert()
func see() -> bool:
	var p: Player = Game.player; var a: Vector3 = global_position + Vector3.UP * (d.h * .85 if h else 0.0); var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, p.eye(), 1)); return r.is_empty()
func nav(to: Vector3, sp: float, dt: float) -> void:
	var v := Vector3.ZERO
	if global_position.distance_to(to) > .8:
		if agent.target_position.distance_to(to) > .5: agent.target_position = to
		var n := agent.get_next_path_position() - global_position; n.y = 0; v = n.normalized() * sp if n.length() > .05 else Vector3.ZERO
		for e in Game.level.enemies: if is_instance_valid(e) and e != self and not e.dead: var s: Vector3 = global_position - e.global_position; s.y = 0; if s.length() < 1.1: v += s.normalized() * 1.2
	velocity.x = lerpf(velocity.x, v.x, 1 - exp(-dt * 9)); velocity.z = lerpf(velocity.z, v.z, 1 - exp(-dt * 9))
func face(dir: Vector3, dt: float, k := 9.0) -> void: if Vector2(dir.x, dir.z).length() > .05: rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1 - exp(-dt * k))
func _physics_process(dt: float) -> void:
	if dead: gone += dt; if gone > 16: queue_free()
	if dead: return
	var p: Player = Game.player; if not is_instance_valid(p) or Game.level.cine: velocity = Vector3.ZERO; if h: h.velocity = velocity
	if not is_instance_valid(p) or Game.level.cine: return
	var to := p.global_position - global_position; var dist := to.length(); los_t -= dt; if los_t <= 0: los_t = .12 + randf() * .06; los = see()
	stagger -= dt; if h: h.stagger = maxf(stagger, 0)
	if type == "drone": _drone(dt, p, to, dist); return
	velocity.y -= 19 * dt
	if stagger > 0: velocity.x *= .85; velocity.z *= .85
	elif not alert: _calm(dt, p, to, dist)
	elif type == "sidekick": _dasher(dt, p, to, dist)
	else: _shooter(dt, p, to, dist)
	move_and_slide(); h.velocity = velocity; if global_position.y < -20: die(global_position, "fall")
func _calm(dt: float, p: Player, to: Vector3, dist: float) -> void:
	var f := -global_basis.z; var ang := f.angle_to(Vector3(to.x, 0, to.z).normalized()); var rng := 11.0 if p.crouch else 21.0
	if los and dist < rng and ang < 1.0 and not p.dead: aware += dt * (1.6 - dist / rng) * 1.3 * (.6 if Game.has("quiet") else 1.0) * Game.diff(.6, 1, 1.4)
	elif los and dist < 2.6 and not p.crouch and p.velocity.length() > 3: aware += dt * 1.5
	else: aware = maxf(0, aware - dt * .25)
	if aware >= 1: go_alert(); return
	h.aiming = 0
	if aware > .35: velocity.x = 0; velocity.z = 0; face(to, dt, 4); return
	if patrol.size() > 1:
		if wait > 0: wait -= dt; velocity.x = 0; velocity.z = 0; return
		nav(patrol[pi], 1.4, dt); face(velocity, dt, 5); if global_position.distance_to(patrol[pi]) < 1.0: pi = (pi + 1) % patrol.size(); wait = randf_range(1, 2.5)
	else: nav(home, 1.4, dt); if velocity.length() < .3: rotation.y = lerp_angle(rotation.y, home_yaw, dt * 3)
	h.aim_dir = -global_basis.z
func _shooter(dt: float, p: Player, to: Vector3, dist: float) -> void:
	re -= dt; cool -= dt; lost = 0.0 if los else lost + dt
	if re <= 0 or (lost > 1.2 and goal.distance_to(p.global_position) > 4):
		re = randf_range(1.6, 3.4)
		if los: var a := atan2(-to.x, -to.z) + PI + randf_range(-.9, .9); var r := randf_range(d.near, d.far); goal = p.global_position + Vector3(-sin(a), 0, -cos(a)) * -r if dist < d.near * .8 or dist > d.far else global_position + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
		else: goal = p.global_position
		goal = NavigationServer3D.map_get_closest_point(agent.get_navigation_map(), goal)
	var firing := shots > 0 or tele > 0; nav(goal, d.spd * (.45 if firing else 1.0), dt); face(to, dt); h.aiming = 1; h.aim_dir = (p.eye() - Vector3.UP * .2 - (global_position + Vector3.UP * d.h * .78)).normalized()
	if tele > 0:
		tele -= dt; if tele <= 0: shots = d.burst; gap = 0
	elif shots > 0:
		gap -= dt
		if gap <= 0:
			gap = d.gap; shots -= 1; var m: Vector3 = h.weapon.global_transform * Vector3(0, .02, -.45); var aim: Vector3 = p.eye() - Vector3.UP * .25 + p.velocity * (m.distance_to(p.eye()) / d.vel) * randf_range(.1, .75) - m; h.recoil = 1
			for i in (6 if type == "heavy" else 1): var sp := .075 if type == "heavy" else .028; Hazard.fire("bolt", m, {"vel": (aim.normalized() + Vector3(randf_range(-sp, sp), randf_range(-sp, sp) * .7, randf_range(-sp, sp))).normalized() * d.vel, "dmg": d.dmg, "color": Color(.2, 1, .9) if type == "guard" else Color(1, .35, .1)})
			Audio.at(d.snd, m, -5); Fx.light(m, Color(.3, 1, .9), 3, 5, .06); if shots == 0: cool = d.cool * randf_range(.8, 1.4)
	elif cool <= 0 and los and dist < d.far * 1.6 and not p.dead and Game.level.token(): tele = .38; cool = 1; Fx.light(global_position + Vector3.UP * d.h * .8 + h.aim_dir * .6, Color(1, .2, .1), 5, 2.5, .35)
func _dasher(dt: float, p: Player, to: Vector3, dist: float) -> void:
	cool -= dt; h.aim_dir = to.normalized()
	if dash > 0:
		dash -= dt; velocity.x = dash_v.x; velocity.z = dash_v.z; h.pose_hands(Vector3(-.1, 0, -.6), Vector3(.1, .05, -.62)); Fx.tracer(global_position + Vector3.UP * 1.2, global_position + Vector3.UP * 1.2 - dash_v * dt * 2, Color(.8, .3, 1), .18, .3)
		if not dash_hit and dist < 1.5: dash_hit = true; p.hurt(d.dmg, global_position); Audio.at("takedown", global_position)
		if dash <= 0: cool = d.cool * randf_range(.9, 1.7); h.rest_hands()
	elif tele > 0:
		tele -= dt; velocity.x = 0; velocity.z = 0; face(to, dt, 14); h.pose_hands(Vector3(-.3, -.1, .1), Vector3(.35, .2, .15)); if light: light.light_energy = 5
		if tele <= 0: dash = .34; dash_hit = false; dash_v = Vector3(to.x, 0, to.z).normalized() * 21; Audio.at("dash", global_position); if light: light.light_energy = 1.2
	else:
		re -= dt; if re <= 0: re = randf_range(.8, 1.6); var a := randf() * TAU; goal = NavigationServer3D.map_get_closest_point(agent.get_navigation_map(), p.global_position + Vector3(cos(a), 0, sin(a)) * randf_range(4, 6.5))
		nav(goal, d.spd, dt); face(to if dist < 9 else velocity, dt); if cool <= 0 and dist < 8.5 and los and not p.dead: tele = .42
func _drone(dt: float, p: Player, to: Vector3, dist: float) -> void:
	bob += dt; cool -= dt; re -= dt
	if not alert:
		var f := -global_basis.z; if los and dist < 17 and f.angle_to(to.normalized()) < .8: aware += dt * .9
		else: aware = maxf(0, aware - dt * .3)
		if aware >= 1: go_alert()
		rotation.y += dt * .5
	else:
		if re <= 0: re = randf_range(1.2, 2.6); var a := randf() * TAU; goal = p.global_position + Vector3(cos(a) * randf_range(d.near, d.far), randf_range(2.8, 4.6), sin(a) * randf_range(d.near, d.far))
		face(to, dt); body.rotation.x = lerpf(body.rotation.x, clampf(asin(clampf(to.normalized().y, -1, 1)), -.8, .3), dt * 5)
	var want: Vector3 = (goal + Vector3.UP * sin(bob * 2) * .3 - global_position).limit_length(1) * d.spd if stagger <= 0 else Vector3.DOWN * 1.5
	velocity = velocity.lerp(want, 1 - exp(-dt * 2.5)); body.rotation.z = lerpf(body.rotation.z, -velocity.dot(global_basis.x) * .08, dt * 5); move_and_slide()
	if stagger > 0 or not alert: return
	if tele > 0:
		tele -= dt
		if tele <= 0: shots = d.burst; gap = 0
	elif shots > 0:
		gap -= dt; if gap <= 0: gap = d.gap; shots -= 1; Hazard.fire("bolt", global_position - global_basis.z * .5, {"vel": (p.eye() - Vector3.UP * .2 + p.velocity * .12 - global_position).normalized() * d.vel, "dmg": d.dmg, "color": Color(1, .3, .15)}); Audio.at(d.snd, global_position, -8)
		if shots == 0: cool = d.cool
	elif cool <= 0 and los and dist < 22 and not p.dead and Game.level.token(): tele = .4; cool = 1
