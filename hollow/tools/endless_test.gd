extends Node
## v0.95 The Endless Count rules test (headless):
##   godot --headless --path . -- --tool=res://tools/endless_test.gd
## Data integrity, curse picks (offer, choose, stacking, cap), Ascension ranks and points, the Ledger price, ISO weeks and
## weekly seeding determinism, weekly score and board, old-save migration, every feat's trigger, curse effects on a real
## road (dread, damage, speed, fog, lantern, life, regen, resistances, boss life, packs, elites, silver, loot), the
## tallies the dungeon keeps for the book, and a UI smoke pass (book pages, curse picker, Tallied card, board, toast).
## Prints ENDLESS TEST OK or ENDLESS TEST FAIL (n).
var main
var fails := 0

class FakeE extends Node:
	var cid := ""
	var bid := ""
	var alive := true

class FakeDun extends Node:
	var road := {}
	var elapsed := 0.0
	var hunter_spawned := false
	var boss = null
	var player = null

func ok(cond: bool, what: String) -> void:
	if cond: print("  ok   ", what)
	else:
		fails += 1
		print("  FAIL ", what)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.autotest = true   # never write the player's save
	await get_tree().process_frame
	_t_data()
	_t_picks()
	_t_ascension()
	_t_price()
	_t_weeks()
	_t_weekly_score()
	_t_migration()
	_t_feats()
	await _t_curse_effects()
	await _t_road_tallies()
	await _t_ui()
	print("ENDLESS TEST %s" % ("OK" if fails == 0 else "FAIL (%d)" % fails))
	get_tree().quit()

func _fresh() -> void:
	Game.new_profile()
	Game.new_character("nazarite", "QA", false)
	Game.run = {}
	Kindred.run = {}
	Kindred.current = null
	Game.profile.intro_seen = true
	Game.profile.siege.next_in = 99
	Endless.toasts.clear()
	Endless.earned_log.clear()

func _wait(sec: float) -> void:
	var t = 0.0
	while t < sec:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()

func _find_button(n: Node, txt: String) -> Button:
	if n == null: return null
	for c in n.find_children("*", "Button", true, false):
		if c.text == txt: return c
	return null

# ------------------------------------------------------------------ data
func _t_data() -> void:
	print("data")
	ok(Endless.curse_ids().size() == 12, "12 curses (%d)" % Endless.curse_ids().size())
	var names := {}
	for id in Endless.curse_ids():
		var c = Endless.curse(id)
		ok(not c.is_empty() and str(c.get("name", "")) != "" and str(c.get("desc", "")) != "" and str(c.get("verse", "")) != "", "%s has name, desc, verse" % id)
		ok(not c.get("fx", {}).is_empty(), "%s has an effect" % id)
		ok(str(c.get("glyph", "")).length() == 1, "%s glyph" % id)
		names[c.name] = true
	ok(names.size() == 12, "curse names are distinct")
	ok(Endless.curse("fog_teeth").name == "The Fog Grows Teeth" and Endless.curse("long_night").name == "The Long Night" and Endless.curse("ledger_debts").name == "Ledger of Debts", "the three named in the plan")
	ok(Endless.feat_ids().size() == 30, "30 feats (%d)" % Endless.feat_ids().size())
	for id in Endless.feat_ids():
		var f = Endless.feat(id)
		ok(str(f.get("name", "")) != "" and str(f.get("desc", "")) != "" and f.get("when", {}).size() == 1, "feat %s complete" % id)
		var w: Dictionary = f.get("when", {})
		if w.has("boss"): ok(Data.bosses.has(str(w.boss)), "feat %s boss exists" % id)
		if w.has("biome_t5"): ok(Data.biomes.has(str(w.biome_t5)), "feat %s biome exists" % id)
	for bid in Data.bosses: ok(Endless.feat_ids().any(func(x): return str(Endless.feat(x).when.get("boss", "")) == bid), "a feat for every master: %s" % bid)
	for sid in Data.survivors: ok(not Endless.keepsake(sid).is_empty(), "keepsake for %s" % sid)

