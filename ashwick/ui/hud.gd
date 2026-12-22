extends Control
## Combat HUD and multi-touch controls, drawn directly (one Control, no node churn).
var run: Run; var font: Font; var stick := -1; var so := Vector2.ZERO; var sp := Vector2.ZERO; var touches := {}; var btn := {}; var toasts: Array = []; var pause: Control; var gate := 0
func _ready() -> void: Kit.fill(self); font = Kit.bold; theme = Kit.theme(); mouse_filter = MOUSE_FILTER_IGNORE; resized.connect(_layout); _layout()
func _layout() -> void:
	var lh: bool = Game.setting("left", false); var z: float = Game.setting("btn", 1.0); var s := size; if s.x < 10: s = get_viewport_rect().size
	var a := Vector2(s.x - 140 * z, s.y - 135 * z); btn = {"atk": [a, 76 * z]}; var ring := {"dodge": [186.0, 172, 50], "s0": [152.0, 176, 50], "s1": [116.0, 178, 50], "s2": [81.0, 178, 50], "ult": [146.0, 298, 58], "lock": [113.0, 292, 34]}
	for k in ring: btn[k] = [a + Vector2(cos(deg_to_rad(ring[k][0])), -sin(deg_to_rad(ring[k][0]))) * ring[k][1] * z, ring[k][2] * z]
	if lh: for k in btn: btn[k][0].x = s.x - btn[k][0].x
	btn["pause"] = [Vector2(s.x - 46, 44), 30.0]
func toast(t: String, c: Color) -> void: toasts.push_front([t, c, 2.6]); if toasts.size() > 7: toasts.resize(7)
func _input(e: InputEvent) -> void:
	if run.paused or not is_visible_in_tree(): return
	if e is InputEventScreenTouch:
		var p: Vector2 = e.position
		if e.pressed:
			for k in btn: if p.distance_to(btn[k][0]) < btn[k][1] * 1.18: touches[e.index] = k; _press(k); return
			var left: bool = p.x < size.x * 0.5; if Game.setting("left", false): left = not left
			if left and stick < 0: stick = e.index; so = p; sp = p
		else:
			if touches.has(e.index): if touches[e.index] == "atk": run.hero.in_atk = false
			touches.erase(e.index); if e.index == stick: stick = -1; run.hero.in_move = Vector2.ZERO
	elif e is InputEventScreenDrag and e.index == stick:
		sp = e.position; var v := sp - so; if v.length() > 95: so = sp - v.normalized() * 95
		run.hero.in_move = ((sp - so) / 80.0).limit_length(1) if (sp - so).length() > 9 else Vector2.ZERO
func _press(k: String) -> void:
	var h := run.hero
	match k:
		"atk": h.in_atk = true; if run.act_node.is_empty(): h.queued = true
		"dodge": h.dodge()
		"s0": h.skill(0)
		"s1": h.skill(1)
		"s2": h.skill(2)
		"ult": h.skill(3)
		"lock":
			if h.lock: h.lock = null
			else: for f in run.foes: if not h.lock or f.boss: h.lock = f
		"pause": show_pause()
func show_pause() -> void:
	if pause or run.over: return
	run.paused = true; pause = ColorRect.new(); pause.color = Color(0, 0, 0, 0.72); add_child(pause); Kit.fill(pause); pause.mouse_filter = MOUSE_FILTER_STOP; var c := CenterContainer.new(); pause.add_child(c); Kit.fill(c)
	c.add_child(Kit.col([Kit.label("Paused", 44, Kit.GOLD, true), Kit.button("Resume", _resume, 380, true), Kit.button("Abandon run (half of loot lost)", func(): _resume(); run.hero.dead = true; run._end({"win": false, "dead": true}), 380)], 16))
