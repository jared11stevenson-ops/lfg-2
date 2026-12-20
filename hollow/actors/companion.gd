class_name Companion
extends Actor
## v0.9 Kindred: a rescued survivor walking a road with the player. Follows at 2-4 m, stays out of the aim line,
## uses its kit by role (see data/companions.json), dodges telegraphs, can be downed and revived.
## Never blocks the player: allies don't collide with the player (layer 2 is not in either mask) and the player's
## shots only test team_enemy. Damage is a support share (tools/playtest.gd reports it; about 15-25%).

const BASE_DMG := 6.5
## Damage follows the player's own pace: a "mult 1" hit is SHARE_K x the player's measured damage per second of
## fighting on this road (with a level-based floor and a prior for the first fights), so the companion stays a
## support share (~15-25% of the party) whether the player is in starter gear or a tier-5 build.
const SHARE_K := 0.45
const LEASH := 13.0
const TELEPORT := 30.0

var sid := ""
var c: Dictionary = {}
var player: Player
var dun = null
var role := ""
var speed := 4.6
var follow := [2.4, 3.6]
var side := 1.0
var cds: Dictionary = {}
var atk_cd := 0.6
var think_t := 0.0
var foes_near: Array = []
var target: Actor = null
var path: Array = []
var path_t := 0.0
var dodge_t := 0.0
var dodge_cd := 0.0
var dodge_dir := Vector3.ZERO
var downed := false
var gone := false          # bled out: out for the rest of the road
var down_t := 0.0
var revive_p := 0.0
var road_over := false
var dr_t := 0.0
var dr := 0.0
var hots: Array = []       # [{target, per_s, t}]
var posts: Array = []      # lookout / broth nodes {node, kind, t, r}
var fight_t := 0.0         # seconds the party has been fighting (for "a fight is done")
var calm_t := 0.0
var _beam: Node3D = null
var _down_fx: Node3D = null
var _vis_t := 0.0
var _said_low := 0.0
var _reveal_done := false
var stuck_t := 0.0
var last_pos := Vector3.ZERO
var used := {}             # ability id -> times used (tests / playtest)
var dmg_done := 0.0
var _start_t := 2.0
var _pd_last := 0.0        # player damage total at the last look
var fight_dmg := 0.0       # player damage dealt while fighting this road
var fight_time := 0.0      # seconds of fighting this road
var _timers: Array = []    # [seconds left, Callable]: delayed effects die with the companion (no freed lambda captures)

func setup(id: String, p: Player, d) -> void:
	sid = id
	c = Kindred.comp(id)
	player = p
	dun = d
	team = "player"
	role = str(c.get("role", "support"))
	level = p.level if p else 1
	speed = float(c.get("speed", 4.6))
	follow = c.get("follow", [2.4, 3.6])
	side = 1.0 if randf() < 0.5 else -1.0
	var r = Kindred.rank(id)
	max_hp = (85.0 + 15.0 * level) * float(c.get("hp", 1.0)) * (1.0 + 0.06 * (r - 1))
	hp = max_hp
	armor = (6.0 + 3.0 * level) * float(c.get("armor", 1.0))
	for t in ["fire", "light", "holy", "void"]: res[t] = 15.0 + 2.0 * r
	radius = 0.45
	tags = ["companion", "ally"]
	_ready_actor()
	add_to_group("companions")
	add_to_group("allies")
	rig = Models.build(model_def())
	add_child(rig)
	var cs = CollisionShape3D.new()
	var cap = CapsuleShape3D.new(); cap.radius = 0.4; cap.height = 1.8
	cs.shape = cap; cs.position.y = 0.9
	add_child(cs)
	if dun and dun.has_method("_collide_with_props"): dun._collide_with_props(self)
	var start = p.global_position + Vector3(-1.8 * side, 0, 1.6) if p else Vector3.ZERO
	if dun and dun.has_method("clamp_to_floor"): start = dun.clamp_to_floor(start)
	global_position = start
	last_pos = start
	for a in Kindred.kit(id): cds[a.id] = 0.5 + randf() * 1.5
	if c.has("ultimate"): cds[c.ultimate.id] = 8.0

## Road gear model from kinart (npc_<sid>_road, rank 5 adds the cosmetic variant), falling back to the refuge model.
func model_def() -> Dictionary:
	var sv: Dictionary = Data.survivors.get(sid, {})
	var d = {"rig": "humanoid", "scale": 1.0, "skin": "#c8a888", "cloth": str(sv.get("color", "#777777")), "hair": "#3a2a1a", "eyes": "#201010"}
	for mid in (["npc_%s_road5" % sid] if Kindred.rank(sid) >= 5 else []) + ["npc_%s_road" % sid, "npc_%s" % sid]:
		if Models.model_scene(mid) != null:
			d["id"] = mid
			break
	return d

# ------------------------------------------------------------------ helpers
func unit() -> float:
	var floor_u = BASE_DMG * Data.dmg_scale(level)
	# prior: ten seconds of fighting at a modest pace, so the first pack isn't measured off nothing
	var pdps = (fight_dmg + floor_u * 6.0 * 10.0) / (fight_time + 10.0)
	return maxf(floor_u, pdps * SHARE_K)

func dmg(mult: float) -> float:
	return unit() * mult * Kindred.power(sid) * float(c.get("dmg_k", 1.0))

func make_hit(mult: float, type: String = "", status: Dictionary = {}, stun: float = 0.0) -> Dictionary:
	if type == "": type = str(c.get("dmg_type", "phys"))
	return {"dmg": {type: dmg(mult)}, "src": self, "status": status, "tags": ["companion"], "stun": stun, "crit": false}

func hit_foe(f: Actor, mult: float, type: String = "", status: Dictionary = {}, stun: float = 0.0, knock: float = 0.0) -> float:
	if f == null or not is_instance_valid(f) or not f.alive: return 0.0
	var h = make_hit(mult, type, status, stun)
	if knock > 0.0: h["knock"] = flat_dir(global_position, f.global_position) * knock
	var d = f.take_hit(h)
	dmg_done += d
	Kindred.run["dmg"] = float(Kindred.run.get("dmg", 0.0)) + d
	return d

func enemies() -> Array:
	return get_tree().get_nodes_in_group("team_enemy").filter(func(e): return e is Actor and e.alive and not (e is Enemy and (e.disguised or e.burrowed or e.submerged)))

