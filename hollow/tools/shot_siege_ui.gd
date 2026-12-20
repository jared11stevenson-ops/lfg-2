extends Node
## Siege HUD/gameplay screenshots (siege helper): prep build mode with the radial open, a wave at a gate,
## The Knocker by the hearth, the dawn card.
## xvfb-run -a -s "-screen 0 2340x1080x24" godot --path . --resolution 2340x1080 -- --tool=res://tools/shot_siege_ui.gd [--only=prep,wave,boss,dawn]
## Saves /tmp/siege_ui/<name>.png
var main
var out := "/tmp/siege_ui"
var only: Array = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): only = Array(a.substr(7).split(","))
	DirAccess.make_dir_recursive_absolute(out)
	Game.touch = true
	Game.new_profile()
	Game.new_character("judge", "Shot", false)
	var c = Game.ch()
	while c.level < 9: Game.grant_xp(Data.xp_for_level(c.level + 1) + 1)
	Game.profile.intro_seen = true
	Game.profile.story = {"v": 1, "ch": 3, "step": 0, "seen": ["intro", "ch2_open", "ch3_open", "ch4_open", "siege_first", "siege_boss"], "hints": [], "walked": [], "tiers": {}, "extracts": 5, "known": []}
	Game.profile.tier_max = 3
	for sid in Data.survivors: Game.rescue(sid)
	for b in ["forge", "infirmary", "workshop", "circle", "lab", "kitchen", "tower", "wall", "lodge"]: Game.profile.buildings[b] = 2
	Game.profile.mats = {"timber": 30, "iron": 24, "ichor": 4, "salt": 14, "cloth": 10, "residue": 2}
	Game.profile.siege.next_in = 0
	Game.profile.siege.marks = 3
	if only == ["boss"]: Game.profile.siege.count = 2
	main.go_refuge()
	await _wait(1.0)
	var sg: Siege = Siege.current
	if sg == null: print("no siege"); get_tree().quit(); return
	sg.phase_t = 0.0
	await _wait(1.0)
	for pr in [[0, "salt"], [1, "brazier"], [3, "salt"], [6, "brazier"], [7, "salt"]]:
		sg.place_ward(pr[0], pr[1])
	sg._tod = 0.75; sg._call("set_time_of_day", [0.75])
	var hud: SiegeHud = sg.hud
	hud._sel = 12
	hud._hint_t = 0.0
	await _wait(1.5)
	if only.is_empty() or "prep" in only: _shot("prep")
	hud._sel = -1
	sg.ready_up()
	sg._tod = 1.0; sg._call("set_time_of_day", [1.0])
	await _wait(0.5)
	if only.is_empty() or "wave" in only:
		sg.queue.clear()
		var g: Vector3 = sg.gates[0]
		for i in 6: sg.spawn(["shambler", "thrall", "imp", "dire_wolf", "shambler", "draugr"][i], 0)
		var p = Game.player
		var inside = g.normalized() * 15.0
		p.global_position = Vector3(inside.x, 0.1, inside.z)
		var to = g - p.global_position
		p.yaw = atan2(-to.x, -to.z)
		p.cam_pivot.rotation = Vector3(p.pitch, p.yaw, 0)
		await _wait(5.0)
		hud._banner_t = 0.0
		_shot("wave")
	if only.is_empty() or "boss" in only:
		for e in sg.enemies:
			if is_instance_valid(e): e.queue_free()
		sg.enemies.clear()
		var k = sg.spawn("knocker", 1)
		var p2 = Game.player
		await _wait(0.5)
		k.global_position = sg.hearth.global_position + Vector3(-5, 0, -4)
		p2.global_position = sg.hearth.global_position + Vector3(1, 0.1, 5)
		var to2 = k.global_position - p2.global_position
		p2.yaw = atan2(-to2.x, -to2.z)
		p2.cam_pivot.rotation = Vector3(p2.pitch, p2.yaw, 0)
		await _wait(2.5)
		hud._banner_t = 0.0
		_shot("boss")
	if only.is_empty() or "dawn" in only:
		sg._finish(true)
		await _wait(2.0)
		_shot("dawn")
	get_tree().quit()

func _wait(s: float) -> void:
	var t = 0.0
	while t < s:
		await get_tree().process_frame
		t += get_process_delta_time()

func _shot(nm: String) -> void:
	var img = get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out, nm])
	print("SHOT %s/%s.png" % [out, nm])
