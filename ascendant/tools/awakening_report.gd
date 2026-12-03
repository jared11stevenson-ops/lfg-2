extends SceneTree
## Who awakens? godot --headless --path . -s res://tools/awakening_report.gd -- seed=5 ticks=2000 lowsilk=1
func _initialize():
	var seed_v := 5; var ticks := 2000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="): seed_v = int(a.substr(5))
		if a.begins_with("ticks="): ticks = int(a.substr(6))
		if a.begins_with("lowsilk="): Genome.low_wild_secretion = a.substr(8) == "1"
	var sim := EcoSim.new(); sim.generate(seed_v)
	for i in ticks: sim.step()
	var founded := {}; var first := {}; var live := 0; var orb := 0
	for c in sim.civs:
		var k: String = sim.species[c["sp"]]["arch"]
		if c.get("origin", "dawn") == "dawn": founded[k] = int(founded.get(k, 0)) + 1; first[k] = mini(int(first.get(k, 99999)), int(c["founded"]))
		if c["collapsed"] < 0: live += 1
		if c.get("orbit_t", -1) >= 0: orb += 1
	print("seed %d lowsilk=%s DONE independent_dawns_by_kind=%s live=%d orbiters=%d" % [seed_v, str(Genome.low_wild_secretion), str(founded), live, orb])
	quit()
