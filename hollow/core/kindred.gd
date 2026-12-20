class_name Kindred
extends RefCounted
## v0.9 Kindred: rescued survivors walk a road with you. Rules only (the companion itself is actors/companion.gd).
## Content: data/companions.json (kits, ranks, banter, refuge fire scenes, personal quests).
## State: Game.profile.kindred = {bonds:{sid:{xp,rank,roads,kills,shaken}}, away:"", quests:{}, pick:"", seen:[], lost:[]}.
##   away = the survivor out on the current road (their station is closed); bonds[sid].shaken = roads left before a
##   companion who was left downed will walk again; pick = the milepost choice for the next road.
## Run state (Kindred.run, cleared each road): {sid, dmg, pdmg, kills, downed_end, saved, revives, xp}.
## Hooks (one line at each call site): Game.load_game/new_profile -> ensure(); Dungeon.build -> begin_road(),
## Dungeon.on_enemy_killed -> on_enemy_killed(), Dungeon._finish -> on_finish(); Player.recalc -> player_mods(),
## Player._modify_incoming -> save_player(), Player.on_dealt -> temper count; Quests: quest_defs()/quest_ok()/rank();
## Hud: plate + shows_on_map(); main: picker card, bond panel, fire scene.

const DATA_PATH := "res://data/companions.json"
const UNDEAD_FAMILIES := ["zombie", "vampire", "myth", "drowned"]
const BAD_STATUS := ["bleed", "burn", "poison", "plague", "chill", "bind", "stun", "fear", "wither"]

static var _data: Dictionary = {}
static var current = null            # the Companion node on this road (null at home)
static var run: Dictionary = {}       # per-road tallies
static var _fxm: Dictionary = {}
static var _last_banter := -999.0
static var log_lines: Array = []      # tests: banter that was shown

# ------------------------------------------------------------------ data
static func data() -> Dictionary:
	if _data.is_empty():
		var f = FileAccess.open(DATA_PATH, FileAccess.READ)
		if f:
			var p = JSON.parse_string(f.get_as_text())
			if typeof(p) == TYPE_DICTIONARY: _data = p
	return _data

static func comp(sid: String) -> Dictionary:
	return data().get("companions", {}).get(sid, {})

static func ids() -> Array:
	var out: Array = []
	for sid in Data.survivors:
		if not comp(sid).is_empty(): out.append(sid)
	return out

static func rule(k: String, d = 0.0):
	return data().get("rules", {}).get(k, d)

static func short_name(sid: String) -> String:
	var n: String = str(Data.survivors.get(sid, {}).get("name", sid))
	if n.begins_with("Dr. ") or n.begins_with("Sister ") or n.begins_with("Brother "): return n
	return n.split(" ")[0]

static func color(sid: String) -> Color:
	return Color.html(str(Data.survivors.get(sid, {}).get("color", "#c9a45a")))

## Every ability of a companion: the three of the kit, plus the ultimate once bond rank 5 is reached.
static func kit(sid: String, with_ult: bool = true) -> Array:
	var c = comp(sid)
	var out: Array = (c.get("abilities", []) as Array).duplicate()
	if with_ult and rank(sid) >= 5 and c.has("ultimate"): out.append(c.ultimate)
	return out

static func ability(sid: String, aid: String) -> Dictionary:
	var c = comp(sid)
	for a in c.get("abilities", []):
		if a.id == aid: return a
	if c.has("ultimate") and c.ultimate.id == aid: return c.ultimate
	return {}

## A number from an ability, with that companion's rank perks folded in.
static func param(sid: String, aid: String, key: String, d: float = 0.0) -> float:
	var a = ability(sid, aid)
	var v: float = float(a.get(key, d))
	var r = rank(sid)
	for pm in comp(sid).get("perk_mods", []):
		if pm.ability == aid and pm.key == key and r >= int(pm.rank):
			if pm.has("mul"): v *= float(pm.mul)
			if pm.has("add"): v += float(pm.add)
	return v

