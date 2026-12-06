extends SceneTree
## Screenshot of the diagnostics screen as it looks after a crash: step "Game scripts" died, and the game left its own crash flag. Usage: tools/shot.sh res://tools/diag_crash_shot.gd out.png
func _initialize() -> void:
	var sp := "user://diag_shot_state.cfg"
	var c := ConfigFile.new()
	c.set_value("diag", "launches", 2); c.set_value("diag", "auto", false)
	c.set_value("engine", "s", "ok"); c.set_value("engine", "ms", 6); c.set_value("engine", "n", "Android, Adreno (TM) 619")
	c.set_value("frames", "s", "ok"); c.set_value("frames", "ms", 1500); c.set_value("frames", "n", "avg 16.7 ms (59 fps), worst 33 ms")
	c.set_value("textures", "s", "ok"); c.set_value("textures", "ms", 40); c.set_value("textures", "n", "2048 texture ok")
	c.set_value("scripts", "s", "running"); c.set_value("scripts", "ms", 0); c.set_value("scripts", "n", "")
	c.save(sp)
	var pf := FileAccess.open("user://diag_shot_progress.txt", FileAccess.WRITE); pf.store_string("script: res://sim/ecosim.gd"); pf.close()
	var gf := FileAccess.open("user://diag_shot_flag", FileAccess.WRITE); gf.store_string("1"); gf.close()
	var gl := FileAccess.open("user://diag_shot_log", FileAccess.WRITE)
	for l in ["04:12:01  ---- start, Godot 4.7-stable (official), Adreno (TM) 619, Android", "04:12:01  mobile boot: level 0", "04:12:03  mobile boot: world generated", "04:12:04  mobile boot: world stepped", "04:12:04  stage: backdrop"]: gl.store_line(l)
	gl.close()
	var bf := ConfigFile.new(); bf.set_value("b", "level", 0); bf.set_value("b", "stage", "backdrop"); bf.save("user://diag_shot_boot.cfg")
	var d: Control = load("res://diag/diag.tscn").instantiate()
	d.set("state_path", sp); d.set("progress_path", "user://diag_shot_progress.txt"); d.set("game_flag", "user://diag_shot_flag"); d.set("game_log", "user://diag_shot_log"); d.set("game_boot", "user://diag_shot_boot.cfg")
	root.add_child(d)
	for i in 4: await process_frame
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
