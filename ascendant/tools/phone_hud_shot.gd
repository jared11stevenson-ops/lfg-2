extends SceneTree
## WP3 before/after of the phone HUD: the same moments with the new strip (default) or the old dashboard (--classic). Starts a real run through main (rook, seed 7), then writes
## PREFIX_<n>_<label>.png: first (first minute), threat (a predator beside you + a chronicle line + a hint), panel (Journal open), menu (MENU drawer open; classic: same as idle),
## lefty (left-handed). Prints the number of on-screen buttons per moment and frame / draw-call numbers over 240 idle frames.
## Usage: xvfb-run -a -s "-screen 0 2560x1200x24" godot --path . --rendering-driver opengl3 --resolution 2160x1080 -s tools/phone_hud_shot.gd -- --touch PREFIX [--classic]
var main: Node
var play: PlayScene
var pre := "/tmp/phs"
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
func buttons() -> int:
	var k := 0
	for b in play.touch.btns: if play.touch._visible_btn(b): k += 1
	return k
func snap(label: String) -> void:
	n += 1
	await wait_s(0.4)
	root.get_viewport().get_texture().get_image().save_png("%s_%d_%s.png" % [pre, n, label])
	var rows: int = play.touch.menu_rows().size() if play.touch.menu_open else 0
	print("SHOT %d %-6s buttons_on_screen=%d menu_rows=%d" % [n, label, buttons(), rows])
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--classic": PhoneHud.on = false
		elif a.begins_with("/"): pre = a
	Settings.lefty = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://running.flag"))          # an earlier tool run that quit() leaves the flag: no crash report over the shots
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait_s(4.0)
	main._on_start_new(7, "rook", 40, "origins")
	var t0 := Time.get_ticks_msec()
	while main.title != null and Time.get_ticks_msec() - t0 < 120000: await process_frame
	play = main.play
	await wait_s(2.0)
	_ev(Vector2(170, 400), true, 5); await wait_s(0.1); _drag(Vector2(250, 400), 5); await wait_s(1.5); _ev(Vector2(250, 400), false, 5)
	await wait_s(4.0)
	await snap("first")
	# frame numbers, idle, same moment in both layouts
	var fr := 0; var ms := 0.0; var dc := 0.0; var prim := 0.0
	var tt := Time.get_ticks_usec()
	while fr < 240:
		await process_frame
		fr += 1
		dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME); prim += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	ms = float(Time.get_ticks_usec() - tt) / 1000.0 / 240.0
	print("FRAMES avg_frame_ms=%.2f draw_calls=%.0f primitives=%.0f (xvfb software GL: relative only)" % [ms, dc / 240.0, prim / 240.0])
	# a threat: the biggest other carnivore next to you, a fresh chronicle line, a hint
	var p: Critter = play.player
	var best: Critter = null
	for c in play.critters:
		if is_instance_valid(c) and c != p and c.sp != p.sp and c.carniv >= 0.5 and (best == null or c.mass > best.mass): best = c
	if best != null: best.position = p.position + Vector2(140, -40)
	play.chronicle.append("Y%d: a hunter's shadow crosses the rook's ground" % play.year())
	play.current_hint = "Something big is near: hold DODGE to dash away\nor STRIKE first"
	await wait_s(0.6)
	await snap("threat")
	play.do_action("journal"); await snap("panel"); play.do_action("journal")
	await wait_s(0.3)
	if PhoneHud.on: play.touch.set_menu(true)
	await snap("menu")
	if PhoneHud.on: play.touch.set_menu(false)
	Settings.lefty = true
	await wait_s(0.5)
	await snap("lefty")
	if PhoneHud.on: play.touch.set_menu(true); await snap("lefty_menu"); play.touch.set_menu(false)
	Settings.lefty = false
	quit()
