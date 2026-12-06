extends "res://tests/test_case.gd"
## Phones with a camera notch or rounded corners: the HUD and the touch buttons keep clear of the cut-out (Touch.insets_from / safe_insets, UiKit.fit_safe, TouchControls).

func _reset() -> void:
	Touch.test_insets = Vector4.ZERO; Settings.lefty = false; Settings.touch_scale = 1.0; Touch.active = false

func test_insets_from_reads_the_os_safe_area_in_view_units() -> void:
	var win := Vector2(2400, 1080)
	var view := Vector2(1280, 576)
	var none := Touch.insets_from(win, Rect2(Vector2.ZERO, win), view)
	check(none == Vector4.ZERO, "a screen with no cut-out has no insets (%s)" % str(none))
	var left := Touch.insets_from(win, Rect2(Vector2(120, 0), Vector2(2280, 1080)), view)       # 120 px notch on the left edge
	check(absf(left.x - 64.0) < 0.01 and left.y == 0.0 and left.z == 0.0 and left.w == 0.0, "a 120 px notch is 64 view units wide at this scale (%s)" % str(left))
	var both := Touch.insets_from(win, Rect2(Vector2(90, 0), Vector2(2220, 1050)), view)         # a notch on the left, a rounded corner / gesture bar on the right and bottom
	check(absf(both.x - 48.0) < 0.01 and absf(both.z - 48.0) < 0.01 and absf(both.w - 16.0) < 0.01, "left, right and bottom are read from the safe rectangle (%s)" % str(both))

func test_bad_reports_cannot_squeeze_the_game_away() -> void:
	var win := Vector2(2400, 1080)
	var view := Vector2(1280, 576)
	check(Touch.insets_from(win, Rect2(), view) == Vector4.ZERO, "an empty safe area is ignored")
	check(Touch.insets_from(Vector2.ZERO, Rect2(0, 0, 10, 10), view) == Vector4.ZERO, "a zero-size window is ignored")
	check(Touch.insets_from(win, Rect2(Vector2(-50, -50), win + Vector2(50, 50)), view) == Vector4.ZERO, "a safe area that starts left of / above the window is not an inset")
	var huge := Touch.insets_from(win, Rect2(Vector2(1500, 600), Vector2(100, 100)), view)
	check(huge.x <= 256.0 + 0.01 and huge.y <= 115.2 + 0.01 and huge.z <= 256.0 + 0.01 and huge.w <= 115.2 + 0.01, "every inset is capped at a fifth of its side (%s)" % str(huge))
	check(Touch.safe_insets(view) == Vector4.ZERO, "this desktop build reports no insets")

func _buttons(view: Vector2) -> TouchControls:
	var tc := TouchControls.new(); tc.test_view = view; tc._layout()
	return tc

func test_buttons_stay_inside_the_safe_rectangle_on_both_hands() -> void:
	var view := Vector2(1152, 576)
	Touch.test_insets = Vector4(64, 0, 30, 16)
	for lefty in [false, true]:
		Settings.lefty = lefty
		var tc := _buttons(view)
		var worst_l := 9999.0; var worst_r := 9999.0; var worst_b := 9999.0
		for b in tc.btns:
			if str(b["id"]).begins_with("pk_") or str(b["id"]).begins_with("pick"): continue
			var c: Vector2 = b["c"]; var r: float = b["r"]
			worst_l = minf(worst_l, c.x - r); worst_r = minf(worst_r, view.x - (c.x + r)); worst_b = minf(worst_b, view.y - (c.y + r))
		check(worst_r >= 30.0 - 0.01, "lefty=%s: nothing reaches into the right inset (%.1f px clear of the edge)" % [str(lefty), worst_r])
		check(worst_l >= 64.0 - 0.01 or lefty == false, "lefty=%s: the mirrored cluster clears the LEFT inset (%.1f)" % [str(lefty), worst_l])
		check(worst_b >= 16.0 - 0.01, "lefty=%s: nothing sits in the bottom inset (%.1f)" % [str(lefty), worst_b])
		tc.free()
	_reset()

func test_the_cluster_moves_in_by_exactly_the_inset() -> void:
	var view := Vector2(1152, 576)
	var a := _buttons(view)
	var sx: float = a.button_center("strike").x
	var mx: float = a.button_center("mate").x
	a.free()
	Touch.test_insets = Vector4(64, 0, 30, 0)
	var b := _buttons(view)
	check(absf(b.button_center("strike").x - (sx - 30.0)) < 0.01, "STRIKE moves left by the right inset (%.1f -> %.1f)" % [sx, b.button_center("strike").x])
	check(absf(b.button_center("mate").x - (mx - 30.0)) < 0.01, "the top row moves left by the right inset too")
	b.free()
	Settings.lefty = true
	var c := _buttons(view)
	check(c.button_center("strike").x - 70.0 >= 64.0 - 0.01, "left-handed STRIKE clears the left inset")
	c.free()
	_reset()