func foes_within(pos: Vector3, r: float) -> Array:
	var out: Array = []
	for e in foes_near:
		if is_instance_valid(e) and e.alive and flat_dist(e.global_position, pos) <= r + e.radius * 0.6: out.append(e)
	return out

func is_anomaly(e) -> bool:
	return e is Enemy and str(e.def.get("family", "")) == "anomaly"

func is_undead(e) -> bool:
	return e is Enemy and (str(e.def.get("family", "")) in Kindred.UNDEAD_FAMILIES or "undead" in e.tags)

func is_big(e) -> bool:
	return e is Boss or e.is_boss or "elite" in e.tags or "boss_like" in e.tags

func p_frac() -> float:
	return player.hp / maxf(1.0, player.max_hp) if player and is_instance_valid(player) else 1.0

func ab_ready(aid: String) -> bool:
	return cds.get(aid, 99.0) <= 0.0

func spend(a: Dictionary) -> void:
	cds[a.id] = float(a.get("cd", 10.0)) * Kindred.cd_mult(sid)
	used[a.id] = int(used.get(a.id, 0)) + 1
	Kindred.sfx("kin_%s_grunt" % sid, global_position, "")
	if str(a.get("sfx", "")) != "": Kindred.sfx(str(a.sfx), global_position, "")

func P(a: Dictionary, key: String, d: float = 0.0) -> float:
	return Kindred.param(sid, str(a.id), key, d)

## Densest cluster within range: [centre, count].
func cluster(rng_: float, r: float, around: Vector3) -> Array:
	var best = Vector3.ZERO; var bn := 0
	for e in foes_near:
		if flat_dist(e.global_position, around) > rng_: continue
		var n = foes_within(e.global_position, r).size()
		if n > bn: bn = n; best = e.global_position
	return [best, bn]

func strongest(rng_: float, big_only: bool = false) -> Actor:
	var best: Actor = null; var bs := -1.0
	for e in foes_near:
		if flat_dist(e.global_position, global_position) > rng_: continue
		var s: float = e.max_hp * (4.0 if is_big(e) else 1.0)
		if big_only and not is_big(e): continue
		if s > bs: bs = s; best = e
	return best

func nearest_to(pos: Vector3, rng_: float) -> Actor:
	var best: Actor = null; var bd := rng_
	for e in foes_near:
		var d = flat_dist(e.global_position, pos)
		if d < bd: bd = d; best = e
	return best

# ------------------------------------------------------------------ main loop
func _physics_process(dt: float) -> void:
	if road_over or player == null or not is_instance_valid(player): return
	_tick_timers(dt)
	if gone: return
	if _start_t > 0.0:
		_start_t -= dt
		if _start_t <= 0.0: Kindred.banter(sid, "start", true)
	if downed:
		_downed_tick(dt); return
	if not player.alive:
		move_with(Vector3.ZERO, 0.0, dt); rig.tick(dt, 0.0); return
	tick_status(dt)
	invuln = maxf(0.0, invuln - dt)
	for k in cds: cds[k] = maxf(0.0, cds[k] - dt)
	atk_cd = maxf(0.0, atk_cd - dt)
	dodge_cd = maxf(0.0, dodge_cd - dt)
	dr_t = maxf(0.0, dr_t - dt)
	_tick_hots(dt)
	_tick_posts(dt)
	think_t -= dt
	if think_t <= 0.0:
		think_t = 0.2
		_perceive()
		if can_act() and dodge_t <= 0.0: _abilities()
		_moods()
	if dodge_t > 0.0:
		dodge_t -= dt
		move_with(dodge_dir, 10.0, dt)
		rig.tick(dt, 0.0)
		return
	if not can_act():
		move_with(Vector3.ZERO, 0.0, dt); rig.tick(dt, 0.0); return
	_move(dt)
	_attack()

func _perceive() -> void:
	foes_near = []
	var pp = player.global_position
	for e in enemies():
		if flat_dist(e.global_position, pp) < 22.0 or flat_dist(e.global_position, global_position) < 14.0:
			if e is Enemy and e.team == "enemy" and not e.aware and flat_dist(e.global_position, pp) > 9.0: continue
			if e is Boss and not e.active: continue
			foes_near.append(e)
	# fights end -> Ambrose tops up a flask; boss banter; extraction banter
	var pd = float(player.dmg_dealt_total)
	if foes_near.size() > 0:
		fight_t += 0.2; calm_t = 0.0
		fight_time += 0.2
		fight_dmg += maxf(0.0, pd - _pd_last)
	else:
		calm_t += 0.2
		if fight_t > 4.0 and calm_t >= 1.6:
			_fight_done()
			fight_t = 0.0
	_pd_last = pd
	_dodge_check()
	# pick an attack target: what the player is fighting, else what hits us
	target = null
	if role in ["bruiser", "builder", "support"]:
		# step in on what's coming at the player (ranged players fight further out, so look further)
		var t = nearest_to(pp, 10.0)
		if t == null: t = nearest_to(global_position, 3.0)
		target = t
	elif role != "logistics":
		var at = player.get("assist_target")
		if at and is_instance_valid(at) and at.alive and flat_dist(at.global_position, global_position) < float(c.attack.get("range", 10.0)) + 2.0: target = at
		else: target = nearest_to(pp, 14.0)

func _moods() -> void:
	var now = Time.get_ticks_msec() * 0.001
	if p_frac() < 0.3 and now - _said_low > 30.0:
		_said_low = now
		Kindred.banter(sid, "low")
	if dun and dun.boss and is_instance_valid(dun.boss) and dun.boss.active and not Kindred.run.get("boss_seen", false):
		Kindred.run["boss_seen"] = true
		Kindred.banter(sid, "boss", true)
	if dun and dun.extract_t >= 0.0 and not Kindred.run.get("extract_said", false):
		Kindred.run["extract_said"] = true
		Kindred.banter(sid, "extract", true)

func _fight_done() -> void:
	var n = int(c.get("passive", {}).get("flask", 0))
	if n <= 0 or player == null: return
	if player.flask_charges < player.flask_max:
		player.flask_charges = mini(player.flask_max, player.flask_charges + n)
		Game.msg("%s tops up your flask." % Kindred.short_name(sid), Kindred.color(sid).lerp(UiTheme.BONE, 0.4))
	elif player.spirit_charges < player.spirit_max:
		player.spirit_charges = mini(player.spirit_max, player.spirit_charges + n)
	used["seconds"] = int(used.get("seconds", 0)) + 1

