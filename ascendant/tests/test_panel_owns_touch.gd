extends "res://tests/test_case.gd"
## Run 43: a finger on an open panel's page is the panel's, not the walking stick's. Before, on the Oracle, Bloodline, Diplomacy and Help panels a touch that was not on a button started
## the stick if it was on the stick's half of the screen, so a swipe to read walked the animal behind the panel. Off the page (the strips of world beside it) the stick still starts.

const V := Vector2(1152, 576)
const PAGE := Rect2(196, 40, 760, 458)          # the phone panel: x centred, y 40 .. 498 (what Hud._fit gives at this view)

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
	Touch.move = Vector2.ZERO
	return ps

func _down(ps: PlayScene, p: Vector2, idx: int) -> void:
	var ev := InputEventScreenTouch.new(); ev.index = idx; ev.position = p; ev.pressed = true
	ps.touch._input(ev)
func _up(ps: PlayScene, p: Vector2, idx: int) -> void:
	var ev := InputEventScreenTouch.new(); ev.index = idx; ev.position = p; ev.pressed = false
	ps.touch._input(ev)
func _drag(ps: PlayScene, p: Vector2, rel: Vector2, idx: int) -> void:
	var ev := InputEventScreenDrag.new(); ev.index = idx; ev.position = p; ev.relative = rel
	ps.touch._input(ev)

func _close_all(ps: PlayScene) -> void:
	for f in ["show_hall", "show_journal", "show_diplo", "show_blood", "show_people", "show_oracle", "show_help"]: ps.set(f, false)

func test_the_hud_records_the_page_it_draws() -> void:
	var ps := _play()
	if ps.touch == null or ps.hud == null: Touch.active = false; return
	var r: Rect2 = ps.hud._fit(Rect2(V.x * 0.5 - 380, 60, 760, V.y - 160))
	check(ps.hud.panel_area == r and r.size.x == 760.0, "Hud._fit returns the page and remembers it (%s)" % str(ps.hud.panel_area))
	Touch.active = false

func test_a_finger_on_the_page_does_not_start_the_stick_and_one_beside_it_does() -> void:
	var ps := _play()
	if ps.touch == null or ps.hud == null: Touch.active = false; return
	var tc: TouchControls = ps.touch
	ps.hud.position = Vector2.ZERO
	ps.hud.panel_area = PAGE
	for flag in ["show_diplo", "show_blood", "show_oracle", "show_help"]:
		_close_all(ps); ps.set(flag, true)
		var inside := Vector2(300, 300)           # the stick's half (left), on the page
		_down(ps, inside, 5)
		check(tc.stick_id == -1, "%s: a finger on the page starts no stick (stick_id %d)" % [flag, tc.stick_id])
		for k in 6: _drag(ps, inside + Vector2(0, 20 * (k + 1)), Vector2(0, 20), 5)
		check(Touch.move == Vector2.ZERO, "%s: dragging on the page moves the animal nowhere (%s)" % [flag, str(Touch.move)])
		_up(ps, inside + Vector2(0, 120), 5)
		var beside := Vector2(80, 300)            # left of the page: the world shows there
		_down(ps, beside, 6)
		check(tc.stick_id == 6, "%s: a finger beside the page still starts the stick, so the player can run (stick_id %d)" % [flag, tc.stick_id])
		_up(ps, beside, 6)
		check(tc.stick_id == -1, "%s: lifting it ends the stick" % flag)
	_close_all(ps)
	Touch.active = false

func test_no_panel_open_a_touch_where_the_page_was_starts_the_stick() -> void:
	var ps := _play()
	if ps.touch == null or ps.hud == null: Touch.active = false; return
	var tc: TouchControls = ps.touch
	ps.hud.position = Vector2.ZERO
	ps.hud.panel_area = PAGE          # stale: the HUD has not redrawn since the panel closed
	_close_all(ps)
	_down(ps, Vector2(300, 300), 5)
	check(tc.stick_id == 5, "no panel open: the old page rectangle is ignored and the stick starts (stick_id %d)" % tc.stick_id)
	_up(ps, Vector2(300, 300), 5)
	Touch.active = false

