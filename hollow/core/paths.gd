class_name Paths
extends RefCounted
## v1.0.3 Paths (depth): at level 12 every calling picks one of two Paths (data/paths.json). A Path reworks two of
## the calling's own skills - a bundle in the mastery format laid over the skill's masteries, so eff() is the one
## place that knows about both - and from level 24 grants a capstone passive (stat mods + pt_ flags).
## ch.path = "" | path id. Old characters at level 12+ simply have no path yet and get the choice card.
## Behaviour flags start with pt_ and are acted on here, called from small hooks in core/skills.gd and
## actors/player.gd. Runtime counters live in metas on the player (pt_tally, pt_stored, pt_harvest...).

const DATA_PATH := "res://data/paths.json"

static var _d: Dictionary = {}
static var _cache := {}
## QA/tests: how often each path behaviour fired (tools/paths_test.gd).
static var fired := {}
## Carmel altars and Sentinel watch-fires on the ground: [pos, until_msec].
static var _altars: Array = []
static var _posts: Array = []

static func data() -> Dictionary:
	if _d.is_empty():
		var f = FileAccess.open(DATA_PATH, FileAccess.READ)
		if f:
			var p = JSON.parse_string(f.get_as_text())
			if typeof(p) == TYPE_DICTIONARY: _d = p
	return _d

static func mark(flag: String) -> void:
	fired[flag] = int(fired.get(flag, 0)) + 1

static func all() -> Dictionary:
	return data().get("paths", {})

static func get_def(pid: String) -> Dictionary:
	return all().get(pid, {})

static func unlock_level() -> int:
	return int(data().get("unlock_level", 12))

static func capstone_level() -> int:
	return int(data().get("capstone_level", 24))

## The two path ids of a calling, in data order.
static func for_calling(cls: String) -> Array:
	var out: Array = []
	for pid in all():
		if str(all()[pid].get("calling", "")) == cls: out.append(pid)
	return out

# ------------------------------------------------------------------ state
## Old saves: every character gets a path field ("" = not chosen). A path that no longer fits the calling is cleared.
static func ensure(ch: Dictionary) -> void:
	if ch.is_empty(): return
	var pid = ch.get("path", "")
	if typeof(pid) != TYPE_STRING: pid = ""
	if pid != "" and (get_def(pid).is_empty() or str(get_def(pid).calling) != str(ch.get("class", ""))): pid = ""
	ch["path"] = pid
	ch["path_changes"] = int(ch.get("path_changes", 0))

static func path_of(ch: Dictionary = {}) -> String:
	if ch.is_empty() and not Game.profile.is_empty(): ch = Game.profile.get("char", {})
	var pid = ch.get("path", "")
	return pid if typeof(pid) == TYPE_STRING else ""

## The choice is open: level 12 reached and nothing chosen.
static func pending(ch: Dictionary = {}) -> bool:
	if ch.is_empty() and not Game.profile.is_empty(): ch = Game.profile.get("char", {})
	if ch.is_empty(): return false
	return int(ch.get("level", 1)) >= unlock_level() and path_of(ch) == "" and not for_calling(str(ch.get("class", ""))).is_empty()

static func has_capstone(ch: Dictionary = {}) -> bool:
	if ch.is_empty() and not Game.profile.is_empty(): ch = Game.profile.get("char", {})
	return path_of(ch) != "" and int(ch.get("level", 1)) >= capstone_level()

static func choose(ch: Dictionary, pid: String) -> bool:
	if int(ch.get("level", 1)) < unlock_level(): return false
	var d := get_def(pid)
	if d.is_empty() or str(d.calling) != str(ch.get("class", "")): return false
	if path_of(ch) == pid: return false
	ch["path"] = pid
	_cache.clear()
	return true

static func change_cost(ch: Dictionary = {}) -> int:
	if ch.is_empty() and not Game.profile.is_empty(): ch = Game.profile.get("char", {})
	var c: Dictionary = data().get("change_cost", {})
	return int(c.get("base", 60)) + int(c.get("per_level", 6)) * int(ch.get("level", 1))

## Leave the path (the refuge's change: silver is taken here). Returns "" or the reason it can't be done.
static func unchoose(ch: Dictionary) -> String:
	if path_of(ch) == "": return "No Path to leave."
	if not Game.run.is_empty(): return "Only at the refuge."
	var cost := change_cost(ch)
	if int(Game.profile.get("silver", 0)) < cost: return "Not enough silver (%d)." % cost
	Game.profile.silver = int(Game.profile.silver) - cost
	ch["path"] = ""
	ch["path_changes"] = int(ch.get("path_changes", 0)) + 1
	_cache.clear()
	return ""

static func invalidate() -> void:
	_cache.clear()

# ------------------------------------------------------------------ effective skill definition
## Mastery.eff(sid) with the character's path change for this skill laid over it (cached).
static func eff(sid: String, ch: Dictionary = {}) -> Dictionary:
	if ch.is_empty() and not Game.profile.is_empty(): ch = Game.profile.get("char", {})
	var base: Dictionary = Mastery.eff(sid, ch)
	var pid := path_of(ch)
	if pid == "" or base.is_empty(): return base
	var o: Dictionary = get_def(pid).get("skills", {}).get(sid, {})
	if o.is_empty(): return base
	var e = ch.get("mastery", {}).get(sid) if typeof(ch.get("mastery")) == TYPE_DICTIONARY else null
	var mk := "0"
	if typeof(e) == TYPE_DICTIONARY: mk = "%d|%s|%s" % [int(e.get("rank", 0)), str(e.get("branch3", "")), str(e.get("branch5", ""))]
	var key := "%s|%s|%s" % [sid, pid, mk]
	if _cache.has(key): return _cache[key]
	var d: Dictionary = base.duplicate(true)
	if not d.has("mflags"): d["mflags"] = []
	Mastery.apply_option(d, o)
	for k in o.get("remove", []): d.erase(k)
	if typeof(d.get("status")) == TYPE_DICTIONARY:
		for s in o.get("remove_status", []): d.status.erase(s)
	d["path"] = pid
	d["path_name"] = str(o.get("name", ""))
	if o.has("color"): d["color"] = o.color
	_cache[key] = d
	return d

