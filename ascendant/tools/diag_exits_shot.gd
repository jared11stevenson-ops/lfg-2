extends SceneTree
## Screenshot of the diagnostics screen after RUN ALL on a phone whose app was killed twice: every step has a result and the "Why the app closed" step has Android's answer (made-up sample text, shown only to check the layout).
## Usage: tools/shot.sh res://tools/diag_exits_shot.gd out.png
func _initialize() -> void:
	var sp := "user://diag_shot_state.cfg"
	var c := ConfigFile.new()
	c.set_value("diag", "launches", 4); c.set_value("diag", "auto", false)
	for s in [["engine", "Android, Adreno (TM) 619"], ["frames", "avg 16.7 ms (59 fps)"], ["textures", "2048 texture ok"], ["scripts", "412 scripts compiled"], ["audio_gen", "built"], ["audio_play", "played"], ["world", "ok"], ["backdrop", "built"], ["title", "built"], ["run", "SAMPLE: alive"], ["newworld", "saved and read back"]]:
		c.set_value(s[0], "s", "ok"); c.set_value(s[0], "ms", 100); c.set_value(s[0], "n", s[1])
	c.set_value("scripts", "s", "crashed"); c.set_value("scripts", "n", "last marker: script: res://sim/ecosim.gd")
	c.set_value("exits", "s", "ok"); c.set_value("exits", "ms", 12); c.set_value("exits", "n", "3 record(s); newest: CRASH_NATIVE (native crash), signal 11 (SIGSEGV).")
	c.set_value("diag", "exits", ["exit 1: CRASH_NATIVE (native crash), signal 11 (SIGSEGV). 40 s ago, memory in use 612 MB (rss) / 480 MB (pss). Description: SAMPLE TEXT", "    Abort message: SAMPLE", "    #00 pc 0001 libgodot_android.so (SAMPLE::draw+12)", "exit 2: USER_REQUESTED (closed by the user), status 0. 3 min ago.", "exit 3: LOW_MEMORY (killed to free memory), status 0. 9 min ago, memory in use 900 MB (rss)."])
	c.save(sp)
	var d: Control = load("res://diag/diag.tscn").instantiate()
	d.set("state_path", sp); d.set("progress_path", "user://diag_shot_progress.txt"); d.set("game_flag", "user://diag_shot_flag2"); d.set("game_log", "user://diag_shot_log2"); d.set("game_boot", "user://diag_shot_boot2.cfg")
	root.add_child(d)
	for i in 4: await process_frame
	print(d.call("report"))
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
