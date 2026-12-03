extends SceneTree
## A shelled mollusc beside an evolved, unshelled one. godot --path . -s res://tools/cephalopod_shot.gd
func _initialize():
	var bg := ColorRect.new(); bg.color = Color(0.16, 0.26, 0.3); bg.size = Vector2(1280, 720); root.add_child(bg)
	var r := RandomNumberGenerator.new(); r.seed = 5
	var a := Archetypes.by_id("mossnail")
	var g0 := Archetypes.make_genome(a, r, 0.0)
	var g1 := g0.duplicate()
	Genome.set_g(g1, "armor", 0.08); Genome.set_g(g1, "grip", 0.7); Genome.set_g(g1, "c_manip", 0.7); Genome.set_g(g1, "size", 0.6); Genome.set_g(g1, "speed", 0.5)
	var x := 320.0
	for g in [g0, g1]:
		var c := CreatureNode.new().setup(g, a["bp"], 7)
		c.position = Vector2(x, 360); c.scale = Vector2(4.0, 4.0); root.add_child(c); x += 640.0
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/cephalopod.png")
	quit()
