extends Control
## Combat HUD and multi-touch controls, drawn directly (one Control, no node churn).
var run: Run; var font: Font; var stick := -1; var so := Vector2.ZERO; var sp := Vector2.ZERO; var touches := {}; var btn := {}; var toasts: Array = []; var pause: Control; var gate := 0; var red: TextureRect; var ins := 0.0; var hp_l := 1.0; var boss_l := 1.0; var hint := ""; var hint_t := 0.0; var moved := 0.0; var hot := {}
func _ready() -> void: Kit.fill(self); font = Kit.bold; theme = Kit.theme(); mouse_filter = MOUSE_FILTER_IGNORE; ins = Kit.inset(); offset_left = ins; offset_right = -ins; var vg := Kit.vignette(0.6); vg.show_behind_parent = true; add_child(vg); vg.offset_left = -ins; vg.offset_right = ins; red = Kit.vignette(1.0); red.texture.gradient.set_offset(1, 0.7); red.texture.gradient.set_color(2, Color(0.75, 0.02, 0.03, 0.8)); red.texture.gradient.set_color(1, Color(0.75, 0.02, 0.03, 0)); red.texture.gradient.set_color(0, Color(0.75, 0.02, 0.03, 0)); red.show_behind_parent = true; red.visible = false; add_child(red); red.offset_left = -ins; red.offset_right = ins; resized.connect(_layout); _layout()
func _layout() -> void:
	var lh: bool = Game.setting("left", false); var z: float = Game.setting("btn", 1.0); var s := size; if s.x < 10: s = get_viewport_rect().size
	var a := Vector2(s.x - 140 * z, s.y - 135 * z); btn = {"atk": [a, 76 * z]}; var ring := {"dodge": [190.0, 178, 48], "s0": [155.0, 182, 52], "s1": [120.0, 182, 52], "s2": [85.0, 182, 52], "ult": [138.0, 298, 60], "lock": [108.0, 290, 34], "ride": [168.0, 292, 38]}
	for k in ring: btn[k] = [a + Vector2(cos(deg_to_rad(ring[k][0])), -sin(deg_to_rad(ring[k][0]))) * ring[k][1] * z, ring[k][2] * z]
	if lh: for k in btn: btn[k][0].x = s.x - btn[k][0].x
	btn["pause"] = [Vector2(s.x - 46, 44), 30.0]
func toast(t: String, c: Color) -> void: ## small finds add up on one line instead of piling up
	var p := t.split(" ", true, 1); if t.begins_with("+") and p.size() == 2 and p[0].substr(1).is_valid_int(): for q in toasts: if q[0].begins_with("+") and q[0].ends_with(" " + p[1]): q[0] = "+%d %s" % [int(q[0].substr(1)) + int(p[0].substr(1)), p[1]]; q[2] = 2.2; return
	toasts.push_front([t, c, 2.4]); if toasts.size() > 3: toasts.resize(3)
func _input(e: InputEvent) -> void:
	if run.paused and e is InputEventScreenTouch and not e.pressed: # let go of the stick while a menu is up
		if touches.get(e.index, "") == "atk": run.hero.in_atk = false
		touches.erase(e.index); if e.index == stick: stick = -1; run.hero.in_move = Vector2.ZERO
	if run.paused or not is_visible_in_tree(): return
	if e is InputEventScreenTouch:
		var p: Vector2 = e.position - position
		if e.pressed:
			for k in btn: if (k != "ride" or run.co.can_ride()) and p.distance_to(btn[k][0]) < btn[k][1] * 1.18: touches[e.index] = k; _press(k); return
			var left: bool = p.x < size.x * 0.5; if Game.setting("left", false): left = not left
			if left and stick < 0: stick = e.index; so = p; sp = p
		else:
			if touches.has(e.index): if touches[e.index] == "atk": run.hero.in_atk = false
			touches.erase(e.index); if e.index == stick: stick = -1; run.hero.in_move = Vector2.ZERO
	elif e is InputEventScreenDrag and e.index == stick:
		sp = e.position - position; var v := sp - so; if v.length() > 95: so = sp - v.normalized() * 95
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
		"ride": run.co.ride()
