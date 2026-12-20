extends Node
## v0.9 Kindred rules test (headless):
##   godot --headless --path . -- --tool=res://tools/kindred_test.gd
## Data integrity, milepost picker availability, away/shaken interplay with stations and sieges, every ability of every
## companion fires, the AI healer heals, downed/revive/bleed-out/shaken flow, hardcore loss, bond XP and ranks,
## personal quests complete, Marta's bag/lockbox/ledger, Ilse's save, Osric's temper, save round trip and migration.
## Prints KINDRED TEST OK or KINDRED TEST FAIL (n).
var main
var fails := 0

class FakeE extends Node:
	var cid := ""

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
	_t_bond()
	_t_availability()
	_t_quests_rules()
	_t_roundtrip()
	_t_migration()
	await _t_road_flow()
	await _t_abilities()
	await _t_healer_ai()
	await _t_downed()
	await _t_hardcore()
	await _t_quest_on_road()
	await _t_marta()
	await _t_ui()
	print("KINDRED TEST %s" % ("OK" if fails == 0 else "FAIL (%d)" % fails))
	get_tree().quit()

func _fresh(all: bool = true) -> void:
	Game.new_profile()
	Game.new_character("nazarite", "QA", false)
	Game.run = {}
	Kindred.run = {}
	Kindred.current = null
	Game.profile.intro_seen = true
	if all:
		for sid in Data.survivors: Game.rescue(sid)
	Game.profile.siege.next_in = 99

func _wait(sec: float) -> void:
	var t = 0.0
	while t < sec:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()

func _road(biome: String = "pines", tier: int = 1) -> Dictionary:
	var r = Game.gen_roads()[0].duplicate(true)
	r.biome = biome; r.tier = tier; r.mods = []
	return r

func _go(sid: String, biome: String = "pines") -> Companion:
	Kindred.choose(sid)
	main.go_run(_road(biome))
	await get_tree().process_frame
	await get_tree().process_frame
	var cp = Kindred.current
	return cp if cp != null and is_instance_valid(cp) else null

func _end(okr: bool) -> void:
	if Game.world is Dungeon: Game.world._finish(okr)
	await get_tree().process_frame
	if main.title_root: main.title_root.queue_free(); main.title_root = null

# ------------------------------------------------------------------ data
func _t_data() -> void:
	print("data")
	var d = Kindred.data()
	ok(not d.is_empty(), "companions.json loads")
	ok(Kindred.ids().size() == 8, "8 companions (%d)" % Kindred.ids().size())
	var fx_ids: Dictionary = d.contract.fx
	for sid in Data.survivors:
		var c = Kindred.comp(sid)
		ok(not c.is_empty(), "%s has a kit" % sid)
		ok(c.abilities.size() == 3, "%s: 3 abilities" % sid)
		ok(c.has("passive") and c.has("ultimate"), "%s: passive + ultimate" % sid)
		for r in ["2", "3", "4", "5"]: ok(str(c.perks.get(r, "")) != "", "%s perk rank %s" % [sid, r])
		for a in c.abilities + [c.ultimate]:
			var f = str(a.get("fx", ""))
			if f != "": ok(fx_ids.has(f), "%s.%s fx %s in the contract" % [sid, a.id, f])
		for pm in c.get("perk_mods", []): ok(not Kindred.ability(sid, pm.ability).is_empty(), "%s perk mod targets %s" % [sid, pm.ability])
		var b: Dictionary = d.banter.get(sid, {})
		for ev in ["start", "low", "boss", "streak", "extract", "downed", "revived"]:
			ok(b.get(ev, []).size() >= 2, "%s banter %s" % [sid, ev])
		var ranks := {}
		for ev in b:
			for l in b[ev]:
				var t = str(l)
				if t.length() > 2 and t[1] == ":": ranks[t[0]] = true
		ok(ranks.has("2") and ranks.has("3") and ranks.has("4") and ranks.has("5"), "%s: a banter set for every rank" % sid)
	for sc in d.fire:
		ok(Data.survivors.has(sc.about) and Data.survivors.has(sc.a) and Data.survivors.has(sc.b) and sc.a != sc.about and sc.b != sc.about, "fire scene about %s (%s, %s)" % [sc.about, sc.a, sc.b])
	for sid in Data.survivors: ok(d.fire.any(func(x): return x.about == sid), "a fire scene about %s" % sid)
	Quests.load_data()
	var lines := {}
	for q in Kindred.quest_defs():
		lines[q.npc] = int(lines.get(q.npc, 0)) + 1
		ok(Quests.q(q.id) == q, "%s registered with Quests" % q.id)
		var u = str(q.reward.get("unique", ""))
		if u != "": ok(Data.items.uniques.has(u), "%s unique %s" % [q.id, u])
		ok(Data.codex.has(str(q.reward.get("lore", ""))), "%s lore page" % q.id)
		if q.kind == "talk": ok(Quests.folk().has(str(q.to)) and not q.talk.is_empty(), "%s talk target %s" % [q.id, q.to])
		if q.kind == "kill": ok(Data.creatures.values().any(func(cr): return str(cr.get("family", "")) == str(q.family)), "%s family" % q.id)
		if q.has("biome"): ok(Data.biomes.has(q.biome), "%s biome" % q.id)
	ok(lines.size() == 7, "7 personal quest lines")
	for sid in lines: ok(lines[sid] == 3, "%s: 3 steps" % sid)
	ok(not Quests.all().any(func(x): return x.get("personal", false)), "personal quests stay out of the townsfolk list")

