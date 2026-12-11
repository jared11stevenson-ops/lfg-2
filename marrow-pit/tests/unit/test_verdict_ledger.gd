extends TestCase

func _setup(seed_value: int = 1) -> Array:
	var reg := ContentRegistry.new()
	reg.load_dir("res://data")
	var st := CampaignState.new()
	st.rng.reseed(seed_value)
	NewRunSetup.apply(st, reg)
	return [reg, st]

func test_kill_pressure_baseline_and_modifiers() -> void:
	assert_eq(VerdictSim.kill_pressure({}), 40.0)
	assert_eq(VerdictSim.kill_pressure({"heat": 100}), 70.0)
	assert_eq(VerdictSim.kill_pressure({"crit_blow": true, "loser_abhorrent": true}), 65.0)
	assert_eq(VerdictSim.kill_pressure({"loser_valiant": true, "winner_spared": true}), 20.0)
	assert_eq(VerdictSim.kill_pressure({"loser_renown": 40}), 30.0)

func test_vote_is_seeded_and_bounded() -> void:
	var a: Dictionary = VerdictSim.crowd_vote({"heat": 50}, RngStream.new(3))
	var b: Dictionary = VerdictSim.crowd_vote({"heat": 50}, RngStream.new(3))
	assert_eq(a["vote"], b["vote"])
	var rng := RngStream.new(8)
	for i: int in 500:
		var v: float = VerdictSim.crowd_vote({"heat": 100, "patron_pressure": 10}, rng)["vote"]
		assert_true(v >= 0.0 and v <= 100.0)

func test_vote_noise_is_roughly_sigma_6() -> void:
	var rng := RngStream.new(21)
	var sum_sq: float = 0.0
	for i: int in 4000:
		var d: float = float(VerdictSim.crowd_vote({}, rng)["vote"]) - 40.0
		sum_sq += d * d
	var sd: float = sqrt(sum_sq / 4000.0)
	assert_true(sd > 5.0 and sd < 7.0, "sd %f" % sd)

func test_favor_rules_match_gdd_table() -> void:
	assert_eq(VerdictSim.favor_for_choice("slay", 70.0, "slay"), 1)
	assert_eq(VerdictSim.favor_for_choice("spare", 64.0, "slay"), -9, "K 64 costs -9")
	assert_eq(VerdictSim.favor_for_choice("slay", 30.0, "spare"), -14, "Butcher stain")
	assert_eq(VerdictSim.favor_for_win(60.0), 4)
	assert_eq(VerdictSim.plead_cost(67.0), 14, "K 67 costs -14")

func test_mercy_costs_more_the_angrier_the_crowd() -> void:
	assert_true(VerdictSim.favor_for_choice("spare", 90.0, "slay") < VerdictSim.favor_for_choice("spare", 55.0, "slay"))

func test_favor_clamped() -> void:
	var st := CampaignState.new()
	st.favor = 95
	assert_eq(VerdictSim.apply_favor(st, 20), 100)
	assert_eq(VerdictSim.apply_favor(st, -500), 0)

func test_plead_always_succeeds_and_pays_shortfall() -> void:
	var st := CampaignState.new()
	st.favor = 3
	st.marks = 100
	st.debt = 1000
	var r: Dictionary = VerdictSim.plead(st, 67.0)   # cost 14: 3 favor + 11 short
	assert_true(bool(r["spared"]))
	assert_eq(st.favor, 0)
	assert_eq(r["marks_paid"], 100)           # only 5 points affordable at 20 marks
	assert_eq(st.marks, 0)
	assert_eq(r["debt_added"], 600)           # remaining 6 points x 100
	assert_eq(st.debt, 1600)

func test_plead_with_full_favor_costs_only_favor() -> void:
	var st := CampaignState.new()
	st.favor = 50
	st.marks = 10
	VerdictSim.plead(st, 60.0)
	assert_eq(st.marks, 10)
	assert_true(st.favor < 50)

func test_opponent_dispositions() -> void:
	assert_eq(VerdictSim.opponent_decision("merciless", 40.0), "slay")
	assert_eq(VerdictSim.opponent_decision("pragmatic", 50.0), "spare")
	assert_eq(VerdictSim.opponent_decision("pragmatic", 51.0), "slay")
	assert_eq(VerdictSim.opponent_decision("merciful", 99.0), "spare")

func test_bone_yield_formula() -> void:
	assert_eq(VerdictSim.bone_yield(8, 0, 0, false), 8)
	assert_eq(VerdictSim.bone_yield(8, 2, 4, false), 14)     # 8 * (1 + .5 + .2) = 13.6
	assert_eq(VerdictSim.bone_yield(10, 0, 0, true), 15)

func test_appraisal_unmutated_hound_is_120() -> void:
	var s: Array = _setup()
	var c: CreatureData = CreatureData.new()
	c.species_id = "creature.ash_hound"
	c.lifespan_weeks = 36
	c.age_weeks = 12     # prime
	assert_eq(VerdictSim.appraisal(s[0], c), 120)

func test_slay_removes_from_pen_and_yields_bones() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	var c: CreatureData = st.creatures[0]
	var bones: int = VerdictSim.slay(s[0], st, c, "verdict")
	assert_true(not c.alive and st.pen_of(c.id) == null)
	assert_true(bones >= 1)