# ------------------------------------------------------------------ movement
## Where to stand: behind and to one side of the player, out of the aim line; melee roles step in on what threatens
## the player; ranged roles keep their distance from the nearest foe; Marta stays well back.
func _goal() -> Vector3:
	var pp = player.global_position
	var aim: Vector3 = player.aim_dir; aim.y = 0
	if aim.length() < 0.1: aim = Vector3.FORWARD
	aim = aim.normalized()
	var right = aim.cross(Vector3.UP)
	# keep to the side we're already on (no crossing in front of the player)
	var rel = global_position - pp
	if rel.length() > 0.5:
		var s = signf(rel.dot(right))
		if s != 0.0: side = s
	var fd: float = lerpf(float(follow[0]), float(follow[1]), 0.5)
	var home = pp - aim * fd * 0.15 + right * side * fd * 0.85   # beside, a half step back: in view, out of the line
	match role:
		"bruiser", "builder", "support":
			if target and is_instance_valid(target) and flat_dist(target.global_position, pp) < 10.5:
				var rr = float(c.attack.get("range", 2.2)) * 0.8
				var tp = target.global_position + flat_dir(target.global_position, global_position) * rr
				if flat_dist(tp, pp) < 12.0: return tp
		"ranged", "curser", "anomaly", "healer":
			var ne = nearest_to(global_position, 9.0)
			if ne:
				var away = flat_dir(ne.global_position, global_position)
				var want = global_position + away * 3.0
				if flat_dist(want, pp) < LEASH - 3.0: home = home.lerp(want, 0.6)
		"logistics":
			home = pp - aim * (fd + 1.5) + right * side * 1.5
			var ne2 = nearest_to(global_position, 5.0)
			if ne2: home = home + flat_dir(ne2.global_position, global_position) * 3.0
	return home

func _move(dt: float) -> void:
	var pp = player.global_position
	var dp = flat_dist(global_position, pp)
	if dp > TELEPORT:
		_teleport_near_player(); return
	var goal = _goal()
	if dun and dun.has_method("clamp_to_floor"): goal = dun.clamp_to_floor(goal)
	var d = flat_dist(global_position, goal)
	# keep pace with the player (they never wait for us): their speed, faster when falling behind
	var spd = maxf(speed, player.move_speed) * slow_mult() * (1.6 if dp > LEASH else (1.3 if dp > 6.0 else 1.0))
	var dir = Vector3.ZERO
	if d > 0.6:
		dir = _steer(goal, dt)
	# out of the aim line: if we're in front of the player inside their aim cone, slide sideways
	var aim: Vector3 = player.aim_dir; aim.y = 0
	# melee roles closing on a foe are let through (the player's shots and swings pass through allies anyway);
	# everyone else slides out of the aim line
	var engaging = role in ["bruiser", "builder", "support"] and target != null and is_instance_valid(target) and flat_dist(goal, target.global_position) < 3.0
	if aim.length() > 0.1 and not engaging:
		var to_me = global_position - pp; to_me.y = 0
		var dist = to_me.length()
		if dist > 0.3 and dist < 18.0 and aim.normalized().dot(to_me / dist) > cos(deg_to_rad(22.0)):
			var lat = aim.normalized().cross(Vector3.UP) * side
			dir = (dir * 0.4 + lat).normalized()
			spd = maxf(spd, speed * 1.1)
	if is_rooted(): spd = 0.0
	move_with(dir, spd, dt)
	var v = Vector2(velocity.x, velocity.z).length()
	rig.tick(dt, v, speed)
	var face_d = dir if dir.length() > 0.1 else Vector3.ZERO
	if target and is_instance_valid(target) and flat_dist(target.global_position, global_position) < float(c.attack.get("range", 2.0)) + 3.0:
		face_d = flat_dir(global_position, target.global_position)
	elif face_d == Vector3.ZERO and dp > 1.0:
		face_d = flat_dir(global_position, pp + player.aim_dir * 6.0)
	if face_d.length() > 0.1:
		rig.rotation.y = lerp_angle(rig.rotation.y, atan2(-face_d.x, -face_d.z), clampf(10.0 * dt, 0, 1))
	# stuck: hop to the player's side
	stuck_t += dt
	if stuck_t > 2.5:
		stuck_t = 0.0
		if global_position.distance_to(last_pos) < 0.4 and d > 3.0: _teleport_near_player()
		last_pos = global_position

func _steer(pos: Vector3, dt: float) -> Vector3:
	path_t -= dt
	if dun and dun.has_method("find_path"):
		if path_t <= 0.0:
			path_t = 0.45
			var space = get_world_3d().direct_space_state
			var q = PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.6, 0), pos + Vector3(0, 0.6, 0), 1 | 16)
			q.exclude = [get_rid()]
			path = [] if space.intersect_ray(q).is_empty() else dun.find_path(global_position, pos)
		while not path.is_empty() and flat_dist(global_position, path[0]) < 1.0: path.pop_front()
		if not path.is_empty(): return flat_dir(global_position, path[0])
	return flat_dir(global_position, pos)

func _teleport_near_player() -> void:
	var aim: Vector3 = player.aim_dir; aim.y = 0
	if aim.length() < 0.1: aim = Vector3.FORWARD
	var p = player.global_position - aim.normalized() * 2.5 + aim.normalized().cross(Vector3.UP) * side * 1.5
	if dun and dun.has_method("clamp_to_floor"): p = dun.clamp_to_floor(p)
	global_position = p
	path = []
	Fx.dust(global_position, 6, 0.6)

func _dodge_check() -> void:
	if dodge_cd > 0.0 or dodge_t > 0.0: return
	var threat := Vector3.ZERO
	var found := false
	for z in get_tree().get_nodes_in_group("zones"):
		if not (z is Zone) or z.team != "enemy" or z.mode != "delayed": continue
		var dz = flat_dist(z.global_position, global_position)
		if dz < z.radius + 0.6:
			threat = z.global_position; found = true; break
	if not found:
		for e in foes_near:
			if e is Enemy and e.state == "windup" and e.target == self and flat_dist(e.global_position, global_position) < 4.0:
				threat = e.global_position; found = true; break
	if not found: return
	var away = flat_dir(threat, global_position)
	var lat = away.cross(Vector3.UP) * side
	dodge_dir = (away + lat * 0.6).normalized()
	dodge_t = 0.3
	dodge_cd = 2.2
	invuln = maxf(invuln, 0.3)
	rig.roll(0.3)
	used["dodge"] = int(used.get("dodge", 0)) + 1

