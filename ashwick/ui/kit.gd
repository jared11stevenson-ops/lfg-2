class_name Kit
## Small widget factory so every screen shares one look.
const INK := Color("0e0f14"); const PANEL := Color("171920"); const EDGE := Color("3b3a3a"); const TEXT := Color("dcd3bd"); const DIM := Color("8f8a7c"); const GOLD := Color("e0b45a"); const BLOOD := Color("b3202c"); const MOON := Color("7fb0f0")
static var _theme: Theme
static var body: Font = _font("EBGaramond12-Regular")
static var bold: Font = _bold()
static func _font(w: String) -> Font: ## lining figures: numbers must read at a glance
	var f := FontVariation.new(); f.base_font = load("res://assets/fonts/%s.otf" % w); f.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("lnum"): 1}; return f
static func _bold() -> Font: ## the bold cut has no lining figures, so its copy here has no figures at all and borrows thickened ones from the regular
	var d: FontVariation = _font("EBGaramond12-Regular"); d.variation_embolden = 0.55; var f := FontVariation.new(); f.base_font = load("res://assets/fonts/AshwickSerif-Bold.otf"); f.fallbacks = [d]; f.opentype_features = d.opentype_features; return f
static func box(bg: Color, edge := EDGE, w := 1, r := 4, m := 14) -> StyleBoxFlat:
	var b := StyleBoxFlat.new(); b.bg_color = bg; b.border_color = edge; b.set_border_width_all(w); b.set_corner_radius_all(r); b.set_content_margin_all(m); return b
static var _tx := {}
static func tex(n: String) -> Texture2D: ## menu art by name: ui/ first, then icons/
	if not _tx.has(n):
		_tx[n] = null
		for p in ["res://assets/ui/%s.png" % n, "res://assets/ui/%s.webp" % n, "res://assets/icons/%s.png" % n, "res://assets/glyph/%s.png" % n]: if ResourceLoader.exists(p): _tx[n] = load(p); break
	return _tx[n]
static func plate(n: String, m := 16, edge := 18) -> StyleBoxTexture: ## a nine-patch frame from assets/ui
	var b := StyleBoxTexture.new(); b.texture = tex(n); b.set_texture_margin_all(edge); b.set_content_margin_all(m); return b
static func btn_box(n: String) -> StyleBoxTexture: var b := plate(n, 18, 18); b.content_margin_top = 8; b.content_margin_bottom = 8; return b
const RES_PIC := {"food": "berries", "water": "i_water", "gold": "i_gold", "medicine": "i_medicine", "pale_wool": "i_pale_wool", "mire_heart": "i_mire_heart", "cinder_antler": "i_cinder_antler"}
static func pic(n: String, s := 40.0, dim := false) -> TextureRect:
	var r := TextureRect.new(); r.texture = tex(n); r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; r.custom_minimum_size = Vector2(s, s); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; r.size_flags_vertical = Control.SIZE_SHRINK_CENTER; if dim: r.modulate = Color(0.55, 0.55, 0.6, 0.7)
	return r
static func chip(k: String, txt: String, col := TEXT, s := 30.0) -> HBoxContainer: ## picture and number
	var h := row([pic(RES_PIC.get(k, k), s), label(txt, 20, col, true)], 5); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; return h
static func flow(a: Array, sep := 14) -> HFlowContainer: var f := HFlowContainer.new(); f.add_theme_constant_override("h_separation", sep); f.add_theme_constant_override("v_separation", 4); f.size_flags_horizontal = Control.SIZE_EXPAND_FILL; f.mouse_filter = Control.MOUSE_FILTER_IGNORE; _all(f, a); return f
static func cost(c: Dictionary) -> Control: return flow(c.keys().map(func(k): return chip(k, "%d" % c[k], TEXT if Game.res(k) >= c[k] else Color("ff7a6a"), 26)), 12)
static func purse(all := true) -> Control: ## everything in the stores
	return flow(Game.s.res.keys().filter(func(k): return Db.t.resources.has(k) and (Game.res(k) > 0 or not all)).map(func(k): return chip(k, "%d" % Game.res(k), Color(Db.t.resources[k].col).lightened(0.35), 32)), 16)
