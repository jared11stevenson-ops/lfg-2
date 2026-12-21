class_name Endless
extends RefCounted
## v0.95 The Endless Count: curses that stack with each cycle, the weekly Tallied Road, Ascension ranks, the
## collection book's tallies and the thirty Feats. Rules only (UI: ui/collection_ui.gd, hud.gd, main.gd milepost).
## Content: data/curses.json (12 curses), data/achievements.json (30 feats, keepsakes, rank titles, candle flames).
## State: Game.profile.endless = {v, curses:[ids], offer:[ids], stats:{extracts, weekly_ok, nohit, tallyman, counted,
##   t5:{biome:n}}, seen:{cid:n}, slain:{cid:n}, found:{uniques:[], sets:[], verses:[]}, feats:{id:unix},
##   weekly:{best:{week:score}, board:[{week, score, kills, secs, ok, cls}]}}. Character: char.asc_pts = ranks paid out.
## Hooks (one line at each call site): Game.new_profile/load_game -> ensure(); Game.new_character -> sync_points();
## Game.add_item -> record_item(); Game.save_game -> check(); Game.spend/can_afford/cost_text -> price();
## Game.end_run_success -> silver_mult(); Dungeon.build -> apply_road(); Dungeon._physics_process -> tick();
## Dungeon.on_enemy_killed -> on_kill(); Dungeon.on_boss_killed -> on_boss_killed(); Dungeon._finish -> on_finish();
## Dungeon._spawn_pack -> pack_mult(), Dungeon._elite_mult -> elite_mult(); Hud -> toasts / curse chips;
## main.open_roads -> CollectionUi.curse_picker / weekly_card; main.open_codex -> CollectionUi.open.

const CURSES_PATH := "res://data/curses.json"
const FEATS_PATH := "res://data/achievements.json"
const BUILD := "ashwick-0.95"          # weekly seeds are shared by everyone on the same build
const WEEKLY_BIOMES := ["pines", "crypt", "flesh", "site", "barrow"]
const WEEKLY_TIER_MIN := 3
const MAX_RANK := 10

static var _curses: Dictionary = {}
static var _feats: Dictionary = {}
static var toasts: Array = []          # feat ids waiting for a HUD to show them
static var earned_log: Array = []      # tests / run summary: feats earned since the last clear
static var now_override := -1          # tests: pretend the clock reads this unix time

# ------------------------------------------------------------------ data
static func _json(path: String) -> Dictionary:
	var f = FileAccess.open(path, FileAccess.READ)
	if f == null: return {}
	var p = JSON.parse_string(f.get_as_text())
	return p if typeof(p) == TYPE_DICTIONARY else {}

static func cdata() -> Dictionary:
	if _curses.is_empty(): _curses = _json(CURSES_PATH)
	return _curses

static func fdata() -> Dictionary:
	if _feats.is_empty(): _feats = _json(FEATS_PATH)
	return _feats

static func curse(id: String) -> Dictionary:
	return cdata().get("curses", {}).get(id, {})

static func curse_ids() -> Array:
	return cdata().get("order", [])

static func feat(id: String) -> Dictionary:
	return fdata().get("feats", {}).get(id, {})

static func feat_ids() -> Array:
	return fdata().get("order", [])

static func keepsake(sid: String) -> Dictionary:
	return fdata().get("keepsakes", {}).get(sid, {})

static func rule(k: String, d = 0.0):
	return cdata().get("rules", {}).get(k, d)

static func curse_color(id: String) -> Color:
	return Color.html(str(curse(id).get("color", "#a01820")))

# ------------------------------------------------------------------ state / migration
static func st(p: Dictionary = {}) -> Dictionary:
	if p.is_empty(): p = Game.profile
	if typeof(p.get("endless")) != TYPE_DICTIONARY: ensure(p)
	return p.endless