## The path change for one skill ({} if the path leaves it alone).
static func skill_change(sid: String, ch: Dictionary = {}) -> Dictionary:
	var pid := path_of(ch)
	if pid == "": return {}
	return get_def(pid).get("skills", {}).get(sid, {})

# ------------------------------------------------------------------ capstone (Player.recalc hook)
static func apply_stats(p, ch: Dictionary) -> void:
	var pid := path_of(ch)
	p.set_meta("pt_path", pid)
	if pid == "" or int(ch.get("level", 1)) < capstone_level(): return
	var cap: Dictionary = get_def(pid).get("capstone", {})
	p.stats.push_all(cap.get("mods", []))
	for f in cap.get("flags", []): p.stats.flags[f] = p.stats.flags.get(f, 0) + 1

static func _pid(p) -> String:
	return str(p.get_meta("pt_path", "")) if p != null else ""

static func _now() -> int:
	return Time.get_ticks_msec()

static func _big(t) -> bool:
	return t.is_boss or "elite" in t.tags

# ------------------------------------------------------------------ skills.gd hooks
## Right after the damage template is built (spenders and stored charges scale it here).
static func pre_cast(p: Player, sid: String, def: Dictionary, tmpl: Dictionary, echo: float) -> void:
	if _pid(p) == "" or echo < 1.0: return
	var mf: Array = def.get("mflags", [])
	if "pt_fury_spend" in mf:
		var f: float = p.fury
		_scale(tmpl, 1.0 + f * float(def.get("fury_per", 1.0)) / 100.0)
		tmpl["pt_twice"] = f >= float(def.get("fury_twice", 60))
		p.fury = 0.0
		if f > 0.0: mark("pt_fury_spend")
	if "pt_tally" in mf and int(p.get_meta("pt_tally", 0)) >= int(def.get("tally_max", 10)):
		tmpl["pt_tally_wave"] = true
		p.set_meta("pt_tally", 0)
		p.buffs = p.buffs.filter(func(b): return b.id != "pt_tally")
	if "pt_stored" in mf:
		var n := int(p.get_meta("pt_stored", 0))
		if n > 0:
			_scale(tmpl, 1.0 + n * float(def.get("stored_more", 40)) / 100.0)
			tmpl["pt_wave"] = true
			p.set_meta("pt_stored", 0)
			mark("pt_stored")
	if sid == "smooth_stone":
		if int(p.get_meta("pt_sure_until", 0)) > _now():
			tmpl["pt_sure"] = true
			p.set_meta("pt_sure_until", 0)
			mark("pt_sure")
		if p.stats.flag("pt_five"):
			var c := int(p.get_meta("pt_five_n", 0)) + 1
			p.set_meta("pt_five_n", c)
			if c % 5 == 0: tmpl["pt_sure"] = true; mark("pt_five")
	if p.stats.flag("pt_swift") and def.get("kind", "") == "projectile" and int(p.get_meta("pt_swift_n", 0)) > 0:
		tmpl["pt_swift"] = true
		p.set_meta("pt_swift_n", int(p.get_meta("pt_swift_n", 0)) - 1)
	if "pt_storm_dash" in mf or "pt_volley" in mf:
		tmpl["pt_from"] = p.global_position

static func _scale(tmpl: Dictionary, m: float) -> void:
	for t in tmpl.dmg: tmpl.dmg[t] *= m

## Skills whose shape the path replaces outright. Returns true when the cast was handled here.
static func override(p: Player, sid: String, def: Dictionary, tmpl: Dictionary, dir: Vector3, col: Color, echo: float, area: float) -> bool:
	if _pid(p) == "": return false
	var mf: Array = def.get("mflags", [])
	match str(def.get("kind", "")):
		"pt_boomerang":
			_boomerang(p, def, tmpl, dir, col)
			return true
		"pt_tether":
			_tether(p, def, tmpl, col, area)
			return true
	if "pt_multigrab" in mf and echo >= 1.0:
		return _multigrab(p, def, tmpl, dir, col, area)
	if "pt_centre" in mf and _in_circle(p):
		_centre_rebuke(p, def, tmpl, col, area)
		return true
	if "pt_harvest" in mf and echo >= 1.0 and int(p.get_meta("pt_harvest", 0)) >= int(def.get("harvest_max", 5)):
		_harvest(p, def, tmpl, col, area)
		return true
	return false

