extends Node
## Story layer logic check (runs the real flow with dialogue on): godot --path . -- --tool=res://tools/story_logic_test.gd
var main
var fails := 0

func _ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c: fails += 1

func _wait(t: float) -> void:
	await get_tree().create_timer(t, true).timeout

func _end_dialogue(st: Story) -> void:
	var guard = 0
	while st.dialogue.active() and guard < 40:
		st.dialogue._last_tap = -1.0; st.dialogue._tap(); st.dialogue._last_tap = -1.0; st.dialogue._tap()
		guard += 1
		await get_tree().process_frame

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().create_timer(170.0, true).timeout.connect(func(): print("TEST TIMEOUT"); get_tree().quit())
	var st: Story = main.story
	Game.new_profile(); Game.new_character("judge", "Tester", false)
	main.go_refuge(true)
	await _wait(0.5)
	_ok(st.dialogue.active(), "intro dialogue plays on new game")
	_ok(st.seen("intro"), "intro marked seen")
	await _end_dialogue(st)
	_ok(not get_tree().paused and not Game.paused_ui, "dialogue unpauses")
	var c = st.current()
	_ok(c.ch == 0 and c.step == 0, "chapter 1 step 1 at start")
	main.go_run(Game.gen_roads()[0])
	await _wait(0.6)
	_ok(st.current().step == 1, "taking a road completes step 1")
	_ok(not st.hint_done("move"), "move hint pending in first road")
	await _wait(3.5)
	_ok(st.hints.cur == "move", "move hint showing")
	Game.rescue("blacksmith")
	main.show_text("Osric Vane — Blacksmith", "x")
	await _wait(0.3)
	_ok(st.dialogue.active() and st.seen("rescue_blacksmith"), "rescue scene replaces the text card")
	await _end_dialogue(st)
	Game.world._finish(true)
	await _wait(0.5)
	_ok(int(Game.profile.story.extracts) == 1, "extraction counted")
	main.go_refuge()
	await _wait(1.2)
	c = st.current()
	_ok(c.ch == 1 and c.step == 1, "chapter 2 step 2 after first rescue (got %d/%d)" % [c.ch, c.step])
	_ok(st.dialogue.active() and st.seen("ch2_open"), "chapter 2 opener plays at the refuge")
	await _end_dialogue(st)
	await _wait(0.6)
	_ok(st._markers.has("blacksmith"), "! marker over Osric")
	main.open_station("blacksmith")
	await _wait(0.2)
	_ok(st.dialogue.active() and st.seen("unlock_forge"), "talking plays the forge unlock scene")
	await _end_dialogue(st)
	await _wait(0.2)
	_ok(main.panel != null, "station opens after the scene")
	main._close_panel()
	main.open_station("blacksmith"); await _wait(0.1)
	_ok(not st.dialogue.active() and main.panel != null, "second talk goes straight to the station")
	main._close_panel()
	# old save without story -> migrated, fast-forwarded, no hints
	var p = Game.profile
	p.erase("story")
	p.runs = 14; p.deaths = 3
	for sid in ["carpenter", "physician", "occultist"]: if not (sid in p.survivors): p.survivors.append(sid)
	p.buildings["workshop"] = 2; p.bosses = {"antlered_one": 1, "pale_count": 1}; p.seals = ["seal_pines", "seal_crypt"]; p.tier_max = 4
	Game.ch().level = 9
	for i in 12: p.codex.append("x%d" % i)
	st.ensure()
	c = st.current()
	_ok(c.ch == 5 and c.step == 0, "old save fast-forwards to chapter 6 (got %d/%d)" % [c.ch, c.step])
	_ok(st.hint_done("move") and st.hint_done("extract"), "old save skips onboarding")
	_ok(st.seen("ch5_open") and not st.seen("ch6_open"), "earlier openers marked seen, current pending")
	# endgame
	p.seals = ["a", "b", "c", "d", "e"]; p.bosses["tally_keeper"] = 1; p.ended = true; p.cycle = 1
	await _wait(0.6)
	await _end_dialogue(st)
	await _wait(0.6)
	c = st.current()
	_ok(c.ch == 7 and c.step == 1, "endgame reaches chapter 8 step 2 (got %d/%d)" % [c.ch, c.step])
	await _end_dialogue(st)
	main.open_station("quartermaster"); await _wait(0.2)
	_ok(st.dialogue.active() and st.seen("finale"), "Marta plays the finale")
	await _end_dialogue(st); await _wait(0.5)
	await _end_dialogue(st)
	main._close_panel()
	# v1.0: the finale opens chapter IX (the Dawn Road, tested in tools/finale_test.gd); walking it ends the chain
	_ok(st.current().ch == 8 and st.dawn_open(), "finale opens chapter IX: the Dawn Road")
	st.on_dawn_done()
	await _wait(0.6)
	await _end_dialogue(st)
	_ok(st.is_complete() and st.current().get("epilogue", false), "chain complete -> epilogue card")
	print("STORY TEST ", "OK" if fails == 0 else "FAILED %d" % fails)
	get_tree().quit()
