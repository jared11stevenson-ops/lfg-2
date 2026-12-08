extends SceneTree
## Right- and left-handed play on a phone with a season banner, two toasts and a full event log up, for looking at (writes PREFIX_<name>.png).
## Usage (xvfb, window = the phone's size; 1920x1080 is the narrowest phone view, 2400x1080 a tall one):
##   xvfb-run -a -s "-screen 0 2560x1200x24" godot --path . --rendering-driver opengl3 --resolution 1920x1080 -s tools/phone_lefty_shot.gd -- --touch PREFIX
func wait_s(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0: await process_frame
func snap(name: String) -> void:
	var pre := "/tmp/pl"
	for a in OS.get_cmdline_user_args(): if not a.begins_with("--"): pre = a
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [pre, name])
func stage(main: Node) -> void:
	var p: Node = main.play
	for line in ["The first frost settles on the meadow.", "A stoat takes a vole near the reeds.", "Your mate is carrying young.", "Hawks circle over the open grass tonight.", "The river runs low this year."]: p.chronicle.append(line)
	p.banners.add("Bloom: the land is rich", "info", 6.0)
	p.toasts.add("Your young are born", "info", 6.0); p.toasts.add("Gathered: flint", "info", 6.0)
func _initialize() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait_s(5.0)
	main._on_start_new(7, "rook", 40, "origins")
	var t0 := Time.get_ticks_msec()
	while main.title != null and Time.get_ticks_msec() - t0 < 60000: await process_frame
	await wait_s(2.0)
	print("visible ", root.get_visible_rect().size)
	stage(main); await wait_s(0.6); snap("right")
	Settings.lefty = true; main.play.touch._layout(); await wait_s(0.6); snap("lefty")
	Settings.lefty = false; main.play.touch._layout()
	quit()
