extends Node
## Screen router and every menu. One 3D stage at a time (den, hunt or fight) with UI on top.
var stage: Node; var layer: CanvasLayer; var ui: Control; var screen := ""; var rig: BugRig; var den_cam: Camera3D; var spin := -.35; var spin_v := 0.0; var fight: Fight; var lan: Lan; var gov: Gov; var modal: Control; var back_to: Callable; var toast_l: Label; var warm := 0.0; var sel_slot := "weapon"

func _ready() -> void:
	get_tree().quit_on_go_back = false; layer = CanvasLayer.new(); layer.layer = 5; add_child(layer); lan = Lan.new(); lan.name = "Lan"; add_child(lan); process_mode = Node.PROCESS_MODE_ALWAYS
	lan.lost.connect(_lan_lost); gov = Gov.new(); add_child(gov); Ui.palette(Game.cfg.safe); title()
## While you read a menu, the next place loads: the pit you are due in and what your bug wears.
var ahead := {}; var queue_: Array = []
func warm_up() -> void:
	var r: Dictionary = Data.REGIONS[0]; for x in Data.REGIONS.size(): if Game.unlocked_region(x): r = Data.REGIONS[x]
	var wall: Array = {"rotwood": ["log_bay", "timber"], "ossuary": ["bone_bay", "bone"], "gloamcap": ["cave_bay", "cavern"], "amber": ["colosseum_bay", "stone"]}[r.key]; var l := ["env/%s.glb" % wall[0]]
	for t in ["col", "orm", "nrm"]: l.append_array(["env/%s_%s.png" % [wall[1], t], "env/flora_%s.png" % t, "bugs/miteling_%s.png" % t, "gear/weapons_%s.png" % t])
	for v in Data.RIVALS: if Data.REGIONS[v.region].key == r.key: l.append("bugs/%s.glb" % v.species); for t in ["col", "orm", "nrm"]: l.append("bugs/%s_%s.png" % [v.species, t])
	for k in ahead.keys(): if k not in l: ahead.erase(k)
	queue_ = queue_.filter(func(k): return k in l)
	for q in l: if not ahead.has(q) and q not in queue_: queue_.append(q)
func _load_ahead() -> void:   # one file at a time, on a loader thread
	if queue_.is_empty(): return
	var q := "res://assets/" + str(queue_[0]); var st := ResourceLoader.load_threaded_get_status(q)
	match st:
		ResourceLoader.THREAD_LOAD_INVALID_RESOURCE: if ResourceLoader.load_threaded_request(q) != OK: queue_.pop_front()
		ResourceLoader.THREAD_LOAD_LOADED: ahead[queue_[0]] = ResourceLoader.load_threaded_get(q); queue_.pop_front()
		ResourceLoader.THREAD_LOAD_FAILED: queue_.pop_front()
func watch_stage() -> void: if gov.stage != stage: gov.watch(stage)
func _notification(w: int) -> void:
	if w == NOTIFICATION_APPLICATION_PAUSED and fight and is_instance_valid(fight):
		if fight.mode == "ai": Game.checkpoint(fight.sim)
		if fight is TitanFight and not fight.sim.over: Game.titan_check(fight.sim.state())
		if screen == "fight" and fight.mode in ["ai", "titan", "yard", "spar"]: pause()
	if w == NOTIFICATION_WM_GO_BACK_REQUEST:
		if modal: close_modal()
		elif screen == "fight": pause()
		elif back_to.is_valid(): back_to.call()
		elif screen == "title": get_tree().quit()

# ------------------------------------------------------------------ plumbing
func clear_ui(name_: String, back := Callable()) -> Control:
	close_modal()
	if ui: ui.queue_free()
	if toast_l and is_instance_valid(toast_l): toast_l.queue_free()   # a message belongs to the screen it was shown on
	screen = name_; back_to = back; ui = Control.new(); ui.theme = Ui.theme(); layer.add_child(ui); Ui.full(ui); ui.mouse_filter = Control.MOUSE_FILTER_PASS; if name_ not in ["fight", "hunt", "wait", "verdict", "fate"]: _scrim()
	return ui
func clear_stage() -> void:
	if stage: stage.queue_free(); stage = null
	fight = null; rig = null; BugRig._mats.clear(); ArenaSet.cache.clear()   # the old stage lives to the end of the frame, so what the next one shares is not loaded twice
func close_modal() -> void: if modal: modal.queue_free(); modal = null
func margin(parent: Control) -> MarginContainer:
	var m := MarginContainer.new(); var s := Ui.safe(ui); for k in [["left", s.x], ["top", s.y], ["right", s.z], ["bottom", s.w]]: m.add_theme_constant_override("margin_" + k[0], int(k[1]))
	parent.add_child(m); Ui.full(m); m.mouse_filter = Control.MOUSE_FILTER_IGNORE; return m
func vb(sep := 10) -> VBoxContainer: var v := VBoxContainer.new(); v.add_theme_constant_override("separation", sep); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; return v
func hb(sep := 12) -> HBoxContainer: var h := HBoxContainer.new(); h.add_theme_constant_override("separation", sep); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; return h
func gap(p: Control, x := 0.0) -> void: var c := Control.new(); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.size_flags_vertical = Control.SIZE_EXPAND_FILL; c.custom_minimum_size.x = x; p.add_child(c)
func panel(child: Control, bg := Color(Ui.PANEL, .92), edge := Ui.EDGE) -> PanelContainer: var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", Ui.box(bg, edge, 2, 6, 18)); p.add_child(child); return p
func icon(path: String, s: float) -> TextureRect: var t := TextureRect.new(); t.texture = load(path); t.custom_minimum_size = Vector2(s, s); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; t.mouse_filter = Control.MOUSE_FILTER_IGNORE; return t
func scroll(child: Control, vertical := true) -> ScrollContainer: var s := ScrollContainer.new(); s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if vertical else ScrollContainer.SCROLL_MODE_AUTO; s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if vertical else ScrollContainer.SCROLL_MODE_DISABLED; s.size_flags_vertical = Control.SIZE_EXPAND_FILL; s.size_flags_horizontal = Control.SIZE_EXPAND_FILL; child.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s.add_child(child); return s
func open_modal(child: Control, dismiss := true) -> void:
	close_modal(); modal = ColorRect.new(); (modal as ColorRect).color = Color(.04, .03, .02, .78); ui.add_child(modal); Ui.full(modal); var c := CenterContainer.new(); modal.add_child(c); Ui.full(c); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.add_child(panel(child, Color(Ui.PANEL, .98), Ui.AMBER.darkened(.4)))
	if dismiss: modal.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: close_modal())
func ask(t: String, body: String, yes: String, fn: Callable, no := "Cancel") -> void:
	var v := vb(16); v.add_child(Ui.label(t, 40, Ui.BONE, true)); v.add_child(Ui.wrap(body, 25, Ui.DIM, 560)); var h := hb(); gap(h); h.add_child(Ui.button(no, close_modal)); h.add_child(Ui.button(yes, func(): close_modal(); fn.call(), true)); v.add_child(h); open_modal(v)
func toast(t: String) -> void:
	if toast_l and is_instance_valid(toast_l): toast_l.queue_free()
	toast_l = Ui.label(t, 26); toast_l.theme = Ui.theme(); var sb := Ui.box(Color(Ui.INK, .92), Ui.AMBER.darkened(.3), 2, 6, 14); toast_l.add_theme_stylebox_override("normal", sb); layer.add_child(toast_l); toast_l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP); toast_l.grow_horizontal = Control.GROW_DIRECTION_BOTH; toast_l.position.y = 24; var l := toast_l; var tw := l.create_tween(); tw.tween_interval(2.6); tw.tween_property(l, "modulate:a", 0.0, .4); tw.tween_callback(l.queue_free)
func header(m: Control, t: String, sub := "", back := Callable()) -> VBoxContainer:
	var v := vb(12); m.add_child(v); var h := hb(18); v.add_child(h); if back.is_valid(): h.add_child(Ui.button("Back", back)); back_to = back
	var tv := vb(-4); h.add_child(tv); tv.add_child(Ui.label(t, 46, Ui.BONE, true)); if sub != "": tv.add_child(Ui.label(sub, 23, Ui.DIM))
	gap(h); h.add_child(_amber()); return v
func _amber() -> Control: var h := hb(8); var d := ColorRect.new(); d.color = Ui.AMBER; d.custom_minimum_size = Vector2(16, 16); d.rotation = PI / 4; d.pivot_offset = Vector2(8, 8); d.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(d); h.add_child(Ui.label(str(Game.p.amber) + " amber", 28, Ui.AMBER)); return h

# ------------------------------------------------------------------ 3D den
func den_stage(bug: Dictionary, region := 0) -> void:
	if not (stage is ArenaSet):
		clear_stage(); var a := ArenaSet.new(); stage = a; add_child(a); var r: Dictionary = Data.REGIONS[region].duplicate(); r.sun_rot = Vector3(-34, 38, 0); r.sun_e = 1.25; r.sun = Color("ffc890"); r.sky_top = Color("1b2433"); r.sky_hor = Color("6a4a3a"); r.fog = Color("2c2220"); r.amb = .55; r.ground_a = Color("3a2c20"); r.ground_b = Color("6a5238"); a.light(r); a.ground(60); a.env.fog_density = .045; a.sun.directional_shadow_max_distance = 12; var st := ArenaSet.env_mat("stone", r.stone, r.ember); var fl := ArenaSet.env_mat("flora", r.flora, r.ember, .35)
		a.many("beetle_gate", st, [Transform3D(Basis(), Vector3(0, 0, -6.6))]); a.many("colosseum_bay", st, [ArenaSet.at(PI - .62, 7.4), ArenaSet.at(PI + .62, 7.4), ArenaSet.at(PI - 1.18, 8.0), ArenaSet.at(PI + 1.18, 8.0)]); a.many("brazier", st, [Transform3D(Basis(), Vector3(-2.5, 0, -2.3)), Transform3D(Basis(), Vector3(2.5, 0, -2.3))]); a._fire(Vector3(-2.5, 1.35, -2.3), r.ember); a._fire(Vector3(2.5, 1.35, -2.3), r.ember)
		a.many("grass_blades", fl, [Transform3D(Basis().scaled(Vector3.ONE * .8), Vector3(-3.8, 0, -3.4)), Transform3D(Basis(Vector3.UP, 2).scaled(Vector3.ONE * .7), Vector3(3.7, 0, -3.2)), Transform3D(Basis(Vector3.UP, 4).scaled(Vector3.ONE * .45), Vector3(-3.2, 0, -.6))]); a.many("boulder", st, [Transform3D(Basis().scaled(Vector3(1.5, .34, 1.5)), Vector3(0, -.02, 0))]); a._motes(r); den_cam = Camera3D.new(); den_cam.fov = 34; a.add_child(den_cam); den_cam.current = true
	if rig and is_instance_valid(rig): rig.queue_free(); rig = null
	if not bug.is_empty(): rig = BugRig.new(); stage.add_child(rig); rig.build(bug); rig.position = Vector3(0, .13, 0); warm = 0
func _process(d: float) -> void:
	if gov: watch_stage()
	_load_ahead()
	if stage is ArenaSet and den_cam and is_instance_valid(den_cam):
		var off := {"den": .0, "outfit": 1.0, "title": -1.2}.get(screen, 0.0) as float; var p := Vector3(off * .9, 1.55, 6.3); den_cam.look_at_from_position(p, Vector3(off * .9, 1.25, 0))
		if rig and is_instance_valid(rig): spin += spin_v * d; spin_v = lerpf(spin_v, 0, 1 - exp(-d * 3)); rig.rotation.y = spin; rig.idle(rig.weapon_nodes.size() > 0); rig.animate(d)
func _unhandled_input(e: InputEvent) -> void:
	if stage is ArenaSet and e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT: spin_v = clampf(e.relative.x * .5, -9, 9)

# ------------------------------------------------------------------ title
func title() -> void:
	clear_ui("title"); var show := Game.active(); den_stage(show if show else {"species": "goliarch", "level": 9, "gear": {"weapon": {"key": "mandible_greatblade", "rarity": 2}, "plate": {"key": "bronze_plate", "rarity": 1}, "greaves": {"key": "bronze_greave", "rarity": 1}}}); Sfx.play_music("mus_den")
	var m := margin(ui); var h := hb(); m.add_child(h); var v := vb(12); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.custom_minimum_size.x = 520; h.add_child(v); v.add_child(Ui.label("Carapace", 132, Ui.BONE, true)); v.add_child(Ui.wrap("Catch a bug. Arm it. Send it into the pit. If it falls, it may not come back.", 28, Ui.DIM, 500)); var sp := Control.new(); sp.custom_minimum_size.y = 14; v.add_child(sp)
	var bs := vb(10); bs.custom_minimum_size.x = 340; bs.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; v.add_child(bs)
	if Game.p.pending.size() and not Game.bug(Game.p.pending.bug).is_empty(): bs.add_child(Ui.button("Return to the bout", resume_bout, true, 76)); bs.add_child(Ui.wrap("%s is still in the pit with %s." % [Game.bug(Game.p.pending.bug).name, "the Long Night" if Game.p.pending.has("night") else (Titans.at(Game.p.pending.titan).name if Game.p.pending.has("titan") else Data.rival(Game.p.pending.rival).name)], 22, Ui.BLOOD.lightened(.25), 420))
	elif Game.p.night.size(): bs.add_child(Ui.button("Return to the night", night_choose, true, 76)); bs.add_child(Ui.wrap("%s is waiting between bouts." % Game.bug(Game.p.night.bug).name, 22, Ui.DIM, 420))
	elif Game.p.has("spoils"): bs.add_child(Ui.button("Collect your spoils", func(): spoils_screen(Game.p.spoils, {}), true, 76))
	elif Game.p.hunts == 0: bs.add_child(Ui.button("Begin", first_hunt, true, 76))
	else: bs.add_child(Ui.button("Continue", den, true, 76))
	bs.add_child(Ui.button("Settings", settings))