static func rar(it: Dictionary) -> Color: return Color(Db.t.rarity[str(int(it.rar))].col)
static func item_pic(it: Dictionary) -> String: return it.base if it.slot == "weapon" and tex(it.base) else ("w_sword" if it.slot == "weapon" else "i_" + it.slot)
static func tile(it: Variant, slot := "", s := 100.0, on := false, mark := 0, f := Callable()) -> Button: ## one item, or an empty slot. mark: 1 better, -1 cannot be worn
	var b := Button.new(); b.custom_minimum_size = Vector2(s, s); b.mouse_filter = Control.MOUSE_FILTER_PASS; for k in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(k, plate("slot", 0) if k != "focus" else StyleBoxEmpty.new())
	b.pressed.connect(func(): Sfx.play("ui"); if f.is_valid(): f.call())
	b.draw.connect(func():
		var r := Rect2(Vector2.ZERO, b.size); var t := tex(item_pic(it) if it else ("w_sword" if slot == "weapon" else "i_" + slot)); var c := rar(it) if it else EDGE
		if it: b.draw_texture_rect(tex("glow"), r.grow(-2), false, Color(c, 0.5 if it.rar > 0 else 0.2))
		if t: b.draw_texture_rect(t, r.grow(-s * 0.13), false, Color.WHITE if it and mark >= 0 else Color(0.35, 0.36, 0.42, 0.55 if it else 0.3))
		if it: var q := box(Color.TRANSPARENT, Color(c, 0.95 if mark >= 0 else 0.4), 2, 7, 0); b.draw_style_box(q, r.grow(-5))
		if on: b.draw_style_box(box(Color(GOLD, 0.1), GOLD, 3, 9, 0), r.grow(1))
		if it and it.up > 0: _tag(b, "+%d" % it.up, Vector2(10, s - 12), GOLD)
		if it: _tag(b, str(int(it.lvl)), Vector2(s - 12 - bold.get_string_size(str(int(it.lvl)), 0, -1, 18).x, s - 12), TEXT)
		if mark == 1: var p := Vector2(s - 20, 20); b.draw_circle(p, 12, Color("1d3a22")); b.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -7), p + Vector2(7, 5), p + Vector2(-7, 5)]), Color("7fe07a")))
	return b
static func _tag(ci: CanvasItem, t: String, p: Vector2, c: Color) -> void: ci.draw_string_outline(bold, p, t, 0, -1, 18, 6, Color(0, 0, 0, 0.9)); ci.draw_string(bold, p, t, 0, -1, 18, c)
static func back() -> TextureRect: var r := TextureRect.new(); r.texture = tex("back"); r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; r.mouse_filter = Control.MOUSE_FILTER_STOP; fill(r); return r
static func lit(bg: Color, edge: Color, w := 1) -> StyleBoxFlat: ## raised plate: heavier foot, soft drop shadow
	var b := box(bg, edge, w, 5); b.border_width_bottom = w + 2; b.shadow_color = Color(0, 0, 0, 0.35); b.shadow_size = 3; b.shadow_offset = Vector2(0, 2); return b
static func inset() -> float: ## camera cut-out and rounded corners, in canvas units
	if not OS.has_feature("mobile"): return 0.0
	var w := DisplayServer.window_get_size(); var a := DisplayServer.get_display_safe_area(); var m := maxi(a.position.x, w.x - a.end.x); return clampf(m * 720.0 / maxf(1, w.y), 0, 110)
static func vignette(a := 0.55) -> TextureRect:
	var g := Gradient.new(); g.offsets = PackedFloat32Array([0.0, 0.55, 1.0]); g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0.01, 0.01, 0.03, a)]); var x := GradientTexture2D.new(); x.gradient = g; x.fill = GradientTexture2D.FILL_RADIAL; x.fill_from = Vector2(0.5, 0.5); x.fill_to = Vector2(1.08, 1.0); x.width = 128; x.height = 64
	var r := TextureRect.new(); r.texture = x; r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; r.stretch_mode = TextureRect.STRETCH_SCALE; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; fill(r); return r
