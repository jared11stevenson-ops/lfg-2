extends SceneTree
## Real Main: new run -> autosave exists -> Continue (the load path), then play on.
func _initialize():
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 30: await process_frame
	main._on_start_new(9, "vole", 30, "origins")
	var t0 := Time.get_ticks_msec()
	while main.title != null and (Time.get_ticks_msec() - t0) < 120000: await process_frame
	print("run started: ", main.play != null)
	for i in 60: await process_frame
	main._press_save_for_test() if main.has_method("_press_save_for_test") else null
	SaveGame.write("autosave", main.play)
	main._on_continue("autosave")
	for i in 120: await process_frame
	print("continued: play=%s player=%s umwelt=%s grading=%s" % [str(main.play != null), str(is_instance_valid(main.play.player)), str(main.play.umwelt != null), str(main.play.grading != null)])
	for i in 200: await process_frame
	print("CONTINUE FLOW done")
	quit()
