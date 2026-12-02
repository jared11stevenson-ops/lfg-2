extends SceneTree
## Gene-culture measurement: godot --headless --path . -s res://tools/gene_culture_report.gd -- seed=5 ticks=1500 shaping=1
## For each norm with a gene pressure: mean value of its first trait in the animals of peoples that hold it vs peoples that do not.
func _initialize():
	var seed_v := 5; var ticks := 1500; Memes.shaping = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="): seed_v = int(a.substr(5))
		if a.begins_with("ticks="): ticks = int(a.substr(6))
		if a.begins_with("shaping="): Memes.shaping = a.substr(8) == "1"
	var sim := EcoSim.new(); sim.generate(seed_v)
	for i in ticks: sim.step()
	var sums := {}   # meme -> [held_sum, held_n, other_sum, other_n]
	for c in sim.civs:
		if c["collapsed"] >= 0: continue
		var held: Array = c.get("memes", [])
		for r in c["regions"]:
			for d in sim.pops[r]:
				if d["civ"] != c["id"]: continue
				for id in Memes.GENES:
					var t: String = Memes.GENES[id].keys()[0]
					var v: float = d["g"][Genome.IDX[t]] * (1.0 if int(Memes.GENES[id][t]) > 0 else -1.0)      # sign-aligned: higher = more in the norm's direction
					if not sums.has(id): sums[id] = [0.0, 0, 0.0, 0]
					if held.has(id): sums[id][0] += v; sums[id][1] += 1
					else: sums[id][2] += v; sums[id][3] += 1
	var rows := []
	for id in sums:
		var s: Array = sums[id]
		if s[1] > 0 and s[3] > 0: rows.append("%s %+.3f (n %d vs %d)" % [id, s[0] / s[1] - s[2] / s[3], s[1], s[3]])
	print("seed %d shaping=%s: holders minus non-holders, aligned to the norm's direction: %s" % [seed_v, str(Memes.shaping), "; ".join(rows)])
	quit()
