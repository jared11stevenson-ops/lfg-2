extends SceneTree
## Title, New World, Settings, pause, craft and the death card on a phone with a notch: writes PREFIX_<name>.png with red strips over the notch zones, to see what the HUD-only
## inset leaves under the cut-out. Usage: xvfb-run -a -s "-screen 0 2560x1200x24" godot --path . --rendering-driver opengl3 --resolution 2160x1080 -s tools/phone_notch_screens_shot.gd -- --touch PREFIX
const NOTCH := Vector4(64, 0, 30, 0)
func wait_s(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0: await process_frame
func snap(name: String) -> void:
	var pre := "/tmp/pns"
	for a in OS.get_cmdline_user_args(): if not a.begins_with("--"): pre = a
	var img := root.get_viewport().get_texture().get_image()
	var k := float(img.get_width()) / root.get_visible_rect().size.x
	var red := Color(1, 0, 0, 0.35)
	for x in range(0, int(NOTCH.x * k)): for y in img.get_height(): img.set_pixel(x, y, img.get_pixel(x, y).blend(red))
	for x in range(img.get_width() - int(NOTCH.z * k), img.get_width()): for y in img.get_height(): img.set_pixel(x, y, img.get_pixel(x, y).blend(red))
	img.save_png("%s_%s.png" % [pre, name])
func _initialize() -> void:
	Touch.test_insets = NOTCH
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait_s(5.0)
	snap("title")
	main.title._press("new"); await wait_s(1.0); snap("newworld")
	main.title._press("back"); await wait_s(0.5)
	main.title._press("settings"); await wait_s(0.8); snap("settings")
	main.title._press("back"); await wait_s(0.3)
	main._on_start_new(7, "rook", 40, "origins")
	var t0 := Time.get_ticks_msec()
	while main.title != null and Time.get_ticks_msec() - t0 < 60000: await process_frame
	await wait_s(2.0)
	main.play.do_action("craft"); await wait_s(1.0); snap("craft")
	main.play.do_action("craft"); await wait_s(0.3)
	main._toggle_pause(); await wait_s(0.8); snap("pause")
	main.pause_ui.settings_open = true; await wait_s(0.6); snap("pause_settings")
	quit()
