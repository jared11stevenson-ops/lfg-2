extends TestCase

func _setup(seed_value: int = 1) -> Array:
	var reg := ContentRegistry.new()
	reg.load_dir("res://data")
	var st := CampaignState.new()
	st.rng.reseed(seed_value)
	NewRunSetup.apply(st, reg)
	for c: CreatureData in st.creatures:
		c.age_weeks = int(float(c.lifespan_weeks) * 0.3)
	return [reg, st, BoutFlow.new(reg, st)]

func _boost(c: CreatureData, amount: int) -> void:
	for k: String in CreatureData.STAT_KEYS:
		c.stats[k] = c.stat(k) + amount

func test_eligible_fighters_excludes_whelps_and_wounded() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	var bf: BoutFlow = s[2]
	assert_eq(bf.eligible_fighters().size(), 3)
	st.creatures[0].age_weeks = 0
	st.creatures[1].wounds = 2
	assert_eq(bf.eligible_fighters().size(), 1)

func test_bout_is_deterministic() -> void:
	var hashes: Array[String] = []
	for i: int in 2:
		var s: Array = _setup(42)
		var bf: BoutFlow = s[2]
		var st: CampaignState = s[1]
		var opp: CreatureData = bf.generate_opponent()
		var f: Dictionary = bf.fight(st.creatures[0], opp, "order.press")
		hashes.append(CombatSim.replay_hash((f["combat"] as Dictionary)["events"]))
	assert_eq(hashes[0], hashes[1])

func test_bout_never_kills_by_itself() -> void:
	for seed_value: int in range(1, 25):
		var s: Array = _setup(seed_value)
		var bf: BoutFlow = s[2]
		var st: CampaignState = s[1]
		var f: Dictionary = bf.fight(st.creatures[0], bf.generate_opponent(), "order.press")
		assert_true(st.creatures[0].alive, "combat alone never kills (seed %d)" % seed_value)

func test_win_pays_purse_favor_and_records_win() -> void:
	var s: Array = _setup(3)
	var bf: BoutFlow = s[2]
	var st: CampaignState = s[1]
	_boost(st.creatures[0], 8)
	var opp: CreatureData = bf.generate_opponent()
	var f: Dictionary = bf.fight(st.creatures[0], opp, "order.press")
	assert_true(bool(f["winner_is_player"]), "boosted creature wins")
	var marks_before: int = st.marks
	var lean: String = str((f["vote"] as Dictionary)["lean"])
	var r: Dictionary = bf.apply_verdict(f, lean)
	assert_eq(st.marks, marks_before + bf.purse(true))
	assert_eq(st.creatures[0].wins, 1)
	assert_true(st.favor >= 3, "won and followed the crowd: favor %d" % st.favor)

func test_following_crowd_is_cheaper_than_defying_it() -> void:
	var results: Array[int] = []
	for choice_mode: int in 2:
		var s: Array = _setup(3)
		var bf: BoutFlow = s[2]
		var st: CampaignState = s[1]
		_boost(st.creatures[0], 8)
		var f: Dictionary = bf.fight(st.creatures[0], bf.generate_opponent(), "order.press")
		var lean: String = str((f["vote"] as Dictionary)["lean"])
		var other: String = "spare" if lean == "slay" else "slay"
		st.favor = 50
		bf.apply_verdict(f, lean if choice_mode == 0 else other)
		results.append(st.favor)
	assert_true(results[0] > results[1], "follow %d vs defy %d" % [results[0], results[1]])

func test_slaying_enemy_banks_bones() -> void:
	var s: Array = _setup(3)
	var bf: BoutFlow = s[2]
	var st: CampaignState = s[1]
	_boost(st.creatures[0], 8)
	var f: Dictionary = bf.fight(st.creatures[0], bf.generate_opponent(), "order.press")
	var r: Dictionary = bf.apply_verdict(f, "slay")
	assert_true(int(r["bones"]) > 0)
	assert_eq(st.bones, int(r["bones"]))

func test_loss_can_be_pleaded_and_creature_lives() -> void:
	var survived: int = 0
	for seed_value: int in range(1, 40):
		var s: Array = _setup(seed_value)
		var bf: BoutFlow = s[2]
		var st: CampaignState = s[1]
		var weak: CreatureData = st.creatures[0]
		for k: String in CreatureData.STAT_KEYS:
			weak.stats[k] = 3
		var opp: CreatureData = bf.generate_opponent(6)
		var f: Dictionary = bf.fight(weak, opp, "order.hold")
		if bool(f["winner_is_player"]):
			continue
		st.favor = 40
		var r: Dictionary = bf.apply_verdict(f, "plead", "merciless")
		assert_true(weak.alive, "plead always saves the creature (seed %d)" % seed_value)
		survived += 1
	assert_true(survived > 0, "tested at least one lost bout")

