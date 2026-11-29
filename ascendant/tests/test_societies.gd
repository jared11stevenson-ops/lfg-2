extends "res://tests/test_case.gd"
## Every lineage lives by its own society profile (real-world behaviour study): data completeness and mechanical difference.

func test_every_archetype_has_a_complete_distinct_profile() -> void:
	for a in Archetypes.LIST:
		check(Society.PROFILES.has(a["id"]), "profile for %s" % a["id"])
	var seen := {}
	for id in Society.PROFILES:
		var p: Dictionary = Society.PROFILES[id]
		check(p["ladder"].size() == 6, "%s ladder has six innovations" % id)
		for k in ["pop", "expand", "atk", "def", "wealth", "research", "trade", "food"]: check(p["bonus"].has(k), "%s has bonus %s" % [id, k])
		for e in p["ladder"]:
			check(not seen.has(e[0]), "innovation '%s' is unique (also in %s)" % [e[0], seen.get(e[0], "")])
			seen[e[0]] = id
	# distinct signatures: no two profiles share the same (governance, growth, war) triple AND identical bonus vector
	var sigs := {}
	for id in Society.PROFILES:
		var p: Dictionary = Society.PROFILES[id]
		var sig := "%s|%s|%s|%s" % [p["gov"], p["growth"], p["war"], str(p["bonus"].values())]
		check(not sigs.has(sig), "%s society is mechanically distinct from %s" % [id, sigs.get(sig, "")])
		sigs[sig] = id

func test_ants_and_spiders_differ_in_mechanics() -> void:
	var ant: Dictionary = Society.PROFILES["ant"]; var spider: Dictionary = Society.PROFILES["weaver"]
	check(ant["growth"] == "bud" and spider["growth"] == "hold", "ants bud, spiders hold territories")
	check(ant["bonus"]["pop"] > 2.0 * spider["bonus"]["pop"], "ant societies are far denser")
	check(ant["gov"] == "queen" and not ant["rules"], "ants have a queen who does not give orders")
	check(spider["gov"] == "none" and spider["war"] == "cannibal", "spiders have no ruler and eat their own")
	check(ant["war"] == "raid_absorb", "ant wars absorb captured brood")

func test_leaderless_peoples_have_no_leader() -> void:
	var sim := EcoSim.new(); sim.generate(3)
	var found := {}
	for sp in sim.species:
		for r in sim.pops.size():
			for d in sim.pops[r]:
				if d["sp"] == sp["id"] and not found.has(sp["arch"]):
					found[sp["arch"]] = d
	for arch in ["weaver", "ant", "rook"]:
		if not found.has(arch): continue
		var civ := Civ.found(sim, found[arch], 0)
		var prof: Dictionary = Society.profile(civ)
		if prof["gov"] == "none": assert_eq(civ["leader"], "", "%s civ has no leader" % arch)
		else: check(civ["leader"] != "", "%s civ has a leader" % arch)

func test_bonus_grows_with_era_through_the_ladder() -> void:
	var civ := {"society": "ant", "era": 0}
	var b0 := Society.bonus(civ, "food")
	civ["era"] = 2
	check(Society.bonus(civ, "food") > b0, "fungus gardens raise ant food once the Settled age passes")
	civ["era"] = 6
	check(Society.bonus(civ, "research") > Society.PROFILES["ant"]["bonus"]["research"], "late-era swarm foundries raise research")

func test_peaceful_peoples_never_open_wars() -> void:
	for id in ["hare", "frog", "toad", "minnow", "moonjelly", "mossnail", "nightbat"]:
		check(Society.PROFILES[id]["war"] in ["avoid", "withdraw", "reciprocal"], "%s does not wage wars of aggression" % id)

func test_new_lineages_have_real_world_grounded_societies() -> void:
	for id in ["seahorse", "oarfish", "snapper", "porcupine"]:
		check(Society.PROFILES.has(id) and Archetypes.by_id(id).size() > 0, "%s exists with a society" % id)
	check(Society.PROFILES["seahorse"]["gov"] == "pair" and Society.PROFILES["seahorse"]["war"] == "avoid", "seahorses bond in pairs and avoid war")
	check(Society.PROFILES["porcupine"]["war"] == "withdraw" and Society.PROFILES["porcupine"]["bonus"]["def"] > 1.4, "porcupines defend rather than attack")
	check(Society.PROFILES["snapper"]["bonus"]["def"] >= 1.4 and Society.PROFILES["snapper"]["growth"] == "hold", "snapping turtles hold ambush territories")
	var ph := Phenotype.build(Archetypes.make_genome(Archetypes.by_id("porcupine"), RandomNumberGenerator.new(), 0.0), Genome.BP.QUAD)
	check(ph["quills"] > 0.5, "the porcupine genome expresses quills (%.2f)" % ph["quills"])
	var vg := Archetypes.make_genome(Archetypes.by_id("vole"), RandomNumberGenerator.new(), 0.0)
	Genome.set_g(vg, "armor", 0.2)   # voles carry light armour; the template leaves it random
	var ph2 := Phenotype.build(vg, Genome.BP.QUAD)
	check(ph2["quills"] < 0.3, "a vole has few or none (%.2f)" % ph2["quills"])
	var oar := Phenotype.build(Archetypes.make_genome(Archetypes.by_id("oarfish"), RandomNumberGenerator.new(), 0.0), Genome.BP.FISH)
	check(oar["stretch"] > 2.5, "oarfish are ribbons (stretch %.2f)" % oar["stretch"])
