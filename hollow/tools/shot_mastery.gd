extends Node
## v0.6 mastery/relic UI screenshots: skills panel with mastery bars, the two-card path choice, the
## Quartermaster's Siege Mark shop, Workshop appearance, the Ritual Circle path respec, a relic tooltip.
## xvfb-run -a -s "-screen 0 2340x1080x24" godot --path . --resolution 2340x1080 -- --tool=res://tools/shot_mastery.gd [--only=skills,branch,shop,looks,ritual,relic]
## Saves /tmp/mastery_ui/<name>.png
var main
var out := "/tmp/mastery_ui"
var only: Array = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): only = Array(a.substr(7).split(","))
	DirAccess.make_dir_recursive_absolute(out)
	Game.touch = true
	Game.new_profile()
	Game.new_character("nazarite", "Shot", false)
	var c = Game.ch()
	while c.level < 14: Game.grant_xp(Data.xp_for_level(c.level + 1) + 1)
	Game.profile.intro_seen = true
	Game.profile.story = {"v": 1, "ch": 3, "step": 0, "seen": ["intro", "ch2_open", "ch3_open", "ch4_open", "siege_first", "siege_boss"], "hints": [], "walked": [], "tiers": {}, "extracts": 5, "known": []}
	Game.profile.tier_max = 3
	for sid in Data.survivors: Game.rescue(sid)
	for b in ["forge", "infirmary", "workshop", "circle", "lab", "kitchen", "tower", "wall", "lodge"]: Game.profile.buildings[b] = 2
	Game.profile.mats = {"timber": 30, "iron": 24, "ichor": 4, "salt": 14, "cloth": 10, "residue": 2}
	Game.profile.silver = 900
	Game.profile.siege.marks = 11
	c.known.append("spirit_of_the_lord")
	c.slots[3] = "spirit_of_the_lord"
	Mastery.ensure(c)
	var th = Mastery.thresholds()
	c.mastery.jaw_cleave = {"xp": float(th[2]) + 700.0, "rank": 3, "branch3": "", "branch5": ""}
	c.mastery.pillars_down = {"xp": float(th[4]) + 10.0, "rank": 5, "branch3": "aftershocks", "branch5": "temple_falls"}
	c.mastery.wrestle = {"xp": 900.0, "rank": 1, "branch3": "", "branch5": ""}
	c.mastery.spirit_of_the_lord = {"xp": float(th[3]) + 200.0, "rank": 4, "branch3": "burning_spirit", "branch5": ""}
	c.mtomes = 2
	for k in ["u_dagon_pillar", "u_gaza_doors", "u_jawbone_ass"]: c.bag.append(Items.make_unique(k, 20, Game.rng))
	for pid in ["s_nz_head", "s_nz_chest"]: c.bag.append(Items.make_set_piece(pid, Game.rng))
	c.looks["weapon"] = Mastery.look_value(c.bag[0])
	Game.profile.siege.next_in = 5
	main.go_refuge()
	await _wait(1.5)
	if _want("skills"):
		main.open_skills(); await _wait(0.6); _shot("skills")
	if _want("branch"):
		MasteryUi.open_branch(main, "jaw_cleave", 3); await _wait(0.6); _shot("branch")
	if _want("shop"):
		main.open_station("quartermaster"); await _wait(0.4)
		var body = _find_body()
		if body: main._qm_tabs(body, "shop")
		await _wait(0.6); _shot("shop")
	if _want("looks"):
		main.open_station("carpenter" if Data.survivors.has("carpenter") else _survivor_for("workshop")); await _wait(0.4)
		var body2 = _find_body()
		if body2: main._ws_tabs(body2, "looks")
		await _wait(0.6); _shot("looks")
	if _want("ritual"):
		main.open_station(_survivor_for("ritual")); await _wait(0.6); _shot("ritual")
	if _want("relic"):
		main._close_panel()
		main.open_inventory(); await _wait(0.4)
		main.cur_sel = c.bag[0]
		if main.has_method("_inv_refresh"): main._inv_refresh()
		await _wait(0.5); _shot("relic")
	print("SHOTS DONE")
	get_tree().quit()

func _want(n: String) -> bool:
	return only.is_empty() or n in only

func _survivor_for(service: String) -> String:
	for sid in Data.survivors:
		if Data.survivors[sid].get("service", "") == service: return sid
	return ""

func _find_body() -> VBoxContainer:
	# the station body is the last VBox child of the panel's root VBox
	var v = null
	if main.panel and is_instance_valid(main.panel):
		var pc = main.panel.get_child(0)
		var root = pc.get_child(0)
		for ch in root.get_children():
			if ch is VBoxContainer: v = ch
	return v

func _wait(s: float) -> void:
	var t = 0.0
	while t < s:
		await get_tree().process_frame
		t += get_process_delta_time()

func _shot(nm: String) -> void:
	var img = get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out, nm])
	print("SHOT %s/%s.png" % [out, nm])