# ------------------------------------------------------------------ curse picks
func _t_picks() -> void:
	print("curse picks")
	_fresh()
	ok(Endless.pending_picks() == 0 and Endless.offer().is_empty(), "cycle 0: no curse owed")
	Game.profile.cycle = 1
	ok(Endless.pending_picks() == 1, "cycle 1: one pick owed")
	var o1 = Endless.offer()
	ok(o1.size() == 3, "three on offer")
	ok(Endless.offer() == o1, "offer is stable when the milepost is reopened")
	ok(not Endless.choose("not_a_curse") and Endless.curses().is_empty(), "unknown id refused")
	ok(Endless.choose(o1[1]), "choose one")
	ok(Endless.curses() == [o1[1]] and Endless.pending_picks() == 0, "carried, nothing owed")
	ok(not Endless.choose(o1[0]), "no second pick in the same cycle")
	Game.profile.cycle = 3
	ok(Endless.pending_picks() == 2, "cycle 3 owes two more")
	for i in 2:
		var o = Endless.offer()
		ok(not (o1[1] in o), "carried curse not offered again")
		Endless.choose(o[0])
	ok(Endless.curses().size() == 3, "curses stack (3)")
	Game.profile.cycle = 40
	var n := 0
	while Endless.pending_picks() > 0 and n < 20:
		Endless.choose(Endless.offer()[0]); n += 1
	ok(Endless.curses().size() == 12 and Endless.pending_picks() == 0 and Endless.offer().is_empty(), "capped at all twelve")
	ok(absf(Endless.silver_mult() - 2.2) < 0.001 and absf(Endless.loot_bonus() - 1.2) < 0.001, "12 curses: +120% silver and loot")

# ------------------------------------------------------------------ ascension
func _t_ascension() -> void:
	print("ascension")
	_fresh()
	var p0: int = Game.ch().points
	ok(Endless.rank() == 0 and Endless.rank_text() == "", "no rank at cycle 0")
	Game.profile.cycle = 2
	Endless.on_cycle_up()
	ok(Endless.rank() == 2 and Endless.rank_text() == "Ascension II", "rank II at cycle 2")
	ok(Game.ch().points == p0 + 2 and int(Game.ch().asc_pts) == 2, "+1 passive point per rank")
	Endless.sync_points()
	ok(Game.ch().points == p0 + 2, "points paid once")
	Game.new_character("judge", "Next", false)
	ok(Game.ch().points == 2, "a new calling gets every rank's point (%d)" % Game.ch().points)
	Game.profile.cycle = 14
	ok(Endless.rank() == 10 and Endless.rank_text() == "Ascension X", "rank caps at X")
	var cols := {}
	for c in 11:
		Game.profile.cycle = c
		cols[Endless.candle_color().to_html()] = true
	ok(cols.size() >= 10, "the candle burns a new colour at each rank (%d)" % cols.size())

# ------------------------------------------------------------------ Ledger of Debts
func _t_price() -> void:
	print("ledger price")
	_fresh()
	Game.profile.silver = 1000
	ok(Endless.price({"silver": 100}).silver == 100, "no curse: price unchanged")
	Game.profile.endless.curses = ["ledger_debts"]
	ok(Endless.price({"silver": 100}).silver == 130 and Endless.price({"iron": 5}) == {"iron": 5}, "ledger: +30% silver only")
	ok(Game.spend({"silver": 100}) and Game.profile.silver == 870, "spend pays the cursed price")
	Game.profile.silver = 120
	ok(not Game.can_afford({"silver": 100}), "can't afford 100 with 120 under the ledger")
	ok(Game.cost_text({"silver": 100}).begins_with("130"), "cost text shows the cursed price")

