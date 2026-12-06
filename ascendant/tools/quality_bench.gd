extends SceneTree
## Cost per frame of the real game scene at each quality tier. Headless: draw callbacks (GDScript) run, the GPU does not. WALL ms/frame is the number to read; Performance.TIME_PROCESS ("avg process") turned out not to be comparable and is only printed for reference.
## Single runs vary by about +-3 ms (the sim and animals differ run to run): compare MEANS of 4-5 runs. Usage: godot --headless --path . -s res://tools/quality_bench.gd -- tier=0 frames=500 [off=hud,aaa,critters,props,structs]
func _initialize() -> void:
	var a := {"tier": "0", "frames": "700", "seed": "5"}
	for u in OS.get_cmdline_user_args():
		var kv := u.split("=")
		if kv.size() == 2: a[kv[0]] = kv[1]
	var s := EcoSim.new(); s.generate(int(a["seed"]))
	for i in 120: s.step()
	Scenario.apply(s, "origins", "rook")
	var ps := PlayScene.new(); ps.autoplay_input = false
	root.add_child(ps)
	ps.start_from_sim(s, "rook")
	ps.perf.locked = true
	for what in str(a.get("off", "")).split(","):
		match what:
			"play": ps.process_mode = Node.PROCESS_MODE_DISABLED
			"hud": ps.hud.process_mode = Node.PROCESS_MODE_DISABLED; ps.hud.visible = false
			"critters": for c in ps.critters: c.process_mode = Node.PROCESS_MODE_DISABLED; c.visible = false
			"props": ps.props.process_mode = Node.PROCESS_MODE_DISABLED; ps.props.visible = false
			"structs": ps.structs.process_mode = Node.PROCESS_MODE_DISABLED; ps.structs.visible = false
			"aaa": ps.aaa.process_mode = Node.PROCESS_MODE_DISABLED; ps.aaa.visible = false
			"touch": if ps.touch != null: ps.touch.process_mode = Node.PROCESS_MODE_DISABLED; ps.touch.visible = false
	Quality.set_tier(int(a["tier"])); Engine.max_fps = 0
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var total := 0.0; var worst := 0.0; var n := 0; var wall0 := 0
	for f in int(a["frames"]):
		await process_frame
		if is_instance_valid(ps.player) and f % 30 == 0: ps.player.move_dir = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized() * 0.7
		if f == 99: CreatureNode.draw_us = 0; CreatureNode.draws = 0; wall0 = Time.get_ticks_msec()
		if f < 100: continue
		var ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		total += ms; worst = maxf(worst, ms); n += 1
	var wall := float(Time.get_ticks_msec() - wall0) / maxf(n, 1)
	print("BENCH tier %d: WALL %.1f ms/frame; avg process %.2f ms, worst %.1f ms over %d frames, critters %d; creature draws/frame %.1f costing %.2f ms/frame (%.2f ms each)" % [Quality.tier, wall, total / maxf(n, 1), worst, n, ps.critters.size(), float(CreatureNode.draws) / maxf(n, 1), float(CreatureNode.draw_us) / 1000.0 / maxf(n, 1), float(CreatureNode.draw_us) / 1000.0 / maxf(CreatureNode.draws, 1)])
	Quality.set_tier(0)
	quit()
