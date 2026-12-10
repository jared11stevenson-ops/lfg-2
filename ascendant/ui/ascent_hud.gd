class_name AscentHud
extends Control
## Ascent mode's screen layer: XP bar, health, run clock, kills, the AUTO toggle; the three mutation cards at a level-up; the result card.
## Touch first: every target is 56 px or more, cards ignore taps for their first 0.45 s (a thumb still mashing STRIKE must not pick one by accident).
var asc: Ascent
var mode := "run"          # run | cards | result
var open_t := 0.0
var t := 0.0

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func _vs() -> Vector2:
	return get_viewport_rect().size if is_inside_tree() else Vector2(1152, 576)

func open_cards() -> void: mode = "cards"; open_t = 0.0; queue_redraw()
func open_result() -> void: mode = "result"; open_t = 0.0; queue_redraw()

func _process(dt: float) -> void:
	t += dt; open_t += dt
	if mode == "cards" and asc != null and asc.cards.is_empty(): mode = "run"
	if asc != null and asc.life_mode and asc.play.hud != null:          # life mode: the normal HUD comes back only for the death card (heirs, nemesis line)
		var dying: bool = not asc.play.death_card.is_empty() or asc.play.open_panel_id() != ""          # (and for a panel opened from the MENU drawer)
		if asc.play.hud.visible != dying: asc.play.hud.visible = dying
		visible = not dying and not (asc.play.touch != null and asc.play.touch.menu_open)          # (the MENU drawer is drawn under this layer: get out of its way)
	queue_redraw()

# ---------------------------------------------------------------- layout (shared by drawing, tapping and the bot)
func auto_rect() -> Rect2:
	var m := Touch.safe_insets(_vs())
	return Rect2(16.0 + m.x + menu_pad().x, 64.0 + m.y, 112, 56)

## A life (the normal game) keeps the phone HUD's MENU button (game/touch_controls.gd, top right; top left when left-handed) instead of the run's own
## pause button: the bars keep clear of it. x = room on the left, y = room on the right.
func menu_pad() -> Vector2:
	if asc == null or not asc.life_mode: return Vector2.ZERO
	return Vector2(84.0, 0.0) if Settings.lefty else Vector2(0.0, 84.0)

func pause_shown() -> bool: return asc == null or not asc.life_mode

func pause_rect() -> Rect2:
	var m := Touch.safe_insets(_vs())
	return Rect2(_vs().x - m.z - 72.0, m.y + 64.0, 56, 56)

func card_rect(i: int, n: int = 3) -> Rect2:
	var s := _vs()
	var w := minf(300.0, (s.x - 80.0) / float(n) - 20.0); var h := 330.0
	var x0 := s.x * 0.5 - (w * n + 24.0 * (n - 1)) * 0.5
	return Rect2(x0 + i * (w + 24.0), s.y * 0.5 - h * 0.5 + 20.0, w, h)

func result_btn(id: String) -> Rect2:
	var s := _vs()
	return Rect2(s.x * 0.5 - 250.0, s.y - 110.0, 230, 64) if id == "again" else Rect2(s.x * 0.5 + 20.0, s.y - 110.0, 230, 64)

## The screen point a finger should tap for `id` (cardN, again, title, auto): the bot uses this, as the touch_bot uses button_center.
func target(id: String) -> Vector2:
	if id.begins_with("card"): return card_rect(int(id.substr(4)), maxi(asc.cards.size(), 1)).get_center()
	if id == "auto": return auto_rect().get_center()
	if id == "pause": return pause_rect().get_center()
	return result_btn(id).get_center()

