extends SceneTree
## Why do peoples die, per kind? godot --headless --path . -s res://tools/collapse_report.gd -- ckpt=a.ckpt,b.ckpt
func _initialize():
	var paths: Array = []
	for u in OS.get_cmdline_user_args(): if u.begins_with("ckpt="): paths = u.substr(5).split(",")
	var by := {}
	for p in paths:
		var sim := EcoSim.new()
		if not sim.load_checkpoint(p): continue
		for c in sim.civs:
			var a: String = sim.species[c["sp"]]["arch"]
			if not by.has(a): by[a] = {"n": 0, "alive": 0, "max_era": 0, "why": {}, "life": 0, "origin": {}, "pop_at_end": 0.0}
			var e: Dictionary = by[a]
			e["n"] += 1; e["max_era"] = maxi(int(e["max_era"]), int(c["era"]))
			var o: String = str(c.get("origin", "dawn")); e["origin"][o] = int(e["origin"].get(o, 0)) + 1
			if c["collapsed"] < 0: e["alive"] += 1
			else:
				var w: String = str(c.get("collapse_why", "?")); e["why"][w] = int(e["why"].get(w, 0)) + 1
				e["life"] += int(c["collapsed"]) - int(c["founded"])
				e["pop_at_end"] += float(c.get("pop", 0.0))
	var keys := by.keys(); keys.sort_custom(func(a, b): return by[a]["n"] > by[b]["n"])
	for k in keys:
		var e: Dictionary = by[k]
		var dead: int = e["n"] - e["alive"]
		print("%-10s founded %3d (%s) alive %2d best age %d | dead: mean life %4d ticks, mean pop at death %.0f, why %s" % [k, e["n"], str(e["origin"]), e["alive"], e["max_era"], e["life"] / maxi(dead, 1), e["pop_at_end"] / maxi(dead, 1), str(e["why"])])
	quit()
