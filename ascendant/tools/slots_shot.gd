extends SceneTree
func _initialize():
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 20: await process_frame
	var ps := PlayScene.new(); ps.autoplay_input = false
	root.add_child(ps); ps.start_new(7, "hare", 40)
	for i in 4: await process_frame
	SaveGame.write("autosave", ps); ps.generation = 3; SaveGame.write("slot2", ps)
	ps.queue_free()
	main.title._press("continue")
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/load_screen.png")
	main.title._press("load:slot2")
	var n := 0
	for i in 40: await process_frame
	main._open_pause() if main.play else null
	for i in 4: await process_frame
	if main.pause_ui:
		main.pause_ui.saves_open = true; main.pause_ui._build_slots()
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/save_slots.png")
	DirAccess.remove_absolute(SaveGame.path("slot2")); DirAccess.remove_absolute(SaveGame.path("autosave"))
	quit()
