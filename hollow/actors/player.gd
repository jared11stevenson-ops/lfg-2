class_name Player
extends Actor
## The player character: third-person controller, class stats, skill casting, equipment visuals.

signal skill_cast(slot: int)

const BASE_SPEED := 5.6

var class_id = "nazarite"
var rng := RandomNumberGenerator.new()
var cam_pivot: Node3D
var cam_arm: SpringArm3D
var cam: Camera3D
var lantern: OmniLight3D
var yaw := 0.0
var pitch := -0.25
var aim_dir := Vector3.FORWARD
var aim_point := Vector3.ZERO
var move_speed := BASE_SPEED
var cd := [0.0, 0.0, 0.0, 0.0, 0.0]
var cast_slot := -1
var cast_t := 0.0
var cast_total := 0.0
var cast_fired := false
var dodge_t := 0.0
var dodge_cd := 0.0
var dodge_dir := Vector3.ZERO
var dash_t := 0.0
var dash_vel := Vector3.ZERO
var buffs: Array = []
var fury := 0.0
var combo := 0
var still_time := 0.0
var shake := 0.0
var last_skill_tags: Array = []
var flask_cd := 0.0
var flask_charges := 3
var flask_max := 3
var spirit_charges := 2
var spirit_max := 2
var kills_for_flask := 0
var bloodlust := 0
var bloodlust_t := 0.0
var last_breath_cd := 0.0
var jericho_count := 0
var kill_count_total := 0
var fx_t := 0.0
var trail_t := 0.0
var in_combat_t := 0.0
var bot := false
var input_enabled := true
var light_radius := 13.0
var lantern_dim := 1.0
var hitstop_t := 0.0
var sight := false
var dmg_dealt_total := 0.0
var attuned_dread := 0.0
var _unlit := 0.0
var regen_acc := 0.0
# v0.6 masteries & relics
var mcount := {}            # per-skill counters for "every Nth" transforms
var lantern_n := 0
var gate_n := 0
var spell_n := 0
var heaven_n := 0
var fourth_cast_on := false
var frenzy := 0
var seals := 0
var seal_t := 0.0
var harp_t := 0.0
var shield_t := 0.0
var pulse_t := 0.0
var _orbit_until := {}
var charges := [1, 1, 1, 1, 1]       # charge-skills: uses left (transforms with "charges")
var charge_max := [1, 1, 1, 1, 1]

func _ready() -> void:
	team = "player"
	_ready_actor()
	add_to_group("player")
	rng.randomize()
	radius = 0.45
	var cs = CollisionShape3D.new()
	var cap = CapsuleShape3D.new()
	cap.radius = 0.4; cap.height = 1.7
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	var ch: Dictionary = Game.ch()
	class_id = ch["class"]
	level = ch.level
	Mastery.ensure(ch)
	rig = Models.player_rig(class_id, ch.equip, ch.get("looks", {}))
	add_child(rig)
	# camera
	cam_pivot = Node3D.new()
	cam_pivot.top_level = true
	add_child(cam_pivot)
	# v1.0.2: cam_arm only holds the wanted arm length (spring_length; tools and the mouse wheel set it).
	# The camera hangs off the pivot and _update_camera() places it: walls and big occluders pull it in
	# at once, small props and foliage never do, and it eases back out smoothly.
	cam_arm = SpringArm3D.new()
	cam_arm.spring_length = 5.2
	cam_arm.collision_mask = 0
	cam_pivot.add_child(cam_arm)
	_cam_probe = PhysicsShapeQueryParameters3D.new()
	var sh = SphereShape3D.new(); sh.radius = 0.25
	_cam_probe.shape = sh
	_cam_probe.collision_mask = CAM_MASK
	cam = Camera3D.new()
	cam.fov = 68.0
	cam.near = 0.1
	cam.far = 160.0
	cam.h_offset = 0.7
	cam_pivot.add_child(cam)
	cam.position = Vector3(0, 0, cam_arm.spring_length)
	cam.current = true
	lantern = OmniLight3D.new()
	lantern.light_color = Color(1.0, 0.82, 0.55)
	lantern.light_energy = 3.4
	lantern.omni_range = light_radius
	# QA r4 frame cost: in the refuge the campfire already casts the moving shadows; a second dual-paraboloid
	# omni shadow there cost ~15% GPU on Medium for little visible gain. In the woods the lantern keeps them.
	var q: int = Game.settings.get("quality", 1)
	lantern.shadow_enabled = q == 2 or (q == 1 and not (Game.world is Refuge))
	lantern.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
	lantern.shadow_caster_mask = 0xFFFFFFFF & ~Models.HERO_LAYER   # the hero never shadows their own lantern
	lantern.position = Vector3(-0.55, 1.25, -0.3)   # off-hand side, hip-high, a little ahead: lights face/torso, not the scalp
	lantern.omni_attenuation = 1.1
	add_child(lantern)
	Game.player = self
	recalc()
	hp = max_hp
	spirit = max_spirit
	refill_flasks()
	Game.bag_changed.connect(_on_bag_changed)
	capture_mouse(true)

func _on_bag_changed() -> void:
	pass

func capture_mouse(on: bool) -> void:
	if bot or Game.autotest: return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE

# ------------------------------------------------------------------ stats
func equipment() -> Dictionary:
	return Game.ch().equip

func weapon_item() -> Dictionary:
	var w = equipment().get("weapon")
	return w if w != null else {}

func weapon_damage() -> Array:
	var w = weapon_item()
	if w.is_empty(): return [2.0, 4.0]
	var q = 1.0 + float(w.get("q", 0)) / 100.0
	return [w.dmg[0] * q, w.dmg[1] * q]

func weapon_aps() -> float:
	var w = weapon_item()
	return w.get("aps", 1.2)

func weapon_range() -> float:
	var w = weapon_item()
	return minf(w.get("range", 2.2), 4.0) if w.get("range", 2.2) < 10.0 else 2.8

func weapon_range_proj() -> float:
	var w = weapon_item()
	var r: float = w.get("range", 20.0)
	return r if r > 10.0 else 24.0

func weapon_tags() -> Array:
	var w = weapon_item()
	var t: Array = w.get("tags", []).duplicate()
	if w.get("wtype", "") != "": t.append(w.wtype)
	return t

func supports_for(skill_id: String) -> Array:
	var sup: Array = Game.ch().sup.get(skill_id, [])
	return sup.filter(func(v): return v != null and typeof(v) == TYPE_DICTIONARY)

func socket_count() -> int:
	return 2 + (1 if level >= 10 else 0) + (1 if level >= 25 else 0)

