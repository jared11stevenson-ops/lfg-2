class_name UiTheme
extends RefCounted
## Shared look for every menu and HUD element: gothic-horror palette, rounded translucent
## panels, phone-sized type. Built in code (no .tres) so it stays diffable and data-driven.
## Base canvas is 2340x1080 (Galaxy S25 landscape); sizes here are in that space.

const BONE := Color(0.92, 0.87, 0.77)
const BONE_DIM := Color(0.66, 0.61, 0.54)
const ASH := Color(0.46, 0.43, 0.41)
const GOLD := Color(0.91, 0.69, 0.33)
const GOLD_DIM := Color(0.55, 0.41, 0.21)
const EMBER := Color(1.0, 0.52, 0.2)
const BLOOD := Color(0.74, 0.08, 0.1)
const BLOOD_DARK := Color(0.32, 0.03, 0.05)
const TEAL := Color(0.36, 0.8, 0.72)
const TEAL_DARK := Color(0.08, 0.27, 0.26)
const SPIRIT := Color(0.38, 0.62, 1.0)
const DREAD := Color(0.62, 0.16, 0.52)
const INK := Color(0.035, 0.03, 0.04)
const PANEL_BG := Color(0.055, 0.045, 0.055, 0.9)
const CARD_BG := Color(0.09, 0.075, 0.08, 0.92)

## font sizes (2340x1080 base, readable on a 6.2" phone)
const FS_SMALL := 26
const FS_BODY := 30
const FS_H2 := 38
const FS_TITLE := 52
## old panel code was written in 1280x720 units with ~14px type; these scale it up.
const FONT_K := 2.1
const SIZE_K := 1.75

static var _theme: Theme
static var _serif: Font
static var _sans_bold: Font

static func serif() -> Font:
	if _serif == null:
		var f = SystemFont.new()
		f.font_names = PackedStringArray(["Noto Serif", "DejaVu Serif", "Liberation Serif", "Times New Roman", "serif"])
		f.font_weight = 700
		f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		f.oversampling = 1.0
		_serif = f
	return _serif

static func bold() -> Font:
	if _sans_bold == null:
		var fv = FontVariation.new()
		fv.base_font = ThemeDB.fallback_font
		fv.variation_embolden = 0.6
		_sans_bold = fv
	return _sans_bold

## v1.0 accessibility: the player's text size (1.0 / 1.15 / 1.3). Game.apply_settings sets the window's content
## scale to it, so every Control and the immediate-mode HUD grow together and lay out against the smaller canvas.
## Code that draws into its own SubViewport or sizes text by hand can multiply by this.
static func text_scale() -> float:
	var tree = Engine.get_main_loop() as SceneTree
	if tree == null: return 1.0
	var g = tree.root.get_node_or_null("/root/Game")
	return float(g.settings.get("text_scale", 1.0)) if g else 1.0

## The in-run HUD grows half as much as menus (130% text -> 115% HUD): the immediate-mode HUD and the touch cluster
## are laid out edge to edge for 2340x1080 and would overlap at the full factor. Hud and TouchControls counter-scale.
static func hud_scale() -> float:
	return 1.0 + (text_scale() - 1.0) * 0.5

static func fs(old_size: int) -> int:
	return int(round(old_size * FONT_K))

## Rounded translucent panel with a thin gold rim and soft drop shadow.
static func panel_box(bg: Color = PANEL_BG, border: Color = Color(GOLD_DIM, 0.85), radius: int = 22, bw: int = 2, margin: int = 24, shadow: int = 18) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	s.shadow_color = Color(0, 0, 0, 0.55)
	s.shadow_size = shadow
	s.shadow_offset = Vector2(0, 6)
	s.anti_aliasing = true
	return s

static func card_box(accent: Color = GOLD_DIM, selected: bool = false) -> StyleBoxFlat:
	var s = panel_box(CARD_BG, Color(accent, 0.9 if selected else 0.45), 18, 3 if selected else 2, 20, 10)
	if selected:
		s.bg_color = CARD_BG.lerp(accent, 0.12)
		s.shadow_color = Color(accent, 0.35)
	return s

static func pill_box(bg: Color, border: Color, radius: int = 40, mx: int = 30, my: int = 12) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = bg; s.border_color = border; s.set_border_width_all(2)
	s.set_corner_radius_all(radius)
	s.content_margin_left = mx; s.content_margin_right = mx; s.content_margin_top = my; s.content_margin_bottom = my
	s.anti_aliasing = true
	return s