func test_taps_on_hud_rows_follow_the_hud_offset() -> void:
	Profile.reset_for_tests("user://test_profile.dat")
	Settings.difficulty = 1; Settings.lefty = false; Settings.touch_scale = 1.0; Settings.touch_opacity = 1.0
	Touch.active = true
	var ps := PlayScene.new(); ps.autoplay_input = false
	tree_root.add_child(ps); ps.start_new(3, "rook", 40)
	if ps.touch == null:
		var tc := TouchControls.new(); tc.play = ps; ps.add_child(tc); ps.touch = tc
	Touch.active = true
	ps.hud.mate_rect = Rect2(326, 14, 500, 92)
	ps.hud.position = Vector2(64, 0)            # the HUD is inset by a notch: its rows are drawn 64 units to the right
	var before := ps.mate_pick
	check(not ps.touch._mate_tap(Vector2(340, 50)), "a tap on the panel's drawn LEFT strip, left of where it is now drawn, is not used")
	check(ps.touch._mate_tap(Vector2(64 + 340, 50)), "a tap on the panel where it is drawn is used")
	check(ps.mate_pick == before + 1, "and cycles the candidate")
	ps.hud.position = Vector2.ZERO
	_reset()

func test_marker_arrows_stay_inside_the_safe_rectangle() -> void:
	var view := Vector2(1152, 576)
	var ins := Vector4(64, 0, 30, 0)
	# no insets: exactly the old behaviour (36 px margin, ray from the screen centre)
	var e0 := Markers.edge(Vector2(2000, 0), Vector2.ZERO, 1.0, view)
	check(not e0.is_empty() and absf((e0["pos"] as Vector2).x - (view.x - 36.0)) < 0.01 and absf((e0["pos"] as Vector2).y - 288.0) < 0.01, "without insets the arrow sits 36 px from the edge (%s)" % str(e0.get("pos")))
	check(Markers.edge(Vector2(100, 50), Vector2.ZERO, 1.0, view, 36.0, ins).is_empty(), "something well inside the safe rectangle needs no arrow")
	# a point that is on screen but under the notch needs one, at the safe edge
	var under := Markers.edge(Vector2(-view.x * 0.5 + 30.0, 0), Vector2.ZERO, 1.0, view, 36.0, ins)
	check(not under.is_empty(), "a point under the notch gets an arrow")
	var ok := true
	for ang in 24:
		var d := Vector2.from_angle(float(ang) / 24.0 * TAU) * 3000.0
		var e := Markers.edge(d, Vector2.ZERO, 1.0, view, 36.0, ins)
		if e.is_empty(): ok = false; continue
		var q: Vector2 = e["pos"]
		if q.x < 64.0 + 19.9 or q.x > view.x - 30.0 - 19.9 or q.y < 36.0 - 0.1 or q.y > view.y - 36.0 + 0.1: ok = false
	check(ok, "all 24 directions give an arrow inside the safe rectangle")

func test_pause_menu_slides_clear_of_a_left_notch() -> void:
	Touch.active = true
	var pm := PauseMenu.new()
	tree_root.add_child(pm)
	pm.size = Vector2(1152, 576)
	pm.settings_open = true
	check(pm._bx() == 24.0, "without a notch the menu slides to 24 px (%.0f)" % pm._bx())
	Touch.test_insets = Vector4(64, 0, 30, 0)
	check(pm._bx() == 88.0, "with a 64 unit notch it stops 24 px beyond it (%.0f)" % pm._bx())
	var pr: Rect2 = pm._settings_panel()
	check(pr.end.x <= 1152.0 - 30.0, "the settings panel still ends before the right inset (%.0f)" % pr.end.x)
	pm.queue_free()
	_reset()

func test_left_handed_civ_box_clears_the_buttons_and_the_minimap() -> void:
	Touch.active = true
	for v in [Vector2(1024, 576), Vector2(1152, 576), Vector2(1248, 576), Vector2(1280, 576)]:
		for lefty in [false, true]:
			Settings.lefty = lefty
			var tc := _buttons(v)
			var box := Hud.civ_box_rect(v.x, 2)
			var minimap := Rect2(14.0, 262.0, 140.0, 140.0)
			if lefty: minimap = Rect2(v.x - 14.0 - 140.0, 312.0, 140.0, 140.0)
			var tag := "%dx%d lefty=%s" % [int(v.x), int(v.y), str(lefty)]
			var clash := ""
			for b in tc.btns:
				var id := str(b["id"])
				if id.begins_with("pk_") or id.begins_with("pick"): continue        # shown only while a panel / the heir card is up
				var c: Vector2 = b["c"]; var r: float = b["r"]
				var nx := clampf(c.x, box.position.x, box.end.x); var ny := clampf(c.y, box.position.y, box.end.y)
				if Vector2(nx, ny).distance_to(c) < r: clash = id
			check(clash == "", "%s: the people box (%s) is not under a button (%s)" % [tag, str(box), clash])
			check(not box.intersects(minimap), "%s: the people box does not cover the minimap" % tag)
			check(Rect2(Vector2.ZERO, v).encloses(box), "%s: the people box is on screen" % tag)
			tc.free()
	_reset()
