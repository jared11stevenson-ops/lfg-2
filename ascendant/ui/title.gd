class_name TitleScreen
extends Control
## Title, world creation (seed, founding species, history depth), generation progress, settings, load.
signal start_new(seed_: int, arch: String, ticks: int, game_mode: String)
signal start_continue(slot: String)
signal quit_game
var mode := "title"          # title | new | settings | generating
var btns: Array = []
var t := 0.0
var seed_text := "1"
var arch_idx := 0
var depth_idx := 1
var mode_idx := 0
var pad_focus := 0            # focused button when navigating with a gamepad
var rebind := ""           # action id waiting for its new key (controls screen)
var ctl_rects: Array = []
var rebind_note := ""
func _action_index(id: String) -> int:
	for i in Keys.ACTIONS.size(): if Keys.ACTIONS[i][0] == id: return i
	return 0
var scroll_row := 0           # first visible row of the species grid (mouse wheel / PageUp/Down)
const DEPTHS := [["Young world", 120, "30 years of history"], ["Mature world", 320, "80 years of history"], ["Ancient world", 800, "200 years of history"]]
var cards: Array = []        # CreatureNodes for species selection
var typing := false
var gen_progress := 0.0
var gen_lines: Array = []
var save_info := ""
var rng := RandomNumberGenerator.new()
var card_rects: Array = []
var seed_rect := Rect2()

func _ready() -> void:
	UiKit.fit(self)
	rng.randomize()
	seed_text = str(rng.randi() % 100000)
	save_info = SaveGame.summary("autosave")
	var r := RandomNumberGenerator.new(); r.seed = 5
	var k := 0
	for a in Archetypes.LIST:
		var c := CreatureNode.new().setup(Archetypes.make_genome(a, r, 0.02), a["bp"], 40 + k)
		c.pose["spd"] = 0.35; c.visible = false
		add_child(c); cards.append(c); k += 1
	_build_title()

func _btn(id: String, label: String, r: Rect2, enabled: bool = true) -> void:
	var b := UiKit.Btn.new(); b.id = id; b.label = label; b.rect = r; b.enabled = enabled
	btns.append(b)

func _build_title() -> void:
	btns.clear(); mode = "title"
	for c in cards: c.visible = false
	var x := 90.0; var y := 300.0
	_btn("continue", "Continue", Rect2(x, y, 300, 52), save_info != "")
	_btn("new", "New World", Rect2(x, y + 66, 300, 52))
	_btn("settings", "Settings", Rect2(x, y + 132, 300, 52))
	_btn("quit", "Quit", Rect2(x, y + 198, 300, 52))

func _build_new() -> void:
	btns.clear(); mode = "new"
	_btn("back", "Back", Rect2(60, size.y - 90, 160, 48))
	_btn("rand", "Reroll", Rect2(430, 113, 110, 48))
	_btn("daily", "Daily", Rect2(430, 165, 110, 40))
	_btn("begin", "Begin the Age", Rect2(size.x - 330, size.y - 90, 270, 52))

func _build_settings() -> void:
	btns.clear(); mode = "settings"
	_btn("back", "Back", Rect2(size.x * 0.5 - 180, size.y - 58, 160, 46))
	_btn("controls", "Controls...", Rect2(size.x * 0.5 + 20, size.y - 58, 200, 46))

func _build_load() -> void:
	btns.clear(); mode = "load"
	var y := 190.0
	for sl in SaveGame.slots():
		_btn("load:" + sl["id"], "%s:  %s" % [sl["label"], sl["summary"]], Rect2(size.x * 0.5 - 380, y, 760, 56), sl["exists"])
		_btn("del:" + sl["id"], "Delete", Rect2(size.x * 0.5 + 390, y + 6, 100, 44), sl["exists"] and sl["id"] != "autosave")
		y += 70.0
	_btn("back", "Back", Rect2(size.x * 0.5 - 80, size.y - 90, 160, 46))

func _build_controls() -> void:
	btns.clear(); mode = "controls"; rebind = ""
	_btn("settings", "Back", Rect2(size.x * 0.5 - 250, size.y - 62, 160, 46))
	_btn("reset_keys", "Reset to defaults", Rect2(size.x * 0.5 - 60, size.y - 62, 260, 46))

func _process(dt: float) -> void:
	t += dt
	queue_redraw()
	if mode == "new":
		var k := 0
		for c in cards:
			c.pose["t"] = t + k; c.pose["phase"] = t * 4.0 + k; c.pose["rot"] = 0.0
			k += 1

