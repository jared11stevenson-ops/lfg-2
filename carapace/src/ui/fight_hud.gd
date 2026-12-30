class_name FightHud
extends Control
## Touch-first duel HUD. Left thumb moves. Right thumb: tap a button to act in the current stance, or
## swipe on it (or anywhere on the right) up / left / right to set the guard and strike from that side.
signal pause_pressed
var sim: FightSim; var me := 0; var names := ["", ""]; var titles := ["", ""]; var cam: Camera3D; var rigs: Array = []
var stick_id := -1; var stick_o := Vector2.ZERO; var stick := Vector2.ZERO; var touches := {}; var press := 0; var stance_req := -1; var ghost := [1.0, 1.0]; var shown := [1.0, 1.0]
var calls: Array = []; var pulse := {}; var clock := 0.0; var show_controls := true; var hint := ""; var hint_t := 0.0; var ins := Vector4.ZERO; var flash := 0.0
const BTN := {"light": [FightSim.LIGHT, 58.0, "LIGHT"], "heavy": [FightSim.HEAVY, 64.0, "HEAVY"], "break": [FightSim.BREAK, 47.0, "BREAK"], "dodge": [FightSim.DODGE, 50.0, "DODGE"], "frenzy": [FightSim.FRENZY, 50.0, "FRENZY"], "lock": [FightSim.LOCK, 34.0, "LOCK"], "call": [FightSim.CALL, 46.0, "PARTNER"]}
const KEYS := {KEY_J: FightSim.LIGHT, KEY_K: FightSim.HEAVY, KEY_L: FightSim.BREAK, KEY_SPACE: FightSim.DODGE, KEY_F: FightSim.FRENZY, KEY_TAB: FightSim.LOCK, KEY_Q: FightSim.CALL}
var call_name := "PARTNER"; var face: Texture2D   # the partner on the button; null when nobody is at the rail

func _ready() -> void: Ui.full(self); mouse_filter = MOUSE_FILTER_IGNORE; Ui.fonts(); ins = Ui.safe(self)
func _bpos(k: String) -> Vector2:
	var b := Vector2(size.x - ins.z, size.y - ins.w)
	var z: float = Game.cfg.get("hud", 1.0); var o: Vector2 = {"light": Vector2(-74, -238), "heavy": Vector2(-84, -92), "break": Vector2(-222, -74), "dodge": Vector2(-218, -190), "frenzy": Vector2(-74, -368), "lock": Vector2(-330, -58), "call": Vector2(-206, -312)}[k] * z
	return b + o if not Game.cfg.get("lefty", false) else Vector2(ins.x - o.x, b.y + o.y)
func _hit(p: Vector2) -> String:
	var best := ""; var bd := 1.0
	for k in BTN:
		if k == "call" and face == null: continue
		var d: float = p.distance_to(_bpos(k)) / (BTN[k][1] * 1.22 * float(Game.cfg.get("hud", 1.0))); if d < bd: bd = d; best = k
	return best

func _input(e: InputEvent) -> void:
	if not show_controls or not is_visible_in_tree(): return
	if e is InputEventScreenTouch: _touch(e.index, e.position, e.pressed)
	elif e is InputEventScreenDrag: _drag(e.index, e.position)
	elif e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION and e.button_index == MOUSE_BUTTON_LEFT: _touch(99, e.position, e.pressed)
	elif e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION and touches.has(99): _drag(99, e.position)
	elif e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION and stick_id == 99: _drag(99, e.position)
	elif e is InputEventKey and e.pressed and not e.echo:
		if KEYS.has(e.physical_keycode): _act(KEYS[e.physical_keycode])
		match e.physical_keycode:
			KEY_UP: stance_req = 0
			KEY_LEFT: stance_req = 1
			KEY_RIGHT: stance_req = 2
			KEY_ESCAPE: pause_pressed.emit()
	elif e is InputEventJoypadButton and e.pressed:
		var m := {JOY_BUTTON_RIGHT_SHOULDER: FightSim.LIGHT, JOY_BUTTON_X: FightSim.BREAK, JOY_BUTTON_A: FightSim.DODGE, JOY_BUTTON_Y: FightSim.FRENZY, JOY_BUTTON_LEFT_SHOULDER: FightSim.LOCK, JOY_BUTTON_B: FightSim.HEAVY, JOY_BUTTON_DPAD_UP: FightSim.CALL}; if m.has(e.button_index): _act(m[e.button_index])

