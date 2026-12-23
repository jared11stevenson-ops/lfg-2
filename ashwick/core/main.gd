extends Node
## Screen flow: title -> class -> town hub <-> run -> results -> day report.
var layer: CanvasLayer; var ui: Control; var world: Node; var hub: Hub; var panel: Control; var tab := ""; var body: VBoxContainer; var sel = null; var stick := -1; var so := Vector2.ZERO; var hub_ui: Control; var near_btn: Button; var tree_tab := ""; var fps_l: Label; var q_t := 0.0; var q_scale := 1.0; var q_good := 0; var q_cap := 1.0
func _ready() -> void:
	get_tree().set_quit_on_go_back(false); layer = CanvasLayer.new(); layer.layer = 5; add_child(layer); var fl := CanvasLayer.new(); fl.layer = 9; add_child(fl); fps_l = Kit.label("", 18, Kit.DIM); fps_l.position = Vector2(700, 2); fl.add_child(fps_l); apply_settings(); title()
func apply_settings() -> void:
	var g: int = Game.setting("gfx", 1); var vp := get_viewport(); q_scale = 1.0; q_cap = 1.0; q_good = 0; vp.scaling_3d_scale = [0.6, 0.8, 1.0][g]; fps_l.visible = Game.setting("fps", false); vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_2X][g]; Engine.max_fps = 60; Sfx.refresh()
static func tune(fps: float, sc: float, good: int, cap: float) -> Array: ## [scale, good ticks, cap]: drop fast when slow, climb back carefully, remember what failed
	if fps < 50: return [maxf(0.6, sc - 0.1), 0, maxf(0.6, sc - 0.05) if good < 0 else cap]
	if fps >= 58 and sc < cap: return [minf(cap, sc + 0.05), -4, cap] if good >= 8 else [sc, good + 1, cap]
	return [sc, mini(good + 1, 0) if good < 0 else 0, cap]
func _quality(d: float) -> void: ## keeps the frame rate up by trading 3D resolution, never the interface
	q_t += d; if q_t < 0.5: return
	q_t = 0; var f := Engine.get_frames_per_second(); if fps_l.visible: fps_l.text = "%d fps  %d%%" % [f, q_scale * 100]
	if not OS.has_feature("mobile") or not Game.setting("auto", true) or world == null: return
	var r := tune(f, q_scale, q_good, q_cap); q_good = r[1]; q_cap = r[2]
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
	var c: Dictionary = Db.t.classes; var w := _stage([c[Game.s.cls].model] if Game.s.cls != "" else ["nazarite"]); set_world(w); w.get_node("A0").position = Vector3(2.6, 0, 0.5); w.get_node("A0").rotation.y = -0.45; if Game.s.cls != "": w.get_node("A0").weapon(Game.hero().equip.weapon.base)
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
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", Kit.box(Kit.PANEL, Color("6a5a3a"), 1, 6, 26)); c.add_child(p); var v := Kit.col(a, 8); v.custom_minimum_size.x = w; var s := Kit.scroll(v); s.custom_minimum_size = Vector2(w, 430); p.add_child(Kit.col([s, Kit.button(close, func(): r.queue_free(); if cb.is_valid(): cb.call(), 0, prim)], 14))
	for i in 2: # shrink to the text once it has wrapped
		await get_tree().process_frame
		if not is_instance_valid(s): return
		s.custom_minimum_size.y = clampf(v.get_combined_minimum_size().y + 6, 120, 430)
# --- class select
func classes() -> void:
	var ks: Array = Db.t.classes.keys(); if sel == null or not sel in ks: sel = Game.s.cls if Game.s.cls != "" else ks[0]
	var c: Dictionary = Db.t.classes[sel]; var w := _stage([c.model]); set_world(w); w.get_node("A0").weapon(c.weapons[0]); w.get_node("A0").position = Vector3(-1.0, 0, 0.4); w.get_node("A0").rotation.y = 0.35; w.get_node("A0").play("idle"); var cam := Camera3D.new(); w.add_child(cam); cam.position = Vector3(0.7, 1.8, 6.2 if sel != "horseman" else 7.6); cam.fov = 42; cam.make_current(); screen()
	var names := Kit.col([], 7); for k in ks: var b := Kit.button(Db.t.classes[k].name + ("   %d" % Game.s.heroes[k].level if Game.s.heroes.has(k) else ""), func(): sel = k; classes(), 230, k == sel); b.custom_minimum_size.y = 58; names.add_child(b)
	var info := [Kit.label(c.name, 50, Color("efe3c8"), true), Kit.label(c.title, 25, Kit.GOLD), Kit.wrap(c.desc, 22), Kit.label("Resource: %s" % c.res.name, 21, Color(c.res.col).lightened(0.3), true)]
	for s in c.skills + [c.ult]: var d: Dictionary = Db.t.skills[s]; info.append(Kit.rich("[b]%s[/b]  [color=#a8a292]%s[/color]" % [d.name, d.desc]))
	info.append(Kit.label("Paths: %s or %s" % [c.paths[0].name, c.paths[1].name], 20, Kit.DIM)); var m := MarginContainer.new(); ui.add_child(m); Kit.fill(m); for s in ["left", "top", "right", "bottom"]: m.add_theme_constant_override("margin_" + s, 36)
	var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; var v := Kit.col([Kit.scroll(Kit.col(info, 9)), Kit.button("Walk as the %s" % c.name, func(): Game.pick_class(sel); TownSim.start(); town(); if Game.s.stats.runs == 0: intro(), 0, true)], 12); v.custom_minimum_size.x = 560; m.add_child(Kit.row([names, sp, v], 20))
