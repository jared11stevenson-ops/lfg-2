extends SceneTree
## Planetary state measurement: godot --headless --path . -s res://tools/planet_report.gd -- seed=5 ticks=1500 planet=1
func _initialize():
	var seed_v := 5; var ticks := 1500; Planet.enabled = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="): seed_v = int(a.substr(5))
		if a.begins_with("ticks="): ticks = int(a.substr(6))
		if a.begins_with("planet="): Planet.enabled = a.substr(7) == "1"
	var sim := EcoSim.new(); sim.generate(seed_v)
	var first5 := -1
	for i in ticks:
		sim.step()
		if first5 < 0:
			for c in sim.civs: if int(c.get("era", 0)) >= 5: first5 = sim.tick; break
		if sim.tick % 250 == 0:
			var acc := 0; var emit := 0.0
			for c in sim.civs:
				if c["collapsed"] >= 0: continue
				emit += float(c.get("emit", 0.0)); if Planet.accord_active(c, sim.tick): acc += 1
			print("seed %d planet=%s tick %d: health %.2f warming %.3f ghg %.1f emit/tick %.4f accords %d" % [seed_v, str(Planet.enabled), sim.tick, sim.biosphere if Planet.enabled else Planet.health(sim), sim.warming, sim.ghg, emit, acc])
	var ev := 0
	for e in sim.events: if e["type"] == "planet": ev += 1
	var live := 0; var orb := 0; var trans := 0; var pop := 0.0
	for c in sim.civs:
		if c["collapsed"] < 0: live += 1; pop += float(c["pop"])
		if c.get("orbit_t", -1) >= 0: orb += 1
		if c.get("transcended_t", -1) >= 0: trans += 1
	print("seed %d planet=%s DONE first_era5=%d planet_events=%d live=%d orbiters=%d transcended=%d civ_pop=%d health=%.2f warming=%.3f" % [seed_v, str(Planet.enabled), first5, ev, live, orb, trans, int(pop), sim.biosphere if Planet.enabled else Planet.health(sim), sim.warming])
	quit()
