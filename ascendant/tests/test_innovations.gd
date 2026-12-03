extends "res://tests/test_case.gd"
## EXPERIMENTAL key innovations: evolved caps for aquatic lineages.

func _species_deme(sim: EcoSim, bp: int) -> Array:
	for r in sim.pops.size():
		for d in sim.pops[r]:
			if int(sim.species[d["sp"]]["bp"]) == bp: return [d, r]
	return []

func _best_ci(bp: int, caps: Dictionary) -> float:
	var sim := EcoSim.new()
	var g := PackedFloat32Array(); g.resize(Genome.N); g.fill(0.5)
	for k in ["c_comm", "c_coop", "c_learn", "c_memory", "c_plan", "c_manip", "c_spatial", "c_curio"]: Genome.set_g(g, k, 1.0)
	Genome.set_g(g, "grip", 1.0)
	Genome.constrain(g, bp, caps)
	return sim.cog_index(g)

func test_caps_lift_the_body_plan_limits_only_by_the_bonus() -> void:
	var g := PackedFloat32Array(); g.resize(Genome.N); g.fill(1.0)
	Genome.constrain(g, Genome.BP.FISH)
	check(g[Genome.I_C_MANIP] <= Genome.MANIP_CAP[Genome.BP.FISH] + 1e-6, "plain fish manipulation is capped")
	g.fill(1.0)
	Genome.constrain(g, Genome.BP.FISH, {"manip": 0.3, "cog": 0.2})
	check(is_equal_approx(g[Genome.I_C_MANIP], Genome.MANIP_CAP[Genome.BP.FISH] + 0.3), "an evolved bonus raises the cap by exactly that much")
	check(g[Genome.I_C_COMM] <= Genome.COG_CAP[Genome.BP.FISH] + 0.2 + 1e-6, "cognition cap rises by the bonus")

func test_unlocking_makes_the_awakening_gate_reachable_for_fish_and_not_jellies() -> void:
	check(_best_ci(Genome.BP.FISH, {}) < 0.31, "plain fish are only marginally over the cognition gate even with every gene at its cap (%.4f)" % _best_ci(Genome.BP.FISH, {}))
	check(Genome.GRIP_CAP[Genome.BP.FISH] * 0.9 < 0.28 and Genome.MANIP_CAP[Genome.BP.FISH] < 0.28, "and their manipulation (grip x 0.9, or hands) stays under the 0.28 gate")
	var caps := {"cog": 0.25, "manip": 0.55, "grip": 0.2}
	check(_best_ci(Genome.BP.FISH, caps) > 0.35, "fish with shoal brains and mouth tools clear the cognition gate comfortably (%.2f)" % _best_ci(Genome.BP.FISH, caps))
	check((Genome.GRIP_CAP[Genome.BP.FISH] + 0.2) * 0.9 > 0.28, "and their grip-based manipulation clears the manipulation gate")
	check(_best_ci(Genome.BP.MEDUSA, {"cog": 0.15}) < 0.3, "jellyfish stay below the gate even with the one innovation they have")
	check(_best_ci(Genome.BP.MOLLUSC, {}) < 0.3 and _best_ci(Genome.BP.MOLLUSC, {"cog": 0.55, "manip": 0.8, "grip": 0.5}) > 0.3, "the cephalopod route lifts molluscs over the gate")

func test_progress_needs_the_conditions_and_unlock_emits_an_event_and_caps() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var hit := _species_deme(sim, Genome.BP.FISH)
	check(not hit.is_empty(), "a fish deme exists")
	var d: Dictionary = hit[0]; var sp: Dictionary = sim.species[d["sp"]]
	d["n"] = 500.0
	var g: PackedFloat32Array = d["g"]
	for t in ["c_curio", "vision", "carniv"]: Genome.set_g(g, t, 0.9)
	Genome.set_g(g, "social", 0.0); Genome.set_g(g, "c_comm", 0.0)      # shoal_minds conditions fail
	for r in sim.pops.size():      # make this deme the species' only mass so the mean is its genome
		for o in sim.pops[r]: if o["sp"] == d["sp"] and o != d: o["n"] = 0.0
	var e0 := sim.events.size()
	for i in int(float(Innovations.by_id("mouth_tools")["ticks"]) / Innovations.STEP) + 5:
		sim.tick = (i + 1) * Innovations.STEP
		Innovations.step(sim)
	check(Innovations.progress_of(sp, "mouth_tools") > 0.9 or Innovations.unlocked(sp, "mouth_tools"), "mouth tools progress while its conditions hold")
	check(Innovations.progress_of(sp, "shoal_minds") == 0.0, "an innovation whose conditions fail makes no progress")
	check(Innovations.unlocked(sp, "mouth_tools"), "enough time unlocks it")
	check(sim.events.slice(e0).any(func(e): return e["type"] == "innovation" and str(e["text"]).contains("mouth and lip tool-use")), "the unlock is announced")
	check(float((sp["caps"] as Dictionary).get("manip", 0.0)) >= 0.3 - 1e-6, "the species caps now include the manipulation bonus")

