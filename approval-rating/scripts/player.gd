class_name Player extends CharacterBody3D
const W := [
	{"name": "ADJUSTER", "sub": "RIVET GUN", "dmg": 18.0, "rate": 9.0, "mag": 32, "res": 192, "spread": .016, "pel": 1, "rel": 1.5, "kick": .011, "snd": "shot", "auto": true},
	{"name": "DEDUCTIBLE", "sub": "12-GAUGE", "dmg": 13.0, "rate": 1.35, "mag": 6, "res": 30, "spread": .055, "pel": 9, "rel": 1.9, "kick": .045, "snd": "shotgun", "auto": false},
	{"name": "CLASS ACTION", "sub": "RAIL PROTOTYPE", "dmg": 170.0, "rate": .8, "mag": 3, "res": 12, "spread": .001, "pel": 1, "rel": 2.2, "kick": .07, "snd": "rail", "auto": false}]
var h: Humanoid; var cam: Camera3D; var yaw := 0.0; var pitch := -.08
var hp := 100.0; var max_hp := 100.0; var armor_t := 0.0; var focus := 1.0; var grenades := 3; var max_gren := 3
var cur := 0; var mag := [32, 6, 3]; var res := [128, 18, 6]; var owned := 2; var cd := 0.0; var rel := -1.0; var bloom := 0.0
var ctl := {"move": Vector2.ZERO, "sprint": false, "fire": false, "aim": false, "use": false}
var active := true; var dead := false; var crouch := false; var roll_t := -1.0; var roll_dir := Vector3.ZERO; var iframes := 0.0; var roll_cd := 0.0
var aimw := 0.0; var cdist := 2.9; var shape: CapsuleShape3D; var cs: CollisionShape3D; var guns: Array = []; var melee_cd := 0.0; var noise := 0.0; var ext := Vector3.ZERO; var last_hit := 0.0; var fired := 0.0; var hurt_dir := Vector3.ZERO; var hurt_a := 0.0; var prompt: Dictionary = {}; var _fire_edge := false; var shoulder := 1.0
func _ready() -> void:
	collision_layer = 2; collision_mask = 1 | 4; shape = CapsuleShape3D.new(); shape.radius = .32; shape.height = 1.7; cs = CollisionShape3D.new(); cs.shape = shape; cs.position.y = .85; add_child(cs)
	h = Humanoid.new().setup("ines"); add_child(h); h.armed = true; h.footstep.connect(func() -> void: Audio.at("step%d" % (randi() % 3), global_position, -14.0 if crouch else -5.0))
	for i in 3: var g := WeaponMesh.make(i); g.visible = false; h.add_child(g); guns.append(g)
	var kl := OmniLight3D.new(); kl.light_color = Color(.72, .84, 1); kl.light_energy = .7; kl.omni_range = 4.5; kl.position = Vector3(-.9, 2.5, 1.7); kl.light_volumetric_fog_energy = 0; add_child(kl)
	h.weapon = guns[0]; cam = Camera3D.new(); cam.top_level = true; cam.fov = 70; cam.near = .06; cam.far = 900; add_child(cam); cam.current = true; Game.cam = cam; Game.player = self
	if Game.has("plates"): max_hp = 140; 
	hp = max_hp; if Game.has("feedback"): max_gren = 5
	grenades = max_gren; owned = 2 if Game.level and Game.level.id == 0 else 3; floor_snap_length = .4; floor_max_angle = deg_to_rad(63)
func wet(v: float) -> void: h.param("wet", v)
func mouse(e: InputEvent) -> void:
	if e is InputEventMouseMotion and active and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s: float = .0024 * Game.cfg.sens * lerpf(1, .55, aimw); yaw -= e.relative.x * s; pitch = clampf(pitch - e.relative.y * s * (-1 if Game.cfg.invert else 1), -1.2, 1.1)
func press(a: String) -> void:
	if not active or dead: return
	match a:
		"dodge": dodge()
		"crouch": set_crouch(not crouch)
		"reload": reload()
		"melee": melee()
		"grenade": throw_feedback()
		"focus": toggle_focus()
		"w1": swap(0)
		"w2": swap(1)
		"w3": swap(2)
		"wnext": swap((cur + 1) % owned)
		"wprev": swap((cur + owned - 1) % owned)
