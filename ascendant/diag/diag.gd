extends Control
## ASCENDANT diagnostics. This is a SEPARATE app on the phone (package com.ascendant.diag): the export preset "AndroidDiag" carries the custom feature "diag",
## and project.godot swaps the main scene to this one for that feature only. The real game's boot path is not touched.
##
## Why it exists: nobody can read a crash log on the phone, and "it crashes" does not say where. This screen runs the real boot steps ONE AT A TIME.
## Before each step it writes "running" to disk; if the app dies, the next launch finds "running", says which step killed it, and carries on with the next step.
## Tap RUN ALL, and re-open the app after every crash until it says DONE.
##
## Game classes are only reached through load(path) so a broken game script fails ONE step instead of this whole screen (no class_name of the game is named here).

const VERSION := 3
const STATE := "user://diag_state.cfg"
const PROGRESS := "user://diag_progress.txt"
## id, title, what it exercises
const STAGES: Array = [
	["engine", "Engine and device", "reads device and graphics information"],
	["frames", "Frame pacing", "90 empty frames: how fast the phone draws"],
	["textures", "Textures", "makes and draws a 2048 px texture, loads the game's images"],
	["scripts", "Game scripts", "compiles every game script, one per step"],
	["audio_gen", "Sound generation", "builds the game's procedural sounds"],
	["audio_play", "Sound output", "plays a tone, then the game's sound bank"],
	["world", "World simulation", "generates the world and steps it 30 times"],
	["backdrop", "Title backdrop", "builds the live backdrop scene the title shows"],
	["title", "Title screen", "builds the title screen"],
	["run", "A run", "starts a run with touch controls for about 3 seconds"],
	["newworld", "New world and save", "the real New World path: slices, founding, save and read back"],
	["exits", "Why the app closed", "asks Android for its record of this app's earlier exits (crash signal, memory, closed by you)"],
]
const SLICE_SCRIPT_DIRS := ["res://core", "res://game", "res://ui", "res://sim", "res://art", "res://art3d", "res://net"]

var state_path := STATE
var progress_path := PROGRESS
var st: Dictionary = {}             # id -> {"s": status, "ms": int, "n": note}
var auto := false                   # RUN ALL pressed: keep going on its own after a restart
var paused_in := ""                 # stage that was running when the app was sent to the background
var launches := 0
var busy := false
var info: Array = []                # device lines
var banner := ""                    # what happened last time / now
var banner_warn := false
var auto_wait := -1.0               # seconds left before an automatic continue
var buttons: Array = []             # [{id, rect, label}]
var scratch: Node = null            # container for the nodes a stage builds
var last_marker := ""
var exit_lines: Array = []           # Android's record of the app's last exits (filled by the "exits" step, kept across restarts, printed in the report)
var game_flag := "user://running.flag"          # the game's own "still running" marker (same app data: START GAME runs the real game in this app)
var game_log := "user://ascendant_run.log"
var game_boot := "user://boot_level.cfg"
var game_note: Array = []                       # shown when the game itself stopped last time

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if is_inside_tree(): get_window().content_scale_size = Vector2i(1024, 576)
	load_state()
	var crashed := detect_crash()
	gather_info()
	read_game_report()
	var rearmed := false
	if (crashed != "" or not game_note.is_empty()) and str(st["exits"]["s"]) in ["ok", "failed"]:
		st["exits"] = {"s": "pending", "ms": 0, "n": "the app closed again: tap RUN ALL or NEXT STEP to read why"}          # the record has a new entry
		rearmed = true
	if crashed != "":
		banner = "Last time the app died during: %s. Marked as CRASHED; the next step continues from here." % title_of(crashed); banner_warn = true
	elif launches <= 1: banner = "Tap RUN ALL. If the app closes by itself, open it again: it continues where it stopped."
	else: banner = "Welcome back. Tap RUN ALL to continue, or RESET to start over."
	if rearmed: banner += "  RUN ALL reads why."
	if auto and next_pending() != "":
		auto_wait = 3.0; banner += "  Continuing in 3 s (tap to stop)."
	save_state()
	queue_redraw()
	print("ASCENDANT diag screen up (launch %d)" % launches)
	if "--diag-auto" in OS.get_cmdline_user_args(): _auto_for_computer()

