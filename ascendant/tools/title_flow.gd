extends SceneTree
## Real Main scene: title -> new world (generation) -> play, as the buttons do. godot -s tools/title_flow.gd -- species=rook ticks=120
func _initialize():
	var arch := "rook"; var ticks := 120; var wait := 12.0; var seed_s := "7"; var mode_s := "origins"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("species="): arch = a.substr(8)
		if a.begins_with("ticks="): ticks = int(a.substr(6))
		if a.begins_with("wait="): wait = float(a.substr(5))
		if a.begins_with("sd="): seed_s = a.substr(3)
		if a.begins_with("mode="): mode_s = a.substr(5)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) < 6000: await process_frame
	print("title up, backdrop nodes=", Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	main._on_start_new(int(seed_s), arch, ticks, mode_s)
	var t1 := Time.get_ticks_msec(); var launched := false
	while (Time.get_ticks_msec() - t1) < wait * 1000.0:
		await process_frame
		if main.title == null and not launched: launched = true; print("launched into play at %.1fs" % ((Time.get_ticks_msec() - t1) / 1000.0)); wait = (Time.get_ticks_msec() - t1) / 1000.0 + 10.0
	print("end: play=%s player=%s title=%s" % [str(main.play != null), str(main.play != null and is_instance_valid(main.play.player)), str(main.title != null)])
	quit()
