extends SceneTree
## Do the coconut crab and the cockroach persist? godot --headless --path . -s res://tools/two_new_check.gd -- seeds=3 ticks=800
func _initialize():
	var seeds := 3; var ticks := 800
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seeds="): seeds = int(a.substr(6))
		if a.begins_with("ticks="): ticks = int(a.substr(6))
	for s in seeds:
		var sim := EcoSim.new(); sim.generate(1 + s)
		var start := _n(sim)
		for t in ticks: sim.step()
		var peoples := {}
		for c in sim.civs:
			var ar: String = sim.species[c["sp"]]["arch"]
			if ar in ["coconutcrab", "cockroach"]: peoples[ar] = int(peoples.get(ar, 0)) + 1
		print("seed %d start %s end %s peoples founded %s" % [1 + s, str(start), str(_n(sim)), str(peoples)])
	quit()
func _n(sim: EcoSim) -> Dictionary:
	var d := {"coconutcrab": 0, "cockroach": 0, "ant": 0, "vole": 0, "rook": 0}
	for r in sim.pops.size():
		for p in sim.pops[r]:
			var ar: String = sim.species[p["sp"]]["arch"]
			if d.has(ar): d[ar] += int(p["n"])
	return d