func _unhandled_input(e: InputEvent) -> void:
	if Game.bot: return
	mouse(e)
	for a in ["dodge", "crouch", "reload", "melee", "grenade", "focus", "w1", "w2", "w3", "wnext", "wprev"]: if e.is_action_pressed(a) and not e.is_echo(): press(a)
func aim_basis() -> Basis: return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
func eye() -> Vector3: return global_position + Vector3(0, .95 if crouch else 1.45, 0)
func set_crouch(c: bool) -> void:
	if not c and crouch:
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP, global_position + Vector3.UP * 1.75, 1)
		if get_world_3d().direct_space_state.intersect_ray(q): return
	crouch = c; shape.height = 1.15 if c else 1.7; cs.position.y = shape.height * .5
func dodge() -> void:
	if roll_t >= 0 or roll_cd > 0 or not is_on_floor(): return
	var m: Vector2 = ctl.move; roll_dir = Basis(Vector3.UP, yaw) * (Vector3(m.x, 0, m.y).normalized() if m.length() > .1 else Vector3(0, 0, 1)); roll_t = 0; iframes = .48; roll_cd = .75; rel = -1; Audio.at("dodge", global_position)
func swap(i: int) -> void:
	if i >= owned or i == cur: return
	h.weapon.visible = false; cur = i; h.weapon = guns[i]; rel = -1; cd = .3; Audio.ui("empty")
func reload() -> void:
	if rel >= 0 or mag[cur] >= W[cur].mag or res[cur] <= 0: return
	rel = 0; Audio.at("reload", global_position, -2, .02)
func toggle_focus() -> void:
	if Game.focus_on: Game.focus_on = false
	elif focus > .25: Game.focus_on = true; Audio.ui("focus_in")
func throw_feedback() -> void:
	if grenades <= 0 or roll_t >= 0: return
	grenades -= 1; var hz := Hazard.new(); hz.kind = "feedback"; hz.vel = aim_basis() * Vector3(0, .22, -1).normalized() * 17; Game.level.add_child(hz); hz.global_position = eye() + aim_basis() * Vector3(.2, 0, -.5); Audio.at("whoosh", global_position)
func melee() -> void:
	if melee_cd > 0 or roll_t >= 0: return
	melee_cd = .6; h.strike = 0; var b: Node3D = null; var bd := 2.6
	for e in Game.level.enemies: 
		if not is_instance_valid(e) or e.dead: continue
		var d: Vector3 = e.global_position - global_position; var f := Basis(Vector3.UP, yaw) * Vector3.FORWARD
		if absf(d.y) < 2 and Vector2(d.x, d.z).length() < bd and d.normalized().dot(f) > .2: b = e; bd = d.length()
	if b:
		var td: bool = b.can_takedown(); global_position = global_position.lerp(b.global_position + (global_position - b.global_position).normalized() * 1.0, .6); Audio.at("takedown", b.global_position); Game.hitstop(.09); Game.shake(.3)
		b.hurt(9999.0 if td else 40.0, global_position, b.global_position + Vector3.UP * 1.3, "melee")
	else: Audio.at("whoosh", global_position, -6)
func hurt(d: float, from: Vector3, _p := Vector3.ZERO, _k := "") -> void:
	if dead or not active or (iframes > 0) or Game.level.over: return
	d *= Game.diff(.55, 1.0, 1.5); hp -= d; last_hit = 0; hurt_dir = from; hurt_a = 1.0; h.hit_flash(); Game.shake(.12 + d * .012); Audio.at("hurt", global_position); Game.level.stat("damage", d); Game.level.st["by_" + _k] = Game.level.st.get("by_" + _k, 0.0) + d
	if hp <= 0:
		dead = true; active = false; Game.focus_on = false; h.die((global_position - from).normalized() * 4 + Vector3.UP * 1.5, global_position.y); Game.level.player_died()
