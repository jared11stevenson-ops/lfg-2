extends SceneTree
## Every title screen and every in-run panel on a phone-shaped window, for looking at (writes PREFIX_<name>.png). Usage (xvfb, window = the phone's size):
##   xvfb-run -a -s "-screen 0 2560x1200x24" godot --path . --rendering-driver opengl3 --resolution 1920x1080 -s tools/phone_screens_shot.gd -- --touch PREFIX
func wait_s(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0: await process_frame
func snap(name: String) -> void:
	var pre := "/tmp/ps"
	for a in OS.get_cmdline_user_args(): if not a.begins_with("--"): pre = a
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [pre, name])
func _initialize() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait_s(5.0)
	print("visible ", root.get_visible_rect().size)
	main.title._press("settings"); await wait_s(0.8); snap("t_settings")
	main.title._press("controls"); await wait_s(0.8); snap("t_controls")
	main.title._press("back"); await wait_s(0.3)
	main.title._build_load(); await wait_s(0.8); snap("t_load")
	main.title._build_title(); await wait_s(0.3)
	main._on_start_new(7, "rook", 40, "origins")
	var t0 := Time.get_ticks_msec()
	while main.title != null and Time.get_ticks_msec() - t0 < 60000: await process_frame
	await wait_s(2.0)
	for id in ["journal", "oracle", "people", "diplomacy", "bloodline", "hall", "help"]:
		main.play.do_action(id); await wait_s(0.8); snap("p_" + id)
		if main.play.open_panel_id() != "": main.play.do_action(id)
		await wait_s(0.3)
	main.play.do_action("craft"); await wait_s(1.0); snap("p_craft")
	main.play.craft_ui._press("list_next", 1); await wait_s(0.5); snap("p_craft_more")
	main.play.craft_ui._press("tab_items", 1); await wait_s(0.5); snap("p_craft_items")
	main.play.do_action("craft"); await wait_s(0.3)
	main._toggle_pause(); await wait_s(0.8); snap("p_pause")
	main.pause_ui.settings_open = true; await wait_s(0.6); snap("p_pause_settings")
	main.pause_ui.settings_open = false; main.pause_ui.saves_open = true; main.pause_ui._build_slots(); await wait_s(0.6); snap("p_pause_slots")
	quit()