func intro() -> void: popup([Kit.label("The road brought you back", 38, Kit.GOLD, true), Kit.wrap("You left Ashwick this morning by the north gate and walked until dark. The lights ahead were Ashwick's."), Kit.wrap("Three people are still here. They need food, water and a reason to stay sane. Everything they lack is out in the trees, and so is everyone else the road has swallowed."), Kit.wrap("Clear a forest. Loot it. Survive what comes for you. Bring people home.", 22, Kit.MOON), Kit.wrap("Left thumb moves. Tap Attack for combos, hold it for a heavy blow. The Ultimate fills with every kill. One day passes in town for each run.", 21, Kit.DIM)], 760, "Enter Ashwick")
# --- town hub
func town(chained := false) -> void:
	TownSim.start(); set_world(Hub.new()); screen(); hub_ui = Control.new(); ui.add_child(hub_ui); Kit.fill(hub_ui); hub_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE; hub_ui.offset_left = Kit.inset(); hub_ui.offset_right = -Kit.inset(); hub_bar(); if not chained: call_deferred("town_next")
func town_next() -> void: ## whatever is waiting for you: a decision, then the drums
	var c: Dictionary = Game.s.town.get("pending", {})
	if not c.is_empty() and TownEvents.valid(c): event_popup(c)
	elif Game.s.town.siege: siege_warning()
func event_popup(c: Dictionary) -> void:
	var e: Dictionary = Db.t.town_events[c.id]; var r := TownEvents.rival(c); var a := []; var face: Dictionary = r.leader if e.face == "l" else TownEvents.who(c.a); Sfx.play("omen", -10)
	var tx := Kit.wrap(TownEvents.fill(e.text, c), 25); tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL; a.append(Kit.label(TownEvents.fill(e.title, c), 38, Kit.GOLD, true)); a.append(Kit.row([portrait(face), tx], 20))
	for i in e.opts.size() - 1: var o: Dictionary = e.opts[i]; var ok := Game.can(o.need); var b := Kit.button(TownEvents.fill(o.label, c) + ("   (%s)" % Game.cost_str(o.need) if not o.need.is_empty() else ""), func(): event_done(TownEvents.choose(c, i)), 0); b.disabled = not ok; a.append(b)
	popup(a, 860, TownEvents.fill(e.opts.back().label, c), func(): event_done(TownEvents.choose(c, e.opts.size() - 1)), false)
func event_done(line: String) -> void:
	if hub: hub.rebuild(); hub.people(); hub_bar()
	popup([Kit.label("So it goes", 34, Kit.GOLD, true), Kit.wrap(line, 24)], 700, "Continue", town_next)
func hub_bar() -> void:
	for c in hub_ui.get_children(): c.queue_free()
	var t: Dictionary = Game.s.town; var top := Kit.row([], 20); var P := TownSim.ppl(); var info := [["Day %d" % t.day, Kit.GOLD], ["Town level %d" % t.level, Kit.TEXT], ["%d souls" % P.size(), Kit.TEXT], ["Sanity %d" % t.sanity, Kit.TEXT if t.sanity >= 50 else Color("ff6a5a")], ["Food %d" % Game.res("food"), Color("e09a6a") if Game.res("food") >= TownSim.food_need() else Color("ff6a5a")], ["Water %d" % Game.res("water"), Color("8ac0f0") if Game.res("water") >= TownSim.water_need() else Color("ff6a5a")], ["Gold %d" % Game.res("gold"), Kit.GOLD]]
	for i in info: top.add_child(Kit.label(i[0], 24, i[1], true))
	var pc := PanelContainer.new(); pc.add_theme_stylebox_override("panel", Kit.box(Color(0.05, 0.055, 0.075, 0.8), Kit.EDGE, 1, 4, 10)); pc.add_child(top); pc.position = Vector2(24, 18); hub_ui.add_child(pc)
	var menu := Kit.col([], 7); for m in [["Survivors", "people"], ["Buildings", "build"], ["Gear", "gear"], ["Skill tree", "tree"], ["Crafting", "craft"], ["Rival towns", "rivals"], ["Lore Codex", "codex"], ["Settings", "settings"]]: var b := Kit.button(m[0] + ("  •" if m[1] == "tree" and Game.points() > 0 else ""), func(): town_panel(m[1]), 190); b.custom_minimum_size.y = 56; menu.add_child(b)
	hub_ui.add_child(menu); menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 22); menu.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var go := Kit.button("Take a road out", func(): roads(), 300, true); go.add_theme_font_size_override("font_size", 28); go.custom_minimum_size.y = 80; near_btn = Kit.button("", func(): near_open(), 300); var bot := Kit.col([near_btn, go]); hub_ui.add_child(bot); bot.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 20); bot.grow_vertical = Control.GROW_DIRECTION_BEGIN; bot.grow_horizontal = Control.GROW_DIRECTION_BOTH
func near_open() -> void:
	if hub == null: return
	if not hub.beside.is_empty(): hub.speak(hub.beside, TownEvents.talk(hub.beside.v), 4.5); Sfx.play("ui", -4); return
	match hub.near:
		"gate": roads()
		"smithy", "workshop": town_panel("craft" if TownSim.lvl(hub.near) > 0 else "build")
		"archive": town_panel("codex" if TownSim.lvl("archive") > 0 else "build")
		_: town_panel("build")
