extends TestCase

func _setup(seed_value: int = 1) -> Array:
	var reg := ContentRegistry.new()
	reg.load_dir("res://data")
	var st := CampaignState.new()
	st.rng.reseed(seed_value)
	NewRunSetup.apply(st, reg)
	return [reg, st]

## Bot: tracks the safe arc. skill 1.0 = perfect, lower = lags/mistakes.
func _play(rng: RngStream, danger: int, assist: bool, skill: float, tag: int = 0) -> TetherSim:
	var t := TetherSim.new(rng, danger, assist)
	var bot := RngStream.new(1000 + tag)
	while not t.finished():
		var target: float = t.arc_center
		var hold: bool = t.needle < target
		if not bot.chance(skill):
			hold = not hold
		t.step(hold)
	return t

func test_tether_deterministic() -> void:
	var a: TetherSim = _play(RngStream.new(5), 2, false, 0.95)
	var b: TetherSim = _play(RngStream.new(5), 2, false, 0.95)
	assert_eq(a.score(), b.score())
	assert_eq(a.elapsed, b.elapsed)

func test_tether_skilled_bot_captures_cleanly() -> void:
	var clean: int = 0
	for s: int in 40:
		if TetherSim.outcome_for(_play(RngStream.new(s), 2, false, 0.97, s).score()) == "clean":
			clean += 1
	assert_true(clean >= 28, "skilled bot clean captures: %d/40" % clean)

func test_tether_unskilled_bot_mostly_escapes() -> void:
	var escapes: int = 0
	for s: int in 40:
		if TetherSim.outcome_for(_play(RngStream.new(s), 3, false, 0.35, s).score()) == "escape":
			escapes += 1
	assert_true(escapes >= 25, "random-ish play escapes: %d/40" % escapes)

func test_tether_assist_is_easier() -> void:
	var plain: int = 0
	var assisted: int = 0
	for s: int in 60:
		plain += _play(RngStream.new(s), 4, false, 0.8, s).score()
		assisted += _play(RngStream.new(s), 4, true, 0.8, s).score()
	assert_true(assisted > plain, "assist %d vs plain %d" % [assisted, plain])

func test_tether_always_terminates() -> void:
	for s: int in 30:
		var t := TetherSim.new(RngStream.new(s), 5, false)
		var steps: int = 0
		while not t.finished() and steps < 10000:
			t.step(s % 2 == 0)
			steps += 1
		assert_true(t.finished(), "terminated")

func test_tether_outcome_thresholds() -> void:
	assert_eq(TetherSim.outcome_for(70), "clean")
	assert_eq(TetherSim.outcome_for(69), "rough")
	assert_eq(TetherSim.outcome_for(40), "rough")
	assert_eq(TetherSim.outcome_for(39), "escape")

func test_zone_locks_by_week_and_favor() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	var run := ExpeditionRun.new(s[0], st)
	assert_eq(run.start("zone.the_throat")["error"], "locked")
	assert_true(bool(run.start("zone.gutter_weirs")["ok"]))

func test_start_charges_cost_and_needs_funds() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	var run := ExpeditionRun.new(s[0], st)
	var before: int = st.marks
	run.start("zone.gutter_weirs")
	assert_eq(st.marks, before - 40)
	st.marks = 10
	var run2 := ExpeditionRun.new(s[0], st)
	assert_eq(run2.start("zone.ashfall_barrens")["error"], "cannot_afford")

func test_withdraw_refunds_half_and_costs_nothing_else() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	var run := ExpeditionRun.new(s[0], st)
	run.start("zone.ashfall_barrens")
	run.finish_track(0.8)
	var after_pay: int = st.marks
	run.withdraw()
	assert_eq(st.marks, after_pay + 30)
	for h: Dictionary in st.hands:
		assert_eq(h["status"], "ready", "hands unhurt on withdraw")
	assert_eq(st.creatures.size(), 3, "no creature gained")

func test_full_run_yields_specimen_and_loot() -> void:
	var s: Array = _setup(3)
	var st: CampaignState = s[1]
	var run := ExpeditionRun.new(s[0], st)
	run.start("zone.gutter_weirs")
	run.finish_track(1.0)
	assert_true(run.lead >= 2)
	assert_eq(run.stage, ExpeditionRun.Stage.APPROACH)
	while run.stage == ExpeditionRun.Stage.APPROACH:
		var card: Dictionary = run.current_card()
		var choices: Array = card["choices"]
		var first: Dictionary = choices[0]
		assert_true(run.choose(str(first["id"])))
	assert_eq(run.stage, ExpeditionRun.Stage.CAPTURE)
	var out: Dictionary = run.resolve_capture(85)
	assert_eq(out["outcome"], "clean")
	var c: CreatureData = out["creature"]
	assert_true(c != null and c.temper == 30.0 and c.wounds == 0)
	assert_eq(st.creatures.size(), 4)
	assert_true(st.bones >= 1, "bones looted")

