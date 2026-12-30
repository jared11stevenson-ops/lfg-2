extends Node
## Screen flow: title -> class -> town hub <-> run -> results -> day report.
var layer: CanvasLayer; var ui: Control; var world: Node; var hub: Hub; var panel: Control; var tale := Tale.new(self); var tab := ""; var body: VBoxContainer; var sel = null; var stick := -1; var so := Vector2.ZERO; var hub_ui: Control; var near_btn: Button; var tree_tab := ""; var fps_l: Label; var q_t := 0.0; var q_scale := 1.0; var q_good := 0; var q_cap := 1.0
func _ready() -> void:
	get_tree().set_quit_on_go_back(false); layer = CanvasLayer.new(); layer.layer = 5; add_child(layer); var fl := CanvasLayer.new(); fl.layer = 9; add_child(fl); fps_l = Kit.label("", 18, Kit.DIM); fps_l.position = Vector2(700, 2); fl.add_child(fps_l); apply_settings(); title()
func apply_settings() -> void:
	Air.tired = false; var g: int = Game.setting("gfx", 1); var vp := get_viewport(); q_scale = 1.0; q_cap = 1.0; q_good = 0; vp.scaling_3d_scale = [0.6, 0.8, 1.0][g]; fps_l.visible = Game.setting("fps", false); vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_2X][g]; Engine.max_fps = 60; Sfx.refresh()
static func tune(fps: float, sc: float, good: int, cap: float) -> Array: ## [scale, good ticks, cap]: drop fast when slow, climb back carefully, remember what failed
	if fps < 50: return [maxf(0.75, sc - 0.1), 0, maxf(0.75, sc - 0.05) if good < 0 else cap]
	if fps >= 58 and sc < cap: return [minf(cap, sc + 0.05), -4, cap] if good >= 8 else [sc, good + 1, cap]
	return [sc, mini(good + 1, 0) if good < 0 else 0, cap]
var rt_bad := 0; var slow := 0
func _quality(d: float) -> void: ## keeps the frame rate up by trading 3D resolution, never the interface
	q_t += d; if q_t < 0.5: return
	q_t = 0; var f := Engine.get_frames_per_second(); if fps_l.visible: fps_l.text = "%d fps  %d%%" % [f, q_scale * 100]
	if not OS.has_feature("mobile") or not Game.setting("auto", true) or world == null: return
	if world is Run and world.time > 6 and Air.ray() and q_scale <= 0.85 and f < 50: # the rays are the first thing to go
		rt_bad += 1; if rt_bad >= 4: Air.tired = true; world.forest.air.rest(); q_cap = 1.0; q_good = 0
	elif f >= 50: rt_bad = 0
	slow = slow + 1 if f < 50 else 0; if f < 50 and slow < 4: return # one hitch is not a slow phone
	var r := tune(f, q_scale, q_good, q_cap); slow = 0; q_good = r[1]; q_cap = r[2]
	if not is_equal_approx(r[0], q_scale): q_scale = r[0]; get_viewport().scaling_3d_scale = [0.6, 0.8, 1.0][int(Game.setting("gfx", 1))] * q_scale
func screen() -> Control:
	if ui: ui.queue_free()
	ui = Control.new(); ui.theme = Kit.theme(); layer.add_child(ui); Kit.fill(ui); ui.mouse_filter = Control.MOUSE_FILTER_IGNORE; panel = null; tab = ""; var v := Kit.vignette(0.5); ui.add_child(v); var fd := ColorRect.new(); fd.color = Color(0.01, 0.01, 0.02); fd.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(fd); Kit.fill(fd); var tw := fd.create_tween(); tw.tween_property(fd, "modulate:a", 0.0, 0.35); tw.tween_callback(fd.queue_free); return ui
func set_world(w: Node) -> void:
	if world: world.queue_free()
	world = w; hub = w as Hub; if w: add_child(w)
func center(c: Control, dim := 0.0) -> CenterContainer:
	if dim > 0: var r := ColorRect.new(); r.color = Color(0.02, 0.02, 0.03, dim); ui.add_child(r); Kit.fill(r)
	var o := CenterContainer.new(); ui.add_child(o); Kit.fill(o); o.add_child(c); return o
# --- title
func _stage(models: Array, sp := 1.7) -> Node3D:
	var n := Node3D.new(); var f := Forest.new(); n.add_child(f); f.b = Db.t.biomes.pines.duplicate(); f.b.fogd = 0.045; f.rng.seed = 4; f.mask = Image.create(260, 260, false, Image.FORMAT_RGB8); f._path(Vector3(0, 0, -60), Vector3(0, 0, 40)); f._ground(); f._atmos(); f._scatter(); RenderingServer.global_shader_parameter_set("player_pos", Vector3(0, -50, 60)); f.sun.rotation_degrees = Vector3(-35, 25, 0)
	for i in models.size(): var a := Actor.new(); n.add_child(a); a.setup(models[i], 1.1); a.position = Vector3((i - (models.size() - 1) / 2.0) * sp, 0, 0); a.name = "A%d" % i
	var fire := Models.inst("bonfire"); n.add_child(fire); fire.position = Vector3(0.9 if models.size() < 3 else 0.0, 0, -0.6); fire.scale = Vector3.ONE * 0.6; var l := OmniLight3D.new(); l.light_color = Color("ffa850"); l.omni_range = 11; l.light_energy = 3.0; l.position = fire.position + Vector3(0, 1.2, 0); n.add_child(l); return n
func title() -> void:
	var c: Dictionary = Db.t.classes; var w := _stage([c[Game.s.cls].model] if Game.s.cls != "" else ["nazarite"]); set_world(w); w.get_node("A0").position = Vector3(2.6, 0, 0.5); w.get_node("A0").rotation.y = -0.45; if Game.s.cls != "": w.get_node("A0").weapon(Game.hero().equip.weapon.base); Boons.dress(w.get_node("A0"))
	var cam := Camera3D.new(); w.add_child(cam); cam.position = Vector3(0.3, 1.7, 6.4); cam.fov = 42; cam.make_current(); Sfx.music("m_night"); screen(); var m := MarginContainer.new(); ui.add_child(m); Kit.fill(m); for s in ["left", "top", "bottom"]: m.add_theme_constant_override("margin_" + s, 70)
	var on: bool = Game.s.cls != ""; var v := Kit.col([Kit.label("Ashwick", 118, Color("efe3c8"), true), Kit.label("Roads That Return", 36, Kit.GOLD), Kit.rule(), Kit.button("Return to Ashwick" if on else "Take the road", func(): call("town" if on else "classes"), 400, true), Kit.button("What's new", whats_new, 400), Kit.button("Settings", func(): town_panel("settings"), 400), Kit.label("Version %s" % Db.version(), 18, Kit.DIM)], 14); v.get_child(2).custom_minimum_size.y = 40; v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; v.alignment = BoxContainer.ALIGNMENT_CENTER; m.add_child(v)
	if Game.s.seen != Db.version(): whats_new()
func whats_new() -> void:
	Game.s.seen = Db.version(); Game.save(); var vs: Array = Db.t.changelog.keys(); vs.sort_custom(func(a, b): return a.naturalnocasecmp_to(b) > 0); var a := [Kit.label("What's new", 40, Kit.GOLD, true)]
	for v in vs: var e: Dictionary = Db.t.changelog[v]; a.append(Kit.label("%s   %s" % [v, e.title], 25, Kit.TEXT, true)); for n in e.notes: a.append(Kit.wrap("•  " + n, 21, Kit.DIM))
	popup(a, 760)
func popup(a: Array, w := 700, close := "Close", cb := Callable(), prim := true) -> void:
	var r := ColorRect.new(); r.color = Color(0, 0, 0, 0.7); ui.add_child(r); Kit.fill(r)
	for x: Control in a: # any choice made inside a popup closes it
		for b in ([x] if x is Button else x.find_children("*", "Button", true, false)): b.pressed.connect(r.queue_free)
	var c := CenterContainer.new(); r.add_child(c); Kit.fill(c); r.modulate.a = 0; r.create_tween().tween_property(r, "modulate:a", 1.0, 0.16); if a.size() > 1: a.insert(1, Kit.rule())
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", Kit.plate("panel", 28, 26)); c.add_child(p); var v := Kit.col(a, 8); v.custom_minimum_size.x = w; var s := Kit.scroll(v); s.custom_minimum_size = Vector2(w, 430); p.add_child(Kit.col([s, Kit.button(close, func(): r.queue_free(); if cb.is_valid(): cb.call(), 0, prim)], 14))
	for i in 2: # shrink to the text once it has wrapped
		await get_tree().process_frame
		if not is_instance_valid(s): return
		s.custom_minimum_size.y = clampf(v.get_combined_minimum_size().y + 6, 120, 540)
# --- class select
func classes() -> void:
	var ks: Array = Db.t.classes.keys(); if sel == null or not sel in ks: sel = Game.s.cls if Game.s.cls != "" else ks[0]
	var c: Dictionary = Db.t.classes[sel]; var w := _stage([c.model]); set_world(w); w.get_node("A0").weapon(c.weapons[0]); w.get_node("A0").position = Vector3(-1.0, 0, 0.4); w.get_node("A0").rotation.y = 0.35; w.get_node("A0").play("idle"); var cam := Camera3D.new(); w.add_child(cam); cam.position = Vector3(0.7, 1.8, 6.2 if sel != "horseman" else 7.6); cam.fov = 42; cam.make_current(); screen()
	var names := Kit.col([], 5)
	for k in ks:
		var b := Kit.button(Db.t.classes[k].name + ("   %d" % Game.s.heroes[k].level if Game.s.heroes.has(k) else ""), func(): sel = k; classes(), 250, k == sel); b.custom_minimum_size.y = 58; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; names.add_child(b)
		for st in ["normal", "hover"]: var q := Kit.btn_box("btn_hi" if k == sel else "btn"); q.content_margin_left = 72; b.add_theme_stylebox_override(st, q)
	for b: Button in names.get_children(): b.draw.connect(func(): b.draw_texture_rect(Kit.tex("h_" + Db.t.classes[ks[b.get_index()]].model), Rect2(8, 2, 54, 54), false))
	var gr := Gradient.new(); gr.set_color(0, Color(0.02, 0.025, 0.04, 0.0)); gr.set_color(1, Color(0.02, 0.025, 0.04, 0.86)); gr.set_offset(1, 0.28); var gt := GradientTexture2D.new(); gt.gradient = gr; var sh := TextureRect.new(); sh.texture = gt; sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; sh.mouse_filter = Control.MOUSE_FILTER_IGNORE; ui.add_child(sh); Kit.fill(sh); sh.anchor_left = 0.5 # words need something dark behind them
	var info := [Kit.label(c.name, 50, Color("efe3c8"), true), Kit.label(c.title, 25, Kit.GOLD), Kit.wrap(c.desc, 22), Kit.label("Resource: %s" % c.res.name, 21, Color(c.res.col).lightened(0.3), true)]
	for s in c.skills + [c.ult]: var d: Dictionary = Db.t.skills[s]; var im := Kit.pic("sk_" + s, 58); im.size_flags_vertical = Control.SIZE_SHRINK_CENTER; var dx := Kit.rich("[b]%s[/b]\n[color=#a8a292]%s[/color]" % [d.name, d.desc]); info.append(Kit.row([im, dx], 12))
	info.append(Kit.label("Paths: %s or %s" % [c.paths[0].name, c.paths[1].name], 20, Kit.DIM)); var m := MarginContainer.new(); ui.add_child(m); Kit.fill(m); for s in ["left", "top", "right", "bottom"]: m.add_theme_constant_override("margin_" + s, 36)
	var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; var v := Kit.col([Kit.scroll(Kit.col(info, 9)), Kit.button("Walk as the %s" % c.name, func(): Game.pick_class(sel); TownSim.start(); _begin(), 0, true)], 12); v.custom_minimum_size.x = 560; m.add_child(Kit.row([names, sp, v], 20))
func _begin() -> void:
	town(); if Game.s.stats.runs > 0: return
	await Story.once(ui, "intro"); if hub: intro()
func intro() -> void: popup([Kit.label("The road brought you back", 38, Kit.GOLD, true), Kit.wrap("You left Ashwick this morning by the north gate and walked until dark. The lights ahead were Ashwick's."), Kit.wrap("Three people are still here. They need food, water and a reason to stay sane. Everything they lack is out in the trees, and so is everyone else the road has swallowed."), Kit.wrap("Clear a forest. Loot it. Survive what comes for you. Bring people home.", 22, Kit.MOON), Kit.wrap("Walk up to people and doors in town. The three who stayed can teach you. The board in the square says what the day needs. The rest is behind the door you would expect.", 21, Kit.DIM)], 760, "Enter Ashwick")
# --- town hub
func town(chained := false) -> void:
	TownSim.start(); set_world(Hub.new()); screen(); hub_ui = Control.new(); ui.add_child(hub_ui); Kit.fill(hub_ui); hub_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE; hub_ui.offset_left = Kit.inset(); hub_ui.offset_right = -Kit.inset(); hub_bar(); if not chained: call_deferred("town_next")
func town_next() -> void: ## whatever is waiting for you: a decision, then the drums
	if Game.s.get("refund", false): Game.s.erase("refund"); Game.save(); popup([Kit.label("Your points are back", 36, Kit.GOLD, true), Kit.wrap("The skill trees have been rewritten from the ground up. Every skill now has two forms that change how it works, so every point you had spent has been returned. You have %d to spend." % Game.points())], 640, "Continue", town_next); return
	if hub and hub.nw: return
	if not Game.s.town.siege and tale.waiting(): tale.next(); return
	var c: Dictionary = Game.s.town.get("pending", {})
	if not c.is_empty() and TownEvents.valid(c): event_popup(c)
	elif _vacancy() != "": vacancy(_vacancy())
	elif Game.s.town.siege: siege_warning()
	elif TownSim.nights() > 0 and int(Game.s.town.get("told", 0)) != int(Game.s.town.siege_day): drums()
func _vacancy() -> String: ## a seat that has just come open and has never been offered
	var told: Array = Game.s.town.get("told_seats", []); for k in Leaders.open_seats(): if not k in told and Leaders.who(k).is_empty(): return k
	return ""
func vacancy(k: String) -> void:
	Game.s.town.get_or_add("told_seats", []).append(k); Game.save(); var d := Leaders.def(k); var ic := _mark(k, 96); var tx := Kit.col([Kit.wrap(d.what + ".", 25), Kit.wrap("You choose who. They choose how. A town this size can do without one, but not forever.", 21, Kit.DIM)], 6); tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	popup([Kit.label("Ashwick could use a %s" % d.name if k != "spirits" else "Ashwick could use a Keeper of Spirits", 36, Kit.GOLD, true), Kit.row([ic, tx], 20), Kit.button("Look for somebody", func(): place = "board"; tab = "lead"; sel = k; town_panel("lead"), 0, true)], 720, "Later", town_next, false)
func _mark(k: String, s: float) -> Control: var c := Control.new(); c.custom_minimum_size = Vector2(s, s); c.size_flags_vertical = Control.SIZE_SHRINK_CENTER; c.draw.connect(func(): c.draw_texture_rect(Kit.tex("medal"), Rect2(0, 0, s, s), false); Kit.icon(c, k, Vector2(s, s) / 2, s * 0.34, Kit.GOLD)); return c
func quarrel_popup() -> void: ## two of them, one question, one tap
	var q := Leaders.quarrel(); if q.is_empty(): return
	var d: Dictionary = Db.t.council[q.id]; var cols := []; Sfx.play("omen", -12)
	for i in 2:
		var v := TownEvents.who(q["ab"[i]]); var o: Dictionary = d[["opt_a", "opt_b"][i]]; var po := portrait(v); po.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var say := _cap("\"%s\"" % TownEvents.fill(d[["say_a", "say_b"][i]], q), 23); say.size_flags_vertical = Control.SIZE_EXPAND_FILL; say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; say.custom_minimum_size = Vector2(380, 96); say.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var b := Kit.button(TownEvents.fill(o.label, q), func(): event_done(Leaders.settle(q, i)), 0, true); _off(b, not Leaders.can_back(q, i)); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var c := Kit.col([po, _cap(v.name, 25, Kit.GOLD), _cap(Leaders.def(d[["a", "b"][i]]).name, 19, Kit.DIM), say, b], 6); if not Leaders.can_back(q, i): c.add_child(_cap("There is not enough in the stores for that", 18, Color("ff9a8a")))
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.size_flags_vertical = Control.SIZE_EXPAND_FILL; var cd := Kit.card([c]); cd.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cols.append(cd)
	popup([Kit.label(d.title, 36, Kit.GOLD, true), Kit.row(cols, 14)], 900, "Leave them to it", Callable(), false)
func event_popup(c: Dictionary) -> void:
	var e: Dictionary = Db.t.town_events[c.id]; var r := TownEvents.rival(c); var a := []; var face: Dictionary = r.leader if e.face == "l" else TownEvents.who(c.a); Sfx.play("omen", -10)
	var tx := Kit.wrap(TownEvents.fill(e.text, c), 25); tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL; a.append(Kit.label(TownEvents.fill(e.title, c), 38, Kit.GOLD, true)); a.append(Kit.row([portrait(face), tx], 20))
	for i in e.opts.size() - 1: var o: Dictionary = e.opts[i]; var ok := Game.can(o.need); var b := Kit.button(TownEvents.fill(o.label, c) + ("   (%s)" % Game.cost_str(o.need) if not o.need.is_empty() else ""), func(): event_done(TownEvents.choose(c, i)), 0); b.disabled = not ok; a.append(b)
	popup(a, 860, TownEvents.fill(e.opts.back().label, c), func(): event_done(TownEvents.choose(c, e.opts.size() - 1)), false)
func event_done(line: String) -> void:
	if hub: hub.rebuild(); hub.people(); hub_bar()
	popup([Kit.label("So it goes", 34, Kit.GOLD, true), Kit.wrap(line, 24)], 700, "Continue", town_next)
func toast(s: String) -> void: ## one line that floats up and goes
	var l := Kit.label(s, 26, Kit.GOLD, true); l.add_theme_constant_override("outline_size", 10); l.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.04)); hub_ui.add_child(l); l.set_anchors_and_offsets_preset(Control.PRESET_CENTER); l.grow_horizontal = Control.GROW_DIRECTION_BOTH; var tw := l.create_tween(); tw.tween_property(l, "position:y", l.position.y - 60, 2.4); tw.parallel().tween_property(l, "modulate:a", 0.0, 2.4).set_ease(Tween.EASE_IN); tw.tween_callback(l.queue_free)
func duty_popup(c: Dictionary) -> void:
	var d: Dictionary = TownWork.def(c); var why := TownWork.why(c); var tx := Kit.wrap(TownEvents.fill(d.text, c), 25); tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL; var a := [Kit.label(TownWork.title(c), 36, Kit.GOLD, true), Kit.row([Kit.pic(d.pic, 96), tx], 18)]
	if d.warn != "": a.append(Kit.wrap("If you leave it: " + TownEvents.fill(d.warn, c), 21, Color("ff9a8a")))
	if not d.need.is_empty(): a.append(Kit.cost(d.need))
	a.append(_off(Kit.button("Do it (1 of your %d %s)" % [Game.s.town.hours, "hour" if Game.s.town.hours == 1 else "hours"] if why == "" else why, func(): do_duty(c), 0, true), why != "")); popup(a, 720, "Not now", Callable(), false)