func _process(_d: float) -> void:
	_quality(_d)
	var rn := world as Run; if rn and not rn.paused and not rn.over: Perf.frame(_d, rn.crowd.alive, q_scale, rn.phase)
	if hub and near_btn and is_instance_valid(near_btn):
		near_btn.visible = (hub.near != "" or not hub.beside.is_empty()) and panel == null; if near_btn.visible: near_btn.text = "Speak with %s" % hub.beside.v.name if not hub.beside.is_empty() else "Open the gate" if hub.near == "gate" else ("%s" % Db.t.buildings[hub.near].name if TownSim.lvl(hub.near) > 0 else "Build: %s" % Db.t.buildings[hub.near].name)
		if OS.has_feature("pc") and stick < 0: hub.mv = Vector2(int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)), int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))).limit_length(1)
func _unhandled_input(e: InputEvent) -> void:
	if hub == null or panel: return
	if e is InputEventScreenTouch:
		if e.pressed and stick < 0: stick = e.index; so = e.position
		elif not e.pressed and e.index == stick: stick = -1; hub.mv = Vector2.ZERO
	elif e is InputEventScreenDrag and e.index == stick: hub.mv = ((e.position - so) / 80.0).limit_length(1)
func _notification(w: int) -> void:
	if w == NOTIFICATION_WM_GO_BACK_REQUEST:
		if panel: close_panel()
		elif hub: Game.save(); title()
		elif world and not world is Run and Game.s.cls != "": get_tree().quit()
	if w == NOTIFICATION_APPLICATION_PAUSED and Game.s.has("cls") and Game.s.cls != "": Game.save()
# --- runs
func roads() -> void:
	close_panel(); var a := [Kit.label("Which road?", 38, Kit.GOLD, true)]; var r := Kit.row([], 16)
	for k in Db.t.biomes: var b: Dictionary = Db.t.biomes[k]; var ok: bool = Game.s.town.level >= b.town; var bo: Dictionary = Db.t.bosses[b.boss]; var c := Kit.card([Kit.label(b.name, 29, Kit.TEXT if ok else Kit.DIM, true), Kit.wrap(b.desc, 20, Kit.DIM), Kit.label("Enemy level %d" % maxi(b.level, int(Game.hero().level * 0.85)), 20), Kit.label(bo.name, 20, Color(bo.col).lightened(0.3)), Kit.button("Walk" if ok else "Town level %d" % b.town, func(): go({"biome": k}), 0, ok)], Color(b.sun).darkened(0.4)); c.custom_minimum_size.x = 330; c.get_child(0).get_child(4).disabled = not ok; r.add_child(c); if ok: var hb := Kit.button("Walk it at midnight  (+4 levels, better odds)", func(): go({"biome": k, "danger": 1}), 0); hb.add_theme_font_size_override("font_size", 18); c.get_child(0).add_child(hb)
	a.append(r); a.append(Kit.wrap("A day passes in Ashwick when you return.", 20, Kit.DIM)); popup(a, 1080, "Stay")
func go(cfg: Dictionary) -> void:
	hub = null; screen(); center(Kit.label("The road opens", 44, Kit.GOLD), 1.0); await get_tree().process_frame; await get_tree().process_frame; Game.save(); var r := Run.new(); set_world(r); r.finished.connect(func(x): Perf.keep(cfg); results(x)); r.start(cfg); Perf.begin(); screen()
func siege_warning() -> void: popup([Kit.label("Night siege", 40, Color("ff6a5a"), true), Kit.wrap("Drums in the treeline. The forest is coming to the walls tonight."), Kit.wrap("Hold until dawn: 100 seconds. If the wall breaks you will lose buildings, people and some of what is left of their nerve."), Kit.label("Town safety %d" % TownSim.safety(), 24, Kit.MOON, true)], 700, "To the wall", func(): go({"biome": "pines", "mode": "siege", "raiders": Game.s.town.rivals.any(func(r): return r.last == "raid")}))
func results(r: Dictionary) -> void:
	await get_tree().process_frame; Sfx.music("m_night"); screen(); var win: bool = r.win; var h: String = {"forest": "You came home" if win else "The road took you", "siege": "The wall held" if win else "The wall broke", "raid": "The raid is over"}[r.mode] if not r.get("dead", false) else "The road took you"
	var a := [Kit.label(h, 44, Kit.GOLD if win else Color("ff6a5a"), true), Kit.label("%d slain, %d elites, %d:%02d on the road" % [r.kills, r.elites, int(r.time) / 60, int(r.time) % 60], 23, Kit.DIM)]; var rs := []
	for k in r.loot.res: rs.append("[color=#%s]%d %s[/color]" % [Db.t.resources[k].col, r.loot.res[k], Db.t.resources[k].name])
	if rs.size() > 0: a.append(Kit.rich("   ".join(rs)))
	if r.get("dead", false): a.append(Kit.wrap("Half of what you carried is still out there. Your gear and experience are not.", 21, Color("ff8a7a")))
	for i in r.loot.items: a.append(Kit.label("%s  (%s)" % [i.name, i.slot], 21, Color(Db.t.rarity[str(int(i.rar))].col)))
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
	for l in hl: a.append(Kit.wrap(l[1], 22, Color("ff9a8a") if l[2] else Kit.TEXT))
	popup(a, 780, "Continue", town_next)
