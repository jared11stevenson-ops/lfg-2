extends SceneTree
## End-to-end phone check of the MENUS: title, New World, a run, the pause menu (Settings, Save, Save & return) and Continue, using only synthetic screen-touch events
## (a real phone sends ScreenTouch plus an emulated left mouse button; the menus listen to the mouse events). Prints `STEP <name> ok|FAIL`.
## Usage (xvfb, phone-shaped window): xvfb-run -a -s "-screen 0 2560x1200x24" godot --path . --rendering-driver opengl3 --resolution 1920x1080 -s tools/touch_bot_menus.gd -- --touch
var main: Node
var finger := 0
var fails := 0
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
func tap_at(p: Vector2) -> void:
	finger += 1
	_ev(p, true, finger); await wait_s(0.12); _ev(p, false, finger); await wait_s(0.35)
func tap_rect(r: Rect2) -> void: await tap_at(r.get_center())
func swipe(a: Vector2, b: Vector2) -> void:
	finger += 1
	_ev(a, true, finger); await wait_s(0.1)
	for i in 6:
		_drag(a.lerp(b, float(i + 1) / 6.0), finger); await wait_s(0.04)
	_ev(b, false, finger); await wait_s(0.4)
func snap(name: String) -> void:
	var pre := "/tmp/mb"
	for a in OS.get_cmdline_user_args(): if not a.begins_with("--"): pre = a
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [pre, name])
func step(name: String, ok: bool, extra: String = "") -> void:
	if not ok: fails += 1
	print("STEP %-34s %s %s" % [name, "ok" if ok else "FAIL", extra])
func btn_rect(btns: Array, id: String) -> Rect2:
	for b in btns: if b.id == id: return b.rect
	return Rect2()
