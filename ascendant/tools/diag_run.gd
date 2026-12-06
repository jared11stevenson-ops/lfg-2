extends SceneTree
## Runs the diagnostics screen's stages on this machine (Linux, software GL) and prints the report. Usage: tools/shot.sh res://tools/diag_run.gd [screenshot.png]
func _initialize() -> void:
	var d: Control = load("res://diag/diag.tscn").instantiate()
	d.set("state_path", "user://diag_test_state.cfg"); d.set("progress_path", "user://diag_test_progress.txt")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://diag_test_state.cfg"))
	root.add_child(d)
	await process_frame
	var t0 := Time.get_ticks_msec()
	d.call("run_all")
	while d.get("busy") or d.call("next_pending") != "": await process_frame
	await process_frame; await process_frame
	print("ALL STAGES FINISHED in %d ms" % (Time.get_ticks_msec() - t0))
	print(d.call("report"))
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		await process_frame
		root.get_texture().get_image().save_png(args[0])
	quit()