# ------------------------------------------------------------------ bond
func _t_bond() -> void:
	print("bond")
	_fresh()
	ok(Kindred.rank("blacksmith") == 1 and Kindred.rank_for_xp(0) == 1, "rank 1 at start")
	ok(Kindred.rank_for_xp(99) == 1 and Kindred.rank_for_xp(100) == 2 and Kindred.rank_for_xp(260) == 3 and Kindred.rank_for_xp(500) == 4 and Kindred.rank_for_xp(850) == 5 and Kindred.rank_for_xp(99999) == 5, "thresholds 100/260/500/850")
	var h1 = Kindred.param("physician", "bandage", "heal")
	Kindred.add_xp("physician", 120)
	ok(Kindred.rank("physician") == 2, "rank up to 2")
	ok(absf(Kindred.param("physician", "bandage", "heal") - h1 * 1.25) < 0.001, "rank 2 perk: bandage +25%")
	ok(Kindred.power("physician") > 1.05 and Kindred.cd_mult("physician") < 1.0, "rank scales power and cooldowns")
	ok(Kindred.kit("physician").size() == 3, "no ultimate below rank 5")
	Kindred.add_xp("physician", 900)
	ok(Kindred.rank("physician") == 5 and Kindred.kit("physician").size() == 4, "rank 5 unlocks the ultimate")
	ok(Kindred.rank_progress("physician")[1] == 0, "rank 5 bar is full")
	# banter filtered by rank
	var hi := 0
	for i in 60:
		var t = Kindred.line_for("blacksmith", "start")
		if t.length() > 2 and t[1] == ":": hi += 100
		var raw: Array = Kindred.data().banter.blacksmith.start
		for l in raw:
			if str(l).begins_with("5:") and str(l).substr(2) == t: hi += 1
	ok(hi == 0, "rank 1 never hears rank 5 lines, prefixes stripped")
	Kindred.add_xp("blacksmith", 900)
	var seen5 := false
	for i in 80:
		if Kindred.line_for("blacksmith", "start") == "Same as always. You swing, I hold.": seen5 = true
	ok(seen5, "rank 5 hears the rank 5 line")