## Gamepad navigation: D-pad up/down moves between buttons, A presses; on the new-world screen D-pad left/right picks the animal and LB/RB the mode.
func _pad_input(ev: InputEventJoypadButton) -> void:
	if not ev.pressed or mode == "generating": return
	var live: Array = btns.filter(func(b): return b.enabled)
	if live.is_empty(): return
	if mode == "new":
		match ev.button_index:
			JOY_BUTTON_DPAD_LEFT: arch_idx = (arch_idx + Archetypes.LIST.size() - 1) % Archetypes.LIST.size(); scroll_row = arch_idx / 5; return
			JOY_BUTTON_DPAD_RIGHT: arch_idx = (arch_idx + 1) % Archetypes.LIST.size(); scroll_row = arch_idx / 5; return
			JOY_BUTTON_LEFT_SHOULDER: mode_idx = (mode_idx + 2) % 3; return
			JOY_BUTTON_RIGHT_SHOULDER: mode_idx = (mode_idx + 1) % 3; return
	pad_focus = clampi(pad_focus, 0, live.size() - 1)
	match ev.button_index:
		JOY_BUTTON_DPAD_UP: pad_focus = (pad_focus + live.size() - 1) % live.size()
		JOY_BUTTON_DPAD_DOWN: pad_focus = (pad_focus + 1) % live.size()
		JOY_BUTTON_A: _press(live[pad_focus].id); pad_focus = 0; return
		JOY_BUTTON_B: if mode != "title": _press("back" if btns.any(func(b): return b.id == "back") else "settings"); pad_focus = 0; return
	for b in btns: b.hover = false
	live[pad_focus].hover = true

func _input(ev: InputEvent) -> void:
	if ev is InputEventJoypadButton: _pad_input(ev); return
	if mode == "controls":
		if ev is InputEventKey and ev.pressed and not ev.echo and rebind != "":
			if ev.keycode != KEY_ESCAPE:
				var swapped := Keys.set_key(rebind, ev.keycode)
				Settings.save_all()
				rebind_note = "%s is now %s%s" % [Keys.ACTIONS[_action_index(rebind)][1], OS.get_keycode_string(ev.keycode), ("  (swapped with %s)" % Keys.ACTIONS[_action_index(swapped)][1]) if swapped != "" else ""]
			rebind = ""
			get_viewport().set_input_as_handled(); return
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			var hit_btn := false
			for b in btns: if b.enabled and b.rect.has_point(ev.position): hit_btn = true
			if not hit_btn:
				for i in ctl_rects.size():
					if ctl_rects[i].has_point(ev.position): rebind = Keys.ACTIONS[i][0]; rebind_note = ""
	if ev is InputEventMouseMotion:
		for b in btns: b.hover = b.rect.has_point(ev.position)
	elif ev is InputEventMouseButton and ev.pressed and mode == "new" and (ev.button_index == MOUSE_BUTTON_WHEEL_DOWN or ev.button_index == MOUSE_BUTTON_WHEEL_UP):
		scroll_row += 1 if ev.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
		scroll_row = maxi(scroll_row, 0)
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var hit := false
		for b in btns:
			if b.enabled and b.rect.has_point(ev.position): _press(b.id); hit = true
		if hit: return
		if mode == "new":
			typing = seed_rect.has_point(ev.position)
			for i in card_rects.size():
				if card_rects[i].has_point(ev.position): arch_idx = i
			for i in 3:
				if Rect2(60 + i * 200, size.y - 170, 190, 60).has_point(ev.position): depth_idx = i
				if Rect2(560 + i * 230, 112, 220, 50).has_point(ev.position): mode_idx = i
		elif mode == "settings":
			_settings_click(ev.position)
	elif ev is InputEventKey and ev.pressed and mode == "new" and typing:
		if ev.keycode == KEY_BACKSPACE: seed_text = seed_text.substr(0, seed_text.length() - 1)
		elif ev.unicode >= 48 and ev.unicode <= 57 and seed_text.length() < 9: seed_text += char(ev.unicode)
		elif ev.keycode == KEY_ENTER: typing = false

## The phone's Back button: step back one screen. False on the main title screen and while a world is being made (nothing to step back to).
func go_back() -> bool:
	if mode == "title" or mode == "generating": return false
	if mode == "controls" and rebind != "": rebind = ""; return true
	_press("back" if btns.any(func(b): return b.id == "back") else "settings")
	return true

