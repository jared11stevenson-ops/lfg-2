extends Node
## Flow: boot -> title (live simulated backdrop) -> new world (chunked history generation) -> play <-> pause -> title.
var stage: Node = null
var title: TitleScreen
var layer: CanvasLayer
var play: PlayScene
var gen_sim: EcoSim
var gen_target := 0
var gen_arch := ""
var gen_mode := "origins"
var paused := false
var pause_btns: Array = []
var pause_mode := false
var autosave_t := 0.0
var beat_t := 0.0
var safe_label: Label
const SENTINEL := "user://running.flag"          # exists while the game runs; still there at the next start means the last run died
const RUN_LOG := "user://ascendant_run.log"      # heartbeat for crash reports: the last lines show what the game was doing and how heavy it was

func _log(msg: String) -> void:
	var f := FileAccess.open(RUN_LOG, FileAccess.READ_WRITE if FileAccess.file_exists(RUN_LOG) else FileAccess.WRITE)
	if f == null: return
	f.seek_end(); f.store_line("%s  %s" % [Time.get_time_string_from_system(), msg]); f.close()

var up_t := 0.0
func _heartbeat(dt: float) -> void:
	beat_t += dt; up_t += dt
	if beat_t < (1.0 if up_t < 40.0 else 5.0): return
	beat_t = 0.0
	var lite := play != null and play.umwelt != null and play.umwelt.lite
	_log("alive fps=%d nodes=%d mem=%.0fMB vram=%.0fMB stage=%s lite=%s" % [Engine.get_frames_per_second(), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, "title" if title else "play", str(lite)])

const PHONE_VIEW := Vector2i(1024, 576)
var _prev_crashed := false
var prev_log_tail := ""
func _ready() -> void:
	_prev_crashed = FileAccess.file_exists(SENTINEL)
	if _prev_crashed and FileAccess.file_exists(RUN_LOG):
		var lines := FileAccess.get_file_as_string(RUN_LOG).strip_edges().split("\n")
		prev_log_tail = "\n".join(lines.slice(maxi(0, lines.size() - 12)))
	if FileAccess.file_exists(RUN_LOG) and FileAccess.get_file_as_bytes(RUN_LOG).size() > 200000: DirAccess.remove_absolute(ProjectSettings.globalize_path(RUN_LOG))
	if FileAccess.file_exists(SENTINEL):
		Settings.load_all(); Settings.safe_mode = true; Settings.save_all()
		_log("!! the previous run did not close cleanly: safe mode forced on")
	var sf := FileAccess.open(SENTINEL, FileAccess.WRITE)
	if sf != null: sf.store_string(str(Time.get_unix_time_from_system())); sf.close()
	_log("---- start, Godot %s, %s, %s" % [Engine.get_version_info()["string"], RenderingServer.get_video_adapter_name(), OS.get_name()])
	if is_inside_tree(): get_tree().quit_on_go_back = false          # Android Back / back swipe: _go_back() steps out of a screen instead of closing the game
	Settings.load_all(); Settings.apply(); _safe_seen = Settings.safe_mode
	if not Touch.wanted() and is_inside_tree(): get_viewport().msaa_2d = Viewport.MSAA_2X
	if Touch.wanted() and is_inside_tree(): get_window().content_scale_size = PHONE_VIEW       # everything 1.25x bigger on a phone screen
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("seed="):
			_direct_start(args); return
	if Touch.wanted(): _boot_mobile()
	else: _show_title()