## After the cast's own shape (before the skill's mastery after-cast and echoes).
static func post_cast(p: Player, sid: String, def: Dictionary, tmpl: Dictionary, dir: Vector3, col: Color, echo: float, area: float) -> void:
	if _pid(p) == "": return
	var mf: Array = def.get("mflags", [])
	if echo >= 1.0:
		if tmpl.get("pt_twice", false):
			var r: float = float(def.get("radius", 4.0)) * area
			var tm2 := Skills._sub(tmpl, float(def.get("twice_mult", 0.6)), {"stun": 0.6})
			p.get_tree().create_timer(1.1).timeout.connect(func():
				if not is_instance_valid(p) or not p.alive or Game.world == null: return
				var pos: Vector3 = p.global_position
				Fx.ring(pos, r * 1.15, col.lightened(0.2), 0.45)
				Fx.dust(pos, 10, r * 0.6)
				Fx.shake(0.3)
				Sfx.play("slam", -2)
				for f in Skills.foes_in_radius(p, pos, r * 1.15): Skills.deliver(p, tm2, f, 6.0)
				mark("pt_twice"))
		if tmpl.get("pt_tally_wave", false):
			Skills._wave(p, tmpl, dir, def, col.lightened(0.2))
			Fx.number(p.global_position + Vector3(0, 2.6, 0), "HEAPS UPON HEAPS", Color(1, 0.85, 0.5), 0.014)
			mark("pt_tally_wave")
		if tmpl.get("pt_wave", false):
			Skills._wave(p, tmpl, dir, def, col.lightened(0.3))
		if "pt_bash" in mf: _shield_bash(p, def, sid, dir, col)
		if "pt_rout" in mf: _rout(p, def, tmpl, col, area)
		if "pt_cyclone" in mf and tmpl.has("pt_last") and is_instance_valid(tmpl.pt_last) and tmpl.pt_last is Actor:
			_cyclone(p, def, tmpl, tmpl.pt_last.global_position, col)
		if "pt_storm_dash" in mf: _storm_dash(p, def, sid, tmpl.get("pt_from", p.global_position), col)
		if "pt_volley" in mf: _volley(p, def, sid, tmpl.get("pt_from", p.global_position), col)
		if "pt_sure" in mf:
			p.set_meta("pt_sure_until", _now() + int(float(def.get("sure_dur", 3.5)) * 1000.0))
		if "pt_altar" in mf:
			_altars = _altars.filter(func(a): return int(a[1]) > _now())
			_altars.append([_aim_point(p, dir, float(def.get("range", 22.0))), _now() + int((float(def.get("delay", 0.7)) + float(def.get("lingers", 4.0))) * 1000.0)])
			mark("pt_altar")
		if "pt_drift" in mf: _drift_later(p, def, _aim_point(p, dir, float(def.get("range", 18.0))))
		if "pt_grow" in mf: _remember_circle(p)
		if "pt_sentry" in mf: _arm_sentry(p, def, tmpl, col)
		if "pt_post" in mf: _watch_fire(p, def, col)
		if "pt_quarry" in mf: _quarry(p, def, col)
		if p.stats.flag("pt_swift") and str(def.get("kind", "")) == "dash": p.set_meta("pt_swift_n", 3)
		if p.stats.flag("pt_mantle") and "spell" in def.get("tags", []):
			var c := int(p.get_meta("pt_mantle_n", 0)) + 1
			p.set_meta("pt_mantle_n", c)
			if c % 4 == 0: _mantle_strike(p)
	if "pt_fire_chain" in mf: mark("pt_fire_chain")
	if "pt_ring" in mf: mark("pt_ring")

static func _aim_point(p: Player, dir: Vector3, rng_: float) -> Vector3:
	var tp: Vector3 = p.aim_point
	if Vector2(tp.x - p.global_position.x, tp.z - p.global_position.z).length() > rng_: tp = p.global_position + dir * rng_
	return Vector3(tp.x, 0.0, tp.z)

## Extra damage on a hit (deliver hook, next to the relic multipliers).
static func hit_mult(p: Player, tmpl: Dictionary, target: Actor) -> float:
	var pid := _pid(p)
	if pid == "": return 1.0
	var m := 1.0
	var mf: Array = tmpl.get("mflags", [])
	var md: Dictionary = tmpl.get("mdef", {})
	var S = p.stats
	var tags: Array = tmpl.get("tags", [])
	if "pt_stagger" in mf and _big(target): m *= 1.0 + float(md.get("big_more", 35)) / 100.0
	if tmpl.get("pt_sure", false): m *= 1.0 + float(eff("run_to_giant").get("sure_crit", 50)) / 100.0
	if tmpl.get("pt_swift", false): m *= 1.3; mark("pt_swift")
	if S.flag("pt_five") and _big(target): m *= 1.2
	if S.flag("pt_heaps") and "melee" in tags and target.hp < target.max_hp * 0.35: m *= 1.3; mark("pt_heaps")
	if S.flag("pt_host") and (target.statuses.has("fear") or target.statuses.has("marked")): m *= 1.2; mark("pt_host")
	if S.flag("pt_mantle") and "spell" in tags and target.statuses.has("shock"): m *= 1.15
	if S.flag("pt_heaven") and (target.statuses.has("bind") or target.statuses.has("chill")): m *= 1.25; mark("pt_heaven")
	if S.flag("pt_walls") and p.still_time >= 1.0: m *= 1.15; mark("pt_walls")
	if S.flag("pt_seal") and (target.statuses.has("poison") or target.statuses.has("plague")): m *= 1.1; mark("pt_seal")
	if "pt_contagion" in mf and (target.statuses.has("poison") or target.statuses.has("plague")): m *= 1.0 + float(md.get("cont_more", 30)) / 100.0
	if pid == "carmel" and tmpl.get("dmg", {}).has("fire") and _near(_altars, p.global_position, 6.0):
		m *= 1.2; mark("pt_altar_near")
	if pid == "sentinel" and _near(_posts, p.global_position, 7.0):
		m *= 1.2; mark("pt_post_near")
	return m

static func _near(list: Array, pos: Vector3, r: float) -> bool:
	var now := _now()
	for a in list:
		if int(a[1]) > now and Vector2(a[0].x - pos.x, a[0].z - pos.z).length() <= r: return true
	return false

## A hit that is a certain critical hit because of the path.
static func force_crit(p: Player, tmpl: Dictionary, target: Actor) -> bool:
	if _pid(p) == "": return false
	if tmpl.get("pt_sure", false): return true
	var mf: Array = tmpl.get("mflags", [])
	if "pt_pin" in mf and target.statuses.has("bind"): mark("pt_pin_crit"); return true
	if p.stats.flag("pt_mighty") and (target.statuses.has("marked") or target.statuses.has("bind") or target.statuses.has("chill")):
		if p.rng.randf() < 0.2: mark("pt_mighty"); return true
	return false