func test_rough_capture_arrives_wounded() -> void:
	var s: Array = _setup(4)
	var st: CampaignState = s[1]
	var run := ExpeditionRun.new(s[0], st)
	run.start("zone.ashfall_barrens")
	run.finish_track(0.5)
	while run.stage == ExpeditionRun.Stage.APPROACH:
		run.choose(str((run.current_card()["choices"] as Array)[0]["id"]))
	var out: Dictionary = run.resolve_capture(50)
	var c: CreatureData = out["creature"]
	assert_eq(c.wounds, 1)
	assert_eq(c.temper, 60.0)

func test_escape_yields_no_creature_and_may_hurt_a_hand() -> void:
	var s: Array = _setup(6)
	var st: CampaignState = s[1]
	var run := ExpeditionRun.new(s[0], st)
	run.start("zone.gutter_weirs")
	run.finish_track(0.4)
	while run.stage == ExpeditionRun.Stage.APPROACH:
		run.choose(str((run.current_card()["choices"] as Array)[0]["id"]))
	var out: Dictionary = run.resolve_capture(10)
	assert_true(out["creature"] == null)
	assert_eq((out["injuries"] as Array).size(), 1)
	var inj: Dictionary = (out["injuries"] as Array)[0]
	assert_eq(inj["status"], "hurt", "never Lost without pushing past an ambush warning")

func test_hand_never_lost_without_pushing_on() -> void:
	for seed_value: int in range(1, 80):
		var s: Array = _setup(seed_value)
		var st: CampaignState = s[1]
		var run := ExpeditionRun.new(s[0], st)
		run.start("zone.gutter_weirs")
		run.dread = 95     # ambush territory
		run.finish_track(0.0)
		while run.stage == ExpeditionRun.Stage.APPROACH:
			run.choose(str((run.current_card()["choices"] as Array)[0]["id"]))
		run.dread = 95
		run.ambush_warned = true
		# Player does NOT push on.
		run.resolve_capture(5)
		for h: Dictionary in st.hands:
			assert_true(h["status"] != "lost", "hand lost without push_on (seed %d)" % seed_value)

func test_pushing_past_ambush_can_lose_a_hand() -> void:
	var lost: int = 0
	for seed_value: int in range(1, 120):
		var s: Array = _setup(seed_value)
		var st: CampaignState = s[1]
		var run := ExpeditionRun.new(s[0], st)
		run.start("zone.gutter_weirs")
		run.finish_track(0.0)
		while run.stage == ExpeditionRun.Stage.APPROACH:
			run.choose(str((run.current_card()["choices"] as Array)[0]["id"]))
		run.ambush_warned = true
		run.push_on()
		run.resolve_capture(5)
		for h: Dictionary in st.hands:
			if h["status"] == "lost":
				lost += 1
	assert_true(lost > 0, "pushing on carries real risk")

func test_expedition_deterministic_for_seed() -> void:
	var results: Array[String] = []
	for i: int in 2:
		var s: Array = _setup(99)
		var st: CampaignState = s[1]
		var run := ExpeditionRun.new(s[0], st)
		run.start("zone.ashfall_barrens")
		run.finish_track(0.7)
		while run.stage == ExpeditionRun.Stage.APPROACH:
			run.choose(str((run.current_card()["choices"] as Array)[0]["id"]))
		run.resolve_capture(80)
		results.append(JSON.stringify(st.to_dict()))
	assert_eq(results[0], results[1])

func test_specimen_stats_in_zone_species() -> void:
	for seed_value: int in range(1, 25):
		var s: Array = _setup(seed_value)
		var st: CampaignState = s[1]
		var run := ExpeditionRun.new(s[0], st)
		run.start("zone.gutter_weirs")
		run.finish_track(0.9)
		while run.stage == ExpeditionRun.Stage.APPROACH:
			run.choose(str((run.current_card()["choices"] as Array)[0]["id"]))
		var c: CreatureData = run.resolve_capture(90)["creature"]
		assert_true(["creature.gutter_boar", "creature.carrion_strix", "creature.gloam_lurker"].has(c.species_id), c.species_id)
		assert_true(c.mutation_ids.size() <= 1)

func test_save_v2_migrates_to_v3_with_hands() -> void:
	var v2: Dictionary = {"week": 2, "creatures": [], "pens": [], "next_id": 1}
	var res: Dictionary = SaveCodec.decode(SaveCodec.encode(v2, 2))
	assert_true(bool(res["ok"]))
	var st: CampaignState = CampaignState.from_dict(res["payload"])
	assert_eq(st.hands.size(), 3)
	assert_eq(st.bones, 0)

func test_all_zone_species_and_cards_exist() -> void:
	var reg := ContentRegistry.new()
	reg.load_dir("res://data")
	assert_eq(reg.ids("zone").size(), 5)
	assert_true(reg.ids("expedition_card").size() >= 8)
	for zid: String in reg.ids("zone"):
		var table: Dictionary = reg.get_entry("zone", zid)["species"]
		for sid: Variant in table:
			assert_true(reg.has_entry("creature", str(sid)), "zone species %s" % str(sid))
