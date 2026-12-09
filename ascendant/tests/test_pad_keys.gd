extends "res://tests/test_case.gd"
## Run 38: the panel pad shows only the buttons the open panel answers. The list (TouchControls.PAD_KEYS) is checked here against the real key handlers, so a button is hidden only where its key does nothing in that panel (such a key used to fall through to the game: 1 / 2 / 3 picked a doctrine).

const CODES := {"pk_left": KEY_LEFT, "pk_right": KEY_RIGHT, "pk_up": KEY_UP, "pk_down": KEY_DOWN, "pk_1": KEY_1, "pk_2": KEY_2, "pk_3": KEY_3, "pk_4": KEY_4, "pk_5": KEY_5, "pk_tab": KEY_TAB, "pk_enter": KEY_ENTER}
const PANELS := ["hall", "journal", "diplomacy", "bloodline", "people", "oracle", "help"]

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
	ps.player_sp = ps.player.sp
	return ps

func _two_civs(ps: PlayScene) -> Array:
	var base := {"sp": ps.player.sp, "bp": ps.player.bp, "home": 0, "regions": [0], "founded": 1, "collapsed": -1, "caps": {}, "g": ps.player.genome, "know": {}, "structures": [], "bp_pts": 0.0, "pop": 50.0,
		"culture": {}, "rel": {}, "famine_t": 0, "leader": "Kator", "leader_born": 0, "law": "", "heirlooms": [], "state": "tribe", "era": 1, "xp": 100.0, "ambition": "economic", "path": "thermal",
		"wealth": 500.0, "vassal_of": -1, "dominion": 0.0, "unrest": 0.0, "allies": [], "domestic": {}, "society": "vole", "doctrines": [], "offer": [], "memes": [], "wonders": []}
	var mine := base.duplicate(true); mine["id"] = ps.sim.civs.size(); mine["name"] = "Test Hold"
	ps.sim.civs.append(mine)
	var other_sp := 0
	for i in ps.sim.species.size():
		if i != ps.player.sp and ps.sim.species[i]["extinct"] < 0: other_sp = i; break
	var rival := base.duplicate(true); rival["id"] = ps.sim.civs.size(); rival["name"] = "Rival Hold"; rival["sp"] = other_sp
	ps.sim.civs.append(rival)
	mine["rel"] = {rival["id"]: 0.4}; rival["rel"] = {mine["id"]: 0.4}
	return [mine, rival]

func _says(ids: Array, panel: String, handler: Callable, what: String) -> void:
	for id in CODES:
		var used: bool = handler.call(CODES[id])
		var shown := TouchControls.pad_shows(panel, id)
		check(used == shown, "%s: %s is %s by the handler and %s on the pad" % [what, id, "used" if used else "ignored", "shown" if shown else "hidden"])

func test_journal_people_and_bloodline_pads_match_their_handlers() -> void:
	var ps := _play()
	if ps.touch == null: Touch.active = false; return
	ps.show_journal = true
	_says([], "journal", ps._journal_key, "journal")
	ps.show_journal = false; ps.show_people = true; ps.people_max = 400
	_says([], "people", ps._people_key, "people")
	ps.show_people = false; ps.show_blood = true
	for id in CODES:          # Enter favours the chosen trait, Up / Down choose one
		var used: bool = ps._blood_key(CODES[id])
		check(used == TouchControls.pad_shows("bloodline", id), "bloodline: %s is %s by the handler and %s on the pad" % [id, "used" if used else "ignored", "shown" if TouchControls.pad_shows("bloodline", id) else "hidden"])
	ps.show_blood = false
	Touch.active = false