func do_duty(c: Dictionary) -> void:
	var l := TownWork.perform(c); if l == "": return
	Sfx.play("holy", -8); var back := tab; if hub: hub.rebuild(); hub.people(); if back == "": hub_bar()
	popup([Kit.label(TownWork.title(c), 34, Kit.GOLD, true), Kit.wrap(l, 24), Kit.label("%d of 3 hours left" % Game.s.town.hours, 21, Kit.MOON)], 640, "Continue", func(): if back != "": again())
func _process(_d: float) -> void:
	_quality(_d)
	var rn := world as Run; if rn and not rn.paused and not rn.over: Perf.frame(_d, rn.crowd.alive, q_scale, rn.phase)
	if hub and near_btn and is_instance_valid(near_btn):
		var nt := near_text() if panel == null else ""; near_btn.visible = nt != ""; if nt != "" and near_btn.text != nt: near_btn.text = nt
		if OS.has_feature("pc") and stick < 0: hub.mv = Vector2(int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)), int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))).limit_length(1)
func _unhandled_input(e: InputEvent) -> void:
	if hub == null or panel or hub.nw and hub.nw.over: return
	if e is InputEventScreenTouch:
		if e.pressed and stick < 0: stick = e.index; so = e.position
		elif not e.pressed and e.index == stick: stick = -1; hub.mv = Vector2.ZERO
	elif e is InputEventScreenDrag and e.index == stick: hub.mv = ((e.position - so) / 80.0).limit_length(1)
func _notification(w: int) -> void:
	if w == NOTIFICATION_WM_GO_BACK_REQUEST:
		if panel: close_panel()
		elif hub and hub.nw: pass
		elif hub: Game.save(); title()
		elif world and not world is Run and Game.s.cls != "": get_tree().quit()
	if w == NOTIFICATION_APPLICATION_PAUSED and Game.s.has("cls") and Game.s.cls != "": Game.save()
# --- runs
func roads() -> void:
	if Game.s.town.siege: siege_warning(); return
	close_panel(); var a := [Kit.row([Kit.label("Which road?", 38, Kit.GOLD, true), _right("A day passes when you return")])]; var r := Kit.row([], 16)
	for k in Db.t.biomes:
		var b: Dictionary = Db.t.biomes[k]; var ok: bool = Game.s.town.level >= b.town; var bo: Dictionary = Db.t.bosses[b.boss]; var c := Kit.card([_view_of(k, ok), Kit.label(b.name, 29, Kit.TEXT if ok else Kit.DIM, true), Kit.wrap(b.desc, 20, Kit.DIM), Kit.label("Enemy level %d" % Run.level_for(b, int(Game.hero().level)), 20), Kit.label(bo.name, 20, Color(bo.col).lightened(0.3)), Kit.button("Walk" if ok else "Town level %d" % b.town, func(): go({"biome": k}), 0, ok)], Color(b.sun).darkened(0.4)); c.custom_minimum_size.x = 330; c.get_child(0).get_child(2).custom_minimum_size.y = 80; c.get_child(0).get_child(5).disabled = not ok; r.add_child(c)
		for q in Promises.on(): if q.biome == k: var ql := Kit.wrap("Promised to %s: %s" % [q.an, Promises.d(q).name], 19, Color("ffd890")); c.get_child(0).add_child(ql); c.get_child(0).move_child(ql, 5)
		if ok: var hb := Kit.button("Walk it at midnight  (+4 levels, better odds)", func(): go({"biome": k, "danger": 1}), 0); hb.add_theme_font_size_override("font_size", 18); c.get_child(0).add_child(hb)
	a.append(r); var pr := party(); a.append(pr); if not Game.s.town.rivals.is_empty(): var rb := Kit.button("Rival towns (%d)" % Game.s.town.rivals.size(), func(): place = "watchtower"; tab = "rivals"; town_panel("rivals"), 230); pr.add_child(rb)
	if Wagon.open(): var wb := Kit.button("The long road" if Wagon.lv() > 0 else "Build a wagon for the long road", wagon, 0, true); wb.custom_minimum_size.x = 520; wb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; a.append(wb)
	elif Wagon.lords() > 0: a.append(Kit.wrap("Beat a lord in every forest to open the long road: %d of %d" % [Wagon.lords(), Db.t.biomes.size()], 20, Kit.MOON))
	popup(a, 1080, "Stay", Callable(), false)
func _view_of(k: String, ok: bool) -> Control: ## a look down the road
	var t := TextureRect.new(); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; t.custom_minimum_size = Vector2(300, 62); t.mouse_filter = Control.MOUSE_FILTER_PASS; var p := "res://assets/ui/road_%s.webp" % k; if ResourceLoader.exists(p): t.texture = load(p)
	if not ok: t.modulate = Color(0.3, 0.32, 0.4)
	return t
func wagon() -> void: ## the long road: what it is, what carries you, and off you go
	var l := Wagon.lv(); var best := int(Game.s.stats.get("road_best", 0)); var a := [Kit.label("The long road", 40, Kit.GOLD, true), Kit.wrap("One forest after another, without going home. Everything you find rides on the wagon, and some of every horde will go for it. After each lord falls you choose: turn back, or push on into something worse."), Kit.wrap("If the wagon breaks, everything on it is gone. If you fall, half your resources go, as always.", 22, Color("ff9a8a"))]
	if l > 0: a.append(Kit.label("%s%s" % [Wagon.NAMES[l], ". Furthest: %d %s" % [best, "forest" if best == 1 else "forests"] if best > 0 else ""], 25, Kit.MOON, true))
	if l < 3: var up := _off(Kit.button("Build it: %s" % Wagon.NAMES[1].to_lower() if l == 0 else "Improve it: %s, %d%% sturdier%s" % [Wagon.NAMES[l + 1].trim_prefix("The ") if l == 2 else Wagon.NAMES[l + 1].to_lower(), roundi((Wagon.HOLD[l + 1] / Wagon.HOLD[l] - 1) * 100), ", carries more"], func(): if Wagon.build(): Sfx.play("level", -4); wagon(), 0, l == 0), not Game.can(Wagon.COST[l])); a.append(Kit.card([Kit.row([Kit.cost(Wagon.COST[l]), up], 16)]))
	a.append(party()); if l > 0: a.append(Kit.button("Not today", func(): pass, 0)); popup(a, 820, "Set out", func(): go(Wagon.first())); return
	popup(a, 820, "Not today")
func go(cfg: Dictionary) -> void:
	hub = null; screen(); center(Kit.label("The road opens", 44, Kit.GOLD), 1.0); await get_tree().process_frame; await get_tree().process_frame; Game.save(); var r := Run.new(); set_world(r); r.finished.connect(func(x): Perf.keep(cfg); results(x)); r.start(cfg); Perf.begin(); screen()
func siege_warning() -> void:
	var t: Dictionary = Game.s.town; var p := TownSim.siege_plan(); var men := TownSim.ppl().filter(func(v): return v.post != "").size(); var b := Kit.button("Look over the defenses first", func(): town_panel("defend"), 0)
	popup([Kit.label("They come tonight", 40, Color("ff6a5a"), true), Kit.wrap("The drums have stopped. No one leaves by the gate until this is done." if t.by == "" else "%s is at the treeline with torches. No one leaves by the gate until this is done." % t.by), Kit.wrap("Hold the wall for %d seconds. If it falls, you have one last stand in the square." % p.time), Kit.wrap("If the square falls, everything is lost: your heroes, your gear and Ashwick itself. Only the Codex remains.", 25, Color("ff9a8a")), Kit.label("%d of %d defenses standing, %d people at their posts" % [t.defs.values().filter(func(d): return d.hp > 0.2).size(), TownSim.def_cap(), men], 23, Kit.MOON, true), Kit.wrap("Your hero should be wearing their best. There is still time for that.", 21, Kit.DIM), b, Kit.button("Not yet", func(): pass, 0)], 760, "To the wall", func(): await Story.once(ui, "siege"); go({"biome": "pines", "mode": "siege", "raiders": t.by != ""}))
func drums() -> void: ## the notice, once for each siege
	Game.s.town.told = Game.s.town.siege_day; Game.save(); Sfx.play("drum", 4); popup([Kit.label("Drums", 42, Color("ff6a5a"), true), Kit.wrap("Far off, in the trees. The watch has counted this before: %s, and then they come to the walls." % ("one night" if TownSim.nights() == 1 else "%d nights" % TownSim.nights())), Kit.wrap("If the wall falls you will have one last stand in the square. If the square falls, everything is lost: heroes, gear and town. Only the Codex survives.", 24, Color("ff9a8a")), Kit.wrap("Build on the field before the wall. Give people a post. A day passes with each road you take.", 23, Kit.MOON), Kit.button("See the defenses", func(): town_panel("defend"), 0, true)], 760, "Continue")
func fallen(r: Dictionary) -> void: ## the end of this Ashwick
	screen(); await Story.play(ui, "fall")
	var f: Dictionary = r.fall; var cn: String = Db.t.classes[f.cls].name; Sfx.music("m_night"); set_world(_stage([Db.t.classes[f.cls].model])); var cam := Camera3D.new(); world.add_child(cam); cam.position = Vector3(0, 1.7, 6); cam.make_current(); screen(); Sfx.play("bell", 2)
	popup([Kit.label("Ashwick has fallen", 46, Color("ff6a5a"), true), Kit.wrap("It stood for %d days and held %d %s. The %s, level %d, fell at the well." % [f.day, f.won, "siege" if f.won == 1 else "sieges", cn, f.level]), Kit.wrap("With them: " + ", ".join(f.souls.slice(0, 24)) + (" and %d more." % (f.souls.size() - 24) if f.souls.size() > 24 else "."), 22, Kit.DIM) if f.souls.size() > 0 else Kit.wrap("There was nobody left to name.", 22, Kit.DIM), Kit.wrap("In the morning there is a road, and a gate at the end of it, and three people who have never met you.", 24), Kit.wrap("The Codex remembers. %d fragments." % f.codex, 24, Kit.MOON)], 780, "Walk back", classes)
func results(r: Dictionary) -> void:
	await get_tree().process_frame; if r.has("push"): go(r.push); return
	if r.has("fall"): fallen(r); return
	if r.has("straight"): screen(); await Story.play(ui, "straight"); Way.walk()
	Sfx.music("m_night"); screen(); var win: bool = r.win; var h: String = {"forest": "You came home" if win else "The road took you", "siege": "The wall held" if not r.get("breach", false) else "The square held", "raid": "The raid is over"}[r.mode] if not r.get("dead", false) else "The road took you"
	var a := [Kit.label(h, 44, Kit.GOLD if win else Color("ff6a5a"), true), Kit.label("%d slain, %d elites, %d:%02d %s" % [r.kills, r.elites, int(r.time) / 60, int(r.time) % 60, "on the road" if r.mode != "siege" else "until dawn"], 23, Kit.DIM)]; var rs := []
	for k in r.loot.res: if r.loot.res[k] > 0: rs.append(Kit.chip(k, "%d" % r.loot.res[k], Color(Db.t.resources[k].col).lightened(0.35), 36))
	if rs.size() > 0: a.append(Kit.flow(rs, 18))
	if r.get("fallen", []).size() > 0: a.append(Kit.wrap("They died holding it: " + ", ".join(r.fallen), 22, Color("ff9a8a")))
	if r.get("breach", false): a.append(Kit.wrap("The wall broke and the town is badly hurt. Two buildings are damaged, and people are afraid.", 21, Color("ff9a8a")))
	if r.get("dead", false): a.append(Kit.wrap("Half of what you carried is still out there. Your gear and experience are not.", 21, Color("ff8a7a")))
	var its: Array = r.loot.items.duplicate(); its.sort_custom(func(x, y): return Game.power(x) > Game.power(y)); if its.size() > 0: a.append(Kit.flow(its.slice(0, 24).map(func(i): return Kit.tile(i, "", 78)), 6)); a.append(Kit.label(its[0].name if its.size() == 1 else "Best: %s" % its[0].name, 21, Kit.rar(its[0]), true))
	if r.has("road"): a.append(Kit.label("The long road: %d %s behind you" % [r.road.leg, "forest" if r.road.leg == 1 else "forests"], 25, Kit.MOON, true)); if r.road.lost: a.append(Kit.wrap("The wagon is kindling now, and so is everything that was on it.", 21, Color("ff9a8a")))
	for l in r.get("company", []): a.append(Kit.wrap(l, 21, Color("e8c890")))
	for v in r.loot.surv: a.append(Kit.label("%s, %s, came home with you" % [v.name, Db.t.survivor_skills[v.skill].name.to_lower()], 22, Color("7fe0a0"), true))
	for l in r.loot.lore: a.append(Kit.label("Codex: %s" % Db.t.lore[l].name, 22, Color("9fc8ff")))
	if r.get("omens", []).size() > 0: a.append(Kit.wrap("Omens that walked with you: " + ", ".join(r.omens), 20, Kit.DIM))
	if r.loot.levels > 0: a.append(Kit.label("Level %d reached" % Game.hero().level, 24, Kit.GOLD, true))
	set_world(_stage([Game.cls().model])); var cam := Camera3D.new(); world.add_child(cam); cam.position = Vector3(0, 1.7, 6); cam.make_current()
	popup(a, 820, "Into town", func(): _after(r.mode))
func _after(m: String) -> void:
	if m == "forest": day_report()
	else: town()
func day_report() -> void:
	var hl := TownSim.end_day({"mood": 4.0 if Game.last_run.get("boss", false) else 0.0}); town(true); var t: Dictionary = Game.s.town; var a := [Kit.label("Day %d in Ashwick" % t.day, 40, Kit.GOLD, true)]; if hl.is_empty(): a.append(Kit.wrap("Nothing happened. People keep saying so, as if it were a gift.", 22, Kit.DIM))
	var said := {}
	for q in t.get("acts", []): # what your leaders did with the day, with a face to blame
		var v := TownEvents.who(q.a); said[q.log] = 1; if v.is_empty(): a.append(Kit.wrap(q.log, 22)); continue
		var st := Leaders.seat_of(v); var tx := Kit.col([Kit.label(q.title if q.has("title") else ("%s, %s" % [v.name, Leaders.def(st).name.to_lower()] if st != "" else v.name), 21, Kit.GOLD, true), Kit.wrap(q.log, 22)], 2); tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tx.alignment = BoxContainer.ALIGNMENT_CENTER; a.append(Kit.card([Kit.row([portrait(v, 0.7), tx], 16)]))
	for l in hl: if not said.has(l[1]): a.append(Kit.wrap(l[1], 22, Color("ff9a8a") if l[2] else Kit.TEXT))
	if hub: hub.welcome()
	popup(a, 780, "Continue", town_next)
func start_night() -> void: ## see town/night.gd
	if hub == null or hub.nw: return
	if panel: close_panel()
	hub.people(); for c in hub_ui.get_children(): c.queue_free()
	var n := Night.new(); n.setup(hub, self); var g := Control.new(); hub_ui.add_child(g); Kit.fill(g); g.mouse_filter = Control.MOUSE_FILTER_IGNORE; g.draw.connect(func(): _night_hud(g, n)); var tm := Timer.new(); g.add_child(tm); tm.wait_time = 0.05; tm.timeout.connect(g.queue_redraw); tm.start()
func _night_hud(g: Control, n: Night) -> void:
	var c := Vector2(g.size.x / 2, 44); var L := n.left(); g.draw_string_outline(Kit.bold, c + Vector2(-300, 0), "%d still outside" % L, HORIZONTAL_ALIGNMENT_CENTER, 600, 30, 8, Color.BLACK); g.draw_string(Kit.bold, c + Vector2(-300, 0), "%d still outside" % L, HORIZONTAL_ALIGNMENT_CENTER, 600, 30, Kit.GOLD); g.draw_rect(Rect2(c + Vector2(-130, 18), Vector2(260, 12)), Color(0, 0, 0, 0.7)); g.draw_rect(Rect2(c + Vector2(-128, 20), Vector2(256 * n.oil / 100.0, 8)), Color("ffc060") if n.oil > 25 else Color("ff6a4a")); g.draw_string(Kit.body, c + Vector2(-300, 56), "Lamp oil" if not n.lit else "It has stopped", HORIZONTAL_ALIGNMENT_CENTER, 600, 20, Kit.DIM if not n.lit else Color("9ab4d8"))
	for o in n.out: if o.st == 0: _way_to(g, o.p, Color("ffd890"))
	if n.lure.on: _way_to(g, n.lure.p, Color("ffd890")) # it calls like anybody else
func _way_to(g: Control, p: Vector3, col: Color) -> void: ## where a voice is coming from
	var s := hub.cam.unproject_position(p + Vector3.UP); var r := Rect2(Vector2(60, 140), g.size - Vector2(120, 230)); if r.has_point(s): return
	var c := g.size / 2; var d := (s - c).normalized(); if hub.cam.is_position_behind(p): d = -d
	var e := c + d * minf(absf((r.size.x / 2) / d.x) if absf(d.x) > 0.001 else 9999.0, absf((r.size.y / 2) / d.y) if absf(d.y) > 0.001 else 9999.0); var q := d.orthogonal(); g.draw_colored_polygon(PackedVector2Array([e + d * 16, e - d * 8 + q * 11, e - d * 8 - q * 11]), col)
func dark(a: float) -> void: ## everything goes out for a moment
	var r := ColorRect.new(); r.color = Color(0.01, 0.01, 0.02, a); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; ui.add_child(r); Kit.fill(r); var tw := r.create_tween(); tw.tween_property(r, "modulate:a", 0.0, 1.2); tw.tween_callback(r.queue_free)
func night_over(ok: Array, bad: Array) -> void:
	await get_tree().create_timer(1.6).timeout; if hub == null: return
	for q in Game.s.town.queue.duplicate(): if q.k == "walk": Game.s.town.queue.erase(q)
	Game.save(); town(true); tale._morning(ok, bad, false)
# --- panels
func close_panel() -> void: if panel: panel.queue_free(); panel = null; tab = ""; if hub: hub_bar(); hub.people()
func again() -> void: if tab != "": town_panel(tab)
func two(a: Control, b: Control, ra := 1.0, rb := 1.0) -> void: var sa := Kit.scroll(a); var sb := Kit.scroll(b); sa.size_flags_stretch_ratio = ra; sb.size_flags_stretch_ratio = rb; var r := Kit.row([sa, sb], 20); r.size_flags_vertical = Control.SIZE_EXPAND_FILL; body.add_child(r)
func portrait(v: Dictionary, s := 1.0) -> Control:
	if v.has("soul") and Tale.painted(v.soul): return Tale.face(v.soul, 150.0 * s)
	var vc := TextureRect.new(); vc.custom_minimum_size = Vector2(130, 150) * s; vc.size_flags_vertical = Control.SIZE_SHRINK_CENTER; vc.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; vc.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; var vp := SubViewport.new(); vp.size = Vector2i(260, 300); vp.msaa_3d = Viewport.MSAA_4X; vp.own_world_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE; vc.texture = vp.get_texture(); vp.transparent_bg = true; vc.add_child(vp); var a := Actor.new(); vp.add_child(a); a.setup("villager%d" % (int(v.look) % 4)); a.param("tint", Color.from_hsv(v.tint, 0.1, 1.0)); var we := WorldEnvironment.new(); we.environment = Environment.new(); we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; we.environment.ambient_light_color = Color("8f9ab8"); we.environment.ambient_light_energy = 1.7; vp.add_child(we); var l := DirectionalLight3D.new(); vp.add_child(l); l.rotation_degrees = Vector3(-12, 20, 0); l.light_energy = 1.5; l.light_color = Color("ffe6c8"); var c := Camera3D.new(); vp.add_child(c); c.position = Vector3(0.25, 1.62, 1.15); c.rotation_degrees.y = 12; c.fov = 30
	vc.ready.connect(func(): # look the sitter in the face, however tall they are
		for i in 4: await get_tree().process_frame
		if not is_instance_valid(a) or a.skel == null: return
		var hb: int = maxi(0, a.skel.find_bone("head")); var h: Vector3 = (a.skel.global_transform * a.skel.get_bone_global_pose(hb)).origin; c.position = h + Vector3(0.18, 0.06, 0.92); c.look_at(h + Vector3(0, -0.04, 0)))
	return vc
