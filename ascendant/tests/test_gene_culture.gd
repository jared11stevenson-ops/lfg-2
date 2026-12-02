extends "res://tests/test_case.gd"
## EXPERIMENTAL gene-culture coevolution: norms push the genomes of a people's animals.

func _setup_civ() -> Array:
	var sim := EcoSim.new(); sim.generate(18)
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["n"] > bn: bn = d["n"]; best = d; br = r
	var civ := Civ.found(sim, best, br)
	return [sim, civ, best]

func test_every_gene_norm_names_real_traits_and_known_memes() -> void:
	for id in Memes.GENES:
		check(Memes.index_of(id) >= 0, "%s is a real norm" % id)
		for t in Memes.GENES[id]:
			check(Genome.IDX.has(t), "%s pushes a real trait (%s)" % [id, t])
			check(absi(int(Memes.GENES[id][t])) == 1, "directions are +1 or -1")

func test_pressure_adds_and_cancels() -> void:
	var c := {"memes": ["peace_oath", "duel"]}
	var p := Memes.pressure(c)
	check(int(p.get("aggr", 0)) == 0, "rival norms cancel on a shared trait")
	check(int(p.get("social", 0)) == 1 and int(p.get("strength", 0)) == 1, "other traits still pushed")
	check(Memes.pressure_text("inquiry").contains("curio+"), "panel text names the trait")

func test_shape_moves_traits_in_the_norm_direction_within_bounds() -> void:
	var s := _setup_civ(); var sim: EcoSim = s[0]; var civ: Dictionary = s[1]; var d: Dictionary = s[2]
	civ["memes"] = ["inquiry", "peace_oath"]
	var g: PackedFloat32Array = d["g"]
	var c0: float = g[Genome.I_C_CURIO]; var a0: float = g[Genome.I_AGGR]
	for i in 100: Memes.shape(sim)
	check(d["civ"] == civ["id"], "the staged deme belongs to the people")
	check(g[Genome.I_C_CURIO] >= c0 and g[Genome.I_AGGR] <= a0, "curiosity up, aggression down")
	for i in 400: Memes.shape(sim)
	for i in Genome.N: check(g[i] >= 0.0 and g[i] <= 1.0, "genes stay in 0..1")

func test_shape_is_off_when_disabled() -> void:
	var s := _setup_civ(); var sim: EcoSim = s[0]; var civ: Dictionary = s[1]; var d: Dictionary = s[2]
	civ["memes"] = ["duel"]
	var before: float = d["g"][Genome.I_AGGR]
	Memes.shaping = false
	for i in 50: Memes.shape(sim)
	Memes.shaping = true
	check(d["g"][Genome.I_AGGR] == before, "no drift while shaping is off")