func test_a_pad_button_on_the_page_is_still_pressed_and_the_hud_offset_counts() -> void:
	var ps := _play()
	if ps.touch == null or ps.hud == null: Touch.active = false; return
	var tc: TouchControls = ps.touch
	ps.hud.position = Vector2.ZERO
	ps.hud.panel_area = Rect2(0, 0, V.x, V.y)      # a page covering the whole view, pad buttons included
	_close_all(ps); ps.show_oracle = true
	var close := Vector2.ZERO
	for b in tc.btns: if b["id"] == "pk_close": close = b["c"]
	check(close != Vector2.ZERO, "(fixture) the CLOSE button exists at %s" % str(close))
	_down(ps, close, 5)
	check(not ps.show_oracle, "a touch on CLOSE closes the Oracle even over the page")
	_up(ps, close, 5)
	# the HUD's own offset (letterbox / safe area) is subtracted: a page at hud-local (196, 40) with the HUD at x 100 sits at view x 296 .. 1056
	ps.hud.position = Vector2(100, 0); ps.hud.panel_area = PAGE
	_close_all(ps); ps.show_help = true
	_down(ps, Vector2(250, 300), 7)
	check(tc.stick_id == 7, "left of the shifted page: the stick starts (stick_id %d)" % tc.stick_id)
	_up(ps, Vector2(250, 300), 7)
	_down(ps, Vector2(320, 300), 8)
	check(tc.stick_id == -1, "inside the shifted page: no stick (stick_id %d)" % tc.stick_id)
	_up(ps, Vector2(320, 300), 8)
	_close_all(ps)
	ps.hud.position = Vector2.ZERO
	Touch.active = false

func test_swiping_panels_and_the_hall_keep_their_own_touch_rules() -> void:
	var ps := _play()
	if ps.touch == null or ps.hud == null: Touch.active = false; return
	var tc: TouchControls = ps.touch
	ps.hud.position = Vector2.ZERO
	ps.hud.panel_area = PAGE
	_close_all(ps); ps.show_journal = true
	_down(ps, Vector2(300, 300), 5)
	check(tc.swipe_id == 5 and tc.stick_id == -1, "the Journal: the finger swipes (swipe_id %d), no stick" % tc.swipe_id)
	_down(ps, Vector2(320, 320), 6)
	check(tc.stick_id == -1, "a second finger on the Journal's page starts no stick either")
	_up(ps, Vector2(300, 300), 5); _up(ps, Vector2(320, 320), 6)
	_down(ps, Vector2(80, 300), 5)
	check(tc.swipe_id == -1 and tc.stick_id == 5, "the Journal: a finger beside the page runs the stick, it does not swipe (swipe_id %d, stick_id %d)" % [tc.swipe_id, tc.stick_id])
	_up(ps, Vector2(80, 300), 5)
	_close_all(ps); ps.show_people = true
	_down(ps, Vector2(80, 300), 5)
	check(tc.swipe_id == -1 and tc.stick_id == 5, "the People panel: the same beside the page (swipe_id %d, stick_id %d)" % [tc.swipe_id, tc.stick_id])
	_up(ps, Vector2(80, 300), 5)
	_down(ps, Vector2(300, 300), 5)
	check(tc.swipe_id == 5 and tc.stick_id == -1, "the People panel: on the page it swipes")
	_up(ps, Vector2(300, 300), 5)
	ps.hud.panel_area = Rect2()
	_down(ps, Vector2(80, 300), 5)
	check(tc.swipe_id == 5, "page not drawn yet (unknown): a swipe starts anywhere, as in run 37")
	_up(ps, Vector2(80, 300), 5)
	ps.hud.panel_area = PAGE
	_close_all(ps); ps.show_hall = true
	ps.hud.panel_area = Rect2()                 # the Hall does not use Hud._fit: it keeps its own rule (tests/test_hall_swipe.gd)
	var blank := AaaLayer.hall_panel(V).position + Vector2(100, 6)
	_down(ps, blank, 7)
	check(tc.hall_id == 7 and tc.stick_id == -1, "the Hall: its blank page still belongs to the Hall (hall_id %d)" % tc.hall_id)
	_up(ps, blank, 7)
	_close_all(ps)
	Touch.active = false
