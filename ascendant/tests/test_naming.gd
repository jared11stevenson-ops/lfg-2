extends "res://tests/test_case.gd"
## Per-kind civilisation names.

func test_every_society_has_its_own_name_sets() -> void:
	for id in Society.PROFILES:
		check(Naming.SETS.has(id), "%s has name sets" % id)
		var s: Array = Naming.SETS[id]
		check((s[0] as Array).size() >= 6 and (s[1] as Array).size() >= 5, "%s has at least 30 distinct names" % id)
	var firsts := {}
	for id in Naming.SETS: firsts[str((Naming.SETS[id][0] as Array)[0])] = id
	check(firsts.size() >= Naming.SETS.size() - 2, "kinds do not share their opening words")

func test_names_come_from_the_kinds_own_words_and_stay_unique() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var used := {}
	for i in 20:
		var nm := Naming.pick("mole", rng, used)
		check(nm != "" and not used.has(nm), "a fresh name")
		used[nm] = true
		var parts := nm.split(" ")
		check((Naming.SETS["mole"][0] as Array).has(parts[0]) and (Naming.SETS["mole"][1] as Array).has(parts[1]), "'%s' uses mole words" % nm)
	check(Naming.pick("unknown-kind", rng, {}) != "", "unknown societies use the generic lists")

func test_new_peoples_are_named_in_their_idiom() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["n"] > bn: bn = d["n"]; best = d; br = r
	var civ := Civ.found(sim, best, br)
	var soc := Society.id_for(sim.species[civ["sp"]]["arch"], sim.species[civ["sp"]]["bp"])
	var parts: PackedStringArray = str(civ["name"]).split(" ")
	check((Naming.SETS.get(soc, Naming.GENERIC)[0] as Array).has(parts[0]), "%s is named from %s words" % [civ["name"], soc])
