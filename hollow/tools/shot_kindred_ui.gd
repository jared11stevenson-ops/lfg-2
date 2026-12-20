extends Node
## v0.9 Kindred UI screenshots (kinlogic): milepost companion picker, a station's bond strip, the bond and kit panel,
## the companion plate on the HUD (fighting and downed), the road summary bond line and a refuge fire scene.
## xvfb-run -a -s "-screen 0 2340x1080x24" godot --path . --resolution 2340x1080 -- --tool=res://tools/shot_kindred_ui.gd [--only=a,b]
## Saves /tmp/kindred_ui/<name>.png
var main
var out := "/tmp/kindred_ui"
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
	while c.level < 9: Game.grant_xp(Data.xp_for_level(c.level + 1) + 1)
	Game.profile.intro_seen = true
	Game.profile.story = {"v": 1, "ch": 3, "step": 0, "seen": ["intro", "ch2_open", "ch3_open", "ch4_open"], "hints": [], "walked": [], "tiers": {}, "extracts": 5, "known": []}
	Game.profile.tier_max = 3
	for sid in Data.survivors: Game.rescue(sid)
	Game.profile.siege.next_in = 9
	Kindred.add_xp("blacksmith", 180)
	Kindred.add_xp("physician", 520)
	Kindred.add_xp("scout", 300)
	Kindred.add_xp("cook", 900)
	Kindred.bond("carpenter").shaken = 1
	Game.profile.siege.shaken = "researcher"; Game.profile.siege.shaken_roads = 1
	Kindred.choose("physician")
	main.story.quiet = true
	main.go_refuge()
	await _wait(1.2)
	main._close_panel()
	if _want("picker"):
		main.open_roads()
		await _wait(0.5)
		_shot("picker")
		main._close_panel()
	if _want("station"):
		main.open_station("blacksmith")
		await _wait(0.4)
		_shot("station")
		main._close_panel()
	if _want("bond"):
		KindredUi.open_bond(main, "scout")
		await _wait(0.4)
		_shot("bond")
		main._close_panel()
		KindredUi.open_bond(main, "cook")
		await _wait(0.4)
		_shot("bond_rank5")
		main._close_panel()
	if _want("hud") or _want("summary"):
		Game.profile.siege.shaken = ""
		Kindred.choose("scout")
		var road = Game.gen_roads()[0].duplicate(true)
		road.biome = "pines"; road.tier = 2; road.mods = []
		main.go_run(road)
		await _wait(2.0)
		var p = Game.player
		p.invuln = 999.0
		var cp = Kindred.current
		var fwd = Vector3(-sin(p.yaw), 0, -cos(p.yaw))
		for i in 5:
			var e = Game.world.spawn_creature("shambler", p.global_position + fwd * 9.0 + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), p.level)
			e.aware = true; e.target = p
		await _wait(2.5)
		_shot("hud")
		if cp and is_instance_valid(cp):
			cp.invuln = 0.0
			cp.take_hit({"dmg": {"phys": 999999.0}, "src": null})
			cp.down_t = 17.0
			cp.global_position = p.global_position + Vector3(1.2, 0, 0.6)
			await _wait(1.6)
			_shot("hud_downed")
			await _wait(2.0)
		Game.run.silver = 140
		Game.world._finish(true)
		await _wait(1.0)
		_shot("summary")
		if main.title_root: main.title_root.queue_free(); main.title_root = null
	if _want("fire"):
		Kindred.run = {"sid": "scout"}
		main.story.quiet = false
		main.go_refuge()
		await _wait(0.6)
		main._close_panel()
		var fl = Kindred.fire_scene("scout")
		if fl.is_empty(): Kindred.st().seen.clear(); fl = Kindred.fire_scene("scout")
		main.story.dialogue.play(fl)
		await _wait(0.4)
		main.story.dialogue._tap()
		await _wait(0.4)
		_shot("fire")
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