func _act(bit: int) -> void: press |= bit; for k in BTN: if BTN[k][0] == bit: pulse[k] = .16
func _touch(id: int, p: Vector2, down: bool) -> void:
	if down:
		if p.distance_to(Vector2(size.x * .5, ins.y + 74)) < 40: pause_pressed.emit(); return
		if (p.x < size.x * .42) if not Game.cfg.get("lefty", false) else (p.x > size.x * .58):
			if stick_id < 0: stick_id = id; stick_o = p; stick = Vector2.ZERO
		else:
			var k := _hit(p); touches[id] = {"o": p, "k": k, "t": clock, "done": false}
			# a parry cannot wait to see whether this becomes a swipe
			if k in ["break", "dodge", "frenzy", "lock", "call"] or (k == "heavy" and sim and sim.threat(me).on and sim.threat(me).left <= sim.parry_window(me) + 3): _act(BTN[k][0]); touches[id].done = true
	else:
		if id == stick_id: stick_id = -1; stick = Vector2.ZERO
		if touches.has(id): var t: Dictionary = touches[id]; if t.k != "" and not t.done: _act(BTN[t.k][0])
		touches.erase(id)
func _drag(id: int, p: Vector2) -> void:
	if id == stick_id:
		stick = ((p - stick_o) / 78.0).limit_length(1.0)
		if p.distance_to(stick_o) > 110: stick_o = p + (stick_o - p).limit_length(110)
	elif touches.has(id):
		var t: Dictionary = touches[id]; var d: Vector2 = p - t.o
		if d.length() > 24: stance_req = 0 if d.y < 0 and absf(d.y) > absf(d.x) else (1 if d.x < 0 else 2); t.o = p; if t.k in ["light", "heavy"] and not t.done: _act(BTN[t.k][0]); t.done = true
func held_long() -> void: for id in touches: var t: Dictionary = touches[id]; if t.k in ["light", "heavy"] and not t.done and clock - t.t > .14: _act(BTN[t.k][0]); t.done = true

func command(cam_yaw: float) -> FightSim.Cmd:
	held_long(); var m := stick
	if m == Vector2.ZERO: m = Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if m == Vector2.ZERO and Input.get_connected_joypads().size(): m = Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)); if m.length() < .2: m = Vector2.ZERO
	if Input.get_connected_joypads().size(): var r := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)); if r.length() > .5: stance_req = 0 if r.y < -absf(r.x) else (1 if r.x < 0 else 2)
	var f := FightSim.fwd(cam_yaw); var rt := Vector2(-f.y, f.x); var c := FightSim.Cmd.new((rt * m.x - f * m.y).limit_length(1.0), stance_req, press); press = 0; stance_req = -1; return c

func call_out(t: String, c := Ui.BONE, big := false) -> void: calls.append({"t": t, "c": c, "b": big, "a": 0.0}); if calls.size() > 3: calls.pop_front()
var cine := false; var task := {}; var nums: Array = []
func number(p: Vector3, a: float, mine: bool, heavy: bool) -> void: nums.append({"p": p, "t": str(maxi(1, int(round(a)))), "c": Ui.BLOOD if mine else Color("fff0c8"), "a": 0.0, "s": 40 if heavy else 28, "x": randf_range(-26, 26)}); if nums.size() > 8: nums.pop_front()
func tip(t: String, d := 3.5) -> void: hint = t; hint_t = d

func _process(d: float) -> void:
	clock += d; hint_t -= d; flash = maxf(0, flash - d * 3); for k in pulse: pulse[k] = maxf(0, pulse[k] - d)
	for c in calls: c.a += d
	for n in nums: n.a += d
	nums = nums.filter(func(n): return n.a < .8)
	calls = calls.filter(func(c): return c.a < 1.1)
	if sim: for i in 2: var h: float = sim.f[i].hp / sim.f[i].hpmax; shown[i] = lerpf(shown[i], h, 1 - exp(-d * 18)); ghost[i] = move_toward(ghost[i], h, d * .28) if ghost[i] > h else h
	queue_redraw()

func _txt(p: Vector2, t: String, s: int, c: Color, al := HORIZONTAL_ALIGNMENT_LEFT, f: Font = null, w := 600.0) -> void:
	f = f if f else Ui.bold; var x := p.x - (w * .5 if al == HORIZONTAL_ALIGNMENT_CENTER else (w if al == HORIZONTAL_ALIGNMENT_RIGHT else 0.0))
	draw_string_outline(f, Vector2(x, p.y), t, al, w, s, maxi(6, s / 4), Color(.03, .02, .02, .8 * c.a)); draw_string(f, Vector2(x, p.y), t, al, w, s, c)