const GFX := [["auto", "Automatic"], ["sharp", "Sharpest"], ["balanced", "Balanced"], ["battery", "Battery saver, 30 fps"]]
func settings() -> void:
	var v := vb(10); v.add_child(Ui.label("Settings", 44, Ui.BONE, true)); var cols := hb(34); v.add_child(cols); var a := vb(8); var b := vb(8); a.custom_minimum_size.x = 470; b.custom_minimum_size.x = 470; cols.add_child(a); cols.add_child(b)
	for k in [["Music", "music", 0.0, 1.0], ["Sound", "sfx", 0.0, 1.0], ["Button size", "hud", .85, 1.25]]:
		var h := hb(); h.add_child(Ui.wrap(k[0], 25, Ui.BONE, 150)); var s := HSlider.new(); s.min_value = k[2]; s.max_value = k[3]; s.step = .05; s.value = Game.cfg[k[1]]; s.custom_minimum_size = Vector2(290, 54); s.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(s); a.add_child(h)
		s.value_changed.connect(func(x): Game.cfg[k[1]] = x; if k[1] == "music": Sfx.music.volume_db = -9 + linear_to_db(maxf(.001, x)))
	var hg := hb(); hg.add_child(Ui.wrap("Graphics", 25, Ui.BONE, 150)); var ob := OptionButton.new(); ob.custom_minimum_size = Vector2(290, 56); for g in GFX: ob.add_item(g[1])
	ob.selected = GFX.map(func(g): return g[0]).find(Game.cfg.get("gfx", "auto")); ob.get_popup().add_theme_font_size_override("font_size", 28); ob.item_selected.connect(func(i): Game.cfg.gfx = GFX[i][0]; gov.set_mode()); hg.add_child(ob); a.add_child(hg)
	for k in [["Vibration", "haptics", a], ["Camera shake", "shake", a], ["Attack labels", "assist", b], ["Damage numbers", "numbers", b], ["Left-handed controls", "lefty", b], ["Colour-safe bars and arcs", "safe", b], ["Slower rival attacks", "ease", b]]:
		var c := CheckButton.new(); c.text = k[0]; c.button_pressed = Game.cfg[k[1]]; c.custom_minimum_size.y = 56; c.add_theme_font_size_override("font_size", 25); for st in ["pressed", "hover_pressed", "normal", "hover"]: c.add_theme_stylebox_override(st, Ui.box(Color(Ui.INK, .5), Ui.EDGE, 1, 5, 12))
		c.toggled.connect(func(x): Game.cfg[k[1]] = x; Ui.palette(Game.cfg.safe)); (k[2] as Control).add_child(c)
	var h2 := hb(); if screen != "fight": h2.add_child(Ui.button("Erase progress", func(): ask("Erase everything?", "Every bug, item and win on this device is deleted. This cannot be undone.", "Erase", func(): Game.wipe(); clear_stage(); title())))
	gap(h2); h2.add_child(Ui.button("Done", func(): Game.save(); close_modal(); if screen == "fight": pause(), true)); v.add_child(h2); open_modal(v, false)

# ------------------------------------------------------------------ den
func stat_line(p: Control, n: String, v: float, mx: float, txt := "") -> void:
	var h := hb(10); h.add_child(Ui.wrap(n, 22, Ui.DIM, 92)); var b := ProgressBar.new(); b.max_value = mx; b.value = v; b.show_percentage = false; b.custom_minimum_size = Vector2(170 if not p is GridContainer else 78, 12); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(b); h.add_child(Ui.label(txt if txt != "" else str(int(round(v))), 22)); p.add_child(h)
func bug_card(b: Dictionary) -> VBoxContainer:
	var sp: Dictionary = Data.SPECIES[b.species]; var s := Data.stats(b); var busy: bool = b.has("blood") or b.get("molts", []).size() > 0; var v := vb(4 if busy else 5); var nr := hb(10); v.add_child(nr); nr.add_child(Ui.label(b.name, 42, Ui.BONE, true)); if b.has("morph"): gap(nr); nr.add_child(Ui.label("%s morph" % Data.MORPHS[b.morph].name, 21, (Data.MORPHS[b.morph].col as Color).lerp(Ui.BONE, .45)))
	v.add_child(Ui.label("%s, level %d%s" % [sp.name, b.level, ["", "  Silver link", "  Gold link"][b.get("grade", 0)]], 24, Ui.AMBER)); v.add_child(Ui.label("%s  %s" % [sp.role, sp.kind], 21, Ui.DIM))
	var tr := Game.points(b); var ln := []
	if tr: ln.append("Trained %d/%d" % [tr, Data.TRAIN_ALL])
	if b.has("blood"): ln.append("%s blood, %s +%d%%" % [Data.SPECIES[b.blood].name, Data.TRAIN[Data.GIFT[b.blood]].name.to_lower(), roundi((Data.GIFT_BY[Data.GIFT[b.blood]] - 1.0) * 100)])
	if ln.size(): v.add_child(Ui.label(".  ".join(ln), 20, Ui.LEAF))
	var wide := 460 if busy else 350
	if busy: var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 18); g.add_theme_constant_override("v_separation", 2); v.add_child(g); stat_line(g, "Vitality", s.hp, 280); stat_line(g, "Might", s.might * s.dmg, 36); stat_line(g, "Guard", s.guard, 34); stat_line(g, "Swift", s.swift, 20); stat_line(g, "Stamina", s.stam, 170); if b.has("xp") and b.level < Data.MAX_LEVEL: stat_line(g, "Next", b.xp, Game.xp_need(b.level), "%d%%" % int(100.0 * b.xp / Game.xp_need(b.level)))
	if not busy: _stats_tall(v, b, s)
	v.add_child(Ui.wrap("%s. %s" % [sp.trait, sp.trait_text], 20, Ui.BONE, wide)); v.add_child(Ui.wrap("%s. %s" % [sp.art, sp.art_text], 20, Ui.AMBER.lerp(Ui.BONE, .4), wide)); if b.get("molts", []).size(): v.add_child(Ui.wrap("Molts: %s" % ", ".join(b.molts.map(func(m): return Data.MOLTS[m].name)), 20, Ui.ICE, wide))
	return v
func _stats_tall(v: Control, b: Dictionary, s: Dictionary) -> void:
	stat_line(v, "Vitality", s.hp, 280); stat_line(v, "Might", s.might * s.dmg, 36); stat_line(v, "Guard", s.guard, 34); stat_line(v, "Swift", s.swift, 20); stat_line(v, "Stamina", s.stam, 170)
	if b.has("xp") and b.level < Data.MAX_LEVEL: stat_line(v, "Next level", b.xp, Game.xp_need(b.level), "%d / %d" % [b.xp, Game.xp_need(b.level)])
func den() -> void:
	warm_up()
	if Game.p.roster.is_empty(): empty_den(); return
	var b := Game.active(); clear_ui("den", title); den_stage(b); Sfx.play_music("mus_den"); var m := margin(ui); var v := vb(10); m.add_child(v); var top := hb(); v.add_child(top); top.add_child(_amber()); gap(top); top.add_child(Ui.button("Settings", settings))
	var mid := hb(); mid.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(mid); var card := panel(bug_card(b), Color(Ui.PANEL, .82)); card.size_flags_vertical = Control.SIZE_SHRINK_CENTER; mid.add_child(card); gap(mid)
	var due := Data.molts_due(b) > 0; var act := vb(12); act.alignment = BoxContainer.ALIGNMENT_CENTER; act.custom_minimum_size.x = 372; mid.add_child(act); if due: act.add_child(Ui.button("%s is ready to molt" % b.name, molt_screen, true, 80))
	act.add_child(Ui.button("Enter the pit", circuit, not due, 92 if not due else 76)); act.add_child(Ui.button("Outfit %s" % b.name, outfit, false, 72))
	for y in [[["Hunt", hunts], ["Habitats", habitats]], [["Train", yard], ["Long Night", night_gate]]]:
		var r1 := hb(10); act.add_child(r1); for x in y: var bt := Ui.button(x[0], x[1], false, 66); bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r1.add_child(bt)
	var r2 := hb(10); act.add_child(r2)
	for x in [["Works", works], ["Ledger", ledger]] + ([] if OS.has_feature("web") else [["Wi-Fi", lan_menu]]): var bt := Ui.button(x[0], x[1], false, 66); bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r2.add_child(bt)
	v.add_child(roster_strip(func(x): Game.p.active = x.id; Game.save(); Sfx.play("voice_" + str(x.species), -7); den()))
	var paid := Game.settle(); if paid.size(): toast("\n".join(paid.slice(0, 3)) + ("\nand %d more in the ledger" % (paid.size() - 3) if paid.size() > 3 else "")); Sfx.play("coin")
	elif not Game.p.seen.has("habitat") and not Game.p.seen.has("hab_hint") and Game.p.roster.size() > 2: Game.p.seen.hab_hint = true; Game.save(); toast("You have bugs to spare. Move one into a habitat and it trains while you fight.")
	elif Game.p.roster.size() > 1 and Game.p.wins > 0 and not Game.p.seen.has("mate_hint"): Game.p.seen.mate_hint = true; Game.save(); toast("Your other bugs can help now. One waits at the rail each bout: tap PARTNER to call it in.")
	elif Game.p.get("news", []).size(): toast("\n".join(Game.p.news)); Game.p.news = []; Game.save()
	if Game.p.wins == 0 and Game.p.bouts == 0: toast("Your first bout is waiting. New to this? Tap Train first; nothing is at stake there.")
func works() -> void:
	clear_ui("works", den); den_stage(Game.active()); var v := header(margin(ui), "Den works", "Built once, kept for good. They serve every bug you will ever own.", den); var g := GridContainer.new(); g.columns = 3; g.size_flags_vertical = Control.SIZE_EXPAND_FILL; g.add_theme_constant_override("h_separation", 14); g.add_theme_constant_override("v_separation", 14); v.add_child(g)
	for k in Data.WORKS:
		var w: Dictionary = Data.WORKS[k]; var n := Game.work(k); var c := vb(6); var top := hb(10); c.add_child(top); top.add_child(Ui.label(w.name, 32, Ui.BONE, true)); gap(top)
		for i in 3: var pip := ColorRect.new(); pip.color = Ui.AMBER if i < n else Color("3a2f25"); pip.custom_minimum_size = Vector2(26, 10); pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER; top.add_child(pip)
		c.add_child(Ui.wrap(w.text % w.by[n - 1] if n else "Not built yet.", 22, Ui.BONE if n else Ui.DIM, 400)); c.add_child(Ui.wrap(("Next: " + (w.text % w.by[n] if n else w.none)) if n < 3 else "Finished.", 21, Ui.LEAF if n < 3 else Ui.AMBER, 400)); gap(c)
		if n < 3: var bt := Ui.button("Build for %d" % Game.work_cost(k) if n == 0 else "Improve for %d" % Game.work_cost(k), func(): if Game.build(k): Sfx.play("coin"); Sfx.play("hit_heavy", -8, .8); works(); toast("%s: %s" % [w.name, w.text % w.by[Game.work(k) - 1]]), false, 60); bt.disabled = Game.p.amber < Game.work_cost(k); c.add_child(bt)
		var pn := panel(c, Color(Ui.PANEL, .92), Ui.AMBER.darkened(.4) if n == 3 else Ui.EDGE); pn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; pn.size_flags_vertical = Control.SIZE_EXPAND_FILL; g.add_child(pn)
func roster_strip(pick: Callable, chosen := Callable()) -> Control:
	var h := hb(10)
	for x in Game.p.roster:
		var on: bool = x.id == Game.p.active if not chosen.is_valid() else chosen.call(x); var bt := Button.new(); bt.custom_minimum_size = Vector2(104, 104); bt.add_theme_stylebox_override("normal", Ui.box(Color(Ui.PANEL, .9), Ui.AMBER if on else Ui.EDGE, 3 if on else 2, 6, 4)); bt.pressed.connect(pick.bind(x)); var ic := icon("res://assets/icons/%s.png" % x.species, 92); bt.add_child(ic); Ui.full(ic); var l := Ui.label("%d" % x.level, 22, Ui.BONE); l.add_theme_constant_override("outline_size", 6); l.add_theme_color_override("font_outline_color", Color.BLACK); l.position = Vector2(10, 4); bt.add_child(l); h.add_child(bt); if x.has("morph"): var dm := ColorRect.new(); dm.color = Data.MORPHS[x.morph].col; dm.size = Vector2(14, 14); dm.pivot_offset = Vector2(7, 7); dm.rotation = PI / 4; dm.position = Vector2(82, 10); dm.mouse_filter = Control.MOUSE_FILTER_IGNORE; bt.add_child(dm)
	var s := scroll(h, false); s.size_flags_vertical = Control.SIZE_SHRINK_END; s.custom_minimum_size.y = 112; return s
func empty_den() -> void:
	clear_ui("empty", title); den_stage({}); var v := vb(16); v.add_child(Ui.label("The den is quiet", 54, Ui.BONE, true)); var held := 0; for k in Game.p.taken: held += Game.p.taken[k].size()
	v.add_child(Ui.wrap(("Nobody is home, but %d live in your habitats. Old Moss" % Game.residents().size() if Game.residents().size() else "You have no bugs left. Old Moss") + " lends you one for the field, and only for the field." + ("\n%d of yours are alive in other keepers' dens. Win them back." % held if held else ""), 26, Ui.DIM, 560)); v.add_child(Ui.button("Hunt", hunts, true, 80)); if Game.residents().size(): v.add_child(Ui.button("Call one home from a habitat", habitats, false, 72))
	var c := CenterContainer.new(); ui.add_child(c); Ui.full(c); c.add_child(panel(v))

func molt_screen() -> void:
	var b := Game.active(); clear_ui("molt", den); den_stage(b); var v := header(margin(ui), "%s molts" % b.name, "The old shell splits. Choose what grows underneath. This is for life.", den); gap(v); var h := hb(18); h.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(h)
	for k in Data.molt_choice(b):
		var m: Dictionary = Data.MOLTS[k]; var c := vb(10); c.custom_minimum_size.x = 340; c.add_child(Ui.label(m.name, 38, (m.tint as Color).lerp(Ui.BONE, .25), true)); c.add_child(Ui.wrap(m.text, 24, Ui.BONE, 340)); c.add_child(Ui.button("Grow this", _molt.bind(b, k), true, 72)); h.add_child(panel(c, Color(Ui.PANEL, .92), (m.tint as Color).darkened(.3)))