# ---------------------------------------------------------------- state (pure logic, tested)
func title_of(id: String) -> String:
	for s in STAGES: if s[0] == id: return s[1]
	return id

func blank_state() -> void:
	st.clear()
	for s in STAGES: st[s[0]] = {"s": "pending", "ms": 0, "n": ""}
	auto = false; paused_in = ""

func load_state() -> void:
	blank_state()
	var c := ConfigFile.new()
	if c.load(state_path) != OK:
		launches = 1; return
	launches = int(c.get_value("diag", "launches", 0)) + 1
	auto = bool(c.get_value("diag", "auto", false)); paused_in = str(c.get_value("diag", "paused_in", ""))
	for s in STAGES:
		var id: String = s[0]
		st[id] = {"s": str(c.get_value(id, "s", "pending")), "ms": int(c.get_value(id, "ms", 0)), "n": str(c.get_value(id, "n", ""))}
	var ex: Variant = c.get_value("diag", "exits", [])
	exit_lines = (ex as Array).duplicate() if ex is Array else []
	last_marker = FileAccess.get_file_as_string(progress_path).strip_edges() if FileAccess.file_exists(progress_path) else ""

func save_state() -> void:
	var c := ConfigFile.new()
	c.set_value("diag", "version", VERSION); c.set_value("diag", "launches", launches); c.set_value("diag", "auto", auto); c.set_value("diag", "paused_in", paused_in); c.set_value("diag", "exits", exit_lines)
	for s in STAGES:
		var id: String = s[0]
		c.set_value(id, "s", st[id]["s"]); c.set_value(id, "ms", st[id]["ms"]); c.set_value(id, "n", st[id]["n"])
	c.save(state_path)

## A stage still marked "running" at launch means the previous process died inside it. (If the app was only sent to the background, it goes back to pending instead.)
func detect_crash() -> String:
	var found := ""
	for s in STAGES:
		var id: String = s[0]
		if st[id]["s"] != "running": continue
		if id == paused_in:
			st[id] = {"s": "pending", "ms": 0, "n": "interrupted by leaving the app"}
		else:
			st[id]["s"] = "crashed"
			st[id]["n"] = ("last marker: " + last_marker) if last_marker != "" else "the app died during this step"
			found = id
	paused_in = ""
	return found

## START GAME runs the real game inside this app. If it stopped without closing cleanly, its flag file is still there: show its last log lines.
func read_game_report() -> void:
	game_note.clear()
	if not FileAccess.file_exists(game_flag): return
	var stage := "unknown"
	var c := ConfigFile.new()
	if c.load(game_boot) == OK: stage = "%s (careful level %d)" % [str(c.get_value("b", "stage", "?")), int(c.get_value("b", "level", 0))]
	game_note.append("The GAME stopped last time. Boot stage: " + stage)
	if FileAccess.file_exists(game_log):
		var lines := FileAccess.get_file_as_string(game_log).strip_edges().split("\n")
		for ln in lines.slice(maxi(0, lines.size() - 6)): game_note.append(str(ln).left(78))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game_flag))     # report it once

func next_pending() -> String:
	for s in STAGES: if st[s[0]]["s"] == "pending": return s[0]
	return ""

func counts() -> Dictionary:
	var d := {"ok": 0, "failed": 0, "crashed": 0, "pending": 0}
	for s in STAGES:
		var k: String = st[s[0]]["s"]
		if d.has(k): d[k] += 1
	return d

func verdict() -> String:
	var c := counts()
	if c["pending"] > 0: return "%d of %d steps done" % [STAGES.size() - int(c["pending"]), STAGES.size()]
	if c["crashed"] > 0 or c["failed"] > 0: return "DONE: %d step(s) crashed, %d failed. Copy the report and send it." % [c["crashed"], c["failed"]]
	return "DONE: every step passed. The crash is not in the start-up: it happens while playing. Tell me what you were doing when it closed."

