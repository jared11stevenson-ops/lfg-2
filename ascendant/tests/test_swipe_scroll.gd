extends "res://tests/test_case.gd"
## Run 37: a finger dragged up or down on the open Journal or People panel scrolls it like a phone list (the content follows the finger), and does not start the walking stick.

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

func _down(ps: PlayScene, idx: int, p: Vector2) -> void:
	var ev := InputEventScreenTouch.new(); ev.index = idx; ev.position = p; ev.pressed = true
	ps.touch._input(ev)
func _up(ps: PlayScene, idx: int, p: Vector2) -> void:
	var ev := InputEventScreenTouch.new(); ev.index = idx; ev.position = p; ev.pressed = false
	ps.touch._input(ev)
func _drag(ps: PlayScene, idx: int, p: Vector2, rel: Vector2) -> void:
	var ev := InputEventScreenDrag.new(); ev.index = idx; ev.position = p; ev.relative = rel
	ps.touch._input(ev)

func test_dragging_down_on_the_journal_shows_earlier_entries_and_up_goes_back() -> void:
	var ps := _play()
	if ps.touch == null: Touch.active = false; return
	ps.show_journal = true; ps.journal_scroll = 0
	var p := Vector2(300, 200)      # on the panel, left half of the screen (where the walking stick would start), clear of every button
	_down(ps, 5, p)
	check(ps.touch.stick_id == -1, "a touch on the Journal does not start the walking stick")
	check(ps.touch.swipe_id == 5, "it starts a swipe instead")
	for k in 6: p.y += 14.0; _drag(ps, 5, p, Vector2(0, 14))
	check(ps.journal_scroll == 3, "84 px down = 3 steps of 28 px: three entries earlier (%d)" % ps.journal_scroll)
	for k in 3: p.y -= 14.0; _drag(ps, 5, p, Vector2(0, -14))
	check(ps.journal_scroll == 2, "42 px back up = one step (28 px) back towards the newest: 3 -> 2 (%d), the other 14 px are kept" % ps.journal_scroll)
	for k in 10: p.y -= 14.0; _drag(ps, 5, p, Vector2(0, -14))
	check(ps.journal_scroll == 0, "dragging up past the newest entry stops at 0 (%d)" % ps.journal_scroll)
	check(Touch.move == Vector2.ZERO, "the character never moved")
	_up(ps, 5, p)
	check(ps.touch.swipe_id == -1, "lifting the finger ends the swipe")
	ps.show_journal = false
	Touch.active = false

func test_small_jitter_and_a_plain_tap_do_not_scroll() -> void:
	var ps := _play()
	if ps.touch == null: Touch.active = false; return
	ps.show_journal = true; ps.journal_scroll = 4
	_down(ps, 5, Vector2(300, 200))
	_drag(ps, 5, Vector2(300, 210), Vector2(0, 10))
	_drag(ps, 5, Vector2(300, 205), Vector2(0, -5))
	_drag(ps, 5, Vector2(302, 212), Vector2(2, 7))
	check(ps.journal_scroll == 4, "12 px of finger wobble moves nothing (%d)" % ps.journal_scroll)
	_up(ps, 5, Vector2(300, 212))
	_down(ps, 6, Vector2(300, 200)); _up(ps, 6, Vector2(300, 200))
	check(ps.journal_scroll == 4, "a plain tap on the list moves nothing")
	ps.show_journal = false
	Touch.active = false

func test_the_leftover_distance_is_kept_between_moves() -> void:
	var ps := _play()
	if ps.touch == null: Touch.active = false; return
	ps.show_journal = true; ps.journal_scroll = 0
	_down(ps, 5, Vector2(300, 200))
	for k in 10: _drag(ps, 5, Vector2(300, 200 + k * 10), Vector2(0, 10))     # ten small moves = 100 px
	check(ps.journal_scroll == 3, "100 px in ten small moves = 3 steps (%d), not 0" % ps.journal_scroll)
	_up(ps, 5, Vector2(300, 300))
	ps.show_journal = false
	Touch.active = false

func test_the_people_panel_scrolls_by_its_own_40_px_and_stays_inside_its_range() -> void:
	var ps := _play()
	if ps.touch == null: Touch.active = false; return
	ps.show_people = true; ps.people_max = 300; ps.people_scroll = 200
	_down(ps, 5, Vector2(300, 200))
	_drag(ps, 5, Vector2(300, 280), Vector2(0, 80))
	check(ps.people_scroll == 120, "dragging down 80 px moves the page down 80 px: 200 -> 120 (%d)" % ps.people_scroll)
	_drag(ps, 5, Vector2(300, 80), Vector2(0, -200))
	check(ps.people_scroll == 300, "dragging up a long way stops at the bottom (%d of 300)" % ps.people_scroll)
	_drag(ps, 5, Vector2(300, 480), Vector2(0, 400))
	check(ps.people_scroll == 0, "and down a long way stops at the top (%d)" % ps.people_scroll)
	_up(ps, 5, Vector2(300, 480))
	ps.show_people = false
	Touch.active = false

func test_other_screens_keep_the_walking_stick_and_nothing_else_swipes() -> void:
	var ps := _play()
	if ps.touch == null: Touch.active = false; return
	_down(ps, 5, Vector2(300, 300))          # no panel: the stick starts as before
	check(ps.touch.stick_id == 5 and ps.touch.swipe_id == -1, "with no panel open a touch on the left half starts the stick")
	_up(ps, 5, Vector2(300, 300))
	ps.show_oracle = true
	_down(ps, 6, Vector2(300, 300))
	check(ps.touch.swipe_id == -1, "the Oracle does not swipe (it has no list to scroll)")
	_up(ps, 6, Vector2(300, 300))
	ps.show_oracle = false
	ps.show_journal = true; ps.journal_scroll = 0
	ps.death_card = {"heirs": []}
	_down(ps, 7, Vector2(300, 300))
	check(ps.touch.swipe_id == -1, "with the heir card up the Journal does not swipe")
	_up(ps, 7, Vector2(300, 300))
	ps.death_card = {}
	ps.show_journal = false
	check(not ps.panel_scroll(3), "panel_scroll with no list open is not used")
	Touch.active = false