# ------------------------------------------------------------------ attacks
func _attack() -> void:
	var at: Dictionary = c.get("attack", {})
	if str(at.get("kind", "none")) == "none" or atk_cd > 0.0 or target == null or not is_instance_valid(target) or not target.alive: return
	var d = flat_dist(global_position, target.global_position)
	var rng_: float = float(at.get("range", 2.0))
	if d > rng_ + target.radius: return
	atk_cd = float(at.get("rate", 1.4)) * randf_range(0.9, 1.15)
	used["attack"] = int(used.get("attack", 0)) + 1
	rig.play(str(at.get("anim", "swing")), 0.35)
	if str(at.kind) == "melee":
		hit_foe(target, float(at.get("mult", 1.0)), "", {}, 0.0, 1.0)
		Kindred.sfx(str(at.get("sfx", "")), global_position, "swing")
	else:
		var col = Color.html(str(at.get("proj_color", "#ffffff")))
		var pr = Projectile.new()
		pr.speed = 24.0; pr.life = 1.2; pr.team = "player"; pr.src = self; pr.homing = 3.0
		var m: float = float(at.get("mult", 0.5))
		var me = self
		pr.deliver = func(t): if is_instance_valid(me): me.hit_foe(t, m)
		var from = global_position + Vector3(0, 1.3, 0)
		pr.setup(from, (target.global_position + Vector3(0, 1.0, 0)) - from, col, 0.08)
		Kindred.sfx(str(at.get("sfx", "")), global_position, "shot")

# ------------------------------------------------------------------ abilities
func _abilities() -> void:
	for a in Kindred.kit(sid):
		if not ab_ready(a.id): continue
		if _try(a): spend(a); return