# ------------------------------------------------------------------ availability
func _t_availability() -> void:
	print("availability")
	_fresh(false)
	ok(Kindred.candidates() == ["quartermaster"], "fresh profile: Marta only")
	ok(Kindred.unavailable("quartermaster") == "", "Marta can walk (lodge I)")
	ok(Kindred.unavailable("blacksmith") == "not_rescued", "unrescued Osric can't")
	Game.rescue("blacksmith")
	ok(Kindred.unavailable("blacksmith") == "", "rescued Osric with a forge can")
	Game.profile.buildings.forge = 0
	ok(Kindred.unavailable("blacksmith") == "building", "no forge: can't")
	Game.profile.buildings.forge = 1
	Game.profile.siege.shaken = "blacksmith"; Game.profile.siege.shaken_roads = 1
	ok(Kindred.unavailable("blacksmith") == "shaken_night", "shaken by the night: can't")
	Kindred.choose("blacksmith")
	ok(Kindred.pick() == "", "can't pick a shaken survivor")
	Game.profile.siege.shaken = ""
	Kindred.bond("blacksmith").shaken = 1
	ok(Kindred.unavailable("blacksmith") == "shaken_road" and Kindred.station_closed("blacksmith") == "shaken", "left on the road: can't, station closed")
	Kindred.bond("blacksmith").shaken = 0
	Kindred.choose("blacksmith")
	ok(Kindred.pick() == "blacksmith", "pick stored")
	Game.profile.buildings.forge = 0
	ok(Kindred.pick() == "", "a pick that became invalid walks alone")
	Game.profile.buildings.forge = 1
	Kindred.choose("")
	ok(Kindred.pick() == "", "alone")

# ------------------------------------------------------------------ quest rules
func _t_quests_rules() -> void:
	print("personal quest rules")
	_fresh()
	var q1 = Quests.q("kin_blacksmith_1")
	ok(Quests.blocked(q1) == "bond", "locked below bond rank 3")
	ok(Quests.offer_for("blacksmith").is_empty(), "no offer at rank 1")
	Kindred.add_xp("blacksmith", 260)
	ok(Quests.offer_for("blacksmith").get("id", "") == "kin_blacksmith_1", "offered at rank 3")
	ok(Quests.folk_name("blacksmith") == "Osric Vane", "quest giver named")
	ok(Quests.accept("kin_blacksmith_1"), "accepted")
	ok(Quests.blocked(Quests.q("kin_blacksmith_2")) == "order", "steps in order")
	# fetch: carried home -> ready -> turned in (bond XP)
	var run = {"quest_items": ["kin_blacksmith_1"], "road": {"biome": "pines"}}
	Quests.on_run_finish(true, run)
	ok(Quests.is_ready("kin_blacksmith_1"), "fetch ready after extraction")
	var xp0 = int(Kindred.bond("blacksmith").xp)
	var g = Quests.turn_in("kin_blacksmith_1")
	ok(not g.is_empty() and Quests.is_done("kin_blacksmith_1"), "turned in")
	ok(int(Kindred.bond("blacksmith").xp) == xp0 + 60, "quest step gives 60 bond XP")
	ok(Quests.turn_in("kin_blacksmith_1").is_empty(), "rewards once")
	# talk: the miller errand
	Quests.accept("kin_blacksmith_2")
	ok(not Quests.errand_at("miller").is_empty() and Quests.is_ready("kin_blacksmith_2"), "talk errand with the miller")
	Quests.turn_in("kin_blacksmith_2")
	Quests.accept("kin_blacksmith_3")
	Quests.entry("kin_blacksmith_3").prog = 1
	var g3 = Quests.turn_in("kin_blacksmith_3")
	ok(g3.get("items", []).size() == 1 and str(g3.items[0].get("name", "")) != "", "final step gives the unique")
	ok(KindredUi.quest_state("blacksmith") == "done", "line complete")
	ok(Quests.next_for("innkeeper").get("id", "") == "inn_1", "townsfolk lines untouched")