static func _btn_box(bg: Color, border: Color, bw: int = 2) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = bg; s.border_color = border; s.set_border_width_all(bw)
	s.set_corner_radius_all(16)
	s.content_margin_left = 28; s.content_margin_right = 28; s.content_margin_top = 16; s.content_margin_bottom = 16
	s.anti_aliasing = true
	return s

static func build() -> Theme:
	if _theme: return _theme
	var t = Theme.new()
	t.default_font_size = FS_BODY
	# panels
	t.set_stylebox("panel", "PanelContainer", card_box())
	t.set_stylebox("panel", "Panel", card_box())
	# buttons
	var bn = _btn_box(Color(0.13, 0.1, 0.09, 0.95), Color(GOLD_DIM, 0.8))
	var bh = _btn_box(Color(0.2, 0.15, 0.11, 0.98), GOLD)
	var bp = _btn_box(Color(0.36, 0.22, 0.1, 1.0), Color(1, 0.8, 0.45), 3)
	var bd = _btn_box(Color(0.08, 0.07, 0.07, 0.8), Color(0.3, 0.27, 0.25, 0.6))
	var bf = _btn_box(Color(0, 0, 0, 0), Color(GOLD, 0.9), 2); bf.draw_center = false
	for cls in ["Button", "OptionButton", "CheckBox", "CheckButton"]:
		t.set_stylebox("normal", cls, bn); t.set_stylebox("hover", cls, bh); t.set_stylebox("pressed", cls, bp)
		t.set_stylebox("hover_pressed", cls, bp); t.set_stylebox("disabled", cls, bd); t.set_stylebox("focus", cls, bf)
		t.set_color("font_color", cls, BONE); t.set_color("font_hover_color", cls, Color(1, 0.93, 0.78))
		t.set_color("font_pressed_color", cls, Color(1, 0.9, 0.6)); t.set_color("font_disabled_color", cls, Color(0.45, 0.42, 0.4))
		t.set_color("font_focus_color", cls, BONE)
		t.set_color("font_outline_color", cls, Color(0, 0, 0, 0.8)); t.set_constant("outline_size", cls, 0)
		t.set_font_size("font_size", cls, FS_BODY)
		t.set_constant("h_separation", cls, 14)
	for cls in ["CheckBox", "CheckButton"]:
		var cb = _btn_box(Color(0.1, 0.08, 0.08, 0.6), Color(GOLD_DIM, 0.5))
		t.set_stylebox("normal", cls, cb)
		t.set_icon("checked", cls, _check_icon(true)); t.set_icon("unchecked", cls, _check_icon(false))
	# labels / rich text
	t.set_color("font_color", "Label", BONE)
	t.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.85))
	t.set_font_size("font_size", "Label", FS_BODY)
	t.set_color("default_color", "RichTextLabel", BONE)
	for k in ["normal_font_size", "bold_font_size", "italics_font_size", "bold_italics_font_size", "mono_font_size"]:
		t.set_font_size(k, "RichTextLabel", FS_BODY)
	t.set_font("bold_font", "RichTextLabel", bold())
	t.set_constant("line_separation", "RichTextLabel", 6)
	# containers
	t.set_constant("separation", "VBoxContainer", 14)
	t.set_constant("separation", "HBoxContainer", 16)
	t.set_constant("h_separation", "GridContainer", 12); t.set_constant("v_separation", "GridContainer", 12)
	t.set_constant("h_separation", "HFlowContainer", 14); t.set_constant("v_separation", "HFlowContainer", 14)
	# scrollbars: fat grabbers for thumbs
	for cls in ["VScrollBar", "HScrollBar"]:
		var sc = StyleBoxFlat.new(); sc.bg_color = Color(0, 0, 0, 0.35); sc.set_corner_radius_all(10)
		sc.content_margin_left = 8; sc.content_margin_right = 8; sc.content_margin_top = 8; sc.content_margin_bottom = 8
		var gr = StyleBoxFlat.new(); gr.bg_color = Color(GOLD_DIM, 0.85); gr.set_corner_radius_all(10)
		var grh = gr.duplicate(); grh.bg_color = GOLD
		t.set_stylebox("scroll", cls, sc); t.set_stylebox("grabber", cls, gr)
		t.set_stylebox("grabber_highlight", cls, grh); t.set_stylebox("grabber_pressed", cls, grh)
	# v1.0 sliders: a fat track and a thumb-sized grabber (volume rows in Settings)
	var tr = StyleBoxFlat.new(); tr.bg_color = Color(0.02, 0.02, 0.02, 0.7); tr.set_corner_radius_all(8)
	tr.content_margin_top = 7; tr.content_margin_bottom = 7; tr.border_color = Color(GOLD_DIM, 0.5); tr.set_border_width_all(1)
	var ar = StyleBoxFlat.new(); ar.bg_color = Color(GOLD_DIM, 0.95); ar.set_corner_radius_all(8)
	ar.content_margin_top = 7; ar.content_margin_bottom = 7
	t.set_stylebox("slider", "HSlider", tr)
	t.set_stylebox("grabber_area", "HSlider", ar); t.set_stylebox("grabber_area_highlight", "HSlider", ar)
	t.set_icon("grabber", "HSlider", _knob(Color(0.95, 0.75, 0.4))); t.set_icon("grabber_highlight", "HSlider", _knob(Color(1, 0.88, 0.6)))
	# popups (OptionButton lists) and tooltips
	var pm = panel_box(Color(0.07, 0.06, 0.06, 0.98), Color(GOLD_DIM, 0.9), 14, 2, 12, 12)
	t.set_stylebox("panel", "PopupMenu", pm)
	var hov = StyleBoxFlat.new(); hov.bg_color = Color(GOLD, 0.22); hov.set_corner_radius_all(8)
	t.set_stylebox("hover", "PopupMenu", hov)
	t.set_font_size("font_size", "PopupMenu", FS_BODY)
	t.set_color("font_color", "PopupMenu", BONE); t.set_color("font_hover_color", "PopupMenu", Color(1, 0.93, 0.78))
	t.set_constant("v_separation", "PopupMenu", 18)
	t.set_stylebox("panel", "TooltipPanel", panel_box(Color(0.06, 0.05, 0.05, 0.97), GOLD_DIM, 10, 2, 14, 8))
	t.set_font_size("font_size", "TooltipLabel", FS_SMALL)
	t.set_color("font_color", "TooltipLabel", BONE)
	_theme = t
	return t