func _molt(b: Dictionary, k: String) -> void:   # the shell burns away and the new bug steps out of it
	clear_ui("molting"); var tw := create_tween(); var c: Color = Data.MOLTS[k].tint; Sfx.play("break", -3, .7); Sfx.haptic(120); tw.tween_method(func(x): if is_instance_valid(rig): rig.dissolve(x, c), 0.0, 1.0, .9); await tw.finished
	Game.molt(b, k); den_stage(b); rig.dissolve(1.0, c); Sfx.play("link_done"); Sfx.play("voice_" + str(b.species), -2); var t2 := create_tween(); t2.tween_method(func(x): if is_instance_valid(rig): rig.dissolve(x, c), 1.0, 0.0, .9); await t2.finished
	den(); toast("%s grew %s." % [b.name, Data.MOLTS[k].name])

# ------------------------------------------------------------------ outfit
func outfit() -> void:
	var b := Game.active(); clear_ui("outfit", den); den_stage(b); var m := margin(ui); var v := header(m, "Outfit %s" % b.name, "", den); var mid := hb(14); mid.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(mid)
	var slots := vb(8); slots.custom_minimum_size.x = 340; mid.add_child(scroll_fixed(slots, 350))
	for s in Data.SLOTS:
		var it: Variant = b.gear.get(s); var bt := Button.new(); bt.custom_minimum_size = Vector2(0, 74); bt.add_theme_stylebox_override("normal", Ui.box(Color(Ui.PANEL, .92), Ui.AMBER if s == sel_slot else Ui.EDGE, 2, 5, 6)); bt.pressed.connect(func(): sel_slot = s; Sfx.play("tick"); outfit()); var h := hb(10); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; bt.add_child(h); Ui.full(h); h.offset_left = 8
		if it: h.add_child(icon("res://assets/icons/%s.png" % it.key, 62))
		else: var e := Control.new(); e.custom_minimum_size = Vector2(62, 62); h.add_child(e)
		var tv := vb(-4); tv.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(tv); tv.add_child(Ui.label(Data.SLOT_NAMES[s], 19, Ui.DIM)); tv.add_child(Ui.label(Data.GEAR[it.key].name if it else "Empty", 23, Data.RARITY_COLOR[it.rarity] if it else Color("6b5d4a"))); slots.add_child(bt)
	gap(mid); var list := vb(8); mid.add_child(panel(scroll_fixed(list, 470), Color(Ui.PANEL, .9))); var cur: Variant = b.gear.get(sel_slot)
	if cur: list.add_child(item_row(cur, b, true))
	var have: Array = Game.p.stash.filter(func(i): return Data.GEAR[i.key].slot == sel_slot); have.sort_custom(func(x, y): return x.rarity > y.rarity); for i in have: list.add_child(item_row(i, b, false))
	if not cur and have.is_empty(): list.add_child(Ui.wrap("Nothing for this slot yet. Win bouts to earn weapons, armour and grafts.", 24, Ui.DIM, 430))
	var st := Data.set_of(b.gear); var pw := Ui.label("Power %d%s" % [Data.power(b), "    %s armour. %s" % [Data.SETS[st].name, Data.SETS[st].text] if st != "" else ""], 30, Ui.AMBER, true); var ft := hb(16); v.add_child(ft); ft.add_child(pw); gap(ft)
	if b.level < Game.feed_cap():
		var fb := Ui.button("Feed to level %d for %d" % [b.level + 1, Game.feed_cost(b)], _feed.bind(b), false, 60); fb.disabled = Game.p.amber < Game.feed_cost(b); ft.add_child(fb)
	else: ft.add_child(Ui.label("Feeding is for bugs below your strongest", 21, Ui.DIM))
func _feed(b: Dictionary) -> void:
	if Game.feed(b): Sfx.play("coin"); outfit(); toast("%s is level %d.%s" % [b.name, b.level, " Ready to molt." if Data.molts_due(b) > 0 else ""])
func scroll_fixed(c: Control, w: float) -> ScrollContainer: var s := scroll(c); s.custom_minimum_size.x = w; s.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; return s
func gear_text(it: Dictionary) -> String:
	var g: Dictionary = Data.GEAR[it.key]; var k: float = 1.0 + .22 * it.rarity; var o := []
	if g.has("dmg"): o.append("Damage %d%%" % int(round(g.dmg * (1 + .05 * it.rarity) * 100))); o.append("Speed %d%%" % int(g.speed * 100)); o.append("Reach %.1f m" % g.reach)
	for f in [["hp", "Vitality"], ["might", "Might"], ["guard", "Guard"], ["swift", "Swift"], ["stam", "Stamina"], ["thorns", "Thorns"]]: if g.has(f[0]): var x: float = g[f[0]] * (k if g[f[0]] > 0 else 1.0); o.append("%s %+.1f" % [f[1], x] if absf(x - round(x)) > .05 else "%s %+d" % [f[1], int(round(x))])
	if g.has("frenzy"): o.append("Frenzy gain +%d%%" % int(g.frenzy * k * 100))
	if g.has("chip"): o.append("Bleeds through blocks")
	if g.has("leech"): o.append("Hits heal")
	if g.has("sweep"): o.append("Wider sweeps")
	if it.has("etch"): o.append("%s: %s" % [Data.ETCH[it.etch].name, Data.ETCH[it.etch].text])
	return ", ".join(o)
## What wearing this instead would change, biggest first. [text, better?]
func deltas(b: Dictionary, it: Dictionary) -> Array:
	var alt: Dictionary = b.duplicate(true); alt.gear[Data.GEAR[it.key].slot] = it; var x := Data.stats(b); var y := Data.stats(alt); var o := []
	for f in [["hp", "vitality", 8.0, 1.0], ["dmg", "damage", .06, 100.0], ["speed", "speed", .05, 100.0], ["might", "might", .8, 1.0], ["guard", "guard", 1.0, 1.0], ["swift", "swift", .8, 1.0], ["stam", "stamina", 8.0, 1.0], ["reach", "reach", .15, 1.0], ["thorns", "thorns", 1.0, 1.0], ["frenzy", "frenzy", .06, 100.0]]:
		var d: float = y[f[0]] - x[f[0]]; if absf(d) < f[2] * .15: continue
		var n: float = d * f[3]; o.append([absf(d) / f[2], ("%+.1f %s" % [n, f[1]] if absf(n) < 3.0 and f[3] == 1.0 else "%+d%s %s" % [roundi(n), "%" if f[3] > 1.0 else "", f[1]]), d > 0])
	o.sort_custom(func(p, q): return p[0] > q[0]); return o.slice(0, 4).map(func(z): return [z[1], z[2]])
func item_row(it: Dictionary, b: Dictionary, worn: bool) -> Control:
	var g: Dictionary = Data.GEAR[it.key]; var h := hb(12); h.add_child(icon("res://assets/icons/%s.png" % it.key, 84)); var t := vb(0); t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(t); t.add_child(Ui.label(g.name, 25, Data.RARITY_COLOR[it.rarity])); t.add_child(Ui.wrap("%s. %s" % [Data.RARITY[it.rarity], gear_text(it)], 20, Ui.DIM, 300)); var r := HFlowContainer.new(); r.add_theme_constant_override("h_separation", 8); r.add_theme_constant_override("v_separation", 6); t.add_child(r)
	if not worn:
		var alt: Dictionary = b.duplicate(true); alt.gear[g.slot] = it; var pd := Data.power(alt) - Data.power(b); var dl := HFlowContainer.new(); dl.add_theme_constant_override("h_separation", 12); t.add_child(dl); t.move_child(dl, 2); dl.add_child(Ui.label("Power %+d" % pd, 21, Ui.LEAF if pd > 0 else (Ui.BLOOD.lightened(.2) if pd < 0 else Ui.DIM)))
		for z in deltas(b, it): dl.add_child(Ui.label(z[0], 20, Ui.LEAF if z[1] else Ui.BLOOD.lightened(.2)))
	if worn: r.add_child(Ui.button("Remove", func(): Game.unequip(b, g.slot); outfit(), false, 52))
	else: r.add_child(Ui.button("Equip", func(): Game.equip(b, it); Sfx.play("grab", -6); outfit(), true, 52)); r.add_child(Ui.button("Scrap +%d" % [18, 45, 110, 260][it.rarity], func(): Game.scrap(it); Sfx.play("coin"); outfit(), false, 52))
	var c := Game.temper_cost(it); if c > 0: var tb := Ui.button("Temper %d" % c, func(): if Game.temper(it): Sfx.play("parry", -8); toast("%s is now %s." % [g.name, Data.RARITY[it.rarity]]); outfit(), false, 52); tb.disabled = Game.p.amber < c; r.add_child(tb)
	var ec := Game.etch_cost(it); if ec > 0 and it.id > 0: var eb := Ui.button("Re-etch %d" % ec, func(): if Game.re_etch(it): Sfx.play("grab", -4, 1.4); toast("%s: %s." % [Data.ETCH[it.etch].name, Data.ETCH[it.etch].text]); outfit(), false, 52); eb.disabled = Game.p.amber < ec; r.add_child(eb)
	return h

# ------------------------------------------------------------------ hunting
func region_cards(fn: Callable, detail: Callable, art := true) -> Control:
	var h := hb(14); h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for i in Data.REGIONS.size():
		var r: Dictionary = Data.REGIONS[i]; var open := Game.unlocked_region(i); var v := vb(8); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_child(Ui.label(r.name, 36, Ui.BONE if open else Color("6b5d4a"), true)); v.add_child(Ui.wrap(r.blurb if open else "Beat the champion of %s to travel here." % Data.REGIONS[i - 1].name, 22, Ui.DIM, 220)); if open: v.add_child(detail.call(i))
		var ch := icon("res://assets/icons/%s.png" % Data.rival(Game._champ(i)).species, 190 if art else 60); ch.modulate = Color(1, 1, 1, float(art)) if open else Color(.12, .10, .09); ch.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(ch); var bt := Ui.button("Go", fn.bind(i), true); bt.disabled = not open; v.add_child(bt); var p := panel(v, Color((r.ground_a as Color).lerp(Ui.PANEL, .72), .95), (r.ember as Color).darkened(.35) if open else Ui.EDGE); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(p)
	return h
func hunts() -> void:
	if Game.full(): ask("No room for more", "The den and every open habitat are full. Improve a habitat for another place, or release a bug from the Memorial screen.", "Open habitats", habitats); return
	clear_ui("hunts", den); den_stage(Game.active()); var v := header(margin(ui), "Hunting grounds", "Out here your bugs can be driven off, never killed.", den)
	v.add_child(region_cards(func(i): begin_hunt(i), _wild_icons, false)); if Game.p.roster.size() > 3: var th := hb(14); v.add_child(th); th.add_child(Ui.wrap("Pick up to three to take along", 22, Ui.DIM, 170)); var on: Array = hunt_team().map(func(b): return b.id); th.add_child(roster_strip(_toggle_team, func(x): return x.id in on))
func _toggle_team(x: Dictionary) -> void:
	var t: Array = hunt_team().map(func(b): return b.id)
	if x.id in t:
		if t.size() > 1: t.erase(x.id)
	else:
		if t.size() >= 3: t.pop_front()
		t.append(x.id)
	Game.p.team = t; Game.save(); Sfx.play("tick"); hunts()
func hunt_team() -> Array:
	var picked: Array = Game.p.get("team", []).map(func(i): return Game.bug(i)).filter(func(b): return not b.is_empty()); if picked.size(): return picked
	var t: Array = Game.p.roster.duplicate(); t.sort_custom(func(a, b): return a.level > b.level); return t.slice(0, 3) if t.size() else [{"id": -5, "species": "formaul", "name": "Loaner", "level": 2, "gear": {}}]
func first_hunt() -> void:
	clear_ui("intro"); var c := CenterContainer.new(); ui.add_child(c); Ui.full(c); var v := vb(16); v.add_child(Ui.label("Old Moss, Gate Warden", 40, Ui.AMBER, true)); v.add_child(Ui.wrap("No bug, no bout. Take mine out to the Rotwood and stand it next to something wild. They'll size each other up. You keep the rhythm. Get it right and the wild one follows you home.", 28, Ui.BONE, 640)); v.add_child(Ui.button("Into the Rotwood", func(): begin_hunt(0, true), true, 80)); c.add_child(panel(v))
func begin_hunt(i: int, first := false) -> void:
	clear_stage(); clear_ui("hunt"); ui.visible = false; var h := Hunt.new(); stage = h; add_child(h); h.start(Game.region(i), hunt_team(), Game.rng.randi(), first, Game.morph_luck(), Game.work("larder")); h.finished.connect(func(got): hunt_done(got, i))
func hunt_done(got: Array, i: int) -> void:
	Game.p.hunts += 1; Game.pass_day(); Game.p.dry = int(Game.p.get("dry", 0)) + 1; var names := []; var pay := 0
	for u in got:
		pay += Game.linked(i, u.grade); var b := Game.new_bug(u.bug.species, Game.arrival(u.bug.level), u.grade); if u.bug.has("morph"): b.morph = u.bug.morph; Game.bump("morph"); Game.p.dry = 0
		var where := Game.place(b); Game.save()
		if where != "": names.append(b); if where != "den": b.sent = where
		if where == "den": Game.p.active = b.id if Game.p.roster.size() == 1 else Game.p.active
	Game.save(); clear_stage()
	if Game.p.roster.is_empty():
		if Game.p.bouts == 0: Game.p.hunts = 0
		Game.save(); first_miss(i); return
	if names.is_empty(): den(); toast("Nothing caught this time."); return
	clear_ui("caught", den); den_stage(names[0]); var c := CenterContainer.new(); ui.add_child(c); Ui.full(c); c.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE); c.offset_left = -620; var v := vb(12); v.add_child(Ui.label("Caught", 52, Ui.AMBER, true)); if names.any(func(b): return b.has("morph")): Sfx.play("sting_morph", -2, 1.0, 0)
	for b in names:
		var h := hb(14); h.add_child(icon("res://assets/icons/%s.png" % b.species, 96)); var t := vb(0); t.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(t); t.add_child(Ui.label(b.name, 32, Ui.BONE, true)); if b.has("morph"): t.add_child(Ui.label("%s, a rare morph" % Data.MORPHS[b.morph].name, 22, (Data.MORPHS[b.morph].col as Color).lerp(Ui.BONE, .45)))
		t.add_child(Ui.label("%s, level %d, %s link" % [Data.SPECIES[b.species].name, b.level, ["bronze", "silver", "gold"][b.grade]], 23, Ui.DIM)); if b.has("sent"): t.add_child(Ui.label("The den is full, so it went to %s" % b.sent, 21, Ui.LEAF)); b.erase("sent")
		v.add_child(h)
	v.add_child(Ui.label("+%d amber for the links" % pay, 24, Ui.AMBER)); var ch := Game._champ(i); if ch not in Game.p.beaten: var left := Game.needs_links(ch); v.add_child(Ui.wrap("%s will meet you now." % Data.rival(ch).name if left == 0 else "Link %d more here and %s will meet you." % [left, Data.rival(ch).name], 22, Ui.DIM, 380))
	v.add_child(Ui.button("Bring them home", den, true, 76)); c.add_child(panel(v))