static func power(sid: String) -> float:
	return 1.0 + float(data().get("bond", {}).get("power_per_rank", 0.1)) * float(rank(sid) - 1)

static func cd_mult(sid: String) -> float:
	return maxf(0.5, 1.0 - float(data().get("bond", {}).get("cd_per_rank", 0.05)) * float(rank(sid) - 1))

# ------------------------------------------------------------------ state
static func ensure(p: Dictionary = {}) -> void:
	if p.is_empty(): p = Game.profile
	if p.is_empty(): return
	var k = p.get("kindred")
	if typeof(k) != TYPE_DICTIONARY:
		k = {}
		p["kindred"] = k
	if typeof(k.get("bonds")) != TYPE_DICTIONARY: k["bonds"] = {}
	if typeof(k.get("quests")) != TYPE_DICTIONARY: k["quests"] = {}
	for key in ["away", "pick"]:
		if typeof(k.get(key)) != TYPE_STRING: k[key] = ""
	for key in ["seen", "lost"]:
		if typeof(k.get(key)) != TYPE_ARRAY: k[key] = []
	for sid in k.bonds.keys():
		var b = k.bonds[sid]
		if typeof(b) != TYPE_DICTIONARY or not Data.survivors.has(sid):
			k.bonds.erase(sid); continue
		for f in ["xp", "roads", "kills", "shaken", "rank"]: b[f] = int(b.get(f, 0))
		b.rank = rank_for_xp(int(b.xp))
	# a save written mid-road (crash, quit) must not keep someone away forever
	if Game.run.is_empty(): k.away = ""

static func st(p: Dictionary = {}) -> Dictionary:
	if p.is_empty(): p = Game.profile
	if typeof(p.get("kindred")) != TYPE_DICTIONARY: ensure(p)
	return p.get("kindred", {})

static func bond(sid: String) -> Dictionary:
	var s = st()
	if s.is_empty(): return {"xp": 0, "rank": 1, "roads": 0, "kills": 0, "shaken": 0}
	if not s.bonds.has(sid): s.bonds[sid] = {"xp": 0, "rank": 1, "roads": 0, "kills": 0, "shaken": 0}
	return s.bonds[sid]

static func rank_for_xp(xp: int) -> int:
	var th: Array = data().get("bond", {}).get("thresholds", [0, 100, 260, 500, 850])
	var r := 1
	for i in th.size():
		if xp >= int(th[i]): r = i + 1
	return clampi(r, 1, 5)

static func rank(sid: String) -> int:
	if Game.profile.is_empty(): return 1
	var s = st()
	if not s.get("bonds", {}).has(sid): return 1
	return int(s.bonds[sid].get("rank", 1))

## [xp into this rank, xp this rank needs] for the bond bar (need 0 at rank 5).
static func rank_progress(sid: String) -> Array:
	var th: Array = data().get("bond", {}).get("thresholds", [0, 100, 260, 500, 850])
	var b = bond(sid)
	var r: int = int(b.rank)
	if r >= th.size(): return [0, 0]
	return [int(b.xp) - int(th[r - 1]), int(th[r]) - int(th[r - 1])]

## Adds bond XP; announces rank-ups (banter set, quest, ultimate). Returns the new rank.
static func add_xp(sid: String, n: int, why: String = "") -> int:
	if n <= 0 or Game.profile.is_empty() or comp(sid).is_empty(): return rank(sid)
	var b = bond(sid)
	var before: int = int(b.rank)
	b.xp = int(b.xp) + n
	b.rank = rank_for_xp(int(b.xp))
	if not run.is_empty() and run.get("sid", "") == sid: run["xp"] = int(run.get("xp", 0)) + n
	if int(b.rank) > before:
		var nm = short_name(sid)
		var perk: String = str(comp(sid).get("perks", {}).get(str(b.rank), ""))
		Game.msg("Bond with %s: rank %d. %s" % [nm, b.rank, perk], color(sid).lerp(UiTheme.GOLD, 0.5))
		if int(b.rank) == 3 and not personal_quests(sid).is_empty():
			Game.msg("%s has something to ask you at the refuge." % nm, UiTheme.GOLD)
		sfx("kin_rankup", Vector3.ZERO, "levelup")
		if current != null and is_instance_valid(current) and current.sid == sid:
			if not fx("kin_rank_up", [current.global_position, color(sid)]): Fx.rank_up(current.global_position, color(sid))
	return int(b.rank)

