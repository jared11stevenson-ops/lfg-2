extends TestCase

func _setup(seed_value: int = 1) -> Array:
	var reg := ContentRegistry.new()
	reg.load_dir("res://data")
	var st := CampaignState.new()
	st.rng.reseed(seed_value)
	NewRunSetup.apply(st, reg)
	return [reg, st]

func test_closed_before_week_12() -> void:
	var s: Array = _setup()
	assert_true(not Tournament.is_open(s[1]))
	assert_eq(Tournament.record_result(s[1], true), "closed")

func test_three_wins_make_a_champion() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	st.week = 12
	assert_true(Tournament.is_open(st))
	assert_eq(Tournament.current_round(st), 1)
	assert_eq(Tournament.record_result(st, true), "next")
	assert_eq(Tournament.current_round(st), 2)
	assert_eq(Tournament.record_result(st, true), "next")
	assert_eq(Tournament.record_result(st, true), "champion")
	assert_true(Tournament.is_champion(st))
	assert_true(not Tournament.is_open(st), "closed after the final")

func test_a_loss_eliminates() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	st.week = 12
	Tournament.record_result(st, true)
	assert_eq(Tournament.record_result(st, false), "eliminated")
	assert_true(not Tournament.is_champion(st))
	assert_true(not Tournament.is_open(st))

func test_opponents_escalate_each_round() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	st.week = 12
	var offsets: Array[int] = []
	for i: int in 3:
		offsets.append(Tournament.tier_offset(st))
		Tournament.record_result(st, true)
	assert_true(offsets[0] < offsets[1] and offsets[1] < offsets[2], str(offsets))

func _ending(champion: bool, free: bool, alive: bool) -> String:
	var s: Array = _setup(2)
	var st: CampaignState = s[1]
	st.week = 12
	st.marks = 100000
	st.debt = 3000
	if free:
		LedgerSim.pay(st, st.debt)
	if champion:
		st.tournament_wins = 3
		st.tournament_round = 4
	if not alive:
		for c: CreatureData in st.creatures:
			c.alive = false
	return str(WeekFlow.end_week(s[0], st)["ending"])

func test_five_distinct_endings() -> void:
	assert_eq(_ending(true, true, true), "glory")
	assert_eq(_ending(true, false, true), "legend")
	assert_eq(_ending(false, true, true), "freedom")
	assert_eq(_ending(false, false, true), "indenture")
	assert_eq(_ending(false, false, false), "claimed")

func test_save_v6_migrates_to_v7() -> void:
	var res: Dictionary = SaveCodec.decode(SaveCodec.encode({"week": 11, "creatures": [], "pens": [], "hands": []}, 6))
	assert_true(bool(res["ok"]))
	var st: CampaignState = CampaignState.from_dict(res["payload"])
	assert_eq(st.tournament_round, 0)

func test_bot_plays_tournament_week_end_to_end() -> void:
	var s: Array = _setup(13)
	var st: CampaignState = s[1]
	var bf := BoutFlow.new(s[0], st)
	st.week = 12
	for c: CreatureData in st.creatures:
		c.age_weeks = int(float(c.lifespan_weeks) * 0.4)
		for k: String in CreatureData.STAT_KEYS:
			c.stats[k] = c.stat(k) + 10
	var rounds: int = 0
	while Tournament.is_open(st) and rounds < 6:
		var fighters: Array[CreatureData] = bf.eligible_fighters()
		if fighters.is_empty():
			break
		var f: Dictionary = bf.fight(fighters[0], bf.generate_opponent(Tournament.tier_offset(st)), "order.press")
		bf.apply_verdict(f, str((f["vote"] as Dictionary)["lean"]), "pragmatic")
		Tournament.record_result(st, bool(f["winner_is_player"]))
		fighters[0].wounds = 0
		fighters[0].fatigue = 0.0
		rounds += 1
	assert_true(not Tournament.is_open(st), "tournament resolves within 3 bouts")
	assert_true(rounds <= 3)
	var r: Dictionary = WeekFlow.end_week(s[0], st)
	assert_true(bool(r["season_over"]))

func test_endings_are_localized() -> void:
	var errs: Array[String] = []
	var en: Dictionary = {}
	for path: String in L10n.all_csv_paths():
		en.merge(L10n.parse_csv(FileAccess.get_file_as_string(path), errs)["en"])
	for e: String in ["GLORY", "LEGEND", "FREEDOM", "INDENTURE", "CLAIMED"]:
		assert_true(en.has("ENDING_" + e), e)

func test_hint_priorities() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	assert_eq(WeekFlow.hint_key(st), "HINT_FIRST_WEEK")
	st.week = 3
	assert_eq(WeekFlow.hint_key(st), "HINT_NO_BOUT_YET")
	st.bouts_fought = 2
	assert_eq(WeekFlow.hint_key(st), "")
	st.shortfall = 50
	assert_eq(WeekFlow.hint_key(st), "HINT_DEBT_WARNING")
	VerdictSim.queue_ceremony(st, st.creatures[0], 3, "age")
	assert_eq(WeekFlow.hint_key(st), "HINT_CEREMONY")
	st.season_over = true
	assert_eq(WeekFlow.hint_key(st), "")

func test_hints_are_localized() -> void:
	var errs: Array[String] = []
	var en: Dictionary = {}
	for path: String in L10n.all_csv_paths():
		en.merge(L10n.parse_csv(FileAccess.get_file_as_string(path), errs)["en"])
	for k: String in ["HINT_FIRST_WEEK", "HINT_NO_BOUT_YET", "HINT_DEBT_WARNING", "HINT_TOURNAMENT", "HINT_CEREMONY", "UI_NEW_CAMPAIGN"]:
		assert_true(en.has(k), k)

func test_gentle_mode_lowers_interest() -> void:
	assert_eq(LedgerSim.interest_for(1000, false), 30)
	assert_eq(LedgerSim.interest_for(1000, true), 20)

func test_gentle_mode_delays_claims_but_not_death_rules() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	st.gentle = true
	st.marks = 0
	LedgerSim.tally(s[0], st)
	LedgerSim.tally(s[0], st)
	assert_true(not st.claim_armed, "two misses do not arm a claim in Gentle")
	LedgerSim.tally(s[0], st)
	assert_true(st.claim_armed, "third miss arms it")
	# Permadeath is untouched: age and verdict deaths are unaffected by the flag.
	var sim := EnclosureSim.new(s[0])
	var c: CreatureData = st.creatures[0]
	c.age_weeks = c.lifespan_weeks + 2
	c.final_warned = true
	sim.advance_week(st)
	assert_true(not c.alive)

func test_gentle_flag_roundtrips_and_migrates() -> void:
	var res: Dictionary = SaveCodec.decode(SaveCodec.encode({"week": 2, "creatures": [], "pens": [], "hands": []}, 7))
	assert_true(bool(res["ok"]))
	assert_true(not CampaignState.from_dict(res["payload"]).gentle)
	var st := CampaignState.new()
	st.gentle = true
	assert_true(CampaignState.from_dict(SaveCodec.decode(SaveCodec.encode(st.to_dict()))["payload"]).gentle)
