extends SceneTree
## Memetics measurement: godot --headless --path . -s res://tools/meme_report.gd -- seed=5 ticks=1200 memes=1
func _initialize():
	var seed_v := 5; var ticks := 1200; Memes.enabled = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="): seed_v = int(a.substr(5))
		if a.begins_with("ticks="): ticks = int(a.substr(6))
		if a.begins_with("memes="): Memes.enabled = a.substr(6) == "1"
	var sim := EcoSim.new(); sim.generate(seed_v)
	var first_orbit := -1
	for i in ticks:
		sim.step()
		if first_orbit < 0:
			for c in sim.civs:
				if int(c.get("era", 0)) >= 5: first_orbit = sim.tick; break
	var live := sim.civs.filter(func(c): return c["collapsed"] < 0)
	var counts := {}; var tot := 0; var ev := 0
	for c in live:
		for id in c.get("memes", []): counts[id] = int(counts.get(id, 0)) + 1; tot += 1
	var breed := 0; var per_civ := {}
	for e in sim.events:
		if e["type"] == "meme": ev += 1
		if e["type"] == "meme" and str(e["text"]).contains("breeding toward"):
			breed += 1; per_civ[e["sp"]] = int(per_civ.get(e["sp"], 0)) + 1
	var mx := 0
	for k in per_civ: mx = maxi(mx, int(per_civ[k]))
	print("breeding lines: %d total, %d species with any, max per species %d (over %d ticks)" % [breed, per_civ.size(), mx, ticks])
	print("seed=%d memes=%s live_civs=%d held=%d distinct=%d meme_events=%d first_era5_tick=%d" % [seed_v, Memes.enabled, live.size(), tot, counts.size(), ev, first_orbit])
	print(counts)
	quit()
