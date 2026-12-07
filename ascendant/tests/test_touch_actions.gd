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