# ------------------------------------------------------------------ weeks
func _unix(y: int, m: int, d: int) -> int:
	return int(Time.get_unix_time_from_datetime_dict({"year": y, "month": m, "day": d, "hour": 12, "minute": 0, "second": 0}))

func _t_weeks() -> void:
	print("iso weeks + weekly seeding")
	ok(Endless.iso_week(_unix(2026, 12, 21)).key == "2026-W52", "2026-12-21 is 2026-W52 (%s)" % Endless.iso_week(_unix(2026, 12, 21)).key)
	ok(Endless.iso_week(_unix(2021, 1, 3)).key == "2020-W53", "2021-01-03 is 2020-W53")
	ok(Endless.iso_week(_unix(2024, 12, 30)).key == "2025-W01", "2024-12-30 is 2025-W01")
	ok(Endless.iso_week(_unix(2026, 1, 1)).key == "2026-W01", "2026-01-01 is 2026-W01")
	ok(Endless.iso_week(_unix(2026, 12, 20)).key == Endless.iso_week(_unix(2026, 12, 14)).key, "Sunday and the Monday before share a week")
	_fresh()
	Game.profile.tier_max = 4
	var a = Endless.weekly_road("2026-W52")
	Game.new_profile(); Game.new_character("prophet", "Other", false)
	Game.profile.tier_max = 4
	Game.profile.road_seed = 12345
	var b = Endless.weekly_road("2026-W52")
	ok(JSON.stringify(a) == JSON.stringify(b), "same week, same build: the same road for everyone")
	ok(a.weekly and a.week == "2026-W52" and a.mods.size() == 3 and Data.biomes.has(a.biome) and a.biome in Endless.WEEKLY_BIOMES, "weekly road: fixed biome and three modifiers")
	ok(not Endless.curse(a.wcurse).is_empty(), "weekly road carries a fixed curse")
	ok(a.tier == 4, "tier is the walker's tier_max")
	Game.profile.tier_max = 7
	var c = Endless.weekly_road("2026-W52")
	ok(c.tier == 7 and c.seed == a.seed and c.biome == a.biome and c.mods == a.mods, "a deeper walker gets only a higher tier")
	var diff := 0
	var biomes := {}
	for w in range(1, 21):
		var r = Endless.weekly_road("2027-W%02d" % w)
		biomes[r.biome] = true
		if r.seed != a.seed: diff += 1
	ok(diff == 20 and biomes.size() >= 3, "other weeks differ (%d biomes over 20 weeks)" % biomes.size())
	for w in range(1, 21):
		var r = Endless.weekly_road("2027-W%02d" % w)
		var dup := {}
		for m in r.mods: dup[m] = true
		if w <= 3: ok(dup.size() == 3, "2027-W%02d: three distinct modifiers" % w)
	Game.profile.tier_max = 2
	ok(not Endless.weekly_unlocked(), "locked below tier 3")
	Game.profile.tier_max = 3
	ok(Endless.weekly_unlocked(), "open from tier 3")

func _t_weekly_score() -> void:
	print("weekly score + board")
	_fresh()
	ok(Endless.weekly_score(10, 100.0, false, 500, 3, true) == 100, "died: kills only")
	ok(Endless.weekly_score(10, 300.0, true, 200, 2, true) == 100 + 600 + 200 + 80 + 300, "extracted: kills + time + take")
	ok(Endless.weekly_score(0, 2000.0, true, 0, 0, false) == 0, "no time bonus past fifteen minutes")
	ok(Endless.record_weekly("2026-W50", 500, 20, 400, true), "first score is a best")
	ok(not Endless.record_weekly("2026-W50", 300, 10, 400, false), "a lower score isn't")
	ok(Endless.weekly_best("2026-W50") == 500, "best kept")
	ok(Endless.record_weekly("2026-W50", 900, 30, 300, true) and Endless.weekly_best("2026-W50") == 900, "a higher score replaces it")
	for w in range(30, 42): Endless.record_weekly("2026-W%02d" % w, w * 10, w, 100, true)
	var bd: Array = Endless.st().weekly.board
	ok(bd.size() == 8, "board keeps eight weeks (%d)" % bd.size())
	ok(str(bd[0].week) == "2026-W50" and int(bd[0].score) == 900, "newest week first, its best score")
	var sorted_ok := true
	for i in bd.size() - 1: if str(bd[i].week) < str(bd[i + 1].week): sorted_ok = false
	ok(sorted_ok, "board sorted newest first")

