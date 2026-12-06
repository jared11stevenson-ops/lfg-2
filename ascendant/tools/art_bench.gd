extends SceneTree
## Time to draw one creature, per founding species (headless: GDScript draw code runs, the GPU does not). Usage: godot --headless --path . -s res://tools/art_bench.gd -- [frames=40] [tier=0]
func _initialize() -> void:
	var frames := 40
	for u in OS.get_cmdline_user_args():
		if u.begins_with("frames="): frames = int(u.substr(7))
		if u.begins_with("tier="): Quality.set_tier(int(u.substr(5))); Engine.max_fps = 0
	var rng := RandomNumberGenerator.new(); rng.seed = 11
	var rows: Array = []
	var total_ms := 0.0
	for a in Archetypes.LIST:
		var g := Archetypes.make_genome(a, rng)
		var n := CreatureNode.new()
		n.setup(g, int(a["bp"]), 3)
		n.ph["seed"] = 3
		root.add_child(n)
		n.pose["spd"] = 0.6; n.pose["flap"] = 1.0 if int(a["bp"]) in [4, 10] else 0.0; n.pose["flying"] = n.pose["flap"] > 0.5
		await process_frame
		CreatureNode.draw_us = 0; CreatureNode.draws = 0
		for f in frames:
			n.pose["phase"] = float(f) * 0.4; n.pose["t"] = float(f) / 30.0
			n.queue_redraw()
			await process_frame
		var ms := float(CreatureNode.draw_us) / 1000.0 / maxf(CreatureNode.draws, 1)
		rows.append([ms, str(a["id"]), int(a["bp"])]); total_ms += ms
		n.queue_free()
	rows.sort_custom(func(x, y): return x[0] > y[0])
	for r in rows: print("ART %-12s bp %2d  %.2f ms per draw" % [r[1], r[2], r[0]])
	print("ART average %.2f ms over %d species" % [total_ms / rows.size(), rows.size()])
	quit()
