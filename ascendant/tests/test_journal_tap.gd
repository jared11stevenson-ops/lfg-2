extends "res://tests/test_case.gd"
## The Journal's two tabs ("Your story" / "The world") look like buttons: on a phone a tap on one switches to it (Hud.journal_tab_rect, PlayScene.panel_tap).

func _play() -> PlayScene:
	Profile.reset_for_tests("user://test_profile.dat")
	Settings.difficulty = 1; Settings.lefty = false; Settings.touch_scale = 1.0; Settings.touch_opacity = 1.0
	Touch.active = true
	var ps := PlayScene.new(); ps.autoplay_input = false
	tree_root.add_child(ps); ps.start_new(3, "rook", 40)
	if ps.touch == null:
		var tc := TouchControls.new(); tc.play = ps; ps.add_child(tc); ps.touch = tc
	Touch.active = true
	return ps

func test_tabs_are_48_px_on_a_phone_and_unchanged_on_a_computer() -> void:
	Touch.active = true
	for i in Hud.JOURNAL_TABS.size():
		var r := Hud.journal_tab_rect(i)
		check(r.size.y >= 48.0 and r.size.x >= 48.0, "phone: tab %d is at least 48 x 48 (%s)" % [i, str(r.size)])
	Touch.active = false
	for i in Hud.JOURNAL_TABS.size():
		var r2 := Hud.journal_tab_rect(i)
		check(r2 == Rect2(200.0 + 140.0 * i, 20.0, 130.0, 30.0), "computer: tab %d keeps the old 130 x 30 box (%s)" % [i, str(r2)])
	check(Hud.journal_hint_y() == 70.0, "computer: the hint line stays where it was")

func test_tabs_fit_in_the_panel_and_clear_of_each_other_the_title_and_the_hint() -> void:
	Touch.active = true
	var a := Hud.journal_tab_rect(0); var b := Hud.journal_tab_rect(1)
	check(not a.intersects(b), "the two tabs do not overlap")
	check(a.position.x >= 150.0, "the first tab starts right of the 'Journal' title (x %.0f)" % a.position.x)
	for v in [Vector2(1024, 576), Vector2(1152, 576), Vector2(1280, 576), Vector2(1400, 640)]:
		var panel_w := minf(800.0, v.x - 24.0)     # Hud._fit never lets the panel leave the view
		check(b.end.x <= panel_w, "%s view: both tabs inside the panel (right edge %.0f of %.0f)" % [str(v), b.end.x, panel_w])
	check(Hud.journal_hint_y() - 14.0 >= a.end.y, "the hint line (14 px text) starts below the tabs (%.0f vs %.0f)" % [Hud.journal_hint_y() - 14.0, a.end.y])
	check(Hud.journal_hint_y() < 100.0 - 10.0, "and ends above the first entry (baseline 100)")
	Touch.active = false

func test_a_tap_switches_the_tab_and_goes_back_to_the_newest_entry() -> void:
	var ps := _play()
	if ps.touch == null or ps.hud == null: Touch.active = false; return
	ps.show_journal = true; ps.journal_scope = "me"; ps.journal_scroll = 5
	check(ps.panel_tap({"rect": Rect2(), "kind": "journal_tab", "idx": 1}), "a tap on 'The world' is used")
	check(ps.journal_scope == "world", "and switches to the world's story")
	check(ps.journal_scroll == 0, "starting from the newest entry")
	ps.journal_scroll = 3
	check(ps.panel_tap({"rect": Rect2(), "kind": "journal_tab", "idx": 1}), "a tap on the tab already shown is used")
	check(ps.journal_scroll == 3, "and does not throw away the place in the list")
	check(ps.panel_tap({"rect": Rect2(), "kind": "journal_tab", "idx": 0}) and ps.journal_scope == "me" and ps.journal_scroll == 0, "a tap on 'Your story' switches back")
	check(not ps.panel_tap({"rect": Rect2(), "kind": "journal_tab", "idx": 7}), "a tab that does not exist is not used")
	ps.show_journal = false
	ps.journal_scope = "me"
	check(not ps.panel_tap({"rect": Rect2(), "kind": "journal_tab", "idx": 1}) and ps.journal_scope == "me", "with the Journal closed a tap on a stale tab does nothing")
	Touch.active = false

func test_a_real_screen_touch_on_a_tab_switches_it_and_one_elsewhere_does_not() -> void:
	var ps := _play()
	if ps.touch == null or ps.hud == null: Touch.active = false; return
	ps.show_journal = true; ps.journal_scope = "me"
	var origin := Vector2(112, 50)     # where the panel sits (HUD coordinates)
	ps.hud.panel_taps.clear()
	for i in Hud.JOURNAL_TABS.size():
		var r := Hud.journal_tab_rect(i); r.position += origin
		ps.hud.panel_taps.append({"rect": r, "kind": "journal_tab", "idx": i})
	var c := Hud.journal_tab_rect(1); c.position += origin
	var down := InputEventScreenTouch.new(); down.index = 3; down.position = c.get_center() + ps.hud.position; down.pressed = true
	ps.touch._input(down)
	check(ps.journal_scope == "world", "a screen touch in the middle of 'The world' switches to it (scope %s)" % ps.journal_scope)
	var c0 := Hud.journal_tab_rect(0); c0.position += origin
	var down2 := InputEventScreenTouch.new(); down2.index = 4; down2.position = c0.get_center() + ps.hud.position; down2.pressed = true
	ps.touch._input(down2)
	check(ps.journal_scope == "me", "and one on 'Your story' switches back (scope %s)" % ps.journal_scope)
	var off := InputEventScreenTouch.new(); off.index = 5; off.position = origin + Vector2(300, 300) + ps.hud.position; off.pressed = true
	ps.touch._input(off)
	check(ps.journal_scope == "me", "a touch on the list below changes nothing")
	ps.show_journal = false
	Touch.active = false

func test_an_empty_tab_names_its_own_story() -> void:
	check("people" in Hud.journal_empty_text("me"), "Your story's empty note speaks of your people")
	check("world" in Hud.journal_empty_text("world") and not ("people" in Hud.journal_empty_text("world")), "The world's empty note speaks of the world, not of your people")
