extends SceneTree
## Capture the settings screen and the F1 help overlay. godot --path . -s res://tools/ui_shots.gd
func _initialize():
	var layer := CanvasLayer.new(); root.add_child(layer)
	var t := TitleScreen.new(); layer.add_child(t)
	for i in 3: await process_frame
	t._build_settings(); Settings.colorblind = true
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/settings.png")
	Settings.colorblind = false
	layer.queue_free()
	var ps := PlayScene.new(); ps.autoplay_input = false
	root.add_child(ps); ps.start_new(3, "rook", 60)
	for i in 6: await process_frame
	ps.show_help = true
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/help.png")
	ps.show_help = false
	ps.captions = [{"text": "[rising chime] Your people enter a new age", "t": 3.0}, {"text": "[low drone] A hunter is near", "t": 3.0}]
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/captions.png")
	quit()
