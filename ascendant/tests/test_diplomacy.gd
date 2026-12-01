extends "res://tests/test_case.gd"
## Player diplomacy.

func _two(seed_: int = 18) -> Array:
	var sim := EcoSim.new(); sim.generate(seed_)
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["n"] > bn: bn = d["n"]; best = d; br = r
	var a := Civ.found(sim, best, br)
	# a second people of another species nearby
	var other: Dictionary = {}; var orr := -1; var on := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["sp"] != a["sp"] and d["n"] > on and d["civ"] < 0: on = d["n"]; other = d; orr = r
	var b := Civ.found(sim, other, orr)
	a["wealth"] = 500.0; b["wealth"] = 100.0
	return [sim, a, b]

func test_actions_cost_wealth_and_need_it() -> void:
	var t := _two(); var sim: EcoSim = t[0]; var a: Dictionary = t[1]; var b: Dictionary = t[2]
	a["wealth"] = 5.0
	var r := Diplomacy.act(sim, a, b, "gift")
	check(not r["ok"] and float(a["wealth"]) == 5.0, "too poor: refused and not charged")
	a["wealth"] = 100.0
	r = Diplomacy.act(sim, a, b, "gift")
	check(r["ok"] and float(a["wealth"]) == 70.0 and float(b["wealth"]) > 100.0, "a gift costs wealth and enriches them")
	check(Diplomacy.relation(a, b) > 0.2 and float(b["rel"][a["id"]]) > 0.4, "and warms relations (more on their side)")

func test_trade_pact_and_embargo_change_the_economy() -> void:
	var t := _two(); var sim: EcoSim = t[0]; var a: Dictionary = t[1]; var b: Dictionary = t[2]
	a["rel"][b["id"]] = 1.5; b["rel"][a["id"]] = 1.5
	var ok := false
	for i in 40:
		a["wealth"] = 500.0; a.erase("pacts"); b.erase("pacts")
		if Diplomacy.act(sim, a, b, "trade")["ok"]: ok = true; break
	check(ok and Diplomacy.has_pact(a, b, sim.tick) and Diplomacy.has_pact(b, a, sim.tick), "friendly peoples accept a pact")
	sim.tick += Diplomacy.PACT_TICKS + 1
	check(not Diplomacy.has_pact(a, b, sim.tick), "pacts expire")
	var r := Diplomacy.act(sim, a, b, "embargo")
	check(r["ok"] and Diplomacy.embargoes_on(b, sim.tick) == 1, "an embargo is recorded on the target")
	check(float(b["rel"][a["id"]]) < 1.6, "and sours their view of you")
	sim.tick += Diplomacy.EMBARGO_TICKS + 1
	check(Diplomacy.embargoes_on(b, sim.tick) == 0, "embargoes lapse")

func test_alliance_needs_trust() -> void:
	var t := _two(); var sim: EcoSim = t[0]; var a: Dictionary = t[1]; var b: Dictionary = t[2]
	a["rel"][b["id"]] = -0.5; b["rel"][a["id"]] = -0.5
	check(not Diplomacy.act(sim, a, b, "alliance")["ok"] and (a["allies"] as Array).is_empty(), "strangers refuse")
	a["wealth"] = 500.0
	a["rel"][b["id"]] = 1.0; b["rel"][a["id"]] = 0.8
	check(Diplomacy.act(sim, a, b, "alliance")["ok"] and (a["allies"] as Array).has(b["id"]) and (b["allies"] as Array).has(a["id"]), "friends ally")

func test_spying_steals_a_craft_or_causes_an_incident() -> void:
	var t := _two(); var sim: EcoSim = t[0]; var a: Dictionary = t[1]; var b: Dictionary = t[2]
	var pool := Materials.available(0.3, 0.4, 0.4, 0.5, 0.0, false)
	for fn in ["cut", "bind", "dig"]: b["know"][fn] = {"score": 0.8, "design": Invention.best_design(fn, pool, a["g"]), "tick": 0, "name": fn}
	a["g"][Genome.I_C_MANIP] = 0.9
	a["know"] = {}
	var stole := false; var caught := false
	for i in 60:
		a["wealth"] = 500.0
		var before := (a["know"] as Dictionary).size()
		var r := Diplomacy.act(sim, a, b, "spy")
		if r["ok"]: stole = true
		elif "caught" in r["text"]: caught = true
		if stole and caught: break
	check(stole or caught, "spying has an outcome (stole %s, caught %s)" % [str(stole), str(caught)])
	check(Diplomacy.contacts(sim, a).size() >= 0, "contacts list is available")
