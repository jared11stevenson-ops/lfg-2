extends SceneTree
## Run 43: does a finger on an open panel's page leave the walking stick alone? Opens each panel in the live game (the HUD draws it, so Hud.panel_area is the real page), swipes on the
## page with real touch events on the stick's half, then puts a finger beside the page. Prints the numbers; writes PREFIX_<panel>.png of the page with the finger path.
## Usage (xvfb): xvfb-run -a -s "-screen 0 2560x1200x24" godot --path . --rendering-driver opengl3 --resolution 2160x1080 -s tools/phone_panel_touch.gd -- --touch PREFIX
func wait_s(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0: await process_frame
func snap(name: String) -> void:
	var pre := "/tmp/ppt"
	for a in OS.get_cmdline_user_args(): if not a.begins_with("--"): pre = a
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [pre, name])
func _initialize() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait_s(5.0)
	main._on_start_new(7, "rook", 40, "origins")
	var t0 := Time.get_ticks_msec()
	while main.title != null and Time.get_ticks_msec() - t0 < 60000: await process_frame
	await wait_s(2.0)
	var play: PlayScene = main.play
	var tc: TouchControls = play.touch
	for id in ["oracle", "bloodline", "diplomacy", "help", "journal", "people"]:
		play.do_action(id); await wait_s(0.7)
		var area: Rect2 = play.hud.panel_area
		var page := area; page.position += play.hud.position
		var inside := page.position + Vector2(60.0, page.size.y * 0.5)
		var beside := Vector2(page.position.x * 0.5, page.size.y * 0.5)
		var d := InputEventScreenTouch.new(); d.index = 9; d.position = inside; d.pressed = true
		tc._input(d)
		var stick_on := tc.stick_id          # read while the finger is down (after the lift it is always -1)
		var swipe_on := tc.swipe_id
		var p := inside; var max_move := 0.0
		for k in 10:
			var dr := InputEventScreenDrag.new(); dr.index = 9; dr.relative = Vector2(0, 24); p += dr.relative; dr.position = p
			tc._input(dr); max_move = maxf(max_move, Touch.move.length())
			await process_frame
		var u := InputEventScreenTouch.new(); u.index = 9; u.position = p; u.pressed = false
		tc._input(u)
		var d2 := InputEventScreenTouch.new(); d2.index = 8; d2.position = beside; d2.pressed = true
		tc._input(d2)
		var stick_beside := tc.stick_id
		var u2 := InputEventScreenTouch.new(); u2.index = 8; u2.position = beside; u2.pressed = false
		tc._input(u2)
		print("%-10s page %s | swipe on the page: stick started %s, max Touch.move %.2f, swiping %s | beside the page (x %.0f): stick %s" % [id, str(page), "NO" if stick_on == -1 else "YES", max_move, "yes" if swipe_on != -1 else "no", beside.x, "started" if stick_beside == 8 else "not started"])
		if id == "oracle": snap(id)
		play.do_action(id); await wait_s(0.3)
	quit()
