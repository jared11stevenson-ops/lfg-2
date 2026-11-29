extends SceneTree
func _initialize():
	Genome.cog_cap_floor = 0.6
	var sim := EcoSim.new()
	sim.load_checkpoint("/tmp/claude-0/-home-user-lfg-2/225f1b14-bc7c-58b6-af3b-18eca2f044c9/scratchpad/sent.ckpt")
	var bins := [0, 0, 0, 0, 0, 0, 0]       # <1, 1-3, 3-10, 10-30, 30-100, 100-1000, >1000
	var total := 0; var tiny_pop := 0.0; var all_pop := 0.0
	var per_region := {}
	for r in sim.pops.size():
		per_region[sim.pops[r].size()] = per_region.get(sim.pops[r].size(), 0) + 1
		for d in sim.pops[r]:
			var n: float = d["n"]; total += 1; all_pop += n
			var b := 0 if n < 1 else 1 if n < 3 else 2 if n < 10 else 3 if n < 30 else 4 if n < 100 else 5 if n < 1000 else 6
			bins[b] += 1
			if n < 10: tiny_pop += n
	print("tick %d demes %d  n-bins [<1, 1-3, 3-10, 10-30, 30-100, 100-1000, >1000] = %s ; pop in demes <10: %.1f%% of total" % [sim.tick, total, str(bins), 100.0 * tiny_pop / maxf(all_pop, 1.0)])
	var sp := {}
	for r in sim.pops.size():
		for d in sim.pops[r]: sp[d["sp"]] = sp.get(d["sp"], 0) + 1
	print("species with demes: %d ; demes per species max %d" % [sp.size(), sp.values().max()])
	var keys := per_region.keys(); keys.sort()
	print("demes-per-region histogram: ", per_region)
	quit()
