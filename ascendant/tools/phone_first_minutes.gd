extends SceneTree
## A new phone player's first minutes as a filmstrip: starts the quick world with the first animal on the New World screen (Meadow Vole), plays with ONLY synthetic touches
## (stick drags, hold EAT) and writes PREFIX_<n>_<label>.png at fixed moments, to look at what is on screen (hints, goals, readability).
## Usage: xvfb-run -a -s "-screen 0 2560x1200x24" godot --path . --rendering-driver opengl3 --resolution 2160x1080 -s tools/phone_first_minutes.gd -- --touch PREFIX [ANIMAL]
var main: Node
var play: PlayScene
var finger := 0
var pre := "/tmp/pfm"
var n := 0
func wait_s(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0: await process_frame
func _win(pos: Vector2) -> Vector2: return root.get_final_transform() * pos
func _ev(pos: Vector2, pressed: bool, idx: int) -> void:
	var e := InputEventScreenTouch.new(); e.index = idx; e.position = _win(pos); e.pressed = pressed
	Input.parse_input_event(e); Input.flush_buffered_events()
func _drag(pos: Vector2, idx: int) -> void:
	var e := InputEventScreenDrag.new(); e.index = idx; e.position = _win(pos)
	Input.parse_input_event(e); Input.flush_buffered_events()
func hold(id: String, secs: float) -> void:
	var c: Vector2 = play.touch.button_center(id)
	finger += 1
	_ev(c, true, finger); await wait_s(secs); _ev(c, false, finger); await wait_s(0.2)
func drag_stick(dx: float, dy: float, secs: float) -> void:
	finger += 1
	var o := Vector2(170, 400)
	_ev(o, true, finger); await wait_s(0.1); _drag(o + Vector2(dx, dy), finger); await wait_s(secs); _ev(o + Vector2(dx, dy), false, finger); await wait_s(0.2)
func snap(label: String) -> void:
	n += 1
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("%s_%d_%s.png" % [pre, n, label])
	var p: Critter = play.player
	print("shot %d %s: hint=%s open=%s hp=%s energy=%s pos=%s" % [n, label, play.current_hint if "current_hint" in play else "?", play.open_panel_id(), "%.2f" % p.hp if p else "-", "%.2f" % p.energy if p else "-", p.position if p else "-"])
func _initialize() -> void:
	var animal := "vole"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"): continue
		if a.begins_with("/") or a.begins_with("."): pre = a
		else: animal = a
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait_s(4.0)
	main._on_start_new(7, animal, 120, "origins")
	var t0 := Time.get_ticks_msec()
	while main.title != null and Time.get_ticks_msec() - t0 < 120000: await process_frame
	print("play reached after %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	play = main.play
	await wait_s(1.0); snap("arrive")
	await wait_s(6.0); snap("6s_idle")
	await drag_stick(90, 0, 2.0); snap("after_walk")
	await hold("graze", 2.0); snap("after_eat")
	await wait_s(15.0); snap("25s")
	await drag_stick(-80, 40, 3.0); await wait_s(10.0); snap("45s")
	await wait_s(30.0); snap("75s")
	quit()