func _input(ev: InputEvent) -> void:
	if asc == null: return
	var p := Vector2(-1, -1)
	if ev is InputEventScreenTouch and ev.pressed: p = ev.position
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and not Touch.active: p = ev.position
	if p.x < 0.0: return
	match mode:
		"cards":
			get_viewport().set_input_as_handled()
			if open_t < 0.45: return
			for i in asc.cards.size():
				if card_rect(i, asc.cards.size()).grow(8).has_point(p): asc.choose(i); return
		"result":
			get_viewport().set_input_as_handled()
			if open_t < 0.8: return
			if result_btn("again").grow(8).has_point(p): asc.again()
			elif result_btn("title").grow(8).has_point(p): asc.to_title()
		_:
			if not visible: return
			if pause_shown() and pause_rect().grow(6).has_point(p):
				get_viewport().set_input_as_handled()
				var e := InputEventKey.new(); e.keycode = KEY_ESCAPE; e.pressed = true
				Input.parse_input_event(e)          # the same path as the old on-screen pause button
				return
			if auto_rect().grow(6).has_point(p):
				asc.auto_attack = not asc.auto_attack
				get_viewport().set_input_as_handled()

# ---------------------------------------------------------------- drawing
func _txt(s: String, p: Vector2, fs: int, col: Color, w: float = -1.0, al := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var f := ThemeDB.fallback_font
	draw_string_outline(f, p, s, al, w, fs, 5, Color(0, 0, 0, 0.75))
	draw_string(f, p, s, al, w, fs, col)

func _draw() -> void:
	if asc == null: return
	var s := _vs()
	var m := Touch.safe_insets(s)
	if asc.shock != "":
		draw_rect(Rect2(Vector2.ZERO, s), AscentRules.SHOCKS[asc.shock]["tint"])
	# XP bar across the top
	var need := Mutations.xp_to_next(asc.level)
	var mp := menu_pad()
	var xr := Rect2(m.x + 8.0 + mp.x, m.y + 6.0, s.x - m.x - m.z - 16.0 - mp.x - mp.y, 16)
	draw_rect(xr, Color(0, 0, 0, 0.55))
	draw_rect(Rect2(xr.position, Vector2(xr.size.x * clampf(float(asc.xp) / float(need), 0.0, 1.0), xr.size.y)), Color(0.45, 0.9, 1.0))
	draw_rect(xr, Color(1, 1, 1, 0.5), false, 1.5)
	_txt("Lv %d" % asc.level, Vector2(xr.position.x + 6, xr.position.y + 14), 14, Color.WHITE)
	# health
	var pl := asc.player()
	var hr := Rect2(m.x + 16.0 + mp.x, m.y + 30.0, 260, 22)
	draw_rect(hr, Color(0, 0, 0, 0.55))
	if pl != null:
		var fr := clampf(pl.hp / pl.hp_max, 0.0, 1.0)
		draw_rect(Rect2(hr.position, Vector2(hr.size.x * fr, hr.size.y)), Color(0.9, 0.25, 0.25) if fr < 0.3 else Color(0.85, 0.3, 0.35))
		_txt("%d / %d" % [int(pl.hp), int(pl.hp_max)], hr.position + Vector2(8, 17), 14, Color.WHITE)
		draw_rect(Rect2(hr.position + Vector2(0, 24), Vector2(hr.size.x * pl.stamina, 4)), Color(0.95, 0.85, 0.4, 0.8))
	draw_rect(hr, Color(1, 1, 1, 0.5), false, 1.5)
	# clock and kills
	var left := maxf(asc.run_len() - asc.t, 0.0)
	_txt(("Gen %d  ·  " % asc.play.generation if asc.life_mode else "") + "%d:%02d" % [int(left) / 60, int(left) % 60], Vector2(0, m.y + 56.0), 30 if asc.life_mode else 34, Color(1, 0.95, 0.8), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	var pz := pause_rect()
	if pause_shown():
		draw_rect(pz, Color(0.3, 0.3, 0.35, 0.55)); draw_rect(pz, Color(1, 1, 1, 0.7), false, 2.0)
		draw_rect(Rect2(pz.position + Vector2(18, 14), Vector2(7, 28)), Color.WHITE); draw_rect(Rect2(pz.position + Vector2(31, 14), Vector2(7, 28)), Color.WHITE)
	_txt("Kills %d" % asc.kills, Vector2(s.x - m.z - 290.0, m.y + 48.0), 20, Color(1, 0.9, 0.7), 200, HORIZONTAL_ALIGNMENT_RIGHT)
	if asc.shock != "": _txt(str(AscentRules.SHOCKS[asc.shock]["name"]), Vector2(0, m.y + 82.0), 18, Color(0.85, 0.95, 1.0), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	# AUTO toggle
	var ar := auto_rect()
	draw_rect(ar, Color(0.95, 0.65, 0.25, 0.55) if asc.auto_attack else Color(0.3, 0.3, 0.35, 0.55))
	draw_rect(ar, Color(1, 1, 1, 0.7), false, 2.0)
	_txt("AUTO" if asc.auto_attack else "MANUAL", ar.position + Vector2(0, 36), 18, Color.WHITE, ar.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	# owned mutations, small, under the health bar
	var y := ar.end.y + 22.0
	for id in asc.owned:
		_txt("%s %s" % [Mutations.name_of(id), "I".repeat(int(asc.owned[id]))], Vector2(m.x + 18.0, y), 13, Mutations.CATALOG[id]["col"])
		y += 17.0
	for e in asc.evolved:
		_txt("* " + Mutations.name_of(e), Vector2(m.x + 18.0, y), 13, Color(1, 0.85, 0.3)); y += 17.0
	if mode == "cards": _draw_cards(s)
	elif mode == "result": _draw_result(s)

## A small drawn picture for each mutation card (it used to be a plain coloured disc). `ci` is the node whose _draw is running; `c` the centre, `r` the radius (30 on a card).
## Only draw_* primitives (CPU, works in safe mode); the shapes are deliberately simple and read at thumb size.
static func draw_icon(ci: CanvasItem, id: String, c: Vector2, r: float, col: Color) -> void:
	var dk := col.darkened(0.6); var lt := col.lightened(0.55); var k := r / 30.0
	ci.draw_circle(c, r, Color(dk, 0.85))
	ci.draw_arc(c, r, 0.0, TAU, 32, col, 2.0 * k)
	match id:
		"fangs":
			for sx in [-1.0, 1.0]: ci.draw_colored_polygon(PackedVector2Array([c + Vector2(sx * 17, -14) * k, c + Vector2(sx * 5, -14) * k, c + Vector2(sx * 11, 17) * k]), lt)
		"hide":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-15, -15) * k, c + Vector2(15, -15) * k, c + Vector2(15, 2) * k, c + Vector2(0, 18) * k, c + Vector2(-15, 2) * k]), col)
			ci.draw_line(c + Vector2(0, -12) * k, c + Vector2(0, 13) * k, dk, 2.0 * k)
		"sprint":
			for i in 3: ci.draw_polyline(PackedVector2Array([c + Vector2(-16 + i * 11, -13) * k, c + Vector2(-6 + i * 11, 0) * k, c + Vector2(-16 + i * 11, 13) * k]), lt, 3.5 * k)
		"heart":
			ci.draw_circle(c + Vector2(-7, -5) * k, 8.5 * k, col); ci.draw_circle(c + Vector2(7, -5) * k, 8.5 * k, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-15, -1) * k, c + Vector2(15, -1) * k, c + Vector2(0, 17) * k]), col)
		"regen":
			ci.draw_rect(Rect2(c + Vector2(-4, -15) * k, Vector2(8, 30) * k), lt); ci.draw_rect(Rect2(c + Vector2(-15, -4) * k, Vector2(30, 8) * k), lt)
		"venom":
			ci.draw_circle(c + Vector2(0, 6) * k, 11 * k, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-10, 2) * k, c + Vector2(10, 2) * k, c + Vector2(0, -17) * k]), col)
			ci.draw_circle(c + Vector2(-4, 6) * k, 3 * k, lt)
		"thorns":
			for i in 8:
				var a := TAU * i / 8.0
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2.RIGHT.rotated(a - 0.28) * 7 * k, c + Vector2.RIGHT.rotated(a) * 18 * k, c + Vector2.RIGHT.rotated(a + 0.28) * 7 * k]), lt)
			ci.draw_circle(c, 7 * k, col)
		"echo":
			ci.draw_circle(c, 3.5 * k, lt)
			for i in 3: ci.draw_arc(c, (8 + i * 6) * k, -0.9, 0.9, 12, lt, 2.5 * k); ci.draw_arc(c, (8 + i * 6) * k, PI - 0.9, PI + 0.9, 12, lt, 2.5 * k)
		"silk":
			for i in 6: ci.draw_line(c, c + Vector2.RIGHT.rotated(TAU * i / 6.0) * 17 * k, lt, 1.5 * k)
			for rr in [7.0, 13.0]:
				var pts := PackedVector2Array()
				for i in 7: pts.append(c + Vector2.RIGHT.rotated(TAU * i / 6.0) * rr * k)
				ci.draw_polyline(pts, lt, 1.5 * k)
		"pack":
			for pos in [Vector2(-9, 7), Vector2(9, 7), Vector2(0, -10)]: ci.draw_circle(c + pos * k, 6.5 * k, lt)
			ci.draw_circle(c + Vector2(0, 5) * k, 3 * k, col)
		"burrow":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-17, 12) * k, c + Vector2(-10, 0) * k, c + Vector2(0, -6) * k, c + Vector2(10, 0) * k, c + Vector2(17, 12) * k]), col)
			for sx in [-1.0, 1.0]: ci.draw_line(c + Vector2(sx * 8, -14) * k, c + Vector2(sx * 13, -5) * k, lt, 2.5 * k)
			ci.draw_line(c + Vector2(0, -17) * k, c + Vector2(0, -9) * k, lt, 2.5 * k)
		"wings":
			for sx in [-1.0, 1.0]:
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(sx * 3, 2) * k, c + Vector2(sx * 18, -12) * k, c + Vector2(sx * 14, 2) * k, c + Vector2(sx * 17, 10) * k, c + Vector2(sx * 3, 8) * k]), lt)
		"frenzy":
			for i in 3: ci.draw_line(c + Vector2(-12 + i * 9, -15) * k, c + Vector2(-4 + i * 9, 15) * k, lt, 4.0 * k)
		"nose":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-13, 12) * k, c + Vector2(13, 12) * k, c + Vector2(0, -14) * k]), col)
			for sx in [-1.0, 1.0]: ci.draw_circle(c + Vector2(sx * 5, 7) * k, 2.6 * k, dk)
			ci.draw_arc(c + Vector2(14, -6) * k, 6 * k, -1.2, 1.2, 8, lt, 2.0 * k)
		"lungs":
			for sx in [-1.0, 1.0]: ci.draw_circle(c + Vector2(sx * 8, 3) * k, 9 * k, col)
			ci.draw_line(c + Vector2(0, -15) * k, c + Vector2(0, 6) * k, lt, 3.0 * k)
		"evo":
			var pts2 := PackedVector2Array()
			for i in 16: pts2.append(c + Vector2.RIGHT.rotated(TAU * i / 16.0 - PI * 0.5) * (18.0 if i % 2 == 0 else 8.0) * k)
			ci.draw_colored_polygon(pts2, col)
			ci.draw_circle(c, 5 * k, lt)
		_:
			ci.draw_circle(c, 0.6 * r, col)

