class_name UiKit
extends RefCounted
## Small helpers for building touch-first UI in code. All tap targets are >= MIN_TAP px.

const MIN_TAP: float = 96.0
const BG: Color = Color("#14110f")
const PANEL: Color = Color("#221c18")
const BONE: Color = Color("#e8e0d0")
const BLOOD: Color = Color("#7a1c14")
const ASH: Color = Color("#8a8178")


static func button(text: String, on_press: Callable, min_w: float = 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, MIN_TAP)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_press)
	return b


static func label(text: String, size: int = 32, color: Color = BONE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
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
