extends Node
## v0.7 quest rules test (headless):
##   godot --headless --path . -- --tool=res://tools/quest_test.gd
## Every quest kind completes, rewards are granted once, bounties refresh every 7 roads deterministically by seed,
## save round trip, old-save migration, townsfolk talk -> offer card -> accept, dungeon spawns quest objectives.
## Prints QUEST TEST OK or QUEST TEST FAIL (n).
var main
var fails := 0

class FakeE extends Node:
	var cid := ""

class FakeSg extends RefCounted:
	var wards: Array = []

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
	_t_bounty_determinism()
	_t_kinds()
	_t_once()
	_t_roundtrip()
	_t_migration()
	await _t_talk_ui()
	await _t_dungeon()
	print("QUEST TEST %s" % ("OK" if fails == 0 else "FAIL (%d)" % fails))
	get_tree().quit()

func _fresh() -> void:
	Game.new_profile()
	Game.new_character("nazarite", "QA", false)
	Game.run = {}

func _fake_kill(cid: String) -> void:
	var e = FakeE.new(); e.cid = cid
	Quests.on_kill(e)
	e.free()

func _t_data() -> void:
	print("data")
	Quests.load_data()
	ok(Quests.all().size() >= 24, "24+ quests (%d)" % Quests.all().size())
	ok(Quests.folk().size() == 8, "8 townsfolk")
	var kinds := {}
	for d in Quests.all():
		kinds[d.kind] = true
		ok(Quests.folk().has(d.npc), "%s npc exists" % d.id)
		var u = str(d.reward.get("unique", ""))
		if u != "": ok(Data.items.uniques.has(u), "%s unique %s exists" % [d.id, u])
		var lo = str(d.reward.get("lore", ""))
		ok(lo != "" and Data.codex.has(lo), "%s lore page in codex" % d.id)
		if d.kind == "talk": ok(Quests.folk().has(str(d.to)) and not d.talk.is_empty(), "%s talk target" % d.id)
		if d.kind == "read":
			for pg in d.pages: ok(Data.codex.has(pg) and Data.codex[pg].kind == "quest_note", "%s page %s" % [d.id, pg])
		if d.kind == "kill" and d.has("family"):
			var any = false
			for cid in Data.creatures: if str(Data.creatures[cid].get("family", "")) == d.family: any = true
			ok(any, "%s family %s exists" % [d.id, d.family])
	for k in ["kill", "fetch", "reach", "talk", "siege", "read", "give"]: ok(kinds.has(k), "kind %s used" % k)
	for npc in Quests.folk():
		ok(Quests.line_of(npc).size() in [3, 4], "%s has a 3-4 quest line" % npc)
		ok(not Quests.intro_lines(npc).is_empty(), "%s has an intro" % npc)
	for lm in ["fountain", "clock", "chapel", "inn", "mill", "graveyard", "school", "gate"]:
		ok(not Quests.landmark(lm).is_empty() and Data.codex.has(Quests.landmark(lm).lore), "landmark %s" % lm)

func _t_bounty_determinism() -> void:
	print("bounties")
	_fresh()
	var b = Quests.st().bounties
	ok(b.list.size() == 3 and int(b.refresh_in) == 7, "fresh profile: 3 bounties, refresh in 7")
	var a1 = Quests.gen_bounties(12345, 3); var a2 = Quests.gen_bounties(12345, 3)
	ok(JSON.stringify(a1) == JSON.stringify(a2), "same seed -> same bounties")
	ok(JSON.stringify(a1) != JSON.stringify(Quests.gen_bounties(12346, 3)), "other seed -> other bounties")
	var kinds = a1.map(func(x): return x.kind)
	ok(kinds == ["elite", "clear", "dread"], "kinds elite/clear/dread")
	var before = JSON.stringify(b.list)
	for i in 6: Quests.tick_week()
	ok(JSON.stringify(b.list) == before and int(b.refresh_in) == 1, "no refresh before the 7th road")
	Quests.tick_week()
	ok(int(b.week) == 1 and int(b.refresh_in) == 7, "7th road -> week 1, refresh in 7")
	ok(JSON.stringify(b.list) == JSON.stringify(Quests.gen_bounties(Quests.bounty_seed(int(b.base), 1), int(Game.profile.tier_max))), "week list = gen(seed(base, week))")
	ok(JSON.stringify(b.list) != before, "list changed")
	# bounty completion paths
	var el = b.list[0]
	var e = FakeE.new(); e.cid = str(el.cid); e.set_meta("bounty", el.id)
	Game.run = {"road": {"biome": el.biome, "mods": []}}
	Quests.on_kill(e); e.free()
	ok(el.done, "named elite kill completes its bounty")
	var cl = b.list[1]; var dr = b.list[2]
	Quests.on_run_finish(true, {"road": {"biome": cl.biome if str(cl.biome) != "" else "pines", "mods": [cl.mod] if str(cl.mod) != "" else []}, "boss_dead": true, "dread": float(dr.dread) + 1.0, "elapsed": 300.0})
	ok(cl.done, "boss + extract completes the clear bounty")
	ok(dr.done, "extracting above the dread mark completes the dread bounty")
	var s0 = int(Game.profile.silver)
	var got = Quests.claim_bounty(el.id)
	ok(not got.is_empty() and int(Game.profile.silver) > s0, "claim grants silver")
	var s1 = int(Game.profile.silver)
	ok(Quests.claim_bounty(el.id).is_empty() and int(Game.profile.silver) == s1, "second claim grants nothing")
	Game.run = {}

