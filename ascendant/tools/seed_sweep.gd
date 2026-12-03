extends SceneTree
## Many random worlds through the same path as the Start button: generate N ticks, Scenario.apply, PlayScene.start_from_sim, play some frames.
## godot --headless -s res://tools/seed_sweep.gd -- from=1 to=13 ticks=150 frames=80
func _initialize():
	var a0 := 1; var a1 := 10; var ticks := 150; var frames := 80
	for a in OS.get_cmdline_user_args():
		if a.begins_with("from="): a0 = int(a.substr(5))
		if a.begins_with("to="): a1 = int(a.substr(3))
		if a.begins_with("ticks="): ticks = int(a.substr(6))
		if a.begins_with("frames="): frames = int(a.substr(7))
	var ids := []
	for e in Archetypes.LIST: ids.append(e["id"])
	var modes := ["origins", "head_start", "seven"]
	var ok := 0
	for sd in range(a0, a1 + 1):
		var arch: String = ids[(sd * 7) % ids.size()]; var mode: String = modes[sd % 3]
		var s := EcoSim.new(); s.generate(sd * 101 + 13)
		while s.tick < ticks:
			if not s.stepping: s.step_begin()
			s.step_slice(4000)
		Scenario.apply(s, mode, arch)
		var ps := PlayScene.new(); ps.autoplay_input = true
		root.add_child(ps)
		ps.start_from_sim(s, arch)
		for f in frames: await process_frame
		var alive := is_instance_valid(ps.player)
		ps.queue_free(); await process_frame
		ok += 1
		print("ok seed=%d arch=%s mode=%s tick=%d player=%s" % [sd * 101 + 13, arch, mode, s.tick, str(alive)])
	print("SWEEP done ", ok)
	quit()
