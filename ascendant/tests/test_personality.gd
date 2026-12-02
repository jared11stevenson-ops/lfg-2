extends "res://tests/test_case.gd"
## EXPERIMENTAL rival personalities: learning from outcomes.

func _civ(sim: EcoSim) -> Dictionary:
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["n"] > bn: bn = d["n"]; best = d; br = r
	var c := Civ.found(sim, best, br)
	c["era"] = 1
	return c

func test_success_reinforces_failure_erodes_and_a_clear_loser_switches() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var c := _civ(sim)
	c["ambition"] = "military"; c.erase("pers"); Personality._init_pers(c)
	var p0: float = c["pers"]["military"]
	Personality._learn(sim, c, 1.5)
	check(c["pers"]["military"] > p0 and c["ambition"] == "military", "a win strengthens the current path")
	check(str(c["lesson"]["text"]).contains("paid off"), "the lesson is recorded")
	for i in 4: Personality._learn(sim, c, -2.0)
	check(c["ambition"] != "military", "repeated failure changes character")
	check(int(c["pers_switches"]) == 1 and sim.events.any(func(e): return str(e["text"]).contains("turn from conquest")), "the switch is announced with its reason")
	var a1: String = c["ambition"]
	for i in 6: Personality._learn(sim, c, -2.0)
	check(c["ambition"] == a1, "the cooldown prevents flip-flopping")

func test_describe_and_disabled() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var c := _civ(sim)
	c["ambition"] = "technological"; c["lesson"] = {"text": "research paid off", "tick": 5, "z": 1.0}; c["pers_switches"] = 2
	var d := Personality.describe(c)
	check(d.contains("research") and d.contains("2 times") and d.contains("paid off"), "the sentence says what it seeks, how often it changed, and why: " + d)
	Personality.enabled = false
	sim.tick = Personality.WINDOW
	var amb: String = c["ambition"]
	Personality.step(sim)
	Personality.enabled = true
	check(c["ambition"] == amb and not c.has("pers"), "disabled personality does nothing")

func test_step_learns_for_a_cohort_and_keeps_snapshots() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var cs := []
	var base := _civ(sim)
	for k in 4:
		var c: Dictionary = base.duplicate(true)
		c["id"] = 500 + k; c["name"] = "P%d" % k; c["collapsed"] = -1; c["power"] = 10.0; c.erase("pers")
		sim.civs.append(c); cs.append(c)
	sim.tick = Personality.WINDOW
	Personality.step(sim)      # first call only takes snapshots (no previous window yet)
	cs[0]["power"] = 60.0; cs[1]["power"] = 10.0; cs[2]["power"] = 10.0; cs[3]["power"] = 10.0
	sim.tick = 2 * Personality.WINDOW
	var before: float = cs[0]["pers"][cs[0]["ambition"]]
	Personality.step(sim)
	check(cs[0]["pers"][cs[0]["ambition"]] > before, "the people that outgrew the world is reinforced (%.2f -> %.2f, civs %d, snap %s)" % [before, cs[0]["pers"][cs[0]["ambition"]], sim.civs.size(), str(cs[0]["pers_snap"])])
	check(int(cs[0]["pers_snap"]["t"]) == 2 * Personality.WINDOW, "snapshot refreshed")

func test_social_learning_moves_all_paths_toward_what_pays_for_others() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var c := _civ(sim)
	c["ambition"] = "economic"; c.erase("pers"); Personality._init_pers(c)
	var m0: float = c["pers"]["military"]
	Personality._learn(sim, c, 0.0, {"military": 2.0, "economic": -1.0})
	check(c["pers"]["military"] > m0, "a path that pays for others becomes more attractive")
	check(c["pers"]["economic"] < 1.0, "the current path is pulled down when it pays badly in the world")
