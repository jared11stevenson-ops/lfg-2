extends SceneTree
## Touch "monkey": random taps, drags and holds (synthetic screen touches only) through several runs of different animals, like Android's adb monkey, to shake out script errors and
## soft-locks. Counts what it did and prints progress; the caller greps the output for SCRIPT ERROR. Usage (xvfb, phone-shaped window):
##   xvfb-run -a -s "-screen 0 2560x1200x24" godot --path . --rendering-driver opengl3 --resolution 1920x1080 -s tools/touch_monkey.gd -- --touch ROUNDS SECONDS_PER_ROUND SEED
var main: Node
var rng := RandomNumberGenerator.new()
var finger := 100
var counts := {"tap_btn": 0, "tap_any": 0, "drag": 0, "hold": 0, "pause": 0, "panel_pad": 0}
func wait_s(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0: await process_frame
func _win(pos: Vector2) -> Vector2: return root.get_final_transform() * pos
func _ev(pos: Vector2, pressed: bool, idx: int) -> void:
	var e := InputEventScreenTouch.new(); e.index = idx; e.position = _win(pos); e.pressed = pressed
	Input.parse_input_event(e); Input.flush_buffered_events()
func _drag(pos: Vector2, idx: int) -> void:
	var e := InputEventScreenDrag.new(); e.index = idx; e.position = _win(pos)
	Input.parse_input_event(e); Input.flush_buffered_events()
func view() -> Vector2: return root.get_visible_rect().size
func tap_at(p: Vector2) -> void:
	finger += 1; _ev(p, true, finger); await wait_s(0.08); _ev(p, false, finger)
func play_ok() -> bool: return main.play != null and is_instance_valid(main.play) and main.title == null
func one_action() -> void:
	var pl: PlayScene = main.play
	var r := rng.randf()
	if pl.touch == null or not is_instance_valid(pl.touch): await wait_s(0.3); return
	var btns: Array = pl.touch.btns.filter(func(b): return pl.touch._visible_btn(b))
	if r < 0.33 and not btns.is_empty():
		var b: Dictionary = btns[rng.randi() % btns.size()]
		if str(b["id"]) == "pause" and rng.randf() < 0.7: return          # pausing every few seconds would starve the run: keep it rarer
		counts["tap_btn"] += 1
		if str(b["id"]) == "snap": return                                # writes a photo file: skip
		await tap_at((b["c"] as Vector2) + Vector2(rng.randf_range(-6, 6), rng.randf_range(-6, 6)))
	elif r < 0.55:
		counts["tap_any"] += 1
		await tap_at(Vector2(rng.randf_range(0, view().x), rng.randf_range(0, view().y)))
	elif r < 0.78:
		counts["drag"] += 1
		finger += 1
		var o := Vector2(rng.randf_range(60, view().x * 0.4), rng.randf_range(300, view().y - 60))
		_ev(o, true, finger)
		var dir := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30, 120)
		for i in 5: _drag(o + dir * float(i + 1) / 5.0, finger); await wait_s(0.1)
		await wait_s(rng.randf_range(0.2, 1.2)); _ev(o + dir, false, finger)
	elif r < 0.93 and not btns.is_empty():
		counts["hold"] += 1
		var hb: Array = btns.filter(func(b): return str(b["kind"]) == "hold")
		if hb.is_empty(): return
		var b2: Dictionary = hb[rng.randi() % hb.size()]
		finger += 1; _ev(b2["c"], true, finger); await wait_s(rng.randf_range(0.3, 1.8)); _ev(b2["c"], false, finger)
	else:
		counts["panel_pad"] += 1
		for b3 in btns: if str(b3["id"]).begins_with("pk_") and rng.randf() < 0.3: await tap_at(b3["c"]); return
func mem_line(tag: String) -> void:
	print("MEM %s: static=%.0f MB nodes=%d objects=%d orphans=%d tex=%.0f MB fps=%d tick=%d" % [tag, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_COUNT)), int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, int(Performance.get_monitor(Performance.TIME_FPS)), main.play.sim.tick if main.play != null and main.play.sim != null else -1])
func start_round(i: int) -> void:
	var archs: Array = Archetypes.LIST
	var a: Dictionary = archs[rng.randi() % archs.size()]
	var modes := ["origins", "head_start", "seven"]
	var m: String = modes[rng.randi() % modes.size()]
	var sd := rng.randi() % 100000
	print("ROUND %d: seed=%d animal=%s mode=%s" % [i, sd, a["id"], m])
	if main.title == null: main._show_title(); await wait_s(1.0)
	main._on_start_new(sd, str(a["id"]), 120, m)
	var t0 := Time.get_ticks_msec()
	while (main.title != null or main.play == null or not is_instance_valid(main.play.player)) and Time.get_ticks_msec() - t0 < 90000: await process_frame
func _initialize() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	var nums: Array = args.filter(func(a): return str(a).is_valid_int())
	var rounds := int(nums[0]) if nums.size() > 0 else 3
	var secs := float(nums[1]) if nums.size() > 1 else 20.0
	rng.seed = int(nums[2]) if nums.size() > 2 else 1
	var fast := nums.size() > 3 and int(nums[3]) > 0          # 4th number: 1 = keep the world at its top speed (a long-world soak; use with --headless)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait_s(5.0)
	for i in rounds:
		await start_round(i + 1)
		await wait_s(1.5)
		var t0 := Time.get_ticks_msec()
		var alive_checks := 0
		var next_mem := 0.0
		mem_line("round %d start" % (i + 1))
		if fast: main.play.speed_idx = PlayScene.SPEEDS.size() - 1
		while Time.get_ticks_msec() - t0 < secs * 1000.0:
			if Time.get_ticks_msec() - t0 >= next_mem * 1000.0 and secs >= 120.0:
				next_mem += 60.0; mem_line("t=%ds" % int((Time.get_ticks_msec() - t0) / 1000.0))
			if main.title != null or main.play == null: break
			if main.pause_ui != null:                                  # the pause menu is up (the craft screen also pauses the tree, but it is not this)
				counts["pause"] += 1
				if rng.randf() < 0.5: main._pause_action("resume")
				else: await tap_at(Vector2(rng.randf_range(0, view().x), rng.randf_range(0, view().y)))
				await wait_s(0.3); continue
			if main.play.craft_ui != null and rng.randf() < 0.06:
				counts["craft_close"] = int(counts.get("craft_close", 0)) + 1
				main.play.craft_ui._press("close", 1); await wait_s(0.3); continue
			if main.end_ui != null: main._end_action("title"); break
			if fast and main.play != null: main.play.speed_idx = PlayScene.SPEEDS.size() - 1
			await one_action()
			await wait_s(rng.randf_range(0.05, 0.3))
		print("  round %d done: gen=%d player_alive=%s death_card=%s paused=%s counts=%s" % [i + 1, main.play.generation if main.play else -1, str(is_instance_valid(main.play.player)) if main.play else "n/a", str(not main.play.death_card.is_empty()) if main.play else "n/a", str(paused), str(counts)])
		if main.pause_ui != null: main._pause_action("resume")
		if main.play != null and main.title == null: main._pause_action("title"); await wait_s(1.5)
	print("MONKEY DONE ", counts)
	quit()
