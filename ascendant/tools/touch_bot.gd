extends SceneTree
## End-to-end phone check: starts a real run and does the eight "first steps" using ONLY synthetic screen-touch events at the on-screen buttons (no keys, no direct calls),
## then reports which steps ticked. Usage (xvfb, phone-shaped window):
##   xvfb-run -a -s "-screen 0 2560x1200x24" godot --path . --rendering-driver opengl3 --resolution 1920x1080 -s tools/touch_bot.gd -- --touch
var main: Node
var play: PlayScene
var finger := 0
func wait_s(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0: await process_frame
func _win(pos: Vector2) -> Vector2: return root.get_final_transform() * pos          # events injected through Input arrive in window pixels; the game works in stretched view units
func _ev(pos: Vector2, pressed: bool, idx: int) -> void:
	var e := InputEventScreenTouch.new(); e.index = idx; e.position = _win(pos); e.pressed = pressed
	Input.parse_input_event(e)
	Input.flush_buffered_events()
func _drag(pos: Vector2, idx: int) -> void:
	var e := InputEventScreenDrag.new(); e.index = idx; e.position = _win(pos)
	Input.parse_input_event(e)
	Input.flush_buffered_events()
func hold(id: String, secs: float) -> void:
	if _in_menu(id) and not play.touch.menu_open:          # WP3 phone strip: a panel / time / map button is a row of the MENU drawer: open it first
		var mc: Vector2 = play.touch.button_center("menu")
		finger += 1; _ev(mc, true, finger); await wait_s(0.1); _ev(mc, false, finger); await wait_s(0.2)
	var c: Vector2 = play.touch.button_center(id)
	finger += 1
	_ev(c, true, finger)
	await wait_s(secs)
	_ev(c, false, finger)
	await wait_s(0.2)
func _in_menu(id: String) -> bool:
	if not PhoneHud.on: return false
	for e in TouchControls.MENU: if str(e[1]) == id: return true
	return false
func tap(id: String) -> void: await hold(id, 0.15)
func drag_stick(dx: float, dy: float, secs: float) -> void:
	finger += 1
	var o := Vector2(170, 400)
	_ev(o, true, finger)
	await wait_s(0.1)
	_drag(o + Vector2(dx, dy), finger)
	await wait_s(secs)
	_ev(o + Vector2(dx, dy), false, finger)
	await wait_s(0.2)
func steps() -> String:
	var out := ""
	for s in Legacy.first_steps(play.acted): out += ("%s:%s " % [s["id"], "ok" if s["done"] else "--"])
	return out
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait_s(5.0)
	main._on_start_new(7, "rook", 40, "origins")
	var t0 := Time.get_ticks_msec()
	while main.title != null and Time.get_ticks_msec() - t0 < 60000: await process_frame
	await wait_s(2.0)
	play = main.play
	print("touch layer: ", play.touch != null, " Touch.active=", Touch.active, " view=", root.get_visible_rect().size)
	var p0: Vector2 = play.player.position
	await drag_stick(90, 0, 1.2)
	print("after stick drag: moved ", p0.distance_to(play.player.position), " px; ", steps())
	await hold("graze", 1.5); print("after EAT: ", steps())
	await hold("strike", 1.0); print("after STRIKE: ", steps())
	await hold("ability", 1.0); print("after SPECIAL: ", steps())
	await hold("gather", 1.5); print("after GATHER: ", steps())
	await tap("craft"); await wait_s(0.5); print("craft open: ", play.craft_ui != null, " ", steps())
	if play.craft_ui != null: play.craft_ui._press("close", 1); await wait_s(0.3)
	await tap("mate"); print("after MATE: ", steps())
	await tap("people"); await wait_s(0.5); print("after FOLK: open=", play.open_panel_id(), " ", steps())
	if play.open_panel_id() != "": await tap("pk_close")
	print("panel closed: ", play.open_panel_id() == "")
	# every other button: tap it and look for its effect
	for id in ["journal", "people", "diplomacy", "oracle", "bloodline"]:
		await tap(id); await wait_s(0.4)
		var opened: bool = play.open_panel_id() == id
		if play.open_panel_id() != "": await tap("pk_close")
		await wait_s(0.3)
		var by_design: bool = PhoneHud.on and not opened and not play.touch.menu_row_shown(id)          # WP3: Diplomacy / Oracle rows only exist once a people exists
		if play.touch.menu_open: play.touch.set_menu(false)
		print("BTN %-10s %s (panel opened=%s, closed again=%s)" % [id, "ok (no row before a people exists, by design)" if by_design else ("ok" if opened and play.open_panel_id() == "" else "FAIL"), opened, play.open_panel_id() == ""])
	await tap("help"); await wait_s(0.4)
	var h_open: bool = play.show_help
	if play.open_panel_id() != "": await tap("pk_close")
	print("BTN %-10s %s" % ["help", "ok" if h_open and not play.show_help else "FAIL"])
	var sp0: int = play.speed_idx
	await tap("faster"); var sp1: int = play.speed_idx
	await tap("slower"); var sp2: int = play.speed_idx
	print("BTN %-10s %s (%d -> %d -> %d)" % ["faster/slower", "ok" if sp1 == sp0 + 1 and sp2 == sp0 else "FAIL", sp0, sp1, sp2])
	var m0: bool = play.show_minimap
	await tap("map"); var m1: bool = play.show_minimap
	await tap("map")
	print("BTN %-10s %s" % ["map", "ok" if m1 != m0 and play.show_minimap == m0 else "FAIL"])
	var h0: bool = play.show_hall
	await tap("hall"); await wait_s(0.3); var h1: bool = play.show_hall
	await tap("hall"); await wait_s(0.3)
	if play.open_panel_id() != "": await tap("pk_close")
	print("BTN %-10s %s (hall shown=%s)" % ["hall", "ok" if h1 != h0 else "FAIL", h1])
	var d0: float = play.player.dodge_t if "dodge_t" in play.player else -1.0
	await hold("dodge", 0.3)
	print("BTN dodge      pressed (no state probe: dodge_t was %s)" % str(d0))
	await tap("pause"); await wait_s(0.5)
	print("BTN %-10s %s (tree paused=%s)" % ["pause", "ok" if paused else "FAIL", paused])
	if paused: main._toggle_pause(); await wait_s(0.3)
	# two fingers at once: stick (left thumb) + STRIKE and DODGE (right thumb, then the other finger)
	var fa := 90; var fb := 91; var fc := 92
	var o := Vector2(170, 400)
	_ev(o, true, fa); await wait_s(0.1); _drag(o + Vector2(80, 30), fa); await wait_s(0.2)
	var sc: Vector2 = play.touch.button_center("strike"); var dc: Vector2 = play.touch.button_center("dodge")
	_ev(sc, true, fb); await wait_s(0.2)
	var both: bool = Touch.move.length() > 0.2 and Touch.held.has("strike")
	_ev(dc, true, fc); await wait_s(0.2)
	var three: bool = both and Touch.held.has("dodge") and Touch.held.has("strike") and Touch.move.length() > 0.2
	_ev(sc, false, fb); await wait_s(0.2)
	var after_release: bool = not Touch.held.has("strike") and Touch.held.has("dodge") and Touch.move.length() > 0.2
	_ev(dc, false, fc); _ev(o + Vector2(80, 30), false, fa); await wait_s(0.2)
	var clean: bool = Touch.held.is_empty() and Touch.move == Vector2.ZERO
	print("MULTI stick+STRIKE %s; +DODGE %s; release one finger keeps the others %s; all released clean %s" % [both, three, after_release, clean])
	# death: the heir card and its numbered buttons
	var gen0: int = play.generation
	play._player_died(null); await wait_s(0.6)
	var rows: int = (play.death_card.get("heirs", []) as Array).size() if not play.death_card.is_empty() else -1
	print("death card up: ", not play.death_card.is_empty(), " heirs: ", rows)
	if rows > 0:
		await tap("pick0"); await wait_s(0.8)
		print("BTN pick0      %s (card gone=%s, generation %d -> %d)" % ["ok" if play.death_card.is_empty() and play.generation == gen0 + 1 else "FAIL", play.death_card.is_empty(), gen0, play.generation])
	else:
		print("no heirs in this run (the mate step needs a mate nearby): the card runs its own timer")
	quit()
