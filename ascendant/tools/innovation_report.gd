extends SceneTree
## Do evolutionary routes complete? godot --headless --path . -s res://tools/innovation_report.gd -- seed=5 ticks=3000
func _initialize():
	var seed_v := 5; var ticks := 3000; Innovations.enabled = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="): seed_v = int(a.substr(5))
		if a.begins_with("ticks="): ticks = int(a.substr(6))
		if a.begins_with("innov="): Innovations.enabled = a.substr(6) == "1"
	var sim := EcoSim.new(); sim.generate(seed_v)
	var first := {}
	for i in ticks:
		sim.step()
		for e in sim.events:
			if e["type"] == "innovation" and not first.has(e["text"]): first[e["text"]] = e["tick"]
		if sim.tick % 500 == 0: sim.events = sim.events.slice(maxi(sim.events.size() - 400, 0))
	var rows := []
	for sp in sim.species:
		if sp["extinct"] >= 0 or Innovations.applicable(int(sp["bp"])).is_empty(): continue
		var best := ""
		for e in Innovations.applicable(int(sp["bp"])):
			var p := Innovations.progress_of(sp, e["id"]); if Innovations.unlocked(sp, e["id"]): p = 1.0
			if p > 0.0: best += " %s %d%%" % [e["id"], int(100.0 * p)]
		if best != "": rows.append("%s (%s):%s" % [sp["name"], sp["arch"], best])
	var aq := {}
	for c in sim.civs:
		var bp: int = int(sim.species[c["sp"]]["bp"])
		if Genome.aquatic_bp(bp) or bp == Genome.BP.MOLLUSC or bp == Genome.BP.TURTLE:
			var k: String = sim.species[c["sp"]]["arch"]
			if not aq.has(k): aq[k] = {"founded": 0, "live": 0, "top_era": 0, "first": 99999}
			aq[k]["founded"] += 1; aq[k]["first"] = mini(int(aq[k]["first"]), int(c["founded"]))
			if c["collapsed"] < 0: aq[k]["live"] += 1; aq[k]["top_era"] = maxi(int(aq[k]["top_era"]), int(c["era"]))
	print("seed %d DONE unlocks=%s | progress: %s | peoples from evolved-route kinds: %s" % [seed_v, str(first), "; ".join(rows), str(aq)])
	quit()
