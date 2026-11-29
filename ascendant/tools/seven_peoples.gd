extends SceneTree
## Seven peoples, chosen at random (with body-plan variety), all waking at tick 0 on equal terms; no other lineage ever awakens.
## godot --headless --path . -s res://tools/seven_peoples.gd -- seed=31 ticks=3500 [report=250] [out=path/to/chronicle.md]
func _initialize() -> void:
	var args := {"warmup": "250", "seed": "31", "ticks": "3500", "report": "250", "out": ""}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2: args[kv[0]] = kv[1]
	var sim := EcoSim.new()
	sim.generate(int(args["seed"]))
	sim.no_dawns = true
	for t in int(args.get("warmup", "250")): sim.step()      # let the ecosystem settle first (nobody is sentient yet), as in a natural run
	print("warmup done at tick %d" % sim.tick)
	var rng := RandomNumberGenerator.new(); rng.seed = int(args["seed"]) * 7919 + 13
	# best deme per species
	var best := {}
	for r in sim.pops.size():
		for d in sim.pops[r]:
			var sp: int = d["sp"]
			if not best.has(sp) or d["n"] > best[sp]["d"]["n"]: best[sp] = {"d": d, "r": r}
	var totals := {}
	for r in sim.pops.size():
		for d in sim.pops[r]: totals[d["sp"]] = float(totals.get(d["sp"], 0.0)) + d["n"]
	var cand: Array = []
	for sp in best:
		if float(totals[sp]) < 300.0 or float(best[sp]["d"]["n"]) < 40.0: continue          # equal footing: only lineages numerous enough to found a viable people can be chosen
		var g: PackedFloat32Array = best[sp]["d"]["g"]
		if Invention.effective_manip(g) > 0.2 or g[Genome.I_SECRETE] > 0.5 or g[Genome.I_BURROW] > 0.5 and sim.cog_index(g) > 0.2: cand.append(sp)
	_shuffle(cand, rng)
	var kinds := {
		"flier": func(sp): return sim.species[sp]["bp"] in [Genome.BP.AVIAN, Genome.BP.BAT, Genome.BP.INSECT],
		"swimmer": func(sp): return Genome.aquatic_bp(sim.species[sp]["bp"]),
		"burrower": func(sp): return best[sp]["d"]["g"][Genome.I_BURROW] > 0.5,
		"limbless manipulator": func(sp): return Invention.effective_manip(best[sp]["d"]["g"]) > 0.2 and (best[sp]["d"]["g"][Genome.I_SECRETE] > 0.5 or Genome.get_g(best[sp]["d"]["g"], "grip") > 0.3),
	}
	var chosen: Array = []
	var seen_arch := {}      # seven DIFFERENT species: sub-lineages of one archetype count as one
	var uniq: Array = []
	for sp in cand:
		var ar: String = sim.species[sp]["arch"]
		if not seen_arch.has(ar): seen_arch[ar] = true; uniq.append(sp)
	cand = uniq
	for k in kinds:
		for sp in cand:
			if not chosen.has(sp) and kinds[k].call(sp): chosen.append(sp); print("pick (%s): %s" % [k, sim.species[sp]["name"]]); break
	for sp in cand:
		if chosen.size() >= 7: break
		if not chosen.has(sp): chosen.append(sp); print("pick (random): %s" % sim.species[sp]["name"])
	sim.dawn_only = chosen.duplicate()      # a fallen people of the seven may wake again; nobody else ever does
	var ids: Array = []
	for sp in chosen:
		var civ := Civ.found(sim, best[sp]["d"], best[sp]["r"])
		civ["grace_until"] = sim.tick + 150          # equal footing: every founding people gets the same grace period before attrition can end it
		var br: int = best[sp]["r"]
		for r in sim.pops.size():
			if absi(r % EcoSim.RW - br % EcoSim.RW) <= 2 and absi(r / EcoSim.RW - br / EcoSim.RW) <= 2:
				for d in sim.pops[r]:
					if d["sp"] == sp and d["civ"] < 0 and not civ["regions"].has(r): civ["regions"].append(r)      # neighbouring kin join the culture
		ids.append(civ["id"])
		print("t0 %s: %s (%s, %s, path %s, ambition %s)" % [sim.species[sp]["name"], civ["name"], sim.species[sp]["arch"], civ["society"], civ["path"], civ["ambition"]])
	var total := int(args["ticks"]); var rep := int(args["report"])
	var log := PackedStringArray()
	log.append("# Seven peoples chronicle (seed %s)\n" % args["seed"])
	for t in total:
		sim.step()
		if (t + 1) % rep == 0:
			var line := "## tick %d (year %d)\n" % [sim.tick, sim.tick / 4]
			for sp in chosen:
				var best_c: Dictionary = {}; var alive := 0; var founded := 0
				for c in sim.civs:
					if c["sp"] != sp: continue
					founded += 1
					if c["collapsed"] < 0:
						alive += 1
						if best_c.is_empty() or c["era"] > best_c["era"] or (c["era"] == best_c["era"] and c["xp"] > best_c["xp"]): best_c = c
				if best_c.is_empty(): line += "- **%s**: no living culture (founded %d)\n" % [sim.species[sp]["name"], founded]; continue
				line += "- **%s**: %d living cultures (%d founded); leading: %s, %s age, %d tools, %d regions, %d structures, wealth %.0f, unrest %.2f, power rank %s, programme %d%%%s\n" % [sim.species[sp]["name"], alive, founded, best_c["name"], Civ.ERA_NAMES[best_c["era"]], best_c["know"].size(), best_c["regions"].size(), best_c["structures"].size(), best_c["wealth"], best_c["unrest"], str(best_c.get("power_rank", "-")), int(100.0 * float(best_c.get("space_prog", 0.0))), " IN ORBIT" if best_c.get("orbit_t", -1) >= 0 else ""]
			print(line); log.append(line)
	log.append("\n## Signature tools and monuments (leading living culture of each species)")
	for sp in chosen:
		var c: Dictionary = {}
		for o in sim.civs:
			if o["sp"] == sp and (c.is_empty() or (o["collapsed"] < 0 and (c["collapsed"] >= 0 or o["era"] > c["era"]))): c = o
		if c.is_empty(): continue
		log.append("### %s - %s" % [sim.species[sp]["name"], c["name"]])
		log.append("Era: %s. Orbit: %s. Colonies: %d. %s" % [Civ.ERA_NAMES[c["era"]], ("tick %d" % c["orbit_t"]) if c.get("orbit_t", -1) >= 0 else "not reached", int(c.get("colonies", 0)), "(collapsed)" if c["collapsed"] >= 0 else ""])
		for fn in c["know"]: log.append("- tool %s: %s (%.2f)" % [fn, c["know"][fn]["name"], c["know"][fn]["score"]])
		var kinds_n := {}
		for st in c["structures"]:
			if st["state"] == "alive": kinds_n["%s/%s" % [st["kind"], st["style"]]] = int(kinds_n.get("%s/%s" % [st["kind"], st["style"]], 0)) + 1
		log.append("- monuments: %s" % str(kinds_n))
	log.append("\n## Key events")
	for e in sim.history + sim.events:
		if e["type"] in ["era", "space", "conquest", "collapse", "crisis", "hegemony"] and e["sp"] in chosen: log.append("- t%d %s" % [e["tick"], e["text"]])
	for e in sim.history + sim.events:
		if e["type"] == "collapse": print("  t%d [%s] %s" % [e["tick"], sim.species[e["sp"]]["arch"], e["text"]])
	print("first to orbit: %s" % (sim.civs[sim.space_first]["name"] if sim.space_first >= 0 else "none"))
	if args["out"] != "":
		var f := FileAccess.open(args["out"], FileAccess.WRITE); f.store_string("\n".join(log)); f.close()
	quit()

func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1); var t = a[i]; a[i] = a[j]; a[j] = t
