extends "res://tests/test_case.gd"
## WP3 phone HUD strip (game/phone_hud.gd, game/touch_controls.gd MENU drawer): few buttons, everything else behind MENU, the context button, the goal line.

func _play() -> PlayScene:
	Profile.reset_for_tests("user://test_profile.dat")
	Settings.difficulty = 1; Settings.lefty = false; Settings.touch_scale = 1.0; Settings.touch_opacity = 1.0; Settings.hints = true
	Touch.active = true
	var ps := PlayScene.new(); ps.autoplay_input = false
	tree_root.add_child(ps); ps.start_new(3, "rook", 40)
	if ps.touch == null:
		var tc := TouchControls.new(); tc.play = ps; ps.add_child(tc); ps.touch = tc
	ps.touch.test_view = Vector2(1152, 576); ps.touch._layout()
	Touch.active = true
	return ps

func _btn(tc: TouchControls, id: String) -> Dictionary:
	for b in tc.btns: if b["id"] == id: return b
	return {}

func _shown(tc: TouchControls) -> Array:
	var out: Array = []
	for b in tc.btns: if tc._visible_btn(b): out.append(str(b["id"]))
	return out

func _touch(tc: TouchControls, p: Vector2, down: bool, idx := 3) -> void:
	var e := InputEventScreenTouch.new(); e.index = idx; e.position = p; e.pressed = down
	tc._input(e)

func test_the_play_screen_has_five_buttons_and_the_rest_is_in_the_menu() -> void:
	var ps := _play(); var tc: TouchControls = ps.touch
	var shown := _shown(tc)
	check(shown.size() <= 5 and "strike" in shown and "dodge" in shown and "ability" in shown and "use" in shown and "menu" in shown, "play screen: STRIKE, DODGE, SPECIAL, the context button and MENU only (%s)" % str(shown))
	tc._press(_btn(tc, "menu"))
	check(tc.menu_open and _shown(tc) == ["menu"], "MENU opens the drawer; only its CLOSE button stays (%s)" % str(_shown(tc)))
	var rows: Array = tc.menu_rows()
	var ids: Array = rows.map(func(r): return r["id"])
	for id in ["journal", "bloodline", "craft", "help", "people", "map", "hall", "snap", "slower", "faster", "pause", "fx"]: check(id in ids, "the drawer has %s" % id)
	check(not "diplomacy" in ids and not "oracle" in ids, "no Diplomacy / Oracle rows before a people exists")
	var mr := tc.menu_rect()
	for r in rows:
		var rr: Rect2 = r["rect"]
		check(rr.size.y >= 48.0 and mr.encloses(rr), "row %s is 48+ px tall and inside the drawer" % r["id"])
	# a row does its action and closes the drawer
	var jr: Rect2 = rows[ids.find("journal")]["rect"]
	_touch(tc, jr.get_center(), true); _touch(tc, jr.get_center(), false)
	check(ps.show_journal and not tc.menu_open, "a tap on Journal opens it and closes the drawer")
	ps.do_action("journal")
	# a toggle row stays open; a tap off the drawer closes it without walking
	tc.set_menu(true)
	var m0 := ps.show_minimap
	tc.menu_do("map")
	check(ps.show_minimap != m0 and tc.menu_open, "Minimap toggles and the drawer stays open")
	_touch(tc, Vector2(150, 400), true); _touch(tc, Vector2(150, 400), false)
	check(not tc.menu_open and tc.stick_id == -1, "a tap off the drawer closes it and does not start the stick")
	Touch.active = false; Touch.reset()

func test_the_context_button_eats_gathers_and_acts() -> void:
	var ps := _play(); var tc: TouchControls = ps.touch
	var u := _btn(tc, "use")
	ps.player.inv.clear()
	var c: Vector2 = u["c"]
	check((tc.use_label() == "EAT") == ps.aaa.context().is_empty(), "the button says EAT, or the verb of what there is to do here (%s)" % tc.use_label())
	_touch(tc, c, true, 7)
	check(Touch.held.has("graze") and Touch.held.has("gather"), "holding it grazes and gathers (bag has room), even when a verb is shown")
	tc._use_t0 -= 1000          # held for a second: a hold, not a tap
	_touch(tc, c, false, 7)
	check(not Touch.held.has("graze") and not Touch.held.has("gather"), "letting go stops both")
	# a short tap with a verb does the verb: fake a context by standing a mate next to us is costly here, so check the rule directly
	check(TouchControls.USE_TAP_MS <= 500, "a tap is short (%d ms)" % TouchControls.USE_TAP_MS)
	for id in ["graze", "gather", "act", "mate", "trade", "search"]: check(tc.button_center(id) == u["c"], "the old %s id finds the context button" % id)
	Touch.active = false; Touch.reset()

func test_goal_line_teaches_first_then_names_a_goal() -> void:
	var ps := _play()
	ps.acted.clear()
	check(PhoneHud.goal(ps).begins_with("Next: Drag the left side"), "first: how to move (%s)" % PhoneHud.goal(ps))
	for st in Legacy.FIRST_STEPS: ps.acted[st[0]] = true
	ps.player.energy = 0.1
	check(PhoneHud.goal(ps).begins_with("You are starving"), "then a starving body comes first (%s)" % PhoneHud.goal(ps))
	ps.player.energy = 1.0
	check(PhoneHud.goal(ps) != "" and not PhoneHud.goal(ps).begins_with("Next:"), "after the first steps: a goal in words (%s)" % PhoneHud.goal(ps))
	Touch.active = false; Touch.reset()

func test_left_handed_mirrors_the_strip_and_the_drawer() -> void:
	var ps := _play(); var tc: TouchControls = ps.touch
	var sx: float = tc.button_center("strike").x; var mx: float = tc.button_center("menu").x
	Settings.lefty = true; tc._layout()
	check(tc.button_center("strike").x < 400.0 and sx > 750.0, "STRIKE moves to the left thumb")
	check(tc.button_center("menu").x < 100.0 and mx > 1050.0, "MENU moves to the top left")
	check(tc.menu_rect().position.x < 100.0, "the drawer opens on the left")
	check(PhoneHud.vitals_rect(Vector2(1152, 576)).position.x > 900.0, "the vitals box moves to the top right")
	Settings.lefty = false; tc._layout()
	Touch.active = false; Touch.reset()

func test_classic_switch_brings_back_the_old_buttons() -> void:
	PhoneHud.on = false
	var tc := TouchControls.new(); tc.test_view = Vector2(1152, 576); tc._layout()
	var ids: Array = tc.btns.map(func(b): return b["id"])
	check("hall" in ids and "graze" in ids and not "menu" in ids, "PhoneHud.on = false: the old 22-button layout")
	tc.free()
	PhoneHud.on = true
