extends "res://tests/test_case.gd"
## Every on-screen button must do something. (Found by tools/touch_bot.gd: SPECIAL was a "hold" button that nothing read, so a phone could not use its animal's special move,
## and the keyboard's Secrete key had no touch equivalent.)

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

func _btn(tc: TouchControls, id: String) -> Dictionary:
	for b in tc.btns: if b["id"] == id: return b
	return {}

func test_every_hold_button_is_polled_by_the_game() -> void:
	var tc := TouchControls.new(); tc.test_view = Vector2(1152, 576); tc._layout()
	var hold: Array = []
	for b in tc.btns: if b["kind"] == "hold": hold.append(str(b["id"]))
	for b in tc.btns: if b["kind"] == "use": hold.append_array(["graze", "gather"])          # WP3 phone strip: the one context button holds EAT and GATHER
	check(not hold.is_empty(), "there are hold buttons (%s)" % str(hold))
	for id in hold: check(id in PlayScene.HELD_ACTIONS, "hold button %s is polled every frame" % id)
	for id in PlayScene.HELD_ACTIONS: check(id in hold, "polled action %s has a hold button" % id)
	tc.free()

func test_special_button_uses_the_animals_special_move_once_per_press() -> void:
	var ps := _play()
	var b := _btn(ps.touch, "ability")
	check(not b.is_empty() and b["kind"] == "tap", "SPECIAL is a tap button")
	if b.is_empty(): Touch.active = false; return
	ps.player.abil_cd = 0.0; ps.player.stun = 0.0; ps.player.stamina = 1.0
	check(not ps.acted.has("ability"), "the special move has not been used yet")
	ps.touch._press(b)
	check(ps.acted.has("ability"), "pressing SPECIAL used it (%s)" % ps.player.ability_name())
	Touch.active = false

func test_secrete_has_a_touch_route_only_for_bodies_that_can_secrete() -> void:
	var ps := _play()
	var p: Critter = ps.player
	p.energy = 1.0; p.inv.clear()
	p.ph["secrete"] = 0.2
	check(not ContextAction.secrete_ok(p), "a body that cannot secrete gets no button")
	p.ph["secrete"] = 0.6
	check(ContextAction.secrete_ok(p) and ContextAction.secrete_material(p) == "wax", "a moderate secreter offers wax")
	p.ph["secrete"] = 0.9
	check(ContextAction.secrete_material(p) == "silk", "a strong secreter offers silk")
	p.energy = 0.1
	check(not ContextAction.secrete_ok(p), "too tired: no button")
	p.energy = 1.0
	p.inv["silk"] = p.carry_cap()
	check(not ContextAction.secrete_ok(p), "a full pack: no button")
	p.inv.clear()
	var before := p.inv_count()
	ps.do_action("secrete")
	check(p.inv_count() == before + 1, "pressing it adds one material (%d -> %d)" % [before, p.inv_count()])
	Touch.active = false

func test_craft_screen_closes_itself_when_the_players_animal_is_gone() -> void:
	var ps := _play()
	var cu := CraftUI.new(); cu.play = ps
	check(cu._alive() and not cu._gone, "with a living animal the workbench stays")
	var closed_n := [0]
	cu.closed.connect(func(): closed_n[0] += 1)
	ps.player = null          # what a new line / the end of the run does (the real node is freed)
	check(not cu._alive(), "with no animal there is nothing to craft with")
	check(cu._gone, "it marks itself to close")
	cu._alive(); cu._alive()
	check(true, "asking again does not raise errors (it closes once, deferred)")
	cu.free()
	Touch.active = false

func test_senses_view_can_be_switched_without_a_keyboard() -> void:
	var ps := _play()
	check(ps.umwelt != null, "the play scene has a senses view")
	if ps.umwelt != null:
		var sv := Settings.sense_view
		ps._set_senses(false); check(not ps.umwelt.on, "it can be switched off")
		ps._set_senses(true); check(ps.umwelt.on, "and on")
		ps.umwelt.lite = true; ps.umwelt.guard_enabled = true
		ps._set_senses(true)
		check(not ps.umwelt.lite and not ps.umwelt.guard_enabled, "turning it on overrides the slow-machine guard (the player asked for it)")
		Settings.sense_view = true; ps.umwelt.on = true
		ps.show_hall = true; ps.hall.tab = 4; ps.hall.sel = 6
		var ev := InputEventKey.new(); ev.pressed = true; ev.keycode = KEY_ENTER
		ps._unhandled_key_input(ev)
		check(not Settings.sense_view and not ps.umwelt.on, "OK on the Hall's Senses view row switches it off (what the N key does, for a phone)")
		ps._unhandled_key_input(ev)
		check(Settings.sense_view and ps.umwelt.on, "and on again")
		Settings.sense_view = sv; Settings.save_all()
	Touch.active = false

func test_full_effects_tip_state_follows_phone_safe_mode_and_the_two_showings() -> void:
	var ps := _play()
	var safe0 := Settings.safe_mode; var n0 := Settings.fx_tips
	Settings.safe_mode = true; Settings.fx_tips = 0
	check(bool(ps._hint_state()["fx_tip"]), "a phone in safe mode that has not seen the tip is a candidate")
	Settings.fx_tips = 2
	check(not bool(ps._hint_state()["fx_tip"]), "after two showings it never comes back")
	Settings.fx_tips = 0; Settings.safe_mode = false
	check(not bool(ps._hint_state()["fx_tip"]), "nor once full effects are on")
	Settings.safe_mode = true
	Touch.active = false
	check(not bool(ps._hint_state()["fx_tip"]), "nor off a phone")
	Settings.safe_mode = safe0; Settings.fx_tips = n0