# --- panels
const TABS := {"people": "Survivors", "needs": "Needs", "build": "Buildings", "jobs": "Jobs", "gear": "Gear", "tree": "Skill tree", "craft": "Crafting", "rivals": "Rivals", "codex": "Codex", "settings": "Settings"}
func close_panel() -> void: if panel: panel.queue_free(); panel = null; tab = ""; if hub: hub_bar(); hub.people()
func town_panel(k: String) -> void:
	if panel: panel.queue_free()
	if tab != k: sel = null
	tab = k; if hub: hub.mv = Vector2.ZERO; stick = -1
	panel = ColorRect.new(); panel.color = Color(0.035, 0.038, 0.05, 0.97); ui.add_child(panel); Kit.fill(panel); var m := MarginContainer.new(); panel.add_child(m); Kit.fill(m); for s in ["left", "right"]: m.add_theme_constant_override("margin_" + s, 30 + int(Kit.inset()))
	for s in ["top", "bottom"]: m.add_theme_constant_override("margin_" + s, 14)
	var tabs := Kit.row([], 5); if hub: for t in TABS: var b := Kit.button(TABS[t], func(): town_panel(t), 0, t == k); b.add_theme_font_size_override("font_size", 20); b.custom_minimum_size.y = 54; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tabs.add_child(b)
	var x := Kit.button("Close", close_panel, 90); x.custom_minimum_size.y = 54; tabs.add_child(x); body = VBoxContainer.new(); body.size_flags_vertical = Control.SIZE_EXPAND_FILL; m.add_child(Kit.col([tabs, Kit.rule(), body], 8)); call("_p_" + k)
func again() -> void: if tab != "": town_panel(tab)
func two(a: Control, b: Control, ra := 1.0, rb := 1.0) -> void: var sa := Kit.scroll(a); var sb := Kit.scroll(b); sa.size_flags_stretch_ratio = ra; sb.size_flags_stretch_ratio = rb; var r := Kit.row([sa, sb], 20); r.size_flags_vertical = Control.SIZE_EXPAND_FILL; body.add_child(r)
func _p_people() -> void:
	var L := Kit.col([], 7); var D := Kit.col([], 8); var P := TownSim.ppl(); if sel == null and P.size() > 0: sel = P[0]
	for v in P: var tag := ("  sick" if v.sick else "") + ("  whispers" if v.cult and Game.s.town.cult.found else ""); var b := Kit.button("%s     %s%s" % [v.name, Db.t.jobs[v.job].name, tag], func(): sel = v; again(), 0, v == sel); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size.y = 54; L.add_child(b)
	if sel is Dictionary and sel.has("skill"):
		var v: Dictionary = sel; var sk: Dictionary = Db.t.survivor_skills[v.skill]; D.add_child(Kit.row([portrait(v), Kit.col([Kit.label(v.name, 34, Color("efe3c8"), true), Kit.label("%s, %s" % [sk.name, Db.t.flaws[v.flaw].name.to_lower()], 23, Kit.GOLD), Kit.wrap(Db.t.flaws[v.flaw].desc, 20, Kit.DIM), Kit.wrap("Secret: " + (Db.t.secrets[v.secret].name if v.known else "something they are not saying"), 20, Kit.MOON)], 3)], 18)); D.get_child(0).get_child(1).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for s in [["Fed", v.hunger, "c87a4a"], ["Watered", v.thirst, "5aa8e0"], ["Health", v.health, "b3202c"], ["Sanity", v.sanity, "9a7ae0"]]: var l := Kit.label(s[0], 21); l.custom_minimum_size.x = 90; D.add_child(Kit.row([l, Kit.bar(s[1], 100, Color(s[2]))]))
		var rel := []; for o in P: var q: int = v.bond.get(str(int(o.id)), 0); if q > 2: rel.append("close to " + o.name) 
		for o in P: if v.bond.get(str(int(o.id)), 0) < -2: rel.append("at odds with " + o.name)
		if rel.size() > 0: D.add_child(Kit.wrap("Relationships: " + ", ".join(rel), 20, Kit.DIM))
		D.add_child(Kit.label("Job", 24, Kit.GOLD, true)); var g := GridContainer.new(); g.columns = 4; for j in Db.t.jobs: var b := Kit.button(Db.t.jobs[j].name + (" +" if sk.job == j else ""), func(): v.job = j; Game.save(); again(), 0, v.job == j); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.add_theme_font_size_override("font_size", 19); b.custom_minimum_size.y = 52; g.add_child(b)
		D.add_child(g); if Game.s.town.cult.found and v.cult: D.add_child(Kit.wrap("%s has been seen with the candles. What happens now is remembered, here and elsewhere." % v.name, 21, Color("ff9a8a"))); D.add_child(Kit.row([Kit.button("Convert (3 herbs, 15 gold)", func(): TownSim.deal(v, "convert"); again()), Kit.button("Exile", func(): TownSim.deal(v, "exile"); sel = null; again()), Kit.button("Execute", func(): TownSim.deal(v, "execute"); sel = null; again())]))
		elif P.size() > 1: D.add_child(Kit.button("Send away", func(): popup([Kit.label("Put %s outside the gate?" % v.name, 30, Kit.GOLD, true), Kit.wrap("They will not forget it, and the road will not take them far."), Kit.button("Exile them", func(): TownSim.deal(v, "exile"); sel = null; again())], 600, "Let them stay"), 200))
	two(L, D, 0.75, 1.25)