func report() -> String:
	var l: PackedStringArray = []
	l.append("ASCENDANT diag v%d (launch %d)" % [VERSION, launches])
	for x in info: l.append(str(x))
	for s in STAGES:
		var id: String = s[0]
		l.append("%-10s %-8s %5d ms  %s" % [id, str(st[id]["s"]).to_upper(), int(st[id]["ms"]), st[id]["n"]])
	if last_marker != "": l.append("last marker: " + last_marker)
	for g in game_note: l.append("game: " + str(g))
	if not exit_lines.is_empty():
		l.append("Android's record of this app's earlier exits (newest first):")
		for x in exit_lines: l.append(str(x))
	l.append(verdict())
	return "\n".join(l)

func progress(marker: String) -> void:
	var f := FileAccess.open(progress_path, FileAccess.WRITE)
	if f != null: f.store_string(marker); f.close()
	last_marker = marker

func gather_info() -> void:
	info.clear()
	var vi := Engine.get_version_info()
	info.append("Godot %s  (%s)" % [vi["string"], Engine.get_architecture_name()])
	info.append("%s %s   model: %s" % [OS.get_name(), OS.get_version(), OS.get_model_name()])
	info.append("CPU: %s x%d" % [OS.get_processor_name(), OS.get_processor_count()])
	var mem := OS.get_memory_info()
	info.append("Memory: %d MB physical, %d MB free" % [int(mem.get("physical", 0)) / 1048576, int(mem.get("free", 0)) / 1048576])
	info.append("GPU: %s (%s)" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor()])
	info.append("Graphics API: %s" % RenderingServer.get_video_adapter_api_version())
	info.append("Renderer: %s" % str(ProjectSettings.get_setting("rendering/renderer/rendering_method")))
	info.append("Screen %s  window %s  dpi %d" % [str(DisplayServer.screen_get_size()), str(DisplayServer.window_get_size()), DisplayServer.screen_get_dpi()])
	info.append("Safe area: %s" % str(DisplayServer.get_display_safe_area()))
	info.append("Touchscreen: %s   mobile: %s   android: %s" % [str(DisplayServer.is_touchscreen_available()), str(OS.has_feature("mobile")), str(OS.has_feature("android"))])
	info.append("Audio: %d Hz, device %s" % [int(AudioServer.get_mix_rate()), AudioServer.get_output_device()])
	info.append("Locale: %s" % OS.get_locale())

# ---------------------------------------------------------------- running steps
func run_stage(id: String) -> void:
	if busy: return
	busy = true; auto_wait = -1.0
	st[id] = {"s": "running", "ms": 0, "n": ""}
	save_state(); progress("start " + id)
	banner = "Running: %s ..." % title_of(id); banner_warn = false
	var t0 := Time.get_ticks_msec()
	var res: Variant = await Callable(self, "_s_" + id).call()
	var note := str(res)
	var failed := note.begins_with("FAIL")
	if not failed: note += "  [memory %d MB]" % int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)
	st[id] = {"s": "failed" if failed else "ok", "ms": Time.get_ticks_msec() - t0, "n": note.trim_prefix("FAIL ")}
	progress("done " + id)
	if scratch != null: scratch.queue_free(); scratch = null
	busy = false
	banner = "%s: %s" % [title_of(id), "FAILED" if failed else "ok"]; banner_warn = failed
	if next_pending() == "": auto = false
	save_state(); queue_redraw()

func run_all() -> void:
	auto = true; save_state()
	while auto and next_pending() != "":
		await run_stage(next_pending())
		await get_tree().process_frame
	auto = false; save_state()
	banner = "Finished."; banner_warn = counts()["crashed"] > 0 or counts()["failed"] > 0

## Test hook for a computer: `-- --diag-auto` runs every step, prints the report and quits.
func _auto_for_computer() -> void:
	await run_all()
	print(report())
	get_tree().quit()

func new_scratch() -> Node:
	scratch = Node.new(); add_child(scratch); return scratch