## Everything a (primary) hit sets off.
static func after_hit(p: Player, tmpl: Dictionary, target: Actor, hit: Dictionary, dealt: float, killed: bool) -> void:
	if _pid(p) == "": return
	var mf: Array = tmpl.get("mflags", [])
	if mf.is_empty(): return
	var md: Dictionary = tmpl.get("mdef", {})
	if "pt_stagger" in mf and hit.get("crit", false) and _big(target) and target.alive:
		if int(target.get_meta("pt_stag", 0)) < _now():
			target.set_meta("pt_stag", _now() + int(float(md.get("stagger_cd", 6.0)) * 1000.0))
			target.apply_status("stun", float(md.get("stagger", 2.0)) if target.is_boss else 0.7, 0.0, p)
			Fx.number(target.global_position + Vector3(0, 2.8, 0), "STAGGERED", Color(0.85, 1, 0.7), 0.014)
			mark("pt_stagger")
	if "pt_cyclone" in mf: tmpl["pt_last"] = target
	if "pt_tally" in mf and killed:
		var n := mini(int(p.get_meta("pt_tally", 0)) + 1, int(md.get("tally_max", 10)))
		p.set_meta("pt_tally", n)
		p.add_buff("pt_tally", 8.0, [["aspd", "inc", float(md.get("tally_aspd", 3)) * n]], [], Color(0.85, 0.7, 0.45), true)
		mark("pt_tally")
	if "pt_terror" in mf and killed:
		var r: float = float(md.get("terror_r", 6.0))
		Fx.ring(target.global_position, r, Color(0.8, 0.65, 1.0), 0.4)
		for f in Skills.foes_in_radius(p, target.global_position, r): f.apply_status("fear", float(md.get("terror_dur", 2.5)), 0.0, p)
		mark("pt_terror")
	if "pt_brand" in mf and target.alive:
		target.set_meta("pt_brand", _now() + int(float(md.get("brand_dur", 6.0)) * 1000.0))
		mark("pt_brand")
	if "pt_pin" in mf and target.alive and int(target.get_meta("pt_pin", 0)) < _now():
		target.set_meta("pt_pin", _now() + int(float(md.get("pin_cd", 4.0)) * 1000.0))
		target.apply_status("bind", float(md.get("pin_dur", 0.8)), 0.0, p)
		mark("pt_pin")
	if "pt_contagion" in mf and not tmpl.get("pt_spread", false) and (target.statuses.has("poison") or target.statuses.has("plague")):
		tmpl["pt_spread"] = true
		var src_st: Dictionary = target.statuses.get("poison", target.statuses.get("plague", {}))
		var pw: float = maxf(float(src_st.get("power", 0.0)) * 0.5, 2.0 * Data.dmg_scale(p.level))
		var r2: float = float(md.get("cont_r", 4.0))
		Fx.ring(target.global_position, r2, Color(0.6, 0.85, 0.3), 0.35)
		for f in Skills.foes_in_radius(p, target.global_position, r2):
			if f != target: f.apply_status("poison", 5.0, pw, p)
		mark("pt_contagion")
	if "pt_harvest" in mf and killed:
		var hv := mini(int(p.get_meta("pt_harvest", 0)) + 1, int(md.get("harvest_max", 5)))
		p.set_meta("pt_harvest", hv)
		if hv >= int(md.get("harvest_max", 5)):
			Fx.number(p.global_position + Vector3(0, 2.6, 0), "HARVEST", Color(0.8, 0.95, 0.6), 0.014)
		mark("pt_harvest")

## Cast Out (banish) hook: the spirit leaps on when the foe was banished or slain.
static func after_banish(p: Player, tmpl: Dictionary, bt: Actor, killed: bool) -> void:
	if _pid(p) == "" or not killed: return
	var md: Dictionary = tmpl.get("mdef", {})
	if not ("pt_leap" in tmpl.get("mflags", [])) or tmpl.get("secondary", false): return
	var lt := Skills._sub(tmpl, float(md.get("leap_mult", 0.6)))
	_leap(p, lt, bt.global_position, [bt], int(md.get("leap_n", 2)), float(md.get("leap_r", 9.0)))

static func _leap(p: Player, lt: Dictionary, from: Vector3, done: Array, left: int, r: float) -> void:
	if left <= 0 or not is_instance_valid(p): return
	var best: Actor = null; var bd := r
	for f in p.get_tree().get_nodes_in_group("team_enemy"):
		if f is Actor and f.alive and not (f in done):
			var d: float = f.global_position.distance_to(from)
			if d < bd: bd = d; best = f
	if best == null: return
	done.append(best)
	var a := from + Vector3(0, 1.1, 0)
	var b := best.global_position + Vector3(0, 1.1, 0)
	p.get_tree().create_timer(0.18).timeout.connect(func():
		if not is_instance_valid(p) or not is_instance_valid(best) or not best.alive: return
		Fx.beam(a, b, Color(0.85, 0.7, 1.0), 0.25, 0.1)
		Fx.burst(b, Color(0.85, 0.7, 1.0), 10, 4, 0.4)
		var hp0: float = best.hp
		Skills.deliver(p, lt, best, 2.0)
		mark("pt_leap")
		if hp0 > 0.0 and not best.alive: _leap(p, lt, best.global_position, done, left - 1, r)
		elif left > 1: _leap(p, lt, best.global_position, done, left - 1, r))

static func branded(bt: Actor) -> bool:
	return bt != null and int(bt.get_meta("pt_brand", 0)) > _now()

# ------------------------------------------------------------------ player.gd hooks
static func tick(p: Player, dt: float) -> void:
	if _pid(p) == "": return
	if p.stats.flag("pt_locks") and p.fury < 30.0: p.fury = 30.0
	if p.stats.flag("pt_heaven") and _in_circle(p) and p.hp < p.max_hp:
		p.hp = minf(p.max_hp, p.hp + p.max_hp * 0.02 * dt)
		mark("pt_heaven_heal")