# ------------------------------------------------------------------ availability
## Why a survivor can't walk the next road ("" = they can).
static func unavailable(sid: String) -> String:
	if comp(sid).is_empty(): return "none"
	if Game.profile.is_empty(): return "none"
	if not Game.has_survivor(sid): return "not_rescued"
	var bld: String = str(Data.survivors[sid].get("building", ""))
	if bld != "" and Game.btier(bld) < int(rule("min_building", 1)): return "building"
	if Siege.is_shaken(sid): return "shaken_night"
	if int(bond(sid).get("shaken", 0)) > 0: return "shaken_road"
	return ""

static func unavailable_text(sid: String) -> String:
	match unavailable(sid):
		"not_rescued": return "Not yet rescued"
		"building": return "Their building needs raising first"
		"shaken_night": return "Shaken by the night"
		"shaken_road": return "Shaken: left on the road last time"
		"none": return "Will not walk the roads"
	return ""

static func candidates() -> Array:
	var out: Array = []
	for sid in ids():
		if Game.has_survivor(sid): out.append(sid)
	return out

## The milepost choice for the next road ("" walks alone). Invalid picks are dropped.
static func pick() -> String:
	var s = st()
	if s.is_empty(): return ""
	var p: String = str(s.get("pick", ""))
	if p != "" and unavailable(p) != "": return ""
	return p

static func choose(sid: String) -> void:
	var s = st()
	if s.is_empty(): return
	s.pick = sid if (sid == "" or unavailable(sid) == "") else ""

## Station closed at home: out on the road now, or shaken after being left behind.
static func station_closed(sid: String) -> String:
	if Game.profile.is_empty(): return ""
	if str(st().get("away", "")) == sid: return "away"
	if int(bond(sid).get("shaken", 0)) > 0: return "shaken"
	return ""

static func is_shaken(sid: String) -> bool:
	return station_closed(sid) == "shaken"

static func away() -> String:
	return "" if Game.profile.is_empty() else str(st().get("away", ""))

static func companion_id() -> String:
	return str(run.get("sid", ""))

static func has(sid: String) -> bool:
	return companion_id() == sid and current != null and is_instance_valid(current) and not current.gone

static func active(sid: String) -> bool:
	return has(sid) and not current.downed

# ------------------------------------------------------------------ road lifecycle
## Dungeon.build: the picked companion walks out with the player.
static func begin_road(dun) -> void:
	run = {}
	current = null
	_last_banter = -999.0
	if Game.profile.is_empty() or Game.run.is_empty(): return
	var sid := pick()
	if sid == "": return
	st().away = sid
	run = {"sid": sid, "dmg": 0.0, "kills": 0, "revives": 0, "saved": false, "xp": 0, "shotgun": false, "streak": [], "boss_seen": false, "extract_said": false, "start_ms": Time.get_ticks_msec()}
	Game.run["companion"] = sid
	var c = comp(sid)
	if c.get("passive", {}).has("dread"): Game.run["dread_rate"] = float(Game.run.get("dread_rate", 1.0)) * (1.0 - float(c.passive.dread))
	# Hob finds one more chest: put it in a room away from the start
	var extra: int = int(c.get("passive", {}).get("chests", 0))
	if extra > 0 and dun.gen and dun.gen.rooms.size() > 1:
		for i in extra:
			var rooms: Array = dun.gen.rooms.filter(func(r): return r.role not in ["start", "boss"])
			if rooms.is_empty(): break
			var rm = rooms[dun.rng.randi() % rooms.size()]
			Interactable.new().setup("chest", dun.gen.cell_to_world(dun.gen.random_floor_in(rm, 2)), {"kin": true})
	var cp = Companion.new()
	dun.add_child(cp)
	cp.setup(sid, dun.player, dun)
	current = cp
	if dun.player: dun.player.recalc()