func _press(id: String) -> void:
	if id.begins_with("load:"): start_continue.emit(id.substr(5)); return
	if id.begins_with("del:"): SaveGame.delete(id.substr(4)); save_info = SaveGame.summary("autosave"); _build_load(); return
	match id:
		"new": _build_new()
		"back": _build_title()
		"settings": _build_settings()
		"controls": _build_controls()
		"reset_keys": Keys.reset(); Settings.save_all()
		"quit": quit_game.emit()
		"continue":
			var have := SaveGame.slots().filter(func(x): return x["exists"])
			if have.size() == 1: start_continue.emit(have[0]["id"])
			else: _build_load()
		"rand": seed_text = str(rng.randi() % 1000000)
		"daily": seed_text = str(Daily.today_seed())
		"begin":
			var s := int(seed_text) if seed_text != "" else 1
			start_new.emit(s, Archetypes.LIST[arch_idx]["id"], DEPTHS[depth_idx][1], Scenario.MODES[mode_idx][0])

func _settings_click(p: Vector2) -> void:
	var x0 := size.x * 0.5 - 200.0
	var rows := [[Rect2(x0, 190, 400, 20), "master"], [Rect2(x0, 250, 400, 20), "sfx"], [Rect2(x0, 310, 400, 20), "music"], [Rect2(x0, 370, 400, 20), "ui_scale"]]
	for r in rows:
		if Rect2(r[0].position - Vector2(0, 10), r[0].size + Vector2(0, 30)).has_point(p):
			var v := clampf((p.x - r[0].position.x) / r[0].size.x, 0.0, 1.0)
			match r[1]:
				"master": Settings.master = v
				"sfx": Settings.sfx = v
				"music": Settings.music = v
				"ui_scale": Settings.ui_scale = lerpf(0.8, 1.5, v); Settings.apply()
	var chk := [Vector2(x0, 430), Vector2(x0, 464), Vector2(x0, 498), Vector2(x0, 532), Vector2(x0, 566), Vector2(x0, 600), Vector2(x0, 632)]
	for i in chk.size():
		if Rect2(chk[i] - Vector2(0, 4), Vector2(300, 34)).has_point(p):
			match i:
				0: Settings.hints = not Settings.hints
				1: Settings.show_numbers = not Settings.show_numbers
				2: Settings.reduce_motion = not Settings.reduce_motion
				3: Settings.high_contrast = not Settings.high_contrast
				4: Settings.captions = not Settings.captions
				5: Settings.colorblind = not Settings.colorblind
				6: Settings.tooltips = not Settings.tooltips
	Settings.apply(); Settings.save_all()

func _draw() -> void:
	var sz := size
	# veil over the live world behind
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.05, 0.04, 0.12, 0.42 if mode == "title" else 0.7))
	match mode:
		"title":
			UiKit.title_text(self, "ASCENDANT", Vector2(80, 190), 104)
			UiKit.text_c(self, "Every world writes its own evolution.", Vector2(92, 232), 22, Color(0.95, 0.88, 0.7))
			UiKit.text_c(self, "An evolutionary civilization sandbox", Vector2(92, 258), 16, Color(0.8, 0.75, 0.65))
			if save_info != "": UiKit.text_c(self, save_info, Vector2(92, 590), 14, Color(0.9, 0.85, 0.7))
			UiKit.text_c(self, "v0.1 — in development", Vector2(sz.x - 190, sz.y - 20), 13, Color(0.8, 0.75, 0.65, 0.7))
		"new": _draw_new(sz)
		"settings": _draw_settings(sz)
		"controls": _draw_controls(sz)
		"load": UiKit.title_text(self, "Continue", Vector2(sz.x * 0.5 - 380, 140), 52)
		"generating": _draw_gen(sz)
	for b in btns: UiKit.draw_btn(self, b, t)