func recalc() -> void:
	var ch: Dictionary = Game.ch()
	level = ch.level
	class_id = ch["class"]
	stats.clear()
	var cl: Dictionary = Data.classes[class_id]
	var fx_flags: Array = []
	# gear
	var set_counts = {}
	for slot in ch.equip:
		var it: Dictionary = ch.equip[slot]
		stats.push_all(Items.all_mods(it))
		for f in it.get("fx", []):
			stats.flags[f] = stats.flags.get(f, 0) + 1
		if it.has("set"):
			set_counts[it.set] = set_counts.get(it.set, 0) + 1
	for sid in set_counts:
		var S: Dictionary = Data.items.sets[sid]
		for n in S.bonus:
			if set_counts[sid] >= int(n):
				var b: Dictionary = S.bonus[n]
				stats.push_all(b.mods)
				for f in b.get("fx", []): stats.flags[f] = stats.flags.get(f, 0) + 1
	# passives
	var pm = Passives.mods_for(ch.alloc)
	stats.push_all(pm)
	stats.push_all(Game.hearth_mods())
	stats.push_all(Kindred.player_mods())   # v0.9: a companion's passive (Osric's field repairs)
	Paths.apply_stats(self, ch)   # v1.0.3 paths: the level-24 capstone
	for b in buffs:
		stats.push_all(b.mods)
		for f in b.flags: stats.flags[f] = stats.flags.get(f, 0) + 1
	if not Game.run.is_empty():
		for m in Game.run.get("meals", []): pass
		if Game.run.dmg_bonus != 1.0: stats.push(["dmg", "more", (Game.run.dmg_bonus - 1.0) * 100.0])
	# attributes
	var might: float = cl.stats.might + stats.a("might") + level * 0.6
	var grace: float = cl.stats.grace + stats.a("grace") + level * 0.6
	var faith: float = cl.stats.faith + stats.a("faith") + level * 0.6
	stats.push(["dmg.melee", "inc", might * 0.45])
	stats.push(["dmg.proj", "inc", grace * 0.45])
	stats.push(["dmg.spell", "inc", faith * 0.45])
	stats.push(["crit.chance", "add", grace * 0.03])
	stats.push(["move", "inc", grace * 0.05])
	stats.push(["life", "add", 92.0 + level * 14.0 + might * 2.0])   # QA r3: +22 base, +1/level (first-hour survivability)
	stats.push(["spirit", "add", 40.0 + level * 3.0 + faith * 1.6])
	stats.push(["regen.spirit", "add", 2.0 + faith * 0.05])   # QA r4: casters starved (Prophet 2.4/s -> 3.5/s)
	stats.push(["regen.life", "add", 0.5])
	if stats.flag("blood_for_spirit") or stats.flag("blood_magic"):
		stats.push(["dmg", "more", 25.0 if stats.flag("blood_for_spirit") else 0.0])
	if stats.flag("iron_will"):
		stats.push(["dmg.taken", "more", -15.0])
	var old_max = max_hp
	max_hp = maxf(stats.val("life"), 20.0)
	max_spirit = maxf(stats.val("spirit"), 10.0)
	if hp > max_hp or old_max <= 0: hp = minf(hp, max_hp) if old_max > 0 else max_hp
	spirit = minf(spirit, max_spirit)
	armor = stats.val("armor")
	for t in ["fire", "light", "holy", "void"]:
		res[t] = minf(stats.a("res." + t), 75.0)
	res["phys"] = 0.0
	dmg_taken_mult = stats.m("dmg.taken")
	move_speed = BASE_SPEED * (1.0 + stats.i("move") / 100.0)
	light_radius = 13.0 * (1.0 + stats.a("light") * 0.04)
	sight = stats.flag("sight")
	# flasks from infirmary
	var it = Game.btier("infirmary")
	flask_max = 3 + maxi(it - 1, 0)
	spirit_max = 2 + (1 if it >= 3 else 0)
	flask_charges = mini(flask_charges, flask_max)
	_refresh_charges()
	if rig and is_instance_valid(rig):
		Models.dress(rig, class_id, ch.equip, ch.get("looks", {}))
	if lantern: lantern.omni_range = light_radius * lantern_dim

func refill_flasks() -> void:
	if Game.run.get("nofill", false): return
	flask_charges = flask_max
	spirit_charges = spirit_max

func add_buff(id: String, dur: float, mods: Array, flags: Array, col: Color = Color.WHITE, replace: bool = true) -> void:
	for b in buffs:
		if b.id == id:
			b.t = dur; b.dur = dur
			recalc(); return
	buffs.append({"id": id, "t": dur, "dur": dur, "mods": mods, "flags": flags, "color": col})
	recalc()

func has_buff(id: String) -> bool:
	for b in buffs:
		if b.id == id: return true
	return false

func add_shake(a: float) -> void:
	if Game.settings.get("reduced_motion", false): return   # v1.0 accessibility: no camera shake
	shake = minf(shake + a, 0.8)

## v1.0 haptics (Game.buzz checks the setting): hits taken buzz by weight, crits tick, at most one buzz per gap.
var _buzz_until := 0
func haptic(ms: int, amp: float = -1.0, gap_ms: int = 120) -> void:
	if bot: return
	var now = Time.get_ticks_msec()
	if now < _buzz_until: return
	_buzz_until = now + gap_ms
	Game.buzz(ms, amp)

## v1.0 hold-to-attack off: a tap on the attack button latches it (keeps attacking) until the next tap, a menu,
## death, or 5 s without landing a hit.
var attack_latch := false
var _latch_idle := 0.0
func _tick_latch(dt: float) -> void:
	if Game.settings.get("hold_to_attack", true) or bot:
		attack_latch = false; return
	if not alive or Game.paused_ui or not input_enabled:
		attack_latch = false; return
	if _just_pressed(0):
		attack_latch = not attack_latch; _latch_idle = 0.0
	elif attack_latch:
		_latch_idle += dt
		if _latch_idle > 5.0: attack_latch = false

func hitstop(t: float) -> void:
	hitstop_t = maxf(hitstop_t, t)

# ------------------------------------------------------------------ input
func _unhandled_input(e: InputEvent) -> void:
	if not alive or not input_enabled: return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= e.relative.x * 0.0026
		pitch = clampf(pitch - e.relative.y * 0.0022, -1.1, 0.5)
	if e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not Game.paused_ui:
		capture_mouse(true)
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP:
		cam_arm.spring_length = clampf(cam_arm.spring_length - 0.4, 3.0, 9.0)
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		cam_arm.spring_length = clampf(cam_arm.spring_length + 0.4, 3.0, 9.0)

func _get_move_input() -> Vector2:
	if bot: return bot_move
	return Input.get_vector("move_left", "move_right", "move_fwd", "move_back")