## Every profile gets the endless table; an old save is migrated from what it already holds (cycles, bosses,
## survivors, kills, finds), owes one curse pick per cycle it has cleared, and earns its feats silently.
static func ensure(p: Dictionary = {}) -> void:
	if p.is_empty(): p = Game.profile
	if p.is_empty(): return
	var fresh := typeof(p.get("endless")) != TYPE_DICTIONARY
	var e: Dictionary = p.endless if not fresh else {}
	p["endless"] = e
	e["v"] = 1
	for k in ["curses", "offer"]:
		var a = e.get(k)
		var out: Array = []
		if typeof(a) == TYPE_ARRAY:
			for x in a:
				if not curse(str(x)).is_empty() and not (str(x) in out): out.append(str(x))
		e[k] = out
	var s = e.get("stats")
	if typeof(s) != TYPE_DICTIONARY: s = {}
	e["stats"] = s
	for k in ["extracts", "weekly_ok", "nohit", "tallyman", "counted"]: s[k] = int(s.get(k, 0))
	if fresh: s.extracts = maxi(0, int(p.get("runs", 0)) - int(p.get("deaths", 0)))
	if typeof(s.get("t5")) != TYPE_DICTIONARY: s["t5"] = {}
	for k in s.t5: s.t5[k] = int(s.t5[k])
	for k in ["seen", "slain", "feats"]:
		var d = e.get(k)
		if typeof(d) != TYPE_DICTIONARY: d = {}
		for kk in d: d[kk] = int(d[kk])
		e[k] = d
	var fnd = e.get("found")
	if typeof(fnd) != TYPE_DICTIONARY: fnd = {}
	for k in ["uniques", "sets", "verses"]:
		if typeof(fnd.get(k)) != TYPE_ARRAY: fnd[k] = []
	e["found"] = fnd
	var w = e.get("weekly")
	if typeof(w) != TYPE_DICTIONARY: w = {}
	if typeof(w.get("best")) != TYPE_DICTIONARY: w["best"] = {}
	for k in w.best: w.best[k] = int(w.best[k])
	if typeof(w.get("board")) != TYPE_ARRAY: w["board"] = []
	for row in w.board:
		if typeof(row) == TYPE_DICTIONARY:
			for k in ["score", "kills", "secs"]: row[k] = int(row.get(k, 0))
	e["weekly"] = w
	if fresh:
		# what an old save already earned: slain bosses count as seen and slain, owned finds count as found
		for bid in p.get("bosses", {}):
			e.slain[bid] = int(p.bosses[bid]); e.seen[bid] = int(p.bosses[bid])
		var c = p.get("char", {})
		if typeof(c) == TYPE_DICTIONARY and not c.is_empty():
			var items: Array = []
			items.append_array(c.get("bag", [])); items.append_array(c.get("equip", {}).values())
			items.append_array(p.get("stash", []))
			for it in items:
				if typeof(it) == TYPE_DICTIONARY: _record(e, it)
	_debug_args(p)
	if typeof(p.get("char")) == TYPE_DICTIONARY and not p.char.is_empty(): sync_points(p)
	if fresh: check(true, p)

## Balance runs: --endless_curses=a,b (and --endless_cycle=N) seed a new profile with curses (tools/playtest.gd batches).
static func _debug_args(p: Dictionary) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--endless_curses="):
			var ids: Array = []
			for x in a.substr(17).split(","):
				if not curse(x).is_empty(): ids.append(x)
			p.endless.curses = ids
		elif a.begins_with("--endless_cycle="):
			p.cycle = maxi(int(p.get("cycle", 0)), int(a.substr(16)))

# ------------------------------------------------------------------ cycles and ascension
static func cycle(p: Dictionary = {}) -> int:
	if p.is_empty(): p = Game.profile
	return int(p.get("cycle", 0))

## Ascension rank I-X: one for every cycle cleared.
static func rank(p: Dictionary = {}) -> int:
	return clampi(cycle(p), 0, MAX_RANK)

static func rank_title(r: int) -> String:
	var t: Array = fdata().get("titles", [])
	return str(t[clampi(r, 0, t.size() - 1)]) if not t.is_empty() else str(r)

static func rank_text(p: Dictionary = {}) -> String:
	var r := rank(p)
	return "" if r <= 0 else "Ascension %s" % rank_title(r)

## The flame on the lodge's twelfth candle burns another colour at each rank.
static func candle_color(p: Dictionary = {}) -> Color:
	var fl: Array = fdata().get("flames", [])
	if fl.is_empty(): return Color(1, 0.8, 0.4)
	return Color.html(str(fl[clampi(rank(p), 0, fl.size() - 1)]))