func _draw_new(sz: Vector2) -> void:
	UiKit.title_text(self, "Found a World", Vector2(60, 90), 48)
	UiKit.text_c(self, "World seed", Vector2(60, 130), 16, Color(0.95, 0.9, 0.75))
	seed_rect = Rect2(60, 118, 360, 38)
	draw_rect(seed_rect, UiKit.PARCH); draw_rect(seed_rect, UiKit.INK if not typing else UiKit.RUST, false, 2.5)
	UiKit.text_c(self, seed_text + ("|" if typing and int(t * 2) % 2 == 0 else ""), Vector2(72, 145), 22, UiKit.INK)
	for m in 3:
		var mr := Rect2(560 + m * 230, 112, 220, 50)
		UiKit.panel(self, mr, 0.97 if m == mode_idx else 0.7)
		if m == mode_idx: draw_rect(mr.grow(3), UiKit.RUST, false, 3.0)
		UiKit.text_c(self, Scenario.MODES[m][1], mr.position + Vector2(10, 22), 16, UiKit.INK, 200)
		UiKit.text_c(self, Scenario.MODES[m][2], mr.position + Vector2(10, 40), 11, UiKit.INK.lightened(0.25), 205)
	UiKit.text_c(self, "Choose the animal your bloodline begins as. Evolution decides everything after.", Vector2(60, 184), 16, Color(0.95, 0.9, 0.75))
	card_rects.clear()
	var i := 0
	var rows_vis := _rows_visible()
	var rows_total := (Archetypes.LIST.size() + 4) / 5
	scroll_row = clampi(scroll_row, 0, maxi(rows_total - rows_vis, 0))
	for a in Archetypes.LIST:
		var col := i % 5; var row := i / 5
		if row < scroll_row or row >= scroll_row + rows_vis:
			card_rects.append(Rect2()); cards[i].visible = false; i += 1; continue
		var r := Rect2(60 + col * 232, 200 + (row - scroll_row) * 128, 220, 118)
		card_rects.append(r)
		var sel := i == arch_idx
		UiKit.panel(self, r, 0.97 if sel else 0.82)
		if sel: draw_rect(r.grow(3), UiKit.RUST, false, 3.0)
		var c: CreatureNode = cards[i]
		c.visible = true; c.position = r.position + Vector2(66, 66); c.scale = Vector2.ONE * clampf(84.0 / maxf(c.ph["L"] + c.ph["tail_len"] * 0.8, 1.0), 0.35, 1.0)
		var diet := "hunter" if a["g"].get("carniv", 0.3) > 0.6 else ("grazer" if a["g"].get("carniv", 0.3) < 0.25 else "forager")
		UiKit.text_c(self, a["name"], r.position + Vector2(12, 24), 16, UiKit.INK, 200)
		UiKit.text_c(self, Genome.BP_NAMES[a["bp"]], r.position + Vector2(128, 58), 12, UiKit.INK.lightened(0.25), 88)
		UiKit.text_c(self, diet, r.position + Vector2(128, 76), 12, UiKit.INK.lightened(0.25), 88)
		UiKit.text_c(self, _blurb(a), r.position + Vector2(12, 108), 12, UiKit.RUST.darkened(0.2), 200)
		i += 1
	# how the selected animal plays, what threatens it and how its people rise (SpeciesTips)
	var tip_arch: String = str(Archetypes.LIST[arch_idx]["id"])
	var ty := 200.0 + rows_vis * 128.0 + 8.0
	for k in 3:
		if SpeciesTips.line(tip_arch, k) != "":
			UiKit.text_c(self, ["Plays: ", "Peril: ", "Rises: "][k] + SpeciesTips.line(tip_arch, k), Vector2(64, ty + 16 + k * 19), 13, Color(0.97, 0.92, 0.78) if k == 0 else Color(0.85, 0.8, 0.68), 1130)
	var tot_rows := (Archetypes.LIST.size() + 4) / 5
	if tot_rows > rows_vis:
		UiKit.text_c(self, "Mouse wheel: more animals (%d-%d of %d)" % [scroll_row * 5 + 1, mini((scroll_row + rows_vis) * 5, Archetypes.LIST.size()), Archetypes.LIST.size()], Vector2(500, size.y - 60), 14, Color(0.95, 0.9, 0.75))
	for d in 3:
		var r := Rect2(60 + d * 200, size.y - 170, 190, 60)
		UiKit.panel(self, r, 0.97 if d == depth_idx else 0.7)
		if d == depth_idx: draw_rect(r.grow(3), UiKit.RUST, false, 3.0)
		UiKit.text_c(self, DEPTHS[d][0], r.position + Vector2(10, 26), 16, UiKit.INK)
		UiKit.text_c(self, DEPTHS[d][2], r.position + Vector2(10, 46), 12, UiKit.INK.lightened(0.25))

func _rows_visible() -> int:
	return maxi(1, int((size.y - 200.0 - 180.0) / 128.0))

