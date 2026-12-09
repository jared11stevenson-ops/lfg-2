extends "res://tests/test_case.gd"
## The Hall on a phone (run 35): its tabs and rows look like buttons but only the pad's < > UP DOWN OK moved them. Now a tap on a tab switches it, a tap on a row chooses it and a second tap on the same row
## does it (buys a perk, steps an option), the rows are 48 px tall, and the Paused title has a darker backdrop.

func _play() -> PlayScene:
	Profile.reset_for_tests("user://test_profile.dat")
	Settings.difficulty = 1; Settings.lefty = false; Settings.touch_scale = 1.0; Settings.touch_opacity = 1.0
	Touch.active = true
	var ps := PlayScene.new(); ps.autoplay_input = false
	tree_root.add_child(ps); ps.start_new(3, "rook", 40)
	if ps.touch == null:
		var tc := TouchControls.new(); tc.play = ps; ps.add_child(tc); ps.touch = tc
	ps.touch.test_view = Vector2(1152, 576); ps.touch._layout()
	Touch.active = true
	return ps

func _tap(ps: PlayScene, p: Vector2) -> void:
	var ev := InputEventScreenTouch.new(); ev.index = 7; ev.position = p; ev.pressed = true
	ps.touch._input(ev)          # the real route: a screen touch (since run 41 a tap acts when the finger lifts)
	var up := InputEventScreenTouch.new(); up.index = 7; up.position = p; up.pressed = false
	ps.touch._input(up)

func test_a_tab_switches_and_a_row_needs_two_taps() -> void:
	Profile.reset_for_tests("user://test_profile.dat")
	var was := Touch.active; Touch.active = true
	var h := Hall.new()
	h.tap_tab(2)
	check(h.tab == 2 and h.sel == 0 and h.scroll == 0 and h.armed == -1, "a tap on Perks opens it with nothing chosen")
	Profile.add_marks(50)
	check(h.tap_row(0) == "" and h.sel == 0 and h.armed == 0, "the first tap on a perk only chooses it")
	check(not Meta.owned(str(Meta.PERKS[0]["id"])) and Profile.marks() == 50, "nothing was bought and no marks were spent")
	check(h.tap_row(1) == "" and h.sel == 1 and h.armed == 1, "tapping another row moves the choice, still nothing bought")
	check(h.tap_row(0) == "" and h.armed == 0, "back to the first")
	check(h.tap_row(0) == "%s bought" % Meta.PERKS[0]["name"], "the second tap on the same row buys it")
	check(Meta.owned(str(Meta.PERKS[0]["id"])) and Profile.marks() < 50 and h.armed == -1, "it is owned, marks were spent, and the choice is cleared")
	h.tap_row(1); h.key(KEY_DOWN)
	check(h.armed == -1, "moving with the pad clears the choice")
	h.tap_row(1)
	h.tap_tab(3)
	check(h.armed == -1 and h.tab == 3, "changing tab clears the choice")
	var sel0 := h.sel
	check(h.tap_row(999) == "" and h.tap_row(-1) == "" and h.sel == sel0, "a row that does not exist is ignored")
	h.tap_tab(99); check(h.tab == Hall.TABS.size() - 1, "a tab number past the end is clamped")
	Touch.active = was

func test_an_option_row_is_changed_by_the_second_tap_only() -> void:
	var was := Touch.active; Touch.active = true
	var h := Hall.new(); h.tap_tab(4)
	var bs0 := Settings.battery_saver
	check(h.tap_row(5) == "" and Settings.battery_saver == bs0, "the first tap on Battery saver changes nothing")
	var msg := h.tap_row(5)
	check(Settings.battery_saver != bs0 and msg.begins_with("Battery saver"), "the second tap flips it and says so (%s)" % msg)
	Settings.battery_saver = bs0; PerfTier.apply_cap(); Settings.save_all()          # the option rows save as they change: leave the file as it was
	Touch.active = was

