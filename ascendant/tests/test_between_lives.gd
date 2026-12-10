extends "res://tests/test_case.gd"
## BLOODLINE between lives (ui/between_lives.gd): time slicing, abort safety, the capped once-only life's-work effect, deterministic drama ranking, awakening once.

func _world(seed_: int = 18) -> EcoSim:
	var s := EcoSim.new(); s.generate(seed_)
	return s

func _biggest(s: EcoSim) -> Dictionary:
	var best: Dictionary = {}; var br := -1
	for r in s.pops.size():
		for d in s.pops[r]:
			if best.is_empty() or float(d["n"]) > float(best["n"]): best = d; br = r
	return {"d": best, "r": br}

func _bl(s: EcoSim, inf: Dictionary) -> BetweenLives:
	var bl := BetweenLives.new()
	bl.play = Node.new(); bl.sim = s; bl.info = inf
	bl.setup()
	return bl

func _free(bl: BetweenLives) -> void:
	if is_instance_valid(bl.play): bl.play.free()
	bl.free()

func test_one_pump_never_completes_more_than_one_tick() -> void:
	var s := _world()
	s.player_sp = int(_biggest(s)["d"]["sp"])
	var bl := _bl(s, {"gen": 1, "ticks": 3})
	check(bl.ticks_total == 3, "explicit tick count honoured")
	var t0 := s.tick
	var calls := 0
	while not bl.block_done() and calls < 50:
		var before := s.tick; var done0 := bl.ticks_done
		bl.pump(1 << 40)          # an unlimited budget still finishes only one tick per call
		calls += 1
		check(s.tick - before <= 1 and bl.ticks_done - done0 <= 1, "at most one tick per pump call")
	check(bl.ticks_done == 3 and s.tick == t0 + 3, "block advanced exactly 3 ticks (%d)" % (s.tick - t0))
	check(calls == 3, "unlimited budget: one call per tick (%d calls)" % calls)
	check(not bl.pump(1 << 40) and s.tick == t0 + 3, "no work after the block is done")
	# a tiny budget spreads one tick over many calls
	var bl2 := _bl(s, {"gen": 1, "ticks": 1})
	var n := 0
	while not bl2.block_done() and n < 100000:
		bl2.pump(1); n += 1
	check(n > 3 and s.tick == t0 + 4, "1 us budget: the tick took %d slices" % n)
	_free(bl); _free(bl2)

func test_a_tick_started_by_the_play_scene_is_finished_but_not_counted() -> void:
	var s := _world()
	s.step_begin(); s.step_slice(1)
	var t0 := s.tick
	var bl := _bl(s, {"gen": 1, "ticks": 2})
	while not bl.block_done(): bl.pump(1 << 40)
	check(bl.ticks_done == 2 and s.tick == t0 + 2, "carried tick finished; 2 new ticks counted")
	_free(bl)

func test_abort_when_the_play_scene_is_freed_mid_block() -> void:
	var s := _world()
	var called := [0]
	var bl := _bl(s, {"gen": 1, "ticks": 5})
	bl.on_done = func(_r = null): called[0] += 1
	bl.pump(1)                                    # mid-tick
	check(s.stepping, "left mid-tick")
	bl.play.free()
	bl._process(0.016)
	check(bl.finished, "aborted")
	check(called[0] == 0, "no callback after the scene is gone")
	bl._process(0.016)
	check(called[0] == 0, "still nothing on a later frame")
	while not s.step_slice(1 << 40): pass         # the world can carry on from where it was
	check(not s.stepping, "sim finishes its tick normally afterwards")
	bl.free()

func test_lifes_work_is_capped_and_applied_once() -> void:
	var s := _world()
	var b := _biggest(s); var dm: Dictionary = b["d"]
	var sp: int = int(dm["sp"]); s.player_sp = sp
	var n0: float = float(dm["n"]); var r0: float = float(dm.get("ratchet", 0.0))
	var huge := {"gen": 4, "food_brought": 999, "kills": 999, "level": 99, "score": 1e6}
	var e1 := BetweenLives.feed(s, sp, huge)
	check(bool(e1["applied"]), "applied the first time")
	check(int(e1["kin"]) <= BetweenLives.KIN_CAP and float(e1["kin"]) <= maxf(1.0, n0 * BetweenLives.KIN_FRAC_CAP), "kin capped (%d)" % int(e1["kin"]))
	check(int(e1["kin"]) > 0, "a real effect")
	check(absf(float(dm["n"]) - (n0 + float(e1["kin"]))) < 0.01, "the deme really grew")
	check("fed %d" % int(e1["kin"]) in str(e1["line"]), "the line says it: " + str(e1["line"]))
	check(float(e1["culture"]) == BetweenLives.CULTURE_CAP and absf(float(dm["ratchet"]) - r0 - BetweenLives.CULTURE_CAP) < 0.01, "no people yet: culture (ratchet) capped and applied")
	var n1: float = float(dm["n"]); var r1: float = float(dm["ratchet"])
	var e2 := BetweenLives.feed(s, sp, huge)
	check(not bool(e2["applied"]) and absf(float(dm["n"]) - n1) < 0.001 and absf(float(dm["ratchet"]) - r1) < 0.001, "same generation: not applied twice")
	var small := BetweenLives.feed(s, sp, {"gen": 5, "food_brought": 2, "kills": 1, "level": 3, "score": 100})
	check(int(small["kin"]) == int(round(1.5 * 2 + 2.0 + 3.0 + 0.4)), "formula: %d" % int(small["kin"]))
	var none := BetweenLives.feed(s, 9999, huge)
	check(not bool(none["applied"]), "unknown species: nothing")
	# with a people: lore capped, and through setup() it applies once per BetweenLives
	var civ: Dictionary = Civ.found(s, dm, int(b["r"]))
	if not civ.is_empty():
		var xp0: float = float(civ["xp"])
		var e3 := BetweenLives.feed(s, sp, {"gen": 6, "food_brought": 50, "kills": 50, "level": 50})
		check(float(e3["lore"]) <= BetweenLives.LORE_CAP and absf(float(civ["xp"]) - xp0 - float(e3["lore"])) < 0.01, "lore capped and applied")

