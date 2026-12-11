extends TestCase

func _setup(seed_value: int = 1) -> Array:
	var reg := ContentRegistry.new()
	reg.load_dir("res://data")
	var st := CampaignState.new()
	st.rng.reseed(seed_value)
	NewRunSetup.apply(st, reg)
	st.marks = 2000
	st.bones = 100
	return [reg, st]

func test_buy_upgrade_charges_and_applies() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	var r: Dictionary = Workshop.buy_upgrade(s[0], st, "pen_a", "upgrade.reinforced_walls")
	assert_true(bool(r["ok"]))
	assert_eq(st.marks, 1880)
	assert_eq(st.bones, 96)
	assert_true(st.pens[0].upgrades.has("reinforced_walls"))

func test_upgrade_cannot_be_bought_twice_or_unaffordably() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	Workshop.buy_upgrade(s[0], st, "pen_a", "upgrade.warding_bells")
	assert_eq(Workshop.buy_upgrade(s[0], st, "pen_a", "upgrade.warding_bells")["error"], "already_owned")
	st.marks = 10
	assert_eq(Workshop.buy_upgrade(s[0], st, "pen_b", "upgrade.warding_bells")["error"], "cannot_afford")

func test_pen_expansion_doubles_capacity_to_cap() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	Workshop.buy_upgrade(s[0], st, "pen_a", "upgrade.pen_expansion")
	assert_eq(st.pens[0].size_su, 8)
	Workshop.buy_upgrade(s[0], st, "pen_a", "upgrade.pen_expansion")
	assert_eq(st.pens[0].size_su, 16)
	assert_eq(Workshop.buy_upgrade(s[0], st, "pen_a", "upgrade.pen_expansion")["error"], "max_size")

func test_valve_requires_upgrade_and_is_clamped() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	assert_eq(Workshop.set_valve(st, "pen_a", 1)["error"], "needs_valve")
	Workshop.buy_upgrade(s[0], st, "pen_a", "upgrade.marrow_valve")
	Workshop.set_valve(st, "pen_a", 1)
	Workshop.set_valve(st, "pen_a", 1)
	assert_eq(st.pens[0].valve, 20.0)
	Workshop.set_valve(st, "pen_a", -1)
	Workshop.set_valve(st, "pen_a", -1)
	Workshop.set_valve(st, "pen_a", -1)
	assert_eq(st.pens[0].valve, -20.0)

func test_feeding_chute_cuts_feed_cost() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	var sim := EnclosureSim.new(s[0])
	var before: int = sim.weekly_feed_cost(st)
	for p: PenData in st.pens:
		Workshop.buy_upgrade(s[0], st, p.id, "upgrade.feeding_chute")
	assert_true(sim.weekly_feed_cost(st) < before)

func test_training_ring_lowers_fatigue_cost() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	var sim := EnclosureSim.new(s[0])
	var c: CreatureData = st.find_creature(st.pens[0].resident_ids[0])
	c.fatigue = 0.0
	Workshop.buy_upgrade(s[0], st, "pen_a", "upgrade.training_ring")
	sim.train(st, c.id, "mig")
	assert_eq(c.fatigue, 7.0)

func test_growth_serum_raises_stat_once_per_cooldown() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	var c: CreatureData = st.creatures[0]
	c.quality = 1.2
	var before: int = c.stat("mig")
	assert_true(bool(Workshop.use_serum(s[0], st, c.id, "serum.growth_mig")["ok"]))
	assert_eq(c.stat("mig"), before + 1)
	assert_eq(Workshop.use_serum(s[0], st, c.id, "serum.growth_mig")["error"], "cooldown")
	st.week += 4
	assert_true(bool(Workshop.use_serum(s[0], st, c.id, "serum.growth_mig")["ok"]))

func test_growth_serum_respects_potential_cap() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	var c: CreatureData = st.creatures[0]
	c.stats["mig"] = 99
	assert_eq(Workshop.use_serum(s[0], st, c.id, "serum.growth_mig")["error"], "at_potential")
	assert_eq(st.bones, 100, "no bones spent on a refused serum")

func test_care_serums() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	var c: CreatureData = st.creatures[0]
	c.stress = 50.0
	Workshop.use_serum(s[0], st, c.id, "serum.stillness")
	assert_eq(c.stress, 20.0)
	c.temper = 20.0
	Workshop.use_serum(s[0], st, c.id, "serum.calm")
	assert_eq(c.temper, 0.0)
	assert_eq(Workshop.use_serum(s[0], st, c.id, "serum.mending")["error"], "nothing_to_mend")
	c.wounds = 1
	assert_true(bool(Workshop.use_serum(s[0], st, c.id, "serum.mending")["ok"]))
	assert_eq(c.wounds, 0)

func test_lethe_clears_grudges() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	var c: CreatureData = st.creatures[0]
	assert_eq(Workshop.use_serum(s[0], st, c.id, "serum.lethe")["error"], "nothing_to_clear")
	c.grudges = {"opp_1": 3}
	Workshop.use_serum(s[0], st, c.id, "serum.lethe")
	assert_true(c.grudges.is_empty())

func test_serum_needs_bones() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	st.bones = 3
	assert_eq(Workshop.use_serum(s[0], st, st.creatures[0].id, "serum.mending")["error"], "cannot_afford")

func test_sell_bones_five_marks_each() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	var marks_before: int = st.marks
	assert_eq(Workshop.sell_bones(st, 10), 50)
	assert_eq(st.marks, marks_before + 50)
	assert_eq(st.bones, 90)
	assert_eq(Workshop.sell_bones(st, 9999), 450)

func test_upgrades_and_growth_survive_save_roundtrip() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[1]
	Workshop.buy_upgrade(s[0], st, "pen_a", "upgrade.watch_slit")
	st.creatures[0].quality = 1.2
	Workshop.use_serum(s[0], st, st.creatures[0].id, "serum.growth_vig")
	var back: CampaignState = CampaignState.from_dict(SaveCodec.decode(SaveCodec.encode(st.to_dict()))["payload"])
	assert_eq(JSON.stringify(back.to_dict()), JSON.stringify(st.to_dict()))
	assert_true(back.pens[0].upgrades.has("watch_slit"))

func test_all_workshop_names_localized() -> void:
	var errs: Array[String] = []
	var en: Dictionary = {}
	for path: String in L10n.all_csv_paths():
		en.merge(L10n.parse_csv(FileAccess.get_file_as_string(path), errs)["en"])
	var reg := ContentRegistry.new()
	reg.load_dir("res://data")
	for t: String in ["upgrade", "serum"]:
		for id: String in reg.ids(t):
			assert_true(en.has(str(reg.get_entry(t, id)["name_key"])), id)
