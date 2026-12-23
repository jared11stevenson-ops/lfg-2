extends Node
## Plays a mission through the same control struct a human uses. Exit code 0 = mission finished.
var opts := {}; var t := 0.0; var deaths := 0; var path_t := 0.0; var path: PackedVector3Array = []; var last_si := -9; var sit := 0.0; var strafe := 1.0; var stt := 0.0
func _ready() -> void: Engine.time_scale = 1.0
func done(r: Dictionary) -> void:
	if r.has("dead"):
		deaths += 1; sit = 0; print("DIED stage ", r.stage, " t=%.0f boss_hp=%s phase=%s last=%s" % [t, Game.level.boss.hp if is_instance_valid(Game.level.boss) else 0, Game.level.boss.phase if is_instance_valid(Game.level.boss) else 0, Game.level.st]); if deaths > 14: get_tree().quit(3)
		get_parent().start(get_parent().mission, r.stage); return
	print("MISSION_COMPLETE m%s sim=%.0fs deaths=%d kills=%d acc=%.2f evidence=%d approval=%.1f dmg=%.0f" % [opts.bot, t, deaths, r.kills, r.acc, r.evidence, Game.approval, r.damage]); get_tree().quit(0)
func _physics_process(dt: float) -> void:
	t += dt; var L: Level = Game.level; var p: Player = Game.player
	if t > 1500: print("TIMEOUT at stage ", L.si, " pos ", p.global_position, " target ", L.target(), " alive ", L.alive()); get_tree().quit(2)
	if L == null or not is_instance_valid(p) or not L.ready_ or p.dead or not p.is_inside_tree(): return
	if L.si != last_si: last_si = L.si; sit = 0; print("stage ", L.si, " t=%.0f hp=%.0f" % [t, p.hp])
	sit += dt; if sit > 240: print("STUCK stage ", L.si, " pos ", p.global_position, " target ", L.target(), " alive ", L.enemies.map(func(e: Node3D) -> Array: return [e.type, e.global_position, e.hp])); get_tree().quit(4)
	var foe: Node3D = null; var bd := 34.0
	for e in L.enemies:
		if not is_instance_valid(e) or e.dead or (e is Boss and (e.up or not e.active)): continue
		var c: Vector3 = e.global_position + Vector3.UP * (e.d.h * .7 if e.type != "drone" else 0.0); var ds := c.distance_to(p.eye()); if ds < bd and L.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p.eye(), c, 1)).is_empty(): bd = ds; foe = e
	var tg := L.target(); var go := tg; var _u := 0; var near_term := not p.prompt.is_empty()
	if tg == Vector3.INF: for e in L.enemies: if is_instance_valid(e) and not e.dead: go = e.global_position; break
	if tg == Vector3.INF or p.hp < 45: for a in L.get_children(): if a is Area3D and p.hp < 60 and a.global_position.distance_to(p.global_position) < 14: go = a.global_position
	p.ctl.fire = false; p.ctl.aim = false; p.ctl.use = false
	if foe:
		var c: Vector3 = foe.global_position + Vector3.UP * (foe.d.h * .72 if foe.type != "drone" else 0.0); var d := c - p.cam.global_position; p.yaw = lerp_angle(p.yaw, atan2(-d.x, -d.z), .25); p.pitch = lerpf(p.pitch, asin(d.normalized().y), .25); p.ctl.aim = true; p.ctl.fire = absf(angle_difference(p.yaw, atan2(-d.x, -d.z))) < .06
		if foe is Boss and p.owned > 2 and p.mag[2] + p.res[2] > 0: p.swap(2)
		elif bd < 9 and p.mag[1] + p.res[1] > 0: p.swap(1)
		else: p.swap(0)
		if bd < 13 and bd > 4 and p.grenades > 0 and randf() < dt * .4: p.press("grenade")
		if bd < 2.4: p.press("melee")
	elif p.mag[p.cur] < Player.W[p.cur].mag * .6: p.press("reload")
	var mv := Vector3.ZERO
	if go != Vector3.INF:
		path_t -= dt; if path_t <= 0: path_t = .4; path = NavigationServer3D.map_get_path(L.get_world_3d().navigation_map, p.global_position, go, true)
		for i in range(path.size()): var v := path[i] - p.global_position; v.y = 0; if v.length() > .7: mv = v.normalized(); path = path.slice(i); break
	var boss_up: bool = is_instance_valid(L.boss) and L.boss.active
	if near_term and (p.prompt.get("evidence", false) or tg != Vector3.INF) and (foe == null or boss_up): p.ctl.use = true; mv = Vector3.ZERO; p.ctl.fire = false; p.ctl.aim = false
	elif foe and not (boss_up and L.boss.up): stt -= dt; if stt <= 0: stt = randf_range(.6, 1.6); strafe = -strafe
	if foe and not p.ctl.use and not (boss_up and L.boss.up): var d := (foe.global_position - p.global_position); d.y = 0; mv = d.normalized().cross(Vector3.UP) * strafe + (d.normalized() * .6 if bd > 14 else (-d.normalized() * .5 if bd < 6 else Vector3.ZERO))
	elif foe == null and mv != Vector3.ZERO: p.yaw = lerp_angle(p.yaw, atan2(-mv.x, -mv.z), .15)
	for h in L.get_children():
		if h is Hazard and h.kind in ["spot", "well", "warn"]:
			var away: Vector3 = p.global_position - h.global_position; away.y = 0
			if away.length() < h.radius + .6: var ctr: Vector3 = (L.boss.arena - p.global_position) if is_instance_valid(L.boss) else away; mv = (away.normalized() + ctr.limit_length(1) * .9).normalized(); p.ctl.use = false
	var lv := Basis(Vector3.UP, p.yaw).inverse() * mv; p.ctl.move = Vector2(lv.x, lv.z).limit_length(1); p.ctl.sprint = foe == null
	for h in L.get_children(): if h is Hazard and h.kind != "feedback": var ds: float = h.global_position.distance_to(p.global_position); if (h.kind == "ring" and absf(h.radius * h.t / h.life - h.pd()) < 1.6 and not h.hit) or (h.kind in ["bolt", "shard"] and ds < 3.5 and randf() < .06) or (h.kind == "lob" and h.target.distance_to(p.global_position) < h.radius and h.delay - h.t < .45): p.press("dodge")
