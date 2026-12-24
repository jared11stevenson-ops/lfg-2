class_name TouchPad extends Control
# On-screen controls: a floating stick on the left, seven buttons on the right. Fingers can slide between buttons.
const BTN := {"heavy": [Vector2(-108, -112), 66, "Heavy"], "light": [Vector2(-258, -92), 66, "Light"], "g": [Vector2(-404, -84), 60, "Guard"], "grab": [Vector2(-94, -258), 54, "Throw"], "dash": [Vector2(-218, -226), 54, "Dash"], "special": [Vector2(-342, -220), 56, "Special"], "ult": [Vector2(-466, -212), 56, "Ultimate"]}
const R := 104.0
var pad: Fighter.Pad
var fighter: Fighter
var inset := Vector2.ZERO # x: left and right, y: bottom
var stick := -1
var home := Vector2.ZERO
var base := Vector2.ZERO
var knob := Vector2.ZERO
var held := {} # finger index -> button
func _ready() -> void: mouse_filter = MOUSE_FILTER_IGNORE; set_anchors_and_offsets_preset(PRESET_FULL_RECT)
func at(k: String) -> Vector2: return size + BTN[k][0] - inset
func reset() -> void: stick = -1; held.clear(); knob = Vector2.ZERO; if pad: pad.clear()
func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or pad == null: return
	if e is InputEventScreenTouch:
		if e.pressed:
			if e.position.x < size.x * .42 and e.position.y > size.y * .25 and stick < 0: stick = e.index; base = e.position.clamp(Vector2(R + 10, size.y * .4), Vector2(size.x * .42, size.y - R * .7)); _stick(e.position)
			else: _press(e.index, _find(e.position))
		else:
			if e.index == stick: stick = -1; knob = Vector2.ZERO; _dirs(Vector2.ZERO)
			if held.has(e.index): _press(e.index, "")
	elif e is InputEventScreenDrag:
		if e.index == stick: _stick(e.position)
		elif held.has(e.index): var k := _find(e.position); if k and k != held[e.index]: _press(e.index, k)
func _find(p: Vector2) -> String:
	var best := ""; var bd := 1.25
	for k in BTN: var q: float = p.distance_to(at(k)) / BTN[k][1]; if q < bd: bd = q; best = k
	return best
func _press(i: int, k: String) -> void:
	if held.has(i): var o: String = held[i]; held.erase(i); pad.feed(o, false)
	if k: held[i] = k; pad.feed(k, true); if k != "g": Store.buzz(6)
func _stick(p: Vector2) -> void: knob = (p - base).limit_length(R); _dirs(knob / R)
func _dirs(v: Vector2) -> void:
	for q in [["l", v.x < -.32], ["r", v.x > .32], ["u", v.y < -.55], ["d", v.y > .5]]: if pad.get(q[0]) != q[1]: pad.dir(q[0], q[1])
func _process(_dt: float) -> void: if is_visible_in_tree(): queue_redraw()
func _draw() -> void:
	var font := UI.body; home = Vector2(R + 62, size.y - R - 46) + Vector2(inset.x, -inset.y); var c := base if stick >= 0 else home; var ink := UI.INK
	draw_circle(c, R, Color(UI.DEEPER, .42)); draw_arc(c, R, 0, TAU, 48, Color(ink, .5), 3, true); draw_circle(c + knob, 44, Color(ink, .85 if stick >= 0 else .5))
	for k in BTN:
		var p := at(k); var r: float = BTN[k][1]; var on: bool = k in held.values(); var hot: bool = k == "special" or k == "ult"; var ready: bool = not hot or fighter == null or fighter.fury >= (100.0 if k == "ult" else Fighter.FURY_COST)
		draw_circle(p, r, ink if on else Color(UI.HOT, .88) if hot and ready else Color(UI.DEEPER, .6)); draw_arc(p, r, 0, TAU, 40, Color(UI.GOLD if hot and ready else ink, .9 if ready else .3), 3, true)
		if hot and fighter and not ready: draw_arc(p, r, -PI / 2, -PI / 2 + TAU * clampf(fighter.fury / (100.0 if k == "ult" else Fighter.FURY_COST), 0, 1), 40, Color(UI.GOLD, .8), 5, true)
		var w := font.get_string_size(BTN[k][2], 0, -1, 23).x; draw_string(font, p + Vector2(-w / 2, 8), BTN[k][2], 0, -1, 23, UI.DEEPER if on else Color(ink, 1.0 if ready else .55))
