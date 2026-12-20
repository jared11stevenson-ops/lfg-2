class_name Hints
extends CanvasLayer
## First-road onboarding for touch (and desktop): one contextual tip at a time, triggered by what is
## happening (an enemy close, red ground, low life, loot nearby, the exit stone), finished by doing it.
## Each tip shows once, never pauses play; tap the card to dismiss, "skip tips" ends them all.
## Progress lives in Game.profile.story.hints.

const ORDER := ["move", "look", "attack", "dodge", "flask", "loot", "exit", "extract"]
const TIMEOUT := {"move": 14.0, "look": 10.0, "attack": 12.0, "dodge": 7.0, "flask": 9.0, "loot": 10.0, "exit": 12.0, "extract": 16.0}

var story
var cv: Control
var cur := ""
var cur_t := 0.0
var out_id := ""
var out_t := 0.0
var _world = null
var _run_t := 0.0
var _gap := 0.0
var _cast := false
var _snap := {}
var _card := Rect2()
var _skip := Rect2()
var _t := 0.0

func _ready() -> void:
	layer = 7
	process_mode = Node.PROCESS_MODE_ALWAYS
	cv = Control.new(); cv.set_anchors_preset(Control.PRESET_FULL_RECT); cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.draw.connect(_draw_cv)
	add_child(cv)

func _all_done() -> bool:
	for k in ORDER:
		if not story.hint_done(k): return false
	return true

func _text(id: String) -> String:
	var h: Dictionary = story.data.get("hints", {}).get(id, {})
	return str(h.get("touch" if Game.touch else "pc", ""))

func _process(dt: float) -> void:
	_t += dt
	cv.queue_redraw()
	if out_t > 0.0: out_t = maxf(0.0, out_t - dt * 3.0)
	var w = Game.world
	if story == null or story.silent() or Game.profile.is_empty() or not (w is Dungeon) or not is_instance_valid(w):
		cur = ""; _world = null; return
	if _world != w:
		_world = w; _run_t = 0.0; _gap = 0.0; cur = ""; _cast = false
		var p = Game.player
		if p and is_instance_valid(p) and p.has_signal("skill_cast") and not p.skill_cast.is_connected(_on_cast):
			p.skill_cast.connect(_on_cast)
	if _all_done(): cur = ""; return
	if get_tree().paused or story.dialogue.active(): return
	var pl = Game.player
	if pl == null or not is_instance_valid(pl) or not pl.alive: return
	_run_t += dt
	if cur != "":
		cur_t += dt
		if _is_done(cur, w, pl) or cur_t > TIMEOUT.get(cur, 10.0):
			_finish(cur)
		return
	_gap -= dt
	if _gap > 0.0 or _run_t < 3.2: return
	for id in ORDER:
		if story.hint_done(id): continue
		if _trigger(id, w, pl):
			_start(id, pl, w); break

func _on_cast(_slot: int) -> void:
	_cast = true

func _start(id: String, pl, w) -> void:
	cur = id; cur_t = 0.0
	_snap = {"pos": pl.global_position, "yaw": pl.yaw, "flask": pl.flask_charges, "kills": Game.run.get("kills", 0),
		"gain": _gain(), "dodge": false}
	_cast = false
	Sfx.play("paper", -8, 1.2)

func _finish(id: String) -> void:
	story.mark_hint(id)
	out_id = id; out_t = 1.0
	cur = ""; _gap = 1.6   # saved with the profile when the run ends

func _gain() -> int:
	var r = Game.run
	if r.is_empty(): return 0
	var n: int = int(r.get("silver", 0)) + Game.bag().size()
	for k in r.get("mats", {}): n += int(r.mats[k])
	return n

func _near_enemy(w, pl, d: float) -> bool:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Enemy and e.alive and not (e is Boss and not e.active) and e.global_position.distance_to(pl.global_position) < d: return true
	return false

func _near_telegraph(pl) -> bool:
	# enemy wind-ups draw a telegraph (Enemy.tele) on the ground before the blow lands
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Enemy and e.alive and e.global_position.distance_to(pl.global_position) < 11.0:
			var t = e.get("tele")
			if t is Node3D and is_instance_valid(t) and t.is_inside_tree(): return true
	for z in get_tree().get_nodes_in_group("zones"):
		if z is Zone and z.team == "enemy" and z.visible_tele and z.global_position.distance_to(pl.global_position) < z.radius + 4.0: return true
	return false