func _blurb(a: Dictionary) -> String:
	var g: Dictionary = a["g"]
	var tags := []
	if g.get("burrow", 0.0) > 0.6: tags.append("digs")
	if g.get("climb", 0.0) > 0.6: tags.append("climbs")
	if g.get("aqua", 0.0) > 0.6: tags.append("swims")
	if g.get("wing", 0.0) > 0.5: tags.append("flies")
	if g.get("secrete", 0.0) > 0.6: tags.append("spins silk")
	if g.get("social", 0.0) > 0.7: tags.append("social")
	if g.get("toxin", 0.0) > 0.6: tags.append("toxic")
	if g.get("speed", 0.0) > 0.8: tags.append("swift")
	return ", ".join(tags) if not tags.is_empty() else "adaptable"

func _draw_settings(sz: Vector2) -> void:
	var x0 := sz.x * 0.5 - 200.0
	UiKit.panel(self, Rect2(x0 - 40, 100, 480, 560))
	UiKit.text_c(self, "Settings", Vector2(x0, 150), 34, UiKit.INK)
	UiKit.slider(self, Rect2(x0, 190, 400, 20), Settings.master, "Master volume")
	UiKit.slider(self, Rect2(x0, 250, 400, 20), Settings.sfx, "Effects")
	UiKit.slider(self, Rect2(x0, 310, 400, 20), Settings.music, "Ambience & music")
	UiKit.slider(self, Rect2(x0, 370, 400, 20), (Settings.ui_scale - 0.8) / 0.7, "Interface size")
	UiKit.checkbox(self, Vector2(x0, 430), Settings.hints, "Teaching hints")
	UiKit.checkbox(self, Vector2(x0, 464), Settings.show_numbers, "Damage numbers")
	UiKit.checkbox(self, Vector2(x0, 498), Settings.reduce_motion, "Reduce motion")
	UiKit.checkbox(self, Vector2(x0, 532), Settings.high_contrast, "High-contrast outlines")
	UiKit.checkbox(self, Vector2(x0, 566), Settings.captions, "Captions for sound cues")
	UiKit.checkbox(self, Vector2(x0, 600), Settings.colorblind, "Colour-blind palette (blue / orange)")
	UiKit.checkbox(self, Vector2(x0, 632), Settings.tooltips, "Hover tooltips")

func _draw_gen(sz: Vector2) -> void:
	UiKit.title_text(self, "The world is waking...", Vector2(sz.x * 0.5 - 280, 150), 50)
	var r := Rect2(sz.x * 0.5 - 300, 190, 600, 22)
	draw_rect(r, Color(0.2, 0.15, 0.2, 0.6)); draw_rect(Rect2(r.position, Vector2(r.size.x * gen_progress, r.size.y)), UiKit.GOLD); draw_rect(r, UiKit.INK, false, 2.0)
	var y := 250.0
	for l in gen_lines.slice(-12):
		UiKit.text_c(self, l, Vector2(sz.x * 0.5 - 300, y), 16, Color(0.95, 0.9, 0.75)); y += 24


func _draw_controls(sz: Vector2) -> void:
	UiKit.panel(self, Rect2(sz.x * 0.5 - 450, 50, 900, sz.y - 130))
	UiKit.text_c(self, "Controls", Vector2(sz.x * 0.5 - 420, 100), 34, UiKit.INK)
	UiKit.text_c(self, "Click an action, then press the new key (Esc cancels). Taking a key already in use swaps the two.", Vector2(sz.x * 0.5 - 420, 126), 13, UiKit.INK.lightened(0.2))
	ctl_rects.clear()
	var per_col := 12
	for i in Keys.ACTIONS.size():
		var a: Array = Keys.ACTIONS[i]
		var col := i / per_col; var row := i % per_col
		var r := Rect2(sz.x * 0.5 - 430 + col * 440, 150 + row * 36, 410, 31)
		ctl_rects.append(r)
		var waiting: bool = rebind == a[0]
		draw_rect(r, Color(UiKit.GOLD.r, UiKit.GOLD.g, UiKit.GOLD.b, 0.45 if waiting else 0.12))
		draw_rect(r, UiKit.INK, false, 1.2)
		UiKit.text_c(self, str(a[1]), r.position + Vector2(10, 21), 15, UiKit.INK, 250)
		UiKit.text_c(self, "press a key..." if waiting else Keys.label(a[0]), r.position + Vector2(270, 21), 15, UiKit.RUST if waiting else UiKit.INK, 130)
	if rebind_note != "": UiKit.text_c(self, rebind_note, Vector2(sz.x * 0.5 - 420, sz.y - 90), 14, UiKit.RUST)
