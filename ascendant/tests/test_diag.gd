extends "res://tests/test_case.gd"
## The phone diagnostics screen (diag/diag.gd): the crash-detection state machine, the report, and the export wiring that makes it a separate app.
const DIAG := "res://diag/diag.gd"

func _fresh(tag: String) -> Control:
	var d: Control = load(DIAG).new()
	d.set("state_path", "user://test_diag_state_%s.cfg" % tag); d.set("progress_path", "user://test_diag_progress_%s.txt" % tag)
	d.set("game_flag", "user://test_diag_flag_%s" % tag); d.set("game_log", "user://test_diag_log_%s" % tag); d.set("game_boot", "user://test_diag_boot_%s.cfg" % tag)
	for k in ["state_path", "progress_path", "game_flag", "game_log", "game_boot"]:
		var p: String = d.get(k)
		if FileAccess.file_exists(p): DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	return d

func test_a_fresh_state_has_every_step_pending_in_order() -> void:
	var d := _fresh("a")
	d.call("load_state")
	check(d.get("launches") == 1, "first launch counts as 1")
	var stages: Array = d.get("STAGES")
	check(stages.size() >= 8, "there are several steps")
	check(d.call("next_pending") == "engine", "the first step is the engine")
	var seen := {}
	for s in stages: seen[s[0]] = true
	check(seen.size() == stages.size(), "step ids are unique")
	for s in stages: check(d.has_method("_s_" + s[0]), "step %s has an implementation" % s[0])
	d.free()

func test_a_step_left_running_is_reported_as_the_crash_and_the_next_step_continues() -> void:
	var d := _fresh("b")
	d.call("load_state")
	var st: Dictionary = d.get("st")
	st["engine"]["s"] = "ok"; st["frames"]["s"] = "ok"
	st["textures"]["s"] = "running"
	d.set("auto", true)
	d.call("progress", "texture: upload 2048")
	d.call("save_state")
	var d2 := _fresh_keep("b")
	d2.call("load_state")
	check(d2.get("launches") == 2, "the relaunch is counted")
	check(d2.get("auto") == true, "RUN ALL keeps going after the restart")
	var crashed: String = d2.call("detect_crash")
	check(crashed == "textures", "the step that was running is the crash")
	var s2: Dictionary = d2.get("st")
	check(s2["textures"]["s"] == "crashed" and "upload 2048" in s2["textures"]["n"], "it is marked crashed with the last marker")
	check(d2.call("next_pending") == "scripts", "the next step is the one after the crashed one")
	check("crashed" in d2.call("verdict") or "steps done" in d2.call("verdict"), "verdict is readable")
	d.free(); d2.free()

func _fresh_keep(tag: String) -> Control:
	var d: Control = load(DIAG).new()
	d.set("state_path", "user://test_diag_state_%s.cfg" % tag); d.set("progress_path", "user://test_diag_progress_%s.txt" % tag)
	d.set("game_flag", "user://test_diag_flag_%s" % tag); d.set("game_log", "user://test_diag_log_%s" % tag); d.set("game_boot", "user://test_diag_boot_%s.cfg" % tag)
	return d

func test_leaving_the_app_is_not_a_crash() -> void:
	var d := _fresh("c")
	d.call("load_state")
	var st: Dictionary = d.get("st")
	st["frames"]["s"] = "running"; d.set("paused_in", "frames"); d.call("save_state")
	var d2 := _fresh_keep("c")
	d2.call("load_state")
	check(d2.call("detect_crash") == "", "a step interrupted by the home button is not reported as a crash")
	var s2: Dictionary = d2.get("st")
	check(s2["frames"]["s"] == "pending", "it goes back to pending so it runs again")
	d.free(); d2.free()

func test_the_report_and_verdict_cover_all_outcomes() -> void:
	var d := _fresh("d")
	d.call("load_state")
	d.call("gather_info")
	var info: Array = d.get("info")
	check(info.size() >= 8, "device lines are collected")
	check("steps done" in d.call("verdict"), "pending steps -> progress line")
	var st: Dictionary = d.get("st")
	for s in d.get("STAGES"): st[s[0]]["s"] = "ok"
	check("every step passed" in d.call("verdict"), "all ok -> the crash is in play")
	st["run"]["s"] = "crashed"
	check("crashed" in d.call("verdict"), "a crash is called out")
	var rep: String = d.call("report")
	check("engine" in rep and "RUN" in rep.to_upper() and "CRASHED" in rep, "the report lists every step and its outcome")
	check(rep.begins_with("ASCENDANT diag v"), "the report is labelled")
	d.free()