# ------------------------------------------------------------------ migration
func _t_migration() -> void:
	print("old save migration")
	var old = {"version": 1, "char": {"class": "judge", "name": "Old", "level": 12.0, "xp": 0.0, "points": 1.0, "respecs": 0.0, "hardcore": false,
		"alloc": [0.0], "equip": {}, "bag": [{"uid": "u1", "kind": "gear", "rarity": "unique", "unique": "u_ember_oath", "name": "Ember Oath"},
		{"uid": "u2", "kind": "verse", "id": "v_fork", "name": "Verse", "rarity": "magic"}], "known": [], "slots": ["", "", "", "", ""], "sup": {},
		"flask": {}, "secured": [], "kills": 0.0, "unspent_stats": 0.0},
		"stash": [], "mats": {"timber": 1.0, "iron": 2.0}, "silver": 10.0, "buildings": {"lodge": 1.0},
		"survivors": Data.survivors.keys(), "codex": [], "seals": [], "bosses": {"antlered_one": 2.0, "tally_keeper": 2.0}, "tier_max": 6.0, "cycle": 2.0, "road_seed": 99.0,
		"deaths": 3.0, "runs": 20.0, "meals": [], "graveyard": [], "ended": true, "total_kills": 1500.0, "intro_seen": true}
	Endless.toasts.clear()
	Game.profile = JSON.parse_string(JSON.stringify(old))   # as load_game reads it
	Game._normalise_ints()
	Game.ensure_siege()
	Quests.ensure(Game.profile)
	Kindred.ensure(Game.profile)
	Endless.ensure(Game.profile)
	var e = Game.profile.get("endless", {})
	ok(typeof(e) == TYPE_DICTIONARY and e.get("v", 0) == 1, "old save gets the endless table")
	ok(Endless.pending_picks() == 2 and Endless.curses().is_empty(), "two cleared cycles: two curse picks owed")
	ok(Endless.rank() == 2 and Game.ch().points == 3 and int(Game.ch().asc_pts) == 2, "rank II and its two points paid")
	ok(int(e.stats.extracts) == 17, "extractions estimated from runs - deaths (%d)" % int(e.stats.extracts))
	ok("u_ember_oath" in e.found.uniques and "v_fork" in e.found.verses, "owned finds go in the book")
	ok(int(e.slain.get("antlered_one", 0)) == 2 and int(e.seen.get("tally_keeper", 0)) == 2, "slain masters go in the book")
	for f in ["came_back", "antlered_one", "tally_keeper", "cycle1", "all_home", "kills1000"]: ok(Endless.has_feat(f), "migrated feat: %s" % f)
	ok(not Endless.has_feat("cycle3") and not Endless.has_feat("nohit"), "unearned feats stay unearned")
	ok(Endless.toasts.is_empty(), "migrated feats earn silently (no toast flood)")
	var again = JSON.stringify(Game.profile.endless)
	Endless.ensure(Game.profile)
	ok(JSON.stringify(Game.profile.endless) == again, "ensure is idempotent")
	# a saved game read back: floats restored to ints
	Game.profile = JSON.parse_string(JSON.stringify(Game.profile))
	Endless.ensure(Game.profile)
	ok(typeof(Game.profile.endless.stats.extracts) == TYPE_INT and typeof(Game.profile.endless.slain.antlered_one) == TYPE_INT, "counters are ints after a round trip")
	ok(Endless.rank() == 2 and Game.ch().points == 3, "no second payout after reload")

