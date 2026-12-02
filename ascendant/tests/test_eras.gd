extends "res://tests/test_case.gd"
## Primitive -> advanced: eras, branching technology paths, processed materials, ambitions.

func _g(id: String, seed_: int = 3) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_
	return Archetypes.make_genome(Archetypes.by_id(id), rng, 0.0)

func test_tech_path_follows_anatomy() -> void:
	assert_eq(Civ.tech_path(_g("weaver"), Genome.BP.ARACH), "biological", "silk spinners go biological")
	assert_eq(Civ.tech_path(_g("pike"), Genome.BP.FISH), "hydraulic", "fish go hydraulic")
	assert_eq(Civ.tech_path(_g("mole"), Genome.BP.QUAD), "subterranean", "burrowers go deep")
	assert_eq(Civ.tech_path(_g("rook"), Genome.BP.AVIAN), "aerial", "fliers go aerial")
	var g := _g("hare"); Genome.set_g(g, "c_manip", 0.9); Genome.set_g(g, "c_plan", 0.9); Genome.set_g(g, "burrow", 0.0); Genome.set_g(g, "secrete", 0.0)
	assert_eq(Civ.tech_path(g, Genome.BP.QUAD), "thermal", "dexterous land planners reach for fire and metal")

func test_processed_materials_are_gated_by_era_and_route() -> void:
	check(Materials.processed_for(0, "thermal").is_empty() and Materials.processed_for(1, "biological").is_empty(), "primitive peoples have only raw materials")
	check("bronze" in Materials.processed_for(2, "thermal") and not ("bronze" in Materials.processed_for(2, "biological")), "bronze is a thermal-route metal")
	check("steel" in Materials.processed_for(3, "thermal") and not ("steel" in Materials.processed_for(3, "hydraulic")), "steel needs the thermal route")
	check("biopolymer" in Materials.processed_for(3, "biological"), "biological route reaches engineered polymers")
	check("metamaterial" in Materials.processed_for(6, "hydraulic"), "every route converges on the top-era materials")
	for k in Materials.PROCESSED:
		for p in Materials.PROPS: check(Materials.prop(k, p) >= 0.0 and Materials.prop(k, p) <= 1.0, "%s.%s in range" % [k, p])

func test_advanced_functions_need_advanced_materials_and_minds() -> void:
	var g := _g("rook")
	for k in ["c_manip", "c_plan", "c_learn", "c_memory", "c_spatial"]: Genome.set_g(g, k, 0.9)
	# a circuit needs a conductor: no raw material is one
	var raw := Materials.available(0.5, 0.6, 0.6, 0.6, 0.0, false)
	var d_raw := Invention.best_design("circuit", raw, g)
	check(not Invention.evaluate("circuit", d_raw, g)["ok"], "no circuit from raw materials")
	var adv := raw.duplicate(); adv.append_array(Materials.processed_for(4, "thermal"))
	check(Invention.evaluate("circuit", Invention.best_design("circuit", adv, g), g)["ok"], "a circuit works once metals exist")
	# the same materials in a body that cannot plan still fail
	var dull := _g("vole"); Genome.set_g(dull, "c_plan", 0.1)
	check(not Invention.evaluate("circuit", Invention.best_design("circuit", adv, dull), dull)["ok"], "a mind that cannot plan cannot build circuits")
	check(Invention.era_of("cut") == 0 and Invention.era_of("circuit") == 4 and Invention.era_of("mind_core") == 6, "functions carry their era")

func test_era_advance_needs_knowledge_not_just_time() -> void:
	var sim := EcoSim.new(); sim.generate(5)
	var g := _g("rook")
	for k in ["c_comm", "c_coop", "c_learn", "c_memory", "c_plan", "c_manip"]: Genome.set_g(g, k, 0.8)
	var civ := {"id": 0, "name": "Test", "sp": 0, "home": 0, "era": 0, "xp": 5000.0, "know": {}, "g": g, "ambition": "technological", "vassal_of": -1, "collapsed": -1, "path": "thermal"}
	sim.civs.append(civ)
	Civ._era_step(sim, civ, 200.0, 1.0)
	assert_eq(civ["era"], 0, "huge xp but no inventions: still primitive")
	for fn in ["cut", "bind", "dig"]: civ["know"][fn] = {"score": 0.7, "design": {}, "tick": 0, "name": fn}
	Civ._era_step(sim, civ, 200.0, 1.0)
	assert_eq(civ["era"], 1, "enough knowledge: Settled age")
	Civ._era_step(sim, civ, 200.0, 1.0)
	assert_eq(civ["era"], 1, "next era needs a function of the previous era (a wheel or kiln), not just more xp")
	for fn in ["pound", "pierce", "lever"]: civ["know"][fn] = {"score": 0.7, "design": {}, "tick": 0, "name": fn}
	civ["crisis_ok"] = 2       # the crisis roll is random; passing it is tested separately
	Civ._era_step(sim, civ, 200.0, 1.0)
	assert_eq(civ["era"], 2, "with era-1 knowledge it reaches the Engineered age")

func test_primitive_civs_cannot_raise_advanced_structures() -> void:
	check(Civ.STRUCT_ERA["shelter"] == 0 and Civ.STRUCT_ERA["factory"] == 3 and Civ.STRUCT_ERA["core"] == 6, "structure kinds are era-gated")
	check(Civ.ERA_XP.size() == Civ.ERA_NAMES.size() and Civ.ERA_XP[6] > Civ.ERA_XP[5], "xp ladder is monotone and complete")