func _p_defend() -> void: ## the field as you see it in a siege: the wall at the top, the trees at the bottom
	var t: Dictionary = Game.s.town; if not sel is String or not (sel.contains(",") or sel.begins_with("w")): sel = "4,1"
	var n := TownSim.nights(); var head := Kit.row([Kit.label("They come tonight" if t.siege else ("No drums yet" if n < 0 else "Siege in %d %s" % [n, "night" if n == 1 else "nights"]), 28, Color("ff7a5a") if n >= 0 else Kit.GOLD, true), _right("%d of %d defenses, %d at their posts" % [t.defs.size(), TownSim.def_cap(), TownSim.ppl().filter(func(v): return v.post != "").size()])]); body.add_child(head)
	var F := Control.new(); F.custom_minimum_size = Vector2(760, 0); F.size_flags_vertical = Control.SIZE_EXPAND_FILL; var cw := 760.0 / 9; var y0 := 128.0
	F.draw.connect(func():
		F.draw_rect(Rect2(0, y0 - 14, 760, F.size.y - y0 + 14), Color(0.11, 0.12, 0.1, 0.75)); for i in 26: F.draw_texture_rect(Kit.tex("glow"), Rect2(fmod(i * 211.0, 700), y0 + fmod(i * 97.0, 330), 120, 60), false, Color(0.2, 0.24, 0.16, 0.25))
		for i in 38: var x := i * 20.0 + 3; var hh := 34.0 + (i * 7) % 3 * 4; F.draw_colored_polygon(PackedVector2Array([Vector2(x, y0 - 12), Vector2(x, y0 - 12 - hh), Vector2(x + 8, y0 - 24 - hh), Vector2(x + 16, y0 - 12 - hh), Vector2(x + 16, y0 - 12)]), Color("4a3a2a") if i % 2 else Color("55432f"))
		F.draw_line(Vector2(0, y0 - 28), Vector2(760, y0 - 28), Color("2b2019"), 5); F.draw_rect(Rect2(348, y0 - 62, 64, 52), Color("6a6a72")); F.draw_rect(Rect2(358, y0 - 50, 44, 40), Color("2b2019"))
		for i in 12: F.draw_colored_polygon(PackedVector2Array([Vector2(12 + i * 68, F.size.y - 2), Vector2(28 + i * 68, F.size.y - 40 - i % 3 * 8), Vector2(44 + i * 68, F.size.y - 2)]), Color("18241a"))
		F.draw_string(Kit.bold, Vector2(0, F.size.y - 12), "They come from the trees", HORIZONTAL_ALIGNMENT_CENTER, 760, 20, Color("a8b49a")))
	var put := func(k: String, p: Vector2, z: float) -> void:
		var d := TownSim.def_at(k); var who := TownSim.posted(k); var on: bool = sel == k; var w: bool = k.begins_with("w"); var b := Button.new(); b.name = "D_" + k.replace(",", "_"); b.position = p - Vector2(z, z) / 2; b.size = Vector2(z, z); _bare(b); b.pressed.connect(func(): Sfx.play("ui"); sel = k; again()); F.add_child(b)
		b.draw.connect(func():
			var R := Rect2(Vector2.ZERO, b.size); if on: b.draw_texture_rect(Kit.tex("glow"), R.grow(16), false, Color(Kit.GOLD, 0.7))
			b.draw_style_box(Kit.box(Color(0.05, 0.05, 0.06, 0.55 if d.is_empty() else 0.8), Kit.GOLD if on else (Color("c79c4a") if not d.is_empty() else Color(0.5, 0.48, 0.4, 0.55)), 2, 8, 0), R)
			if not d.is_empty(): b.draw_texture_rect(Kit.tex(Db.t.defenses[d.k].model), R.grow(-5), false, Color.WHITE if d.hp > 0.05 else Color(0.5, 0.35, 0.35, 0.7)); for i in int(d.lv): b.draw_circle(Vector2(12 + i * 12, 12), 4.5, Kit.GOLD)
			if not d.is_empty() and d.hp < 0.995: b.draw_rect(Rect2(8, z - 13, z - 16, 6), Color.BLACK); b.draw_rect(Rect2(8, z - 13, (z - 16) * d.hp, 6), Color("7fc070") if d.hp > 0.5 else Color("ff7a4a"))
			if d.is_empty() and who.is_empty(): b.draw_string(Kit.bold, Vector2(0, z / 2 + 9), "+", HORIZONTAL_ALIGNMENT_CENTER, z, 28, Color(0.7, 0.68, 0.6, 0.6))
			if not who.is_empty(): var c := Vector2(z - 15, z - 17) if not w else Vector2(z / 2, z / 2); b.draw_circle(c, 14, Color.BLACK); Kit.icon(b, "people", c, 14, Color("7fe0a0") if who.fear <= 70 else Color("ff9a4a")))
	for i in TownSim.wall_posts(): put.call("w%d" % i, Vector2(380 + Siege.spot("w%d" % i).x * cw / 5.0 * 0.92, 28), 50.0)
	for c in 9: for r in 3: put.call("%d,%d" % [c, r], Vector2((c + 0.5) * cw, y0 + 48 + r * 134.0), 80.0)
	var D := Kit.col([], 8); D.size_flags_horizontal = Control.SIZE_EXPAND_FILL; var d := TownSim.def_at(sel); var who := TownSim.posted(sel); var wall: bool = sel.begins_with("w")
	if wall: D.add_child(Kit.label("A post on the wall", 28, Kit.GOLD, true)); D.add_child(Kit.wrap("Out of reach until the wall starts to go. A good place for a bow and a nervous stomach.", 20, Kit.DIM))
	elif d.is_empty():
		D.add_child(Kit.label("Build here", 28, Kit.GOLD, true))
		for k in Db.t.defenses:
			var T: Dictionary = Db.t.defenses[k]; var why := TownSim.def_why(sel, k); var tx := Kit.col([Kit.label(T.name, 22, Kit.TEXT if why == "" else Kit.DIM, true), Kit.wrap(T.desc, 18, Kit.DIM), Kit.cost(TownSim.def_cost(k, 0))], 1); if why != "" and why != "Not enough resources": tx.add_child(Kit.wrap(why, 17, Color("ff9a8a")))
			tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL; var b := _off(Kit.button("Build", func(): TownSim.def_build(sel, k); Sfx.play("heavy", -4); again(), 92, why == ""), why != ""); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; D.add_child(Kit.card([Kit.row([Kit.pic(T.model, 74, why != ""), tx, b], 10)]))
	else:
		var T: Dictionary = Db.t.defenses[d.k]; D.add_child(Kit.row([Kit.pic(T.model, 96), Kit.col([Kit.label(T.name, 27, Kit.GOLD, true), Kit.label("Level %d of 3, %d%% sound" % [d.lv, roundi(d.hp * 100)], 20)], 2)], 12)); D.add_child(Kit.wrap(T.desc, 20, Kit.DIM))
		if d.hp < 0.995: var mc := TownSim.mend_cost(sel); D.add_child(Kit.row([_off(Kit.button("Mend", func(): TownSim.def_mend(sel); Sfx.play("heavy", -8); again(), 130, true), not Game.can(mc)), Kit.cost(mc)], 12))
		if d.lv < 3: var why := TownSim.def_why(sel, d.k); D.add_child(Kit.row([_off(Kit.button("Strengthen", func(): TownSim.def_build(sel, d.k); Sfx.play("heavy", -4); again(), 150, true), why != ""), Kit.cost(TownSim.def_cost(d.k, int(d.lv)))], 12))
	if wall or not d.is_empty():
		D.add_child(Kit.rule()); D.add_child(Kit.label("Who stands here", 24, Kit.GOLD, true)); if not wall: D.add_child(Kit.wrap(Db.t.defenses[d.k].man, 19, Kit.MOON))
		if who.is_empty(): D.add_child(Kit.wrap("No one. People at a post fight beside you, and they can die there.", 20, Kit.DIM))
		else: D.add_child(Kit.wrap("%s, %s. %s" % [who.name, _nerve(who), "Holds a post " + ("very well" if TownSim.grit(who) > 1.4 else ("well" if TownSim.grit(who) > 0.95 else "badly"))], 21))
		D.add_child(Kit.row([Kit.button("Choose someone" if who.is_empty() else "Change", func(): _choose_post(sel), 190, who.is_empty())] + ([Kit.button("Stand down", func(): TownSim.station(who, ""); again(), 150)] if not who.is_empty() else [])))
	if not d.is_empty(): D.add_child(Kit.button("Take it down (half back)", func(): TownSim.def_clear(sel); again(), 230))
	var sc := Kit.scroll(D); var r := Kit.row([F, sc], 20); r.size_flags_vertical = Control.SIZE_EXPAND_FILL; body.add_child(r)
func _nerve(v: Dictionary) -> String: return "terrified" if v.fear > 70 else ("worn out" if v.tired > 70 else ("uneasy" if v.fear > 40 else "steady"))
func _choose_post(k: String) -> void: ## best hands first
	var P := TownSim.ppl().duplicate(); P.sort_custom(func(a, b): return TownSim.grit(a) > TownSim.grit(b)); var a := [Kit.label("Who will stand here?", 32, Kit.GOLD, true), Kit.wrap("They may not come back from it.", 21, Color("ff9a8a"))]
	for v in P: var g := TownSim.grit(v); var b := Kit.button("%s,  %s     %s, %s%s" % [v.name, Db.t.survivor_skills[v.skill].name.to_lower(), "strong" if g > 1.4 else ("able" if g > 0.95 else "weak"), _nerve(v), "     (already posted)" if v.post != "" else ""], func(): TownSim.station(v, k); again(), 0); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size.y = 52; a.append(b)
	popup(a, 780, "No one")
func _raise(k: String) -> void:
	if TownSim.build(k): Sfx.play("heavy"); if hub: hub.rebuild()
	again()
func _work(c: Dictionary, f: Callable) -> void:
	if Game.pay(c): Sfx.play("heavy"); f.call(); Game.save()
	again()
func _best() -> void:
	if Game.wear_best() > 0: Sfx.play("level", -8)
	sel = null; again()
func _job(j: String) -> Control:
	var P := TownSim.ppl(); var ps := P.filter(func(v): return v.job == j); var idle := P.filter(func(v): return v.job == "idle"); var best: Array = idle.filter(func(v): return Db.t.survivor_skills[v.skill].job == j) + idle; var add := Kit.button("Assign", func(): best[0].job = j; Game.save(); again()); add.disabled = idle.is_empty() or j == "idle"; var rem := Kit.button("Remove", func(): ps[0].job = "idle"; Game.save(); again()); rem.disabled = ps.is_empty() or j == "idle"
	for b in [add, rem]: b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.custom_minimum_size.y = 52
	return Kit.card([Kit.label("%s   %d" % [Db.t.jobs[j].name, ps.size()], 25, Kit.TEXT, true), Kit.wrap(Db.t.jobs[j].desc, 19, Kit.DIM), Kit.wrap(", ".join(ps.map(func(v): return v.name)) if ps.size() > 0 else "No one", 19, Kit.MOON), Kit.row([add, rem])])
var slot := ""
func _p_gear() -> void: ## the hero in the middle, what they wear around them, what fits beside them, and the comparison
	var e: Dictionary = Game.hero().equip; var st := Game.stats(); if not (sel is Dictionary and sel.has("traits")): sel = null
	var pick := func(s: String): slot = "" if slot == s and sel == e.get(s) else s; sel = e.get(s); again()
	var side := func(ss: Array) -> Control: return Kit.col(ss.map(func(s): return Kit.col([Kit.tile(e.get(s), s, 104, slot == s, 0, pick.bind(s)), _cap(s.capitalize(), 17, Kit.GOLD if slot == s else Kit.DIM)], 0)), 8)
	var mid := Kit.col([_cap(Game.cls().name, 30, Color("efe3c8")), _cap("Level %d" % Game.hero().level, 19, Kit.GOLD), _doll(), _stats_card(st)], 4); mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var A := Kit.row([side.call(["weapon", "head", "chest", "hands"]), mid, side.call(["legs", "feet", "trinket", "relic"])], 12)
	var inv: Array = Game.s.inv.filter(func(i): return slot == "" or i.slot == slot); inv.sort_custom(func(a, b): return Game.power(a) > Game.power(b)); var g := GridContainer.new(); g.columns = 4 if sel else 7; for k in ["h_separation", "v_separation"]: g.add_theme_constant_override(k, 8)
	for it in inv: var no := not Game.fits(it); g.add_child(Kit.tile(it, "", 96, is_same(sel, it), -1 if no else (1 if Game.power(it) > (Game.power(e[it.slot]) if e.has(it.slot) else 0.0) else 0), func(): sel = it; again()))
	var B := Kit.col([Kit.row([Kit.label("Pack" if slot == "" else {"weapon": "Weapons", "head": "Helms", "chest": "Chest", "hands": "Gloves", "legs": "Legs", "feet": "Boots", "trinket": "Trinkets", "relic": "Relics"}[slot], 28, Kit.GOLD, true), _right("%d of 120" % Game.s.inv.size())]), Kit.wrap("Tap a slot to see only what fits it." if slot == "" else "Tap the slot again to see everything.", 18, Kit.DIM), Kit.scroll(g) if not inv.is_empty() else Kit.wrap("Nothing in the pack fits here yet. The forest has plenty.", 21, Kit.DIM)], 6); B.custom_minimum_size.x = 416; if not sel: B.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	B.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if inv.is_empty(): var f := Control.new(); f.size_flags_vertical = Control.SIZE_EXPAND_FILL; B.add_child(f)
	B.add_child(Kit.row([Kit.button("Wear best", _best, 190, true), Kit.button("More", _gear_more, 130)], 8))
	var r := Kit.row([A, B], 26); r.size_flags_vertical = Control.SIZE_EXPAND_FILL; body.add_child(r)
	if sel: var D := Kit.col([], 8); D.size_flags_horizontal = Control.SIZE_EXPAND_FILL; D.size_flags_vertical = Control.SIZE_EXPAND_FILL; _compare(D, sel, e); r.add_child(D)
func _gear_more() -> void: ## what you rarely need: every number, a clear-out, another class
	var st := Game.stats(); var g := GridContainer.new(); g.columns = 4; g.add_theme_constant_override("h_separation", 26); for q in STATS: g.add_child(Kit.label(q[0], 21, Kit.DIM)); g.add_child(Kit.label(q[2] % (st[q[1]] * q[3]), 22, Kit.TEXT, true))
	popup([Kit.label("Your numbers", 32, Kit.GOLD, true), g, Kit.button("Salvage plain gear", func(): popup([Kit.label("Salvage the plain gear?", 32, Kit.GOLD, true), Kit.wrap("Every Common and Uncommon piece in the pack becomes iron and gold. What you are wearing is safe."), Kit.button("Salvage it", func(): _junk(); sel = null; again(), 0, true)], 560, "Keep it"), 0), Kit.button("Change class", func(): sel = Game.s.cls; close_panel(); classes(), 0)], 640, "Back")
func _cap(t: String, z: int, c := Kit.TEXT) -> Label: var l := Kit.label(t, z, c, true); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; return l
func _right(t: String) -> Label: var l := Kit.label(t, 20, Kit.DIM); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; return l
func _stats_card(st: Dictionary) -> Control:
	var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 14); g.add_theme_constant_override("v_separation", 0)
	for q in STATS.slice(0, 3): var l := Kit.label(q[0], 19, Kit.DIM); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(l); g.add_child(Kit.label(q[2] % (st[q[1]] * q[3]), 19, Kit.TEXT, true))
	return Kit.card([g])
const STATS := [["Health", "max_hp", "%d", 1.0], ["Damage", "power", "%d", 1.0], ["Armor", "armor_t", "%d", 1.0], ["Crit", "crit", "%d%%", 100.0], ["Speed", "move", "%.1f", 1.0]]
func _compare(D: Control, it: Dictionary, e: Dictionary) -> void: ## what wearing it would really do, worked out with every trait, set and skill
	var worn: bool = is_same(e.get(it.slot), it); var c := Kit.rar(it); var name_l := Kit.wrap(it.name + (" +%d" % it.up if it.up > 0 else ""), 25, c.lightened(0.15)); name_l.add_theme_font_override("font", Kit.bold); D.add_child(Kit.row([Kit.tile(it, "", 92), Kit.col([name_l, Kit.label("%s %s, level %d" % [Db.t.rarity[str(int(it.rar))].name, it.slot, it.lvl], 18, Kit.DIM)], 0)], 12)); D.get_child(0).get_child(1).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ok := Game.fits(it); var L := Kit.col([], 3)
	if not worn and ok:
		var a := Game.stats(); var b := Game.stats_with(it); L.add_child(Kit.label("If you wear it", 20, Kit.GOLD, true)); var g := GridContainer.new(); g.columns = 3; g.add_theme_constant_override("h_separation", 18); g.add_theme_constant_override("v_separation", 0)
		for q in STATS:
			var v0: float = a[q[1]] * q[3]; var v1: float = b[q[1]] * q[3]; var dv := v1 - v0; var same := absf(dv) < 0.05; var l := Kit.label(q[0], 20, Kit.DIM); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(l); g.add_child(Kit.label(q[2] % v1, 20, Kit.TEXT, true)); g.add_child(Kit.label("same" if same else ("+" if dv > 0 else "") + (q[2] % dv), 20, Kit.DIM if same else (Color("7fe07a") if dv > 0 else Color("ff7a6a")), true))
		L.add_child(g)
	if not ok: L.add_child(Kit.wrap("The %s cannot use this. It is worth keeping for another class, or salvaging." % Game.cls().name, 20, Color("ff9a8a")))
	for t in it.traits: L.add_child(Kit.wrap(Game.trait_text(t, it.traits[t]), 19, Color("d8c890")))
	if it.get("set", "") != "": var s: Dictionary = Db.t.sets[it.set]; var have := e.values().filter(func(o): return o.get("set", "") == it.set).size(); L.add_child(Kit.wrap("%s set, wearing %d" % [s.name, have], 20, Color("8ab4ff"))); L.add_child(Kit.wrap("2 pieces: %s" % s.two_desc, 18, Color("8ab4ff") if have >= 2 else Kit.DIM)); L.add_child(Kit.wrap("4 pieces: %s" % s.four_desc, 18, Color("8ab4ff") if have >= 4 else Kit.DIM))
	if not worn and e.has(it.slot): L.add_child(Kit.wrap("Worn now: %s" % e[it.slot].name, 19, Kit.rar(e[it.slot]))); for t in e[it.slot].traits: L.add_child(Kit.wrap(Game.trait_text(t, e[it.slot].traits[t]), 17, Kit.DIM))
	D.add_child(Kit.scroll(L))
	if worn: D.add_child(Kit.row([Kit.label("You are wearing this", 21, Color("7fe07a"), true), _right("")])); return
	var w := Kit.button("Wear", func(): Game.equip(it); slot = it.slot; Sfx.play("heavy", -8); again(), 0, true); w.disabled = not ok; w.size_flags_horizontal = Control.SIZE_EXPAND_FILL; D.add_child(Kit.row([w, Kit.button("Salvage", func(): Game.salvage(it); sel = null; Game.save(); again(), 130)], 8))
