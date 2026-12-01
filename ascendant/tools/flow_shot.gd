extends SceneTree
## The real game flow through Main: title -> new world -> loading -> play -> end card -> pause. godot --path . -s res://tools/flow_shot.gd
func _snap(tag: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("res://captures/flow_%s.png" % tag)
	print("snap ", tag)

func _initialize():
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 30: await process_frame
	_snap("1_title")
	main.title._press("new")
	main.title.mode_idx = 1; main.title.depth_idx = 0; main.title.arch_idx = 10
	for i in 6: await process_frame
	_snap("2_new")
	main.title._press("begin")
	var n := 0
	while main.title != null and n < 6000:
		await process_frame; n += 1
		if n == 40: _snap("3_loading")
	print("loading frames ", n)
	for i in 40: await process_frame
	_snap("4_play")
	main._on_run_event({"victory": true, "id": "orbit", "title": "FIRST TO THE STARS", "text": "Your people are the first of all peoples to reach orbit."}, Legacy.score(main.play.sim, main.play.player_sp, main.play.generation))
	for i in 10: await process_frame
	_snap("5_endcard")
	print("paused during card: ", paused)
	main._end_action("continue")
	for i in 5: await process_frame
	print("paused after continue: ", paused, " end_ui null: ", main.end_ui == null)
	main._open_pause()
	for i in 6: await process_frame
	main.pause_ui.settings_open = true
	for i in 4: await process_frame
	_snap("6_pause")
	quit()
