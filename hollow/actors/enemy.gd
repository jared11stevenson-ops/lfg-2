class_name Enemy
extends Actor
## Data-driven creature. Behaviour = movement style (`move`) + a list of abilities (`abilities`). Bosses extend this.

var cid = ""
var def: Dictionary = {}
var target: Actor = null
var aware := false
var state := "idle"
var abilities: Array = []
var ab_cd: Array = []
var cur_ab: Dictionary = {}
var ab_t := 0.0
var ab_total := 0.0
var recover_t := 0.0
var atk_gate := 0.0
var speed_base := 3.0
var speed_mult := 1.0
var home := Vector3.ZERO
var elite_mods: Array = []
var life_time := -1.0
var dmg_override := -1.0
var base_dmg := 10.0
var dmg_mult := 1.0
var owner_actor: Actor = null
var last_dmg_type := "phys"
var tele: Node3D = null
var tele_pos := Vector3.ZERO
var lock_dir := Vector3.FORWARD
var charge_vel := Vector3.ZERO
var charge_t := 0.0
var path: Array = []
var path_t := 0.0
var think_t := 0.0
var wander_t := 0.0
var wander_dir := Vector3.ZERO
var strafe_dir := 1.0
var pack_t := 0.0
var enraged_t := 0.0
var observed := false
var taunt_src: Actor = null
var taunt_t := 0.0
var hp_bar: Node3D
var hp_fill: MeshInstance3D
var revive_chance := 0.0
var reviving := false
var revive_t := 0.0
var revived := false
var regen_pct := 0.0
var leech_pct := 0.0
var xp_value := 5.0
var death_burst := {}
var summons: Array = []
var gaze_t := 0.0
var disguised := false
var laser_t := 0.0
var laser_ang := 0.0
var laser_ab: Dictionary = {}
var drain_target: Actor = null
var drain_t := 0.0
var stun_res := 0.0
var shield_max := 0.0
var shield_regen_t := 0.0
var elite_light: OmniLight3D
var asleep := false
var flit_phase := 0.0
var stuck_t := 0.0
var last_pos := Vector3.ZERO
var name_str := ""
var aura_dmg := 0.0
# v0.5 Night Siege: set by Siege on wave creatures (targeting goes through it), ward slow, aggro on the player
var siege = null
var siege_gate := -1
var siege_aggro := 0.0
var ward_slow := 1.0
var _siege_rt := 0.0
# v0.8 Deeper Woods (woodslogic): water slow (set by Woods), burrowers, pickers, swimmers, the escort pilgrim
var water_mult := 1.0
var burrowed := false
var burrow_t := 0.0
var carried_silver := 0
var carried_loot: Array = []
var flee_t := 0.0
var loot_scan_t := 0.0
var loot_target: Node3D = null
var submerged := false
var multi_pos: Array = []      # grasp / fruit ground targets picked at windup
var used_kinds := {}           # ability kinds this creature has resolved (tests)

func setup(c: String, lvl: int, team_: String, pos: Vector3, opts: Dictionary = {}) -> void:
	cid = c
	def = opts.get("def", Data.creatures.get(c, {})).duplicate(true) if opts.has("def") else Data.creatures[c].duplicate(true)
	team = team_
	level = lvl
	tags = def.get("tags", []).duplicate()
	if team == "player": tags.append("ally")
	name_str = def.get("name", c)
	radius = def.get("radius", 0.5) * 0.8
	var hp_s = Data.hp_scale(lvl)
	max_hp = def.hp * hp_s * opts.get("hp_mult", 1.0)
	hp = max_hp
	base_dmg = def.dmg
	speed_base = def.speed
	for k in res.keys():
		res[k] = float(def.get("res", {}).get(k, 0.0))
	armor = 0.0
	home = pos
	regen_pct = def.get("regen", 0.0)
	revive_chance = def.get("revive", 0.0)
	death_burst = def.get("death_burst", {})
	xp_value = def.get("xp", 5.0)
	abilities = (def.get("abilities", []) as Array).duplicate(true)
	for a in abilities: ab_cd.append(randf() * 1.5)
	_ready_actor()
	if team == "enemy": collision_mask |= 32   # v0.9: Hob's barricades (layer 32) stop enemies only
	add_to_group("enemies" if team == "enemy" else "allies")
	rig = Models.build(def.get("model", {}))
	add_child(rig)
	var cs = CollisionShape3D.new()
	var cap = CapsuleShape3D.new()
	cap.radius = radius
	cap.height = clampf(1.8 * def.get("model", {}).get("scale", 1.0), 0.8, 5.0)
	cs.shape = cap
	cs.position.y = cap.height * 0.5
	add_child(cs)
	global_position = pos
	last_pos = pos
	if def.get("model", {}).get("rig", "") == "floater" or "flying" in tags:
		pass
	if def.get("model", {}).get("ghost", false):
		tags.append("ghost")
	if res.fire >= 100: tags.append("fire_immune")
	_build_hp_bar()
	if def.get("move", "") == "mimic":
		disguised = true
	if def.get("move", "") == "averted":
		pass
	if def.get("move", "") == "burrow":
		_burrow(true)

const HPBAR_SHADER := preload("res://shaders/character_hpbar.gdshader")
static var _hpbar_mat: ShaderMaterial
var hp_lag := 1.0
var hp_plate: Label3D

func _build_hp_bar() -> void:
	if is_boss or team == "player": return
	hp_bar = Node3D.new()
	hp_bar.position.y = 2.1 * def.get("model", {}).get("scale", 1.0) + 0.3
	add_child(hp_bar)
	if _hpbar_mat == null:
		_hpbar_mat = ShaderMaterial.new(); _hpbar_mat.shader = HPBAR_SHADER
		_hpbar_mat.render_priority = 10
	hp_fill = MeshInstance3D.new()
	var q = QuadMesh.new(); q.size = Vector2(1.04, 0.135)
	hp_fill.mesh = q
	hp_fill.material_override = _hpbar_mat
	hp_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hp_bar.add_child(hp_fill)
	hp_bar.visible = false

func _update_hp_bar() -> void:
	if hp_bar == null: return
	var elite := "elite" in tags
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var near := cam == null or cam.global_position.distance_to(global_position) < (30.0 if elite else 22.0)
	hp_bar.visible = alive and (hp < max_hp or elite) and not disguised and near
	if not hp_bar.visible: return
	var f := clampf(hp / max_hp, 0.0, 1.0)
	if hp_lag < f: hp_lag = f
	else: hp_lag = lerpf(hp_lag, f, 1.0 - exp(-get_process_delta_time() * 2.2))
	hp_fill.set_instance_shader_parameter("fill", f)
	hp_fill.set_instance_shader_parameter("lag", hp_lag)
	if elite and hp_plate == null:
		hp_fill.set_instance_shader_parameter("elite", 1.0)
		hp_fill.scale = Vector3(1.25, 1.2, 1.0)
		hp_plate = Label3D.new()
		hp_plate.text = name_str.strip_edges()
		hp_plate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		hp_plate.no_depth_test = true; hp_plate.fixed_size = false
		hp_plate.pixel_size = 0.005; hp_plate.font_size = 40; hp_plate.outline_size = 12
		hp_plate.modulate = Color(1.0, 0.84, 0.45); hp_plate.outline_modulate = Color(0.06, 0.02, 0.02, 0.95)
		hp_plate.render_priority = 11; hp_plate.outline_render_priority = 10
		hp_plate.position.y = 0.2
		hp_plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hp_bar.add_child(hp_plate)

func make_elite(mod_ids: Array) -> void:
	elite_mods = mod_ids
	tags.append("elite")
	var nm = []
	for m in mod_ids:
		var md: Dictionary = Data.mods.elite[m]
		nm.append(md.name)
		if md.has("speed"): speed_mult *= md.speed
		if md.has("hp"): max_hp *= md.hp; hp = max_hp
		if md.has("leech"): leech_pct = md.leech
		if md.get("shield", false): shield_max = max_hp * 0.35; shield = shield_max
		if md.get("summon", false) and not def.get("abilities", []).any(func(a): return a.kind == "summon"):
			abilities.append({"kind": "summon", "creature": "carrion_rat", "count": 2, "cd": 12, "windup": 0.8}); ab_cd.append(4.0)
		if md.get("wither", false):
			abilities.append({"kind": "projectile", "speed": 11, "windup": 0.6, "dmg": 0.6, "cd": 4, "type": "void", "range": 20, "status": {"wither": [1.0, 4]}}); ab_cd.append(2.0)
		if md.get("burst", false):
			death_burst = {"radius": 4.0, "dmg": 1.4, "type": "fire", "status": {"burn": [1, 4]}}
	max_hp *= 1.5; hp = max_hp
	name_str = " ".join(nm) + " " + name_str
	rig.scale *= 1.18
	xp_value *= 3.0
	if Props.quality > 0:   # QA r4: none on Low (the gold orb above the head still marks an elite); far ones fade out (Atmos light policy)
		elite_light = OmniLight3D.new()
		elite_light.light_color = Color(1.0, 0.75, 0.2)
		elite_light.light_energy = 1.2
		elite_light.omni_range = 5.0
		elite_light.position.y = 1.5
		add_child(elite_light)
	Models.part(rig, "sphere", Vector3(0.14, 0.14, 0.14), Vector3(0, 2.3 * def.get("model", {}).get("scale", 1.0), 0), Color(1, 0.8, 0.2), {"emit": 4.0, "noshadow": true})
	if hp_bar: hp_bar.position.y += 0.4