func frames(n: int) -> Dictionary:
	var worst := 0; var total := 0
	var last := Time.get_ticks_msec()
	for i in n:
		await get_tree().process_frame
		var now := Time.get_ticks_msec(); var d := now - last; last = now
		total += d; worst = maxi(worst, d)
	return {"avg": float(total) / maxf(n, 1), "worst": worst}

func fmt(d: Dictionary) -> String:
	return "avg %.1f ms (%d fps), worst %d ms" % [d["avg"], int(1000.0 / maxf(d["avg"], 1.0)), d["worst"]]

func _s_engine() -> String:
	gather_info()
	await get_tree().process_frame
	return "%s, %s" % [OS.get_name(), RenderingServer.get_video_adapter_name()]

func _s_frames() -> String:
	return fmt(await frames(90))

func _s_textures() -> String:
	var sc := new_scratch()
	progress("texture: image 2048")
	var img := Image.create(2048, 2048, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.5, 0.3))
	for i in 16: img.fill_rect(Rect2i(i * 128, i * 100, 128, 128), Color.from_hsv(float(i) / 16.0, 0.8, 0.9))
	progress("texture: upload 2048")
	var tex := ImageTexture.create_from_image(img)
	var tr := TextureRect.new(); tr.texture = tex; tr.size = Vector2(64, 64); tr.position = Vector2(-9000, 0); sc.add_child(tr)
	await get_tree().process_frame; await get_tree().process_frame
	var n := 0
	for dir in ["res://art", "res://art3d"]:
		for path in scan(dir, ["png", "webp", "jpg", "svg"]):
			progress("texture: load " + path)
			var t: Resource = load(path)
			if t == null: return "FAIL could not load " + path
			n += 1
	await get_tree().process_frame
	return "2048 texture ok" + (", %d game images loaded" % n if n > 0 else " (the game draws everything in code)")

func _s_scripts() -> String:
	var all: Array = ["res://main.gd"]
	for d in SLICE_SCRIPT_DIRS: all.append_array(scan(d, ["gd"]))
	var bad: PackedStringArray = []
	var i := 0
	for path in all:
		progress("script: " + path)
		var s: Resource = load(path)
		if s == null or (s is GDScript and not (s as GDScript).can_instantiate()):          # a script with a compile error loads as null or cannot be instantiated
			bad.append(path)
		i += 1
		if i % 4 == 0: await get_tree().process_frame
	if not bad.is_empty(): return "FAIL %d of %d scripts did not load: %s" % [bad.size(), all.size(), ", ".join(bad.slice(0, 6))]
	return "%d scripts compiled" % all.size()

func _s_audio_gen() -> String:
	var synth: GDScript = load("res://core/synth.gd")
	var t0 := Time.get_ticks_msec(); var n := 0
	for kind in ["bite", "hit", "swing", "step", "chirp", "chime", "click", "death", "wind", "water"]:
		progress("sound: " + kind)
		var w: Variant = synth.call("make", kind)
		if w == null: return "FAIL no sound for " + kind
		n += 1
		await get_tree().process_frame
	return "%d sounds built in %d ms" % [n, Time.get_ticks_msec() - t0]

func _s_audio_play() -> String:
	var sc := new_scratch()
	progress("audio: tone")
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = 22050; w.stereo = false
	var b := PackedByteArray(); b.resize(22050 / 2 * 2)
	for i in 22050 / 2: b.encode_s16(i * 2, int(sin(TAU * 440.0 * float(i) / 22050.0) * 8000.0 * minf(1.0, float(22050 / 2 - i) / 2000.0)))
	w.data = b
	var p := AudioStreamPlayer.new(); p.stream = w; p.volume_db = -12.0; sc.add_child(p); p.play()
	await get_tree().create_timer(0.7).timeout
	progress("audio: bank")
	var synth: GDScript = load("res://core/synth.gd")
	var bank_cls: GDScript = synth.get_script_constant_map()["Bank"]
	var bank: Node = bank_cls.new(); sc.add_child(bank)
	await get_tree().create_timer(0.5).timeout
	bank.call("play", "click", 0.5, 1.0)
	await get_tree().create_timer(0.3).timeout
	return "tone and the sound bank ran (mix %d Hz)" % int(AudioServer.get_mix_rate())

