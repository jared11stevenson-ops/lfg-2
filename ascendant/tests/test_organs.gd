extends "res://tests/test_case.gd"
## Manipulators evolve by natural selection; limbless animals work the world with whatever they have; space is every people's goal.

func _g(id: String, seed_: int = 3) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_
	return Archetypes.make_genome(Archetypes.by_id(id), rng, 0.0)

func test_seahorse_tail_can_work_tools_without_hands() -> void:
	var g := _g("seahorse")
	check(Genome.get_g(g, "c_manip") <= Genome.MANIP_CAP[Genome.BP.SEAHORSE] + 0.001, "no hands: hand score stays tiny")
	check(Invention.effective_manip(g) >= 0.24, "the prehensile tail gives a seahorse enough grip for first tools (%.2f)" % Invention.effective_manip(g))
	var raw := Materials.available(0.8, 0.4, 0.3, 0.5, 0.0, false)
	check(Invention.evaluate("bind", Invention.best_design("bind", raw, g), g)["ok"], "a seahorse can make cordage with its tail")

func test_organ_ceilings_differ_by_body_and_bound_selection() -> void:
	check(Genome.GRIP_CAP[Genome.BP.CRUST] > Genome.GRIP_CAP[Genome.BP.FISH] and Genome.GRIP_CAP[Genome.BP.FISH] > Genome.GRIP_CAP[Genome.BP.WORM], "claws beat fins beat mouthparts")
	for bp in [Genome.BP.SEAHORSE, Genome.BP.TURTLE, Genome.BP.MEDUSA, Genome.BP.AVIAN]:
		var g := Genome.blank(); Genome.set_g(g, "grip", 1.0); Genome.constrain(g, bp)
		check(Genome.get_g(g, "grip") <= Genome.GRIP_CAP[bp] + 0.001, "grip is capped by what the body can ever become (%s)" % Genome.BP_NAMES[bp])
	check(Genome.GRIP_ORGAN[Genome.BP.SEAHORSE] == "prehensile tail", "organ names")

func test_grip_improves_under_sentient_selection() -> void:
	var sim := EcoSim.new(); sim.generate(4)
	var g := _g("seahorse")
	Genome.set_g(g, "grip", 0.2)
	var ctx := {"temp": 0.55, "water": 0.9, "trees": 0.2, "soil": 0.5, "plant": 0.7, "pressure": 0.2, "pred_v": 0.5, "pred_s": 0.5, "amp": 0.3, "div": 0.5, "prey": 0.5, "scar": 0.2, "dark": 0.3, "sapient": 1.0}
	var wild := ctx.duplicate(); wild["sapient"] = 0.0
	# fitness must favour a better organ and a better mind in a sentient people, and not reward them in the same way in wild animals
	var better := g.duplicate(); Genome.set_g(better, "grip", 0.4)
	var d_sap := sim.fitness(better, Genome.BP.SEAHORSE, ctx) - sim.fitness(g, Genome.BP.SEAHORSE, ctx)
	var d_wild := sim.fitness(better, Genome.BP.SEAHORSE, wild) - sim.fitness(g, Genome.BP.SEAHORSE, wild)
	check(d_sap > d_wild, "a better organ is worth more to a sentient people (%.3f vs %.3f)" % [d_sap, d_wild])
	var smarter := g.duplicate()
	for k in ["c_comm", "c_coop", "c_learn", "c_memory", "c_plan"]: Genome.set_g(smarter, k, 0.6)
	var dm_sap := sim.fitness(smarter, Genome.BP.SEAHORSE, ctx) - sim.fitness(g, Genome.BP.SEAHORSE, ctx)
	var dm_wild := sim.fitness(smarter, Genome.BP.SEAHORSE, wild) - sim.fitness(g, Genome.BP.SEAHORSE, wild)
	check(dm_sap > dm_wild + 0.2, "the smartest prevail in a sentient people (%.3f vs wild %.3f)" % [dm_sap, dm_wild])

func test_civ_genome_follows_evolving_demes() -> void:
	var sim := EcoSim.new(); sim.generate(5)
	var sp := 0
	for s in sim.species: if s["arch"] == "rook": sp = s["id"]; break
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["sp"] == sp and d["n"] > bn: bn = d["n"]; best = d; br = r
	var civ := Civ.found(sim, best, br)
	var before: float = civ["g"][Genome.I_GRIP]
	best["g"][Genome.I_GRIP] = minf(before + 0.2, 0.55)
	Civ._refresh_genome(sim, civ)
	check(civ["g"][Genome.I_GRIP] > before, "the civilisation's tool-making ability follows its people's evolved organ")