func portrait(v: Dictionary) -> Control:
	var vc := SubViewportContainer.new(); vc.custom_minimum_size = Vector2(130, 150); vc.stretch = true; var vp := SubViewport.new(); vp.size = Vector2i(130, 150); vp.own_world_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_ONCE; vp.transparent_bg = true; vc.add_child(vp); var a := Actor.new(); vp.add_child(a); a.setup("villager%d" % (int(v.look) % 4)); a.param("tint", Color.from_hsv(v.tint, 0.1, 1.0)); var we := WorldEnvironment.new(); we.environment = Environment.new(); we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; we.environment.ambient_light_color = Color("8f9ab8"); we.environment.ambient_light_energy = 1.7; vp.add_child(we); var l := DirectionalLight3D.new(); vp.add_child(l); l.rotation_degrees = Vector3(-12, 20, 0); l.light_energy = 1.5; l.light_color = Color("ffe6c8"); var c := Camera3D.new(); vp.add_child(c); c.position = Vector3(0.25, 1.62, 1.15); c.rotation_degrees.y = 12; c.fov = 38; return vc
func _p_needs() -> void:
	var t: Dictionary = Game.s.town; var P := TownSim.ppl().size(); var fn := TownSim.food_need(); var wn := TownSim.water_need(); var A := Kit.col([Kit.label("How Ashwick is holding", 30, Kit.GOLD, true)]); var row := func(n: String, v: float, mx: float, c: String, txt: String): var l := Kit.label(n, 23, Kit.TEXT, true); l.custom_minimum_size.x = 100; A.add_child(Kit.row([l, Kit.bar(v, mx, Color(c), 18)])); A.add_child(Kit.wrap(txt, 20, Kit.DIM))
	row.call("Food", Game.res("food"), maxf(1, fn * 5), "c87a4a", "%d stored. %.0f eaten a day, %.0f grown or hunted. %d seeds." % [Game.res("food"), fn, TownSim.food_make(), Game.res("seeds")]); row.call("Water", Game.res("water"), maxf(1, wn * 5), "5aa8e0", "%d stored. %.0f drunk a day, %.0f drawn." % [Game.res("water"), wn, TownSim.water_make()]); row.call("Sanity", t.sanity, 100, "9a7ae0", "Steady" if t.sanity >= 50 else ("Arguments, hoarding, slow work" if t.sanity >= 30 else ("Fights, theft, sabotage" if t.sanity >= 15 else "Murder. People are going over the wall.")))
	row.call("Shelter", mini(TownSim.beds(), P), maxi(1, P), "a08a60", "%d beds for %d people." % [TownSim.beds(), P]); var sick := TownSim.ppl().filter(func(v): return v.sick).size(); row.call("Health", P - sick, maxi(1, P), "6ae0a0", "%d sick. %d medicine." % [sick, Game.res("medicine")]); row.call("Safety", TownSim.safety(), 100, "7fb0f0", "Walls, towers and guards against the night."); if t.bodies > 0: A.add_child(Kit.wrap("%d dead lie unburied. A graveyard and a gravedigger would help." % t.bodies, 22, Color("ff9a8a")))
	if t.cult.found: A.add_child(Kit.wrap("There is a cult inside the walls. Its hold: %d of 100. Look for the whispers in Survivors." % t.cult.power, 22, Color("ff9a8a")))
	var B := Kit.col([Kit.label("Town log", 30, Kit.GOLD, true)], 6); for l in t.log.slice(0, 30): B.add_child(Kit.wrap("Day %d.  %s" % [l[0], l[1]], 20, Color("ff9a8a") if l[2] else Kit.TEXT))
	two(A, B)
func _p_build() -> void:
	var g := GridContainer.new(); g.columns = 3; g.add_theme_constant_override("h_separation", 12); g.add_theme_constant_override("v_separation", 12); body.add_child(Kit.rich("   ".join(Game.s.res.keys().filter(func(k): return Game.res(k) > 0 and Db.t.resources.has(k)).map(func(k): return "[color=#%s]%d %s[/color]" % [Db.t.resources[k].col, Game.res(k), Db.t.resources[k].name]))))
	for k in Db.t.buildings: var d: Dictionary = Db.t.buildings[k]; var l := TownSim.lvl(k); var why := TownSim.can_build(k); var b := Kit.button("Build" if l == 0 else ("Upgrade" if l < 3 else "Complete"), func(): if TownSim.build(k): Sfx.play("heavy"); if hub: hub.rebuild(); again(), 0, why == ""); b.disabled = why != ""; b.custom_minimum_size.y = 54; g.add_child(Kit.card([Kit.label("%s%s" % [d.name, "" if l == 0 else "   level %d" % l], 25, Kit.TEXT if l > 0 else Kit.DIM, true), Kit.wrap(d.desc, 19, Kit.DIM), Kit.wrap(("Now: %s" % d.eff[l - 1] if l > 0 else "Not built") + ("   Next: %s" % d.eff[l] if l < 3 else ""), 19, Kit.MOON), Kit.wrap(Game.cost_str(TownSim.cost(k)) if l < 3 else " ", 19, Kit.GOLD if why == "" else Color("b07a6a")), b], Kit.GOLD if l > 0 else Kit.EDGE))
	body.add_child(Kit.scroll(g))
func _p_jobs() -> void:
	var g := GridContainer.new(); g.columns = 3; for s in ["h_separation", "v_separation"]: g.add_theme_constant_override(s, 12)
	for j in Db.t.jobs: g.add_child(_job(j))
	body.add_child(Kit.scroll(g))
