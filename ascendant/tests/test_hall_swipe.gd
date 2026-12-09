extends "res://tests/test_case.gd"
## Run 41: the Hall on a phone. A tap acts when the finger LIFTS on the tab or row it went down on without having moved, and a drag scrolls the list (48 px = one row).
## The reason for both: a swipe that starts on a chosen row used to be a second tap on it and bought a perk / stepped an option.

const V := Vector2(1152, 576)

func _play() -> PlayScene:
	Profile.reset_for_tests("user://test_profile.dat")
	Settings.difficulty = 1; Settings.lefty = false; Settings.touch_scale = 1.0; Settings.touch_opacity = 1.0
	Touch.active = true
	var ps := PlayScene.new(); ps.autoplay_input = false
	tree_root.add_child(ps); ps.start_new(3, "rook", 40)
	if ps.touch == null:
		var tc := TouchControls.new(); tc.play = ps; ps.add_child(tc); ps.touch = tc
	ps.touch.test_view = V; ps.touch._layout()
	Touch.active = true
	ps.show_hall = true
	return ps

func _down(ps: PlayScene, p: Vector2, idx: int = 7) -> void:
	var ev := InputEventScreenTouch.new(); ev.index = idx; ev.position = p; ev.pressed = true
	ps.touch._input(ev)
func _up(ps: PlayScene, p: Vector2, idx: int = 7) -> void:
	var ev := InputEventScreenTouch.new(); ev.index = idx; ev.position = p; ev.pressed = false
	ps.touch._input(ev)
func _drag(ps: PlayScene, p: Vector2, rel: Vector2, idx: int = 7) -> void:
	var ev := InputEventScreenDrag.new(); ev.index = idx; ev.position = p; ev.relative = rel
	ps.touch._input(ev)
func _row(j: int) -> Vector2:
	return AaaLayer.hall_row_rect(V, j).get_center()

func test_scroll_by_moves_the_window_and_keeps_the_choice_inside_it() -> void:
	Touch.active = true
	var h := Hall.new()
	h.tab = 1
	var n := h.rows().size()
	check(n > Hall.visible_rows() + 4, "the Achievements list is longer than the window (%d rows, %d shown)" % [n, Hall.visible_rows()])
	h.scroll_by(3)
	check(h.scroll == 3 and h.sel == 3 and h.armed == -1, "3 rows later: the window starts at 3 and the chosen row (was 0) moved to the nearest one in it (%d, %d)" % [h.scroll, h.sel])
	h.sel = 5; h.armed = 5
	h.scroll_by(1)
	check(h.scroll == 4 and h.sel == 5 and h.armed == 5, "while the chosen row stays in the window it stays chosen, and armed")
	h.scroll_by(-100)
	check(h.scroll == 0 and h.sel == 5 and h.armed == 5, "far back: stops at 0, row 5 is still in the window")
	h.scroll_by(1000)
	var mx := n - Hall.visible_rows()
	check(h.scroll == mx and h.sel == mx, "far forward: stops at the last window (%d) and the choice is its first row (%d)" % [h.scroll, h.sel])
	check(h.armed == -1, "the row that was armed is out of sight, so the arming is cleared")
	var t := Hall.new()
	t.tab = 0
	t.scroll_by(5)
	check(t.scroll == 0 and t.sel == 0, "a list that fits the window does not scroll")
	Touch.active = false

func test_a_tap_acts_when_the_finger_lifts_not_when_it_lands() -> void:
	var ps := _play()
	if ps.touch == null: Touch.active = false; return
	ps.hall.tab = 1; ps.hall.sel = 0; ps.hall.armed = -1
	_down(ps, _row(2))
	check(ps.hall.sel == 0 and ps.hall.armed == -1, "a finger that has only landed on a row has chosen nothing yet")
	_up(ps, _row(2))
	check(ps.hall.sel == 2 and ps.hall.armed == 2, "lifting it on the same row chooses it")
	_down(ps, AaaLayer.hall_tab_rect(V, 4).get_center())
	check(ps.hall.tab == 1, "a finger on a tab has not switched it yet")
	_up(ps, AaaLayer.hall_tab_rect(V, 4).get_center())
	check(ps.hall.tab == 4, "lifting it on the tab switches")
	ps.show_hall = false
	Touch.active = false

