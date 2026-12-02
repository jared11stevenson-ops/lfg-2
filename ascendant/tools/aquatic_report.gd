extends SceneTree
## What if aquatic animals could awaken? godot --headless --path . -s res://tools/aquatic_report.gd -- seed=5 ticks=2000 aquatic=1
func _initialize():
	var seed_v := 5; var ticks := 2000; EcoSim.aquatic_awaken = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="): seed_v = int(a.substr(5))
		if a.begins_with("ticks="): ticks = int(a.substr(6))
		if a.begins_with("aquatic="): EcoSim.aquatic_awaken = a.substr(8) == "1"
	var sim := EcoSim.new(); sim.generate(seed_v)
	for i in ticks: sim.step()
	var aq := {}; var land_live := 0; var aq_live := 0; var orb_aq := 0; var orb_land := 0; var top_aq := 0
	for c in sim.civs:
		var bp: int = int(sim.species[c["sp"]]["bp"])
		var is_aq := Genome.aquatic_bp(bp)
		var arch: String = sim.species[c["sp"]]["arch"]
		if is_aq: aq[arch] = int(aq.get(arch, 0)) + 1
		if c["collapsed"] < 0:
			if is_aq: aq_live += 1; top_aq = maxi(top_aq, int(c["era"]))
			else: land_live += 1
		if c.get("orbit_t", -1) >= 0:
			if is_aq: orb_aq += 1
			else: orb_land += 1
	print("seed %d aquatic_awaken=%s DONE aquatic_peoples_founded=%s aquatic_live=%d top_aquatic_era=%d land_live=%d orbiters aquatic=%d land=%d" % [seed_v, str(EcoSim.aquatic_awaken), str(aq), aq_live, top_aq, land_live, orb_aq, orb_land])
	quit()
