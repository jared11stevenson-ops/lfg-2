extends "res://tests/test_case.gd"
## The game layer: objectives, run-end detection and the legacy score.

func _civ(sim: EcoSim) -> Dictionary:
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["n"] > bn: bn = d["n"]; best = d; br = r
	return Civ.found(sim, best, br)

func test_objectives_progress_with_the_people() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var sp := 0
	var o0 := Legacy.objectives(sim, sp, 1)
	check(not o0[0]["done"], "no culture yet: not awakened")
	var civ := _civ(sim)
	var o1 := Legacy.objectives(sim, civ["sp"], 1)
	check(o1[0]["done"] and not o1[1]["done"], "a founded culture awakens the first objective only")
	civ["era"] = 3
	var o2 := Legacy.objectives(sim, civ["sp"], 1)
	check(o2[1]["done"] and o2[2]["done"] and o2[3]["done"] and not o2[4]["done"], "ages 1-3 done at era 3")

func test_score_counts_what_was_built() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var civ := _civ(sim)
	var base: int = Legacy.score(sim, civ["sp"], 1)["total"]
	civ["era"] = 4; civ["orbit_t"] = 100; civ["colonies"] = 2; civ["wonders"] = ["lens_observatory"]
	var s: Dictionary = Legacy.score(sim, civ["sp"], 3)
	check(s["total"] > base + 200 + 400 + 240 + 80, "ages, orbit, colonies, wonders and generations add up (%d vs %d)" % [s["total"], base])
	check(s["parts"]["Reached orbit"] == 400 and s["parts"]["Sky colonies"] == 240, "breakdown has the parts")

func test_run_events_fire_once() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var civ := _civ(sim)
	var seen := {}
	check(Legacy.check_end(sim, civ["sp"], seen).is_empty(), "nothing at the start")
	sim.space_first = civ["id"]; civ["orbit_t"] = 50
	var r := Legacy.check_end(sim, civ["sp"], seen)
	check(r["victory"] and r["id"] == "orbit", "first to orbit is a victory")
	check(Legacy.check_end(sim, civ["sp"], seen).is_empty(), "announced once")
	var sim2 := EcoSim.new(); sim2.generate(19)
	var civ2 := _civ(sim2)
	var other := -1
	for s in sim2.species: if s["id"] != civ2["sp"]: other = s["id"]; break
	sim2.space_first = civ2["id"]
	var r2 := Legacy.check_end(sim2, other, {})
	check(not r2["victory"] and r2["id"] == "orbit_rival", "a rival reaching orbit first is not a win")

func test_first_steps_tick_off_as_the_player_acts() -> void:
	var st := Legacy.first_steps({})
	check(st.size() == Legacy.FIRST_STEPS.size() and not st[0]["done"], "nothing done at the start")
	var st2 := Legacy.first_steps({"move": true, "mate": true})
	var done := 0
	for x in st2: if x["done"]: done += 1
	check(done == 2 and st2[0]["done"], "acted steps are ticked")
	for k in Legacy.FIRST_STEPS: check((k[0] as String).length() > 0 and (k[1] as String).length() > 10, "%s has text" % k[0])