# ------------------------------------------------------------------ feats
func _earn(id: String, setup: Callable) -> void:
	ok(not Endless.has_feat(id), "feat %s not yet earned" % id)
	setup.call()
	Endless.check()
	ok(Endless.has_feat(id) and id in Endless.toasts, "feat %s earned with a toast" % id)

func _t_feats() -> void:
	print("feats")
	_fresh()
	ok(Endless.check().is_empty(), "a new profile has none")
	var e = Endless.st()
	var p = Game.profile
	_earn("came_back", func(): e.stats.extracts = 1)
	for bid in ["antlered_one", "moon_alpha", "pale_count", "maw_of_many", "keeper_of_site", "mother_of_stone", "orchardist", "millwife", "tally_keeper"]:
		_earn(bid, func(): p.bosses[bid] = 1)
	_earn("knocker", func(): p.siege["knocker"] = 1)
	for bi in ["pines", "crypt", "flesh", "site", "barrow", "orchard", "mill"]:
		_earn("t5_" + bi, func(): e.stats.t5[bi] = 1)
	_earn("kin5", func(): Kindred.add_xp("cook", 900))
	_earn("weekly", func(): e.stats.weekly_ok = 1)
	_earn("cycle1", func(): p.cycle = 1)
	_earn("cycle3", func(): p.cycle = 3)
	_earn("cycle5", func(): p.cycle = 5)
	_earn("nohit", func(): e.stats.nohit = 1)
	_earn("all_home", func():
		for sid in Data.survivors: if not (sid in p.survivors): p.survivors.append(sid))
	_earn("kills1000", func(): p.total_kills = 1000)
	_earn("tallyman", func(): e.stats.tallyman = 1)
	_earn("uniques10", func():
		var r = RandomNumberGenerator.new(); r.seed = 3
		var n := 0
		for uid in Data.items.uniques:
			if n >= 10: break
			Game.add_item(Items.make_unique(uid, 20, r), false); n += 1)
	_earn("codex30", func():
		for i in 30: p.codex.append(Data.codex_order[i]))
	_earn("counted", func(): e.stats.counted = 1)
	ok(Endless.feat_count() == 30, "all thirty earned (%d)" % Endless.feat_count())
	ok(Endless.check().is_empty(), "nothing earned twice")
	Endless.toasts.clear()

# ------------------------------------------------------------------ curse effects on a real road
func _road(biome: String = "pines", tier: int = 2) -> Dictionary:
	var r = Game.gen_roads()[0].duplicate(true)
	r.biome = biome; r.tier = tier; r.mods = []; r.seed = 4242
	return r

func _build(curses: Array) -> Dictionary:
	_fresh()
	Game.profile.endless.curses = curses.duplicate()
	main.go_run(_road())
	await get_tree().process_frame
	await get_tree().process_frame
	var d: Dungeon = Game.world
	var info = {"dread_rate": float(Game.run.get("dread_rate", 1.0)), "edmg": float(Game.run.get("edmg", 1.0)), "espeed": float(Game.run.get("espeed", 0.0)),
		"dread": float(Game.run.dread), "fog": d.base_fog, "dim": d.player.lantern_dim, "max_hp": d.player.max_hp, "regen": d.player.stats.val("regen.life"),
		"res": d.player.stats.val("res.fire"), "boss_hp": d.boss.max_hp if d.boss else 0.0, "loot": float(Game.run.loot_bonus),
		"enemies": get_tree().get_nodes_in_group("enemies").size(), "curses": Game.run.get("curses", [])}
	return info

