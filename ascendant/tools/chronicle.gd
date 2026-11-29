extends SceneTree
## Print the story of a simulated world. godot --headless --path . -s res://tools/chronicle.gd -- seed=10 ticks=600 lines=80
func _initialize():
	var args := {"seed": "10", "ticks": "600", "lines": "80"}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2: args[kv[0]] = kv[1]
	var sim := EcoSim.new()
	sim.generate(int(args["seed"]))
	for t in int(args["ticks"]): sim.step()
	for line in sim.chronicle(int(args["lines"])): print(line)
	var counts := {}
	for e in sim.events: counts[e["type"]] = counts.get(e["type"], 0) + 1
	print("event counts: ", counts)
	quit()