## Dungeon._finish, before the run's take is booked: silver, shaken, bond XP, hardcore loss.
static func on_finish(ok: bool) -> void:
	if Game.profile.is_empty(): return
	var s = st()
	# shaken companions count down one road (before this road's outcome is applied)
	for sid in s.bonds:
		var b = s.bonds[sid]
		if int(b.get("shaken", 0)) > 0 and sid != companion_id(): b.shaken = int(b.shaken) - 1
	s.away = ""
	var sid := companion_id()
	if sid == "": current = null; return
	if Game.player and is_instance_valid(Game.player): run["pdmg"] = float(Game.player.dmg_dealt_total)
	var b = bond(sid)
	b.roads = int(b.roads) + 1
	var left_down: bool = current != null and is_instance_valid(current) and (current.downed or current.gone)
	run["downed_end"] = left_down
	var bx: Dictionary = data().get("bond", {}).get("xp", {})
	add_xp(sid, int(bx.get("road", 30)) + (int(bx.get("extract", 20)) if ok else 0), "road")
	var hc: bool = bool(Game.ch().get("hardcore", false)) if not Game.profile.char.is_empty() else false
	if not ok and hc and left_down:
		_lose(sid)
	elif left_down:
		b.shaken = int(rule("shaken_roads", 1))
		Game.msg("%s was left on the road. They come home shaken." % short_name(sid), Color(1, 0.7, 0.5))
	if ok:
		var sv: float = extra_silver()
		if sv > 0.0 and int(Game.run.get("silver", 0)) > 0:
			var add = int(round(float(Game.run.silver) * sv))
			Game.run.silver = int(Game.run.silver) + add
			run["silver_bonus"] = add
	_unpack_overflow()
	if current != null and is_instance_valid(current): current.road_over = true
	current = null

## Hardcore: a companion downed when you fell is lost with you. They can be found on the roads again.
static func _lose(sid: String) -> void:
	var s = st()
	Game.profile.survivors.erase(sid)
	s.bonds.erase(sid)
	if not sid in s.lost: s.lost.append(sid)
	if s.pick == sid: s.pick = ""
	Game.msg("%s did not come back. Their voice is out on the roads again." % short_name(sid), Color(1, 0.4, 0.35))

## Marta's extra bag space empties into the stash when she goes home.
static func _unpack_overflow() -> void:
	var c: Dictionary = Game.profile.get("char", {})
	if c.is_empty(): return
	while c.bag.size() > Game.BAG_SIZE:
		var it = c.bag.pop_back()
		it.erase("run")
		Game.profile.stash.append(it)

static func on_enemy_killed(e, dun) -> void:
	var sid := companion_id()
	if sid == "" or current == null or not is_instance_valid(current) or current.gone: return
	run.kills = int(run.get("kills", 0)) + 1
	var b = bond(sid)
	b.kills = int(b.kills) + 1
	var bx: Dictionary = data().get("bond", {}).get("xp", {})
	if int(run.kills) <= int(bx.get("kill_cap", 40)): add_xp(sid, int(bx.get("kill", 1)), "kill")
	if "elite" in e.tags: add_xp(sid, int(bx.get("elite", 3)), "elite")
	if e is Boss: add_xp(sid, int(bx.get("boss", 25)), "boss")
	# kill streak banter
	var now = Time.get_ticks_msec() * 0.001
	var stk: Array = run.get("streak", [])
	stk.append(now)
	var win: float = float(rule("streak_window", 6.0))
	stk = stk.filter(func(t): return now - t <= win)
	run.streak = stk
	if stk.size() >= int(rule("streak", 8)):
		run.streak = []
		banter(sid, "streak")
	# Pryce: residue and ichor half again as often
	var mb: float = float(comp(sid).get("passive", {}).get("mat", 0.0))
	if mb > 0.0 and not current.downed and dun and dun.rng.randf() < 0.14 * mb * float(e.def.get("lootw", 1.0)):
		var fam = str(e.def.get("family", ""))
		Loot.drop(e.global_position, "mat", ["residue" if fam == "anomaly" or dun.rng.randf() < 0.5 else "ichor", 1])

