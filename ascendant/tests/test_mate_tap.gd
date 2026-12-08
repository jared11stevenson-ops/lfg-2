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

func test_diplomacy_rows_can_be_tapped_so_all_eight_actions_are_reachable() -> void:
	var ps := _play()
	ps.player_sp = ps.player.sp          # (a test scene starts without a registered player species)
	var cv := _two_civs(ps)
	var mine: Dictionary = cv[0]
	check(Diplomacy.contacts(ps.sim, mine).size() == 1, "the fixture people has one contact")
	check(Diplomacy.ACTIONS.size() == 8, "there are eight diplomacy actions and the pad has only keys 1-5")
	ps.show_diplo = true
	ps.hud.panel_taps = [{"rect": Rect2(100, 100, 600, 22), "kind": "diplo_sel", "idx": 0}]
	for k in 8: ps.hud.panel_taps.append({"rect": Rect2(100, 200 + k * 24, 600, 23), "kind": "diplo_act", "idx": k})
	var used := 0
	for k in 8:
		ps.diplo_msg = ""
		ps.diplo_arm = -1
		ps.player.inv.clear()
		var ok1: bool = ps.touch._panel_tap(Vector2(300, 211 + k * 24))
		var first_msg: String = ps.diplo_msg
		var ok2: bool = ps.touch._panel_tap(Vector2(300, 211 + k * 24))          # the same row again does it
		if ok1 and ok2 and first_msg == "" and ps.diplo_msg != "": used += 1
	check(used == 8, "tapping each of the eight action rows twice performs that action, and once only chooses it (%d of 8)" % used)
	ps.diplo_sel = 3
	check(ps.touch._panel_tap(Vector2(300, 110)) and ps.diplo_sel == 0, "tapping a people's row chooses it")
	check(not ps.touch._panel_tap(Vector2(900, 500)), "a tap outside the rows is not used")
	ps.show_diplo = false
	check(not ps.touch._panel_tap(Vector2(300, 211)), "with the panel closed the rows do nothing")
	Touch.active = false

func test_a_diplomacy_action_needs_a_second_tap_or_ok_and_the_pad_flips_pages() -> void:
	var ps := _play()
	ps.player_sp = ps.player.sp
	var cv := _two_civs(ps)
	var mine: Dictionary = cv[0]
	ps.show_diplo = true
	mine["wealth"] = 100.0
	ps.diplo_page = 0
	check(ps.panel_tap({"kind": "diplo_sel", "idx": 0}) and ps.diplo_page == 1, "tapping a people opens its page of actions")
	check(ps.panel_tap({"kind": "diplo_page", "idx": 0}) and ps.diplo_page == 0, "the Peoples button goes back to the list")
	ps.diplo_page = 1
	var w0 := float(mine["wealth"])
	ps.panel_tap({"kind": "diplo_act", "idx": 3})
	check(ps.diplo_arm == 3 and float(mine["wealth"]) == w0 and ps.diplo_msg == "", "one tap only chooses the action: nothing is spent")
	ps.panel_tap({"kind": "diplo_act", "idx": 4})
	check(ps.diplo_arm == 4 and float(mine["wealth"]) == w0, "tapping a different action moves the choice, still nothing spent")
	check(ps._diplo_key(KEY_ENTER) and ps.diplo_arm == -1 and ps.diplo_msg != "", "OK does the chosen action")
	check(not ps._diplo_key(KEY_ENTER), "OK with nothing chosen is not used")
	ps.diplo_arm = 2
	ps._diplo_key(KEY_DOWN)
	check(ps.diplo_arm == -1, "moving to another people clears the choice")
	ps._diplo_key(KEY_LEFT)
	check(ps.diplo_page == 0, "the pad's < shows the peoples")
	ps._diplo_key(KEY_RIGHT)
	check(ps.diplo_page == 1, "the pad's > shows the actions")
	ps.do_action("diplomacy"); ps.do_action("diplomacy")
	check(ps.diplo_page == 0 and ps.diplo_arm == -1, "opening the panel starts on the peoples with nothing chosen")
	Touch.active = false

func test_the_phone_diplomacy_layout_fits_the_panel_and_every_target_is_thumb_sized() -> void:
	for h in [576.0, 720.0]:
		var panel_h: float = float(h) - 160.0          # the panel is Rect2(.., 60, 760, view height - 160)
		var cells_ok := true; var overlap := false
		for i in 8:
			var r := Hud.diplo_cell_rect(i)
			if r.size.y < 48.0 or r.size.x < 300.0 or r.position.x < 0.0 or r.end.x > 760.0 or r.end.y > panel_h - 40.0: cells_ok = false
			for j in range(i + 1, 8): if r.intersects(Hud.diplo_cell_rect(j)): overlap = true
		check(cells_ok, "%d high: all eight action cells are 48+ tall, inside the panel, with room left for the description and the result line" % int(h))
		check(not overlap, "%d high: no two action cells overlap" % int(h))
		var rows_ok := true
		for i in Hud.DIPLO_ROWS:
			var r2 := Hud.diplo_row_rect(i)
			if r2.size.y < 48.0 or r2.end.y > panel_h - 30.0: rows_ok = false
			if i > 0 and r2.position.y < Hud.diplo_row_rect(i - 1).end.y: rows_ok = false
		check(rows_ok, "%d high: the %d contact rows are 48+ tall, do not overlap and leave the footer free" % [int(h), Hud.DIPLO_ROWS])
		var back := Hud.diplo_back_rect(760.0)
		check(back.size.y >= 48.0 and back.end.x <= 760.0 and back.position.x > 420.0, "%d high: the Peoples button is 48+ tall and clear of the title" % int(h))
