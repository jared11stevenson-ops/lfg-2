extends SceneTree
## godot --headless --path . -s res://tools/personality_report.gd -- seed=5 ticks=2000 pers=1
func _initialize():
	var seed_v := 5; var ticks := 2000; Personality.enabled = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="): seed_v = int(a.substr(5))
		if a.begins_with("ticks="): ticks = int(a.substr(6))
		if a.begins_with("pers="): Personality.enabled = a.substr(5) == "1"
		if a.begins_with("crowd="): Personality.CROWD = float(a.substr(6))
	var sim := EcoSim.new(); sim.generate(seed_v)
	var first5 := -1
	for i in ticks:
		sim.step()
		if first5 < 0:
			for c in sim.civs: if int(c.get("era", 0)) >= 5: first5 = sim.tick; break
	var start := {"economic": 0, "military": 0, "technological": 0}; var end := {"economic": 0, "military": 0, "technological": 0}
	var sw := 0; var live := 0; var orb := 0; var changed := 0
	for c in sim.civs:
		if c.has("amb0"): start[c["amb0"]] += 1
		if c["collapsed"] >= 0: continue
		live += 1; end[c["ambition"]] += 1; sw += int(c.get("pers_switches", 0)); if int(c.get("pers_switches", 0)) > 0: changed += 1
		if c.get("orbit_t", -1) >= 0: orb += 1
	print("seed %d pers=%s DONE first_era5=%d live=%d orbiters=%d switches=%d peoples_that_changed=%d founding_ambitions(all ever)=%s ambitions_now(live)=%s" % [seed_v, str(Personality.enabled), first5, live, orb, sw, changed, str(start), str(end)])
	quit()