var bot_move = Vector2.ZERO
var bot_cast := [false, false, false, false, false]
var bot_dodge := false

func _pressed(slot: int) -> bool:
	if bot: return bot_cast[slot]
	if Game.paused_ui: return false
	if slot == 0 and attack_latch: return true
	# touch: the on-screen buttons drive the actions; the mouse is never captured on a phone
	if not Game.touch and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED: return false
	return Input.is_action_pressed("skill%d" % (slot + 1))

func _just_pressed(slot: int) -> bool:
	if bot: return bot_cast[slot] and not _bot_prev[slot]
	if Game.paused_ui: return false
	if not Game.touch and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED: return false
	return Input.is_action_just_pressed("skill%d" % (slot + 1))

var _bot_prev := [false, false, false, false, false]
## Input buffer: a skill tapped while a swing/dodge is still running fires as soon as it ends,
## so short phone taps are never swallowed.
var _fire_frac := 0.5
var _wish_len := 0.0
## World-space movement wish this frame (stick / WASD / bot); touch dashes go where the stick points.
var move_wish := Vector3.ZERO
var buffer_slot := -1
var buffer_t := 0.0
const BUFFER_TIME := 0.35
## Touch aim assist: casts snap to the best foe in a forgiving cone around the camera's facing.
var assist_target: Actor = null
const ASSIST_CONE := 60.0
const ASSIST_HUG := 2.6

# ------------------------------------------------------------------ main loop
func _physics_process(dt: float) -> void:
	if hitstop_t > 0.0:
		hitstop_t -= dt
		dt *= 0.15
	_update_camera(dt)
	if not alive:
		rig.tick(dt, 0.0)
		return
	tick_status(dt)
	_tick_timers(dt)
	_update_aim()
	_tick_latch(dt)
	if input_enabled and not Game.paused_ui: _scan_buffer(dt)
	var mv = _get_move_input() if (input_enabled and not Game.paused_ui) else Vector2.ZERO
	var fwd = Vector3(-sin(yaw), 0, -cos(yaw))
	var right = Vector3(cos(yaw), 0, -sin(yaw))
	var wish = (right * mv.x + fwd * -mv.y)
	if wish.length() > 1.0: wish = wish.normalized()
	if bot and bot_move.length() > 0: wish = Vector3(bot_move.x, 0, bot_move.y)
	_wish_len = wish.length()
	move_wish = wish
	# dodge
	if (bot_dodge if bot else Input.is_action_just_pressed("dodge")) and dodge_cd <= 0.0 and can_act() and dodge_t <= 0.0 and input_enabled and not Game.paused_ui:
		_start_dodge(wish)
		bot_dodge = false
	var speed_mult = slow_mult()
	if statuses.has("chill"): pass
	if is_rooted(): speed_mult = 0.0
	if dodge_t > 0.0:
		dodge_t -= dt
		var sp = 11.0 * (1.5 if stats.flag("ghost_step") else 1.0)
		move_with(dodge_dir, sp, dt)
		rig.tick(dt, 0.0)
		face(dodge_dir, dt, 20.0)
	elif dash_t > 0.0:
		dash_t -= dt
		move_with(dash_vel.normalized(), dash_vel.length(), dt)
		rig.tick(dt, 0.0)
		face(dash_vel, dt, 20.0)
	elif not can_act():
		move_with(Vector3.ZERO, 0.0, dt)
		rig.tick(dt, 0.0)
	else:
		var casting = cast_slot >= 0
		var cm = 1.0
		if casting:
			cm = 0.4
		var spd = move_speed * speed_mult * cm
		move_with(wish, spd, dt)
		var flat_v = Vector2(velocity.x, velocity.z).length()
		rig.tick(dt, flat_v, move_speed)
		if casting or _any_pressed():
			face(aim_dir, dt, 18.0)
		elif wish.length() > 0.1:
			face(wish, dt, 12.0)
		if flat_v < 0.3: still_time += dt
		else: still_time = 0.0
		_handle_casting(dt)
		_handle_flasks()
	_tick_fx(dt)

func _any_pressed() -> bool:
	for i in 5:
		if _pressed(i): return true
	return false

func face(d: Vector3, dt: float, rate: float) -> void:
	if d.length() < 0.01: return
	var target = atan2(-d.x, -d.z)
	rig.rotation.y = lerp_angle(rig.rotation.y, target, clampf(rate * dt, 0, 1))

func _start_dodge(wish: Vector3) -> void:
	dodge_dir = wish.normalized() if wish.length() > 0.1 else -Vector3(-sin(rig.rotation.y), 0, -cos(rig.rotation.y)) * -1.0
	if wish.length() <= 0.1:
		dodge_dir = Vector3(-sin(rig.rotation.y), 0, -cos(rig.rotation.y))
	dodge_t = 0.34 * (1.3 if stats.flag("ghost_step") else 1.0)
	dodge_cd = 0.7
	invuln = maxf(invuln, 0.3)
	cast_slot = -1
	rig.roll(dodge_t)
	Sfx.play("dodge")
	Paths.on_dodge(self)   # v1.0.3 paths
	if stats.flag("ghost_step"):
		add_buff("ghost_step", 2.0, [["dmg", "more", 25.0]], [], Color(0.8, 0.9, 1))
	if stats.flag("dodge_blast"):
		var tm = {"dmg": {"fire": 20.0 * Data.dmg_scale(level)}, "status": {"burn": [0.8, 4.0]}, "tags": ["spell", "fire", "aoe"], "skill": "", "stun": 0.0, "cull": 0.0, "crit_bonus": 0.0, "src": self, "leech": 0.0}
		Fx.ring(global_position, 3.5, Color(1, 0.5, 0.2), 0.4)
		Fx.burst(global_position + Vector3(0, 0.5, 0), Color(1, 0.5, 0.2), 14, 5)
		for f in Skills.foes_in_radius(self, global_position, 3.5):
			Skills.deliver(self, tm, f, 3.0)

func start_dash(dir: Vector3, dist: float, dur: float, inv: float = 0.0) -> void:
	dash_t = dur
	dash_vel = dir.normalized() * (dist / dur)
	invuln = maxf(invuln, inv)
	cast_slot = -1 if cast_slot < 0 else cast_slot

