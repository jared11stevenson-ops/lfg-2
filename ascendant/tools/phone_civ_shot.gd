extends SceneTree
## The people panel and the heir/doctrine buttons with a constructed civilisation, on a phone-shaped window (writes PREFIX_people_civ.png, PREFIX_doctrine.png). Usage (xvfb):
##   xvfb-run -a -s "-screen 0 2560x1200x24" godot --path . --rendering-driver opengl3 --resolution 1920x1080 -s tools/phone_civ_shot.gd -- --touch PREFIX
func wait_s(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0: await process_frame
func snap(name: String) -> void:
	var pre := "/tmp/pc"
	for a in OS.get_cmdline_user_args(): if not a.begins_with("--"): pre = a
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [pre, name])
func _initialize() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait_s(5.0)
	main._on_start_new(7, "rook", 40, "origins")
	var t0 := Time.get_ticks_msec()
	while main.title != null and Time.get_ticks_msec() - t0 < 60000: await process_frame
	await wait_s(2.0)
	var ps: PlayScene = main.play
	var civ := {"id": ps.sim.civs.size(), "sp": ps.player.sp, "bp": ps.player.bp, "name": "Test Hold", "home": 0, "regions": [0], "founded": 1, "collapsed": -1,
		"caps": {}, "g": ps.player.genome, "know": {"bind": {"score": 0.7, "design": {"strand": "silk"}, "tick": 2, "name": "Silk cordage"}}, "structures": [], "bp_pts": 0.0, "pop": 50.0,
		"culture": {}, "rel": {}, "famine_t": 0, "leader": "Kator", "leader_born": 0, "law": "", "heirlooms": [], "state": "tribe",
		"era": 2, "xp": 900.0, "ambition": "economic", "path": "thermal", "wealth": 12.0, "vassal_of": -1, "dominion": 0.0, "unrest": 0.3, "allies": [], "domestic": {}, "society": "vole",
		"doctrines": ["warrens_of_craft", "ritual_calendar", "public_granaries"], "offer": ["open_sky_program", "bridge_builders", "surveyors_guild"],
		"memes": ["tithe", "ancestor", "inquiry", "ledger"], "wonder_goal": "", "wp": 0.0, "wonders": []}
	ps.sim.civs.append(civ)
	# a neighbouring people of another species, so diplomacy has someone to talk to
	var other_sp := 0
	for i in ps.sim.species.size():
		if i != ps.player.sp and ps.sim.species[i]["extinct"] < 0: other_sp = i; break
	var rival := civ.duplicate(true)
	rival["id"] = ps.sim.civs.size(); rival["sp"] = other_sp; rival["name"] = "Rival Hold"; rival["leader"] = "Maru"; rival["era"] = 1; rival["doctrines"] = ["warrens_of_craft"]; rival["offer"] = []
	rival["rel"] = {civ["id"]: 0.4}; civ["rel"] = {rival["id"]: 0.4}
	ps.sim.civs.append(rival)
	ps.do_action("people"); await wait_s(1.0); snap("people_civ")
	for i in 20: ps._people_key(KEY_DOWN)
	await wait_s(0.5); snap("people_civ_end")
	ps.do_action("people"); await wait_s(0.5)
	snap("doctrine")
	for id in ["diplomacy", "oracle", "hall", "bloodline", "journal"]:
		ps.do_action(id); await wait_s(0.8); snap("civ_" + id)
		if ps.open_panel_id() != "": ps.do_action(id)
		await wait_s(0.3)
	Settings.lefty = true; ps.touch._layout(); await wait_s(0.8); snap("lefty_civ")        # left-handed: the people box and the minimap move to the right
	ps.show_minimap = true; await wait_s(0.5); snap("lefty_civ_map")
	Settings.lefty = false
	quit()
