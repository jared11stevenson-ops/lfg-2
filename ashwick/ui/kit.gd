class_name Kit
## Small widget factory so every screen shares one look.
const INK := Color("0e0f14"); const PANEL := Color("171920"); const EDGE := Color("3b3a3a"); const TEXT := Color("dcd3bd"); const DIM := Color("8f8a7c"); const GOLD := Color("e0b45a"); const BLOOD := Color("b3202c"); const MOON := Color("7fb0f0")
static var _theme: Theme
static var bold: Font = _font("Bold")
static var body: Font = _font("Regular")
static func _font(w: String) -> Font: ## lining figures: numbers must read at a glance
	var f := FontVariation.new(); f.base_font = load("res://assets/fonts/EBGaramond12-%s.otf" % w); f.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("lnum"): 1}; return f
static func box(bg: Color, edge := EDGE, w := 1, r := 4, m := 14) -> StyleBoxFlat:
	var b := StyleBoxFlat.new(); b.bg_color = bg; b.border_color = edge; b.set_border_width_all(w); b.set_corner_radius_all(r); b.set_content_margin_all(m); return b
static func theme() -> Theme:
	if _theme: return _theme
	var t := Theme.new(); t.default_font = body; t.default_font_size = 23; t.set_color("font_color", "Label", TEXT); t.set_color("default_color", "RichTextLabel", TEXT); t.set_font("bold_font", "RichTextLabel", bold); t.set_font("normal_font", "RichTextLabel", body); t.set_font_size("normal_font_size", "RichTextLabel", 22); t.set_font_size("bold_font_size", "RichTextLabel", 22)
	t.set_stylebox("normal", "Button", box(Color("23252e"), Color("4a4740"))); t.set_stylebox("hover", "Button", box(Color("2b2e39"), Color("6a6250"))); t.set_stylebox("pressed", "Button", box(Color("3a2a22"), GOLD)); t.set_stylebox("disabled", "Button", box(Color("16171c"), Color("2a2a2c"))); t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT); t.set_color("font_hover_color", "Button", Color.WHITE); t.set_color("font_pressed_color", "Button", GOLD); t.set_color("font_disabled_color", "Button", Color("5e5b54")); t.set_font("font", "Button", bold); t.set_font_size("font_size", "Button", 22)
	t.set_stylebox("panel", "PanelContainer", box(PANEL)); var sb := box(Color("4a4740"), EDGE, 0, 3, 5); t.set_stylebox("grabber", "VScrollBar", sb); t.set_stylebox("scroll", "VScrollBar", box(Color("121317"), EDGE, 0, 3, 5)); t.set_constant("separation", "VBoxContainer", 10); t.set_constant("separation", "HBoxContainer", 10)
	_theme = t; return t
static func label(s: String, size := 23, col := TEXT, b := false) -> Label:
	var l := Label.new(); l.text = s; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", col); if b: l.add_theme_font_override("font", bold)
	return l
static func wrap(s: String, size := 22, col := TEXT) -> Label: var l := label(s, size, col); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; return l
static func rich(s: String) -> RichTextLabel: var l := RichTextLabel.new(); l.bbcode_enabled = true; l.fit_content = true; l.text = s; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.mouse_filter = Control.MOUSE_FILTER_PASS; return l
static func button(s: String, f: Callable, minw := 0, primary := false) -> Button:
	var b := Button.new(); b.text = s; b.custom_minimum_size = Vector2(minw, 62); b.pressed.connect(func(): Sfx.play("ui"); f.call()); b.mouse_filter = Control.MOUSE_FILTER_PASS
	if primary: b.add_theme_stylebox_override("normal", box(Color("5c1a20"), GOLD, 2)); b.add_theme_stylebox_override("hover", box(Color("74222a"), GOLD, 2)); b.add_theme_color_override("font_color", Color("ffe9c0"))
	return b