func _turn(id: String) -> Dictionary:
	ok(Quests.is_ready(id), "%s ready" % id)
	return Quests.turn_in(id)

func _t_kinds() -> void:
	print("kinds")
	_fresh()
	Game.run = {"road": {"biome": "pines", "mods": []}}
	# kill (family)
	ok(Quests.accept("inn_1"), "accept inn_1")
	ok(not Quests.accept("inn_2"), "line order: inn_2 waits for inn_1")
	for i in 14: _fake_kill("shambler")
	ok(not Quests.is_ready("inn_1"), "14/15 not ready")
	_fake_kill("wendigo")
	ok(not Quests.is_ready("inn_1"), "other family does not count")
	_fake_kill("runner")
	ok(not _turn("inn_1").is_empty(), "kill quest turned in")
	# kill (creature)
	ok(Quests.accept("tam_1"), "accept tam_1")
	for i in 2: _fake_kill("gravedigger")
	_fake_kill("shambler")
	ok(not Quests.is_ready("tam_1"), "creature quest ignores other zombies")
	_fake_kill("gravedigger")
	ok(not _turn("tam_1").is_empty(), "creature kill quest turned in")
	# fetch: lost on death, kept on extraction
	ok(Quests.accept("inn_2"), "accept inn_2")
	Quests.on_run_finish(false, {"quest_items": ["inn_2"], "road": {}})
	ok(not Quests.is_ready("inn_2"), "fetched item lost on death")
	Quests.on_run_finish(true, {"quest_items": ["inn_2"], "road": {}})
	ok(not _turn("inn_2").is_empty(), "fetch quest turned in after extraction")
	# talk
	ok(Quests.accept("bell_1"), "accept bell_1")
	for i in 8: _fake_kill("banshee")
	_turn("bell_1")
	ok(Quests.accept("bell_2"), "accept bell_2")
	ok(Quests.marker_for("miller") == "?", "errand target shows ?")
	ok(not Quests.errand_at("miller").is_empty(), "miller has the errand lines")
	ok(Quests.errand_at("miller").is_empty(), "errand plays once")
	ok(not _turn("bell_2").is_empty(), "talk quest turned in")
	# siege (gated by chapter)
	ok(Quests.blocked(Quests.q("bell_3")) == "chapter", "siege quest waits for chapter III")
	Game.profile.story.ch = 2
	ok(Quests.accept("bell_3"), "accept bell_3")
	Quests.on_siege_end(false, FakeSg.new())
	ok(not Quests.is_ready("bell_3"), "lost siege does not count")
	Quests.on_siege_end(true, FakeSg.new())
	var bag0 = Game.ch().bag.size()
	var got = _turn("bell_3")
	ok(not got.is_empty() and got.items.size() == 1 and Game.ch().bag.size() == bag0 + 1, "line end grants a unique into the bag")
	ok(Quests.next_for("bellringer").is_empty(), "bell-ringer line complete")
	# siege with a ward condition
	_turn_line_to("schoolmistress", 3)
	ok(Quests.accept("pru_3"), "accept pru_3")
	var sg = FakeSg.new(); sg.wards = [1, 2]
	Quests.on_siege_end(true, sg)
	ok(not Quests.is_ready("pru_3"), "2 wards fail the 3-ward exam")
	sg.wards = [1, 2, 3]
	Quests.on_siege_phase(sg); sg.wards = [1]
	Quests.on_siege_end(true, sg)
	ok(Quests.is_ready("pru_3"), "3 wards laid during the night pass (even if broken by dawn)")
	# read
	_turn_line_to("widow", 2)
	ok(Quests.accept("wid_2"), "accept wid_2")
	Game.unlock_codex("town_note_mercy_1")
	ok(not Quests.is_ready("wid_2") and Quests.progress(Quests.q("wid_2")) == [1, 2], "read 1 of 2")
	Game.unlock_codex("town_note_mercy_2")
	var tomes0 = int(Game.ch().get("mtomes", 0))
	ok(not _turn("wid_2").is_empty() and int(Game.ch().mtomes) == tomes0 + 1, "read quest turned in, tome granted")
	# give
	ok(Quests.accept("mill_1"), "accept mill_1")
	Game.profile.mats.salt = 3
	ok(not Quests.is_ready("mill_1"), "give: 3 of 6 salt not ready")
	Game.profile.mats.salt = 10
	ok(not _turn("mill_1").is_empty() and int(Game.profile.mats.salt) == 4, "give quest takes 6 salt")
	# reach (state hook; the dungeon test uses the real marker)
	_turn_line_to("innkeeper", 3)
	ok(Quests.accept("inn_3"), "accept inn_3")
	Quests.entry("inn_3").prog = 1
	ok(not _turn("inn_3").is_empty(), "reach quest turned in")
	ok(Quests.next_for("innkeeper").is_empty(), "innkeeper line complete")
	# tier gate
	ok(Quests.blocked(Quests.q("ezra_3")) in ["order", "tier"], "anomaly quest gated")
	Game.run = {}