func _tick_timers(dt: float) -> void:
	invuln = maxf(0.0, invuln - dt)
	dodge_cd = maxf(0.0, dodge_cd - dt)
	flask_cd = maxf(0.0, flask_cd - dt)
	last_breath_cd = maxf(0.0, last_breath_cd - dt)
	for i in 5:
		var was: float = cd[i]
		cd[i] = maxf(0.0, cd[i] - dt * (1.0 + stats.i("cdr") / 100.0))
		if charge_max[i] > 1 and was > 0.0 and cd[i] <= 0.0 and charges[i] < charge_max[i]:
			charges[i] += 1
			if charges[i] < charge_max[i]: cd[i] = _slot_cd(i)
	var expired = false
	for b in buffs:
		b.t -= dt
		if b.t <= 0.0: expired = true
	if expired:
		buffs = buffs.filter(func(b): return b.t > 0.0)
		recalc()
	# regen
	regen_acc += dt
	if regen_acc >= 0.25:
		var rd = regen_acc
		regen_acc = 0.0
		if not stats.flag("death_rides") and hp < max_hp:
			hp = minf(max_hp, hp + stats.val("regen.life") * rd)
		if hp > 0 and stats.a("regen.life") < 0 and false: pass
		spirit = minf(max_spirit, spirit + stats.val("regen.spirit") * rd * (0.5 if cast_slot >= 0 else 1.0))
		if stats.a("regen.life") < 0.0 and has_buff("spirit_of_the_lord"):
			pass
		if hp <= 1.0 and alive and stats.val("regen.life") < 0:
			hp = 1.0
	# fury decay
	if fury > 0.0:
		in_combat_t += dt
		if in_combat_t > 4.0: fury = maxf(0.0, fury - 8.0 * dt)
	Paths.tick(self, dt)   # v1.0.3 paths
	if bloodlust > 0:
		bloodlust_t -= dt
		if bloodlust_t <= 0: bloodlust = 0; recalc()
	# berserk life drain should not kill: handled in regen clamp above

func _update_aim() -> void:
	# camera forward → ray to world
	var vp = get_viewport()
	var from = cam.global_position
	var dirv = -cam.global_transform.basis.z
	if vp and not bot:
		var c = vp.get_visible_rect().size * 0.5
		c.x += 0.0
		from = cam.project_ray_origin(c)
		dirv = cam.project_ray_normal(c)
	var to = from + dirv * 60.0
	var space = get_world_3d().direct_space_state
	if bot:
		aim_dir = Vector3(-sin(yaw), 0, -cos(yaw))
		aim_point = global_position + aim_dir * 8.0
		if Game.touch: _aim_assist()
		return
	var q = PhysicsRayQueryParameters3D.create(from, to, 1)
	var r = space.intersect_ray(q)
	if r.is_empty():
		# intersect ground plane
		if absf(dirv.y) > 0.001:
			var t = -from.y / dirv.y
			if t > 0 and t < 60: aim_point = from + dirv * t
			else: aim_point = global_position + Vector3(-sin(yaw), 0, -cos(yaw)) * 12.0
		else:
			aim_point = global_position + Vector3(-sin(yaw), 0, -cos(yaw)) * 12.0
	else:
		aim_point = r.position
	aim_point.y = 0.0
	var d = aim_point - global_position
	d.y = 0
	if d.length() < 1.5:
		aim_dir = Vector3(-sin(yaw), 0, -cos(yaw))
	else:
		aim_dir = d.normalized()
	if Game.touch: _aim_assist()

func _assist_range() -> float:
	var sid: String = Game.ch().slots[0] if Game.ch().slots.size() > 0 else ""
	var def: Dictionary = Data.skills.get(sid, {})
	if "melee" in def.get("tags", []): return 7.5
	return minf(float(def.get("range", 20.0)), 20.0)

func _aim_assist() -> void:
	var fwd = Vector3(-sin(yaw), 0, -cos(yaw))
	var rng_ = _assist_range()
	var best: Actor = null
	var bs = 1e9
	for f in get_tree().get_nodes_in_group("team_enemy"):
		if not (f is Actor) or not f.alive: continue
		if f is Enemy and (f.disguised or f.asleep): continue
		var to: Vector3 = f.global_position - global_position
		to.y = 0
		var dd = to.length()
		if dd > rng_ + f.radius: continue
		var ang = rad_to_deg(fwd.angle_to(to.normalized())) if dd > 0.3 else 0.0
		if ang > ASSIST_CONE and dd > ASSIST_HUG + f.radius: continue
		var score = dd + ang * 0.06 - (2.0 if f == assist_target else 0.0) + (10.0 if f.dmg_taken_mult < 0.2 else 0.0)
		if score < bs: bs = score; best = f
	assist_target = best
	if best:
		var td = best.global_position - global_position
		td.y = 0
		if td.length() > 0.2: aim_dir = td.normalized()
		aim_point = Vector3(best.global_position.x, 0.0, best.global_position.z)

func aim_distance() -> float:
	return Vector2(aim_point.x - global_position.x, aim_point.z - global_position.z).length()

## v1.0.2 follow camera: walls (layer 1) and big occluders (Props.CAM_LAYER) shorten the arm; small props
## and foliage are ignored. In: instant (never see through a wall). Out: eased (no snapping back).
const CAM_MASK := 1 | Props.CAM_LAYER
const CAM_MARGIN := 0.3
const CAM_MIN := 0.6
const CAM_EASE_OUT := 4.0
var _cam_probe: PhysicsShapeQueryParameters3D
var _arm_len := -1.0
const CAM_LIFT_BELOW := 2.8   # v1.0.3: arm shorter than this tries the raised view
const CAM_LIFT_ANG := 0.75    # how much higher the raised view looks down (radians)
var _lift := 0.0
var _lift_len := -1.0

func _arm_free_length(want: float, local_dir: Vector3 = Vector3(0, 0, 1)) -> float:
	if not is_inside_tree() or _cam_probe == null: return want
	var space := get_world_3d().direct_space_state
	if space == null: return want
	_cam_probe.transform = Transform3D(Basis(), cam_pivot.global_position)
	_cam_probe.motion = (cam_pivot.global_transform.basis * local_dir).normalized() * want
	var r := space.cast_motion(_cam_probe)
	if r.size() < 2 or r[0] >= 1.0: return want
	return clampf(want * r[0] - CAM_MARGIN, CAM_MIN, want)