## +1 passive point per rank, paid once to each character (a new calling gets every rank's point too).
static func sync_points(p: Dictionary = {}) -> int:
	if p.is_empty(): p = Game.profile
	var c = p.get("char", {})
	if typeof(c) != TYPE_DICTIONARY or c.is_empty(): return 0
	var paid := int(c.get("asc_pts", 0))
	var owed := rank(p) - paid
	if owed > 0:
		c["points"] = int(c.get("points", 0)) + owed
		c["asc_pts"] = paid + owed
		return owed
	c["asc_pts"] = paid
	return 0

## Called when the Keeper of the Tally falls and the cycle has risen.
static func on_cycle_up() -> void:
	var got = sync_points()
	if got > 0:
		Game.msg("ASCENSION %s — the twelfth candle burns %s. +%d passive point." % [rank_title(rank()), _flame_word(), got], candle_color().lerp(UiTheme.BONE, 0.3))
	if pending_picks() > 0:
		Game.msg("A new curse waits at the milepost. Choose what the road will cost.", Color(0.85, 0.45, 0.4))
	check()

static func _flame_word() -> String:
	return ["gold", "gold", "amber", "red", "rose", "violet", "blue", "sky", "teal", "green", "white"][clampi(rank(), 0, 10)]

# ------------------------------------------------------------------ curses
static func curses(p: Dictionary = {}) -> Array:
	return st(p).curses

## One pick is owed for every cycle cleared (up to the twelve curses).
static func pending_picks(p: Dictionary = {}) -> int:
	return maxi(0, mini(cycle(p), int(rule("max", 12))) - curses(p).size())

## The three curses on offer for the next pick (kept until one is chosen, so reopening the milepost can't reroll).
static func offer(p: Dictionary = {}) -> Array:
	var e = st(p)
	if pending_picks(p) <= 0: return []
	var left: Array = []
	for id in curse_ids():
		if not (id in e.curses): left.append(id)
	var keep: Array = []
	for id in e.offer:
		if id in left: keep.append(id)
	if keep.size() >= mini(int(rule("offer", 3)), left.size()) and not keep.is_empty(): return keep
	var r = RandomNumberGenerator.new()
	var prof: Dictionary = p if not p.is_empty() else Game.profile
	r.seed = hash("%s:%d:%d" % [str(prof.get("road_seed", 0)), cycle(prof), e.curses.size()])
	var pick: Array = []
	while pick.size() < mini(int(rule("offer", 3)), left.size()):
		var id = left[r.randi() % left.size()]
		if not (id in pick): pick.append(id)
	e.offer = pick
	return pick

static func choose(id: String, p: Dictionary = {}) -> bool:
	var e = st(p)
	if pending_picks(p) <= 0 or curse(id).is_empty() or id in e.curses: return false
	e.curses.append(id)
	e.offer = []
	return true

## Curses in force on a road: those you carry, plus a Tallied Road's own.
static func road_curses(road: Dictionary = {}) -> Array:
	var out: Array = curses().duplicate()
	var wc := str(road.get("wcurse", ""))
	if wc != "" and not (wc in out) and not curse(wc).is_empty(): out.append(wc)
	return out

static func fx_sum(key: String, road: Dictionary = {}) -> float:
	var v := 0.0
	for id in road_curses(road):
		var fx: Dictionary = curse(id).get("fx", {})
		if fx.has(key) and typeof(fx[key]) != TYPE_BOOL: v += float(fx[key])
	return v

static func has_fx(key: String, road: Dictionary = {}) -> bool:
	for id in road_curses(road):
		if curse(id).get("fx", {}).has(key): return true
	return false

static func pack_mult(road: Dictionary) -> float:
	return 1.0 + fx_sum("packs", road)

static func elite_mult(road: Dictionary) -> float:
	return 1.0 + fx_sum("elite", road)

## Ledger of Debts: refuge prices in silver (the milepost and stations all pay through Game.spend).
static func price_mult() -> float:
	if Game.profile.is_empty() or typeof(Game.profile.get("endless")) != TYPE_DICTIONARY: return 1.0
	return 1.0 + fx_sum("price")

static func price(cost: Dictionary) -> Dictionary:
	var m := price_mult()
	if m == 1.0 or not cost.has("silver"): return cost
	var out = cost.duplicate()
	out.silver = int(ceil(float(cost.silver) * m))
	return out

## Every curse pays: +10% silver and +10% loot rarity each.
static func silver_mult(road: Dictionary = {}) -> float:
	return 1.0 + float(rule("silver_per", 0.1)) * road_curses(road).size()

static func loot_bonus(road: Dictionary = {}) -> float:
	return float(rule("loot_per", 0.1)) * road_curses(road).size()