## Finish an NPC's line up to (not including) step n by force (state only), for tests further along a line.
func _turn_line_to(npc: String, n: int) -> void:
	for d in Quests.line_of(npc):
		if int(d.step) >= n or Quests.is_done(d.id): continue
		if not Quests.is_active(d.id): Quests.accept(d.id)
		var s = Quests.st()
		s.active = s.active.filter(func(e): return e.id != d.id)
		s.done.append(d.id)

func _t_once() -> void:
	print("rewards once")
	_fresh()
	Quests.accept("ezra_1")
	Game.run = {"road": {}}
	for i in 8: _fake_kill("dire_wolf")
	var s0 = int(Game.profile.silver)
	var got = Quests.turn_in("ezra_1")
	var s1 = int(Game.profile.silver)
	ok(not got.is_empty() and s1 > s0, "turn-in pays")
	ok(Quests.turn_in("ezra_1").is_empty() and int(Game.profile.silver) == s1, "second turn-in pays nothing")
	ok(not Quests.accept("ezra_1"), "finished quest can't be taken again")
	ok("town_ezra_1" in Game.profile.codex, "lore page unlocked")
	Game.run = {}

func _t_roundtrip() -> void:
	print("save round trip")
	_fresh()
	Quests.accept("amos_1"); Quests.accept("pru_1")
	Game.run = {"road": {}}
	for i in 3: _fake_kill("carrion_rat")
	Game.run = {}
	for i in 3: Quests.tick_week()
	var before = JSON.stringify(Quests.st())
	var p = JSON.parse_string(JSON.stringify(Game.profile))
	Game.profile = p
	Game._normalise_ints()
	Game.ensure_siege()
	Quests.ensure(Game.profile)
	var after = JSON.parse_string(JSON.stringify(Quests.st()))
	var bef = JSON.parse_string(before)
	ok(after.active == bef.active and after.done == bef.done and after.tracked == bef.tracked, "active/done/tracked survive")
	ok(JSON.stringify(after.bounties.list) == JSON.stringify(bef.bounties.list) and int(after.bounties.refresh_in) == 4, "bounties survive")
	ok(Quests.progress(Quests.q("pru_1")) == [3, 6], "progress survives (3/6)")
	Quests.tick_week()
	ok(typeof(Quests.st().bounties.refresh_in) == TYPE_INT, "counters are ints after load")

func _t_migration() -> void:
	print("old save")
	var old = {"version": 1, "char": {}, "stash": [], "mats": {"timber": 1.0, "iron": 2.0}, "silver": 10.0, "buildings": {"lodge": 1.0},
		"survivors": ["quartermaster"], "codex": [], "seals": [], "bosses": {}, "tier_max": 2.0, "cycle": 0.0, "road_seed": 99.0,
		"deaths": 0.0, "runs": 5.0, "meals": [], "graveyard": [], "ended": false, "total_kills": 0.0, "intro_seen": true}
	Game.profile = old
	Game._normalise_ints()
	Game.ensure_siege()
	Quests.ensure(Game.profile)
	var s = Game.profile.get("quests", {})
	ok(typeof(s) == TYPE_DICTIONARY and s.active == [] and s.done == [] and s.tracked == "", "old save gets an empty log")
	ok(s.bounties.list.size() == 3 and int(s.bounties.refresh_in) == 7, "old save gets a bounty week")
	ok(Quests.tracked_def().is_empty() and Quests.offer_for("innkeeper").id == "inn_1", "old save can take quests")
	# a save with a quest id that no longer exists, and float counters
	Game.profile.quests.active = [{"id": "gone_quest", "prog": 2.0}, {"id": "inn_1", "prog": 3.0, "base": 0.0}]
	Quests.ensure(Game.profile)
	ok(Game.profile.quests.active.size() == 1 and typeof(Game.profile.quests.active[0].prog) == TYPE_INT, "unknown ids dropped, ints restored")

