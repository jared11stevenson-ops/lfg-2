extends SceneTree
## Swipe scrolling on a phone (run 37), for looking at: 40 made-up Journal entries, swiped with real drag events (writes PREFIX_j0.png newest, PREFIX_j1.png after a 280 px swipe down, PREFIX_j2.png after swiping back up) and the People panel before and after a swipe (PREFIX_p0.png, PREFIX_p1.png).
## Usage (xvfb): xvfb-run -a -s "-screen 0 2560x1200x24" godot --path . --rendering-driver opengl3 --resolution 1920x1080 -s tools/phone_swipe_shot.gd -- --touch PREFIX
func wait_s(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0: await process_frame
func snap(name: String) -> void:
	var pre := "/tmp/psw"
	for a in OS.get_cmdline_user_args(): if not a.begins_with("--"): pre = a
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [pre, name])
func swipe(main: Node, from: Vector2, dy: float) -> void:
	var tc: Node = main.play.touch
	var d := InputEventScreenTouch.new(); d.index = 9; d.position = from; d.pressed = true
	tc._input(d)
	var n := 14; var p := from
	for k in n:
		var dr := InputEventScreenDrag.new(); dr.index = 9; dr.relative = Vector2(0, dy / n); p += dr.relative; dr.position = p
		tc._input(dr)
		await process_frame
	var u := InputEventScreenTouch.new(); u.index = 9; u.position = p; u.pressed = false
	tc._input(u)
func _initialize() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait_s(5.0)
	main._on_start_new(7, "rook", 40, "origins")
	var t0 := Time.get_ticks_msec()
	while main.title != null and Time.get_ticks_msec() - t0 < 60000: await process_frame
	await wait_s(2.0)
	for k in 40:
		main.play.journal.append({"tick": 40 * k, "text": "Entry %d: the people found a new waterhole." % k if k % 4 else "Entry %d: a great drought crossed the plains and sent the herds south for a long season, so the people followed them." % k, "scope": "me"})
	main.play.do_action("journal"); await wait_s(0.8); snap("j0")
	print("journal_scroll newest: ", main.play.journal_scroll, " stick ", main.play.touch.stick_id)
	await swipe(main, Vector2(400, 200), 280.0); await wait_s(0.5); snap("j1")
	print("after swiping 280 px down: journal_scroll ", main.play.journal_scroll, " (10 steps expected) Touch.move ", Touch.move)
	await swipe(main, Vector2(300, 300), -140.0); await wait_s(0.5); snap("j2")
	print("after swiping 140 px up: journal_scroll ", main.play.journal_scroll, " (5 back expected)")
	main.play.do_action("journal"); await wait_s(0.3)
	main.play.do_action("people"); await wait_s(0.8); snap("p0")
	print("people_max ", main.play.people_max, " scroll ", main.play.people_scroll)
	await swipe(main, Vector2(300, 400), -120.0); await wait_s(0.5); snap("p1")
	print("after swiping 120 px up: people_scroll ", main.play.people_scroll)
	quit()