func _job(j: String) -> Control:
	var P := TownSim.ppl(); var ps := P.filter(func(v): return v.job == j); var idle := P.filter(func(v): return v.job == "idle"); var best: Array = idle.filter(func(v): return Db.t.survivor_skills[v.skill].job == j) + idle; var add := Kit.button("Assign", func(): best[0].job = j; Game.save(); again()); add.disabled = idle.is_empty() or j == "idle"; var rem := Kit.button("Remove", func(): ps[0].job = "idle"; Game.save(); again()); rem.disabled = ps.is_empty() or j == "idle"
	for b in [add, rem]: b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.custom_minimum_size.y = 52
	return Kit.card([Kit.label("%s   %d" % [Db.t.jobs[j].name, ps.size()], 25, Kit.TEXT, true), Kit.wrap(Db.t.jobs[j].desc, 19, Kit.DIM), Kit.wrap(", ".join(ps.map(func(v): return v.name)) if ps.size() > 0 else "No one", 19, Kit.MOON), Kit.row([add, rem])])
func _p_gear() -> void:
	var L := Kit.col([], 6); var D := Kit.col([], 8); var e: Dictionary = Game.hero().equip; var st := Game.stats(); L.add_child(Kit.label("Worn", 26, Kit.GOLD, true)); if sel == null: sel = e.get("weapon")
	for s in Game.SLOTS: var it = e.get(s); var b := Kit.button("%s:  %s" % [s.capitalize(), it.name if it else "empty"], func(): if it: sel = it; again(), 0, it != null and sel == it); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size.y = 50; L.add_child(b); if it: b.add_theme_color_override("font_color", Color(Db.t.rarity[str(int(it.rar))].col)); Kit.strip(b, Color(Db.t.rarity[str(int(it.rar))].col))
	L.add_child(Kit.label("Pack  %d of 120" % Game.s.inv.size(), 26, Kit.GOLD, true)); var inv: Array = Game.s.inv.duplicate(); inv.sort_custom(func(a, b): return Game.power(a) > Game.power(b)); L.add_child(Kit.row([Kit.button("Wear best", func(): var n := Game.wear_best(); sel = null; Sfx.play("level", -8) if n > 0 else null; again(), 190, true), Kit.button("Salvage Common and Uncommon", func(): _junk(); again())]))
	for it in inv:
		var no: bool = it.slot == "weapon" and not it.base in Game.cls().weapons; var b := Kit.button("%s   %s%s" % [it.name, it.slot, "  (other class)" if no else ""], func(): sel = it; again(), 0, sel == it); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size.y = 50; b.add_theme_color_override("font_color", Color(Db.t.rarity[str(int(it.rar))].col).darkened(0.35 if no else 0.0)); Kit.strip(b, Color(Db.t.rarity[str(int(it.rar))].col)); var wo = e.get(it.slot)
		if not no and Game.power(it) > (Game.power(wo) if wo else 0.0): b.text += "      better"
		L.add_child(b)
	D.add_child(Kit.label("%s, level %d" % [Game.cls().name, Game.hero().level], 28, Color("efe3c8"), true)); D.add_child(Kit.wrap("Health %d    Damage %d    Armor %d    Crit %d%%    Speed %.1f" % [st.max_hp, st.power, st.armor_t, st.crit * 100, st.move], 21, Kit.MOON))
	if sel is Dictionary and sel.has("traits"):
		var it: Dictionary = sel; D.add_child(Kit.card([Kit.rich(Game.item_text(it))], Color(Db.t.rarity[str(int(it.rar))].col))); if it in Game.s.inv: var ok: bool = it.slot != "weapon" or it.base in Game.cls().weapons; var b := Kit.button("Wear", func(): Game.equip(it); again(), 160, true); b.disabled = not ok; D.add_child(Kit.row([b, Kit.button("Salvage", func(): Game.salvage(it); sel = null; Game.save(); again(), 160)])); if e.has(it.slot): D.add_child(Kit.label("Worn now", 21, Kit.DIM)); D.add_child(Kit.card([Kit.rich(Game.item_text(e[it.slot]))]))
	D.add_child(Kit.button("Change class", func(): sel = Game.s.cls; close_panel(); classes(), 200)); two(L, D)
func _junk() -> void:
	for i in Game.s.inv.duplicate(): if i.rar < 2: Game.salvage(i)
	Game.save()
