class_name PauseMenu
extends Control
signal action(id: String)
var btns: Array = []
var settings_open := false
var saves_open := false
var slot_btns: Array = []
func _ready() -> void:
	UiKit.fit(self)
	for i in 4:
		var b := UiKit.Btn.new(); b.id = ["resume", "save", "settings", "title"][i]; b.label = ["Resume", "Save to a slot...", "Settings", "Save & return to title"][i]
		b.rect = Rect2(size.x * 0.5 - 170, 260 + i * 66, 340, 52); btns.append(b)
	_relayout()
func _process(_d: float) -> void:
	_relayout(); queue_redraw()

## On a phone (1024 wide at 16:9) the menu and a side panel do not fit side by side from the centre: slide the menu to the left edge while a panel is open.
func _bx() -> float: return 24.0 + _inset_l() if (_narrow() and (settings_open or saves_open)) else size.x * 0.5 - 170.0
func _inset_l() -> float: return Touch.safe_insets(size).x if Touch.active else 0.0          # a camera notch on the left edge
func _narrow() -> bool: return size.x < 1180.0
func _px() -> float: return _bx() + 340.0 + 16.0 if _narrow() else size.x * 0.5 + 170.0     # left edge of the side panel
func _oy() -> float: return minf(0.0, size.y - 662.0)                                      # the settings panel is 450 tall: lift it on short screens
func _relayout() -> void:
	for b in btns: b.rect.position.x = _bx()
	for sb in slot_btns: sb.rect.position.x = _px() + 20.0
var pad_focus := 0
func _input(ev: InputEvent) -> void:
	if ev is InputEventJoypadButton and ev.pressed:
		match ev.button_index:
			JOY_BUTTON_DPAD_UP: pad_focus = (pad_focus + btns.size() - 1) % btns.size()
			JOY_BUTTON_DPAD_DOWN: pad_focus = (pad_focus + 1) % btns.size()
			JOY_BUTTON_A:
				var b: UiKit.Btn = btns[pad_focus]
				if b.id == "settings": settings_open = not settings_open; saves_open = false
				elif b.id == "save": saves_open = not saves_open; settings_open = false; _build_slots(); if not slot_btns.is_empty(): pass
				else: action.emit(b.id)
		for i in btns.size(): btns[i].hover = i == pad_focus
		return
	if ev is InputEventMouseMotion:
		for b in btns: b.hover = b.rect.has_point(ev.position)
	if ev is InputEventMouseMotion:
		for sb in slot_btns: sb.hover = sb.rect.has_point(ev.position)
	if ev is InputEventMouseMotion: pass
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		for b in btns:
			if b.rect.has_point(ev.position):
				if b.id == "settings": settings_open = not settings_open; saves_open = false
				elif b.id == "save": saves_open = not saves_open; settings_open = false; _build_slots()
				else: action.emit(b.id)
				return
		if settings_open: _settings_click(ev.position)
		if saves_open:
			for sb in slot_btns:
				if sb.rect.has_point(ev.position): action.emit("save:" + sb.id.substr(5)); saves_open = false; return
func _build_slots() -> void:
	slot_btns.clear()
	var y := 250.0
	for sl in SaveGame.slots():
		if sl["id"] == "autosave": continue
		var b := UiKit.Btn.new(); b.id = "slot:" + sl["id"]; b.label = "%s: %s" % [sl["label"], SaveGame.short(sl["id"])]
		b.rect = Rect2(_px() + 20.0, y, 380, 52); slot_btns.append(b); y += 62.0

## Inline settings (sliders and toggles) so volume, captions and the colour-blind palette can be changed mid-game.
func _sx() -> float: return _px() + 50.0
func _settings_panel() -> Rect2: return Rect2(_sx() - 30.0, 200.0 + _oy(), 360, 450)
func _slider_rects() -> Array:
	var x0 := _sx(); var oy := _oy()
	return [Rect2(x0, 280 + oy, 300, 20), Rect2(x0, 340 + oy, 300, 20), Rect2(x0, 400 + oy, 300, 20)]
func _check_pos() -> Array:
	var x0 := _sx(); var oy := _oy()
	var out := []
	for i in 6: out.append(Vector2(x0, 450 + oy + i * 34.0))
	return out
func _settings_click(p: Vector2) -> void:
	var rows := _slider_rects()
	var names := ["master", "sfx", "music"]
	for k in rows.size():
		var r: Rect2 = rows[k]
		if Rect2(r.position - Vector2(0, 10), r.size + Vector2(0, 30)).has_point(p):
			var v := clampf((p.x - r.position.x) / r.size.x, 0.0, 1.0)
			match names[k]:
				"master": Settings.master = v
				"sfx": Settings.sfx = v
				"music": Settings.music = v
	var chk := _check_pos()
	for i in chk.size():
		if Rect2(chk[i] - Vector2(0, 4), Vector2(300, 34)).has_point(p):
			match i:
				0: Settings.hints = not Settings.hints
				1: Settings.captions = not Settings.captions
				2: Settings.colorblind = not Settings.colorblind
				3: Settings.reduce_motion = not Settings.reduce_motion
				4: Settings.hover_row_toggle(Touch.active)          # "Hover tooltips" on a computer, "Vibration on touch" on a phone
				5: Settings.safe_mode = not Settings.safe_mode          # full effects on / off (a crash puts safe mode back)
	Settings.apply(); Settings.save_all()

## The darkening behind the menu. On a phone the HUD boxes at the left (the First steps box in particular) lie exactly where the "Paused" title is, and at 0.6 their text still showed through it (run 35).
static func dim_alpha(touch: bool) -> float:
	return 0.9 if touch else 0.6

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.12, dim_alpha(Touch.active)))
	UiKit.title_text(self, "Paused", Vector2(_bx() + 80.0, 220), 56)
	for b in btns: UiKit.draw_btn(self, b, 0.0)
	if saves_open:
		UiKit.panel(self, Rect2(_px(), 195, 420, 250))
		UiKit.text_c(self, "Save to which slot?", Vector2(_px() + 20.0, 232), 22, UiKit.INK)
		for sb in slot_btns: UiKit.draw_btn(self, sb, 0.0)
	if settings_open:
		var x0 := _sx(); var oy := _oy()
		var sl := _slider_rects(); var ck := _check_pos()
		UiKit.panel(self, _settings_panel())
		UiKit.text_c(self, "Settings", Vector2(x0, 245 + oy), 26, UiKit.INK)
		UiKit.slider(self, sl[0], Settings.master, "Master volume")
		UiKit.slider(self, sl[1], Settings.sfx, "Effects")
		UiKit.slider(self, sl[2], Settings.music, "Music & ambience")
		UiKit.checkbox(self, ck[0], Settings.hints, "Teaching hints")
		UiKit.checkbox(self, ck[1], Settings.captions, "Captions for sound")
		UiKit.checkbox(self, ck[2], Settings.colorblind, "Colour-blind palette")
		UiKit.checkbox(self, ck[3], Settings.reduce_motion, "Reduce motion")
		UiKit.checkbox(self, ck[4], Settings.hover_row_on(Touch.active), Settings.hover_row_label(Touch.active))
		UiKit.checkbox(self, ck[5], not Settings.safe_mode, "Full effects (music, senses)")
