class_name Skills
extends RefCounted
## Skill execution. A skill = data def (skills.json) + socketed verse supports. The player calls Skills.cast().

const DEFAULT_DUR := {"bleed": 5.0, "burn": 4.0, "shock": 4.0, "poison": 6.0, "wither": 4.0, "bind": 1.5, "chill": 3.0, "plague": 6.0}

# ------------------------------------------------------------------ support aggregation
static func supports_of(p: Player, skill_id: String) -> Dictionary:
	var agg = {"more": 1.0, "cost_inc": 0.0, "cast_inc": 0.0, "area": 0.0, "proj": 0, "pierce": 0, "chain": 0, "convert": [], "status": {}, "leech": 0.0,
		"flags": [], "cull": 0.0, "crit": 0.0, "stun_more": 0.0, "names": []}
	var def: Dictionary = Data.skills[skill_id]
	for v in p.supports_for(skill_id):
		var vd: Dictionary = Data.verses[v.id]
		var ok = false
		for r in vd.req:
			if r in def.tags: ok = true
		if not ok: continue
		agg.names.append(vd.name)
		agg.more *= 1.0 + vd.get("more", 0.0) / 100.0
		agg.cost_inc += vd.get("cost_inc", 0.0)
		agg.cast_inc += vd.get("cast_inc", 0.0)
		agg.area += vd.get("area", 0.0)
		agg.proj += vd.get("proj", 0)
		agg.pierce += vd.get("pierce", 0)
		agg.chain += vd.get("chain", 0)
		agg.leech += vd.get("leech", 0.0)
		agg.cull = maxf(agg.cull, vd.get("cull", 0.0))
		agg.crit += vd.get("crit", 0.0)
		agg.stun_more += vd.get("stun_more", 0.0)
		if vd.has("convert"):
			for k in vd.convert: agg.convert.append([k, vd.convert[k], 0.5])
		if vd.has("status"):
			for k in vd.status: agg.status[k] = vd.status[k]
		if vd.has("flag"): agg.flags.append(vd.flag)
	return agg

# ------------------------------------------------------------------ cost / timing
static func cost_of(p: Player, skill_id: String, sup: Dictionary) -> float:
	var def: Dictionary = Data.skills[skill_id]
	var c: float = def.get("cost", 0.0)
	c *= 1.0 + sup.cost_inc / 100.0
	if p.stats.flag("echo"): c *= 1.3
	return c

static func cast_time(p: Player, skill_id: String, sup: Dictionary) -> float:
	var def: Dictionary = Data.skills[skill_id]
	var speed = 1.0 + p.stats.i("aspd") / 100.0
	if "attack" in def.tags:
		speed *= p.weapon_aps()
	speed *= p.stats.m("aspd")
	var t: float = def.cast / maxf(speed, 0.3)
	t *= 1.0 + sup.cast_inc / 100.0
	return maxf(t, 0.12)

# ------------------------------------------------------------------ damage template
static func skill_tags(p: Player, def: Dictionary) -> Array:
	var tags: Array = def.tags.duplicate()
	if "attack" in def.tags:
		for t in p.weapon_tags(): if not (t in tags): tags.append(t)
	return tags

