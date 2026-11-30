extends SceneTree
## Capture the New World screen (mode picker). godot --path . -s res://tools/title_shot.gd
func _initialize():
	var layer := CanvasLayer.new(); root.add_child(layer)
	var t := TitleScreen.new(); layer.add_child(t)
	for i in 3: await process_frame
	t._build_new(); t.mode_idx = 2; t.arch_idx = 3; t.scroll_row = 1
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/new_world.png")
	quit()