func _resume() -> void: if pause: pause.queue_free(); pause = null; run.paused = false
func _notification(w: int) -> void: if w == NOTIFICATION_APPLICATION_PAUSED or w == NOTIFICATION_WM_GO_BACK_REQUEST: show_pause()
func _process(d: float) -> void:
	for t in toasts: t[2] -= d
	toasts = toasts.filter(func(t): return t[2] > 0)
	if OS.has_feature("pc") and not run.auto: # keyboard fallback for desktop testing
		var v := Vector2(int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)), int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))); if v != Vector2.ZERO or stick < 0: run.hero.in_move = v.limit_length(1)
	queue_redraw()
func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_echo(): return
	var k: String = {KEY_J: "atk", KEY_K: "dodge", KEY_1: "s0", KEY_2: "s1", KEY_3: "s2", KEY_U: "ult", KEY_L: "lock", KEY_ESCAPE: "pause"}.get(e.physical_keycode, ""); if k == "": return
	if e.pressed: _press(k)
	elif k == "atk": run.hero.in_atk = false
func _t(s: String, p: Vector2, sz := 22, c := Kit.TEXT, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void: draw_string_outline(font, p, s, al, w, sz, 5, Color(0, 0, 0, 0.75)); draw_string(font, p, s, al, w, sz, c)
func _bar(r: Rect2, v: float, c: Color, bg := Color(0, 0, 0, 0.6)) -> void: draw_rect(r.grow(2), Color(0, 0, 0, 0.7)); draw_rect(r, bg); draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0, 1), r.size.y)), c); draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0, 1), r.size.y * 0.35)), Color(1, 1, 1, 0.14))
func _draw() -> void:
	var h := run.hero; if h == null: return
	var s := size; var rc := Color(h.c.res.col); var hc := rc.lightened(0.2)
	if run.hud_hurt > 0 or h.hp < h.st.max_hp * 0.3: var a := maxf(run.hud_hurt * 0.4, 0.16 if h.hp < h.st.max_hp * 0.3 else 0.0); for i in 5: draw_rect(Rect2(Vector2.ZERO, s).grow(-i * 9.0), Color(0.7, 0.02, 0.03, a * (1 - i * 0.18)), false, 10)
	if run.flash > 0: draw_rect(Rect2(Vector2.ZERO, s), Color(1, 0.95, 0.85, run.flash * 0.9))
	if run.fader > 0: draw_rect(Rect2(Vector2.ZERO, s), Color(0.02, 0.02, 0.04, minf(1, run.fader * 1.3)))
	for n in run.fx.numbers: # pooled damage numbers
		var p: Vector3 = n.p + Vector3(0, n.t * 1.9, 0); if run.cam.is_position_behind(p): continue
		var q := run.cam.unproject_position(p); var z := int((30 if n.c else 20) * (1.35 - minf(0.35, n.t * 2))); draw_string_outline(font, q, n.v, HORIZONTAL_ALIGNMENT_CENTER, -1, z, 5, Color(0, 0, 0, 0.8 * (1 - n.t))); draw_string(font, q, n.v, HORIZONTAL_ALIGNMENT_CENTER, -1, z, Color(Kit.GOLD if n.c else n.col, 1.2 - n.t * 1.4))
	# vitals
	_bar(Rect2(26, 24, 330, 24), h.hp / h.st.max_hp, Color("b3202c")); if h.shield > 0: _bar(Rect2(26, 16, 330 * minf(1, h.shield / h.st.max_hp), 5), 1, Kit.MOON)
	_t("%d / %d" % [h.hp, h.st.max_hp], Vector2(34, 44), 19); _bar(Rect2(26, 56, 250, 14), h.res / h.st.res_cap, rc); _t("%s %d" % [h.c.res.name, h.res], Vector2(284, 71), 19, hc)
	var hd := Game.hero(); _bar(Rect2(26, 78, 250, 5), hd.xp / Game.xp_need(hd.level), Kit.GOLD); _t("Level %d" % hd.level, Vector2(284, 92), 17, Kit.DIM)
	# clear meter / timers
	var cx := s.x * 0.5
	if run.boss and not run.boss.dead:
		var b := run.boss; var w := 620.0; _t(b.d.name, Vector2(cx - w / 2, 40), 28, Kit.TEXT, HORIZONTAL_ALIGNMENT_CENTER, w); _bar(Rect2(cx - w / 2, 52, w, 18), b.hp / b.max_hp, Color(b.d.col).darkened(0.15))
		for m in [0.33, 0.66]: draw_rect(Rect2(cx - w / 2 + w * m - 1.5, 49, 3, 24), Kit.TEXT)
		_t(b.d.title, Vector2(cx - w / 2, 94), 18, Kit.DIM, HORIZONTAL_ALIGNMENT_CENTER, w)
	elif run.phase == Run.P.HORDE:
		var w := 460.0; _bar(Rect2(cx - w / 2, 30, w, 14), run.meter, Kit.GOLD); _t("%d slain" % run.kills if run.mode != "siege" else "Dawn in %d" % maxi(0, int(run.timer)), Vector2(cx - w / 2, 72), 25, Kit.TEXT, HORIZONTAL_ALIGNMENT_CENTER, w)
		if run.mode == "siege": _bar(Rect2(cx - w / 2, 84, w, 10), run.wall / 100.0, Color("8a6a42")); _t("The wall", Vector2(cx - w / 2, 114), 18, Kit.DIM, HORIZONTAL_ALIGNMENT_CENTER, w)
	elif run.phase == Run.P.LOOT and run.mode == "forest": var tm := int(maxf(0, run.timer)); _t("%d:%02d" % [tm / 60, tm % 60], Vector2(cx - 200, 56), 44, Kit.TEXT if tm > 30 else Color("ff5a4a"), HORIZONTAL_ALIGNMENT_CENTER, 400); _t("until it comes. Loot, or ring the shrine bell.", Vector2(cx - 300, 84), 20, Kit.DIM, HORIZONTAL_ALIGNMENT_CENTER, 600)
	if run.streak > 14: _t("%d" % run.streak, Vector2(cx - 100, s.y * 0.24), 34 + mini(run.streak / 8, 24), Color(Kit.GOLD, minf(1, run.streak_t)), HORIZONTAL_ALIGNMENT_CENTER, 200)
	if run.msg_t > 0: _t(run.msg, Vector2(0, s.y * 0.34), 50, Color(Kit.TEXT, minf(1, run.msg_t)), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	for i in toasts.size(): _t(toasts[i][0], Vector2(28, 330 + i * 27), 21, Color(toasts[i][1], minf(1, toasts[i][2])))
	_map(Vector2(s.x - 178, 116), 88)
	# controls
	if stick >= 0: draw_circle(so, 95, Color(1, 1, 1, 0.07)); draw_arc(so, 95, 0, TAU, 40, Color(1, 1, 1, 0.25), 2, true); draw_circle(sp, 40, Color(1, 1, 1, 0.28))
	else: var o := Vector2(170 if not Game.setting("left", false) else s.x - 170, s.y - 160); draw_arc(o, 85, 0, TAU, 40, Color(1, 1, 1, 0.14), 2, true); draw_circle(o, 34, Color(1, 1, 1, 0.1))
	for k in btn:
		var c: Vector2 = btn[k][0]; var r: float = btn[k][1]; var on := true; var fr := 0.0; var ic: String = k; var col := Kit.TEXT
		match k:
			"atk": ic = "attack" if run.act_node.is_empty() else "hand"; fr = run.act_t / run.need() if not run.act_node.is_empty() else 0.0
			"dodge": on = h.dodge_cd <= 0
			"s0", "s1", "s2": var i := int(k[1]); var sk: Dictionary = Db.t.skills[h.c.skills[i]]; ic = sk.kind; on = h.cds[i] <= 0 and h.res >= sk.cost; col = Color(sk.col)
			"ult": var sk: Dictionary = Db.t.skills[h.c.ult]; ic = sk.kind; on = h.ult >= 100; fr = h.ult / 100.0; col = Color(sk.col)
			"lock": if h.mech == "": pass
		if k == "lock": on = h.lock != null; if run.foes.is_empty(): continue
		draw_circle(c, r, Color(0.05, 0.055, 0.075, 0.62 if on else 0.42)); draw_arc(c, r, 0, TAU, 44, Color(col, 0.75 if on else 0.22), 2.5, true)
		if fr > 0: draw_arc(c, r - 4, -PI / 2, -PI / 2 + TAU * minf(fr, 1), 44, Color(col if fr < 1 else Kit.GOLD, 0.95), 6, true)
		if k == "pause": draw_rect(Rect2(c + Vector2(-9, -10), Vector2(6, 20)), Kit.TEXT); draw_rect(Rect2(c + Vector2(3, -10), Vector2(6, 20)), Kit.TEXT); continue
		Kit.icon(self, ic, c, r * 0.82, Color(col, 1.0 if on else 0.3))
		if k in ["s0", "s1", "s2"]: var i := int(k[1]); if h.cds[i] > 0: _t("%d" % ceili(h.cds[i]), c + Vector2(-r, 11), 32, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r * 2)
	if not run.act_node.is_empty(): var k: String = run.act_node.k; var nm: String = {"cage": "Hold to free them", "cabin": "Hold to open the cage", "bell": "Hold to ring the bell", "home": "Hold to walk home", "chest": "Hold to open", "relic": "Hold to take the relic"}.get(k, "Hold to gather"); var c: Vector2 = btn.atk[0]; _t(nm, Vector2(c.x - 420, c.y - btn.atk[1] - 172) if not Game.setting("left", false) else Vector2(c.x - 100, c.y - btn.atk[1] - 172), 24, Kit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT if not Game.setting("left", false) else HORIZONTAL_ALIGNMENT_LEFT, 540)
func _map(c: Vector2, r: float) -> void:
	draw_circle(c, r, Color(0.03, 0.035, 0.05, 0.62)); draw_arc(c, r, 0, TAU, 48, Color(Kit.TEXT, 0.35), 2, true); var h := run.hero; var sc := r / (62.0 if run.phase == Run.P.LOOT else 34.0)
	var to := func(p: Vector3) -> Vector2: return Vector2(p.x - h.pos.x, p.z - h.pos.z) * sc
	if run.phase == Run.P.HORDE: for i in range(0, run.crowd.n, 2): if run.crowd.st[i] == 1: var q := Vector2(run.crowd.px[i] - h.pos.x, run.crowd.pz[i] - h.pos.z) * sc; if q.length() < r - 3: draw_rect(Rect2(c + q, Vector2(2.5, 2.5)), Color(0.8, 0.2, 0.18, 0.8))
	if run.phase == Run.P.LOOT:
		for n in run.forest.nodes: if not n.done: var q: Vector2 = to.call(n.p); var sv: bool = n.k in ["cage", "cabin"]; var big: bool = sv or n.k in ["relic", "chest"]; if q.length() < r - 4 or sv: q = q.limit_length(r - 5); draw_circle(c + q, 5.0 if big else 3.0, Color("7fe0a0") if sv else (Color("9fc8ff") if n.k == "relic" else (Kit.GOLD if n.k == "chest" else Color(0.8, 0.75, 0.6, 0.8))))
		var bq: Vector2 = to.call(run.forest.bell); bq = bq.limit_length(r - 5); draw_circle(c + bq, 6, Color("ff7a5a"))
	for f in run.foes: var q: Vector2 = to.call(f.pos); draw_circle(c + q.limit_length(r - 4), 5, Color("ff8a2a"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(sin(h.yaw), cos(h.yaw)) * 9, c + Vector2(sin(h.yaw + 2.5), cos(h.yaw + 2.5)) * 7, c + Vector2(sin(h.yaw - 2.5), cos(h.yaw - 2.5)) * 7]), Color.WHITE)
