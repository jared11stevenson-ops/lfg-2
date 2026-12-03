extends SceneTree
func _initialize():
	Settings.safe_mode = true; OS.set_environment("X","1")
	var ps := PlayScene.new(); ps.autoplay_input = false
	root.add_child(ps)
	ps.start_new(3, "rook", 60)
	Touch.active = true
	var tc := TouchControls.new(); tc.play = ps; ps.hud.get_parent().add_child(tc)
	for i in 30: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/touch.png")
	quit()