func _doll() -> Control: ## the hero as they look now. Drag to turn
	var vc := SubViewportContainer.new(); vc.custom_minimum_size = Vector2(340, 330); vc.size_flags_vertical = Control.SIZE_EXPAND_FILL; vc.stretch = true; var vp := SubViewport.new(); vp.own_world_3d = true; vp.transparent_bg = true; vp.msaa_3d = Viewport.MSAA_2X; vc.add_child(vp); var a := Actor.new(); vp.add_child(a); a.setup(Game.cls().model); if Game.hero().equip.has("weapon"): a.weapon(Game.hero().equip.weapon.base)
	var we := WorldEnvironment.new(); we.environment = Environment.new(); we.environment.background_mode = Environment.BG_COLOR; we.environment.background_color = Color(0, 0, 0, 0); we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; we.environment.ambient_light_color = Color("8f9ab8"); we.environment.ambient_light_energy = 0.9; vp.add_child(we)
	for q in [[Vector3(-25, 30, 0), 1.7, "ffe2b8"], [Vector3(-10, -140, 0), 1.6, "7f9fe8"]]: var l := DirectionalLight3D.new(); vp.add_child(l); l.rotation_degrees = q[0]; l.light_energy = q[1]; l.light_color = Color(q[2])
	var hm: bool = Game.s.cls == "horseman"; var c := Camera3D.new(); vp.add_child(c); c.position = Vector3(0, 1.3 if not hm else 1.6, 5.2 if not hm else 8.0); c.rotation_degrees.x = -3; c.fov = 28; a.rotation.y = -0.55; vc.gui_input.connect(func(ev): if ev is InputEventScreenDrag or ev is InputEventMouseMotion and ev.button_mask != 0: a.rotation.y += ev.relative.x * 0.012)
	return vc
func _junk() -> void:
	for i in Game.s.inv.duplicate(): if i.rar < 2: Game.salvage(i)
	Game.save()
func _bare(b: Button) -> void: for st in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
func _off(b: Button, off: bool) -> Button: b.disabled = off; return b
func _p_rivals() -> void:
	var R: Array = Game.s.town.rivals; var A := Kit.col([], 10); var map := Control.new(); map.custom_minimum_size = Vector2(600, 520)
	map.draw.connect(func():
		var c := Vector2(300, 260); map.draw_circle(c, 235, Color("12141b")); for i in 4: map.draw_arc(c, 60 + i * 58, i, i + TAU * 0.86, 60, Color("2f3340"), 5, true)
		for r in R: var p := c + Vector2.from_angle(r.ang) * 175; map.draw_polyline([c, c.lerp(p, 0.5) + Vector2.from_angle(r.ang + 1.57) * 26, p], Color("5a4a3a"), 4, true); map.draw_circle(p, 9 + r.strength * 3, Color("b3202c") if r.grudge > 60 else (Color("c9a04a") if r.grudge > 25 else Color("6ab07a"))); map.draw_string(Kit.bold, p + Vector2(-90, 38), r.name, HORIZONTAL_ALIGNMENT_CENTER, 180, 21, Kit.TEXT)
		map.draw_circle(c, 17, Kit.GOLD); map.draw_string(Kit.bold, c + Vector2(-80, 42), "Ashwick", HORIZONTAL_ALIGNMENT_CENTER, 160, 24, Kit.TEXT))
	if R.is_empty(): A.add_child(Kit.wrap("No rival towns yet. When people leave Ashwick angry, they do not go far. No one does.", 24, Kit.DIM))
	for r in R:
		var bs := Kit.row([Kit.button("Gift (15 food, 15 gold)", func(): note(TownSim.rival_act(r, "gift"))), Kit.button("Trade (25 gold)", func(): note(TownSim.rival_act(r, "trade"))), Kit.button("Raid", func(): go({"biome": "pines", "mode": "raid", "rival": r}))]); if r.ask == "rejoin": bs.add_child(Kit.button("Let them home", func(): note(TownSim.rival_act(r, "rejoin")), 0, true))
		bs.get_child(1).disabled = r.grudge > 60; A.add_child(Kit.card([Kit.label(r.name, 28, Color("efe3c8"), true), Kit.label("Led by %s. %d people." % [r.leader.name, r.pop], 21), Kit.label("Grudge: %s" % ("bitter" if r.grudge > 60 else ("wary" if r.grudge > 25 else "fading")), 21, Kit.DIM), Kit.bar(r.grudge, 100, Color("b3202c")), bs]))
	two(map, A, 0.8, 1.2)
func note(s: String) -> void: again(); popup([Kit.wrap(s, 25)], 560, "So be it")
const SCENES := {"intro": "The first morning", "night": "When the lamps go out", "caller": "The one who calls", "grey": "The gray lady", "counter": "The thin man", "siege": "The wall", "burial": "On the hill", "wedding": "The wedding", "note": "The notebook", "box": "The box", "told": "What you told her", "funeral": "The other funeral", "straight": "The straight road", "fall": "The morning after"}
func _p_codex() -> void:
	var L := Kit.col([], 6); var D := Kit.col([], 12); var cats := {}; for k in Db.t.lore: var c: String = Db.t.lore[k].cat; if not cats.has(c): cats[c] = []
	for k in Db.t.lore: cats[Db.t.lore[k].cat].append(k)
	L.add_child(Kit.label("%d of %d fragments" % [Game.s.codex.size(), Db.t.lore.size()], 23, Kit.DIM))
	if Way.on(): var nb := Kit.button("Thorne's Notebook", func(): sel = "note"; again(), 0, sel is String and sel == "note"); L.add_child(nb)
	if not (sel is String and (Game.s.codex.has(sel) or sel == "note")): var ks: Array = Game.s.codex.keys().filter(func(q): return Db.t.lore.has(q)); if not ks.is_empty(): sel = ks[-1] # open at the newest page
	for c in cats: var got: Array = cats[c].filter(func(q): return Game.s.codex.has(q)); L.add_child(Kit.row([Kit.label(c, 26, Kit.GOLD if not got.is_empty() else Kit.DIM, true), _right("%d of %d" % [got.size(), cats[c].size()])])); for k in got: var b := Kit.button(Db.t.lore[k].name, func(): sel = k; again(), 0, sel == k); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size.y = 48; L.add_child(b)
	L.add_child(Kit.label("Seen again", 26, Kit.GOLD, true))
	for k in SCENES: if k == "intro" or Story.seen(k): var b := Kit.button(SCENES[k], func(): Story.play(ui, k), 0); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size.y = 48; L.add_child(b)
	if sel is String and sel == "note": tale.notebook(D)
	elif sel is String and Db.t.lore.has(sel): var e: Dictionary = Db.t.lore[sel]; D.add_child(Kit.label(e.name, 38, Color("efe3c8"), true)); D.add_child(Kit.label("%s. Found on day %d." % [e.cat, Game.s.codex[sel]], 20, Kit.DIM)); D.add_child(Kit.page(e.text))
	else: D.add_child(Kit.wrap("Relics in the forest, the dying words of its lords, and the secrets your own people keep. Every fragment is part of one question: why does every road return?", 25, Kit.DIM))
	two(L, D, 0.7, 1.3)
func _p_settings() -> void:
	var s: Dictionary = Game.s.settings; var A := Kit.col([], 10)
	var opt := func(n: String, k: String, d, o: Array):
		var r := Kit.row([], 8); var l := Kit.label(n, 25, Kit.TEXT, true); l.custom_minimum_size.x = 260; r.add_child(l); for x in o: r.add_child(Kit.button(x[0], func(): s[k] = x[1]; apply_settings(); Game.save(); again(), 130, is_equal_approx(float(s.get(k, d)), float(x[1]))))
		A.add_child(r)
	opt.call("Graphics", "gfx", 1, [["Low", 0], ["Medium", 1], ["High", 2]]); opt.call("Ray tracing (Medium and High)", "rt", 1, [["Off", 0], ["On", 1]]); opt.call("Smooth frame rate", "auto", true, [["Automatic", true], ["Fixed", false]]); opt.call("Show frame rate", "fps", false, [["Off", false], ["On", true]]); opt.call("Vibration", "buzz", true, [["Off", false], ["On", true]]); opt.call("Music", "music", 0.7, [["Off", 0.0], ["Quiet", 0.35], ["Normal", 0.7], ["Loud", 1.0]]); opt.call("Voices", "voice", 1.0, [["Off", 0.0], ["Quiet", 0.45], ["Normal", 1.0]]); opt.call("Sound", "sfx", 0.9, [["Off", 0.0], ["Quiet", 0.45], ["Normal", 0.9]]); opt.call("Screen shake", "shake", 1.0, [["Off", 0.0], ["Half", 0.5], ["Full", 1.0]]); opt.call("Damage numbers", "nums", 1, [["Off", 0], ["Big hits", 1], ["All", 2]]); opt.call("Button size", "btn", 1.0, [["Small", 0.88], ["Normal", 1.0], ["Large", 1.12]]); opt.call("Handedness", "left", false, [["Right", false], ["Left", true]])
	A.add_child(Kit.row([Kit.button("Performance report", func(): var tx := Perf.report(); popup([Kit.label("Performance report", 34, Kit.GOLD, true), Kit.wrap(tx, 21), Kit.button("Copy", func(): DisplayServer.clipboard_set(tx), 0, true)], 720), 340), Kit.label("How the last three runs ran on this phone. Nothing is sent anywhere.", 20, Kit.DIM)], 14))
	A.add_child(Kit.wrap("Icons from Game-icons.net by Lorc, Delapouite and contributors, CC BY 3.0, recolored. Scenes painted with DreamShaper XL and read by Kokoro, both computer made.", 18, Kit.DIM))
	A.add_child(Kit.button("Erase save and start over", func(): popup([Kit.label("Erase everything?", 34, Color("ff6a5a"), true), Kit.wrap("Heroes, gear, town and Codex will be gone for good."), Kit.button("Erase it all", func(): Game.new_game(); Game.save(); sel = null; title())], 560, "Keep my save"), 340)); body.add_child(Kit.scroll(A))

# --- 1.7: who walks with you, and the house
func party() -> Control: ## two buttons on the road screen: a person and a beast
	var m := Company.mate(); var q := Company.beast(); var ks := []
	for w in [["people", "With you: %s, %s" % [m.name, Company.aid_of(m).name] if not m.is_empty() else "Take a survivor with you", "mate"], ["ride", "Beast: %s, level %d" % [q.name, q.lv] if not q.is_empty() else "Take a beast with you", "beast"]]:
		var b := Kit.button(w[1], func(): choose_party(w[2]), 480); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; for st in ["normal", "hover", "pressed", "disabled"]: var bx := Kit.btn_box({"pressed": "btn_dn", "disabled": "btn_off"}.get(st, "btn")); bx.content_margin_left = 58; b.add_theme_stylebox_override(st, bx)
		b.draw.connect(func(): Kit.icon(b, w[0], Vector2(33, b.size.y / 2), 20, Kit.GOLD)); if w[2] == "beast": _off(b, Game.s.town.beasts.is_empty())
		ks.append(b)
	var r := Kit.row(ks, 16); r.alignment = BoxContainer.ALIGNMENT_CENTER; return r
func choose_party(k: String) -> void:
	var L := Kit.col([], 7); var t: Dictionary = Game.s.town; var set_ := func(id: int): t[k] = id; Game.save(); roads()
	L.add_child(Kit.button("Go alone" if k == "mate" else "Leave them all in the kennel", func(): set_.call(0), 0, int(t[k]) == 0))
	if k == "mate":
		var P := TownSim.ppl().duplicate(); P.sort_custom(func(x, y): return House.close(x) > House.close(y))
		for v in P:
			var ab: Dictionary = Company.aid_of(v); var w := Company.why(v); var b := Kit.button("Choose" if w == "" else w.capitalize(), func(): set_.call(int(v.id)), 130, int(t.mate) == int(v.id)); _off(b, w != ""); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var tx := Kit.col([Kit.label("%s, %s" % [v.name, Db.t.survivor_skills[v.skill].name.to_lower()], 24, Kit.TEXT, true), Kit.wrap("%s. %s" % [ab.name, ab.desc], 19, Color("9fe8b8")), Kit.label("%s    holds a fight %s" % [House.word(v), "well" if TownSim.grit(v) > 1.1 else ("badly" if TownSim.grit(v) < 0.65 else "well enough")], 18, Kit.DIM)], 1); tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL; L.add_child(Kit.card([Kit.row([tx, b], 12)]))
	else:
		for q in t.beasts: var kd: Dictionary = Db.t.beasts[q.kind]; var b := Kit.button("Choose" if q.hurt <= 0 else "Hurt", func(): set_.call(int(q.id)), 130, int(t.beast) == int(q.id)); _off(b, q.hurt > 0); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; var tx := Kit.col([Kit.label("%s, %s" % [q.name, kd.name], 24, Kit.TEXT, true), Kit.wrap("Level %d. %s. %s" % [q.lv, kd.perk, kd.desc], 19, Color("ffd8a0"))], 1); tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL; L.add_child(Kit.card([Kit.row([tx, b], 12)]))
	var foot := "They do no work in town today, and if they fall and nobody lifts them, they are gone for good." if k == "mate" else "Your beast fights in sieges too. It is never killed, but it can be hurt."
	popup([Kit.label("Who walks with you?" if k == "mate" else "Which beast?", 36, Kit.GOLD, true), Kit.wrap(foot, 20, Kit.DIM), L], 860, "Back", roads, false)
func _house() -> void:
	var h := House.h(); var d := House.d(); var lv := House.lv(); var R := Kit.col([Kit.label(d.levels[lv].name, 32, Color("efe3c8"), true), Kit.wrap(d.levels[lv].desc, 20, Kit.DIM)], 8)
	if lv < 3: var nx: Dictionary = d.levels[lv + 1]; var b := Kit.button("Rebuild" if lv == 0 else "Build on", func(): House.raise_(); again(), 150, House.can_raise()); _off(b, not House.can_raise()); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; var tx := Kit.col([Kit.label("Next: %s" % nx.name, 22, Kit.GOLD, true), Kit.wrap(nx.desc, 18, Kit.DIM), Kit.cost(nx.cost)], 3); tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL; R.add_child(Kit.card([Kit.row([tx, b], 12)], Kit.GOLD))
	var sp := House.spouse(); if not sp.is_empty(): R.add_child(Kit.wrap("%s lives here with you: +5%% health, and a fire already lit." % sp.name, 20, Color("f0a8b0")))
	elif h.get("grief", 0) > 0: R.add_child(Kit.wrap("The house is very quiet. You deal 6% less damage for a few days.", 20, Color("ff9a8a")))
	if lv > 0:
		R.add_child(Kit.label("Furniture", 24, Kit.GOLD, true)); var g := GridContainer.new(); g.columns = 2; for q in ["h_separation", "v_separation"]: g.add_theme_constant_override(q, 8)
		for k in d.items:
			var i: Dictionary = d.items[k]; var shut: bool = lv < int(d.slots[i.slot]); var got: bool = k in h.owned; var on: bool = h.items.get(i.slot, "") == k; var c := Kit.col([Kit.label(i.name, 21, Kit.TEXT if not shut else Kit.DIM, true), Kit.label(i.eff, 18, Kit.MOON if not shut else Kit.DIM)], 3); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if shut: c.add_child(Kit.label("Needs %s" % d.levels[int(d.slots[i.slot])].name.to_lower(), 17, Kit.DIM))
			elif not got: c.add_child(Kit.cost(i.cost))
			var b := Kit.button("In place" if on else ("Use" if got else "Make"), func(): House.place(k); again(), 0, not on and not shut and (got or Game.can(i.cost))); _off(b, on or shut or not got and not Game.can(i.cost)); b.custom_minimum_size.y = 44; c.add_child(b); var cd := Kit.card([c], Kit.GOLD if on else Kit.EDGE); cd.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(cd)
		R.add_child(g); R.add_child(Kit.label("Trophies   %d of %d hooks" % [h.trophies.size(), House.hooks()], 24, Kit.GOLD, true)); var sl: Dictionary = Game.s.stats.get("slain", {}); var tr := [];
		for k in d.trophies:
			if not sl.has(k): continue
			var on: bool = k in h.trophies; var b := Kit.button("%s  %s" % [(Db.t.bosses if Db.t.bosses.has(k) else Db.t.enemies)[k].name, d.trophies[k][1]], func(): House.hang(k); again(), 0, on); _off(b, not on and h.trophies.size() >= House.hooks()); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size.y = 46; b.add_theme_font_size_override("font_size", 19); tr.append(b)
		if tr.is_empty(): R.add_child(Kit.wrap("Kill a boss, or the master of a hollow tree, and you can hang its head here.", 19, Kit.DIM))
		for b in tr: R.add_child(b)
		R.add_child(Kit.label("Armor stand", 24, Kit.GOLD, true))
		if lv < 2: R.add_child(Kit.wrap("Needs a proper house.", 19, Kit.DIM))
		else:
			R.add_child(Kit.wrap("Whatever stands here lends you half of its traits." if h.stand.is_empty() else "%s lends you half of its traits." % h.stand.name, 19, Kit.DIM if h.stand.is_empty() else Kit.rar(h.stand)))
			if not h.stand.is_empty(): R.add_child(Kit.button("Take it down", func(): House.show({}); again(), 200))
			var A: Array = Game.s.inv.filter(func(i): return i.slot != "weapon"); A.sort_custom(func(x, y): return x.rar > y.rar); R.add_child(Kit.flow(A.slice(0, 12).map(func(i): return Kit.tile(i, "", 76, false, 0, func(): House.show(i); again())), 6))
	two(_room(), R, 1.15, 1.0)
func _view(sz: Vector2) -> Array: ## a small lit stage for menu pictures: [container, viewport]
	var vc := SubViewportContainer.new(); vc.custom_minimum_size = sz; vc.size_flags_vertical = Control.SIZE_EXPAND_FILL; vc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; vc.stretch = true; var vp := SubViewport.new(); vp.own_world_3d = true; vp.msaa_3d = Viewport.MSAA_2X; vc.add_child(vp)
	var we := WorldEnvironment.new(); we.environment = Environment.new(); we.environment.background_mode = Environment.BG_COLOR; we.environment.background_color = Color("0b0c12"); we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; we.environment.ambient_light_color = Color("6a72a0"); we.environment.ambient_light_energy = 0.55; we.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC; vp.add_child(we); RenderingServer.global_shader_parameter_set("player_pos", Vector3(0, -90, 0)); return [vc, vp]
