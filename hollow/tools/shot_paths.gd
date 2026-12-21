extends Node
## v1.0.3 Paths screenshots: the two-card Path choice (three callings), the Skills panel with a Path, the character
## sheet line, the minimap marker for wayside spots, and a few reworked skills in the woods.
## xvfb-run -a -s "-screen 0 2340x1080x24" godot --path . --resolution 2340x1080 -- --tool=res://tools/shot_paths.gd [--only=choice,skills,sheet,minimap,fx]
## Saves /tmp/paths_ui/<name>.png
var main
var out := "/tmp/paths_ui"
var only: Array = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): only = Array(a.substr(7).split(","))
	DirAccess.make_dir_recursive_absolute(out)
	Game.touch = true
	if _want("choice"):
		for cls in ["nazarite", "horseman", "exorcist"]:
			_setup(cls, 12)
			main.go_refuge()
			await _wait(1.2)
			main._close_panel()
			PathsUi.open(main)
			await _wait(0.6); _shot("choice_" + cls)
	if _want("skills") or _want("sheet"):
		_setup("watchman", 26)
		Paths.choose(Game.ch(), "hunter")
		main.go_refuge()
		await _wait(1.2)
		main._close_panel()
		if _want("skills"):
			main.open_skills(); await _wait(0.6); _shot("skills")
		if _want("sheet"):
			main._close_panel()
			main.open_inventory(); await _wait(0.6); _shot("sheet")
			main._close_panel()
	if _want("minimap"):
		_setup("judge", 14)
		Paths.choose(Game.ch(), "bulwark")
		var road = {"name": "The Low Road", "biome": "pines", "tier": 2, "mods": [], "seed": 777, "rumor": ""}
		main.go_run(road)
		await _wait(1.5)
		var w = Game.world
		var p: Player = Game.player
		for e in get_tree().get_nodes_in_group("enemies"):
			if e is Enemy and not (e is Boss): e.queue_free()
		var base: Vector3 = p.global_position
		var spots := []
		for d in [Vector3(5, 0, 3), Vector3(-6, 0, -4)]:
			var pos: Vector3 = w.clamp_to_floor(base + d) if w.has_method("clamp_to_floor") else base + d
			var sp = Wayside.Spot.new()
			sp.setup(Wayside.TAG, pos, {"id": Wayside.data().encounters.keys()[spots.size()]})
			spots.append(sp)
		await _wait(0.8)
		spots[1].resolved(false)
		await _wait(0.6)
		_shot("minimap")
	if _want("fx"):
		for case in [["shepherd", "hinds_feet", "scatter_stones"], ["prophet", "stormborne", "chain_lightning"], ["nazarite", "jawbone", "wrestle"], ["judge", "three_hundred", "pitchers_break"]]:
			await _fx_case(case[0], case[1], case[2])
	print("SHOTS DONE")
	get_tree().quit()

func _setup(cls: String, lvl: int) -> void:
	Game.new_profile()
	Game.new_character(cls, "Shot", false)
	var c = Game.ch()
	while c.level < lvl: Game.grant_xp(Data.xp_for_level(c.level + 1) + 1)
	Game.profile.intro_seen = true
	Game.profile.story = {"v": 1, "ch": 3, "step": 0, "seen": ["intro", "ch2_open", "ch3_open", "ch4_open", "siege_first", "siege_boss"], "hints": [], "walked": [], "tiers": {}, "extracts": 5, "known": []}
	Game.profile.tier_max = 3
	for sid in Data.survivors: Game.rescue(sid)
	for b in ["forge", "infirmary", "workshop", "circle", "lab", "kitchen", "tower", "wall", "lodge"]: Game.profile.buildings[b] = 2
	Game.profile.silver = 900
	Game.profile.siege.next_in = 5
	Mastery.ensure(c); Paths.ensure(c)

func _fx_case(cls: String, pid: String, sid: String) -> void:
	_setup(cls, 24)
	Paths.choose(Game.ch(), pid)
	var road = {"name": "The Low Road", "biome": "pines", "tier": 2, "mods": [], "seed": 4242, "rumor": ""}
	main.go_run(road)
	await _wait(1.2)
	var p: Player = Game.player
	p.bot = true
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Enemy and not (e is Boss): e.queue_free()
	var dn = Game.world
	if dn.boss and is_instance_valid(dn.boss): dn.boss.queue_free(); dn.boss = null
	var home: Vector3 = dn.boss_room_center + Vector3(0, 0.1, 5.0)
	p.global_position = home
	p.invuln = 999.0
	await _wait(3.6)   # let the road's title banner fade
	for s in [Vector3(0, 0, -3.0), Vector3(2.4, 0, -4.4), Vector3(-2.6, 0, -4.0), Vector3(3.6, 0, 1.0), Vector3(-3.4, 0, 1.6), Vector3(0.6, 0, -8.0)]:
		var e: Enemy = dn.spawn_creature("shambler", home + s, 10)
		if e: e.asleep = true; e.max_hp = 1e6; e.hp = 1e6
	await _wait(0.4)
	p.yaw = 0.0
	p.aim_dir = Vector3(0, 0, -1)
	p.aim_point = home + Vector3(0, 0, -4)
	var c = Game.ch()
	c.slots[1] = sid
	p.spirit = p.max_spirit
	Skills.execute(p, sid, 1)
	var delay: float = {"scatter_stones": 0.12, "chain_lightning": 0.5, "wrestle": 0.3, "pitchers_break": 0.85}.get(sid, 0.2)
	await _wait(delay)
	_shot("fx_" + pid)

func _want(n: String) -> bool:
	return only.is_empty() or n in only

func _wait(s: float) -> void:
	var t = 0.0
	while t < s:
		await get_tree().process_frame
		t += get_process_delta_time()

func _shot(nm: String) -> void:
	var img = get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out, nm])
	print("SHOT %s/%s.png" % [out, nm])