func _update_camera(dt: float) -> void:
	var base = global_position + Vector3(0, 1.6, 0)
	var snapped_pivot := cam_pivot.global_position.distance_to(base) >= 5.0
	cam_pivot.global_position = base if snapped_pivot else cam_pivot.global_position.lerp(base, clampf(dt * 14.0, 0, 1))
	if not bot:
		cam_pivot.rotation = Vector3(pitch, yaw, 0)
	var free_len := _arm_free_length(cam_arm.spring_length)
	if _arm_len < 0.0 or snapped_pivot or free_len < _arm_len:
		_arm_len = free_len
	else:
		_arm_len = lerpf(_arm_len, free_len, 1.0 - exp(-CAM_EASE_OUT * dt))
	# v1.0.3: backed against a wall, the camera rises over the hero (a steeper, higher view) instead of
	# pressing into their back; it eases back down when there is room behind again.
	var lift_target := 0.0
	if _arm_len < CAM_LIFT_BELOW:
		var alt_len := _arm_free_length(cam_arm.spring_length, Vector3(0, sin(CAM_LIFT_ANG), cos(CAM_LIFT_ANG)))
		if alt_len > _arm_len + 0.8: lift_target = 1.0
	_lift = lerpf(_lift, lift_target, 1.0 - exp(-5.0 * dt))
	if _lift > 0.01:
		var ang := CAM_LIFT_ANG * _lift
		var alt := _arm_free_length(cam_arm.spring_length, Vector3(0, sin(ang), cos(ang)))
		_lift_len = alt if _lift_len < 0.0 or alt < _lift_len else lerpf(_lift_len, alt, 1.0 - exp(-CAM_EASE_OUT * dt))
		var L := lerpf(_arm_len, _lift_len, _lift)
		cam.position = Vector3(0, sin(ang), cos(ang)) * L
		cam.rotation = Vector3(-ang, 0, 0)
	else:
		_lift_len = -1.0
		cam.position = Vector3(0, 0, _arm_len)
		cam.rotation = Vector3.ZERO
	if shake > 0.0:
		shake = maxf(0.0, shake - dt * 1.5)
		cam.h_offset = 0.7 + randf_range(-1, 1) * shake * 0.3
		cam.v_offset = randf_range(-1, 1) * shake * 0.3
	else:
		cam.h_offset = 0.7; cam.v_offset = 0.0
	# lantern flicker
	if lantern:
		var fl = 1.0 + sin(Time.get_ticks_msec() * 0.011) * 0.04 + sin(Time.get_ticks_msec() * 0.027) * 0.03
		_unlit = maxf(_unlit - get_process_delta_time() * 0.25, 0.0)
		var sn = 0.3 if _unlit > 0.0 else 1.0
		lantern.light_energy = 3.4 * fl * lantern_dim * sn
		lantern.omni_range = light_radius * lantern_dim * sn
		if rig: lantern.position = Basis(Vector3.UP, rig.rotation.y) * Vector3(-0.55, 1.25, -0.3)

# ------------------------------------------------------------------ casting
func _scan_buffer(dt: float) -> void:
	buffer_t = maxf(0.0, buffer_t - dt)
	for i in 5:
		if _just_pressed(i) and (cast_slot >= 0 or dodge_t > 0.0 or dash_t > 0.0 or not can_act()):
			buffer_slot = i; buffer_t = BUFFER_TIME
	if bot:
		for i in 5: _bot_prev[i] = bot_cast[i]

func _handle_casting(dt: float) -> void:
	if cast_slot >= 0:
		cast_t -= dt
		# melee swings connect a little before the midpoint (snappier on a phone); spells keep 50%
		if not cast_fired and cast_t <= cast_total * (1.0 - _fire_frac):
			cast_fired = true
			var sid: String = Game.ch().slots[cast_slot]
			var def: Dictionary = Data.skills[sid]
			fourth_cast_on = _free4_pending
			if fourth_cast_on: Mastery.mark("fourth_cast"); Fx.ring(global_position, 2.4, Color(1, 0.85, 0.5), 0.4)
			Skills.execute(self, sid, cast_slot)
			fourth_cast_on = false
			_free4_pending = false
			skill_cast.emit(cast_slot)
			if stats.flag("heaven_fire") and "spell" in def.get("tags", []):
				heaven_n += 1
				if heaven_n % 3 == 0: _heaven_fire()
			# jericho: every 7th skill free shockwave
			if stats.flag("jericho"):
				jericho_count += 1
				if jericho_count >= 7:
					jericho_count = 0
					_free_shockwave()
			in_combat_t = 0.0
		# recovery cancel: once the hit is out, moving away ends the last stretch of the swing
		if cast_fired and _wish_len > 0.5 and cast_t < cast_total * 0.3 and not _any_pressed() and buffer_t <= 0.0:
			cast_t = 0.0
		if cast_t <= 0.0:
			cast_slot = -1
		return
	if not input_enabled or Game.paused_ui: return
	if buffer_t > 0.0 and buffer_slot >= 0:
		var bs = buffer_slot
		buffer_slot = -1; buffer_t = 0.0
		if try_cast(bs): return
	for i in 5:
		if _pressed(i):
			if try_cast(i): break

func try_cast(slot: int) -> bool:
	if cast_slot >= 0 or dodge_t > 0.0 or not can_act() or not alive: return false
	var sid: String = Game.ch().slots[slot]
	if sid == "" or not Data.skills.has(sid): return false
	if charge_max[slot] > 1:
		if charges[slot] <= 0: return false
	elif cd[slot] > 0.0: return false
	var def: Dictionary = Paths.eff(sid)   # v1.0.3 paths
	var sup = Skills.supports_of(self, sid)
	var cost = Skills.cost_of(self, sid, sup)
	# Staff of Horeb: every 4th spell is free and 50% stronger
	var free4 := false
	if stats.flag("fourth_cast") and "spell" in def.get("tags", []) and (cost > 0.0 or def.get("cd", 0) > 0):
		if (spell_n + 1) % 4 == 0: free4 = true; cost = 0.0
	var life_cost: bool = stats.flag("blood_magic") or stats.flag("blood_for_spirit") or "blood" in sup.flags
	var lc: float = def.get("life_cost", 0.0) * max_hp
	if cost > 0.0:
		if life_cost:
			if hp <= cost * 1.0 + 2.0: return false
		elif spirit < cost:
			return false
	if lc > 0.0 and hp <= lc + 2.0: return false
	if cost > 0.0:
		if life_cost: hp -= cost
		else: spirit -= cost
	if lc > 0.0: hp -= lc
	if stats.flag("fourth_cast") and "spell" in def.get("tags", []) and (def.get("cost", 0) > 0 or def.get("cd", 0) > 0):
		spell_n += 1
	_free4_pending = free4
	cast_total = Skills.cast_time(self, sid, sup)
	cast_t = cast_total
	cast_slot = slot
	cast_fired = false
	_fire_frac = 0.42 if "melee" in def.get("tags", []) else 0.5
	var cdv: float = def.get("cd", 0.0)
	if charge_max[slot] > 1:
		charges[slot] -= 1
		if cd[slot] <= 0.0: cd[slot] = cdv * (1.0 + sup.cast_inc / 200.0)
		Mastery.mark("charges")
	else:
		cd[slot] = cdv * (1.0 + sup.cast_inc / 200.0) if cdv > 0.0 else 0.0
	face(aim_dir, 1.0, 100.0)
	return true