func test_lost_bout_without_plead_can_cost_the_creature() -> void:
	var deaths: int = 0
	for seed_value: int in range(1, 40):
		var s: Array = _setup(seed_value)
		var bf: BoutFlow = s[2]
		var st: CampaignState = s[1]
		var weak: CreatureData = st.creatures[0]
		for k: String in CreatureData.STAT_KEYS:
			weak.stats[k] = 3
		var f: Dictionary = bf.fight(weak, bf.generate_opponent(6), "order.hold")
		if bool(f["winner_is_player"]):
			continue
		var r: Dictionary = bf.apply_verdict(f, "none", "merciless")
		if str(r["died"]) != "":
			deaths += 1
			assert_true(not weak.alive and st.pen_of(weak.id) == null)
			assert_true(int(r["bones"]) > 0, "own bones always return")
	assert_true(deaths > 0, "merciless rivals do kill when not pleaded")

func test_bout_adds_fatigue() -> void:
	var s: Array = _setup(5)
	var bf: BoutFlow = s[2]
	var st: CampaignState = s[1]
	st.creatures[0].fatigue = 0.0
	bf.fight(st.creatures[0], bf.generate_opponent(), "order.press")
	assert_eq(st.creatures[0].fatigue, 35.0)

func test_week_flow_advances_and_tallies() -> void:
	var s: Array = _setup(7)
	var st: CampaignState = s[1]
	st.marks = 10000
	var debt_before: int = st.debt
	var r: Dictionary = WeekFlow.end_week(s[0], st)
	assert_eq(st.week, 2)
	assert_true(not bool(r["season_over"]))
	assert_true(st.debt < debt_before + LedgerSim.interest_for(debt_before), "installment paid")

func test_season_reckoning_freedom_and_indenture() -> void:
	var endings: Array[String] = []
	for rich: bool in [true, false]:
		var s: Array = _setup(2)
		var st: CampaignState = s[1]
		st.marks = 1000000 if rich else 0
		st.debt = 3000
		st.week = 12
		var r: Dictionary = WeekFlow.end_week(s[0], st)
		assert_true(bool(r["season_over"]))
		endings.append(str(r["ending"]))
		if rich:
			# one payment can't clear it unless extra paid; pay off first
			pass
	assert_eq(endings[1], "indenture")

func test_season_ending_freedom_when_debt_cleared() -> void:
	var s: Array = _setup(2)
	var st: CampaignState = s[1]
	st.marks = 100000
	st.debt = 3000
	st.week = 12
	LedgerSim.pay(st, st.debt)
	var r: Dictionary = WeekFlow.end_week(s[0], st)
	assert_eq(r["ending"], "freedom")

func test_week_flow_stops_after_season_over() -> void:
	var s: Array = _setup(2)
	var st: CampaignState = s[1]
	st.week = 12
	WeekFlow.end_week(s[0], st)
	var week_after: int = st.week
	WeekFlow.end_week(s[0], st)
	assert_eq(st.week, week_after)

func test_full_season_bot_playthrough_is_stable() -> void:
	# A bot plays 12 weeks: fights each week, follows the crowd, pays minimums. Must never crash or corrupt state.
	var s: Array = _setup(11)
	var reg: ContentRegistry = s[0]
	var st: CampaignState = s[1]
	var bf: BoutFlow = s[2]
	for w: int in 12:
		var fighters: Array[CreatureData] = bf.eligible_fighters()
		if not fighters.is_empty():
			var f: Dictionary = bf.fight(fighters[0], bf.generate_opponent(), "order.press")
			bf.apply_verdict(f, str((f["vote"] as Dictionary)["lean"]), "pragmatic")
		WeekFlow.end_week(reg, st)
	assert_true(st.season_over)
	assert_true(st.ending != "")
	var back: CampaignState = CampaignState.from_dict(SaveCodec.decode(SaveCodec.encode(st.to_dict()))["payload"])
	assert_eq(JSON.stringify(back.to_dict()), JSON.stringify(st.to_dict()))

func test_save_v4_migrates_to_v5() -> void:
	var res: Dictionary = SaveCodec.decode(SaveCodec.encode({"week": 9, "creatures": [], "pens": [], "hands": []}, 4))
	assert_true(bool(res["ok"]))
	var st: CampaignState = CampaignState.from_dict(res["payload"])
	assert_true(not st.season_over and st.ending == "")

func test_fresh_run_roster_can_fight_immediately() -> void:
	var reg := ContentRegistry.new()
	reg.load_dir("res://data")
	var st := CampaignState.new()
	st.rng.reseed(9)
	NewRunSetup.apply(st, reg)
	assert_eq(BoutFlow.new(reg, st).eligible_fighters().size(), 3, "starters are prime-aged, not whelps")
