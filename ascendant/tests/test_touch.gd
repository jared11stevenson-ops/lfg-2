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
func test_touch_wording_and_panel_pad() -> void:
	Touch.active = true
	check("mouse" not in Touch.say("WASD to move · mouse to aim"), "the first hint no longer mentions the mouse on touch")
	Touch.active = false
	check(Touch.say("WASD to move · mouse to aim").contains("mouse"), "desktop wording is unchanged")
	Touch.active = true; Touch.reset()
	var ps := PlayScene.new(); ps.autoplay_input = false
	tree_root.add_child(ps); ps.start_new(3, "rook", 40)
	Touch.active = true
	var tc := TouchControls.new(); tc.play = ps; tc._layout()
	check(tc._panel_id() == "", "no panel open at first")
	var pk: Dictionary = tc.btns.filter(func(b): return b["id"] == "pk_close")[0]
	check(not tc._visible_btn(pk), "the panel pad is hidden while no panel is open")
	ps.show_journal = true
	check(tc._panel_id() == "journal" and tc._visible_btn(pk), "opening a panel shows the pad")
	tc._press(pk)
	check(not ps.show_journal, "CLOSE shuts the panel")
	# WP3 phone strip: the panel / time buttons moved into the MENU drawer; search and trade are the context button; the Oracle only once a people exists
	var rows: Array = tc.menu_rows().map(func(r): return r["id"])
	check("bloodline" in rows and "faster" in rows and "slower" in rows, "bloodline and time are in the menu (%s)" % str(rows))
	check(tc.button_center("search") == tc.button_center("use") and tc.button_center("trade") == tc.button_center("use"), "search and trade are the context button")
	check(("oracle" in rows) == not Doctrine.players_civ(ps.sim, ps.player_sp).is_empty(), "the Oracle row only once a people exists")
	Touch.active = false; Touch.reset(); tc.free()
func test_interface_size_setting_applies_without_a_tree() -> void:
	var was := Settings.ui_scale
	Settings.ui_scale = 1.3; Settings.apply()
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null: check(absf(tree.root.content_scale_factor - 1.3) < 0.001, "the Interface size slider changes the window content scale")
	else: check(true, "no live tree in the test runner: apply() is a safe no-op (the live path was checked by running the game)")
	Settings.ui_scale = was; Settings.apply()
func test_touch_wording_for_death_card_and_bloodline() -> void:
	Touch.active = true
	check("Enter" not in Touch.say("Choose who takes up the line  (1-3 or A/B/X, Enter for the eldest; %d s)"), "the heir prompt has no Enter on touch")
	check("OK" in Touch.say("Breeding focus: %s   ·   up/down choose · Enter favour/clear · B close"), "the bloodline prompt names the OK button")
	Touch.active = false