func _free_shockwave() -> void:
	var tm = {"dmg": {"phys": 40.0 * Data.dmg_scale(level) * stats.tagged_more("dmg", ["aoe"])}, "status": {}, "tags": ["attack", "aoe"], "skill": "", "stun": 0.8, "cull": 0.0, "crit_bonus": 0.0, "src": self, "leech": 0.0}
	Fx.ring(global_position, 7.0, Color(1, 0.8, 0.4), 0.5)
	Fx.shake(0.3)
	for f in Skills.foes_in_radius(self, global_position, 7.0):
		Skills.deliver(self, tm, f, 6.0)

func refund_cooldowns(sec: float) -> void:
	for i in 5: cd[i] = maxf(0.0, cd[i] - sec)

# ------------------------------------------------------------------ flasks
func _handle_flasks() -> void:
	if Game.paused_ui: return
	if Input.is_action_just_pressed("flask1") or (bot and bot_flask):
		use_life_flask(); bot_flask = false
	if Input.is_action_just_pressed("flask2"):
		use_spirit_flask()

var bot_flask = false

func use_life_flask() -> bool:
	if flask_charges <= 0 or hp >= max_hp or flask_cd > 0.0: return false
	flask_charges -= 1
	flask_cd = 0.6
	var pct = 0.5 + 0.05 * float(maxi(Game.btier("infirmary") - 1, 0)) * 2.5   # QA r3: 45% -> 50%
	heal(max_hp * pct)
	Sfx.play("pickup", 0.0, 0.7)
	Fx.burst(global_position + Vector3(0, 1, 0), Color(0.3, 1, 0.5), 12, 3)
	return true

func use_spirit_flask() -> bool:
	if spirit_charges <= 0 or spirit >= max_spirit or flask_cd > 0.0: return false
	spirit_charges -= 1
	flask_cd = 0.6
	spirit = minf(max_spirit, spirit + max_spirit * 0.6)
	Sfx.play("pickup", 0.0, 1.3)
	Fx.burst(global_position + Vector3(0, 1, 0), Color(0.4, 0.6, 1), 12, 3)
	return true

# ------------------------------------------------------------------ passive effects / events
func _tick_fx(dt: float) -> void:
	fx_t += dt
	_tick_relics(dt)
	if stats.flag("hallowed_trail") or stats.flag("holy_ground"):
		trail_t += dt
		if trail_t >= 0.8 and velocity.length() > 1.0 or (stats.flag("holy_ground") and trail_t >= 1.0):
			trail_t = 0.0
			if stats.flag("hallowed_trail"):
				var z = Zone.new()
				z.radius = 2.0; z.dur = 3.5; z.tick = 0.5; z.color = Color(1, 0.95, 0.6); z.team = "player"; z.src = self
				var tm = {"dmg": {"holy": 6.0 * Data.dmg_scale(level) * 1.0}, "status": {}, "tags": ["spell", "holy", "aoe"], "skill": "", "stun": 0.0, "cull": 0.0, "crit_bonus": 0.0, "src": self, "leech": 0.0}
				z.deliver = func(t): Skills.deliver(self, tm, t)
				z.start(global_position)
				if hp < max_hp: heal(max_hp * 0.006)
	if fx_t >= 1.0:
		fx_t = 0.0
		if stats.flag("holy_ground"):
			var tm2 = {"dmg": {"holy": 8.0 * Data.dmg_scale(level)}, "status": {}, "tags": ["spell", "holy", "aoe"], "skill": "", "stun": 0.0, "cull": 0.0, "crit_bonus": 0.0, "src": self, "leech": 0.0}
			Fx.ring(global_position, 4.0, Color(1, 0.95, 0.6), 0.6)
			for f in Skills.foes_in_radius(self, global_position, 4.0):
				Skills.deliver(self, tm2, f)
			heal(max_hp * 0.01)
		if stats.flag("serpent_heal"):
			var n = 0
			for f in Skills.foes_in_radius(self, global_position, 9.0):
				if f.statuses.has("poison"): n += 1
			if n > 0: heal(max_hp * 0.02 * minf(n, 5))
		if stats.flag("curse_spread"):
			for f in Skills.foes_in_radius(self, global_position, 14.0):
				if f.statuses.has("wither"):
					for g in Skills.foes_in_radius(self, f.global_position, 5.0):
						if g != f and not g.statuses.has("wither"): g.apply_status("wither", 4.0, 0.0, self)
		if stats.flag("attrition"):
			for f in Skills.foes_in_radius(self, global_position, 8.0):
				if not f.statuses.is_empty() and (f.statuses.has("poison") or f.statuses.has("bleed") or f.statuses.has("burn") or f.statuses.has("plague")):
					var dr = f.max_hp * 0.01
					f._raw_damage(dr, "void", self, "", true)
					heal(dr * 0.5)
		if stats.flag("fury_locks"):
			if in_combat_t > 3.0: fury = maxf(0.0, fury - 3.0)
		# life drain from berserk etc. (negative regen): apply as damage that cannot kill
		var rl = stats.val("regen.life")
		if rl < 0.0:
			hp = maxf(1.0, hp + rl)

func on_dealt(target: Actor, hit: Dictionary, dealt: float, tmpl: Dictionary) -> void:
	dmg_dealt_total += dealt
	in_combat_t = 0.0
	_latch_idle = 0.0
	if hit.get("crit", false): haptic(14, 0.35, 300)
	if has_meta("temper_hits"): Kindred.temper_hit(self, hit)   # v0.9 Osric's Temper: counts the crits it granted
	Sfx.play_at("crit" if hit.get("crit", false) else "hit", target.global_position, -4)
	var leech: float = stats.a("leech") + tmpl.get("leech", 0.0)
	if stats.flag("death_rides"): leech *= 2.0
	if stats.flag("legion"): leech = 0.0
	if stats.flag("last_stand") and hp < max_hp * 0.35: leech += 8.0
	if leech > 0.0: heal(dealt * leech / 100.0)
	if "melee" in tmpl.tags:
		fury = minf(100.0, fury + (4.0 if stats.flag("fury_double") else 2.0))