func make_sim(steps: int, seed_: int = 7) -> Variant:
	var sim: Variant = load("res://sim/ecosim.gd").new()
	progress("world: generate")
	sim.call("generate", seed_)
	for i in steps:
		progress("world: step %d" % i)
		sim.call("step")
		if i % 3 == 2: await get_tree().process_frame
	return sim

func _s_world() -> String:
	var t0 := Time.get_ticks_msec()
	var sim: Variant = load("res://sim/ecosim.gd").new()
	progress("world: generate")
	sim.call("generate", 7)
	var t1 := Time.get_ticks_msec()
	var worst := 0
	for i in 30:
		progress("world: step %d" % i)
		var a := Time.get_ticks_msec(); sim.call("step"); worst = maxi(worst, Time.get_ticks_msec() - a)
		if i % 3 == 2: await get_tree().process_frame
	return "generated in %d ms, 30 steps in %d ms (slowest step %d ms)" % [t1 - t0, Time.get_ticks_msec() - t1, worst]

func _s_backdrop() -> String:
	var sc := new_scratch()
	var sim: Variant = await make_sim(5)
	progress("backdrop: build scene")
	var play: Node = load("res://game/play.gd").new()
	play.set("autoplay_input", false)
	sc.add_child(play)
	await get_tree().process_frame
	progress("backdrop: start_from_sim")
	play.call("start_from_sim", sim, "", true)
	await get_tree().process_frame
	progress("backdrop: frames")
	var f := await frames(60)
	return "built; " + fmt(f)

func _s_title() -> String:
	var sc := new_scratch()
	progress("title: build")
	var ts: Node = load("res://ui/title.gd").new()
	var cl := CanvasLayer.new(); cl.layer = 50; sc.add_child(cl); cl.add_child(ts)
	await get_tree().process_frame
	progress("title: frames")
	var f := await frames(30)
	return "built; " + fmt(f)

func _s_run() -> String:
	var sc := new_scratch()
	var touch: GDScript = load("res://core/touch.gd")
	touch.set("active", true)
	var sim: Variant = await make_sim(30, 1)
	progress("run: launch")
	var play: Node = load("res://game/play.gd").new()
	sc.add_child(play)
	await get_tree().process_frame
	progress("run: start_from_sim")
	play.call("start_from_sim", sim, "vole")
	await get_tree().process_frame
	progress("run: frames")
	var f := await frames(180)
	var alive: bool = is_instance_valid(play.get("player")) and play.get("player") != null
	return "%s; player %s" % [fmt(f), "alive" if alive else "MISSING"]

## Android's own record of how this app's earlier runs ended (core/exit_info.gd; Android 11+; the Java calls are untested on a phone, a failing call is named in the report).
func _s_exits() -> String:
	exit_lines.clear()
	var ei: GDScript = load("res://core/exit_info.gd")
	progress("exits: ask Android")
	var recs: Variant = ei.call("recent", 5)
	if not (recs is Array) or (recs as Array).is_empty(): return "not an Android phone: there is nothing to read"
	progress("exits: format")
	var lines: Variant = ei.call("report_lines", recs, 2, 10)
	exit_lines = (lines as Array).duplicate() if lines is Array else []
	var first: Dictionary = (recs as Array)[0]
	return ("%d record(s); newest: %s" % [(recs as Array).size(), str(ei.call("one_line", first)).left(70)]) if bool(first.get("ok", false)) else str(ei.call("one_line", first)).left(90)

