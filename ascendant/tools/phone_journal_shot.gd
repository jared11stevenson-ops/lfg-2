extends SceneTree
## The Journal on a phone with tappable tabs (run 36), for looking at: opens it, taps "The world" through the tap rectangles the HUD itself drew, then "Your story" (writes PREFIX_me.png, PREFIX_world.png, PREFIX_me_again.png and prints the taps).
## Usage (xvfb): xvfb-run -a -s "-screen 0 2560x1200x24" godot --path . --rendering-driver opengl3 --resolution 1920x1080 -s tools/phone_journal_shot.gd -- --touch PREFIX
func wait_s(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0: await process_frame
func snap(name: String) -> void:
	var pre := "/tmp/pj"
	for a in OS.get_cmdline_user_args(): if not a.begins_with("--"): pre = a
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [pre, name])
func tap(main: Node, p: Vector2) -> void:
	var ev := InputEventScreenTouch.new(); ev.index = 9; ev.position = p; ev.pressed = true
	main.play.touch._input(ev)
	var up := InputEventScreenTouch.new(); up.index = 9; up.position = p; up.pressed = false
	main.play.touch._input(up)
func tab_center(main: Node, idx: int) -> Vector2:
	for tp in main.play.hud.panel_taps:
		if tp["kind"] == "journal_tab" and int(tp["idx"]) == idx: return (tp["rect"] as Rect2).get_center() + main.play.hud.position
	return Vector2(-1, -1)
func _initialize() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait_s(5.0)
	main._on_start_new(7, "rook", 40, "origins")
	var t0 := Time.get_ticks_msec()
	while main.title != null and Time.get_ticks_msec() - t0 < 60000: await process_frame
	await wait_s(2.0)
	print("visible ", root.get_visible_rect().size, " touch ", Touch.active)
	# fill the list so the first entry's place under the hint line can be seen (a long one wraps onto two lines)
	for k in 14:
		main.play.journal.append({"tick": 40 * k, "text": "A made-up entry number %d about a great drought that crossed the plains and sent the herds south for a long season, so the people followed them." % k if k % 3 == 0 else "Entry %d: the people found a new waterhole." % k, "scope": "me" if k % 2 == 0 else "world"})
	main.play.do_action("journal"); await wait_s(0.8); snap("me")
	print("taps drawn: ", main.play.hud.panel_taps.size(), " scope ", main.play.journal_scope)
	var c1 := tab_center(main, 1); var c0 := tab_center(main, 0)
	print("tab centers: ", c0, " ", c1)
	tap(main, c1); await wait_s(0.6); snap("world")
	print("after tap on The world: scope ", main.play.journal_scope)
	tap(main, c0); await wait_s(0.6); snap("me_again")
	print("after tap on Your story: scope ", main.play.journal_scope)
	quit()