# ------------------------------------------------------------------ helpers
func foes() -> Array:
	return get_tree().get_nodes_in_group("team_" + ("player" if team == "enemy" else "enemy")).filter(func(f): return is_instance_valid(f))

func eff_speed() -> float:
	var s = speed_base * speed_mult * slow_mult() * ward_slow * water_mult * (1.4 if enraged_t > 0.0 else 1.0)
	if Game.run.get("espeed", 0.0) > 0.0 and team == "enemy": s *= 1.0 + Game.run.espeed
	return s

func dist_to(a: Actor) -> float:
	return flat_dist(global_position, a.global_position)

func make_hit(mult: float, type: String = "phys", status: Dictionary = {}, extra: Dictionary = {}) -> Dictionary:
	var d: float = (dmg_override if dmg_override > 0.0 else base_dmg * Data.dmg_scale(level)) * mult * dmg_mult
	if team == "enemy":
		d *= Game.run.get("edmg", 1.0)
	var hit = {"dmg": {type: d}, "src": self, "status": status.duplicate(true), "tags": ["enemy"]}
	hit.merge(extra)
	return hit

func taunt(src: Actor, dur: float) -> void:
	taunt_src = src; taunt_t = dur

func wake(by: Actor = null) -> void:
	if aware: return
	aware = true
	if by: target = by
	# alert neighbours
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Enemy and e != self and not e.aware and e.alive and e.global_position.distance_to(global_position) < 9.0:
			e.aware = true

func _modify_incoming(total: float, hit: Dictionary) -> float:
	if hit.get("src") is Player or hit.get("src") is Companion or (hit.get("src") is Enemy and hit.src.team == "player"):
		if not aware: wake(hit.src)
		if siege != null and hit.get("src") is Player: siege_aggro = 4.0
	var ty = "phys"
	var best = 0.0
	for t in hit.dmg:
		if hit.dmg[t] > best: best = hit.dmg[t]; ty = t
	last_dmg_type = ty
	if "incorporeal" in tags and enraged_t <= 0.0 and false: pass
	return total

func _on_hit_taken(total: float, hit: Dictionary) -> void:
	var src = hit.get("src")
	if src is Actor and src.team != team and (target == null or randf() < 0.3):
		target = src
	if leech_pct > 0.0: pass
	if state == "idle": state = "chase"
	if is_instance_valid(hp_bar): _update_hp_bar()
	# interrupt windups on heavy stun handled via statuses
	if alive and team == "enemy" and src is Actor and src.team == "player" and not hit.get("is_dot", false):
		_heavy_hit_feel(total, hit, src)

## Combat feel: big hits stagger (interrupt the windup, short recover) and shove; bosses break poise
## every POISE_CHUNK of their life taken, which cancels the attack they are winding up.
const POISE_CHUNK := 0.12
var poise := 0.0
var _told := false

func _heavy_hit_feel(total: float, hit: Dictionary, src: Actor) -> void:
	var frac = total / maxf(max_hp, 1.0)
	if is_boss:
		poise += frac
		if poise >= POISE_CHUNK:
			poise = 0.0
			var is_enter: bool = call("phase_entering") if has_method("phase_entering") else false
			if state == "windup" and ab_t > 0.2 and not is_enter:
				_cancel_ability()
				recover_t = 0.9
				Fx.ring(global_position, radius + 0.6, Color(0.85, 0.55, 0.2), 0.25)
				Fx.burst(global_position + Vector3(0, 1.5, 0), Color(1, 0.8, 0.4), 16, 5, 0.4)
				Game.msg("Staggered!", Color(1, 0.85, 0.55))
		return
	var heavy = frac >= 0.22 or (hit.get("crit", false) and frac >= 0.12)
	if not heavy: return
	if def.get("move", "") == "static" or "construct" in tags: return
	if state == "windup":
		_cancel_ability()
	if state != "drain" and state != "laser":
		state = "recover"
		recover_t = maxf(recover_t, 0.3 + minf(frac, 0.5) * 0.6)
	var shove = clampf(3.0 + frac * 12.0, 3.0, 8.0) / maxf(0.7, def.get("model", {}).get("scale", 1.0))
	knock += Actor.flat_dir(src.global_position, global_position) * shove

func _on_status_added(id: String) -> void:
	if id == "stun" or id == "petrify":
		_cancel_ability()

func _cancel_ability() -> void:
	if state == "windup":
		state = "recover"
		recover_t = 0.3
		if tele and is_instance_valid(tele): tele.queue_free()
		tele = null
		laser_t = 0.0

# ------------------------------------------------------------------ main loop
func _physics_process(dt: float) -> void:
	if not alive:
		_dead_tick(dt)
		return
	if asleep: return
	if life_time > 0.0:
		life_time -= dt
		if life_time <= 0.0:
			_die(null); return
	tick_status(dt)
	invuln = maxf(0.0, invuln - dt)
	taunt_t = maxf(0.0, taunt_t - dt)
	enraged_t = maxf(0.0, enraged_t - dt)
	atk_gate = maxf(0.0, atk_gate - dt)
	for i in ab_cd.size(): ab_cd[i] = maxf(0.0, ab_cd[i] - dt)
	if regen_pct > 0.0 and hp < max_hp and not statuses.has("burn"):
		hp = minf(max_hp, hp + max_hp * regen_pct * dt)
	if shield_max > 0.0:
		shield_regen_t -= dt
		if shield < shield_max and shield_regen_t <= 0.0 and (not statuses.has("stun")):
			shield = minf(shield_max, shield + shield_max * 0.1 * dt)
	if not can_act():
		rig.tick(dt, 0.0)
		knock = knock.move_toward(Vector3.ZERO, 18.0 * dt)
		move_with(Vector3.ZERO, 0.0, dt)
		return
	_think(dt)
	_update_hp_bar()

func _dead_tick(dt: float) -> void:
	rig.tick(dt, 0.0)
	if reviving:
		revive_t -= dt
		if revive_t <= 0.0:
			_try_revive()
		return
	revive_t += dt
	if revive_t > 6.0:
		rig.position.y -= dt * 0.3
		if revive_t > 9.0:
			queue_free()

func _try_revive() -> void:
	reviving = false
	if last_dmg_type in ["fire", "holy"] or statuses.has("burn"):
		revive_t = 0.0
		Game.world.on_enemy_killed(self)
		if Game.player and is_instance_valid(last_hit_by) and last_hit_by is Player: Game.player.on_kill(self)
		return
	alive = true
	revived = true
	revive_chance = 0.0
	hp = max_hp * 0.5
	add_to_group("team_" + team)
	rig.dead = false
	rig.rise_t = 0.0
	state = "recover"; recover_t = 1.0
	statuses.clear()

func _find_target() -> void:
	if taunt_t > 0.0 and taunt_src and is_instance_valid(taunt_src) and taunt_src.alive:
		target = taunt_src; return
	if siege != null and team == "enemy" and is_instance_valid(siege):
		target = siege.pick_target(self); return
	var best: Actor = null
	var bd = 1e9
	for f in foes():
		if not (f is Actor) or not f.alive: continue
		var d = dist_to(f)
		if f is Enemy and f.disguised: continue
		if d < bd: bd = d; best = f
	if team == "enemy" and Game.player and Game.player.alive:
		var p = Game.player
		# prefer player if within sight
		if dist_to(p) < def.get("sight", 20.0) * 1.2:
			best = p; bd = dist_to(p)
	target = best

