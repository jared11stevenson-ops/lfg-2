extends "res://tests/test_case.gd"
func test_touch_stick_buttons_and_movement() -> void:
	Touch.active = true; Touch.reset()
	var ps := PlayScene.new(); ps.autoplay_input = false
	tree_root.add_child(ps); ps.start_new(3, "rook", 40)
	Touch.active = true
	var tc := TouchControls.new(); tc.play = ps; tc._layout()
	check(tc.btns.size() >= 12, "the on-screen layout has hold, tap and pick buttons")
	var t := InputEventScreenTouch.new(); t.index = 0; t.pressed = true; t.position = Vector2(200, 400)
	tc._input(t)
	var d := InputEventScreenDrag.new(); d.index = 0; d.position = Vector2(290, 400)
	tc._input(d)
	check(Touch.move.x > 0.9 and absf(Touch.move.y) < 0.05, "dragging the stick right moves right")
	ps._player_input(0.016)
	check(ps.player.move_dir.x > 0.9, "the player moves with the virtual stick")
	t = InputEventScreenTouch.new(); t.index = 0; t.pressed = false; t.position = d.position; tc._input(t)
	check(Touch.move == Vector2.ZERO, "releasing the stick stops")
	var sb: Dictionary = tc.btns[0]
	t = InputEventScreenTouch.new(); t.index = 1; t.pressed = true; t.position = sb["c"]; tc._input(t)
	check(Touch.is_down("strike") and Keys.is_down("strike"), "holding STRIKE counts as the strike key")
	t = InputEventScreenTouch.new(); t.index = 1; t.pressed = false; t.position = sb["c"]; tc._input(t)
	check(not Touch.is_down("strike"), "letting go releases it")
	Touch.active = false; Touch.reset(); tc.free()
func test_touch_auto_aim_picks_the_nearest_other_creature() -> void:
	Touch.active = true; Touch.reset()
	var ps := PlayScene.new(); ps.autoplay_input = false
	tree_root.add_child(ps); ps.start_new(3, "rook", 40)
	Touch.active = true
	var p: Critter = ps.player
	var a := Touch.auto_aim(p, p.sp, [])
	check(is_nan(a), "nothing near: keep the heading")
	var others: Array = ps.critters.filter(func(c): return c != p and is_instance_valid(c) and c.targetable())
	if not others.is_empty():
		var o: Critter = others[0]
		o.position = p.position + Vector2(60, 0)
		var got := Touch.auto_aim(p, p.sp, [o])
		check(absf(got) < 0.01, "a creature straight to the right is faced")
	Touch.active = false; Touch.reset()