func offer(cs: Array) -> void: ## omen choice. Ignores taps for a moment so mashing Attack cannot pick for you
	if pause: pause.queue_free()
	var o := ColorRect.new(); pause = o; o.color = Color(0.01, 0.01, 0.03, 0.78); add_child(o); Kit.fill(o); o.offset_left = -ins; o.offset_right = ins; o.mouse_filter = MOUSE_FILTER_STOP; run.hero.in_atk = false; Sfx.play("omen", -4)
	var c := CenterContainer.new(); o.add_child(c); Kit.fill(c); var row := Kit.row([], 22); var born := Time.get_ticks_msec(); var foot := Kit.row([], 14); foot.alignment = BoxContainer.ALIGNMENT_CENTER
	var held := run.omens.picked; c.add_child(Kit.col([_mid(Kit.label("An omen", 46, Kit.GOLD, true)), _mid(Kit.label("Take one. It walks with you until the road ends.", 22, Kit.DIM)), row, foot], 14))
	for i in cs.size():
		var k: Dictionary = cs[i]; var col := Color(k.col); var b := Button.new(); b.custom_minimum_size = Vector2(390, 372); b.mouse_filter = MOUSE_FILTER_STOP; for st in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(st, Kit.lit(Color("191b23").lerp(col, 0.07 if st == "normal" else 0.16), col.darkened(0.25), 2))
		var ic := Control.new(); ic.custom_minimum_size = Vector2(0, 104); ic.draw.connect(func(): Kit.sigil(ic, k.name, Vector2(ic.size.x / 2, 54), 44, col))
		var pips := "new" if k.rank == 0 else "rank %d of %d" % [k.rank + 1, k.max]; var d := Kit.wrap(k.desc, 23); d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var v := Kit.col([ic, _mid(Kit.label(k.name, 31, col.lightened(0.35), true)), _mid(Kit.label("%s, %s" % [k.kind, pips] if k.max > 1 else k.kind, 19, Kit.DIM)), d], 6); b.add_child(v); Kit.fill(v); v.offset_left = 20; v.offset_right = -20; v.offset_top = 12
		for q in v.find_children("*", "Control", true, false): q.mouse_filter = MOUSE_FILTER_IGNORE
		v.mouse_filter = MOUSE_FILTER_IGNORE; b.pressed.connect(func(): if Time.get_ticks_msec() - born > 350: o.queue_free(); pause = null; run.omens.take(k); run.paused = false); row.add_child(b)
		b.modulate.a = 0; b.create_tween().tween_property(b, "modulate:a", 1.0, 0.2).set_delay(0.06 * i)
	if run.omens.rerolls > 0: foot.add_child(Kit.button("Ask again (%d left)" % run.omens.rerolls, func(): if Time.get_ticks_msec() - born > 350: run.omens.rerolls -= 1; o.queue_free(); pause = null; offer(run.omens.roll()), 260))
	if held.size() > 0: foot.add_child(Kit.label("Walking with you: " + ", ".join(held), 19, Kit.DIM))
func choice(title: String, text: String, opts: Array, cb: Callable) -> void: ## two ways on
	if pause: pause.queue_free()
	var o := ColorRect.new(); pause = o; o.color = Color(0.01, 0.01, 0.03, 0.78); add_child(o); Kit.fill(o); o.offset_left = -ins; o.offset_right = ins; o.mouse_filter = MOUSE_FILTER_STOP; run.hero.in_atk = false; Sfx.play("omen", -4)
	var c := CenterContainer.new(); o.add_child(c); Kit.fill(c); var row := Kit.row([], 22); row.alignment = BoxContainer.ALIGNMENT_CENTER; var born := Time.get_ticks_msec(); var w := Kit.wrap(text, 25); w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; w.custom_minimum_size.x = 980; c.add_child(Kit.col([_mid(Kit.label(title, 46, Kit.GOLD, true)), w, row], 18))
	for i in opts.size():
		var col: Color = [Kit.GOLD, Kit.MOON][i % 2]; var b := Button.new(); b.custom_minimum_size = Vector2(480, 225); for st in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(st, Kit.lit(Color("191b23").lerp(col, 0.07 if st == "normal" else 0.16), col.darkened(0.25), 2))
		var d := Kit.wrap(opts[i][2], 22); d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; var v := Kit.col([_mid(Kit.label(opts[i][0], 32, col.lightened(0.3), true)), _mid(Kit.label(opts[i][1], 23, Kit.TEXT, true)), d], 10); b.add_child(v); Kit.fill(v); v.offset_left = 24; v.offset_right = -24; v.offset_top = 22
		for q in v.find_children("*", "Control", true, false): q.mouse_filter = MOUSE_FILTER_IGNORE
		v.mouse_filter = MOUSE_FILTER_IGNORE; b.pressed.connect(func(): if Time.get_ticks_msec() - born > 450: o.queue_free(); pause = null; cb.call(i)); row.add_child(b)
func _mid(l: Label) -> Label: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.size_flags_horizontal = SIZE_EXPAND_FILL; return l
func show_pause() -> void:
	if pause or run.over: return
	run.paused = true; pause = ColorRect.new(); pause.color = Color(0, 0, 0, 0.72); add_child(pause); Kit.fill(pause); pause.mouse_filter = MOUSE_FILTER_STOP; var c := CenterContainer.new(); pause.add_child(c); Kit.fill(c)
	var kl := Kit.col([], 10); for i in 4: var s: String = Game.pool()[run.hero.craft.kit[i] - 1]; var sk: Dictionary = Db.t.skills[s]; var fm := _form_of(i); var im := Kit.pic("sk_" + s, 66); im.size_flags_vertical = Control.SIZE_SHRINK_CENTER; var tx := Kit.col([Kit.label(sk.name, 23, Kit.TEXT, true), Kit.wrap(sk.desc if fm.is_empty() else "%s: %s" % [fm.name, fm.desc], 19, Kit.DIM if fm.is_empty() else Color("ffd88a"))], 0); tx.custom_minimum_size.x = 430; kl.add_child(Kit.row([im, tx], 14))
	var T: Dictionary = Db.t.trees[Game.s.cls]; var sr := Kit.row([], 10)
	for i in 3:
		if Game.rank("t%d_0" % i) < 1: continue
		var on: bool = int(Game.hero().get("stance", -1)) == i; var sb := Kit.button(T["t%d_0" % i].school, func(): Game.hero().stance = i; run.hero.craft.build(); run.hero.combo = 0; run.hero.chain = 0; pause.queue_free(); pause = null; show_pause(), 0, on); sb.custom_minimum_size.y = 52; sb.add_theme_font_size_override("font_size", 19); sb.size_flags_horizontal = SIZE_EXPAND_FILL; sr.add_child(sb)
	if sr.get_child_count() > 0: kl.add_child(Kit.label("How you stand", 22, Kit.GOLD, true)); kl.add_child(sr)
	var two := Kit.row([kl], 50); c.add_child(two); two.add_child(Kit.col([Kit.label("Paused", 44, Kit.GOLD, true), Kit.button("Resume", _resume, 380, true), Kit.button("Abandon run (half of loot lost)", func(): _resume(); run.hero.dead = true; run._end({"win": false, "dead": true}), 380) if run.sg == null else (Kit.button("Give up the wall, hold the square", func(): _resume(); run.sg.breach(false), 380) if run.sg.stage == 0 else Kit.label("There is nowhere left to fall back to", 22, Color("ff8a6a")))], 16))
