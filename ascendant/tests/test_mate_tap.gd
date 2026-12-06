extends "res://tests/test_case.gd"
## Phones have no Z key: a tap on the potential-mate panel shows the next candidate (Hud.mate_rect, TouchControls._mate_tap).

func _play() -> PlayScene:
	Profile.reset_for_tests("user://test_profile.dat")
	Settings.difficulty = 1; Settings.lefty = false; Settings.touch_scale = 1.0; Settings.touch_opacity = 1.0
	Touch.active = true
	var ps := PlayScene.new(); ps.autoplay_input = false
	tree_root.add_child(ps); ps.start_new(3, "rook", 40)
	if ps.touch == null:          # start_new only builds the buttons where the device wants them (not under the test runner)
		var tc := TouchControls.new(); tc.play = ps; ps.add_child(tc); ps.touch = tc
	Touch.active = true
	return ps

func test_tap_on_the_mate_panel_cycles_candidates_only_there() -> void:
	var ps := _play()
	check(ps.touch != null and ps.hud != null, "the play scene has touch controls and a HUD")
	if ps.touch == null or ps.hud == null: Touch.active = false; return
	ps.hud.mate_rect = Rect2(326, 14, 500, 92)
	var before := ps.mate_pick
	check(ps.touch._mate_tap(Vector2(500, 50)), "a tap on the panel is used")
	check(ps.mate_pick == before + 1, "and shows the next candidate (%d)" % ps.mate_pick)
	check(not ps.touch._mate_tap(Vector2(100, 300)), "a tap elsewhere is not used")
	check(ps.mate_pick == before + 1, "and changes nothing")
	ps.hud.mate_rect = Rect2()
	check(not ps.touch._mate_tap(Vector2(500, 50)), "with no panel (one candidate or none) a tap is not used")
	ps.hud.mate_rect = Rect2(326, 14, 500, 92)
	ps.show_journal = true
	check(not ps.touch._mate_tap(Vector2(500, 50)), "while a panel is open the tap is not used")
	ps.show_journal = false
	ps.death_card = {"heirs": []}
	check(not ps.touch._mate_tap(Vector2(500, 50)), "while the heir card is up the tap is not used")
	ps.death_card = {}
	Touch.active = false

func test_mate_panel_fits_between_the_stats_and_the_clock_on_every_phone_width() -> void:
	Touch.active = true
	for w in [1024.0, 1152.0, 1248.0, 1280.0, 1400.0]:
		var r := Hud.mate_panel_rect(w)
		check(r.position.x >= 326.0 and r.end.x <= w - 260.0, "%d wide: the panel sits between the stats panel and the clock panel (%s)" % [int(w), str(r)])
		check(r.size.x >= 380.0, "%d wide: it is wide enough for three trait readouts (%d px)" % [int(w), int(r.size.x)])
	Touch.active = false
	check(Hud.mate_panel_rect(1280.0).position.x == 380.0 and Hud.mate_panel_rect(1280.0).size.x == 520.0, "on a desktop it keeps the old centred 520 px panel")

func test_people_panel_scrolls_with_the_arrow_keys_and_clamps() -> void:
	var ps := _play()
	ps.people_max = 100
	check(ps._people_key(KEY_DOWN) and ps.people_scroll == 40, "Down scrolls 40 px (%d)" % ps.people_scroll)
	for i in 5: ps._people_key(KEY_DOWN)
	check(ps.people_scroll == 100, "scrolling stops at the end of the body (%d)" % ps.people_scroll)
	ps._people_key(KEY_PAGEUP)
	check(ps.people_scroll == 0, "Page Up goes up 160 px and stops at the top (%d)" % ps.people_scroll)
	check(not ps._people_key(KEY_A), "other keys are not used")
	ps.people_scroll = 80
	ps.do_action("people")
	check(ps.people_scroll == 0, "opening the panel starts at the top")
	Touch.active = false