func test_drama_ranking_is_deterministic_and_puts_the_player_first() -> void:
	var evs := [
		{"tick": 5, "type": "speciation", "text": "Blue Skink diverges from Skink", "sp": 3},
		{"tick": 6, "type": "extinction", "text": "The Marsh Vole is gone", "sp": 4},
		{"tick": 6, "type": "trade", "text": "Caravans meet", "sp": 2},
		{"tick": 7, "type": "council", "text": "our own card", "sp": 1},
		{"tick": 7, "type": "speciation", "text": "Our kin split", "sp": 1},
		{"tick": 8, "type": "disaster", "text": "A plague burns through the Rooks", "sp": 2},
		{"tick": 8, "type": "disaster", "text": "A plague burns through the Rooks", "sp": 2},
		{"tick": 9, "type": "dawn", "text": "Moles awaken to shared culture", "sp": 9},
		{"tick": 9, "type": "build", "text": "", "sp": 2}]
	var a := BetweenLives.rank(evs, 1, 5)
	var rev := evs.duplicate(); rev.reverse()
	var b := BetweenLives.rank(rev, 1, 5)
	check(a.size() == 5 and b.size() == 5, "five lines")
	var same := true
	for i in a.size(): same = same and a[i]["text"] == b[i]["text"]
	check(same, "order does not depend on input order")
	check(a[0]["text"] == "Moles awaken to shared culture.", "a dawn first: " + str(a[0]["text"]))
	check(a[1]["text"] == "Our kin split.", "the player's own kind next (speciation 40 + 40): " + str(a[1]["text"]))
	check(str(a[1]["head"]).begins_with("YOUR KIND"), "own-kind headline")
	check(a[2]["head"] == "PLAGUE", "plague headline")
	var texts := a.map(func(r): return r["text"])
	check(not ("our own card." in texts) and texts.count("A plague burns through the Rooks.") == 1, "council skipped, duplicates merged")
	check(BetweenLives.drama({"type": "war", "sp": 1}, 1) == 102, "war for the player = 62 + 40")

func test_awakening_fires_once() -> void:
	var s := _world()
	var b := _biggest(s); var dm: Dictionary = b["d"]
	var sp: int = int(dm["sp"]); s.player_sp = sp
	check(not BetweenLives.awakening_due(s, sp), "no people: no awakening")
	var bl := _bl(s, {"gen": 1, "ticks": 1})
	check(not s.planet_flags.has("bl_awakened"), "no flag before the people exists")
	var civ: Dictionary = Civ.found(s, dm, int(b["r"]))
	check(not civ.is_empty(), "people founded")
	check(BetweenLives.awakening_due(s, sp), "a people appeared: the awakening is due")
	s.planet_flags["bl_awakened"] = s.tick
	check(not BetweenLives.awakening_due(s, sp), "shown once: never again")
	check(not BetweenLives.awakening_due(s, sp, {"force_awakening": true}), "not even when forced, once shown")
	# a mature world whose people already existed gets no awakening
	var s2 := _world(19)
	var b2 := _biggest(s2); var sp2: int = int(b2["d"]["sp"]); s2.player_sp = sp2
	Civ.found(s2, b2["d"], int(b2["r"]))
	var bl2 := _bl(s2, {"gen": 1, "ticks": 1})
	check(str(s2.planet_flags.get("bl_awakened", "")) == "before" and not BetweenLives.awakening_due(s2, sp2), "people from before the block: no scene")
	_free(bl); _free(bl2)

func test_ticks_per_life() -> void:
	check(BetweenLives.ticks_for({"gen": 1}) == BetweenLives.BLOCK_TICKS, "default 14")
	check(BetweenLives.ticks_for({"gen": 1, "life_s": 60}) >= BetweenLives.MIN_TICKS, "short life floor")
	check(BetweenLives.ticks_for({"gen": 40, "life_s": 900}) == BetweenLives.MAX_TICKS, "cap")
	check(BetweenLives.ticks_for({"gen": 6}) > BetweenLives.ticks_for({"gen": 1}), "later generations sleep longer")
