class_name Boss
extends Enemy
## Multi-phase boss. Phases and attack lists come from bosses.json; each boss also has a bespoke `mechanic`.

var bid = ""
var bdef: Dictionary = {}
var phases: Array = []
var phase_idx := -1
var mechanic := ""
var active := false
var vessel_nodes: Array = []
var mech_t := 0.0
var attack_count := 0
var darkness := false
var dark_t := 0.0
var maw_open_t := 0.0
var breakers: Array = []
var intro := ""
var arena_center := Vector3.ZERO

func setup_boss(boss_id: String, lvl: int, pos: Vector3) -> void:
	bid = boss_id
	bdef = Data.bosses[boss_id]
	phases = bdef.phases
	mechanic = bdef.get("mechanic", "")
	var d = bdef.duplicate(true)
	d["sight"] = 40
	d["move"] = "static" if phases[0].get("static", false) else "chase"
	d["abilities"] = phases[0].attacks.duplicate(true)
	d["hp"] = bdef.hp
	d["dmg"] = bdef.dmg
	d["speed"] = bdef.speed
	d["xp"] = bdef.xp
	is_boss = true
	setup(boss_id, lvl, "enemy", pos, {"def": d})
	_tier_scaling()
	tags.append("boss")
	tags.append("elite")
	name_str = bdef.name
	arena_center = pos
	asleep = true
	intro = bdef.get("intro", "")
	if rig:
		rig.visible = true
		rig.flash_alpha = 0.22   # big bodies take many hits: keep the flash a tint

## QA r3 balance: tier 1 (first hour) bosses are a little gentler; from tier 2 on, player gear outpaces
## the level curve (bot runs killed tier-2/3 bosses in 10-17 s), so later bosses get more life.
const TIER_HP := [0.82, 1.2, 1.35, 1.45, 1.45]
const TIER_DMG := [0.86, 1.0, 1.0, 1.0, 1.0]
func _tier_scaling() -> void:
	var tier: int = int(Game.run.get("road", {}).get("tier", 1)) if not Game.run.is_empty() else 1
	if Game.profile.get("cycle", 0) > 0: tier = maxi(tier, 5)
	var i = clampi(tier - 1, 0, TIER_HP.size() - 1)
	max_hp *= TIER_HP[i]
	hp = max_hp
	dmg_mult *= TIER_DMG[i]

func activate() -> void:
	if active: return
	active = true
	asleep = false
	aware = true
	target = Game.player
	Sfx.play("roar", 0)
	Game.msg(bdef.name.to_upper() + " — " + bdef.title, Color(1, 0.4, 0.3))
	if intro != "":
		Game.msg(intro, Color(0.9, 0.85, 0.7))
	_enter_phase(0)

func _enter_phase(i: int) -> void:
	phase_idx = i
	var ph: Dictionary = phases[i]
	abilities = (ph.attacks as Array).duplicate(true)
	ab_cd = []
	for a in abilities: ab_cd.append(randf() * 2.0)
	speed_mult = ph.get("speed", 1.0)
	def["move"] = "static" if ph.get("static", false) else "chase"
	if ph.has("msg"):
		Game.msg(ph.msg, Color(1, 0.7, 0.5))
	if ph.has("enter"):
		# the entrance move happens once: give the copy a huge cooldown, otherwise its JSON "cd": 0 keeps it
		# in the rotation (wolves/bats/widows/statues were re-summoned all phase long)
		var en: Dictionary = (ph.enter as Dictionary).duplicate(true)
		en["cd"] = 99999.0
		cur_ab = en
		ab_t = en.get("windup", 1.0)
		state = "windup"
		_start_ability_dict(en)
	if i > 0: Sfx.play("roar", 0, 0.8)
	Fx.shake(0.4)
	# mechanics
	if ph.get("fog", false) and Game.world.has_method("boss_fog"): Game.world.boss_fog(true)
	if ph.get("darkness", false): _begin_darkness()
	if ph.get("vessels", 0) > 0: _spawn_vessels(ph.vessels)
	if mechanic == "moon" and i == 1 and Game.world.has_method("boss_moon"): Game.world.boss_moon(true)

func phase_entering() -> bool:
	return phase_idx >= 0 and cur_ab.get("cd", 0.0) >= 99999.0

func _start_ability_dict(a: Dictionary) -> void:
	abilities.append(a)
	ab_cd.append(a.get("cd", 99.0))
	_start_ability(abilities.size() - 1)

func _spawn_vessels(n: int) -> void:
	for k in n:
		var ang = TAU * float(k) / n + 0.5
		var pos = arena_center + Vector3(cos(ang), 0, sin(ang)) * 7.0
		if Game.world.has_method("clamp_to_floor"): pos = Game.world.clamp_to_floor(pos)
		var v: Enemy = Game.world.spawn_creature("blood_coffin", pos, level, "enemy")
		if v:
			v.aware = true
			vessel_nodes.append(v)
			v.max_hp *= 1.0; v.hp = v.max_hp
	dmg_taken_mult = 0.08
	Game.msg("Destroy the blood coffins!", Color(1, 0.4, 0.5))

func _begin_darkness() -> void:
	darkness = true
	dark_t = 28.0
	dmg_taken_mult = 0.1
	if Game.world.has_method("boss_dark"): Game.world.boss_dark(true)
	# breakers
	breakers.clear()
	for k in 3:
		var ang = TAU * float(k) / 3.0 + randf()
		var pos = arena_center + Vector3(cos(ang), 0, sin(ang)) * 9.0
		if Game.world.has_method("clamp_to_floor"): pos = Game.world.clamp_to_floor(pos)
		if Game.world.has_method("spawn_breaker"):
			breakers.append(Game.world.spawn_breaker(pos, self))
	Game.msg("The lights are out. Throw a breaker to restore power!", Color(0.7, 0.9, 1))