## Phones are several times slower than a desktop: building the backdrop world in one go would block the main thread for seconds (Android then reports the app as not responding).
## So show a loading line at once and do the work in small slices across frames, with a lighter backdrop.
func _boot_mobile() -> void:
	var prev := Touch.boot_read()
	Touch.level = int(prev["level"])
	if prev["stage"] != "stable":
		Touch.level = mini(Touch.level + 1, 2)
		_log("!! last mobile launch stopped at '%s': fallback level %d" % [prev["stage"], Touch.level])
	Touch.boot_stage("start")
	AudioServer.set_bus_mute(0, Touch.level >= 2)
	get_viewport().msaa_2d = Viewport.MSAA_DISABLED
	var ll := Label.new(); ll.text = "Loading ASCENDANT..."; ll.position = Vector2(40, 40); ll.add_theme_font_size_override("font_size", 28)
	var cl := CanvasLayer.new(); cl.layer = 90; cl.add_child(ll); add_child(cl)
	_report_last_run(cl)
	await get_tree().process_frame
	await get_tree().process_frame
	_clear()
	if Touch.level >= 1:
		Touch.boot_stage("title-only"); _log("mobile boot: level %d, no backdrop world" % Touch.level)
		_finish_title(); cl.queue_free(); _stable_later(); return
	Touch.boot_stage("generate")
	var s := EcoSim.new(); s.generate(7)
	_log("mobile boot: world generated")
	for i in 30:
		s.step()
		if i % 3 == 2: ll.text = "Loading ASCENDANT... %d%%" % (i * 100 / 30); await get_tree().process_frame
	_log("mobile boot: world stepped")
	Touch.boot_stage("backdrop")
	play = PlayScene.new(); play.autoplay_input = false
	add_child(play)
	await get_tree().process_frame
	play.start_from_sim(s, "", true)
	_log("mobile boot: backdrop built")
	await get_tree().process_frame
	Touch.boot_stage("title")
	_finish_title()
	cl.queue_free()
	_stable_later()

## Three seconds of an undisturbed title screen counts as a good launch.
func _stable_later() -> void:
	await get_tree().create_timer(3.0).timeout
	var next := Touch.mark_stable()
	_log("mobile boot: stable at level %d (next launch level %d)" % [Touch.level, next])

## Pure: the text of the last-run report; COPY puts exactly this on the clipboard.
## The report's text label, `area` px. Word wrap is switched on BEFORE the size is set: a Label cannot be narrower than its unwrapped text, so the other way round (as it used to be) a long
## Device line made the label wider than the panel and the end of the line ran off it (run 40: found when the build number lengthened that line).
static func report_label(text: String, area: Vector2) -> Label:
	var lab := Label.new()
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lab.add_theme_font_size_override("font_size", 14); lab.clip_contents = true
	lab.text = text; lab.size = area
	return lab

static func report_text(tail: String, device: String, extra: String = "") -> String:
	return "ASCENDANT: the last run did not finish.\n%s\n%sLast log lines:\n%s" % [device, (extra + "\n") if extra != "" else "", tail]

## If the previous run died, keep the last lines of its log on screen until the player closes them, so they can be reported with a screenshot or with COPY and a paste (there is no
## computer to read the file on). It has its own layer: the loading layer it used to share is freed as soon as the title is up, about a second after launch, so it flashed past.
func _report_last_run(_cl: CanvasLayer) -> void:
	if not _prev_crashed or prev_log_tail == "": return
	var device := RunLog.device_line()          # the same line Settings > Copy log starts with
	var ex_raw = ExitInfo.newest_guarded()          # Android's own record of how the last run ended (phones only; the Java calls are unverified: the text says which step failed)
	var ex: Dictionary = ex_raw if ex_raw is Dictionary else {"ok": false, "note": "the exit-record code stopped with an error"}          # a failed Java call must never take the report down with it
	var ex_text := ExitInfo.summary(ex)
	if ex_text != "": _log("previous exit: " + ex_text.replace("\n", " | "))
	var full := report_text(prev_log_tail, device, ex_text)
	var holder: Array = [full]
	var vs := get_viewport().get_visible_rect().size
	var rl := CanvasLayer.new(); rl.layer = 95; add_child(rl)
	var dim := ColorRect.new(); dim.color = Color(0, 0, 0, 0.55); dim.size = vs; rl.add_child(dim)          # also takes the touches meant for the title behind it
	var box := ColorRect.new(); box.color = Color(0.07, 0.06, 0.12, 0.96); box.position = Vector2(24, 24); box.size = vs - Vector2(48, 48); rl.add_child(box)
	var lab := report_label(full + "\n\nSend a screenshot of this, or tap COPY and paste it into the chat.", Vector2(box.size.x - 40, box.size.y - 100))
	lab.position = box.position + Vector2(20, 14); rl.add_child(lab)
	var copy := Button.new(); copy.text = "COPY"; copy.position = Vector2(box.position.x + 20, box.position.y + box.size.y - 70); copy.size = Vector2(220, 56)
	var close := Button.new(); close.text = "CLOSE"; close.position = Vector2(box.position.x + 260, box.position.y + box.size.y - 70); close.size = Vector2(220, 56)
	for b in [copy, close]:
		b.add_theme_font_size_override("font_size", 22); rl.add_child(b)
		for st in ["normal", "hover", "pressed", "focus"]:
			var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.93, 0.85, 0.62) if st != "pressed" else Color(0.78, 0.62, 0.32); sb.set_corner_radius_all(6); b.add_theme_stylebox_override(st, sb)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(c, Color(0.15, 0.1, 0.12))
	TitleScreen.blocked = true
	copy.pressed.connect(func(): DisplayServer.clipboard_set(str(holder[0])); copy.text = "COPIED")
	close.pressed.connect(func(): TitleScreen.blocked = false; rl.queue_free())
	rl.tree_exited.connect(func(): TitleScreen.blocked = false)
	if bool(ex.get("ok", false)) and int(ex.get("reason", 0)) in ExitInfo.CRASH_LIKE: _add_trace(lab, holder, ex, device, ex_text)