func first_miss(i: int) -> void: clear_ui("miss", title); den_stage({}); var c := CenterContainer.new(); ui.add_child(c); Ui.full(c); var v := vb(14); v.add_child(Ui.label("It got away", 46, Ui.BONE, true)); v.add_child(Ui.wrap("Get beside it, tap Link, and hit the ring as each disc lands. A link keeps most of its progress between turns.", 26, Ui.DIM, 560)); v.add_child(Ui.button("Try again", func(): begin_hunt(i, Game.p.bouts == 0), true, 76)); c.add_child(panel(v))

# ------------------------------------------------------------------ habitats
var hab_i := 0; var hab_sel := -1
func habitats(i := -1) -> void:
	if i < 0: i = hab_i if Game.hab_open(hab_i) else 0
	hab_i = i; Game.p.seen.habitat = true; var h: Dictionary = Game.hab(i); var info: Dictionary = Data.HABITATS[i]; clear_ui("habitat", den); ui.mouse_filter = Control.MOUSE_FILTER_IGNORE; Sfx.play_music("mus_home")
	if not h.bugs.any(func(b): return b.id == hab_sel): hab_sel = -1
	var key := "%d/%d" % [i, h.level]
	if not (stage is Habitat) or stage.get_meta("key", "") != key: clear_stage(); var hs := Habitat.new(); hs.set_meta("key", key); stage = hs; add_child(hs); hs.start(i, h.bugs, h.level, Game.hab_room(i)); hs.picked.connect(func(b): _hab_pick(b.id))
	var hs2: Habitat = stage; hs2.select(hab_sel); hs2.drill = false
	for p in hs2.pets.duplicate(): if not h.bugs.any(func(b): return b.id == p.b.id): hs2.remove_pet(p.b.id)
	for b in h.bugs: if not hs2.pets.any(func(p): return p.b.id == b.id): hs2.add_pet(b)
	hs2.set_egg(h.get("egg", {}))
	var v := header(margin(ui), info.name, "Day %d.  %s" % [int(Game.p.get("days", 0)) + 1, info.text], den); v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := hb(12); row.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(row); var left := vb(10); left.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(left); var right := vb(10); right.custom_minimum_size.x = 440; row.add_child(right); var tabs := HFlowContainer.new(); tabs.mouse_filter = Control.MOUSE_FILTER_IGNORE; left.add_child(tabs)
	for k in Data.HABITATS.size():
		var open := Game.hab_open(k); var tb := Ui.button("%s  %d/%d" % [Data.HABITATS[k].name, Game.hab_used(k), Game.hab_room(k)] if open else "%s, locked" % Data.REGIONS[k].name, habitats.bind(k), false, 56); tb.disabled = not open; tb.add_theme_font_size_override("font_size", 22); if k == i: tb.add_theme_stylebox_override("normal", Ui.box(Color("3a2a18"), Ui.AMBER, 3, 5, 12))
		tabs.add_child(tb)
	gap(right); right.add_child(panel(_hab_card(i) if hab_sel < 0 else _hab_bug(i), Color(Ui.PANEL, .90))); gap(left); var ft := HFlowContainer.new(); ft.mouse_filter = Control.MOUSE_FILTER_IGNORE; ft.add_theme_constant_override("h_separation", 10); left.add_child(ft)
	for x in h.bugs: ft.add_child(_face_button(x, x.id == hab_sel, _hab_pick.bind(x.id)))
	if h.has("egg"): ft.add_child(_egg_button(i))
	for k in Game.hab_room(i) - Game.hab_used(i): var e := Ui.button("+", _hab_choose, false, 104); e.custom_minimum_size.x = 104; e.add_theme_font_size_override("font_size", 44); ft.add_child(e)
	var ready := Game.session_ready(i); var sb := Ui.button("Hold a session" if ready or h.bugs.is_empty() else "Session done today", _session_menu, ready, 72); sb.disabled = not ready; var acts := hb(10); right.add_child(acts); sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; acts.add_child(sb)
	var hatchable := Game.egg_ready(i); var eb := Ui.button("Hatch" if hatchable else "Brood", _hatch if hatchable else _brood, hatchable, 72); eb.disabled = h.has("egg") and not hatchable; eb.custom_minimum_size.x = 150; acts.add_child(eb)
	if not Game.p.seen.has("hab_tip"): Game.p.seen.hab_tip = true; Game.save(); toast("Tap + to move a bug in. It trains a little with every bout and hunt.")
func _egg_button(i: int) -> Button:
	var e: Dictionary = Game.hab(i).egg; var ready := Game.egg_ready(i); var bt := Button.new(); bt.custom_minimum_size = Vector2(104, 104); bt.add_theme_stylebox_override("normal", Ui.box(Color(Ui.PANEL, .9), Ui.AMBER if ready else Ui.EDGE, 3 if ready else 2, 6, 4)); var l := Ui.label("Hatch" if ready else "Egg\n%d day%s" % [e.left, "" if int(e.left) == 1 else "s"], 24, Ui.AMBER if ready else Ui.BONE); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; bt.add_child(l); Ui.full(l)
	bt.pressed.connect(func(): if ready: _hatch() else: toast("An egg from %s and %s. It hatches after %d more bout%s or hunts." % [e.kid.of[0], e.kid.of[1], e.left, "" if int(e.left) == 1 else "s"])); return bt
func _brood(a := -1, b := -1) -> void:
	var why := Game.can_brood(hab_i); if why != "": toast(why); return
	close_modal(); var fit: Array = Game.hab(hab_i).bugs.filter(func(x): return x.level >= Data.EGG_LEVEL); var v := vb(12); v.add_child(Ui.label("Start a brood", 40, Ui.BONE, true)); v.add_child(Ui.wrap("Pick two residents. The young one is one parent's kind, carries a gift from the other's blood, and keeps part of what both have learned. The egg takes one nest for %d days." % Data.EGG_DAYS, 23, Ui.DIM, 740)); var g := hb(10); v.add_child(g)
	for x in fit:
		var pick := func() -> void: _brood(x.id if a < 0 or x.id == b else (-1 if x.id == a else a), -1 if a < 0 or x.id == b or x.id == a else x.id)
		var c := vb(2); c.add_child(_face_button(x, x.id in [a, b], pick)); var l := Ui.label(x.name, 20, Ui.BONE); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; c.add_child(l); g.add_child(c)
	var two: Array = fit.filter(func(x): return x.id in [a, b])
	if two.size() == 2:
		var s: Array = two.map(func(x): return Data.SPECIES[x.species].name); var gift := func(o: Dictionary) -> String: return "%d%% more %s" % [roundi((Data.GIFT_BY[Data.GIFT[o.species]] - 1.0) * 100), Data.TRAIN[Data.GIFT[o.species]].name.to_lower()]
		v.add_child(Ui.wrap("%s of level %d, with a better link than its parents." % [s[0], Game.brood_level(two[0], two[1])] if s[0] == s[1] else "Level %d. Either %s with %s, or %s with %s." % [Game.brood_level(two[0], two[1]), s[0], gift.call(two[1]), s[1], gift.call(two[0])], 25, Ui.LEAF, 740))
	else: v.add_child(Ui.label("Two of the same kind always give a better link.", 23, Ui.DIM))
	var h := hb(); gap(h); h.add_child(Ui.button("Not now", close_modal)); var go := Ui.button("Lay the egg for %d" % Data.EGG_COST, func(): close_modal(); if Game.brood(hab_i, a, b): hab_sel = -1; Sfx.play("link_done", -4); habitats(hab_i); toast("There is an egg in the nest. Every bout and hunt brings it a day closer."), true); go.disabled = two.size() != 2; h.add_child(go); v.add_child(h); open_modal(v)
func _hatch() -> void:
	var k := Game.hatch(hab_i); if k.is_empty(): return
	hab_sel = k.id; if stage is Habitat: stage.hatch_fx(k)
	Sfx.play("break", -4, 1.4); Sfx.play("link_done", 0); Sfx.sting("sting_win"); Sfx.haptic(80); clear_ui("hatch"); ui.mouse_filter = Control.MOUSE_FILTER_IGNORE; await get_tree().create_timer(1.6).timeout; if screen != "hatch": return
	Sfx.play("voice_" + str(k.species), -4, 1.25); habitats(hab_i); var v := vb(8); var row := hb(20); row.add_child(icon("res://assets/icons/%s.png" % k.species, 210)); var tx := vb(4); tx.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_child(tx); v.add_child(row); tx.add_child(Ui.label("%s hatches" % k.name, 44, Ui.BONE, true)); tx.add_child(Ui.label("%s, level %d%s" % [Data.SPECIES[k.species].name, k.level, ["", ", silver link", ", gold link"][k.grade]], 26, Ui.AMBER)); tx.add_child(Ui.label("Young of %s and %s" % [k.of[0], k.of[1]], 23, Ui.DIM))
	if k.has("morph"): tx.add_child(Ui.label("%s morph" % Data.MORPHS[k.morph].name, 26, (Data.MORPHS[k.morph].col as Color).lerp(Ui.BONE, .45)))
	if k.has("blood"): tx.add_child(Ui.label(Data.blood_text(k), 24, Ui.LEAF))
	if Game.points(k): tx.add_child(Ui.label("Born knowing: " + ", ".join(k.trained.keys().map(func(t): return "%s +%d" % [Data.TRAIN[t].name.to_lower(), k.trained[t]])), 24, Ui.LEAF))
	var bt := Ui.button("Welcome", close_modal, true); v.add_child(bt); open_modal(v)
func _face_button(x: Dictionary, on: bool, fn: Callable) -> Button:
	var bt := Button.new(); bt.custom_minimum_size = Vector2(104, 104); bt.add_theme_stylebox_override("normal", Ui.box(Color(Ui.PANEL, .9), Ui.AMBER if on else Ui.EDGE, 3 if on else 2, 6, 4)); bt.pressed.connect(func(): Sfx.play("tick"); fn.call()); var ic := icon("res://assets/icons/%s.png" % x.species, 92); bt.add_child(ic); Ui.full(ic); var l := Ui.label("%d" % x.level, 22, Ui.BONE); l.add_theme_constant_override("outline_size", 6); l.add_theme_color_override("font_outline_color", Color.BLACK); l.position = Vector2(10, 4); bt.add_child(l)
	if x.has("morph"): var dm := ColorRect.new(); dm.color = Data.MORPHS[x.morph].col; dm.size = Vector2(14, 14); dm.pivot_offset = Vector2(7, 7); dm.rotation = PI / 4; dm.position = Vector2(82, 10); dm.mouse_filter = Control.MOUSE_FILTER_IGNORE; bt.add_child(dm)
	return bt
func _hab_pick(id: int) -> void:
	if screen != "habitat" or modal: return
	var again := id == hab_sel; hab_sel = id; if stage is Habitat: stage.select(id, true)
	if not again: habitats(hab_i)
func _pips(n: int, mx: int) -> Control:
	var h := hb(4); for k in mx: var c := ColorRect.new(); c.color = Ui.AMBER if k < n else Color("3a2f25"); c.custom_minimum_size = Vector2(14, 10); c.size_flags_vertical = Control.SIZE_SHRINK_CENTER; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(c)
	return h
func _hab_card(i: int) -> Control:
	var h: Dictionary = Game.hab(i); var d: Dictionary = Data.HABITATS[i]; var v := vb(8); var top := hb(12); v.add_child(top); top.add_child(Ui.label(d.station, 38, Ui.BONE, true)); gap(top); top.add_child(_pips(h.level, 3)); var st: String = Data.TRAIN[d.stat].name
	v.add_child(Ui.wrap("%s trains %d%% faster here." % [st, 30 * int(h.level)] if h.level else "The place for %s, once it is built up." % st.to_lower(), 23, Ui.BONE, 380)); v.add_child(Ui.wrap("Bugs that live in %s in the wild train half as fast again." % Data.REGIONS[i].name, 21, Ui.DIM, 380))
	var fl := HFlowContainer.new(); for k in Data.REGIONS[i].wild: if Game.p.codex.has(k): fl.add_child(icon("res://assets/icons/%s.png" % k, 60))
	v.add_child(fl); var c := Game.hab_cost(i)
	if c > 0: v.add_child(Ui.wrap("Next: one more place, and %s trains %d%% faster." % [st.to_lower(), 30 * (int(h.level) + 1)], 21, Ui.LEAF, 380)); var bt := Ui.button("%s for %d" % ["Build up" if h.level == 0 else "Improve", c], _hab_upgrade.bind(i), false, 66); bt.disabled = Game.p.amber < c; v.add_child(bt)
	else: v.add_child(Ui.label("Built as far as it goes.", 21, Ui.AMBER))
	if h.bugs.is_empty(): v.add_child(Ui.wrap("Nobody lives here yet. Tap + below to move a bug in from the den.", 22, Ui.AMBER, 380))
	return v
func _hab_upgrade(i: int) -> void:
	if Game.hab_build(i): Sfx.play("coin"); Sfx.play("hit_heavy", -8, .8); habitats(i); toast("%s improved. Room for %d." % [Data.HABITATS[i].station, Game.hab_room(i)])
