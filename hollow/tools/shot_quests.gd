extends Node
## v0.7 quest UI screenshots (townlogic): townsfolk dialogue, offer card, Quest Log tabs, notice board,
## reward card, the tracked quest on the HUD goal card with a quest marker on a road, and (when the town
## scene exists) townsfolk with their ! / ? markers.
## xvfb-run -a -s "-screen 0 2340x1080x24" godot --path . --resolution 2340x1080 -- --tool=res://tools/shot_quests.gd [--only=a,b]
## Saves /tmp/quests/<name>.png
var main
var out := "/tmp/quests"
var only: Array = []

func _want(n: String) -> bool:
	return only.is_empty() or n in only

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): only = Array(a.substr(7).split(","))
	DirAccess.make_dir_recursive_absolute(out)
	Game.autotest = false
	Game.touch = true
	Game.new_profile()
	Game.new_character("watchman", "Shot", false)
	var c = Game.ch()
	while c.level < 8: Game.grant_xp(Data.xp_for_level(c.level + 1) + 1)
	Game.profile.intro_seen = true
	Game.profile.story = {"v": 1, "ch": 3, "step": 0, "seen": ["intro", "ch2_open", "ch3_open", "ch4_open"], "hints": [], "walked": [], "tiers": {}, "extracts": 5, "known": []}
	Game.profile.tier_max = 3
	for sid in Data.survivors: Game.rescue(sid)
	Game.profile.siege.next_in = 9
	var s = Quests.st()
	for npc in Quests.folk(): s.met.append(npc)
	# a lived-in log: two lines finished, four quests under way
	for id in ["inn_1", "inn_2", "bell_1", "wid_1", "ezra_1"]:
		s.done.append(id); Game.unlock_codex(Quests.q(id).reward.lore)
	for id in ["inn_3", "bell_2", "wid_2", "pru_1", "amos_1"]: Quests.accept(id)
	Quests.entry("pru_1").prog = 4
	Game.unlock_codex("town_note_mercy_1")
	Quests.track("pru_1")
	Quests.st().bounties.list[0].done = true
	main.story.quiet = false
	main.go_refuge()
	await _wait(1.5)
	main._close_panel()
	if _want("dialogue"):
		main.story.dialogue.play(Quests.intro_lines("widow"))
		await _wait(0.4)
		main.story.dialogue._tap()   # finish the typewriter
		await _wait(0.3)
		_shot("dialogue")
		main.story.dialogue.idx = 99; main.story.dialogue._finish()
		await _wait(0.2)
	if _want("offer"):
		QuestLog.offer(main, Quests.q("mill_1"))
		await _wait(0.5); _shot("offer"); main._close_panel()
	for tab in ["active", "done", "bounties"]:
		if _want("log_" + tab):
			QuestLog.open(main, tab)
			await _wait(0.5); _shot("log_" + tab); main._close_panel()
	if _want("board"):
		main.open_board(); await _wait(0.5); _shot("board"); main._close_panel()
	if _want("reward"):
		Quests.entry("amos_1").prog = 1
		var got = Quests.turn_in("amos_1")
		var u = Items.make_unique("u_widow_veil", 14, Game.rng)
		got.items = [u]
		QuestLog.reward(main, got)
		await _wait(0.5); _shot("reward"); main._close_panel()
	if _want("town") and ResourceLoader.exists("res://world/town.gd"):
		main.story.quiet = false
		main.go_town()
		await _wait(2.5)
		_shot("town")
		var w = Game.world
		if w.has_method("npc_point"):
			var p = Game.player
			var np: Vector3 = w.npc_point("treecounter")
			p.global_position = np + Vector3(1.4, 0.1, 4.2)
			var to = np - p.global_position
			p.yaw = atan2(-to.x, -to.z) + 0.12
			await _wait(1.5)
			_shot("town_npc")
	if _want("road"):
		# the story waits at the refuge -> the tracked quest takes the goal card on a road
		Game.profile.story.ch = 2
		Game.profile.story.step = 0
		Quests.track("inn_3")
		var road = Game.gen_roads()[0]
		main.go_run(road)
		await _wait(1.0)
		var mk = null
		for n in get_tree().get_nodes_in_group("interactables"):
			if n.kind == "quest_mark": mk = n
		var p = Game.player
		if mk:
			for e in get_tree().get_nodes_in_group("enemies"):
				if e.global_position.distance_to(mk.global_position) < 26.0: e.queue_free()
			var off = Vector3(0, 0, 6.5)
			p.global_position = Game.world.clamp_to_floor(mk.global_position + off)
			p.yaw = 0.0
		await _wait(3.5)
		main.hud._banner_t = 0.0
		await _wait(0.3)
		_shot("road")
	print("SHOTS DONE")
	get_tree().quit()

func _wait(sec: float) -> void:
	var t = 0.0
	while t < sec:
		await get_tree().process_frame
		t += get_process_delta_time()

func _shot(nm: String) -> void:
	var img = get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out, nm])
	print("SHOT %s/%s.png" % [out, nm])
