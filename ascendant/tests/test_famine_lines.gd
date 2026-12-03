extends "res://tests/test_case.gd"
func test_every_kind_starves_in_its_own_way() -> void:
	var seen := {}
	for a in Archetypes.LIST:
		var l := FamineLines.line(a["id"])
		check(l.length() > 30 and l.length() < 90 and l.ends_with("."), "%s famine line reads well (%d)" % [a["id"], l.length()])
		check(not seen.has(l), "no repeated famine line"); seen[l] = true
	check(FamineLines.LINES.size() == Archetypes.LIST.size(), "no stray entries")
func test_famine_event_carries_the_kind_line() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["n"] > bn: bn = d["n"]; best = d; br = r
	var civ := Civ.found(sim, best, br)
	civ["famine_t"] = 5
	for r in civ["regions"]:
		for d in sim.pops[r]: d["fed"] = 0.0
	var n0 := sim.events.size()
	Civ.step(sim, civ)
	var ev := sim.events.slice(n0).filter(func(e): return e["type"] == "famine")
	check(not ev.is_empty(), "a starving people raises a famine event")
	if not ev.is_empty():
		var line := FamineLines.line(str(sim.species[civ["sp"]]["arch"]))
		check(line != "" and str(ev[0]["text"]).contains(line), "the event carries the kind's own line: " + str(ev[0]["text"]))
