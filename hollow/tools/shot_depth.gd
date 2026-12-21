extends Node
## v1.0.2 depth screenshots: wayside scenes on a road (each staged prop + figure), the encounter card, its result,
## a refuge visitor, Osric's forge tabs (rework offer, sockets and shards) and a shard in the bag.
## xvfb-run -a -s "-screen 0 2340x1080x24" godot --path . --resolution 2340x1080 -- --tool=res://tools/shot_depth.gd [--only=a,b] [--scenes=id,id]
## Saves /tmp/depth/<name>.png
var main
var out = "/tmp/depth"
var only: Array = []
var scene_ids: Array = []

func _want(n: String) -> bool:
	return only.is_empty() or n in only

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): only = Array(a.substr(7).split(","))
		if a.begins_with("--scenes="): scene_ids = Array(a.substr(9).split(","))
	DirAccess.make_dir_recursive_absolute(out)
	Game.autotest = false
	Game.touch = true
	Game.new_profile()
	Game.new_character("watchman", "Shot", false)
	var c = Game.ch()
	while c.level < 14: Game.grant_xp(Data.xp_for_level(c.level + 1) + 1)
	Game.profile.intro_seen = true
	Game.profile.story = {"v": 1, "ch": 4, "step": 0, "seen": ["intro", "ch2_open", "ch3_open", "ch4_open", "ch5_open"], "hints": [], "walked": [], "tiers": {}, "extracts": 9, "known": []}
	Game.profile.tier_max = 4
	Game.profile.runs = 9
	for sid in Data.survivors: Game.rescue(sid)
	Game.profile.siege.next_in = 9
	Game.profile.buildings["forge"] = 2
	Game.profile.silver = 2400
	Game.profile.mats = {"timber": 60, "iron": 90, "ichor": 20, "salt": 20, "cloth": 20, "residue": 24}
	main.story.quiet = true
	if _want("scenes") or _want("card") or _want("result"):
		await _road_shots()
	if _want("visit") or _want("forge_rework") or _want("forge_sockets") or _want("bag_shard"):
		await _refuge_shots()
	print("SHOT DEPTH DONE")
	get_tree().quit()

func _road_shots() -> void:
	var road = Game.gen_roads()[0].duplicate(true)
	road.biome = "pines"; road.tier = 4; road.mods = []
	main.go_run(road)
	await _wait(1.0)
	var d: Dungeon = Game.world
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Enemy and not (e is Boss): e.queue_free()
	var p: Player = Game.player
	p.invuln = 9999.0
	var ids: Array = scene_ids if not scene_ids.is_empty() else Wayside.data().encounters.keys()
	await _wait(3.0)   # let the road title banner pass
	if _want("scenes"):
		# stage each encounter at the same open spot by the start, one after another
		var base: Vector3 = p.global_position + Vector3(0, 0, -9)
		base = d.clamp_to_floor(base)
		for id in ids:
			var sp = Wayside.Spot.new()
			sp.setup(Wayside.TAG, base, {"id": id})
			p.global_position = base + Vector3(1.6, 0.1, 3.4)
			var to: Vector3 = base - p.global_position
			p.yaw = atan2(-to.x, -to.z) + 0.3
			await _wait(1.1)
			_shot("scene_" + id)
			sp.queue_free()
			await _wait(0.1)
	if _want("card") or _want("result"):
		var sp2 = Wayside.Spot.new()
		var pos: Vector3 = d.clamp_to_floor(p.global_position + Vector3(0, 0, -6))
		sp2.setup(Wayside.TAG, pos, {"id": "hanged_speaks"})
		await _wait(0.6)
		WaysideUi.open(main, sp2)
		await _wait(0.5)
		if _want("card"): _shot("card")
		var btns: Array = main.panel.find_children("*", "Button", true, false).filter(func(b): return b.custom_minimum_size.y >= 120)
		if btns.size() >= 2: btns[1].pressed.emit()
		await _wait(0.5)
		if _want("result"): _shot("result")
		main._close_panel()
		# a card with a choice you can't afford (no tonic charge)
		p.flask_charges = 0
		var sp3 = Wayside.Spot.new()
		sp3.setup(Wayside.TAG, pos + Vector3(4, 0, 0), {"id": "fire_stranger"})
		WaysideUi.open(main, sp3)
		await _wait(0.5)
		if _want("card"): _shot("card_need")
		main._close_panel()
		await _wait(0.4)
		_shot("hud_buffs")
	d.finished = true
	main._clear_world()
	Game.run = {}

func _refuge_shots() -> void:
	main.go_refuge()
	await _wait(1.5)
	main._close_panel()
	if _want("visit"):
		Game.run = {}
		Wayside.st().pending.append({"kind": "visit", "id": "salt_man", "run": 1})
		var res = Wayside.receive_visit(Wayside.pending("visit")[0])
		WaysideUi.visit(main, "salt_man", res)
		await _wait(0.5); _shot("visit"); main._close_panel()
	var r = RandomNumberGenerator.new(); r.seed = 21
	var rare = Items.generate(28, r, "rare", 0.0, "chest")
	Game.add_item(rare, false)
	for id in ["s_lot_salt", "s_knell_bronze", "s_tallow_drop"]: Game.add_item(Forge.make_shard(id), false)
	var w: Dictionary = Game.ch().equip.weapon
	Forge.add_socket(w)
	if _want("forge_rework"):
		main.open_station("blacksmith")
		await _wait(0.4)
		var body = _forge_body()
		main.cur_sel = rare
		Forge.reforge_affix(rare, 1, r)
		ForgeUi.open(main, body, "rework")
		await _wait(0.5); _shot("forge_rework")
		main._close_panel()
	if _want("forge_sockets"):
		main.open_station("blacksmith")
		await _wait(0.4)
		var body2 = _forge_body()
		main.cur_sel = w
		ForgeUi.open(main, body2, "sockets")
		await _wait(0.5); _shot("forge_sockets")
		main._close_panel()
	if _want("bag_shard"):
		main.open_inventory()
		await _wait(0.3)
		main.cur_sel = Game.bag().filter(func(x): return Forge.is_shard(x))[0]
		main.sel_loc = "bag"
		main._inv_refresh()
		await _wait(0.4); _shot("bag_shard")
		main._close_panel()

func _forge_body() -> VBoxContainer:
	var bs = main.panel.find_children("*", "VBoxContainer", true, false).filter(func(x): return x.get_parent() is VBoxContainer and x.size_flags_vertical == Control.SIZE_EXPAND_FILL)
	return bs[0]

func _wait(sec: float) -> void:
	var t = 0.0
	while t < sec:
		await get_tree().process_frame
		t += get_process_delta_time()

func _shot(nm: String) -> void:
	var img = get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out, nm])
	print("SHOT %s/%s.png" % [out, nm])