func _think(dt: float) -> void:
	think_t -= dt
	if think_t <= 0.0:
		think_t = 0.15 + randf() * 0.1
		if target == null or not is_instance_valid(target) or not target.alive:
			_find_target()
		elif siege != null and state == "chase":
			_siege_rt -= 0.2
			if _siege_rt <= 0.0: _siege_rt = 0.5; _find_target()
		if team == "enemy" and not aware and target:
			var d = dist_to(target)
			var sight: float = def.get("sight", 20.0)
			if Game.run.get("dread", 0.0) > 50.0: sight *= 1.3
			if d < sight and (d < 5.0 or _los(target)):
				wake(target)
		if team == "player" and target == null and owner_actor:
			pass
	var move = def.get("move", "chase")
	# averted face / mimic dormancy
	if move == "averted" and enraged_t <= 0.0:
		_dormant_averted(dt); return
	if move == "mimic" and disguised:
		if target and dist_to(target) < 3.2:
			disguised = false
			rig.parts.open = 1.0
			rig.play("bite", 0.4)
			Sfx.play("roar", -6, 1.4)
			wake(target)
		rig.tick(dt, 0.0); return
	if move == "follow":
		_follow_tick(dt); return
	if move == "burrow" and _burrow_tick(dt): return
	if move == "swim": _swim_tick(dt)
	if move == "picker" and aware and _picker_tick(dt): return
	if team == "enemy" and not aware:
		_idle(dt); return
	if target == null or not is_instance_valid(target):
		if team == "player": _follow_owner(dt)
		else: _idle(dt)
		return
	match state:
		"windup": _windup_tick(dt)
		"drain": _drain_tick(dt)
		"laser": _laser_tick(dt)
		"recover":
			recover_t -= dt
			_move_logic(dt, true)
			if recover_t <= 0.0: state = "chase"
		_:
			_move_logic(dt, false)
			_choose_ability()
	_post_move(dt)

func _post_move(dt: float) -> void:
	# aura of light eating
	for a in abilities:
		if a.kind == "snuff" and team == "enemy" and Game.player and dist_to(Game.player) < a.radius:
			Game.player._unlit = 4.0
	if def.get("move", "") == "static" and false: pass
	# anti-stuck: re-path at once, and if that keeps failing, sidestep along the obstacle for a moment
	stuck_t += dt
	unstick_t = maxf(0.0, unstick_t - dt)
	if stuck_t > 1.0:
		stuck_t = 0.0
		if global_position.distance_to(last_pos) < 0.2 and state == "chase" and target and dist_to(target) > _attack_range() + 0.8 and def.get("move", "") not in ["static", "statue", "averted", "mimic"]:
			path_t = 0.0
			stuck_n += 1
			if stuck_n >= 2:
				unstick_t = 0.7
				unstick_dir = flat_dir(global_position, target.global_position).cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0)
				stuck_n = 0
		else:
			stuck_n = 0
		last_pos = global_position

func _idle(dt: float) -> void:
	wander_t -= dt
	if wander_t <= 0.0:
		wander_t = randf_range(1.5, 4.0)
		if randf() < 0.5 and def.get("move", "") != "static":
			wander_dir = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
		else:
			wander_dir = Vector3.ZERO
	var d = wander_dir
	if global_position.distance_to(home) > 6.0:
		d = flat_dir(global_position, home)
	move_with(d, speed_base * 0.35 * slow_mult(), dt)
	rig.tick(dt, Vector2(velocity.x, velocity.z).length(), speed_base)
	if d.length() > 0.1: _face(d, dt, 4.0)

func _follow_owner(dt: float) -> void:
	if owner_actor and is_instance_valid(owner_actor) and dist_to(owner_actor) > 4.0:
		var d = _steer_to(owner_actor.global_position, dt)
		move_with(d, eff_speed(), dt)
		_face(d, dt, 8.0)
	else:
		move_with(Vector3.ZERO, 0, dt)
	rig.tick(dt, Vector2(velocity.x, velocity.z).length(), speed_base)

func _dormant_averted(dt: float) -> void:
	var p = Game.player
	if p and p.alive:
		var d = dist_to(p)
		observed = _player_sees_me(40.0) and d < 26.0
		if observed and _los(p):
			enraged_t = 14.0
			wake(p)
			Sfx.play("scream", -2, 0.6)
			Game.msg("You saw its face.", Color(1, 0.4, 0.4))
			state = "chase"
	rig.tick(dt, 0.0)
	# faces away from player while dormant
	if p:
		var away = flat_dir(p.global_position, global_position)
		_face(away, dt, 3.0)

func _player_sees_me(max_ang: float) -> bool:
	var p = Game.player
	if p == null: return false
	var to = global_position - p.global_position
	to.y = 0
	if to.length() < 0.1: return true
	var view = Vector3(-sin(p.yaw), 0, -cos(p.yaw))
	return rad_to_deg(view.angle_to(to.normalized())) < max_ang

func _los(t: Actor) -> bool:
	var space = get_world_3d().direct_space_state
	var q = PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.2, 0), t.global_position + Vector3(0, 1.2, 0), 1)
	return space.intersect_ray(q).is_empty()

func _face(d: Vector3, dt: float, rate: float) -> void:
	if d.length() < 0.01: return
	var tgt = atan2(-d.x, -d.z)
	rig.rotation.y = lerp_angle(rig.rotation.y, tgt, clampf(rate * dt, 0, 1))

func _steer_to(pos: Vector3, dt: float) -> Vector3:
	# straight line if clear, else A* waypoints from dungeon
	path_t -= dt
	var direct = true
	if Game.world and Game.world.has_method("path_dir"):
		if path_t <= 0.0:
			path_t = 0.35 + randf() * 0.2
			var space = get_world_3d().direct_space_state
			# walls (1) AND solid props (16): we collide with both, so "clear" must mean clear of both,
			# otherwise we walk straight into a crate/boss-ring pillar that the wall-only ray can't see
			var q = PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.6, 0), pos + Vector3(0, 0.6, 0), 1 | 16)
			q.exclude = [get_rid()]
			var clear = space.intersect_ray(q).is_empty()
			if clear:
				path = []
			else:
				path = Game.world.find_path(global_position, pos)
				if path.is_empty() and Game.world.has_method("clamp_to_floor"):
					# standing on (or chasing someone on) a wall-edge cell: snap both ends to the floor grid
					path = Game.world.find_path(Game.world.clamp_to_floor(global_position), Game.world.clamp_to_floor(pos))
		if not path.is_empty():
			direct = false
			var wp: Vector3 = path[0]
			if flat_dist(global_position, wp) < 1.0:
				path.pop_front()
				if path.is_empty(): direct = true
				else: wp = path[0]
			if not direct:
				return flat_dir(global_position, wp)
	return flat_dir(global_position, pos)

