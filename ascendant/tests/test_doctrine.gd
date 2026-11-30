extends "res://tests/test_case.gd"
## Doctrines: per-age life-path choices.

func _civ(sim: EcoSim) -> Dictionary:
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["n"] > bn: bn = d["n"]; best = d; br = r
	return Civ.found(sim, best, br)

func test_offers_are_three_distinct_and_respect_the_body() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var civ := _civ(sim)
	var o := Doctrine.offers(sim, civ, 3)
	check(o.size() == 3 and o[0] != o[1] and o[1] != o[2] and o[0] != o[2], "three different doctrines are offered")
	civ["bp"] = Genome.BP.QUAD
	for i in 20:
		for id in Doctrine.offers(sim, civ, 2):
			check(id != "sky_roosts" and id != "tide_trade", "a land quadruped is never offered %s" % id)
	civ["doctrines"] = ["scholar_courts"]
	for id in Doctrine.offers(sim, civ, 2): check(id != "scholar_courts", "a held doctrine is not offered again")

func test_doctrine_bonus_feeds_society_bonus_and_discovery_lean() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var civ := _civ(sim)
	var before := Society.bonus(civ, "research")
	Doctrine.adopt(sim, civ, "scholar_courts")
	check(absf(Society.bonus(civ, "research") - before - 0.3) < 0.001, "Scholar Courts add 0.3 research")
	check(Doctrine.fn_lean(civ).has("lens"), "scholars lean toward optics")

func test_ai_chooses_by_ambition_and_player_waits_then_elders_choose() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var civ := _civ(sim)
	civ["ambition"] = "technological"
	check(Doctrine.appeal(civ, "scholar_courts") > Doctrine.appeal(civ, "war_levy"), "a technological people prefers scholars to a war levy")
	civ["ambition"] = "military"
	check(Doctrine.appeal(civ, "war_levy") > Doctrine.appeal(civ, "scholar_courts"), "a military people prefers the levy")
	Doctrine.on_new_era(sim, civ, 2)
	check((civ.get("doctrines", []) as Array).size() == 1 and (civ.get("offer", []) as Array).is_empty(), "an AI people chooses at once")
	var sim2 := EcoSim.new(); sim2.generate(19); sim = sim2
	var civ2 := _civ(sim)
	civ2["sp"] = 77; sim.player_sp = 77; civ2["vassal_of"] = -1
	sim.tick = 100
	Doctrine.on_new_era(sim, civ2, 2)
	check((civ2.get("offer", []) as Array).size() == 3 and (civ2.get("doctrines", []) as Array).is_empty(), "the player's people waits for a choice")
	sim.tick = 150; Doctrine.step(sim, civ2)
	check((civ2.get("doctrines", []) as Array).is_empty(), "still waiting before 200 ticks")
	sim.tick = 320; Doctrine.step(sim, civ2)
	check((civ2.get("doctrines", []) as Array).size() == 1, "the elders choose after 200 ticks")

func test_pool_is_well_formed() -> void:
	for id in Doctrine.POOL:
		var d: Dictionary = Doctrine.POOL[id]
		check(d.has("name") and d.has("text") and d.has("bonus") and d.has("fn") and d.has("min_era"), "%s has all fields" % id)
		for f in d["fn"]: check(Invention.FUNCS.has(f), "%s leans toward real function %s" % [id, f])
