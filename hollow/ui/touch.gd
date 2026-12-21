class_name TouchControls
extends CanvasLayer
## On-screen controls for phones: floating joystick (left), drag-to-look (right), a modern ARPG
## skill cluster bottom-right (big attack + 4 skills on an arc, dodge, flasks, contextual USE),
## menu row top-right. Drives the same InputMap actions as the keyboard, so gameplay code is
## identical on every platform. Layout is in 2340x1080 canvas space and respects safe areas.

var main
var draw: Control
var stick_id = -1
var stick_origin = Vector2.ZERO
var stick_pos = Vector2.ZERO
var look_id = -1
var look_last = Vector2.ZERO
var held := {}   # finger index -> action
var btns: Array = []   # [action, centre, radius, kind, extra]
var menu: Array = []
var stick_rest := Vector2(300, 800)
const STICK_R := 150.0
const MENU_ACTIONS := ["inventory", "skills", "tree", "codex", "pause"]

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

## v1.0 text size: the touch cluster keeps its 2340x1080 layout at every text size (it is already thumb-sized and
## would overlap if it grew); the layer counter-scales the content scale and touches are mapped back.
func _k() -> float:
	return 1.0 / maxf(0.5, UiTheme.text_scale())

func _layout() -> void:
	var k = _k()
	scale = Vector2(k, k)
	draw.set_anchors_preset(Control.PRESET_TOP_LEFT)
	draw.position = Vector2.ZERO
	draw.size = draw.get_viewport_rect().size / k
	var sz = draw.size if draw.size.x > 10 else Vector2(2340, 1080)
	var m = UiTheme.safe_margins(draw.get_viewport(), 56.0)
	var W = sz.x; var H = sz.y
	var A = Vector2(W - m.r - 200, H - m.b - 176)
	btns = [["skill1", A, 122.0, "skill", 0]]
	var angs = [180.0, 218.0, 256.0, 294.0]
	for i in 4:
		var a = deg_to_rad(angs[i])
		btns.append(["skill%d" % (i + 2), A + Vector2(cos(a), sin(a)) * 282.0, 80.0, "skill", i + 1])
	btns.append(["dodge", Vector2(A.x - 470, H - m.b - 92), 78.0, "dodge", 0])
	btns.append(["flask1", Vector2(A.x - 650, H - m.b - 72), 58.0, "flask", 1])
	btns.append(["flask2", Vector2(A.x - 790, H - m.b - 72), 58.0, "flask", 2])
	btns.append(["interact", Vector2(A.x - 470, H - m.b - 300), 70.0, "use", 0])
	menu = []
	var mx = W - m.r - (300.0 if Game.world is Dungeon else 420.0) * UiTheme.hud_scale() - 76   # clear of the HUD's minimap / run card
	for i in MENU_ACTIONS.size():
		var act = MENU_ACTIONS[MENU_ACTIONS.size() - 1 - i]
		menu.append([act, Vector2(mx - i * 112, m.t + 52), 46.0])
	stick_rest = Vector2(m.l + 250, H - m.b - 240)

func _process(_dt: float) -> void:
	_layout()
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
	for b in btns:
		if p.distance_to(b[1]) <= b[2] + 16: return b[0]
	for mb in menu:
		if p.distance_to(mb[1]) <= mb[2] + 14: return mb[0]
	return null

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		var p = e.position / _k()
		if not active(): return
		if e.pressed:
			var a = _hit(p)
			if a != null:
				if a in MENU_ACTIONS:
					var ev = InputEventAction.new(); ev.action = a; ev.pressed = true; Input.parse_input_event(ev)
					var ev2 = InputEventAction.new(); ev2.action = a; ev2.pressed = false; Input.parse_input_event(ev2)
				else:
					held[e.index] = a; Input.action_press(a)
			elif p.x < draw.size.x * 0.42 and stick_id == -1:
				stick_id = e.index; stick_origin = p; stick_pos = p
			elif look_id == -1 and p.x >= draw.size.x * 0.42:
				look_id = e.index; look_last = p
		else:
			if held.has(e.index): Input.action_release(held[e.index]); held.erase(e.index)
			if e.index == stick_id: stick_id = -1; _set_move(Vector2.ZERO)
			if e.index == look_id: look_id = -1
	elif e is InputEventScreenDrag and active():
		var ep = e.position / _k()
		if e.index == stick_id:
			stick_pos = ep
			var v = (stick_pos - stick_origin)
			if v.length() > STICK_R: stick_origin = stick_pos - v.normalized() * STICK_R; v = v.normalized() * STICK_R
			_set_move(v / STICK_R)
		elif e.index == look_id:
			var d = ep - look_last; look_last = ep
			var pl: Player = Game.player
			pl.yaw -= d.x * 0.0032
			pl.pitch = clampf(pl.pitch - d.y * 0.0024, -1.1, 0.5)

