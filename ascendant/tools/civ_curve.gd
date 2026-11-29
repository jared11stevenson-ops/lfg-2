extends SceneTree
## Civilisation emergence curve: civs founded / alive / collapsed over time, and which species found them.
## godot --headless --path . -s res://tools/civ_curve.gd -- seed=10 ticks=800
func _initialize():
	var args := {"seed": "10", "ticks": "800"}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2: args[kv[0]] = kv[1]
	var sim := EcoSim.new()
	sim.generate(int(args["seed"]))
	for t in int(args["ticks"]):
		sim.step()
		if t % 100 == 99:
			var alive := 0; var col := 0; var wars := 0
			for c in sim.civs:
				if c["collapsed"] < 0: alive += 1
				else: col += 1
			print("t%4d  civs founded %3d  alive %3d  collapsed %3d  species alive %d" % [sim.tick, sim.civs.size(), alive, col, _alive_species(sim)])
	var by_sp := {}
	for c in sim.civs: by_sp[sim.species[c["sp"]]["name"]] = by_sp.get(sim.species[c["sp"]]["name"], 0) + 1
	print("civs by species: ", by_sp)
	quit()

func _alive_species(sim: EcoSim) -> int:
	var n := 0
	for s in sim.species: if s["extinct"] < 0: n += 1
	return n