## Applied once at the end of Dungeon.build (after road mods, the companion and the Woods rules have set their values).
static func apply_road(dun) -> void:
	var run = Game.run
	if run.is_empty(): return
	var road: Dictionary = dun.road
	earned_log.clear()
	run["curses"] = road_curses(road)
	run["boss_hit"] = false
	run["nohit_ok"] = false
	run.loot_bonus = float(run.get("loot_bonus", 0.0)) + loot_bonus(road)
	if run.curses.is_empty(): return
	run["dread_rate"] = float(run.get("dread_rate", 1.0)) * (1.0 + fx_sum("dread_rate", road))
	run["edmg"] = float(run.get("edmg", 1.0)) + fx_sum("edmg", road)
	run["espeed"] = float(run.get("espeed", 0.0)) + fx_sum("espeed", road)
	if has_fx("dread_start", road): run.dread = maxf(float(run.dread), fx_sum("dread_start", road))
	if has_fx("fog", road): dun.base_fog *= 1.0 + fx_sum("fog", road)
	var p = dun.player
	if p and is_instance_valid(p):
		if has_fx("light", road):
			for id in run.curses:
				var fx: Dictionary = curse(id).get("fx", {})
				if fx.has("light"): p.lantern_dim *= float(fx.light)
		var mods: Array = []
		if has_fx("no_regen", road): mods.append(["regen.life", "more", -100.0])
		if has_fx("life", road): mods.append(["life", "more", fx_sum("life", road)])
		if has_fx("res", road):
			for t in ["fire", "light", "holy", "void"]: mods.append(["res." + t, "add", fx_sum("res", road)])
		if not mods.is_empty():
			p.buffs.append({"id": "cursed", "t": 99999.0, "dur": 99999.0, "mods": mods, "flags": [], "color": Color(0.6, 0.1, 0.12)})
		p.recalc()
		p.hp = minf(p.hp, p.max_hp)
	if dun.boss and is_instance_valid(dun.boss) and has_fx("boss_hp", road):
		dun.boss.max_hp *= 1.0 + fx_sum("boss_hp", road)
		dun.boss.hp = dun.boss.max_hp

# ------------------------------------------------------------------ the Tallied Road (weekly)
static func now_unix() -> int:
	return now_override if now_override >= 0 else int(Time.get_unix_time_from_system())

## ISO-8601 week of a unix time: {"key": "2026-W51", "year": 2026, "week": 51}.
static func iso_week(unix: int = -1) -> Dictionary:
	if unix < 0: unix = now_unix()
	var days := int(floor(float(unix) / 86400.0))
	var wd := posmod(days + 3, 7)         # 1970-01-01 was a Thursday; Monday = 0
	var thu := days - wd + 3
	var dt = Time.get_datetime_dict_from_unix_time(thu * 86400)
	var y: int = int(dt.year)
	var jan1 := int(Time.get_unix_time_from_datetime_dict({"year": y, "month": 1, "day": 1, "hour": 0, "minute": 0, "second": 0}) / 86400)
	var wk := (thu - jan1) / 7 + 1
	return {"key": "%d-W%02d" % [y, wk], "year": y, "week": wk}

static func weekly_unlocked(p: Dictionary = {}) -> bool:
	if p.is_empty(): p = Game.profile
	return int(p.get("tier_max", 1)) >= WEEKLY_TIER_MIN

## This week's road. Everything but the tier comes from the week and the build alone, so every player on the same
## build walks the same woods, modifiers, curse and layout; the tier is the walker's own tier_max.
static func weekly_road(key: String = "", tier: int = -1) -> Dictionary:
	if key == "": key = iso_week().key
	if tier < 0: tier = maxi(WEEKLY_TIER_MIN, int(Game.profile.get("tier_max", WEEKLY_TIER_MIN)))
	var r = RandomNumberGenerator.new()
	r.seed = hash("%s|tallied|%s" % [BUILD, key])
	var biome: String = WEEKLY_BIOMES[r.randi() % WEEKLY_BIOMES.size()]
	var pool: Array = []
	for m in Data.mods.road:
		if int(Data.mods.road[m].get("min_tier", 0)) <= WEEKLY_TIER_MIN and m != "pilgrims": pool.append(m)
	pool.sort()
	var mods: Array = []
	while mods.size() < 3 and mods.size() < pool.size():
		var m: String = pool[r.randi() % pool.size()]
		if not (m in mods): mods.append(m)
	var ids: Array = curse_ids()
	var wc: String = ids[r.randi() % ids.size()] if not ids.is_empty() else ""
	var rseed := r.randi()
	return {"name": "The Tallied Road", "biome": biome, "tier": tier, "mods": mods, "seed": rseed, "rumor": "",
		"weekly": true, "week": key, "wcurse": wc}

