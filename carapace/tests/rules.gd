extends SceneTree
# headless: save safety, economy and a whole career. godot --headless -s tests/rules.gd
var fails := 0
func ok(c: bool, m: String) -> void: print("  %s %s" % ["PASS" if c else "FAIL", m]); fails += int(not c)
func _init() -> void: _go.call_deferred()   # autoloads exist only after init
func _pair(sd := 3, molt := [], swarm := false) -> FightSim: var s := FightSim.new(); s.setup(Data.stats({"species": "goliarch", "level": 9, "gear": {}, "molts": molt}), Data.stats({"species": "lunath", "level": 9, "gear": {}}), sd, swarm); return s
func _sim_rules() -> void:
	var s := _pair(3, ["second_heart"]); s._hurt(0, 9999); ok(not s.over and s.f[0].hp > 0, "second heart survives a killing blow"); s = _pair(3, ["second_heart"]); s.yield_bout(0); ok(s.over and s.winner == 1, "but yielding still ends the bout")
	s = _pair(); s.f[0].mire = 50; var t := _pair(); t.apply(s.snapshot()); ok(t.f[0].mire == 50, "a Wi-Fi guest sees the slow")
	var ends := []
	for k in 2:
		seed(k * 991 + 5); var z := _pair(8, [], true); var x := AiBrain.new(0, .6, 4); var y := AiBrain.new(1, .6, 5)
		while not z.over and z.tick < 2400: z.step([x.think(z), y.think(z)]); z.events.clear()
		ends.append([z.tick, z.f[0].hp, z.f[1].hp])
	ok(ends[0] == ends[1], "same seed, same bout %s" % str(ends[0]))
	for id in Data.SECOND_WIND:
		s = _pair(); s.f[1].champ = id; s._hurt(1, s.f[1].hpmax * .55); ok(s.f[1].phase == 1 and s.f[1].roar > 0 and s.f[0].st == FightSim.St.RECOIL, "%s: second wind at half" % id); var h := s.f[1].hp; s._hurt(1, 30); ok(s.f[1].hp == h, "untouchable while roaring")
		for k in 60: s.step([FightSim.Cmd.new(), FightSim.Cmd.new()])
		s._hurt(1, 9999); ok(s.over, "and then beatable")
	for r in Data.RIVALS: if not Data.HABITS.has(r.habit): ok(false, r.id + " has no habit")
func _works_rules() -> void:
	var g: Node = load("res://src/core/game.gd").new(); g.path = "user://test_works.save"; g.p = g.fresh(); g.rng.seed = 2; g.add_bug(g.new_bug("goliarch", 9)); g.p.amber = 100000; var it: Dictionary = g.item("bronze_helm", 1); var c0: int = g.temper_cost(it); g.begin_bout("moss"); var p0: int = g.win_bout("moss", "claim", 0, false).purse; g.p.beaten = []
	for k in Data.WORKS: for i in 3: ok(g.build(k), "%s %d built" % [k, i + 1])
	ok(g.p.amber < 100000 - 16000 and not g.build("forge"), "works cost %d in all and stop at three" % (100000 + p0 - g.p.amber)); ok(g.temper_cost(it) == int(c0 * .7), "forge takes 30% off"); ok(g.arrival(3) == 6 and g.arrival(8) == 9, "nursery never lifts a catch past your strongest")
	g.begin_bout("moss"); ok(g.p.pending.gauge[0] == 15, "drums start the bout"); ok(absf(g.win_bout("moss", "claim", 0, false).purse - p0 * 1.24) <= 2, "trophies raise the purse"); ok(g.feat_count("works3") == 1, "and it is a feat"); g.save(); g.load_game(); ok(g.work("larder") == 3, "works survive a save")