func test_the_game_report_appears_when_the_game_left_its_flag_behind() -> void:
	var d := _fresh("e")
	var f := FileAccess.open("user://test_diag_flag_e", FileAccess.WRITE); f.store_string("1"); f.close()
	var l := FileAccess.open("user://test_diag_log_e", FileAccess.WRITE)
	for i in 10: l.store_line("12:00:0%d  line %d" % [i % 10, i])
	l.close()
	Touch.boot_write(0, "stable")           # not used: the diag reads its own path below
	var c := ConfigFile.new(); c.set_value("b", "level", 1); c.set_value("b", "stage", "backdrop"); c.save("user://test_diag_boot_e.cfg")
	d.call("read_game_report")
	var gn: Array = d.get("game_note")
	check(gn.size() >= 4 and "backdrop" in gn[0] and "level 1" in gn[0], "names the boot stage and level the game died in")
	check("line 9" in gn[gn.size() - 1], "and shows the last log lines")
	check(not FileAccess.file_exists("user://test_diag_flag_e"), "it reports once")
	d.call("read_game_report")
	check((d.get("game_note") as Array).is_empty(), "no flag: no report")
	d.free()

func test_script_scan_finds_the_games_scripts() -> void:
	var d := _fresh("f")
	var found: Array = d.call("scan", "res://core", ["gd"])
	check("res://core/touch.gd" in found and "res://core/synth.gd" in found, "scan lists core scripts")
	var all := 0
	for dir in d.get("SLICE_SCRIPT_DIRS"): all += (d.call("scan", dir, ["gd"]) as Array).size()
	check(all >= 80, "scan covers the game folders (%d)" % all)
	d.free()

func test_the_diag_is_a_separate_app_built_from_the_same_project() -> void:
	var c := ConfigFile.new()
	check(c.load("res://export_presets.cfg") == OK, "export presets load")
	var by_name := {}
	for sec in c.get_sections():
		if sec.ends_with(".options"): continue
		by_name[str(c.get_value(sec, "name", ""))] = sec
	check(by_name.has("Android") and by_name.has("AndroidDiag"), "both Android presets exist")
	var a: String = by_name["Android"]; var d: String = by_name["AndroidDiag"]
	check(c.get_value(d, "custom_features") == "diag", "the diag preset carries the custom feature")
	check(c.get_value(d + ".options", "package/unique_name") != c.get_value(a + ".options", "package/unique_name"), "its package name differs, so both apps install side by side")
	check(c.get_value(d + ".options", "architectures/arm64-v8a") == true, "it builds the same architecture as the game")
	for sec in by_name.values(): check("assets/evidence" in str(c.get_value(sec, "exclude_filter")), "%s leaves the evidence screenshots out of the app" % sec)
	var p := ConfigFile.new()
	check(p.load("res://project.godot") == OK, "project loads")
	check(p.get_value("application", "run/main_scene.diag", "") == "res://diag/diag.tscn", "the feature override swaps the main scene for the diag only")
	check(p.get_value("application", "run/main_scene", "") == "res://main.tscn", "the game's own main scene is unchanged")
	check(ResourceLoader.exists("res://diag/diag.tscn"), "the diag scene exists")

func test_the_exit_record_step_is_last_runs_off_android_and_comes_back_after_a_close() -> void:
	var d := _fresh("x1")
	d.call("load_state")
	var stages: Array = d.get("STAGES")
	check(stages[stages.size() - 1][0] == "exits", "Android's record of earlier exits is read last, after any step that died")
	var note: String = await d.call("_s_exits")
	check(note.begins_with("not an Android phone") and (d.get("exit_lines") as Array).is_empty(), "off Android the step says so and leaves nothing to print")
	# the answer is kept across restarts and printed in the report
	d.set("exit_lines", ["exit 1: CRASH_NATIVE (native crash), signal 11 (SIGSEGV).", "    libgodot_android.so"])
	d.call("save_state")
	var d2 := _fresh_keep("x1")
	d2.call("load_state")
	check((d2.get("exit_lines") as Array).size() == 2, "the lines survive a restart")
	var rep: String = d2.call("report")
	check("earlier exits" in rep and "exit 1: CRASH_NATIVE" in rep and "libgodot_android.so" in rep, "the report carries them")
	# a finished step is re-armed when the app closed again since (a crashed step, or the game's own flag)
	var st: Dictionary = d2.get("st")
	st["exits"]["s"] = "ok"; d2.call("save_state")
	var f := FileAccess.open("user://test_diag_flag_x1", FileAccess.WRITE); f.store_string("1"); f.close()
	d2.set("banner", "")
	d2.call("_ready")
	check(str((d2.get("st") as Dictionary)["exits"]["s"]) == "pending" and "reads why" in str(d2.get("banner")), "a close since the last read puts the step back and says so")
	d.free(); d2.free()