func _near_loot(w, pl) -> bool:
	for c in w.get_children():
		if c is Loot and c.global_position.distance_to(pl.global_position) < 9.0: return true
	for n in get_tree().get_nodes_in_group("interactables"):
		if n is Interactable and n.kind == "chest" and n.prompt != "" and n.global_position.distance_to(pl.global_position) < 9.0: return true
	return false

func _trigger(id: String, w, pl) -> bool:
	match id:
		"move": return true
		"look": return story.hint_done("move")
		"attack": return _near_enemy(w, pl, 15.0)
		"dodge": return _near_telegraph(pl)
		"flask": return pl.hp < pl.max_hp * 0.55 and pl.flask_charges > 0
		"loot": return _near_loot(w, pl)
		"exit": return w.exit_node != null and is_instance_valid(w.exit_node) and (_run_t > 55.0 or int(Game.run.get("kills", 0)) >= 6) and pl.global_position.distance_to(w.exit_node.global_position) > 14.0
		"extract":
			var it = w.nearest_interactable()
			return it != null and it.kind in ["exit", "altar_exit"]
	return false

func _is_done(id: String, w, pl) -> bool:
	match id:
		"move": return pl.global_position.distance_to(_snap.pos) > 5.0
		"look": return absf(angle_difference(pl.yaw, _snap.yaw)) > 0.7
		"attack": return _cast or int(Game.run.get("kills", 0)) > int(_snap.kills)
		"dodge": return pl.dodge_t > 0.0
		"flask": return pl.flask_charges < int(_snap.flask)
		"loot": return _gain() > int(_snap.gain)
		"exit": return w.exit_node != null and is_instance_valid(w.exit_node) and pl.global_position.distance_to(w.exit_node.global_position) < 9.0
		"extract": return w.extract_t >= 0.0
	return false

func _input(e: InputEvent) -> void:
	if cur == "" or story == null or story.dialogue.active() or get_tree().paused: return
	var pos = null
	if e is InputEventScreenTouch and e.pressed: pos = e.position
	elif e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED: pos = e.position
	if pos == null: return
	var lp = cv.get_global_transform_with_canvas().affine_inverse() * pos
	if _skip.grow(16).has_point(lp):
		story.skip_all_hints(); out_id = cur; out_t = 1.0; cur = ""
		get_viewport().set_input_as_handled()
	elif _card.has_point(lp):
		_finish(cur)
		get_viewport().set_input_as_handled()

# ------------------------------------------------------------------ drawing
func _target_pos(id: String) -> Array:
	## [centre, radius] of the on-screen control the tip refers to, or [] when none.
	var vs = cv.get_viewport_rect().size
	var m = UiTheme.safe_margins(cv.get_viewport(), 56.0)
	var tgt: String = str(story.data.get("hints", {}).get(id, {}).get("target", ""))
	if tgt == "minimap": return [Vector2(vs.x - m.r - 150, m.t + 150), 168.0]
	if not Game.touch: return []
	var tc = null
	for c in story.main.get_children() if story.main else []:
		if c is TouchControls: tc = c
	if tc == null: return []
	if tgt == "stick": return [tc.stick_rest, 170.0]
	if tgt == "look": return [Vector2(vs.x * 0.66, vs.y * 0.42), 0.0]
	for b in tc.btns:
		if b[0] == tgt: return [b[1], float(b[2]) + 16.0]
	return []

