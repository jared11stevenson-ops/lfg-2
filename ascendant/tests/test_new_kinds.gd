extends "res://tests/test_case.gd"
## Coconut crab (land crab body plan) and hearth cockroach (broad-bodied insect).

func test_coconut_crab_is_a_land_crab() -> void:
	var a := Archetypes.by_id("coconutcrab")
	check(not a.is_empty() and a["bp"] == Genome.BP.LANDCRAB, "archetype exists with the land-crab plan")
	var r := RandomNumberGenerator.new(); r.seed = 3
	var g := Archetypes.make_genome(a, r, 0.05)
	check(g[Genome.I_AQUA] <= 0.35 + 1e-6, "a land crab never becomes fully aquatic")
	check(g[Genome.I_ARMOR] >= 0.5 and g[Genome.I_WING] == 0.0, "armoured and wingless")
	check(not Genome.aquatic_bp(Genome.BP.LANDCRAB), "not an aquatic body plan")
	var ph := Phenotype.build(g, Genome.BP.LANDCRAB)
	check(ph["L"] > 0.0 and Phenotype.validate(ph).is_empty(), "phenotype is valid")
	var sim := EcoSim.new(); sim.generate(18)
	var deep := false
	for i in sim.pops.size():
		if sim._habitable_for(Genome.BP.LANDCRAB, a["g"], i) and sim.water[i] > 0.9: deep = true
	check(not deep, "never lives in deep water")
	check(Society.id_for("unknown-lineage", Genome.BP.LANDCRAB) == "coconutcrab", "unknown crab lineages fall back to the coconut-crab society")

func test_cockroach_is_a_flat_insect_with_its_own_society() -> void:
	var a := Archetypes.by_id("cockroach")
	check(not a.is_empty() and a["bp"] == Genome.BP.INSECT, "archetype exists as an insect")
	var r := RandomNumberGenerator.new(); r.seed = 3
	var g := Archetypes.make_genome(a, r, 0.0)
	var ph := Phenotype.build(g, Genome.BP.INSECT)
	check(ph["flat"] > 0.5, "broad body draws as the flat roach form (%.2f)" % ph["flat"])
	var ant := Phenotype.build(Archetypes.make_genome(Archetypes.by_id("ant"), r, 0.0), Genome.BP.INSECT)
	check(ant["flat"] < ph["flat"], "an ant is not flat")
	check(not ph["flies"], "it does not fly")
	check(Society.PROFILES["cockroach"]["growth"] == "colony" and Society.PROFILES["cockroach"]["war"] == "avoid", "colony-living and conflict-avoiding")
	check(Doctrine.POOL.has("sig_cockroach") and Doctrine.POOL.has("sig_coconutcrab"), "both have a signature doctrine")
