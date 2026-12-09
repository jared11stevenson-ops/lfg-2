extends "res://tests/test_case.gd"
## Settings > Copy log (run 34): the text it copies and the button's place. The clipboard itself cannot be read in a headless run, so what is checked is the text and the button.

const VIEWS := [Vector2(1024, 576), Vector2(1152, 576), Vector2(1248, 576), Vector2(1280, 576), Vector2(1400, 576), Vector2(1280, 720)]

func test_tail_text_keeps_the_last_lines() -> void:
	check(RunLog.tail_text("a\nb\nc\nd\ne", 3) == "c\nd\ne", "the last three of five lines")
	check(RunLog.tail_text("a\nb", 40) == "a\nb", "fewer lines than asked: all of them")
	check(RunLog.tail_text("", 5) == "" and RunLog.tail_text("\n\n", 5) == "", "an empty log is an empty tail")
	check(RunLog.tail_text("a\nb\n", 1) == "b", "a trailing newline does not make an empty last line")
	check(RunLog.tail_text("a\nb", 0) == "b", "never fewer than one line")

func test_the_copied_report_has_the_device_the_live_numbers_and_the_log_tail() -> void:
	var r := RunLog.report(3, "12:00:01  one\n12:00:02  two\n12:00:03  three\n12:00:04  four\n12:00:05  five")
	check(r.begins_with("ASCENDANT run log"), "it says what it is")
	check(r.contains("Device: ") and r.contains("screen ") and r.contains("safe area "), "the device line with the screen and the safe area")
	check(r.contains("Now: fps ") and r.contains("memory ") and r.contains("drawing tier "), "the live numbers")
	check(r.contains("three\n12:00:04  four\n12:00:05  five") and not r.contains("two"), "only the last three log lines")
	check(RunLog.report(3, " \n").contains("(nothing logged yet)"), "an empty log says so")
	check(RunLog.device_line().begins_with("Device: "), "device_line is the line the crash report starts with")

func test_the_log_path_is_the_one_main_writes() -> void:
	var consts: Dictionary = (load("res://main.gd") as GDScript).get_script_constant_map()
	check(str(consts.get("RUN_LOG", "")) == RunLog.PATH and RunLog.PATH != "", "RunLog.PATH is Main.RUN_LOG")

func test_the_settings_button_row_fits_every_view_on_a_phone_and_a_computer() -> void:
	for v in VIEWS:
		var t := TitleScreen.new()
		t.size = v
		tree_root.add_child(t)
		var panel_end: float = (t._settings_layout()["panel"] as Rect2).end.y
		for phone in [true, false]:
			var rects: Dictionary = t._settings_btn_rects(phone)
			var tag := "%dx%d %s" % [int(v.x), int(v.y), "phone" if phone else "computer"]
			check(rects.has("back") and rects.has("copylog") and rects.has("controls") == (not phone), "%s: Back and Copy log, and Controls only on a computer" % tag)
			var bad := ""; var ids: Array = rects.keys()
			for i in ids.size():
				var a: Rect2 = rects[ids[i]]
				if a.size.y < 48.0 or a.size.x < 96.0 or a.position.x < 0.0 or a.end.x > v.x or a.end.y > v.y or a.position.y < panel_end: bad += " " + str(ids[i])
				for j in range(i + 1, ids.size()): if a.intersects(rects[ids[j]]): bad += " %s/%s overlap" % [ids[i], ids[j]]
			check(bad == "", "%s: every button is 48+ tall, on screen, under the panel, and none overlap (%s)" % [tag, bad])
		t.queue_free()

func test_pressing_copy_log_says_copied_and_nothing_else_changes() -> void:
	var t := TitleScreen.new()
	t.size = Vector2(1024, 576)
	tree_root.add_child(t)
	t._build_settings()
	var n := t.btns.size()
	t._press("copylog")
	var label := ""
	for b in t.btns: if b.id == "copylog": label = b.label
	check(label == "Copied" and t.btns.size() == n and t.mode == "settings", "the button says Copied; the screen is still Settings")
	t._press("back")
	t._build_settings()
	for b in t.btns: if b.id == "copylog": label = b.label
	check(label == "Copy log", "coming back to Settings resets the label")
	t.queue_free()