func _try(a: Dictionary) -> bool:
	var pp = player.global_position
	var me = global_position
	match str(a.kind):
		"cleave":
			var t = target if target and is_instance_valid(target) and flat_dist(target.global_position, me) < P(a, "radius") else null
			if t == null: return false
			var dir = flat_dir(me, t.global_position)
			rig.play("slam", 0.45)
			for f in foes_within(me, P(a, "radius")):
				if flat_dir(me, f.global_position).dot(dir) > cos(deg_to_rad(P(a, "arc", 140.0) * 0.5)) or flat_dist(me, f.global_position) < 1.2:
					hit_foe(f, P(a, "mult"), "", {}, P(a, "stun"), 2.0)
			if not Kindred.fx("kin_hammer_crack", [me + dir * 1.4, dir, P(a, "radius")]):
				Fx.ring(me + dir * 1.4, P(a, "radius") * 0.7, Color(1, 0.7, 0.4), 0.35); Fx.dust(me + dir * 1.4, 8, 1.2)
			Fx.shake(0.12)
			return true
		"slam":
			var fs = foes_within(me, P(a, "radius"))
			if fs.size() < 3 and not fs.any(func(f): return is_big(f)): return false
			rig.play("slam", 0.5)
			for f in fs: hit_foe(f, P(a, "mult"), "", {}, P(a, "stun"), 4.0)
			if not Kindred.fx("kin_hammer_crack", [me, Vector3.FORWARD, P(a, "radius")]): Fx.ring(me, P(a, "radius"), Color(1, 0.6, 0.3), 0.5)
			Fx.shake(0.3)
			return true
		"taunt":
			var near_p = foes_within(pp, 6.0)
			if near_p.size() < 2 and not (p_frac() < 0.5 and near_p.size() >= 1): return false
			var dur = P(a, "dur")
			for f in foes_within(me, P(a, "radius")):
				if f is Enemy: f.taunt(self, dur * (0.5 if is_big(f) else 1.0))
			dr = P(a, "dr"); dr_t = dur
			rig.play("cast", 0.4)
			if not Kindred.fx("kin_shield_wall", [self, dur]): Fx.ring(me, 2.0, Color(0.85, 0.65, 0.35), 0.5)
			return true
		"temper":
			if player.has_buff("temper"): return false
			var big = foes_near.any(func(f): return is_big(f) and flat_dist(f.global_position, pp) < 9.0)
			if not big and foes_within(pp, 6.0).size() < 3: return false
			player.add_buff("temper", P(a, "dur"), [["crit.chance", "add", 100.0]], [], Color(1.0, 0.6, 0.25))
			player.set_meta("temper_hits", int(P(a, "hits", 3)))
			if not Kindred.fx("kin_temper", [player]): Fx.burst(pp + Vector3(0, 1.2, 0), Color(1, 0.6, 0.2), 14, 4, 0.4)
			Game.msg("%s tempers your weapon: your next %d hits are critical." % [Kindred.short_name(sid), int(P(a, "hits", 3))], Color(1, 0.75, 0.4))
			return true
		"heal_hot":
			var tg: Actor = null
			if p_frac() < P(a, "below", 0.6): tg = player
			elif hp / max_hp < 0.4: tg = self
			if tg == null or _has_hot(tg): return false
			hots.append({"target": tg, "per_s": tg.max_hp * P(a, "heal") / P(a, "dur", 5.0), "t": P(a, "dur", 5.0)})
			rig.play("shoot", 0.3)
			if not Kindred.fx("kin_bandage", [me + Vector3(0, 1.3, 0), tg.global_position + Vector3(0, 1.2, 0)]):
				Fx.beam(me + Vector3(0, 1.3, 0), tg.global_position + Vector3(0, 1.2, 0), Color(0.95, 0.95, 0.9), 0.25, 0.06)
				Fx.burst(tg.global_position + Vector3(0, 1.2, 0), Color(0.9, 1.0, 0.9), 10, 2.0, 0.5)
			return true
		"cleanse":
			var bad := false
			for s in Kindred.BAD_STATUS: if player.statuses.has(s): bad = true
			if not bad and not (p_frac() < 0.5 and foes_near.size() >= 3): return false
			for s in Kindred.BAD_STATUS: player.clear_status(s)
			player.add_buff("salts", P(a, "dur"), [["move", "inc", P(a, "move")], ["aspd", "inc", P(a, "aspd")]], [], Color(0.75, 1.0, 0.8))
			if not Kindred.fx("kin_salts", [player]): Fx.burst(pp + Vector3(0, 1.6, 0), Color(0.8, 1.0, 0.85), 12, 2.5, 0.4)
			return true
		"heal_zone":
			if not (p_frac() < P(a, "below", 0.45) or (dun and dun.boss and is_instance_valid(dun.boss) and dun.boss.active and p_frac() < 0.75)): return false
			var z = Zone.new()
			z.mode = "heal"; z.team = "player"; z.radius = P(a, "radius"); z.dur = P(a, "dur"); z.heal_pct = P(a, "heal") * Kindred.power(sid); z.color = Color(1.0, 0.95, 0.75); z.src = self
			z.start(pp)
			var n = Kindred.fx("kin_triage", [pp, P(a, "radius"), P(a, "dur")])
			if n is Node3D: _free_later(n, P(a, "dur") + 0.3)
			return true
		"big_heal":
			if p_frac() >= P(a, "below", 0.25): return false
			player.heal(player.max_hp * P(a, "heal"))
			player.add_buff("sutures", P(a, "dur"), [["dmg.taken", "more", -100.0 * P(a, "dr")]], [], Color(1, 0.95, 0.8))
			Fx.ring(pp, 2.5, Color(1, 0.95, 0.8), 0.5)
			return true
		"wall":
			var cl = cluster(16.0, 4.0, pp)
			if cl[1] < 3: return false
			var cpos: Vector3 = cl[0]
			var dce = flat_dist(cpos, pp)
			if dce < 5.5 or foes_within(pp, 3.5).size() > 0: return false
			_barricade(pp + flat_dir(pp, cpos) * minf(4.0, dce * 0.45), flat_dir(pp, cpos), P(a, "width", 4.4), P(a, "dur", 9.0), str(a.get("prop", "")))
			return true
		"trap":
			var ne = nearest_to(pp, 13.0)
			if ne == null or flat_dist(ne.global_position, pp) < 4.0: return false
			var tp = ne.global_position.lerp(pp, 0.4)
			if dun and dun.has_method("clamp_to_floor"): tp = dun.clamp_to_floor(tp)
			var z = Zone.new()
			z.mode = "trap"; z.team = "player"; z.radius = P(a, "radius"); z.triggers = int(P(a, "triggers", 3)); z.color = Color(0.75, 0.6, 0.4); z.src = self
			var m = P(a, "mult"); var bd = P(a, "bind", 1.0); var me2 = self
			z.deliver = func(t):
				if is_instance_valid(me2): me2.hit_foe(t, m, "phys", {"bleed": [1.0, 4.0]})
				if t.alive:
					if Enemy.root_ok(t): Enemy.root(t, bd, null)
			z.on_fire = func(p_): Kindred.fx("kin_spike_trap", [p_])
			z.start(tp)
			_prop_at(str(a.get("prop", "")), tp, 0.0, z)
			return true
		"post":
			if posts.any(func(x): return x.kind == "post"): return false
			if foes_near.size() == 0 and player.velocity.length() > 1.0: return false
			var pos = me
			var nd = Node3D.new(); dun.add_child(nd); nd.global_position = pos
			if not _prop_at(str(a.get("prop", "")), pos, 0.0, nd):
				Models.part(nd, "box", Vector3(0.18, 3.0, 0.18), Vector3(0, 1.5, 0), Color(0.35, 0.25, 0.16), {})
				Models.part(nd, "sphere", Vector3(0.2, 0.2, 0.2), Vector3(0.3, 2.8, 0), Color(1.0, 0.8, 0.45), {"emit": 4.0, "noshadow": true})
			var l = Fx.fx_light(nd, Color(1.0, 0.8, 0.5), 1.2, P(a, "radius") * 1.2)
			if l: l.position.y = 2.8
			Kindred.fx("kin_lookout", [pos])
			posts.append({"node": nd, "kind": "post", "t": P(a, "dur"), "r": P(a, "radius"), "a": a})
			return true
		"hex":
			var t = strongest(P(a, "range"), false)
			if t == null or (not is_big(t) and foes_near.size() < 3) or t.statuses.has("marked"): return false
			t.apply_status("marked", P(a, "dur"))
			rig.play("cast", 0.35)
			var n = Kindred.fx("kin_hex", [t, P(a, "dur")])
			if not n: Fx.burst(t.global_position + Vector3(0, 2.2, 0), Color(0.7, 0.4, 1.0), 12, 2, 0.6)
			return true
		"salt":
			var cl = cluster(10.0, P(a, "radius"), pp)
			if cl[1] < 3: return false
			var z = Zone.new()
			z.mode = "tick"; z.team = "player"; z.radius = P(a, "radius"); z.dur = P(a, "dur"); z.tick = 0.5; z.slow = 1.0; z.color = Color(0.95, 0.95, 0.9); z.src = self
			var m = P(a, "mult"); var me2 = self
			z.deliver = func(t): if is_instance_valid(me2) and me2.is_undead(t): me2.hit_foe(t, m, "holy")
			z.start(cl[0])
			var n = Kindred.fx("kin_salt_circle", [cl[0], P(a, "radius"), P(a, "dur")])
			if n is Node3D: _free_later(n, P(a, "dur") + 0.3)
			rig.play("cast", 0.35)
			return true
		"fear":
			var t: Actor = null
			for f in foes_near:
				if "elite" in f.tags and not f.is_boss and flat_dist(f.global_position, pp) < 7.0 and flat_dist(f.global_position, me) < P(a, "range"): t = f; break
			if t == null: return false
			t.apply_status("fear", P(a, "dur"))
			if not Kindred.fx("kin_whisper", [me + Vector3(0, 1.6, 0), t]): Fx.beam(me + Vector3(0, 1.6, 0), t.global_position + Vector3(0, 1.6, 0), Color(0.5, 0.3, 0.7), 0.4, 0.05)
			rig.play("cast", 0.35)
			return true
		"unname":
			var t: Actor = null
			for f in foes_near:
				if "elite" in f.tags and not f.is_boss: t = f; break
			if t == null: return false
			t.take_hit({"dmg": {"void": t.max_hp * P(a, "pct")}, "src": self, "tags": ["companion"]})
			for f in foes_within(t.global_position, P(a, "radius")): f.apply_status("fear", P(a, "fear"))
			Kindred.fx("kin_whisper", [me + Vector3(0, 1.6, 0), t])
			Fx.ring(t.global_position, P(a, "radius"), Color(0.6, 0.3, 0.9), 0.6)
			return true
		"stun_ring":
			var fs = foes_within(me, P(a, "radius"))
			if not fs.any(func(f): return is_anomaly(f)) and fs.size() < 3: return false
			for f in fs:
				hit_foe(f, P(a, "mult"), "light", {}, 0.0)
				f.apply_status("stun", P(a, "stun_anom") if is_anomaly(f) else P(a, "stun"))
			if not Kindred.fx("kin_tuning_ring", [me, P(a, "radius")]): Fx.ring(me, P(a, "radius"), Color(0.5, 0.9, 1.0), 0.5)
			rig.play("cast", 0.35)
			return true
		"reveal":
			if _reveal_done: return false
			_reveal_done = true
			if dun and dun.has_method("reveal_all"): dun.reveal_all()
			Kindred.fx("kin_field_notes", [me])
			Game.msg("%s reads the road from his notes. The map is drawn." % Kindred.short_name(sid), Kindred.color(sid).lightened(0.3))
			return true
		"capture":
			var t: Actor = null
			for f in foes_near:
				if f.is_boss or "elite" in f.tags or not (f is Enemy) or flat_dist(f.global_position, me) > P(a, "range"): continue
				var fr = f.hp / maxf(1.0, f.max_hp)
				if (is_anomaly(f) and fr < P(a, "below", 0.4)) or (fr < 0.25 and f.max_hp < player.max_hp): t = f; break
			if t == null: return false
			var tpos = t.global_position
			if not Kindred.fx("kin_jar", [me + Vector3(0, 1.0, 0), tpos]): Fx.burst(tpos + Vector3(0, 1, 0), Color(0.7, 1.0, 0.8), 16, 3, 0.5)
			t.take_hit({"dmg": {"void": t.hp + t.max_hp + 10.0}, "src": self, "tags": ["companion"]})
			Loot.drop(tpos, "mat", ["residue", int(P(a, "mats", 2))])
			Game.msg("Bottled.", Kindred.color(sid).lightened(0.3))
			return true
		"observe":
			var fs = foes_within(me, P(a, "radius")).filter(func(f): return is_anomaly(f))
			if fs.size() < 2: return false
			for f in fs: f.apply_status("stun", P(a, "dur")); f.apply_status("marked", P(a, "dur") + 2.0)
			Kindred.fx("kin_tuning_ring", [me, P(a, "radius") * 0.5])
			return true
		"smack":
			if target == null or not is_instance_valid(target) or flat_dist(target.global_position, me) > float(c.attack.get("range", 2.1)) + 0.4: return false
			rig.play("swing", 0.3)
			hit_foe(target, P(a, "mult"), "phys", {}, P(a, "stun"), 2.5)
			Fx.burst(target.global_position + Vector3(0, 1.4, 0), Color(1, 0.95, 0.7), 8, 3, 0.3)
			return true
		"pie":
			if p_frac() >= P(a, "below", 0.75): return false
			var r = P(a, "radius")
			for al in get_tree().get_nodes_in_group("team_player"):
				if al is Actor and al.alive and flat_dist(al.global_position, pp) <= r: al.heal(al.max_hp * P(a, "heal") * Kindred.power(sid))
			for f in foes_within(pp, r): hit_foe(f, P(a, "mult"), "fire")
			rig.play("shoot", 0.3)
			if not Kindred.fx("kin_pie", [me + Vector3(0, 1.4, 0), pp, r]): Fx.burst(pp + Vector3(0, 0.8, 0), Color(1.0, 0.8, 0.5), 18, 4, 0.5); Fx.ring(pp, r, Color(1, 0.8, 0.5), 0.4)
			return true
		"broth":
			if player.spirit >= player.max_spirit * P(a, "below", 0.55) or posts.any(func(x): return x.kind == "broth"): return false
			var nd = Node3D.new(); dun.add_child(nd); nd.global_position = me
			var n = Kindred.fx("kin_broth", [me, P(a, "radius"), P(a, "dur")])
			if not (n is Node3D):
				Models.part(nd, "sphere", Vector3(0.35, 0.28, 0.35), Vector3(0, 0.25, 0), Color(0.25, 0.22, 0.2), {})
				Fx.ring(me, P(a, "radius"), Color(0.7, 0.85, 1.0), 0.6)
			else: _free_later(n, P(a, "dur") + 0.3)
			posts.append({"node": nd, "kind": "broth", "t": P(a, "dur"), "r": P(a, "radius"), "a": a})
			return true
		"feast":
			if p_frac() >= P(a, "below", 0.4): return false
			player.heal(player.max_hp * P(a, "heal"))
			player.flask_charges = mini(player.flask_max, player.flask_charges + 1)
			player.spirit_charges = mini(player.spirit_max, player.spirit_charges + 1)
			Kindred.fx("kin_pie", [me + Vector3(0, 1.4, 0), pp, 3.0])
			Game.msg("%s lays out a feast on the road." % Kindred.short_name(sid), Kindred.color(sid).lightened(0.3))
			return true
		"volley":
			var cl = cluster(P(a, "range"), P(a, "radius"), me)
			if cl[1] < 3: return false
			var cpos: Vector3 = cl[0]
			rig.play("shoot", 0.4)
			if not Kindred.fx("kin_volley", [me + Vector3(0, 1.5, 0), cpos, P(a, "radius"), int(P(a, "count", 5))]): Fx.fan_trail(me + Vector3(0, 1.4, 0), flat_dir(me, cpos), 20.0, 5, Color(0.9, 0.85, 0.7), flat_dist(me, cpos))
			var n = int(P(a, "count", 5)); var m = P(a, "mult"); var r = P(a, "radius")
			later(0.45, func():
				var fs = foes_within(cpos, r)
				for i in n:
					if fs.is_empty(): break
					hit_foe(fs[i % fs.size()], m)
				Fx.dust(cpos, 8, r * 0.6))
			return true
		"snare":
			var t = nearest_to(pp, 4.5)
			if t == null:
				for f in foes_near:
					if f is Enemy and f.eff_speed() > 5.5 and flat_dist(f.global_position, pp) < 9.0: t = f; break
			if t == null or t.is_boss or t.statuses.has("bind") or not Enemy.root_ok(t) or flat_dist(t.global_position, me) > P(a, "range"): return false
			hit_foe(t, P(a, "mult"))
			if Enemy.root_ok(t): Enemy.root(t, P(a, "dur"), null)
			rig.play("shoot", 0.3)
			if not Kindred.fx("kin_snare", [t.global_position]): Fx.ring(t.global_position, 0.9, Color(0.85, 0.8, 0.6), 0.4)
			return true
		"mark":
			var t = strongest(P(a, "range"), true)
			if t == null or t.statuses.has("marked"): return false
			t.apply_status("marked", P(a, "dur"))
			rig.play("shoot", 0.3)
			if not Kindred.fx("kin_mark", [t, P(a, "dur")]): Fx.burst(t.global_position + Vector3(0, 2.4, 0), Color(1, 0.8, 0.3), 10, 2, 0.6)
			Game.msg("%s marks %s." % [Kindred.short_name(sid), str(t.get("name_str")) if t.get("name_str") else "it"], Kindred.color(sid).lightened(0.3))
			return true
		"rain":
			var cl = cluster(15.0, P(a, "radius"), me)
			if cl[1] < 4: return false
			var z = Zone.new()
			z.mode = "tick"; z.team = "player"; z.radius = P(a, "radius"); z.dur = P(a, "dur"); z.tick = 0.5; z.color = Color(0.9, 0.85, 0.7); z.src = self
			var m = P(a, "mult"); var me2 = self
			z.deliver = func(t): if is_instance_valid(me2): me2.hit_foe(t, m)
			z.start(cl[0])
			Kindred.fx("kin_volley", [me + Vector3(0, 1.5, 0), cl[0], P(a, "radius"), 12])
			return true
		"ring":
			var fs = foes_within(pp, P(a, "radius"))
			if fs.size() < 3: return false
			for f in fs:
				hit_foe(f, P(a, "mult"), "phys", {}, 0.0, 0.0)
				f.knock += flat_dir(pp, f.global_position) * 10.0
				if Enemy.root_ok(f): Enemy.root(f, P(a, "bind"), null)
			Kindred.fx("kin_barricade", [pp, 0.0, P(a, "radius") * 2.0])
			Fx.ring(pp, P(a, "radius"), Color(0.75, 0.6, 0.4), 0.5)
			return true
		"shotgun":
			if Kindred.run.get("shotgun", false) or p_frac() >= P(a, "below", 0.2): return false
			var t = nearest_to(pp, 8.0)
			if t == null: return false
			Kindred.run["shotgun"] = true
			var dir = flat_dir(me, t.global_position)
			rig.play("shoot", 0.3)
			for f in foes_within(me, P(a, "range")):
				if flat_dir(me, f.global_position).dot(dir) > cos(deg_to_rad(P(a, "arc", 70.0) * 0.5)):
					hit_foe(f, P(a, "mult"), "phys", {}, 0.8, 12.0)
			Fx.fan_trail(me + Vector3(0, 1.2, 0), dir, 50.0, 7, Color(1, 0.8, 0.5), P(a, "range"))
			Fx.light_flash(me + Vector3(0, 1.2, 0), Color(1, 0.8, 0.5), 4.0, 8.0, 0.15)
			Fx.shake(0.35)
			Kindred.banter(sid, "save", true)
			return true
	return false

