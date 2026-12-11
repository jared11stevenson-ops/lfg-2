extends TestCase

func _setup(seed_value: int = 1) -> Array:
	var reg := ContentRegistry.new()
	reg.load_dir("res://data")
	var st := CampaignState.new()
	st.rng.reseed(seed_value)
	NewRunSetup.apply(st, reg)
	return [reg, st]

func test_patrons_appear_at_favor_thresholds() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	assert_eq(PatronSim.active(s[0], st).size(), 0)
	st.favor = 10
	assert_eq(PatronSim.active(s[0], st).size(), 1)
	st.favor = 50
	assert_eq(PatronSim.active(s[0], st).size(), 3)

func test_stipend_sums_active_patrons() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	st.favor = 25
	assert_eq(PatronSim.weekly_stipend(s[0], st), 65)
	st.favor = 100
	assert_eq(PatronSim.weekly_stipend(s[0], st), 135)

func test_crowd_pressure_is_clamped() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	st.favor = 100
	var p: float = PatronSim.crowd_pressure(s[0], st)
	assert_true(p >= -10.0 and p <= 10.0)
	assert_eq(p, 6.0)   # -6 + 8 + 4

func test_patron_pressure_changes_kill_pressure() -> void:
	var k0: float = VerdictSim.kill_pressure({"patron_pressure": 0.0})
	var k1: float = VerdictSim.kill_pressure({"patron_pressure": 8.0})
	assert_eq(k1 - k0, 8.0)

func test_week_flow_pays_stipend() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	st.favor = 25
	st.marks = 1000
	var r: Dictionary = WeekFlow.end_week(s[0], st)
	assert_eq(r["stipend"], 65)

func test_titles_granted_at_win_thresholds() -> void:
	var c := CreatureData.new()
	c.wins = 2
	assert_eq(CareerSim.update_titles(c).size(), 0)
	c.wins = 3
	assert_eq(CareerSim.update_titles(c), ["TITLE_PIT_FIGHTER"])
	c.wins = 10
	assert_eq(CareerSim.update_titles(c).size(), 2)
	assert_eq(CareerSim.update_titles(c).size(), 0, "titles are granted once")
	assert_eq(c.titles.size(), 3)

func test_bout_win_can_grant_title() -> void:
	var s: Array = _setup(3)
	var st: CampaignState = s[1]
	var bf := BoutFlow.new(s[0], st)
	var c: CreatureData = st.creatures[0]
	c.wins = 2
	for k: String in CreatureData.STAT_KEYS:
		c.stats[k] = c.stat(k) + 8
	var f: Dictionary = bf.fight(c, bf.generate_opponent(), "order.press")
	assert_true(bool(f["winner_is_player"]))
	bf.apply_verdict(f, "spare")
	assert_true(c.titles.has("TITLE_PIT_FIGHTER"))

func test_retire_requires_waning_age() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	var c: CreatureData = st.creatures[0]
	c.age_weeks = 5
	assert_eq(CareerSim.retire(s[0], st, c)["error"], "too_young")
	assert_true(c.alive)

func test_retire_pays_out_and_leaves_hall_entry() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	var c: CreatureData = st.creatures[0]
	c.age_weeks = int(float(c.lifespan_weeks) * 0.7)
	c.wins = 4
	var marks_before: int = st.marks
	var r: Dictionary = CareerSim.retire(s[0], st, c)
	assert_true(bool(r["ok"]))
	assert_true(int(r["payout"]) > 0)
	assert_eq(st.marks, marks_before + int(r["payout"]))
	assert_true(not c.alive and st.pen_of(c.id) == null)
	assert_eq(st.hall_of_bones[st.hall_of_bones.size() - 1]["cause"], "retired")
	assert_true(c.titles.has("TITLE_PIT_FIGHTER"))
	assert_eq(st.pending_ceremonies.size(), 0, "retirement is not a death: no ceremony")

func test_cannot_retire_last_creature() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	for i: int in range(1, st.creatures.size()):
		st.creatures[i].alive = false
	var c: CreatureData = st.creatures[0]
	c.age_weeks = c.lifespan_weeks - 1
	assert_eq(CareerSim.retire(s[0], st, c)["error"], "last_creature")

func test_patron_names_localized_and_validated() -> void:
	var errs: Array[String] = []
	var en: Dictionary = {}
	for path: String in L10n.all_csv_paths():
		en.merge(L10n.parse_csv(FileAccess.get_file_as_string(path), errs)["en"])
	var reg := ContentRegistry.new()
	reg.load_dir("res://data")
	for id: String in reg.ids("patron"):
		var p: Dictionary = reg.get_entry("patron", id)
		assert_true(en.has(str(p["name_key"])) and en.has(str(p["likes_key"])), id)
	for k: String in CareerSim.TITLE_KEYS:
		assert_true(en.has(k), k)