static func rule(col := GOLD) -> Control: ## ornament line with a diamond
	var c := Control.new(); c.custom_minimum_size = Vector2(0, 12); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.draw.connect(func(): var y := 6.0; var m := c.size.x / 2; c.draw_line(Vector2(0, y), Vector2(m - 12, y), Color(col, 0.35), 1.5); c.draw_line(Vector2(m + 12, y), Vector2(c.size.x, y), Color(col, 0.35), 1.5); c.draw_colored_polygon(PackedVector2Array([Vector2(m - 6, y), Vector2(m, y - 6), Vector2(m + 6, y), Vector2(m, y + 6)]), Color(col, 0.8))); return c
static func strip(b: Button, col: Color) -> void: ## colour stripe on a list row
	b.draw.connect(func(): b.draw_rect(Rect2(5, 9, 5, b.size.y - 18), col.darkened(0.1)))
static func theme() -> Theme:
	if _theme: return _theme
	var t := Theme.new(); t.default_font = body; t.default_font_size = 23; t.set_color("font_color", "Label", TEXT); t.set_color("default_color", "RichTextLabel", TEXT); t.set_font("bold_font", "RichTextLabel", bold); t.set_font("normal_font", "RichTextLabel", body); t.set_font_size("normal_font_size", "RichTextLabel", 22); t.set_font_size("bold_font_size", "RichTextLabel", 22)
	t.set_stylebox("normal", "Button", btn_box("btn")); t.set_stylebox("hover", "Button", btn_box("btn")); t.set_stylebox("pressed", "Button", btn_box("btn_dn")); t.set_stylebox("disabled", "Button", btn_box("btn_off")); t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT); t.set_color("font_hover_color", "Button", Color.WHITE); t.set_color("font_pressed_color", "Button", GOLD); t.set_color("font_disabled_color", "Button", Color("5e5b54")); t.set_font("font", "Button", bold); t.set_font_size("font_size", "Button", 22)
	t.set_stylebox("panel", "PanelContainer", plate("card")); var sb := box(Color("4a4740"), EDGE, 0, 3, 5); t.set_stylebox("grabber", "VScrollBar", sb); t.set_stylebox("scroll", "VScrollBar", box(Color("121317"), EDGE, 0, 3, 5)); t.set_constant("separation", "VBoxContainer", 10); t.set_constant("separation", "HBoxContainer", 10)
	_theme = t; return t
static func label(s: String, size := 23, col := TEXT, b := false) -> Label:
	var l := Label.new(); l.text = s; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", col); if b: l.add_theme_font_override("font", bold)
	return l
static func wrap(s: String, size := 22, col := TEXT) -> Label: var l := label(s, size, col); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; return l
static func rich(s: String) -> RichTextLabel: var l := RichTextLabel.new(); l.bbcode_enabled = true; l.fit_content = true; l.text = s; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.mouse_filter = Control.MOUSE_FILTER_PASS; return l
static var ital: Font = _ital()
static func _ital() -> Font: var f := FontVariation.new(); f.base_font = body; f.variation_transform = Transform2D(Vector2(1, 0.0), Vector2(0.21, 1), Vector2.ZERO); return f
static func ink(s: String) -> String: ## *stars* mean a slanted hand
	var p := s.split("*"); var o := ""; for i in p.size(): o += ("[i]%s[/i]" % p[i]) if i % 2 == 1 and i < p.size() - 1 else p[i]
	return o
static func page(s: String) -> Control: ## a found page: old paper, brown ink
	var l := rich(ink(s)); l.add_theme_font_override("italics_font", ital); l.add_theme_color_override("default_color", Color("2a1c14")); for k in ["normal_font_size", "italics_font_size", "bold_font_size"]: l.add_theme_font_size_override(k, 26)
	l.add_theme_constant_override("line_separation", 5); var p := PanelContainer.new(); var b := plate("paper", 44, 60); b.content_margin_top = 34; b.content_margin_bottom = 40; p.add_theme_stylebox_override("panel", b); p.add_child(l); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; p.mouse_filter = Control.MOUSE_FILTER_PASS; return p
