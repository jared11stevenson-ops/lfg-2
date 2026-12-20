class_name TreeView
extends Control
## Pan/zoom passive tree. Left click allocates, right click refunds.

var zoom = 1.05
var _press_t := -1.0
var _press_pos := Vector2.ZERO
var _press_node := -1
var _moved := false
var _t := 0.0
var offset = Vector2.ZERO
var hover = -1
var dragging = false
var info: RichTextLabel
signal changed

func _ready() -> void:
	clip_contents = true
	var c = Game.ch()
	offset = -Passives.nodes[Passives.start_of[c["class"]]].pos
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP

func _to_screen(p: Vector2) -> Vector2:
	return (p + offset) * zoom + size * 0.5

func _process(dt: float) -> void:
	_t += dt
	if _press_t >= 0.0:
		_press_t += dt
		if _press_t > 0.55 and not _moved and _press_node >= 0:
			# long press refunds (touch has no right button)
			if Game.refund(_press_node): Sfx.play("click"); changed.emit()
			_press_t = -1.0; _press_node = -1; dragging = false
	queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMagnifyGesture:
		zoom = clampf(zoom * e.factor, 0.35, 2.6); queue_redraw(); return
	if e is InputEventPanGesture:
		offset -= e.delta * 8.0 / zoom; queue_redraw(); return
	if e is InputEventMouseMotion:
		if dragging:
			offset += e.relative / zoom
			if e.position.distance_to(_press_pos) > 18.0: _moved = true
		hover = _pick(e.position)
		_update_info()
		queue_redraw()
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed: zoom = minf(2.6, zoom * 1.12); queue_redraw()
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed: zoom = maxf(0.35, zoom / 1.12); queue_redraw()
		elif e.button_index == MOUSE_BUTTON_MIDDLE: dragging = e.pressed
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_press_pos = e.position; _moved = false; _press_t = 0.0
				_press_node = _pick(e.position)
				hover = _press_node; _update_info()
				dragging = true
			else:
				if _press_t >= 0.0 and not _moved and _press_node >= 0 and _press_node == _pick(e.position):
					if Game.allocate(_press_node): Sfx.play("click"); changed.emit()
				_press_t = -1.0; dragging = false
		elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
			var n2 = _pick(e.position)
			if n2 >= 0 and Game.refund(n2): Sfx.play("click"); changed.emit()
		queue_redraw()

func _pick(sp: Vector2) -> int:
	var best = -1; var bd = 44.0
	for id in Passives.nodes:
		var d = _to_screen(Passives.nodes[id].pos).distance_to(sp)
		var r = _radius(Passives.nodes[id]) * zoom + 16
		if d < r and d < bd: bd = d; best = id
	return best

func _radius(n: Dictionary) -> float:
	return {"minor": 12.0, "notable": 21.0, "keystone": 30.0, "start": 26.0, "core": 28.0}[n.type]

func _update_info() -> void:
	if info == null: return
	if hover < 0: info.text = "[color=#888]Tap a glowing node next to your path to allocate it. Long-press (or right-click) to refund. Drag to pan; pinch or wheel to zoom.[/color]"; return
	var n = Passives.nodes[hover]
	var col = {"minor": "#cccccc", "notable": "#f2d04a", "keystone": "#ff8a3a", "start": "#80d0ff", "core": "#ffd0ff"}[n.type]
	var s = "[b][color=%s]%s[/color][/b]  (%s)\n%s" % [col, n.name, n.type, n.desc]
	if n.type in ["keystone", "core"]: s += "\n[color=#ff8a3a]Transformative.[/color]"
	info.text = s

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.025, 0.022, 0.035))
	var cc = _to_screen(Vector2.ZERO)
	for i in 6:
		draw_circle(cc, (6 - i) * 260.0 * zoom, Color(0.2, 0.12, 0.25, 0.035), true, -1.0, true)
	for i in 5:
		draw_arc(cc, (i + 1) * 190.0 * zoom, 0, TAU, 96, Color(UiTheme.GOLD_DIM, 0.08), 1.5, true)
	var alloc: Array = Game.ch().alloc
	var pts = Game.ch().points
	for id in Passives.nodes:
		var n = Passives.nodes[id]
		var a = _to_screen(n.pos)
		if a.x < -200 or a.y < -200 or a.x > size.x + 200 or a.y > size.y + 200: continue
		for l in n.links:
			if l < id: continue
			var b = _to_screen(Passives.nodes[l].pos)
			var on = (id in alloc) and (l in alloc)
			var half = ((id in alloc) or (l in alloc))
			if on:
				draw_line(a, b, Color(1, 0.6, 0.2, 0.22), 10.0 * zoom + 4.0, true)
				draw_line(a, b, Color(1, 0.82, 0.42), 3.5 * zoom + 1.5, true)
			else:
				draw_line(a, b, Color(0.32, 0.3, 0.36, 0.9) if half else Color(0.2, 0.19, 0.24, 0.9), 2.5, true)
	for id in Passives.nodes:
		var n = Passives.nodes[id]
		var p = _to_screen(n.pos)
		if p.x < -60 or p.y < -60 or p.x > size.x + 60 or p.y > size.y + 60: continue
		var c = Color.html(n.color)
		var on = id in alloc
		var avail = Passives.can_allocate(alloc, id)
		var r = _radius(n) * zoom
		var fill = c if on else (c.darkened(0.4) if avail else c.darkened(0.62))
		if on: draw_circle(p, r * 1.9, Color(c, 0.14), true, -1.0, true)
		if avail and pts > 0 and not on:
			var pulse = 0.5 + 0.5 * sin(_t * 4.0 + id)
			draw_circle(p, r * (1.5 + 0.2 * pulse), Color(0.55, 1, 0.6, 0.1 + 0.08 * pulse), true, -1.0, true)
		if n.type in ["keystone", "core"]:
			var d = [p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)]
			draw_colored_polygon(PackedVector2Array(d), fill)
			draw_polyline(PackedVector2Array(d + [d[0]]), UiTheme.GOLD if on else Color(0.5, 0.4, 0.3), 3.0, true)
		else:
			draw_circle(p, r, Color(0, 0, 0, 0.6), true, -1.0, true)
			draw_circle(p, r * 0.82, fill, true, -1.0, true)
			draw_arc(p, r, 0, TAU, 28, UiTheme.GOLD if on else Color(0.45, 0.4, 0.35), 2.5 if n.type != "minor" else 1.5, true)
			if n.type == "notable": draw_arc(p, r + 5, 0, TAU, 28, Color(UiTheme.GOLD, 0.85) if on else Color(0.5, 0.45, 0.3, 0.7), 2.0, true)
			if n.type == "start": draw_arc(p, r + 6, 0, TAU, 32, UiTheme.BONE, 3.0, true)
		if on: draw_circle(p + Vector2(-r * 0.25, -r * 0.3), r * 0.22, Color(1, 1, 1, 0.35), true, -1.0, true)
		if avail and pts > 0 and not on: draw_arc(p, r + 8, 0, TAU, 24, Color(0.55, 1, 0.6, 0.85), 2.5, true)
		if id == hover:
			draw_arc(p, r + 13, 0, TAU, 32, Color.WHITE, 3.0, true)
			if n.type != "minor":
				Widgets.text(self, p + Vector2(-300, -r - 22), n.name, 26, UiTheme.BONE, HORIZONTAL_ALIGNMENT_CENTER, 600, null, 5)
	draw_rect(Rect2(Vector2.ZERO, size), Color(UiTheme.GOLD_DIM, 0.5), false, 2.0)
