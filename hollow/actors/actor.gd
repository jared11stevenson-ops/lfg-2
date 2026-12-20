class_name Actor
extends CharacterBody3D
## Shared combat entity: health, defence, status effects, knockback. Player, enemies, allies and bosses extend this.

signal died(actor)

const STATUS := {
	"bleed": {"dot": "phys", "rate": 0.25, "color": "#c03030", "name": "Bleeding"},
	"burn": {"dot": "fire", "rate": 0.35, "color": "#ff8030", "name": "Burning"},
	"poison": {"dot": "void", "rate": 0.2, "color": "#80c040", "name": "Poisoned", "stack": 10},
	"plague": {"dot": "void", "rate": 0.25, "color": "#a0b040", "name": "Plagued"},
	"shock": {"taken": 0.25, "color": "#9ad0ff", "name": "Shocked"},
	"chill": {"slow": 0.35, "color": "#a0e0ff", "name": "Chilled"},
	"wither": {"res": -25, "color": "#a070d0", "name": "Withered"},
	"bind": {"root": true, "color": "#f0e8b0", "name": "Bound"},
	"stun": {"stun": true, "color": "#ffff80", "name": "Stunned"},
	"fear": {"fear": true, "color": "#c0a0ff", "name": "Terrified"},
	"marked": {"taken": 0.25, "color": "#ffb060", "name": "Marked"},
	"petrify": {"stun": true, "color": "#909090", "name": "Petrified"},
}

var team = "enemy"
var hp := 100.0
var max_hp := 100.0
var spirit := 50.0
var max_spirit := 50.0
var level := 1
var stats := Stats.new()
var statuses := {}
var rig: Rig
var alive := true
var res := {"fire": 0.0, "light": 0.0, "holy": 0.0, "void": 0.0, "phys": 0.0}
var armor := 0.0
var radius := 0.5
var knock := Vector3.ZERO
var invuln := 0.0
var dot_acc := 0.0
var aura_light: OmniLight3D
var last_hit_by: Actor = null
var tags: Array = []
var is_boss := false
var dmg_taken_mult := 1.0
var shield := 0.0

func _ready_actor() -> void:
	add_to_group("actors")
	add_to_group("team_" + team)
	collision_layer = 2
	collision_mask = 1 | 16   # 16: solid world props

func status_active(id: String) -> bool:
	return statuses.has(id)

func can_act() -> bool:
	return alive and not statuses.has("stun") and not statuses.has("petrify")

func slow_mult() -> float:
	var m = 1.0
	if statuses.has("chill"): m *= 1.0 - STATUS.chill.slow
	return m

func is_rooted() -> bool:
	return statuses.has("bind")

func total_res(t: String) -> float:
	var r: float = res.get(t, 0.0)
	if statuses.has("wither"): r += STATUS.wither.res
	return r

func apply_status(id: String, dur: float, power: float = 0.0, src: Actor = null) -> void:
	if not alive or not STATUS.has(id): return
	var d: Dictionary = STATUS[id]
	if src and src.stats:
		dur *= 1.0 + src.stats.i("dur") / 100.0
	if is_boss or "boss" in tags:
		if d.get("stun", false) or d.get("root", false) or d.get("fear", false): dur *= 0.25
	if self is Player:
		dur *= maxf(0.1, 1.0 - stats.a("stun.res") / 100.0) if d.get("stun", false) else 1.0
		if stats.flag("iron_will") and (d.get("stun", false) or d.get("fear", false) or d.get("root", false)): return
	if id == "stun" and statuses.has("stun"): return
	if id == "burn" and "fire_immune" in tags: return
	if id == "poison" and "undead" in tags and false: return
	var cur = statuses.get(id)
	if cur == null:
		cur = {"t": dur, "dur": dur, "power": power, "stacks": 1, "src": src}
		statuses[id] = cur
		_on_status_added(id)
	else:
		cur.t = maxf(cur.t, dur)
		cur.dur = maxf(cur.dur, dur)
		if d.has("stack"):
			# QA r4 bug fix: power is the SUM of the stacks' powers, and it used to keep growing past the
			# stack cap; the tick then multiplied it by the stack count again (n^2, unbounded). Poison from
			# Bloater pools killed melee classes in the first rooms and Pestilence melted bosses in 12 s.
			if cur.stacks < d.stack:
				cur.stacks += 1
				cur.power += power
		else:
			cur.power = maxf(cur.power, power)
		cur.src = src
	# reactions between statuses
	_reactions(id, src)

