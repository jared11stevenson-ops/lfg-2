extends "res://tests/test_case.gd"
## Wonders and the no-lock-in rules.

func _civ(sim: EcoSim) -> Dictionary:
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["n"] > bn: bn = d["n"]; best = d; br = r
	return Civ.found(sim, best, br)

func test_catalog_is_well_formed() -> void:
	for id in Wonders.CATALOG:
		var w: Dictionary = Wonders.CATALOG[id]
		check(Invention.FUNCS.has(w["fn"]) and Invention.era_of(w["fn"]) <= int(w["era"]), "%s needs a real craft of its age" % id)
		check(float(w["cost"]) > 0.0 and not (w["bonus"] as Dictionary).is_empty(), "%s has a cost and a bonus" % id)

func test_a_wonder_needs_craft_and_age_and_is_unique() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var civ := _civ(sim)
	civ["era"] = 3
	check(Wonders.options(sim, civ).is_empty(), "no craft, no wonder")
	civ["know"]["preserve"] = {"score": 0.7, "design": {}, "tick": 0, "name": "cache"}
	civ["know"]["engine"] = {"score": 0.7, "design": {}, "tick": 0, "name": "engine"}
	var o := Wonders.options(sim, civ)
	check(o.has("great_granary") and o.has("engine_cathedral"), "knowing preserve and engines opens their wonders")
	civ["era"] = 2
	check(not Wonders.options(sim, civ).has("engine_cathedral"), "age gates the engine wonder")
	civ["era"] = 3
	civ["structures"].append({"kind": "monument", "style": "cairn_spire", "state": "alive", "wonder": "great_granary", "region": civ["home"], "tile": Vector2i(1, 1), "hp": 1.0})
	Wonders.refresh(civ)
	check(Wonders.owner(sim, "great_granary") == civ["id"], "the builder holds it")
	check(not Wonders.options(sim, civ).has("great_granary"), "and nobody else can raise it")
	civ["structures"][0]["state"] = "ruin"; Wonders.refresh(civ)
	check(Wonders.owner(sim, "great_granary") < 0, "a ruined wonder is released")

func test_wonder_bonus_flows_into_society_bonus_and_travels_with_the_building() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var civ := _civ(sim)
	var before := Society.bonus(civ, "research")
	civ["structures"].append({"kind": "monument", "style": "cairn_spire", "state": "alive", "wonder": "lens_observatory", "region": civ["home"], "tile": Vector2i(1, 1), "hp": 1.0})
	Wonders.refresh(civ)
	check(absf(Society.bonus(civ, "research") - before - 0.3) < 0.001, "the Lens Observatory adds 0.3 research")

func test_goal_is_rechosen_and_a_wonder_gets_built() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var civ := _civ(sim)
	civ["era"] = 3
	for fn in ["preserve", "engine", "carry"]: civ["know"][fn] = {"score": 0.7, "design": {}, "tick": 0, "name": fn}
	sim.tick = civ["id"] % 8
	Wonders.step(sim, civ)
	check(civ["wonder_goal"] != "", "a people with the craft picks a goal")
	var first: String = civ["wonder_goal"]
	civ["structures"].append({"kind": "monument", "style": "cairn_spire", "state": "alive", "wonder": first, "region": civ["home"], "tile": Vector2i(2, 2), "hp": 1.0})
	Wonders.refresh(civ)
	civ["wonder_goal"] = first
	check(Wonders.owner(sim, first) == civ["id"], "claimed")
	civ["wonder_goal"] = ""
	sim.tick += 8
	Wonders.step(sim, civ)
	check(civ["wonder_goal"] != first, "a claimed goal is never re-chosen")
	for i in 6: civ["structures"].append({"kind": "shelter", "style": "warren", "state": "alive", "region": civ["home"], "tile": Vector2i(30 + i, 30), "hp": 1.0, "layer": "surface"})
	civ["_cnt"] = {"shelter": 6}
	civ["wp"] = 1000.0; civ["wonder_goal"] = "great_granary" if first != "great_granary" else "grand_exchange"
	var n: int = (civ["structures"] as Array).size()
	var built := false
	for i in 20: built = built or Wonders.try_build(sim, civ)
	check(built and civ["structures"].size() == n + 1, "with points and a base, the wonder rises")

func test_doctrines_fade_and_paths_broaden() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var civ := _civ(sim)
	for id in ["granary_creed", "drover_march", "warrens_of_craft", "iron_creed", "scholar_courts"]: Doctrine.adopt(sim, civ, id)
	check((civ["doctrines"] as Array).size() == Doctrine.MAX_HELD and not (civ["doctrines"] as Array).has("granary_creed"), "the oldest doctrine lapses past the cap")
	civ["era"] = 1; civ["path"] = "thermal"; civ["paths"] = ["thermal"]
	var adv := {"id": 99, "collapsed": -1, "era": 4, "path": "aerial", "name": "X", "sp": 0, "home": 0}
	sim.civs.append(adv)
	var learned := false
	for i in 60:
		Doctrine.learn_path(sim, civ)
		if (civ["paths"] as Array).has("aerial"): learned = true; break
	check(learned and (civ["paths"] as Array).has("thermal"), "a people can take up a seen route while keeping its own")
