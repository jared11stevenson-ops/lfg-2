extends SceneTree
## Capture the P people panel with a staged people. godot --path . -s res://tools/people_shot.gd
func _initialize():
	var ps := PlayScene.new(); ps.autoplay_input = false
	root.add_child(ps)
	ps.start_new(3, "rook", 60)
	for i in 6: await process_frame
	var sim := ps.sim
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["sp"] == ps.player.sp and d["n"] > bn: bn = d["n"]; best = d; br = r
	var civ := Civ.found(sim, best, br)
	civ["era"] = 3; civ["xp"] = 300.0; civ["wealth"] = 420.0; civ["power_rank"] = 2; civ["paths"] = [civ["path"], "thermal"]
	Doctrine.adopt(sim, civ, "scholar_courts")
	civ["offer"] = Doctrine.offers(sim, civ, 3); civ["offer_t"] = sim.tick
	for fn in ["preserve", "engine"]: civ["know"][fn] = {"score": 0.7, "design": {}, "tick": 0, "name": fn}
	civ["structures"].append({"kind": "monument", "style": "cairn_spire", "state": "alive", "wonder": "great_granary", "region": br, "tile": Vector2i(1, 1), "hp": 1.0})
	Wonders.refresh(civ); civ["wonder_goal"] = "engine_cathedral"; civ["wp"] = 90.0
	civ["memes"] = ["inquiry", "guest_right", "calendar"]
	civ["meme_src"] = {"inquiry": {"how": "arose", "tick": 212}, "guest_right": {"how": "learned from Sable Chorus", "tick": 388}, "calendar": {"how": "taken from the conquered Nim Span", "tick": 501}}
	ps.show_people = true
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/people_panel.png")
	quit()
