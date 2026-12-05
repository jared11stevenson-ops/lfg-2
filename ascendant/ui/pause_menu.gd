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
func _process(_d: float) -> void: queue_redraw()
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
		b.rect = Rect2(size.x * 0.5 + 190, y, 380, 52); slot_btns.append(b); y += 62.0

## Inline settings (sliders and toggles) so volume, captions and the colour-blind palette can be changed mid-game.
func _sx() -> float: return size.x * 0.5 + 220.0
func _settings_click(p: Vector2) -> void:
	var x0 := _sx()
	var rows := [[Rect2(x0, 280, 300, 20), "master"], [Rect2(x0, 340, 300, 20), "sfx"], [Rect2(x0, 400, 300, 20), "music"]]
	for r in rows:
		if Rect2(r[0].position - Vector2(0, 10), r[0].size + Vector2(0, 30)).has_point(p):
			var v := clampf((p.x - r[0].position.x) / r[0].size.x, 0.0, 1.0)
			match r[1]:
				"master": Settings.master = v
				"sfx": Settings.sfx = v
				"music": Settings.music = v
	var chk := [Vector2(x0, 450), Vector2(x0, 484), Vector2(x0, 518), Vector2(x0, 552), Vector2(x0, 586)]
	for i in chk.size():
		if Rect2(chk[i] - Vector2(0, 4), Vector2(300, 34)).has_point(p):
			match i:
				0: Settings.hints = not Settings.hints
				1: Settings.captions = not Settings.captions
				2: Settings.colorblind = not Settings.colorblind
				3: Settings.reduce_motion = not Settings.reduce_motion
				4: Settings.tooltips = not Settings.tooltips
	Settings.apply(); Settings.save_all()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.12, 0.6))
	UiKit.title_text(self, "Paused", Vector2(size.x * 0.5 - 90, 220), 56)
	for b in btns: UiKit.draw_btn(self, b, 0.0)
	if saves_open:
		UiKit.panel(self, Rect2(size.x * 0.5 + 170, 195, 420, 250))
		UiKit.text_c(self, "Save to which slot?", Vector2(size.x * 0.5 + 190, 232), 22, UiKit.INK)
		for sb in slot_btns: UiKit.draw_btn(self, sb, 0.0)
	if settings_open:
		var x0 := _sx()
		UiKit.panel(self, Rect2(x0 - 30, 200, 360, 400))
		UiKit.text_c(self, "Settings", Vector2(x0, 245), 26, UiKit.INK)
		UiKit.slider(self, Rect2(x0, 280, 300, 20), Settings.master, "Master volume")
		UiKit.slider(self, Rect2(x0, 340, 300, 20), Settings.sfx, "Effects")
		UiKit.slider(self, Rect2(x0, 400, 300, 20), Settings.music, "Music & ambience")
		UiKit.checkbox(self, Vector2(x0, 450), Settings.hints, "Teaching hints")
		UiKit.checkbox(self, Vector2(x0, 484), Settings.captions, "Captions for sound")
		UiKit.checkbox(self, Vector2(x0, 518), Settings.colorblind, "Colour-blind palette")
		UiKit.checkbox(self, Vector2(x0, 552), Settings.reduce_motion, "Reduce motion")
		UiKit.checkbox(self, Vector2(x0, 586), Settings.tooltips, "Hover tooltips")