func _on_status_added(id: String) -> void:
	pass

func _reactions(id: String, src: Actor) -> void:
	# fire + chill: steam burst
	if id == "burn" and statuses.has("chill"):
		statuses.erase("chill")
		Fx.burst(global_position + Vector3(0, 1, 0), Color(0.9, 0.95, 1), 14, 3, 0.6)
		_raw_damage(max_hp * 0.04, "fire", src, "STEAM")
	if id == "shock" and statuses.has("burn"):
		_raw_damage(max_hp * 0.03, "light", src, "OVERLOAD")
		Fx.burst(global_position + Vector3(0, 1, 0), Color(0.7, 0.85, 1), 10, 4, 0.4)
	if id == "burn" and statuses.has("poison"):
		var p: Dictionary = statuses.poison
		statuses.erase("poison")
		_raw_damage(p.power * 2.5, "fire", src, "TOXIC FLARE")   # QA r4: power already sums the stacks
		Fx.burst(global_position + Vector3(0, 1, 0), Color(0.6, 1, 0.3), 12, 3, 0.5)
	if id == "bleed" and statuses.has("shock"):
		var bl: Dictionary = statuses.bleed
		_raw_damage(bl.power * 2.5, "phys", src, "HEMORRHAGE")
	if id == "wither" and statuses.has("marked"):
		pass

func clear_status(id: String) -> void:
	statuses.erase(id)

func tick_status(dt: float) -> void:
	if statuses.is_empty(): return
	var expired = []
	dot_acc += dt
	var do_tick = dot_acc >= 0.5
	if do_tick: dot_acc -= 0.5
	for id in statuses:
		var s: Dictionary = statuses[id]
		s.t -= dt
		if s.t <= 0.0:
			expired.append(id)
			continue
		var d: Dictionary = STATUS[id]
		if do_tick and d.has("dot") and alive:
			var dps: float = s.power   # stacking statuses: power already holds every stack (QA r4)
			var mult = 1.0
			if s.src and is_instance_valid(s.src) and s.src.stats:
				mult = s.src.stats.tagged_more("dmg", ["dot"]) * (1.0 + s.src.stats.tagged_inc("dmg", ["dot", d.dot]) / 100.0)
				if s.src.stats.flag("attrition"): mult *= 1.0
			_raw_damage(dps * 0.5 * mult, d.dot, s.src if is_instance_valid(s.src) else null, "", true)
	for id in expired:
		statuses.erase(id)
		_on_status_removed(id)

func _on_status_removed(id: String) -> void:
	pass

func damage_taken_extra() -> float:
	var m = 1.0
	for id in statuses:
		var d: Dictionary = STATUS[id]
		if d.has("taken"): m *= 1.0 + d.taken
	return m * dmg_taken_mult

## Direct typed damage that skips the full hit pipeline (used by DoTs and reactions).
func _raw_damage(amount: float, type: String, src: Actor, label: String = "", is_dot: bool = false) -> void:
	if not alive or amount <= 0.0: return
	var a = amount
	if type != "phys":
		a *= 1.0 - clampf(total_res(type), -100.0, 75.0) / 100.0
	a *= damage_taken_extra()
	_apply_loss(a, src, Color.html(Data.DMG_COLORS.get(type, "#ffffff")), label, false)

func _apply_loss(a: float, src: Actor, color: Color, label: String = "", crit: bool = false) -> void:
	if shield > 0.0:
		var absorbed = minf(shield, a)
		shield -= absorbed
		a -= absorbed
	hp -= a
	last_hit_by = src if src else last_hit_by
	var txt = label if label != "" else str(int(maxf(a, 1.0)))
	if a >= 1.0 or label != "":
		Fx.number(global_position + Vector3(0, 2.0 * (rig.scale_base if rig else 1.0), 0), txt, color, 0.014 if crit else 0.01)
	if hp <= 0.0 and alive:
		_die(src)

