class_name Ui
## Shared look: resin amber and bone on dark chitin.
const INK := Color("16110d"); const PANEL := Color("211913"); const EDGE := Color("4d3b28"); const BONE := Color("efe4cc"); const DIM := Color("a99a80"); const AMBER := Color("eda63c"); const ICE := Color("8fd6e0")
static var BLOOD := Color("d6452b"); static var LEAF := Color("7fc4a4")
## colour-safe mode swaps the red/green pair for orange/blue
static func palette(safe_: bool) -> void: BLOOD = Color("f08a24") if safe_ else Color("d6452b"); LEAF = Color("4f9be8") if safe_ else Color("7fc4a4")
static var _t: Theme; static var display: FontVariation; static var body: Font; static var bold: Font
static func fonts() -> void:
	if body: return
	body = load("res://assets/fonts/BarlowSemiCondensed-Medium.ttf"); bold = load("res://assets/fonts/BarlowSemiCondensed-SemiBold.ttf"); display = FontVariation.new(); display.base_font = load("res://assets/fonts/GrenzeGotisch.ttf"); display.variation_opentype = {"wght": 640}
static func box(bg: Color, edge := Color.TRANSPARENT, w := 0, r := 4, pad := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = bg; s.border_color = edge; s.set_border_width_all(w); s.set_corner_radius_all(r); s.set_content_margin_all(pad); s.anti_aliasing = true; return s
static func theme() -> Theme:
	if _t: return _t
	fonts(); _t = Theme.new(); _t.default_font = body; _t.default_font_size = 24
	for st in [["normal", PANEL, EDGE], ["hover", PANEL.lightened(.06), AMBER], ["pressed", Color("3a2a18"), AMBER], ["disabled", Color("1a1512"), Color("2d241b")]]:
		var b := box(st[1], st[2], 2, 5, 12); b.content_margin_left = 22; b.content_margin_right = 22; _t.set_stylebox(st[0], "Button", b)
	var fo := box(Color.TRANSPARENT, BONE, 2, 5, 12); fo.draw_center = false; _t.set_stylebox("focus", "Button", fo)
	_t.set_color("font_color", "Button", BONE); _t.set_color("font_hover_color", "Button", Color.WHITE); _t.set_color("font_pressed_color", "Button", AMBER); _t.set_color("font_disabled_color", "Button", Color("6b5d4a")); _t.set_font("font", "Button", bold); _t.set_font_size("font_size", "Button", 26)
	_t.set_color("font_color", "Label", BONE); _t.set_stylebox("panel", "PanelContainer", box(Color(PANEL, .94), EDGE, 2, 6, 18)); _t.set_constant("separation", "VBoxContainer", 10); _t.set_constant("separation", "HBoxContainer", 12)
	_t.set_stylebox("background", "ProgressBar", box(INK, EDGE, 1, 3, 0)); _t.set_stylebox("fill", "ProgressBar", box(AMBER, AMBER, 0, 3, 0)); _t.set_color("default_color", "RichTextLabel", BONE); _t.set_font("normal_font", "RichTextLabel", body); _t.set_font_size("normal_font_size", "RichTextLabel", 24)
	return _t
static func label(t: String, size := 24, c := BONE, disp := false) -> Label:
	fonts(); var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", c); if disp: l.add_theme_font_override("font", display)
	return l
static func wrap(t: String, size := 22, c := DIM, w := 360.0) -> Label: var l := label(t, size, c); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = w; return l
static func button(t: String, fn: Callable, primary := false, h := 64.0) -> Button:
	var b := Button.new(); b.text = t; b.custom_minimum_size = Vector2(0, h); b.pressed.connect(func(): Sfx.play("tap", -4); fn.call())
	if primary:
		for st in [["normal", AMBER], ["hover", AMBER.lightened(.12)], ["pressed", AMBER.darkened(.2)]]: var s := box(st[1], AMBER.darkened(.35), 2, 5, 12); s.content_margin_left = 28; s.content_margin_right = 28; b.add_theme_stylebox_override(st[0], s)
		for c in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(c, INK)
	return b
static func full(c: Control) -> Control: c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); return c
static func safe(n: CanvasItem) -> Vector4:   # left, top, right, bottom insets in canvas units
	if not OS.has_feature("mobile"): return Vector4(24, 16, 24, 16)
	var v := n.get_viewport_rect().size; var w := Vector2(DisplayServer.window_get_size()); var r := DisplayServer.get_display_safe_area(); var k := v / w
	return Vector4(maxf(24, r.position.x * k.x + 8), maxf(14, r.position.y * k.y + 8), maxf(24, (w.x - r.end.x) * k.x + 8), maxf(14, (w.y - r.end.y) * k.y + 8))
static func scrim(to: Control, end: Vector2, a: float) -> void:
	var g := Gradient.new(); g.set_color(0, Color(.05, .035, .025, a)); g.set_color(1, Color(.05, .035, .025, 0)); var t := GradientTexture2D.new(); t.gradient = g; t.fill_from = Vector2.ZERO; t.fill_to = end
	var r := TextureRect.new(); r.texture = t; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; r.stretch_mode = TextureRect.STRETCH_SCALE; to.add_child(r); full(r)