func _states(q: FightSim.Fighter) -> Array:
	var o := []
	if q.phase: o.append(["Second wind", Color("ff7a4a")])
	if q.venom > 0: o.append(["Venom", Color("a7e05a")])
	if q.bleed > 0: o.append(["Bleeding", Color("ff6a5a")])
	if q.mire > 0: o.append(["Slowed", Color("d9c39a")])
	if q.ward > 0: o.append(["Warded", Color("c0a8ff")])
	if q.dazzle > 0: o.append(["Dazzled", Color("d6ff3a")])
	if q.charge > 0:   # what the body has saved up
		if q.s.species == "odonax": o.append(["Slipstream", Color("8fd6ff")])
		elif q.charge >= FightSim.CHARGE: o.append(["Full weight" if q.s.species == "scarabast" else "Unseen", Color("ffd98a")])
	if q.fury > 0: o.append(["Swarm fury", Color("ffb43a")])
	if q.spent: o.append(["Exhausted", Color("b9aa98")])
	return o
func _bar(p: Vector2, w: float, h: float, v: float, g: float, c: Color, flip: bool, seg := 0) -> void:
	var sl := h * .55; var q := func(a: float, b: float, col: Color) -> void:
		var x0 := p.x + (w * a if not flip else w * (1 - b)); var x1 := p.x + (w * b if not flip else w * (1 - a)); var s := sl if not flip else -sl; if x1 - x0 > .5: draw_colored_polygon(PackedVector2Array([Vector2(x0 + s, p.y), Vector2(x1 + s, p.y), Vector2(x1, p.y + h), Vector2(x0, p.y + h)]), col)
	q.call(-.006, 1.006, Color(0, 0, 0, .55)); q.call(0.0, 1.0, Color("2a1f17"))
	if g > v: q.call(v, g, Color("f3e2bd"))
	q.call(0.0, clampf(v, 0, 1), c)
	for i in range(1, seg): var x := p.x + w * i / seg; var s := sl if not flip else -sl; draw_line(Vector2(x + s, p.y), Vector2(x, p.y + h), Color(0, 0, 0, .4), 2)

func _arc(c: Vector2, r: float, d: int, half: float, col: Color, w: float) -> void:
	var a: float = [-PI / 2, PI * .86, PI * .14][d]; draw_arc(c, r, a - half, a + half, 20, col, w, true)