static func button(s: String, f: Callable, minw := 0, primary := false) -> Button:
	var b := Button.new(); b.text = s; b.custom_minimum_size = Vector2(minw, 62); b.pressed.connect(func(): Sfx.play("ui"); f.call()); b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.button_down.connect(func(): b.pivot_offset = b.size / 2; b.create_tween().tween_property(b, "scale", Vector2(0.97, 0.94), 0.05)); b.button_up.connect(func(): b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	if primary: b.add_theme_stylebox_override("normal", btn_box("btn_hi")); b.add_theme_stylebox_override("hover", btn_box("btn_hi")); b.add_theme_color_override("font_color", Color("ffe9c0"))
	return b
static func row(a: Array, sep := 10) -> HBoxContainer: var h := HBoxContainer.new(); h.add_theme_constant_override("separation", sep); _all(h, a); return h
static func col(a: Array, sep := 10) -> VBoxContainer: var h := VBoxContainer.new(); h.add_theme_constant_override("separation", sep); _all(h, a); return h
static func _all(h: Control, a: Array) -> void: for x in a: h.add_child(x)
static func card(a: Array, edge := EDGE) -> PanelContainer:
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", plate("card" if edge == EDGE else "card_on")); p.add_child(col(a, 6)); p.mouse_filter = Control.MOUSE_FILTER_PASS; p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if edge != EDGE and edge != GOLD: p.draw.connect(func(): p.draw_rect(Rect2(10, 5, p.size.x - 20, 2), Color(edge, 0.8)))
	return p
static func scroll(c: Control) -> ScrollContainer: var s := ScrollContainer.new(); s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; s.size_flags_vertical = Control.SIZE_EXPAND_FILL; s.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s.add_child(c); return s
static func bar(v: float, mx: float, c: Color, h := 14) -> ProgressBar: var p := ProgressBar.new(); p.show_percentage = false; p.max_value = mx; p.value = v; p.custom_minimum_size = Vector2(120, h); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; p.size_flags_vertical = Control.SIZE_SHRINK_CENTER; p.add_theme_stylebox_override("background", box(Color("0b0c10"), EDGE, 1, 2, 0)); p.add_theme_stylebox_override("fill", box(c, c, 0, 2, 0)); p.mouse_filter = Control.MOUSE_FILTER_IGNORE; return p
static func fill(c: Control) -> Control: c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); return c
static func sigil(ci: CanvasItem, seed_s: String, c: Vector2, r: float, col: Color) -> void: ## every omen gets its own mark, grown from its name
	var h := hash(seed_s); var n := 3 + h % 5; var pts := PackedVector2Array(); ci.draw_circle(c, r * 1.15, Color(col, 0.08)); ci.draw_arc(c, r, 0, TAU, 48, Color(col, 0.9), 2.5, true); ci.draw_arc(c, r * 0.86, 0, TAU, 48, Color(col, 0.35), 1.5, true)
	var step := 2 if n > 4 and (h >> 4) % 2 == 0 else 1
	for i in n + 1: pts.append(c + Vector2.from_angle(-PI / 2 + i * step * TAU / n) * r * 0.86)
	ci.draw_polyline(pts, Color(col, 0.95), 3, true)
	for i in n:
		var v := Vector2.from_angle(-PI / 2 + (i + 0.5) * TAU / n)
		match (h >> 6) % 4:
			0: ci.draw_line(c, c + v * r * 0.6, Color(col, 0.7), 2.5, true)
			1: ci.draw_circle(c + v * r * 0.5, r * 0.08, col)
			2: ci.draw_arc(c + v * r * 0.45, r * 0.18, 0, TAU, 16, Color(col, 0.8), 2, true)
			3: ci.draw_line(c + v * r * 0.3, c + v.rotated(0.5) * r * 0.62, Color(col, 0.8), 3, true)
	ci.draw_circle(c, r * (0.1 + 0.04 * ((h >> 9) % 4)), col)
static var _gl := {}
static func glyph(k: String) -> Texture2D: ## white menu marks and painted skill buttons, from tools/make_glyphs.js
	if not _gl.has(k): var p := "res://assets/glyph/%s.png" % k; _gl[k] = load(p) if ResourceLoader.exists(p) else null
	return _gl[k]