## Build the per-cast damage template (before per-target crit & conditionals).
static func build_template(p: Player, skill_id: String, sup: Dictionary, mult: float = 1.0) -> Dictionary:
	var def: Dictionary = Data.skills[skill_id]
	var tags = skill_tags(p, def)
	var base = {}
	if def.has("wmult"):
		var wd = p.weapon_damage()
		var r = p.rng.randf()
		var avg: float = lerpf(wd[0], wd[1], r)
		base["phys"] = avg * def.wmult
		for t in Data.DMG_TYPES:
			var fl = p.stats.a("flat." + t)
			if fl > 0.0:
				base[t] = base.get(t, 0.0) + fl * def.wmult
	if def.has("base"):
		var sc = 1.0 + 0.13 * float(p.level - 1) + 0.0012 * pow(float(p.level - 1), 2.0)
		for t in def.base:
			var rr: Array = def.base[t]
			base[t] = lerpf(rr[0], rr[1], p.rng.randf()) * sc
		for t in Data.DMG_TYPES:
			var fl2 = p.stats.a("flat." + t)
			if fl2 > 0.0 and "spell" in def.tags:
				base[t] = base.get(t, 0.0) + fl2 * 0.5
	# conversion: [from, to, share]
	var conv_list: Array = []
	if def.has("convert"):
		for k in def.convert: conv_list.append([k, def.convert[k], 1.0])
	for c in sup.convert: conv_list.append(c)
	if p.stats.flag("elemental_convert"):
		conv_list.append(["phys", "fire" if p.rng.randf() < 0.5 else "light", 0.5])
	var out = base.duplicate()
	for c in conv_list:
		if out.has(c[0]):
			var amt: float = out[c[0]]
			out[c[0]] = amt * (1.0 - c[2])
			out[c[1]] = out.get(c[1], 0.0) + amt * c[2]
	# modifiers per damage type
	var more_all = p.stats.tagged_more("dmg", tags) * sup.more * mult
	for t in out.keys():
		var tg2: Array = tags.duplicate()
		tg2.append(t)
		var inc = p.stats.tagged_inc("dmg", tg2) / 100.0
		var mo = 1.0
		for tt in tg2:
			if tt != "dmg": mo *= p.stats.m("dmg." + tt)
		out[t] = out[t] * (1.0 + inc) * p.stats.m("dmg") * mo * sup.more * mult
	# statuses
	var status = {}
	if def.has("status"):
		for k in def.status: status[k] = def.status[k].duplicate()
	for k in sup.status: status[k] = sup.status[k].duplicate()
	for sid in DEFAULT_DUR:
		if sid in status: continue
		if p.stats.a("chance." + sid) > 0.0:
			status[sid] = [0.0, DEFAULT_DUR[sid]]
	if p.stats.flag("elemental_crits"): pass
	return {"dmg": out, "status": status, "tags": tags, "skill": skill_id, "leech": def.get("leech", 0.0) + sup.leech, "stun": def.get("stun", 0.0) * (1.0 + sup.stun_more) + p.stats.a("stun") * 0.02, "cull": sup.cull, "crit_bonus": sup.crit, "src": p}

static func crit_chance(p: Player, tmpl: Dictionary) -> float:
	var c = (5.0 + p.stats.a("crit.chance")) * (1.0 + p.stats.i("crit.chance") / 100.0) * (1.0 + tmpl.crit_bonus / 100.0)
	return minf(c, 95.0)