func heal(v: float) -> void: hp = minf(max_hp, hp + v)
func shoot() -> void:
	var w: Dictionary = W[cur]
	if mag[cur] <= 0: Audio.ui("empty"); cd = .25; reload(); return
	mag[cur] -= 1; cd = 1.0 / w.rate; fired = .6; noise = 1; var sp: float = w.spread * lerpf(1.7, .55, aimw) * (.7 if Game.has("hands") else 1.0) + bloom; bloom = minf(.05, bloom + .005 * w.kick * 90 * .2)
	var ab := aim_basis(); var from := cam.global_position; var muz: Vector3 = guns[cur].global_transform * Vector3(0, .015, -.42 if cur == 0 else -.55); var sn := get_world_3d().direct_space_state; var hit_any := 0
	for i in w.pel:
		var a := randf() * TAU; var r: float = sqrt(randf()) * sp; var d := (ab * Vector3(cos(a) * r, sin(a) * r, -1)).normalized(); var end := from + d * 160; var ex: Array[RID] = [get_rid()]; var start := from + d * maxf(0, (eye() - from).dot(d))
		for pierce in (4 if cur == 2 else 1):
			var q := PhysicsRayQueryParameters3D.create(start, end, 1 | 4 | 16, ex); q.collide_with_areas = false; var res_ := sn.intersect_ray(q)
			if res_.is_empty(): break
			var c: Object = res_.collider; end = res_.position if cur != 2 else end
			if c.has_method("hurt"):
				var dm: float = w.dmg * (1.2 if Game.has("bore") else 1.0) * (clampf(1.35 - global_position.distance_to(res_.position) / 22.0, .25, 1) if cur == 1 else 1.0); var crit: bool = c.has_method("is_head") and c.is_head(res_.position); hit_any = maxi(hit_any, 2 if crit else 1)
				c.hurt(dm * (2.0 if crit else 1.0), global_position, res_.position, "rail" if cur == 2 else "gun"); ex.append(c.get_rid())
			else:
				if i % 3 == 0: Fx.impact(res_.position, res_.normal)
				if cur == 2: end = res_.position
				break
		if i < 5: Fx.tracer(muz, end, Color(.3, .85, 1) if cur == 2 else Color(1, .7, .35), .05 if cur == 2 else .014, .35 if cur == 2 else .06)
	Fx.muzzle(muz, ab * Vector3.FORWARD, Color(.4, .85, 1) if cur == 2 else Color(1, .7, .35)); Audio.at(w.snd, muz, -3, .05); h.recoil = 1.0 if cur == 0 else 2.6; pitch += w.kick * (.6 if aimw > .5 else 1.0); yaw += randf_range(-.4, .4) * w.kick; Game.shake(w.kick * 2.2)
	Game.level.stat("shots", 1); if hit_any > 0: Game.level.stat("hits", 1); if Game.hud: Game.hud.hitmark(hit_any)
	Game.level.make_noise(global_position, 32)