func on_kill(e: Actor) -> void:
	kill_count_total += 1
	Paths.on_kill(self, e)   # v1.0.3 paths
	if e.has_meta("mark_burst"):
		var mb: Array = e.get_meta("mark_burst")
		e.remove_meta("mark_burst")
		var tm0 = {"dmg": {"phys": 1.0}, "status": {}, "tags": ["attack", "aoe"], "skill": "lions_mark", "stun": 0.0, "cull": 0.0, "crit_bonus": 0.0, "src": self, "leech": 0.0, "mdef": {}, "mflags": []}
		Skills._burst(self, tm0, e, [], float(mb[0]), float(mb[1]))
		Mastery.mark("mark_burst")
	if stats.flag("war_frenzy"):
		frenzy = mini(frenzy + 1, 5)
		buffs = buffs.filter(func(b): return b.id != "war_frenzy")
		add_buff("war_frenzy", 6.0, [["aspd", "inc", 6.0 * frenzy], ["dmg", "more", 4.0 * frenzy]], [], Color(0.9, 0.25, 0.2))
		Mastery.mark("war_frenzy")
	Game.ch().kills += 1
	var ol = stats.a("onkill.life")
	var os = stats.a("onkill.spirit")
	if ol > 0: heal(ol)
	if os > 0: spirit = minf(max_spirit, spirit + os)
	kills_for_flask += 1
	if kills_for_flask >= 5:
		kills_for_flask = 0
		if flask_charges < flask_max: flask_charges += 1
		elif spirit_charges < spirit_max: spirit_charges += 1
	if stats.flag("rampage"): refund_cooldowns(1.5)
	if stats.flag("death_tithe"): heal(max_hp * 0.04)
	if stats.flag("bloodlust"):
		bloodlust = mini(bloodlust + 1, 10); bloodlust_t = 6.0
		stats.push(["aspd", "inc", 0.0])
	if stats.flag("ignite_explode") and e.statuses.has("burn"):
		var tm = {"dmg": {"fire": e.max_hp * 0.25}, "status": {}, "tags": ["spell", "fire", "aoe"], "skill": "", "stun": 0.0, "cull": 0.0, "crit_bonus": 0.0, "src": self, "leech": 0.0}
		Fx.ring(e.global_position, 3.5, Color(1, 0.5, 0.2), 0.4)
		Fx.burst(e.global_position + Vector3(0, 1, 0), Color(1, 0.5, 0.2), 16, 5)
		for f in Skills.foes_in_radius(self, e.global_position, 3.5):
			if f != e: Skills.deliver(self, tm, f)
	if stats.flag("plague_spread") or stats.flag("attrition"):
		if e.statuses.has("poison") or e.statuses.has("plague") or e.statuses.has("wither"):
			for f in Skills.foes_in_radius(self, e.global_position, 5.0):
				if f != e:
					f.apply_status("poison", 5.0, 3.0 * Data.dmg_scale(level), self)
	if stats.flag("legion") and e.last_dmg_type == "holy":
		spawn_ally("bound_spirit", e.global_position, 12.0, {"dmg": {"holy": 14.0 * Data.dmg_scale(level)}})
	if stats.flag("pack_leader") and rng.randf() < 0.2:
		spawn_ally("spirit_wolf", e.global_position, 10.0, {"dmg": {"phys": 12.0 * Data.dmg_scale(level)}})
	if stats.flag("thousand_men") and kill_count_total % 10 == 0:
		var wd = weapon_damage()
		var tm2 = {"dmg": {"phys": (wd[0] + wd[1]) * 0.75}, "status": {}, "tags": ["attack", "melee", "aoe"], "skill": "", "stun": 0.5, "cull": 0.0, "crit_bonus": 0.0, "src": self, "leech": 0.0}
		Fx.ring(global_position, 6.0, Color(0.9, 0.8, 0.5), 0.5)
		Fx.shake(0.3)
		for f in Skills.foes_in_radius(self, global_position, 6.0): Skills.deliver(self, tm2, f, 5.0)

# ------------------------------------------------------------------ v0.6 relics & masteries
var _free4_pending := false

func _slot_cd(i: int) -> float:
	var sid: String = Game.ch().slots[i]
	if sid == "" or not Data.skills.has(sid): return 0.0
	return float(Paths.eff(sid).get("cd", 0.0))   # v1.0.3 paths

## Charge counts follow the slotted skills' transforms (called from recalc).
func _refresh_charges() -> void:
	var ch: Dictionary = Game.ch()
	for i in 5:
		var sid: String = ch.slots[i] if i < ch.slots.size() else ""
		var mx := 1
		if sid != "" and Data.skills.has(sid): mx = maxi(1, int(Paths.eff(sid).get("charges", 1)))   # v1.0.3 paths
		if mx != charge_max[i]:
			charges[i] = mx if cd[i] <= 0.0 else mx - 1
			charge_max[i] = mx

func add_shield(amount: float, dur: float) -> void:
	shield = maxf(shield, amount)
	shield_t = dur
	Fx.ring(global_position, 1.8, Color(0.75, 0.85, 1.0), 0.4)
	Fx.burst(global_position + Vector3(0, 1.2, 0), Color(0.75, 0.85, 1.0), 10, 3, 0.5)

## Buff transforms that strike around you every second while the buff lasts.
func set_buff_pulse(id: String, tmpl: Dictionary, r: float) -> void:
	for b in buffs:
		if b.id == id: b["pulse"] = {"tmpl": tmpl, "r": r}

func orbit_ready(sid: String, dur: float) -> bool:
	var now = Time.get_ticks_msec()
	if now < int(_orbit_until.get(sid, 0)): return false
	_orbit_until[sid] = now + int(dur * 1000.0)
	return true

func _heaven_fire() -> void:
	var best: Actor = null
	var bd = 16.0
	for f in Skills.foes_in_radius(self, global_position, 16.0):
		var d = global_position.distance_to(f.global_position)
		if d < bd: bd = d; best = f
	if best == null: return
	var amt = 26.0 * Data.dmg_scale(level) * (1.0 + stats.tagged_inc("dmg", ["spell", "fire", "aoe"]) / 100.0) * stats.m("dmg") * stats.m("dmg.spell")
	var tm = {"dmg": {"fire": amt}, "status": {"burn": [0.6, 4.0]}, "tags": ["spell", "fire", "aoe"], "skill": "", "stun": 0.0, "cull": 0.0, "crit_bonus": 0.0, "src": self, "leech": 0.0, "secondary": true}
	var z = Zone.new()
	z.mode = "delayed"; z.radius = 2.8; z.delay = 0.5; z.color = Color(1, 0.55, 0.2); z.team = "player"; z.src = self
	z.vfx = "pillar"; z.sound = "fire"
	z.deliver = func(t): Skills.deliver(self, tm, t, 3.0)
	z.start(best.global_position)
	Mastery.mark("heaven_fire")

