extends "res://tests/test_case.gd"
## Gamepad mapping and stick handling (no physical pad needed).

func test_buttons_map_to_real_actions_without_clashes() -> void:
	var seen := {}
	for act in Pad.BUTTONS:
		check(Keys.default_of(act) != 0 or act in ["slower", "faster"], "%s is a real keyboard action too" % act)
		check(not seen.has(Pad.BUTTONS[act]), "%s button is not shared" % act)
		seen[Pad.BUTTONS[act]] = act
		check(Pad.action_for_button(Pad.BUTTONS[act]) == act, "%s maps back" % act)
	check(Pad.action_for_button(JOY_BUTTON_GUIDE) == "", "unmapped buttons do nothing")

func test_stick_has_a_dead_zone_and_scales_smoothly() -> void:
	check(Pad.stick(0.1, 0.1) == Vector2.ZERO, "drift inside the dead zone is ignored")
	var small := Pad.stick(0.3, 0.0)
	check(small.x > 0.0 and small.x < 0.2, "just outside the dead zone starts near zero (%.2f)" % small.x)
	check(absf(Pad.stick(1.0, 0.0).x - 1.0) < 0.0001, "full deflection is full speed")
	var diag := Pad.stick(0.9, 0.9)
	check(diag.length() <= 1.0001, "diagonals never exceed 1 (%.3f)" % diag.length())
	check(Pad.stick(-0.6, 0.0).x < 0.0, "direction is preserved")

func test_without_a_pad_nothing_moves_or_presses() -> void:
	if Pad.connected(): check(true, "a pad is connected here; skipping"); return
	check(Pad.move_vector() == Vector2.ZERO and Pad.aim_vector() == Vector2.ZERO and not Pad.is_down("strike"), "no pad: no input")
	check(not Keys.is_down("strike") or Input.is_key_pressed(Keys.code("strike")), "keyboard path unchanged")

func test_pad_buttons_drive_the_same_actions_as_keys() -> void:
	var ps := PlayScene.new(); ps.autoplay_input = false
	tree_root.add_child(ps); ps.start_new(3, "rook", 20)
	var ev := InputEventJoypadButton.new(); ev.pressed = true; ev.button_index = JOY_BUTTON_DPAD_RIGHT
	ps._input(ev)
	check(ps.speed_idx == 1, "D-pad right speeds up world time")
	ev = InputEventJoypadButton.new(); ev.pressed = true; ev.button_index = JOY_BUTTON_DPAD_LEFT
	ps._input(ev)
	check(ps.speed_idx == 0, "D-pad left slows it again")
	ev = InputEventJoypadButton.new(); ev.pressed = true; ev.button_index = JOY_BUTTON_DPAD_UP
	ps._input(ev)
	check(ps.show_people, "D-pad up opens the people panel")
	ev = InputEventJoypadButton.new(); ev.pressed = true; ev.button_index = JOY_BUTTON_BACK
	ps._input(ev)
	check(ps.show_journal and not ps.show_people, "Back opens the journal (and closes the other panel)")
	ev = InputEventJoypadButton.new(); ev.pressed = false; ev.button_index = JOY_BUTTON_DPAD_RIGHT
	ps._input(ev)
	check(ps.speed_idx == 0, "a release does nothing")
	ps.queue_free()