## Finalise a hit for a specific target.
static func deliver(p: Player, tmpl: Dictionary, target: Actor, knock: float = 0.0, extra_mult: float = 1.0) -> float:
	if not target.alive: return 0.0
	var hit = {"dmg": {}, "status": tmpl.status.duplicate(), "src": p, "tags": tmpl.tags, "skill": tmpl.skill, "stun": tmpl.stun}
	var mult = extra_mult
	var crit = p.rng.randf() * 100.0 < crit_chance(p, tmpl)
	# conditional damage
	var S = p.stats
	if S.flag("giant_slayer"):
		if target.is_boss or "elite" in target.tags or target.max_hp > p.max_hp * 1.5: mult *= 1.4
		else: mult *= 0.85
	if S.flag("patience"):
		if p.still_time >= 1.0: mult *= 1.6
		elif p.velocity.length() > 1.0: mult *= 0.75
	if S.flag("still_bonus") and p.velocity.length() < 0.5: mult *= 1.5
	if S.flag("last_stand") and p.hp < p.max_hp * 0.35: mult *= 1.4
	if S.flag("fury_locks") or "fury_scale" in tmpl.get("flags", []):
		pass
	if tmpl.skill != "" and Data.skills[tmpl.skill].get("fury_scale", false):
		mult *= 1.0 + p.fury * 0.006
	if S.flag("fury_locks"):
		mult *= 1.0 + minf(p.fury, 40.0) * 0.01 if "melee" in tmpl.tags else 1.0
	if S.flag("eyes"):
		if target.statuses.has("marked") or (target is Enemy and not target.aware):
			mult *= 1.5
			crit = true
	if target.statuses.has("marked"):
		var def_s: Dictionary = Data.skills.get(tmpl.skill, {})
		if def_s.get("weak_crit", 0) > 0 and p.rng.randf() < 0.3: crit = true
	if "ambush" in Data.skills.get(tmpl.skill, {}) and target is Enemy:
		var to_t: Vector3 = (target.global_position - p.global_position).normalized()
		var tf: Vector3 = -target.global_transform.basis.z
		if not target.aware or tf.dot(to_t) > 0.3:
			mult *= 1.0 + Data.skills[tmpl.skill].ambush / 100.0
	if target.statuses.has("bind") and ("melee" in tmpl.tags) and target.statuses.has("stun") == false:
		pass
	if target.statuses.has("stun") and p.stats.flag("trauma"):
		mult *= 1.2
	if S.flag("attrition") and not target.statuses.is_empty():
		mult *= 1.0
	if S.flag("elemental_crits") and not crit: mult *= 0.8
	if crit:
		mult *= (150.0 + S.a("crit.mult")) / 100.0
		if S.flag("elemental_crits"):
			hit.status["burn"] = [1.0, 4.0]; hit.status["shock"] = [1.0, 4.0]
	for t in tmpl.dmg:
		hit.dmg[t] = tmpl.dmg[t] * mult
	hit.crit = crit
	if knock > 0.0:
		hit.knock = Actor.flat_dir(p.global_position, target.global_position) * knock
	# extra statuses from uniques
	if S.flag("fire_to_light"):
		if hit.dmg.has("fire") and not hit.status.has("shock"): hit.status["shock"] = [0.3, 4.0]
		if hit.dmg.has("light") and not hit.status.has("burn"): hit.status["burn"] = [0.3, 4.0]
	if S.flag("curse_on_hit") and not hit.status.has("wither"): hit.status["wither"] = [0.2, 4.0]
	if S.flag("legion"): pass
	# execution
	var hp_before = target.hp
	var exec_th = 0.0
	if tmpl.cull > 0.0: exec_th = tmpl.cull
	if S.flag("death_rides"): exec_th = maxf(exec_th, 0.2)
	if S.flag("death_tithe"): exec_th = maxf(exec_th, 0.2)
	if tmpl.skill != "" and Data.skills[tmpl.skill].has("execute") and not Data.skills[tmpl.skill].has("execute_tags"):
		exec_th = maxf(exec_th, Data.skills[tmpl.skill].execute)
	if exec_th > 0.0 and target.hp <= target.max_hp * exec_th and not target.is_boss:
		hit.dmg = {"void": target.hp + 5.0}
		hit.crit = true
	elif exec_th > 0.0 and target.is_boss and target.hp <= target.max_hp * exec_th * 0.4:
		hit.dmg["phys"] = hit.dmg.get("phys", 0.0) + target.max_hp * 0.02
	var dealt = target.take_hit(hit)
	p.on_dealt(target, hit, dealt, tmpl)
	if dmg_log_on and target.is_boss:
		var k: String = tmpl.skill if tmpl.skill != "" else "other"
		dmg_log[k] = dmg_log.get(k, 0.0) + dealt
	return dealt

## QA tooling: per-skill damage dealt to bosses (tools/playtest.gd switches it on). Off in the game.
static var dmg_log_on := false
static var dmg_log := {}