func _draw_cards(s: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.03, 0.02, 0.08, 0.62))
	_txt("LEVEL %d  -  MUTATE" % asc.level, Vector2(0, s.y * 0.5 - 170.0), 34, Color(1, 0.9, 0.55), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	var n := asc.cards.size()
	for i in n:
		var c: Dictionary = asc.cards[i]
		var r := card_rect(i, n)
		var evo := str(c["kind"]) == "evo"
		var col: Color = Color(1, 0.8, 0.25) if evo else Mutations.CATALOG[c["id"]]["col"]
		var pop := clampf(open_t / 0.25, 0.0, 1.0)
		var rr := Rect2(r.get_center() - r.size * 0.5 * pop, r.size * pop)
		draw_rect(rr, Color(0.12, 0.1, 0.16, 0.95))
		draw_rect(rr, col, false, 5.0 if evo else 3.0)
		if pop < 1.0: continue
		draw_rect(Rect2(r.position + Vector2(10, 10), Vector2(r.size.x - 20, 90)), Color(col.r, col.g, col.b, 0.25))
		draw_icon(self, "evo" if evo else str(c["id"]), r.position + Vector2(r.size.x * 0.5, 55), 30.0, col)
		_txt("EVOLUTION" if evo else ("NEW" if int(c["stack"]) == 1 else "LEVEL %d" % int(c["stack"])), r.position + Vector2(0, 130), 14, col, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		_txt(str(c["name"]), r.position + Vector2(0, 166), 22 if str(c["name"]).length() < 16 else 18, Color.WHITE, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		var f := ThemeDB.fallback_font
		draw_multiline_string(f, r.position + Vector2(16, 200), str(c["desc"]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 32, 16, 4, Color(0.92, 0.9, 0.85))
		if evo:
			var d: Dictionary = Mutations.EVOLUTIONS[c["id"]]
			_txt("%s + %s" % [Mutations.name_of(d["a"]), Mutations.name_of(d["b"])], r.position + Vector2(0, r.size.y - 20), 12, Color(1, 0.85, 0.4), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			var tr: String = Mutations.CATALOG[c["id"]]["trait"]
			if tr != "" and float(asc.traits.get(tr, 0.0)) > 0.55: _txt("your body is built for this", r.position + Vector2(0, r.size.y - 20), 12, Color(0.7, 1.0, 0.7), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	_txt("Tap a card", Vector2(0, s.y - 30.0), 16, Color(0.9, 0.88, 0.8), s.x, HORIZONTAL_ALIGNMENT_CENTER)

func _draw_result(s: Vector2) -> void:
	var r: Dictionary = asc.result
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.03, 0.02, 0.08, 0.72))
	var pr := Rect2(s.x * 0.5 - 330.0, 34.0, 660.0, s.y - 160.0)
	draw_rect(pr, Color(0.13, 0.1, 0.16, 0.96)); draw_rect(pr, Color(1, 0.8, 0.3) if r["triumph"] else Color(0.8, 0.35, 0.3), false, 4.0)
	_txt("ASCENDED" if r["triumph"] else "FALLEN", pr.position + Vector2(0, 58), 46, Color(1, 0.85, 0.35) if r["triumph"] else Color(1, 0.5, 0.45), pr.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var how := "%s survived the full ten minutes." % r["species"] if r["triumph"] else ("%s fell to a %s." % [r["species"], r["killer"]] if str(r["killer"]) != "" else "%s fell." % r["species"])
	_txt(how, pr.position + Vector2(0, 92), 17, Color(0.95, 0.9, 0.8), pr.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var rows := [["Time", "%d:%02d" % [int(r["t"]) / 60, int(r["t"]) % 60]], ["Kills", str(r["kills"])], ["Level", str(r["level"])], ["Apex felled", str(r["bosses"])],
		["Legacy score", "%d%s" % [int(r["score"]), "  NEW BEST" if r["new_best"] else ""]], ["Marks for the Hall", "+%d" % int(r["marks"])]]
	for i in rows.size():
		var y := pr.position.y + 130.0 + i * 30.0
		_txt(str(rows[i][0]), Vector2(pr.position.x + 40, y), 19, Color(0.85, 0.8, 0.7))
		_txt(str(rows[i][1]), Vector2(pr.position.x + 40, y), 19, Color.WHITE, 260, HORIZONTAL_ALIGNMENT_RIGHT)
	var mx := pr.position.x + 360.0; var my := pr.position.y + 130.0
	_txt("Mutations", Vector2(mx, my), 17, Color(1, 0.85, 0.5)); my += 24.0
	for id in r["muts"]:
		_txt("%s x%d" % [Mutations.name_of(id), int(r["muts"][id])], Vector2(mx, my), 15, Mutations.CATALOG[id]["col"]); my += 20.0
	for e in r["evos"]:
		_txt("* " + Mutations.name_of(e), Vector2(mx, my), 15, Color(1, 0.85, 0.3)); my += 20.0
	for id in ["again", "title"]:
		var b := result_btn(id)
		draw_rect(b, Color(0.93, 0.85, 0.62) if open_t >= 0.8 else Color(0.5, 0.47, 0.4))
		draw_rect(b, Color(0.3, 0.2, 0.1), false, 2.0)
		_txt("AGAIN" if id == "again" else "TITLE", b.position + Vector2(0, 42), 24, Color(0.15, 0.1, 0.12), b.size.x, HORIZONTAL_ALIGNMENT_CENTER)