## A native crash leaves a trace (Android 11+): a second after the report is up, read it, keep its readable strings (signal, libraries, functions), put them in the COPY text and a few of
## them on screen. Runs once, only after a native crash / signal / Java crash / not-responding exit; unverified on a phone.
func _add_trace(lab: Label, holder: Array, ex: Dictionary, device: String, ex_text: String) -> void:
	await get_tree().create_timer(1.0).timeout
	var lines := ExitInfo.trace_lines(ExitInfo.trace_bytes_guarded(ex), 24)
	if lines.is_empty(): _log("previous exit: no readable trace (or the trace read was skipped)"); return
	_log("previous exit trace: " + " | ".join(lines.slice(0, 6)))
	holder[0] = report_text(prev_log_tail, device, ex_text + "\nTrace (readable strings):\n" + "\n".join(lines))
	if is_instance_valid(lab):
		var tail6 := "\n".join(prev_log_tail.split("\n").slice(-6))
		lab.text = report_text(tail6, device, ex_text + "\nTrace (more in COPY):\n" + "\n".join(lines.slice(0, 6))) + "\n\nSend a screenshot of this, or tap COPY and paste it into the chat."

func _direct_start(args: PackedStringArray) -> void:
	var seed_ := 1; var arch := "vole"
	for a in args:
		if a.begins_with("seed="): seed_ = int(a.substr(5))
		if a.begins_with("species="): arch = a.substr(8)
	_begin_play_fresh(seed_, arch, 120)

func _exit_tree() -> void:
	if FileAccess.file_exists(SENTINEL): DirAccess.remove_absolute(ProjectSettings.globalize_path(SENTINEL))
	_log("clean exit")

func _clear() -> void:
	if play: play.queue_free(); play = null
	if layer: layer.queue_free(); layer = null
	title = null

func _show_title() -> void:
	_clear()
	# backdrop world: real simulation, observer camera
	var s := EcoSim.new(); s.generate(7)
	for i in (30 if Touch.wanted() else 70): s.step()          # a phone's own boot builds this backdrop from 30 steps; 70 steps in one go froze the screen for seconds when returning to the title
	play = PlayScene.new(); play.autoplay_input = false
	add_child(play)
	play.start_from_sim(s, "", true)
	_finish_title()

func _finish_title() -> void:
	layer = CanvasLayer.new(); layer.layer = 50; add_child(layer)
	title = TitleScreen.new()
	title.start_new.connect(_on_start_new); title.start_continue.connect(_on_continue); title.quit_game.connect(func(): get_tree().quit())
	layer.add_child(title)
	_log("stage: title built")
	var sl := Label.new(); sl.position = Vector2(16, 690); sl.add_theme_font_size_override("font_size", 13)
	sl.text = "Safe mode is ON (no screen effects, particles or music). F9 turns full effects on."
	if Touch.wanted():          # the phone view is 576 high: the desktop spot (y 690) is off the screen, and there is no F9 key
		var vs := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1024, 576)
		sl.size = Vector2(640, 22); sl.position = Vector2(vs.x - 656.0, vs.y - 50.0); sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		sl.text = "Safe mode is ON: no screen effects, particles or music. Settings > Full effects turns them on."
	if Touch.level > 0: sl.text = "Careful mode %d: the game stopped last time, so it started with less (%s)." % [Touch.level, "no live backdrop" if Touch.level == 1 else "no backdrop, no sound"]
	sl.visible = Settings.safe_mode or Touch.level > 0; safe_label = sl; layer.add_child(sl)

