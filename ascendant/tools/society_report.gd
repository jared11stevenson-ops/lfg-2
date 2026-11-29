extends SceneTree
## Per-society comparison: do different peoples actually live differently?
## godot --headless --path . -s res://tools/society_report.gd -- seed=10 ticks=600
func _initialize():
	var args := {"seed": "10", "ticks": "600"}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2: args[kv[0]] = kv[1]
	var sim := EcoSim.new()
	sim.generate(int(args["seed"]))
	for t in int(args["ticks"]): sim.step()
	var rows := {}
	for c in sim.civs:
		var k: String = c["society"]
		if not rows.has(k): rows[k] = {"n": 0, "alive": 0, "regions": 0, "era": 0, "top": 0, "struct": 0, "wealth": 0.0, "vassal": 0, "leader": 0, "amb": {}}
		var r: Dictionary = rows[k]
		r["n"] += 1
		if c["collapsed"] < 0: r["alive"] += 1
		r["regions"] += c["regions"].size(); r["era"] += c["era"]; r["top"] = maxi(r["top"], c["era"]); r["struct"] += c["structures"].size(); r["wealth"] += c["wealth"]
		if c["vassal_of"] >= 0: r["vassal"] += 1
		if c["leader"] != "": r["leader"] += 1
		r["amb"][c["ambition"]] = r["amb"].get(c["ambition"], 0) + 1
	print("society      civs alive  avgRegions avgEra topEra avgStruct vassals leaders  ambitions")
	for k in rows:
		var r: Dictionary = rows[k]
		var n: float = maxf(r["n"], 1)
		print("%-12s %4d %5d  %9.1f %6.1f %6d %9.1f %7d %7d  %s" % [k, r["n"], r["alive"], r["regions"] / n, r["era"] / n, r["top"], r["struct"] / n, r["vassal"], r["leader"], str(r["amb"])])
	var wars := 0; var conq := 0
	for e in sim.events:
		if e["type"] == "war": wars += 1
		if e["type"] == "conquest": conq += 1
	print("wars %d  conquests %d  hegemon %d" % [wars, conq, sim.hegemon])
	quit()