func _hab_bug(i: int) -> Control:
	var b: Dictionary = {}; for x in Game.hab(i).bugs: if x.id == hab_sel: b = x
	var v := vb(6); v.custom_minimum_size.x = 404; var top := hb(10); v.add_child(top); top.add_child(Ui.label(b.name, 38, Ui.BONE, true)); gap(top); top.add_child(Ui.label("%d of %d points" % [Game.points(b), Data.TRAIN_ALL], 21, Ui.DIM)); v.add_child(Ui.label("%s, level %d.  Power %d%s" % [Data.SPECIES[b.species].name, b.level, Data.power(b), ".  On home ground" if Game.at_home(b, i) else ""], 22, Ui.AMBER))
	for k in Data.TRAIN:
		var on: bool = b.get("task", "") == k; var bt := Button.new(); bt.name = "train_" + str(k); bt.custom_minimum_size = Vector2(404, 50); bt.add_theme_stylebox_override("normal", Ui.box(Color("3a2a18") if on else Color(Ui.INK, .6), Ui.AMBER if on else Ui.EDGE, 3 if on else 1, 5, 8)); bt.disabled = not Game.can_train(b, k); bt.pressed.connect(func(): Sfx.play("tick"); Game.set_task(b, k); habitats(i)); var r := hb(10); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; bt.add_child(r); Ui.full(r); r.offset_left = 12; r.offset_right = -12
		var nm := Ui.wrap(Data.TRAIN[k].name, 24, Ui.BONE if not bt.disabled else Ui.DIM, 104); nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; r.add_child(nm); r.add_child(_pips(int(b.get("trained", {}).get(k, 0)), Data.TRAIN_EACH)); gap(r); var t := b.duplicate(); t.task = k; var rate := Game.train_rate(t, i)
		if on: var pb := ProgressBar.new(); pb.max_value = 1.0; pb.value = float(b.get("prog", 0.0)); pb.show_percentage = false; pb.custom_minimum_size = Vector2(62, 12); pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER; pb.mouse_filter = Control.MOUSE_FILTER_IGNORE; r.add_child(pb)
		r.add_child(Ui.label("Done" if bt.disabled else "%d%% a day" % roundi(rate * 100), 21, Ui.LEAF if rate > .3 else Ui.DIM)); v.add_child(bt)
	var f := hb(10); v.add_child(f); var hm := Ui.button("Bring home", func(): if Game.call_home(b, i): hab_sel = -1; Sfx.play("voice_" + str(b.species), -7); habitats(i); toast("%s is back in the den." % b.name) else: toast("The den is full. Send another bug out first."), true, 62); hm.size_flags_horizontal = Control.SIZE_EXPAND_FILL; f.add_child(hm)
	f.add_child(Ui.button("Set free", func(): ask("Set %s free?" % b.name, "It goes back to the wild for good. You keep its gear and get %d amber." % (15 + b.level * 4), "Set free", func(): Game.let_go(b, i); hab_sel = -1; habitats(i)), false, 62)); f.add_child(Ui.button("Close", func(): hab_sel = -1; habitats(i), false, 62)); return v
func _hab_choose() -> void:
	if Game.p.roster.size() < 2: toast("Your last bug stays in the den. Catch another first."); return
	var v := vb(12); v.add_child(Ui.label("Who moves in?", 40, Ui.BONE, true)); v.add_child(Ui.wrap("It keeps its gear and is safe here, but cannot fight or hunt until you bring it home.", 23, Ui.DIM, 720)); var g := GridContainer.new(); g.columns = 6; g.add_theme_constant_override("h_separation", 10); g.add_theme_constant_override("v_separation", 10); v.add_child(g)
	for b in Game.p.roster:
		var c := vb(2); c.add_child(_face_button(b, false, func(): close_modal(); if Game.settle_in(b, hab_i): hab_sel = b.id; Sfx.play("voice_" + str(b.species), -7); habitats(hab_i))); var l := Ui.label(b.name, 20, Ui.LEAF if Game.at_home(b, hab_i) else Ui.BONE); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; c.add_child(l); g.add_child(c)
	v.add_child(Ui.label("Green names are on home ground here.", 21, Ui.LEAF)); open_modal(v)
func _session_menu() -> void:
	var bugs: Array = Game.hab(hab_i).bugs; var h := hb(14); h.add_child(choice("Lead a drill", "Keep the beat for everyone who lives here. Each earns up to 60% of a point in what it is training.", _drill, bugs.size() < 2))
	var sp := choice("Hold a spar", "Fight one of your own with another. Nobody gets hurt. Yours earns a whole point if it wins and most of one if not. Its partner earns half." if bugs.size() > 1 else "Needs two residents.", _spar_pick, bugs.size() > 1); h.add_child(sp); if bugs.size() < 2: for x in sp.find_children("*", "Button", true, false): x.disabled = true
	var v := vb(12); v.add_child(Ui.label("Today's session", 40, Ui.BONE, true)); v.add_child(Ui.wrap("One a day in each habitat. A new day comes with every bout, hunt and watch.", 23, Ui.DIM, 660)); v.add_child(h); open_modal(v)
func _drill() -> void:
	close_modal(); var i := hab_i; clear_ui("drill"); var hs: Habitat = stage; hs.drill = true; hs.select(-1); hs.shift = 0.0; var top := 1; for b in Game.hab(i).bugs: top = maxi(top, b.level)
	var lane := LinkLane.new(); lane.word = "Form"; lane.start(mini(top, 12), 0, 100, "Drill in %s" % Data.HABITATS[i].name, Data.REGIONS[i].ember, Game.rng.randi(), top < 4); lane.struck.connect(hs.strike_all); lane.auto = OS.get_cmdline_user_args().has("autodrill"); ui.add_child(lane)
	var sc: float = await lane.done; if screen != "drill": return
	hs.shift = 1.5; var sh := {}; for b in Game.hab(i).bugs: sh[b.id] = .15 + .45 * sc
	_session_done(Game.session(i, sh), "Drill" if sc < .8 else "Fine form")
func _spar_pick() -> void:
	var v := vb(12); v.add_child(Ui.label("Who do you fight with?", 40, Ui.BONE, true)); v.add_child(Ui.wrap("It faces the resident closest to its own strength.", 23, Ui.DIM, 560)); var g := hb(10); v.add_child(g); for b in Game.hab(hab_i).bugs: var c := vb(2); c.add_child(_face_button(b, b.id == hab_sel, _spar.bind(b.id))); var l := Ui.label(b.name, 20, Ui.BONE); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; c.add_child(l); g.add_child(c)
	open_modal(v)
func _spar(id: int) -> void:
	close_modal(); var i := hab_i; var bugs: Array = Game.hab(i).bugs; var b: Dictionary = bugs.filter(func(x): return x.id == id)[0]; var rest: Array = bugs.filter(func(x): return x.id != id); rest.sort_custom(func(x, y): return absi(Data.power(x) - Data.power(b)) < absi(Data.power(y) - Data.power(b))); var o: Dictionary = rest[0]
	clear_stage(); clear_ui("fight"); ui.mouse_filter = Control.MOUSE_FILTER_IGNORE; fight = Fight.new(); stage = fight; fight.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(fight); fight.start(Data.REGIONS[i], b, o, b.name, o.name, {"mode": "spar", "seed": Game.rng.randi() % 99999, "skill": clampf(.25 + .02 * o.level, .25, .6), "swarm": false}); fight.pause_pressed.connect(pause)
	fight.finished.connect(func(won, _s): var out := Game.session(i, {b.id: 1.0 if won else .7, o.id: .5}); hab_sel = b.id; _session_done(out, "Well fought" if won else "%s learned more by losing" % b.name))
func _session_done(out: Array, t: String) -> void:
	Sfx.play("link_done", -2); habitats(hab_i); var v := vb(10); v.add_child(Ui.label(t, 44, Ui.AMBER, true))
	for o in out: var h := hb(14); h.add_child(icon("res://assets/icons/%s.png" % o.bug.species, 72)); var c := vb(0); c.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(c); c.add_child(Ui.label(o.bug.name, 28, Ui.BONE, true)); c.add_child(Ui.label("Fully trained" if o.task == "" else ("%s is up a point" % Data.TRAIN[o.task].name if o.up else "%d%% closer in %s" % [roundi(o.share * 100), Data.TRAIN[o.task].name.to_lower()]), 22, Ui.LEAF if o.up else Ui.DIM)); v.add_child(h); if stage is Habitat: stage.burst_at(o.bug.id, o.up)
	v.add_child(Ui.button("Done", close_modal, true, 70)); open_modal(v)

# ------------------------------------------------------------------ circuit
func circuit() -> void:
	clear_ui("circuit", den); den_stage(Game.active()); var v := header(margin(ui), "The %s" % Data.CIRCUIT_NAMES[Game.p.circuit], "Beat every keeper in a region to face its champion.", den)
	if Game.circuit_open(): var nx: String = Data.CIRCUIT_NAMES[Game.p.circuit + 1]; v.add_child(Ui.button("Open the %s" % nx, func(): ask("Open the %s?" % nx, "Every keeper returns ten levels stronger, better armed and quicker to punish. So do the wild bugs. Your den, gear, amber and records stay with you. Bugs can now grow to level %d.\n\nThere is no way back to the %s." % [Data.MAX_LEVEL, Data.CIRCUIT_NAMES[Game.p.circuit]], "Open it", func(): Game.next_circuit(); Sfx.play("gong"); circuit(); toast("The gates are shut again. Start with Old Moss."), "Not yet"), true, 72))
	v.add_child(region_cards(rivals, _region_progress))
func rivals(i: int) -> void:
	clear_ui("rivals", circuit); den_stage(Game.active()); var v := header(margin(ui), Data.REGIONS[i].arena, Data.REGIONS[i].name, circuit); var h := hb(14); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(h)
	for r in Data.RIVALS:
		if r.region != i: continue
		var open := Game.rival_open(r.id); var b := Game.rival_bug(r.id); var c := vb(6); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; var top := hb(10); c.add_child(top); var tv := vb(-2); tv.alignment = BoxContainer.ALIGNMENT_CENTER; top.add_child(tv); tv.add_child(Ui.label(r.name, 31, Ui.BONE if open else Color("6b5d4a"), true)); tv.add_child(Ui.label(r.title, 19, Ui.DIM))
		if r.id in Game.p.beaten: tv.add_child(Ui.label("Beaten", 20, Ui.LEAF))
		c.add_child(Ui.wrap("\u201c%s\u201d" % r.line, 22, Ui.BONE if open else Color("6b5d4a"), 220)); c.add_child(Ui.wrap("%s, level %d. Power %d" % [Data.SPECIES[b.species].name, b.level, Data.power(b)], 21, Ui.DIM, 220)); if b.get("stolen", false): c.add_child(Ui.wrap("Fights with your %s. Win it back." % b.name, 22, Ui.AMBER, 220))
		var ic := icon("res://assets/icons/%s.png" % b.species, 78); ic.size_flags_vertical = Control.SIZE_EXPAND_FILL; ic.modulate = Color.WHITE if open else Color(.3, .27, .24); c.add_child(ic); c.add_child(Ui.wrap("If you lose: %s." % Data.FATE_TEXT[r.fate], 21, Ui.BLOOD.lightened(.2), 220)); var nl := Game.needs_links(r.id); if nl > 0: c.add_child(Ui.wrap("Will only meet you once you link %d more %s in %s." % [nl, "bug" if nl == 1 else "bugs", Data.REGIONS[i].name], 21, Ui.AMBER, 220))
		var bt := Ui.button("Challenge", stakes.bind(r.id), true); bt.disabled = not open; c.add_child(bt); var p := panel(c); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(p)
	v.add_child(titan_row(i))
# ------------------------------------------------------------------ titans
func titan_row(i: int) -> Control:
	var T := Titans.at(i); var up := Game.titan_awake(i); var rest := Game.titan_rest(i); var log_ := Game.titan_log(i); var h := hb(16); var ic := icon("res://assets/icons/titan_%s.png" % T.key, 72); ic.modulate = Color.WHITE if up else Color(.03, .03, .03, .9); h.add_child(ic); var t := vb(0); t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; t.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(t)
	t.add_child(Ui.label("%s, %s" % [T.name, T.title] if up else "Something is asleep under the floor", 30, Ui.BLOOD.lightened(.3) if up else Color("6b5d4a"), true))
	t.add_child(Ui.wrap("Beat the champion here and the noise will wake it." if not up else ("It has crawled off to mend. Back in %d %s." % [rest, "day" if rest == 1 else "days"] if rest > 0 else ("Brought down %s. It has grown back." % ("once" if log_.kills == 1 else "%d times" % log_.kills) if log_.size() else "Level %d. Three of yours go in, one after another." % Titans.level(i, Game.p.circuit))), 22, Ui.DIM, 560))
	var bt := Ui.button("Go down", titan_gate.bind(i), true); bt.disabled = not up or rest > 0; bt.custom_minimum_size.x = 220; bt.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(bt); return panel(h, Color(Ui.PANEL, .94), Ui.BLOOD.darkened(.2) if up and rest == 0 else Ui.EDGE)
func titan_gate(i: int) -> void:
	if not Game.p.night.is_empty(): toast("Finish the Long Night first."); return
	close_modal(); var T := Titans.at(i); for x in [".glb", "_col.png", "_orm.png", "_nrm.png"]: var q: String = "titans/" + T.key + x; if not ahead.has(q) and q not in queue_: queue_.append(q)   # loads while you choose
	var met: bool = Game.p.seen.has("titan_%d" % i); var team := Game.trio(); var ids: Array = team.map(func(b): return b.id); var v := vb(10); v.add_child(Ui.label("%s, %s" % [T.name, T.title], 42, Ui.BLOOD.lightened(.3), true)); v.add_child(Ui.wrap("%s\n%s%s\nBreak its legs. Two down and it topples: strike the heart while it lies there." % [T.line, T.tell, " " + T.beat if met else ""], 23, Ui.DIM, 820))
	v.add_child(Ui.label("Who goes in, in this order?  %s." % Game.titan_odds(i), 25, Ui.BONE)); var row := GridContainer.new(); row.columns = 6; row.add_theme_constant_override("h_separation", 10); row.add_theme_constant_override("v_separation", 6)
	for x in Game.p.roster:
		var c := vb(0); c.custom_minimum_size.x = 128; var n := ids.find(x.id); var fb := _face_button(x, n >= 0, func(): _toggle_trio(x, i)); c.add_child(fb); if n >= 0: var nl := Ui.label(str(n + 1), 30, Ui.AMBER, true); nl.position = Vector2(84, 58); nl.add_theme_constant_override("outline_size", 8); nl.add_theme_color_override("font_outline_color", Color(0, 0, 0, .8)); nl.mouse_filter = Control.MOUSE_FILTER_IGNORE; fb.add_child(nl)
		var l := Ui.label(x.name, 21, Ui.BONE if n >= 0 else Ui.DIM); c.add_child(l); row.add_child(c)
	var sc := ScrollContainer.new(); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; sc.custom_minimum_size = Vector2(840, 150 if Game.p.roster.size() <= 6 else 250); sc.add_child(row); v.add_child(sc)
	v.add_child(Ui.wrap("Win, and everyone who fell is carried out alive%s. Lose, and it keeps the first of yours to fall. You salvage its gear." % (", with a weapon cut from its body" if not Game.has_gear(T.relic) else ""), 23, Ui.BLOOD.lightened(.25), 820)); if ids.size() < 3: v.add_child(Ui.wrap("You are sending %s. It was made for three." % ("one bug" if ids.size() == 1 else "two bugs"), 22, Ui.AMBER, 820))
	var h := hb(); gap(h); h.add_child(Ui.button("Not yet", close_modal)); h.add_child(Ui.button("Go down", func(): close_modal(); Game.begin_titan(i); titan_bout(), true)); v.add_child(h); open_modal(v)