func _move_logic(dt: float, recovering: bool) -> void:
	var t = target
	var d = dist_to(t)
	var move: String = def.get("move", "chase")
	# siege: walls and fires don't dodge; skirmishers walk up to them like everyone else
	var vs_struct = t is SiegeTarget
	if vs_struct and move in ["keep_distance", "flit", "stalk", "pack", "statue", "averted"]: move = "chase"
	var dir = Vector3.ZERO
	var spd = eff_speed()
	if is_rooted() or move == "static" or recovering and false:
		rig.tick(dt, 0.0)
		if d > 0.1: _face(flat_dir(global_position, t.global_position), dt, 6.0)
		move_with(Vector3.ZERO, 0.0, dt)
		return
	if statuses.has("fear"):
		dir = flat_dir(t.global_position, global_position)
		move_with(dir, spd * 1.1, dt)
		rig.tick(dt, spd, speed_base)
		_face(dir, dt, 8.0)
		return
	var want_range = _attack_range()
	if vs_struct: want_range = minf(want_range, 1.5) + t.radius
	match move:
		"keep_distance":
			var keep: float = def.get("keep", 8.0)
			if d > keep + 2.0: dir = _steer_to(t.global_position, dt)
			elif d < keep - 2.0: dir = flat_dir(t.global_position, global_position)
			else:
				var side = flat_dir(global_position, t.global_position).cross(Vector3.UP) * strafe_dir
				dir = side * 0.6
				if randf() < 0.01: strafe_dir *= -1.0
		"flit":
			flit_phase += dt * 3.0
			if d > want_range:
				dir = _steer_to(t.global_position, dt)
				dir += flat_dir(global_position, t.global_position).cross(Vector3.UP) * sin(flit_phase) * 0.8
			elif d < 2.0:
				dir = flat_dir(t.global_position, global_position)
		"pack":
			pack_t -= dt
			if d > 7.0 or pack_t <= 0.0:
				dir = _steer_to(t.global_position, dt)
				if pack_t <= -2.0: pack_t = randf_range(1.0, 2.5)
			else:
				var side2 = flat_dir(global_position, t.global_position).cross(Vector3.UP) * strafe_dir
				dir = side2 * 0.9 + flat_dir(global_position, t.global_position) * 0.2
		"stalk":
			var seen = _player_sees_me(55.0) and d < 22.0 and team == "enemy"
			if seen and d > 5.0:
				var side3 = flat_dir(global_position, t.global_position).cross(Vector3.UP) * strafe_dir
				dir = side3 * 0.7
				spd *= 0.8
				if randf() < 0.01: strafe_dir *= -1.0
			else:
				dir = _steer_to(t.global_position, dt)
				if not seen: spd *= 1.25
		"statue":
			observed = _player_sees_me(48.0) and _los(Game.player) and d < 60.0
			if observed:
				dmg_taken_mult = 2.0
				rig.tick(0.0, 0.0)
				move_with(Vector3.ZERO, 0.0, dt)
				_face(flat_dir(global_position, t.global_position), dt, 0.0)
				return
			else:
				dmg_taken_mult = 1.0
				dir = _steer_to(t.global_position, dt)
		"saint":
			# v0.8 Scarecrow Saint: frozen while watched (and soft), but throws its sickle; creeps when you look away
			observed = team == "enemy" and Game.player != null and _player_sees_me(48.0) and d < 50.0 and _los(Game.player)
			if observed:
				dmg_taken_mult = 2.0
				rig.tick(0.0, 0.0)
				move_with(Vector3.ZERO, 0.0, dt)
				return
			dmg_taken_mult = 1.0
			if d > want_range * 0.85: dir = _steer_to(t.global_position, dt)
		"swim":
			if d > want_range * 0.85: dir = _steer_to(t.global_position, dt)
			if not submerged: spd *= 0.45
		"swarm":
			dir = _steer_to(t.global_position, dt)
			dir += Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3))
		_:
			if d > want_range * 0.85: dir = _steer_to(t.global_position, dt)
	# separation from other enemies
	var sep = Vector3.ZERO
	if Engine.get_physics_frames() % 3 == 0:
		for e in get_tree().get_nodes_in_group("enemies"):
			if e != self and e is Enemy and e.alive:
				var dd = global_position - e.global_position
				dd.y = 0
				var l = dd.length()
				if l < (radius + e.radius) * 1.3 and l > 0.01: sep += dd / l * (1.0 - l / ((radius + e.radius) * 1.3))
		_sep_cache = sep
	else:
		sep = _sep_cache
	dir += sep * 0.8
	if unstick_t > 0.0: dir = (unstick_dir + dir * 0.3).normalized()
	if recovering: spd *= 0.4
	if dir.length() > 1.0: dir = dir.normalized()
	if charge_t > 0.0:
		charge_t -= dt
		move_with(charge_vel.normalized(), charge_vel.length(), dt)
		rig.tick(dt, charge_vel.length(), speed_base)
		_charge_hit()
		return
	move_with(dir, spd, dt)
	rig.tick(dt, Vector2(velocity.x, velocity.z).length(), maxf(speed_base, 0.5))
	var fd = flat_dir(global_position, t.global_position) if d < 12.0 or dir.length() < 0.05 else dir
	_face(fd, dt, 8.0)

var _sep_cache = Vector3.ZERO
var unstick_t := 0.0
var unstick_dir := Vector3.ZERO
var stuck_n := 0

func _attack_range() -> float:
	var r = 1.5
	for a in abilities:
		if a.kind == "melee": r = maxf(r, a.range)
	if def.get("move", "") in ["keep_distance", "flit"]:
		r = def.get("keep", 8.0)
	return r

# ------------------------------------------------------------------ abilities
func _choose_ability() -> void:
	if atk_gate > 0.0 or target == null: return
	var d = dist_to(target)
	var opts: Array = []
	for i in abilities.size():
		if ab_cd[i] > 0.0: continue
		var a: Dictionary = abilities[i]
		if _ab_valid(a, d): opts.append(i)
	if opts.is_empty(): return
	var pick: int = opts[randi() % opts.size()]
	# prefer melee when in range
	for i in opts:
		if abilities[i].kind == "melee" and d <= abilities[i].range + target.radius: pick = i
	_start_ability(pick)

func _ab_valid(a: Dictionary, d: float) -> bool:
	var tr: float = target.radius
	match a.kind:
		"melee": return d <= a.range + tr
		"slam": return d <= a.radius * 0.9 + 1.0
		"leap": return d >= 2.5 and d <= a.dist and _los(target)
		"charge": return d >= 4.0 and d <= a.dist + 4.0 and _los(target)
		"projectile", "spit", "drain", "copy", "gaze", "ring", "scream", "aoe_target", "pools", "line", "laser":
			if a.kind == "gaze" and a.get("cd", 0) == 0: return false
			var rg: float = a.get("range", 24.0)
			if a.kind == "ring": rg = 18.0
			if a.kind == "scream": rg = a.radius
			if a.kind == "laser": rg = a.len
			if a.kind == "line": rg = a.len
			return d <= rg and (d < 6.0 or _los(target))
		"summon", "howl":
			if a.has("hp_below") and hp > max_hp * a.hp_below: return false
			summons = summons.filter(func(s): return is_instance_valid(s) and s.alive)
			return summons.size() < 5 and d < 24.0
		"blink": return d > 7.0 or (d < 2.5 and randf() < 0.3)
		"snuff": return false
		"snatch": return d <= a.range + tr
		"flood": return true
		"grasp", "sickle", "douse", "pull", "fruit":
			if def.get("move", "") == "saint" and a.kind == "sickle" and not observed: return false
			if a.kind == "pull" and d < 3.0: return false
			return d <= float(a.get("range", 16.0)) and (d < 6.0 or _los(target))
	return false