## What tapping New World does: generate in 8 ms slices across frames, found the people, build the play scene, write a save and read it back.
func _s_newworld() -> String:
	var sc := new_scratch()
	var sim: Variant = load("res://sim/ecosim.gd").new()
	progress("newworld: generate")
	sim.call("generate", 3)
	var target := 40
	while int(sim.get("tick")) < target or bool(sim.get("stepping")):
		var t0 := Time.get_ticks_usec()
		while (int(sim.get("tick")) < target or bool(sim.get("stepping"))) and Time.get_ticks_usec() - t0 < 8000:
			if not bool(sim.get("stepping")): sim.call("step_begin")
			progress("newworld: slice at tick %d" % int(sim.get("tick")))
			sim.call("step_slice", maxi(8000 - (Time.get_ticks_usec() - t0), 500))
		await get_tree().process_frame
	progress("newworld: found a people")
	load("res://core/scenario.gd").call("apply", sim, "origins", "vole")
	var play: Node = load("res://game/play.gd").new()
	sc.add_child(play)
	await get_tree().process_frame
	progress("newworld: start_from_sim")
	play.call("start_from_sim", sim, "vole")
	await get_tree().process_frame
	progress("newworld: save")
	var sg: GDScript = load("res://core/save_game.gd")
	var ok: bool = sg.call("write", "diag_test", play)
	if not ok: return "FAIL the save could not be written"
	var size := FileAccess.get_file_as_bytes(sg.call("path", "diag_test")).size()
	progress("newworld: read back")
	var d: Dictionary = sg.call("read", "diag_test")
	sg.call("delete", "diag_test")
	if d.is_empty(): return "FAIL the save could not be read back"
	return "world of %d ticks founded, saved (%d KB) and read back" % [int(sim.get("tick")), size / 1024]

## Files under a res:// folder, as the loader sees them (an exported game lists foo.gd.remap / foo.png.import for foo.gd / foo.png).
func scan(dir: String, exts: Array) -> Array:
	var out: Array = []
	var da := DirAccess.open(dir)
	if da == null: return out
	for f in da.get_files():
		var name := f
		if name.ends_with(".remap"): name = name.trim_suffix(".remap")
		elif name.ends_with(".import"): name = name.trim_suffix(".import")
		if name.get_extension() in exts and not out.has(dir.path_join(name)): out.append(dir.path_join(name))
	for sub in da.get_directories():
		out.append_array(scan(dir.path_join(sub), exts))
	return out

# ---------------------------------------------------------------- the screen
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and busy:
		for s in STAGES: if st[s[0]]["s"] == "running": paused_in = s[0]
		save_state()
	elif what == NOTIFICATION_APPLICATION_RESUMED: paused_in = ""

func _process(dt: float) -> void:
	if auto_wait > 0.0:
		auto_wait -= dt
		if auto_wait <= 0.0 and not busy: run_all()
	queue_redraw()

func _input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT): return
	if auto_wait > 0.0: auto_wait = -1.0; auto = false; save_state(); banner = "Stopped. Tap RUN ALL to continue."; return
	for b in buttons:
		if (b["rect"] as Rect2).has_point(ev.position): press(b["id"]); return

func press(id: String) -> void:
	if busy and id != "copy": return
	match id:
		"all": run_all()
		"next":
			var n := next_pending()
			if n != "": run_stage(n)
		"reset":
			blank_state(); save_state(); banner = "Everything reset."; banner_warn = false
		"copy":
			DisplayServer.clipboard_set(report()); banner = "Report copied. Paste it into your message to me."; banner_warn = false
		"game":
			if is_inside_tree(): get_tree().change_scene_to_file("res://main.tscn")

