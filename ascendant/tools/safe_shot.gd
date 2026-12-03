extends SceneTree
func _initialize():
	Settings.safe_mode = true
	var ps := PlayScene.new(); ps.autoplay_input = false
	root.add_child(ps)
	ps.start_new(3, "rook", 60)
	for i in 30: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/safe_mode.png")
	quit()
