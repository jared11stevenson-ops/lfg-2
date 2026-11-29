extends SceneTree
## Give one lineage a head start in consciousness and watch how its culture develops against a world that wakes up later.
## godot --headless --path . -s res://tools/head_start.gd -- species=seahorse years=300 ticks=1500 seed=10
func _initialize():
	var args := {"species": "seahorse", "years": "300", "ticks": "1500", "seed": "10"}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2: args[kv[0]] = kv[1]
	var head_ticks := int(args["years"]) * 4
	var total := int(args["ticks"])
	var sim := EcoSim.new()
	sim.generate(int(args["seed"]))
	# the chosen lineage wakes at tick 0 in its best-populated region; everyone else wakes by the normal ratchet
	var sp := -1
	for s in sim.species: if s["arch"] == args["species"]: sp = s["id"]; break
	if sp < 0: print("no such species"); quit(); return
	var best: Dictionary = {}; var bn := 0.0; var br := -1
	for r in sim.pops.size():
		for d in sim.pops[r]:
			if d["sp"] == sp and d["n"] > bn: bn = d["n"]; best = d; br = r
	# a people with a 300-year lead is not a handful of animals: give every deme of the lineage a settled population to start from
	for r in sim.pops.size():
		for d in sim.pops[r]:
			if d["sp"] == sp: d["n"] = maxf(d["n"], 250.0)
	bn = maxf(bn, 250.0)
	var civ := Civ.found(sim, best, br)
	print("t0  founding %s: %s  (ambition %s, path %s, society %s) in region %d, deme n=%.0f" % [args["species"], civ["name"], civ["ambition"], civ["path"], civ["society"], br, bn])
	print("    genes: manip %.2f plan %.2f curio %.2f learn %.2f comm %.2f coop %.2f secrete %.2f social %.2f" % [Genome.get_g(best["g"], "c_manip"), Genome.get_g(best["g"], "c_plan"), Genome.get_g(best["g"], "c_curio"), Genome.get_g(best["g"], "c_learn"), Genome.get_g(best["g"], "c_comm"), Genome.get_g(best["g"], "c_coop"), Genome.get_g(best["g"], "secrete"), Genome.get_g(best["g"], "social")])
	for r in sim.pops.size():
		for d in sim.pops[r]:
			if d["sp"] == sp and d["civ"] < 0 and absi(r % EcoSim.RW - br % EcoSim.RW) <= 2 and absi(r / EcoSim.RW - br / EcoSim.RW) <= 2: civ["regions"].append(r)      # the lineage's neighbouring demes join the culture
	var my_id: int = civ["id"]
	print("head start: the other species first wake at about tick %d; this one at 0 (%d years earlier than the world's first dawn is expected)" % [head_ticks / 4, head_ticks / 4])
	for t in total:
		sim.step()
		if (t + 1) % 150 == 0:
			var c: Dictionary = sim.civs[my_id]
			var others := 0; var top := 0; var live := 0
			for o in sim.civs:
				if o["id"] != my_id and o["collapsed"] < 0:
					live += 1; top = maxi(top, o["era"])
			print("t%4d (year %3d)  %s: %s age, xp %.0f, tools %d, regions %d, wealth %.0f, unrest %.2f, vassal_of %d, allies %d, collapsed %s | other living civs %d, their top era %s | hegemon %d" % [sim.tick, sim.tick / 4, c["name"], Civ.ERA_NAMES[c["era"]], c["xp"], c["know"].size(), c["regions"].size(), c["wealth"], c["unrest"], c["vassal_of"], c["allies"].size(), "yes t%d" % c["collapsed"] if c["collapsed"] >= 0 else "no", live, Civ.ERA_NAMES[top], sim.hegemon])
	var c: Dictionary = sim.civs[my_id]
	print("--- tools known by the %s civilisation:" % args["species"])
	for fn in c["know"]: print("   %s: %s (score %.2f)" % [fn, c["know"][fn]["name"], c["know"][fn]["score"]])
	print("--- events involving this civ or its species:")
	var n := 0
	for e in sim.history + sim.events:
		if e["sp"] == sp and e["type"] in ["era", "invention", "vassal", "alliance", "schism", "collapse", "conquest", "war", "hegemony", "expand", "domestication"] and n < 60:
			print("   t%d %s" % [e["tick"], e["text"]]); n += 1
	quit()