static func incoming(p: Player, total: float, hit: Dictionary) -> float:
	if _pid(p) == "": return total
	if p.stats.flag("pt_locks"):
		total *= 1.0 - minf(0.3, floorf(p.fury / 10.0) * 0.03)
		mark("pt_locks")
	if _pid(p) == "three_hundred":
		var src = hit.get("src")
		if src != null and is_instance_valid(src) and src is Actor and src.statuses.has("marked"):
			total *= 1.0 - float(eff("pitchers_break").get("rout_weak", 20)) / 100.0
			mark("pt_rout_weak")
	return total

static func on_block(p: Player, hit: Dictionary) -> void:
	var pid := _pid(p)
	if pid == "": return
	if pid == "bulwark":
		var mx := int(eff("judgment_strike").get("stored_max", 3))
		var n := mini(int(p.get_meta("pt_stored", 0)) + 1, mx)
		p.set_meta("pt_stored", n)
		Fx.number(p.global_position + Vector3(0, 2.6, 0), "JUDGMENT %d" % n, Color(0.8, 0.88, 1.0), 0.012)
		mark("pt_store")
	if p.stats.flag("pt_fortress"):
		p.heal(p.max_hp * 0.03)
		mark("pt_fortress")

static func on_kill(p: Player, e: Actor) -> void:
	var pid := _pid(p)
	if pid == "": return
	if p.stats.flag("pt_pyre") and e.statuses.has("burn"):
		var tm = {"dmg": {"fire": e.max_hp * 0.2}, "status": {}, "tags": ["spell", "fire", "aoe"], "skill": "", "stun": 0.0, "cull": 0.0, "crit_bonus": 0.0, "src": p, "leech": 0.0, "secondary": true}
		Fx.ring(e.global_position, 3.5, Color(1, 0.55, 0.2), 0.4)
		Fx.burst(e.global_position + Vector3(0, 1, 0), Color(1, 0.55, 0.2), 14, 5)
		for f in Skills.foes_in_radius(p, e.global_position, 3.5):
			if f != e: Skills.deliver(p, tm, f, 3.0)
		mark("pt_pyre")
	if p.stats.flag("pt_come_out") and str(e.get("last_dmg_type")) == "holy":
		p.spirit = minf(p.max_spirit, p.spirit + 3.0)
		mark("pt_come_out")
	if pid == "hunter" and e.statuses.has("marked"):
		var slots: Array = Game.ch().slots
		for i in mini(5, slots.size()):
			if slots[i] == "watchful_mark" and p.cd[i] > 0.0:
				p.cd[i] = maxf(0.0, p.cd[i] - float(eff("watchful_mark").get("quarry_cdr", 2.0)))
				mark("pt_quarry_cdr")
	if pid == "binder":
		var z = _circle(p)
		if z is Zone and is_instance_valid(z) and z.flat(e.global_position) <= z.radius + 0.5:
			var r0: float = float(z.get_meta("pt_r0", z.radius))
			var d := eff("binding_circle")
			if z.radius < r0 * 2.0:
				z.radius = minf(r0 * 2.0, z.radius + float(d.get("grow_r", 0.6)))
				if z._disc: z._disc.scale = Vector3(z.radius, 1, z.radius)
			z.dur += float(d.get("grow_t", 1.0))
			Fx.ring(z.global_position, z.radius, Color(1, 0.95, 0.7), 0.35)
			mark("pt_grow")

static func on_dodge(p: Player) -> void:
	if _pid(p) == "": return
	if p.stats.flag("pt_swift"): p.set_meta("pt_swift_n", 3)

## Healing past full life becomes a shield (The Black Horse capstone). Called before the heal lands.
static func on_heal(p: Player, n: float) -> void:
	if n <= 0.0 or _pid(p) == "" or not p.stats.flag("pt_scales"): return
	var over: float = p.hp + n - p.max_hp
	if over <= 0.0: return
	p.shield = minf(p.max_hp * 0.2, p.shield + over)
	p.shield_t = maxf(p.shield_t, 6.0)
	mark("pt_scales")

# ------------------------------------------------------------------ the reworked shapes
static func _boomerang(p: Player, def: Dictionary, tmpl: Dictionary, dir: Vector3, col: Color) -> void:
	p.rig.play("shoot", 0.4)
	Sfx.play("swing")
	var tgt := Skills.best_target(p, 14.0, 20.0)
	if tgt: dir = Vector3(tgt.global_position.x - p.global_position.x, 0, tgt.global_position.z - p.global_position.z).normalized()
	var L: float = float(def.get("throw_len", 11.0))
	var from := p.global_position + Vector3(0, 1.0, 0) + dir * 0.8
	var out := Projectile.new()
	out.speed = 24.0; out.life = L / 24.0; out.src = p; out.team = "player"; out.pierce = 99; out.hit_radius = 0.8
	out.deliver = func(t): Skills.deliver(p, tmpl, t, 3.0)
	var back_t := Skills._sub(tmpl, 0.8)
	out.on_expire = func(pos: Vector3):
		if not is_instance_valid(p) or not p.alive or Game.world == null: return
		var bk := Projectile.new()
		bk.speed = 26.0; bk.src = p; bk.team = "player"; bk.pierce = 99; bk.hit_radius = 0.8
		var to_p: Vector3 = (p.global_position + Vector3(0, 1.0, 0)) - pos
		bk.life = to_p.length() / 26.0
		bk.homing = 9.0
		bk.deliver = func(t): Skills.deliver(p, back_t, t, 2.0)
		bk.setup(pos, to_p.normalized(), Color(0.95, 0.85, 0.6), 0.2)
		bk.scale = Vector3(1.6, 0.6, 1.6)
		mark("pt_boomerang_back")
	out.setup(from, dir, Color(0.95, 0.85, 0.6), 0.2)
	out.scale = Vector3(1.6, 0.6, 1.6)
	mark("pt_boomerang")

