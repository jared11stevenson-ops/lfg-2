extends TestCase

func _setup(seed_value: int = 1) -> Array:
	var reg := ContentRegistry.new()
	reg.load_dir("res://data")
	var st := CampaignState.new()
	st.rng.reseed(seed_value)
	NewRunSetup.apply(st, reg)
	return [reg, st]

func test_verdict_death_queues_ceremony_with_bones() -> void:
	var s: Array = _setup(3)
	var st: CampaignState = s[1]
	var bf := BoutFlow.new(s[0], st)
	var weak: CreatureData = st.creatures[0]
	for k: String in CreatureData.STAT_KEYS:
		weak.stats[k] = 3
	var queued: bool = false
	for i: int in 30:
		var f: Dictionary = bf.fight(weak, bf.generate_opponent(6), "order.hold")
		if bool(f["winner_is_player"]):
			continue
		var r: Dictionary = bf.apply_verdict(f, "none", "merciless")
		if str(r["died"]) != "":
			assert_eq(st.pending_ceremonies.size(), 1)
			assert_eq(st.bones, 0, "bones are banked only when the ceremony resolves")
			queued = true
			break
	assert_true(queued)

func test_age_death_queues_ceremony() -> void:
	var s: Array = _setup(4)
	var st: CampaignState = s[1]
	var sim := EnclosureSim.new(s[0])
	var c: CreatureData = st.creatures[0]
	c.age_weeks = c.lifespan_weeks + 2
	c.final_warned = true
	sim.advance_week(st)
	assert_true(not c.alive)
	assert_eq(st.pending_ceremonies.size(), 1)
	assert_eq(st.pending_ceremonies[0]["cause"], "age")

func test_grind_banks_bones_and_logs_hall() -> void:
	var s: Array = _setup(4)
	var st: CampaignState = s[1]
	var c: CreatureData = st.creatures[0]
	c.alive = false
	VerdictSim.queue_ceremony(st, c, 11, "verdict")
	var r: Dictionary = VerdictSim.resolve_next_ceremony(s[0], st, "grind", "It fought.")
	assert_eq(st.bones, 11)
	assert_eq(r["bones"], 11)
	assert_true(st.pending_ceremonies.is_empty())
	assert_eq(st.hall_of_bones.size(), 1)

func test_keep_adds_trophy_without_bones() -> void:
	var s: Array = _setup(4)
	var st: CampaignState = s[1]
	var c: CreatureData = st.creatures[0]
	VerdictSim.queue_ceremony(st, c, 9, "age")
	VerdictSim.resolve_next_ceremony(s[0], st, "keep", "x")
	assert_eq(st.bones, 0)
	assert_eq(st.trophies.size(), 1)

func test_queue_is_idempotent_per_creature() -> void:
	var s: Array = _setup(4)
	var st: CampaignState = s[1]
	var c: CreatureData = st.creatures[0]
	VerdictSim.queue_ceremony(st, c, 5, "age")
	VerdictSim.queue_ceremony(st, c, 5, "age")
	assert_eq(st.pending_ceremonies.size(), 1)

func test_resolve_with_empty_queue_is_safe() -> void:
	var s: Array = _setup(4)
	assert_true((VerdictSim.resolve_next_ceremony(s[0], s[1], "grind", "") as Dictionary).is_empty())

func test_epitaph_keys_reflect_record() -> void:
	var c := CreatureData.new()
	c.lifespan_weeks = 40
	assert_eq(VerdictSim.epitaph_keys(c), ["EPITAPH_PLAIN"])
	c.wins = 4
	c.keeper_bond = 20
	c.age_weeks = 35
	var keys: Array[String] = VerdictSim.epitaph_keys(c)
	assert_true(keys.has("EPITAPH_VICTOR") and keys.has("EPITAPH_BONDED") and keys.has("EPITAPH_OLD"))

func test_epitaph_keys_are_localized() -> void:
	var errs: Array[String] = []
	var en: Dictionary = {}
	for path: String in L10n.all_csv_paths():
		en.merge(L10n.parse_csv(FileAccess.get_file_as_string(path), errs)["en"])
	for key: String in ["EPITAPH_PLAIN", "EPITAPH_VICTOR", "EPITAPH_KILLER", "EPITAPH_BONDED", "EPITAPH_MARKED", "EPITAPH_OLD"]:
		assert_true(en.has(key), key)

func test_save_v5_migrates_to_v6() -> void:
	var res: Dictionary = SaveCodec.decode(SaveCodec.encode({"week": 3, "creatures": [], "pens": [], "hands": []}, 5))
	assert_true(bool(res["ok"]))
	assert_true(CampaignState.from_dict(res["payload"]).pending_ceremonies.is_empty())

func test_pending_ceremony_survives_save_roundtrip() -> void:
	var s: Array = _setup(6)
	var st: CampaignState = s[1]
	VerdictSim.queue_ceremony(st, st.creatures[0], 7, "verdict")
	var back: CampaignState = CampaignState.from_dict(SaveCodec.decode(SaveCodec.encode(st.to_dict()))["payload"])
	assert_eq(back.pending_ceremonies.size(), 1)
	assert_eq(back.pending_ceremonies[0]["bones"], 7)
