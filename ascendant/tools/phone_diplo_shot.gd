extends SceneTree
## The diplomacy panel with a constructed civilisation and N neighbouring peoples (default 4), on a phone-shaped window (writes PREFIX_diplo_<n>.png). Usage (xvfb):
##   xvfb-run -a -s "-screen 0 2560x1200x24" godot --path . --rendering-driver opengl3 --resolution 1920x1080 -s tools/phone_diplo_shot.gd -- --touch PREFIX [N]
func wait_s(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0: await process_frame
var pre := "/tmp/pd"
func snap(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [pre, name])
func _initialize() -> void:
	var n_rivals := 4
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"): continue
		if a.is_valid_int(): n_rivals = int(a)
		elif a.begins_with("/") or a.begins_with("."): pre = a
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
		"era": 2, "xp": 900.0, "ambition": "economic", "path": "thermal", "wealth": 120.0, "vassal_of": -1, "dominion": 0.0, "unrest": 0.3, "allies": [], "domestic": {}, "society": "vole",
		"doctrines": ["warrens_of_craft"], "offer": [], "memes": ["tithe", "ancestor"], "wonder_goal": "", "wp": 0.0, "wonders": []}
	ps.sim.civs.append(civ)
	var sps: Array = []
	for i in ps.sim.species.size():
		if i != ps.player.sp and ps.sim.species[i]["extinct"] < 0: sps.append(i)
	for k in n_rivals:
		var rival := civ.duplicate(true)
		rival["id"] = ps.sim.civs.size(); rival["sp"] = sps[k % sps.size()]; rival["name"] = ["Rival Hold", "Stone Reach", "Marsh Kin", "High Nest", "Deep Burrow", "Salt Folk"][k % 6]; rival["leader"] = "Maru"; rival["era"] = 1 + (k % 3); rival["doctrines"] = []; rival["offer"] = []
		rival["rel"] = {civ["id"]: 0.4 - 0.3 * float(k)}; (civ["rel"] as Dictionary)[rival["id"]] = 0.4 - 0.3 * float(k)
		ps.sim.civs.append(rival)
	ps.do_action("diplomacy"); await wait_s(1.0); snap("diplo_%d_page0" % n_rivals)
	ps.diplo_sel = n_rivals - 1; ps.diplo_page = 1; await wait_s(0.5); snap("diplo_%d_page1" % n_rivals)
	ps.diplo_arm = 5; await wait_s(0.5); snap("diplo_%d_armed" % n_rivals)
	ps.panel_tap({"kind": "diplo_act", "idx": 5}); await wait_s(0.5); snap("diplo_%d_done" % n_rivals)
	print("contacts ", Diplomacy.contacts(ps.sim, civ).size())
	quit()
