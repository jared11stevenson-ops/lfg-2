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
	var def: Dictionary = Paths.eff(skill_id)   # v1.0.3 paths: masteries + the calling's Path
	var c: float = def.get("cost", 0.0)
	c *= 1.0 + sup.cost_inc / 100.0
	if p.stats.flag("echo"): c *= 1.3
	return c

static func cast_time(p: Player, skill_id: String, sup: Dictionary) -> float:
	var def: Dictionary = Paths.eff(skill_id)   # v1.0.3 paths: masteries + the calling's Path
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
	var def: Dictionary = Paths.eff(skill_id)   # v1.0.3 paths: masteries + the calling's Path
	mult *= maxf(0.05, 1.0 + float(def.get("mmore", 0.0)) / 100.0)   # v0.6 mastery rank bonus + transforms
	if p.fourth_cast_on and "spell" in def.get("tags", []): mult *= 1.5   # Staff of Horeb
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
	if typeof(def.get("status")) == TYPE_DICTIONARY:
		for k in def.status: status[k] = def.status[k].duplicate()
	for k in sup.status: status[k] = sup.status[k].duplicate()
	for sid in DEFAULT_DUR:
		if sid in status: continue
		if p.stats.a("chance." + sid) > 0.0:
			status[sid] = [0.0, DEFAULT_DUR[sid]]
	if p.stats.flag("elemental_crits"): pass
	return {"dmg": out, "status": status, "tags": tags, "skill": skill_id, "leech": def.get("leech", 0.0) + sup.leech, "stun": def.get("stun", 0.0) * (1.0 + sup.stun_more) + p.stats.a("stun") * 0.02, "cull": sup.cull, "crit_bonus": sup.crit, "src": p, "mdef": def, "mflags": def.get("mflags", [])}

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
	var md: Dictionary = tmpl.get("mdef", {})
	var mf: Array = tmpl.get("mflags", [])
	mult *= _relic_mult(p, tmpl, target, mf)
	mult *= Paths.hit_mult(p, tmpl, target)   # v1.0.3 paths
	if not crit and Paths.force_crit(p, tmpl, target): crit = true   # v1.0.3 paths
	if S.flag("first_crit") and not tmpl.get("secondary", false) and not target.has_meta("pc_hit"):
		target.set_meta("pc_hit", true)
		crit = true
		Mastery.mark("first_crit")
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
		mult *= (150.0 + S.a("crit.mult") + float(md.get("crit_dmg", 0.0))) / 100.0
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
	var sdef: Dictionary = md if not md.is_empty() else Data.skills.get(tmpl.skill, {})
	if tmpl.skill != "" and sdef.has("execute") and not sdef.has("execute_tags"):
		exec_th = maxf(exec_th, float(sdef.execute))
	if S.flag("weigh_souls") and not target.is_boss and target.hp <= target.max_hp * 0.12:
		exec_th = maxf(exec_th, 0.12); Mastery.mark("weigh_souls")
	if exec_th > 0.0 and target.hp <= target.max_hp * exec_th and not target.is_boss:
		hit.dmg = {"void": target.hp + 5.0}
		hit.crit = true
	elif exec_th > 0.0 and target.is_boss and target.hp <= target.max_hp * exec_th * 0.4:
		hit.dmg["phys"] = hit.dmg.get("phys", 0.0) + target.max_hp * 0.02
	var dealt = target.take_hit(hit)
	var killed: bool = hp_before > 0.0 and not target.alive
	p.on_dealt(target, hit, dealt, tmpl)
	Mastery.on_hit(p, tmpl, target, killed)
	if not tmpl.get("secondary", false):
		_after_hit(p, tmpl, target, hit, dealt, killed)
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
	var def: Dictionary = Paths.eff(skill_id)   # v1.0.3 paths: masteries + the calling's Path
	var mf: Array = def.get("mflags", [])
	var sup = supports_of(p, skill_id)
	var area = 1.0 + (p.stats.i("area") + sup.area + float(def.get("marea", 0.0))) / 100.0
	var origin = p.global_position + Vector3(0, 1.0, 0)
	var dir = p.aim_dir
	var col = Color.html(def.color)
	var mult = echo
	var tmpl = build_template(p, skill_id, sup, mult)
	var kind: String = def.kind
	p.last_skill_tags = tmpl.tags
	if echo >= 1.0: Mastery.on_cast(p, skill_id, def)
	# mastery "nth": every Nth use is a heavier blow (wider arc, extra status, heal)
	var nth_hit := false
	if "nth" in mf and echo >= 1.0:
		var nc: int = int(p.mcount.get(skill_id, 0)) + 1
		p.mcount[skill_id] = nc
		if nc % maxi(int(def.get("nth", 3)), 2) == 0:
			nth_hit = true
			Mastery.mark("nth")
			for t in tmpl.dmg: tmpl.dmg[t] *= float(def.get("nth_mult", 1.5))
			for k in def.get("nth_status", {}): tmpl.status[k] = (def.nth_status[k] as Array).duplicate()
			if def.has("nth_heal"): p.heal(p.max_hp * float(def.nth_heal))
			Fx.ring(p.global_position, 2.0 + float(def.get("range", 2.5)), col.lightened(0.3), 0.35)
	Paths.pre_cast(p, skill_id, def, tmpl, echo)   # v1.0.3 paths: spenders / stored charges scale the template
	var pt_done := Paths.override(p, skill_id, def, tmpl, dir, col, echo, area)   # v1.0.3 paths: reworked shapes
	match ("" if pt_done else kind):
		"melee_arc":
			var rng_ = (def.range + (p.weapon_range() - 2.6) * 0.5) * area
			var arc: float = minf(def.arc * (1.0 + sup.area / 200.0) * (float(def.get("nth_arc", 1.0)) if nth_hit else 1.0), 360.0)
			p.rig.play("swing", def.cast * 0.9)
			Sfx.play("swing")
			_slash_vfx(p, dir, rng_, arc, col)
			var hits = foes_in_cone(p, p.global_position, dir, rng_, arc)
			var combo_mult = 1.0
			if def.has("combo"):
				p.combo = (p.combo + 1) % int(def.combo)
				if p.combo == int(def.combo) - 1: combo_mult = 1.6
			for f in hits:
				deliver(p, tmpl, f, 3.5, combo_mult)
			if hits.size() > 0:
				Fx.shake(0.06 + 0.02 * minf(hits.size(), 5))
				p.hitstop(0.04)
			if echo >= 1.0:
				if "wave" in mf and (not def.has("combo") or combo_mult > 1.0): _wave(p, tmpl, dir, def, col)
				if "fissure" in mf: _fissure(p, tmpl, p.global_position, dir, def, col)
				if "zone" in mf: _zone(p, tmpl, p.global_position + dir * rng_ * 0.6, def, col)
				if p.stats.flag("aftershock") and "aoe" in tmpl.tags: _aftershock(p, tmpl, p.global_position + dir * rng_ * 0.5, rng_ * 0.7, col)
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
				if "pull" in mf: _pull(p, pos, r * 1.7, float(def.get("pull", 3.0)))
				for f in foes_in_radius(p, pos, r):
					deliver(p, tmpl, f, 7.0)
				if echo >= 1.0:
					if "zone" in mf: _zone(p, tmpl, pos, def, col)
					if "fissure" in mf: _fissure(p, tmpl, pos, dir, def, col)
					if p.stats.flag("aftershock"): _aftershock(p, tmpl, pos, r, col)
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
					if "fissure" in mf: _fissure(p, tmpl, from, dir, def, col)
					if p.stats.flag("aftershock"): _aftershock(p, tmpl, tg.global_position, def.radius * area, col)
			)
		"buff":
			var mods: Array = []
			for m in def.get("mods", []): mods.append(m.duplicate())
			p.add_buff(skill_id, def.dur * (1.0 + p.stats.i("dur") / 100.0), mods, def.get("flags", []), col)
			if "pulse" in mf: p.set_buff_pulse(skill_id, _pulse_tmpl(p, def, skill_id), float(def.get("pulse_r", 4.0)))
			if "orbit" in mf: _orbit(p, tmpl if not tmpl.dmg.is_empty() else _pulse_tmpl(p, def, skill_id), def, col, def.dur)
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
			var lantern := false
			if p.stats.flag("lantern_shot") and echo >= 1.0:
				p.lantern_n += 1
				if p.lantern_n % 3 == 0: lantern = true; Mastery.mark("lantern_shot")
			if echo >= 1.0:
				for fl in ["split", "bounce", "seek"]:
					if fl in mf: Mastery.mark(fl)
				if "recoil" in mf:
					p.start_dash(-dir, 4.0, 0.18, 0.2); Mastery.mark("recoil")
				if "orbit" in mf and p.orbit_ready(skill_id, float(def.get("orbit_dur", 4.0))): _orbit(p, tmpl, def, col, float(def.get("orbit_dur", 4.0)))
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
				pr.fork = "fork" in sup.flags or "split" in mf
				if "bounce" in mf: pr.bounces += int(def.get("bounces", 1))
				if "seek" in mf: pr.homing = float(def.get("homing", 4.0))
				pr.trail_light = tmpl.dmg.has("fire") or tmpl.dmg.has("light") or tmpl.dmg.has("holy")
				pr.deliver = func(t): deliver(p, tmpl, t, 2.0)
				if lantern:
					pr.deliver = func(t):
						deliver(p, tmpl, t, 2.0)
						_lantern_burst(p, t)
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
			if "nova_end" in mf:
				var ntm = _sub(tmpl, float(def.get("nova_mult", 1.0)), {"status": def.get("nova_status", {}).duplicate(true)})
				if ntm.dmg.is_empty(): ntm = _pulse_tmpl(p, def, skill_id, float(def.get("nova_mult", 1.0)), def.get("nova_status", {}))
				var nr: float = float(def.get("nova_r", 3.5)) * area
				p.get_tree().create_timer(0.24).timeout.connect(func():
					if not is_instance_valid(p) or not p.alive: return
					Fx.ring(p.global_position, nr, col, 0.4)
					Fx.burst(p.global_position + Vector3(0, 0.6, 0), col, 18, 6, 0.5)
					Fx.shake(0.2)
					Sfx.play("slam", -4)
					Mastery.mark("nova_end")
					for f in foes_in_radius(p, p.global_position, nr): deliver(p, ntm, f, 5.0))
			if def.has("trail"):
				var tr_tmpl = tmpl.duplicate(true)
				if tr_tmpl.dmg.is_empty() or def.trail != Data.skills[skill_id].get("trail", {}):
					tr_tmpl = _pulse_tmpl(p, {"pulse_type": def.trail.keys()[0], "pulse_mult": 0.0, "flat": def.trail}, skill_id)
				for i in 5:
					var pos = p.global_position + dir * (dist * float(i) / 4.0)
					var z = Zone.new()
					z.radius = 1.6; z.dur = def.trail_dur; z.tick = 0.5; z.color = col; z.team = "player"; z.src = p; z.light_energy = 1.2 if i % 2 == 0 else 0.0
					if "trail_slow" in mf: z.slow = float(def.get("zone_slow", 0.4)); Mastery.mark("trail_slow")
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
				var marks: Array = [tg2]
				if "multi" in mf: marks.append_array(_near_foes(p, tg2, int(def.get("multi", 3)) - 1, float(def.get("multi_spread", 8.0))))
				for mt in marks:
					mt.apply_status("marked", def.dur, 0.0, p)
					Fx.ring(mt.global_position, 1.2, col, 0.4)
					if "mark_status" in mf:
						for k in def.get("mark_status", {}): mt.apply_status(k, float(def.mark_status[k][1]), (p.weapon_damage()[0] + p.weapon_damage()[1]) * 0.15, p)
						Mastery.mark("mark_status")
					if "burst_kill" in mf: mt.set_meta("mark_burst", [float(def.get("burst_pct", 0.3)), float(def.get("burst_r", 4.0))])
				if marks.size() > 1: Mastery.mark("multi")
				Sfx.play("holy", -6)
		"nova":
			var r2: float = def.radius * area
			p.rig.play("cast", 0.4)
			Fx.ring(p.global_position, r2, col, 0.5)
			Fx.burst(p.global_position + Vector3(0, 1, 0), col, 20, 7, 0.6)
			Sfx.play(cast_sfx(tmpl, def))
			Fx.light_flash(p.global_position + Vector3(0, 1.5, 0), col, 4.0, r2 * 1.5, 0.4)
			if "pull" in mf: _pull(p, p.global_position, r2 * 1.6, float(def.get("pull", 3.0)))
			if "zone" in mf and echo >= 1.0: _zone(p, tmpl, p.global_position, def, col)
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
			if "follow" in mf: tp = p.global_position
			if "multi" in mf and echo >= 1.0:
				Mastery.mark("multi")
				var nm: int = int(def.get("multi", 3))
				var sp: float = float(def.get("multi_spread", 3.0))
				for k in nm - 1:
					var a3 = TAU * float(k) / float(nm - 1) + p.rng.randf() * 0.6
					var zz = Zone.new()
					zz.mode = "delayed"; zz.radius = def.radius * area; zz.delay = def.delay + 0.12 * (k + 1); zz.color = col; zz.team = "player"; zz.src = p
					zz.vfx = def.get("vfx", "disc"); zz.sound = "fire" if tmpl.dmg.has("fire") else "holy"
					zz.deliver = func(t): deliver(p, tmpl, t, 4.0)
					zz.start(tp + Vector3(cos(a3), 0, sin(a3)) * sp)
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
					if "zone_pull" in mf:
						lz2.deliver = func(t):
							_pull_one(p, t, lz2.global_position, float(def.get("pull", 0.8)))
							deliver(p, tmpl, t, 0.0, 0.25)
					lz2.start(pos)
					if "follow" in mf: _follow(p, lz2, def.lingers)
			if "pull" in mf:
				var prev: Callable = z.on_fire
				z.on_fire = func(pos):
					_pull(p, pos, z.radius * 1.8, float(def.get("pull", 3.0)))
					if prev.is_valid(): prev.call(pos)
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
				if not (j > 0 and Mastery.fx("arc", [from2, cur.global_position + Vector3(0, 1.0, 0), col])):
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
			if "zone_pull" in mf:
				z2.deliver = func(t):
					_pull_one(p, t, z2.global_position, float(def.get("pull", 1.0)))
					deliver(p, tmpl, t, 0.0, def.tick)
			if "chain_hit" in mf: Mastery.mark("chain_zone")
			if "follow" in mf: tpz = p.global_position
			Sfx.play(cast_sfx(tmpl, def))
			z2.start(tpz)
			if "follow" in mf: _follow(p, z2, z2.dur)
		"cone":
			var rng3: float = def.range * area
			p.rig.play("cast", 0.4)
			Sfx.play("holy")
			Fx.ring(p.global_position + dir * rng3 * 0.5, rng3 * 0.5, col, 0.3)
			for i in 8:
				var a2 = deg_to_rad(randf_range(-def.arc / 2, def.arc / 2))
				Fx.beam(origin, origin + dir.rotated(Vector3.UP, a2) * rng3, col, 0.14, 0.05)
			if "zone" in mf and echo >= 1.0: _zone(p, tmpl, p.global_position + dir * rng3 * 0.5, def, col)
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
			var bans: Array = [tg3]
			if "multi" in mf:
				bans.append_array(_near_foes(p, tg3, int(def.get("multi", 3)) - 1, float(def.get("multi_spread", 8.0))))
				if bans.size() > 1: Mastery.mark("multi")
			for bt in bans:
				if bt != tg3: Fx.beam(origin, bt.global_position + Vector3(0, 1.0, 0), col, 0.3, 0.1)
				var tags_ok = false
				for t in def.execute_tags:
					if t in bt.tags: tags_ok = true
				if Paths.branded(bt): tags_ok = true   # v1.0.3 paths (Driver of Swine)
				if tags_ok and bt.hp <= bt.max_hp * def.execute and not bt.is_boss:
					var hpb = bt.hp
					bt.take_hit({"dmg": {"holy": bt.hp + 10.0}, "src": p, "crit": true})
					Fx.number(bt.global_position + Vector3(0, 2.6, 0), "BANISHED", Color(1, 0.95, 0.6), 0.016)
					Mastery.on_hit(p, tmpl, bt, not bt.alive)
					if hpb > 0.0 and not bt.alive and "burst_kill" in mf: _burst(p, tmpl, bt, mf)
					Paths.after_banish(p, tmpl, bt, hpb > 0.0 and not bt.alive)   # v1.0.3 paths
				else:
					var hpb2 = bt.hp
					deliver(p, tmpl, bt, 2.0, 1.4 if tags_ok else 1.0)
					bt.apply_status("fear", 2.5, 0.0, p)
					Paths.after_banish(p, tmpl, bt, hpb2 > 0.0 and not bt.alive)   # v1.0.3 paths
		"trap":
			p.rig.play("stab", 0.3)
			var z3 = Zone.new()
			z3.mode = "trap"; z3.radius = def.radius * area; z3.color = col; z3.team = "player"; z3.src = p
			z3.triggers = 2 if p.stats.flag("double_trap") else 1
			z3.deliver = func(t): deliver(p, tmpl, t, 3.0)
			z3.life_trap = def.dur
			z3.sound = "slam"
			if "rearm" in mf: z3.triggers += 1; Mastery.mark("rearm")
			if "pull" in mf: z3.on_fire = func(pos): _pull(p, pos, z3.radius * 1.8, float(def.get("pull", 4.0)))
			z3.start(p.global_position + dir * 1.2)
			if "multi" in mf and echo >= 1.0:
				Mastery.mark("multi")
				for k in int(def.get("multi", 3)) - 1:
					var side = -1.0 if k % 2 == 0 else 1.0
					var zt = Zone.new()
					zt.mode = "trap"; zt.radius = def.radius * area; zt.color = col; zt.team = "player"; zt.src = p
					zt.triggers = z3.triggers
					zt.deliver = func(t): deliver(p, tmpl, t, 3.0)
					zt.life_trap = def.dur; zt.sound = "slam"
					if "pull" in mf: zt.on_fire = func(pos): _pull(p, pos, zt.radius * 1.8, float(def.get("pull", 4.0)))
					zt.start(p.global_position + dir.rotated(Vector3.UP, side * 0.55 * (k / 2 + 1)) * (1.2 + float(def.get("multi_spread", 2.5)) * 0.5 * (k / 2 + 1)))
		"summon":
			p.rig.play("cast", 0.5)
			Sfx.play("void")
			var pos2 = p.global_position + dir * 2.0
			p.spawn_ally(def.minion, pos2, def.dur, tmpl)
			if "minions" in mf:
				for k in int(def.get("minions", 2)) - 1:
					p.spawn_ally(def.minion, pos2 + dir.rotated(Vector3.UP, PI / 2) * (1.6 * (k + 1)), def.dur, tmpl)
				Mastery.mark("minions")
			if "fissure" in mf: _fissure(p, tmpl, p.global_position, dir, def, col)
			if "zone" in mf: _zone(p, tmpl, pos2, def, col)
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
			if "zone" in mf and hits2.size() > 0:
				var zc: int = int(p.mcount.get(skill_id + "_z", 0)) + 1
				p.mcount[skill_id + "_z"] = zc
				if zc % 6 == 1: _zone(p, tmpl, hits2[0].global_position, def, col)
	Paths.post_cast(p, skill_id, def, tmpl, dir, col, echo, area)   # v1.0.3 paths
	if echo >= 1.0:
		_after_cast(p, def, mf, skill_id, tmpl, col)
	# echo
	var echo_pct = 0.0
	var echo_n := 1
	if "echo" in sup.flags: echo_pct = 0.6
	if p.stats.flag("echo"): echo_pct = maxf(echo_pct, 0.4)
	if "echo" in mf:
		echo_pct = maxf(echo_pct, float(def.get("echo", 0.5)))
		echo_n = int(def.get("echo_n", 1))
	if echo_pct > 0.0 and echo >= 1.0 and kind not in ["buff", "dash", "summon", "mark"]:
		for en in echo_n:
			p.get_tree().create_timer(0.4 + 0.4 * en).timeout.connect(func():
				if is_instance_valid(p) and p.alive:
					if "echo" in mf:
						Mastery.mark("echo")
						if not Mastery.fx("echo", [p.rig, 0.0]): Fx.afterimage(p.rig, col)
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


# ================================================================== v0.6 masteries & relics
## A copy of a template for a follow-up hit (fissure, burst, arc...): scaled, never re-triggers follow-ups.
static func _sub(tmpl: Dictionary, m: float, extra: Dictionary = {}) -> Dictionary:
	var t: Dictionary = tmpl.duplicate()
	var dd := {}
	for k in tmpl.get("dmg", {}): dd[k] = tmpl.dmg[k] * m
	t["dmg"] = dd
	t["status"] = tmpl.get("status", {}).duplicate()
	t["secondary"] = true
	t["_xph"] = 99
	for k in extra:
		if k == "status":
			for s in extra.status: t.status[s] = extra.status[s]
		else: t[k] = extra[k]
	return t

## Damage template for skills without their own damage (buff pulses, dash bursts): weapon or level based.
static func _pulse_tmpl(p: Player, def: Dictionary, skill_id: String, m: float = -1.0, status: Dictionary = {}) -> Dictionary:
	var typ: String = def.get("pulse_type", "phys")
	var mult: float = float(def.get("pulse_mult", 0.5)) if m < 0.0 else m
	var wd = p.weapon_damage()
	var amt: float = (wd[0] + wd[1]) * 0.5 * mult
	amt = maxf(amt, 10.0 * Data.dmg_scale(p.level) * mult)
	var dm := {typ: amt}
	if def.has("flat"):
		dm = {}
		var sc = 1.0 + 0.13 * float(p.level - 1)
		for t in def.flat: dm[t] = lerpf(def.flat[t][0], def.flat[t][1], p.rng.randf()) * sc
	var tags: Array = ["aoe", "spell" if typ != "phys" else "attack", typ]
	for t in dm.keys():
		var inc = p.stats.tagged_inc("dmg", tags) / 100.0
		dm[t] = dm[t] * (1.0 + inc) * p.stats.m("dmg") * p.stats.m("dmg." + t) * p.stats.tagged_more("dmg", tags)
	var st := {}
	for k in status: st[k] = (status[k] as Array).duplicate()
	for k in def.get("pulse_status", {}): st[k] = (def.pulse_status[k] as Array).duplicate()
	return {"dmg": dm, "status": st, "tags": tags, "skill": skill_id, "leech": 0.0, "stun": 0.0, "cull": 0.0, "crit_bonus": 0.0, "src": p, "mdef": {}, "mflags": [], "secondary": true}

static func _dom_type(tmpl: Dictionary) -> String:
	var best = "phys"; var bv = -1.0
	for t in tmpl.get("dmg", {}):
		if tmpl.dmg[t] > bv: bv = tmpl.dmg[t]; best = t
	return best

static func _sfx(id: String, fallback: String, vol: float = -4.0) -> void:
	Sfx.play(id if Sfx.streams.has(id) else fallback, vol)

## Relic (unique / set) conditional damage multipliers and mastery target conditions.
static func _relic_mult(p: Player, tmpl: Dictionary, target: Actor, mf: Array) -> float:
	var m := 1.0
	var S = p.stats
	if "giant" in mf:
		var ratio = target.max_hp / maxf(p.max_hp, 1.0)
		m *= 1.0 + clampf((ratio - 0.5) * 0.5, 0.0, 1.0) + (0.3 if target.is_boss else 0.0)
		Mastery.mark("giant")
	var far = "far" in mf or S.flag("far_sight")
	if far:
		var dd = Vector2(target.global_position.x - p.global_position.x, target.global_position.z - p.global_position.z).length()
		m *= 1.0 + clampf((dd - 6.0) / 12.0, 0.0, 1.0) * 0.4
		if dd > 6.0: Mastery.mark("far" if "far" in mf else "far_sight")
	if S.flag("giant_bane") and target.max_hp > p.max_hp:
		m *= 1.0 + clampf((target.max_hp / maxf(p.max_hp, 1.0) - 1.0) * 0.3, 0.0, 0.6)
		Mastery.mark("giant_bane")
	if S.flag("stand_firm") and p.still_time >= 1.0:
		m *= 1.2
		Mastery.mark("stand_firm")
	return m

## Everything a hit can set off after it lands (mastery flags on the template, relic mechanics on the player).
static func _after_hit(p: Player, tmpl: Dictionary, target: Actor, hit: Dictionary, dealt: float, killed: bool) -> void:
	var mf: Array = tmpl.get("mflags", [])
	var md: Dictionary = tmpl.get("mdef", {})
	var S = p.stats
	Paths.after_hit(p, tmpl, target, hit, dealt, killed)   # v1.0.3 paths
	if "heal_hit" in mf:
		p.heal(p.max_hp * float(md.get("heal_hit", 0.03)))
		Mastery.mark("heal_hit")
	if "impact_burst" in mf:
		var st = _sub(tmpl, float(md.get("impact_mult", 0.5)))
		var r: float = float(md.get("burst_r", 3.0))
		Fx.ring(target.global_position, r, Color.html(md.get("color", "#ffffff")), 0.3)
		Fx.burst(target.global_position + Vector3(0, 1, 0), Color.html(Data.DMG_COLORS.get(_dom_type(tmpl), "#ffffff")), 12, 5, 0.4)
		for f in foes_in_radius(p, target.global_position, r):
			if f != target: deliver(p, st, f, 3.0)
		Mastery.mark("impact_burst")
	if "chain_hit" in mf:
		var near = _near_foes(p, target, int(md.get("chain_n", 1)), 7.0)
		var stc = _sub(tmpl, float(md.get("chain_mult", 0.5)))
		var cc = Color.html(md.get("color", "#9ac8ff"))
		for f in near:
			var a = target.global_position + Vector3(0, 1.0, 0)
			var b = f.global_position + Vector3(0, 1.0, 0)
			if not Mastery.fx("arc", [a, b, cc]): Fx.beam(a, b, cc, 0.16, 0.06)
			deliver(p, stc, f, 1.0)
		if not near.is_empty(): Mastery.mark("chain_hit")
	if killed and "burst_kill" in mf:
		_burst(p, tmpl, target, mf)
	if S.flag("storm_ravens") and hit.get("crit", false) and "spell" in tmpl.get("tags", []):
		var tot := 0.0
		for t in hit.dmg: tot += hit.dmg[t]
		var rt = _sub(tmpl, 0.0)
		rt.dmg = {"light": tot * 0.6}
		Fx.beam(target.global_position + Vector3(0, 12, 0), target.global_position + Vector3(0, 0.5, 0), Color(0.75, 0.85, 1.0), 0.2, 0.12)
		Fx.light_flash(target.global_position + Vector3(0, 2, 0), Color(0.7, 0.85, 1.0), 3.0, 8.0, 0.2)
		_sfx("zap", "zap", -6)
		if target.alive: deliver(p, rt, target, 0.0)
		Mastery.mark("storm_ravens")
	if killed and S.flag("echo_kill"):
		var nf = _near_foes(p, target, 1, 8.0)
		if not nf.is_empty():
			var et = _sub(tmpl, 0.8)
			Fx.beam(target.global_position + Vector3(0, 1.1, 0), nf[0].global_position + Vector3(0, 1.1, 0), Color(1, 0.85, 0.5), 0.2, 0.08)
			deliver(p, et, nf[0], 3.0)
			Mastery.mark("echo_kill")
	if killed and S.flag("sanctify"):
		var sr = _sub(tmpl, 0.0)
		sr.dmg = {"holy": maxf(dealt, 1.0) * 0.5}
		Fx.ring(target.global_position, 3.5, Color(1, 0.95, 0.6), 0.4)
		Fx.light_flash(target.global_position + Vector3(0, 1.5, 0), Color(1, 0.95, 0.6), 3.0, 6.0, 0.25)
		for f in foes_in_radius(p, target.global_position, 3.5):
			if f != target: deliver(p, sr, f, 2.0)
		Mastery.mark("sanctify")
	if "melee" in tmpl.get("tags", []):
		if S.flag("holy_water") and p.rng.randf() < 0.25:
			var wd = p.weapon_damage()
			var hw = _sub(tmpl, 0.0)
			hw.dmg = {"holy": (wd[0] + wd[1]) * 0.5 * 0.2 * (1.0 + S.tagged_inc("dmg", ["holy", "spell"]) / 100.0)}
			var z = Zone.new()
			z.mode = "tick"; z.radius = 2.2; z.dur = 3.0; z.tick = 0.5; z.color = Color(0.75, 0.9, 1.0); z.team = "player"; z.src = p
			z.deliver = func(t): deliver(p, hw, t)
			z.start(target.global_position)
			Mastery.mark("holy_water")
		if S.flag("gate_wave"):
			p.gate_n += 1
			if p.gate_n % 4 == 0:
				var wd2 = p.weapon_damage()
				var gw = _sub(tmpl, 0.0)
				gw.dmg = {"phys": (wd2[0] + wd2[1]) * 0.5 * 1.2 * S.tagged_more("dmg", ["melee"]) * (1.0 + S.tagged_inc("dmg", ["melee", "phys"]) / 100.0)}
				_wave(p, gw, p.aim_dir, {"wave_mult": 1.0, "wave_range": 11.0}, Color(0.85, 0.7, 0.45))
				Mastery.mark("gate_wave")

## Burst of a slain foe (burst_kill / mark_burst).
static func _burst(p: Player, tmpl: Dictionary, target: Actor, mf: Array, pct: float = -1.0, r: float = -1.0) -> void:
	var md: Dictionary = tmpl.get("mdef", {})
	if pct < 0.0: pct = float(md.get("burst_pct", 0.2))
	if r < 0.0: r = float(md.get("burst_r", 3.5))
	var typ = _dom_type(tmpl)
	var bt = _sub(tmpl, 0.0)
	bt.dmg = {typ: target.max_hp * pct}
	var col = Color.html(Data.DMG_COLORS.get(typ, "#ffffff"))
	Fx.ring(target.global_position, r, col, 0.45)
	Fx.burst(target.global_position + Vector3(0, 1, 0), col, 18, 6, 0.55)
	Fx.light_flash(target.global_position + Vector3(0, 1.2, 0), col, 2.5, r * 2.0, 0.25)
	Fx.shake(0.12)
	_sfx("fissure", "slam", -6)
	for f in foes_in_radius(p, target.global_position, r):
		if f != target: deliver(p, bt, f, 4.0)
	Mastery.mark("burst_kill")

static func _near_foes(p: Player, around: Node3D, n: int, maxd: float) -> Array:
	var cand: Array = []
	for f in p.get_tree().get_nodes_in_group("team_enemy"):
		if f is Actor and f.alive and f != around:
			var d = f.global_position.distance_to(around.global_position)
			if d <= maxd: cand.append([d, f])
	cand.sort_custom(func(a, b): return a[0] < b[0])
	var out: Array = []
	for i in mini(n, cand.size()): out.append(cand[i][1])
	return out

static func foes_near_line(p: Player, a: Vector3, b: Vector3, w: float) -> Array:
	var out: Array = []
	var A = Vector2(a.x, a.z); var B = Vector2(b.x, b.z)
	for f in p.get_tree().get_nodes_in_group("team_enemy"):
		if not (f is Actor) or not f.alive: continue
		var P = Vector2(f.global_position.x, f.global_position.z)
		var q = Geometry2D.get_closest_point_to_segment(P, A, B)
		if P.distance_to(q) <= w + f.radius * 0.6: out.append(f)
	return out

## A crack in the ground ahead that erupts a moment later.
static func _fissure(p: Player, tmpl: Dictionary, from: Vector3, dir: Vector3, def: Dictionary, col: Color) -> void:
	var L: float = float(def.get("fis_len", 6.0))
	var a = Vector3(from.x, 0.05, from.z) + dir * 0.8
	var b = a + dir * L
	var st = _sub(tmpl, float(def.get("fis_mult", 0.6)), {"stun": 0.3})
	if not Mastery.fx("fissure", [a, b, col, 0.6]):
		Fx.telegraph_line(a, dir, L, 1.1, 0.5, col.darkened(0.2))
	Mastery.mark("fissure")
	p.get_tree().create_timer(0.5).timeout.connect(func():
		if not is_instance_valid(p) or Game.world == null: return
		_sfx("fissure", "slam", -5)
		Fx.shake(0.14)
		for i in 4:
			Fx.burst(a.lerp(b, (i + 0.5) / 4.0) + Vector3(0, 0.3, 0), col, 8, 5, 0.45, 0.14, -10.0)
		for f in foes_near_line(p, a, b, 1.3): deliver(p, st, f, 3.0))

## Ground zone left by a skill (rubble, burning ground, holy ground...).
static func _zone(p: Player, tmpl: Dictionary, pos: Vector3, def: Dictionary, col: Color) -> void:
	var zt = _sub(tmpl, float(def.get("zone_mult", 0.2)), {"status": def.get("zone_status", {})})
	if zt.dmg.is_empty(): zt = _pulse_tmpl(p, def, tmpl.get("skill", ""), float(def.get("zone_mult", 0.2)), def.get("zone_status", {}))
	var z = Zone.new()
	z.mode = "tick"; z.radius = float(def.get("zone_r", 3.0)); z.dur = float(def.get("zone_dur", 4.0)); z.tick = 0.5
	z.color = col.darkened(0.15); z.team = "player"; z.src = p
	z.slow = float(def.get("zone_slow", 0.0))
	z.deliver = func(t): deliver(p, zt, t)
	z.start(pos)
	Mastery.mark("zone")

## Unique "aftershock": the same area shakes again for 60%.
static func _aftershock(p: Player, tmpl: Dictionary, pos: Vector3, r: float, col: Color) -> void:
	var st = _sub(tmpl, 0.6)
	p.get_tree().create_timer(0.5).timeout.connect(func():
		if not is_instance_valid(p) or Game.world == null: return
		Fx.ring(pos, r, Color(0.75, 0.6, 0.4), 0.35)
		Fx.dust(pos, 6, r * 0.5)
		Fx.shake(0.12)
		_sfx("fissure", "slam", -8)
		for f in foes_in_radius(p, pos, r): deliver(p, st, f, 2.0)
		Mastery.mark("aftershock"))

## A cutting wave that runs forward through everything in its path.
static func _wave(p: Player, tmpl: Dictionary, dir: Vector3, def: Dictionary, col: Color) -> void:
	var wt = _sub(tmpl, float(def.get("wave_mult", 0.8)))
	var pr = Projectile.new()
	pr.speed = 22.0
	pr.life = float(def.get("wave_range", 10.0)) / 22.0
	pr.src = p; pr.team = "player"; pr.pierce = 99; pr.hit_radius = 0.9
	pr.deliver = func(t): deliver(p, wt, t, 3.0)
	pr.setup(p.global_position + Vector3(0, 0.8, 0) + dir * 1.0, dir, col.lightened(0.2), 0.22)
	pr.scale = Vector3(2.4, 0.35, 1.0)
	Mastery.mark("wave")

## Orbiting stones / blades / sparks: a damaging ring around the hero for a while.
static func _orbit(p: Player, tmpl: Dictionary, def: Dictionary, col: Color, dur: float) -> void:
	var n: int = int(def.get("orbit_n", 3))
	var r: float = float(def.get("orbit_r", 2.4))
	var ot = _sub(tmpl, float(def.get("orbit_mult", 0.3)))
	var vis = Mastery.fx("orbit", [p, n, r, col, dur])
	var root := Node3D.new()
	root.add_to_group("mastery_orbit")
	p.add_child(root)
	root.position = Vector3(0, 1.0, 0)
	if not (vis is Node3D):
		var sm = SphereMesh.new(); sm.radius = 0.16; sm.height = 0.32; sm.radial_segments = 8; sm.rings = 4
		for i in n:
			var m = MeshInstance3D.new(); m.mesh = sm
			m.material_override = Models.mat(col.lightened(0.2), 0.4, 3.0)
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var a = TAU * float(i) / float(n)
			m.position = Vector3(cos(a), 0, sin(a)) * r
			root.add_child(m)
		var tw = root.create_tween().set_loops()
		tw.tween_property(root, "rotation:y", TAU, 1.1).from(0.0)
	var last := {}
	var tm = Timer.new(); tm.wait_time = 0.25; tm.autostart = true
	root.add_child(tm)
	var left := [dur]
	tm.timeout.connect(func():
		left[0] -= 0.25
		if not is_instance_valid(p) or not p.alive or left[0] <= 0.0:
			root.queue_free(); return
		var now = Time.get_ticks_msec()
		for f in foes_in_radius(p, p.global_position, r + 1.0):
			var d = Vector2(f.global_position.x - p.global_position.x, f.global_position.z - p.global_position.z).length()
			if d < r - 1.1: continue
			if now - int(last.get(f.get_instance_id(), -9999)) < 500: continue
			last[f.get_instance_id()] = now
			deliver(p, ot, f, 2.0)
			Mastery.mark("orbit"))

## Drag foes toward a point (knock impulse, so walls still stop them).
static func _pull(p: Player, center: Vector3, r: float, dist: float) -> void:
	var any := false
	for f in foes_in_radius(p, center, r):
		_pull_one(p, f, center, dist)
		any = true
	Fx.ring(center, r, Color(0.7, 0.6, 1.0, 0.8), 0.3)
	if any: Mastery.mark("pull")

static func _pull_one(p: Player, f: Actor, center: Vector3, dist: float) -> void:
	if f.is_boss or not f.alive: return
	var to = Vector3(center.x - f.global_position.x, 0, center.z - f.global_position.z)
	var d = to.length()
	if d < 0.9: return
	var want = minf(dist, d - 0.8)
	f.knock += to.normalized() * sqrt(36.0 * want)
	Mastery.mark("zone_pull" if dist < 1.5 else "pull")

## Keep a zone centred on the hero (follow transforms).
static func _follow(p: Player, z: Node3D, dur: float) -> void:
	if not is_instance_valid(z): return
	var rt = RemoteTransform3D.new()
	rt.update_rotation = false; rt.update_scale = false
	p.add_child(rt)
	rt.remote_path = rt.get_path_to(z)
	p.get_tree().create_timer(dur + 0.2).timeout.connect(func(): if is_instance_valid(rt): rt.queue_free())
	Mastery.mark("follow")

## Unique Lantern of the Wall: a lantern round bursts into fire.
static func _lantern_burst(p: Player, t: Actor) -> void:
	if not is_instance_valid(p) or not is_instance_valid(t): return
	var wd = p.weapon_damage()
	var amt = (wd[0] + wd[1]) * 0.5 * (1.0 + p.stats.tagged_inc("dmg", ["fire", "projectile"]) / 100.0) * p.stats.m("dmg")
	var lt = {"dmg": {"fire": amt}, "status": {"burn": [0.8, 4.0]}, "tags": ["attack", "fire", "aoe"], "skill": "", "stun": 0.0, "cull": 0.0, "crit_bonus": 0.0, "src": p, "leech": 0.0, "secondary": true}
	var pos = t.global_position
	Fx.ring(pos, 3.0, Color(1, 0.6, 0.25), 0.4)
	Fx.burst(pos + Vector3(0, 1, 0), Color(1, 0.6, 0.25), 16, 6, 0.5)
	Fx.light_flash(pos + Vector3(0, 1.5, 0), Color(1, 0.6, 0.25), 3.0, 7.0, 0.3)
	for f in foes_in_radius(p, pos, 3.0): deliver(p, lt, f, 3.0)

## Things a cast does once (not on echoes): shields, heals, one-off pulses, orbiting stones.
static func _after_cast(p: Player, def: Dictionary, mf: Array, skill_id: String, tmpl: Dictionary, col: Color) -> void:
	if mf.is_empty(): return
	if "heal_cast" in mf:
		p.heal(p.max_hp * float(def.get("heal_pct", 0.05)))
		Fx.burst(p.global_position + Vector3(0, 1, 0), Color(0.4, 1, 0.5), 12, 3)
		Mastery.mark("heal_cast")
	if "shield" in mf:
		p.add_shield(p.max_hp * float(def.get("shield_pct", 0.1)), 8.0)
		Mastery.mark("shield")
	if "pulse_once" in mf:
		var pt = _pulse_tmpl(p, def, skill_id)
		var r: float = float(def.get("pulse_r", 4.0))
		Fx.ring(p.global_position, r, col, 0.45)
		Fx.burst(p.global_position + Vector3(0, 0.8, 0), col, 16, 6, 0.5)
		Fx.shake(0.15)
		for f in foes_in_radius(p, p.global_position, r): deliver(p, pt, f, 5.0)
		Mastery.mark("pulse_once")
	if "orbit" in mf and def.kind in ["melee_arc", "chain"]:
		var cc: int = int(p.mcount.get(skill_id + "_o", 0)) + 1
		p.mcount[skill_id + "_o"] = cc
		# primaries spin the ring up at most once per orbit duration (combo finisher for blades)
		if (not def.has("combo") or p.combo == int(def.combo) - 1) and p.orbit_ready(skill_id, float(def.get("orbit_dur", 4.0))):
			_orbit(p, tmpl, def, col, float(def.get("orbit_dur", 4.0)))