func wait_play(limit: float = 60.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < limit * 1000.0:
		if main.title == null and main.play != null and is_instance_valid(main.play) and is_instance_valid(main.play.player): return true
		await process_frame
	return false
## WP3 phone strip: PAUSE is a row of the MENU drawer (open it, then tap the row); the old layout had a II button.
func _pause_tap(tc) -> void:
	if PhoneHud.on and not tc.menu_open: await tap_at(tc.button_center("menu")); await wait_s(0.3)
	await tap_at(tc.button_center("pause"))

func _initialize() -> void:
	SaveGame.delete("autosave")
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait_s(5.0)
	var t: Node = main.title
	step("title is up", t != null and t.mode == "title")
	await tap_rect(btn_rect(t.btns, "settings"))
	step("tap Settings", t.mode == "settings")
	var lay: Dictionary = t._settings_layout()
	var hints0: bool = Settings.hints
	var chk: Vector2 = (lay["checks"] as Array)[0]
	await tap_at(chk + Vector2(40, 12))
	step("tap 'Teaching hints' checkbox", Settings.hints != hints0, "(%s -> %s)" % [hints0, Settings.hints])
	await tap_at(chk + Vector2(40, 12))
	var safe0: bool = Settings.safe_mode
	var fx: Vector2 = (lay["checks"] as Array)[7]
	await tap_at(fx + Vector2(40, 12))
	step("tap 'Full effects' checkbox", Settings.safe_mode != safe0, "(safe mode %s -> %s)" % [safe0, Settings.safe_mode])
	await tap_at(fx + Vector2(40, 12))
	step("tap it again (restores safe mode)", Settings.safe_mode == safe0)
	var sl: Rect2 = (lay["sliders"] as Array)[0]
	await tap_at(sl.position + Vector2(sl.size.x * 0.25, 10))
	step("tap the Master volume slider", absf(Settings.master - 0.25) < 0.05, "(master=%.2f)" % Settings.master)
	await tap_rect(btn_rect(t.btns, "back"))
	step("tap Back to the title", t.mode == "title")
	await tap_rect(btn_rect(t.btns, "new"))
	step("tap New World", t.mode == "new")
	var row0: int = t.scroll_row
	var cr: Rect2 = t.card_rects[1] if t.card_rects.size() > 1 else Rect2()
	await tap_rect(cr)
	step("tap the second animal card", t.arch_idx == 1, "(arch_idx=%d)" % t.arch_idx)
	await swipe(Vector2(cr.get_center().x + 60, cr.get_center().y), Vector2(cr.get_center().x - 120, cr.get_center().y))
	await tap_rect(btn_rect(t.btns, "rows_next"))
	step("scroll the animal grid (swipe / Next)", t.scroll_row > row0, "(row %d -> %d)" % [row0, t.scroll_row])
	var mr: Rect2 = t._mode_rect(1)
	await tap_rect(mr)
	step("tap the second world mode", t.mode_idx == 1, "(mode_idx=%d)" % t.mode_idx)
	step("a phone preselects the Young world", t.depth_idx == 0, "(depth_idx=%d)" % t.depth_idx)
	snap("newworld")
	var t_begin := Time.get_ticks_msec()
	await tap_rect(btn_rect(t.btns, "begin"))
	await wait_s(2.0); snap("loading")
	var started: bool = await wait_play(120.0)
	print("LOAD young world: ", (Time.get_ticks_msec() - t_begin) / 1000.0, " s wall (xvfb, software GL)")
	await wait_s(2.0)
	print("DEBUG started=", started, " play=", main.play, " backdrop=", main.play.backdrop if main.play else null, " touch=", main.play.touch if main.play else null, " Touch.active=", Touch.active, " wanted=", Touch.wanted(), " title=", main.title)
	step("tap Begin the Age -> a run starts", started and main.play.touch != null, "(touch layer %s)" % str(main.play.touch != null if started else false))
	if not started: print("STEPS FAILED: ", fails); quit(); return
	var play: PlayScene = main.play
	var tc: TouchControls = play.touch
	await _pause_tap(tc); await wait_s(0.3)
	step("tap II -> pause menu", paused and main.pause_ui != null)
	var pm: PauseMenu = main.pause_ui
	if pm == null: snap("pause_fail"); print("STEPS FAILED: ", fails); quit(); return          # end cleanly: a hung bot killed by a timeout leaves the crash sentinel, and the next run opens on the last-run report
	await tap_rect(btn_rect(pm.btns, "settings"))
	step("pause menu: tap Settings", pm.settings_open)
	var ck: Array = pm._check_pos()
	var cap0: bool = Settings.captions
	var captions_idx := 1
	await tap_at((ck[captions_idx] as Vector2) + Vector2(20, 10))
	step("pause settings: tap a tick box", Settings.captions != cap0, "(captions %s -> %s)" % [cap0, Settings.captions])
	await tap_at((ck[captions_idx] as Vector2) + Vector2(20, 10))
	var safe1: bool = Settings.safe_mode
	await tap_at((ck[5] as Vector2) + Vector2(20, 10)); await wait_s(0.3)
	step("pause settings: tap 'Full effects'", Settings.safe_mode != safe1, "(safe mode %s -> %s)" % [safe1, Settings.safe_mode])
	await tap_at((ck[5] as Vector2) + Vector2(20, 10))
	step("pause settings: tap it again", Settings.safe_mode == safe1)
	await tap_rect(btn_rect(pm.btns, "settings"))
	await tap_rect(btn_rect(pm.btns, "save"))
	step("pause menu: tap Save to a slot", pm.saves_open and not pm.slot_btns.is_empty())
	var slot: UiKit.Btn = pm.slot_btns[0]
	SaveGame.delete(slot.id.substr(5))
	await tap_rect(slot.rect); await wait_s(0.5)
	step("tap a save slot", SaveGame.slots().any(func(s): return s["id"] == slot.id.substr(5) and s["exists"]), "(%s)" % slot.id)
	await tap_rect(btn_rect(pm.btns, "resume")); await wait_s(0.4)
	step("tap Resume", not paused and play.touch != null)
	await _pause_tap(tc); await wait_s(0.3)
	pm = main.pause_ui
	await tap_rect(btn_rect(pm.btns, "title")); await wait_s(2.0)
	step("tap Save & return to title", main.title != null and main.title.mode == "title")
	t = main.title
	await tap_rect(btn_rect(t.btns, "continue")); await wait_s(0.3)
	var cont_ok := false
	if t.mode == "load":                                   # several saves: pick the autosave / first slot row
		var lb: Array = t.btns.filter(func(b): return String(b.id).begins_with("load:"))
		if not lb.is_empty(): await tap_rect((lb[0] as UiKit.Btn).rect)
	cont_ok = await wait_play()
	await wait_s(2.0)
	step("Continue -> the saved run, with touch buttons", cont_ok and main.play.touch != null)
	print("STEPS FAILED: ", fails)
	quit()
