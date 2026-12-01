extends SceneTree
## Why has no one reached orbit? Prints each living era>=5 people's blocker.  godot --headless --path . -s res://tools/orbit_blockers.gd -- seed=23 ticks=1500
func _init() -> void:
	var args := {"seed": "23", "ticks": "1500"}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2: args[kv[0]] = kv[1]
	var sim := EcoSim.new()
	if args.get("from", "") != "":
		sim.load_checkpoint(args["from"])
	else:
		sim.generate(int(args["seed"]))
	for t in int(args["ticks"]): sim.step()
	print("tick %d power_leaders %d hegemon %d" % [sim.tick, sim.power_leaders, sim.hegemon])
	var counts := {}
	for c in sim.civs:
		if c["collapsed"] >= 0 or int(c["era"]) < 5: continue
		var txt := Civ.orbit_blocker_text(sim, c)
		print("  %s/%s (era %d, rank %s, unrest %.2f, wealth %.0f, prog %.2f): %s" % [sim.species[c["sp"]]["arch"], c["name"], c["era"], str(c.get("power_rank", "?")), c["unrest"], c["wealth"], c.get("space_prog", 0.0), txt])
		var key: String = txt.split(":")[0] + ":" + txt.substr(txt.find(":") + 1, 20)
		counts[key] = int(counts.get(key, 0)) + 1
	print("blockers ", counts)
	for e in sim.history + sim.events:
		if e["type"] == "space": print("  t%d %s" % [e["tick"], e["text"]])
	quit()