func _draw() -> void:
	if not active(): return
	var p: Player = Game.player
	var down = held.values()
	var w = Game.world
	var can_use = w != null and w.has_method("nearest_interactable") and w.nearest_interactable() != null
	var t = Time.get_ticks_msec() * 0.001
	for b in btns:
		var latched = b[0] == "skill1" and p.get("attack_latch") == true   # v1.0 tap-to-attack
		var pressed = b[0] in down or latched
		match b[3]:
			"skill":
				Widgets.skill_button(draw, b[1], b[2], b[4], pressed, "", b[4] == 0)
				if latched:
					var lp = 0.5 + 0.5 * sin(t * 5.0)
					draw.draw_arc(b[1], b[2] + 10, 0, TAU, 64, Color(UiTheme.EMBER, 0.55 + 0.35 * lp), 6.0, true)
					Widgets.text_c(draw, b[1] + Vector2(0, b[2] + 34), "AUTO", 24, UiTheme.EMBER, null, 4)
			"dodge":
				var ready = p.dodge_cd <= 0.0
				Widgets.icon_button(draw, b[1], b[2], "dodge", pressed, "DODGE", UiTheme.TEAL_DARK.lerp(UiTheme.TEAL, 0.7), 1.0 if ready else 0.55)
				if not ready: draw.draw_arc(b[1], b[2] - 2, -PI / 2, -PI / 2 + TAU * (1.0 - clampf(p.dodge_cd / 0.7, 0, 1)), 40, UiTheme.TEAL, 4.0, true)
			"flask":
				Widgets.flask_button(draw, b[1], b[2], b[4] == 1, p.flask_charges if b[4] == 1 else p.spirit_charges, pressed)
			"use":
				if can_use:
					var pulse = 1.0 + 0.06 * sin(t * 6.0)
					draw.draw_circle(b[1], b[2] * 1.25 * pulse, Color(UiTheme.GOLD, 0.12), true, -1.0, true)
					Widgets.icon_button(draw, b[1], b[2], "interact", pressed, "USE", UiTheme.GOLD, 1.0)
				else:
					Widgets.icon_button(draw, b[1], b[2] * 0.8, "interact", false, "", UiTheme.GOLD_DIM, 0.3)
	for mb in menu:
		var icon = {"inventory": "bag", "skills": "skills", "tree": "tree", "codex": "codex", "pause": "pause"}[mb[0]]
		Widgets.icon_button(draw, mb[1], mb[2], icon, false, "", UiTheme.GOLD_DIM, 0.9)
		var badge = 0
		if mb[0] == "tree": badge = int(Game.ch().points)
		elif mb[0] == "inventory": badge = Game.ch().bag.size() if Game.ch().bag.size() >= Game.bag_cap() - 3 else 0
		elif mb[0] == "skills" and Mastery.any_pending(Game.ch()):
			var gc = mb[1] + Vector2(mb[2] * 0.7, -mb[2] * 0.7)
			draw.draw_circle(gc, 14 * (1.0 + 0.1 * sin(t * 5.0)), UiTheme.GOLD, true, -1.0, true)
		if badge > 0:
			var bc = mb[1] + Vector2(mb[2] * 0.7, -mb[2] * 0.7)
			var pulse = 1.0 + 0.08 * sin(t * 5.0)
			draw.draw_circle(bc, 19 * pulse, Color(0.75, 0.1, 0.08), true, -1.0, true)
			draw.draw_arc(bc, 19 * pulse, 0, TAU, 24, Color(1, 0.8, 0.5), 2.0, true)
			Widgets.text_c(draw, bc, str(badge), 22, Color.WHITE, null, 3)
	# joystick
	var o = stick_origin if stick_id != -1 else stick_rest
	var k = stick_pos if stick_id != -1 else stick_rest
	var a = 1.0 if stick_id != -1 else 0.55
	draw.draw_circle(o, STICK_R + 10, Color(0, 0, 0, 0.18 * a), true, -1.0, true)
	draw.draw_circle(o, STICK_R, Color(0.06, 0.05, 0.05, 0.32 * a), true, -1.0, true)
	draw.draw_arc(o, STICK_R, 0, TAU, 72, Color(UiTheme.GOLD_DIM, 0.75 * a), 3.0, true)
	draw.draw_arc(o, STICK_R * 0.62, 0, TAU, 56, Color(UiTheme.BONE, 0.08 * a), 2.0, true)
	for i in 4:
		var ang = PI * 0.5 * i - PI * 0.5
		var d = Vector2(cos(ang), sin(ang))
		var tip = o + d * (STICK_R - 16)
		var sd = Vector2(-d.y, d.x)
		draw.draw_colored_polygon(PackedVector2Array([tip + d * 10, tip - d * 4 + sd * 10, tip - d * 4 - sd * 10]), Color(UiTheme.GOLD, 0.6 * a))
	if stick_id != -1:
		draw.draw_line(o, k, Color(UiTheme.GOLD, 0.25), 10, true)
	draw.draw_circle(k, 66, Color(0, 0, 0, 0.3 * a), true, -1.0, true)
	draw.draw_circle(k, 60, Color(0.16, 0.12, 0.09, 0.85 * a), true, -1.0, true)
	draw.draw_circle(k + Vector2(0, -8), 44, Color(1, 0.9, 0.7, 0.06 * a), true, -1.0, true)
	draw.draw_arc(k, 60, 0, TAU, 48, Color(UiTheme.GOLD, 0.9 * a), 4.0, true)
	draw.draw_circle(k, 14, Color(UiTheme.GOLD, 0.5 * a), true, -1.0, true)