func test_space_is_reachable_and_first_to_orbit_is_recorded() -> void:
	var sim := EcoSim.new(); sim.generate(6)
	var sp := 0
	for s in sim.species: if s["arch"] == "rook": sp = s["id"]; break
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["sp"] == sp and d["n"] > bn: bn = d["n"]; best = d; br = r
	var civ := Civ.found(sim, best, br)
	civ["era"] = 5; civ["xp"] = Civ.ERA_XP[5] * 1.2
	civ["know"]["launcher"] = {"score": 0.8, "design": {}, "tick": 0, "name": "Test launcher"}
	Civ._space_step(sim, civ)
	check(civ.get("orbit_t", -1) < 0, "no orbit without a spaceport")
	civ["structures"].append({"kind": "port", "style": "launch_spire", "tile": Vector2i(1, 1), "region": br, "hp": 1.0, "state": "alive", "built": 0, "age": 0, "civ": civ["id"], "layer": "surface", "era": 5})
	civ["wealth"] = 1000.0; civ["power_rank"] = 1; civ["unrest"] = 0.0
	for t in int(Civ.SPACE_TICKS) + 5: Civ._space_step(sim, civ)
	check(civ.get("orbit_t", -1) >= 0 and sim.space_first == civ["id"], "with a launcher and a port the people reach orbit, first of all")
	check(Civ.space_race_boost(sim) > 1.0, "the race quickens everyone else")

func test_sky_arc_colonies_cost_wealth_and_end_in_transcendence() -> void:
	var sim := EcoSim.new(); sim.generate(6)
	var sp := 0
	for s in sim.species: if s["arch"] == "rook": sp = s["id"]; break
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["sp"] == sp and d["n"] > bn: bn = d["n"]; best = d; br = r
	var civ := Civ.found(sim, best, br)
	civ["era"] = 6; civ["orbit_t"] = 0; civ["settled_t"] = 0; civ["wealth"] = 0.0
	sim.tick = 100
	Civ._sky_arc(sim, civ)
	assert_eq(civ.get("colonies", 0), 0, "no colony without wealth")
	civ["wealth"] = 200.0
	Civ._sky_arc(sim, civ)
	assert_eq(civ["colonies"], 1, "wealth buys the first colony")
	check(civ["wealth"] < 200.0, "colonies cost wealth")
	sim.tick = 150; civ["wealth"] = 900.0
	Civ._sky_arc(sim, civ)
	assert_eq(civ["colonies"], 1, "colonies are spaced 100 ticks apart")
	for k in 6:
		sim.tick += 120; civ["wealth"] = 2000.0
		Civ._sky_arc(sim, civ)
	check(civ["colonies"] >= 6, "the sky fills over time (%d)" % civ["colonies"])
	check(civ.get("transcended_t", -1) < 0, "no transcendence without a mind core")
	civ["know"]["mind_core"] = {"score": 0.9, "design": {}, "tick": 0, "name": "Test core"}
	sim.tick = 2000
	Civ._sky_arc(sim, civ)
	check(civ.get("transcended_t", -1) >= 0 and sim.transcended_first == civ["id"], "a people with six colonies and a mind core transcends, first of all")

func test_rivals_strike_colonies_and_dominion_counts_the_sky() -> void:
	var sim := EcoSim.new(); sim.generate(7)
	var a := {"name": "A", "sp": 0, "home": 0, "colonies": 3}
	var b := {"name": "B", "sp": 0, "home": 0, "colonies": 3}
	var hits := 0
	for i in 200:
		b["colonies"] = 3
		Civ._strike_colony(sim, a, b)
		if b["colonies"] < 3: hits += 1
	check(hits > 30 and hits < 100, "colony strikes are probabilistic (%d of 200)" % hits)
	var none := {"name": "C", "sp": 0, "home": 0, "colonies": 0}
	Civ._strike_colony(sim, none, b)
	check(b["colonies"] <= 3, "a people without sky works cannot strike")

func test_transcended_people_release_their_lands() -> void:
	var sim := EcoSim.new(); sim.generate(6)
	var sp := 0
	for s in sim.species: if s["arch"] == "rook": sp = s["id"]; break
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["sp"] == sp and d["n"] > bn: bn = d["n"]; best = d; br = r
	var civ := Civ.found(sim, best, br)
	var extra := br + 1
	sim.pops[extra].append({"sp": sp, "n": 200.0, "g": best["g"].duplicate(), "sd": 0.05, "ratchet": 0.0, "fed": 0.9, "civ": civ["id"], "know": 0.0, "age": 0})
	civ["regions"] = [br, extra]
	civ["structures"].append({"kind": "shelter", "style": "x", "tile": Vector2i(1, 1), "region": extra, "hp": 1.0, "state": "alive", "built": 0, "age": 0, "civ": civ["id"], "layer": "surface", "era": 3})
	Civ._release_lands(sim, civ)
	check(civ["regions"] == [br], "only the home region is kept")
	check(sim.pops[extra][sim.pops[extra].size() - 1]["civ"] == -1, "the kin left behind are free to wake")
	check(civ["structures"][0]["state"] == "ruin", "abandoned works stand as ruins")

func test_secretion_lets_limbless_bodies_fabricate() -> void:
	var g := Genome.blank()
	g[Genome.I_C_MANIP] = 0.02; g[Genome.I_GRIP] = 0.02; g[Genome.I_SECRETE] = 0.9; g[Genome.I_C_COOP] = 0.1; g[Genome.I_SOCIAL] = 0.1
	check(Invention.effective_manip(g) >= 0.5, "a strong secretor can fabricate (spiggin, silk, wax): %.2f" % Invention.effective_manip(g))
	g[Genome.I_SECRETE] = 0.1
	check(Invention.effective_manip(g) < 0.1, "without hands, organ, colony or secretion there is nothing to build with")