func test_hall_diplomacy_help_and_oracle_pads_match_their_handlers() -> void:
	var ps := _play()
	if ps.touch == null: Touch.active = false; return
	var h := Hall.new()
	for id in CODES:
		if id == "pk_enter": continue          # Enter is answered by PlayScene (Hall.activate), not by Hall.key
		var used := h.key(CODES[id])
		check(used == TouchControls.pad_shows("hall", id), "hall: %s is %s by the handler and %s on the pad" % [id, "used" if used else "ignored", "shown" if TouchControls.pad_shows("hall", id) else "hidden"])
	check(TouchControls.pad_shows("hall", "pk_enter"), "hall: OK is shown (it buys / steps the chosen row)")
	var cv := _two_civs(ps)
	ps.show_diplo = true; ps.diplo_arm = -1
	for id in CODES:
		if id == "pk_enter": continue
		var used: bool = ps._diplo_key(CODES[id])
		check(used == TouchControls.pad_shows("diplomacy", id), "diplomacy: %s is %s by the handler and %s on the pad" % [id, "used" if used else "ignored", "shown" if TouchControls.pad_shows("diplomacy", id) else "hidden"])
	ps.diplo_arm = 2
	check(ps._diplo_key(KEY_ENTER) and TouchControls.pad_shows("diplomacy", "pk_enter"), "diplomacy: OK does the action that was tapped once, and it is shown")
	ps.show_diplo = false
	ps.show_help = true; ps.help_page = 0
	var ev := InputEventKey.new(); ev.keycode = KEY_TAB; ev.pressed = true
	ps._unhandled_key_input(ev)
	check(ps.help_page == 1 and TouchControls.pad_shows("help", "pk_tab"), "help: TAB flips the page and is shown")
	for id in ["pk_left", "pk_right", "pk_up", "pk_down", "pk_1", "pk_2", "pk_3", "pk_4", "pk_5", "pk_enter"]:
		check(not TouchControls.pad_shows("help", id), "help: %s is hidden" % id)
	ps.show_help = false
	for id in CODES: check(not TouchControls.pad_shows("oracle", id), "oracle: %s is hidden (the panel answers no key)" % id)
	check(cv.size() == 2, "(fixture)")
	Touch.active = false

func test_close_is_always_there_and_an_unknown_panel_shows_everything() -> void:
	for panel in PANELS: check(TouchControls.pad_shows(panel, "pk_close"), "%s: CLOSE is shown" % panel)
	for id in CODES: check(TouchControls.pad_shows("some_future_panel", id), "an unknown panel shows %s" % id)

func test_the_buttons_follow_the_table_and_a_hidden_one_cannot_be_hit() -> void:
	var ps := _play()
	if ps.touch == null: Touch.active = false; return
	var tc: TouchControls = ps.touch
	var flags := {"hall": "show_hall", "journal": "show_journal", "diplomacy": "show_diplo", "bloodline": "show_blood", "people": "show_people", "oracle": "show_oracle", "help": "show_help"}
	_two_civs(ps)          # run 42: Diplomacy shows its keys only with somebody to speak to, People only when its text is taller than the screen
	ps.people_max = 400
	for b in tc.btns:
		if str(b["id"]).begins_with("pk_"): check(not tc._visible_btn(b), "no panel open: %s is not shown" % b["id"])
	for panel in PANELS:
		ps.set(flags[panel], true)
		check(ps.open_panel_id() == panel, "%s is the open panel" % panel)
		var shown := 0
		for i in tc.btns.size():
			var b: Dictionary = tc.btns[i]
			var id := str(b["id"])
			if not id.begins_with("pk_"): continue
			var want := TouchControls.pad_shows(panel, id)
			check(tc._visible_btn(b) == want, "%s: %s visible == %s" % [panel, id, str(want)])
			if want: shown += 1
			check((tc._hit(b["c"]) == i) == want, "%s: a touch on the %s button %s" % [panel, id, "hits it" if want else "hits nothing"])
		check(shown >= 1 and shown == PAD_COUNT_CHECK[panel], "%s: %d pad buttons shown" % [panel, shown])
		ps.set(flags[panel], false)
	Touch.active = false

const PAD_COUNT_CHECK := {"hall": 7, "journal": 5, "diplomacy": 11, "bloodline": 4, "people": 3, "oracle": 1, "help": 2}

