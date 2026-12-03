extends "res://tests/test_case.gd"
func test_every_kind_has_a_distinct_dawn_and_fall_line() -> void:
	var seen := {}
	for id in Society.PROFILES:
		for table in [KindLines.DAWN, KindLines.FALL]:
			check(table.has(id), "%s is covered" % id)
			var l: String = table.get(id, "")
			check(l.length() > 35 and l.length() < 120 and l.ends_with("."), "%s line reads as a sentence (%d)" % [id, l.length()])
			check(not seen.has(l), "no repeated line"); seen[l] = true
	check(KindLines.dawn("nobody") == "" and KindLines.fall("nobody") == "", "unknown kinds are silent")

func test_the_events_carry_the_lines_and_collapse_hides_debug_numbers() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["n"] > bn: bn = d["n"]; best = d; br = r
	var n0 := sim.events.size()
	var civ := Civ.found(sim, best, br)
	var founding := sim.events.slice(n0).filter(func(e): return e["type"] == "civ")
	check(not founding.is_empty() and str(founding[0]["text"]).contains(KindLines.dawn(str(civ["society"]))), "the founding event carries the kind's line")
	var n1 := sim.events.size()
	Civ._collapse(sim, civ, "test")
	var col := sim.events.slice(n1).filter(func(e): return e["type"] == "collapse")
	if not col.is_empty():
		check(str(col[0]["text"]).contains(KindLines.fall(str(civ["society"]))), "the collapse event carries the kind's line")
		check(not str(col[0]["text"]).contains("unrest") and not str(col[0]["text"]).contains("["), "no debug numbers in the player-facing text")
		check(col[0].has("detail"), "the numbers are kept in a separate field")