func _p_tree() -> void:
	if tree_tab == "" or (tree_tab != "mastery" and tree_tab != Game.s.cls): tree_tab = Game.s.cls
	var h := Game.hero(); var T: Dictionary = Db.t.trees[tree_tab]; var rc := Game.respec_cost(); var top := Kit.row([Kit.button(Game.cls().name, func(): tree_tab = Game.s.cls; again(), 150, tree_tab != "mastery"), Kit.button("Mastery", func(): tree_tab = "mastery"; again(), 150, tree_tab == "mastery"), Kit.label("%d points" % Game.points(), 27, Kit.GOLD, true), Kit.button("Respec (%s)" % Game.cost_str(rc), func(): Game.respec(); again())], 14)
	for i in 2: var p: Dictionary = Game.cls().paths[i]; var b := Kit.button("Path: " + p.name, func(): popup([Kit.label(p.name, 34, Kit.GOLD, true), Kit.wrap(p.desc), Kit.wrap("Chosen at level 12. A respec lets you choose again.", 20, Kit.DIM), Kit.button("Walk this Path", func(): h.path = i; Game.save(); again()) if h.level >= 12 and h.path < 0 else Kit.label("Chosen" if h.path == i else ("Reach level 12" if h.level < 12 else "You walk the other Path"), 22, Kit.MOON)], 620), 0, h.path == i); top.add_child(b)
	body.add_child(top); var info := Kit.rich("Tap a node to read it. Tap again to learn it."); info.custom_minimum_size.y = 60; var c := Control.new(); var mx := 5 if tree_tab == "mastery" else 7; var cw := 1480.0 / (mx + 1); c.custom_minimum_size = Vector2(1480, 6 * 78 + 10); var pos := func(n: Dictionary) -> Vector2: return Vector2(n.x * cw + 4, n.y * 78 + 4)
	c.draw.connect(func():
		for k in T: var n: Dictionary = T[k]; if n.req != "" and T.has(n.req): c.draw_line(pos.call(n) + Vector2(cw / 2, 32), pos.call(T[n.req]) + Vector2(cw / 2, 32), Kit.GOLD if k in h.nodes else Kit.EDGE, 3))
	for k in T:
		var n: Dictionary = T[k]; var has: bool = k in h.nodes; var ok: bool = not has and (n.req == "" or n.req in h.nodes); var b := Button.new(); b.text = n.name.replace(": ", ":\n"); b.position = pos.call(n); b.size = Vector2(cw - 12, 64); b.custom_minimum_size = b.size; b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; b.add_theme_font_size_override("font_size", 17 if n.name.length() < 20 or ":" in n.name else 15); b.add_theme_constant_override("line_spacing", -4); b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.add_theme_stylebox_override("normal", Kit.box(Color("4a3a1c") if has else (Color("262935") if ok else Color("15161b")), Kit.GOLD if has else (Color("ff8a5a") if n.key else (Kit.MOON if ok else Kit.EDGE)), 2 if has or n.key else 1, 5, 5)); b.add_theme_color_override("font_color", Color("ffe9c0") if has else (Kit.TEXT if ok else Kit.DIM))
		b.pressed.connect(func():
			if sel == k and Game.learn(tree_tab, k): Sfx.play("level", -6); again(); return
			sel = k; Sfx.play("ui"); info.text = "[b]%s[/b]   %s%s" % [n.name, n.desc, "" if has else ("   [color=#e0b45a]Tap again to learn.[/color]" if ok and Game.points() > 0 else ("   Needs %s first." % T[n.req].name if not ok else "   No points left."))])
		c.add_child(b)
	body.add_child(Kit.scroll(c)); body.add_child(info)
func _p_craft() -> void:
	var L := Kit.col([], 8); var D := Kit.col([], 8); var sm := TownSim.lvl("smithy"); var ws := TownSim.lvl("workshop"); var lv: int = Game.hero().level; var disc := 1.0 - minf(0.3, TownSim.crew("smith") * 0.08); D.add_child(Kit.rich("   ".join(Game.s.res.keys().filter(func(k): return Game.res(k) > 0 and Db.t.resources.has(k)).map(func(k): return "[color=#%s]%d %s[/color]" % [Db.t.resources[k].col, Game.res(k), Db.t.resources[k].name]))))
	var act := func(t: String, d: String, c: Dictionary, ok: bool, f: Callable): var b := Kit.button(t, func(): if Game.pay(c): Sfx.play("heavy"); f.call(); Game.save(); again()); b.disabled = not ok or not Game.can(c); D.add_child(Kit.card([Kit.row([b, Kit.col([Kit.wrap(d, 20, Kit.DIM), Kit.label(Game.cost_str(c), 20, Kit.GOLD if Game.can(c) else Color("b07a6a"))], 2)], 14)]))
	var q := func(c: Dictionary) -> Dictionary:
		var o := {}; for k in c: o[k] = maxi(1, int(ceil(c[k] * disc)))
		return o
	D.add_child(Kit.label("Smithy" + ("" if sm > 0 else "  (not built)"), 28, Kit.GOLD, true)); var mx: int = [0, 2, 3, 4][sm]; var luck := 0.25 * sm + 0.25 * TownSim.crew("smith")
	act.call("Forge a weapon", "For your class, up to %s." % Db.t.rarity[str(mx)].name, q.call({"iron": 12, "wood": 6, "gold": 20}), sm > 0, func(): var w: Array = Game.cls().weapons; var it := Game.make_weapon(w[randi() % 3], mini(Game.roll_rarity(luck, 1), mx), lv); Game.give(it); sel = it)
	act.call("Forge armor", "A random slot. Good smiths raise the odds.", q.call({"iron": 8, "cloth": 6, "gold": 15}), sm > 0, func(): var it := Game.make_armor(Game.SLOTS[1 + randi() % 7], mini(Game.roll_rarity(luck, 1), mx), lv, ""); Game.give(it); sel = it)
	for b in Db.t.bosses: var u: String = Db.t.bosses[b].unique; var sid: String = {"pale_wool": "pale", "mire_heart": "drowned", "cinder_antler": "cinder"}.get(u, "pale"); act.call("Forge %s" % Db.t.sets[sid].name, "An Epic piece of the %s set." % Db.t.sets[sid].name, q.call({u: 3, "iron": 10}), sm > 1, func(): var it := Game.make_armor(Game.SLOTS[1 + randi() % 7], 3, lv, sid); Game.give(it); sel = it)
	D.add_child(Kit.label("Workshop" + ("" if ws > 0 else "  (not built)"), 28, Kit.GOLD, true)); act.call("Brew medicine", "Three doses.", {"herbs": 4, "water": 3}, ws > 0, func(): Game.add("medicine", 3)); act.call("Purify marsh water", "Salt and charcoal. 20 water.", {"salt": 2, "wood": 5}, ws > 0, func(): Game.add("water", 20)); act.call("Salt the meat", "Bone broth and brine. 16 food.", {"salt": 2, "bone": 5}, ws > 0, func(): Game.add("food", 16)); act.call("Grind bonemeal", "Five seeds, well fed.", {"bone": 6, "food": 4}, ws > 0, func(): Game.add("seeds", 5))
	L.add_child(Kit.label("Upgrade and reroll", 28, Kit.GOLD, true)); var all: Array = Game.hero().equip.values() + Game.s.inv.filter(func(i): return i.rar >= 1)
	if sel is Dictionary and sel.has("traits"):
		var it: Dictionary = sel; L.add_child(Kit.card([Kit.rich(Game.item_text(it))], Color(Db.t.rarity[str(int(it.rar))].col))); var uc: Dictionary = q.call({"iron": 4 + 3 * int(it.up), "gold": 10 + 10 * int(it.up)}); var ub := Kit.button("Upgrade to +%d   (%s)" % [it.up + 1, Game.cost_str(uc)], func(): if Game.pay(uc): it.up += 1; Sfx.play("heavy"); Game.save(); again()); ub.disabled = sm < 1 or it.up >= 3 * sm or not Game.can(uc); L.add_child(ub)
		for t in it.traits.keys(): var c := {"salt": 3, "herbs": 3, "gold": 20}; var b := Kit.button("Reroll %s   (%s)" % [Db.t.traits[t].name, Game.cost_str(c)], func(): if Game.pay(c): it.traits.erase(t); var ks: Array = Db.t.traits.keys().filter(func(x): return x != t and not it.traits.has(x)); Game.add_trait(it.traits, ks[randi() % ks.size()], int(it.rar)); Sfx.play("holy"); Game.save(); again()); b.disabled = ws < 1 or not Game.can(c); L.add_child(b)
	for it in all: var b := Kit.button("%s%s   %s" % [it.name, " +%d" % it.up if it.up > 0 else "", it.slot], func(): sel = it; again(), 0, sel == it); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size.y = 48; b.add_theme_color_override("font_color", Color(Db.t.rarity[str(int(it.rar))].col)); L.add_child(b)
	two(L, D)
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
func _p_codex() -> void:
	var L := Kit.col([], 6); var D := Kit.col([], 12); var cats := {}; for k in Db.t.lore: var c: String = Db.t.lore[k].cat; if not cats.has(c): cats[c] = []
	for k in Db.t.lore: cats[Db.t.lore[k].cat].append(k)
	L.add_child(Kit.label("%d of %d fragments" % [Game.s.codex.size(), Db.t.lore.size()], 23, Kit.DIM))
	for c in cats: L.add_child(Kit.label(c, 26, Kit.GOLD, true)); for k in cats[c]: var has: bool = Game.s.codex.has(k); var b := Kit.button(Db.t.lore[k].name if has else "Not yet found", func(): sel = k; again(), 0, sel == k); b.disabled = not has; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size.y = 48; L.add_child(b)
	if sel is String and Db.t.lore.has(sel): var e: Dictionary = Db.t.lore[sel]; D.add_child(Kit.label(e.name, 38, Color("efe3c8"), true)); D.add_child(Kit.label("%s. Found on day %d." % [e.cat, Game.s.codex[sel]], 20, Kit.DIM)); D.add_child(Kit.wrap(e.text, 27))
	else: D.add_child(Kit.wrap("Relics in the forest, the dying words of its lords, and the secrets your own people keep. Every fragment is part of one question: why does every road return?", 25, Kit.DIM))
	two(L, D, 0.7, 1.3)