func _t_talk_ui() -> void:
	print("talk + UI")
	_fresh()
	main.go_refuge()
	await get_tree().process_frame
	main.talk_townsfolk("traveller")   # first meeting -> intro -> offer card
	await get_tree().process_frame
	ok("traveller" in Quests.st().met, "met the traveller")
	ok(main.panel != null and is_instance_valid(main.panel), "offer card is open")
	var acc = _find_button(main.panel, "Accept")
	ok(acc != null and _find_button(main.panel, "Not now") != null, "offer card has Accept / Not now")
	if acc: acc.pressed.emit()
	await get_tree().process_frame
	ok(Quests.is_active("amos_1") and Quests.st().tracked == "amos_1", "accepted and tracked")
	main.talk_townsfolk("traveller")   # nothing to hand in -> idle words, no panel
	await get_tree().process_frame
	ok(main.panel == null, "no card while the quest is open")
	Quests.entry("amos_1").prog = 1
	main.talk_townsfolk("traveller")
	await get_tree().process_frame
	ok(Quests.is_done("amos_1"), "turned in by talking")
	ok(main.panel != null and _find_button(main.panel, "Continue") != null, "reward card shown")
	main._close_panel()
	for tab in ["active", "done", "bounties"]:
		QuestLog.open(main, tab); await get_tree().process_frame
		ok(main.panel != null, "quest log tab %s opens" % tab)
		main._close_panel()
	main.open_board(); await get_tree().process_frame
	ok(main.panel != null, "notice board opens"); main._close_panel()
	main.read_landmark("graveyard"); await get_tree().process_frame
	ok("town_lm_graveyard" in Game.profile.codex, "landmark lore unlocked"); main._close_panel()
	var t1 = Quests.landmark_text("graveyard"); Quests.on_town_visit()
	ok(t1 != Quests.landmark_text("graveyard"), "graveyard reads differently next visit")

func _find_button(n: Node, txt: String) -> Button:
	if n == null: return null
	for c in n.find_children("*", "Button", true, false):
		if c.text == txt: return c
	return null

func _t_dungeon() -> void:
	print("dungeon objectives")
	_fresh()
	_turn_line_to("innkeeper", 2)
	Quests.accept("inn_2")                        # fetch
	_turn_line_to("treecounter", 2)
	Quests.accept("ezra_2")                       # reach
	_turn_line_to("apprentice", 3)
	Quests.accept("tam_3")                        # read
	var b = Quests.st().bounties.list[0]
	var roads = Game.gen_roads()
	var road = roads[0].duplicate(true)
	road.biome = b.biome
	main.go_run(road)
	await get_tree().process_frame
	await get_tree().process_frame
	var items = []; var marks = []; var pages = []
	for n in get_tree().get_nodes_in_group("interactables"):
		if n.kind == "quest_item": items.append(n)
		elif n.kind == "quest_mark": marks.append(n)
		elif n.kind == "note" and str(n.data.get("id", "")).begins_with("town_note_hask"): pages.append(n)
	ok(items.size() == 1, "fetch item spawned")
	ok(marks.size() == 1, "reach marker spawned")
	ok(pages.size() == 2, "both notebook pages spawned (%d)" % pages.size())
	var elites = get_tree().get_nodes_in_group("enemies").filter(func(e): return e.has_meta("bounty"))
	ok(elites.size() == 1 and elites[0].name_str == b.name, "bounty elite spawned with its name")
	var p = Game.player
	if marks.size() == 1:
		marks[0].use(p)
		ok(Quests.is_ready("ezra_2"), "reach marker completes the quest")
	if items.size() == 1:
		items[0].use(p)
		await get_tree().process_frame
		main._close_panel()
		ok("inn_2" in Game.run.get("quest_items", []), "item carried")
	for pg in pages: pg.use(p); await get_tree().process_frame; main._close_panel()
	ok(Quests.is_ready("tam_3"), "read quest ready after reading the pages")
	if elites.size() == 1:
		Quests.on_kill(elites[0])
		ok(b.done, "bounty elite kill books the bounty")
	Game.world._finish(true)
	await get_tree().process_frame
	ok(Quests.is_ready("inn_2"), "carried item kept on extraction")
	if main.title_root: main.title_root.queue_free(); main.title_root = null