func _start_ability(i: int) -> void:
	if target == null or not is_instance_valid(target): return
	var a: Dictionary = abilities[i]
	cur_ab = a
	ab_cd[i] = a.get("cd", 3.0) * (0.85 + randf() * 0.3)
	ab_t = a.get("windup", 0.5)
	ab_total = ab_t
	state = "windup"
	_told = false
	lock_dir = flat_dir(global_position, target.global_position)
	tele_pos = target.global_position
	var speed_scale = 1.0
	match a.kind:
		"melee":
			rig.play("swing" if def.get("model", {}).get("rig") == "humanoid" else "bite", ab_t + 0.3, ab_t / (ab_t + 0.3))
		"slam":
			tele = Fx.telegraph_circle(global_position, a.radius, ab_t, Color(1, 0.3, 0.15))
			rig.play("slam", ab_t + 0.3, ab_t / (ab_t + 0.3))
		"leap":
			tele = Fx.telegraph_circle(tele_pos, a.get("radius", 1.5), ab_t, Color(1, 0.3, 0.15))
			rig.play("leap", ab_t + 0.4, ab_t / (ab_t + 0.4))
		"charge":
			tele = Fx.telegraph_line(global_position, lock_dir, a.dist, 1.8 * maxf(radius, 0.6), ab_t)
			rig.play("leap", ab_t + 0.3, 0.8)
		"projectile", "ring", "copy":
			rig.play("cast", ab_t + 0.2, 0.7)
			if a.kind == "ring": tele = Fx.telegraph_circle(global_position, 1.8, ab_t, Color(0.8, 0.3, 1))
		"spit":
			tele = Fx.telegraph_circle(tele_pos, a.radius, ab_t, Color(0.5, 0.9, 0.3))
			rig.play("cast", ab_t + 0.2, 0.7)
		"scream":
			tele = Fx.telegraph_circle(global_position, a.radius, ab_t, Color(0.6, 0.5, 1))
			rig.play("cast", ab_t + 0.3, 0.7)
			Sfx.play_at("telegraph", global_position)
		"line":
			tele = Fx.telegraph_line(global_position, lock_dir, a.len, a.width, ab_t, Color(1, 0.3, 0.15))
			rig.play("slam", ab_t + 0.3, 0.7)
		"aoe_target":
			rig.play("cast", ab_t + 0.3, 0.7)
			Sfx.play_at("telegraph", global_position)
			_aoe_targets(a)
		"pools":
			rig.play("cast", ab_t + 0.3, 0.7)
			for k in a.count:
				var pp = target.global_position + Vector3(randf_range(-7, 7), 0, randf_range(-7, 7))
				if Game.world.has_method("clamp_to_floor"): pp = Game.world.clamp_to_floor(pp)
				var z = Zone.new()
				z.mode = "tick"; z.radius = a.radius; z.dur = a.dur + ab_t; z.delay = ab_t; z.tick = 0.5; z.team = team; z.color = Color(0.7, 0.1, 0.3) if a.get("type", "void") == "void" else Color(1, 0.4, 0.1); z.src = self
				var amt: float = a.dmg
				var ty: String = a.get("type", "void")
				z.deliver = func(t): t.take_hit(make_hit(amt * 0.5, ty))
				z.start(pp)
				var tp = Fx.telegraph_circle(pp, a.radius, ab_t, Color(0.8, 0.1, 0.3))
		"summon":
			rig.play("cast", ab_t + 0.3, 0.7)
			tele = Fx.telegraph_circle(global_position, 2.0, ab_t, Color(0.4, 0.8, 0.4))
		"howl":
			rig.play("cast", ab_t + 0.3, 0.7)
			Sfx.play_at("howl", global_position)
		"blink":
			Fx.burst(global_position + Vector3(0, 1, 0), Color(0.6, 0.1, 0.2), 14, 3)
		"drain":
			rig.play("cast", ab_t + 0.2, 0.7)
			tele = null
		"gaze":
			Game.msg("LOOK AWAY!", Color(0.6, 1, 0.7))
			Sfx.play("scream", -2, 0.8)
			rig.play("cast", ab_t + 0.3, 0.8)
			tele = Fx.telegraph_circle(global_position, 3.0, ab_t, Color(0.4, 1, 0.5))
		"grasp", "fruit":
			rig.play("cast" if a.kind == "grasp" else "slam", ab_t + 0.3, 0.7)
			multi_pos = []
			var cnt: int = int(a.get("count", 1))
			for k in cnt:
				var gp: Vector3 = target.global_position + (target.velocity * 0.3 if k == 0 else Vector3(randf_range(-5, 5), 0, randf_range(-5, 5)))
				if a.kind == "fruit" and k > 0: gp = target.global_position + Vector3(randf_range(-7, 7), 0, randf_range(-7, 7))
				if Game.world.has_method("clamp_to_floor"): gp = Game.world.clamp_to_floor(gp)
				gp.y = 0.0
				multi_pos.append(gp)
				Fx.telegraph_circle(gp, a.radius, ab_t, Color(0.95, 0.85, 0.55) if a.kind == "grasp" else Color(1.0, 0.55, 0.35))
			Sfx.play_at("grasp" if a.kind == "grasp" else "telegraph", global_position, -6)
		"sickle", "douse":
			rig.play("cast", ab_t + 0.2, 0.7)
			if a.kind == "sickle": Sfx.play_at("shears", global_position, -8, 1.2)
		"snatch":
			rig.play("swing" if def.get("model", {}).get("rig") == "humanoid" else "bite", ab_t + 0.3, ab_t / (ab_t + 0.3))
		"pull":
			tele = Fx.telegraph_line(global_position, lock_dir, a.range, a.get("width", 1.6), ab_t, Color(0.5, 0.8, 1.0))
			rig.play("cast", ab_t + 0.3, 0.8)
		"flood":
			rig.play("cast", ab_t + 0.3, 0.8)
			tele = Fx.telegraph_circle(global_position, 4.0, ab_t, Color(0.4, 0.7, 1.0))
			Sfx.play("wheel_groan", -2)
		"laser":
			laser_ab = a
			laser_ang = atan2(-lock_dir.x, -lock_dir.z)
			tele = Fx.telegraph_line(global_position, lock_dir, a.len, a.width, ab_t, Color(1, 0.2, 0.2))
			rig.play("cast", ab_t + 0.3, 0.8)

func _aoe_targets(a: Dictionary) -> void:
	for k in a.count:
		var off = Vector3.ZERO if k == 0 else Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
		var pos = target.global_position + off + (target.velocity * 0.4 if k == 0 else Vector3.ZERO)
		pos.y = 0
		if Game.world.has_method("clamp_to_floor"): pos = Game.world.clamp_to_floor(pos)
		var delay: float = ab_t + 0.25 * k
		var col = Color(1, 0.3, 0.15)
		if a.get("type", "phys") == "void": col = Color(0.75, 0.2, 1)
		elif a.get("type", "") == "light": col = Color(0.5, 0.8, 1)
		var z = Zone.new()
		z.mode = "delayed"; z.radius = a.radius; z.delay = delay; z.team = team; z.color = col; z.src = self
		var amt: float = a.dmg
		var ty: String = a.get("type", "phys")
		z.deliver = func(t): t.take_hit(make_hit(amt, ty, {}, {"stun": 0.3}))
		z.sound = "slam"
		z.start(pos)

func _windup_tick(dt: float) -> void:
	ab_t -= dt
	rig.tick(dt, 0.0)
	var a = cur_ab
	# the "tell": a hot flash just before a body attack lands, so short windups read on a small screen
	if not _told and team == "enemy" and a.kind in ["melee", "leap", "charge", "snatch"] and ab_t <= maxf(ab_total * 0.5, 0.18):
		_told = true
		rig.flash(Color(1.0, 0.45, 0.12))
	# keep facing target during windup for most
	if a.kind in ["melee", "projectile", "ring", "drain", "gaze", "copy", "summon", "howl", "scream", "laser", "sickle", "douse", "snatch"] and target and is_instance_valid(target):
		var fd = flat_dir(global_position, target.global_position)
		if a.kind == "laser":
			pass
		else:
			_face(fd, dt, 10.0)
			lock_dir = fd
	if a.kind == "slam" and tele and is_instance_valid(tele):
		tele.global_position = Vector3(global_position.x, tele.global_position.y, global_position.z)
	move_with(Vector3.ZERO, 0.0, dt)
	if a.kind == "drain" and ab_t <= 0.0 and drain_target:
		pass
	if ab_t <= 0.0:
		_resolve_ability(a)