# ------------------------------------------------------------------ targeting helpers
static func foes_in_cone(p: Player, origin: Vector3, dir: Vector3, rng_: float, arc_deg: float) -> Array:
	var out = []
	var half = deg_to_rad(arc_deg) * 0.5
	for f in p.get_tree().get_nodes_in_group("team_enemy"):
		if not (f is Actor) or not f.alive: continue
		var to: Vector3 = f.global_position - origin
		to.y = 0
		var d = to.length()
		if d > rng_ + f.radius: continue
		if d < 0.3 or absf(dir.angle_to(to.normalized())) <= half or d < f.radius + 0.6:
			out.append(f)
	return out

static func foes_in_radius(p: Player, pos: Vector3, r: float) -> Array:
	var out = []
	for f in p.get_tree().get_nodes_in_group("team_enemy"):
		if not (f is Actor) or not f.alive: continue
		var d = Vector2(f.global_position.x - pos.x, f.global_position.z - pos.z).length()
		if d <= r + f.radius * 0.6: out.append(f)
	return out

static func best_target(p: Player, max_range: float, cone_deg: float = 25.0) -> Actor:
	var best: Actor = null
	var bs = 1e9
	for f in p.get_tree().get_nodes_in_group("team_enemy"):
		if not (f is Actor) or not f.alive: continue
		var to: Vector3 = f.global_position - p.global_position
		to.y = 0
		var d = to.length()
		if d > max_range: continue
		var ang = rad_to_deg(p.aim_dir.angle_to(to.normalized())) if d > 0.5 else 0.0
		if ang > cone_deg: continue
		var score = ang * 0.25 + d * 0.15
		# don't pull shots onto a target that is (nearly) immune right now - e.g. the Pale Count while his
		# coffins stand, the Custodian in the dark; the player is aiming at the coffin/add for a reason
		if f.dmg_taken_mult < 0.2: score += 12.0
		if score < bs: bs = score; best = f
	return best