func test_every_civ_has_an_ambition_path_and_era() -> void:
	var sim := EcoSim.new(); sim.generate(11)
	for t in 320: sim.step()
	check(sim.civs.size() > 0, "a civilisation emerged")
	for c in sim.civs:
		check(c["ambition"] in Civ.AMBITIONS and c["path"] != "" and c["era"] >= 0 and c["era"] < Civ.ERA_NAMES.size(), "civ %s has ambition/path/era" % c["name"])

func test_geography_gates_processed_materials() -> void:
	var flat := {"soil": true, "fiber": true}                                   # plains: no fuel, no ore
	var hills := {"fuel": true, "ore": true, "deep": true, "clay": true, "lime": true, "sand": true, "water": true}
	check(not ("bronze" in Materials.processed_for(2, "thermal", flat)) and "bronze" in Materials.processed_for(2, "thermal", hills), "bronze needs forest fuel and hill ore")
	check(not ("cast_copper" in Materials.processed_for(2, "subterranean", flat)) and "cast_copper" in Materials.processed_for(2, "subterranean", hills), "deep metals need rock")
	check("lacquer" in Materials.processed_for(2, "biological", flat), "biological materials need only soil, so a plains people can still advance")
	check("steel" in Materials.processed_for(3, "thermal", hills) and not ("brick" in Materials.processed_for(2, "thermal", {"fuel": true, "ore": true})), "brick also needs clay")
	check("polymer" in Materials.processed_for(4, "any", {}), "late-era synthetic materials need no local resource")
	var sim := EcoSim.new(); sim.generate(3)
	var have := {}
	var found_deep := false
	for r in sim.pops.size():
		var h := {}
		Civ.region_resources(sim, r, h)
		if sim.water[r] > 0.7: check(h.has("ore") and h.has("deep"), "seabed offers ore and deep rock to aquatic peoples"); found_deep = true; break
	check(found_deep, "the world has deep water to test")

func test_technology_graph_has_no_orphans_and_orders_discovery() -> void:
	for fn in Invention.PREREQ:
		check(Invention.FUNCS.has(fn), "%s is a real function" % fn)
		for p in Invention.PREREQ[fn]:
			check(Invention.FUNCS.has(p), "%s prerequisite %s exists" % [fn, p])
			check(Invention.era_of(p) <= Invention.era_of(fn), "%s (era %d) does not precede its prerequisite %s (era %d)" % [fn, Invention.era_of(fn), p, Invention.era_of(p)])
	check(not Invention.prereqs_met({}, "launcher"), "a launcher cannot be built from nothing")
	check(Invention.prereqs_met({"engine": 1, "circuit": 1, "lens": 1}, "launcher"), "with engines, circuits and optics a launcher is possible")

func test_era_crisis_can_be_failed_and_costs_progress() -> void:
	var sim := EcoSim.new(); sim.generate(5)
	var fails := 0; var passes := 0
	for i in 60:
		var civ := {"id": 0, "name": "T", "sp": 0, "home": 0, "xp": 300.0, "unrest": 1.6, "wealth": -30.0, "rel": {}, "structures": []}
		sim.tick = 1000 + i * 100
		if Civ._era_crisis(sim, civ, 3, 0.1): passes += 1
		else:
			fails += 1
			check(civ["xp"] < 300.0 and civ["unrest"] > 1.6 - 0.001, "a failed crisis costs progress and breeds unrest")
	check(fails > 5 and passes > 0, "a weak people fails often but not always (fails %d passes %d)" % [fails, passes])
	var strong := {"id": 0, "name": "T", "sp": 0, "home": 0, "xp": 300.0, "unrest": 0.0, "wealth": 100.0, "rel": {}, "structures": []}
	var ok := 0
	for i in 40:
		strong.erase("crisis_ok"); strong.erase("crisis_t"); sim.tick = 5000 + i * 100
		if Civ._era_crisis(sim, strong, 3, 1.0): ok += 1
	check(ok >= 28, "an orderly, fed, solvent people nearly always passes (%d/40)" % ok)

func test_institutional_knowledge_lowers_cognitive_but_not_manual_demands() -> void:
	var pool := Materials.available(0.3, 0.4, 0.6, 0.5, 0.0, false)
	pool.append_array(Materials.processed_for(5, "thermal"))
	var g := _g("hare")
	for k in ["c_comm", "c_coop", "c_learn", "c_memory", "c_spatial", "c_curio"]: Genome.set_g(g, k, 0.5)
	Genome.set_g(g, "c_plan", 0.5); Genome.set_g(g, "c_manip", 0.9)
	var d := Invention.best_design("launcher", pool, g)
	var r0 := Invention.evaluate("launcher", d, g, 0.0, 0.0)
	var r1 := Invention.evaluate("launcher", d, g, 0.0, 1.0)
	var blocked0 := false
	for x in r0["reasons"]: if "needs c_plan" in str(x) or "needs c_learn" in str(x): blocked0 = true
	check(blocked0, "an average-minded people cannot build a launcher (plan 0.5 < 0.65)")
	var blocked1 := false
	for x in r1["reasons"]: if "needs c_plan" in str(x) or "needs c_learn" in str(x): blocked1 = true
	check(not blocked1, "with a full institutional discount (-30%) the same body clears the cognitive bar")
	Genome.set_g(g, "c_manip", 0.1); Genome.set_g(g, "grip", 0.0); Genome.set_g(g, "secrete", 0.0)
	var r2 := Invention.evaluate("launcher", d, g, 0.0, 1.0)
	var manual := false
	for x in r2["reasons"]: if "needs c_manip" in str(x): manual = true
	check(manual, "but clumsy hands are never excused by institutions")
