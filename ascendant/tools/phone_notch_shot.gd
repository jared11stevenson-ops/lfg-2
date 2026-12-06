extends SceneTree
## The in-run HUD and touch buttons on a phone with a camera notch, for looking at (writes PREFIX_<name>.png). Pretends the OS reports a notch via Touch.test_insets.
## Usage (xvfb, window = the phone's size):
##   xvfb-run -a -s "-screen 0 2560x1200x24" godot --path . --rendering-driver opengl3 --resolution 2160x1080 -s tools/phone_notch_shot.gd -- --touch PREFIX
func wait_s(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0: await process_frame
func snap(name: String) -> void:
	var pre := "/tmp/pn"
	for a in OS.get_cmdline_user_args(): if not a.begins_with("--"): pre = a
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [pre, name])
func _initialize() -> void:
	Touch.test_insets = Vector4(64, 0, 30, 0)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait_s(5.0)
	main._on_start_new(7, "rook", 40, "origins")
	var t0 := Time.get_ticks_msec()
	while main.title != null and Time.get_ticks_msec() - t0 < 60000: await process_frame
	await wait_s(2.5)
	print("visible ", root.get_visible_rect().size, " hud ", main.play.hud.position, " ", main.play.hud.size)
	snap("play")
	main.play.do_action("journal"); await wait_s(0.8); snap("journal")
	main.play.do_action("journal"); await wait_s(0.3)
	main.play.do_action("people"); await wait_s(0.8); snap("people")
	main.play.do_action("people"); await wait_s(0.3)
	Settings.lefty = true; main.play.touch._layout(); await wait_s(0.6); snap("lefty")
	Settings.lefty = false
	quit()
