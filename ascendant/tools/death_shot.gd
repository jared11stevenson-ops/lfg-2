extends SceneTree
## Capture the death card. godot --path . -s res://tools/death_shot.gd
func _initialize():
	var ps := PlayScene.new(); ps.autoplay_input = false
	root.add_child(ps)
	ps.start_new(3, "vole", 60)
	for i in 8: await process_frame
	var n := 0
	for c in ps.critters:
		if is_instance_valid(c) and c != ps.player and c.sp == ps.player.sp and n < 3:
			c.bloodline = ps.bloodline_id; n += 1
			Genome.set_g(c.genome, "speed", clampf(Genome.get_g(c.genome, "speed") + 0.1 * n, 0.0, 1.0))
	print("heirs=", n)
	ps.player.die(null)
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/death.png")
	quit()
