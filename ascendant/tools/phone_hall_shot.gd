extends SceneTree
## The Hall on a phone with tappable tabs and rows (run 35), for looking at: Trials, the Options tab, a row chosen with one tap (armed), a Perks row armed, and the pause menu's darker backdrop (writes PREFIX_<name>.png).
## Usage (xvfb): xvfb-run -a -s "-screen 0 2560x1200x24" godot --path . --rendering-driver opengl3 --resolution 1920x1080 -s tools/phone_hall_shot.gd -- --touch PREFIX
func wait_s(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0: await process_frame
func snap(name: String) -> void:
	var pre := "/tmp/ph"
	for a in OS.get_cmdline_user_args(): if not a.begins_with("--"): pre = a
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [pre, name])
func tap(main: Node, p: Vector2) -> void:
	var ev := InputEventScreenTouch.new(); ev.index = 9; ev.position = p; ev.pressed = true
	main.play.touch._input(ev)
	var up := InputEventScreenTouch.new(); up.index = 9; up.position = p; up.pressed = false
	main.play.touch._input(up)
func _initialize() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait_s(5.0)
	main._on_start_new(7, "rook", 40, "origins")
	var t0 := Time.get_ticks_msec()
	while main.title != null and Time.get_ticks_msec() - t0 < 60000: await process_frame
	await wait_s(2.0)
	var v: Vector2 = root.get_visible_rect().size
	print("visible ", v)
	main.play.do_action("hall"); await wait_s(0.6); snap("trials")
	tap(main, AaaLayer.hall_tab_rect(v, 4).get_center()); await wait_s(0.4)
	tap(main, AaaLayer.hall_row_rect(v, 6).get_center()); await wait_s(0.4); snap("options_armed")
	tap(main, AaaLayer.hall_tab_rect(v, 2).get_center()); await wait_s(0.3)
	tap(main, AaaLayer.hall_row_rect(v, 1).get_center()); await wait_s(0.4); snap("perks_armed")
	tap(main, AaaLayer.hall_tab_rect(v, 1).get_center()); await wait_s(0.3)
	tap(main, AaaLayer.hall_row_rect(v, 6).get_center()); await wait_s(0.4); snap("achievements_row7")
	main.play.do_action("hall"); await wait_s(0.3)
	main._toggle_pause(); await wait_s(0.8); snap("pause")
	quit()