func _draw() -> void:
	var f := ThemeDB.fallback_font
	var vs := size if size.x > 10.0 else Vector2(1024, 576)
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.06, 0.07, 0.1))
	var m := 20.0
	draw_string(f, Vector2(m, 36), "ASCENDANT diagnostics", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.95, 0.85, 0.5))
	draw_string(f, Vector2(vs.x - m - 220, 36), "v%d   launch %d" % [VERSION, launches], HORIZONTAL_ALIGNMENT_RIGHT, 220, 15, Color(0.6, 0.65, 0.75))
	var y := 62.0
	for line in info:
		draw_string(f, Vector2(m, y), str(line), HORIZONTAL_ALIGNMENT_LEFT, 460, 14, Color(0.75, 0.8, 0.9)); y += 19.0
	y += 10.0
	var help: Array = ["How to use:", "1. Tap RUN ALL.", "2. If the app closes by itself, just open it again.", "    It carries on from the step that failed.", "3. At DONE, tap COPY REPORT and paste it to me."]
	if not game_note.is_empty(): help = game_note
	elif not exit_lines.is_empty(): help = []          # Android's answer is below instead (the how-to is no use to someone who got this far)
	for line in help:
		var warn: bool = not game_note.is_empty() and str(line) == str(game_note[0])
		draw_string(f, Vector2(m, y), str(line), HORIZONTAL_ALIGNMENT_LEFT, 470, 14 if (game_note.is_empty() or warn) else 11, Color(1.0, 0.55, 0.4) if warn else (Color(0.95, 0.85, 0.5) if str(line).begins_with("How") else Color(0.85, 0.9, 1.0))); y += 19.0 if (game_note.is_empty() or warn) else 15.0
	if not exit_lines.is_empty() and y < vs.y - 150.0:
		var room := int((vs.y - 122.0 - y) / 14.0)
		draw_multiline_string(f, Vector2(m, y + 4.0), "Android says: " + "\n".join(PackedStringArray(exit_lines.slice(0, 6))), HORIZONTAL_ALIGNMENT_LEFT, 470, 11, maxi(1, room), Color(0.95, 0.75, 0.5))
	var rx := 500.0
	var ry := 56.0
	for s in STAGES:
		var id: String = s[0]
		var status: String = st[id]["s"]
		var col := Color(0.55, 0.6, 0.7); var tag := "..."
		match status:
			"ok": col = Color(0.45, 0.9, 0.5); tag = "OK"
			"failed": col = Color(1.0, 0.6, 0.3); tag = "FAILED"
			"crashed": col = Color(1.0, 0.35, 0.35); tag = "CRASHED"
			"running": col = Color(1.0, 0.9, 0.4); tag = "RUNNING"
		draw_rect(Rect2(rx, ry, vs.x - rx - m, 30), Color(0.1, 0.12, 0.17))
		draw_rect(Rect2(rx, ry, 5, 30), col)
		draw_string(f, Vector2(rx + 12, ry + 14), str(s[1]), HORIZONTAL_ALIGNMENT_LEFT, 260, 16, Color(0.92, 0.94, 1.0))
		draw_string(f, Vector2(rx + 12, ry + 26), str(st[id]["n"]) if str(st[id]["n"]) != "" else str(s[2]), HORIZONTAL_ALIGNMENT_LEFT, vs.x - rx - 130, 11, Color(0.62, 0.68, 0.78))
		draw_string(f, Vector2(vs.x - m - 100, ry + 21), tag, HORIZONTAL_ALIGNMENT_RIGHT, 94, 16, col)
		ry += 32.0
	# message lines and buttons, fixed to the bottom edge
	draw_string(f, Vector2(m, vs.y - 112), banner, HORIZONTAL_ALIGNMENT_LEFT, vs.x - 2.0 * m, 15, Color(1.0, 0.7, 0.4) if banner_warn else Color(0.85, 0.9, 1.0))
	draw_string(f, Vector2(m, vs.y - 92), verdict(), HORIZONTAL_ALIGNMENT_LEFT, vs.x - 2.0 * m, 13, Color(0.65, 0.72, 0.85))
	buttons.clear()
	var labels := [["all", "RUN ALL"], ["next", "NEXT STEP"], ["copy", "COPY REPORT"], ["reset", "RESET"], ["game", "START GAME"]]
	var bw := (vs.x - 2.0 * m - 12.0 * 4.0) / 5.0
	for i in labels.size():
		var r := Rect2(m + i * (bw + 12.0), vs.y - 76.0, bw, 56.0)
		buttons.append({"id": labels[i][0], "rect": r})
		draw_rect(r, Color(0.16, 0.2, 0.3) if not (busy and labels[i][0] != "copy") else Color(0.11, 0.13, 0.18))
		draw_rect(r, Color(0.5, 0.6, 0.8), false, 2.0)
		draw_string(f, Vector2(r.position.x, r.position.y + 35), labels[i][1], HORIZONTAL_ALIGNMENT_CENTER, bw, 18, Color.WHITE)