## Score = kills x 10 + a time bonus (extracted only: a point for every second under fifteen minutes)
## + what you carried out (silver, 40 per item, 300 for the road's master).
static func weekly_score(kills: int, secs: float, ok: bool, silver: int, items: int, boss: bool) -> int:
	var s := kills * 10
	if ok:
		s += maxi(0, 900 - int(secs))
		s += silver + items * 40 + (300 if boss else 0)
	return s

static func weekly_best(key: String = "") -> int:
	if key == "": key = iso_week().key
	return int(st().weekly.best.get(key, -1))

## Book a Tallied Road: best score per week, a local board of your last 8 weeks (newest first).
static func record_weekly(key: String, score: int, kills: int, secs: int, ok: bool) -> bool:
	var w = st().weekly
	var better: bool = score > int(w.best.get(key, -1))
	if better: w.best[key] = score
	var row: Dictionary = {}
	for r in w.board:
		if str(r.get("week", "")) == key: row = r
	if row.is_empty():
		row = {"week": key, "score": -1}
		w.board.append(row)
	if score > int(row.get("score", -1)):
		row.merge({"score": score, "kills": kills, "secs": secs, "ok": ok, "cls": str(Game.ch().get("class", "")) if not Game.profile.get("char", {}).is_empty() else ""}, true)
	w.board.sort_custom(func(a, b): return str(a.week) > str(b.week))
	while w.board.size() > 8: w.board.pop_back()
	return better

# ------------------------------------------------------------------ the road (dungeon hooks)
static func tick(dun) -> void:
	var run = Game.run
	if run.is_empty() or not is_instance_valid(dun.player): return
	var p = dun.player
	# the road's master: did a blow land while the fight was on?
	var b = dun.boss
	if b and is_instance_valid(b) and b.active and b.alive:
		if not run.has("bh_hp"): run["bh_hp"] = p.hp; run["boss_fought"] = true
		if p.hp < float(run.bh_hp) - 0.5: run.boss_hit = true
		run.bh_hp = p.hp
	if Engine.get_physics_frames() % 30 != 0: return
	var pp: Vector3 = p.global_position
	var e = st()
	for en in dun.get_tree().get_nodes_in_group("enemies"):
		if not (en is Enemy) or not en.alive or en.has_meta("en_seen"): continue
		if (en is Boss and en.active) or (not (en is Boss) and en.global_position.distance_to(pp) < 20.0):
			en.set_meta("en_seen", true)
			var id: String = str(en.bid) if en is Boss else str(en.cid)
			e.seen[id] = int(e.seen.get(id, 0)) + 1

static func on_kill(en) -> void:
	if Game.run.is_empty(): return
	var e = st()
	var id := str(en.cid)
	e.slain[id] = int(e.slain.get(id, 0)) + 1
	if not en.has_meta("en_seen"):
		en.set_meta("en_seen", true); e.seen[id] = int(e.seen.get(id, 0)) + 1
	if id == "tallyman": e.stats.tallyman += 1

static func on_boss_killed(b, dun) -> void:
	var run = Game.run
	var e = st()
	var bid := str(b.bid)
	e.slain[bid] = int(e.slain.get(bid, 0)) + 1
	e.seen[bid] = maxi(int(e.seen.get(bid, 0)), 1)
	if run.get("boss_fought", false) and not run.get("boss_hit", true):
		run["nohit_ok"] = true
		e.stats.nohit += 1
	if bid == "tally_keeper": on_cycle_up()
	check()