func _slab(vp: Node, p: Vector3, sz: Vector3, col: String) -> void: var m := MeshInstance3D.new(); var bx := BoxMesh.new(); bx.size = sz; m.mesh = bx; var mt := StandardMaterial3D.new(); mt.albedo_color = Color(col); mt.roughness = 0.95; m.material_override = mt; m.position = p; vp.add_child(m)
func _room() -> Control: ## the inside of the house as it stands today, and whoever is in it
	var q := _view(Vector2(430, 430)); var vp: SubViewport = q[1]; var h := House.h(); var lv := House.lv(); var c := Camera3D.new(); vp.add_child(c); c.fov = 38
	var put := func(n: String, p: Vector3, ry := 0.0, sc := 1.0) -> Node3D: var m := Models.inst(n); vp.add_child(m); m.position = p; m.rotation.y = ry; m.scale = Vector3.ONE * sc; return m
	if lv == 0:
		_slab(vp, Vector3(0, -0.1, 0), Vector3(30, 0.2, 30), "20241c"); put.call("b_ruin", Vector3.ZERO, 0.5); put.call("b_ruin", Vector3(0.4, 0, -4), -0.7, 0.8); var s := DirectionalLight3D.new(); vp.add_child(s); s.rotation_degrees = Vector3(-35, 40, 0); s.light_color = Color("a8bcff"); s.light_energy = 1.3; c.position = Vector3(0, 5.5, 12.5); c.look_at_from_position(c.position, Vector3(0, 1.0, 0)); return q[0]
	for i in 11: _slab(vp, Vector3(-3.6 + i * 0.72, -0.06, 0), Vector3(0.69, 0.12, 6.2), ["4a3422", "533b27", "443020"][i % 3])
	var wl: String = ["", "5a5248", "6e6452", "77694e"][lv]; _slab(vp, Vector3(0, 1.9, -3.1), Vector3(8, 3.8, 0.2), wl); _slab(vp, Vector3(-4.0, 1.9, 0), Vector3(0.2, 3.8, 6.2), wl); for x in [-3.85, -1.3, 1.3, 3.85]: _slab(vp, Vector3(x, 1.9, -2.96), Vector3(0.18, 3.8, 0.14), "34241a")
	_slab(vp, Vector3(0, 3.7, -2.95), Vector3(8, 0.2, 0.18), "34241a"); _slab(vp, Vector3(-3.87, 3.7, 0), Vector3(0.18, 0.2, 6.2), "34241a")
	var at := {"bed": [Vector3(2.9, 0, -1.6), 0.0, 1.0], "hearth": [Vector3(0, 0, -2.75), 0.0, 0.95], "table": [Vector3(0.7, 0, 1.3), 0.25, 0.9], "corner": [Vector3(-2.6, 0, -2.6), 0.0, 1.0], "side": [Vector3(-3.55, 0, 0.6), PI / 2, 1.0], "floor": [Vector3(-0.5, 0.01, -0.3), 0.0, 1.15]}
	for s in h.items: var it: Dictionary = House.d().items.get(h.items[s], {}); if not it.is_empty(): var m: Node3D = put.call(it.model, at[s][0], at[s][1], at[s][2]); if it.has("tint"): for mi: MeshInstance3D in Models.meshes(m): mi.set_instance_shader_parameter("tint", Color(it.tint))
	var W := [Vector3(1.35, 2.75, -2.9), Vector3(-1.35, 2.75, -2.9), Vector3(2.75, 2.75, -2.9), Vector3(-2.75, 2.95, -2.9), Vector3(-3.85, 2.7, -1.0), Vector3(-3.85, 2.7, 1.9)]
	for i in h.trophies.size():
		var k: String = h.trophies[i]; var ry := 0.0 if i < 4 else PI / 2; put.call("f_plaque", W[i], ry, 0.95); var mo: String = (Db.t.bosses if Db.t.bosses.has(k) else Db.t.enemies)[k].model; var sp := Sprite3D.new(); sp.texture = Kit.tex("h_" + mo); sp.pixel_size = 0.0068; sp.position = W[i] + Vector3(sin(ry), 0, cos(ry)) * 0.13; sp.rotation.y = ry; sp.modulate = Color(0.95, 0.88, 0.8); vp.add_child(sp)
	if lv >= 2: var st: Node3D = put.call("f_stand", Vector3(-3.3, 0, 2.3), 1.1); if not h.stand.is_empty(): for mi: MeshInstance3D in Models.meshes(st): mi.set_instance_shader_parameter("tint", Kit.rar(h.stand).lightened(0.35))
	var folk := [[Game.cls().model, Vector3(1.9, 0, 0.6), -0.5, null]]; var sp2 := House.spouse(); if not sp2.is_empty(): folk.append(["villager%d" % (int(sp2.look) % 4), Vector3(0.75, 0, -1.3), 0.5, sp2.tint])
	for v in TownSim.ppl(): if v.id is int and v.id == int(h.guest) and int(h.guest) != 0: folk.append(["villager%d" % (int(v.look) % 4), Vector3(-1.7, 0, 1.6), 0.7, v.tint])
	for f in folk: if f[0] != "horseman": var a := Actor.new(); vp.add_child(a); a.setup(f[0], 0.92); a.position = f[1]; a.rotation.y = f[2]; if f[3] != null: a.param("tint", Color.from_hsv(f[3], 0.12, 1.0))
	var be := Company.beast(); if not be.is_empty(): var a := Actor.new(); vp.add_child(a); a.setup(Db.t.beasts[be.kind].model); Company.dress(a, Db.t.beasts[be.kind], 0.62); a.position = Vector3(-1.6, 0, 0.2); a.rotation.y = 0.9
	var fire := OmniLight3D.new(); vp.add_child(fire); fire.position = Vector3(0, 1.0, -1.7); fire.light_color = Color("ff9a50"); fire.omni_range = 9; fire.light_energy = 3.4 if h.items.has("hearth") else 0.6; var lamp := OmniLight3D.new(); vp.add_child(lamp); lamp.position = Vector3(1.0, 3.4, 1.8); lamp.light_color = Color("ffd8a0"); lamp.omni_range = 11; lamp.light_energy = 1.2 + 0.5 * lv
	c.look_at_from_position(Vector3(5.0, 5.8, 10.6), Vector3(-0.75, 1.25, -0.6)); return q[0]
func _kennel() -> void:
	var t: Dictionary = Game.s.town; var L := Kit.col([], 7); if sel == null and not t.beasts.is_empty(): sel = t.beasts[0]
	if TownSim.lvl("kennel") == 0: L.add_child(Kit.wrap("There is no kennel yet. One beast can sleep by the gate. Build a kennel for more.", 20, Kit.DIM))
	for q in t.beasts: var b := Kit.button("%s   %s, level %d%s" % [q.name, Db.t.beasts[q.kind].name, q.lv, "   hurt" if q.hurt > 0 else ("   hungry" if q.fed < 40 else "")], func(): sel = q; again(), 0, q == sel); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size.y = 56; L.add_child(b)
	if t.beasts.is_empty(): L.add_child(Kit.wrap("Look for a den in the forest once the horde is gone: green on the map. Fight what comes out until it wavers, then stand close and hold Attack. It costs 8 food.", 21))
	var eat := 0; for q in t.beasts: eat += int(Db.t.beasts[q.kind].eat)
	if eat > 0: L.add_child(Kit.label("They eat %d food a day" % eat, 20, Kit.DIM))
	var D := Kit.col([], 9)
	if sel is Dictionary and sel.has("kind"):
		var q: Dictionary = sel; var k: Dictionary = Db.t.beasts[q.kind]; var w := _view(Vector2(380, 300)); var vp: SubViewport = w[1]; _slab(vp, Vector3(0, -0.1, 0), Vector3(14, 0.2, 14), "2a261e"); var a := Actor.new(); vp.add_child(a); a.setup(k.model); Company.dress(a, k); a.rotation.y = 0.75; for l in [[Vector3(-35, 35, 0), 1.7, "ffe0b0"], [Vector3(-15, -140, 0), 1.2, "7f9fe8"]]: var dl := DirectionalLight3D.new(); vp.add_child(dl); dl.rotation_degrees = l[0]; dl.light_energy = l[1]; dl.light_color = Color(l[2])
		var c := Camera3D.new(); vp.add_child(c); c.fov = 34; c.look_at_from_position(Vector3(0, 2.0, 6.2), Vector3(0, 1.0, 0)); D.add_child(w[0]); w[0].size_flags_vertical = Control.SIZE_FILL
		D.add_child(Kit.label(q.name, 32, Color("efe3c8"), true)); D.add_child(Kit.label("%s, level %d%s" % [k.name, q.lv, ", can be ridden" if int(k.ride) else ""], 22, Kit.GOLD)); D.add_child(Kit.wrap(k.desc, 20, Kit.DIM)); D.add_child(Kit.wrap("While it walks with you: %s." % k.perk, 20, Kit.MOON))
		for s in [["Fed", q.fed, 100.0, "c87a4a"], ["Growth", q.xp if q.lv < 10 else 1.0, 40.0 + 25 * int(q.lv) if q.lv < 10 else 1.0, "5aa870"]]: var l := Kit.label(s[0], 19); l.custom_minimum_size.x = 82; D.add_child(Kit.row([l, Kit.bar(s[1], s[2], Color(s[3]), 13)]))
		if q.hurt > 0: D.add_child(Kit.wrap("Hurt. Back on its feet in %d %s." % [q.hurt, "day" if q.hurt == 1 else "days"], 20, Color("ff9a8a")))
		var on: bool = int(t.beast) == int(q.id); D.add_child(Kit.row([Kit.button("Walks with you" if on else "Take it with you", func(): t.beast = 0 if on else int(q.id); Game.save(); again(), 210, on), Kit.button("Let it go", func(): popup([Kit.label("Let %s go?" % q.name, 30, Kit.GOLD, true), Kit.wrap("It will not come back."), Kit.button("Open the gate for it", func(): t.beasts.erase(q); sel = null; Game.save(); again())], 560, "Keep it"), 130)]))
	two(L, D, 0.9, 1.1)

# --- 1.8: the town is the menu
func hub_bar() -> void: ## as little as the town needs: who you are, what is running out, and the road
	for c in hub_ui.get_children(): c.queue_free()
	var t: Dictionary = Game.s.town; var me := Button.new(); me.name = "Me"; _bare(me); me.position = Vector2(18, 14); me.size = Vector2(108, 108); me.pressed.connect(func(): Sfx.play("ui"); enter("you")); hub_ui.add_child(me); var hd := Game.hero(); var better: bool = Game.SLOTS.any(func(s): return Game.s.inv.any(func(i): return i.slot == s and Game.fits(i) and Game.power(i) > (Game.power(hd.equip[s]) if hd.equip.has(s) else 0.0)))
	me.draw.connect(func():
		var c := Vector2(54, 54); me.draw_circle(c, 48, Color(0.02, 0.02, 0.03, 0.7)); me.draw_texture_rect(Kit.tex("medal"), Rect2(2, 2, 104, 104), false); me.draw_texture_rect(Kit.tex("h_" + Game.cls().model), Rect2(17, 17, 74, 74), false); me.draw_arc(c, 46, -PI / 2, -PI / 2 + TAU * clampf(hd.xp / Game.xp_need(hd.level), 0, 1), 40, Kit.GOLD, 4, true)
		me.draw_circle(c + Vector2(36, 36), 17, Color("14151b")); me.draw_string(Kit.bold, c + Vector2(20, 43), "%d" % hd.level, HORIZONTAL_ALIGNMENT_CENTER, 32, 20, Kit.GOLD); if better: me.draw_circle(c + Vector2(36, -36), 9, Color("14151b")); me.draw_circle(c + Vector2(36, -36), 7, Color("7fe07a")))
	var top := Kit.row([Kit.label("Day %d" % t.day, 24, Kit.GOLD, true), Kit.chip("food", "%d" % Game.res("food"), Color("e09a6a") if Game.res("food") >= TownSim.food_need() else Color("ff6a5a"), 32), Kit.chip("water", "%d" % Game.res("water"), Color("8ac0f0") if Game.res("water") >= TownSim.water_need() else Color("ff6a5a"), 32)], 18); if t.sanity < 50: top.add_child(Kit.label("Sanity %d" % t.sanity, 23, Color("ff6a5a"), true))
	var pc := PanelContainer.new(); pc.add_theme_stylebox_override("panel", Kit.plate("card", 10)); pc.add_child(top); pc.position = Vector2(140, 24); hub_ui.add_child(pc)
	if TownSim.nights() >= 0: var dp := Kit.button("They come tonight" if t.siege else "Siege in %d %s" % [TownSim.nights(), "night" if TownSim.nights() == 1 else "nights"], func(): enter("walls"), 0, true); dp.custom_minimum_size.y = 50; dp.position = Vector2(140, 84); hub_ui.add_child(dp)
	var mp := Kit.button("", places, 84); mp.name = "Places"; mp.custom_minimum_size = Vector2(84, 76); mp.draw.connect(func(): Kit.icon(mp, "rivals", mp.size / 2, 32, Kit.GOLD)); hub_ui.add_child(mp); mp.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 20); mp.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var go := Kit.button("Take a road out" if not t.siege else "To the wall", func(): roads(), 250, true); go.custom_minimum_size.y = 76; hub_ui.add_child(go); go.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 24); go.grow_horizontal = Control.GROW_DIRECTION_BEGIN; go.grow_vertical = Control.GROW_DIRECTION_BEGIN
	near_btn = Kit.button("", func(): near_open(), 340, true); near_btn.custom_minimum_size.y = 80; near_btn.add_theme_font_size_override("font_size", 27); near_btn.visible = false; hub_ui.add_child(near_btn); near_btn.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24); near_btn.grow_vertical = Control.GROW_DIRECTION_BEGIN; near_btn.grow_horizontal = Control.GROW_DIRECTION_BOTH
func near_text() -> String: ## what the one button would do from here
	if hub.arguing: return "Settle it"
	if not hub.chair.is_empty() and hub.beside.is_empty(): return "Sit in %s's place" % Souls.first(hub.chair)
	if not hub.duty.is_empty(): return TownWork.title(hub.duty)
	if not hub.beside.is_empty(): return "Learn from %s" % hub.beside.v.name.split(" ")[0] if hub.beside.has("teach") else "Speak with %s" % hub.beside.v.name.split(" ")[0]
	match hub.near:
		"": return ""
		"gate": return "Open the gate"
		"board": return "Read the town board"
		"house": return "Go home"
		"walls": return "See to the defenses"
		"farm", "graveyard", "well", "stage": return "Visit the %s" % Db.t.buildings[hub.near].name.to_lower() if TownSim.lvl(hub.near) > 0 else "Build: %s" % Db.t.buildings[hub.near].name
	return "Enter the %s" % Db.t.buildings[hub.near].name.to_lower() if TownSim.lvl(hub.near) > 0 else "Build: %s" % Db.t.buildings[hub.near].name
func near_open() -> void:
	if hub == null: return
	if hub.arguing: quarrel_popup(); return
	if not hub.chair.is_empty() and hub.beside.is_empty(): tale.chair(hub.chair); return
	if not hub.duty.is_empty(): duty_popup(hub.duty); return
	if not hub.beside.is_empty():
		var pq := Promises.of(hub.beside.v); if not pq.is_empty() and not pq.on: promise(hub.beside.v, pq); return
		if hub.beside.has("teach"): enter(hub.beside.teach)
		else: talk(hub.beside.v)
		return
	if hub.near == "gate": roads()
	elif hub.near != "": enter(hub.near)
func talk(v: Dictionary) -> void: ## a word in the street, and what might come of it
	Sfx.play("ui", -4); var said := TownEvents.talk(v); var tx := Kit.col([Kit.wrap("\"%s\"" % said, 26), Kit.label(House.word(v), 21, Color("f0a8b0"), true), Kit.wrap("%s, %s" % [Db.t.survivor_skills[v.skill].name, Db.t.flaws[v.flaw].name.to_lower()], 20, Kit.DIM)], 6); tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var gb := _off(Kit.button("Give a gift (3 cloth, 6 gold)" if not House.gave() else "One gift a day", func(): if House.gift(v): Sfx.play("pickup", 0); toast("%s will remember that" % v.name.split(" ")[0]), 0), House.gave() or not Game.can(House.GIFT)); var wb := Kit.button("Their work and welfare", func(): person(v), 0); for b: Button in [gb, wb]: b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pq := Promises.of(v); if not pq.is_empty(): promise(v, pq); return
	var st := Leaders.seat_of(v); var a := [Kit.label(v.name if st == "" else "%s, %s" % [v.name, Leaders.def(st).name.to_lower()], 34, Kit.GOLD, true), Kit.row([portrait(v), tx], 20)]; if st != "": a.append(_word_row(st, func(s: String): toast(s)))
	a.append_array(tale.talk_rows(v)); a.append(Kit.row([gb, wb], 10)); popup(a, 720, "Goodbye")
func promise(v: Dictionary, q: Dictionary) -> void: ## what they have been working up to asking
	var d := Promises.d(q); var bn: String = Db.t.biomes[q.biome].name; var tx := Kit.col([Kit.wrap("\"%s\"" % Promises.fill(d.ask, q), 24), Kit.label("%s, %s" % [bn, "within %d days" % Promises.DAYS if not q.on else ("%d days left" % Promises.left(q) if Promises.left(q) != 1 else "1 day left") if Promises.left(q) > 0 else "today is the last day"], 21, Kit.MOON, true)], 8); tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL; var a := [Kit.label(d.name, 36, Kit.GOLD, true), Kit.row([portrait(v), tx], 20)]
	if q.on: a.append(Kit.wrap("You promised. It is marked in gold on that forest's map once the horde is cleared.", 20, Kit.DIM)); var wk := Kit.button("Their work and welfare", func(): person(v), 0); a.append(wk); popup(a, 780, "I will"); return
	a.append(Kit.wrap("Keep it and %s gains something nobody else has. Break it and they will change." % v.name.split(" ")[0], 20, Kit.DIM)); var yes := Kit.button("Promise", func(): Promises.accept(q); Sfx.play("holy", -4); toast("%s will be waiting in the %s" % [v.name.split(" ")[0], bn]); hub.people(), 0, true); var no := Kit.button("Refuse", func(): var m := Promises.refuse(q); hub.people(); popup([Kit.label("You said no", 34, Kit.GOLD, true), Kit.wrap(m)], 640, "Continue"), 0); for b: Button in [yes, no]: b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.append(Kit.row([yes, no], 10)); popup(a, 780, "Let me think", Callable(), false)
func person(v: Dictionary) -> void: place = "board"; tab = "people"; sel = v; town_panel("people")
func places() -> void: ## a short walk made shorter: everything that has a door
	var g := GridContainer.new(); g.columns = 4; for q in ["h_separation", "v_separation"]: g.add_theme_constant_override(q, 8)
	var L := [["board", "Town board", "board"], ["gate", "The gate", "roads"], ["house", "Your house", "home"], ["walls", "Defenses", "defend"]]
	for r in Lessons.ROLES: var v := Lessons.teacher(r); if not v.is_empty(): L.append([r, "%s, %s" % [v.name.split(" ")[0], Lessons.ROLES[r].name.to_lower()], r])
	for k in Db.t.buildings: if TownSim.lvl(k) > 0 and k != "walls": L.append([k, Db.t.buildings[k].name, k])
	for q in L:
		var b := Kit.button(q[1], func(): go_to(q[0]), 196); b.custom_minimum_size.y = 62; b.add_theme_font_size_override("font_size", 19); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.clip_text = true; for st in ["normal", "hover", "pressed"]: var bx := Kit.btn_box("btn" if st != "pressed" else "btn_dn"); bx.content_margin_left = 60; b.add_theme_stylebox_override(st, bx)
		var m := "b_" + str(q[0]); var dot: bool = Lessons.ROLES.has(q[0]) and Lessons.ready(q[0]); b.draw.connect(func():
			if Kit.tex(m) and not q[2] in ["home", "defend"]: b.draw_texture_rect(Kit.tex(m), Rect2(8, 7, 48, 48), false)
			else: Kit.icon(b, q[2], Vector2(32, b.size.y / 2), 20, Kit.GOLD)
			if dot: b.draw_circle(Vector2(b.size.x - 14, 14), 6, Color("7fe07a")))
		g.add_child(b)
	popup([Kit.label("Where to?", 34, Kit.GOLD, true), g], 830, "Stay here")