var gen_frames := 0          # frames the loading screen has been up
const GEN_MIN_MS := 500
const GEN_SLICE_USEC := 8000
const GEN_SLICE_PHONE_USEC := 14000
func _on_start_new(seed_: int, arch: String, ticks: int, game_mode: String = "origins") -> void:
	# instant start: a baked Young world (core/story_start.gd: the same world generation would make, loaded in ~10 ms) is handed to the loading screen
	# already finished, so _process launches it on the next frame instead of after a minute of pre-history
	gen_sim = StoryStart.load_baked(seed_, ticks)
	if gen_sim != null: _log("stage: baked world seed=%d arch=%s mode=%s (instant start)" % [seed_, arch, game_mode])
	else:
		_log("stage: generation start seed=%d arch=%s ticks=%d mode=%s" % [seed_, arch, ticks, game_mode])
		gen_sim = EcoSim.new(); gen_sim.generate(seed_)
	gen_target = ticks; gen_arch = arch; gen_mode = game_mode; gen_frames = 0
	title.gen_t0 = Time.get_ticks_msec()
	title.mode = "generating"; title.btns.clear(); title.gen_progress = 0.0; title.gen_lines = ["Seed %d — the first animals stir." % seed_]
	for c in title.cards: c.visible = false

var _safe_seen := true
## The safe-mode / careful-mode note belongs to the main title screen only. It sits at the bottom right of the phone view, which is where the Begin the Age button of the New World screen and the Back
## button of Settings are: it was drawn straight through both (found by looking at the screens at 1280 x 576, run 27; earlier notes saying those screens were clear were wrong).
static func safe_note_visible(safe: bool, level: int, title_mode: String) -> bool:
	return (safe or level > 0) and title_mode == "title"

func _process(dt: float) -> void:
	_heartbeat(dt)
	if is_instance_valid(safe_label): safe_label.visible = safe_note_visible(Settings.safe_mode, Touch.level, title.mode if is_instance_valid(title) else "")
	if Settings.safe_mode != _safe_seen:          # F9, or the "Full effects" tick box in a Settings screen
		_safe_seen = Settings.safe_mode
		_log("safe mode %s" % ("on" if _safe_seen else "off: full effects"))
		if play != null: play.chronicle.append("Safe mode %s." % ("on" if _safe_seen else "off: full effects"))
	if title and title.mode == "generating" and gen_sim:
		var seen: int = gen_sim.events.size()
		# advance the pre-history in ~8 ms slices per frame so the loading screen stays responsive however large the world grows
		var budget := GEN_SLICE_PHONE_USEC if Touch.wanted() else GEN_SLICE_USEC          # a phone has nothing else to do on this screen: 60 fps frames leave ~14 ms
		var t0 := Time.get_ticks_usec()
		while (gen_sim.tick < gen_target or gen_sim.stepping) and Time.get_ticks_usec() - t0 < budget:
			if not gen_sim.stepping: gen_sim.step_begin()
			gen_sim.step_slice(maxi(budget - (Time.get_ticks_usec() - t0), 500))
		for e in gen_sim.events.slice(seen):
			if e["type"] in ["dawn", "civ", "speciation", "extinction", "collapse", "war", "invention"]:
				title.gen_lines.append("Year %d: %s" % [gen_sim.tick / 4, e["text"]])
		title.gen_progress = TitleScreen.gen_bar(gen_sim.tick, gen_target)
		gen_frames += 1
		# a baked world is ready at once: the loading screen still stays up for a few frames and half a second, so the tap answers before the launch frame
		# and the finger that pressed Begin has lifted (its release landed on the new touch controls and the next tap went astray: touch_bot_menus 'tap II' failed)
		if gen_sim.tick >= gen_target and not gen_sim.stepping and gen_frames > 2 and Time.get_ticks_msec() - title.gen_t0 >= GEN_MIN_MS:
			var s := gen_sim; gen_sim = null
			_launch(s, gen_arch, gen_mode)
	if play and not title and not paused and is_instance_valid(play.player) and _can_save():
		autosave_t += dt
		if autosave_t > 90.0:
			autosave_t = 0.0; SaveGame.write("autosave", play)