func test_the_window_follows_the_chosen_row_on_a_phone() -> void:
	var was := Touch.active; Touch.active = true
	var h := Hall.new(); h.tap_tab(1)
	check(Hall.visible_rows() == 7, "a phone shows 7 rows")
	for i in [3, 8, 15, 23, 0]:
		h.tap_row(i)
		check(h.scroll <= h.sel and h.sel < h.scroll + Hall.visible_rows(), "row %d is inside the window (scroll %d)" % [i, h.scroll])
	Touch.active = false
	check(Hall.visible_rows() == 9, "a computer still shows 9")
	Touch.active = was

func test_the_hall_rectangles_fit_the_panel_and_are_thumb_sized_on_a_phone() -> void:
	var was := Touch.active; Touch.active = true
	for v in [Vector2(1024, 576), Vector2(1152, 576), Vector2(1280, 576), Vector2(1280, 720)]:
		var pr := AaaLayer.hall_panel(v)
		var tag := "%dx%d" % [int(v.x), int(v.y)]
		var tabs_ok := true
		for i in Hall.TABS.size():
			var r := AaaLayer.hall_tab_rect(v, i)
			if r.size.y < 48.0 or not pr.encloses(r) or r.end.y > pr.position.y + 76.0 - 14.0: tabs_ok = false          # clear of the Legacy marks line
			if i > 0 and r.intersects(AaaLayer.hall_tab_rect(v, i - 1)): tabs_ok = false
		check(tabs_ok, "%s: the five tabs are 48+ tall, inside the panel, clear of each other and of the marks line" % tag)
		var rows_ok := true
		for j in Hall.visible_rows():
			var r2 := AaaLayer.hall_row_rect(v, j)
			if r2.size.y < 48.0 or not pr.encloses(r2) or r2.end.y > pr.end.y - 28.0: rows_ok = false          # clear of the hint line at the bottom
			if j > 0 and r2.position.y < AaaLayer.hall_row_rect(v, j - 1).end.y - 0.5: rows_ok = false
		check(rows_ok, "%s: the %d visible rows are 48+ tall, inside the panel, not overlapping and clear of the hint line" % [tag, Hall.visible_rows()])
	Touch.active = false
	var d := AaaLayer.hall_row_rect(Vector2(1280, 720), 0)
	check(d.size.y == 34.0 and AaaLayer.hall_tab_rect(Vector2(1280, 720), 0).size.y == 34.0, "a computer keeps the old 34 px rows and tabs")
	Touch.active = was

func test_a_screen_touch_on_a_tab_and_a_row_reaches_the_hall() -> void:
	var ps := _play()
	check(ps.hall != null, "the play scene has a Hall")
	ps.show_hall = true
	var v := Vector2(1152, 576)
	_tap(ps, AaaLayer.hall_tab_rect(v, 4).get_center())
	check(ps.hall.tab == 4, "a touch on the Options tab opens it")
	var bs0 := Settings.battery_saver
	_tap(ps, AaaLayer.hall_row_rect(v, 5).get_center())
	check(ps.hall.sel == 5 and Settings.battery_saver == bs0, "a touch on a row chooses it and changes nothing")
	_tap(ps, AaaLayer.hall_row_rect(v, 5).get_center())
	check(Settings.battery_saver != bs0, "a second touch on the same row changes the option")
	Settings.battery_saver = bs0; PerfTier.apply_cap(); Settings.save_all()
	_tap(ps, Vector2(5, 5))
	check(ps.hall.tab == 4, "a touch outside the tabs and rows does nothing to the Hall")
	ps.show_hall = false
	_tap(ps, AaaLayer.hall_tab_rect(v, 1).get_center())
	check(ps.hall.tab == 4, "with the Hall closed a touch on that spot is not a Hall tap")
	Touch.active = false

func test_the_pause_backdrop_is_darker_on_a_phone() -> void:
	check(PauseMenu.dim_alpha(true) >= 0.85 and PauseMenu.dim_alpha(false) == 0.6, "0.9 on a phone (the HUD no longer shows through the Paused title), 0.6 on a computer as before")