## Install globally: merged into the engine default theme so every Control (under any CanvasLayer) uses it.
static var _installed := false
static func install() -> void:
	if _installed: return
	_installed = true
	var t = build()
	var d = ThemeDB.get_default_theme()
	if d:
		d.merge_with(t)
		d.default_font_size = FS_BODY
	ThemeDB.fallback_font_size = FS_BODY

static func _knob(col: Color) -> Texture2D:
	var n = 48
	var img = Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d = Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5).length()
			var a = clampf(n * 0.5 - 1.0 - d, 0.0, 1.0)
			var c = col if d < n * 0.5 - 5.0 else Color(0.1, 0.07, 0.05)
			img.set_pixel(x, y, Color(c, a))
	return ImageTexture.create_from_image(img)

static func _check_icon(on: bool) -> Texture2D:
	var n = 40
	var img = Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in n:
		for x in n:
			var edge = x < 3 or y < 3 or x >= n - 3 or y >= n - 3
			if edge: img.set_pixel(x, y, GOLD)
			elif on and x > 9 and y > 9 and x < n - 10 and y < n - 10: img.set_pixel(x, y, Color(0.95, 0.72, 0.35))
			else: img.set_pixel(x, y, Color(0.05, 0.04, 0.04, 0.9))
	return ImageTexture.create_from_image(img)

## Title label in the serif face with a dark outline.
static func title_label(text: String, size: int = FS_TITLE, color: Color = GOLD) -> Label:
	var l = Label.new()
	l.text = text
	l.add_theme_font_override("font", serif())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", maxi(4, size / 8))
	return l

static func label(text: String, size: int = FS_BODY, color: Color = BONE, outline: int = 0) -> Label:
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		l.add_theme_constant_override("outline_size", outline)
	return l

## Safe-area margins in canvas units (camera cutout, rounded corners). Never less than `minimum`.
static func safe_margins(vp: Viewport, minimum: float = 40.0) -> Dictionary:
	var out = {"l": minimum, "r": minimum, "t": minimum * 0.6, "b": minimum * 0.6}
	if vp == null: return out
	var win_size = Vector2(DisplayServer.window_get_size())
	var vis = vp.get_visible_rect().size
	if win_size.x <= 0 or win_size.y <= 0: return out
	var sa = DisplayServer.get_display_safe_area()
	if sa.size.x <= 0 or sa.size.y <= 0: return out
	var k = vis / win_size
	var screen = Vector2(DisplayServer.screen_get_size())
	if screen.x <= 0: return out
	out.l = maxf(minimum, sa.position.x * k.x)
	out.t = maxf(minimum * 0.6, sa.position.y * k.y)
	out.r = maxf(minimum, (screen.x - sa.end.x) * k.x)
	out.b = maxf(minimum * 0.6, (screen.y - sa.end.y) * k.y)
	return out
