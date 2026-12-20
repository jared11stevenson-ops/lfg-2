class_name TreeView
extends Control
## Pan/zoom passive tree. Left click allocates, right click refunds.

var zoom = 0.55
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

func _to_screen(p: Vector2) -> Vector2:
	return (p + offset) * zoom + size * 0.5

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		if dragging: offset += e.relative / zoom
		hover = _pick(e.position)
		_update_info()
		queue_redraw()
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed: zoom = minf(1.6, zoom * 1.12); queue_redraw()
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed: zoom = maxf(0.18, zoom / 1.12); queue_redraw()
		elif e.button_index == MOUSE_BUTTON_MIDDLE: dragging = e.pressed
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				var n = _pick(e.position)
				if n >= 0:
					if Game.allocate(n): Sfx.play("click"); changed.emit()
					else: dragging = true
				else: dragging = true
			else: dragging = false
		elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
			var n2 = _pick(e.position)
			if n2 >= 0 and Game.refund(n2): Sfx.play("click"); changed.emit()
		queue_redraw()

func _pick(sp: Vector2) -> int:
	var best = -1; var bd = 16.0
	for id in Passives.nodes:
		var d = _to_screen(Passives.nodes[id].pos).distance_to(sp)
		var r = _radius(Passives.nodes[id]) * zoom + 6
		if d < r and d < bd: bd = d; best = id
	return best

func _radius(n: Dictionary) -> float:
	return {"minor": 9.0, "notable": 16.0, "keystone": 24.0, "start": 20.0, "core": 22.0}[n.type]

func _update_info() -> void:
	if info == null: return
	if hover < 0: info.text = "[color=#888]Hover a node. Left-click: allocate (needs a point and an adjacent node). Right-click: refund. Drag to pan, wheel to zoom.[/color]"; return
	var n = Passives.nodes[hover]
	var col = {"minor": "#cccccc", "notable": "#f2d04a", "keystone": "#ff8a3a", "start": "#80d0ff", "core": "#ffd0ff"}[n.type]
	var s = "[b][color=%s]%s[/color][/b]  (%s)\n%s" % [col, n.name, n.type, n.desc]
	if n.type in ["keystone", "core"]: s += "\n[color=#ff8a3a]Transformative.[/color]"
	info.text = s

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.03, 0.05))
	var alloc: Array = Game.ch().alloc
	for id in Passives.nodes:
		var n = Passives.nodes[id]
		var a = _to_screen(n.pos)
		if a.x < -50 or a.y < -50 or a.x > size.x + 50 or a.y > size.y + 50: continue
		for l in n.links:
			if l < id: continue
			var b = _to_screen(Passives.nodes[l].pos)
			var on = (id in alloc) and (l in alloc)
			draw_line(a, b, Color(0.9, 0.75, 0.3) if on else Color(0.25, 0.25, 0.3), 3.0 * zoom + 1.0 if on else 2.0)
	for id in Passives.nodes:
		var n = Passives.nodes[id]
		var p = _to_screen(n.pos)
		if p.x < -50 or p.y < -50 or p.x > size.x + 50 or p.y > size.y + 50: continue
		var c = Color.html(n.color)
		var on = id in alloc
		var avail = Passives.can_allocate(alloc, id)
		var r = _radius(n) * zoom
		var fill = c if on else (c.darkened(0.55) if avail else c.darkened(0.8))
		if n.type in ["keystone", "core"]:
			var pts = PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
			draw_colored_polygon(pts, fill)
			draw_polyline(pts + PackedVector2Array([pts[0]]), Color(1, 0.8, 0.4) if on else Color(0.5, 0.4, 0.3), 2.0)
		else:
			draw_circle(p, r, fill)
			if n.type == "notable": draw_arc(p, r + 2, 0, TAU, 20, Color(1, 0.85, 0.4) if on else Color(0.5, 0.45, 0.3), 2.0)
			if n.type == "start": draw_arc(p, r + 3, 0, TAU, 24, Color.WHITE, 2.5)
		if avail and Game.ch().points > 0: draw_arc(p, r + 4, 0, TAU, 16, Color(0.5, 1, 0.5, 0.7), 1.5)
		if id == hover: draw_arc(p, r + 6, 0, TAU, 24, Color.WHITE, 2.0)
