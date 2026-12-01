extends SceneTree
## Run the simulation (optionally in a game mode) to a tick and save a checkpoint, printing ms/tick and deme/civ counts as it goes.
## godot --headless --path . -s res://tools/make_checkpoint.gd -- seed=11 species=ant mode=head_start warm=400 until=1500 out=/tmp/x.ckpt
func _initialize():
	var a := {"seed": "11", "species": "ant", "mode": "head_start", "warm": "400", "until": "1500", "out": "/tmp/late.ckpt"}
	for u in OS.get_cmdline_user_args():
		var kv := u.split("=")
		if kv.size() == 2: a[kv[0]] = kv[1]
	var sim := EcoSim.new()
	if a.get("from", "") != "":
		sim.load_checkpoint(a["from"])
	else:
		sim.generate(int(a["seed"]))
		for i in int(a["warm"]): sim.step()
		Scenario.apply(sim, a["mode"], a["species"])
	var t0 := Time.get_ticks_usec()
	while sim.tick < int(a["until"]):
		sim.step()
		if sim.tick % 100 == 0:
			var demes := 0
			for r in sim.pops.size(): demes += sim.pops[r].size()
			var live := 0
			for c in sim.civs: if c["collapsed"] < 0: live += 1
			var eras := [0, 0, 0, 0, 0, 0, 0]; var orb := 0
			for c in sim.civs:
				if c["collapsed"] < 0:
					eras[int(c["era"])] += 1
					if c.get("orbit_t", -1) >= 0: orb += 1
			print("   eras alive ", eras, " in orbit ", orb, " first orbit ", sim.space_first, " hegemon ", sim.hegemon)
			print("tick %d  ms/tick(last 100) %.0f  demes %d  live civs %d  total civs %d  species %d" % [sim.tick, (Time.get_ticks_usec() - t0) / 100000.0, demes, live, sim.civs.size(), sim.species.size()])
			t0 = Time.get_ticks_usec()
	print("saved: ", sim.save_checkpoint(a["out"]))
	quit()