## Full hit pipeline. hit = {src, dmg:{type:amt}, crit, tags, status:{id:[chance,dur]}, knock:Vector3, stun, skill, is_dot, leech}
func take_hit(hit: Dictionary) -> float:
	if not alive or invuln > 0.0: return 0.0
	var total = 0.0
	var dom = "phys"
	var dom_amt = 0.0
	var src: Actor = hit.get("src")
	var mult = damage_taken_extra()
	for t in hit.dmg:
		var a: float = hit.dmg[t]
		if a <= 0.0: continue
		var pen = 0.0
		if src and src.stats: pen = src.stats.a("pen." + t)
		if t == "phys":
			var ar = armor
			var red = ar / (ar + 8.0 * a + 40.0)
			a *= 1.0 - minf(red, 0.8)
			a *= 1.0 - clampf(res.get("phys", 0.0), -100.0, 80.0) / 100.0
		else:
			var r = total_res(t) - pen
			if self is Player: r = minf(r, 75.0)
			a *= 1.0 - clampf(r, -100.0, 90.0) / 100.0
		total += a
		if a > dom_amt:
			dom_amt = a; dom = t
	total *= mult
	if hit.get("crit", false):
		pass  # crit already folded into dmg by attacker
	total = _modify_incoming(total, hit)
	if total <= -1.0: return 0.0
	_apply_loss(total, src, Color.html(Data.DMG_COLORS.get(dom, "#ffffff")), "", hit.get("crit", false))
	if rig: rig.flash(Color.html(Data.DMG_COLORS.get(dom, "#ffffff")).lerp(Color.WHITE, 0.4))
	if hit.has("knock") and alive:
		var kn: Vector3 = hit.knock
		if not (self is Player and stats.flag("iron_will")) and not is_boss:
			knock += kn
	if hit.get("stun", 0.0) > 0.0 and alive:
		apply_status("stun", hit.stun, 0.0, src)
	# statuses
	if alive and hit.has("status"):
		for sid in hit.status:
			var cd: Array = hit.status[sid]
			var chance: float = cd[0]
			if src and src.stats:
				chance += src.stats.a("chance." + sid) / 100.0
			if randf() < chance:
				var power = 0.0
				var d: Dictionary = STATUS[sid]
				if d.has("dot"):
					var pre = 0.0
					for tt in hit.dmg: pre += hit.dmg[tt]
					power = pre * d.rate + 0.5
				apply_status(sid, cd[1], power, src)
	_on_hit_taken(total, hit)
	return total

func _modify_incoming(total: float, hit: Dictionary) -> float:
	return total

func _on_hit_taken(total: float, hit: Dictionary) -> void:
	pass

func heal(n: float) -> void:
	if not alive: return
	var before = hp
	hp = minf(max_hp, hp + n)
	# tiny leech/regen ticks ("+1 +1 +1") were cluttering the hero; only show heals worth reading
	if hp - before >= maxf(3.0, max_hp * 0.015) and team == "player":
		Fx.number(global_position + Vector3(0, 2.0, 0), "+%d" % int(hp - before), Color(0.4, 1, 0.5), 0.008)

func _die(src: Actor) -> void:
	if not alive: return
	alive = false
	hp = 0
	if rig: rig.die()
	remove_from_group("team_" + team)
	died.emit(self)
	_on_death(src)

func _on_death(src: Actor) -> void:
	pass

func move_with(vel_dir: Vector3, speed: float, dt: float) -> void:
	var v = vel_dir * speed
	if not is_on_floor():
		pass
	velocity.x = v.x + knock.x
	velocity.z = v.z + knock.z
	velocity.y = -2.0
	knock = knock.move_toward(Vector3.ZERO, 18.0 * dt)
	move_and_slide()
	global_position.y = maxf(global_position.y, 0.0) if global_position.y < 0.0 else global_position.y

func flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

static func flat_dir(from: Vector3, to: Vector3) -> Vector3:
	var d = to - from
	d.y = 0
	return d.normalized() if d.length() > 0.001 else Vector3.FORWARD