func go_to(k: String) -> void:
	if hub: hub.pos = hub.door(k); hub.cp = hub.pos
	if k == "gate": roads()
	else: enter(k)

const TABS := {"home": "Your house", "beasts": "Beasts", "needs": "Today", "people": "Survivors", "lead": "Leaders", "build": "Plans", "defend": "Defenses", "gear": "Gear", "tree": "Skills", "craft": "Forge", "tinker": "Workbench", "rivals": "Rival towns", "codex": "Codex", "settings": "Settings", "room": "The building"}
const PAGES := {"you": ["gear", "codex", "settings"], "board": ["needs", "lead", "people", "build"], "house": ["home"], "kennel": ["beasts", "room"], "smithy": ["craft", "room"], "workshop": ["tinker", "room"], "archive": ["codex", "room"], "walls": ["defend", "room"], "watchtower": ["rivals", "room"], "tavern": ["people", "room"], "arms": ["tree"], "body": ["tree"], "calling": ["tree"]}
var place := "you"
func pages(p: String) -> Array: ## which screens live behind this door
	if hub == null: return ["settings"]
	if p == "house" and TownSim.lvl("kennel") == 0 and not Game.s.town.beasts.is_empty(): return ["home", "beasts"]
	if p != "walls" and Db.t.buildings.has(p) and TownSim.lvl(p) == 0: return ["room"]
	return PAGES.get(p, ["room"])
func enter(p: String) -> void: place = p; tab = ""; town_panel(pages(p)[0])
func place_name() -> String:
	if hub == null: return "Ashwick"
	if Lessons.ROLES.has(place): var v := Lessons.teacher(place); return "%s %s" % [v.name if not v.is_empty() else "The empty square", Lessons.ROLES[place].title]
	return {"you": "%s, level %d" % [Game.cls().name, Game.hero().level] if Game.s.cls != "" else "", "board": "The town board", "house": "Your house"}.get(place, Db.t.buildings.get(place, {}).get("name", "")) if place != "walls" else "The wall"
func town_panel(k: String) -> void:
	if panel: panel.queue_free()
	if tab != k: sel = null
	if hub and not k in pages(place) and k != "rivals": # asked for from somewhere else: find its door
		for p in ["you", "board", "house", "walls", "smithy", "workshop", "watchtower", "kennel", "arms"]: if k in PAGES[p]: place = p; break
	tab = k; if hub: hub.mv = Vector2.ZERO; stick = -1
	panel = Kit.back(); ui.add_child(panel); var m := MarginContainer.new(); panel.add_child(m); Kit.fill(m); m.add_theme_constant_override("margin_left", 28 + int(Kit.inset())); m.add_theme_constant_override("margin_right", 28 + int(Kit.inset())); m.add_theme_constant_override("margin_top", 14); m.add_theme_constant_override("margin_bottom", 16)
	var head := Kit.row([], 10); var ic := Control.new(); ic.custom_minimum_size = Vector2(56, 56); var mark: String = place if Lessons.ROLES.has(place) or place == "board" else k; ic.draw.connect(func(): ic.draw_texture_rect(Kit.tex("medal"), Rect2(0, 0, 56, 56), false); Kit.icon(ic, mark, Vector2(28, 28), 20, Kit.GOLD)); head.add_child(ic); var ti := Kit.label(place_name(), 32, Color("efe3c8"), true); head.add_child(ti)
	var gap := Control.new(); gap.custom_minimum_size.x = 14; head.add_child(gap); var P := pages(place); if P.size() > 1: for t in P: head.add_child(_nav(t, t == k, 0))
	var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; head.add_child(sp); var x := Kit.button("", close_panel, 72); x.name = "Close"; x.custom_minimum_size = Vector2(72, 56); x.draw.connect(func(): Kit.icon(x, "close", x.size / 2, 20, Kit.TEXT)); head.add_child(x)
	body = VBoxContainer.new(); body.size_flags_vertical = Control.SIZE_EXPAND_FILL; body.size_flags_horizontal = Control.SIZE_EXPAND_FILL; var all := Kit.col([head, body], 12); m.add_child(all); call("_p_" + k)
func _nav(k: String, on: bool, w: int) -> Button: ## picture and name, one per page behind this door
	var b := Kit.button(TABS[k], func(): town_panel(k), w, on); b.custom_minimum_size.y = 52; b.add_theme_font_size_override("font_size", 21); var dot: bool = k == "needs" and Game.s.town.hours > 0 and not TownWork.open().is_empty()
	for st in ["normal", "hover", "pressed"]: var q := Kit.btn_box("btn_hi" if on and st != "pressed" else ("btn_dn" if st == "pressed" else "btn")); q.content_margin_left = 54; q.content_margin_right = 24; b.add_theme_stylebox_override(st, q)
	b.draw.connect(func(): Kit.icon(b, k, Vector2(31, b.size.y / 2), 17, Kit.GOLD if on else Color("b8a884")); if dot: b.draw_circle(Vector2(b.size.x - 12, 12), 6, Kit.GOLD))
	return b

var ptab := "them"
func _p_people() -> void:
	var L := Kit.col([], 7); var D := Kit.col([], 10); var P := TownSim.ppl(); if sel == null and P.size() > 0: sel = P[0]
	for v in P:
		var bad: bool = v.sick or v.hunger < 40 or v.sanity < 40 or v.has("hurt"); var tag: String = Db.t.jobs[v.job].name if v.shift != "rest" else "Resting"; var b := Kit.button(v.name, func(): sel = v; again(), 0, v == sel); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size.y = 54; L.add_child(b); b.draw.connect(func(): b.draw_string(Kit.body, Vector2(b.size.x - 210, 35), tag, HORIZONTAL_ALIGNMENT_RIGHT, 180, 19, Kit.DIM if not v == sel else Color("e8d0b0")); if bad: b.draw_circle(Vector2(b.size.x - 14, 14), 6, Color("ff7a5a")))
	if sel is Dictionary and sel.has("skill"):
		var v: Dictionary = sel; var sk: Dictionary = Db.t.survivor_skills[v.skill]; D.add_child(Kit.row([portrait(v), Kit.col([Kit.label(v.name, 34, Color("efe3c8"), true), Kit.label("%s, %s" % [sk.name, Db.t.flaws[v.flaw].name.to_lower()], 23, Kit.GOLD), Kit.wrap(Db.t.flaws[v.flaw].desc, 20, Kit.DIM), Kit.wrap(("Secret: " if not v.has("soul") else "") + (Db.t.secrets.get(v.secret, {"name": Souls.of(v).get("who", "nothing they would mind you knowing")}).name if v.known else "something they are not saying"), 20, Kit.MOON)], 3)], 18)); D.get_child(0).get_child(1).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var low := 0; for s in [["Hungry", v.hunger, "c87a4a"], ["Thirsty", v.thirst, "5aa8e0"], ["Unwell", v.health, "b3202c"], ["Troubled", v.sanity, "9a7ae0"], ["Tired", 100 - v.tired, "a08a60"], ["Frightened", 100 - v.fear, "d8a24a"]]: if s[1] < 60: low += 1; var l := Kit.label(s[0], 20); l.custom_minimum_size.x = 104; D.add_child(Kit.row([l, Kit.bar(s[1], 100, Color(s[2]), 13)]))
		if low == 0: D.add_child(Kit.label("Fed, rested and steady", 21, Color("7fe0a0"), true))
		var tb := Kit.row([], 8); for q in [["them", "Them"], ["work", "Their work"]]: var b := Kit.button(q[1], func(): ptab = q[0]; again(), 0, ptab == q[0]); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.custom_minimum_size.y = 50; tb.add_child(b)
		D.add_child(tb); if ptab == "work": _person_work(D, v, sk)
		else: _person_them(D, v, P)
	two(L, D, 0.75, 1.25)
func _person_them(D: Control, v: Dictionary, P: Array) -> void:
	var gb := Kit.button("Give a gift (3 cloth, 6 gold)" if not House.gave() else "One gift a day", func(): House.gift(v); again(), 0); _off(gb, House.gave() or not Game.can(House.GIFT)); gb.custom_minimum_size.y = 50; gb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; var cr := Kit.row([Kit.label(House.word(v), 22, Color("f0a8b0"), true), Kit.bar(House.close(v), 100, Color("c05a70"), 13), gb], 12); cr.get_child(1).custom_minimum_size.x = 120; D.add_child(cr)
	if House.close(v) >= 80 and House.spouse().is_empty(): var wb := Kit.button("Ask %s to marry you" % v.name.split(" ")[0], func(): House.wed(v); again(); popup([Kit.label("%s said yes" % v.name, 38, Kit.GOLD, true), Kit.wrap("The whole town came. For one evening nobody looked at the trees. %s fights harder at your side now, and will be at home when you are not on the road together." % v.name.split(" ")[0])], 680, "Home"), 0, true); _off(wb, House.can_wed(v) != ""); D.add_child(wb); if House.can_wed(v) != "": D.add_child(Kit.wrap(House.can_wed(v), 19, Kit.DIM))
	if v.has("gift"): D.add_child(Kit.wrap(Promises.gift_text(v), 21, Kit.GOLD))
	var ab: Dictionary = Company.aid_of(v); D.add_child(Kit.wrap("On the road: %s. %s" % [ab.name, ab.desc], 21, Color("9fe8b8")))
	var rel := []; for o in P: var q: int = v.bond.get(str(int(o.id)), 0); if q > 2: rel.append("close to " + o.name) 
	for o in P: if v.bond.get(str(int(o.id)), 0) < -2: rel.append("at odds with " + o.name)
	if rel.size() > 0: D.add_child(Kit.wrap("Relationships: " + ", ".join(rel), 20, Kit.DIM))
	if Game.s.town.cult.found and v.cult: _suspect(D, v)
	elif P.size() > 1: D.add_child(Kit.button("Send away", func(): popup([Kit.label("Put %s outside the gate?" % v.name, 30, Kit.GOLD, true), Kit.wrap("They will not forget it, and the road will not take them far."), Kit.button("Exile them", func(): TownSim.deal(v, "exile"); sel = null; again())], 600, "Let them stay"), 200))
func _suspect(D: Control, v: Dictionary) -> void: D.add_child(Kit.wrap("%s has been seen with the candles. What happens now is remembered, here and elsewhere." % v.name, 21, Color("ff9a8a"))); D.add_child(Kit.row([_off(Kit.button("Convert (3 herbs, 15 gold)", func(): TownSim.deal(v, "convert"); again()), not Game.can({"herbs": 3, "gold": 15})), Kit.button("Exile", func(): TownSim.deal(v, "exile"); sel = null; again()), Kit.button("Execute", func(): TownSim.deal(v, "execute"); sel = null; again())]))
var jobs_all := false
func _person_work(D: Control, v: Dictionary, sk: Dictionary) -> void:
	if v.job != "idle" or v.post != "": D.add_child(Kit.wrap(("%s %s, %d %s of practice" % [TownSim.RANKS[TownSim.rank(v, v.job)], Db.t.jobs[v.job].name.to_lower(), int(v.craft.get(v.job, 0)), "day" if int(v.craft.get(v.job, 0)) == 1 else "days"] if v.job != "idle" else "No trade yet") + (". Has a post for the next siege" if v.post != "" else ""), 20, Kit.MOON))
	var sh := Kit.row([Kit.label("Shift", 22, Kit.GOLD, true)], 6); for q in [["day", "Days"], ["night", "Nights"], ["rest", "Rest"]]: var b := Kit.button(q[1], func(): v.shift = q[0]; v.erase("was"); Game.save(); again(), 0, v.shift == q[0]); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.custom_minimum_size.y = 48; sh.add_child(b)
	D.add_child(sh); D.add_child(Kit.wrap({"day": "Works by daylight.", "night": "Gets less done and tires faster, but keeps the town safer.", "rest": "Does no work and recovers quickly."}[v.shift], 18, Kit.DIM))
	var has := {"idle": 1, "hunter": 1, "water": 1, "farmer": 1, "scout": 1, "guard": 1, v.job: 1, sk.job: 1}; for k in Db.t.buildings: if TownSim.lvl(k) > 0: has[Db.t.buildings[k].job] = 1
	var J: Array = Db.t.jobs.keys().filter(func(j): return jobs_all or has.has(j)); D.add_child(Kit.wrap("Job. Their own trade is %s." % Db.t.jobs[sk.job].name.to_lower(), 21, Kit.GOLD)); var g := GridContainer.new(); g.columns = 3; for q in ["h_separation", "v_separation"]: g.add_theme_constant_override(q, 7)
	for j in J: var b := Kit.button(Db.t.jobs[j].name, func(): v.job = j; v.erase("by"); Game.save(); again(), 0, v.job == j); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.custom_minimum_size.y = 50; g.add_child(b); if j == sk.job: b.draw.connect(func(): b.draw_circle(Vector2(b.size.x - 12, 12), 5, Color("7fe07a")))
	D.add_child(g); if J.size() < Db.t.jobs.size(): D.add_child(Kit.button("Show every job", func(): jobs_all = true; again(), 200))
func _p_needs() -> void: ## what the day asks, and only what is going wrong
	var t: Dictionary = Game.s.town; var P := TownSim.ppl().size(); var A := Kit.col([], 8); var hr := Control.new(); hr.custom_minimum_size = Vector2(130, 34); hr.draw.connect(func(): for i in 3: hr.draw_texture_rect(Kit.tex("medal"), Rect2(i * 42, 0, 34, 34), false, Color.WHITE if i < t.hours else Color(0.4, 0.4, 0.45)); Kit.icon(hr, "clock", Vector2(i * 42 + 17, 17), 11, Kit.GOLD if i < t.hours else Color("55565e")))
	A.add_child(Kit.row([Kit.label("Your three hours", 29, Kit.GOLD, true), hr]))
	for c in t.duties:
		if not TownWork.alive(c): continue
		var d: Dictionary = TownWork.def(c); var dn: bool = c.get("done", false); var why := TownWork.why(c); var b := _off(Kit.button("Done" if dn else "Do it", func(): do_duty(c), 104, not dn and why == ""), dn or why != ""); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var tx := Kit.col([Kit.label(TownWork.title(c), 24, Kit.DIM if dn else Kit.TEXT, true)], 1); if not dn: _duty_note(tx, c, d)
		if not dn and not d.need.is_empty(): tx.add_child(Kit.cost(d.need))
		tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tx.alignment = BoxContainer.ALIGNMENT_CENTER; A.add_child(Kit.card([Kit.row([Kit.pic(d.pic, 62, dn), tx, b], 12)]))
	for q in Promises.L():
		var v := Promises.who(q); if v.is_empty(): continue
		var l := Promises.left(q); var tx := Kit.col([Kit.label(Promises.d(q).name if q.on else "%s wants a word" % v.name, 24, Kit.TEXT, true), Kit.wrap("Promised to %s. %s, %s." % [v.name, Db.t.biomes[q.biome].name, "%d days left" % l if l > 1 else ("1 day left" if l == 1 else "today is the last day")] if q.on else "It looks like it matters.", 18, Color("ffd890"))], 1); tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tx.alignment = BoxContainer.ALIGNMENT_CENTER; var b := Kit.button("Read" if q.on else "Listen", func(): close_panel(); promise(v, q), 104, not q.on); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; var im := Kit.glyph("quest"); var ic := TextureRect.new(); ic.texture = im; ic.modulate = Kit.GOLD; ic.custom_minimum_size = Vector2(56, 56); ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; A.add_child(Kit.card([Kit.row([ic, tx, b], 12)]))
	A.add_child(Kit.wrap("You can also lend an hour inside any building.", 18, Kit.DIM))
	var B := Kit.col([Kit.label("How Ashwick is holding", 29, Kit.GOLD, true)], 7); var fn := TownSim.food_need(); var wn := TownSim.water_need(); var sick := TownSim.ppl().filter(func(v): return v.sick).size(); var avg := func(k: String) -> float: return TownSim.ppl().reduce(func(q, v): return q + v[k], 0.0) / maxf(1, P)
	var rows := [["Food", Game.res("food"), maxf(1, fn * 5), "c87a4a", "%.0f eaten a day, %.0f brought in" % [fn, TownSim.food_make()], not Leaders.acting("steward") or Game.res("food") < fn * 2.5], ["Water", Game.res("water"), maxf(1, wn * 5), "5aa8e0", "%.0f drunk a day, %.0f drawn" % [wn, TownSim.water_make()], not Leaders.acting("steward") or Game.res("water") < wn * 2.5], ["Sanity", t.sanity, 100, "9a7ae0", "Steady" if t.sanity >= 50 else ("Arguments, hoarding, slow work" if t.sanity >= 30 else ("Fights, theft, sabotage" if t.sanity >= 15 else "Murder. People are going over the wall")), true], ["Rest", 100 - avg.call("tired"), 100, "a08a60", "%d beds for %d people" % [TownSim.beds(), P], avg.call("tired") > 45], ["Nerve", 100 - avg.call("fear"), 100, "d8a24a", "They may not stand when the drums stop", avg.call("fear") > 45], ["Health", P - sick, maxi(1, P), "6ae0a0", "%d sick, %d medicine" % [sick, Game.res("medicine")], sick > 0], ["Safety", TownSim.safety(), 100, "7fb0f0", "Walls, towers and people awake at night", TownSim.nights() >= 0]]
	for q in rows: if q[5]: var l := Kit.label(q[0], 21, Kit.TEXT, true); l.custom_minimum_size.x = 80; B.add_child(Kit.row([l, Kit.bar(q[1], q[2], Color(q[3]), 16)])); B.add_child(Kit.wrap(q[4], 18, Kit.DIM))
	if t.bodies > 0: B.add_child(Kit.wrap("%d dead lie unburied. A graveyard and a gravedigger would help." % t.bodies, 20, Color("ff9a8a")))
	if t.cult.found: B.add_child(Kit.wrap("There is a cult inside the walls. Its hold: %d of 100. The chapel keeps the names." % t.cult.power, 20, Color("ff9a8a")))
	for q in [["ration", "kitchen"], ["pace", "bunkhouse"]]: if TownSim.lvl(q[1]) == 0 and int(t[q[0]]) != 1: _order(B, q[0])
	B.add_child(Kit.label("Lately", 25, Kit.GOLD, true)); for l in t.log.slice(0, 5): B.add_child(Kit.wrap(l[1], 19, Color("ff9a8a") if l[2] else Kit.TEXT))
	if t.log.size() > 5: B.add_child(Kit.button("The whole log", func(): popup([Kit.label("Town log", 32, Kit.GOLD, true)] + t.log.slice(0, 40).map(func(l): return Kit.wrap("Day %d.  %s" % [l[0], l[1]], 20, Color("ff9a8a") if l[2] else Kit.TEXT)), 780), 190))
	two(A, B, 1.12, 1.0)
func _duty_note(tx: Control, c: Dictionary, d: Dictionary) -> void: ## what happens if you walk past it
	var k := Leaders.covers(c)
	if k != "": tx.add_child(Kit.wrap("Leave it and %s may well see to it" % Leaders.who(k).name.split(" ")[0], 18, Color("a8d8a0")))
	elif d.warn != "": tx.add_child(Kit.wrap("If not: " + _low(TownEvents.fill(d.warn, c)), 18, Color("ff9a8a")))
