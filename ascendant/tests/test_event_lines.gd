extends "res://tests/test_case.gd"
func test_every_wonder_has_a_line() -> void:
	var seen := {}
	for id in Wonders.CATALOG:
		var l := WonderLines.line(id)
		check(l.length() > 40 and l.length() < 110 and l.ends_with("."), "%s has a line (%d)" % [id, l.length()])
		check(not seen.has(l), "no repeats"); seen[l] = true
	for id in WonderLines.LINES: check(Wonders.CATALOG.has(id), "%s is a real wonder" % id)

func _civ(sim: EcoSim) -> Dictionary:
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["n"] > bn: bn = d["n"]; best = d; br = r
	return Civ.found(sim, best, br)

func test_doctrine_and_invention_events_explain_themselves() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var civ := _civ(sim)
	var n0 := sim.events.size()
	Doctrine.adopt(sim, civ, "scholar_courts")
	var ev := sim.events.slice(n0).filter(func(e): return e["type"] == "doctrine")
	check(not ev.is_empty() and str(ev[0]["text"]).contains(Doctrine.POOL["scholar_courts"]["text"]), "a doctrine event carries its meaning")

func test_wonder_event_carries_its_line() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var civ := _civ(sim)
	civ["era"] = 3; civ["wonder_goal"] = "great_granary"; civ["wp"] = 9999.0
	civ["know"]["preserve"] = {"score": 0.8, "design": {}, "tick": 0, "name": "cache"}
	for i in 8: Civ._count(civ, "shelter")
	civ["_cnt"] = {"shelter": 9}
	var n0 := sim.events.size()
	var done := Wonders.try_build(sim, civ)
	check(done, "the staged people builds its wonder")
	var ev := sim.events.slice(n0).filter(func(e): return e["type"] == "wonder")
	check(not ev.is_empty() and str(ev[0]["text"]).contains(WonderLines.line("great_granary")), "the wonder event carries its line")
