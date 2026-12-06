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
func test_safe_mode_ground_has_no_shader_and_reads_as_land_and_water() -> void:
	var was := Settings.safe_mode
	var sea := GameWorld.ground_color(0.2, 0.5, 0.5); var meadow := GameWorld.ground_color(0.5, 0.7, 0.6); var peak := GameWorld.ground_color(0.85, 0.3, 0.3)
	check(sea.b > sea.r and sea.b > 0.3, "water reads blue")
	check(meadow.g > meadow.b and meadow.g > sea.g * 0.8 and meadow.r < 0.6, "meadow reads green")
	check(absf(peak.r - peak.b) < 0.15, "high ground reads grey rock")
	Settings.safe_mode = true
	var sim := EcoSim.new(); sim.generate(5)
	var w := GameWorld.new(); tree_root.add_child(w); w.build(sim)
	check(w.mat == null, "no shader material in safe mode")
	var has_tex := false
	for c in w.get_children(): if c is TextureRect: has_tex = true
	check(has_tex, "the ground is one plain texture")
	w.queue_free()
	Settings.safe_mode = false
	var w2 := GameWorld.new(); tree_root.add_child(w2); w2.build(sim)
	check(w2.mat != null, "full effects keep the painterly shader")
	w2.queue_free()
	Settings.safe_mode = was
func test_phone_pause_drops_the_crash_flag_and_resume_restores_it() -> void:
	var m: Node = load("res://main.tscn").instantiate()
	m._ready()
	check(FileAccess.file_exists(FLAG), "running: flag present")
	m._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(not FileAccess.file_exists(FLAG), "app paused (home button): a kill now is not counted as a crash")
	m._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(FileAccess.file_exists(FLAG), "app resumed: flag back")
	# focus lost and regained without a full pause (the notification shade): the flag must come back too, or a later crash goes unnoticed
	var was_active: bool = Touch.active
	Touch.active = true
	m._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check(not FileAccess.file_exists(FLAG), "focus lost: flag dropped")
	m._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	check(FileAccess.file_exists(FLAG), "focus back: flag restored without a full resume")
	Touch.active = was_active
	m._exit_tree(); m.free()