func test_progress_decays_when_conditions_fail() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var hit := _species_deme(sim, Genome.BP.FISH)
	var d: Dictionary = hit[0]; var sp: Dictionary = sim.species[d["sp"]]
	d["n"] = 500.0
	for r in sim.pops.size():
		for o in sim.pops[r]: if o["sp"] == d["sp"] and o != d: o["n"] = 0.0
	sp["innov"] = {"mouth_tools": 300.0}
	for t in ["c_curio", "vision", "carniv"]: Genome.set_g(d["g"], t, 0.0)
	for i in 10:
		sim.tick = (i + 1) * Innovations.STEP
		Innovations.step(sim)
	check(float(sp["innov"]["mouth_tools"]) < 300.0, "progress decays without the conditions")

func test_cephalopod_route_relaxes_the_shell_gradually_and_daughters_inherit() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var full: float = float(Innovations.by_id("cephalopod_route")["ticks"])
	var sp := {"innov": {"cephalopod_route": full * 0.5}}
	Innovations.recompute_caps(sp)
	check(float(sp["caps"]["armor_floor"]) < 0.45 and float(sp["caps"]["armor_floor"]) > 0.0, "half way: the armour floor is lower but not gone")
	check(float(sp["caps"]["speed_cap"]) > 0.12 and not sp["caps"].has("manip"), "speed limit relaxes before any arm bonus exists")
	sp["unlocked"] = ["cephalopod_route"]; sp["innov"]["cephalopod_route"] = full
	Innovations.recompute_caps(sp)
	check(is_equal_approx(float(sp["caps"]["manip"]), 0.8) and is_equal_approx(float(sp["caps"]["armor_floor"]), 0.0), "done: arms and no shell floor")
	var parent: int = sim.species[0]["id"]
	sim.species[parent]["caps"] = {"cog": 0.2}; sim.species[parent]["unlocked"] = ["shoal_minds"]
	var kid := sim._new_species("Test daughter", int(sim.species[parent]["bp"]), parent, "x")
	check(sim.species[kid]["caps"] == {"cog": 0.2} and sim.species[kid]["unlocked"] == ["shoal_minds"], "a daughter species keeps what its parent evolved")

func test_status_lists_the_routes_of_a_body_plan() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var hit := _species_deme(sim, Genome.BP.FISH)
	var rows := Innovations.status(sim, int(hit[0]["sp"]))
	check(rows.size() == 3, "fish have three routes (%d)" % rows.size())
	check(Innovations.applicable(Genome.BP.QUAD).is_empty(), "land mammals have none (they are not capped)")

func test_save_roundtrip_keeps_species_caps() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	sim.species[0]["caps"] = {"cog": 0.2, "manip": 0.3}; sim.species[0]["unlocked"] = ["mouth_tools"]; sim.species[0]["innov"] = {"mouth_tools": 500.0}
	var d := sim.save_dict()
	var s2 := EcoSim.new(); s2.generate(3); s2.load_dict(d)
	check(s2.species[0]["caps"] == {"cog": 0.2, "manip": 0.3} and s2.species[0]["unlocked"] == ["mouth_tools"], "caps and unlocks survive a save")

func test_needs_are_written_in_plain_words() -> void:
	var t := Innovations.needs_text(Innovations.by_id("shoal_minds"))
	check(t.contains("sociability 60%+") and t.contains("communication 35%+"), t)
	check(Innovations.needs_text(Innovations.by_id("fin_grip")).contains("speed 45% or less"), "upper limits read as 'or less'")

func test_an_unshelled_mollusc_reads_as_unshelled_in_its_phenotype() -> void:
	var r := RandomNumberGenerator.new(); r.seed = 5
	var a := Archetypes.by_id("mossnail")
	var g := Archetypes.make_genome(a, r, 0.0)
	var shelled := Phenotype.build(g, Genome.BP.MOLLUSC)
	Genome.set_g(g, "armor", 0.08)
	var bare := Phenotype.build(g, Genome.BP.MOLLUSC)
	check(float(shelled["armor"]) >= 0.3 and float(bare["armor"]) < 0.3, "the art switches on the armour value (%.2f -> %.2f)" % [shelled["armor"], bare["armor"]])
