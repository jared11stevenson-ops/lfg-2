extends SceneTree
## The Bloodline panel on a phone (run 39), for looking at: the 12 trait cells with some traits changed since the founder (writes PREFIX_0.png untouched, PREFIX_1.png after one tap on a cell (chosen, "armed"), PREFIX_2.png after a second tap on it (favoured, starred), PREFIX_3.png after tapping another cell) and prints the taps the HUD drew.
## Usage (xvfb): xvfb-run -a -s "-screen 0 2560x1200x24" godot --path . --rendering-driver opengl3 --resolution 1920x1080 -s tools/phone_blood_shot.gd -- --touch PREFIX
func wait_s(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0: await process_frame
func snap(name: String) -> void:
	var pre := "/tmp/pb"
	for a in OS.get_cmdline_user_args(): if not a.begins_with("--"): pre = a
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [pre, name])
func tap(main: Node, p: Vector2) -> void:
	var ev := InputEventScreenTouch.new(); ev.index = 9; ev.position = p; ev.pressed = true
	main.play.touch._input(ev)
	var up := InputEventScreenTouch.new(); up.index = 9; up.position = p; up.pressed = false
	main.play.touch._input(up)
func cell_center(main: Node, idx: int) -> Vector2:
	for tp in main.play.hud.panel_taps:
		if tp["kind"] == "blood_cell" and int(tp["idx"]) == idx: return (tp["rect"] as Rect2).get_center() + main.play.hud.position
	return Vector2(-1, -1)
func _initialize() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait_s(5.0)
	main._on_start_new(7, "rook", 40, "origins")
	var t0 := Time.get_ticks_msec()
	while main.title != null and Time.get_ticks_msec() - t0 < 60000: await process_frame
	await wait_s(2.0)
	var g: PackedFloat32Array = main.play.player.genome
	Genome.set_g(g, "speed", clampf(Genome.get_g(main.play.lineage_base, "speed") + 0.18, 0.0, 1.0))
	Genome.set_g(g, "armor", clampf(Genome.get_g(main.play.lineage_base, "armor") - 0.12, 0.0, 1.0))
	Genome.set_g(g, "c_comm", clampf(Genome.get_g(main.play.lineage_base, "c_comm") + 0.07, 0.0, 1.0))
	main.play.do_action("bloodline"); await wait_s(0.8); snap("0")
	print("visible ", root.get_visible_rect().size, " cells drawn: ", main.play.hud.panel_taps.size(), " sel ", main.play.blood_sel, " arm ", main.play.blood_arm)
	var c := cell_center(main, 7)      # Communication
	print("cell 7 centre ", c)
	tap(main, c); await wait_s(0.5); snap("1")
	print("after one tap: sel ", main.play.blood_sel, " arm ", main.play.blood_arm, " focus '", main.play.breed_focus, "'")
	tap(main, c); await wait_s(0.5); snap("2")
	print("after the second tap: arm ", main.play.blood_arm, " focus '", main.play.breed_focus, "'")
	tap(main, cell_center(main, 0)); await wait_s(0.5); snap("3")
	print("after a tap on Speed: sel ", main.play.blood_sel, " arm ", main.play.blood_arm, " focus '", main.play.breed_focus, "'")
	quit()