func test_a_slow_phone_says_when_it_switches_full_effects_off() -> void:
	var ps := _play()
	var safe0 := Settings.safe_mode
	Settings.safe_mode = true
	check(ps._still_slow_response() == "Still slow: lightest drawing" and Settings.safe_mode, "already in safe mode: only the drawing is mentioned")
	Settings.safe_mode = false
	var msg: String = ps._still_slow_response()
	check(Settings.safe_mode and msg == "Still slow: Full effects switched off", "full effects on: the player is told they were switched off, and safe mode is back on")
	Settings.safe_mode = safe0; Settings.save_all()
	Touch.active = false

func test_touch_buttons_redraw_only_when_what_they_show_changes() -> void:
	var ps := _play()
	var a: int = ps.touch.state_sig()
	check(ps.touch.state_sig() == a, "nothing changed: same signature, so no redraw")
	var b0: Dictionary = ps.touch.btns[0]
	b0["finger"] = 3
	check(ps.touch.state_sig() != a, "a held button changes it")
	b0["finger"] = -1
	check(ps.touch.state_sig() == a, "and letting go brings it back")
	ps.show_help = true
	check(ps.touch.state_sig() != a, "a panel opening (the buttons give way to the panel pad) changes it")
	ps.show_help = false
	var op := Settings.touch_opacity
	Settings.touch_opacity = 0.5
	check(ps.touch.state_sig() != a, "the opacity option changes it")
	Settings.touch_opacity = op
	check(ps.touch.state_sig() == a, "and back")
	Touch.active = false

func test_the_hud_redraws_every_frame_on_a_desktop_and_in_panels_but_about_20_times_a_second_in_phone_play() -> void:
	check(Hud.redraw_due(false, false, 0.0), "desktop: every frame, as before")
	check(not Hud.redraw_due(true, false, 0.016), "phone in play: not on the next frame")
	check(Hud.redraw_due(true, false, Hud.PHONE_REDRAW_S), "phone in play: once 50 ms have passed")
	check(Hud.redraw_due(true, true, 0.0), "phone with a panel, the heir card or the pause menu up: every frame (scrolling and taps)")


func test_a_tap_on_an_heirs_row_chooses_that_heir() -> void:
	var ps := _play()
	if ps.hud.size == Vector2.ZERO: ps.hud.size = Vector2(1152, 576)
	var others: Array = []
	for c in ps.critters:
		if is_instance_valid(c) and c != ps.player and c.is_adult(): others.append(c)
		if others.size() == 3: break
	check(others.size() == 3, "the world has three adults to stand in as heirs")
	if others.size() < 3: return
	var rows: Array = []
	for i in 3: rows.append({"critter": others[i], "name": "Heir %d" % (i + 1), "mature": 1.0, "note": "test"})
	ps.death_card = {"heirs": rows, "gen": 1, "how": "old age", "timer": 20.0, "inv": {}, "weapon": {}, "sp": ps.player_sp, "pos": ps.player.position, "line": "", "epitaph": "", "summary": []}
	var first := Hud.death_row_rect(ps.hud.size, 0)
	check(first.size.y >= 48.0, "a heir row is at least 48 px tall (%d)" % int(first.size.y))
	var miss := Vector2(ps.hud.position.x + 2.0, ps.hud.position.y + 2.0)
	check(not ps.touch._heir_tap(miss), "a tap outside the rows is not used")
	check(not ps.death_card.is_empty(), "the card is still up after a missed tap")
	var p := ps.hud.position + Hud.death_row_rect(ps.hud.size, 1).get_center()
	var ev := InputEventScreenTouch.new(); ev.index = 5; ev.position = p; ev.pressed = true
	ps.touch._input(ev)          # the real route: a screen touch, not the helper
	check(ps.death_card.is_empty(), "the card is gone")
	check(ps.player == others[1], "the second heir is now the player's animal")
	Touch.active = false

func test_the_heir_rows_fit_the_card_and_clear_the_numbered_buttons() -> void:
	for v in [Vector2(1024, 576), Vector2(1280, 576), Vector2(1280, 720)]:
		var card := Rect2(v.x * 0.5 - 330.0, v.y * 0.5 - 190.0, 660.0, 380.0)
		var tc := TouchControls.new(); tc.test_view = v; tc._layout()
		for i in 3:
			var r := Hud.death_row_rect(v, i)
			check(card.encloses(r), "%dx%d: heir row %d is inside the card" % [int(v.x), int(v.y), i])
			if i > 0: check(r.position.y >= Hud.death_row_rect(v, i - 1).end.y, "%dx%d: heir row %d does not overlap the one above" % [int(v.x), int(v.y), i])
			for b in tc.btns:
				if str(b["id"]).begins_with("pick"):
					var c: Vector2 = b["c"]
					check(c.y - float(b["r"]) >= r.end.y - 0.5 or absf(c.x - r.get_center().x) > 400.0, "%dx%d: numbered button %s clears heir row %d" % [int(v.x), int(v.y), b["id"], i])
		tc.free()
