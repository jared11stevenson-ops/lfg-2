extends SceneTree
## "What if every animal were sentient?" Every lineage wakes into culture at tick 0; the world then runs for a long time.
## godot --headless --path . -s res://tools/sentient_world.gd -- seed=10 years=10000 report=1000
func _initialize():
	var args := {"seed": "10", "years": "10000", "report": "1000", "floor": "0.6", "checkpoint": "", "resume": "0"}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2: args[kv[0]] = kv[1]
	Genome.cog_cap_floor = float(args["floor"])          # every body plan gets a brain budget that allows a mind
	var total := int(args["years"]) * 4
	var every := int(args["report"])
	var sim := EcoSim.new()
	var resumed := false
	if args["resume"] == "1" and args["checkpoint"] != "":
		resumed = sim.load_checkpoint(args["checkpoint"])
		print("resumed from checkpoint at tick %d (year %d)" % [sim.tick, sim.tick / 4] if resumed else "no usable checkpoint, starting fresh")
	if not resumed: sim.generate(int(args["seed"]))
	var woken := 0
	if not resumed:
		# every founder lineage: raise the mind-genes to a sentient level and wake it
		for s in sim.species:
			var best: Dictionary = {}; var bn := 0.0; var br := -1
			for r in sim.pops.size():
				for d in sim.pops[r]:
					if d["sp"] == s["id"] and d["n"] > bn: bn = d["n"]; best = d; br = r
			if best.is_empty(): continue
			for r in sim.pops.size():
				for d in sim.pops[r]:
					if d["sp"] == s["id"]:
						d["n"] = maxf(d["n"], 250.0)
						for k in ["c_comm", "c_coop", "c_learn", "c_memory", "c_plan", "c_curio", "c_spatial"]:
							Genome.set_g(d["g"], k, maxf(Genome.get_g(d["g"], k), 0.55))
						Genome.set_g(d["g"], "c_manip", maxf(Genome.get_g(d["g"], "c_manip"), minf(0.35, Genome.MANIP_CAP[s["bp"]])))
						Genome.set_g(d["g"], "social", maxf(Genome.get_g(d["g"], "social"), 0.4))
						Genome.constrain(d["g"], s["bp"])
			var c := Civ.found(sim, best, br)
			woken += 1

	print("t0  %d lineages awake (every species sentient); %d ticks (%d years) to run" % [woken, total, total / 4])
	var t0 := Time.get_ticks_msec()
	var start_tick := sim.tick
	for t in range(start_tick, total):
		sim.step()
		if args["checkpoint"] != "" and (sim.tick % every == 0): sim.save_checkpoint(args["checkpoint"])
		if sim.tick % every == 0 or sim.tick == total:
			var kr := 0.0
			for rr in sim.plant_k.size(): kr += sim.plant_k[rr] / maxf(sim.base_k[rr], 1.0)
			kr /= sim.plant_k.size()
			var pol := 0.0; var polmax := 0.0
			for rr in sim.pollution.size(): pol += sim.pollution[rr]; polmax = maxf(polmax, sim.pollution[rr])
			pol /= sim.pollution.size()
			var live := 0; var eras := [0, 0, 0, 0, 0, 0, 0]; var soc := {}; var orbit := 0; var settled := 0; var coll := 0; var cols := 0; var trans := 0; var why := {}
			for c in sim.civs:
				if c["collapsed"] >= 0:
					coll += 1; why[c.get("collapse_why", "?")] = why.get(c.get("collapse_why", "?"), 0) + 1
					continue
				live += 1; eras[c["era"]] += 1; soc[c["society"]] = soc.get(c["society"], 0) + 1
				if c.get("orbit_t", -1) >= 0: orbit += 1
				if c.get("settled_t", -1) >= 0: settled += 1
				cols += int(c.get("colonies", 0))
				if c.get("transcended_t", -1) >= 0: trans += 1
			var alive_sp := 0
			for s in sim.species: if s["extinct"] < 0: alive_sp += 1
			var first := "none"
			if sim.space_first >= 0: first = "%s (%s) at year %d" % [sim.civs[sim.space_first]["name"], sim.civs[sim.space_first]["society"], sim.civs[sim.space_first]["orbit_t"] / 4]
			print("year %5d  live civs %3d (collapsed %3d) species alive %3d | eras %s | in orbit %d settled %d colonies %d transcended %d | first to orbit: %s | hegemon %d | land fertility %.2f of start, pollution mean %.3f max %.2f | collapse reasons %s | %.0fs" % [sim.tick / 4, live, coll, alive_sp, str(eras), orbit, settled, cols, trans, first, sim.hegemon, kr, pol, polmax, str(why), (Time.get_ticks_msec() - t0) / 1000.0])
	print("--- who reached orbit, in order:")
	var orb := []
	for c in sim.civs: if c.get("orbit_t", -1) >= 0: orb.append(c)
	orb.sort_custom(func(a, b): return a["orbit_t"] < b["orbit_t"])
	for c in orb: print("   year %d  %-16s %-10s ambition %-13s path %s%s" % [c["orbit_t"] / 4, c["name"], c["society"], c["ambition"], c["path"], "  (alive)" if c["collapsed"] < 0 else "  (collapsed)"])
	print("--- society scoreboard (all civs ever):")
	var board := {}
	for c in sim.civs:
		var k: String = c["society"]
		if not board.has(k): board[k] = {"n": 0, "orbit": 0, "top": 0, "alive": 0}
		board[k]["n"] += 1; board[k]["top"] = maxi(board[k]["top"], c["era"]); if c.get("orbit_t", -1) >= 0: board[k]["orbit"] += 1
		if c["collapsed"] < 0: board[k]["alive"] += 1
	for k in board: print("   %-10s civs %3d alive %3d orbit %3d top era %s" % [k, board[k]["n"], board[k]["alive"], board[k]["orbit"], Civ.ERA_NAMES[board[k]["top"]]])
	print("--- chronicle (last 40):")
	for line in sim.chronicle(40): print("   " + line)
	quit()