func restore_light() -> void:
	if not darkness: return
	darkness = false
	dmg_taken_mult = 1.0
	if Game.world.has_method("boss_dark"): Game.world.boss_dark(false)
	apply_status("stun", 3.0, 0.0, Game.player)
	Game.msg("Power restored. The Custodian is exposed!", Color(0.8, 1, 0.9))
	for b in breakers:
		if is_instance_valid(b): b.queue_free()
	breakers.clear()
	mech_t = 0.0

func _physics_process(dt: float) -> void:
	if not alive:
		super._physics_process(dt); return
	if not active:
		return
	# phase transitions
	var f = hp / max_hp
	var want = phase_idx
	for i in phases.size():
		if f <= phases[i].hp: want = i
	if want > phase_idx: _enter_phase(want)
	_mechanic_tick(dt)
	super._physics_process(dt)

func _mechanic_tick(dt: float) -> void:
	mech_t += dt
	match mechanic:
		"vessels":
			if vessel_nodes.size() > 0:
				vessel_nodes = vessel_nodes.filter(func(v): return is_instance_valid(v) and v.alive)
				if vessel_nodes.is_empty():
					dmg_taken_mult = 1.0
					Game.msg("The coffins are broken. The Count bleeds.", Color(1, 0.8, 0.6))
					apply_status("stun", 2.5, 0.0, Game.player)
				else:
					hp = minf(max_hp, hp + max_hp * 0.0025 * vessel_nodes.size() * dt)
		"maw":
			if phase_idx >= 0:
				var cycle = 14.0 if phase_idx == 0 else 11.0
				var ph = fmod(mech_t, cycle)
				var open = ph > cycle - 5.0
				dmg_taken_mult = 2.0 if open else 0.3
				rig.parts["maw_open"] = lerpf(rig.parts.get("maw_open", 0.0), 1.0 if open else 0.0, dt * 4.0)
				if open and not _maw_msg:
					_maw_msg = true
					Game.msg("The maw gapes — strike now!", Color(1, 0.9, 0.5))
				if not open: _maw_msg = false
		"lights_out":
			if darkness:
				dark_t -= dt
				if dark_t <= 0.0:
					# enrage when nobody throws the breaker
					dark_t = 20.0
					dmg_mult = minf(dmg_mult + 0.3, 2.0)
					Game.msg("The Custodian grows impatient.", Color(1, 0.5, 0.5))
			elif phase_idx >= 1 and mech_t > 38.0:
				mech_t = 0.0
				_begin_darkness()
		"moon":
			pass
		"tally":
			pass
		"knock":
			# v0.5 siege boss: The Knocker can only be harmed on lit ground (a brazier's light, the hearth)
			var lit = siege != null and is_instance_valid(siege) and siege.is_lit(global_position)
			dmg_taken_mult = 1.0 if lit else 0.12
			if lit != _lit_was:
				_lit_was = lit
				if lit: Game.msg("The Knocker stands in the light. Strike!", Color(1, 0.85, 0.5))
				if rig: rig.flash(Color(1, 0.8, 0.5) if lit else Color(0.4, 0.4, 0.5))

var _maw_msg = false
var _lit_was := false

## A knock (a slam flagged "knock") breaks the nearest ward and cracks the palisade around it.
func _resolve_ability(a: Dictionary) -> void:
	if a.get("knock", false) and siege != null and is_instance_valid(siege):
		siege.knock_at(global_position + lock_dir * 1.5, float(a.get("radius", 3.0)) + 2.5)
	super._resolve_ability(a)

func _start_ability(i: int) -> void:
	attack_count += 1
	if mechanic == "tally" and attack_count % 7 == 0:
		var verdict = {"kind": "slam", "radius": 8.0, "windup": 1.7, "dmg": 2.2, "stun": 1.0, "type": "void", "cd": 99}
		abilities.append(verdict); ab_cd.append(99.0)
		Game.msg("SEVEN.", Color(1, 0.6, 0.3))
		super._start_ability(abilities.size() - 1)
		return
	super._start_ability(i)

func _on_death(src: Actor) -> void:
	for v in vessel_nodes:
		if is_instance_valid(v): v.queue_free()
	for b in breakers:
		if is_instance_valid(b): b.queue_free()
	if Game.world.has_method("boss_fog"): Game.world.boss_fog(false)
	if Game.world.has_method("boss_dark"): Game.world.boss_dark(false)
	if Game.world.has_method("boss_moon"): Game.world.boss_moon(false)
	Sfx.play("roar", 0, 0.5)
	Fx.shake(0.8)
	Fx.burst(global_position + Vector3(0, 2, 0), Color(1, 0.9, 0.6), 40, 8, 1.0, 0.2)
	if Game.world.has_method("on_boss_killed"): Game.world.on_boss_killed(self)
	if not is_instance_valid(src): src = null
	if not is_instance_valid(last_hit_by): last_hit_by = null
	if src is Player: src.on_kill(self)
	elif Game.player and last_hit_by is Player: Game.player.on_kill(self)
	# summoned minions fall with the boss
	for s in summons:
		if is_instance_valid(s) and s.alive: s._die(null)