func _has_hot(t: Actor) -> bool:
	for h in hots:
		if h.target == t: return true
	return false

func _tick_hots(dt: float) -> void:
	if hots.is_empty(): return
	for h in hots:
		h.t -= dt
		if is_instance_valid(h.target) and h.target.alive: h.target.heal(h.per_s * dt)
	hots = hots.filter(func(h): return h.t > 0.0 and is_instance_valid(h.target))

func _tick_posts(dt: float) -> void:
	if posts.is_empty(): return
	var pp = player.global_position
	for ps in posts:
		ps.t -= dt
		if not is_instance_valid(ps.node): ps.t = 0.0; continue
		var inside = flat_dist(ps.node.global_position, pp) <= ps.r
		if ps.kind == "post" and inside:
			var have := false
			for b in player.buffs:
				if b.id == "lookout":
					have = true
					b.t = maxf(b.t, 1.2)   # extended in place: no recalc every tick
			if not have: player.add_buff("lookout", 1.5, [["light", "add", P(ps.a, "light", 10.0)], ["move", "inc", P(ps.a, "move", 8.0)]], [], Color(1.0, 0.85, 0.55))
		elif ps.kind == "broth" and inside:
			player.spirit = minf(player.max_spirit, player.spirit + player.max_spirit * P(ps.a, "spirit", 0.05) * dt)
		if ps.t <= 0.0: _sink(ps.node)
	posts = posts.filter(func(x): return x.t > 0.0)