static func _tether(p: Player, def: Dictionary, tmpl: Dictionary, col: Color, area: float) -> void:
	p.rig.play("cast", 0.2)
	var r: float = float(def.get("tether_r", 9.0)) * area
	var cand: Array = []
	for f in Skills.foes_in_radius(p, p.global_position, r):
		cand.append([p.global_position.distance_to(f.global_position), f])
	cand.sort_custom(func(a, b): return a[0] < b[0])
	var origin := p.global_position + Vector3(0, 1.1, 0)
	var pct: float = float(def.get("leech", 40.0)) / 100.0 * float(def.get("tether_heal", 2.0))
	for i in mini(int(def.get("tether_n", 3)), cand.size()):
		var f: Actor = cand[i][1]
		Fx.beam(origin, f.global_position + Vector3(0, 1.0, 0), col, 0.12, 0.05)
		var dealt := Skills.deliver(p, tmpl, f, 0.0, 1.0)
		if not p.stats.flag("legion"): p.heal(dealt * pct * 0.5)
		p.spirit = minf(p.max_spirit, p.spirit + dealt * 0.04)
		mark("pt_tether")

static func _multigrab(p: Player, def: Dictionary, tmpl: Dictionary, dir: Vector3, col: Color, area: float) -> bool:
	var tg := Skills.best_target(p, float(def.get("range", 3.2)) * area, 40.0)
	if tg == null or tg.is_boss: return false   # nothing to seize, or a boss: the plain Wrestle handles it
	var grabbed: Array = [tg]
	grabbed.append_array(Skills._near_foes(p, tg, int(def.get("grab_n", 3)) - 1, 4.0).filter(func(f): return not f.is_boss))
	p.rig.play("slam", 0.45, 0.4)
	var space = p.get_world_3d().direct_space_state
	for i in grabbed.size():
		var g: Actor = grabbed[i]
		Skills.deliver(p, tmpl, g, 0.0, 0.5)
		g.apply_status("stun", 1.6, 0.0, p)
		p.fury = minf(100.0, p.fury + float(def.get("grab_fury", 12)))
		var d2 := dir.rotated(Vector3.UP, (float(i) - float(grabbed.size() - 1) * 0.5) * 0.35)
		var from := g.global_position
		var to := from + d2 * 6.0
		var q = PhysicsRayQueryParameters3D.create(from + Vector3(0, 1, 0), to + Vector3(0, 1, 0), 1 | 16)
		var rr = space.intersect_ray(q)
		if not rr.is_empty(): to = rr.position - d2 * 0.8; to.y = 0
		if Game.world and Game.world.has_method("clamp_to_floor"): to = Game.world.clamp_to_floor(to)
		var tw = g.create_tween()
		tw.tween_property(g, "global_position", to, 0.35 + 0.05 * i)
		tw.tween_callback(func():
			if is_instance_valid(g) and is_instance_valid(p):
				Fx.ring(g.global_position, float(def.get("radius", 3.0)) * area, col, 0.35)
				Fx.shake(0.18)
				for f in Skills.foes_in_radius(p, g.global_position, float(def.get("radius", 3.0)) * area):
					Skills.deliver(p, tmpl, f, 5.0))
	if grabbed.size() > 1: mark("pt_multigrab")
	return true

static func _circle(p: Player):
	if not p.has_meta("pt_circle"): return null
	var z = p.get_meta("pt_circle")
	if not is_instance_valid(z):
		p.remove_meta("pt_circle")
		return null
	return z

static func _in_circle(p: Player) -> bool:
	var z = _circle(p)
	return z is Zone and is_instance_valid(z) and z._t < z.dur and z.flat(p.global_position) <= z.radius

static func _remember_circle(p: Player) -> void:
	var best: Zone = null
	for z in p.get_tree().get_nodes_in_group("zones"):
		if z is Zone and z.src == p and z.ward > 0.0 and z._t < 0.1: best = z
	if best:
		best.set_meta("pt_r0", best.radius)
		p.set_meta("pt_circle", best)

static func _centre_rebuke(p: Player, def: Dictionary, tmpl: Dictionary, col: Color, area: float) -> void:
	var r: float = float(def.get("range", 9.0)) * area * float(def.get("centre_r", 0.8))
	p.rig.play("cast", 0.4)
	Sfx.play("holy")
	Fx.ring(p.global_position, r, col, 0.4)
	Fx.light_flash(p.global_position + Vector3(0, 1.5, 0), col, 3.0, r * 1.5, 0.3)
	for i in 12:
		var a := TAU * float(i) / 12.0
		Fx.beam(p.global_position + Vector3(0, 1.0, 0), p.global_position + Vector3(cos(a) * r, 1.0, sin(a) * r), col, 0.12, 0.05)
	for f in Skills.foes_in_radius(p, p.global_position, r):
		var bonus := 1.0
		for t in def.get("bonus_vs", []):
			if t in f.tags: bonus = 1.0 + float(def.get("bonus", 60)) / 100.0
		Skills.deliver(p, tmpl, f, float(def.get("knock", 2.0)) * 1.5, bonus)
		f.apply_status("bind", float(def.get("centre_bind", 1.0)), 0.0, p)
	mark("pt_centre")

static func _harvest(p: Player, def: Dictionary, tmpl: Dictionary, col: Color, area: float) -> void:
	p.set_meta("pt_harvest", 0)
	var r: float = (float(def.get("range", 3.2)) + (p.weapon_range() - 2.6) * 0.5) * area * 1.1
	p.rig.play("swing", 0.45)
	Sfx.play("swing")
	Fx.ring(p.global_position, r, col.lightened(0.3), 0.4)
	Fx.burst(p.global_position + Vector3(0, 1.0, 0), col, 18, 6, 0.5)
	var hits := Skills.foes_in_radius(p, p.global_position, r)
	for f in hits: Skills.deliver(p, tmpl, f, 4.0, 1.25)
	p.heal(p.max_hp * float(def.get("harvest_heal", 0.08)))
	if not hits.is_empty(): Fx.shake(0.15)
	mark("pt_harvest_sweep")

