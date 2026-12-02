extends SceneTree
## Oracle calibration data: godot --headless --path . -s res://tools/oracle_calib.gd -- seed=41 max=1700
## Prints ROW lines (seed tick id eta g_other out hit) for offline fitting; hit=1 for the eventual first to orbit.
func _initialize():
	var seed_v := 41; var maxt := 1700
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="): seed_v = int(a.substr(5))
		if a.begins_with("max="): maxt = int(a.substr(4))
	var sim := EcoSim.new(); sim.generate(seed_v)
	var snaps: Array = []
	while sim.tick < maxt and sim.space_first < 0:
		sim.step()
		if sim.tick >= 500 and sim.tick % 100 == 0 and sim.space_first < 0:
			var rows: Array = []
			for c in sim.civs:
				if c["collapsed"] >= 0 or int(c["era"]) < 2: continue
				var go := 1.0
				if float(c["unrest"]) >= 1.3: go *= 0.5
				if int(c["vassal_of"]) >= 0: go *= 0.2
				if float(c["wealth"]) < 10.0: go *= 0.7
				rows.append([c["id"], Oracle.eta(sim, c), go, 1 if int(c.get("power_rank", 999)) > sim.power_leaders else 0])
			snaps.append([sim.tick, rows])
	var w: int = sim.space_first
	print("OUTCOME seed=%d tick=%d winner=%d" % [seed_v, sim.tick, w])
	if w < 0: quit(); return
	for s in snaps:
		for r in s[1]:
			print("ROW %d %d %d %.1f %.3f %d %d" % [seed_v, s[0], r[0], r[1], r[2], r[3], 1 if int(r[0]) == w else 0])
	quit()
