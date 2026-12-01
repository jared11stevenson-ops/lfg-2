extends SceneTree
## Where does simulation time go? godot --headless --path . -s res://tools/profile_sim.gd -- seed=10 ticks=400
func _initialize():
	var args := {"seed": "10", "ticks": "400"}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2: args[kv[0]] = kv[1]
	var sim := EcoSim.new()
	if args.get("checkpoint", "") != "":
		print("load checkpoint: ", sim.load_checkpoint(args["checkpoint"]), " at tick ", sim.tick)
	else: sim.generate(int(args["seed"]))
	if args.get("sentient", "0") == "1":
		Genome.cog_cap_floor = 0.6
		for sp in sim.species:
			var best: Dictionary = {}; var bn := 0.0; var br := -1
			for r in sim.pops.size():
				for d in sim.pops[r]:
					if d["sp"] == sp["id"] and d["n"] > bn: bn = d["n"]; best = d; br = r
			if best.is_empty(): continue
			for r in sim.pops.size():
				for d in sim.pops[r]:
					if d["sp"] == sp["id"]:
						d["n"] = maxf(d["n"], 250.0)
						for k in ["c_comm", "c_coop", "c_learn", "c_memory", "c_plan", "c_curio", "c_spatial"]: Genome.set_g(d["g"], k, maxf(Genome.get_g(d["g"], k), 0.55))
						Genome.constrain(d["g"], sp["bp"])
			Civ.found(sim, best, br)
	if args.get("mode", "") != "":
		for i in int(args.get("warm", "250")): sim.step()
		print("scenario ", args["mode"], Scenario.apply(sim, args["mode"], args.get("species", "rook")))
	Civ.profiling = true
	sim.profiling = true
	var acc := {"world": 0, "regions": 0, "migrate": 0, "civ_step": 0, "interact": 0, "dominion": 0, "speciate": 0, "cull": 0, "record": 0}
	var win := 0
	var total0 := Time.get_ticks_usec()
	for t in int(args["ticks"]):
		var t0 := Time.get_ticks_usec()
		sim.tick += 1
		var season := sim.tick % 4
		var sphase := sin(season / 4.0 * TAU)
		var a := Time.get_ticks_usec(); sim._world_events(); acc["world"] += Time.get_ticks_usec() - a
		a = Time.get_ticks_usec()
		for r in EcoSim.RW * EcoSim.RH: sim._step_region(r, sphase)
		acc["regions"] += Time.get_ticks_usec() - a
		a = Time.get_ticks_usec(); sim._migrate(); acc["migrate"] += Time.get_ticks_usec() - a
		a = Time.get_ticks_usec(); for c in sim.civs: Civ.step(sim, c)
		acc["civ_step"] += Time.get_ticks_usec() - a
		a = Time.get_ticks_usec()
		if sim.tick % 3 == 0: Civ.interact(sim)
		acc["interact"] += Time.get_ticks_usec() - a
		a = Time.get_ticks_usec(); if sim.tick % 8 == 0: Civ.update_dominion(sim)
		acc["dominion"] += Time.get_ticks_usec() - a
		a = Time.get_ticks_usec(); if sim.tick % 6 == 0: sim._speciate()
		acc["speciate"] += Time.get_ticks_usec() - a
		a = Time.get_ticks_usec(); sim._cull(); acc["cull"] += Time.get_ticks_usec() - a
		a = Time.get_ticks_usec(); if sim.tick % 4 == 0: sim._record()
		acc["record"] += Time.get_ticks_usec() - a
		win += Time.get_ticks_usec() - t0
		if (t + 1) % 100 == 0:
			var demes := 0
			for r in sim.pops.size(): demes += sim.pops[r].size()
			var live := 0
			for c in sim.civs: if c["collapsed"] < 0: live += 1
			print("t%4d  ms/tick %.0f  demes %d  live civs %d  events %d  | regions %.0f migrate %.0f civ %.0f interact %.0f spec %.0f (ms/tick over window)" % [sim.tick, win / 100000.0, demes, live, sim.events.size(), acc["regions"] / 100000.0, acc["migrate"] / 100000.0, acc["civ_step"] / 100000.0, acc["interact"] / 100000.0, acc["speciate"] / 100000.0])
			var civp := []
			for k in Civ.prof: civp.append("%s %.1f" % [k, Civ.prof[k] / 100000.0])
			print("      civ breakdown ms/tick: " + ", ".join(civp)); Civ.prof = {}
			var rp := []
			for k in sim.prof: rp.append("%s %.1f" % [k, sim.prof[k] / 100000.0])
			print("      region breakdown ms/tick: " + ", ".join(rp)); sim.prof = {}
			win = 0
			for k in acc: acc[k] = 0
	quit()
