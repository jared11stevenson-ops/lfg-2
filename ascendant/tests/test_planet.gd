extends "res://tests/test_case.gd"
## EXPERIMENTAL planetary state: structure and invariants (tuning is measured by tools/planet_report.gd).

func _sim() -> EcoSim:
	var sim := EcoSim.new(); sim.generate(18)
	return sim

func _civ(sim: EcoSim) -> Dictionary:
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["n"] > bn: bn = d["n"]; best = d; br = r
	return Civ.found(sim, best, br)

func test_pristine_world_is_healthy_and_damage_lowers_it() -> void:
	var sim := _sim()
	check(Planet.health(sim) > 0.95, "a fresh world reads healthy (%.2f)" % Planet.health(sim))
	var h0 := Planet.health(sim)
	sim.warming = 0.2
	var h1 := Planet.health(sim)
	check(h1 < h0, "warming lowers health")
	for r in sim.pollution.size(): sim.pollution[r] = 0.15
	check(Planet.health(sim) < h1, "fouling lowers it further")
	check(Planet.stress_of(0.8) == 0.0 and Planet.stress_of(0.3) > 0.999 and Planet.stress_of(0.5) > 0.0, "stress rises as health falls")

func test_stress_costs_food_and_pop() -> void:
	var sim := _sim()
	var c := _civ(sim)
	c["planet_stress"] = 0.0
	var f0 := Society.bonus(c, "food")
	c["planet_stress"] = 1.0
	check(Society.bonus(c, "food") < f0 and Society.bonus(c, "research") == Society.bonus(c, "research"), "stress cuts food")
	check(Planet.bonus(c, "research") == 0.0 and Planet.bonus(c, "food") < 0.0, "only food and pop are touched")

func test_accords_halve_emissions_and_cost_wealth() -> void:
	var sim := _sim()
	var c := _civ(sim)
	c["wealth"] = 100.0
	check(Planet.adopt_accord(sim, c) and Planet.accord_active(c, sim.tick), "an accord can be signed")
	check(float(c["wealth"]) == 100.0 - Planet.ACCORD_COST, "it costs wealth")
	sim.tick += Planet.ACCORD_TICKS + 1
	check(not Planet.accord_active(c, sim.tick), "it lapses")
	c["wealth"] = 1.0
	check(not Planet.adopt_accord(sim, c), "a poor people cannot sign")
	c["wealth"] = 500.0; c["era"] = 3
	var before: float = sim.ghg
	c["structures"] = [{"kind": "factory", "state": "alive", "region": c["home"], "style": "x", "hp": 1.0, "layer": "ground"}]
	Civ._effects(sim, c)
	var plain: float = sim.ghg - before
	Planet.adopt_accord(sim, c)
	var b2: float = sim.ghg
	Civ._effects(sim, c)
	check(is_equal_approx(sim.ghg - b2, plain * 0.5) and plain > 0.0, "an accord halves the greenhouse stock a factory adds")
	check(float(c["emit"]) > 0.0, "emissions are attributed to the people")

func test_step_sets_stress_and_save_roundtrip() -> void:
	var sim := _sim()
	var c := _civ(sim)
	sim.ghg = 200.0
	Planet.step(sim)
	check(sim.warming > 0.0 and sim.warming <= Planet.MAX_WARM, "greenhouse stock warms the world, capped")
	check(c.has("planet_stress"), "step records stress on every people")
	var d := sim.save_dict()
	var s2 := _sim()
	s2.load_dict(d)
	check(is_equal_approx(s2.warming, sim.warming) and is_equal_approx(s2.ghg, sim.ghg) and is_equal_approx(s2.biosphere, sim.biosphere), "planet state survives a save")
	Planet.enabled = false
	var w := sim.warming
	sim.ghg = 5000.0
	Planet.step(sim)
	check(sim.warming == w, "disabled planet does nothing")
	Planet.enabled = true
