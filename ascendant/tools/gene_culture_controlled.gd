extends SceneTree
## Controlled gene-culture test: godot --headless --path . -s res://tools/gene_culture_controlled.gd -- seed=5 shaping=1
## Two big peoples are given fixed norms from tick 600 (A: Open Inquiry + Peace Oath, B: Honour Duels + Deep Hearth Rite); mean traits of their animals are compared at 600 and 1300.
func _initialize():
	var seed_v := 5; Memes.shaping = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="): seed_v = int(a.substr(5))
		if a.begins_with("shaping="): Memes.shaping = a.substr(8) == "1"
	var want := Memes.shaping
	var paired := OS.get_cmdline_user_args().has("paired=1")
	if paired: Memes.shaping = false          # identical world up to tick 600 in both arms; shaping differs only afterwards
	var sim := EcoSim.new(); sim.generate(seed_v)
	for i in 600: sim.step()
	if paired: Memes.shaping = want
	var live := sim.civs.filter(func(c): return c["collapsed"] < 0 and float(c["pop"]) > 30.0)
	live.sort_custom(func(a, b): return float(a["pop"]) > float(b["pop"]))
	if live.size() < 2: print("seed %d: fewer than two peoples" % seed_v); quit(); return
	var A: Dictionary = live[0]; var B: Dictionary = live[1]
	var mA := ["inquiry", "peace_oath"]; var mB := ["duel", "deep_hearth"]
	var before := [_means(sim, A), _means(sim, B)]
	for i in 700:
		A["memes"] = mA.duplicate(); B["memes"] = mB.duplicate()
		sim.step()
	var after := [_means(sim, A), _means(sim, B)]
	# one aligned score per people: mean change of its targeted traits, signed toward what the norms favour
	var sa: float = (after[0]["c_curio"] - before[0]["c_curio"] + after[0]["c_learn"] - before[0]["c_learn"] - (after[0]["aggr"] - before[0]["aggr"]) + after[0]["social"] - before[0]["social"]) / 4.0
	var sb: float = (after[1]["aggr"] - before[1]["aggr"] + after[1]["strength"] - before[1]["strength"] + after[1]["burrow"] - before[1]["burrow"]) / 3.0
	var okA: bool = before[0]["n"] >= 5 and after[0]["n"] >= 5
	var okB: bool = before[1]["n"] >= 5 and after[1]["n"] >= 5
	print("RESULT seed %d shaping=%s A_aligned %s B_aligned %s  (demes A %d->%d, B %d->%d)" % [seed_v, str(Memes.shaping), ("%+.4f" % sa) if okA else "NA", ("%+.4f" % sb) if okB else "NA", before[0]["n"], after[0]["n"], before[1]["n"], after[1]["n"]])
	quit()
func _means(sim: EcoSim, c: Dictionary) -> Dictionary:
	var t := {"c_curio": 0.0, "c_learn": 0.0, "aggr": 0.0, "social": 0.0, "strength": 0.0, "burrow": 0.0, "n": 0}
	for r in c["regions"]:
		for d in sim.pops[r]:
			if d["civ"] != c["id"]: continue
			for k in ["c_curio", "c_learn", "aggr", "social", "strength", "burrow"]: t[k] += d["g"][Genome.IDX[k]]
			t["n"] += 1
	if t["n"] > 0:
		for k in ["c_curio", "c_learn", "aggr", "social", "strength", "burrow"]: t[k] /= t["n"]
	return t