func _form_of(i: int) -> Dictionary: var k: String = run.hero.craft.form[run.hero.craft.kit[i] - 1]; return Db.t.trees[Game.s.cls].get(k, {}) if k != "" else {}
func _resume() -> void: if pause: pause.queue_free(); pause = null; run.paused = false
func _notification(w: int) -> void: if w == NOTIFICATION_APPLICATION_PAUSED or w == NOTIFICATION_WM_GO_BACK_REQUEST: show_pause()
func _process(d: float) -> void:
	for t in toasts: t[2] -= d
	toasts = toasts.filter(func(t): return t[2] > 0)
	if OS.has_feature("pc") and not run.auto: # keyboard fallback for desktop testing
		var v := Vector2(int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)), int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))); if v != Vector2.ZERO or stick < 0: run.hero.in_move = v.limit_length(1)
	hp_l = move_toward(maxf(hp_l, run.hero.hp / run.hero.st.max_hp), run.hero.hp / run.hero.st.max_hp, d * 0.35); if run.boss: boss_l = move_toward(maxf(boss_l, run.boss.hp / run.boss.max_hp), run.boss.hp / run.boss.max_hp, d * 0.12)
	for k in hot: hot[k] = maxf(0, hot[k] - d * 3)
	_hints(d); queue_redraw()
func _hints(d: float) -> void: ## one short tip at a time, each shown once per save
	if run.auto or run.paused: return
	var h := run.hero; var seen: Dictionary = Game.s.settings.get_or_add("hints", {}); if h.in_move != Vector2.ZERO: moved += d
	if hint != "":
		hint_t -= d; if (hint == "move" and moved > 1.2) or (hint == "atk" and run.kills > 12) or (hint == "ult" and h.ult < 100): hint_t = minf(hint_t, 0.4)
		if hint_t <= 0: seen[hint] = true; hint = ""
		return
	for k in TIPS:
		if seen.has(k): continue
		var ok: bool = {"den": run.phase == Run.P.LOOT and run.timer < 140 and run.forest.nodes.any(func(n): return n.k == "den" and not n.done), "ride": run.co.can_ride() and run.time > 12, "mate": not run.co.ma.is_empty() and run.co.ma.down > 0, "move": true, "atk": run.phase == Run.P.HORDE, "heavy": run.kills > 45, "charge": run.phase == Run.P.HORDE and run.kills > 130, "skill": run.kills > 90, "ult": h.ult >= 100, "dodge": h.hp < h.st.max_hp * 0.75, "loot": run.phase == Run.P.LOOT, "wall": run.sg != null and run.time > 4, "hollow": run.phase == Run.P.LOOT and run.timer < 165 and not run.dv.inside(), "deep": run.dv.inside(), "trouble": run.phase == Run.P.LOOT and run.timer < 150 and not run.ev.busy(), "perfect": run.phase == Run.P.BOSS and run.time > 20, "boss": run.phase == Run.P.BOSS}[k]
		if ok: hint = k; hint_t = 7.0; return
const TIPS := {"den": "Green paw marks are a den. Wear the beast down and it can be tamed", "ride": "The saddle button lets you ride your beast", "mate": "If a companion goes down, stand beside them to lift them up", "wall": "Most of them want the wall, not you. A red arrow shows where it is being torn down", "hollow": "Violet on the map is a hollow tree. Better loot inside, but the clock keeps running", "deep": "Leave any time by the way you came in", "trouble": "Orange on the map is trouble. It pays well", "perfect": "Dodge just as a blow lands: time slows and you hit harder", "charge": "Tap 2, 3 or 4 times, then hold: each ends in a different heavy", "move": "Drag anywhere on this side to move", "atk": "Tap Attack. Keep tapping for a combo", "heavy": "Hold Attack for a heavy blow", "skill": "Skills spend the coloured bar. Kills refill it", "ult": "Your Ultimate is ready", "dodge": "Dodge slips through anything", "loot": "Dots on the map are loot. Green means someone is alive out there", "boss": "Red ground is about to hurt. Move or dodge"}
func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_echo(): return
	var k: String = {KEY_J: "atk", KEY_K: "dodge", KEY_1: "s0", KEY_2: "s1", KEY_3: "s2", KEY_U: "ult", KEY_L: "lock", KEY_ESCAPE: "pause"}.get(e.physical_keycode, ""); if k == "": return
	if e.pressed: _press(k)
	elif k == "atk": run.hero.in_atk = false
