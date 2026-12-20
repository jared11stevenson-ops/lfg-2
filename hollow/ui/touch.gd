class_name TouchControls
extends CanvasLayer
## On-screen controls for phones/tablets: floating move stick, drag-to-look, skill/dodge/flask/interact buttons.
## Drives the same InputMap actions as keyboard so gameplay code is identical on every platform.

var main
var draw: Control
var stick_id = -1
var stick_origin = Vector2.ZERO
var stick_pos = Vector2.ZERO
var look_id = -1
var look_last = Vector2.ZERO
var held := {}   # finger index -> action
# [action, label, centre (1280x720 space), radius]
const BTNS = [
	["skill1", "ATK", Vector2(1170, 560), 58], ["skill2", "2", Vector2(1060, 610), 42],
	["skill3", "3", Vector2(1170, 430), 42], ["skill4", "4", Vector2(1060, 490), 42], ["skill5", "5", Vector2(960, 570), 42],
	["dodge", "DODGE", Vector2(870, 650), 38], ["interact", "USE", Vector2(840, 520), 38],
	["flask1", "♥", Vector2(280, 380), 34], ["flask2", "✦", Vector2(360, 380), 34],
]
const MENU = [["inventory", "BAG", Vector2(60, 40)], ["skills", "SKILL", Vector2(140, 40)], ["tree", "TREE", Vector2(220, 40)], ["pause", "II", Vector2(300, 40)]]

static func wanted() -> bool:
	return DisplayServer.is_touchscreen_available() or "--touch" in OS.get_cmdline_user_args() or "--touch" in OS.get_cmdline_args()

func _ready() -> void:
	layer = 4
	process_mode = Node.PROCESS_MODE_ALWAYS
	# touches also emit emulated mouse clicks; keep those from firing attack skills
	for a in ["skill1", "skill2"]:
		for ev in InputMap.action_get_events(a):
			if ev is InputEventMouseButton: InputMap.action_erase_event(a, ev)
	draw = Control.new(); draw.set_anchors_preset(Control.PRESET_FULL_RECT); draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	draw.draw.connect(_draw)
	add_child(draw)

func active() -> bool:
	return Game.player != null and is_instance_valid(Game.player) and not Game.paused_ui

func _process(_dt: float) -> void:
	draw.visible = true
	draw.queue_redraw()
	if not active() and not held.is_empty(): _release_all()

func _release_all() -> void:
	for k in held: Input.action_release(held[k])
	held.clear(); stick_id = -1; look_id = -1; _set_move(Vector2.ZERO)

func _set_move(v: Vector2) -> void:
	for pair in [["move_left", maxf(-v.x, 0)], ["move_right", maxf(v.x, 0)], ["move_fwd", maxf(-v.y, 0)], ["move_back", maxf(v.y, 0)]]:
		if pair[1] > 0.12: Input.action_press(pair[0], pair[1])
		else: Input.action_release(pair[0])

func _hit(p: Vector2):
	for b in BTNS: if p.distance_to(b[2]) <= b[3] + 12: return b[0]
	for m in MENU: if p.distance_to(m[2]) <= 34: return m[0]
	return null

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		var p = e.position
		if not active():
			if e.pressed and Game.player != null:
				var h = _hit(p)  # allow the top menu buttons (e.g. close) to still work through the main controller
			return
		if e.pressed:
			var a = _hit(p)
			if a != null:
				if a in ["inventory", "skills", "tree", "pause"]:
					var ev = InputEventAction.new(); ev.action = a; ev.pressed = true; Input.parse_input_event(ev)
					var ev2 = InputEventAction.new(); ev2.action = a; ev2.pressed = false; Input.parse_input_event(ev2)
				else:
					held[e.index] = a; Input.action_press(a)
			elif p.x < 520 and stick_id == -1:
				stick_id = e.index; stick_origin = p; stick_pos = p
			elif look_id == -1 and p.x >= 520:
				look_id = e.index; look_last = p
		else:
			if held.has(e.index): Input.action_release(held[e.index]); held.erase(e.index)
			if e.index == stick_id: stick_id = -1; _set_move(Vector2.ZERO)
			if e.index == look_id: look_id = -1
	elif e is InputEventScreenDrag and active():
		if e.index == stick_id:
			stick_pos = e.position
			var v = (stick_pos - stick_origin)
			if v.length() > 80.0: stick_origin = stick_pos - v.normalized() * 80.0; v = v.normalized() * 80.0
			_set_move(v / 80.0)
		elif e.index == look_id:
			var d = e.position - look_last; look_last = e.position
			var pl: Player = Game.player
			pl.yaw -= d.x * 0.0055
			pl.pitch = clampf(pl.pitch - d.y * 0.004, -1.1, 0.5)

func _draw() -> void:
	if not active(): return
	var f = ThemeDB.fallback_font
	for b in BTNS:
		var c: Vector2 = b[2]
		var down = b[0] in held.values()
		draw.draw_circle(c, b[3], Color(0.08, 0.06, 0.05, 0.55 if not down else 0.8))
		draw.draw_arc(c, b[3], 0, TAU, 32, Color(0.85, 0.7, 0.4, 0.8), 2.5)
		draw.draw_string(f, c + Vector2(-b[3], 6), b[1], HORIZONTAL_ALIGNMENT_CENTER, b[3] * 2, 16 if b[1].length() > 2 else 22, Color(1, 0.95, 0.8, 0.95))
	for m in MENU:
		draw.draw_rect(Rect2(m[2] - Vector2(32, 22), Vector2(64, 44)), Color(0.08, 0.06, 0.05, 0.6))
		draw.draw_string(f, m[2] + Vector2(-32, 6), m[1], HORIZONTAL_ALIGNMENT_CENTER, 64, 15, Color(1, 0.9, 0.7))
	if stick_id != -1:
		draw.draw_circle(stick_origin, 80, Color(1, 1, 1, 0.08))
		draw.draw_arc(stick_origin, 80, 0, TAU, 32, Color(1, 1, 1, 0.4), 2.0)
		draw.draw_circle(stick_pos, 30, Color(1, 0.9, 0.7, 0.5))
	else:
		draw.draw_arc(Vector2(170, 540), 60, 0, TAU, 32, Color(1, 1, 1, 0.18), 2.0)
