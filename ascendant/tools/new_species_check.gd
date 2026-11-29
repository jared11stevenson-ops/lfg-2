extends SceneTree
## Do jellyfish, snails and deep-sea crabs persist in headless ecosystems? Prints per-seed population by founder species.
## godot --headless --path . -s res://tools/new_species_check.gd -- seeds=3 ticks=600
func _initialize():
	var args := {"seeds": "3", "ticks": "600"}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2: args[kv[0]] = kv[1]
	for s in int(args["seeds"]):
		var sim := EcoSim.new()
		sim.generate(1 + s)
		var start := _counts(sim)
		for t in int(args["ticks"]): sim.step()
		var end := _counts(sim)
		print("seed %d  start %s  end %s" % [1 + s, str(start), str(end)])
	quit()

func _counts(sim: EcoSim) -> Dictionary:
	var d := {"jelly": 0.0, "snail": 0.0, "crab": 0.0, "bat": 0.0, "worm": 0.0, "other": 0.0}
	for r in sim.pops.size():
		for p in sim.pops[r]:
			var bp: int = sim.species[p["sp"]]["bp"]
			var k := "jelly" if bp == Genome.BP.MEDUSA else "snail" if bp == Genome.BP.MOLLUSC else "crab" if bp == Genome.BP.CRUST else "bat" if bp == Genome.BP.BAT else "worm" if bp == Genome.BP.WORM else "other"
			d[k] += p["n"]
	for k in d: d[k] = int(d[k])
	return d
