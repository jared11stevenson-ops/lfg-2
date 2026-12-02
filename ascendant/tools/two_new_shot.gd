extends SceneTree
## Portrait of the coconut crab and the cockroach. godot --path . -s res://tools/two_new_shot.gd
func _initialize():
	var bg := ColorRect.new(); bg.color = Color(0.2, 0.3, 0.22); bg.size = Vector2(1280, 720); root.add_child(bg)
	var r := RandomNumberGenerator.new(); r.seed = 5
	var x := 320.0
	for id in ["coconutcrab", "cockroach"]:
		var a := Archetypes.by_id(id)
		var c := CreatureNode.new().setup(Archetypes.make_genome(a, r, 0.02), a["bp"], 7)
		c.position = Vector2(x, 360); c.scale = Vector2(4.5, 4.5); root.add_child(c); x += 640.0
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/two_new.png")
	quit()