func _hunt_rules() -> void:
	var team := [{"species": "goliarch", "level": 8, "gear": {}}]; var morphs := 0; var covers := 0; var n := 0
	for sd in 400:
		var h := HuntSim.new(); h.setup(Data.REGIONS[0], team, sd, false, .0625); covers += Array(h.cover).count(1)
		for u in h.units: if u.side == 1: n += 1; morphs += int(u.bug.has("morph"))
	ok(absf(float(morphs) / n - .0625) < .022, "morphs come about one in sixteen (%d of %d)" % [morphs, n]); ok(covers > 400 * 5, "every field has tall grass (%.1f tiles)" % (covers / 400.0))
	var h := HuntSim.new(); h.setup(Data.REGIONS[0], team, 7); h.cover.fill(0); var me: Dictionary = h.units[0]; var w: Dictionary = h.units[1]; h.units = [me, w]; h.block.fill(0); h.height.fill(0)
	me.pos = Vector2i(3, 3); w.pos = Vector2i(5, 3); w.mood = "bold"; var hp: float = me.hp; var p0 := h.link_power(me, w); h.cover[3 * HuntSim.W + 3] = 1; ok(is_equal_approx(h.link_power(me, w), p0 * 1.2), "a link from tall grass adds a fifth"); h.wild_turn(); ok(me.hp == hp, "a bold bug cannot find what the grass hides"); h.cover.fill(0); h.wild_turn(); ok(me.hp < hp, "and finds it in the open")
	w.pos = Vector2i(8, 3); w.mood = "skittish"; me.pos = Vector2i(5, 3); ok(h.throw_bait(me, Vector2i(6, 3)) and not h.throw_bait(me, Vector2i(6, 4)), "one bait at a time"); h.wild_turn(); ok(w.mood == "calm" and h.dist(w.pos, Vector2i(6, 3)) <= 1 and h.bait.x < 0 and h.baits == 1, "bait calls a skittish bug in and calms it")
	ok(Data.stats({"species": "goliarch", "level": 8, "gear": {}, "morph": "void"}).hp > Data.stats(team[0]).hp, "a morph is a little stronger")