func _t(s: String, p: Vector2, sz := 22, c := Kit.TEXT, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void: draw_string_outline(font, p, s, al, w, sz, 5, Color(0, 0, 0, 0.75 * c.a * c.a)); draw_string(font, p, s, al, w, sz, c)
var _say := ""; var _frame := Kit.plate("bar", 0, 7)
func _prompt(k: String) -> String:
	var t: String = {"cage": "Hold to free them", "cabin": "Hold to open the cage", "bell": "Hold to ring the bell", "home": "Hold to walk home", "chest": "Hold to open", "relic": "Hold to take the relic"}.get(k, Db.t.nodes.get(k, {}).get("prompt", "Hold to gather"))
	if k == "vault" and not run.co.has("vault"): t = "Sealed. Bring a smith or a crafter"
	if k == "den" and TownSim.t().beasts.size() >= Company.room(): t = "A den. You have no room for another beast"
	return t if k != "hollow" else "%s. %s" % [Delve.smell(run.act_node.get("in", "")) if not run.co.has("scout") else {"lair": "%s says it is a lair" % run.co.ma.name, "place": "%s says it is quiet" % run.co.ma.name, "portal": "%s says it goes somewhere else" % run.co.ma.name}.get(run.act_node.get("in", ""), ""), t]
func _bar(r: Rect2, v: float, c: Color, bg := Color(0, 0, 0, 0.6), lag := 0.0) -> void:
	if r.size.y >= 12: draw_style_box(_frame, r.grow(4))
	else: draw_rect(r.grow(2), Color("6a5836", 0.9)); draw_rect(r.grow(1), Color(0.02, 0.02, 0.03, 0.9))
	draw_rect(r, bg); if lag > v: draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(lag, 0, 1), r.size.y)), Color(0.95, 0.85, 0.65, 0.55))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0, 1), r.size.y)), c); draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0, 1), r.size.y * 0.35)), Color(1, 1, 1, 0.14))