func test_a_swipe_that_starts_on_a_chosen_perk_does_not_buy_it() -> void:
	var ps := _play()
	if ps.touch == null: Touch.active = false; return
	Profile.reset_for_tests("user://test_profile.dat")          # (starting the play scene left marks and a perk in the shared profile)
	Profile.add_marks(500)
	var perk := str(Meta.PERKS[0]["id"])
	check(not Meta.owned(perk), "the first perk is not owned yet")
	ps.hall.tab = 2; ps.hall.sel = 0; ps.hall.armed = -1
	_down(ps, _row(0)); _up(ps, _row(0))
	check(ps.hall.armed == 0 and not Meta.owned(perk), "one tap chooses the perk")
	var marks := Profile.marks()
	_down(ps, _row(0))
	var p := _row(0)
	for k in 5: p.y += 16.0; _drag(ps, p, Vector2(0, 16))
	_up(ps, p)
	check(not Meta.owned(perk) and Profile.marks() == marks, "a swipe that started on it bought nothing and spent no marks")
	_down(ps, _row(0))          # and a swipe that comes back to the same row before the finger lifts is still not a tap
	var q := _row(0)
	for k in 4: q.y += 8.0; _drag(ps, q, Vector2(0, 8))
	for k in 4: q.y -= 8.0; _drag(ps, q, Vector2(0, -8))
	_up(ps, q)
	check(not Meta.owned(perk) and Profile.marks() == marks and ps.hall.armed == 0, "a there-and-back swipe ending on the same row bought nothing either, the row is still only chosen")
	_down(ps, _row(0)); _up(ps, _row(0))
	check(Meta.owned(perk) or ps.hall.armed != 0, "while two plain taps still do it (armed %d, owned %s)" % [ps.hall.armed, str(Meta.owned(perk))])
	ps.show_hall = false
	Touch.active = false

func test_dragging_scrolls_the_list_by_rows_and_the_finger_wobble_is_still_a_tap() -> void:
	var ps := _play()
	if ps.touch == null: Touch.active = false; return
	ps.hall.tab = 1; ps.hall.sel = 0; ps.hall.armed = -1; ps.hall.scroll = 0
	var p := _row(4)
	_down(ps, p)
	for k in 9: p.y -= 16.0; _drag(ps, p, Vector2(0, -16))          # 144 px up = 3 rows later
	check(ps.hall.scroll == 3, "dragging up 144 px: the list moves 3 rows (%d)" % ps.hall.scroll)
	for k in 6: p.y += 16.0; _drag(ps, p, Vector2(0, 16))           # 96 px down = 2 rows back
	check(ps.hall.scroll == 1, "dragging down 96 px: 2 rows back (%d)" % ps.hall.scroll)
	var sel_after := ps.hall.sel
	_up(ps, p)
	check(ps.hall.sel == sel_after and ps.hall.armed == -1, "lifting after a swipe chose nothing (sel %d, armed %d)" % [ps.hall.sel, ps.hall.armed])
	ps.hall.scroll = 0; ps.hall.sel = 0; ps.hall.armed = -1
	_down(ps, _row(3)); _drag(ps, _row(3) + Vector2(0, 5), Vector2(0, 5)); _drag(ps, _row(3) + Vector2(2, 8), Vector2(2, 3)); _up(ps, _row(3) + Vector2(2, 8))
	check(ps.hall.scroll == 0 and ps.hall.sel == 3 and ps.hall.armed == 3, "a few pixels of wobble is still a tap on the row")
	ps.show_hall = false
	Touch.active = false

func test_a_finger_that_ends_on_another_row_taps_nothing_and_the_stick_stays_out_of_the_panel() -> void:
	var ps := _play()
	if ps.touch == null: Touch.active = false; return
	ps.hall.tab = 1; ps.hall.sel = 0; ps.hall.armed = -1
	var edge := AaaLayer.hall_row_rect(V, 1).end.y - 2.0
	var x := _row(1).x
	_down(ps, Vector2(x, edge)); _drag(ps, Vector2(x, edge + 6.0), Vector2(0, 6)); _up(ps, Vector2(x, edge + 6.0))
	check(ps.hall.sel == 0 and ps.hall.armed == -1, "down on one row and up on the next (a 6 px slide) taps neither")
	var blank := AaaLayer.hall_panel(V).position + Vector2(100, 6)          # inside the panel, above the tabs, left of the screen's middle
	check(AaaLayer.hall_panel(V).has_point(blank) and blank.x < V.x * 0.5 and ps.touch._hall_target(blank)["kind"] == "none", "(the blank point is on the panel but on no tab or row)")
	_down(ps, blank, 8)
	check(ps.touch.stick_id == -1 and ps.touch.hall_id == 8, "a finger on the panel's blank part belongs to the Hall, not to the walking stick")
	_up(ps, blank, 8)
	check(ps.touch.hall_id == -1, "and lifting it frees the Hall touch")
	_down(ps, Vector2(20, 300), 9)
	check(ps.touch.hall_id == -1 and ps.touch.stick_id == 9, "a finger off the panel starts the stick as before")
	_up(ps, Vector2(20, 300), 9)
	_down(ps, _row(2), 4)
	ps.show_hall = false
	_up(ps, _row(2), 4)
	check(ps.touch.hall_id == -1 and ps.hall.armed == -1, "closing the Hall under a finger leaves no touch behind and taps nothing (hall_id %d, armed %d, stick %d)" % [ps.touch.hall_id, ps.hall.armed, ps.touch.stick_id])
	Touch.active = false