func _toggle_trio(x: Dictionary, i: int) -> void:
	var t: Array = Game.trio().map(func(b): return b.id)
	if x.id in t:
		if t.size() > 1: t.erase(x.id)
	else:
		if t.size() >= Titans.TEAM: t.pop_back()
		t.append(x.id)
	Game.p.trio = t; Game.save(); Sfx.play("tick"); titan_gate(i)
func titan_bout() -> void:
	var pd: Dictionary = Game.p.pending; var i: int = pd.titan; var team: Array = pd.squad.map(func(n): return Game.bug(n)); clear_stage(); clear_ui("fight"); ui.mouse_filter = Control.MOUSE_FILTER_IGNORE; var f := TitanFight.new(); fight = f; stage = f; f.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(f); f.saved = Game.titan_check; f.sealed = Game.titan_seal
	var o := {"seed": pd.seed, "lead": 5.0 * Game.work("drums")}; if pd.state.size(): o.resume = pd.state
	f.start_titan(Data.REGIONS[i], i, team, Game.p.circuit, o); f.pause_pressed.connect(pause); f.finished.connect(func(_w, _s): titan_after(Game.end_titan()))
func titan_after(o: Dictionary) -> void:
	var T := Titans.at(o.titan); clear_ui("titan_end", den); clear_stage(); den_stage(Game.active()); Sfx.play_music("mus_den"); var c := CenterContainer.new(); ui.add_child(c); Ui.full(c); var v := vb(14)
	if not o.won:
		c.add_child(panel(v, Color(Ui.PANEL, .95), Ui.BLOOD.darkened(.3))); var b: Dictionary = o.bug; v.add_child(Ui.label("%s kept %s" % [T.name, b.name], 56, Ui.BLOOD.lightened(.15), true)); v.add_child(Ui.wrap("Level %d, %d %s. Its name goes in the memorial.%s%s" % [b.level, b.wins, "win" if b.wins == 1 else "wins", " You salvaged its gear." if o.salvage.size() else "", " Whoever else fell crawled home." if o.down.size() > 1 else ""], 26, Ui.BONE, 640)); v.add_child(Ui.button("Back to the den", den, true, 76)); return
	c.add_child(panel(v, Color(Ui.PANEL, .95), (T.col as Color).darkened(.2))); Sfx.play("cheer", -4); v.add_child(Ui.label("%s is down" % T.name, 60, T.col, true)); var n: int = o.down.size(); v.add_child(Ui.wrap("+%d amber.  +%d experience each.%s" % [o.purse, o.xp, "  %s carried out alive." % ("One was" if n == 1 else "%s were" % ["", "", "Two", "Three"][n]) if n else ""], 26, Ui.BONE, 700))
	if o.has("relic"):
		var it: Dictionary = o.relic; var g: Dictionary = Data.GEAR[it.key]; var h := hb(18); v.add_child(h); h.add_child(icon("res://assets/icons/%s.png" % it.key, 170)); var t := vb(4); t.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(t); t.add_child(Ui.label(g.name, 40, Data.RARITY_COLOR[it.rarity], true)); t.add_child(Ui.label("%s weapon. Cut from %s." % [Data.RARITY[it.rarity], T.name], 22, Ui.DIM)); t.add_child(Ui.wrap(gear_text(it), 23, Ui.BONE, 480)); t.add_child(Ui.wrap(g.text, 21, Ui.DIM, 480)); v.add_child(Ui.button("Take it home", func(): sel_slot = "weapon"; den(); toast("%s is in your stash. Fit it from Outfit." % g.name), true, 76))
	else: v.add_child(Ui.button("See the spoils", func(): spoils_screen(Game.p.get("spoils", o.spoils), {}), true, 76))
func stakes(id: String) -> void:
	var r := Data.rival(id); var b := Game.active(); var worn: int = b.gear.size(); var hb_: Dictionary = Data.HABITS[r.habit]; var met: bool = Game.p.seen.has("met_" + id); var read := "%s. %s%s%s" % [hb_.name, hb_.tell, " " + hb_.beat if met else "", " " + Data.SECOND_WIND[id].text if met and Data.SECOND_WIND.has(id) else ""]
	stakes_ask(id, "Stake %s?" % b.name, "%s (power %d) against %s (power %d). %s.%s\n\n" % [b.name, Data.power(b), r.name, Data.power(Game.rival_bug(id)), Game.odds(id), "\n%s is worn from beating you: %d levels down." % [r.name, Game.wear(id)] if Game.wear(id) > 1 else ("\n%s is worn from beating you: one level down." % r.name if Game.wear(id) else "")] + read + "\n\nIf %s falls, %s %s.%s" % [b.name, r.name, Data.FATE_TEXT[r.fate], "" if worn == 0 else "\nTaken: its weapon goes with it. Killed: you salvage everything."])
func stakes_ask(id: String, t: String, body: String) -> void:   # like ask(), with the rail underneath
	var v := vb(12); v.add_child(Ui.label(t, 40, Ui.BONE, true)); v.add_child(Ui.wrap(body, 24, Ui.DIM, 640)); var pal := Game.partner(); var foe := Game.rival_mate(id)
	if Game.p.roster.size() > 1:
		var row := hb(14); if pal.size(): row.add_child(icon("res://assets/icons/%s.png" % pal.species, 84))
		var tx := vb(0); tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tx.add_child(Ui.label("%s waits at the rail" % pal.name if pal.size() else "No partner", 26, Ui.BONE)); tx.add_child(Ui.wrap(("%s. %s" % Data.MATE_TEXT[Data.MATES[pal.species]] if pal.size() else "You fight alone, and so does your rival.") + (" Your rival brings %s, a %s." % [Data.SPECIES[foe.species].name, Data.MATE_TEXT[Data.MATES[foe.species]][0].to_lower()] if foe.size() else ""), 21, Ui.DIM, 400)); row.add_child(tx); var ch := Ui.button("Change", partner_pick.bind(id)); ch.size_flags_vertical = Control.SIZE_SHRINK_CENTER; row.add_child(ch); v.add_child(panel(row))
	var h := hb(); gap(h); h.add_child(Ui.button("Not yet", close_modal)); h.add_child(Ui.button("Fight", func(): close_modal(); Game.begin_bout(id); bout({}), true)); v.add_child(h); open_modal(v)
func partner_pick(id: String) -> void:
	close_modal(); var v := vb(12); v.add_child(Ui.label("Who waits at the rail?", 40, Ui.BONE, true)); v.add_child(Ui.wrap("A partner takes no part in the stakes: it cannot be taken or killed, and it earns a full share of a win.", 23, Ui.DIM, 720)); var g := GridContainer.new(); g.columns = 3; g.add_theme_constant_override("h_separation", 10); g.add_theme_constant_override("v_separation", 10); var sc := ScrollContainer.new(); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; sc.custom_minimum_size = Vector2(840, 330); sc.add_child(g); v.add_child(sc); var cur: int = Game.partner().get("id", -1)
	var pick := func(n: int) -> void: Game.p.partner = n; Game.save(); close_modal(); stakes(id)
	for x in Game.p.roster:
		if x.id == Game.p.active: continue
		var c := vb(0); c.custom_minimum_size.x = 262; var r := hb(8); r.add_child(_face_button(x, x.id == cur, pick.bind(x.id))); var tx := vb(0); tx.alignment = BoxContainer.ALIGNMENT_CENTER; tx.add_child(Ui.label(x.name, 25, Ui.BONE)); tx.add_child(Ui.label(Data.MATE_TEXT[Data.MATES[x.species]][0], 21, Ui.AMBER)); r.add_child(tx); c.add_child(r); g.add_child(c)
	var h := hb(); h.add_child(Ui.button("Fight without one", pick.bind(-1))); gap(h); h.add_child(Ui.button("Back", func(): close_modal(); stakes(id))); v.add_child(h); open_modal(v)
func yard() -> void:   # no stakes: nothing here touches the profile except the "seen" flag
	var b := Game.active(); clear_stage(); clear_ui("fight"); ui.mouse_filter = Control.MOUSE_FILTER_IGNORE; fight = Fight.new(); stage = fight; fight.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(fight)
	fight.start(Data.REGIONS[0], b, {"id": -1, "species": "formaul", "name": "Old Moss", "level": maxi(1, b.level), "gear": {}}, b.name, "Old Moss", {"mode": "yard", "seed": 5, "mates": [Game.partner() if Game.partner().size() else {"species": "lunath", "level": 3, "gear": {}, "name": "The yard moth"}, {}]}); fight.pause_pressed.connect(pause); Game.p.seen.yard = true
	fight.lesson_done.connect(func(all): if all: Game.p.seen.trained = true; Game.save(); fight.hud.call_out("You are ready", Ui.AMBER, true); await get_tree().create_timer(2.0).timeout; if screen == "fight" and fight and fight.mode == "yard": den(); toast("Training done. The pit is open."))
# ------------------------------------------------------------------ the Long Night
func night_gate() -> void:
	if not Game.night_open(): toast("The night gate opens once you beat Mother Root."); return
	if Game.p.night.size(): night_choose(); return
	var b := Game.active(); var best: int = Game.p.best.get("night", 0); ask("Send %s into the Long Night?" % b.name, "One bout after another until you walk out. Wounds carry over, with a little healing and one boon between bouts. Walk out and keep the whole purse, plus gear for every third watch.\n\nIf %s falls it is dead, and half the purse goes with it.%s" % [b.name, "\nYour best: %d watches." % best if best else ""], "Open the gate", func(): Game.night_begin(); bout({}), "Not tonight")
func night_verdict(won: bool, sim: FightSim) -> void:
	Game.record(sim, won, fight.bugs[1])
	if not won: fight.play_verdict("kill"); clear_ui("wait"); await get_tree().create_timer(3.2).timeout; night_loss(Game.night_fall()); return
	var o := Game.night_won(sim); fight.play_verdict("kill"); clear_ui("wait"); await get_tree().create_timer(2.6).timeout; night_choose(o)
func night_choose(o := {}) -> void:
	var n: Dictionary = Game.p.night; var b := Game.bug(n.bug); Game.p.active = n.bug; clear_ui("night", title); clear_stage(); den_stage(b); Sfx.play_music("mus_den"); var v := vb(12); margin(ui).add_child(v); var top := hb(18); v.add_child(top); var tv := vb(-4); top.add_child(tv); tv.add_child(Ui.label("%d %s survived" % [n.wave - 1, "watch" if n.wave == 2 else "watches"], 50, Ui.BONE, true)); tv.add_child(Ui.label("%s%d amber in the purse%s" % ["+%d amber, +%d experience.  " % [o.pay, o.xp] if o.size() else "", n.purse, ".  %s reached level %d" % [b.name, b.level] if o.get("ups", 0) else ""], 24, Ui.AMBER)); gap(top)
	var st := vb(4); st.custom_minimum_size.x = 330; top.add_child(st); stat_line(st, "Vitality", n.hp * 100, 100, "%d%%" % roundi(n.hp * 100)); stat_line(st, "Frenzy", n.gauge, 100, "%d%%" % roundi(n.gauge)); if n.boons.size(): st.add_child(Ui.wrap(", ".join(n.boons.map(func(k): return Data.BOONS[k].name)), 19, Ui.ICE, 330))
	gap(v); var foe := Game.night_foe(); v.add_child(Ui.label("Next: %s, level %d, power %d" % [foe.name, foe.level, Data.power(foe)], 26, Ui.BONE)); var h := hb(14); v.add_child(h)
	for k in n.offer: var c := choice("Take it and fight", Data.BOONS[k].text, func(): Game.night_boon(k); Sfx.play("link1"); bout({}), k == n.offer[0]); (c.get_child(0) as VBoxContainer).add_child(Ui.label(Data.BOONS[k].name, 30, Ui.AMBER, true)); c.get_child(0).move_child(c.get_child(0).get_child(-1), 0); h.add_child(c)
	gap(h); var lv := Ui.button("Walk out", func(): night_dawn(Game.night_leave()), false, 84); lv.size_flags_vertical = Control.SIZE_SHRINK_END; h.add_child(lv)
func night_dawn(o: Dictionary) -> void:
	clear_ui("dawn", den); clear_stage(); den_stage(Game.active()); Sfx.play("cheer", -4); var c := CenterContainer.new(); ui.add_child(c); Ui.full(c); var v := vb(12); c.add_child(panel(v)); v.add_child(Ui.label("Dawn", 60, Ui.AMBER, true)); v.add_child(Ui.wrap("%s walked out after %d %s with %d amber." % [Game.active().name, o.waves, "watch" if o.waves == 1 else "watches", o.purse], 26, Ui.BONE, 620))
	var h := hb(12); v.add_child(h); for it in o.items: var p := vb(2); p.add_child(icon("res://assets/icons/%s.png" % it.key, 96)); p.add_child(Ui.label(Data.GEAR[it.key].name, 21, Data.RARITY_COLOR[it.rarity])); h.add_child(p)
	v.add_child(Ui.button("Back to the den", den, true, 76))
