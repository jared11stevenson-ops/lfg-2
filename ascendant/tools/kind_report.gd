extends SceneTree
## Per-kind fairness across several saved worlds: how far does each kind of animal get?
## godot --headless --path . -s res://tools/kind_report.gd -- ckpt=a.ckpt,b.ckpt,c.ckpt
func _initialize():
	var paths: Array = []
	for u in OS.get_cmdline_user_args(): if u.begins_with("ckpt="): paths = u.substr(5).split(",")
	var by := {}
	var worlds := 0
	for p in paths:
		var sim := EcoSim.new()
		if not sim.load_checkpoint(p): continue
		worlds += 1
		for c in sim.civs:
			var a: String = sim.species[c["sp"]]["arch"]
			if not by.has(a): by[a] = {"founded": 0, "alive": 0, "max_era": 0, "orbit": 0, "trans": 0, "worlds_orbit": {}, "worlds_seen": {}}
			var e: Dictionary = by[a]
			e["founded"] += 1; e["worlds_seen"][p] = true
			e["max_era"] = maxi(int(e["max_era"]), int(c["era"]))
			if c["collapsed"] < 0: e["alive"] += 1
			if c.get("orbit_t", -1) >= 0: e["orbit"] += 1; e["worlds_orbit"][p] = true
			if c.get("transcended_t", -1) >= 0: e["trans"] += 1
	var keys := by.keys(); keys.sort_custom(func(x, y): return by[x]["orbit"] > by[y]["orbit"] or (by[x]["orbit"] == by[y]["orbit"] and by[x]["max_era"] > by[y]["max_era"]))
	print("%d worlds. kind: peoples founded / alive at end / best age reached / peoples that reached orbit (worlds where any did) / transcended" % worlds)
	var never := []
	for k in keys:
		var e: Dictionary = by[k]
		print("  %-10s %3d / %2d / age %d / orbit %d (%d of %d worlds) / transcended %d" % [k, e["founded"], e["alive"], e["max_era"], e["orbit"], e["worlds_orbit"].size(), e["worlds_seen"].size(), e["trans"]])
		if e["orbit"] == 0: never.append(k)
	print("kinds with no orbit at all: %d of %d: %s" % [never.size(), keys.size(), str(never)])
	quit()
