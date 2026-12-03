extends SceneTree
func _initialize():
	var ps := PlayScene.new(); ps.autoplay_input = false
	root.add_child(ps)
	ps.start_new(3, "rook", 60)
	for i in 8: await process_frame
	ps.show_help = true; ps.help_page = 1
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/codex.png")
	quit()
