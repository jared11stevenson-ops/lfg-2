extends Node
## 1.0 playtest check: drives the game only through phone input (on-screen touch, the Android back gesture,
## app switching) on a fresh profile. Run with --touch:
##   godot --headless --path . -- --touch --tool=res://tools/touch_test.gd
var main
var fails := 0

func ok(c: bool, what: String) -> void:
	print(("  ok   " if c else "  FAIL ") + what)
	if not c: fails += 1

func _tc() -> TouchControls:
	for c in main.get_children():
		if c is TouchControls: return c
	return null

func _touch(i: int, p: Vector2, down: bool) -> void:
	var e = InputEventScreenTouch.new(); e.index = i; e.position = p; e.pressed = down
	Input.parse_input_event(e)

func _drag(i: int, p: Vector2) -> void:
	var e = InputEventScreenDrag.new(); e.index = i; e.position = p
	Input.parse_input_event(e)

func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.autotest = true   # never write the real save
	_run.call_deferred()

func _run() -> void:
	print("TOUCH TEST")
	ok(Game.touch, "touch mode is on")
	var tc = _tc()
	ok(tc != null, "the on-screen controls exist")
	Game.new_profile(); Game.new_character("nazarite", "Tester", false)
	main.go_refuge(); await _wait(0.5)
	ok(Game.player != null, "a fresh character stands in the refuge")
	# back gesture at the refuge: opens the pause menu, then closes it; it never quits
	main._notification(NOTIFICATION_WM_GO_BACK_REQUEST); await _wait(0.2)
	ok(main.panel != null, "back opens the pause menu")
	main._notification(NOTIFICATION_WM_GO_BACK_REQUEST); await _wait(0.2)
	ok(main.panel == null, "back again closes it")
	ok(not ProjectSettings.get_setting("application/config/quit_on_go_back", true), "back never quits the app")
	# into a road
	main.go_run(Game.gen_roads()[0]); await _wait(1.0)
	ok(Game.world is Dungeon, "a road starts")
	for e in get_tree().get_nodes_in_group("enemies"): e.queue_free()   # a quiet road for the input checks
	await _wait(0.3)
	tc._layout()
	var p0: Vector3 = Game.player.global_position
	var s: Vector2 = tc.stick_rest * tc._k()
	_touch(0, s, true); await _wait(0.05)
	for k in 10:
		_drag(0, s + Vector2(0, -12.0 * (k + 1))); await _wait(0.03)
	await _wait(1.5)
	var moved = Game.player.global_position.distance_to(p0)
	ok(moved > 1.5, "the left-thumb stick walks the hero (%.1f m)" % moved)
	_touch(0, s + Vector2(0, -120), false); await _wait(0.6)
	var p1: Vector3 = Game.player.global_position; await _wait(0.6)
	ok(Game.player.global_position.distance_to(p1) < 0.3, "letting go stops the hero")
	# right thumb turns the camera
	var y0: float = Game.player.yaw
	var r := Vector2(tc.draw.size.x * 0.7, tc.draw.size.y * 0.4) * tc._k()
	_touch(1, r, true); await _wait(0.05)
	for k in 8:
		_drag(1, r + Vector2(25.0 * (k + 1), 0)); await _wait(0.03)
	_touch(1, r + Vector2(200, 0), false); await _wait(0.1)
	ok(absf(Game.player.yaw - y0) > 0.2, "the right thumb turns the camera")
	# attack button
	var atk: Vector2 = tc.btns[0][1] * tc._k()
	_touch(2, atk, true); await _wait(0.15)
	ok(Input.is_action_pressed("skill1"), "the attack button presses the attack")
	await _wait(0.5)
	_touch(2, atk, false); await _wait(0.1)
	ok(not Input.is_action_pressed("skill1") or Game.player.get("attack_latch") == true, "the attack button lets go (or tap-to-attack latched)")
	# dodge button
	var dg: Vector2
	for b in tc.btns:
		if b[0] == "dodge": dg = b[1] * tc._k()
	_touch(3, dg, true); await _wait(0.1)
	ok(Input.is_action_pressed("dodge"), "the dodge button dodges")
	_touch(3, dg, false); await _wait(0.4)
	# menu icons open panels; back closes them
	if tc.menu.size() > 0:
		_touch(4, tc.menu[tc.menu.size() - 1][1] * tc._k(), true); await _wait(0.05)
		_touch(4, tc.menu[tc.menu.size() - 1][1] * tc._k(), false); await _wait(0.4)
		ok(main.panel != null, "a menu icon opens its panel (%s)" % tc.menu[tc.menu.size() - 1][0])
		main._notification(NOTIFICATION_WM_GO_BACK_REQUEST); await _wait(0.2)
		ok(main.panel == null, "back closes the open panel")
	# leaving the app mid-road pauses it
	main._notification(NOTIFICATION_APPLICATION_FOCUS_OUT); await _wait(0.2)
	ok(main.panel != null and get_tree().paused, "switching apps mid-road pauses the game")
	main._close_panel(); await _wait(0.2)
	ok(not get_tree().paused, "resume unpauses")
	print("TOUCH TEST OK" if fails == 0 else "TOUCH TEST FAILED %d" % fails)
	get_tree().quit()
