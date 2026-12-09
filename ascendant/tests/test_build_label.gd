extends "res://tests/test_case.gd"
## Run 40: the game shows which build it is (title, crash report, Copy log), and that number is the Android preset's version name, so "which APK do you have?" has an answer.

func _android_options() -> Dictionary:
	var cf := ConfigFile.new()
	if cf.load("res://export_presets.cfg") != OK: return {}
	for sec in cf.get_sections():
		if sec.ends_with(".options"): continue
		if str(cf.get_value(sec, "name", "")) == "Android":
			var opt := sec + ".options"
			return {"code": int(cf.get_value(opt, "version/code", 0)), "name": str(cf.get_value(opt, "version/name", ""))}
	return {}

func test_the_label_is_a_version_number_and_matches_the_android_preset() -> void:
	var b := RunLog.build_label()
	var re := RegEx.new(); re.compile("^[0-9]+\\.[0-9]+$")
	check(re.search(b) != null, "the build label looks like 0.56 (%s)" % b)
	var o := _android_options()
	check(not o.is_empty(), "the Android preset was found in export_presets.cfg")
	if o.is_empty(): return
	check(str(o["name"]) == b, "the preset's version name (%s) equals the label the game shows (%s)" % [o["name"], b])
	check(int(o["code"]) >= 4, "the version code is at least 4, above the 8 Dec APK's 3 (%d), so the phone sees an update" % int(o["code"]))

func test_the_label_is_on_the_title_and_in_the_report_text() -> void:
	var b := RunLog.build_label()
	check(TitleScreen.version_text().contains("v" + b), "the title's build line names the label (%s)" % TitleScreen.version_text())
	check(not TitleScreen.version_text().contains("0.1 "), "and no longer says v0.1")
	check(RunLog.device_line().ends_with("| build " + b), "the Device line (crash report and Copy log) ends with the build")
	check(RunLog.report(5, "a\nb").contains("build " + b), "the Copy log text carries it")
	var rt: String = (load("res://main.gd") as GDScript).report_text("12:00:16  alive fps=19", RunLog.device_line())
	check(rt.contains("build " + b), "so does the on-screen last-run report")

func test_the_report_label_wraps_a_long_device_line_inside_its_panel() -> void:
	var m := load("res://main.gd") as GDScript
	var long_line := "Device: " + " ".join(PackedStringArray(["SomeVeryLongPhoneModelName-5G", "Android 14", "GPU: Adreno (TM) 740 with a long driver name", "careful level 0", "safe mode on", "screen 2400x1080, safe area 0,0 2400x1080", "build 0.56"]))
	var rt: String = m.report_text("12:00:01 line", long_line + " " + long_line, "")
	var area := Vector2(700, 300)          # narrower than the line above, so it has to wrap
	var lab: Label = m.report_label(rt, area)
	check(lab.size.x == area.x, "the label keeps the panel's width instead of growing to the longest line (%.0f of %.0f)" % [lab.size.x, area.x])
	check(lab.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART and lab.clip_contents, "it wraps by words and clips")
	check(lab.text == rt, "and holds the whole text")
	lab.free()