func _t_curse_effects() -> void:
	print("curse effects")
	var base = await _build([])
	_end_road()
	await get_tree().process_frame
	var all: Array = ["fog_teeth", "long_night", "thin_wick", "heavy_hand", "hurried_dead", "full_pews", "unquiet", "salt_wound", "keepers_due", "bitter_cup"]
	var cur = await _build(all)
	ok(cur.curses.size() == all.size(), "the road knows its curses")
	ok(absf(cur.dread_rate - base.dread_rate * 1.25) < 0.001, "The Fog Grows Teeth: dread +25%")
	ok(cur.fog > base.fog * 1.15, "The Fog Grows Teeth: thicker fog")
	ok(cur.regen <= 0.001 and base.regen > 0.1, "The Long Night: no life regeneration (%.2f -> %.2f)" % [base.regen, cur.regen])
	ok(absf(cur.dim - base.dim * 0.8) < 0.001, "A Thinner Wick: lantern 80%")
	ok(absf(cur.edmg - (base.edmg + 0.15)) < 0.001, "The Heavy Hand: +15% enemy damage")
	ok(absf(cur.espeed - (base.espeed + 0.10)) < 0.001, "The Hurried Dead: +10% enemy speed")
	ok(cur.dread >= 25.0, "The Unquiet Grave: dread starts at 25")
	ok(absf(cur.max_hp - base.max_hp * 0.88) < 1.0, "Salt in the Wound: -12%% life (%d -> %d)" % [base.max_hp, cur.max_hp])
	ok(absf(cur.res - (base.res - 12.0)) < 0.01, "The Bitter Cup: -12 resistances")
	ok(base.boss_hp > 0 and absf(cur.boss_hp - base.boss_hp * 1.25) < 1.0, "The Keeper's Due: master +25% life")
	ok(cur.enemies > base.enemies, "Every Pew Full: more of the dead (%d -> %d)" % [base.enemies, cur.enemies])
	ok(absf(cur.loot - base.loot - 0.1 * all.size()) < 0.001, "+10% loot rarity per curse")
	ok(absf(Endless.pack_mult(Game.world.road) - 1.25) < 0.001, "pack multiplier")
	Game.profile.endless.curses.append("crowned")
	ok(absf(Endless.elite_mult(Game.world.road) - 1.5) < 0.001 and Game.world._elite_mult() >= 1.5, "Crowns for the Wicked: elites x1.5")
	# silver: booked at extraction with +10% per curse in force
	Game.run.silver = 100
	var n_cur: int = Endless.road_curses(Game.world.road).size()
	Game.world._finish(true)
	await get_tree().process_frame
	ok(Game.profile.silver == 60 + int(100 * (1.0 + 0.1 * n_cur)), "silver +10%% per curse at extraction (%d)" % Game.profile.silver)
	_close_summary()
	# the weekly road's own curse applies on top of yours
	_fresh()
	Game.profile.tier_max = 3
	var wr = Endless.weekly_road("2026-W52")
	wr.wcurse = "heavy_hand"
	main.go_run(wr)
	await get_tree().process_frame
	ok("heavy_hand" in Game.run.get("curses", []) and absf(float(Game.run.edmg) - (1.0 + 0.15 + _mod_dmg(wr))) < 0.001, "a Tallied Road's curse is in force")
	Game.run.kills = 7
	Game.world.elapsed = 100.0
	Game.world._finish(false)
	await get_tree().process_frame
	ok(Endless.weekly_best("2026-W52") == 70, "a fallen Tallied Road still scores its kills (%d)" % Endless.weekly_best("2026-W52"))
	_close_summary()

func _mod_dmg(r: Dictionary) -> float:
	var v := 0.0
	for m in r.mods: v += float(Data.mods.road[m].get("dmg", 0.0))
	return v

func _end_road() -> void:
	if Game.world is Dungeon: Game.world._finish(false)
	_close_summary()

func _close_summary() -> void:
	if main.title_root: main.title_root.queue_free(); main.title_root = null