# ------------------------------------------------------------------ execution
static func execute(p: Player, skill_id: String, slot: int, echo: float = 1.0) -> void:
	var def: Dictionary = Data.skills[skill_id]
	var sup = supports_of(p, skill_id)
	var area = 1.0 + (p.stats.i("area") + sup.area) / 100.0
	var origin = p.global_position + Vector3(0, 1.0, 0)
	var dir = p.aim_dir
	var col = Color.html(def.color)
	var mult = echo
	var tmpl = build_template(p, skill_id, sup, mult)
	var kind: String = def.kind
	p.last_skill_tags = tmpl.tags
	match kind:
		"melee_arc":
			var rng_ = (def.range + (p.weapon_range() - 2.6) * 0.5) * area
			var arc: float = def.arc * (1.0 + sup.area / 200.0)
			p.rig.play("swing", def.cast * 0.9)
			Sfx.play("swing")
			_slash_vfx(p, dir, rng_, arc, col)
			var hits = foes_in_cone(p, p.global_position, dir, rng_, arc)
			var combo_mult = 1.0
			if def.has("combo"):
				p.combo = (p.combo + 1) % def.combo
				if p.combo == def.combo - 1: combo_mult = 1.6
			for f in hits:
				deliver(p, tmpl, f, 3.5, combo_mult)
			if hits.size() > 0:
				Fx.shake(0.06 + 0.02 * minf(hits.size(), 5))
				p.hitstop(0.04)
		"slam":
			var leap: float = def.get("leap", 0.0)
			var land = p.global_position + dir * leap
			p.start_dash(dir, leap, 0.3, 0.3)
			p.rig.play("slam", 0.5, 0.45)
			var r: float = def.radius * area
			var cb = func():
				if not is_instance_valid(p) or not p.alive: return
				var pos: Vector3 = p.global_position
				Fx.ring(pos, r, col, 0.4)
				Fx.burst(pos, col, 22, 6, 0.6)
				Fx.shake(0.35)
				Sfx.play("slam")
				for f in foes_in_radius(p, pos, r):
					deliver(p, tmpl, f, 7.0)
			p.get_tree().create_timer(0.3).timeout.connect(cb)
		"grapple":
			var tg = best_target(p, def.range * area, 40.0)
			p.rig.play("slam", 0.45, 0.4)
			if tg == null:
				Fx.ring(p.global_position + dir * 1.5, 1.5, col, 0.2)
				return
			if tg.is_boss:
				deliver(p, tmpl, tg, 0.0, 1.0)
				tg.apply_status("stun", 0.8, 0.0, p)
				return
			deliver(p, tmpl, tg, 0.0, 0.5)
			tg.apply_status("stun", 1.6, 0.0, p)
			var from = tg.global_position
			var to = from + dir * 6.0
			var space = p.get_world_3d().direct_space_state
			# walls and solid props (16): never throw a creature inside a crate/pillar collider
			var q = PhysicsRayQueryParameters3D.create(from + Vector3(0, 1, 0), to + Vector3(0, 1, 0), 1 | 16)
			var rr = space.intersect_ray(q)
			if not rr.is_empty(): to = rr.position - dir * 0.8; to.y = 0
			if Game.world and Game.world.has_method("clamp_to_floor"): to = Game.world.clamp_to_floor(to)
			var tw = tg.create_tween()
			tw.tween_property(tg, "global_position", to, 0.35)
			tw.tween_callback(func():
				if is_instance_valid(tg) and is_instance_valid(p):
					Fx.ring(tg.global_position, def.radius * area, col, 0.35)
					Fx.shake(0.25)
					for f in foes_in_radius(p, tg.global_position, def.radius * area):
						deliver(p, tmpl, f, 5.0)
			)
		"buff":
			var mods: Array = []
			for m in def.get("mods", []): mods.append(m.duplicate())
			p.add_buff(skill_id, def.dur * (1.0 + p.stats.i("dur") / 100.0), mods, def.get("flags", []), col)
			p.rig.play("cast", 0.4)
			Sfx.play("roar" if def.has("fury") else "holy", -4)
			Fx.ring(p.global_position, 2.2, col.darkened(0.35), 0.3)   # was 3.0 m bright disc: read as a white plate under the hero
			if def.has("fury"): p.fury = minf(100.0, p.fury + def.fury)
			if def.has("taunt"):
				for f in foes_in_radius(p, p.global_position, def.taunt):
					if f is Enemy: f.taunt(p, 6.0)
		"projectile":
			p.rig.play("shoot", def.cast * 0.9)
			var n: int = def.get("count", 1) + sup.proj + int(p.stats.a("proj")) if def.get("count", 1) >= 1 else 1
			if p.stats.flag("double_shot"): n += 1
			var spread: float = def.get("spread", 0.0)
			if n > 1 and spread == 0.0: spread = 8.0 * (n - 1)
			var pierce: int = def.get("pierce", 0) + sup.pierce + int(p.stats.a("pierce"))
			var chain: int = sup.chain + int(p.stats.a("chain"))
			var tgt = best_target(p, 30.0, 12.0)
			if tgt and spread < 10.0:
				dir = (Vector3(tgt.global_position.x, 0, tgt.global_position.z) - Vector3(p.global_position.x, 0, p.global_position.z)).normalized()
			Sfx.play("shot" if "firearm" in tmpl.tags else "sling")
			var rng_life: float = def.get("range", p.weapon_range_proj()) / def.speed
			if p.stats.flag("still_bonus"): pass
			for i in n:
				var ang = 0.0
				if n > 1: ang = deg_to_rad(lerpf(-spread / 2.0, spread / 2.0, float(i) / (n - 1)))
				var pr = Projectile.new()
				pr.speed = def.speed
				pr.life = rng_life
				pr.src = p
				pr.team = "player"
				pr.pierce = pierce
				pr.chain = chain
				pr.bounces = (1 if p.stats.flag("ricochet") else 0)
				pr.fork = "fork" in sup.flags
				pr.trail_light = tmpl.dmg.has("fire") or tmpl.dmg.has("light") or tmpl.dmg.has("holy")
				pr.deliver = func(t): deliver(p, tmpl, t, 2.0)
				var d = dir.rotated(Vector3.UP, ang)
				var pcol = col
				if tmpl.dmg.has("fire"): pcol = Color.html(Data.DMG_COLORS.fire)
				elif tmpl.dmg.has("light"): pcol = Color.html(Data.DMG_COLORS.light)
				elif tmpl.dmg.has("holy"): pcol = Color.html(Data.DMG_COLORS.holy)
				elif tmpl.dmg.has("void"): pcol = Color.html(Data.DMG_COLORS.void)
				pr.setup(origin + d * 0.8, d, pcol, 0.12 if not "firearm" in tmpl.tags else 0.09)
				if p.stats.flag("ricochet") and def.speed > 0: pr.homing = 0.0
		"dash":
			var dist: float = def.dist * (1.5 if p.stats.flag("ghost_step") and false else 1.0)
			# QA r4: on touch the aim assist snaps aim_dir onto the nearest foe, so a dash used to escape
			# went INTO the enemy. With the stick held, dash where the stick points (like the dodge roll).
			if (Game.touch or p.bot) and p.move_wish.length() > 0.35:
				dir = Vector3(p.move_wish.x, 0, p.move_wish.z).normalized()
			p.start_dash(dir, dist, 0.22, def.get("invuln", 0.3))
			Sfx.play("dodge")
			if def.has("trail"):
				var tr_tmpl = tmpl.duplicate(true)
				for i in 5:
					var pos = p.global_position + dir * (dist * float(i) / 4.0)
					var z = Zone.new()
					z.radius = 1.6; z.dur = def.trail_dur; z.tick = 0.5; z.color = col; z.team = "player"; z.src = p; z.light_energy = 1.2
					z.deliver = func(t): deliver(p, tr_tmpl, t)
					z.start.call_deferred(pos)
			if def.has("buff"):
				var bm: Array = []
				for m in def.buff: bm.append(m.duplicate())
				p.add_buff(skill_id, def.buff_dur, bm, [], col, true)
		"mark":
			var tg2 = best_target(p, def.range, 20.0)
			p.rig.play("cast", 0.4)
			if tg2:
				tg2.apply_status("marked", def.dur, 0.0, p)
				Fx.ring(tg2.global_position, 1.2, col, 0.4)
				Sfx.play("holy", -6)
		"nova":
			var r2: float = def.radius * area
			p.rig.play("cast", 0.4)
			Fx.ring(p.global_position, r2, col, 0.5)
			Fx.burst(p.global_position + Vector3(0, 1, 0), col, 20, 7, 0.6)
			Sfx.play(cast_sfx(tmpl, def))
			Fx.light_flash(p.global_position + Vector3(0, 1.5, 0), col, 4.0, r2 * 1.5, 0.4)
			for f in foes_in_radius(p, p.global_position, r2):
				deliver(p, tmpl, f, 5.0)
				if def.has("status") and def.status.has("stun"):
					pass
		"ground_aoe":
			var tp = p.aim_point
			var d_flat = Vector2(tp.x - p.global_position.x, tp.z - p.global_position.z)
			if d_flat.length() > def.range:
				tp = p.global_position + dir * def.range
			p.rig.play("cast", 0.45)
			var z = Zone.new()
			z.mode = "delayed"; z.radius = def.radius * area; z.delay = def.delay; z.color = col; z.team = "player"; z.src = p
			z.vfx = def.get("vfx", "disc")
			z.sound = "fire" if tmpl.dmg.has("fire") else "holy"
			z.deliver = func(t): deliver(p, tmpl, t, 4.0)
			if def.has("light"):
				z.on_fire = func(pos):
					var lz = Zone.new()
					lz.mode = "tick"; lz.radius = z.radius; lz.dur = def.light; lz.tick = 1.0; lz.color = col; lz.team = "player"; lz.light_energy = 2.5; lz.src = p
					lz.deliver = func(t): deliver(p, tmpl, t, 0.0, 0.3)
					lz.start(pos)
			elif def.has("lingers"):
				z.on_fire = func(pos):
					var lz2 = Zone.new()
					lz2.mode = "tick"; lz2.radius = z.radius; lz2.dur = def.lingers; lz2.tick = 0.5; lz2.color = col; lz2.team = "player"; lz2.src = p
					lz2.deliver = func(t): deliver(p, tmpl, t, 0.0, 0.25)
					lz2.start(pos)
			z.start(tp)
		"chain":
			var first = best_target(p, def.range, 30.0)
			p.rig.play("cast", 0.35)
			Sfx.play("zap")
			if first == null:
				Fx.beam(origin, origin + dir * 8.0, col, 0.1)
				return
			var hit_list: Array = []
			var cur: Actor = first
			var from2 = origin
			var jumps: int = def.chain + sup.chain + int(p.stats.a("chain"))
			for j in jumps + 1:
				if cur == null: break
				Fx.beam(from2, cur.global_position + Vector3(0, 1.0, 0), col, 0.18, 0.07)
				deliver(p, tmpl, cur, 1.5)
				hit_list.append(cur)
				from2 = cur.global_position + Vector3(0, 1.0, 0)
				var nxt: Actor = null
				var bd = 9.0
				for f in p.get_tree().get_nodes_in_group("team_enemy"):
					if f is Actor and f.alive and not (f in hit_list):
						var dd = cur.global_position.distance_to(f.global_position)
						if dd < bd: bd = dd; nxt = f
				cur = nxt
		"zone":
			var tpz = p.aim_point
			if Vector2(tpz.x - p.global_position.x, tpz.z - p.global_position.z).length() > 10.0:
				tpz = p.global_position + dir * 10.0
			p.rig.play("cast", 0.5)
			var z2 = Zone.new()
			z2.mode = "tick"; z2.radius = def.radius * area; z2.dur = def.dur * (1.0 + p.stats.i("dur") / 100.0); z2.tick = def.tick; z2.color = col; z2.team = "player"; z2.src = p; z2.light_energy = 1.5
			z2.slow = def.get("slow", 0.0)
			z2.ward = def.get("ward", 0.0) / 100.0
			z2.bind_on_enter = def.status.has("bind") if def.has("status") else false
			z2.deliver = func(t): deliver(p, tmpl, t, 0.0, def.tick)
			Sfx.play(cast_sfx(tmpl, def))
			z2.start(tpz)
		"cone":
			var rng3: float = def.range * area
			p.rig.play("cast", 0.4)
			Sfx.play("holy")
			Fx.ring(p.global_position + dir * rng3 * 0.5, rng3 * 0.5, col, 0.3)
			for i in 8:
				var a2 = deg_to_rad(randf_range(-def.arc / 2, def.arc / 2))
				Fx.beam(origin, origin + dir.rotated(Vector3.UP, a2) * rng3, col, 0.14, 0.05)
			for f in foes_in_cone(p, p.global_position, dir, rng3, def.arc):
				var bonus = 1.0
				if def.has("bonus_vs"):
					for t in def.bonus_vs:
						if t in f.tags: bonus = 1.0 + def.bonus / 100.0
				deliver(p, tmpl, f, def.get("knock", 2.0) * 2.0, bonus)
		"banish":
			var tg3 = best_target(p, def.range, 25.0)
			p.rig.play("cast", 0.5)
			Sfx.play("holy")
			if tg3 == null:
				Fx.beam(origin, origin + dir * 8.0, col, 0.2, 0.1); return
			Fx.beam(origin, tg3.global_position + Vector3(0, 1.0, 0), col, 0.3, 0.14)
			Fx.pillar(tg3.global_position, 1.0, col, 0.4, 8.0)
			var tags_ok = false
			for t in def.execute_tags:
				if t in tg3.tags: tags_ok = true
			if tags_ok and tg3.hp <= tg3.max_hp * def.execute and not tg3.is_boss:
				tg3.take_hit({"dmg": {"holy": tg3.hp + 10.0}, "src": p, "crit": true})
				Fx.number(tg3.global_position + Vector3(0, 2.6, 0), "BANISHED", Color(1, 0.95, 0.6), 0.016)
			else:
				deliver(p, tmpl, tg3, 2.0, 1.4 if tags_ok else 1.0)
				tg3.apply_status("fear", 2.5, 0.0, p)
		"trap":
			p.rig.play("stab", 0.3)
			var z3 = Zone.new()
			z3.mode = "trap"; z3.radius = def.radius * area; z3.color = col; z3.team = "player"; z3.src = p
			z3.triggers = 2 if p.stats.flag("double_trap") else 1
			z3.deliver = func(t): deliver(p, tmpl, t, 3.0)
			z3.life_trap = def.dur
			z3.sound = "slam"
			z3.start(p.global_position + dir * 1.2)
		"summon":
			p.rig.play("cast", 0.5)
			Sfx.play("void")
			var pos2 = p.global_position + dir * 2.0
			p.spawn_ally(def.minion, pos2, def.dur, tmpl)
		"drain":
			var rng4: float = def.range * area
			p.rig.play("cast", 0.2)
			var hits2 = foes_in_cone(p, p.global_position, dir, rng4, def.arc)
			Fx.beam(origin, origin + dir * minf(rng4, 6.0), col, 0.12, 0.06)
			for f in hits2:
				var dealt = deliver(p, tmpl, f, 0.0, 1.0)
				var pct: float = def.get("leech", 40.0) / 100.0
				if not p.stats.flag("legion"):
					p.heal(dealt * pct * 0.5)
				p.spirit = minf(p.max_spirit, p.spirit + dealt * 0.04)
	# echo
	var echo_pct = 0.0
	if "echo" in sup.flags: echo_pct = 0.6
	if p.stats.flag("echo"): echo_pct = maxf(echo_pct, 0.4)
	if echo_pct > 0.0 and echo >= 1.0 and kind not in ["buff", "dash", "summon", "mark"]:
		p.get_tree().create_timer(0.4).timeout.connect(func():
			if is_instance_valid(p) and p.alive:
				execute(p, skill_id, slot, echo_pct))

