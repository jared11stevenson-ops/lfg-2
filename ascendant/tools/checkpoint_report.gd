extends SceneTree
## Analyse a saved world. godot --headless --path . -s res://tools/checkpoint_report.gd -- path=/tmp/x.ckpt lines=40
func _terrain(sim: EcoSim, r: int) -> String:
	if sim.water[r] > 0.6: return "deep water"
	if sim.water[r] > 0.2: return "shore/marsh"
	if sim.elev[r] > 0.65: return "highland"
	if sim.elev[r] > 0.5: return "hills"
	if sim.trees[r] > 0.4: return "forest"
	return "plain"

func _initialize():
	var args := {"path": "", "lines": "40"}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2: args[kv[0]] = kv[1]
	Genome.cog_cap_floor = 0.6
	var sim := EcoSim.new()
	if not sim.load_checkpoint(args["path"]): print("cannot load ", args["path"]); quit(); return
	print("world at tick %d (year %d): %d civs ever, hegemon %d, first to orbit %d, first to transcend %d" % [sim.tick, sim.tick / 4, sim.civs.size(), sim.hegemon, sim.space_first, sim.transcended_first])
	var kr := 0.0
	for r in sim.plant_k.size(): kr += sim.plant_k[r] / maxf(sim.base_k[r], 1.0)
	var pol := 0.0
	for r in sim.pollution.size(): pol += sim.pollution[r]
	print("land fertility %.2f of start, mean pollution %.3f" % [kr / sim.plant_k.size(), pol / sim.pollution.size()])
	var soc := {}; var terr := {}
	for c in sim.civs:
		var k: String = c["society"]
		if not soc.has(k): soc[k] = {"n": 0, "alive": 0, "era_sum": 0, "top": 0, "orbit": 0, "col": 0, "trans": 0, "why": {}}
		var r: Dictionary = soc[k]
		r["n"] += 1
		if c["collapsed"] < 0: r["alive"] += 1; r["era_sum"] += c["era"]
		else: r["why"][c.get("collapse_why", "?")] = r["why"].get(c.get("collapse_why", "?"), 0) + 1
		r["top"] = maxi(r["top"], c["era"]); r["col"] += int(c.get("colonies", 0))
		if c.get("orbit_t", -1) >= 0: r["orbit"] += 1
		if c.get("transcended_t", -1) >= 0: r["trans"] += 1
		if c["collapsed"] < 0:
			var t := _terrain(sim, c["home"])
			if not terr.has(t): terr[t] = {"n": 0, "era": 0}
			terr[t]["n"] += 1; terr[t]["era"] += c["era"]
	var reborn := 0
	for c in sim.civs:
		if c.get("reborn", false): reborn += 1
	print("cultures reborn from a fallen people's heritage: %d of %d" % [reborn, sim.civs.size()])
	print("society     civs alive avgEra topEra orbit colonies transcended  collapse reasons")
	for k in soc:
		var r: Dictionary = soc[k]
		print("%-10s %5d %5d %6.1f %6s %5d %8d %11d  %s" % [k, r["n"], r["alive"], float(r["era_sum"]) / maxf(r["alive"], 1), Civ.ERA_NAMES[r["top"]], r["orbit"], r["col"], r["trans"], str(r["why"])])
	# who rules, and what blocks the settled civs from transcending
	if sim.hegemon >= 0:
		var h: Dictionary = sim.civs[sim.hegemon]
		print("world ruler: %s (%s) era %s, %d regions, dominion %.3f, unrest %.2f, colonies %d" % [h["name"], h["society"], Civ.ERA_NAMES[h["era"]], h["regions"].size(), h["dominion"], h["unrest"], int(h.get("colonies", 0))])
	var settled_n := 0; var need_cols := 0; var need_core := 0; var need_time := 0; var ready := 0
	for c in sim.civs:
		if c["collapsed"] >= 0 or c.get("settled_t", -1) < 0 or c.get("transcended_t", -1) >= 0: continue
		settled_n += 1
		var ok_c: bool = int(c.get("colonies", 0)) >= 6
		var ok_m: bool = c["know"].has("mind_core")
		var ok_t: bool = sim.tick - int(c["settled_t"]) > 400
		if not ok_c: need_cols += 1
		if not ok_m: need_core += 1
		if not ok_t: need_time += 1
		if ok_c and ok_m and ok_t: ready += 1
	print("settled-sky civs not yet transcended: %d  (missing 6 colonies: %d, missing mind core: %d, still within the 400-tick wait: %d, ready: %d)" % [settled_n, need_cols, need_core, need_time, ready])
	print("home terrain of living civs: avg era")
	for t in terr: print("   %-12s %3d civs  avg era %.1f" % [t, terr[t]["n"], float(terr[t]["era"]) / terr[t]["n"]])
	var by_route := {}
	for c in sim.civs:
		if c["collapsed"] >= 0: continue
		var p: String = c["path"]
		if not by_route.has(p): by_route[p] = {"n": 0, "era": 0}
		by_route[p]["n"] += 1; by_route[p]["era"] += c["era"]
	print("technological route of living civs: avg era")
	for p in by_route: print("   %-13s %3d civs  avg era %.1f" % [p, by_route[p]["n"], float(by_route[p]["era"]) / by_route[p]["n"]])
	print("chronicle (last %s):" % args["lines"])
	for line in sim.chronicle(int(args["lines"])): print("   " + line)
	quit()