# ------------------------------------------------------------------ passives read by other systems
## Player stat mods while the companion walks with you (Osric's armour work).
static func player_mods() -> Array:
	var sid := companion_id()
	if sid == "" or Game.run.is_empty() or current == null or not is_instance_valid(current) or current.gone: return []
	var pv: Dictionary = comp(sid).get("passive", {})
	if pv.has("dr"):
		return [["dmg.taken", "more", -(float(pv.dr) + float(pv.get("dr_rank", 0.0)) * float(rank(sid) - 1))]]
	return []

## Ilse: once per road a killing blow leaves you at 30% instead. Called with the incoming damage; true = absorbed.
static func save_player(p) -> bool:
	var sid := companion_id()
	if sid == "" or run.get("saved", false) or not active(sid): return false
	var rv: float = float(comp(sid).get("passive", {}).get("revive", 0.0))
	if rv <= 0.0: return false
	run.saved = true
	p.hp = p.max_hp * rv
	p.invuln = maxf(p.invuln, 1.5)
	Game.msg("%s will not let you die here." % short_name(sid), color(sid).lightened(0.3))
	if not fx("kin_revive_beam", [current, p]): Fx.beam(current.global_position + Vector3(0, 1.2, 0), p.global_position + Vector3(0, 1.2, 0), Color(1, 0.95, 0.8), 0.6, 0.12)
	Fx.ring(p.global_position, 3.0, Color(1, 0.95, 0.8), 0.6)
	sfx("kin_revive", p.global_position, "holy")
	banter(sid, "save", true)
	add_xp(sid, int(data().get("bond", {}).get("xp", {}).get("revive", 10)), "save")
	return true

static func extra_slots() -> int:
	var sid := companion_id()
	if sid == "" or Game.run.is_empty() or not has(sid): return 0
	return int(param(sid, "pack", "slots", 0.0))

static func extra_secure() -> int:
	var sid := companion_id()
	if sid == "" or Game.run.is_empty() or not has(sid): return 0
	return int(param(sid, "strongbox", "secure", 0.0))

static func extra_silver() -> float:
	var sid := companion_id()
	if sid == "" or not has(sid): return 0.0
	return param(sid, "ledger", "silver", 0.0)

## Wren shows the exit and cages on the minimap from the start.
static func shows_on_map(kind: String) -> bool:
	var sid := companion_id()
	if sid != "scout" or not active(sid): return false
	return kind in ["exit", "altar_exit", "cage"]

static func temper_hit(p, hit: Dictionary) -> void:
	if not p.has_meta("temper_hits"): return
	if not hit.get("crit", false): return
	var n: int = int(p.get_meta("temper_hits")) - 1
	if n <= 0:
		p.remove_meta("temper_hits")
		if p.has_buff("temper"):
			for b in p.buffs:
				if b.id == "temper": b.t = 0.0
	else:
		p.set_meta("temper_hits", n)

