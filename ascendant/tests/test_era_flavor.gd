extends "res://tests/test_case.gd"
func test_every_kind_has_three_distinct_lines() -> void:
	var seen := {}
	for id in Society.PROFILES:
		check(EraFlavor.LINES.has(id), "%s has era lines" % id)
		var t: Array = EraFlavor.LINES.get(id, [])
		check(t.size() == 3, "%s has three" % id)
		for l in t:
			check(str(l).length() > 30 and str(l).length() < 130, "%s line length ok" % id)
			check(not seen.has(l), "no repeated line"); seen[l] = true
	check(EraFlavor.line("rook", 2) == "" and EraFlavor.line("rook", 3) != "", "only milestone ages carry a line")
	check(EraFlavor.line("nobody", 1) == "", "unknown kinds are silent")

func test_the_era_event_carries_the_flavor() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["n"] > bn: bn = d["n"]; best = d; br = r
	var civ := Civ.found(sim, best, br)
	var g := civ["g"] as PackedFloat32Array
	for k in ["c_comm", "c_coop", "c_learn", "c_memory", "c_plan", "c_manip"]: Genome.set_g(g, k, 0.8)
	civ["xp"] = 5000.0
	for fn in ["cut", "bind", "dig"]: civ["know"][fn] = {"score": 0.7, "design": {}, "tick": 0, "name": fn}
	var n0 := sim.events.size()
	Civ._era_step(sim, civ, 200.0, 1.0)
	var ev := sim.events.slice(n0).filter(func(e): return e["type"] == "era")
	check(not ev.is_empty() and str(ev[0]["text"]).contains(EraFlavor.line(str(civ["society"]), 1)), "the Settled-age event includes its kind's line")