func _go() -> void:
	var g: Node = load("res://src/core/game.gd").new(); g.path = "user://test_rules.save"
	for x in ["", ".bak", ".tmp"]: DirAccess.remove_absolute(g.path + x)
	g.rng.seed = 4; g.load_game(); ok(g.p.roster.is_empty(), "fresh profile")
	g.capture(g.new_bug("goliarch", 3)); g.capture(g.new_bug("lunath", 2)); g.save()
	var f := FileAccess.open(g.path, FileAccess.WRITE); f.store_string("{\"roster\": [{\"spec"); f.close(); g.load_game(); ok(g.p.roster.size() == 2, "torn save falls back to the backup"); ok(typeof(g.p.roster[0].level) == TYPE_INT, "levels stay ints")
	for x in ["", ".bak"]: DirAccess.remove_absolute(g.path + x)
	g.load_game(); ok(g.p.roster.is_empty() and g.p.amber == 60, "missing save starts fresh")
	# career: beat every keeper in order, taking, killing and sparing
	g.capture(g.new_bug("goliarch", 3)); var i := 0; var levels := []
	for r in Data.RIVALS:
		if g._champ(r.region) == r.id: ok(not g.rival_open(r.id), "%s waits for links" % r.id); g.linked(r.region, 0); g.linked(r.region, 2)
		ok(g.rival_open(r.id), "%s is open" % r.id); var later: Array = Data.RIVALS.slice(i + 1).filter(func(x): return g.rival_open(x.id)); if later.size(): ok(false, "%s opened early" % later[0].id)
		g.begin_bout(r.id); var out: Dictionary = g.win_bout(r.id, ["claim", "kill", "spare"][i % 3], 20, false); ok(out.spoils.size() == 3 and g.p.pending.is_empty(), "%s: three spoils, bout closed" % r.id); g.take_spoil(out.spoils[0]); i += 1; levels.append(g.active().level)
	ok(g.p.beaten.size() == Data.RIVALS.size(), "whole circuit beaten; level by bout %s, amber %d, roster %d" % [levels, g.p.amber, g.p.roster.size()])
	ok(g.circuit_open(), "second circuit on offer"); var ros: int = g.p.roster.size(); var emp0 := Data.power(g.rival_bug("emperor")); g.next_circuit(); ok(g.p.beaten.is_empty() and g.p.roster.size() == ros and g.rival_open("moss") and not g.rival_open("pell"), "gates shut, den kept"); ok(Data.power(g.rival_bug("emperor")) > emp0 * 1.2, "the Emperor is back stronger (%d to %d)" % [emp0, Data.power(g.rival_bug("emperor"))]); ok(g.keeper_level("emperor") <= Data.MAX_LEVEL and g.region(3).levels[1] < Data.MAX_LEVEL, "levels stay in range")
	for r in Data.RIVALS: g.p.beaten.append(r.id)
	g.next_circuit(); ok(g.p.circuit == 2 and not g.circuit_open(), "third is the last"); g.p.circuit = 0; for r in Data.RIVALS: if r.id not in g.p.beaten: g.p.beaten.append(r.id)
	# stolen and won back, gear intact
	var b: Dictionary = g.active(); g.equip(b, g.item("bronze_helm", 1)); g.begin_bout("pell"); g.p.pending.fate = "claim"; g.lose_bout("pell"); ok(g.bug(b.id).is_empty(), "taken"); g.load_game(); g.begin_bout("pell"); var o: Dictionary = g.win_bout("pell", "claim", 0, false); ok(o.has("home") and g.p.taken.is_empty() and g.p.stash.any(func(x): return x.key == "bronze_helm"), "won back; armour was salvaged"); ok(g.wear("pell") == 0, "winning resets wear")
	while g.p.roster.size() < g.MAX_ROSTER: g.capture(g.new_bug("formaul", 1))
	ok(not g.capture(g.new_bug("formaul", 1)), "den is capped"); g.begin_bout("moss"); var am: int = g.p.amber; g.win_bout("moss", "claim", 0, false); ok(g.p.roster.size() == g.MAX_ROSTER and g.p.amber > am + 100, "full den pays amber instead")
	# hostile LAN payloads
	var lan: GDScript = load("res://src/net/lan.gd"); ok(lan.clean({"species": "goliarch", "level": 999, "gear": {"weapon": {"key": "bronze_helm", "rarity": 9}, "helm": {"key": "bronze_helm", "rarity": 9}}}).hash() != 0 and lan.clean({"species": "goliarch", "level": 999, "gear": {}}).level <= Data.MAX_LEVEL, "level clamped"); var q: Dictionary = lan.clean({"species": "goliarch", "gear": {"weapon": {"key": "bronze_helm", "rarity": 9}, "helm": {"key": "bronze_helm", "rarity": 9}}}); ok(not q.gear.has("weapon") and q.gear.helm.rarity == 3, "wrong-slot gear dropped, rarity clamped")
	for bad in [null, 5, "x", [], {"species": 7}, {"species": "nope"}, {"species": "goliarch", "level": "z", "gear": []}, {"species": "goliarch", "gear": {"helm": {"key": 4}}}]: lan.clean(bad)
	ok(lan.clean({"species": "goliarch", "level": 5, "molts": ["drinker", "drinker", "nope", 4, "iron_gut"]}).molts == ["drinker"], "molts capped by level")
	var sb := {"species": "goliarch", "level": 5, "gear": {}}; for z in [["helm", "bark_helm"], ["plate", "bark_plate"]]: sb.gear[z[0]] = {"key": z[1], "rarity": 0}
	ok(Data.set_of(sb.gear) == "", "two pieces are no set"); sb.gear.greaves = {"key": "bark_greave", "rarity": 0}; ok(Data.set_of(sb.gear) == "bark", "three pieces are")
	ok(not lan.clean({"species": "goliarch", "gear": {"helm": {"key": "bark_helm", "rarity": 2, "etch": "keen"}}}).gear.helm.has("etch"), "weapon etching refused on a helm")
	ok(true, "malformed payloads survive"); _works_rules(); _sim_rules(); _hunt_rules()
	var gv: Node = load("res://src/view/gov.gd").new(); gv.level = 0
	for z in 9: gv.level = gv.judge(28.0 - gv.level * 3.5, 20.0)
	ok(gv.level == 3, "slow phone settles at step 3 (%d)" % gv.level)
	for z in 2: gv.level = gv.judge(16.7, 6.0)
	ok(gv.level == 2, "headroom steps back up"); gv.level = gv.judge(24.0, 20.0)
	for z in 40: gv.level = gv.judge(16.7, 6.0)
	ok(gv.level == 3, "a failed step up is not retried"); print("rules: %d failures" % fails); quit(mini(fails, 1))