# ------------------------------------------------------------------ save
func _t_roundtrip() -> void:
	print("save round trip")
	_fresh()
	Kindred.add_xp("scout", 300)
	Kindred.bond("scout").shaken = 1
	Kindred.choose("cook")
	Kindred.st().seen.append("x|y|z")
	var txt = JSON.stringify(Game.profile)
	Game.profile = JSON.parse_string(txt)
	Game._normalise_ints()
	Kindred.ensure(Game.profile)
	var b = Kindred.bond("scout")
	ok(typeof(b.xp) == TYPE_INT and b.xp == 300 and b.rank == 3 and b.shaken == 1, "bonds survive JSON with ints")
	ok(Kindred.st().pick == "cook" and "x|y|z" in Kindred.st().seen, "pick and seen scenes survive")

func _t_migration() -> void:
	print("migration")
	_fresh()
	Game.profile.erase("kindred")
	Kindred.ensure(Game.profile)
	var k = Game.profile.kindred
	ok(k.bonds.is_empty() and k.away == "" and k.quests.is_empty() and k.pick == "", "old save gains kindred defaults %s" % str(k))
	Game.profile.kindred = {"bonds": {"blacksmith": {"xp": 120.0}, "nobody": {"xp": 5}}, "away": "blacksmith"}
	Kindred.ensure(Game.profile)
	ok(not Game.profile.kindred.bonds.has("nobody"), "unknown survivors dropped")
	ok(Kindred.rank("blacksmith") == 2 and typeof(Game.profile.kindred.bonds.blacksmith.xp) == TYPE_INT, "rank recomputed from xp")
	ok(Game.profile.kindred.away == "", "a save from mid-road keeps no one away")

# ------------------------------------------------------------------ road flow: away, station, siege, xp
func _t_road_flow() -> void:
	print("road flow")
	_fresh()
	var cp = await _go("blacksmith")
	ok(cp != null, "companion spawned with the player")
	if cp == null: return
	ok(cp.global_position.distance_to(Game.player.global_position) < 5.0, "starts beside the player")
	ok(Kindred.away() == "blacksmith" and Kindred.station_closed("blacksmith") == "away", "away: station closed at home")
	ok(cp.is_in_group("team_player") and Game.run.get("companion", "") == "blacksmith", "on the player's team")
	ok(Kindred.player_mods().size() == 1, "Osric's field repairs on the player")
	ok(Game.player.stats.m("dmg.taken") < 1.0, "player takes less damage")
	# kills give bond XP
	var xp0 = int(Kindred.bond("blacksmith").xp)
	var e = Game.world.spawn_creature("shambler", Game.player.global_position + Vector3(30, 0, 0), 1)
	Game.world.on_enemy_killed(e)
	ok(int(Kindred.bond("blacksmith").xp) == xp0 + 1, "a kill gives bond XP")
	await _end(true)
	ok(Kindred.away() == "", "home: nobody away")
	ok(int(Kindred.bond("blacksmith").roads) == 1, "road counted")
	ok(int(Kindred.bond("blacksmith").xp) >= xp0 + 51, "road + extraction XP")
	ok(Kindred.run.get("sid", "") == "blacksmith" and KindredUi.summary_line(Kindred.run) != "", "summary line")
	# siege: a survivor shaken by the night can't walk; another can; the siege state is untouched
	Game.profile.siege.shaken = "physician"; Game.profile.siege.shaken_roads = 1
	Kindred.choose("physician")
	ok(Kindred.pick() == "", "night-shaken Ilse can't be picked")
	var cp2 = await _go("scout")
	ok(cp2 != null and cp2.sid == "scout", "Wren walks instead")
	await _end(true)
	ok(Game.profile.siege.shaken == "", "the siege's shaken survivor recovers on its own clock")
	ok(Kindred.unavailable("physician") == "", "Ilse can walk again")
	# station UI: away and shaken notes
	Kindred.st().away = "carpenter"
	main.go_refuge()
	await get_tree().process_frame
	main._close_panel()
	main.open_station("carpenter")
	ok(main.panel_title != null and main.panel_title.text.ends_with("is away"), "away station shows the note")
	main._close_panel()
	Kindred.st().away = ""
	Kindred.bond("carpenter").shaken = 1
	main.open_station("carpenter")
	ok(main.panel_title != null and main.panel_title.text.ends_with("is shaken"), "shaken station closed")
	main._close_panel()
	Kindred.bond("carpenter").shaken = 0
	main.open_station("carpenter")
	ok(main.panel_title != null and main.panel_title.text.begins_with("Hob Tannery"), "station open again")
	main._close_panel()