func _resolve_ability(a: Dictionary) -> void:
	state = "recover"
	recover_t = a.get("recover", 0.35)
	atk_gate = 0.45
	tele = null
	var t = target
	match a.kind:
		"melee":
			Sfx.play_at("swing", global_position, -6)
			if def.get("model", {}).get("shears", false): Sfx.play_at("shears", global_position, -3)
			var fwd = lock_dir
			for f in foes():
				if f is Actor and f.alive:
					var to: Vector3 = f.global_position - global_position
					to.y = 0
					if to.length() <= a.range + f.radius + 0.4 and fwd.angle_to(to.normalized()) < deg_to_rad(80.0):
						var h = make_hit(a.get("dmg", 1.0), a.get("type", "phys"), _statuses(a), {"knock": fwd * 3.0})
						var dealt: float = f.take_hit(h)
						if (a.get("leech", 0.0) > 0.0 or leech_pct > 0.0) and dealt > 0.0:
							hp = minf(max_hp, hp + dealt * maxf(a.get("leech", 0.0), leech_pct))
						if a.has("stun"): f.apply_status("stun", a.stun, 0.0, self)
		"slam":
			Fx.ring(global_position, a.radius, Color(1, 0.4, 0.2), 0.4)
			Fx.shake(0.2) if Game.player and dist_to(Game.player) < 14 else null
			Sfx.play_at("slam", global_position)
			for f in foes():
				if f is Actor and f.alive and flat_dist(f.global_position, global_position) <= a.radius + f.radius:
					f.take_hit(make_hit(a.dmg, a.get("type", "phys"), _statuses(a), {"stun": a.get("stun", 0.0), "knock": flat_dir(global_position, f.global_position) * 6.0}))
		"leap":
			var dest = tele_pos
			var dir = flat_dir(global_position, dest)
			var dd = flat_dist(global_position, dest)
			charge_vel = dir * maxf(dd / 0.3, 4.0)
			charge_t = 0.3
			state = "recover"
			recover_t = 0.5
			rig.play("leap", 0.35, 0.0)
			# land effect after
			get_tree().create_timer(0.3).timeout.connect(func():
				if not is_instance_valid(self) or not alive: return
				Fx.ring(global_position, a.get("radius", 1.5), Color(1, 0.4, 0.2), 0.3)
				for f in foes():
					if f is Actor and f.alive and flat_dist(f.global_position, global_position) <= a.get("radius", 1.5) + f.radius:
						f.take_hit(make_hit(a.get("dmg", 1.0), a.get("type", "phys"), _statuses(a), {"knock": flat_dir(global_position, f.global_position) * 3.0})))
		"charge":
			if submerged or def.get("move", "") == "swim":
				var wd = _woods()
				if wd and wd.depth_at(global_position) > 0.3 and (Fx as Script).has_method("splash"): (Fx as Script).call("splash", global_position, 1.4)
			charge_vel = lock_dir * a.speed
			charge_t = a.dist / a.speed
			_charge_ab = a
			_charge_hit_list = []
			rig.play("leap", charge_t, 0.0)
		"projectile":
			var n: int = a.get("count", 1)
			var sp: float = a.get("spread", 0.0)
			for i in n:
				var ang = 0.0
				if n > 1: ang = deg_to_rad(lerpf(-sp / 2.0, sp / 2.0, float(i) / (n - 1)))
				var dirp = lock_dir.rotated(Vector3.UP, ang)
				_fire_proj(dirp, a)
			Sfx.play_at("shot", global_position, -6, 0.7)
		"ring":
			var nn: int = a.count
			for i in nn:
				var ang2 = TAU * float(i) / nn + randf() * 0.1
				_fire_proj(Vector3(cos(ang2), 0, sin(ang2)), a)
			Sfx.play_at("void", global_position, -4)
		"spit":
			var z = Zone.new()
			z.mode = "tick"; z.radius = a.radius; z.dur = a.dur; z.tick = 0.5; z.team = team; z.color = Color(0.5, 0.8, 0.2) if a.get("type") == "void" else Color(1, 0.5, 0.2); z.src = self
			var amt: float = a.dmg
			var ty: String = a.get("type", "void")
			z.deliver = func(tt): tt.take_hit(make_hit(amt * 0.6, ty, {"poison": [0.5, 4.0]} if ty == "void" else {}))
			z.start(tele_pos)
			Fx.burst(tele_pos + Vector3(0, 0.3, 0), Color(0.5, 0.9, 0.3), 12, 3)
		"scream":
			Fx.ring(global_position, a.radius, Color(0.7, 0.5, 1), 0.5)
			Sfx.play_at("scream", global_position)
			for f in foes():
				if f is Actor and f.alive and flat_dist(f.global_position, global_position) <= a.radius:
					f.take_hit(make_hit(a.dmg, a.get("type", "void")))
					f.apply_status("fear", a.get("fear", 1.5), 0.0, self)
		"summon":
			for k in a.count:
				var p = global_position + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
				var e: Enemy = Game.world.spawn_creature(a.creature, p, level, team)
				if e:
					e.aware = true; e.target = target
					summons.append(e)
		"howl":
			Fx.ring(global_position, 8.0, Color(1, 0.8, 0.4), 0.5)
			Sfx.play_at("howl", global_position)
			for k in a.get("count", 2):
				var p2 = global_position + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
				var e2: Enemy = Game.world.spawn_creature(a.summon, p2, level, team)
				if e2:
					e2.aware = true; e2.target = target
					summons.append(e2)
			enraged_t = 5.0
		"blink":
			var dir2 = flat_dir(global_position, t.global_position)
			var dest2 = t.global_position - dir2 * 3.0 if dist_to(t) > 3.0 else global_position - dir2 * 6.0
			if Game.world.has_method("clamp_to_floor"): dest2 = Game.world.clamp_to_floor(dest2)
			Fx.burst(global_position + Vector3(0, 1, 0), Color(0.6, 0.1, 0.2), 14, 3)
			global_position = dest2
			Fx.burst(global_position + Vector3(0, 1, 0), Color(0.6, 0.1, 0.2), 14, 3)
			Sfx.play_at("dodge", global_position)
			recover_t = 0.2
		"drain":
			drain_target = t
			drain_t = a.dur
			state = "drain"
			_drain_ab = a
		"gaze":
			Sfx.play("scream", 0, 0.7)
			if Game.player and _player_sees_me(70.0) and _los(Game.player) and dist_to(Game.player) < a.range:
				Game.player.apply_status("petrify", a.get("petrify", 2.0), 0.0, self)
				Fx.ring(Game.player.global_position, 2.0, Color(0.6, 0.7, 0.6), 0.5)
				Game.msg("You turn to stone.", Color(0.7, 0.8, 0.7))
			else:
				Game.msg("You looked away in time.", Color(0.7, 1, 0.8))
		"copy":
			for i in 3:
				var ang3 = deg_to_rad(-12.0 + 12.0 * i)
				_fire_proj(lock_dir.rotated(Vector3.UP, ang3), {"speed": 16, "dmg": 0.7, "type": "phys", "range": 26})
		"line":
			Fx.ring(global_position + lock_dir * a.len * 0.5, a.width * 1.5, Color(0.8, 0.3, 0.2), 0.3)
			Sfx.play_at("slam", global_position)
			for f in foes():
				if f is Actor and f.alive:
					var rel: Vector3 = f.global_position - global_position
					var along = rel.dot(lock_dir)
					var side = absf(rel.cross(lock_dir).y)
					if along > 0.0 and along < a.len and side < a.width * 0.5 + f.radius:
						f.take_hit(make_hit(a.dmg, a.get("type", "phys"), {}, {"stun": 0.4, "knock": lock_dir * 5.0}))
		"laser":
			laser_t = a.dur
			laser_ab = a
			state = "laser"
		"aoe_target", "pools":
			pass
		"grasp", "fruit", "sickle", "douse", "snatch", "pull", "flood":
			_resolve_woods(a)
	used_kinds[a.kind] = int(used_kinds.get(a.kind, 0)) + 1

var _charge_ab: Dictionary = {}
var _charge_hit_list: Array = []
var _drain_ab: Dictionary = {}

func _charge_hit() -> void:
	for f in foes():
		if f is Actor and f.alive and not (f in _charge_hit_list) and flat_dist(f.global_position, global_position) < radius + f.radius + 0.6:
			_charge_hit_list.append(f)
			f.take_hit(make_hit(_charge_ab.get("dmg", 1.5), _charge_ab.get("type", "phys"), {}, {"stun": _charge_ab.get("stun", 0.5), "knock": charge_vel.normalized() * 9.0}))
			Fx.burst(f.global_position + Vector3(0, 1, 0), Color(1, 0.4, 0.3), 10, 4)

func _statuses(a: Dictionary) -> Dictionary:
	return a.get("status", {})

func _fire_proj(d: Vector3, a: Dictionary) -> void:
	var p = Projectile.new()
	p.speed = a.get("speed", 12.0)
	p.life = a.get("range", 24.0) / p.speed
	p.src = self
	p.team = team
	var ty: String = a.get("type", "phys")
	var col = Color.html(Data.DMG_COLORS.get(ty, "#ffffff"))
	var h = make_hit(a.get("dmg", 1.0), ty, _statuses(a))
	var me = self
	p.deliver = func(tt):
		if is_instance_valid(me): tt.take_hit(make_hit(a.get("dmg", 1.0), ty, me._statuses(a)))
		else: tt.take_hit(h)
	p.hit_radius = 0.35
	p.setup(global_position + Vector3(0, 1.3 * def.get("model", {}).get("scale", 1.0) * 0.8, 0) + d * 0.7, d, col, 0.16)

# drain / laser continuous states run inside _physics via override of _think state names
func _drain_tick(dt: float) -> void:
	drain_t -= dt
	if drain_target == null or not is_instance_valid(drain_target) or not drain_target.alive or dist_to(drain_target) > _drain_ab.range + 3.0:
		state = "recover"; recover_t = 0.4; return
	move_with(Vector3.ZERO, 0, dt)
	rig.tick(dt, 0, 1)
	_face(flat_dir(global_position, drain_target.global_position), dt, 8.0)
	Fx.beam(global_position + Vector3(0, 1.4, 0), drain_target.global_position + Vector3(0, 1.2, 0), Color(0.8, 0.1, 0.25), 0.1, 0.05)
	if Engine.get_physics_frames() % 15 == 0:
		var h = make_hit(_drain_ab.dps * 0.25 * 1.0, "void", {})
		var dealt: float = drain_target.take_hit(h)
		hp = minf(max_hp, hp + dealt * _drain_ab.get("leech", 1.0))
	if drain_t <= 0.0:
		state = "recover"; recover_t = 0.4

func _laser_tick(dt: float) -> void:
	laser_t -= dt
	var a = laser_ab
	laser_ang += deg_to_rad(a.spin) * dt * (1.0 if int(get_instance_id()) % 2 == 0 else -1.0)
	var d = Vector3(-sin(laser_ang), 0, -cos(laser_ang))
	move_with(Vector3.ZERO, 0, dt)
	rig.tick(dt, 0, 1)
	_face(d, dt, 10.0)
	var from = global_position + Vector3(0, 1.3, 0)
	Fx.beam(from, from + d * a.len, Color(1, 0.2, 0.2) if a.get("type") != "void" else Color(0.7, 0.2, 1), 0.06, a.width * 0.5)
	if Engine.get_physics_frames() % 10 == 0:
		for f in foes():
			if f is Actor and f.alive:
				var rel: Vector3 = f.global_position - global_position
				var along = rel.dot(d)
				var side = absf(rel.cross(d).y)
				if along > 0.0 and along < a.len and side < a.width * 0.5 + f.radius:
					f.take_hit(make_hit(a.dmg * 0.4, a.get("type", "light")))
	if laser_t <= 0.0:
		state = "recover"; recover_t = 0.5

