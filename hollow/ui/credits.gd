class_name Credits
extends Control
## v1.0 credits roll. Over the ending's last shot (dimmed), or on its own from Settings (dark, with a low
## grey-gold dawn along the bottom). The title block fades in, everything rises, the thank-you line stops in
## the middle, holds, and fades. Skippable. Text size follows Game.settings.text_scale.

const TITLE_HOLD := 5.0
const SCROLL := 30.0
const END_HOLD := 5.5
const FADE := 2.0
## Kind, text. Exactly the v1.0 plan's credits (never name a real person other than J).
const ROLL := [
	["logo", "ASHWICK"], ["sub", "Roads That Return"], ["by", "A game by J"],
	["gap", ""],
	["head", "Design / Direction"], ["name", "J"],
	["head", "Built with"], ["name", "Claude"],
	["head", "Engine"], ["name", "Godot"],
	["head", "Models"], ["name", "Blender"],
	["head", "Music, sound and writing"], ["name", "made for this game"],
	["gap", ""],
	["thanks", "Thank you for walking the roads. Thank you for coming home."],
]

var t := 0.0
var over_scene := false
var on_done: Callable
var _done := false
var _skip: Button
var _lock_music := false
var _ys: Array = []
var _sizes: Array = []

## Start the roll under `parent` (a CanvasLayer or Control). over: drawn over a live scene.
static func roll(parent: Node, done: Callable = Callable(), over: bool = false) -> Credits:
	var c := Credits.new()
	c.over_scene = over
	c.on_done = done
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(c)
	return c

static func total_time() -> float:
	return TITLE_HOLD + SCROLL + END_HOLD + FADE

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var ts := float(Game.settings.get("text_scale", 1.0))
	var y := 0.0
	for it in ROLL:
		var fs := _size(str(it[0])) * ts
		var gap_before: float = {"logo": 0.0, "sub": 18.0, "by": 40.0, "gap": 120.0, "head": 70.0, "name": 14.0, "thanks": 60.0}.get(str(it[0]), 20.0)
		y += gap_before
		_ys.append(y + fs * 0.5)
		_sizes.append(fs)
		y += fs
	if not over_scene:
		_lock_music = true
		if Sfx.has_method("_set_music"):
			Sfx._set_music("mus_ending", 2.0)
			Sfx._music_lock_t = 9999.0   # keep the title's state machine off the cue while the roll plays
	_skip = Button.new(); _skip.text = "Skip  ›"
	_skip.add_theme_font_override("font", UiTheme.serif()); _skip.add_theme_font_size_override("font_size", 34)
	_skip.add_theme_stylebox_override("normal", UiTheme.pill_box(Color(0, 0, 0, 0.35), Color(UiTheme.GOLD_DIM, 0.5), 30, 30, 10))
	_skip.add_theme_stylebox_override("hover", UiTheme.pill_box(Color(0.2, 0.12, 0.05, 0.6), UiTheme.GOLD, 30, 30, 10))
	_skip.add_theme_stylebox_override("pressed", UiTheme.pill_box(Color(0.3, 0.18, 0.06, 0.7), UiTheme.GOLD, 30, 30, 10))
	_skip.add_theme_color_override("font_color", Color(UiTheme.BONE, 0.8))
	_skip.pressed.connect(func(): Sfx.play("click"); finish())
	add_child(_skip)
	_place_skip()

func _place_skip() -> void:
	var m = UiTheme.safe_margins(get_viewport(), 50.0)
	var vs := get_viewport().get_visible_rect().size
	_skip.position = Vector2(vs.x - m.r - 230, m.t + 10)
	_skip.custom_minimum_size = Vector2(210, 78)

static func _size(kind: String) -> float:
	return {"logo": 150.0, "sub": 50.0, "by": 40.0, "gap": 0.0, "head": 30.0, "name": 52.0, "thanks": 44.0}.get(kind, 36.0)

func _process(dt: float) -> void:
	if _done: return
	t += dt
	queue_redraw()
	if t >= total_time(): finish()

## Seek (screenshots / tests).
func seek(at: float) -> void:
	t = at
	queue_redraw()

func finish() -> void:
	if _done: return
	_done = true
	if _lock_music:
		Sfx._music_lock_t = 0.0
	var cb := on_done
	queue_free()
	if cb.is_valid(): cb.call()