func _begin_play_fresh(seed_: int, arch: String, ticks: int) -> void:
	_clear()
	var s := EcoSim.new(); s.generate(seed_)
	for i in ticks: s.step()
	_launch(s, arch)

func _launch(s: EcoSim, arch: String, game_mode: String = "origins") -> void:
	_log("stage: launch (world tick %d)" % s.tick)
	_clear()
	var awakened := Scenario.apply(s, game_mode, arch)
	play = PlayScene.new()
	add_child(play)
	play.start_from_sim(s, arch)
	play.chronicle.append("The world is %d years old. Your line begins." % (s.tick / 4))
	if is_instance_valid(play.player): play.chronicle.append(Narrator.new(s.seed_).say("start", {"name": play.player.display_name(), "kind": play.player.sp_name.to_lower()}))          # the narrator's first line (core/narrator.gd)
	if not awakened.is_empty(): play.chronicle.append("%s: %d %s awake." % [game_mode.capitalize().replace("_", " "), awakened.size(), "people" if awakened.size() == 1 else "peoples"])
	play.run_event.connect(_on_run_event)
	layer = CanvasLayer.new(); layer.layer = 60; add_child(layer)
	_log("stage: play scene built")
	if game_mode == "ascent":          # Ascent: a run, not a world to keep; it never touches the sandbox autosave
		play.start_ascent(arch).finished.connect(_on_ascent_done.bind(s.seed_, arch))
		return
	if is_instance_valid(play.player): play.start_ascent(arch, true)          # BLOODLINE: every life of the normal game is a run (game/ascent.gd life mode)
	SaveGame.write("autosave", play)
	_log("stage: first autosave written")

## The run's result card: AGAIN starts a fresh run of the same animal on a new seed (through the title's loading screen), TITLE goes back.
func _on_ascent_done(action: String, seed_: int, arch: String) -> void:
	get_tree().paused = false
	_show_title()
	if action == "again": _on_start_new(seed_ + 1, arch, 120, "ascent")

## False in Ascent mode: a run never overwrites the sandbox autosave.
func _can_save() -> bool:
	return play != null and is_instance_valid(play) and (play.ascent == null or play.ascent.life_mode)

func _on_continue(slot: String) -> void:
	var d := SaveGame.read(slot)
	if d.is_empty(): return
	_clear()
	play = PlayScene.new(); add_child(play)
	play.load_game(d)
	if is_instance_valid(play.player): play.start_ascent("", true)          # a loaded world lives as runs too
	play.run_event.connect(_on_run_event)
	layer = CanvasLayer.new(); layer.layer = 60; add_child(layer)

func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_F9:
		Settings.safe_mode = not Settings.safe_mode; Settings.save_all()          # _process logs the change and updates the label
	if ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_START and play and not title: _toggle_pause()

## Phones: the home button, a call or a swipe-away pauses the app and may kill it. Save and pause the game then, and drop the crash flag (a kill while away is not a crash);
## put the flag back when the app returns.
## A touch device, or the touch layer forced on (tests, --touch): losing window focus then means the player left the app.
func _phone_like() -> bool:
	return Touch.active or Touch.wanted()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or (what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and _phone_like()):
		if FileAccess.file_exists(SENTINEL): DirAccess.remove_absolute(ProjectSettings.globalize_path(SENTINEL))
		_log("app paused")
		if play != null and title == null and is_instance_valid(play) and not paused and end_ui == null:
			if _can_save(): SaveGame.write("autosave", play)
			_toggle_pause()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()
	elif what == NOTIFICATION_APPLICATION_RESUMED or (what == NOTIFICATION_WM_WINDOW_FOCUS_IN and _phone_like()):
		# focus can come back without a full resume (the notification shade was pulled down and closed): the flag must be back either way, or a later crash would go unnoticed
		var sf := FileAccess.open(SENTINEL, FileAccess.WRITE)
		if sf != null: sf.store_string(str(Time.get_unix_time_from_system())); sf.close()
		_log("app resumed" if what == NOTIFICATION_APPLICATION_RESUMED else "focus back")