func _order(B: Control, k: String) -> void: ## one standing order: rations, or the length of the working day
	var t: Dictionary = Game.s.town; var q: Array = {"ration": ["Rations", ["Short", "Fair", "Full"], ["A third less food. They resent it", "Everyone eats enough", "A third more food. It lifts them"]], "pace": ["Working day", ["Short", "Normal", "Long"], ["Less gets done, and people recover", "A fair day's work", "A quarter more gets done. They tire, then they drop"]]}[k]
	B.add_child(Kit.label(q[0], 25, Kit.GOLD, true)); var r := Kit.row([], 6); for i in 3: var b := Kit.button(q[1][i], func(): t[k] = i; Game.save(); again(), 0, int(t[k]) == i); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.custom_minimum_size.y = 54; r.add_child(b)
	B.add_child(r); B.add_child(Kit.wrap(q[2][int(t[k])], 19, Kit.DIM))
func _ordered(B: Control, k: String, st: String) -> void: ## yours to set, until you hand it to somebody
	if not Leaders.acting(st): _order(B, k); return
	B.add_child(Kit.wrap("%s: %s. %s decides that now." % [{"ration": "Rations", "pace": "Working day"}[k], ({"ration": ["short", "fair", "full"], "pace": ["short", "normal", "long"]}[k])[int(Game.s.town[k])], Leaders.who(st).name], 22, Kit.MOON))
func _word_row(k: String, then: Callable) -> Control: ## the two things you can say to somebody you put in charge
	var on := Leaders.can_speak(k); var r := Kit.row([], 8); for q in [["Praise", Leaders.praise], ["Warn", Leaders.warn]]: var b := _off(Kit.button(q[0], func(): then.call(q[1].call(k)), 0), not on); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.custom_minimum_size.y = 54; r.add_child(b)
	return r
func _seat_card(k: String, on: bool) -> Control:
	var d := Leaders.def(k); var v := Leaders.who(k); var empty := v.is_empty(); var tx := Kit.col([Kit.label(d.name, 24, Kit.GOLD, true)], 1); tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tx.alignment = BoxContainer.ALIGNMENT_CENTER
	if not Leaders.is_open(k): tx.add_child(Kit.label("When there are %d people here" % d.pop, 19, Kit.DIM)); return Kit.card([Kit.row([_mark(k, 62), tx], 14)])
	tx.add_child(Kit.label("Nobody" if empty else v.name, 22, Color("ff9a8a") if empty else Kit.TEXT)); if not empty: tx.add_child(Kit.label(Leaders.trust_word(k) if Leaders.acting(k) else "Away, or laid up", 18, Kit.DIM))
	var b := Kit.button("Appoint" if empty else "See", func(): place = "board" if not "lead" in pages(place) else place; tab = "lead"; sel = k; town_panel("lead"), 124, empty); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; return Kit.card([Kit.row([_mark(k, 62), tx, b], 14)], Kit.GOLD if on else Kit.EDGE)
var picking := false
func _p_lead() -> void: ## who runs what
	if not sel is String or not Db.t.seats.has(sel): sel = "steward"; picking = false
	var k: String = sel; var L := Kit.col([], 7); for q in Db.t.seats: L.add_child(_seat_card(q, q == k))
	var d := Leaders.def(k); var v := Leaders.who(k); var D := Kit.col([Kit.label(d.name, 34, Kit.GOLD, true), Kit.wrap(d.what + ".", 21, Kit.DIM)], 9)
	if not Leaders.is_open(k): D.add_child(Kit.wrap("Ashwick is still small enough that somebody just does it.", 23))
	elif v.is_empty() or picking: _candidates(D, k)
	else:
		var r: Dictionary = Leaders.all()[k]; var w := Leaders.way(k); var tx := Kit.col([Kit.label(v.name, 30, Color("efe3c8"), true), Kit.label("%s, %s. %s" % [Db.t.survivor_skills[v.skill].name, Db.t.flaws[v.flaw].name.to_lower(), Leaders.fit_word(v, k)], 20, Kit.MOON), Kit.wrap("\"%s\"" % w.say, 23)], 4); tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL; D.add_child(Kit.row([portrait(v), tx], 18))
		D.add_child(Kit.wrap("How they run it: \"%s\". %s" % [w.name, _effects(k)] if r.known else "You will see how they run it soon enough.", 21, Kit.TEXT if r.known else Kit.DIM))
		var tl := Kit.label(Leaders.trust_word(k), 20, Kit.GOLD); tl.custom_minimum_size.x = 260; D.add_child(Kit.row([tl, Kit.bar(r.trust, 100, Color("c8a050"), 15)], 12)); D.add_child(Kit.wrap(("Because they trust you: " if r.trust >= Leaders.LOYAL else "If they come to trust you: ") + _low(d.perk_t) + ".", 19, Color("9fe8b8") if r.trust >= Leaders.LOYAL else Kit.DIM))
		D.add_child(_word_row(k, func(s: String): again(); note(s))); D.add_child(Kit.wrap("Praise gets you more of the same, and more trust. A warning buys three quiet days, and they will not forget it." if Leaders.can_speak(k) else "You have had your word with them today.", 18, Kit.DIM))
		var ob := Kit.button("Choose somebody else", func(): picking = true; again(), 0); var fb := Kit.button("Dismiss", func(): popup([Kit.label("Dismiss %s?" % v.name, 32, Kit.GOLD, true), Kit.wrap("They will take it to heart, and so will their friends. Some people take it over the wall."), Kit.button("Take the keys back", func(): var s := Leaders.dismiss(k); sel = k; hub.people(); again(); note(s))], 620, "Leave them be"), 0); for b: Button in [ob, fb]: b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.custom_minimum_size.y = 52
		D.add_child(Kit.row([ob, fb], 8))
	two(L, D, 0.85, 1.15)
func _effects(k: String) -> String: ## a way of doing things, in plain words
	var o := []; var e: Dictionary = Leaders.way(k).eff
	for q in [["food", "more food", "less food"], ["need", "people eat more", "people eat less"], ["mood", "lifts the town", "wears on the town"], ["safe", "a safer wall", "a weaker wall"], ["fight", "more fighting and theft", "less fighting and theft"], ["fear", "people are afraid", "calmer nerves"], ["tired", "people are tired", "people are rested"], ["cost", "building costs more", "building costs less"], ["gold", "brings in gold", ""], ["skim", "food goes missing", ""], ["heal", "the sick mend faster", ""], ["cult", "whispers spread", "whispers fade"], ["med", "makes medicine", ""], ["water", "more water", "less water"], ["bury", "buries the dead", ""]]:
		if e.get(q[0], 0.0) != 0: o.append(q[1] if e[q[0]] > 0 else q[2])
	return ", ".join(o).capitalize().left(1) + ", ".join(o).substr(1) + "." if not o.is_empty() else ""
func _candidates(D: Control, k: String) -> void:
	var cur := Leaders.who(k); var P := TownSim.ppl().filter(func(q): return q != cur); P.sort_custom(func(a, b): return Leaders.fit(a, k) > Leaders.fit(b, k)); D.add_child(Kit.wrap("Who do you give the keys to? They will do it their own way, and you will have to live with it.", 21, Kit.MOON))
	for v in P:
		var why := Leaders.why_not(v); var st := Leaders.seat_of(v); var tx := Kit.col([Kit.label(v.name, 24, Kit.TEXT, true), Kit.wrap("%s, %s. %s" % [Db.t.survivor_skills[v.skill].name, Db.t.flaws[v.flaw].name.to_lower(), Leaders.fit_word(v, k)], 19, Color("9fe8b8") if Leaders.fit(v, k) >= 1.0 else Kit.DIM)], 1); if why != "" or st != "": tx.add_child(Kit.wrap(why if why != "" else "Would have to stop being %s" % Leaders._title(st), 18, Color("ff9a8a")))
		tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL; var b := _off(Kit.button("Appoint", func(): var s := Leaders.appoint(k, v); picking = false; Sfx.play("holy", -6); if hub: hub.people(); again(); note(s), 124, why == ""), why != ""); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; D.add_child(Kit.card([Kit.row([tx, b], 12)]))
	if not cur.is_empty(): D.add_child(Kit.button("Keep %s" % cur.name, func(): picking = false; again(), 0))
func _pips(l: int, n := 3) -> Control: var p := Control.new(); p.custom_minimum_size = Vector2(n * 22, 20); p.draw.connect(func(): for i in n: p.draw_circle(Vector2(12 + i * 21, 13), 7, Color.BLACK); p.draw_circle(Vector2(12 + i * 21, 13), 5.5, Kit.GOLD if i < l else Color("3c3d46"))); return p
func _p_room() -> void: ## inside a building: what it does, who works here, and anything that only happens in it
	var k := place; var d: Dictionary = Db.t.buildings[k]; var l := TownSim.lvl(k); var t: Dictionary = Game.s.town; var A := Kit.col([], 8); A.alignment = BoxContainer.ALIGNMENT_CENTER; var pc := Kit.pic(d.model, 300, l == 0); pc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; A.add_child(pc); A.add_child(_cap(d.desc, 21, Kit.DIM)); if l > 0: var pp := _pips(l); pp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; A.add_child(pp); A.add_child(_cap(d.eff[l - 1], 23, Kit.MOON))
	if TownWork.hand(k) != "": var hb := _off(Kit.button("%s (1 of your %d hours)" % [TownWork.hand(k), t.hours] if t.hours > 0 else "No hours left today", _lend_here, 0, true), t.hours <= 0); hb.custom_minimum_size.x = 340; hb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; A.add_child(hb)
	var B := Kit.col([], 10); if l < 3: B.add_child(_upgrade_card(k, l, d))
	if l > 0 and Leaders.TURF.has(k) and Leaders.is_open(Leaders.TURF[k]): B.add_child(_seat_card(Leaders.TURF[k], false))
	if l > 0: _room_extra(B, k, t); if d.job != "": B.add_child(_job(d.job))
	two(A, B, 0.85, 1.15)
func _upgrade_card(k: String, l: int, d: Dictionary) -> Control:
	var why := TownSim.can_build(k); var b := _off(Kit.button("Build" if l == 0 else "Upgrade", _raise.bind(k), 140, why == ""), why != ""); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tx := Kit.col([Kit.label(d.name if l == 0 else "Level %d" % (l + 1), 26, Kit.GOLD, true), Kit.wrap(d.eff[l], 21, Kit.MOON), Kit.cost(TownSim.cost(k))], 3); if why != "" and Game.can(TownSim.cost(k)): tx.add_child(Kit.wrap(why, 18, Color("ff9a8a")))
	tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL; return Kit.card([Kit.row([tx, b], 12)], Kit.GOLD if why == "" else Kit.EDGE)
func _lend_here() -> void: var l := TownWork.lend(place); Sfx.play("pickup", 0); hub_bar(); again(); note(l)
func _room_extra(B: Control, k: String, t: Dictionary) -> void: ## each building's own business
	tale.room(B, k)
	var P := TownSim.ppl(); var line := func(s: String, c := Kit.TEXT): B.add_child(Kit.wrap(s, 22, c))
	match k:
		"kitchen": _ordered(B, "ration", "steward"); line.call("%.0f food eaten a day." % TownSim.food_need(), Kit.DIM)
		"bunkhouse": _ordered(B, "pace", "foreman"); line.call("%d beds for %d people." % [TownSim.beds(), P.size()], Kit.DIM if TownSim.beds() >= P.size() else Color("ff9a8a"))
		"farm": line.call("%d seeds in store. %.0f food comes in a day, %.0f is eaten." % [Game.res("seeds"), TownSim.food_make(), TownSim.food_need()])
		"well": line.call("%d water in store. %.0f is drawn a day, %.0f is drunk." % [Game.res("water"), TownSim.water_make(), TownSim.water_need()])
		"storehouse": B.add_child(Kit.label("In the stores", 25, Kit.GOLD, true)); B.add_child(Kit.purse())
		"infirmary":
			var S := P.filter(func(v): return v.sick or v.has("hurt")); B.add_child(Kit.label("In the beds", 25, Kit.GOLD, true)); line.call("Nobody, for now." if S.is_empty() else ", ".join(S.map(func(v): return "%s (%s)" % [v.name, "sick" if v.sick else "hurt"]))); line.call("%d medicine left." % Game.res("medicine"), Kit.DIM)
		"graveyard": line.call("%d waiting to be buried." % t.bodies if t.bodies > 0 else "Everyone who should be here is here.", Color("ff9a8a") if t.bodies > 0 else Kit.DIM); var W: Array = t.log.filter(func(l): return l[2] and (" died" in l[1] or "hanged" in l[1] or "did not come home" in l[1])); if not W.is_empty(): B.add_child(Kit.label("Remembered", 25, Kit.GOLD, true)); for l in W.slice(0, 6): line.call("Day %d.  %s" % [l[0], l[1]], Kit.DIM)
		"chapel":
			B.add_child(Kit.row([Kit.label("Sanity", 23, Kit.TEXT, true), Kit.bar(t.sanity, 100, Color("9a7ae0"), 16)])); if not t.cult.found: line.call("If there are whispers, you will hear of them here first.", Kit.DIM)
			else: for v in P.filter(func(q): return q.cult): _suspect(B, v)
		"stage", "tavern": B.add_child(Kit.row([Kit.label("Sanity", 23, Kit.TEXT, true), Kit.bar(t.sanity, 100, Color("9a7ae0"), 16)]))
		"walls", "watchtower": B.add_child(Kit.row([Kit.label("Safety", 23, Kit.TEXT, true), Kit.bar(TownSim.safety(), 100, Color("7fb0f0"), 16)]))
		"archive": line.call("%d of %d fragments found." % [Game.s.codex.size(), Db.t.lore.size()], Kit.DIM)
var plans_all := false
func _p_build() -> void: ## the next few worth building; the rest on request
	var g := GridContainer.new(); g.columns = 2; for q in ["h_separation", "v_separation"]: g.add_theme_constant_override(q, 12)
	var ks: Array = Db.t.buildings.keys(); var ord := {}; for k in ks: var l := TownSim.lvl(k); ord[k] = (0 if TownSim.can_build(k) == "" else (1 if l < 3 and Db.t.buildings[k].town <= Game.s.town.level else (2 if l < 3 else 3))) * 1000 + l * 100 + ks.find(k)
	ks.sort_custom(func(a, b): return ord[a] < ord[b]); var show_: Array = ks if plans_all else ks.filter(func(k): return ord[k] < 2000).slice(0, 4); body.add_child(Kit.purse(false))
	for k in show_:
		var d: Dictionary = Db.t.buildings[k]; var l := TownSim.lvl(k); var why := TownSim.can_build(k); var b := Kit.button("Build" if l == 0 else ("Upgrade" if l < 3 else "Complete"), _raise.bind(k), 130, why == ""); b.disabled = why != ""; b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var tx := Kit.col([Kit.row([Kit.label(d.name, 26, Kit.TEXT, true), _pips(l)]), Kit.wrap(d.eff[mini(l, 2)] if l > 0 else d.desc, 20, Kit.MOON if l > 0 else Kit.DIM)], 3); if l < 3: tx.add_child(Kit.cost(TownSim.cost(k)))
		if l < 3 and why != "" and Game.can(TownSim.cost(k)): tx.add_child(Kit.wrap(why, 18, Color("ff9a8a")))
		tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tx.alignment = BoxContainer.ALIGNMENT_CENTER; g.add_child(Kit.card([Kit.row([Kit.pic(d.model, 128, l == 0), tx, b], 12)], Kit.GOLD if why == "" else Kit.EDGE))
	body.add_child(Kit.scroll(g)); var bt := Kit.button("Show less" if plans_all else "Show every building", func(): plans_all = not plans_all; again(), 260); bt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; body.add_child(bt)

func _p_tree() -> void: ## one teacher, a few roads, and only the next step or two on each
	if not Lessons.ROLES.has(place): place = "arms"
	var h := Game.hero()
	var rc := Game.respec_cost(); var rb := Kit.button("Take back all points", func(): popup([Kit.label("Unlearn everything?", 32, Kit.GOLD, true), Kit.wrap("Every point comes back, from all three teachers, and so does your Path."), Kit.cost(rc), _off(Kit.button("Unlearn", func(): Game.respec(); again(), 0, true), not Game.can(rc) or h.nodes.is_empty())], 540, "Keep them"), 240); rb.custom_minimum_size.y = 46; rb.add_theme_font_size_override("font_size", 19); rb.size_flags_horizontal = Control.SIZE_SHRINK_END
	var R: Dictionary = Lessons.ROLES[place]; var q := Kit.label("\"%s\"" % R.line, 22, Kit.DIM); q.size_flags_horizontal = Control.SIZE_EXPAND_FILL; var pl := Kit.label("%d %s to spend" % [Game.points(), "point" if Game.points() == 1 else "points"], 28, Kit.GOLD if Game.points() > 0 else Kit.DIM, true); body.add_child(Kit.row([q, rb, pl], 24))
	var row := Kit.row([], 12); row.size_flags_vertical = Control.SIZE_EXPAND_FILL; var TR := Lessons.tracks(place); for tr in TR: row.add_child(_track(tr))
	if place == "calling": row.add_child(_paths())
	body.add_child(row)
func _track(tr: Dictionary) -> Control:
	var T: Dictionary = Db.t.trees[tr.tree]; var have := 0; var all := 0; for k in tr.ids: have += Game.rank(k); if T[k].no == "" or T[k].no > k: all += int(T[k].get("ranks", 1))
	var col := Color(tr.col); var top := Control.new(); top.custom_minimum_size = Vector2(0, 112); top.draw.connect(func():
		var c := Vector2(top.size.x / 2, 54); var big: Texture2D = Kit.glyph(tr.icon); if tr.icon.begins_with("sk_"): top.draw_texture_rect(big, Rect2(c - Vector2.ONE * 46, Vector2.ONE * 92), false)
		else: top.draw_texture_rect(Kit.tex("medal"), Rect2(c - Vector2.ONE * 46, Vector2.ONE * 92), false); Kit.icon(top, tr.icon, c, 38, col.lightened(0.25))
		top.draw_arc(c, 50, -PI / 2, -PI / 2 + TAU, 48, Color(0, 0, 0, 0.6), 6, true); if have > 0: top.draw_arc(c, 50, -PI / 2, -PI / 2 + TAU * minf(1.0, have / float(maxi(1, all))), 48, Kit.GOLD, 6, true))
	var nm := Kit.wrap(tr.name, 23, Color("efe3c8")); nm.add_theme_font_override("font", Kit.bold); nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; var C := Kit.col([top, nm], 6); var N := Lessons.next(tr); var hd: Array = tr.ids.filter(func(k): return T[k].no != "" and Game.rank(k) > 0)
	for k in hd: C.add_child(_held(tr, k)); if tr.icon == "key": C.add_child(Kit.wrap(T[k].desc, 18, Kit.MOON))
	if tr.has("style"): C.add_child(_stance(tr))
	if tr.has("slot"): var cb := Kit.button("Carry another", func(): _carry(int(tr.slot)), 0); cb.custom_minimum_size.y = 44; cb.add_theme_font_size_override("font_size", 18); C.add_child(cb)
	for i in N.size():
		if i == 1: C.add_child(Kit.rule())
		C.add_child(_lesson(tr, N[i]) if T[N[i]].no == "" else _fork(tr, N[i]))
	if N.is_empty():
		var w := ""; for k in tr.ids: var y := Game.why_not(tr.tree, k); if y.begins_with("Needs"): w = y + ". The one who teaches the body knows it."
		if tr.icon != "key" or hd.is_empty(): C.add_child(Kit.wrap(w if w != "" else "There is nothing left to teach you here.", 20, Kit.DIM))
	var f := Control.new(); f.size_flags_vertical = Control.SIZE_EXPAND_FILL; C.add_child(f); var more := Kit.button("See the whole road", func(): _road(tr), 0); more.custom_minimum_size.y = 44; more.add_theme_font_size_override("font_size", 18); if tr.ids.size() > 2: C.add_child(more)
	C.size_flags_vertical = Control.SIZE_EXPAND_FILL; var cd := Kit.card([C], Kit.GOLD if Game.points() > 0 and N.any(func(k): return Game.why_not(tr.tree, k) == "") else Kit.EDGE); cd.get_child(0).size_flags_vertical = Control.SIZE_EXPAND_FILL; cd.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cd.size_flags_stretch_ratio = 1.0; cd.custom_minimum_size.x = 200; return cd
