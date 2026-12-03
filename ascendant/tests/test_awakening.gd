extends "res://tests/test_case.gd"
func _deme_of(sim: EcoSim, bp: int) -> Array:
	for r in sim.pops.size():
		for d in sim.pops[r]:
			if int(sim.species[d["sp"]]["bp"]) == bp: return [d, r]
	return []

func test_report_lists_the_four_gates_and_their_state() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var hit := _deme_of(sim, Genome.BP.FISH)
	var d: Dictionary = hit[0]
	for r in sim.pops.size():
		for o in sim.pops[r]: if o["sp"] == d["sp"] and o != d: o["n"] = 0.0
	d["n"] = 500.0; d["ratchet"] = 30.0
	var rows := Awakening.report(sim, d["sp"])
	check(rows.size() == 4, "four gates")
	var names := rows.map(func(x): return x["name"])
	check("A mind" in names and "Numbers" in names and "Accumulated culture" in names, "gate names")
	for r in rows: check(r["frac"] >= 0.0 and r["frac"] <= 1.0, "%s fraction in range" % r["name"])
	check(rows[2]["ok"] and not rows[3]["ok"], "500 animals meet the numbers gate; a ratchet of 30 does not meet culture")
	check(not rows[1]["ok"], "plain fish do not meet the hands gate (manipulation cap)")

func test_hands_gate_opens_with_an_evolved_cap() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var d: Dictionary = _deme_of(sim, Genome.BP.FISH)[0]
	for r in sim.pops.size():
		for o in sim.pops[r]: if o["sp"] == d["sp"] and o != d: o["n"] = 0.0
	d["n"] = 500.0
	Genome.set_g(d["g"], "grip", 0.45)      # above the plain fish cap of 0.3: only possible after an innovation
	check(Awakening.report(sim, d["sp"])[1]["ok"], "grip 0.45 x 0.9 clears 0.28")
	check(Awakening.report(sim, 9999 if false else d["sp"]).size() == 4, "still four rows")

func test_no_animals_no_report() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	for r in sim.pops.size(): for o in sim.pops[r]: o["n"] = 0.0
	check(Awakening.report(sim, 0).is_empty(), "an extinct kind has no gates to show")
