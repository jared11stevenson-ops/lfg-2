extends SceneTree
func _initialize():
	var sim := EcoSim.new(); sim.generate(3)
	var rng := RandomNumberGenerator.new()
	var g := Archetypes.make_genome(Archetypes.by_id("vole"), rng, 0.0)
	var ctx := {"temp": 0.55, "water": 0.3, "trees": 0.2, "soil": 0.5, "plant": 0.7, "pressure": 0.2, "pred_v": 0.5, "pred_s": 0.5, "amp": 0.3, "div": 0.5, "prey": 0.5, "scar": 0.2, "dark": 0.3, "sapient": 1.0}
	var n := 5000
	var t0 := Time.get_ticks_usec()
	for i in n: sim.fitness(g, 0, ctx)
	print("fitness us/call: %.2f" % ((Time.get_ticks_usec() - t0) / float(n)))
	t0 = Time.get_ticks_usec()
	for i in n:
		var v := g.duplicate()
		for k in Genome.N: v[k] = clampf(g[k] + (rng.randf() - 0.5) * 0.17, 0.0, 1.0)
	print("variant build us/call: %.2f" % ((Time.get_ticks_usec() - t0) / float(n)))
	t0 = Time.get_ticks_usec()
	for i in n: Genome.constrain(g, 0)
	print("constrain us/call: %.2f" % ((Time.get_ticks_usec() - t0) / float(n)))
	t0 = Time.get_ticks_usec()
	var d := {"g": g, "sd": 0.05, "n": 100.0, "civ": -1}
	for i in n: sim._select(d, ctx, 0, 0, 5.0)
	print("_select us/call: %.2f" % ((Time.get_ticks_usec() - t0) / float(n)))
	quit()