# ------------------------------------------------------------------ banter
## A line in this companion's voice, filtered by bond rank ("N:" prefix = needs rank N). Rate-limited unless forced.
static func line_for(sid: String, event: String) -> String:
	var ls: Array = data().get("banter", {}).get(sid, {}).get(event, [])
	var r = rank(sid)
	var ok: Array = []
	for l in ls:
		var t: String = str(l)
		var need := 1
		if t.length() > 2 and t[1] == ":" and t[0].is_valid_int():
			need = int(t[0]); t = t.substr(2)
		if need <= r: ok.append([need, t])
	if ok.is_empty(): return ""
	# lean toward the newest unlocked set
	ok.sort_custom(func(a, b): return a[0] > b[0])
	var i := 0 if (ok[0][0] > 1 and randf() < 0.45) else randi() % ok.size()
	return str(ok[i][1])

static func banter(sid: String, event: String, force: bool = false) -> void:
	var now = Time.get_ticks_msec() * 0.001
	if not force and now - _last_banter < float(rule("banter_gap", 22.0)): return
	var t := line_for(sid, event)
	if t == "": return
	_last_banter = now
	log_lines.append([sid, event, t])
	if log_lines.size() > 40: log_lines.pop_front()
	Game.msg("%s: %s" % [short_name(sid), t], color(sid).lerp(UiTheme.BONE, 0.35))
	if current != null and is_instance_valid(current): sfx("kin_%s_bark" % sid, current.global_position, "")

## Two survivors talk at the fire about whoever walked with you (once per scene, then the least seen repeats).
static func fire_scene(about: String) -> Array:
	if about == "" or Game.profile.is_empty(): return []
	var s = st()
	var best: Dictionary = {}
	for sc in data().get("fire", []):
		if sc.about != about or not Game.has_survivor(sc.a) or not Game.has_survivor(sc.b): continue
		var key = "%s|%s|%s" % [sc.about, sc.a, sc.b]
		if key in s.seen: continue
		best = sc
		s.seen.append(key)
		break
	if best.is_empty(): return []
	var out: Array = []
	for l in best.lines: out.append({"who": l[0], "text": l[1]})
	return out

# ------------------------------------------------------------------ personal quests (run on the Quests machinery)
static func quest_defs() -> Array:
	return data().get("quests", [])

static func personal_quests(sid: String) -> Array:
	return quest_defs().filter(func(d): return d.npc == sid)

## Road steps of a personal quest count only with that companion along, on the right wood.
static func quest_ok(d: Dictionary) -> bool:
	if Game.run.is_empty(): return true
	if d.has("with") and not active(str(d.with)): return false
	if d.has("biome") and not Game.run.is_empty() and str(Game.run.get("road", {}).get("biome", "")) != str(d.biome): return false
	return true

static func quest_blocked(d: Dictionary) -> String:
	if d.has("bond") and rank(str(d.npc)) < int(d.bond): return "bond"
	return ""

static func on_quest_turned_in(d: Dictionary) -> void:
	if not d.get("personal", false): return
	add_xp(str(d.npc), int(data().get("bond", {}).get("xp", {}).get("quest", 60)), "quest")

# ------------------------------------------------------------------ fx / sound (kinart adds these; every call is guarded)
## Calls Fx.<name>(args) if kinart's helper exists; returns its result (true when it ran without one), false if absent.
static func fx(name: String, args: Array):
	if _fxm.is_empty():
		var s: Script = load("res://core/fx.gd")
		for m in s.get_script_method_list(): _fxm[m.name] = true
		_fxm["_scanned"] = true
	if not _fxm.has(name): return false
	var r = (load("res://core/fx.gd") as Script).callv(name, args)
	return r if r != null else true

static func has_fx(name: String) -> bool:
	fx("_scan_only_", [])
	return _fxm.has(name)

static func sfx(id: String, pos: Vector3, fallback: String = "") -> void:
	var s = Sfx
	if s == null: return
	if s.streams.has(id):
		if pos == Vector3.ZERO: s.play_id(id, -3.0)
		else: s.play_id_at(id, pos, -2.0)
	elif fallback != "":
		if pos == Vector3.ZERO: s.play(fallback, -4.0)
		else: s.play_at(fallback, pos, -4.0)
