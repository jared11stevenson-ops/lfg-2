extends SceneTree
## Capture a HUD tooltip. godot --path . -s res://tools/tooltip_shot.gd
func _initialize():
	var ps := PlayScene.new(); ps.autoplay_input = false
	root.add_child(ps)
	ps.start_new(3, "rook", 60)
	for i in 8: await process_frame
	ps.hud.tip_mouse = Vector2(80, 72)
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/tooltip_hp.png")
	ps.hud.tip_mouse = Vector2(1130, 40)
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/tooltip_clock.png")
	quit()
