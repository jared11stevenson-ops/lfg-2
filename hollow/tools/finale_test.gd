extends Node
## v1.0 finale check: from a save at the finale, Marta's talk opens chapter IX, the gate behind the milepost
## starts the Dawn Road, the bot walks it (every survivor speaks, the Watchers kneel or turn away, the fog
## lifts), the ending plays, the credits finish, the profile is marked and comes home at dawn, the epilogue
## card shows, saves round-trip, cycles still start, and the credits replay on their own.
##   godot --headless --path . -- --tool=res://tools/finale_test.gd
var main
var fails := 0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c: fails += 1

func _wait(t: float) -> void:
	await get_tree().create_timer(t, true).timeout

func _end_dialogue(st: Story) -> void:
	var guard = 0
	while st.dialogue.active() and guard < 60:
		st.dialogue._last_tap = -1.0; st.dialogue._tap(); st.dialogue._last_tap = -1.0; st.dialogue._tap()
		guard += 1
		await get_tree().process_frame

func _finale_profile() -> void:
	Game.new_profile(); Game.new_character("judge", "Finale", false)
	var p = Game.profile
	for sid in Data.survivors:
		if not (sid in p.survivors): p.survivors.append(sid)
	p.seals = ["seal_pines", "seal_crypt", "seal_flesh", "seal_site", "seal_barrow"]
	p.bosses = {"antlered_one": 1, "pale_count": 1, "tally_keeper": 1}
	p.ended = true; p.cycle = 1; p.intro_seen = true; p.tier_max = 6; p.runs = 30; p.deaths = 4
	Game.ch().level = 20
	var seen: Array = ["intro"]
	for k in main.story.data.scenes:
		if not (k in ["finale", "ch9_open", "dawn_home"]): seen.append(k)
	p.story = {"v": 1, "ch": 7, "step": 1, "seen": seen, "hints": main.story.data.hints.keys(), "walked": ["pines", "parish"],
		"tiers": {}, "extracts": 26, "known": p.survivors.duplicate()}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().create_timer(420.0, true).timeout.connect(func(): print("TEST TIMEOUT"); print("FINALE TEST FAILED (timeout)"); get_tree().quit())
	var st: Story = main.story
	st.quiet = false   # this test plays the real scenes
	# ---------------------------------------------------------------- a save at the finale
	_finale_profile()
	Game.save_game()
	ok(Game.load_game(), "finale save loads")
	Siege.state().next_in = 9   # no night siege in the way
	main.go_refuge()
	await _wait(1.0)
	await _end_dialogue(st)
	var c = st.current()
	ok(c.ch == 7 and c.step == 1, "save sits at chapter VIII, Marta's talk (got %d/%d)" % [c.ch, c.step])
	ok(st.chapters().size() == 9, "story has nine chapters")
	main.open_station("quartermaster")
	await _wait(0.3)
	ok(st.dialogue.active() and st.seen("finale"), "Marta plays the finale")
	await _end_dialogue(st)
	await _wait(0.4)
	main._close_panel()
	await _wait(1.0)
	ok(st.seen("ch9_open"), "chapter IX opener plays at the refuge")
	await _end_dialogue(st)
	await _wait(0.6)
	c = st.current()
	ok(c.ch == 8 and str(c.title) == "Roads That Return" and str(c.goal) == "Walk the Dawn Road", "chapter IX: Walk the Dawn Road (got %d %s)" % [c.ch, c.get("title", "")])
	ok(not st.is_complete() and st.dawn_open() and st.refuge_bound(), "chapter IX waits at the refuge")
	var gate = null
	for n in get_tree().get_nodes_in_group("interactables"):
		if n is DawnRoad.Gate: gate = n
	ok(gate != null and gate.prompt != "", "the lit gap behind the milepost is open")
	if gate:
		gate.use(Game.player)
		await _wait(0.2)
		ok(main.panel != null, "the gate asks before you set out")
		main._close_panel()
	# ---------------------------------------------------------------- the Dawn Road, walked by the bot
	var d: DawnRoad = st.start_dawn(true)
	await _wait(0.5)
	ok(Game.world == d and is_instance_valid(Game.player), "the Dawn Road is built with the player on it")
	ok(d.walkers.size() == Game.profile.survivors.size(), "everyone you rescued walks with you (%d)" % d.walkers.size())
	ok(d.watchers.size() >= 5, "the last Watchers stand among the trees (%d)" % d.watchers.size())
	var fog0: float = d.env.fog_density
	ok(fog0 > 0.035, "it starts in the dark and the fog (%.3f)" % fog0)
	Engine.time_scale = 3.0
	var guard := 0
	while not d.ended and guard < 900:
		await _wait(0.1); guard += 1
	ok(d.ended, "the bot reaches the crossroads sign (%.0f / %.0f m)" % [d.prog, d.L])
	ok(d.lines_said == d.walkers.size(), "every survivor said their line (%d)" % d.lines_said)
	ok(d.watchers_done >= d.watchers.size() - 1, "the Watchers knelt or turned away (%d)" % d.watchers_done)
	ok(d.env.fog_density < 0.012 and d._k > 0.85, "the fog lifted and the light came (%.3f, k %.2f)" % [d.env.fog_density, d._k])
	# ---------------------------------------------------------------- the ending
	var e = d.ending
	ok(e != null and e is Ending, "the ending cinematic starts at the sign")
	ok(e != null and e.lines.size() >= 8, "the narration is loaded (%d lines)" % (e.lines.size() if e else 0))
	ok(e != null and e.cam.current, "the ending's camera takes over")
	guard = 0
	while e and not e.credits_started and guard < 900:
		await _wait(0.1); guard += 1
	ok(e and e.credits_started and e.credits != null, "the credits roll after the cinematic")
	ok(Game.player.global_position.distance_to(d.end_frame().base) < 1.5, "you stand in the line facing the morning")
	guard = 0
	while not (Game.world is Refuge) and guard < 600:
		await _wait(0.1); guard += 1
	Engine.time_scale = 1.0
	await _wait(1.2)
	ok(Game.world is Refuge, "after the credits the profile comes home")
	ok(st.dawn_walked() and bool(Game.profile.story.get("dawn", false)), "the profile is marked: the Dawn Road walked")
	ok(st.is_complete() and st.current().get("epilogue", false), "chapter IX complete -> epilogue card")
	ok(st.dialogue.active() and st.seen("dawn_home"), "Marta's last word at the fire")
	await _end_dialogue(st)
	await _wait(0.6)
	var r = Game.world
	ok(r.atmos and r.atmos._tod_dawn and r.atmos._tod > 0.3, "the refuge wakes at dawn")
	var any_gate := false
	for n in get_tree().get_nodes_in_group("interactables"):
		if n is DawnRoad.Gate and is_instance_valid(n) and not n.is_queued_for_deletion(): any_gate = true
	ok(not any_gate, "the gate closes once the road is walked")
	# ---------------------------------------------------------------- saves, cycles
	Game.save_game()
	ok(Game.load_game() and st.dawn_walked() and st.is_complete(), "the ending survives a save and load")
	ok(int(Game.profile.cycle) >= 1 and Endless.cycle() >= 1, "the Endless Count is running (cycle %d)" % Endless.cycle())
	if Endless.pending_picks() > 0:
		var offer: Array = Endless.offer()
		ok(not offer.is_empty() and Endless.choose(str(offer[0])), "a cycle's curse can be taken at the milepost")
	var roads: Array = Game.gen_roads()
	ok(not roads.is_empty(), "the milepost offers roads after the ending (%d)" % roads.size())
	main.go_run(roads[0])
	await _wait(0.8)
	ok(Game.world is Dungeon and Game.world.area_lvl == Data.area_level(int(roads[0].tier), Game.profile.cycle), "a cycle road starts at its harder level (area %d)" % (Game.world.area_lvl if Game.world is Dungeon else -1))
	Game.world._finish(true)
	await _wait(0.5)
	main.go_refuge()
	await _wait(1.0)
	await _end_dialogue(st)
	ok(Game.world is Refuge and st.is_complete(), "home again, still in the epilogue")
	# ---------------------------------------------------------------- old saves
	var p2 = JSON.parse_string(JSON.stringify(Game.profile))
	p2.story.ch = 8; p2.story.step = 0; p2.story.erase("dawn")   # a v0.95 save that had finished all eight chapters
	Game.profile = p2
	c = st.current()
	ok(c.ch == 8 and st.dawn_open(), "a finished v0.95 save meets chapter IX (the road waits)")
	p2.erase("story")
	st.ensure()
	ok(not st.dawn_walked() and not st.is_complete(), "a save from before chapters is migrated with the Dawn Road still ahead (ch %d)" % int(Game.profile.story.ch))
	# ---------------------------------------------------------------- title and credits replay
	main.show_title()
	await _wait(0.6)
	var camp = null
	for n in main.get_children():
		if n is TitleCamp: camp = n
	ok(camp != null and camp.sitters.size() >= 3 and camp.cam.current, "the title is the campfire with survivors around it")
	var done := [false]
	var cr = Credits.roll(main.ui, func(): done[0] = true)
	await _wait(0.3)
	ok(is_instance_valid(cr) and not cr.over_scene, "the credits replay on their own (from Settings)")
	cr.seek(Credits.total_time() - 0.2)
	await _wait(0.6)
	ok(done[0], "the replayed credits finish and hand back")
	main.show_title()
	print("FINALE TEST ", "OK" if fails == 0 else "FAILED %d" % fails)
	get_tree().quit()