func _draw() -> void:
	var h := run.hero; if h == null or Game.s.cls == "": return
	var s := size; var rc := Color(h.c.res.col); var hc := rc.lightened(0.2)
	var low: bool = h.hp < h.st.max_hp * 0.3; red.modulate.a = maxf(minf(1, run.hud_hurt) * 0.75, 0.45 + 0.2 * sin(run.time * 5) if low else 0.0); red.visible = red.modulate.a > 0.01
	if run.flash > 0: draw_rect(Rect2(Vector2(-ins, 0), s + Vector2(ins * 2, 0)), Color(1, 0.95, 0.85, run.flash * 0.9))
	if run.fader > 0: draw_rect(Rect2(Vector2(-ins, 0), s + Vector2(ins * 2, 0)), Color(0.02, 0.02, 0.04, minf(1, run.fader * 1.3)))
	for n in run.fx.numbers: # pooled damage numbers
		var p: Vector3 = n.p + Vector3(0, n.t * 1.9, 0); if run.cam.is_position_behind(p): continue
		var q := run.cam.unproject_position(p) - position; var z := int((30 if n.c else 20) * (1.35 - minf(0.35, n.t * 2))); draw_string_outline(font, q, n.v, HORIZONTAL_ALIGNMENT_CENTER, -1, z, 5, Color(0, 0, 0, 0.8 * pow(clampf(1.2 - n.t * 1.4, 0, 1), 2))); draw_string(font, q, n.v, HORIZONTAL_ALIGNMENT_CENTER, -1, z, Color(Kit.GOLD if n.c else n.col, 1.2 - n.t * 1.4))
	# vitals
	var hd := Game.hero(); var pc := Vector2(66, 66); var X := 128.0; draw_circle(pc, 48, Color(0.02, 0.02, 0.03, 0.7)); draw_texture_rect(Kit.tex("medal"), Rect2(pc - Vector2.ONE * 52, Vector2.ONE * 104), false); draw_texture_rect(Kit.tex("h_" + h.c.model), Rect2(pc - Vector2.ONE * 37, Vector2.ONE * 74), false); draw_arc(pc, 46, -PI / 2, -PI / 2 + TAU * clampf(hd.xp / Game.xp_need(hd.level), 0, 1), 40, Kit.GOLD, 4, true)
	draw_circle(pc + Vector2(36, 36), 17, Color("14151b")); draw_arc(pc + Vector2(36, 36), 17, 0, TAU, 24, Color("c0a068"), 2.5, true); _t("%d" % hd.level, pc + Vector2(20, 43), 20, Kit.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 32)
	_bar(Rect2(X, 26, 300, 26), h.hp / h.st.max_hp, Color("b3202c"), Color(0, 0, 0, 0.6), hp_l); if h.shield > 0: _bar(Rect2(X, 17, 300 * minf(1, h.shield / h.st.max_hp), 5), 1, Kit.MOON)
	_t("%d" % h.hp, Vector2(X, 47), 20, Kit.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 300); _bar(Rect2(X, 60, 240, 11), h.res / h.st.res_cap, rc)
	var fx_ := 48.0; for a in [run.co.ma, run.co.ba]: # whoever walks with you: a ring of health, and words only when they need you
		if a.is_empty(): continue
		var dn: bool = a.down > 0; var fc := Vector2(fx_, 150); draw_texture_rect(Kit.tex("medal"), Rect2(fc - Vector2.ONE * 23, Vector2.ONE * 46), false); Kit.icon(self, "people" if a.k == "mate" else "ride", fc, 17, Color("ff7a6a") if dn else (Color("9fe8b8") if a.k == "mate" else Color("ffd8a0"))); var fv: float = a.hp / a.max if not dn else a.help / 2.0
		draw_arc(fc, 23, -PI / 2, -PI / 2 + TAU * clampf(fv, 0, 1), 32, Color("6ac08a") if fv > 0.35 and not dn else Color("ff7a5a"), 4, true); if dn: _t("%s is down  %d" % [a.name, ceili(a.down)], Vector2(28, 196 + (24 if a.k == "beast" else 0)), 19, Color("ff7a6a"))
		fx_ += 58
	# clear meter / timers
	var cx := s.x * 0.5
	if run.boss and not run.boss.dead:
		var b := run.boss; var w := 620.0; _t(b.d.name, Vector2(cx - w / 2, 40), 28, Kit.TEXT, HORIZONTAL_ALIGNMENT_CENTER, w); _bar(Rect2(cx - w / 2, 52, w, 18), b.hp / b.max_hp, Color(b.d.col).darkened(0.15), Color(0, 0, 0, 0.6), boss_l)
		for m in [0.33, 0.66]: draw_rect(Rect2(cx - w / 2 + w * m - 1.5, 49, 3, 24), Kit.TEXT)
		_t(b.d.title, Vector2(cx - w / 2, 94), 18, Kit.DIM, HORIZONTAL_ALIGNMENT_CENTER, w)
	elif run.grit and run.grit.hush: pass
	elif run.phase == Run.P.HORDE:
		var w := 460.0; _bar(Rect2(cx - w / 2, 30, w, 14), run.meter, Kit.GOLD); _t("%d" % run.kills if run.mode != "siege" else "Dawn in %d" % maxi(0, int(run.timer)), Vector2(cx - w / 2, 68), 22, Kit.TEXT, HORIZONTAL_ALIGNMENT_CENTER, w)
		if run.mode == "siege": _bar(Rect2(cx - w / 2, 86, w, 14), run.wall / 100.0, Color("8a6a42") if run.wall > 35 else Color("c8402a")); _t("The wall" if run.sg.stage == 0 else "The square. Lose it and Ashwick is gone", Vector2(cx - w / 2, 123), 20, Color("cdc6b4") if run.sg.stage == 0 else Color("ffb8a4"), HORIZONTAL_ALIGNMENT_CENTER, w)
	elif run.dv.chief and not run.dv.chief.dead: # a mini boss, with the clock still running over its head
		var b: Foe = run.dv.chief; var w := 460.0; var tm := int(maxf(0, run.timer)); _t(b.d.name, Vector2(cx - w / 2, 36), 26, Kit.TEXT, HORIZONTAL_ALIGNMENT_CENTER, w); _bar(Rect2(cx - w / 2, 48, w, 15), b.hp / b.max_hp, Color(b.d.col).darkened(0.15)); draw_rect(Rect2(cx - 1.5, 45, 3, 21), Kit.TEXT); _t("%d:%02d until it comes" % [tm / 60, tm % 60], Vector2(cx - w / 2, 92), 22, Kit.DIM if tm > 30 else Color("ff5a4a"), HORIZONTAL_ALIGNMENT_CENTER, w)
	elif run.phase == Run.P.LOOT and run.mode == "forest": var tm := int(maxf(0, run.timer)); _t("%d:%02d" % [tm / 60, tm % 60], Vector2(cx - 200, 56), 44, Kit.TEXT if tm > 30 else Color("ff5a4a"), HORIZONTAL_ALIGNMENT_CENTER, 400); _t(run.dv.status() if run.dv.inside() else "until it comes" if not run.ev.busy() else run.ev.status(), Vector2(cx - 300, 86), 21 if not run.ev.busy() else 27, Color("cdc6b4") if not run.ev.busy() else Kit.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 600)
	var sy := 176.0 if run.mode == "siege" or (run.boss and not run.boss.dead) else 128.0; if run.streak > 29: _t("%d" % run.streak, Vector2(cx - 100, sy), 30 + mini(run.streak / 10, 20), Color(Kit.GOLD, minf(1, run.streak_t) * 0.9), HORIZONTAL_ALIGNMENT_CENTER, 200)
	if h.trial > 0: var w := 420.0; _t("%.1f" % h.trial, Vector2(cx - w / 2, s.y * 0.44), 56, Color("bfe0ff"), HORIZONTAL_ALIGNMENT_CENTER, w); _bar(Rect2(cx - w / 2, s.y * 0.46, w, 16), minf(1, h.trial_n / Hero.TRIAL_N), Kit.GOLD); _t("Fill it, or fall", Vector2(cx - w / 2, s.y * 0.46 + 46), 23, Kit.TEXT, HORIZONTAL_ALIGNMENT_CENTER, w)
	if run.quote_t > 0: draw_multiline_string_outline(Kit.ital, Vector2(s.x * 0.22, s.y * 0.80), run.quote, HORIZONTAL_ALIGNMENT_CENTER, s.x * 0.56, 34, 2, 9, Color(0, 0, 0, 0.8 * minf(1, run.quote_t * 2))); draw_multiline_string(Kit.ital, Vector2(s.x * 0.22, s.y * 0.80), run.quote, HORIZONTAL_ALIGNMENT_CENTER, s.x * 0.56, 34, 2, Color(run.quote_c.lerp(Color("fff3dc"), 0.7), minf(1, run.quote_t * 2)))
	if run.places.show_t > 0 and run.msg_t <= 0: _place(s)
	if run.msg_t > 0: _t(run.msg, Vector2(0, s.y * 0.34), 50, Color(Kit.TEXT, minf(1, run.msg_t)), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	for i in toasts.size(): _t(toasts[i][0], Vector2(28, 330 + i * 27), 21, Color(toasts[i][1], minf(1, toasts[i][2])))
	if run.phase == Run.P.LOOT or run.sg or run.co.has("scout"): _map(Vector2(s.x - 172, 106), 80)
	if run.phase == Run.P.LOOT and run.mode == "forest" and not run.dv.inside(): _arrow(run.forest.bell, Color("ff7a5a"), 34)
	if run.wg and not run.wg.dead and run.phase != Run.P.DONE:
		var wy := 112.0 if run.phase == Run.P.BOSS else (74.0 if run.phase == Run.P.HORDE else 100.0); Kit.icon(self, "wagon", Vector2(cx - 118, wy + 7), 14, Kit.GOLD if run.wg.hot <= 0 else Color("ff7a5a")); _bar(Rect2(cx - 96, wy, 200, 13), run.wg.hp / 100.0, Color("b08a4a") if run.wg.hp > 35 else Color("c8402a"))
	if run.wg and not run.wg.dead and run.wg.hot > 0: _arrow(run.wg.p, Color("ff5a3a"), 36)
	if run.phase == Run.P.LOOT and not run.ev.busy() and not run.qu.node.is_empty() and not run.qu.node.done and not run.dv.inside(): _arrow(run.qu.p, Color("ffe070"), 32)
	if run.sg and run.phase == Run.P.HORDE: if run.sg.hot != Vector3.INF: _arrow(run.sg.hot, Color("ff5a3a"), 36)
	if run.dv.inside() and run.crowd.alive + run.foes.size() == 0: var g: Vector3 = run.dv.goal(); if g != Vector3.INF: _arrow(g, Color("ffc070"), 34)
	if run.phase == Run.P.LOOT and not run.ev.busy(): for n in run.forest.nodes: if not n.done and n.k == "hollow" and n.p.distance_squared_to(h.pos) < 8100: _arrow(n.p, Color("c89aff"), 28)
	for a in [run.co.ma, run.co.ba]: if not a.is_empty() and a.down > 0: _arrow(a.p, Color("ff7a6a"), 34)
	for f in run.foes: _arrow(f.pos, Color("ff8a2a"), 34)
	if run.phase == Run.P.BOSS and run.arn: var hp: Vector3 = run.arn.hint(); if hp != Vector3.INF and hp.distance_to(h.pos) > 2.5: _arrow(hp, Color("bfffd0"), 34)
	if run.phase == Run.P.LOOT and not run.ev.busy() and not run.dv.inside(): for n in run.forest.nodes: if not n.done and (n.k == "den" or n.k == "vault" and run.co.has("vault")) and n.p.distance_squared_to(h.pos) < 6400: _arrow(n.p, Color("9fe05a") if n.k == "den" else Color("e8c060"), 26)
	if run.ev.busy(): var g: Vector3 = run.ev.goal(); if g != Vector3.INF: _arrow(g, Color("ffb24a"), 34)
	if run.phase == Run.P.LOOT and not run.ev.busy(): for n in run.forest.nodes: if not n.done and n.k.begins_with("ev_") and n.k != "ev_quest" and n.p.distance_squared_to(h.pos) < 4900: _arrow(n.p, Color("ff9a4a"), 24)
	if run.phase == Run.P.LOOT: for n in run.forest.nodes: if not n.done and n.k in ["cage", "cabin"] and n.p.distance_squared_to(h.pos) < 3600: _arrow(n.p, Color("7fe0a0"), 26)
	_points(); if hint != "": _pill(cx)
	# controls
	if stick >= 0: draw_circle(so, 95, Color(1, 1, 1, 0.07)); draw_arc(so, 95, 0, TAU, 40, Color(1, 1, 1, 0.25), 2, true); draw_circle(sp, 40, Color(1, 1, 1, 0.28))
	else: var o := Vector2(170 if not Game.setting("left", false) else s.x - 170, s.y - 160); draw_arc(o, 85, 0, TAU, 40, Color(1, 1, 1, 0.14), 2, true); draw_circle(o, 34, Color(1, 1, 1, 0.1))
	for k in btn:
		var c: Vector2 = btn[k][0]; var r: float = btn[k][1]; var on := true; var fr := 0.0; var ic: String = k; var col := Kit.TEXT
		var art := ""
		match k:
			"atk": ic = "a_" + Game.hero().equip.weapon.base if run.act_node.is_empty() else "hand"; fr = run.act_t / run.need() if not run.act_node.is_empty() else 0.0
			"dodge": on = h.dodge_cd <= 0
			"s0", "s1", "s2": var i := int(k[1]); var sk: Dictionary = h.craft.sk[i]; ic = sk.kind; on = h.cds[i] <= 0 and h.res >= sk.cost; col = Color(sk.col); art = "sk_" + str(Game.pool()[h.craft.kit[i] - 1])
			"ult": var sk: Dictionary = h.craft.sk[3]; ic = sk.kind; on = h.ult >= 100; fr = h.ult / 100.0; col = Color(sk.col); art = "sk_" + str(Game.pool()[h.craft.kit[3] - 1])
			"lock": if h.mech == "": pass
		if k == "ride": if not run.co.can_ride(): continue
		if k == "ride": col = Kit.GOLD; on = run.co.riding or h.pos.distance_to(run.co.ba.p) < 16
		if k == "lock": on = h.lock != null; if run.foes.is_empty(): continue
		var pic: Texture2D = Kit.glyph(art) if art != "" else null
		if pic: draw_circle(c, r + 4, Color(0.03, 0.03, 0.04, 0.8)); draw_texture_rect(pic, Rect2(c - Vector2.ONE * r, Vector2.ONE * r * 2), false, Color.WHITE if on else Color(0.42, 0.44, 0.52, 0.9)); draw_texture_rect(Kit.tex("ring"), Rect2(c - Vector2.ONE * (r + 5), Vector2.ONE * (r + 5) * 2), false, Color(col.lightened(0.45), 1.0) if on else Color(0.4, 0.4, 0.45, 0.9))
		else: draw_texture_rect(Kit.tex("medal"), Rect2(c - Vector2.ONE * r * 1.06, Vector2.ONE * r * 2.12), false, Color(1, 1, 1, 0.88) if on else Color(0.55, 0.56, 0.62, 0.6))
		if art != "": var fm := _form_of(3 if k == "ult" else int(k[1])); if not fm.is_empty(): var b := c + Vector2(r, -r) * 0.68; draw_circle(b, 19, Color(0.04, 0.04, 0.06, 0.92)); draw_arc(b, 19, 0, TAU, 28, Kit.GOLD, 2, true); Kit.icon(self, fm.icon, b, 13, Color(1, 0.88, 0.6))
		if k in ["s0", "s1", "s2"]: # cooldown sweep, and a flash when it comes back
			var i := int(k[1]); var full: float = maxf(0.1, h.craft.sk[i].cd); var cf := clampf(h.cds[i] / full, 0, 1); if cf > 0: hot[k] = 1.0; draw_arc(c, r * 0.5, -PI / 2, -PI / 2 + TAU * cf, 36, Color(0, 0, 0, 0.5), r)
			elif hot.get(k, 0.0) > 0: draw_circle(c, r, Color(col, hot[k] * 0.45))
		if k == "ult" and on: draw_circle(c, r + 5 + sin(run.time * 6) * 4, Color(col, 0.16)); draw_arc(c, r + 5 + sin(run.time * 6) * 4, 0, TAU, 44, Color(Kit.GOLD, 0.6), 2, true)
		if fr > 0: draw_arc(c, r - 4, -PI / 2, -PI / 2 + TAU * minf(fr, 1), 44, Color(col if fr < 1 else Kit.GOLD, 0.95), 6, true)
		if k == "pause": draw_rect(Rect2(c + Vector2(-9, -10), Vector2(6, 20)), Kit.TEXT); draw_rect(Rect2(c + Vector2(3, -10), Vector2(6, 20)), Kit.TEXT); continue
		if pic == null: Kit.icon(self, ic, c, r * 0.74, Color(col, 1.0 if on else 0.3))
		if k in ["s0", "s1", "s2"]: var i := int(k[1]); if h.cds[i] > 0: _t("%d" % ceili(h.cds[i]), c + Vector2(-r, 11), 32, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r * 2)
	if not run.act_node.is_empty(): _say = _prompt(run.act_node.k) if run.act_node.k != "place" else Db.t.places[run.act_node.id].prompt
	if not run.act_node.is_empty(): var nm: String = _say; var c: Vector2 = btn.atk[0]; _t(nm, Vector2(c.x - 780, c.y - btn.atk[1] - 172) if not Game.setting("left", false) else Vector2(c.x - 100, c.y - btn.atk[1] - 172), 24, Kit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT if not Game.setting("left", false) else HORIZONTAL_ALIGNMENT_LEFT, 900)
func _pill(cx: float) -> void:
	var w := font.get_string_size(TIPS[hint], HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 56; var x := cx; var a := minf(1, minf(hint_t * 2.5, (7.0 - hint_t) * 4)); var y := size.y - 130
	if hint == "move": x = 60 + w / 2 if not Game.setting("left", false) else size.x - 60 - w / 2; y = size.y - 330
	draw_style_box(Kit.lit(Color(0.05, 0.055, 0.075, 0.88 * a), Color(Kit.GOLD, 0.6 * a)), Rect2(x - w / 2, y, w, 52)); draw_string(font, Vector2(x - w / 2, y + 35), TIPS[hint], HORIZONTAL_ALIGNMENT_CENTER, w, 26, Color(Kit.TEXT, a))
var _pts: Array = []
func _arrow(p: Vector3, col: Color, sz: float) -> void: ## something off screen worth pointing at
	var q := run.cam.unproject_position(p + Vector3(0, 1, 0)) - position; if not run.cam.is_position_behind(p) and Rect2(Vector2.ZERO, size).grow(-20).has_point(q): return
	_pts.append([(0.0 if sz >= 34 else 1000.0) + run.hero.pos.distance_to(p), p, col, sz])
func _points() -> void: ## three at most: what threatens or calls you first, then whatever is nearest
	_pts.sort_custom(func(a, b): return a[0] < b[0]); var h := run.hero
	for e in _pts.slice(0, 3): var p: Vector3 = e[1]; var col: Color = e[2]; var sz: float = e[3]; var v := Vector2(p.x - h.pos.x, p.z - h.pos.z).normalized(); var c := size * 0.5 + v * Vector2(size.x * 0.30, size.y * 0.33); var o := v.orthogonal(); draw_colored_polygon(PackedVector2Array([c + v * sz * 0.6, c - v * sz * 0.3 + o * sz * 0.4, c - v * sz * 0.1, c - v * sz * 0.3 - o * sz * 0.4]), Color(col, 0.85)); if run.phase == Run.P.LOOT: _t("%d m" % h.pos.distance_to(p), c - v * sz * 1.1 + Vector2(-40, 6), 16, Color(col, 0.9), HORIZONTAL_ALIGNMENT_CENTER, 80)
	_pts.clear()
func _place(s: Vector2) -> void: ## where you are, for as long as it takes to read
	var k := clampf(run.places.show_t, 0, 1) * clampf((4.2 - run.places.show_t) * 1.6, 0, 1); var y := s.y * 0.30; _t(run.places.name_, Vector2(0, y), 44, Color(Color("f0e4c8"), k), HORIZONTAL_ALIGNMENT_CENTER, s.x); var w := 60.0 + 110.0 * k
	for q in [-1, 1]: draw_line(Vector2(s.x / 2 + q * 14, y + 24), Vector2(s.x / 2 + q * w, y + 24), Color(Color("c9a45c"), k * 0.8), 2.0)
	draw_circle(Vector2(s.x / 2, y + 24), 3.5, Color(Color("c9a45c"), k))
func _map(c: Vector2, r: float) -> void:
	draw_circle(c, r, Color(0.03, 0.035, 0.05, 0.66)); draw_texture_rect(Kit.tex("ring"), Rect2(c - Vector2.ONE * (r + 5), Vector2.ONE * (r + 5) * 2), false, Color(0.75, 0.63, 0.41, 0.9)); var h := run.hero; var sc := r / (62.0 if run.phase == Run.P.LOOT else 34.0)
	var to := func(p: Vector3) -> Vector2: return Vector2(p.x - h.pos.x, p.z - h.pos.z) * sc
	if run.phase == Run.P.HORDE: for i in range(0, run.crowd.n, 2): if run.crowd.st[i] == 1: var q := Vector2(run.crowd.px[i] - h.pos.x, run.crowd.pz[i] - h.pos.z) * sc; if q.length() < r - 3: draw_rect(Rect2(c + q, Vector2(2.5, 2.5)), Color(0.8, 0.2, 0.18, 0.8))
	if run.phase == Run.P.LOOT or run.co.has("scout"):
		for n in run.forest.nodes: if not n.done: var q: Vector2 = to.call(n.p); var sv: bool = n.k in ["cage", "cabin", "ev_quest"]; var big: bool = sv or n.k in ["relic", "chest"] or n.k.begins_with("ev_"); if q.length() < r - 4 or sv: q = q.limit_length(r - 5); draw_circle(c + q, 5.0 if big else 3.0, Color("ffe070") if n.k == "ev_quest" else Color("7fe0a0") if sv else Color("ff9a4a") if n.k.begins_with("ev_") else (Color("9fc8ff") if n.k == "relic" else (Kit.GOLD if n.k == "chest" else Color(0.8, 0.75, 0.6, 0.8))))
		for n in run.forest.nodes: if not n.done and n.k in ["den", "vault"]: var q: Vector2 = (to.call(n.p) as Vector2).limit_length(r - 7); draw_circle(c + q, 9, Color(0, 0, 0, 0.85)); Kit.icon(self, "ride" if n.k == "den" else "defend", c + q, 9, Color("9fe05a") if n.k == "den" else Color("e8c060"))
		for n in run.forest.nodes: if not n.done and n.k == "place": var q: Vector2 = to.call(n.p); if q.length() < r - 8: q += c; draw_colored_polygon(PackedVector2Array([q + Vector2(0, -8), q + Vector2(7, 0), q + Vector2(0, 8), q + Vector2(-7, 0)]), Color.BLACK); draw_colored_polygon(PackedVector2Array([q + Vector2(0, -6), q + Vector2(5, 0), q + Vector2(0, 6), q + Vector2(-5, 0)]), Color("f0e4c8"))
		for n in run.forest.nodes: if not n.done and n.k == "hollow": var q: Vector2 = (to.call(n.p) as Vector2).limit_length(r - 6); draw_circle(c + q, 7, Color.BLACK); draw_circle(c + q, 5.5, Color("c89aff"))
		if not run.dv.inside(): var bq: Vector2 = to.call(run.forest.bell); bq = bq.limit_length(r - 5); draw_circle(c + bq, 6, Color("ff7a5a"))
	if run.sg:
		var wc := Color("8a6a42") if run.sg.stage == 0 else Color("5aa8e0"); var wq: Vector2 = to.call(Vector3(0, 0, Siege.WALL_Z)) if run.sg.stage == 0 else to.call(Vector3.ZERO); if run.sg.stage > 0: draw_circle(c + wq.limit_length(r - 6), 6, wc)
		elif absf(wq.y) < r - 4: var hw := sqrt(r * r - wq.y * wq.y); draw_line(c + Vector2(maxf(-hw, wq.x - 28 * sc), wq.y), c + Vector2(minf(hw, wq.x + 28 * sc), wq.y), wc, 4)
		for o in run.sg.defs: var q: Vector2 = to.call(o.p); if not o.dead and q.length() < r - 5: draw_rect(Rect2(c + q - Vector2(4, 3), Vector2(8, 6)), Color("d8b070"))
		for o in run.sg.folk: var q: Vector2 = to.call(o.p); if q.length() < r - 4: draw_circle(c + q, 3.5, Color("7fe0a0") if o.hp > 45 else Color("ff9a4a"))
	for f in run.foes: var q: Vector2 = to.call(f.pos); draw_circle(c + q.limit_length(r - 4), 5, Color("ff8a2a"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(sin(h.yaw), cos(h.yaw)) * 9, c + Vector2(sin(h.yaw + 2.5), cos(h.yaw + 2.5)) * 7, c + Vector2(sin(h.yaw - 2.5), cos(h.yaw - 2.5)) * 7]), Color.WHITE)
