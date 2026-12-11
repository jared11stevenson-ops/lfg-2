class_name UiKit
extends RefCounted
## Small helpers for building touch-first UI in code. All tap targets are >= MIN_TAP px.

const MIN_TAP: float = 96.0
static var text_scale: float = 1.0
static var high_contrast: bool = false
const BG: Color = Color("#14110f")
const PANEL: Color = Color("#221c18")
const BONE: Color = Color("#e8e0d0")
const BLOOD: Color = Color("#7a1c14")
const ASH: Color = Color("#8a8178")


## Scales a design-time font size by the player's text-size setting.
static func fs(size: int) -> int:
	return int(round(float(size) * text_scale))


static func button(text: String, on_press: Callable, min_w: float = 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, MIN_TAP * maxf(1.0, text_scale * 0.9))
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", fs(30))
	b.pressed.connect(func() -> void: AudioBus.play_sfx("sfx.ui_tap"))
	b.pressed.connect(on_press)
	return b


## Art portrait by manifest ID (placeholder or final: the UI cannot tell).
static func portrait(art_id: String, px: float = 160.0) -> TextureRect:
	var tr_rect := TextureRect.new()
	tr_rect.custom_minimum_size = Vector2(px, px)
	tr_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var path: String = ContentDB.assets.path_of(art_id)
	if path != "" and ResourceLoader.exists(path):
		tr_rect.texture = load(path) as Texture2D
	return tr_rect


static func label(text: String, size: int = 32, color: Color = BONE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", fs(size))
	l.add_theme_color_override("font_color", Color.WHITE if high_contrast and color == ASH else color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func panel() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(18)
	sb.border_color = BLOOD
	sb.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", sb)
	return p


static func clear(node: Node) -> void:
	for ch: Node in node.get_children():
		node.remove_child(ch)
		ch.queue_free()


## Returns safe-area margins (left, top, right, bottom) in viewport pixels.
static func safe_margins(window_size: Vector2i, safe: Rect2i) -> Vector4:
	if safe.size == Vector2i.ZERO:
		return Vector4.ZERO
	return Vector4(safe.position.x, safe.position.y,
		maxf(0.0, window_size.x - safe.end.x), maxf(0.0, window_size.y - safe.end.y))