var back_last := -10.0       # time of the last Back request (a phone can send it twice for one press)
var back_exit_t := -10.0     # time of the last "press back again to exit" hint on the title
## Phone Back button / back swipe (rules in core/back_nav.gd): steps out of what is open; only the title screen can leave the game, with a second press.
func _go_back() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - back_last < 0.3: return
	back_last = now
	var has_title := title != null and is_instance_valid(title)
	var has_play := play != null and is_instance_valid(play)
	var act := BackNav.decide({
		"end": end_ui != null, "title": has_title, "title_mode": title.mode if has_title else "", "play": has_play,
		"death": has_play and not play.death_card.is_empty(), "paused": paused,
		"panel": play.open_panel_id() if has_play else "", "since_last": now - back_exit_t})
	_log("back: " + act)
	match act:
		"title_back": title.go_back()
		"exit_hint": back_exit_t = now; _back_hint()
		"exit": get_tree().quit()
		"resume": _toggle_pause()
		"close_panel": play.do_action(play.open_panel_id())
		"escape":
			var e := InputEventKey.new(); e.keycode = KEY_ESCAPE; e.pressed = true
			Input.parse_input_event(e)          # the same path as the on-screen pause button

func _back_hint() -> void:
	if layer == null: return
	var l := Label.new(); l.text = "Press back again to exit"; l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", Color(1, 0.95, 0.8)); l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9)); l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size = Vector2(500, 30); l.position = Vector2((get_viewport().get_visible_rect().size.x - 500.0) * 0.5, get_viewport().get_visible_rect().size.y - 70.0)
	layer.add_child(l)
	var tw := l.create_tween(); tw.tween_interval(BackNav.EXIT_WINDOW - 0.5); tw.tween_property(l, "modulate:a", 0.0, 0.5); tw.tween_callback(l.queue_free)

func _unhandled_key_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE and play and not title: _toggle_pause()

func _toggle_pause() -> void:
	if end_ui: return
	paused = not paused
	Engine.time_scale = 1.0
	get_tree().paused = paused
	play.process_mode = Node.PROCESS_MODE_PAUSABLE
	if paused: _open_pause()
	else: _close_pause()
	if play != null and is_instance_valid(play):          # the HUD and overlay stop updating while paused: redraw once now so a hint banner or toast does not freeze behind the menu
		if play.hud != null: play.hud.queue_redraw()
		if play.aaa != null: play.aaa.queue_redraw()

var pause_ui: Control
func _open_pause() -> void:
	pause_ui = PauseMenu.new(); pause_ui.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_ui.action.connect(_pause_action)
	layer.add_child(pause_ui)
func _close_pause() -> void:
	if pause_ui: pause_ui.queue_free(); pause_ui = null
func _pause_action(id: String) -> void:
	match id:
		"resume": paused = false; get_tree().paused = false; _close_pause()
		"save": SaveGame.write("autosave", play); play.chronicle.append("World saved.")
		"title": paused = false; get_tree().paused = false; (SaveGame.write("autosave", play) if _can_save() else null); _show_title()
		_:
			if id.begins_with("save:"):
				SaveGame.write(id.substr(5), play); play.chronicle.append("Saved to %s." % SaveGame.label_of(id.substr(5)))

var end_ui: Control
func _on_run_event(res: Dictionary, sc: Dictionary) -> void:
	if end_ui or not layer: return
	end_ui = EndScreen.new(); end_ui.process_mode = Node.PROCESS_MODE_ALWAYS
	(end_ui as EndScreen).setup(res, sc)
	(end_ui as EndScreen).action.connect(_end_action)
	layer.add_child(end_ui)
	get_tree().paused = true
func _end_action(id: String) -> void:
	if end_ui: end_ui.queue_free(); end_ui = null
	get_tree().paused = false
	if id == "title": SaveGame.write("autosave", play); _show_title()