static func row(a: Array, sep := 10) -> HBoxContainer: var h := HBoxContainer.new(); h.add_theme_constant_override("separation", sep); _all(h, a); return h
static func col(a: Array, sep := 10) -> VBoxContainer: var h := VBoxContainer.new(); h.add_theme_constant_override("separation", sep); _all(h, a); return h
static func _all(h: Control, a: Array) -> void: for x in a: h.add_child(x)
static func card(a: Array, edge := EDGE) -> PanelContainer: var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", box(Color("1d1f27"), edge)); p.add_child(col(a, 6)); p.mouse_filter = Control.MOUSE_FILTER_PASS; p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; return p
static func scroll(c: Control) -> ScrollContainer: var s := ScrollContainer.new(); s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; s.size_flags_vertical = Control.SIZE_EXPAND_FILL; s.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s.add_child(c); return s
static func bar(v: float, mx: float, c: Color, h := 14) -> ProgressBar: var p := ProgressBar.new(); p.show_percentage = false; p.max_value = mx; p.value = v; p.custom_minimum_size = Vector2(120, h); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; p.size_flags_vertical = Control.SIZE_SHRINK_CENTER; p.add_theme_stylebox_override("background", box(Color("0b0c10"), EDGE, 1, 2, 0)); p.add_theme_stylebox_override("fill", box(c, c, 0, 2, 0)); p.mouse_filter = Control.MOUSE_FILTER_IGNORE; return p
static func fill(c: Control) -> Control: c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); return c
static func icon(ci: CanvasItem, k: String, c: Vector2, r: float, col: Color) -> void: ## vector glyphs, one per skill kind
	var L := func(a: Array, w := 4.0):
		var p := PackedVector2Array(); for q in a: p.append(c + Vector2(q[0], q[1]) * r)
		ci.draw_polyline(p, col, w, true)
	match k:
		"attack": L.call([[-.55, .55], [.5, -.5]], 7); L.call([[.5, -.5], [.6, -.6]], 4); L.call([[-.45, .1], [-.1, .45]], 6)
		"dodge": for i in 3: L.call([[-.5 + i * .35, -.35], [-.2 + i * .35, 0], [-.5 + i * .35, .35]], 5)
		"lock": ci.draw_arc(c, r * .5, 0, TAU, 24, col, 3, true); for i in 4: var v := Vector2.from_angle(i * PI / 2) * r; ci.draw_line(c + v * .35, c + v * .75, col, 3)
		"hand": ci.draw_circle(c + Vector2(0, r * .15), r * .3, col); for i in 4: L.call([[-.24 + i * .16, .1], [-.3 + i * .2, -.5 + absf(i - 1.5) * .1]], 7)
		"dash": L.call([[-.6, .3], [.5, .3 - .3]], 6); L.call([[.15, -.35], [.6, 0], [.15, .35]], 6)
		"nova", "wave": for i in 8: var v := Vector2.from_angle(i * PI / 4) * r; ci.draw_line(c + v * .3, c + v * .68, col, 5)
		"arc": ci.draw_arc(c + Vector2(0, r * .3), r * .7, -PI + .3, -.3, 20, col, 8, true)
		"spin": for i in 3: ci.draw_arc(c, r * .55, i * TAU / 3, i * TAU / 3 + 1.5, 12, col, 7, true)
		"shot": for i in 3: var v := Vector2.from_angle(-PI / 2 + (i - 1) * .5) * r; ci.draw_line(c - Vector2(0, -r * .4), c + v * .6, col, 4); ci.draw_circle(c + v * .62, r * .1, col)
		"rain": for i in 5: L.call([[-.5 + i * .25, -.5 + (i % 2) * .3], [-.6 + i * .25, .1 + (i % 2) * .3]], 5)
		"pool": for i in 3: ci.draw_arc(c, r * (.22 + i * .2), 0, TAU, 22, col, 4, true)
		"summon": ci.draw_circle(c + Vector2(0, r * .2), r * .28, col); for i in 4: ci.draw_circle(c + Vector2.from_angle(-PI + .45 + i * .75) * r * .5 + Vector2(0, r * .1), r * .13, col)
		"mark", "possess": ci.draw_arc(c + Vector2(0, r * .35), r * .7, -PI + .6, -.6, 18, col, 5, true); ci.draw_arc(c - Vector2(0, r * .35), r * .7, .6, PI - .6, 18, col, 5, true); ci.draw_circle(c, r * .18, col)
		"sentence", "judgment": L.call([[-.5, .55], [.1, -.05]], 7); L.call([[-.2, -.35], [.4, .25]], 14)
		"banish": L.call([[0, -.6], [0, .6]], 8); L.call([[-.35, -.22], [.35, -.22]], 8)
		"turret": L.call([[-.6, -.1], [0, -.4], [.6, -.1]], 5); L.call([[0, -.55], [0, .6]], 6)
		"trap": ci.draw_arc(c, r * .5, 0, PI, 16, col, 5, true); for i in 5: L.call([[-.5 + i * .25, 0], [-.38 + i * .25, -.3], [-.25 + i * .25, 0]], 3)
		"buff": for i in 2: L.call([[-.4, .2 - i * .4], [0, -.15 - i * .4], [.4, .2 - i * .4]], 7)
		"riders": for i in 4: var v := Vector2.from_angle(PI / 4 + i * PI / 2) * r; ci.draw_line(c + v * .15, c + v * .65, col, 6); ci.draw_circle(c + v * .68, r * .1, col)
