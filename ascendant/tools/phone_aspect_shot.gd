extends SceneTree
## The real Main on a tall phone screen: title, new-world screen, a run, a panel, the pause menu. Usage (xvfb, window size = the phone's, e.g. 2400x1080):
##   xvfb-run -a -s "-screen 0 2560x1200x24" godot --path . --rendering-driver opengl3 --resolution 2400x1080 -s tools/phone_aspect_shot.gd -- --touch OUTPREFIX
func wait_s(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0: await process_frame
func snap(name: String) -> void:
	var pre := "/tmp/phone"
	for a in OS.get_cmdline_user_args(): if not a.begins_with("--"): pre = a
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [pre, name])
func _initialize() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait_s(6.0)
	print("window %s content %s visible %s" % [str(DisplayServer.window_get_size()), str(root.content_scale_size), str(root.get_visible_rect().size)])
	snap("1title")
	main.title._press("new"); await wait_s(1.0)
	snap("2new")
	main.title._press("rows_next"); main.title._press("rows_next"); await wait_s(0.6)
	snap("2new_scrolled")
	main.title._press("back"); await wait_s(0.5)
	main._on_start_new(7, "rook", 40, "origins")
	var t0 := Time.get_ticks_msec()
	while main.title != null and Time.get_ticks_msec() - t0 < 60000: await process_frame
	await wait_s(3.0)
	snap("3play")
	main.play.do_action("journal"); await wait_s(1.0)
	snap("4journal")
	main.play.do_action("journal"); await wait_s(0.5)
	main._toggle_pause(); await wait_s(1.0)
	snap("5pause")
	quit()
