extends SceneTree
## Capture the bloodline panel. godot --path . -s res://tools/blood_shot.gd
func _initialize():
	var ps := PlayScene.new(); ps.autoplay_input = false
	root.add_child(ps)
	ps.start_new(3, "rook", 120)
	for i in 6: await process_frame
	var g := ps.player.genome.duplicate()
	Genome.set_g(g, "speed", clampf(Genome.get_g(g, "speed") + 0.18, 0.0, 1.0))
	Genome.set_g(g, "armor", clampf(Genome.get_g(g, "armor") - 0.12, 0.0, 1.0))
	Genome.set_g(g, "c_plan", clampf(Genome.get_g(g, "c_plan") + 0.1, 0.0, 1.0))
	ps.player.genome = g
	ps.generation = 4; ps.breed_focus = "c_plan"; ps.blood_sel = 2
	ps.show_blood = true
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/bloodline.png")
	quit()
