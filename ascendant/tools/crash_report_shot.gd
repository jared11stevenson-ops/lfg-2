extends SceneTree
## The last-run report after an unclean exit, on a phone: fakes a crash flag and a run log, boots the real Main with --touch, looks at the report (PREFIX_report.png), taps COPY
## (checks the clipboard) and CLOSE with synthetic touches, and checks the title is usable afterwards. Linux only (it writes the game's user:// files and removes them).
## Usage: xvfb-run -a -s "-screen 0 2560x1200x24" godot --path . --rendering-driver opengl3 --resolution 2160x1080 -s tools/crash_report_shot.gd -- --touch PREFIX
var finger := 0
func wait_s(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0: await process_frame
func tap(pos: Vector2) -> void:
	finger += 1
	for pressed in [true, false]:
		var e := InputEventScreenTouch.new(); e.index = finger; e.position = root.get_final_transform() * pos; e.pressed = pressed
		Input.parse_input_event(e); Input.flush_buffered_events()
		await wait_s(0.15)
func buttons(n: Node, out: Array) -> void:
	if n is Button: out.append(n)
	for c in n.get_children(): buttons(c, out)
func _initialize() -> void:
	var pre := "/tmp/crs"
	for a in OS.get_cmdline_user_args(): if not a.begins_with("--"): pre = a
	var lines := ["12:00:01  ---- start, Godot 4.7-stable, Mali-G78, Android", "12:00:01  mobile boot: world generated", "12:00:02  mobile boot: world stepped", "12:00:02  stage: title built",
		"12:00:05  alive fps=58 nodes=480 mem=182MB vram=96MB stage=title lite=false", "12:00:06  stage: generation start seed=7 arch=vole ticks=120 mode=origins",
		"12:00:14  stage: world generated, building the play scene", "12:00:15  alive fps=21 nodes=2100 mem=340MB vram=140MB stage=play lite=false", "12:00:16  alive fps=19 nodes=2150 mem=351MB vram=141MB stage=play lite=false"]
	var f := FileAccess.open("user://ascendant_run.log", FileAccess.WRITE); for l in lines: f.store_line(l)
	f.close()
	var g := FileAccess.open("user://running.flag", FileAccess.WRITE); g.store_string("1"); g.close()
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait_s(5.0)
	root.get_viewport().get_texture().get_image().save_png(pre + "_report.png")
	var bs: Array = []
	buttons(main, bs)
	print("buttons found: ", bs.size(), " ", bs.map(func(b): return b.text))
	var copy: Button = null; var close: Button = null
	for b in bs:
		if b.text == "COPY": copy = b
		if b.text == "CLOSE": close = b
	if copy == null or close == null:
		print("REPORT FAIL: buttons missing"); quit(); return
	await tap(copy.global_position + copy.size * 0.5)
	await wait_s(0.3)
	var clip := DisplayServer.clipboard_get()
	print("REPORT copy: text=", copy.text, " clipboard starts: ", clip.substr(0, 60).replace("\n", " | "), " has_last_line=", clip.contains("fps=19"))
	await tap(close.global_position + close.size * 0.5)
	await wait_s(0.6)
	print("REPORT close: copy button freed=", not is_instance_valid(copy), " title up=", main.title != null)
	root.get_viewport().get_texture().get_image().save_png(pre + "_after.png")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://ascendant_run.log")); DirAccess.remove_absolute(ProjectSettings.globalize_path("user://running.flag"))
	quit()