func night_loss(o: Dictionary) -> void:
	clear_ui("loss", den); clear_stage(); den_stage(Game.active()); Sfx.play_music("mus_den"); var c := CenterContainer.new(); ui.add_child(c); Ui.full(c); var v := vb(14); c.add_child(panel(v, Color(Ui.PANEL, .95), Ui.BLOOD.darkened(.3))); var b: Dictionary = o.bug
	v.add_child(Ui.label("The night kept %s" % b.name, 56, Ui.BLOOD.lightened(.15), true)); v.add_child(Ui.wrap("It fell in the %s watch. Level %d, %d wins. Half the purse came home: %d amber.%s" % [Game._nth(o.wave), b.level, b.wins, o.purse, " You salvaged its gear." if o.salvage.size() else ""], 26, Ui.BONE, 600)); v.add_child(Ui.button("Back to the den", den, true, 76))
func resume_bout() -> void:
	if Game.p.pending.has("titan"):
		if Game.p.pending.has("sealed"): titan_after(Game.end_titan())
		else: titan_bout()
		return
	if Game.p.pending.has("night"):
		if Game.p.pending.hp[0] <= 0: night_loss(Game.night_fall())
		else: bout(Game.p.pending)
		return
	if Game.p.pending.hp[0] <= 0: var r := Data.rival(Game.p.pending.rival); loss_screen(Game.lose_bout(r.id), r); return
	Game.p.active = Game.p.pending.bug; bout(Game.p.pending)
func bout(res: Dictionary) -> void:
	var pd: Dictionary = Game.p.pending; var nt: bool = pd.has("night"); Game.p.active = pd.bug; var r := {} if nt else Data.rival(pd.rival); var foe := Game.night_foe() if nt else Game.rival_bug(pd.rival); var b := Game.night_bug() if nt else Game.active(); clear_stage(); clear_ui("fight"); ui.mouse_filter = Control.MOUSE_FILTER_IGNORE; fight = Fight.new(); stage = fight; fight.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(fight); var o := {"mode": "ai", "skill": Game.night_skill() if nt else Game.rival_skill(pd.rival), "seed": pd.seed, "teach": 1 if Game.p.wins == 0 else 0, "habit": Data.HABITS.keys()[pd.seed % Data.HABITS.size()] if nt else r.habit, "lead": pd.gauge[0], "mates": [{}, {}] if nt or pd.get("mate", 0) == 0 else [Game.partner(), Game.rival_mate(pd.rival)], "champ": pd.rival if not nt and Data.SECOND_WIND.has(pd.rival) else ""}; if not nt: Game.p.seen["met_" + str(pd.rival)] = true
	if nt or (res.size() and res.tick > 0): o.resume = pd
	fight.start(Data.REGIONS[Game.night_region() if nt else r.region], b, foe, b.name, foe.name, o); fight.pause_pressed.connect(pause); fight.finished.connect(func(won, sim): if nt: night_verdict(won, sim) else: verdict(won, sim, pd.rival))
func pause() -> void:
	if screen == "fight" and fight and fight.mode == "spar":
		get_tree().paused = true; var y := vb(12); y.custom_minimum_size.x = 420; y.add_child(Ui.label("Sparring", 44, Ui.BONE, true)); y.add_child(Ui.button("Resume", _resume, true, 76)); y.add_child(Ui.button("Settings", settings)); y.add_child(Ui.button("Call it off", func(): _resume(); habitats(hab_i))); y.add_child(Ui.wrap("Calling it off earns nothing, and you can hold the session again.", 21, Ui.DIM, 400)); open_modal(y, false); return
	if screen == "fight" and fight and fight.mode == "yard":
		get_tree().paused = true; var y := vb(12); y.custom_minimum_size.x = 420; y.add_child(Ui.label("Training", 44, Ui.BONE, true)); y.add_child(Ui.button("Resume", _resume, true, 76)); y.add_child(Ui.button("Skip this drill", func(): _resume(); fight.next_drill())); y.add_child(Ui.button("Settings", settings)); y.add_child(Ui.button("Leave the yard", func(): _resume(); den())); open_modal(y, false); return
	if screen != "fight" or fight == null or fight.phase in ["end", "hold"]: return
	var net := fight.mode not in ["ai", "titan"]; if not net: get_tree().paused = true
	var v := vb(12); v.custom_minimum_size.x = 420; v.add_child(Ui.label("Paused" if not net else "The duel goes on", 44, Ui.BONE, true)); v.add_child(Ui.button("Resume", _resume, true, 76)); if not net: v.add_child(Ui.button("Settings", settings))
	v.add_child(Ui.button("Yield", func(): get_tree().paused = false; var n: String = "The other keeper decides what happens to your bug." if net else ("The night kills what yields." if Game.p.pending.has("night") else ("%s keeps the first of yours to fall. If none has, it keeps the one in front of it." % Titans.at(Game.p.pending.titan).name if Game.p.pending.has("titan") else "%s decides what happens to your bug." % Data.rival(Game.p.pending.rival).name)); ask("Yield the bout?", "Yielding is losing. %s" % n, "Yield", func(): _yield(), "Fight on"); if not net: get_tree().paused = true)); open_modal(v, false); process_mode = Node.PROCESS_MODE_ALWAYS
func _resume() -> void: get_tree().paused = false; close_modal()
func _yield() -> void:
	get_tree().paused = false; close_modal(); if fight == null: return
	if fight.mode == "guest": lan.send_yield()
	else: fight.sim.yield_bout(0); fight._events(fight.sim.events); fight.sim.events = []; fight._end(); if fight.mode == "host": lan.send_state(fight.sim.snapshot(), [])

func verdict(won: bool, sim: FightSim, rid: String) -> void:
	Game.record(sim, won, fight.bugs[1])
	var r := Data.rival(rid)
	if not won:
		var fate: String = Game.p.pending.fate; fight.play_verdict(fate); await get_tree().create_timer(3.2).timeout; var out := Game.lose_bout(rid); loss_screen(out, r); return
	var foe := Game.rival_bug(rid); var kos := sim.f[0].kos; var flawless := sim.f[0].hp / sim.f[0].hpmax > .8; var bar := hb(14)
	if foe.get("stolen", false): bar.add_child(choice("Bring %s home" % foe.name, "Your bug comes back with everything it wore.", func(): decide("home", rid, kos, flawless), true))
	else:
		bar.add_child(choice("Take it", "%s joins you, one level lower. You also keep its weapon." % Data.SPECIES[foe.species].name if not Game.full() else "Your den and habitats are full. You get amber instead.", func(): decide("claim", rid, kos, flawless), true)); bar.add_child(choice("Kill it", "Gone for good. More amber, and a body graft among the spoils.", func(): decide("kill", rid, kos, flawless))); bar.add_child(choice("Spare it", "The crowd loves mercy. Much bigger purse.", func(): decide("spare", rid, kos, flawless)))
	_verdict_ui("%s is at your mercy" % foe.name, bar)
func choice(t: String, d: String, fn: Callable, pr := false) -> Control: var v := vb(8); v.custom_minimum_size.x = 330; v.add_child(Ui.wrap(d, 22, Ui.BONE, 310)); gap(v); v.add_child(Ui.button(t, fn, pr, 72)); return panel(v, Color(Ui.PANEL, .92))
func _verdict_ui(t: String, bar: Control) -> void: clear_ui("verdict"); fight.hud.visible = false; var v := vb(12); margin(ui).add_child(v); gap(v); var l := Ui.label(t, 56, Ui.BONE, true); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.add_theme_constant_override("outline_size", 10); l.add_theme_color_override("font_outline_color", Color(0, 0, 0, .7)); v.add_child(l); bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; v.add_child(bar)
func decide(v: String, rid: String, kos: int, flawless: bool) -> void:
	clear_ui("wait"); fight.play_verdict("spare" if v == "home" else v); await get_tree().create_timer(3.2 if v in ["kill", "claim"] else 1.9).timeout; spoils_screen([], Game.win_bout(rid, v, kos, flawless), rid)
func spoils_screen(items: Array, out: Dictionary, rid := "") -> void:
	if out.size(): items = out.spoils
	clear_ui("spoils"); clear_stage(); den_stage(Game.active()); var c := CenterContainer.new(); ui.add_child(c); Ui.full(c); var v := vb(12); c.add_child(panel(v)); v.add_child(Ui.label("Victory" if out.size() else "Spoils", 60, Ui.AMBER, true))
	if out.size():
		var ln := ["+%d amber" % out.purse, "+%d experience" % out.xp]; if out.ups: ln.append("%s reached level %d" % [Game.active().name, Game.active().level])
		if out.has("claimed"): ln.append("%s the %s joined your den" % [out.claimed.name, Data.SPECIES[out.claimed.species].name])
		if out.has("weapon"): ln.append("You keep its %s" % Data.GEAR[out.weapon.key].name)
		if out.has("home"): ln.append("%s is home" % out.home.name)
		v.add_child(Ui.wrap(".  ".join(ln) + ".", 26, Ui.BONE, 900)); if out.first and rid == "emperor": v.add_child(Ui.wrap("The gate has a new name on it. %s" % ("Rematches stay open, or open the %s from the pit." % Data.CIRCUIT_NAMES[Game.p.circuit + 1] if Game.circuit_open() else "There is nobody left above you.") + "", 26, Ui.AMBER, 900))
	v.add_child(Ui.label("Choose one", 28, Ui.DIM)); var h := hb(14); v.add_child(h)
	for it in items:
		var g: Dictionary = Data.GEAR[it.key]; var p := vb(6); p.custom_minimum_size = Vector2(280, 0); var ic := icon("res://assets/icons/%s.png" % it.key, 130); p.add_child(ic); p.add_child(Ui.label(g.name, 27, Data.RARITY_COLOR[it.rarity])); p.add_child(Ui.label("%s %s" % [Data.RARITY[it.rarity], Data.SLOT_NAMES[g.slot].to_lower()], 20, Ui.DIM)); p.add_child(Ui.wrap(gear_text(it), 20, Ui.BONE, 270)); p.add_child(Ui.wrap(g.text, 19, Ui.DIM, 270)); gap(p); p.add_child(Ui.button("Take", func(): Game.take_spoil(it); Sfx.play("coin"); sel_slot = g.slot; den(); toast("%s is in your stash. Fit it from Outfit." % g.name), true)); h.add_child(panel(p, Color(Ui.INK, .8), Data.RARITY_COLOR[it.rarity].darkened(.4)))
func loss_screen(out: Dictionary, r: Dictionary) -> void:
	clear_ui("loss", den); clear_stage(); den_stage(Game.active()); Sfx.play_music("mus_den"); var c := CenterContainer.new(); ui.add_child(c); Ui.full(c); var v := vb(14); c.add_child(panel(v, Color(Ui.PANEL, .95), Ui.BLOOD.darkened(.3))); var b: Dictionary = out.bug
	if out.fate == "kill": v.add_child(Ui.label("%s is dead" % b.name, 56, Ui.BLOOD.lightened(.15), true)); v.add_child(Ui.wrap("%s ended it. Level %d, %d wins. Its name goes in the memorial.%s" % [r.name, b.level, b.wins, " You salvaged its gear." if out.salvage.size() else ""], 26, Ui.BONE, 600))
	else: v.add_child(Ui.label("%s was taken" % b.name, 56, Ui.AMBER, true)); v.add_child(Ui.wrap("%s keeps it, weapon in hand, and will field it next time you meet. Win that bout and it comes home. You kept the rest of its gear." % r.name, 26, Ui.BONE, 600))
	v.add_child(Ui.button("Back to the den", den, true, 76))
func ledger() -> void:
	clear_ui("ledger", den); den_stage(Game.active()); var v := header(margin(ui), "Ledger", "Three new bounties every day. Paid the moment you are back in the den.", den); var h := hb(14); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(h)
	for b in Game.daily():
		var n: int = mini(b.n, Game.count(b.k) - b.from); var c := vb(10); c.add_child(Ui.wrap(b.text, 32, Ui.BONE if not b.paid else Ui.DIM, 280)); gap(c); if not b.paid: stat_line(c, "Done", n, b.n, "%d / %d" % [n, b.n])
		c.add_child(Ui.label("Paid" if b.paid else "%d amber" % b.pay, 30, Ui.LEAF if b.paid else Ui.AMBER)); var pn := panel(c); pn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(pn)
	var f := hb(12); v.add_child(f); for x in [["Feats", feats], ["Bugs", codex], ["Records", records], ["Memorial", memorial]]: f.add_child(Ui.button(x[0], x[1], false, 66))
func feats() -> void:
	clear_ui("feats", ledger); den_stage(Game.active()); var v := header(margin(ui), "Feats", "%d of %d done" % [Game.p.feats.size(), Data.FEATS.size()], ledger); var g := GridContainer.new(); g.columns = 3; g.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_theme_constant_override("h_separation", 12); g.add_theme_constant_override("v_separation", 12)
	for f in Data.FEATS:
		var done: bool = f.id in Game.p.feats; var c := vb(2); c.add_child(Ui.label(f.name, 28, Ui.AMBER if done else Ui.BONE, true)); c.add_child(Ui.wrap(f.t, 21, Ui.DIM, 300)); if not done: stat_line(c, "", mini(f.n, Game.feat_count(f.k)), f.n, "%d / %d" % [mini(f.n, Game.feat_count(f.k)), f.n])
		c.add_child(Ui.label("Done" if done else "%d amber" % f.pay, 21, Ui.LEAF if done else Ui.AMBER)); var pn := panel(c, Color(Ui.PANEL, .92), Ui.AMBER.darkened(.4) if done else Ui.EDGE); pn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(pn)
	v.add_child(scroll(g))