func _tick_relics(dt: float) -> void:
	if shield_t > 0.0:
		shield_t -= dt
		if shield_t <= 0.0: shield = 0.0
	if frenzy > 0 and not has_buff("war_frenzy"): frenzy = 0
	if stats.flag("seal_ward"):
		seal_t += dt
		if seal_t >= 8.0:
			seal_t = 0.0
			if seals < 3:
				seals += 1
				Fx.ring(global_position, 1.2, Color(1, 0.85, 0.5), 0.3)
	elif seals > 0: seals = 0
	if stats.flag("harp_pulse"):
		harp_t += dt
		if harp_t >= 6.0:
			harp_t = 0.0
			heal(max_hp * 0.06)
			Fx.ring(global_position, 6.0, Color(0.75, 0.95, 0.8), 0.6)
			Sfx.play("holy", -8, 1.3)
			for f in Skills.foes_in_radius(self, global_position, 6.0): f.apply_status("chill", 2.0, 0.0, self)
			Mastery.mark("harp_pulse")
	pulse_t += dt
	if pulse_t >= 1.0:
		pulse_t = 0.0
		for b in buffs:
			if b.has("pulse"):
				var pu: Dictionary = b.pulse
				Fx.ring(global_position, pu.r, Color(b.color, 0.8), 0.35)
				for f in Skills.foes_in_radius(self, global_position, pu.r): Skills.deliver(self, pu.tmpl, f, 1.5)
				Mastery.mark("pulse")

func spawn_ally(cid: String, pos: Vector3, dur: float, tmpl: Dictionary) -> void:
	if Game.world == null or not Game.world.has_method("spawn_creature"): return
	var avg = 0.0
	for t in tmpl.dmg: avg += tmpl.dmg[t]
	var e: Enemy = Game.world.spawn_creature(cid, pos, level, "player")
	if e:
		e.life_time = dur
		e.dmg_override = maxf(avg, 4.0)
		e.max_hp = max_hp * 0.5 + 40.0 * level * 0.2
		e.hp = e.max_hp
		e.owner_actor = self

# ------------------------------------------------------------------ taking damage
## Consecrated ground (Binding Circle): standing in your own circle takes less damage (QA r4).
var ward_pct := 0.0
var ward_until := 0
func _modify_incoming(total: float, hit: Dictionary) -> float:
	in_combat_t = 0.0
	if stats.flag("stand_firm") and still_time >= 1.0:
		total *= 0.65
	total = Paths.incoming(self, total, hit)   # v1.0.3 paths
	if seals > 0 and not hit.get("is_dot", false) and total > 0.0:
		seals -= 1
		Fx.number(global_position + Vector3(0, 2.2, 0), "SEALED", Color(1, 0.9, 0.55), 0.012)
		Fx.ring(global_position, 1.6, Color(1, 0.85, 0.5), 0.3)
		Sfx.play("block", -4)
		Mastery.mark("seal_ward")
		return 0.0
	if ward_pct > 0.0 and Time.get_ticks_msec() < ward_until: total *= 1.0 - ward_pct
	if stats.flag("afflicted"):
		var n = 0
		for k in ["burn", "bleed", "poison", "plague"]: if statuses.has(k): n += 1
		total *= maxf(0.4, 1.0 - 0.12 * n)
	if hit.get("is_dot", false): return total
	# block
	var bc = stats.a("block")
	if bc > 0.0 and not hit.get("unblockable", false) and rng.randf() * 100.0 < minf(bc, 75.0) and hit.get("src") != null:
		Fx.number(global_position + Vector3(0, 2.2, 0), "BLOCK", Color(0.8, 0.9, 1), 0.012)
		Sfx.play("block")
		if stats.flag("block_nova") or stats.flag("block_counter") or has_buff("raise_shield"):
			_counter(hit.get("src"))
		Paths.on_block(self, hit)   # v1.0.3 paths
		if stats.flag("block_fury"):
			add_buff("block_fury", 4.0, [["dmg.melee", "more", 25.0]], [], Color(0.75, 0.8, 0.95))
			Mastery.mark("block_fury")
		return 0.0
	fury = minf(100.0, fury + 5.0)
	if stats.flag("thorns_holy") or stats.a("thorns") > 0.0:
		var src: Actor = hit.get("src")
		if src and is_instance_valid(src) and src.alive:
			var th = stats.a("thorns") * (1.5 if stats.flag("thorns_holy") else 1.0)
			if th > 0: src.take_hit({"dmg": {"holy" if stats.flag("thorns_holy") else "phys": th}, "src": self})
	Sfx.play("hurt", -6)
	add_shake(clampf(total / max_hp * 1.6, 0.05, 0.5))
	haptic(clampi(int(28.0 + total / maxf(1.0, max_hp) * 220.0), 28, 110), clampf(0.35 + total / maxf(1.0, max_hp) * 2.0, 0.35, 1.0))
	# v0.9 Kindred: Dr. Brandt pulls you back once per road
	if total >= hp and Kindred.save_player(self): return 0.0
	# last breath
	if total >= hp and stats.flag("last_breath") and last_breath_cd <= 0.0:
		last_breath_cd = 60.0
		invuln = 3.0
		hp = 1.0 + total
		Game.msg("LAST BREATH", Color(1, 0.9, 0.5))
		Fx.ring(global_position, 5.0, Color(1, 0.9, 0.5), 0.6)
		return total - 1.0 if total - 1.0 > 0 else 0.0
	return total

func _counter(src) -> void:
	if stats.flag("block_nova"):
		var tm = {"dmg": {"holy": 14.0 * Data.dmg_scale(level)}, "status": {}, "tags": ["spell", "holy", "aoe"], "skill": "", "stun": 1.2, "cull": 0.0, "crit_bonus": 0.0, "src": self, "leech": 0.0}
		Fx.ring(global_position, 4.5, Color(1, 0.95, 0.6), 0.4)
		for f in Skills.foes_in_radius(self, global_position, 4.5):
			Skills.deliver(self, tm, f, 6.0)
	if (stats.flag("block_counter") or has_buff("raise_shield")) and src and is_instance_valid(src) and src.alive:
		var wd = weapon_damage()
		var tm2 = {"dmg": {"phys": (wd[0] + wd[1]) * 0.5 * 1.5 * stats.tagged_more("dmg", ["melee"]) * (1.0 + stats.tagged_inc("dmg", ["melee", "phys"]) / 100.0)}, "status": {}, "tags": ["attack", "melee"], "skill": "", "stun": 0.6, "cull": 0.0, "crit_bonus": 0.0, "src": self, "leech": 0.0}
		if global_position.distance_to(src.global_position) < 6.0:
			rig.play("swing", 0.25)
			Skills.deliver(self, tm2, src, 4.0)

func _on_death(src: Actor) -> void:
	Sfx.play("death")
	input_enabled = false
	if Game.world and Game.world.has_method("on_player_death"):
		Game.world.on_player_death()

func heal(n: float) -> void:
	if stats.flag("death_rides") and n > 0.0 and false: return
	Paths.on_heal(self, n)   # v1.0.3 paths
	super.heal(n)