func _on_death(src: Actor) -> void:
	if tele and is_instance_valid(tele): tele.queue_free()
	_woods_death()
	Sfx.play_at("death", global_position, -4)
	if hp_bar: hp_bar.visible = false
	if death_burst.size() > 0:
		var db = death_burst
		Fx.ring(global_position, db.radius, Color(0.6, 0.9, 0.2) if db.get("type") == "void" else Color(1, 0.5, 0.2), 0.5)
		Fx.burst(global_position + Vector3(0, 1, 0), Color(0.6, 0.9, 0.2), 18, 5)
		for f in foes():
			if f is Actor and f.alive and flat_dist(f.global_position, global_position) <= db.radius + f.radius:
				f.take_hit(make_hit(db.dmg, db.get("type", "void"), db.get("status", {})))
		if db.has("cloud"):
			var z = Zone.new()
			z.mode = "tick"; z.radius = db.radius * 0.7; z.dur = db.cloud; z.tick = 0.5; z.team = team; z.color = Color(0.5, 0.8, 0.2); z.src = self
			z.deliver = func(t): t.take_hit(make_hit(0.4, "void", {"poison": [0.5, 4.0]}))
			z.start(global_position)
	if team == "enemy" and revive_chance > 0.0 and not revived and randf() < revive_chance and not statuses.has("burn") and not (last_dmg_type in ["fire", "holy"]):
		reviving = true
		revive_t = 3.5
		return
	revive_t = 0.0
	if src is Player or (src is Enemy and src.team == "player") or team == "enemy":
		if Game.world and Game.world.has_method("on_enemy_killed"):
			Game.world.on_enemy_killed(self)
	# src / owner / last_hit_by can be freed by now (an ally that expired, a corpse that sank): check first
	if not is_instance_valid(src): src = null
	if not is_instance_valid(last_hit_by): last_hit_by = null
	if src is Player: src.on_kill(self)
	elif src is Enemy and is_instance_valid(src.owner_actor) and src.owner_actor is Player: src.owner_actor.on_kill(self)
	elif Game.player and last_hit_by is Player: Game.player.on_kill(self)

# ------------------------------------------------------------------ v0.8 Deeper Woods (woodslogic)
func _woods() -> Node:
	return Game.world.get("woods") if Game.world else null

func _water_depth() -> float:
	var w = _woods()
	return w.depth_at(global_position) if w else 0.0

## Grasper: hides under the soil (untargetable, invisible), tunnels toward its target in hops, erupts when close.
func _burrow(silent := false) -> void:
	burrowed = true
	burrow_t = 0.0
	disguised = true
	invuln = 0.5
	if rig: rig.visible = false
	if not silent:
		Fx.dust(global_position, 8, 1.0)
		Sfx.play_at("grasp", global_position, -10, 0.8)

func _erupt() -> void:
	burrowed = false
	burrow_t = 0.0
	disguised = false
	invuln = 0.0
	if rig: rig.visible = true
	var w = _woods()
	if w: w.hand_burst(global_position)
	else: Fx.burst(global_position + Vector3(0, 0.4, 0), Color(0.9, 0.85, 0.72), 16, 4.0, 0.5)
	Sfx.play_at("grasp", global_position, -2)
	state = "recover"; recover_t = 0.55
	ab_cd[0] = minf(ab_cd[0], 0.4) if not ab_cd.is_empty() else 0.0

func _burrow_tick(dt: float) -> bool:
	var bc: Dictionary = def.get("burrow", {})
	burrow_t += dt
	if burrowed:
		invuln = 0.3
		move_with(Vector3.ZERO, 0.0, dt)
		if not aware or target == null or not is_instance_valid(target) or not target.alive: return true
		var d = dist_to(target)
		var wake_r: float = bc.get("wake", 6.5)
		if d <= wake_r and burrow_t > 0.5:
			_erupt()
		elif burrow_t > 1.3 and d < 34.0:
			# tunnel: reappear (still hidden) a hop closer, kicking up soil where it went
			var hop: float = minf(bc.get("hop", 6.0), maxf(d - 3.5, 0.0))
			if hop > 0.5:
				var dest = global_position + flat_dir(global_position, target.global_position) * hop
				if Game.world.has_method("clamp_to_floor"): dest = Game.world.clamp_to_floor(dest)
				global_position = dest
				Fx.dust(global_position, 6, 0.8)
			burrow_t = 0.0
		return true
	if state == "chase" and burrow_t > float(bc.get("surface", 7.0)) and target and is_instance_valid(target) and dist_to(target) > 4.5:
		_burrow()
		return true
	return false

## Eel Mother: under the flood it is sunk and hard to hurt; it rises to strike; stranded on dry stone it is slow and soft.
func _swim_tick(_dt: float) -> void:
	var deep = _water_depth() >= 0.45
	var striking = state in ["windup", "recover"] or charge_t > 0.0
	submerged = deep and not striking
	if rig: rig.position.y = lerpf(rig.position.y, -0.9 if submerged else 0.0, 0.2)
	dmg_taken_mult = 0.5 if submerged else (1.0 if deep else 1.5)

## Picker: grabs loose loot nearby, snatches silver, then runs; escapes with it after a while unless killed.
func _picker_tick(dt: float) -> bool:
	var pc: Dictionary = def.get("picker", {})
	var p = Game.player
	if carried_silver > 0 or not carried_loot.is_empty():
		flee_t += dt
		if p and is_instance_valid(p):
			var away = flat_dir(p.global_position, global_position)
			var dir = away
			if Game.world.has_method("clamp_to_floor"):
				var probe = Game.world.clamp_to_floor(global_position + away * 3.0)
				if probe.distance_to(global_position) < 1.0: dir = away.cross(Vector3.UP) * strafe_dir
			move_with(dir, eff_speed() * 0.85, dt)
			rig.tick(dt, Vector2(velocity.x, velocity.z).length(), speed_base)
			_face(dir, dt, 8.0)
			if flee_t > float(pc.get("flee", 22.0)) and dist_to(p) > 14.0:
				Game.msg("The Picker slipped away with what it took.", Color(1, 0.6, 0.4))
				Fx.burst(global_position + Vector3(0, 1, 0), Color(0.6, 0.55, 0.4), 14, 3)
				carried_silver = 0; carried_loot.clear()
				alive = false
				remove_from_group("team_" + team)
				queue_free()
				return true
		_post_move(dt)
		return true
	# look for loose loot
	loot_scan_t -= dt
	if loot_scan_t <= 0.0:
		loot_scan_t = 0.6
		loot_target = null
		var best = float(pc.get("grab_r", 9.0))
		for n in Game.world.get_children():
			if n is Loot and n.kind in ["item", "silver"] and n.landed:
				var dd = global_position.distance_to(n.global_position)
				if dd < best: best = dd; loot_target = n
	if loot_target and is_instance_valid(loot_target):
		var dl = flat_dist(global_position, loot_target.global_position)
		if dl < 1.3:
			var l: Loot = loot_target
			carried_loot.append({"kind": l.kind, "item": l.item, "amount": l.amount})
			Game.msg("A Picker takes %s and runs!" % (l.item.get("name", "something") if l.kind == "item" else "the silver"), Color(1, 0.7, 0.4))
			l.queue_free(); loot_target = null; flee_t = 0.0
			return true
		var dir2 = _steer_to(loot_target.global_position, dt)
		move_with(dir2, eff_speed(), dt)
		rig.tick(dt, Vector2(velocity.x, velocity.z).length(), speed_base)
		_face(dir2, dt, 8.0)
		_post_move(dt)
		return true
	return false

func _follow_tick(dt: float) -> void:
	# the escort pilgrim walks behind its owner, never fights; waits where it stands until found
	if owner_actor and is_instance_valid(owner_actor):
		_follow_owner(dt)
	else:
		move_with(Vector3.ZERO, 0.0, dt)
		rig.tick(dt, 0.0)
	_update_hp_bar()

func _fire_proj_from(origin: Vector3, d: Vector3, a: Dictionary, col: Color, on_hit: Callable = Callable()) -> void:
	var pr = Projectile.new()
	pr.speed = a.get("speed", 12.0)
	pr.life = a.get("range", 20.0) / pr.speed
	pr.src = self
	pr.team = team
	var ty: String = a.get("type", "phys")
	var wr = weakref(self)
	var h0 = make_hit(a.get("dmg", 1.0), ty, _statuses(a))
	h0.erase("src")
	pr.deliver = func(tt):
		var me = wr.get_ref()
		if me and me.alive: tt.take_hit(me.make_hit(a.get("dmg", 1.0), ty, me._statuses(a)))
		else: tt.take_hit(h0.duplicate(true))
		if on_hit.is_valid(): on_hit.call(tt)
	pr.hit_radius = 0.4
	pr.setup(origin, d, col, 0.2)