func codex(sel := "") -> void:
	clear_ui("codex", ledger); if sel == "": sel = Game.active().get("species", "goliarch")
	var got: Dictionary = Game.p.codex.get(sel, {}); var known: bool = got.size() > 0; den_stage({"species": sel, "gear": {}} if known else {}); var v := header(margin(ui), "Bugs", "%d of %d linked" % [Game.feat_count("species"), Data.SPECIES.size()], ledger); var h := hb(14); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(h)
	var g := GridContainer.new(); g.columns = 4; g.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 8); h.add_child(g)
	for k in Data.SPECIES:
		var bt := Button.new(); bt.custom_minimum_size = Vector2(108, 108); bt.tooltip_text = Data.SPECIES[k].name; bt.add_theme_stylebox_override("normal", Ui.box(Color(Ui.PANEL, .9), Ui.AMBER if k == sel else Ui.EDGE, 3 if k == sel else 2, 6, 4)); bt.pressed.connect(codex.bind(k)); var ic := icon("res://assets/icons/%s.png" % k, 96); if not Game.p.codex.has(k): ic.modulate = Color(.02, .02, .02, .8)
		bt.add_child(ic); Ui.full(ic); g.add_child(bt)
	gap(h); var sp: Dictionary = Data.SPECIES[sel]; var c := vb(8); c.custom_minimum_size.x = 400; h.add_child(panel(c, Color(Ui.PANEL, .88)))
	if not known: c.add_child(Ui.label("Unknown", 42, Ui.DIM, true)); c.add_child(Ui.wrap("You have neither linked nor beaten one of these yet.", 24, Ui.BONE, 390))
	else:
		c.add_child(Ui.label(sp.name, 46, Ui.BONE, true)); c.add_child(Ui.label("%s, %s" % [sp.kind, sp.role.to_lower()], 23, Ui.AMBER)); c.add_child(Ui.wrap("%s. %s" % [sp.trait, sp.trait_text], 22, Ui.BONE, 390)); c.add_child(Ui.wrap("%s. %s" % [sp.art, sp.art_text], 22, Ui.AMBER.lerp(Ui.BONE, .4), 390))
		c.add_child(Ui.label("Linked %d.  Beaten %d." % [got.get("linked", 0), got.get("beaten", 0)], 22, Ui.DIM))
	var wh := Data.REGIONS.filter(func(r): return r.wild.has(sel) and (Game.p.circuit > 0 or Game.unlocked_region(Data.REGIONS.find(r)))).map(func(r): return r.name); c.add_child(Ui.wrap("Lives in %s." % " and ".join(wh) if wh.size() else "Lives somewhere you have not reached.", 22, Ui.LEAF if wh.size() else Ui.DIM, 390))
func records() -> void:
	clear_ui("records", ledger); den_stage(Game.active()); var v := header(margin(ui), "Records", "%d bouts, %d wins, %d hunts" % [Game.p.bouts, Game.p.wins, Game.p.hunts], ledger); var b: Dictionary = Game.p.best; var g := GridContainer.new(); g.columns = 3; g.add_theme_constant_override("h_separation", 12); g.add_theme_constant_override("v_separation", 12); g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for x in [["Longest night", "%d %s" % [b.night, "watch" if b.night == 1 else "watches"] if b.get("night", 0) else "None yet"], ["Longest streak", "%d %s" % [b.streak, "win" if b.streak == 1 else "wins"] if b.get("streak", 0) else "None yet"], ["Fastest win", "%.1f s" % (b.fast / 60.0) if b.has("fast") else "None yet"], ["Most swarm in one bout", str(b.get("kos", 0))], ["Highest level beaten", str(b.giant) if b.has("giant") else "None yet"], ["Greatest veteran", "%s, %d %s" % [b.vet_name, b.vet, "win" if b.vet == 1 else "wins"] if b.has("vet_name") else "None yet"], ["Blows parried", str(Game.count("parry"))], ["Swarm cut down", str(Game.count("ko"))], ["Titans brought down", "%d, %d legs" % [Game.count("titan"), Game.count("leg")] if Game.count("titan") else "None yet"], ["Bugs lost", str(Game.p.graves.size())]]:
		var c := vb(2); c.add_child(Ui.label(x[0], 23, Ui.DIM)); c.add_child(Ui.wrap(x[1], 34, Ui.BONE, 300)); var pn := panel(c); pn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(pn)
	v.add_child(g)
func memorial() -> void:
	clear_ui("memorial", ledger); den_stage(Game.active()); var v := header(margin(ui), "Memorial", "%d bouts, %d wins" % [Game.p.bouts, Game.p.wins], ledger); var h := hb(14); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(h); var a := vb(8); a.add_child(Ui.label("The dead", 32, Ui.BONE, true)); if Game.p.graves.is_empty(): a.add_child(Ui.wrap("Nobody yet.", 24))
	for i in range(Game.p.graves.size() - 1, -1, -1): var g: Dictionary = Game.p.graves[i]; a.add_child(Ui.wrap("%s the %s, level %d, %d wins. Killed by %s." % [g.name, Data.SPECIES[g.species].name, g.level, g.wins, g.by], 23, Ui.DIM, 380))
	var t := vb(8); t.add_child(Ui.label("Taken", 32, Ui.BONE, true)); if Game.p.taken.is_empty(): t.add_child(Ui.wrap("Nobody holds a bug of yours.", 24))
	for k in Game.p.taken: for b in Game.p.taken[k]: t.add_child(Ui.wrap("%s, level %d. Held by %s." % [b.name, b.level, Data.rival(k).name], 23, Ui.AMBER, 380))
	var l := vb(8); l.add_child(Ui.label("Release", 32, Ui.BONE, true)); for b in Game.p.roster: l.add_child(Ui.button("%s, %s %d" % [b.name, Data.SPECIES[b.species].name, b.level], func(): ask("Release %s?" % b.name, "It goes back to the wild. Its gear stays in your stash and you get %d amber." % (15 + b.level * 4), "Release", func(): Game.release(b.id); Game.save(); if Game.p.roster.size(): memorial() else: den()), false, 56))
	for x in [a, t, l]: var p := panel(scroll(x)); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(p)

# ------------------------------------------------------------------ LAN duel
func _lan_info() -> Dictionary: var b := Game.active(); return {"keeper": "%s's keeper" % b.name, "bug": b, "mate": Game.partner(), "seed": Game.rng.randi() % 100000}
func _lan_off(cb: Callable) -> void:
	lan.close()
	for s in [lan.met, lan.found, lan.ready_both, lan.got_state, lan.got_cmd, lan.verdict, lan.yielded]: for c in s.get_connections(): s.disconnect(c.callable)
	if cb.is_valid(): cb.call()
func lan_menu() -> void:
	_lan_off(Callable()); clear_ui("lan"); den_stage(Game.active()); var v := header(margin(ui), "Wi-Fi duel", "Two phones on one network. The winner decides: take the other bug, kill it, or spare it.", func(): _lan_off(den)); var h := hb(14); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(h); var a := vb(12); a.add_child(Ui.label("Host", 34, Ui.BONE, true)); a.add_child(Ui.wrap("Stake %s and wait for a challenger." % Game.active().name, 24)); a.add_child(Ui.button("Open the gate", lan_host, true, 72))
	var j := vb(10); j.add_child(Ui.label("Join", 34, Ui.BONE, true)); var fnd := vb(8); j.add_child(fnd); fnd.add_child(Ui.wrap("Looking for open gates nearby...", 23)); var ip := LineEdit.new(); ip.placeholder_text = "Or type the host's address"; ip.custom_minimum_size = Vector2(320, 60); ip.add_theme_font_size_override("font_size", 24); ip.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL; j.add_child(ip); j.add_child(Ui.button("Connect", func(): if ip.text.strip_edges().is_valid_ip_address(): lan_join(ip.text.strip_edges()) else: toast("That is not a valid address.")))
	for x in [a, j]: var p := panel(x); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(p)
	var seen := {}; lan.listen(); lan.found.connect(func(i, who): if not seen.has(i) and is_instance_valid(fnd): seen[i] = 1; fnd.add_child(Ui.button("%s (%s)" % [who, i], lan_join.bind(i), true)))
func lan_wait(t: String, b: String) -> void: clear_ui("lan"); var c := CenterContainer.new(); ui.add_child(c); Ui.full(c); var v := vb(14); v.add_child(Ui.label(t, 44, Ui.BONE, true)); v.add_child(Ui.wrap(b, 26, Ui.DIM, 560)); v.add_child(Ui.button("Cancel", lan_menu)); c.add_child(panel(v))
func lan_host() -> void:
	lan.close(); if lan.host(_lan_info()) != OK: toast("Could not open the gate. Is Wi-Fi on?"); return
	lan_wait("The gate is open", "Waiting for a challenger. Your address: %s" % ", ".join(Lan.ips())); lan.met.connect(lan_met)
func lan_join(ip: String) -> void:
	lan.close(); if lan.join(ip, _lan_info()) != OK: toast("Could not connect."); return
	lan_wait("Connecting", "Reaching %s" % ip); lan.met.connect(lan_met)
func lan_met(o: Dictionary) -> void:
	clear_ui("lan"); var b := Game.active(); var c := CenterContainer.new(); ui.add_child(c); Ui.full(c); var v := vb(14); v.add_child(Ui.label("%s against %s" % [b.name, o.bug.name], 46, Ui.BONE, true)); v.add_child(Ui.wrap("%s, level %d, power %d.\nThe stakes are real on both sides. If the connection drops, nobody loses a bug." % [Data.SPECIES[o.bug.species].name, o.bug.level, Data.power(o.bug)], 26, Ui.BONE, 600)); var h := hb(); h.add_child(Ui.button("Back out", lan_menu)); var fb := Ui.button("Stake %s" % b.name, func(): lan.agree(); toast("Waiting for the other keeper."), true); h.add_child(fb); v.add_child(h); c.add_child(panel(v)); lan.ready_both.connect(lan_fight.bind(o), CONNECT_ONE_SHOT)
func lan_fight(o: Dictionary) -> void:
	var b := Game.active(); var host := lan.hosting; clear_stage(); clear_ui("fight"); ui.mouse_filter = Control.MOUSE_FILTER_IGNORE; fight = Fight.new(); stage = fight; add_child(fight); fight.remote = lan; var sd: int = lan.mine.seed if host else o.seed; var pair := [b, o.bug] if host else [o.bug, b]; fight.start(Data.REGIONS[sd % 4], pair[0], pair[1], pair[0].name, pair[1].name, {"mode": "host" if host else "guest", "me": 0 if host else 1, "seed": sd, "mates": [{}, {}] if lan.mine.get("mate", {}).is_empty() or o.get("mate", {}).is_empty() else ([lan.mine.mate, o.mate] if host else [o.mate, lan.mine.mate])})
	lan.got_state.connect(fight.guest_state); lan.got_cmd.connect(fight.remote_input); lan.yielded.connect(func(): if fight and not fight.sim.over: fight.sim.yield_bout(1); fight._events(fight.sim.events); fight.sim.events = []; fight._end(); lan.send_state(fight.sim.snapshot(), [])); fight.pause_pressed.connect(pause); lan.verdict.connect(func(v): lan_lost(v)); fight.finished.connect(func(won, _s): if won: lan_won(o) else: lan_wait_fate())
func lan_won(o: Dictionary) -> void:
	var bar := hb(14); for x in [["Take it", "claim", "It joins you, gear and all." if not Game.full() else "Your den and habitats are full, so it cannot come with you."], ["Kill it", "kill", "Gone for good."], ["Spare it", "spare", "It goes home alive."]]: bar.add_child(choice(x[0], x[2], func(): lan_decide(x[1], o), x[1] == "claim"))
	_verdict_ui("%s is at your mercy" % o.bug.name, bar)
func lan_decide(v: String, o: Dictionary) -> void:
	if v == "claim" and Game.full(): v = "spare"
	lan.send_verdict(v); clear_ui("wait"); fight.play_verdict(v); var b := Game.active(); b.wins += 1; Game.p.wins += 1; Game.p.bouts += 1; Game.give_xp(b, 60)
	if v == "claim":
		var n: Dictionary = o.bug.duplicate(true); n.id = Game.p.next; Game.p.next += 1
		for s in n.gear: n.gear[s].id = Game.p.next; Game.p.next += 1
		Game.place(n)
	Game.save(); await get_tree().create_timer(3.4).timeout; _lan_off(den)
func lan_wait_fate() -> void: clear_ui("fate"); var l := Ui.label("The other keeper is deciding...", 40, Ui.BONE, true); ui.add_child(l); l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM); l.grow_horizontal = Control.GROW_DIRECTION_BOTH; l.position.y -= 60
func lan_lost(v: String) -> void:
	if screen == "wait" or fight == null or not fight.sim.over or fight.sim.winner == fight.me: return   # only the winner may judge, once
	clear_ui("wait")   # from here a dropped connection changes nothing
	fight.play_verdict(v); var b := Game.active(); Game.p.bouts += 1; var who: String = lan.other.get("keeper", "A rival keeper")
	if v == "kill": Game.p.graves.append({"name": b.name, "species": b.species, "level": b.level, "wins": b.wins, "by": who}); Game._strip(b)
	if v != "spare": Game.p.roster.erase(b); Game.p.active = Game.p.roster[0].id if Game.p.roster.size() else -1
	Game.save(); await get_tree().create_timer(3.4).timeout; _lan_off(den); toast({"kill": "%s was killed.", "claim": "%s was taken.", "spare": "%s was spared."}[v] % b.name)
func _lan_lost() -> void:
	if screen == "wait": return
	if screen in ["lan", "fight", "verdict", "fate"] and (screen == "lan" or (fight and fight.mode != "ai")): _lan_off(den); toast("Connection lost. No bug changes hands.")

func _wild_icons(i: int) -> Control:
	var g := HFlowContainer.new()
	for k in Data.REGIONS[i].wild: g.add_child(icon("res://assets/icons/%s.png" % k, 84))
	return g
func _region_progress(i: int) -> Control:
	var n := 0; var t := 0
	for r in Data.RIVALS: if r.region == i: t += 1; n += int(r.id in Game.p.beaten)
	var v := vb(0); v.add_child(Ui.label("%d of %d beaten" % [n, t], 26, Ui.AMBER if n == t else Ui.BONE)); if Game.titan_awake(i): v.add_child(Ui.label("%s is awake" % Titans.at(i).name if Game.titan_rest(i) == 0 else "%s is mending" % Titans.at(i).name, 22, Ui.BLOOD.lightened(.3) if Game.titan_rest(i) == 0 else Ui.DIM))
	return v

func _scrim() -> void: Ui.scrim(ui, Vector2(0, .28), .80); Ui.scrim(ui, Vector2(.45, 0), .72)   # keeps type readable over the 3D den