func _scroll_y(vs: Vector2) -> float:
	# offset added to every item: title block centred first, then everything rises until the thanks line is centred
	var title_c: float = (_ys[0] + _ys[2]) * 0.5
	var start := vs.y * 0.46 - title_c
	var end := vs.y * 0.5 - float(_ys[_ys.size() - 1])
	var k := clampf((t - TITLE_HOLD) / SCROLL, 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k) * 0.25 + k * 0.75   # eased at the ends, steady in the middle
	return lerpf(start, end, k)

func _draw() -> void:
	var vs := size
	var a_all := clampf(t / 1.6, 0.0, 1.0) * clampf((total_time() - t) / FADE, 0.0, 1.0)
	if over_scene:
		draw_rect(Rect2(Vector2.ZERO, vs), Color(0.01, 0.012, 0.016, 0.6 * clampf(t / 2.5, 0.0, 1.0)))
	else:
		draw_rect(Rect2(Vector2.ZERO, vs), Color(0.018, 0.016, 0.02, 1.0))
		# a low dawn along the bottom edge
		var steps := 24
		for i in steps:
			var k := float(i) / steps
			var y0 := vs.y * (0.55 + 0.45 * k)
			draw_rect(Rect2(0, y0, vs.x, vs.y * 0.45 / steps + 1), Color(0.55, 0.38, 0.22, 0.16 * k * k))
	var off := _scroll_y(vs)
	var f := UiTheme.serif()
	for i in ROLL.size():
		var kind: String = ROLL[i][0]
		if kind == "gap": continue
		var y: float = _ys[i] + off
		if y < -200 or y > vs.y + 200: continue
		var fs := int(_sizes[i])
		var col: Color
		match kind:
			"logo": col = Color(0.93, 0.74, 0.4)
			"sub": col = UiTheme.BONE
			"by": col = Color(UiTheme.GOLD, 0.95)
			"head": col = Color(UiTheme.BONE_DIM, 0.9)
			"thanks": col = Color(1.0, 0.86, 0.62)
			_: col = UiTheme.BONE
		# fade near the top and bottom edges so the roll reads as light, not as a list
		var edge := clampf(minf(y, vs.y - y) / (vs.y * 0.14), 0.0, 1.0)
		var a := a_all * edge
		if kind in ["logo", "sub", "by"]: a = a_all * clampf((t - (0.0 if kind == "logo" else (0.8 if kind == "sub" else 1.8))) / 1.4, 0.0, 1.0) * maxf(edge, 0.0)
		var txt: String = ROLL[i][1]
		if kind == "logo":
			_spaced(f, txt, vs.x * 0.5, y, fs, col, a, 18.0)
		elif kind == "sub" or kind == "head":
			_spaced(f, txt.to_upper(), vs.x * 0.5, y, fs, col, a, 6.0 if kind == "sub" else 4.0)
		else:
			var lines := DawnRoad._wrap(f, txt, fs, vs.x * 0.7)
			var yy := y - (lines.size() - 1) * fs * 0.65
			for ln in lines:
				Widgets.text(self, Vector2(vs.x * 0.15, yy + fs * 0.35), ln, fs, Color(col, a), HORIZONTAL_ALIGNMENT_CENTER, vs.x * 0.7, f, 6)
				yy += fs * 1.3
		if kind == "by":
			var ly := y + fs * 1.2
			draw_line(Vector2(vs.x * 0.5 - 220, ly), Vector2(vs.x * 0.5 - 30, ly), Color(UiTheme.GOLD, 0.5 * a), 2.0, true)
			draw_line(Vector2(vs.x * 0.5 + 30, ly), Vector2(vs.x * 0.5 + 220, ly), Color(UiTheme.GOLD, 0.5 * a), 2.0, true)
			var dc := Vector2(vs.x * 0.5, ly)
			draw_colored_polygon(PackedVector2Array([dc + Vector2(0, -9), dc + Vector2(9, 0), dc + Vector2(0, 9), dc + Vector2(-9, 0)]), Color(UiTheme.GOLD, a))

## Letter-spaced line centred on x (the title's look).
func _spaced(f: Font, s: String, cx: float, cy: float, fs: int, col: Color, a: float, spacing: float) -> void:
	var w := 0.0
	for ch in s: w += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + spacing
	w -= spacing
	var x := cx - w * 0.5
	var base := cy + (f.get_ascent(fs) - f.get_descent(fs)) * 0.5
	for ch in s:
		var cw := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if fs >= 100:
			draw_string_outline(f, Vector2(x, base), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 26, Color(0.55, 0.06, 0.03, 0.12 * a))
		draw_string_outline(f, Vector2(x, base + 4), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(0, 0, 0, 0.85 * a))
		draw_string(f, Vector2(x, base), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col, col.a * a))
		x += cw + spacing
