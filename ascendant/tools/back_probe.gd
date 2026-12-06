extends SceneTree
## Phone Back button on the real Main scene: godot -s tools/back_probe.gd -- --touch   (xvfb; prints BACK ok/FAIL lines)
## Main receives the same NOTIFICATION_WM_GO_BACK_REQUEST that Android's Back button and back swipe produce.
var fails := 0
func ok(cond: bool, what: String) -> void:
	print("BACK %s: %s" % ["ok" if cond else "FAIL", what]); if not cond: fails += 1
func wait_s(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0: await process_frame
func back(main: Node) -> void:
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait_s(0.5)
func _initialize() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait_s(5.0)
	ok(not get_root().get_tree().quit_on_go_back, "the engine's quit-on-back is off")
	ok(main.title != null and main.title.mode == "title", "title screen is up")
	# title: sub-screens step back, the main screen asks for a second press
	main.title._press("new"); await wait_s(0.3)
	ok(main.title.mode == "new", "New world screen open")
	await back(main)
	ok(main.title != null and main.title.mode == "title", "back from New world returns to the title")
	main.title._press("settings"); await wait_s(0.3)
	await back(main)
	ok(main.title.mode == "title", "back from Settings returns to the title")
	await back(main)
	ok(main.title != null and main.title.mode == "title", "back on the title does not leave at the first press")
	var hint := false
	for c in main.layer.get_children(): if c is Label and c.text.begins_with("Press back again"): hint = true
	ok(hint, "the title shows 'Press back again to exit'")
	# the crash flag follows the window focus (notification shade pulled down and closed)
	ok(FileAccess.file_exists("user://running.flag"), "the crash flag exists while the game runs")
	main.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT); await wait_s(0.3)
	ok(not FileAccess.file_exists("user://running.flag"), "focus lost: the flag is dropped (a kill while away is not a crash)")
	main.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN); await wait_s(0.3)
	ok(FileAccess.file_exists("user://running.flag"), "focus back: the flag is back (a later crash is noticed)")
	# into a run
	main._on_start_new(7, "rook", 40, "origins")
	var t0 := Time.get_ticks_msec()
	while main.title != null and Time.get_ticks_msec() - t0 < 60000: await process_frame
	await wait_s(1.5)
	ok(main.title == null and main.play != null and is_instance_valid(main.play.player), "a run is under way")
	await back(main)
	ok(main.paused, "back during a run pauses it (pause menu)")
	await back(main)
	ok(not main.paused, "back in the pause menu resumes")
	main.play.do_action("journal"); await wait_s(0.3)
	ok(main.play.open_panel_id() == "journal", "journal opened")
	await back(main)
	ok(main.play.open_panel_id() == "" and not main.paused, "back closes the journal without pausing")
	main.play.do_action("help"); await wait_s(0.3)
	await back(main)
	ok(main.play.open_panel_id() == "" and not main.paused, "back closes the help panel")
	await back(main)
	ok(main.paused, "back with nothing open pauses again")
	await back(main)
	ok(not main.paused, "and resumes again")
	print("BACK done, %d failed" % fails)
	quit()