static func _shield_bash(p: Player, def: Dictionary, sid: String, dir: Vector3, col: Color) -> void:
	var pt := Skills._pulse_tmpl(p, {"pulse_type": "phys", "pulse_mult": 0.7}, sid)
	var r: float = float(def.get("bash_r", 3.8))
	Fx.ring(p.global_position + dir * r * 0.5, r * 0.6, col.lightened(0.2), 0.3)
	Sfx.play("block", -2)
	var any := false
	for f in Skills.foes_in_cone(p, p.global_position, dir, r, float(def.get("bash_arc", 110))):
		Skills.deliver(p, pt, f, 9.0)
		f.apply_status("stun", 1.0, 0.0, p)
		any = true
	if any: Fx.shake(0.15); mark("pt_bash")

static func _rout(p: Player, def: Dictionary, tmpl: Dictionary, col: Color, area: float) -> void:
	var r: float = float(def.get("radius", 7.0)) * area
	var pos := p.global_position
	for f in Skills.foes_in_radius(p, pos, r): f.apply_status("marked", float(def.get("rout_mark", 6.0)), 0.0, p)
	var st := Skills._sub(tmpl, float(def.get("rout_mult", 0.5)))
	p.get_tree().create_timer(float(def.get("rout_delay", 0.8))).timeout.connect(func():
		if not is_instance_valid(p) or Game.world == null: return
		Fx.ring(pos, r * 1.1, Color(1, 0.75, 0.35), 0.45)
		Fx.light_flash(pos + Vector3(0, 1.5, 0), Color(1, 0.7, 0.3), 3.0, r * 1.6, 0.3)
		Sfx.play("fire", -6)
		for f in Skills.foes_in_radius(p, pos, r * 1.1): Skills.deliver(p, st, f, 4.0)
		mark("pt_rout"))

static func _cyclone(p: Player, def: Dictionary, tmpl: Dictionary, pos: Vector3, col: Color) -> void:
	var ct := Skills._sub(tmpl, float(def.get("cyc_mult", 0.22)))
	# one storm at a time (the Whirlwind is a primary with no cooldown): a new cast moves it and restarts it
	var old = p.get_meta("pt_storm") if p.has_meta("pt_storm") else null
	if old != null and not is_instance_valid(old): old = null
	if old is Zone and old._t < old.dur:
		old.global_position = Vector3(pos.x, 0.0, pos.z)
		old._t = 0.0
		old.deliver = func(t):
			Fx.beam(old.global_position + Vector3(0, 2.2, 0), t.global_position + Vector3(0, 1.0, 0), col, 0.1, 0.05)
			Skills.deliver(p, ct, t, 1.0)
		mark("pt_cyclone")
		return
	var z = Zone.new()
	z.mode = "tick"; z.radius = float(def.get("cyc_r", 2.6)); z.dur = float(def.get("cyc_dur", 3.0)); z.tick = 0.5
	z.color = col.lightened(0.2); z.team = "player"; z.src = p; z.light_energy = 1.2
	z.deliver = func(t):
		Fx.beam(z.global_position + Vector3(0, 2.2, 0), t.global_position + Vector3(0, 1.0, 0), col, 0.1, 0.05)
		Skills.deliver(p, ct, t, 1.0)
	z.start(pos)
	# a few crooked bolts inside the storm so it reads as weather, not a disc on the ground (one storm, cheap)
	var tm = Timer.new(); tm.wait_time = 0.3; tm.autostart = true
	z.add_child(tm)
	tm.timeout.connect(func():
		if not is_instance_valid(z): return
		var a := randf() * TAU
		var r: float = z.radius * 0.7
		var top: Vector3 = z.global_position + Vector3(cos(a) * r * 0.4, 3.4, sin(a) * r * 0.4)
		var bot: Vector3 = z.global_position + Vector3(cos(a + 1.3) * r, 0.2, sin(a + 1.3) * r)
		Fx.beam(top, top.lerp(bot, 0.5) + Vector3(0.4, 0, -0.3), col.lightened(0.3), 0.08, 0.05)
		Fx.beam(top.lerp(bot, 0.5) + Vector3(0.4, 0, -0.3), bot, col.lightened(0.3), 0.08, 0.05))
	p.set_meta("pt_storm", z)
	mark("pt_cyclone")

static func _storm_dash(p: Player, def: Dictionary, sid: String, from: Vector3, col: Color) -> void:
	var st := Skills._pulse_tmpl(p, {"pulse_type": "light", "pulse_mult": float(def.get("storm_mult", 1.1)), "pulse_status": {"shock": [1.0, 4.0]}}, sid)
	st["tags"] = ["spell", "lightning", "aoe", "light"]
	p.get_tree().create_timer(0.24).timeout.connect(func():
		if not is_instance_valid(p) or not p.alive or Game.world == null: return
		var to: Vector3 = p.global_position
		var c2 := Color(0.6, 0.8, 1.0)
		Fx.beam(from + Vector3(0, 1.0, 0), to + Vector3(0, 1.0, 0), c2, 0.22, 0.12)
		Sfx.play("zap", -4)
		for f in Skills.foes_near_line(p, from, to, float(def.get("storm_w", 1.6))):
			Fx.beam(f.global_position + Vector3(0, 9, 0), f.global_position + Vector3(0, 0.5, 0), c2, 0.15, 0.1)
			Skills.deliver(p, st, f, 2.0)
			mark("pt_storm_dash"))

static func _volley(p: Player, def: Dictionary, sid: String, from: Vector3, col: Color) -> void:
	var vt := Skills._pulse_tmpl(p, {"pulse_type": "phys", "pulse_mult": float(def.get("volley_mult", 0.7))}, sid)
	vt["tags"] = ["attack", "projectile", "ranged", "phys"]
	var cand: Array = []
	for f in Skills.foes_in_radius(p, from, 16.0): cand.append([from.distance_to(f.global_position), f])
	cand.sort_custom(func(a, b): return a[0] < b[0])
	for i in mini(int(def.get("volley_n", 3)), cand.size()):
		var f: Actor = cand[i][1]
		var pr := Projectile.new()
		pr.speed = 30.0; pr.life = 0.8; pr.src = p; pr.team = "player"; pr.homing = 6.0
		pr.deliver = func(t): Skills.deliver(p, vt, t, 2.0)
		var d := Vector3(f.global_position.x - from.x, 0, f.global_position.z - from.z).normalized()
		pr.setup(from + Vector3(0, 1.0, 0) + d * 0.5, d, Color(0.75, 0.9, 0.65), 0.12)
		mark("pt_volley")

