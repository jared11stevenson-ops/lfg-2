extends "res://tests/test_case.gd"
## The on-screen report of a run that did not finish (main.gd): found by tools/crash_report_shot.gd, which showed it was freed about a second after launch and that a tap on its
## buttons also reached the title's buttons underneath.

func test_the_report_text_has_the_device_and_the_last_lines() -> void:
	var m: GDScript = load("res://main.gd")
	var t: String = m.report_text("12:00:16  alive fps=19 nodes=2150", "Device: Pixel | Android 14 | GPU: Mali")
	check(t.contains("did not finish") and t.contains("Device: Pixel") and t.contains("fps=19 nodes=2150"), "the text names the problem, the device and the log lines")
	check(t.begins_with("ASCENDANT:"), "and starts with the game's name so a pasted copy is recognisable")

func test_the_title_ignores_input_while_the_report_is_up() -> void:
	var t := TitleScreen.new()
	t.size = Vector2(1024, 576)
	tree_root.add_child(t)
	t._build_title()
	var rect := Rect2()
	for b in t.btns: if b.id == "settings": rect = b.rect
	check(rect.size.x > 0.0, "the title has a Settings button")
	var ev := InputEventMouseButton.new(); ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = true; ev.position = rect.get_center()
	TitleScreen.blocked = true
	t._input(ev)
	check(t.mode == "title", "a tap while the report is up does not reach the title's buttons")
	TitleScreen.blocked = false
	t._input(ev)
	check(t.mode == "settings", "once the report is closed the same tap opens Settings")
	t.queue_free()