## Run 42: a panel with nothing to act on shows only CLOSE (before: Diplomacy with no people showed ten buttons that did nothing, People with text that fits showed UP / DOWN).
func _visible_pk(tc: TouchControls) -> Array:
	var out: Array = []
	for b in tc.btns:
		if str(b["id"]).begins_with("pk_") and tc._visible_btn(b): out.append(str(b["id"]))
	return out

func test_diplomacy_with_nobody_to_speak_to_shows_only_close() -> void:
	var ps := _play()
	if ps.touch == null: Touch.active = false; return
	var tc: TouchControls = ps.touch
	check(tc._pad_panel() == "", "no panel open: no pad key")
	ps.sim.civs.clear()
	ps.show_diplo = true
	check(tc._pad_panel() == "diplomacy_none", "no people of your own: the pad key is diplomacy_none (%s)" % tc._pad_panel())
	check(_visible_pk(tc) == ["pk_close"], "no people: only CLOSE is on the pad (%s)" % str(_visible_pk(tc)))
	for id in CODES: check(not ps._diplo_key(CODES[id]), "no people: the real handler ignores %s, so hiding it loses nothing" % id)
	var cv := _two_civs(ps)
	check(tc._pad_panel() == "diplomacy", "a people with a neighbour: the whole diplomacy pad (%s)" % tc._pad_panel())
	check(_visible_pk(tc).size() == 11, "a neighbour met: %d pad buttons" % _visible_pk(tc).size())
	cv[1]["collapsed"] = 5
	check(tc._pad_panel() == "diplomacy_none" and _visible_pk(tc) == ["pk_close"], "the only neighbour has collapsed: only CLOSE again (%s)" % str(_visible_pk(tc)))
	var before := {"sel": ps.diplo_sel, "arm": ps.diplo_arm, "wealth": float(cv[0]["wealth"]), "n": ps.chronicle.size()}
	for id in CODES: ps._diplo_key(CODES[id])
	check(ps.diplo_arm == -1 and float(cv[0]["wealth"]) == before["wealth"] and ps.chronicle.size() == before["n"], "no neighbour: the keys the pad no longer shows changed nothing (arm %d, wealth %.0f, chronicle %d)" % [ps.diplo_arm, float(cv[0]["wealth"]), ps.chronicle.size()])
	cv[1]["collapsed"] = -1
	check(tc._pad_panel() == "diplomacy" and _visible_pk(tc).size() == 11, "a neighbour appears while the panel is open: the buttons come back")
	var up := -1
	for i in tc.btns.size(): if tc.btns[i]["id"] == "pk_4": up = i
	cv[1]["collapsed"] = 5
	check(up >= 0 and tc._hit(tc.btns[up]["c"]) == -1, "a hidden number button cannot be hit")
	ps.show_diplo = false
	Touch.active = false

func test_people_panel_that_fits_shows_only_close() -> void:
	var ps := _play()
	if ps.touch == null: Touch.active = false; return
	var tc: TouchControls = ps.touch
	ps.show_people = true; ps.people_max = 0
	check(tc._pad_panel() == "people_fits", "text that fits: the pad key is people_fits (%s)" % tc._pad_panel())
	check(_visible_pk(tc) == ["pk_close"], "text that fits: only CLOSE (%s)" % str(_visible_pk(tc)))
	var down := -1
	for i in tc.btns.size(): if tc.btns[i]["id"] == "pk_down": down = i
	check(down >= 0 and tc._hit(tc.btns[down]["c"]) == -1, "the hidden DOWN button is not hit")
	ps.people_scroll = 0
	check(ps._people_key(KEY_DOWN) and ps.people_scroll == 0, "(the key itself would only have scrolled by nothing)")
	ps.people_max = 400
	check(tc._pad_panel() == "people" and _visible_pk(tc).size() == 3, "taller text: UP, DOWN and CLOSE (%s)" % str(_visible_pk(tc)))
	ps.show_people = false
	Touch.active = false