## Before the take is booked (Game.end_run_* clears the run): extraction tallies and the weekly score.
## Returns {"weekly": score, "best": bool} for a Tallied Road, else {}.
static func on_finish(ok: bool, dun) -> Dictionary:
	var run = Game.run
	if run.is_empty(): return {}
	var e = st()
	var road: Dictionary = dun.road
	if ok:
		e.stats.extracts += 1
		if run.get("hunter", false) and dun.hunter_spawned: e.stats.counted += 1
		if run.get("boss_dead", false) and int(road.get("tier", 1)) >= 5:
			var bi := str(road.get("biome", ""))
			e.stats.t5[bi] = int(e.stats.t5.get(bi, 0)) + 1
	var out := {}
	if road.get("weekly", false):
		if ok: e.stats.weekly_ok += 1
		var items := 0
		for it in Game.bag():
			if it.get("run", false): items += 1
		var silver := int(float(run.get("silver", 0)) * silver_mult(road))
		var sc := weekly_score(int(run.get("kills", 0)), float(dun.elapsed), ok, silver, items, bool(run.get("boss_dead", false)))
		var better = record_weekly(str(road.get("week", iso_week().key)), sc, int(run.get("kills", 0)), int(dun.elapsed), ok)
		out = {"weekly": sc, "best": better, "week": str(road.get("week", ""))}
	return out

# ------------------------------------------------------------------ the collection book
static func _record(e: Dictionary, it: Dictionary) -> bool:
	var f: Dictionary = e.found
	var key := ""; var id := ""
	if it.has("unique"): key = "uniques"; id = str(it.unique)
	elif it.has("set_piece"): key = "sets"; id = str(it.set_piece)
	elif str(it.get("kind", "")) == "verse": key = "verses"; id = str(it.get("id", ""))
	if key == "" or id == "" or id in f[key]: return false
	f[key].append(id)
	return true

static func record_item(it: Dictionary) -> void:
	if Game.profile.is_empty(): return
	if _record(st(), it) and it.has("unique"): check()

static func is_relic(uid: String) -> bool:
	return Data.items.uniques.get(uid, {}).has("vis")

# ------------------------------------------------------------------ feats
static func has_feat(id: String, p: Dictionary = {}) -> bool:
	return st(p).feats.has(id)

static func feat_count(p: Dictionary = {}) -> int:
	return st(p).feats.size()

static func feat_met(id: String, p: Dictionary = {}) -> bool:
	if p.is_empty(): p = Game.profile
	var e = st(p)
	var w: Dictionary = feat(id).get("when", {})
	if w.is_empty(): return false
	var k: String = w.keys()[0]
	var v = w[k]
	match k:
		"extracts": return int(e.stats.extracts) >= int(v)
		"boss":
			if str(v) == "knocker": return int(p.get("bosses", {}).get("knocker", 0)) > 0 or int(p.get("siege", {}).get("knocker", 0)) > 0
			return int(p.get("bosses", {}).get(str(v), 0)) > 0
		"biome_t5": return int(e.stats.t5.get(str(v), 0)) > 0
		"bond":
			var kb = p.get("kindred", {}).get("bonds", {})
			if typeof(kb) == TYPE_DICTIONARY:
				for sid in kb:
					if typeof(kb[sid]) == TYPE_DICTIONARY and Kindred.rank_for_xp(int(kb[sid].get("xp", 0))) >= int(v): return true
			return false
		"weekly": return int(e.stats.weekly_ok) >= int(v)
		"cycle": return cycle(p) >= int(v)
		"nohit": return int(e.stats.nohit) >= int(v)
		"survivors":
			for sid in Data.survivors:
				if not (sid in p.get("survivors", [])): return false
			return true
		"kills": return int(p.get("total_kills", 0)) + (int(Game.run.get("kills", 0)) if is_same(p, Game.profile) else 0) >= int(v)
		"tallyman": return int(e.stats.tallyman) >= int(v)
		"uniques": return e.found.uniques.size() >= int(v)
		"codex": return p.get("codex", []).size() >= int(v)
		"counted": return int(e.stats.counted) >= int(v)
	return false

## Earns every feat whose rule is met. Silent (migration) feats don't toast. Returns the ids newly earned.
static func check(silent: bool = false, p: Dictionary = {}) -> Array:
	if p.is_empty(): p = Game.profile
	if p.is_empty() or typeof(p.get("endless")) != TYPE_DICTIONARY: return []
	var got: Array = []
	for id in feat_ids():
		if p.endless.feats.has(id): continue
		if feat_met(id, p):
			p.endless.feats[id] = now_unix()
			got.append(id)
	if not silent and not got.is_empty():
		for id in got:
			toasts.append(id)
			earned_log.append(id)
		if is_same(p, Game.profile) and not Game.autotest: Sfx.play("bell", -8)
	return got
