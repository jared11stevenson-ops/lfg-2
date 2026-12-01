extends SceneTree
## Screenshot a late-game city from a checkpoint: godot --path . -s res://tools/city_shot.gd -- ckpt=/path/late.ckpt
func _initialize():
	var path := ""
	for u in OS.get_cmdline_user_args(): if u.begins_with("ckpt="): path = u.substr(5)
	var sim := EcoSim.new(); sim.load_checkpoint(path)
	var ps := PlayScene.new(); ps.autoplay_input = false
	root.add_child(ps)
	ps.start_from_sim(sim, "ant")
	var big: Dictionary = {}
	for c in sim.civs: if c["collapsed"] < 0 and (big.is_empty() or c["structures"].size() > big["structures"].size()): big = c
	var st: Dictionary = big["structures"][0]
	var pos := Vector2(st["tile"].x * GameWorld.TILE, st["tile"].y * GameWorld.TILE)
	for i in 4: await process_frame
	ps.player.position = pos + Vector2(80, 60)
	ps.cam.position = pos; ps.cam.zoom = Vector2(0.8, 0.8)
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/city.png")
	print("structures ", big["structures"].size(), " drawn full ", StructureLayer.drawn_structs / maxf(StructureLayer.draws, 1))
	quit()