# ------------------------------------------------------------------ builder pieces
## Stake wall across the path of a pack. Physics layer 32 (bit 6): only enemies collide with it (Enemy.setup adds
## 32 to their mask), so it never blocks the player, the companion or shots.
func _barricade(pos: Vector3, facing: Vector3, width: float, dur: float, prop: String) -> void:
	if dun and dun.has_method("clamp_to_floor"): pos = dun.clamp_to_floor(pos)
	var sb = StaticBody3D.new()
	sb.collision_layer = 32
	sb.collision_mask = 0
	sb.add_to_group("kin_barricades")
	dun.add_child(sb)
	sb.global_position = pos
	var yaw = atan2(-facing.x, -facing.z)
	sb.rotation.y = yaw
	var cs = CollisionShape3D.new(); var bx = BoxShape3D.new(); bx.size = Vector3(width, 1.6, 0.6)
	cs.shape = bx; cs.position.y = 0.8; sb.add_child(cs)
	if not _prop_at(prop, pos, yaw, sb):
		for i in 7:
			var x = -width * 0.5 + width * (i + 0.5) / 7.0
			Models.part(sb, "box", Vector3(0.16, 1.4 + 0.2 * (i % 2), 0.16), Vector3(x, 0.7, 0), Color(0.42, 0.3, 0.18), {"rot": Vector3(0.15 * (1 - 2 * (i % 2)), 0, 0)})
		Models.part(sb, "box", Vector3(width, 0.12, 0.12), Vector3(0, 0.9, 0.08), Color(0.36, 0.26, 0.15), {})
	if not Kindred.fx("kin_barricade", [pos, yaw, width]): Fx.dust(pos, 10, width * 0.4)
	sb.position.y = -1.6
	sb.create_tween().tween_property(sb, "position:y", pos.y, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	later(dur, _sink.bind(sb))

## Kinart prop (world/props.gd mesh) placed under `parent` in its local space; false when the prop doesn't exist yet.
func _prop_at(prop: String, _pos: Vector3, _yaw: float, parent: Node3D) -> bool:
	if prop == "" or Props.mesh(prop) == null or parent == null: return false
	Props.add(parent, prop, Vector3.ZERO, 0.0, 1.0, false)
	return true

func _sink(n) -> void:
	if n == null or not is_instance_valid(n): return
	if n is StaticBody3D:
		n.collision_layer = 0
	var tw = n.create_tween()
	tw.tween_property(n, "position:y", n.position.y - 1.8, 0.4)
	tw.tween_callback(n.queue_free)

func _free_later(n: Node, t: float) -> void:
	var wr = weakref(n)
	later(t, func():
		var o = wr.get_ref()
		if o: o.queue_free())

func later(t: float, cb: Callable) -> void:
	_timers.append([t, cb])

func _tick_timers(dt: float) -> void:
	if _timers.is_empty(): return
	var due: Array = []
	for tm in _timers:
		tm[0] -= dt
		if tm[0] <= 0.0: due.append(tm)
	for tm in due:
		_timers.erase(tm)
		tm[1].call()

func _exit_tree() -> void:
	# the road is over: things we built go with us
	_timers.clear()

# ------------------------------------------------------------------ damage, downed, revive
func _modify_incoming(total: float, hit: Dictionary) -> float:
	# enemies hit for player-sized damage; a companion who drops every fight is babysitting, so they shrug off 40%
	total *= 0.6
	if dr_t > 0.0: total *= 1.0 - dr
	if role == "logistics": total *= 0.5
	return total

func _on_hit_taken(total: float, hit: Dictionary) -> void:
	if total > max_hp * 0.12 and alive: Kindred.sfx("kin_%s_hurt" % sid, global_position, "")

## Companions are never killed: they go down, and can be revived by standing next to them.
func _die(src: Actor) -> void:
	if downed or gone: return
	downed = true
	alive = false
	hp = 0.0
	down_t = 0.0
	revive_p = 0.0
	statuses.clear()
	hots.clear()
	remove_from_group("team_" + team)
	if rig: rig.die()
	Kindred.sfx("kin_downed", global_position, "hurt")
	Game.msg("%s is down. Stand by them to help them up." % Kindred.short_name(sid), Color(1, 0.55, 0.45))
	Kindred.banter(sid, "downed", true)
	var n = Kindred.fx("kin_downed", [self])
	if n is Node3D: _down_fx = n
	used["downed"] = int(used.get("downed", 0)) + 1

func _downed_tick(dt: float) -> void:
	down_t += dt
	var bleed: float = float(Kindred.rule("bleed_out", 60.0))
	if down_t >= bleed:
		_bleed_out(); return
	var near = player.alive and flat_dist(player.global_position, global_position) <= float(Kindred.rule("revive_range", 2.2))
	if near:
		revive_p += dt
		if _beam == null or not is_instance_valid(_beam):
			var b = Kindred.fx("kin_revive_beam", [player, self])
			_beam = b if b is Node3D else null
		_vis_t -= dt
		if _vis_t <= 0.0 and _beam == null:
			_vis_t = 0.3
			Fx.beam(player.global_position + Vector3(0, 1.0, 0), global_position + Vector3(0, 0.4, 0), Color(1, 0.9, 0.6), 0.32, 0.05)
		if revive_p >= float(Kindred.rule("revive_time", 3.0)): revive(true)
	else:
		revive_p = maxf(0.0, revive_p - dt * 0.5)
		if _beam and is_instance_valid(_beam): _beam.queue_free()
		_beam = null
	rig.tick(dt, 0.0)

func revive(by_player: bool) -> void:
	if not downed: return
	downed = false
	alive = true
	hp = max_hp * 0.4
	revive_p = 0.0
	invuln = 1.5
	add_to_group("team_" + team)
	if rig:
		rig.dead = false
		rig.rise_t = 0.0
	if _beam and is_instance_valid(_beam): _beam.queue_free()
	_beam = null
	if _down_fx and is_instance_valid(_down_fx): _down_fx.queue_free()
	_down_fx = null
	Fx.ring(global_position, 2.0, Color(1, 0.9, 0.6), 0.5)
	Kindred.sfx("kin_revive", global_position, "holy")
	if by_player:
		Kindred.run["revives"] = int(Kindred.run.get("revives", 0)) + 1
		Kindred.add_xp(sid, int(Kindred.data().get("bond", {}).get("xp", {}).get("revive", 10)), "revive")
		Kindred.banter(sid, "revived", true)
	used["revived"] = int(used.get("revived", 0)) + 1

func _bleed_out() -> void:
	gone = true
	downed = false
	if _beam and is_instance_valid(_beam): _beam.queue_free()
	if _down_fx and is_instance_valid(_down_fx): _down_fx.queue_free()
	Game.msg("%s drags themselves back toward the stone. They are out of this road." % Kindred.short_name(sid), Color(1, 0.6, 0.5))
	Fx.dust(global_position, 8, 0.8)
	visible = false
	collision_layer = 0
	if player: player.recalc()

## Revive progress 0..1 and seconds until they are out of the road (HUD).
func revive_frac() -> float:
	return clampf(revive_p / float(Kindred.rule("revive_time", 3.0)), 0.0, 1.0)

func bleed_left() -> float:
	return maxf(0.0, float(Kindred.rule("bleed_out", 60.0)) - down_t)

## The first ability on cooldown, for the HUD plate: [name, frac ready].
func cd_info() -> Array:
	var out: Array = []
	for a in Kindred.kit(sid):
		if not a.has("cd") or str(a.get("kind", "")) == "passive": continue
		var full = float(a.cd) * Kindred.cd_mult(sid)
		out.append([str(a.name), 1.0 - clampf(cds.get(a.id, 0.0) / maxf(0.1, full), 0.0, 1.0), str(a.id)])
	return out
