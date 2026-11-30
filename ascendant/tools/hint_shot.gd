extends SceneTree
## Capture the doctrine-offer hint. godot --path . -s res://tools/hint_shot.gd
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
	civ["era"] = 2; ps.acted["move"] = true; ps.hints_done["people"] = 1
	civ["offer"] = Doctrine.offers(sim, civ, 2); civ["offer_t"] = sim.tick
	ps.hint_t = 0.0; ps.current_hint = ""; ps.speed_idx = 3
	var t := 0.0
	while t < 3.0:
		await process_frame
		t += 1.0 / 20.0
	root.get_viewport().get_texture().get_image().save_png("res://captures/hint_doctrine.png")
	print("hint=", ps.current_hint)
	quit()
