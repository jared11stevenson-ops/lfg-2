extends SceneTree
## Capture the diplomacy panel. godot --path . -s res://tools/diplo_shot.gd
func _initialize():
	var ps := PlayScene.new(); ps.autoplay_input = false
	root.add_child(ps)
	ps.start_new(3, "rook", 200)
	for i in 6: await process_frame
	var sim := ps.sim
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["sp"] == ps.player.sp and d["n"] > bn: bn = d["n"]; best = d; br = r
	var me := Civ.found(sim, best, br)
	me["era"] = 2; me["wealth"] = 180.0
	var n := 0
	for r in sim.pops.size():
		for d in sim.pops[r]:
			if d["sp"] != me["sp"] and d["civ"] < 0 and d["n"] > 30 and n < 4:
				var o := Civ.found(sim, d, r); o["era"] = 1 + n; n += 1
				me["rel"][o["id"]] = [0.9, -0.6, 0.1, 1.4][n - 1]
	me["lex"] = {}
	for c in sim.civs:
		if c["id"] != me["id"]: me["lex"][c["id"]] = 0.12 * float(c["id"] % 4)
	for c in sim.civs:
		if c["id"] != me["id"]: c["lesson"] = {"text": "conquest paid off", "tick": 300, "z": 1.0}; c["pers_switches"] = 1; c["ambition"] = "military"
	me["allies"].append(sim.civs[sim.civs.size() - 1]["id"])
	ps.show_diplo = true; ps.diplo_msg = "Your scholars learn scent trails: understanding 24% (limit 41%)."
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/diplomacy.png")
	print("contacts=", Diplomacy.contacts(sim, me).size())
	quit()
