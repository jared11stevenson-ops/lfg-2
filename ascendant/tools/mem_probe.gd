extends SceneTree
## Memory at the title, after a new world is made, and after a minute of play: godot --headless --path . -s tools/mem_probe.gd [-- --touch]  (or under xvfb with a GL driver)
## Prints VmRSS / VmHWM (what Android's low-memory killer looks at), Godot's static memory, and texture / buffer memory where the renderer reports it.
func wait_s(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0: await process_frame
func proc_kb(key: String) -> int:
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)
	if f == null: return -1
	while not f.eof_reached():
		var l := f.get_line()
		if l.begins_with(key): return int(l.split(" ", false)[1])
	return -1
func report(tag: String) -> void:
	print("MEM %-14s RSS %4d MB  peak %4d MB  static %4d MB  tex %4d MB  buf %4d MB  nodes %d  objects %d" % [tag, proc_kb("VmRSS:") / 1024, proc_kb("VmHWM:") / 1024,
		int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0), int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0),
		int(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_COUNT))])
func _initialize() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	report("scene added")
	await wait_s(6.0); report("title +6s")
	main._on_start_new(7, "rook", 40, "origins")
	var t0 := Time.get_ticks_msec()
	while main.title != null and Time.get_ticks_msec() - t0 < 90000: await process_frame
	print("MEM world made in %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	report("world made")
	await wait_s(30.0); report("play +30s")
	await wait_s(60.0); report("play +90s")
	quit()