# ------------------------------------------------------------------ what the dungeon tallies
func _t_road_tallies() -> void:
	print("road tallies")
	_fresh()
	main.go_run(_road("pines", 5))
	await get_tree().process_frame
	await get_tree().process_frame
	var d: Dungeon = Game.world
	var p: Player = Game.player
	p.invuln = 999.0
	# seen: walk up to a pack
	var en: Enemy = null
	for x in get_tree().get_nodes_in_group("enemies"):
		if x is Enemy and not (x is Boss) and x.alive: en = x; break
	if en:
		p.global_position = en.global_position + Vector3(4, 0, 0)
		await _wait(1.0)
		ok(int(Endless.st().seen.get(en.cid, 0)) >= 1, "a creature you came near is seen (%s)" % en.cid)
		var before = int(Endless.st().slain.get(en.cid, 0))
		d.on_enemy_killed(en)
		ok(int(Endless.st().slain.get(en.cid, 0)) == before + 1, "slain tally")
	# the master, untouched
	var b: Boss = d.boss
	p.global_position = b.global_position + Vector3(6, 0, 0)
	b.activate()
	await _wait(0.5)
	p.hp = p.max_hp
	await _wait(0.3)
	Game.run.boss_hit = false
	d.on_boss_killed(b)
	ok(Game.run.get("nohit_ok", false) and Endless.has_feat("nohit"), "no blow taken: Not a Scratch")
	ok(Endless.has_feat(b.bid) and int(Endless.st().slain.get(b.bid, 0)) == 1, "the master's feat and tally")
	# extraction at tier 5 with the boss dead
	d.hunter_spawned = true; Game.run.hunter = true
	Endless.earned_log.clear()
	d._finish(true)
	await get_tree().process_frame
	ok(int(Endless.st().stats.extracts) == 1 and Endless.has_feat("came_back"), "extraction counted")
	ok(Endless.has_feat("t5_pines"), "tier 5 pines cleared")
	ok(Endless.has_feat("counted"), "came home with the Tallyman hunting")
	_close_summary()
	# a blow in the boss fight spoils the no-hit
	_fresh()
	main.go_run(_road("pines", 1))
	await get_tree().process_frame
	d = Game.world; p = Game.player
	b = d.boss
	b.activate()
	await _wait(0.1)
	p.hp -= 20.0
	await _wait(0.1)
	d.on_boss_killed(b)
	ok(Game.run.get("boss_hit", false) and not Endless.has_feat("nohit"), "a blow taken: no feat")
	d._finish(false)
	await get_tree().process_frame
	_close_summary()

# ------------------------------------------------------------------ UI smoke
func _t_ui() -> void:
	print("ui")
	_fresh()
	Game.profile.tier_max = 3
	Game.profile.cycle = 1
	for sid in Data.survivors: Game.rescue(sid)
	main.go_refuge()
	await get_tree().process_frame
	main._close_panel()
	main.open_roads()
	await get_tree().process_frame
	ok(main.panel != null and _find_button(main.panel, "Take this curse") != null, "a new cycle: the milepost asks for a curse first")
	var bt = _find_button(main.panel, "Take this curse")
	if bt: bt.pressed.emit()
	await get_tree().process_frame
	ok(Endless.curses().size() == 1, "picked through the card")
	ok(main.panel != null and _find_button(main.panel, "Walk it") != null, "then the milepost opens, with the Tallied Road card")
	var bd = _find_button(main.panel, "Board")
	if bd: bd.pressed.emit()
	await get_tree().process_frame
	ok(main.panel != null, "the board opens")
	main._close_panel()
	for pg in CollectionUi.PAGES:
		CollectionUi.open(main, pg[0])
		await get_tree().process_frame
		ok(main.panel != null and CollectionUi.page == pg[0], "book page %s" % pg[0])
		main._close_panel()
	main.open_codex()
	await get_tree().process_frame
	ok(main.panel != null, "J opens the book")
	main._close_panel()
	Endless.toasts.clear()
	if main.hud: main.hud._feat_t = 0.0
	Endless.toasts.append("came_back")
	await _wait(0.2)
	ok(main.hud != null and main.hud._feat_id == "came_back" and main.hud._feat_t > 0.0, "the HUD shows a feat toast")