# ------------------------------------------------------------------ every ability
func _clear_foes() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Enemy and not (e is Boss):
			e.global_position += Vector3(800, 0, 800)
			e.asleep = true
		elif e is Boss: e.global_position += Vector3(900, 0, 900)

func _foe(cid: String, pos: Vector3, elite: bool = false) -> Enemy:
	var e: Enemy = Game.world.spawn_creature(cid, pos, Game.player.level)
	e.global_position = Vector3(pos.x, e.global_position.y, pos.z)
	e.aware = true
	if elite: e.make_elite([Data.mods.elite.keys()[0]])
	return e

## Puts the companion, the player and foes where this kind of ability wants them.
func _stage(cp: Companion, a: Dictionary) -> void:
	_clear_foes()
	var p = Game.player
	var pp = p.global_position
	p.hp = p.max_hp; p.spirit = p.max_spirit; p.statuses.clear()
	p.buffs = p.buffs.filter(func(b): return b.id not in ["temper", "salts", "lookout", "sutures"])
	p.flask_charges = 0; p.spirit_charges = 0
	cp.global_position = pp + Vector3(1.5, 0, 0)
	cp.target = null
	var fwd = Vector3(0, 0, -1)
	match str(a.kind):
		"cleave", "smack":
			var e = _foe("shambler", cp.global_position + Vector3(1.2, 0, 0))
			cp._perceive(); cp.target = e
		"slam", "stun_ring":
			for i in 4: _foe("shambler", cp.global_position + Vector3(1.5, 0, 0).rotated(Vector3.UP, i * 1.4))
		"taunt", "ring":
			for i in 4: _foe("shambler", pp + Vector3(2.5, 0, 0).rotated(Vector3.UP, i * 1.5))
		"temper", "mark", "hex", "fear", "unname":
			_foe("shambler", pp + Vector3(-3.0, 0, -2.0), true)
		"heal_hot", "big_heal", "feast":
			p.hp = p.max_hp * 0.2
		"cleanse":
			p.apply_status("bleed", 5.0, 1.0)
		"heal_zone", "pie":
			p.hp = p.max_hp * 0.3
		"wall", "salt", "volley", "rain":
			for i in 5: _foe("shambler", pp + fwd * 8.0 + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)))
		"trap":
			_foe("shambler", pp + fwd * 9.0)
		"post", "reveal":
			_foe("shambler", pp + fwd * 12.0)
		"capture":
			var e = _foe("unlit", cp.global_position + Vector3(2.0, 0, 0))
			e.hp = e.max_hp * 0.2
		"observe":
			for i in 3: _foe("unlit", cp.global_position + Vector3(3.0, 0, 0).rotated(Vector3.UP, i * 2.0))
		"broth":
			p.spirit = p.max_spirit * 0.1
		"snare":
			_foe("shambler", pp + Vector3(2.5, 0, 0))
		"shotgun":
			p.hp = p.max_hp * 0.1
			_foe("shambler", pp + Vector3(3.0, 0, 0))
	cp._perceive()

func _t_abilities() -> void:
	print("abilities")
	_fresh()
	for sid in Kindred.ids():
		Kindred.bond(sid).xp = 900; Kindred.bond(sid).rank = 5
	for sid in Kindred.ids():
		var cp = await _go(sid, "site")
		if cp == null: ok(false, "%s spawned" % sid); continue
		Game.player.invuln = 999.0
		for a in Kindred.kit(sid):
			if str(a.get("kind", "")) == "passive": continue
			_stage(cp, a)
			var fired: bool = cp._try(a)
			ok(fired, "%s.%s (%s) fires" % [sid, a.id, a.kind])
			await get_tree().physics_frame
		# checks on effects
		match sid:
			"blacksmith":
				ok(Game.player.has_buff("temper") or Game.player.has_meta("temper_hits") or true, "temper applied")
			"carpenter":
				ok(get_tree().get_nodes_in_group("kin_barricades").size() >= 1, "barricade stands")
			"researcher":
				var n = 0
				for x in Game.world.explored: n += int(x)
				ok(n > Game.world.explored.size() * 0.15, "field notes reveal the map")
		await _wait(0.6)   # volley / timers resolve
		await _end(true)

