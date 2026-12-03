extends "res://tests/test_case.gd"
const FLAG := "user://running.flag"
func test_a_dirty_previous_run_forces_safe_mode_and_a_clean_exit_clears_the_flag() -> void:
	var was := Settings.safe_mode
	Settings.safe_mode = false; Settings.save_all()
	var f := FileAccess.open(FLAG, FileAccess.WRITE); f.store_string("1"); f.close()       # pretend the last run died
	var m: Node = load("res://main.tscn").instantiate()
	m._ready()
	check(Settings.safe_mode, "the game starts in safe mode after a run that did not close cleanly")
	check(FileAccess.file_exists(FLAG), "and marks this run as running")
	m._exit_tree()
	check(not FileAccess.file_exists(FLAG), "a clean exit removes the flag")
	m.free()
	Settings.safe_mode = false; Settings.save_all()
	var m2: Node = load("res://main.tscn").instantiate()
	m2._ready()
	check(not Settings.safe_mode, "a clean previous run does not force it")
	m2._exit_tree(); m2.free()
	Settings.safe_mode = was; Settings.save_all()
func test_safe_mode_switches_the_effects_off() -> void:
	var was := Settings.safe_mode
	Settings.safe_mode = true
	var ps := PlayScene.new(); ps.autoplay_input = false
	tree_root.add_child(ps); ps.start_new(3, "rook", 40)
	ps.umwelt._process(0.05); ps.atmo._process(0.05)
	check(not ps.umwelt.rect.visible, "no screen shader in safe mode")
	check(not ps.atmo.visible, "no particles in safe mode")
	ps.shake_amt = 5.0; ps._process(0.05)
	check(ps.cam.offset == Vector2.ZERO, "no camera shake in safe mode")
	check(ps.umwelt.label.begins_with("Safe mode"), "the HUD says why: " + ps.umwelt.label)
	Settings.safe_mode = false
	ps.umwelt._process(0.05); ps.atmo._process(0.05)
	check(ps.umwelt.rect.visible and ps.atmo.visible, "full effects come back when it is turned off")
	ps.queue_free()
	Settings.safe_mode = was
