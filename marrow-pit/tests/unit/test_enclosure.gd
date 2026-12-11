extends TestCase

var reg: ContentRegistry

func _setup(seed_value: int = 1) -> Array:
	reg = ContentRegistry.new()
	reg.load_dir("res://data")
	var st := CampaignState.new()
	st.rng.reseed(seed_value)
	NewRunSetup.apply(st, reg)
	return [st, EnclosureSim.new(reg)]

func _types(log: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for e: Dictionary in log:
		out.append(str(e["type"]))
	return out

func test_new_run_has_three_pens_and_roster() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[0]
	assert_eq(st.pens.size(), 3)
	assert_eq(st.creatures.size(), 3)
	for c: CreatureData in st.creatures:
		assert_true(st.pen_of(c.id) != null, "creature housed")

func test_creature_factory_rolls_within_bounds() -> void:
	var s: Array = _setup(4)
	var st: CampaignState = s[0]
	for c: CreatureData in st.creatures:
		assert_true(c.quality >= 0.8 and c.quality <= 1.2)
		for k: String in CreatureData.STAT_KEYS:
			assert_true(c.stat(k) >= 0)

func test_pen_adjacency_grid() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[0]
	assert_true(st.pens[0].is_adjacent(st.pens[1]), "A-B side by side")
	assert_true(st.pens[0].is_adjacent(st.pens[2]), "A-C stacked")
	assert_true(not st.pens[1].is_adjacent(st.pens[2]), "B-C diagonal")

func test_marrow_drifts_toward_target() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[0]
	var sim: EnclosureSim = s[1]
	st.pens[0].marrow = 90.0
	st.pens[0].valve = 0.0
	for p: PenData in st.pens:
		p.resident_ids.clear()
	st.creatures.clear()
	sim.advance_week(st)
	assert_true(st.pens[0].marrow < 90.0 and st.pens[0].marrow > 30.0, "drifted %f" % st.pens[0].marrow)

func test_week_advance_is_deterministic() -> void:
	var a: Array = _setup(77)
	var b: Array = _setup(77)
	var la: Array[Dictionary] = []
	var lb: Array[Dictionary] = []
	for i: int in 12:
		la.append_array((a[1] as EnclosureSim).advance_week(a[0]))
		lb.append_array((b[1] as EnclosureSim).advance_week(b[0]))
	assert_eq(JSON.stringify(la), JSON.stringify(lb), "same event log")
	assert_eq(JSON.stringify((a[0] as CampaignState).to_dict()), JSON.stringify((b[0] as CampaignState).to_dict()))

func test_no_mutation_below_marrow_20() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[0]
	var sim: EnclosureSim = s[1]
	st.pens[0].marrow = 10.0
	var c: CreatureData = st.find_creature(st.pens[0].resident_ids[0])
	assert_eq(sim.mutation_chance(st, st.pens[0], c), 0.0)

func test_mutation_chance_rises_with_marrow_and_caps() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[0]
	var sim: EnclosureSim = s[1]
	var c: CreatureData = st.find_creature(st.pens[0].resident_ids[0])
	c.age_weeks = 20
	st.pens[0].marrow = 40.0
	var lo: float = sim.mutation_chance(st, st.pens[0], c)
	st.pens[0].marrow = 100.0
	var hi: float = sim.mutation_chance(st, st.pens[0], c)
	assert_true(hi > lo)
	assert_true(hi <= 0.30)

func test_high_marrow_drains_lifespan() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[0]
	var sim: EnclosureSim = s[1]
	var pen: PenData = st.pens[0]
	pen.valve = 100.0
	var c: CreatureData = st.find_creature(pen.resident_ids[0])
	for i: int in 6:
		sim.advance_week(st)
	assert_true(c.lifespan_drain > 0.0, "drain %f" % c.lifespan_drain)

func test_final_weeks_warning_precedes_age_death() -> void:
	var s: Array = _setup(9)
	var st: CampaignState = s[0]
	var sim: EnclosureSim = s[1]
	var c: CreatureData = st.creatures[0]
	c.age_weeks = c.lifespan_weeks - 6
	var warned: bool = false
	var died: bool = false
	for i: int in 12:
		var log: Array[Dictionary] = sim.advance_week(st)
		for e: Dictionary in log:
			if e["type"] == "final_weeks" and e["creature_id"] == c.id:
				warned = true
			if e["type"] == "creature_died" and e["creature_id"] == c.id:
				assert_true(warned, "died without a Final Weeks warning")
				died = true
	assert_true(died, "creature eventually died of age")

func test_sudden_lifespan_loss_still_gets_grace_warning() -> void:
	var s: Array = _setup(9)
	var st: CampaignState = s[0]
	var sim: EnclosureSim = s[1]
	var c: CreatureData = st.creatures[0]
	c.age_weeks = c.lifespan_weeks + 3   # far past due, never warned
	var log: Array[Dictionary] = sim.advance_week(st)
	assert_true("final_weeks" in _types(log))
	assert_true(c.alive, "survives the warning week")
	log = sim.advance_week(st)
	assert_true(not c.alive, "dies the week after the warning")

func test_overcrowding_adds_stress() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[0]
	var sim: EnclosureSim = s[1]
	var pen: PenData = st.pens[2]  # 2 SU
	for c: CreatureData in st.creatures:
		st.pen_of(c.id).resident_ids.erase(c.id)
		pen.resident_ids.append(c.id)
		c.stress = 0.0
	assert_true(sim.occupancy(st, pen) > 1.0)
	sim.advance_week(st)
	var any_stressed: bool = false
	for c: CreatureData in st.creatures:
		if c.stress > 0.0:
			any_stressed = true
	assert_true(any_stressed)

func test_breach_is_never_a_surprise() -> void:
	# Across many seeds, a breach must always be preceded by signs the week before.
	for seed_value: int in range(1, 40):
		var s: Array = _setup(seed_value)
		var st: CampaignState = s[0]
		var sim: EnclosureSim = s[1]
		for c: CreatureData in st.creatures:
			c.stress = 90.0
		var signs: Dictionary = {}
		for w: int in 10:
			for e: Dictionary in sim.advance_week(st):
				if e["type"] == "breach_signs":
					signs[e["pen_id"]] = true
				if e["type"] == "breach":
					assert_true(signs.has(e["pen_id"]), "breach without signs seed %d" % seed_value)
				for c: CreatureData in st.creatures:
					c.stress = 90.0

func test_reinforce_reduces_breaches() -> void:
	var breaches: Array[int] = [0, 0]
	for mode: int in 2:
		for seed_value: int in range(1, 60):
			var s: Array = _setup(seed_value)
			var st: CampaignState = s[0]
			var sim: EnclosureSim = s[1]
			st.pens[0].signs = true
			if mode == 1:
				sim.reinforce(st, "pen_a")
			sim.advance_week(st)
			if st.pending_breaches.has("pen_a"):
				breaches[mode] += 1
	assert_true(breaches[1] < breaches[0], "reinforced %d vs plain %d" % [breaches[1], breaches[0]])

func test_seal_and_drive_never_kill() -> void:
	for seed_value: int in range(1, 30):
		var s: Array = _setup(seed_value)
		var st: CampaignState = s[0]
		var sim: EnclosureSim = s[1]
		st.pending_breaches.append("pen_a")
		var before: int = st.pens[0].resident_ids.size()
		sim.respond_to_breach(st, "pen_a", "seal")
		assert_eq(st.pens[0].resident_ids.size(), before, "no deaths on seal")
		assert_true(st.pending_breaches.is_empty())

func test_keeper_actions_spend_budget() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[0]
	var sim: EnclosureSim = s[1]
	var id: String = st.creatures[0].id
	for i: int in 5:
		assert_true(bool(sim.handle(st, id)["ok"]))
	assert_eq(st.actions_left, 0)
	assert_eq(sim.handle(st, id)["error"], "no_actions")
	sim.advance_week(st)
	assert_eq(st.actions_left, 5)

func test_handle_builds_bond_and_lowers_stress() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[0]
	var sim: EnclosureSim = s[1]
	var c: CreatureData = st.creatures[0]
	c.stress = 30.0
	sim.handle(st, c.id)
	assert_true(c.keeper_bond >= 3 and c.stress == 20.0)

func test_move_respects_capacity() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[0]
	var sim: EnclosureSim = s[1]
	var big: CreatureData = st.creatures[2]  # boar, 2 SU
	st.pens[2].resident_ids.clear()
	assert_true(bool(sim.move(st, big.id, "pen_c")["ok"]))
	var other: CreatureData = st.creatures[0]
	assert_eq(sim.move(st, other.id, "pen_c")["error"], "pen_full")

func test_lean_ration_blocks_training() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[0]
	var sim: EnclosureSim = s[1]
	var c: CreatureData = st.creatures[0]
	sim.set_ration(st, c.id, "ration.lean")
	assert_eq(sim.train(st, c.id, "mig")["error"], "ration_too_lean")

func test_feed_cost_scales_with_ration() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[0]
	var sim: EnclosureSim = s[1]
	var base: int = sim.weekly_feed_cost(st)
	for c: CreatureData in st.creatures:
		c.ration_id = "ration.rich"
	assert_true(sim.weekly_feed_cost(st) > base)

func test_habitat_mutation_from_imprint() -> void:
	var s: Array = _setup(3)
	var st: CampaignState = s[0]
	var sim: EnclosureSim = s[1]
	var c: CreatureData = st.find_creature(st.pens[0].resident_ids[0])
	c.mutation_ids = ["mutation.hooked_maw"]   # weapon category
	c.lifespan_weeks = 500
	st.pens[0].imprint["weapon"] = 95.0
	sim.advance_week(st)
	assert_true(st.pens[0].habitat_mutations.size() >= 1, "pen mutated")

func test_neighbor_pressure_packmates_soothe() -> void:
	var s: Array = _setup()
	var st: CampaignState = s[0]
	var sim: EnclosureSim = s[1]
	var hound: CreatureData = st.find_creature(st.pens[0].resident_ids[0])
	# pen B holds the other hound (adjacent to A) -> packmate relief
	assert_true(sim.neighbor_pressure(st, st.pens[0], hound) <= 0.0)

func test_save_v1_migrates_to_v2() -> void:
	var v1: Dictionary = {"week": 3, "debt": 100, "creatures": [{"id": "c_1", "species_id": "creature.ash_hound"}], "next_id": 2}
	var res: Dictionary = SaveCodec.decode(SaveCodec.encode(v1, 1))
	assert_true(bool(res["ok"]) and bool(res["migrated"]))
	var st: CampaignState = CampaignState.from_dict(res["payload"])
	assert_eq(st.pens.size(), 3)
	assert_eq(st.week, 3)
	assert_eq(st.creatures[0].ration_id, "ration.standard")

func test_save_roundtrip_with_pens_and_meters() -> void:
	var s: Array = _setup(11)
	var st: CampaignState = s[0]
	(s[1] as EnclosureSim).advance_week(st)
	var back: CampaignState = CampaignState.from_dict(SaveCodec.decode(SaveCodec.encode(st.to_dict()))["payload"])
	assert_eq(JSON.stringify(back.to_dict()), JSON.stringify(st.to_dict()))
