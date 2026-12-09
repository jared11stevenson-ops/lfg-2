extends "res://tests/test_case.gd"
## Run 39: the Bloodline panel on a phone is a grid of 360 x 48 trait cells. A tap chooses a trait, a second tap on the same one favours it (or clears it), like OK:
## favouring changes every later litter, so a first tap must never do it.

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

func _tap(ps: PlayScene, i: int) -> bool:
	return ps.panel_tap({"rect": Rect2(), "kind": "blood_cell", "idx": i})

func test_the_cells_are_48_px_and_fit_the_panel_without_touching() -> void:
	var n := Lineage.FOCUS_TRAITS.size()
	check(n == 12, "there are 12 traits to steer (%d)" % n)
	for i in n:
		var r := Hud.blood_cell_rect(i)
		check(r.size.y >= 48.0 and r.size.x >= 48.0, "cell %d is at least 48 x 48 (%s)" % [i, str(r.size)])
		check(r.position.x >= 0.0 and r.end.x <= 760.0, "cell %d is inside the 760 px wide panel (x %.0f - %.0f)" % [i, r.position.x, r.end.x])
		for j in range(i + 1, n):
			check(not r.intersects(Hud.blood_cell_rect(j)), "cells %d and %d do not overlap" % [i, j])
	check(Hud.blood_cell_rect(n - 1).end.y <= 380.0, "the last row ends at %.0f, leaving the description and the notes room in the 458 px phone panel" % Hud.blood_cell_rect(n - 1).end.y)
	check(Hud.blood_cell_rect(0).position.y >= 80.0, "the first row starts below the heading and the hint line")
	check(Hud.blood_cell_rect(0).position.x < Hud.blood_cell_rect(1).position.x and Hud.blood_cell_rect(1).position.y == Hud.blood_cell_rect(0).position.y, "cells 0 and 1 share a row, left to right")

func test_the_first_tap_chooses_and_the_second_favours_then_clears() -> void:
	var ps := _play()
	if ps.touch == null: Touch.active = false; return
	ps.show_blood = true; ps.blood_sel = 0; ps.blood_arm = -1; ps.breed_focus = ""
	var log_n := ps.chronicle.size()
	check(_tap(ps, 7), "a tap on a trait cell is used")
	check(ps.blood_sel == 7 and ps.blood_arm == 7, "it chooses that trait (sel %d, armed %d)" % [ps.blood_sel, ps.blood_arm])
	check(ps.breed_focus == "" and ps.chronicle.size() == log_n, "and favours nothing yet")
	check(_tap(ps, 7), "a second tap on the same cell is used")
	check(ps.breed_focus == Lineage.FOCUS_TRAITS[7] and ps.blood_arm == -1, "it favours the trait (%s) and clears the arm" % ps.breed_focus)
	check(ps.chronicle.size() == log_n + 1 and "favour" in str(ps.chronicle[ps.chronicle.size() - 1]), "and the chronicle says so")
	_tap(ps, 3)
	check(ps.blood_sel == 3 and ps.blood_arm == 3 and ps.breed_focus == Lineage.FOCUS_TRAITS[7], "a tap on another cell only moves the choice; the favoured trait stays")
	_tap(ps, 7)
	check(ps.blood_sel == 7 and ps.blood_arm == 7 and ps.breed_focus == Lineage.FOCUS_TRAITS[7], "tapping the favoured trait again only chooses it first")
	_tap(ps, 7)
	check(ps.breed_focus == "", "the next tap on it clears the focus")
	ps.show_blood = false
	Touch.active = false

func test_keys_clear_the_arm_and_ok_favours_the_chosen_trait() -> void:
	var ps := _play()
	if ps.touch == null: Touch.active = false; return
	ps.show_blood = true; ps.breed_focus = ""
	_tap(ps, 4)
	check(ps.blood_arm == 4, "one tap arms cell 4")
	ps._blood_key(KEY_DOWN)
	check(ps.blood_sel == 5 and ps.blood_arm == -1, "DOWN moves the choice and clears the arm")
	_tap(ps, 5)
	check(ps.breed_focus == "", "so the next tap on the chosen cell only arms it again")
	ps._blood_key(KEY_ENTER)
	check(ps.breed_focus == Lineage.FOCUS_TRAITS[5] and ps.blood_arm == -1, "OK favours the chosen trait at once")
	_tap(ps, 2); ps._blood_key(KEY_UP)
	check(ps.blood_arm == -1, "UP clears the arm too")
	_tap(ps, 2)
	ps.do_action("bloodline"); ps.do_action("bloodline")
	check(ps.blood_arm == -1, "opening the panel starts with nothing armed")
	ps.show_blood = false
	Touch.active = false

func test_a_closed_panel_and_a_bad_index_do_nothing() -> void:
	var ps := _play()
	if ps.touch == null: Touch.active = false; return
	ps.show_blood = false; ps.breed_focus = ""; ps.blood_sel = 0; ps.blood_arm = -1
	check(not _tap(ps, 3) and ps.blood_sel == 0 and ps.blood_arm == -1, "with the panel closed a stale tap does nothing")
	ps.show_blood = true
	check(not _tap(ps, 12) and not _tap(ps, -1) and ps.blood_arm == -1, "an index past the last trait (or -1) is not used")
	ps.show_blood = false
	Touch.active = false

func test_a_real_screen_touch_picks_the_cell_under_the_finger() -> void:
	var ps := _play()
	if ps.touch == null or ps.hud == null: Touch.active = false; return
	ps.show_blood = true; ps.blood_sel = 0; ps.blood_arm = -1; ps.breed_focus = ""
	var origin := Vector2(196, 40)      # where the panel sits (HUD coordinates)
	ps.hud.panel_taps.clear()
	for i in Lineage.FOCUS_TRAITS.size():
		var r := Hud.blood_cell_rect(i); r.position += origin
		ps.hud.panel_taps.append({"rect": r, "kind": "blood_cell", "idx": i})
	for want in [1, 6, 10, 0]:
		var c := Hud.blood_cell_rect(want); c.position += origin
		var ev := InputEventScreenTouch.new(); ev.index = 3; ev.position = c.get_center() + ps.hud.position; ev.pressed = true
		ps.touch._input(ev)
		check(ps.blood_sel == want and ps.blood_arm == want, "a touch in the middle of cell %d chooses it (sel %d)" % [want, ps.blood_sel])
	check(ps.breed_focus == "", "four first taps on four cells favoured nothing")
	ps.show_blood = false
	Touch.active = false