func test_ceremony_grind_keep_sow() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	var c: CreatureData = st.creatures[0]
	c.mutation_ids = ["mutation.bone_spurs"]
	var g: Dictionary = VerdictSim.ceremony(s[0], st, c, 9, "grind", "Fought well", "verdict")
	assert_eq(st.bones, 9)
	var k: Dictionary = VerdictSim.ceremony(s[0], st, c, 9, "keep", "A very long epitaph that exceeds the limit", "verdict")
	assert_true(bool(k["trophy"]) and st.trophies.size() == 1)
	assert_eq((st.hall_of_bones[1]["epitaph"] as String).length(), 24)
	VerdictSim.ceremony(s[0], st, c, 9, "sow", "Rest", "age")
	assert_eq(st.pens[0].imprint["carapace"], 60.0)
	assert_eq(st.hall_of_bones.size(), 3)

func test_gdd_worked_example_four_week_balance() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	st.debt = 4500
	st.marks = 100000
	st.creatures.clear()
	for w: int in range(1, 5):
		st.week = w
		LedgerSim.tally(s[0], st)
	assert_eq(st.debt, 4227, "GDD 9.9: 4,500 -> 4,227 after four minimum payments")

func test_installment_schedule() -> void:
	assert_eq(LedgerSim.minimum_due(1), 200)
	assert_eq(LedgerSim.minimum_due(5), 300)
	assert_eq(LedgerSim.minimum_due(9), 400)

func test_extra_payment_reduces_debt_and_counts() -> void:
	var st := CampaignState.new()
	st.debt = 1000
	st.marks = 500
	assert_eq(LedgerSim.pay(st, 300), 300)
	assert_eq(st.debt, 700)
	assert_eq(LedgerSim.pay(st, 9999), 200, "limited by marks")

func test_missed_payment_issues_notice_then_arms_claim() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	st.marks = 0
	st.week = 1
	var t1: Dictionary = LedgerSim.tally(s[0], st)
	assert_eq(t1["notice"], 1)
	assert_true(not st.claim_armed, "no claim after first miss")
	assert_eq(st.creatures.size(), 3)
	var t2: Dictionary = LedgerSim.tally(s[0], st)
	assert_eq(t2["notice"], 2)
	assert_true(st.claim_armed, "claim armed, triggers next tally only")
	for c: CreatureData in st.creatures:
		assert_true(c.alive, "nothing seized yet")

func test_claim_takes_highest_appraisal_on_next_tally() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	var rich: CreatureData = st.creatures[2]
	rich.species_id = "creature.pale_stag"
	rich.lifespan_weeks = 52
	rich.age_weeks = 20
	st.marks = 0
	LedgerSim.tally(s[0], st)
	LedgerSim.tally(s[0], st)
	var t3: Dictionary = LedgerSim.tally(s[0], st)
	assert_eq((t3["claim"] as Dictionary)["type"], "claimed")
	assert_true(not rich.alive)

func test_claim_never_takes_only_creature() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	while st.creatures.size() > 1:
		st.creatures.pop_back()
	st.claim_armed = true
	st.marks = 0
	var t: Dictionary = LedgerSim.tally(s[0], st)
	assert_eq((t["claim"] as Dictionary)["type"], "writ_of_service")
	assert_true(st.creatures[0].alive)

func test_paying_clears_notices() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	st.marks = 0
	LedgerSim.tally(s[0], st)
	st.marks = 5000
	var t: Dictionary = LedgerSim.tally(s[0], st)
	assert_eq(t["notice"], 0)
	assert_eq(st.missed_tallies, 0)
	assert_eq(st.shortfall, 0)

func test_late_fee_is_ten_percent_of_carried_shortfall() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	st.marks = 0
	LedgerSim.tally(s[0], st)      # shortfall 200
	var t: Dictionary = LedgerSim.tally(s[0], st)
	assert_eq(t["late_fee"], 20)

func test_bone_bond_and_substitute_avoid_claim() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	st.claim_armed = true
	var target: CreatureData = LedgerSim.claim_target(s[0], st)
	var bond: int = int(ceil(0.5 * float(VerdictSim.appraisal(s[0], target))))
	st.bones = bond - 1
	assert_true(not LedgerSim.avoid_claim(s[0], st))
	st.bones = bond
	assert_true(LedgerSim.avoid_claim(s[0], st))
	assert_true(not st.claim_armed and st.bones == 0)

func test_save_v3_migrates_to_v4() -> void:
	var res: Dictionary = SaveCodec.decode(SaveCodec.encode({"week": 6, "creatures": [], "pens": [], "hands": []}, 3))
	assert_true(bool(res["ok"]))
	var st: CampaignState = CampaignState.from_dict(res["payload"])
	assert_eq(st.missed_tallies, 0)
	assert_true(st.trophies.is_empty())

func test_save_roundtrip_with_hall_and_notices() -> void:
	var s: Array = _setup(5)
	var st: CampaignState = s[1]
	st.hall_of_bones.append({"name": "Ash", "epitaph": "Good dog", "week": 3, "cause": "verdict"})
	st.shortfall = 40
	st.claim_armed = true
	var back: CampaignState = CampaignState.from_dict(SaveCodec.decode(SaveCodec.encode(st.to_dict()))["payload"])
	assert_eq(JSON.stringify(back.to_dict()), JSON.stringify(st.to_dict()))