func _draw() -> void:
	if sim == null: return
	if cine: _draw_calls(); return
	var W := size.x; var top := ins.y + 12; var bw := minf(W * .36, 560.0)
	for k in 6: draw_rect(Rect2(0, 0, W, top + 118 - k * 20), Color(.05, .03, .02, .085))   # soft shade so names read over bright sand
	for n in 2:
		var i := me if n == 0 else 1 - me; var q := sim.f[i]; var fl := n == 1; var x := ins.x + 12 if not fl else W - ins.z - 12 - bw; var ax := x if not fl else x + bw; var al := HORIZONTAL_ALIGNMENT_RIGHT if fl else HORIZONTAL_ALIGNMENT_LEFT
		var low: bool = shown[i] < .25; var col := (Ui.LEAF if not fl else Ui.BLOOD).lerp(Color.WHITE, .35 * absf(sin(clock * 7)) if low else 0.0)
		_bar(Vector2(x, top), bw, 24, shown[i], ghost[i], col, fl, 5); _bar(Vector2(x + (0.0 if not fl else bw * .28), top + 29), bw * .72, 8, q.stam / q.s.stam, 0, Color("e8d9a8") if not q.spent else Color("77685a").lerp(Ui.BLOOD, absf(sin(clock * 9))), fl)
		_txt(Vector2(ax, top + 68), names[i], 30, Ui.BONE, al, Ui.display); if q.kos: _txt(Vector2(ax + (0 if not fl else 0), top + 94), "%d swarm KO" % q.kos, 20, Ui.DIM, al)
		var cx := ax + (0.0 if not fl else -0.0); for t in _states(q):   # what is on this bug right now, soonest to matter first
			var tw := Ui.bold.get_string_size(t[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 20; var r := Rect2(cx if not fl else cx - tw, top + 104, tw, 25); draw_rect(r, Color(0, 0, 0, .62)); draw_rect(Rect2(r.position, Vector2(3, 25)) if not fl else Rect2(r.end.x - 3, r.position.y, 3, 25), t[1]); draw_string(Ui.bold, r.position + Vector2(10, 19), t[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, t[1]); cx += (tw + 6) * (-1 if fl else 1)
	if task.is_empty(): var left := maxi(0, (sim.limit - sim.tick) / 60); _txt(Vector2(W * .5, top + 30), "%d:%02d" % [left / 60, left % 60], 36, Ui.BONE if left > 20 else Ui.BLOOD, HORIZONTAL_ALIGNMENT_CENTER, Ui.display)
	if show_controls: for k in 2: draw_rect(Rect2(W * .5 - 9 + k * 12, ins.y + 64, 6, 20), Color(Ui.BONE, .55))
	_draw_captains(); _draw_guard(); _draw_calls()
	if show_controls and not cine: _draw_controls()
	if flash > 0: draw_rect(Rect2(Vector2.ZERO, size), Color(1, .95, .85, flash * .5))
	if sim.f[me].hp / sim.f[me].hpmax < .25 and not sim.over: for k in 3: draw_rect(Rect2(Vector2.ONE * k * 7, size - Vector2.ONE * k * 14), Color(Ui.BLOOD, .16 * absf(sin(clock * 3.5))), false, 14)

func _draw_captains() -> void:
	if cam == null or sim.over: return
	for i in 2:
		var g: int = sim.cap[i]; if g < 0 or not sim.swarm_on: continue
		var foe := i != me; var col := Ui.BLOOD if foe else Ui.LEAF; var p3 := Vector3(sim.gp[g].x, 1.35, sim.gp[g].y); var p := cam.unproject_position(p3) if not cam.is_position_behind(p3) else Vector2(-1, -1); var r := Rect2(Vector2(60, ins.y + 130), size - Vector2(120, ins.y + 190)); var inside := p != Vector2(-1, -1) and r.has_point(p)
		if not inside and not foe: continue
		if not inside: var l := cam.global_transform.affine_inverse() * p3; p = Vector2(r.position.x if l.x < 0 else r.end.x, clampf(p.y if p.y > 0 else size.y * .5, r.position.y, size.y * .55)); draw_colored_polygon(PackedVector2Array([p + Vector2(-26 if l.x < 0 else 26, 0), p + Vector2(8 if l.x < 0 else -8, -22), p + Vector2(8 if l.x < 0 else -8, 22)]), col); _txt(p + Vector2(18 if l.x < 0 else -18, 8), "Captain", 20, col, HORIZONTAL_ALIGNMENT_LEFT if l.x < 0 else HORIZONTAL_ALIGNMENT_RIGHT); continue
		draw_colored_polygon(PackedVector2Array([p + Vector2(-13, -16), p + Vector2(-6, -8), p + Vector2(0, -20), p + Vector2(6, -8), p + Vector2(13, -16), p + Vector2(10, 2), p + Vector2(-10, 2)]), col)
		if foe: draw_rect(Rect2(p + Vector2(-26, 6), Vector2(52, 6)), Color(0, 0, 0, .7)); draw_rect(Rect2(p + Vector2(-26, 6), Vector2(52 * clampf(sim.gh[g] / FightSim.CAP_HP, 0, 1), 6)), col)
func _draw_guard() -> void:
	var q := sim.f[me]; var o := sim.f[1 - me]; if sim.over or cam == null or rigs.size() < 2: return
	var wp: Vector3 = rigs[1 - me].bone_pos("chest") + Vector3(0, .25, 0); if cam.is_position_behind(wp): return
	var c := cam.unproject_position(wp); var R := clampf(420.0 / cam.global_position.distance_to(wp), 62, 112); var inc := sim.threat(me)
	if not q.locked:
		if sim.dist() < 9: draw_arc(c + Vector2(0, -R * 1.5), 7, 0, TAU, 16, Color(Ui.BLOOD, .8), 3, true)
		return
	for d in 3: _arc(c, R, d, .45, Color(0, 0, 0, .45), 15); _arc(c, R, d, .42, Color(Ui.BONE, .30), 7)
	_arc(c, R, q.stance, .46, Color(0, 0, 0, .75), 21); _arc(c, R, q.stance, .42, Ui.BONE if q.st == FightSim.St.FREE else Color(Ui.BONE, .6), 12)
	_arc(c, R + 17, FightSim.mirror(o.stance), .26, Color(Ui.BLOOD.lerp(Ui.AMBER, .3), .75 if o.st == FightSim.St.FREE else .25), 4)   # where they are guarding
	if inc.on:
		var k := clampf(1.0 - inc.left / 46.0, 0, 1); var par: bool = inc.left <= sim.parry_window(me); var col := Ui.BLOOD if not inc.unblock else Color("ff8a1f"); if par and not inc.unblock: col = Color("fff0b8")
		_arc(c, R, inc.dir, .46, Color(0, 0, 0, .6), 24); _arc(c, R, inc.dir, .43, col, 16 + (4 if par else 0)); _arc(c, R + 40 * (1.0 - k) + 6, inc.dir, .30, Color(col, .5 + .5 * k), 5)
		var a: float = [-PI / 2, PI * .86, PI * .14][inc.dir]; var tp := c + Vector2.from_angle(a) * (R + 46); if Game.cfg.assist: _txt(tp + Vector2(0, 8), "PARRY" if par else ("DODGE" if inc.unblock else ("HEAVY" if inc.heavy else "BLOCK")), 21, col, HORIZONTAL_ALIGNMENT_CENTER)
	if sim.mate_threat(me): var mk := clampf(float(o.mt) / FightSim.MATE_HIT, 0, 1); draw_arc(c + Vector2(0, R * 2.2), 30, -PI / 2, -PI / 2 + TAU * mk, 30, Ui.BLOOD, 7, true); _txt(c + Vector2(0, R * 2.2 + 62), "PARTNER: DODGE", 24, Ui.BLOOD.lightened(.2), HORIZONTAL_ALIGNMENT_CENTER); pulse["dodge"] = maxf(pulse.get("dodge", 0.0), .05)
	if q.st == FightSim.St.HELD: var k := 1.0 - float(q.t) / FightSim.COUNTER_WINDOW; draw_arc(c, R * .55, -PI / 2, -PI / 2 + TAU * k, 30, Ui.AMBER, 8, true); _txt(c + Vector2(0, 8), "BREAK", 30, Ui.AMBER, HORIZONTAL_ALIGNMENT_CENTER); pulse["break"] = .16
	elif o.st in [FightSim.St.BROKEN, FightSim.St.STUN, FightSim.St.DOWN] and o.dur > 40: _txt(c + Vector2(0, 8), "OPEN", 28, Ui.AMBER, HORIZONTAL_ALIGNMENT_CENTER)

func _draw_calls() -> void:
	for n in nums: if cam and not cam.is_position_behind(n.p): _txt(cam.unproject_position(n.p) + Vector2(n.x, -70 * n.a), n.t, int(n.s * (1.0 + .6 * exp(-n.a * 16))), Color(n.c, clampf((.8 - n.a) * 4, 0, 1)), HORIZONTAL_ALIGNMENT_CENTER, Ui.display, 200)
	for i in calls.size():
		var c: Dictionary = calls[i]; var k: float = c.a; var a := minf(k * 9, 1) * clampf((1.1 - k) * 3, 0, 1); var s := int((64 if c.b else 40) * (1.0 + .5 * exp(-k * 14))); _txt(Vector2(size.x * .5, size.y * (.27 if task.is_empty() else .40) + i * 46), c.t, s, Color(c.c, a), HORIZONTAL_ALIGNMENT_CENTER, Ui.display, 1200)
	if not task.is_empty():
		var tw := minf(size.x * .5, 760.0); var x := size.x * .5 - tw * .5; var y := ins.y + 104; draw_style_box(Ui.box(Color(Ui.INK, .86), Color(Ui.AMBER, .6), 2, 6), Rect2(x, y, tw, 104)); draw_multiline_string(Ui.body, Vector2(x + 20, y + 32), task.t, HORIZONTAL_ALIGNMENT_LEFT, tw - 40, 25, 2, Ui.BONE)
		_txt(Vector2(x + 20, y + 92), "%s  %d of %d" % [task.d, task.n, task.of], 21, Ui.AMBER); _txt(Vector2(x + tw - 20, y + 92), "Drill %d of %d" % [task.i, task.all], 20, Ui.DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	elif hint_t > 0 and hint != "":
		var a := clampf(hint_t * 2, 0, 1); var f := Ui.body; var w := f.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x + 44; var y := size.y - ins.w - 46; draw_style_box(Ui.box(Color(Ui.INK, .82 * a), Color(Ui.AMBER, .5 * a), 2, 6), Rect2(size.x * .47 - w * .5, y - 32, w, 48)); draw_string(f, Vector2(size.x * .47 - w * .5 + 22, y), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color(Ui.BONE, a))

func _draw_controls() -> void:
	var so := stick_o if stick_id >= 0 else Vector2(ins.x + 150 if not Game.cfg.get("lefty", false) else size.x - ins.z - 150, size.y - ins.w - 140); var al := .55 if stick_id >= 0 else .28
	draw_circle(so, 78, Color(0, 0, 0, .32)); draw_arc(so, 78, 0, TAU, 48, Color(Ui.BONE, al), 3, true); draw_circle(so + stick * 78, 32, Color(Ui.BONE, al + .15))
	var q := sim.f[me]
	for k in BTN:
		if k == "call" and face == null: continue
		var p := _bpos(k); var r: float = BTN[k][1] * float(Game.cfg.get("hud", 1.0)); var on: bool = pulse.get(k, 0.0) > 0; var col := Ui.BONE; var ready := true
		match k:
			"heavy": col = Ui.AMBER
			"frenzy": col = Ui.BLOOD; ready = q.gauge >= 100
			"lock": ready = q.want_lock
			"call": col = Ui.LEAF; ready = sim.can_call(me)
		draw_circle(p, r, Color(Ui.INK, .62) if not on else Color(col, .85)); draw_arc(p, r, 0, TAU, 48, Color(col, .85 if ready else .3), 3, true)
		if k == "frenzy":
			draw_arc(p, r - 5, -PI / 2, -PI / 2 + TAU * q.gauge / 100.0, 48, col, 8, true); if ready: draw_circle(p, r - 9, Color(col, .35 + .3 * sin(clock * 9)))
		if k == "call":
			draw_texture_rect(face, Rect2(p - Vector2.ONE * r * .74, Vector2.ONE * r * 1.48), false, Color.WHITE if ready else Color(.42, .40, .38)); draw_arc(p, r - 4, -PI / 2, -PI / 2 + TAU * q.horn / 100.0, 40, col, 6, true); if q.horn >= 100: draw_arc(p, r + 6 + 3 * sin(clock * 8), 0, TAU, 40, Color(col, .7), 3, true)
			_txt(p + Vector2(0, r * .98), call_name if q.horn >= 100 else "%d" % int(q.horn), 17, Color(Ui.BONE, .95), HORIZONTAL_ALIGNMENT_CENTER); continue
		_glyph(k, p + Vector2(0, -8 if k != "lock" else 0), r * .40, Ui.INK if on else Color(col, 1.0 if ready else .5)); if k != "lock": _txt(p + Vector2(0, r * .66), BTN[k][2], 17, Color(col if k != "frenzy" else Ui.BONE, .95 if ready else .7), HORIZONTAL_ALIGNMENT_CENTER)

func _glyph(k: String, c: Vector2, s: float, col: Color) -> void:
	match k:
		"light": draw_arc(c + Vector2(-s * .3, s * .3), s * 1.1, -PI * .62, PI * .08, 16, col, 5, true)
		"heavy": for i in 2: draw_arc(c + Vector2(-s * .35, s * .35), s * (.75 + i * .55), -PI * .62, PI * .08, 16, col, 6, true)
		"break": draw_line(c + Vector2(-s, -s * .7), c + Vector2(-s * .15, s * .1), col, 5, true); draw_line(c + Vector2(s, -s * .7), c + Vector2(s * .15, s * .1), col, 5, true); draw_line(c + Vector2(-s * .15, s * .1), c + Vector2(-s * .5, s * .8), col, 5, true); draw_line(c + Vector2(s * .15, s * .1), c + Vector2(s * .5, s * .8), col, 5, true)
		"dodge": for i in 2: draw_polyline(PackedVector2Array([c + Vector2(-s * .7 + i * s * .7, -s * .7), c + Vector2(i * s * .7, 0), c + Vector2(-s * .7 + i * s * .7, s * .7)]), col, 5, true)
		"frenzy": draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 1.1), c + Vector2(s * .7, s * .1), c + Vector2(s * .35, s * .8), c + Vector2(-s * .35, s * .8), c + Vector2(-s * .7, s * .1), c + Vector2(-s * .2, -s * .1)]), col)
		"lock": draw_arc(c, s * 1.1, 0, TAU, 20, col, 3, true); draw_line(c - Vector2(s * 1.6, 0), c + Vector2(s * 1.6, 0), col, 3); draw_line(c - Vector2(0, s * 1.6), c + Vector2(0, s * 1.6), col, 3)