func _p_settings() -> void:
	var s: Dictionary = Game.s.settings; var A := Kit.col([], 10)
	var opt := func(n: String, k: String, d, o: Array):
		var r := Kit.row([], 8); var l := Kit.label(n, 25, Kit.TEXT, true); l.custom_minimum_size.x = 260; r.add_child(l); for x in o: r.add_child(Kit.button(x[0], func(): s[k] = x[1]; apply_settings(); Game.save(); again(), 130, is_equal_approx(float(s.get(k, d)), float(x[1]))))
		A.add_child(r)
	opt.call("Graphics", "gfx", 1, [["Low", 0], ["Medium", 1], ["High", 2]]); opt.call("Smooth frame rate", "auto", true, [["Automatic", true], ["Fixed", false]]); opt.call("Show frame rate", "fps", false, [["Off", false], ["On", true]]); opt.call("Vibration", "buzz", true, [["Off", false], ["On", true]]); opt.call("Music", "music", 0.7, [["Off", 0.0], ["Quiet", 0.35], ["Normal", 0.7], ["Loud", 1.0]]); opt.call("Sound", "sfx", 0.9, [["Off", 0.0], ["Quiet", 0.45], ["Normal", 0.9]]); opt.call("Screen shake", "shake", 1.0, [["Off", 0.0], ["Half", 0.5], ["Full", 1.0]]); opt.call("Button size", "btn", 1.0, [["Small", 0.88], ["Normal", 1.0], ["Large", 1.12]]); opt.call("Handedness", "left", false, [["Right", false], ["Left", true]])
	A.add_child(Kit.row([Kit.button("Performance report", func(): var tx := Perf.report(); popup([Kit.label("Performance report", 34, Kit.GOLD, true), Kit.wrap(tx, 21), Kit.button("Copy", func(): DisplayServer.clipboard_set(tx), 0, true)], 720), 340), Kit.label("How the last three runs ran on this phone. Nothing is sent anywhere.", 20, Kit.DIM)], 14))
	A.add_child(Kit.button("Erase save and start over", func(): popup([Kit.label("Erase everything?", 34, Color("ff6a5a"), true), Kit.wrap("Heroes, gear, town and Codex will be gone for good."), Kit.button("Erase it all", func(): Game.new_game(); Game.save(); sel = null; title())], 560, "Keep my save"), 340)); body.add_child(Kit.scroll(A))