func _physics_process(dt: float) -> void:
	if dead: return
	if not Game.bot and active:
		ctl.move = Input.get_vector("left", "right", "fwd", "back"); ctl.sprint = Input.is_action_pressed("sprint"); ctl.fire = Input.is_action_pressed("fire"); ctl.aim = Input.is_action_pressed("aim"); ctl.use = Input.is_action_pressed("use")
		var l := Input.get_vector("lookl", "lookr", "looku", "lookd"); yaw -= l.x * absf(l.x) * dt * 3.6 / Engine.time_scale * Game.cfg.sens * lerpf(1, .5, aimw); pitch = clampf(pitch - l.y * absf(l.y) * dt * 2.4 / Engine.time_scale, -1.2, 1.1)
	if not active: ctl = {"move": Vector2.ZERO, "sprint": false, "fire": false, "aim": false, "use": false}
	var k: float = 1.0 / maxf(.45, Engine.time_scale) if Game.focus_on and not Game.bot else 1.0
	cd -= dt * k; melee_cd -= dt; iframes -= dt; roll_cd -= dt; fired -= dt; last_hit += dt; noise = maxf(0, noise - dt); bloom = maxf(0, bloom - dt * .09); hurt_a = maxf(0, hurt_a - dt * 1.6)
	if last_hit > 5 and hp < max_hp * .45: hp = minf(max_hp * .45, hp + dt * 9)
	if Game.focus_on: focus -= dt / Engine.time_scale * (.13 if Game.has("focus") else .21); if focus <= 0: focus = 0; Game.focus_on = false
	var aiming: bool = ctl.aim or fired > 0; aimw = move_toward(aimw, 1.0 if ctl.aim else 0.0, dt * 6 * k)
	var m: Vector2 = ctl.move; var wish := Basis(Vector3.UP, yaw) * Vector3(m.x, 0, m.y); wish = wish.limit_length(1); var spr: bool = ctl.sprint and not ctl.aim and not crouch and m.length() > .3 and fired <= 0
	var sp := (2.3 if crouch else (2.7 if ctl.aim else (6.6 if spr else 4.3))) * k
	if roll_t >= 0:
		roll_t += dt / .52; var rs := 9.5 * (1 - roll_t * .55); velocity.x = roll_dir.x * rs; velocity.z = roll_dir.z * rs; h.roll = minf(roll_t, 1); if roll_t >= 1: roll_t = -1; h.roll = -1
	else: var v := Vector2(velocity.x, velocity.z).lerp(Vector2(wish.x, wish.z) * sp, 1 - exp(-dt * 13)); velocity.x = v.x; velocity.z = v.y
	velocity.y -= 19 * dt; velocity += ext; ext = Vector3.ZERO; move_and_slide()
	if global_position.y < -25: hurt(9999, global_position)
	var fy := yaw if aiming and roll_t < 0 else rotation.y; var fd := roll_dir if roll_t >= 0 else wish
	if (not aiming or roll_t >= 0) and fd.length() > .1: fy = atan2(-fd.x, -fd.z)
	rotation.y = lerp_angle(rotation.y, fy, 1 - exp(-dt * (30 if roll_t >= 0 else 16)))
	h.velocity = velocity; h.aim_dir = aim_basis() * Vector3.FORWARD; h.aiming = 1.0 if aiming else 0.0; h.crouch = lerpf(h.crouch, 1.0 if crouch else 0.0, 1 - exp(-dt * 12))
	if rel >= 0:
		rel += dt * k; h.pose_hands(Vector3(-.05 + .1 * sin(rel * 9), .05 - .12 * absf(sin(rel * 5)), -.30), Vector3(.12, .02, -.28)); var rt: float = W[cur].rel * (.6 if Game.has("hands") else 1.0)
		if rel >= rt: rel = -1; var n := mini(W[cur].mag - mag[cur], res[cur]); mag[cur] += n; res[cur] -= n
	else: h.rest_hands()
	var edge: bool = ctl.fire and not _fire_edge; _fire_edge = ctl.fire
	if ctl.fire and roll_t < 0 and rel < 0 and cd <= 0 and (W[cur].auto or edge or Game.bot) and active: shoot()
	_use(dt)
func _use(dt: float) -> void:
	prompt = {}; var best := 2.3
	for i in Game.level.interactables:
		if not is_instance_valid(i.node) or i.done or not i.on: continue
		var d := global_position.distance_to(i.node.global_position)
		if d < best: best = d; prompt = i
	h.typing = 0
	if prompt.is_empty(): return
	if ctl.use and active: prompt.t += dt; h.typing = 1.0; var d: Vector3 = prompt.node.global_position - global_position; rotation.y = atan2(-d.x, -d.z)
	else: prompt.t = maxf(0, prompt.t - dt * .12)
	if prompt.t >= prompt.hold: prompt.done = true; prompt.cb.call(); prompt = {}
func _process(dt: float) -> void:
	var rd := dt / maxf(Engine.time_scale, .05); var ab := aim_basis(); var pv := global_position + Vector3(0, 1.05 if crouch else 1.55, 0)
	if dead: pv = global_position + Vector3(0, 1, 0)
	var off := ab * Vector3(lerpf(.82, .62, aimw) * shoulder, .10, 0); var want := lerpf(2.6, 1.45, aimw) + (2.0 if dead else 0.0); var sn := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(pv, pv + off * 1.25, 1); var r := sn.intersect_ray(q); if r: off = (r.position - pv) * .6
	pv += off; q = PhysicsRayQueryParameters3D.create(pv, pv + ab * Vector3(0, 0, want + .25), 1); r = sn.intersect_ray(q); if r: want = maxf(.35, pv.distance_to(r.position) - .25)
	cdist = want if want < cdist else lerpf(cdist, want, 1 - exp(-rd * 6)); var tr: float = Game.trauma * Game.trauma; var tm := Time.get_ticks_msec() * .001
	cam.global_transform = Transform3D(ab * Basis.from_euler(Vector3(sin(tm * 47) * .03, sin(tm * 53 + 1) * .03, sin(tm * 41 + 2) * .035) * tr), pv + ab * Vector3(0, 0, cdist)); h.visible = cdist > .7
	cam.fov = lerpf(cam.fov, (50.0 if ctl.aim else (77.0 if ctl.sprint and velocity.length() > 5 else 68.0)) + (5 if Game.focus_on else 0), 1 - exp(-rd * 10))
