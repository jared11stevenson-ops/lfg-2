extends SceneTree
## Capture the craft screen with the new description line. godot --path . -s res://tools/craft_shot.gd
func _initialize():
	var ps := PlayScene.new(); ps.autoplay_input = false
	root.add_child(ps)
	ps.start_new(9, "squirrel", 60)
	for i in 6: await process_frame
	ps._toggle_craft("craft")
	var ui: CraftUI = ps.craft_ui
	ui.sel_func = 2
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/craft_screen.png")
	quit()