func _lesson(tr: Dictionary, k: String) -> Control: ## one upgrade: what it is, what it gives, and the button
	var n: Dictionary = Db.t.trees[tr.tree][k]; var rk := Game.rank(k); var mx := int(n.get("ranks", 1)); var why := Game.why_not(tr.tree, k); var nm: String = n.name.trim_prefix(tr.name + ": ").trim_suffix(": " + tr.name); var a := [Kit.wrap(nm, 21, Kit.TEXT), Kit.wrap(n.desc, 19, Kit.MOON)]; a[0].add_theme_font_override("font", Kit.bold)
	if n.has("stance"): a.append(Kit.wrap("Only in this stance", 17, Kit.DIM))
	if mx > 1: a[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL; var pp := _pips(rk, mx); pp.size_flags_vertical = Control.SIZE_SHRINK_CENTER; a[0] = Kit.row([a[0], pp], 6)
	if why == "": var b := Kit.button("Learn", func(): if Game.learn(tr.tree, k): Sfx.play("level", -6); again() , 0, true); b.custom_minimum_size.y = 50; a.append(b)
	else: a.append(Kit.wrap(why, 18, Color("aab4d8") if why.begins_with("Opens") else Kit.DIM))
	return Kit.col(a, 4)
func _carry(slot: int) -> void: ## everything this hero could put on that button, and what it does
	var P := Game.pool(); var K := Game.kit(); var g := GridContainer.new(); g.columns = 2; for q in ["h_separation", "v_separation"]: g.add_theme_constant_override(q, 10)
	for t: int in ([4, 8] if slot == 3 else [1, 2, 3, 5, 6, 7]):
		var id: String = P[t - 1]; var d: Dictionary = Db.t.skills[id]; var op := int(Game.OPENS.get(t, 1)); var open: bool = int(Game.hero().level) >= op; var im := Kit.pic("sk_" + id, 72, not open); im.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var nm := Kit.wrap(d.name, 23, Kit.TEXT if open else Color("a8a294")); nm.add_theme_font_override("font", Kit.bold); var tx := Kit.col([nm, Kit.wrap(d.desc, 18, Kit.MOON if open else Kit.DIM)], 2); tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b: Control = _cap("Level %d" % op, 19, Color("aab4d8"))
		if K[slot] == t: b = _cap("Here", 20, Color("7fe07a"))
		elif open: b = Kit.button("Swap" if t in K else "Carry", _take_up.bind(slot, t), 110, true)
		b.custom_minimum_size.x = 110; b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; var cd := Kit.card([Kit.row([im, tx, b], 12)], Kit.GOLD if K[slot] == t else Kit.EDGE); cd.custom_minimum_size.x = 570; g.add_child(cd)
	popup([_cap("Choose your Ultimate" if slot == 3 else "What goes on this button?", 30, Kit.GOLD), g], 1180, "Back")
func _take_up(slot: int, t: int) -> void: Game.carry(slot, t); Sfx.play("level", -6); again()
func _stance(tr: Dictionary) -> Control: ## what this way of fighting is, and whether you are standing in it
	var i := int(tr.style); var b := Kit.wrap("\"%s\"" % tr.blurb, 18, Kit.DIM); b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if Game.rank("t%d_0" % i) < 1: return b
	if int(Game.hero().get("stance", -1)) == i: return _cap("This is how you stand", 20, Color("7fe07a"))
	var q := Kit.button("Stand like this", func(): Game.hero().stance = i; Game.save(); Sfx.play("level", -8); again(), 0); q.custom_minimum_size.y = 44; q.add_theme_font_size_override("font_size", 19); return q
func _medal(n: Dictionary, px: float, on := true) -> Control: ## a medal with the node's sign on it
	var g := Control.new(); g.custom_minimum_size = Vector2(px, px); var col := Color(n.col).lightened(0.3) if n.get("col", "") != "" else Color("d8c8a0"); g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	g.draw.connect(func(): g.draw_texture_rect(Kit.tex("medal"), Rect2(0, 0, px, px), false, Color.WHITE if on else Color(0.6, 0.6, 0.66)); Kit.icon(g, n.get("icon", "key"), Vector2(px, px) / 2, px * 0.38, col if on else Color(col, 0.5))); return g
func _held(tr: Dictionary, k: String) -> Control: ## the form a skill has taken; tap to trade it
	var n: Dictionary = Db.t.trees[tr.tree][k]; var b := Button.new(); b.custom_minimum_size = Vector2(0, 58); for st in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(st, Kit.lit(Color("191b23").lerp(Kit.GOLD, 0.05 if st == "normal" else 0.14), Kit.GOLD.darkened(0.35), 1))
	var tx := Kit.wrap(n.name, 19, Color("ffd88a")); tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tx.size_flags_vertical = Control.SIZE_SHRINK_CENTER; var q := Kit.row([_medal(n, 40), tx, _medal({"icon": "repeat", "col": "8a8478"}, 24)], 8); b.add_child(q); Kit.fill(q); q.offset_left = 8; q.offset_right = -6
	for c in q.find_children("*", "Control", true, false): c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.pressed.connect(func(): _choose(tr, k)); return b
func _fork(tr: Dictionary, k: String) -> Control: ## two ways to take a skill, kept to one line each until asked
	var T: Dictionary = Db.t.trees[tr.tree]; var o: String = T[k].no; var why := Game.why_not(tr.tree, k); var form: bool = T[k].get("what", "") == "form"
	var a: Array = [_cap("Choose its form" if form else "Choose one", 19, Kit.GOLD if why == "" else Kit.DIM)]
	for q in [mini(int(k.right(1)), int(o.right(1))), maxi(int(k.right(1)), int(o.right(1)))]: var id := k.left(k.rfind("_") + 1) + str(q) if tr.tree != "mastery" else ("x_%d" % (24 + (int(k.substr(2)) - 24) % 3) if q == mini(int(k.right(1)), int(o.right(1))) else "x_%d" % (27 + (int(k.substr(2)) - 24) % 3)); var l := Kit.wrap(T[id].name, 20, Kit.TEXT if why == "" else Color("a8a294")); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.size_flags_vertical = Control.SIZE_SHRINK_CENTER; a.append(Kit.row([_medal(T[id], 38, why == ""), l], 8))
	var b := Kit.button("Choose" if why == "" else "Look closer", func(): _choose(tr, k), 0, why == ""); b.custom_minimum_size.y = 48; a.append(b); if why != "": a.append(Kit.wrap(why, 18, Color("aab4d8")))
	return Kit.col(a, 5)
func _choose(tr: Dictionary, k: String) -> void: ## both sides next to each other, with what each becomes
	var T: Dictionary = Db.t.trees[tr.tree]; var ids := [k, T[k].no]; ids.sort(); var row := Kit.row([], 18); var had := ""; for q: String in ids: if Game.rank(q) > 0: had = q
	var pop := []
	for id: String in ids:
		var n: Dictionary = T[id]; var why := Game.why_not(tr.tree, id); var t := Kit.wrap(n.name, 27, Color("ffd88a")); t.add_theme_font_override("font", Kit.bold); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; var ds := Kit.wrap(n.desc, 22); var a: Array = [_medal(n, 92), t, ds]
		for d in T: if T[d].req == id and T[d].get("what", "") == "deep": a += [Kit.rule(), Kit.wrap("Later, at level %d: %s" % [int(T[d].lv), T[d].name], 19, Kit.GOLD if Game.rank(d) > 0 else Color("aab4d8")), Kit.wrap(T[d].desc, 19, Kit.DIM)]
		var f := Control.new(); f.size_flags_vertical = Control.SIZE_EXPAND_FILL; a.append(f)
		if Game.rank(id) > 0: a.append(_cap("This is yours", 22, Color("7fe07a")))
		elif had != "": a.append(Kit.cost(Game.SWAP)); a.append(_off(Kit.button("Trade for this", func(): if Game.swap(tr.tree, id): Sfx.play("level", -4); again(), 0, true), not Game.can(Game.SWAP)))
		elif why == "": a.append(Kit.button("Take this", func(): if Game.learn(tr.tree, id): Sfx.play("level", -2); again(), 0, true))
		else: a.append(_cap(why, 20, Kit.DIM))
		var c := Kit.col(a, 8); c.custom_minimum_size.x = 420; c.size_flags_vertical = Control.SIZE_EXPAND_FILL; var cd := Kit.card([c], Kit.GOLD if Game.rank(id) > 0 or why == "" else Kit.EDGE); cd.get_child(0).size_flags_vertical = Control.SIZE_EXPAND_FILL; row.add_child(cd)
	pop.append(_cap(tr.name, 32, Kit.GOLD)); if had != "": pop.append(_cap("Your teacher will retrain you. Nothing else is lost.", 20, Kit.DIM))
	pop.append(row); popup(pop, 960, "Back")
func _road(tr: Dictionary) -> void: ## every step on one road, for anyone who wants to plan
	var T: Dictionary = Db.t.trees[tr.tree]; var a := [Kit.label(tr.name, 34, Kit.GOLD, true)]
	for k in tr.ids:
		var n: Dictionary = T[k]; var why := Game.why_not(tr.tree, k); var rk := Game.rank(k); var mx := int(n.get("ranks", 1)); var tx := Kit.col([Kit.wrap(n.name, 22, Kit.TEXT if rk > 0 or why == "" else Color("a8a294")), Kit.wrap(n.desc + (" each rank" if mx > 1 else "") + (" Only in this stance." if n.has("stance") else ""), 19, Kit.MOON if rk > 0 or why == "" else Kit.DIM)], 1); tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var g := Control.new(); g.custom_minimum_size = Vector2(48, 48); var col := Color(n.col).lightened(0.25) if n.get("col", "") != "" else Color("d8c8a0"); g.draw.connect(func(): g.draw_texture_rect(Kit.tex("medal"), Rect2(0, 0, 48, 48), false, Color.WHITE if rk > 0 else Color(0.6, 0.6, 0.66)); Kit.icon(g, n.get("icon", "key"), Vector2(24, 24), 18, col if rk > 0 or why == "" else Color(col, 0.45))); g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var st: Control = Kit.button("Learn", func(): if Game.learn(tr.tree, k): Sfx.play("level", -6); again(); _road(tr), 110, true) if why == "" else Kit.label("%d of %d" % [rk, mx] if why == "Mastered" or rk > 0 else ("Level %d" % (int(n.get("lv", 1)) + int(n.get("step", 0)) * rk) if why.begins_with("Opens") else ("Shut" if why.begins_with("Shut") else "Not yet")), 19, Kit.GOLD if rk > 0 else Kit.DIM); st.size_flags_vertical = Control.SIZE_SHRINK_CENTER; a.append(Kit.card([Kit.row([g, tx, st], 12)], Kit.GOLD if rk > 0 else Kit.EDGE))
	popup(a, 760, "Back")
func _paths() -> Control: ## the one choice that changes how the class is played
	var h := Game.hero(); var C := Kit.col([_cap("Your Path", 25, Kit.GOLD), Kit.wrap("Chosen once, at level 12. Taking back your points lets you choose again.", 18, Kit.DIM)], 8)
	for i in 2:
		var p: Dictionary = Game.cls().paths[i]; if h.path >= 0 and h.path != i: continue
		var t := Kit.wrap(p.name, 23, Color("efe3c8")); t.add_theme_font_override("font", Kit.bold); C.add_child(t); C.add_child(Kit.wrap(p.desc, 19, Kit.MOON)); if h.path == i: C.add_child(Kit.label("You walk this Path", 20, Color("7fe07a"), true)); continue
		var b := _off(Kit.button("Path: " + p.name if h.level >= 12 else "Opens at level 12", func(): popup([Kit.label(p.name, 34, Kit.GOLD, true), Kit.wrap(p.desc), Kit.button("Walk this Path", func(): h.path = i; Game.save(); again(), 0, true)], 620, "Not yet"), 0, true), h.level < 12); b.add_theme_font_size_override("font_size", 19); C.add_child(b); if i == 0: C.add_child(_cap("or", 18, Kit.DIM))
	C.size_flags_vertical = Control.SIZE_EXPAND_FILL; var cd := Kit.card([C], Kit.GOLD if h.level >= 12 and h.path < 0 else Kit.EDGE); cd.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cd.custom_minimum_size.x = 250; return cd
var cmode := "make"
func _modes(a: String, b: String) -> void:
	var r := Kit.row([], 8); for q in [["make", a], ["mend", b]]: var x := Kit.button(q[1], func(): cmode = q[0]; sel = null; again(), 230, cmode == q[0]); x.custom_minimum_size.y = 50; r.add_child(x)
	body.add_child(r)
func _low(s: String) -> String: # mid-sentence, unless it opens with somebody's name
	var w := s.get_slice(" ", 0).trim_suffix("'s").trim_suffix(","); return s if TownSim.ppl().any(func(v): return String(v.name).begins_with(w + " ") or v.name == w) else s.left(1).to_lower() + s.substr(1)

func _make(g: Control, t: String, d: String, c: Dictionary, ok: bool, f: Callable, ic := "i_medicine") -> void: ## a thing that can be made, with what it costs
	var b := _off(Kit.button(t, func(): _work(c, f), 0, ok and Game.can(c)), not ok or not Game.can(c)); var tx := Kit.col([Kit.wrap(d, 21, Kit.TEXT), Kit.cost(c)], 4); tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tx.alignment = BoxContainer.ALIGNMENT_CENTER; var cd := Kit.card([Kit.row([Kit.pic(ic, 104, not ok), tx], 14), b], Kit.EDGE); cd.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(cd)
func _grid2() -> GridContainer:
	var g := GridContainer.new(); g.columns = 2; for x in ["h_separation", "v_separation"]: g.add_theme_constant_override(x, 12)
	return g
func _bench(f: Callable) -> void: ## pick a piece on the left, work on it on the right
	var all: Array = Game.hero().equip.values() + Game.s.inv.filter(func(i): return i.rar >= 1); var g := GridContainer.new(); g.columns = 6; for x in ["h_separation", "v_separation"]: g.add_theme_constant_override(x, 8)
	for it in all: g.add_child(Kit.tile(it, "", 96, is_same(sel, it), 0, func(): sel = it; again()))
	var R := Kit.col([], 10); if sel is Dictionary and sel.has("traits"): R.add_child(Kit.card([Kit.rich(Game.item_text(sel))], Kit.rar(sel))); f.call(R, sel)
	else: R.add_child(Kit.wrap("Tap a piece to put it on the bench.", 24, Kit.DIM))
	two(g, R, 1.0, 1.0)
func _p_craft() -> void:
	_modes("Make something", "Improve a piece"); var sm := TownSim.lvl("smithy"); var lv: int = Game.hero().level; var disc := 1.0 - minf(0.3, TownSim.crew("smith") * 0.08); var q := func(c: Dictionary) -> Dictionary:
		var o := {}; for k in c: o[k] = maxi(1, int(ceil(c[k] * disc)))
		return o
	var mx: int = [0, 2, 3, 4][sm]; var luck := 0.25 * sm + 0.25 * TownSim.crew("smith")
	if cmode == "make":
		body.add_child(Kit.purse(false)); var g := _grid2(); _make(g, "Forge a weapon", "For your class, up to %s." % Db.t.rarity[str(mx)].name, q.call({"iron": 12, "wood": 6, "gold": 20}), sm > 0, func(): var w: Array = Game.cls().weapons; made(Game.make_weapon(w[randi() % 3], mini(Game.roll_rarity(luck, 1), mx), lv)), Game.cls().weapons[0])
		_make(g, "Forge armor", "A random slot. Good smiths raise the odds.", q.call({"iron": 8, "cloth": 6, "gold": 15}), sm > 0, func(): made(Game.make_armor(Game.SLOTS[1 + randi() % 7], mini(Game.roll_rarity(luck, 1), mx), lv, "")), "i_chest"); var U := {"pale_wool": "pale", "mire_heart": "drowned", "cinder_antler": "cinder"}
		for u: String in U: if Game.res(u) > 0: var sid: String = U[u]; _make(g, "Forge %s" % Db.t.sets[sid].name, "An Epic piece of the %s set.%s" % [Db.t.sets[sid].name, "" if sm > 1 else " Needs a level 2 smithy."], q.call({u: 3, "iron": 10}), sm > 1, func(): made(Game.make_armor(Game.SLOTS[1 + randi() % 7], 3, lv, sid)), "i_" + u)
		body.add_child(Kit.scroll(g)); return
	_bench(func(R: Control, it: Dictionary):
		if it.up >= 3 * sm: R.add_child(Kit.wrap("As far as this forge can take it.%s" % (" A better smithy could go further." if sm < 3 else ""), 21, Kit.DIM)); return
		var uc: Dictionary = q.call({"iron": 4 + 3 * int(it.up), "gold": 10 + 10 * int(it.up)}); R.add_child(Kit.cost(uc)); R.add_child(_off(Kit.button("Upgrade to +%d" % (it.up + 1), func(): if Game.pay(uc): it.up += 1; Sfx.play("heavy"); Game.save(); again(), 0, true), not Game.can(uc))))
func made(it: Dictionary) -> void: Game.give(it); popup([Kit.label("Still warm", 32, Kit.GOLD, true), Kit.row([Kit.tile(it, "", 104), Kit.rich(Game.item_text(it))], 16)], 600, "Good")
func _p_tinker() -> void:
	_modes("Mix and mend", "Change a trait"); var ws := TownSim.lvl("workshop"); if cmode == "make":
		body.add_child(Kit.purse(false)); var g := _grid2(); _make(g, "Brew medicine", "Three doses.", {"herbs": 4, "water": 3}, ws > 0, func(): Game.add("medicine", 3)); _make(g, "Purify marsh water", "Salt and charcoal. 20 water.", {"salt": 2, "wood": 5}, ws > 0, func(): Game.add("water", 20), "i_water"); _make(g, "Salt the meat", "Bone broth and brine. 16 food.", {"salt": 2, "bone": 5}, ws > 0, func(): Game.add("food", 16), "berries"); _make(g, "Grind bonemeal", "Five seeds, well fed.", {"bone": 6, "food": 4}, ws > 0, func(): Game.add("seeds", 5), "seeds"); body.add_child(Kit.scroll(g)); return
	_bench(func(R: Control, it: Dictionary):
		var c := {"salt": 3, "herbs": 3, "gold": 20}; R.add_child(Kit.wrap("Swap one trait for another, by luck.", 21, Kit.DIM)); R.add_child(Kit.cost(c))
		for t in it.traits.keys(): R.add_child(_off(Kit.button("Reroll %s" % Db.t.traits[t].name, func(): if Game.pay(c): it.traits.erase(t); var ks: Array = Db.t.traits.keys().filter(func(x): return x != t and not it.traits.has(x)); Game.add_trait(it.traits, ks[randi() % ks.size()], int(it.rar)); Sfx.play("holy"); Game.save(); again()), not Game.can(c))))
func _p_beasts() -> void: _kennel()
func _p_home() -> void: _house()
