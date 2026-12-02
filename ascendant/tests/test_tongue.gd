extends "res://tests/test_case.gd"
## EXPERIMENTAL tongues: channels, pidgin ceilings, and effects.

func _civ(sim: EcoSim) -> Dictionary:
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["n"] > bn: bn = d["n"]; best = d; br = r
	return Civ.found(sim, best, br)

func _pair(sim: EcoSim) -> Array:
	var a := _civ(sim)
	var b: Dictionary = a.duplicate(true); b["id"] = 997; b["sp"] = int(a["sp"]) + 1000; b["name"] = "Others"
	return [a, b]

func test_channel_follows_the_body() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var a := _civ(sim)
	a["g"][Genome.I_HEARING] = 0.2; a["g"][Genome.I_SMELL] = 0.2; a["g"][Genome.I_VIBE] = 0.2; a["g"][Genome.I_GLOW] = 0.0; a["g"][Genome.I_VISION] = 0.1
	a["bp"] = Genome.BP.BAT; a["g"][Genome.I_HEARING] = 0.9
	check(Tongue.channel_of(a) == "chirp", "a bat with strong hearing speaks by chirp")
	a["bp"] = Genome.BP.INSECT; a["g"][Genome.I_HEARING] = 0.2; a["g"][Genome.I_SMELL] = 0.9
	check(Tongue.channel_of(a) == "scent", "an insect with strong smell speaks by scent")
	check(Tongue.overlap("chirp", "chirp") == 1.0 and Tongue.overlap("chirp", "song") > Tongue.overlap("chirp", "scent"), "sound channels overlap more")

func test_pidgin_grows_but_has_a_ceiling_and_same_species_is_free() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var p := _pair(sim); var a: Dictionary = p[0]; var b: Dictionary = p[1]
	check(Tongue.understanding(a, a) == 1.0, "same species understand fully")
	for i in 3000: Tongue.contact(sim, a, b)
	var u := Tongue.understanding(a, b)
	check(u > 0.0 and u <= Tongue.cap(a, b) + 1e-6, "understanding grows and stays under the cap")
	check(sim.events.filter(func(e): return e["type"] == "contact").size() == 2, "first contact fires once per side")
	check(Tongue.factor(a, b) >= 0.3 and Tongue.factor(a, b) <= 1.0, "factor is within 0.3..1")

func test_study_action_raises_understanding_until_the_limit() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var p := _pair(sim); var a: Dictionary = p[0]; var b: Dictionary = p[1]
	a["lex"] = {}
	var before := Tongue.understanding(a, b)
	var r := Tongue.study(sim, a, b)
	check(r["ok"] and Tongue.understanding(a, b) > before, "studying helps")
	for i in 200: Tongue.study(sim, a, b)
	check(Tongue.understanding(a, b) <= Tongue.cap(a, b) + 1e-6, "never above the cap")
	check(not Tongue.study(sim, a, b)["ok"], "at the limit the action says so")
	check(not Tongue.study(sim, a, a)["ok"], "no study within a species")
	check(Tongue.explain(a, b).contains("Shared ground"), "the panel sentence names the shared ground")

func test_incidents_and_glossary() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var p := _pair(sim); var a: Dictionary = p[0]; var b: Dictionary = p[1]
	a["rel"] = {}; b["rel"] = {}
	var rel := 0.5
	for i in 2000:
		a["lex"] = {b["id"]: 0.0} if i % 1 == 0 else a["lex"]
		b["lex"] = {a["id"]: 0.0}
		rel = Tongue.contact(sim, a, b, rel)
	check(sim.events.any(func(e): return str(e["text"]).begins_with("Misunderstanding")), "poor understanding causes incidents")
	check(rel < 0.5, "an incident lowers the returned relation")
	a["lex"] = {b["id"]: 0.9}; b["lex"] = {a["id"]: 0.9}
	var n0 := sim.events.size()
	for i in 2000: Tongue.contact(sim, a, b, 0.5)
	check(sim.events.slice(n0).all(func(e): return not str(e["text"]).begins_with("Misunderstanding")), "good understanding causes none")
	a["lex"] = {b["id"]: 0.1}
	var gl := Tongue.glossary(a, b)
	check(gl[0][1] != "?" and gl[3][1] == "?", "words appear in order as understanding grows")
	check(Tongue.word(b, "food") == Tongue.word(b, "food"), "words are stable")