func _resolve_woods(a: Dictionary) -> void:
	match a.kind:
		"grasp":
			var w = _woods()
			for gp in multi_pos:
				if w: w.hand_burst(gp)
				else: Fx.burst(gp + Vector3(0, 0.4, 0), Color(0.9, 0.85, 0.72), 16, 4.0, 0.5)
				Fx.ring(gp, a.radius, Color(0.95, 0.85, 0.6), 0.35)
				for f in foes():
					if f is Actor and f.alive and f.invuln <= 0.0 and flat_dist(f.global_position, gp) <= a.radius + f.radius * 0.5:
						f.take_hit(make_hit(a.get("dmg", 0.8), "phys"))
						if Enemy.root_ok(f): Enemy.root(f, a.get("root", 1.4), self)
			Sfx.play_at("grasp", global_position, -2)
		"fruit":
			var pts = multi_pos.duplicate()
			var hatch: String = a.get("hatch", "")
			var mx: int = int(a.get("hatch_max", 4))
			summons = summons.filter(func(s): return is_instance_valid(s) and s.alive)
			var room = maxi(0, mx - summons.size())
			for gp in pts:
				Fx.ring(gp, a.radius, Color(1, 0.6, 0.4), 0.35)
				Fx.burst(gp + Vector3(0, 0.3, 0), Color(0.92, 0.86, 0.74), 12, 3.0, 0.4)
				for f in foes():
					if f is Actor and f.alive and flat_dist(f.global_position, gp) <= a.radius + f.radius:
						f.take_hit(make_hit(a.get("dmg", 0.9), "phys", {}, {"stun": 0.2}))
				if hatch != "" and room > 0 and Game.world.has_method("spawn_creature"):
					room -= 1
					var e: Enemy = Game.world.spawn_creature(hatch, gp, level, team)
					if e:
						e.aware = true; e.target = target
						if e.burrowed: e._erupt()
						summons.append(e)
			Sfx.play_at("slam", global_position, -6)
		"sickle":
			var n: int = a.get("count", 1)
			var sp: float = a.get("spread", 0.0)
			var origin = global_position + Vector3(0, 1.2 * def.get("model", {}).get("scale", 1.0) * 0.7, 0)
			for i in n:
				var ang = 0.0
				if n > 1: ang = deg_to_rad(lerpf(-sp / 2.0, sp / 2.0, float(i) / (n - 1)))
				var dirp = lock_dir.rotated(Vector3.UP, ang)
				_fire_proj_from(origin + dirp * 0.7, dirp, a, Color(0.85, 0.85, 0.8))
				# it comes back: a second pass from the far end toward where the thrower stands now
				var far = origin + dirp * float(a.get("range", 18.0))
				var wr = weakref(self)
				get_tree().create_timer(float(a.get("range", 18.0)) / float(a.get("speed", 12.0)) + 0.15).timeout.connect(func():
					var me = wr.get_ref()
					if me == null or not me.alive: return
					var back = Actor.flat_dir(far, me.global_position)
					var ret = a.duplicate(); ret["range"] = far.distance_to(me.global_position)
					me._fire_proj_from(far, back, ret, Color(0.85, 0.85, 0.8)))
			Sfx.play_at("shears", global_position, -4)
		"douse":
			var origin2 = global_position + Vector3(0, 1.2, 0)
			var dur: float = a.get("dur", 7.0)
			var sp_drain: float = a.get("spirit", 15.0)
			_fire_proj_from(origin2 + lock_dir * 0.6, lock_dir, a, Color(1.0, 0.85, 0.45), func(tt):
				if tt is Player:
					tt._unlit = maxf(tt._unlit, dur * 0.25)
					tt.spirit = maxf(0.0, tt.spirit - sp_drain)
					Game.msg("Your lantern gutters.", Color(1, 0.8, 0.5)))
		"snatch":
			Sfx.play_at("swing", global_position, -6)
			var pc: Dictionary = def.get("picker", {})
			for f in foes():
				if f is Actor and f.alive:
					var to: Vector3 = f.global_position - global_position
					to.y = 0
					if to.length() <= a.range + f.radius + 0.4 and lock_dir.angle_to(to.normalized()) < deg_to_rad(80.0):
						var dealt = f.take_hit(make_hit(a.get("dmg", 0.8), "phys", _statuses(a)))
						if dealt > 0.0 and f is Player and not Game.run.is_empty():
							var have: int = int(Game.run.get("silver", 0))
							var amt: int = clampi(int(have * float(pc.get("steal", 0.12))), int(pc.get("steal_min", 6)), int(pc.get("steal_max", 80)))
							amt = mini(amt, have)
							if amt > 0:
								Game.run.silver = have - amt
								carried_silver += amt
								flee_t = 0.0
								Fx.burst(f.global_position + Vector3(0, 1.2, 0), Color(0.9, 0.9, 0.95), 12, 3)
								Game.msg("The Picker snatched %d silver! Kill it to get it back." % amt, Color(1, 0.7, 0.4))
		"pull":
			var w2 = _woods()
			for f in foes():
				if not (f is Actor) or not f.alive: continue
				var rel: Vector3 = f.global_position - global_position
				rel.y = 0
				var along = rel.dot(lock_dir)
				var side = absf(rel.cross(lock_dir).y)
				if along <= 0.0 or along > a.range or side > a.get("width", 1.6) * 0.5 + f.radius: continue
				if f.invuln > 0.0: continue   # dodged through it
				var deep = w2 != null and w2.depth_at(f.global_position) >= 0.85
				f.take_hit(make_hit(a.get("dmg", 0.7) * (1.0 + (float(a.get("drown", 1.0)) if deep else 0.0)), "phys"))
				var pull_d: float = minf(float(a.get("dist", 4.5)), maxf(along - 1.8, 0.0))
				f.knock += -rel.normalized() * sqrt(2.0 * 18.0 * pull_d)
				Fx.beam(global_position + Vector3(0, 1.3, 0), f.global_position + Vector3(0, 1.0, 0), Color(0.6, 0.75, 0.8), 0.35, 0.06)
				Sfx.play_at("splash", f.global_position, -2)
				if (Fx as Script).has_method("splash") and w2 != null and w2.depth_at(f.global_position) > 0.2: (Fx as Script).call("splash", f.global_position, 1.2)
				var root: float = float(a.get("root", 0.8)) + (0.6 if deep else 0.0)
				var fw = weakref(f)
				get_tree().create_timer(0.3).timeout.connect(func():
					var ff = fw.get_ref()
					if ff and ff.alive: Enemy.root(ff, root, null))
				if deep and f is Player:
					f.spirit = maxf(0.0, f.spirit - 20.0)
					Game.msg("Pulled under!", Color(0.5, 0.8, 1.0))
		"flood":
			var w3 = _woods()
			if w3: w3.boss_flood(int(a.get("level", 3)))
			Fx.ring(global_position, 9.0, Color(0.4, 0.7, 1.0), 0.6)
			Sfx.play_at("splash", global_position, 0)

## Roots from the woods (hands, ropes) leave a short grace after they end, so packs of graspers can't chain-root you.
const ROOT_GRACE := 1.6
static func root_ok(a: Actor) -> bool:
	return _now() >= float(a.get_meta("root_free", 0.0))

static func root(a: Actor, dur: float, src: Actor) -> void:
	a.apply_status("bind", dur, 0.0, src)
	a.set_meta("root_free", _now() + dur + ROOT_GRACE)

static func _now() -> float:
	return float(Engine.get_physics_frames()) / float(Engine.physics_ticks_per_second)

func _woods_death() -> void:
	if carried_silver > 0 or not carried_loot.is_empty():
		if carried_silver > 0: Loot.drop(global_position, "silver", carried_silver)
		for c in carried_loot:
			if c.kind == "item": Loot.drop(global_position, "item", c.item)
			elif c.kind == "silver": Loot.drop(global_position, "silver", c.amount)
		Game.msg("The Picker drops what it took.", Color(0.9, 0.9, 0.6))
		carried_silver = 0; carried_loot.clear()
	if cid == "lamplighter_wisp" and Game.player and is_instance_valid(Game.player) and Game.player._unlit > 0.0 and dist_to(Game.player) < 30.0:
		Game.player._unlit = 0.0
		Game.msg("Your lantern flares back.", Color(1, 0.9, 0.6))
