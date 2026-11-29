extends SceneTree
## Ecosystem health diagnostics: dominance, evenness, extinction, population per region, trophic balance.
## godot --headless --path . -s res://tools/sim_diag.gd -- seed=3 ticks=300
func _initialize():
	var args := {"seed": "3", "ticks": "300"}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2: args[kv[0]] = kv[1]
	var sim := EcoSim.new()
	sim.generate(int(args["seed"]))
	for t in int(args["ticks"]): sim.step()
	var by_sp := {}
	var occupied := 0
	for r in sim.pops.size():
		if sim.pops[r].size() > 0: occupied += 1
		for p in sim.pops[r]:
			by_sp[p["sp"]] = by_sp.get(p["sp"], 0.0) + p["n"]
	var tot := 0.0
	for k in by_sp: tot += by_sp[k]
	var rows := []
	for k in by_sp: rows.append([by_sp[k], k])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	var H := 0.0
	for k in by_sp:
		var pr: float = by_sp[k] / tot
		H -= pr * log(pr)
	print("regions %d occupied %d  total %d  species alive %d  shannon %.2f (max %.2f)  pop/region %.0f" % [sim.pops.size(), occupied, tot, by_sp.size(), H, log(by_sp.size()), tot / maxf(occupied, 1)])
	var bp_tot := {}
	for k in by_sp:
		var bp: int = sim.species[k]["bp"]
		bp_tot[Genome.BP_NAMES[bp]] = bp_tot.get(Genome.BP_NAMES[bp], 0.0) + by_sp[k]
	var bps := []
	for k in bp_tot: bps.append("%s %.0f%%" % [k, 100.0 * bp_tot[k] / tot])
	print("by body plan: ", ", ".join(bps))
	for i in mini(8, rows.size()):
		var s: Dictionary = sim.species[rows[i][1]]
		print("  %-22s %-9s %5.1f%%" % [s["name"], Genome.BP_NAMES[s["bp"]], 100.0 * rows[i][0] / tot])
	var plant_f := 0.0
	for r in sim.plant.size(): plant_f += sim.plant[r] / maxf(sim.plant_k[r], 1.0)
	print("mean plant fill %.2f  extinct %d / ever %d" % [plant_f / sim.plant.size(), sim.species.size() - by_sp.size(), sim.species.size()])
	var ex := []
	for sp in sim.species:
		if sp["extinct"] >= 0: ex.append("%s(t%d)" % [sp["name"], sp["extinct"]])
	print("extinct: ", ", ".join(ex))
	quit()
