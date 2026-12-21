extends Node
## v0.95 The Endless Count screenshots (endless): the curse picker at a new cycle, the milepost with the Tallied Road
## card, the weekly board, every collection book page, a feat toast in the refuge, and the curse seals on the road HUD.
## xvfb-run -a -s "-screen 0 2340x1080x24" godot --path . --resolution 2340x1080 -- --tool=res://tools/shot_endless.gd [--only=a,b]
## Saves /tmp/endless/<name>.png
var main
var out := "/tmp/endless"
var only: Array = []

func _want(n: String) -> bool:
	return only.is_empty() or n in only

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): only = Array(a.substr(7).split(","))
	DirAccess.make_dir_recursive_absolute(out)
	Game.autotest = true   # never write the player's save
	Game.touch = true
	Game.new_profile()
	Game.new_character("watchman", "Shot", false)
	var c = Game.ch()
	while c.level < 18: Game.grant_xp(Data.xp_for_level(c.level + 1) + 1)
	Game.profile.intro_seen = true
	Game.profile.story = {"v": 1, "ch": 5, "step": 0, "seen": ["intro", "ch2_open", "ch3_open", "ch4_open", "ch5_open", "ch6_open"], "hints": [], "walked": [], "tiers": {}, "extracts": 9, "known": []}
	Game.profile.tier_max = 5
	for sid in Data.survivors: Game.rescue(sid)
	Game.profile.siege.next_in = 9
	Kindred.add_xp("cook", 900)
	Kindred.add_xp("scout", 900)
	Kindred.add_xp("blacksmith", 300)
	# a lived-in book: bosses, creatures seen and slain, some finds, a few feats, a week of scores
	var e = Endless.st()
	for bid in ["antlered_one", "moon_alpha", "pale_count", "maw_of_many", "tally_keeper"]: Game.profile.bosses[bid] = 1
	var i := 0
	for cid in Data.creatures:
		i += 1
		if i % 4 == 0: continue
		e.seen[cid] = 3 + i % 7
		if i % 5 != 0: e.slain[cid] = (i * 13) % 90 + 1
	e.seen["orchardist"] = 1
	var r = RandomNumberGenerator.new(); r.seed = 5
	var k := 0
	for uid in Data.items.uniques:
		k += 1
		if k % 3 == 0: e.found.uniques.append(uid)
	for vid in Data.verses.keys().slice(0, 9): e.found.verses.append(vid)
	for id in Data.codex_order.slice(0, 14): Game.profile.codex.append(id)
	e.stats.extracts = 14
	e.stats.t5["pines"] = 1
	Game.profile.total_kills = 640
	Game.profile.cycle = 2
	Endless.choose(Endless.offer()[0])
	Endless.sync_points()
	Endless.check(true)
	Endless.record_weekly(Endless.iso_week().key, 1840, 61, 512, true)
	for w in [["2026-W50", 1420, true], ["2026-W49", 610, false], ["2026-W47", 2210, true], ["2026-W46", 980, true]]:
		Endless.record_weekly(w[0], w[1], w[1] / 30, 600, w[2])
	main.story.quiet = true
	main.go_refuge()
	await _wait(1.2)
	main._close_panel()
	if _want("picker"):
		main.open_roads()   # cycle 2 with one curse: the second pick is owed
		await _wait(0.6)
		_shot("curse_picker")
		main._close_panel()
	Endless.choose(Endless.offer()[1])
	if _want("milepost"):
		main.open_roads()
		await _wait(0.5)
		_shot("milepost_weekly")
		main._close_panel()
	if _want("board"):
		CollectionUi.board(main)
		await _wait(0.4)
		_shot("weekly_board")
		main._close_panel()
	if _want("book"):
		for pg in CollectionUi.PAGES:
			CollectionUi.open(main, pg[0])
			await _wait(0.4)
			_shot("book_" + pg[0])
			main._close_panel()
	if _want("toast"):
		Endless.toasts.clear()
		Endless.toasts.append("cycle1")
		await _wait(0.9)
		_shot("feat_toast")
		await _wait(4.5)
	if _want("hud"):
		var road = Endless.weekly_road()
		main.go_run(road)
		await _wait(2.5)
		Game.player.invuln = 999.0
		Endless.toasts.append("nohit")
		await _wait(0.8)
		_shot("hud_curses")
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