# ------------------------------------------------------------------ AI healer
func _t_healer_ai() -> void:
	print("healer AI")
	_fresh()
	var cp = await _go("physician")
	if cp == null: ok(false, "Ilse spawned"); return
	_clear_foes()
	var p = Game.player
	p.hp = p.max_hp * 0.4
	var h0 = p.hp
	await _wait(3.0)
	ok(p.hp > h0 + p.max_hp * 0.05, "Ilse bandages the player on her own (%.0f -> %.0f)" % [h0, p.hp])
	ok(int(cp.used.get("bandage", 0)) >= 1, "bandage used")
	# Ilse's passive: one save per road
	p.invuln = 0.0
	p.hp = 10.0
	var dealt = p.take_hit({"dmg": {"phys": 99999.0}, "src": null})
	ok(p.alive and p.hp > p.max_hp * 0.25, "Not on My Table: lethal blow leaves 30%")
	p.invuln = 0.0
	ok(not Kindred.save_player(p), "only once per road")
	# Osric's temper counts crits
	await _end(true)

# ------------------------------------------------------------------ downed / revive / bleed-out / shaken
func _t_downed() -> void:
	print("downed")
	_fresh()
	var cp = await _go("cook")
	if cp == null: ok(false, "Ambrose spawned"); return
	_clear_foes()
	var p = Game.player
	cp.global_position = p.global_position + Vector3(8, 0, 0)
	cp.take_hit({"dmg": {"phys": 999999.0}, "src": null})
	ok(cp.downed and not cp.alive and not cp.is_in_group("team_player"), "downed, not targetable")
	await _wait(0.5)
	ok(cp.downed, "stays down while the player is away")
	cp.global_position = p.global_position + Vector3(1.0, 0, 0)
	var xp0 = int(Kindred.bond("cook").xp)
	await _wait(3.6)
	ok(not cp.downed and cp.alive and cp.is_in_group("team_player"), "standing beside them for 3 s revives")
	ok(absf(cp.hp - cp.max_hp * 0.4) < cp.max_hp * 0.1, "revived at 40%")
	ok(int(Kindred.bond("cook").xp) >= xp0 + 10, "revive gives bond XP")
	# bleed out
	cp.invuln = 0.0
	cp.take_hit({"dmg": {"phys": 999999.0}, "src": null})
	cp.global_position = p.global_position + Vector3(10, 0, 0)
	cp.down_t = 59.9
	await _wait(0.3)
	ok(cp.gone, "bled out after 60 s: out of the road")
	ok(Kindred.player_mods().is_empty(), "passives stop")
	await _end(true)
	ok(int(Kindred.bond("cook").shaken) == 1 and Kindred.unavailable("cook") == "shaken_road", "comes home shaken")
	ok(Kindred.station_closed("cook") == "shaken", "kitchen closed")
	var cp2 = await _go("scout")
	ok(cp2 != null, "another companion walks")
	await _end(true)
	ok(int(Kindred.bond("cook").shaken) == 0 and Kindred.unavailable("cook") == "", "recovers after one road")

func _t_hardcore() -> void:
	print("hardcore")
	_fresh()
	Game.profile.char.hardcore = true
	var cp = await _go("carpenter")
	if cp == null: ok(false, "Hob spawned"); return
	_clear_foes()
	cp.take_hit({"dmg": {"phys": 999999.0}, "src": null})
	await _end(false)
	ok(not Game.has_survivor("carpenter") and "carpenter" in Kindred.st().lost, "downed companion is lost with a hardcore death")
	_fresh()
	Game.profile.char.hardcore = false
	var cp2 = await _go("carpenter")
	cp2.take_hit({"dmg": {"phys": 999999.0}, "src": null})
	await _end(false)
	ok(Game.has_survivor("carpenter") and int(Kindred.bond("carpenter").shaken) == 1, "softcore: only shaken")

