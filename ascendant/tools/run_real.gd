extends SceneTree
## Plays the real title->game path for N seconds of wall time with the autoplay input; prints any frame time spikes.
func _initialize():
	var secs := 40.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("secs="): secs = float(a.substr(5))
	var ps := PlayScene.new(); ps.autoplay_input = true
	root.add_child(ps)
	ps.start_new(3, "rook", 60)
	var t0 := Time.get_ticks_msec()
	var worst := 0.0; var last := Time.get_ticks_msec(); var n := 0
	while (Time.get_ticks_msec() - t0) < secs * 1000.0:
		await process_frame
		var now := Time.get_ticks_msec(); var dt := float(now - last); last = now; n += 1
		if dt > worst: worst = dt
		if n % 60 == 0: print("t=%.0fs nodes=%d objs=%d mem=%.0fMB tex=%.0fMB vram=%.0fMB sparks=%d" % [(now - t0) / 1000.0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, ps.world.fx.sparks.size()])
		if dt > 400.0: print("SPIKE %.0f ms at frame %d (t=%.1fs)" % [dt, n, (now - t0) / 1000.0])
	print("done frames=%d worst=%.0f ms alive=%s" % [n, worst, is_instance_valid(ps.player)])
	quit()