func _draw_cv() -> void:
	var id = cur if cur != "" else (out_id if out_t > 0.0 else "")
	if id == "": return
	var a = clampf(cur_t * 4.0, 0.0, 1.0) if cur != "" else out_t
	if a <= 0.01: return
	var vs = cv.get_viewport_rect().size
	var W = vs.x; var H = vs.y
	var txt = _text(id)
	var font = ThemeDB.fallback_font
	var tw = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
	var cw = clampf(tw + 190, 780, 1100)
	var c = Vector2(W * 0.48, H * 0.745)
	_card = Rect2(c.x - cw * 0.5, c.y - 50 + (1.0 - a) * 24, cw, 100)
	# pointer ring on the control being taught
	var tp = _target_pos(id)
	if tp.size() == 2:
		var pc: Vector2 = tp[0]; var rr: float = tp[1]
		var pulse = 0.5 + 0.5 * sin(_t * 5.0)
		if rr > 0.0:
			cv.draw_arc(pc, rr + 6 + 10 * pulse, 0, TAU, 64, Color(UiTheme.GOLD, (0.75 - 0.45 * pulse) * a), 5.0, true)
			cv.draw_arc(pc, rr, 0, TAU, 64, Color(1, 0.9, 0.6, 0.55 * a), 3.0, true)
		else:
			# swipe gesture for camera look
			var sx = 160.0 * sin(_t * 2.2)
			var fp = pc + Vector2(sx, 0)
			cv.draw_line(pc - Vector2(190, 0), pc + Vector2(190, 0), Color(UiTheme.GOLD, 0.35 * a), 4.0, true)
			for s in [-1, 1]:
				var tip = pc + Vector2(214 * s, 0)
				cv.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-22 * s, -16), tip + Vector2(-22 * s, 16)]), Color(UiTheme.GOLD, 0.55 * a))
			cv.draw_circle(fp, 34, Color(1, 0.92, 0.7, 0.18 * a), true, -1.0, true)
			cv.draw_circle(fp, 20, Color(1, 0.92, 0.7, 0.6 * a), true, -1.0, true)
	# the card
	cv.draw_style_box(UiTheme.pill_box(Color(0.045, 0.036, 0.04, 0.9 * a), Color(UiTheme.GOLD, 0.85 * a), 50, 0, 0), _card)
	var ic = _card.position + Vector2(56, 50)
	Widgets.disc(cv, ic, 34, Color(0.09, 0.06, 0.04, a), Color(UiTheme.GOLD, a), 3.0)
	_icon(id, ic, a)
	Widgets.text(cv, _card.position + Vector2(108, 52), txt, 34, Color(UiTheme.BONE, a), HORIZONTAL_ALIGNMENT_LEFT, -1, null, 5)
	Widgets.text(cv, _card.position + Vector2(108, 84), "TIP  ·  tap to dismiss", 20, Color(UiTheme.BONE_DIM, 0.8 * a), HORIZONTAL_ALIGNMENT_LEFT, -1, null, 3)
	_skip = Rect2(_card.end.x - 190, _card.position.y + 58, 160, 36)
	Widgets.text(cv, _skip.position + Vector2(0, 26), "skip tips  ›", 22, Color(UiTheme.GOLD, 0.85 * a), HORIZONTAL_ALIGNMENT_RIGHT, _skip.size.x, null, 3)
	# step dots: how many tips remain
	var n = ORDER.size()
	for i in n:
		var done = story.hint_done(ORDER[i])
		var dp = Vector2(_skip.position.x - 24 - (n - 1 - i) * 18, _card.position.y + 77)
		cv.draw_circle(dp, 5, Color(UiTheme.GOLD if done or ORDER[i] == id else UiTheme.ASH, a * (1.0 if ORDER[i] == id else 0.6)), true, -1.0, true)

func _icon(id: String, c: Vector2, a: float) -> void:
	var col = Color(1, 0.86, 0.55, a)
	match id:
		"move":
			cv.draw_arc(c, 18, 0, TAU, 32, col, 3.0, true)
			cv.draw_circle(c + Vector2(6, -5), 8, col, true, -1.0, true)
		"look": Icons.draw(cv, "eye", c, 17, col)
		"attack": Icons.draw(cv, "melee_arc", c, 17, col)
		"dodge": Icons.draw(cv, "dodge", c, 17, col)
		"flask":
			cv.draw_circle(c + Vector2(0, 5), 13, Color(0.8, 0.1, 0.1, a), true, -1.0, true)
			cv.draw_rect(Rect2(c + Vector2(-5, -18), Vector2(10, 12)), col)
		"loot": Icons.draw(cv, "chest", c, 17, col)
		"exit": cv.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -16), c + Vector2(16, 0), c + Vector2(0, 16), c + Vector2(-16, 0)]), col)
		_: Icons.draw(cv, "interact", c, 17, col)