static func _slash_vfx(p: Player, dir: Vector3, rng_: float, arc: float, col: Color) -> void:
	var m = MeshInstance3D.new()
	var s = CylinderMesh.new()
	s.top_radius = rng_; s.bottom_radius = rng_; s.height = 0.05; s.radial_segments = 16
	m.mesh = s
	m.material_override = Models.mat(Color(col, 0.5), 0.5, 2.5, 0.45)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Game.world.add_child(m)
	m.global_position = p.global_position + Vector3(0, 0.9, 0)
	# squash into a wedge-ish disc oriented to dir
	m.look_at(m.global_position + dir, Vector3.UP)
	m.scale = Vector3(1, 1, 1)
	var tw = m.create_tween()
	tw.tween_property(m, "transparency", 1.0, 0.18)
	tw.tween_callback(m.queue_free)


## Cast sound by the skill's element (chill/poison statuses first, then damage types).
static func cast_sfx(tmpl: Dictionary, def: Dictionary) -> String:
	var st: Dictionary = def.get("status", {})
	if st.has("chill") or st.has("freeze") or tmpl.dmg.has("cold") or tmpl.dmg.has("frost"): return "cast_frost"
	if st.has("poison") or st.has("plague") or tmpl.dmg.has("poison"): return "cast_poison"
	for k in ["fire", "lightning", "holy", "void"]:
		if tmpl.dmg.has(k): return "cast_" + k
	return "cast_holy"