static func icon(ci: CanvasItem, k: String, c: Vector2, r: float, col: Color) -> void: ## a mark by name: the drawn set first, then the old vector shapes
	var g := glyph(k); if g: ci.draw_texture_rect(g, Rect2(c - Vector2.ONE * r * 0.72, Vector2.ONE * r * 1.44), false, col); return
	var z := clampf(r / 36.0, 0.5, 1.4)
	var L := func(a: Array, w := 4.0):
		var p := PackedVector2Array(); for q in a: p.append(c + Vector2(q[0], q[1]) * r)
		ci.draw_polyline(p, col, w * clampf(r / 36.0, 0.5, 1.4), true)
	match k:
		"attack": L.call([[-.55, .55], [.5, -.5]], 7); L.call([[.5, -.5], [.6, -.6]], 4); L.call([[-.45, .1], [-.1, .45]], 6)
		"dodge": for i in 3: L.call([[-.5 + i * .35, -.35], [-.2 + i * .35, 0], [-.5 + i * .35, .35]], 5)
		"lock": ci.draw_arc(c, r * .5, 0, TAU, 24, col, 3 * z, true); for i in 4: var v := Vector2.from_angle(i * PI / 2) * r; ci.draw_line(c + v * .35, c + v * .75, col, 3 * z)
		"hand": ci.draw_circle(c + Vector2(0, r * .15), r * .3, col); for i in 4: L.call([[-.24 + i * .16, .1], [-.3 + i * .2, -.5 + absf(i - 1.5) * .1]], 7)
		"dash": L.call([[-.6, .3], [.5, .3 - .3]], 6); L.call([[.15, -.35], [.6, 0], [.15, .35]], 6)
		"home": L.call([[-.6, 0], [0, -.55], [.6, 0]], 6); L.call([[-.4, 0], [-.4, .5], [.4, .5], [.4, 0]], 5); ci.draw_circle(c + Vector2(0, r * .2), r * .13, col); L.call([[-.13, .38], [0, .24], [.13, .38]], 4)
		"ride": ci.draw_circle(c + Vector2(0, r * .22), r * .27, col); for i in 4: ci.draw_circle(c + Vector2.from_angle(-PI + .42 + i * .76) * r * .52 + Vector2(0, r * .12), r * .13, col)
		"whirl": for i in 3: ci.draw_arc(c, r * (.2 + i * .2), i * 1.9, i * 1.9 + 4.2, 20, col, 5 * z, true)
		"restore": ci.draw_arc(c, r * .55, -2.2, 2.6, 22, col, 6 * z, true); L.call([[-.55, -.62], [-.32, -.42], [-.6, -.22]], 5); L.call([[0, .3], [0, -.3]], 6); L.call([[-.3, 0], [.3, 0]], 6)
		"bind": ci.draw_arc(c, r * .58, 0, TAU, 26, col, 7 * z, true); for q in 2: L.call([[0, -.34 + .68 * q], [.3, .17 - .34 * q], [-.3, .17 - .34 * q], [0, -.34 + .68 * q]], 3)
		"host": for i in 5: var v := Vector2.from_angle(-PI / 2 + i * TAU / 5) * r * .5; ci.draw_circle(c + v, r * .16, col); L.call([[v.x / r - .1, v.y / r - .12], [v.x / r - .17, v.y / r - .32]], 4); L.call([[v.x / r + .1, v.y / r - .12], [v.x / r + .17, v.y / r - .32]], 4)
		"lure": L.call([[-.25, -.35], [.25, -.35], [.32, .4], [-.32, .4], [-.25, -.35]], 5); ci.draw_circle(c + Vector2(0, r * .08), r * .15, col); ci.draw_arc(c - Vector2(0, r * .35), r * .2, -PI, 0, 12, col, 4 * z, true)
		"finish": L.call([[0, .65], [-.1, -.05]], 7); L.call([[0, .65], [.1, -.05]], 7); L.call([[-.45, -.25], [.45, -.25]], 15); L.call([[.1, -.35], [.35, -.7]], 5)
		"sleep": L.call([[-.5, -.1], [-.05, -.1], [-.5, .5], [-.05, .5]], 6); L.call([[.1, -.6], [.5, -.6], [.1, -.1], [.5, -.1]], 5)
		"nova", "wave": for i in 8: var v := Vector2.from_angle(i * PI / 4) * r; ci.draw_line(c + v * .3, c + v * .68, col, 5 * z)
		"arc": ci.draw_arc(c + Vector2(0, r * .3), r * .7, -PI + .3, -.3, 20, col, 8 * z, true)
		"spin": for i in 3: ci.draw_arc(c, r * .55, i * TAU / 3, i * TAU / 3 + 1.5, 12, col, 7 * z, true)
		"shot": for i in 3: var v := Vector2.from_angle(-PI / 2 + (i - 1) * .5) * r; ci.draw_line(c - Vector2(0, -r * .4), c + v * .6, col, 4 * z); ci.draw_circle(c + v * .62, r * .1, col)
		"rain": for i in 5: L.call([[-.5 + i * .25, -.5 + (i % 2) * .3], [-.6 + i * .25, .1 + (i % 2) * .3]], 5)
		"pool": for i in 3: ci.draw_arc(c, r * (.22 + i * .2), 0, TAU, 22, col, 4 * z, true)
		"summon": ci.draw_circle(c + Vector2(0, r * .2), r * .28, col); for i in 4: ci.draw_circle(c + Vector2.from_angle(-PI + .45 + i * .75) * r * .5 + Vector2(0, r * .1), r * .13, col)
		"mark", "possess": ci.draw_arc(c + Vector2(0, r * .35), r * .7, -PI + .6, -.6, 18, col, 5 * z, true); ci.draw_arc(c - Vector2(0, r * .35), r * .7, .6, PI - .6, 18, col, 5 * z, true); ci.draw_circle(c, r * .18, col)
		"sentence", "judgment": L.call([[-.5, .55], [.1, -.05]], 7); L.call([[-.2, -.35], [.4, .25]], 14)
		"banish": L.call([[0, -.6], [0, .6]], 8); L.call([[-.35, -.22], [.35, -.22]], 8)
		"turret": L.call([[-.6, -.1], [0, -.4], [.6, -.1]], 5); L.call([[0, -.55], [0, .6]], 6)
		"trap": ci.draw_arc(c, r * .5, 0, PI, 16, col, 5 * z, true); for i in 5: L.call([[-.5 + i * .25, 0], [-.38 + i * .25, -.3], [-.25 + i * .25, 0]], 3)
		"people": for i in 2: ci.draw_circle(c + Vector2(-.25 + i * .5, -.25) * r, r * .2, col); ci.draw_arc(c + Vector2(-.25 + i * .5, .5) * r, r * .3, -PI, 0, 14, col, 6 * z, true)
		"needs": L.call([[-.55, .1], [-.25, .1], [-.1, -.45], [.12, .5], [.28, .1], [.58, .1]], 5)
		"build": L.call([[-.55, 0], [0, -.55], [.55, 0]], 5); L.call([[-.38, 0], [-.38, .5], [.38, .5], [.38, 0]], 5); L.call([[0, .5], [0, .15]], 8)
		"defend": for i in 3: L.call([[-.5 + i * .5, .5], [-.5 + i * .5, -.25], [-.38 + i * .5, -.6]], 6); L.call([[-.7, .15], [.7, .15]], 5)
		"jobs": L.call([[-.45, .5], [.25, -.2]], 6); L.call([[-.05, -.5], [.55, .1]], 11)
		"gear": L.call([[-.45, -.45], [.45, -.45], [.42, .1], [0, .6], [-.42, .1], [-.45, -.45]], 5); L.call([[0, -.4], [0, .5]], 3)
		"tree": L.call([[0, .6], [0, 0], [-.4, -.4]], 5); L.call([[0, 0], [.4, -.4]], 5); for q in [[0, .6], [0, 0], [-.4, -.45], [.4, -.45]]: ci.draw_circle(c + Vector2(q[0], q[1]) * r, r * .15, col)
		"craft": L.call([[-.5, .45], [.5, .45]], 7); L.call([[0, .4], [0, .05]], 10); L.call([[-.6, -.1], [.45, -.1]], 13); L.call([[-.25, -.55], [.35, -.35]], 6)
		"rivals": L.call([[-.45, .6], [-.45, -.55], [.5, -.35], [-.4, -.05]], 5)
		"codex": L.call([[0, -.35], [-.55, -.45], [-.55, .4], [0, .5], [.55, .4], [.55, -.45], [0, -.35], [0, .5]], 4)
		"settings": ci.draw_arc(c, r * .32, 0, TAU, 24, col, 5 * z, true); for i in 8: var v := Vector2.from_angle(i * PI / 4) * r; ci.draw_line(c + v * .38, c + v * .62, col, 6 * z)
		"close": L.call([[-.4, -.4], [.4, .4]], 6); L.call([[.4, -.4], [-.4, .4]], 6)
		"area", "reach": ci.draw_arc(c, r * .22, 0, TAU, 18, col, 4 * z, true); ci.draw_arc(c, r * .6, 0, TAU, 28, col, 3 * z, true); for i in 4: var v := Vector2.from_angle(i * PI / 2) * r; ci.draw_line(c + v * .3, c + v * .52, col, 4 * z)
		"clock", "cdr", "dodge_cd", "aspd": ci.draw_arc(c, r * .58, 0, TAU, 28, col, 4 * z, true); L.call([[0, -.4], [0, 0], [.28, .16]], 5)
		"ruin", "critd": for i in 5: var a := -PI / 2 + i * TAU / 5; L.call([[cos(a) * .65, sin(a) * .65], [cos(a + .63) * .25, sin(a + .63) * .25], [cos(a + 1.257) * .65, sin(a + 1.257) * .65]], 4)
		"burn": L.call([[0, .6], [-.4, .25], [-.25, -.15], [-.08, .02], [.05, -.6], [.38, .0], [.36, .35], [0, .6]], 5)
		"bleed", "lifesteal": L.call([[0, -.6], [-.35, .1], [-.28, .42], [0, .58], [.28, .42], [.35, .1], [0, -.6]], 5)
		"freeze": for i in 3: var v := Vector2.from_angle(i * PI / 3 + PI / 6) * r * .62; ci.draw_line(c - v, c + v, col, 4 * z); for w in [v, -v]: ci.draw_line(c + w * .6, c + w * .6 + w.rotated(.8) * .35, col, 3 * z); ci.draw_line(c + w * .6, c + w * .6 + w.rotated(-.8) * .35, col, 3 * z)
		"stun": for i in 3: L.call([[-.5 + i * .4, -.4], [-.3 + i * .4, 0], [-.55 + i * .4, 0], [-.3 + i * .4, .5]], 4)
		"pull": for i in 4: var v := Vector2.from_angle(PI / 4 + i * PI / 2); L.call([[v.x * .65, v.y * .65], [v.x * .2, v.y * .2]], 5)
		"repeat": ci.draw_arc(c, r * .5, -.4, PI * 1.5, 24, col, 6 * z, true); L.call([[-.2, -.72], [.08, -.5], [-.2, -.25]], 5)
		"heal", "hp", "regen": L.call([[0, -.5], [0, .5]], 13); L.call([[-.5, 0], [.5, 0]], 13)
		"armor", "thorns": L.call([[-.45, -.45], [0, -.58], [.45, -.45], [.4, .15], [0, .6], [-.4, .15], [-.45, -.45]], 5)
		"dmg", "fodder_dmg", "elite_dmg": L.call([[-.4, .4], [.5, -.5]], 7); L.call([[-.5, .05], [-.05, .5]], 6)
		"crit": ci.draw_arc(c, r * .5, 0, TAU, 24, col, 3 * z, true); ci.draw_circle(c, r * .14, col); for i in 4: var v := Vector2.from_angle(i * PI / 2) * r; ci.draw_line(c + v * .35, c + v * .7, col, 4 * z)
		"speed": for i in 3: L.call([[-.55 + i * .1, -.3 + i * .3], [.35 + i * .1, -.3 + i * .3]], 5)
		"xp", "loot", "magnet": L.call([[0, -.6], [.17, -.17], [.6, 0], [.17, .17], [0, .6], [-.17, .17], [-.6, 0], [-.17, -.17], [0, -.6]], 5)
		"ult_gain", "res": L.call([[.12, -.62], [-.35, .08], [0, .08], [-.12, .62], [.35, -.1], [0, -.1], [.12, -.62]], 4)
		"key": ci.draw_circle(c, r * .2, col); for i in 8: var v := Vector2.from_angle(i * PI / 4) * r; ci.draw_line(c + v * .3, c + v * (.68 if i % 2 == 0 else .5), col, 4 * z)
		"buff": for i in 2: L.call([[-.4, .2 - i * .4], [0, -.15 - i * .4], [.4, .2 - i * .4]], 7)
		"riders": for i in 4: var v := Vector2.from_angle(PI / 4 + i * PI / 2) * r; ci.draw_line(c + v * .15, c + v * .65, col, 6 * z); ci.draw_circle(c + v * .68, r * .1, col)