static func _drift_later(p: Player, def: Dictionary, tp: Vector3) -> void:
	var speed: float = float(def.get("drift_speed", 2.6))
	p.get_tree().create_timer(float(def.get("delay", 0.3)) + 0.15).timeout.connect(func():
		if not is_instance_valid(p) or Game.world == null: return
		var best: Zone = null
		for z in p.get_tree().get_nodes_in_group("zones"):
			if z is Zone and z.src == p and z.mode == "tick" and z._t < 0.3 and z.flat(tp) < 1.5: best = z
		if best == null: return
		var zz: Zone = best
		var tm = Timer.new(); tm.wait_time = 0.1; tm.autostart = true
		zz.add_child(tm)
		tm.timeout.connect(func():
			if not is_instance_valid(zz) or not is_instance_valid(p): return
			var near: Actor = null; var bd := 12.0
			for f in Skills.foes_in_radius(p, zz.global_position, 12.0):
				var d := zz.flat(f.global_position)
				if d < bd: bd = d; near = f
			if near and bd > 0.6:
				var to := Vector3(near.global_position.x - zz.global_position.x, 0, near.global_position.z - zz.global_position.z).normalized()
				zz.global_position += to * speed * 0.1
				mark("pt_drift")))

static func _arm_sentry(p: Player, def: Dictionary, tmpl: Dictionary, col: Color) -> void:
	var bt := Skills._sub(tmpl, float(def.get("sentry_mult", 0.35)))
	bt["tags"] = ["attack", "projectile", "ranged", "trap"]
	var r: float = float(def.get("sentry_r", 9.0))
	for z in p.get_tree().get_nodes_in_group("zones"):
		if not (z is Zone) or z.src != p or z.mode != "trap" or z._t > 0.1 or z.has_meta("pt_sentry"): continue
		var zz: Zone = z
		zz.set_meta("pt_sentry", true)
		var tm = Timer.new(); tm.wait_time = float(def.get("sentry_t", 1.5)); tm.autostart = true
		zz.add_child(tm)
		tm.timeout.connect(func():
			if not is_instance_valid(zz) or not is_instance_valid(p) or not p.alive: return
			var near: Actor = null; var bd := r
			for f in Skills.foes_in_radius(p, zz.global_position, r):
				var d := zz.flat(f.global_position)
				if d < bd: bd = d; near = f
			if near == null: return
			var from := zz.global_position + Vector3(0, 0.8, 0)
			var d2 := (near.global_position + Vector3(0, 1.0, 0) - from).normalized()
			var pr := Projectile.new()
			pr.speed = 36.0; pr.life = r / 36.0 + 0.1; pr.src = p; pr.team = "player"
			pr.deliver = func(t): Skills.deliver(p, bt, t, 1.5)
			pr.setup(from, d2, col.lightened(0.3), 0.09)
			Sfx.play_at("sling", zz.global_position, -10)
			mark("pt_sentry"))

static func _watch_fire(p: Player, def: Dictionary, col: Color) -> void:
	var dur: float = float(def.get("dur", 8.0)) * (1.0 + p.stats.i("dur") / 100.0)
	var z = Zone.new()
	z.mode = "tick"; z.radius = float(def.get("post_r", 7.0)); z.dur = dur; z.tick = 0.5
	z.color = Color(1.0, 0.72, 0.4); z.team = "player"; z.src = p; z.light_energy = 1.6
	z.slow = float(def.get("post_slow", 0.35))
	z.deliver = func(_t): pass
	z.start(p.global_position)
	_posts = _posts.filter(func(a): return int(a[1]) > _now())
	_posts.append([p.global_position, _now() + int(dur * 1000.0)])
	mark("pt_post")

static func _quarry(p: Player, def: Dictionary, col: Color) -> void:
	var cand: Array = []
	for f in Skills.foes_in_radius(p, p.global_position, float(def.get("quarry_r", 22.0))):
		cand.append([p.global_position.distance_to(f.global_position), f])
	cand.sort_custom(func(a, b): return a[0] < b[0])
	for i in mini(int(def.get("quarry_n", 3)), cand.size()):
		var f: Actor = cand[i][1]
		f.apply_status("marked", float(def.get("dur", 8.0)), 0.0, p)
		Fx.ring(f.global_position, 1.2, Color(1, 0.7, 0.35), 0.4)
		mark("pt_quarry")

static func _mantle_strike(p: Player) -> void:
	var cand := Skills.foes_in_radius(p, p.global_position, 14.0)
	if cand.is_empty(): return
	var f: Actor = cand[p.rng.randi() % cand.size()]
	var st := Skills._pulse_tmpl(p, {"pulse_type": "light", "pulse_mult": 1.0, "pulse_status": {"shock": [1.0, 4.0]}}, "")
	st["tags"] = ["spell", "lightning", "aoe", "light"]
	Fx.beam(f.global_position + Vector3(0, 12, 0), f.global_position + Vector3(0, 0.4, 0), Color(0.75, 0.85, 1.0), 0.25, 0.14)
	Fx.light_flash(f.global_position + Vector3(0, 2, 0), Color(0.7, 0.85, 1.0), 3.0, 8.0, 0.2)
	Sfx.play("zap", -4)
	Skills.deliver(p, st, f, 2.0)
	mark("pt_mantle")

## Tests/shots: forget ground markers between roads.
static func reset_world() -> void:
	_altars.clear()
	_posts.clear()