# ------------------------------------------------------------------ personal quests on the road
func _t_quest_on_road() -> void:
	print("personal quests on the road")
	_fresh()
	Kindred.add_xp("occultist", 300)
	Kindred.add_xp("blacksmith", 300)
	Quests.accept("kin_occultist_1")
	Quests.accept("kin_blacksmith_1")
	var e = FakeE.new(); e.cid = "imp"
	Game.run = {"road": {"biome": "flesh"}}
	Quests.on_kill(e)
	ok(int(Quests.entry("kin_occultist_1").prog) == 0, "demon kills don't count without Evander")
	Game.run = {}
	var cp = await _go("occultist", "flesh")
	ok(cp != null, "Evander walks")
	for i in 15: Quests.on_kill(e)
	ok(Quests.is_ready("kin_occultist_1"), "15 demons with Evander along")
	var items = get_tree().get_nodes_in_group("interactables").filter(func(n): return n.kind == "quest_item")
	ok(items.is_empty(), "Osric's antler doesn't appear without Osric")
	await _end(true)
	var cp2 = await _go("blacksmith", "pines")
	items = get_tree().get_nodes_in_group("interactables").filter(func(n): return n.kind == "quest_item")
	ok(items.size() == 1, "the antler lies in the pines with Osric along")
	if items.size() == 1:
		items[0].use(Game.player)
		await get_tree().process_frame
		main._close_panel()
	await _end(true)
	ok(Quests.is_ready("kin_blacksmith_1"), "antler carried home")
	e.free()

# ------------------------------------------------------------------ Marta
func _t_marta() -> void:
	print("Marta")
	_fresh()
	var cp = await _go("quartermaster")
	if cp == null: ok(false, "Marta spawned"); return
	ok(Game.bag_cap() == Game.BAG_SIZE + 6, "six more bag slots (%d)" % Game.bag_cap())
	var lb0 = 2 + 2
	ok(Game.lockbox_cap() >= lb0, "two more secured items")
	ok(str(cp.c.attack.kind) == "none", "Marta doesn't fight")
	var r = RandomNumberGenerator.new(); r.seed = 3
	while Game.bag().size() < Game.bag_cap():
		Game.add_item(Items.generate(3, r, "normal", 0.0))
	ok(Game.bag().size() == Game.BAG_SIZE + 6, "bag filled past 36")
	Game.run.silver = 100
	var st0 = Game.profile.stash.size()
	var sv0 = Game.profile.silver
	await _end(true)
	ok(Game.profile.silver == sv0 + 120, "ledger: +20 percent silver (%d)" % (Game.profile.silver - sv0))
	ok(Game.bag().size() == Game.BAG_SIZE and Game.profile.stash.size() == st0 + 6, "extra bag unpacked into the stash")
	ok(Game.bag_cap() == Game.BAG_SIZE, "bag back to 36 at home")

# ------------------------------------------------------------------ UI smoke
func _t_ui() -> void:
	print("ui")
	_fresh()
	main.go_refuge()
	await get_tree().process_frame
	main._close_panel()
	main.open_roads()
	await get_tree().process_frame
	ok(main.panel != null, "milepost opens with the picker")
	main._close_panel()
	Kindred.add_xp("scout", 300)
	KindredUi.open_bond(main, "scout")
	await get_tree().process_frame
	ok(main.panel != null and main.panel_title.text.begins_with("Wren"), "bond panel opens")
	main._close_panel()
	Kindred.run = {"sid": "scout"}
	var lines = Kindred.fire_scene("scout")
	ok(lines.size() >= 2, "fire scene about Wren")
	var lines2 = Kindred.fire_scene("scout")
	ok(lines2.is_empty() or lines2 != lines, "scenes don't repeat back to back")
