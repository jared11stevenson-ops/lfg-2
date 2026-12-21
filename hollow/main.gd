extends Node
## Scene flow + every menu/panel. UI is built in code to stay data-driven.

var ui: CanvasLayer
var hud: Hud
var panel: Control = null
var world: Node = null
var cur_sel = null
var sel_loc = ""
var inv_refs := {}
var title_root: Control
var autoplay = false
var story: Story = null

func _ready() -> void:
	add_to_group("main")
	process_mode = Node.PROCESS_MODE_ALWAYS
	ui = CanvasLayer.new(); ui.layer = 5
	add_child(ui)
	UiTheme.install()
	if TouchControls.wanted():
		Game.touch = true
		var tc = TouchControls.new(); tc.main = self; add_child(tc)
	story = Story.new(); story.main = self; add_child(story)
	var args = OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--tool="):
			var tl = load(a.substr(7)).new(); tl.main = self; add_child(tl); return
	if "--autotest" in args:
		autoplay = true
		Game.autotest = true
		var t = load("res://tools/autotest2.gd").new()
		t.main = self
		add_child(t)
		return
	PathsUi.attach(self)   # v1.0.3 paths: the choice card at level 12 (and for old saves above it)
	show_title()

# ------------------------------------------------------------------ flow
func _clear_world() -> void:
	Engine.time_scale = 1.0
	Sfx.stop_drone()
	if world: world.queue_free(); world = null
	if hud: hud.queue_free(); hud = null
	for n in ui.get_children():
		if n is SiegeHud: n.queue_free()
	Siege.current = null
	Game.player = null; Game.world = null
	get_tree().paused = false
	Game.paused_ui = false

func show_title() -> void:
	_clear_world(); _close_panel()
	if title_root: title_root.queue_free()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_free_backdrop()   # v1.0: the title is the campfire scene; the road backdrop stays for class select
	title_root = _screen_root()
	var camp = TitleCamp.new(); add_child(camp)
	title_root.tree_exiting.connect(func(): if is_instance_valid(camp): camp.queue_free())
	var m = UiTheme.safe_margins(get_viewport(), 60.0)
	# left-side shade so the logo and menu read over the scene
	var shade = TextureRect.new(); shade.set_anchors_preset(Control.PRESET_LEFT_WIDE); shade.offset_right = 1300
	var gt = GradientTexture2D.new(); var gr = Gradient.new()
	gr.set_color(0, Color(0, 0, 0, 0.82)); gr.set_color(1, Color(0, 0, 0, 0)); gt.gradient = gr; gt.width = 256; gt.height = 4
	shade.texture = gt; shade.stretch_mode = TextureRect.STRETCH_SCALE; shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_root.add_child(shade)
	var logo = Control.new(); logo.position = Vector2(m.l + 110, 150); logo.size = Vector2(1100, 360); logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.draw.connect(_draw_logo.bind(logo))
	title_root.add_child(logo)
	var v = VBoxContainer.new(); v.position = Vector2(m.l + 130, 560); v.custom_minimum_size = Vector2(620, 0)
	v.add_theme_constant_override("separation", 18)
	title_root.add_child(v)
	if Game.has_save():
		var cb = _menu_btn("Continue", _continue, true)
		v.add_child(cb)
		var line = _saved_chapter_line()
		if line != "":
			var cl = UiTheme.label(line, 22, Color(UiTheme.GOLD, 0.8)); cl.position = Vector2(0, 66); cl.size = Vector2(590, 30)
			cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cb.add_child(cl)
		var al = _saved_ascension_line()   # v0.95
		if al != "":
			var asl = UiTheme.label(al, 22, Color(1, 0.62, 0.5, 0.85)); asl.position = Vector2(0, 96 if line != "" else 66); asl.size = Vector2(590, 30)
			asl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; asl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cb.add_child(asl)
	v.add_child(_menu_btn("New Game", func(): Game.new_profile(); show_class_select(false), not Game.has_save()))
	v.add_child(_menu_btn("Settings", open_settings))
	v.add_child(_menu_btn("Quit", func(): get_tree().quit()))
	var foot = UiTheme.label("A cursed town. Every road returns.   ·   v" + str(ProjectSettings.get_setting("application/config/version", "1.0")), UiTheme.FS_SMALL, Color(UiTheme.BONE_DIM, 0.7))
	var vsz = get_viewport().get_visible_rect().size
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; foot.size = Vector2(900, 50)
	foot.position = Vector2(vsz.x - m.r - 960, vsz.y - m.b - 60)
	title_root.add_child(foot)
	_fade_in(title_root)

func _saved_chapter_line() -> String:
	if story == null: return ""
	var f = FileAccess.open(Game.SAVE_PATH, FileAccess.READ)
	if f == null: return ""
	var p = JSON.parse_string(f.get_as_text())
	return story.summary_for(p) if typeof(p) == TYPE_DICTIONARY and not p.get("char", {}).is_empty() else ""

## v0.95: "Ascension III · 3 curses · 12 feats" under Continue, read from the save.
func _saved_ascension_line() -> String:
	var f = FileAccess.open(Game.SAVE_PATH, FileAccess.READ)
	if f == null: return ""
	var p = JSON.parse_string(f.get_as_text())
	if typeof(p) != TYPE_DICTIONARY or typeof(p.get("endless")) != TYPE_DICTIONARY: return ""
	var parts: Array = []
	var rt = Endless.rank_text(p)
	if rt != "": parts.append(rt)
	var nc: int = p.endless.get("curses", []).size()
	if nc > 0: parts.append("%d curse%s" % [nc, "" if nc == 1 else "s"])
	var nf: int = p.endless.get("feats", {}).size()
	if nf > 0: parts.append("%d feat%s" % [nf, "" if nf == 1 else "s"])
	return "  ·  ".join(parts)

func _draw_logo(c: Control) -> void:
	var f = UiTheme.serif()
	var word = "ASHWICK"
	var size = 168
	var x = 0.0
	var spacing = 16.0
	var y = 190.0
	var t = Time.get_ticks_msec() * 0.001
	for ch in word:
		var w = f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		for gl in [[34, 0.10], [20, 0.18]]:
			c.draw_string_outline(f, Vector2(x, y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, gl[0], Color(0.55, 0.06, 0.03, gl[1]))
		c.draw_string_outline(f, Vector2(x, y + 6), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 10, Color(0, 0, 0, 0.9))
		c.draw_string(f, Vector2(x, y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0.93, 0.74, 0.4))
		# bright upper sheen
		c.draw_string(f, Vector2(x, y - 3), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(1, 0.92, 0.7, 0.18))
		x += w + spacing
	var lw = x - spacing
	var ly = y + 46
	c.draw_line(Vector2(0, ly), Vector2(lw * 0.5 - 40, ly), Color(UiTheme.GOLD, 0.65), 2.0, true)
	c.draw_line(Vector2(lw * 0.5 + 40, ly), Vector2(lw, ly), Color(UiTheme.GOLD, 0.65), 2.0, true)
	var dc = Vector2(lw * 0.5, ly)
	c.draw_colored_polygon(PackedVector2Array([dc + Vector2(0, -12), dc + Vector2(12, 0), dc + Vector2(0, 12), dc + Vector2(-12, 0)]), UiTheme.GOLD)
	var sub = "R O A D S   T H A T   R E T U R N"
	Widgets.text(c, Vector2(0, ly + 64), sub, 38, UiTheme.BONE, HORIZONTAL_ALIGNMENT_CENTER, lw, null, 6)
	Widgets.text(c, Vector2(0, ly + 118), "\"Every road leads out. Every road leads back.\"", 28, Color(UiTheme.BONE_DIM, 0.75 + 0.1 * sin(t)), HORIZONTAL_ALIGNMENT_CENTER, lw, null, 4)
	c.queue_redraw()

func _menu_btn(t: String, cb: Callable, primary: bool = false) -> Button:
	var b = Button.new(); b.text = t
	b.custom_minimum_size = Vector2(620, 104)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", UiTheme.serif())
	b.add_theme_font_size_override("font_size", 46)
	var n = UiTheme.pill_box(Color(0.05, 0.04, 0.04, 0.55 if not primary else 0.78), Color(UiTheme.GOLD_DIM, 0.5 if not primary else 0.95), 18, 48, 14)
	n.border_width_left = 6; n.border_color = Color(UiTheme.GOLD, 0.95) if primary else Color(UiTheme.GOLD_DIM, 0.6)
	var h = n.duplicate(); h.bg_color = Color(0.22, 0.13, 0.06, 0.85); h.border_color = UiTheme.GOLD; h.border_width_left = 12
	var pr = h.duplicate(); pr.bg_color = Color(0.4, 0.22, 0.08, 0.95)
	for st in ["normal", "focus"]: b.add_theme_stylebox_override(st, n)
	b.add_theme_stylebox_override("hover", h); b.add_theme_stylebox_override("pressed", pr); b.add_theme_stylebox_override("hover_pressed", pr)
	b.add_theme_color_override("font_color", Color(1, 0.88, 0.6) if primary else UiTheme.BONE)
	b.pressed.connect(func(): Sfx.play("click"); cb.call())
	return b

func _fade_from_black() -> void:
	var fb = ColorRect.new(); fb.color = Color(0, 0, 0, 1); fb.set_anchors_preset(Control.PRESET_FULL_RECT)
	fb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(fb)
	var tw = fb.create_tween()
	tw.tween_interval(0.08); tw.tween_property(fb, "color:a", 0.0, 0.7); tw.tween_callback(fb.queue_free)

func _screen_root() -> Control:
	var c = Control.new(); c.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(c); return c

func _fade_in(c: CanvasItem) -> void:
	c.modulate.a = 0.0
	c.create_tween().tween_property(c, "modulate:a", 1.0, 0.45)

var backdrop: Node3D = null
var _sel_class := ""

func _ensure_backdrop() -> Node3D:
	if backdrop == null or not is_instance_valid(backdrop):
		backdrop = TitleBackdrop.new(); add_child(backdrop)
	return backdrop

func _free_backdrop() -> void:
	if backdrop and is_instance_valid(backdrop): backdrop.queue_free()
	backdrop = null

func _full_panel() -> Control:
	var c = ColorRect.new(); c.color = Color(0.02, 0.02, 0.03, 0.97); c.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(c); return c

func show_class_select(keep_profile: bool) -> void:
	if not keep_profile and Game.profile.is_empty(): Game.new_profile()
	if title_root: title_root.queue_free()
	_clear_world()
	var bd = _ensure_backdrop()
	bd.set_mode("class")
	if _sel_class == "" or not Data.classes.has(_sel_class): _sel_class = Data.class_order[0]
	bd.show_class(_sel_class)
	title_root = _screen_root()
	var vs = get_viewport().get_visible_rect().size
	var m = UiTheme.safe_margins(get_viewport(), 60.0)
	var shade = TextureRect.new(); shade.set_anchors_preset(Control.PRESET_LEFT_WIDE); shade.offset_right = 1500
	var gt = GradientTexture2D.new(); var gr = Gradient.new()
	gr.set_color(0, Color(0, 0, 0, 0.8)); gr.set_color(1, Color(0, 0, 0, 0)); gt.gradient = gr; gt.width = 256; gt.height = 4
	shade.texture = gt; shade.stretch_mode = TextureRect.STRETCH_SCALE; shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_root.add_child(shade)
	var back = Button.new(); back.text = "‹  Back"; back.position = Vector2(m.l, m.t); back.custom_minimum_size = Vector2(200, 84)
	back.pressed.connect(func(): Sfx.play("click"); show_title())
	title_root.add_child(back)
	var head = UiTheme.title_label("Choose Your Calling", 56, UiTheme.GOLD)
	head.position = Vector2(m.l + 240, m.t + 4)
	title_root.add_child(head)
	var sub = UiTheme.label("Classes only decide where you begin on the Tree.", UiTheme.FS_SMALL, UiTheme.BONE_DIM)
	sub.position = Vector2(m.l + 244, m.t + 76)
	title_root.add_child(sub)
	# detail card (right)
	var card = PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.panel_box(Color(0.045, 0.035, 0.04, 0.86), Color(UiTheme.GOLD_DIM, 0.7), 24, 2, 40, 20))
	card.position = Vector2(m.l, m.t + 130); card.size = Vector2(1000, vs.y - m.t - m.b - 130 - 210)
	card.custom_minimum_size = card.size
	title_root.add_child(card)
	var det = VBoxContainer.new(); det.add_theme_constant_override("separation", 12); card.add_child(det)
	# class tabs (bottom)
	var tabs = HBoxContainer.new(); tabs.add_theme_constant_override("separation", 14)
	tabs.position = Vector2(m.l, vs.y - m.b - 176)
	title_root.add_child(tabs)
	var hc = CheckBox.new(); hc.text = "Hardcore"
	hc.tooltip_text = "Death erases the character; the refuge endures."
	var begin = Button.new(); begin.text = "BEGIN"
	begin.add_theme_font_override("font", UiTheme.serif()); begin.add_theme_font_size_override("font_size", 50)
	var bsb = UiTheme.pill_box(Color(0.42, 0.22, 0.07, 0.95), Color(1, 0.8, 0.45), 24, 40, 18)
	begin.add_theme_stylebox_override("normal", bsb)
	var bsh = bsb.duplicate(); bsh.bg_color = Color(0.55, 0.3, 0.1); begin.add_theme_stylebox_override("hover", bsh); begin.add_theme_stylebox_override("pressed", bsh)
	begin.add_theme_color_override("font_color", Color(1, 0.93, 0.75))
	begin.custom_minimum_size = Vector2(420, 120)
	var brow = HBoxContainer.new(); brow.add_theme_constant_override("separation", 30)
	brow.add_child(hc); brow.add_child(begin)
	brow.position = Vector2(vs.x - m.r - 720, vs.y - m.b - 160)
	title_root.add_child(brow)
	begin.pressed.connect(func():
		Sfx.play("click")
		var c = Data.classes[_sel_class]
		Game.new_character(_sel_class, "%s of Ashwick" % c.title, hc.button_pressed)
		Game.save_game()
		go_refuge(true))
	var refresh = func(): pass
	var tab_btns = []
	for cid in Data.class_order:
		var c = Data.classes[cid]
		var tb = Button.new(); tb.custom_minimum_size = Vector2(160, 168); tb.toggle_mode = true
		tb.tooltip_text = c.name
		tb.add_theme_stylebox_override("normal", UiTheme.card_box(Color.html(c.color), false))
		tb.add_theme_stylebox_override("hover", UiTheme.card_box(Color.html(c.color), true))
		tb.add_theme_stylebox_override("pressed", UiTheme.card_box(Color.html(c.color), true))
		tb.add_theme_stylebox_override("hover_pressed", UiTheme.card_box(Color.html(c.color), true))
		tb.draw.connect(func():
			var col = Color.html(c.color)
			var cc = Vector2(80, 66)
			Widgets.disc(tb, cc, 44, Color(0.05, 0.04, 0.04, 0.9), col if tb.button_pressed else col.darkened(0.35), 4.0)
			Widgets.text_c(tb, cc, str(c.title).substr(0, 1), 46, col.lightened(0.3) if tb.button_pressed else col, UiTheme.serif(), 4)
			Widgets.text_c(tb, Vector2(80, 140), str(c.title), 24, UiTheme.BONE if tb.button_pressed else UiTheme.BONE_DIM, null, 3))
		tabs.add_child(tb); tab_btns.append([cid, tb])
	var fill_details = func():
		for ch in det.get_children(): ch.queue_free()
		var c = Data.classes[_sel_class]
		var col = Color.html(c.color)
		det.add_child(UiTheme.title_label(c.name, 64, col.lightened(0.15)))
		det.add_child(UiTheme.label(c.title, UiTheme.FS_H2, UiTheme.BONE_DIM))
		var d = UiTheme.label(c.desc, UiTheme.FS_BODY, UiTheme.BONE); d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; d.custom_minimum_size = Vector2(900, 0); det.add_child(d)
		var vl = UiTheme.label(c.verse, UiTheme.FS_SMALL, Color(UiTheme.GOLD, 0.8)); vl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; vl.custom_minimum_size = Vector2(900, 0); det.add_child(vl)
		det.add_child(_sep())
		var st: Dictionary = c.get("stats", {})
		for k in ["might", "grace", "faith"]:
			det.add_child(_stat_bar(k.capitalize(), float(st.get(k, 10)), 30.0, {"might": UiTheme.BLOOD.lightened(0.2), "grace": UiTheme.TEAL, "faith": UiTheme.GOLD}[k]))
		det.add_child(UiTheme.label("Starting skills", UiTheme.FS_SMALL, UiTheme.BONE_DIM))
		var sr = HBoxContainer.new(); sr.add_theme_constant_override("separation", 26); det.add_child(sr)
		for sid in c.skills:
			var sk = Data.skills[sid]
			var chip = HBoxContainer.new(); chip.add_theme_constant_override("separation", 10)
			chip.add_child(_icon_ctl(Icons.for_skill(sk), Color.html(sk.get("color", "#e0b060")), 64))
			var nl = UiTheme.label(sk.name, UiTheme.FS_SMALL, UiTheme.BONE); nl.custom_minimum_size = Vector2(200, 0); nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			chip.add_child(nl)
			sr.add_child(chip)
		for pr in tab_btns: pr[1].set_pressed_no_signal(pr[0] == _sel_class); pr[1].queue_redraw()
	for pr in tab_btns:
		pr[1].pressed.connect(func():
			Sfx.play("click"); _sel_class = pr[0]; bd.show_class(_sel_class); fill_details.call())
	fill_details.call()
	_fade_in(title_root)

func _sep() -> Control:
	var c = Control.new(); c.custom_minimum_size = Vector2(0, 14)
	c.draw.connect(func(): c.draw_line(Vector2(0, 7), Vector2(c.size.x, 7), Color(UiTheme.GOLD_DIM, 0.5), 2.0))
	return c

func _stat_bar(name: String, v: float, mx: float, col: Color) -> Control:
	var c = Control.new(); c.custom_minimum_size = Vector2(880, 40)
	c.draw.connect(func():
		Widgets.text(c, Vector2(0, 30), name, UiTheme.FS_SMALL, UiTheme.BONE_DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, null, 0)
		var r = Rect2(170, 12, 600, 18)
		c.draw_rect(r, Color(0, 0, 0, 0.6))
		c.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v / mx, 0, 1), r.size.y)), col)
		c.draw_rect(r, Color(UiTheme.GOLD_DIM, 0.6), false, 1.5)
		Widgets.text(c, Vector2(790, 30), str(int(v)), UiTheme.FS_SMALL, UiTheme.BONE, HORIZONTAL_ALIGNMENT_LEFT, -1, null, 0))
	return c

func _icon_ctl(icon: String, col: Color, sz: float) -> Control:
	var c = Control.new(); c.custom_minimum_size = Vector2(sz, sz)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		Widgets.disc(c, Vector2(sz, sz) * 0.5, sz * 0.44, Color(0.06, 0.05, 0.05, 0.95), Color(col, 0.8), 3.0)
		Icons.draw(c, icon, Vector2(sz, sz) * 0.5, sz * 0.24, col.lightened(0.25)))
	return c

func go_refuge(first: bool = false, from_town: bool = false) -> void:
	_clear_world(); _close_panel(); _free_backdrop()
	if title_root: title_root.queue_free(); title_root = null
	var r = Refuge.new()
	add_child(r)
	world = r
	r.build()
	# v0.7: back through the east gate from Ashwick proper
	if from_town and Game.player and r.has_method("town_gate_point"):
		Game.player.global_position = r.town_gate_point()
	hud = Hud.new(); ui.add_child(hud)
	_fade_from_black()
	if story: story.on_refuge()
	Game.save_game()
	# v0.5: every third road from chapter III the bell rings and the night comes to the refuge
	if Siege.due():
		var sg = Siege.begin(r, self)
		if sg:   # v0.7: siege quests (ward conditions are read as the night unfolds)
			sg.phase_changed.connect(func(_ph): Quests.on_siege_phase(sg))
			sg.ended.connect(func(won): Quests.on_siege_end(won, sg))
		return
	Wayside.at_refuge(self)   # v1.0.2 depth: someone met by the wayside comes to the refuge
	# v0.9: two survivors talk at the fire about whoever walked the last road with you
	if not first and not from_town and not Kindred.run.is_empty() and not Kindred.run.get("fire_done", false):
		Kindred.run["fire_done"] = true
		var fl: Array = Kindred.fire_scene(Kindred.companion_id())
		if not fl.is_empty():
			get_tree().create_timer(1.2).timeout.connect(func(): if is_instance_valid(world) and world is Refuge and panel == null: _say(fl))
	# v0.7: day follows the roads (visual only): morning after a short road, evening after a long one
	var last_s = float(Quests.st().get("last_road_s", 0.0))
	if last_s > 0.0 and "atmos" in r and r.atmos: r.atmos.set_tod(0.26, last_s < 540.0)
	if first and not Game.profile.intro_seen:
		Game.profile.intro_seen = true
		if story and story.play_intro(): return
		show_text("Ashwick", "You do not remember arriving.\n\nThe road out of town ends where it began. The woods are never the same woods twice, and whatever lives in them is not content to stay there.\n\nEleven candles burn in the lodge window. Walk to the milepost, pick a road, and come back alive. Bring back whoever you can.\n\n" + ("[color=#c9a45a]Left thumb[/color] moves · [color=#c9a45a]right thumb[/color] drags the camera · tap skills, DODGE and USE · the top-right icons open your bag, skills, tree and codex." if Game.touch else "[color=#c9a45a]Controls[/color]  WASD move · Space dodge · LMB/RMB/Q/E/R skills · 1/2 flasks · F interact · I bag · K skills · P passive tree · J codex"))

# ------------------------------------------------------------------ v0.7 Ashwick proper (the town district)
const TOWN_SCRIPT := "res://world/town.gd"

func go_town() -> void:
	if Siege.current != null and is_instance_valid(Siege.current) and Siege.current.busy():
		Game.msg("The east gate is barred until dawn.", Color(1, 0.7, 0.5)); return
	if not ResourceLoader.exists(TOWN_SCRIPT):
		Game.msg("The east gate will not open. Not yet.", Color(1, 0.7, 0.5)); return
	_clear_world(); _close_panel(); _free_backdrop()
	if title_root: title_root.queue_free(); title_root = null
	var t = load(TOWN_SCRIPT).new()
	add_child(t)
	world = t
	t.build()
	if Game.world == null: Game.world = t
	hud = Hud.new(); ui.add_child(hud)
	_fade_from_black()
	Quests.on_town_visit()
	Game.save_game()

func leave_town() -> void:
	go_refuge(false, true)

func in_town() -> bool:
	return world != null and is_instance_valid(world) and world.get_script() != null and str(world.get_script().resource_path) == TOWN_SCRIPT

## Town.on_interact and Refuge.on_interact route these kinds here.
func on_town_interact(it) -> void:
	match str(it.kind):
		"townsfolk": talk_townsfolk(str(it.data.get("id", "")))
		"landmark": read_landmark(str(it.data.get("id", "")))
		"town_gate", "gate", "exit":
			if in_town(): leave_town()
			else: go_town()
		"board": open_board()

## Plays lines through the story dialogue (portraits, tap to continue); silent tools skip straight to `then`.
func _say(lines: Array, then: Callable = Callable()) -> void:
	if story == null or story.silent() or lines.is_empty():
		if then.is_valid(): then.call()
		return
	story.dialogue.play(lines, then)

## One townsfolk conversation: first meeting, an errand delivered, a turn-in, an offer, or a few idle words.
func talk_townsfolk(npc: String) -> void:
	if not Quests.folk().has(npc) or (story and story.dialogue.active()): return
	var s = Quests.st()
	if not npc in s.met:
		s.met.append(npc)
		_say(Quests.intro_lines(npc), talk_townsfolk.bind(npc))
		return
	var errand: Array = Quests.errand_at(npc)
	if not errand.is_empty():
		Game.save_game()
		_say(errand)
		return
	var rd: Dictionary = Quests.ready_for(npc)
	if not rd.is_empty():
		_say(rd.get("done", []), func():
			var got = Quests.turn_in(rd.id)
			if not got.is_empty(): QuestLog.reward(self, got))
		return
	var off: Dictionary = Quests.offer_for(npc)
	if not off.is_empty():
		_say(off.get("offer", []), func(): QuestLog.offer(self, off))
		return
	var lines: Array = [{"who": npc, "text": Quests.idle_line(npc)}]
	var nx: Dictionary = Quests.next_for(npc)
	if not nx.is_empty() and Quests.is_active(nx.id):
		lines.append({"who": "ledger", "text": "%s · %s" % [nx.title, Quests.progress_text(nx)]})
	elif not nx.is_empty():
		match Quests.blocked(nx):
			"tier": lines.append({"who": npc, "text": "Not yet. Walk the deeper roads first. Then ask me again."})
			"chapter": lines.append({"who": npc, "text": "Not yet. When the dark has come to your fence, come back."})
	_say(lines)

func read_landmark(id: String) -> void:
	var lm: Dictionary = Quests.landmark(id)
	if lm.is_empty(): return
	Quests.read_landmark(id)
	var body = "[i]%s[/i]" % Quests.landmark_text(id)
	if id == "gate":
		confirm(str(lm.title), Quests.landmark_text(id) + "\n\nReturn to the refuge?", leave_town)
		return
	Sfx.play("paper", -4)
	show_text(str(lm.title), body)

func open_quests(tab: String = "active") -> void:
	QuestLog.open(self, tab)

func open_board() -> void:
	QuestLog.open_board(self)

func go_run(road: Dictionary) -> void:
	_close_panel(); _clear_world(); _free_backdrop()
	if title_root: title_root.queue_free(); title_root = null
	# build each creature type once now (merge + LOD) so the first spawn doesn't hitch
	var b: Dictionary = Data.biomes.get(road.get("biome", ""), {})
	var ids: Array = b.get("creatures", {}).keys()
	ids.append_array(b.get("bosses", []))
	Models.prewarm(ids)
	var d = Dungeon.new()
	add_child(d)
	world = d
	d.done_cb = _on_run_done
	d.build(road)
	if story: story.on_run_start(road)
	hud = Hud.new(); ui.add_child(hud)
	_fade_from_black()

func _on_run_done(summary: Dictionary) -> void:
	Siege.on_road_done(summary)
	if story: story.on_run_done(summary)
	_clear_world()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var ok: bool = summary.ok
	var hc: bool = summary.get("hardcore", false)
	var p = _screen_root(); title_root = p
	# backdrop: deep vignette tinted gold (returned) or blood (died)
	var bg = ColorRect.new(); bg.set_anchors_preset(Control.PRESET_FULL_RECT); p.add_child(bg)
	var sh = Shader.new()
	sh.code = "shader_type canvas_item; uniform vec4 tint : source_color; void fragment(){ vec2 q=(SCREEN_UV-0.5)*vec2(1.6,1.1); float d=length(q); vec3 c=mix(tint.rgb*0.55, vec3(0.012,0.01,0.015), smoothstep(0.0,0.75,d)); COLOR=vec4(c,1.0);}"
	var sm = ShaderMaterial.new(); sm.shader = sh
	sm.set_shader_parameter("tint", Color(0.45, 0.33, 0.12) if ok else Color(0.45, 0.03, 0.04))
	bg.material = sm
	var vs = get_viewport().get_visible_rect().size
	var v = VBoxContainer.new(); v.custom_minimum_size = Vector2(1500, 0); v.position = Vector2((vs.x - 1500) * 0.5, vs.y * 0.18)
	v.add_theme_constant_override("separation", 22)
	p.add_child(v)
	var head = "YOU RETURNED" if ok else ("STRUCK FROM THE COUNT" if hc else "YOU DIED")
	var hl = UiTheme.title_label(head, 120, Color(0.95, 0.82, 0.5) if ok else Color(0.85, 0.12, 0.1))
	hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hl)
	v.add_child(_sep())
	if ok:
		var row = HBoxContainer.new(); row.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_theme_constant_override("separation", 40); v.add_child(row)
		for st in [["skull", "Kills", str(summary.kills)], ["coin", "Silver", "+%d" % summary.silver], ["bag", "Items", str(summary.items)]]:
			var card = PanelContainer.new(); card.custom_minimum_size = Vector2(320, 170)
			card.add_theme_stylebox_override("panel", UiTheme.card_box(UiTheme.GOLD_DIM, false))
			var cv = VBoxContainer.new(); cv.alignment = BoxContainer.ALIGNMENT_CENTER; card.add_child(cv)
			var ic = _icon_ctl(st[0], UiTheme.GOLD, 70); ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; cv.add_child(ic)
			var vl = UiTheme.title_label(st[2], 48, UiTheme.BONE); vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; cv.add_child(vl)
			var nl = UiTheme.label(st[1], UiTheme.FS_SMALL, UiTheme.BONE_DIM); nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; cv.add_child(nl)
			row.add_child(card)
		var kl = KindredUi.summary_line(Kindred.run)   # v0.9 companion bond line
		if kl != "":
			var kll = UiTheme.label(kl, UiTheme.FS_BODY, Kindred.color(Kindred.companion_id()).lerp(UiTheme.BONE, 0.45)); kll.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			kll.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; kll.custom_minimum_size = Vector2(1500, 0); v.add_child(kll)
		var ms = ", ".join(summary.mats.keys().map(func(k): return "%d %s" % [summary.mats[k], Data.items.materials[k].name]))
		var ml = UiTheme.label("Materials: " + (ms if ms != "" else "none"), UiTheme.FS_BODY, UiTheme.BONE_DIM); ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; ml.custom_minimum_size = Vector2(1500, 0); v.add_child(ml)
		if summary.has("weekly"):   # v0.95 the Tallied Road
			var wl = UiTheme.title_label("Tallied: %d%s" % [summary.weekly, "  —  a new best for %s" % summary.get("week", "") if summary.get("best", false) else ""], 46, Color(1, 0.62, 0.5))
			wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(wl)
		if Game.profile.ended and Game.profile.cycle > 0 and Game.profile.bosses.get("tally_keeper", 0) > 0:
			var el = UiTheme.label("The Keeper is silenced. The road leads home. A candle that was not lit before burns in the lodge window.\nThe roads return again — harder now (Cycle %d)." % Game.profile.cycle, UiTheme.FS_BODY, Color(1, 0.85, 0.5))
			el.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; el.custom_minimum_size = Vector2(1500, 0); v.add_child(el)
	else:
		var txt = "Your character is lost. The refuge remembers." if hc else "Something carried you back to the lodge.\nYou lost %d unsecured items and %d silver." % [summary.lost_items, summary.lost_silver]
		var dl = UiTheme.label(txt, UiTheme.FS_H2, UiTheme.BONE); dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; dl.custom_minimum_size = Vector2(1500, 0); v.add_child(dl)
		var kl2 = KindredUi.summary_line(Kindred.run)   # v0.9
		if kl2 != "":
			var kl2l = UiTheme.label(kl2, UiTheme.FS_BODY, UiTheme.BONE_DIM); kl2l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			kl2l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; kl2l.custom_minimum_size = Vector2(1500, 0); v.add_child(kl2l)
	if not ok and summary.has("weekly"):
		var wl2 = UiTheme.title_label("Tallied: %d" % summary.weekly, 40, Color(0.85, 0.4, 0.35)); wl2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(wl2)
	var fts: Array = summary.get("feats", [])   # v0.95 feats earned on this road
	if not fts.is_empty():
		var fl = UiTheme.label("Feats earned: " + ", ".join(fts.map(func(x): return str(Endless.feat(x).get("name", x)))), UiTheme.FS_BODY, UiTheme.GOLD)
		fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; fl.custom_minimum_size = Vector2(1500, 0); v.add_child(fl)
		Endless.toasts = Endless.toasts.filter(func(x): return not (x in fts))   # already shown here; no second toast at the refuge
	var sp = Control.new(); sp.custom_minimum_size = Vector2(0, 30); v.add_child(sp)
	var bt = _menu_btn("Return to the Refuge" if not hc else "Choose a new calling", func():
		title_root.queue_free(); title_root = null
		if Game.profile.char.is_empty(): show_class_select(true)
		else: go_refuge(), true)
	bt.alignment = HORIZONTAL_ALIGNMENT_CENTER
	bt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; bt.custom_minimum_size = Vector2(700, 110)
	v.add_child(bt)
	_fade_in(p)
	hl.pivot_offset = Vector2(750, 70); hl.scale = Vector2(1.15, 1.15)
	hl.create_tween().tween_property(hl, "scale", Vector2.ONE, 0.9).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)

# ------------------------------------------------------------------ small UI helpers
## Panel code below was written in 1280x720 units; _lbl/_v scale it to the 2340x1080 phone canvas.
func _lbl(t: String, size: int, c: Color, center: bool = false) -> Label:
	var l = Label.new(); l.text = t; l.add_theme_font_size_override("font_size", UiTheme.fs(size))
	l.add_theme_color_override("font_color", c)
	if size >= 20:
		l.add_theme_font_override("font", UiTheme.serif())
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9)); l.add_theme_constant_override("outline_size", 10)
	if center: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if t.length() > 50:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size = Vector2(1000, 0)
	return l

## v0.95: a silver price as the Ledger of Debts has it.
func _sv(n: int) -> int:
	return int(Endless.price({"silver": n}).silver)

func _v(x: float, y: float) -> Vector2:
	return Vector2(x * UiTheme.SIZE_K, y * 1.4)

func _btn(t: String, cb: Callable) -> Button:
	var b = Button.new(); b.text = t; b.pressed.connect(func(): Sfx.play("click"); cb.call())
	return b

var panel_title: Label

func _open_panel(title: String, sz: Vector2) -> VBoxContainer:
	_close_panel()
	Game.paused_ui = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var vs = get_viewport().get_visible_rect().size
	var m = UiTheme.safe_margins(get_viewport(), 50.0)
	var want = Vector2(minf(sz.x * UiTheme.SIZE_K, vs.x - m.l - m.r), minf(sz.y * 1.4, vs.y - m.t - m.b))
	var dim = ColorRect.new(); dim.color = Color(0, 0, 0, 0.55); dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	var pc = PanelContainer.new()
	pc.custom_minimum_size = want
	pc.add_theme_stylebox_override("panel", UiTheme.panel_box(Color(0.05, 0.04, 0.05, 0.96), Color(UiTheme.GOLD_DIM, 0.9), 26, 2, 30, 30))
	dim.add_child(pc)
	pc.position = (vs - want) * 0.5
	pc.resized.connect(func(): pc.position = ((vs - pc.size) * 0.5).max(Vector2(m.l, m.t)))
	var v = VBoxContainer.new(); pc.add_child(v)
	v.add_theme_constant_override("separation", 14)
	var top = HBoxContainer.new(); v.add_child(top)
	var tl = UiTheme.title_label(title, 50, UiTheme.GOLD); tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(tl)
	panel_title = tl
	var close = Button.new(); close.custom_minimum_size = Vector2(88, 88); close.tooltip_text = "Close (Esc)"
	close.draw.connect(func(): Icons.draw(close, "close", close.size * 0.5, 22, UiTheme.BONE))
	close.pressed.connect(func(): Sfx.play("click"); _close_panel())
	top.add_child(close)
	v.add_child(_sep())
	ui.add_child(dim)
	panel = dim
	dim.modulate.a = 0.0
	dim.create_tween().tween_property(dim, "modulate:a", 1.0, 0.12)
	return v

func _close_panel() -> void:
	if panel and is_instance_valid(panel): panel.queue_free()
	panel = null
	if Game.paused_ui:
		Game.paused_ui = false
		get_tree().paused = false
		if Game.player and is_instance_valid(Game.player): Game.player.capture_mouse(true)
		if Game.player: Game.player.recalc()
	cur_sel = null

func show_text(t: String, body: String) -> void:
	if story and story.intercept_text(t): return
	var v = _open_panel(t, Vector2(760, 560))
	var r = RichTextLabel.new(); r.bbcode_enabled = true; r.text = body; r.fit_content = false; r.custom_minimum_size = Vector2(1240, 500); r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r.add_theme_font_size_override("normal_font_size", 32)
	v.add_child(r)
	var ok = _btn("Continue", _close_panel); ok.size_flags_horizontal = Control.SIZE_SHRINK_END; ok.custom_minimum_size = Vector2(320, 90)
	v.add_child(ok)

func confirm(t: String, body: String, yes: Callable) -> void:
	var v = _open_panel(t, Vector2(520, 240))
	var l = _lbl(body, 17, Color.WHITE); l.autowrap_mode = TextServer.AUTOWRAP_WORD; l.custom_minimum_size = _v(480, 100); v.add_child(l)
	var h = HBoxContainer.new(); v.add_child(h)
	h.add_child(_btn("Accept", func(): _close_panel(); yes.call()))
	h.add_child(_btn("Refuse", _close_panel))

# ------------------------------------------------------------------ input
func _unhandled_input(e: InputEvent) -> void:
	if autoplay or Game.player == null or not is_instance_valid(Game.player): return
	if e.is_action_pressed("pause"):
		if panel: _close_panel()
		else: _pause_menu()
		get_viewport().set_input_as_handled(); return
	# v0.7: tapping the goal card opens the Quest Log
	if not panel and hud and is_instance_valid(hud) and hud.goal_rect.size.x > 0.0:
		var tp = null
		if e is InputEventScreenTouch and e.pressed: tp = e.position
		elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE: tp = e.position
		if tp != null and hud.goal_rect.has_point(hud.get_global_transform_with_canvas().affine_inverse() * tp):
			open_quests(); get_viewport().set_input_as_handled(); return
	if panel and not e.is_action_pressed("inventory") and not e.is_action_pressed("skills") and not e.is_action_pressed("tree") and not e.is_action_pressed("codex") and not e.is_action_pressed("quests"): return
	for pr in [["inventory", open_inventory], ["skills", open_skills], ["tree", open_tree], ["codex", open_codex], ["quests", open_quests]]:
		if e.is_action_pressed(pr[0]):
			if panel: _close_panel()
			else: pr[1].call()
			return

# 1.0 playtest: Android back gesture and app switching. Back never quits the game: it closes the open panel,
# or opens the pause menu during play. Leaving the app saves and pauses the road.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if panel: _close_panel()
		elif not autoplay and Game.player != null and is_instance_valid(Game.player): _pause_menu()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if not Game.profile.is_empty() and not Game.autotest: Game.save_game()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if not autoplay and not panel and Game.player != null and is_instance_valid(Game.player) and Game.world is Dungeon: _pause_menu()

func _pause_menu() -> void:
	var v = _open_panel("Paused", Vector2(480, 300))
	v.add_child(_menu_btn("Resume", _close_panel, true))
	v.add_child(_menu_btn("Quest Log", open_quests))   # v0.7
	v.add_child(_menu_btn("Save", func(): Game.save_game(); Game.msg("Saved.")))
	v.add_child(_menu_btn("Settings", open_settings))
	if Game.world is Dungeon:
		var ab = _menu_btn("Abandon the road", func(): _close_panel(); Game.player.hp = 0; Game.player._die(null))
		ab.add_theme_color_override("font_color", Color(1, 0.55, 0.5)); ab.tooltip_text = "You lose unsecured run loot."
		v.add_child(ab)
	v.add_child(_menu_btn("Save and quit to title", func(): Game.save_game(); show_title()))

# ------------------------------------------------------------------ settings
## v1.0: Performance presets (Battery / Balanced / Quality + FPS counter) and Sound on the left, Accessibility on the
## right (text size, colour-safe warnings, vibration, reduced motion, attack button, subtitle plates), credits replay.
## Every control is at least 88 px tall for thumbs; the body scrolls when large text makes it taller than the screen.
func open_settings() -> void:
	var v = _open_panel("Settings", Vector2(1240, 680))
	var sc = _scroll(); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size = Vector2(0, minf(820.0, get_viewport().get_visible_rect().size.y - 330.0))
	v.add_child(sc)
	var cols = HBoxContainer.new(); cols.add_theme_constant_override("separation", 56); cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(cols)
	var left = VBoxContainer.new(); left.size_flags_horizontal = Control.SIZE_EXPAND_FILL; left.add_theme_constant_override("separation", 16)
	var right = VBoxContainer.new(); right.size_flags_horizontal = Control.SIZE_EXPAND_FILL; right.add_theme_constant_override("separation", 12)
	cols.add_child(left); cols.add_child(right)
	# --- performance
	left.add_child(UiTheme.title_label("Performance", 38, UiTheme.BONE))
	var row = HBoxContainer.new(); row.add_theme_constant_override("separation", 14); left.add_child(row)
	var btns: Array = []
	var note = UiTheme.label("", 24, UiTheme.BONE_DIM); note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(560, 0)
	var notes = ["30 fps, lighter scenery: cooler phone, longest battery.", "60 fps, medium detail: the way the game is meant to run.", "60 fps, full detail and resolution: the best look, the most heat."]
	for i in 3:
		var pr: Dictionary = Game.PRESETS[i]
		var b = Button.new(); b.text = "%s\n%d fps" % [pr.name, pr.fps]; b.toggle_mode = true; b.name = "preset_%d" % i
		b.custom_minimum_size = Vector2(0, 112); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 32)
		b.button_pressed = int(Game.settings.preset) == i and int(Game.settings.quality) == int(pr.quality)
		btns.append(b); row.add_child(b)
		b.pressed.connect(func():
			Sfx.play("click")
			Game.set_preset(i)
			note.text = notes[i] + " Scenery detail changes the next time you enter an area."
			for k in btns.size(): btns[k].button_pressed = k == i)
	note.text = notes[clampi(int(Game.settings.preset), 0, 2)]
	left.add_child(note)
	left.add_child(_opt_row("FPS counter", "Frame rate at the bottom of the screen.", "fps_counter"))
	left.add_child(_sep())
	# --- sound
	left.add_child(UiTheme.title_label("Sound", 38, UiTheme.BONE))
	var snd = VBoxContainer.new(); snd.add_theme_constant_override("separation", 0); left.add_child(snd)
	for pr in [["Master", "Master"], ["Music", "Music"], ["Effects", "SFX"], ["Ambience", "Ambience"]]:
		var h = HBoxContainer.new(); h.add_theme_constant_override("separation", 24); snd.add_child(h)
		var l = Label.new(); l.text = pr[0]; l.custom_minimum_size = Vector2(210, 0); l.add_theme_font_size_override("font_size", 32); h.add_child(l)
		var sl = HSlider.new(); sl.min_value = 0.0; sl.max_value = 1.0; sl.step = 0.05; sl.name = "vol_" + pr[1]
		sl.value = Sfx.get_volume(pr[1]); sl.custom_minimum_size = Vector2(380, 84); sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bus: String = pr[1]
		sl.value_changed.connect(func(x): Sfx.set_volume(bus, x))
		h.add_child(sl)
	# --- accessibility
	right.add_child(UiTheme.title_label("Accessibility", 38, UiTheme.BONE))
	var th = HBoxContainer.new(); th.add_theme_constant_override("separation", 14); right.add_child(th)
	var tl = VBoxContainer.new(); tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tl.add_theme_constant_override("separation", 0); th.add_child(tl)
	tl.add_child(UiTheme.label("Text size", 32, UiTheme.BONE))
	tl.add_child(UiTheme.label("Menus and the HUD grow with it.", 22, UiTheme.BONE_DIM))
	var tbs: Array = []
	for i in Game.TEXT_SCALES.size():
		var ts: float = Game.TEXT_SCALES[i]
		var b = Button.new(); b.text = "%d%%" % int(round(ts * 100.0)); b.toggle_mode = true; b.name = "text_%d" % i
		b.custom_minimum_size = Vector2(150, 92); b.add_theme_font_size_override("font_size", int(26 + 6 * i))
		b.button_pressed = is_equal_approx(float(Game.settings.text_scale), ts)
		tbs.append(b); th.add_child(b)
		b.pressed.connect(func():
			Sfx.play("click")
			for k in tbs.size(): tbs[k].button_pressed = k == i
			if is_equal_approx(float(Game.settings.text_scale), ts): return
			Game.set_setting("text_scale", ts)
			open_settings.call_deferred())   # the canvas changed size: lay the panel out again
	right.add_child(_opt_row("Colour-safe warnings", "Danger zones turn blue and orange, striped with a bright rim.", "colour_safe"))
	right.add_child(_opt_row("Vibration", "Buzz when you are hit, on critical hits and boss phases.", "haptics"))
	right.add_child(_opt_row("Reduced motion", "No camera shake, softer flashes, no pulsing screen edges.", "reduced_motion"))
	right.add_child(_opt_row("Attack button", "Hold to keep attacking, or tap once to start and again to stop.", "hold_to_attack", ["Tap", "Hold"]))
	right.add_child(_opt_row("Subtitle backgrounds", "Solid plates behind whispers and companion lines.", "subtitle_bg"))
	# finale's request: replay the credits (standalone roll with its own music cue and Skip)
	var on_title = Game.world == null
	var cb = _btn("Replay credits", func():
		_close_panel()
		Credits.roll(ui, func(): if on_title and Game.world == null: show_title()))
	cb.name = "replay_credits"; cb.custom_minimum_size = Vector2(0, 92); cb.add_theme_font_size_override("font_size", 32)
	right.add_child(cb)

## One on/off setting: name and a one-line hint on the left, a big toggle on the right. `words` = [off, on] labels.
func _opt_row(title: String, hint: String, key: String, words: Array = ["Off", "On"]) -> Control:
	var h = HBoxContainer.new(); h.add_theme_constant_override("separation", 18); h.name = "row_" + key
	var lv = VBoxContainer.new(); lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; lv.add_theme_constant_override("separation", 0); h.add_child(lv)
	lv.add_child(UiTheme.label(title, 32, UiTheme.BONE))
	var hl = UiTheme.label(hint, 22, UiTheme.BONE_DIM); hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; hl.custom_minimum_size = Vector2(420, 0)
	lv.add_child(hl)
	var b = Button.new(); b.toggle_mode = true; b.name = "opt_" + key
	b.custom_minimum_size = Vector2(190, 92); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 32)
	var on: bool = bool(Game.settings.get(key, false))
	b.button_pressed = on; b.text = str(words[1] if on else words[0])
	b.pressed.connect(func():
		Sfx.play("click")
		var nv := not bool(Game.settings.get(key, false))
		Game.set_setting(key, nv)
		b.button_pressed = nv; b.text = str(words[1] if nv else words[0]))
	h.add_child(b)
	return h

# ------------------------------------------------------------------ inventory
func open_inventory() -> void:
	var v = _open_panel("Inventory & Equipment", Vector2(1260, 720))
	var row = HBoxContainer.new(); row.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(row)
	row.add_theme_constant_override("separation", 30)
	inv_refs = {}
	var left = VBoxContainer.new(); left.custom_minimum_size = Vector2(610, 0); row.add_child(left)
	var mid = VBoxContainer.new(); mid.custom_minimum_size = Vector2(800, 0); row.add_child(mid)
	var right = VBoxContainer.new(); right.custom_minimum_size = Vector2(640, 0); right.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(right)
	inv_refs.left = left; inv_refs.mid = mid; inv_refs.right = right
	_inv_refresh()

func _tip(it: Dictionary) -> String:
	if it.get("kind", "gear") != "gear": return Items.describe_other(it)
	var safe = it
	if not it.has("value"): safe = it.duplicate(); safe["value"] = 0
	return Items.tooltip(safe)

func _item_color(it) -> Color:
	if it == null: return UiTheme.ASH
	if it.get("kind", "gear") == "gear": return Items.rarity_color(it.rarity)
	return Color(0.5, 0.7, 1) if it.kind == "verse" else Color(1, 0.85, 0.3)

## Square item tile: rarity frame, slot icon, name; `label` replaces the name (e.g. an empty slot).
func _item_tile(it, sz: Vector2, selected: bool, label: String = "", secured: bool = false) -> Button:
	var b = Button.new(); b.custom_minimum_size = sz
	var col = _item_color(it)
	var sb = UiTheme.card_box(col if it else UiTheme.ASH, selected)
	sb.set_content_margin_all(6)
	if it == null: sb.bg_color = Color(0.05, 0.045, 0.045, 0.7); sb.border_color = Color(UiTheme.ASH, 0.35)
	else: sb.bg_color = Color(0.07, 0.06, 0.06, 0.95).lerp(col, 0.07)
	b.add_theme_stylebox_override("normal", sb)
	var sh = sb.duplicate(); sh.border_color = col.lightened(0.2) if it else UiTheme.GOLD_DIM
	b.add_theme_stylebox_override("hover", sh); b.add_theme_stylebox_override("pressed", sh); b.add_theme_stylebox_override("focus", sb)
	b.draw.connect(func():
		var s = b.size
		var icon_c = Vector2(s.x * 0.5, s.y * 0.32)
		if it:
			b.draw_circle(icon_c, s.y * 0.22, Color(col, 0.1), true, -1.0, true)
			Icons.draw(b, Icons.for_item(it), icon_c, s.y * 0.17, col.lerp(UiTheme.BONE, 0.25))
			b.draw_multiline_string(ThemeDB.fallback_font, Vector2(8, s.y * 0.68), it.name, HORIZONTAL_ALIGNMENT_CENTER, s.x - 16, 21, 2, col.lerp(UiTheme.BONE, 0.2))
			if secured: Widgets.text_c(b, Vector2(s.x - 22, 22), "★", 24, UiTheme.GOLD, null, 3)
			if it.get("run", false): b.draw_circle(Vector2(18, 18), 6, UiTheme.EMBER, true, -1.0, true)
		if label != "":
			Widgets.text(b, Vector2(0, s.y - 14 if it else s.y * 0.58), label, 20, UiTheme.BONE_DIM if it == null else Color(UiTheme.BONE_DIM, 0.0), HORIZONTAL_ALIGNMENT_CENTER, s.x, null, 0))
	return b

func _inv_refresh() -> void:
	if not panel or not inv_refs.has("left"): return
	var c = Game.ch()
	for k in ["left", "mid", "right"]:
		for ch in inv_refs[k].get_children(): ch.queue_free()
	var left: VBoxContainer = inv_refs.left
	left.add_child(UiTheme.title_label("Equipped", 36, UiTheme.BONE))
	var eg = GridContainer.new(); eg.columns = 3; left.add_child(eg)
	for s in Data.SLOTS:
		var it = c.equip.get(s)
		var b = _item_tile(it, Vector2(194, 150), cur_sel != null and it == cur_sel, Data.SLOT_NAMES[s])
		b.tooltip_text = Data.SLOT_NAMES[s] + (": " + it.name if it else "")
		b.pressed.connect(func(): cur_sel = it; sel_loc = "equip:" + s; _inv_refresh())
		eg.add_child(b)
	var p: Player = Game.player
	var st = "[color=#e8b054]Life[/color] %d   [color=#7aa8ff]Spirit[/color] %d   [color=#bbb]Armor[/color] %d\n[color=#999]Resist[/color]  [color=#ff8a4a]Fire %d[/color]  [color=#9ad0ff]Light %d[/color]  [color=#f2e08a]Holy %d[/color]  [color=#c08aff]Void %d[/color]\n[color=#999]Move[/color] %.1f   [color=#999]Crit[/color] %.0f%% / %d%%   [color=#999]DPS[/color] %.1f" % [p.max_hp, p.max_spirit, p.armor, p.res.fire, p.res.light, p.res.holy, p.res.void, p.move_speed, 5 + p.stats.a("crit.chance"), 150 + p.stats.a("crit.mult"), Items.dps(c.equip.get("weapon", {})) if c.equip.has("weapon") else 0.0]
	st += PathsUi.sheet_line()   # v1.0.3 paths
	var stc = PanelContainer.new(); stc.add_theme_stylebox_override("panel", UiTheme.card_box(UiTheme.GOLD_DIM, false))
	var sl = RichTextLabel.new(); sl.bbcode_enabled = true; sl.text = st; sl.fit_content = true; sl.custom_minimum_size = Vector2(560, 0)
	sl.add_theme_font_size_override("normal_font_size", 25)
	stc.add_child(sl); left.add_child(stc)
	var fl = []
	for fx in p.stats.flags:
		if not str(fx).begins_with("pt_"): fl.append(str(fx).replace("_", " "))   # v1.0.3: path flags show as the Path line
	if not fl.is_empty():
		var fx_l = UiTheme.label("Active: " + ", ".join(fl), 22, Color(1, 0.7, 0.4)); fx_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; fx_l.custom_minimum_size = Vector2(580, 0); left.add_child(fx_l)
	var mid: VBoxContainer = inv_refs.mid
	var mh = HBoxContainer.new(); mid.add_child(mh)
	mh.add_child(UiTheme.title_label("Bag", 36, UiTheme.BONE))
	var cnt = UiTheme.label("%d / %d" % [c.bag.size(), Game.bag_cap()], UiTheme.FS_BODY, UiTheme.BONE_DIM); cnt.size_flags_horizontal = Control.SIZE_EXPAND_FILL; mh.add_child(cnt)
	mh.add_child(UiTheme.label("★ secured: survives death", 22, Color(UiTheme.GOLD, 0.8)))
	var sc = _scroll(); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; sc.custom_minimum_size = Vector2(800, 560)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mid.add_child(sc)
	var gr = GridContainer.new(); gr.columns = 5; sc.add_child(gr)
	var shown = maxi(c.bag.size() + (5 - c.bag.size() % 5) % 5, 15)
	for i in mini(shown, Game.bag_cap()):
		if i < c.bag.size():
			var it = c.bag[i]
			var b2 = _item_tile(it, Vector2(148, 168), it == cur_sel, "", it.uid in c.secured)
			b2.tooltip_text = it.name
			b2.pressed.connect(func(): cur_sel = it; sel_loc = "bag"; _inv_refresh())
			gr.add_child(b2)
		else:
			var e = _item_tile(null, Vector2(148, 168), false, "")
			e.disabled = true
			gr.add_child(e)
	var right: VBoxContainer = inv_refs.right
	var card = PanelContainer.new(); card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var csb = UiTheme.card_box(_item_color(cur_sel) if cur_sel else UiTheme.GOLD_DIM, false)
	if cur_sel: csb.border_color = Color(_item_color(cur_sel), 0.8); csb.set_border_width_all(3)
	card.add_theme_stylebox_override("panel", csb)
	right.add_child(card)
	var cv = VBoxContainer.new(); card.add_child(cv)
	var tt = RichTextLabel.new(); tt.bbcode_enabled = true; tt.fit_content = false; tt.size_flags_vertical = Control.SIZE_EXPAND_FILL; tt.custom_minimum_size = Vector2(580, 420)
	tt.add_theme_font_size_override("normal_font_size", 27); tt.add_theme_font_size_override("bold_font_size", 32)
	cv.add_child(tt)
	if cur_sel == null:
		tt.text = "[color=#888]Tap an item to inspect it.[/color]"
		return
	var it = cur_sel
	tt.text = _tip(it)
	if it.get("kind", "gear") == "gear" and sel_loc == "bag":
		var cmp = c.equip.get(it.slot if it.slot != "ring" else "ring1")
		if cmp: tt.text += "\n\n[color=#776]— currently equipped —[/color]\n" + _tip(cmp)
	var h = HFlowContainer.new(); right.add_child(h)
	if sel_loc == "bag":
		if it.get("kind", "gear") == "gear":
			h.add_child(_btn("Equip", func(): Game.equip(it); cur_sel = null; _inv_refresh()))
			h.add_child(_btn("Secure ★", func(): Game.secure_item(it); _inv_refresh()))
			if Game.world is Refuge:
				h.add_child(_btn("Salvage", func():
					var y = Items.salvage_yield(it, Game.rng); Game.add_mats(y); Game.remove_item(it); cur_sel = null
					Game.msg("Salvaged: " + ", ".join(y.keys().filter(func(k): return y[k] > 0).map(func(k): return "%d %s" % [y[k], k]))); _inv_refresh()))
		elif it.kind == "tome":
			h.add_child(_btn("Learn skill", func():
				if not (it.id in c.known): c.known.append(it.id)
				Game.remove_item(it); cur_sel = null; Game.msg("Learned " + Data.skills[it.id].name, Color(1, 0.9, 0.5)); _inv_refresh()))
		elif it.kind == "verse":
			for i in 5:
				var sid = c.slots[i]
				if sid == "": continue
				h.add_child(_btn("→ " + Data.skills[sid].name, func():
					var arr: Array = c.sup.get(sid, [])
					arr = arr.filter(func(x): return x != null)
					if arr.size() >= p.socket_count(): Game.msg("No free socket (%d). Unsocket in the Skills panel." % p.socket_count(), Color.ORANGE); return
					arr.append(it); c.sup[sid] = arr; Game.remove_item(it); cur_sel = null; _inv_refresh()))
		var dbtn = _btn("Destroy", func(): Game.remove_item(it); cur_sel = null; _inv_refresh())
		dbtn.add_theme_color_override("font_color", Color(1, 0.55, 0.5))
		h.add_child(dbtn)
	elif sel_loc.begins_with("equip:"):
		h.add_child(_btn("Unequip", func(): Game.unequip(sel_loc.substr(6)); cur_sel = null; _inv_refresh()))

# ------------------------------------------------------------------ skills
func open_skills() -> void:
	var v = _open_panel("Skills & Verses", Vector2(1100, 760))
	_skills_refresh(v)

func _skills_refresh(v: VBoxContainer) -> void:
	var c = Game.ch(); var p: Player = Game.player
	while v.get_child_count() > 2:
		var oc = v.get_child(2); v.remove_child(oc); oc.queue_free()
	v.add_child(UiTheme.label("Pick a known skill for each slot. Verses socketed into a skill modify it (sockets per skill: %d)." % p.socket_count(), 26, UiTheme.BONE_DIM))
	var sc = _scroll(); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; sc.custom_minimum_size = Vector2(1500, 660)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var list = VBoxContainer.new(); list.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(list)
	list.add_child(PathsUi.strip(self, open_skills))   # v1.0.3 paths
	var keys = ["LMB", "RMB", "Q", "E", "R"] if not Game.touch else ["ATTACK", "II", "III", "IV", "V"]
	for i in 5:
		var sid = c.slots[i]
		var sk: Dictionary = Data.skills.get(sid, {}) if sid != "" else {}
		var col = Color.html(sk.get("color", "#8a7a60")) if not sk.is_empty() else UiTheme.ASH
		var card = PanelContainer.new(); card.add_theme_stylebox_override("panel", UiTheme.card_box(col.darkened(0.2), false))
		list.add_child(card)
		var row = HBoxContainer.new(); row.add_theme_constant_override("separation", 22); card.add_child(row)
		var ic = Control.new(); ic.custom_minimum_size = Vector2(116, 116)
		var slot_i = i
		ic.draw.connect(func(): Widgets.skill_button(ic, Vector2(58, 58), 52, slot_i, false, ""))
		row.add_child(ic)
		var mid = VBoxContainer.new(); mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(mid)
		var top = HBoxContainer.new(); mid.add_child(top)
		var kl = UiTheme.label(keys[i], 26, UiTheme.GOLD); kl.custom_minimum_size = Vector2(120, 0); top.add_child(kl)
		var ob = OptionButton.new(); ob.custom_minimum_size = Vector2(440, 76)
		ob.add_item("— empty —", 0)
		var sel_idx = 0
		for j in c.known.size():
			ob.add_item(Data.skills[c.known[j]].name, j + 1)
			if c.known[j] == c.slots[i]: sel_idx = j + 1
		ob.select(sel_idx)
		ob.item_selected.connect(func(idx): c.slots[i] = "" if idx == 0 else c.known[idx - 1]; _skills_refresh(v))
		top.add_child(ob)
		if not sk.is_empty():
			var meta = UiTheme.label("   %s%s" % ["%d spirit" % int(sk.get("cost", 0)) if sk.get("cost", 0) > 0 else "free", ("  ·  %ss cooldown" % str(sk.get("cd"))) if sk.get("cd", 0) > 0 else ""], 24, Color(0.62, 0.78, 1.0))
			top.add_child(meta)
			var d = UiTheme.label("%s   [%s]" % [sk.desc, ", ".join(sk.tags)], 25, UiTheme.BONE_DIM); d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; d.custom_minimum_size = Vector2(1100, 0); mid.add_child(d)
			var pnote = PathsUi.skill_note(sid)   # v1.0.3 paths
			if pnote != "":
				var pn = UiTheme.label(pnote, 25, Color(1, 0.84, 0.5)); pn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; pn.custom_minimum_size = Vector2(1100, 0); mid.add_child(pn)
			mid.add_child(MasteryUi.strip(self, sid, func(): _skills_refresh(v)))
			var srow = HFlowContainer.new(); mid.add_child(srow)
			var sup = Skills.supports_of(p, sid)
			var socks: Array = c.sup.get(sid, [])
			srow.add_child(UiTheme.label("Verses %d/%d:" % [socks.size(), p.socket_count()], 24, UiTheme.BONE_DIM))
			for vi in socks.size():
				var vv = socks[vi]
				var vb = _btn("✕  " + vv.name, func():
					if c.bag.size() >= Game.bag_cap(): Game.msg("Bag full.", Color.ORANGE); return
					c.sup[sid].remove_at(vi); c.bag.append(vv); _skills_refresh(v))
				vb.add_theme_color_override("font_color", Color(0.6, 0.78, 1.0))
				srow.add_child(vb)
			if socks.is_empty(): srow.add_child(UiTheme.label("none — socket verses from the Bag", 24, Color(UiTheme.ASH, 1.0)))
			if sup.names.size() < socks.size(): srow.add_child(UiTheme.label("(some verses don't fit this skill)", 22, Color(1, 0.6, 0.4)))
	# v0.6: masteries of known skills that aren't slotted
	var others: Array = c.known.filter(func(s): return not (s in c.slots))
	if not others.is_empty():
		list.add_child(UiTheme.label("Other known skills", 30, UiTheme.GOLD))
		for sid2 in others:
			var orow = HBoxContainer.new(); orow.add_theme_constant_override("separation", 20); list.add_child(orow)
			var on = UiTheme.label(Data.skills[sid2].name, 28, Color.html(Data.skills[sid2].get("color", "#c9a45a")).lerp(UiTheme.BONE, 0.4))
			on.custom_minimum_size = Vector2(420, 0); on.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			orow.add_child(on)
			orow.add_child(MasteryUi.strip(self, sid2, func(): _skills_refresh(v), true))
	if Mastery.any_pending(c):
		var pl = UiTheme.label("A mastery path is waiting to be chosen.", 26, UiTheme.GOLD)
		v.add_child(pl)

# ------------------------------------------------------------------ tree
func open_tree() -> void:
	var v = _open_panel("The Tree — Points: %d" % Game.ch().points, Vector2(1400, 800))
	var tv = TreeView.new(); tv.custom_minimum_size = Vector2(1900, 560); tv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(tv)
	var bottom = HBoxContainer.new(); v.add_child(bottom)
	var info = RichTextLabel.new(); info.bbcode_enabled = true; info.custom_minimum_size = Vector2(1500, 120); info.fit_content = false
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(info)
	tv.info = info
	tv._update_info()
	tv.changed.connect(func(): panel_title.text = "The Tree — Points: %d" % Game.ch().points; tv._update_info())
	bottom.add_child(_btn("Unbind all (%d silver)" % _sv(Game.respec_cost() * (Game.ch().alloc.size() - 1) / 3), func(): _respec(); tv.queue_redraw()))

# ------------------------------------------------------------------ codex
func open_codex() -> void:
	CollectionUi.open(self)   # v0.95: the codex is now the first page of the collection book

# ------------------------------------------------------------------ roads
func open_roads() -> void:
	if Siege.current != null and is_instance_valid(Siege.current) and Siege.current.busy():
		Game.msg("The milepost is shut until dawn.", Color(1, 0.7, 0.5)); return
	if Endless.pending_picks() > 0:   # v0.95: a new cycle asks for its curse before any road opens
		CollectionUi.curse_picker(self, open_roads); return
	var v = _open_panel("The Milepost — Choose a Road", Vector2(1260, 720))
	var roads = Game.gen_roads()
	var lw = 430 if Endless.weekly_unlocked() else 500   # v0.95: narrower cards make room for the Tallied Road
	var row = HBoxContainer.new(); row.add_theme_constant_override("separation", 24); row.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(row)
	for r in roads:
		var b = Data.biomes[r.biome]
		var tint = Color.html(b.get("light", "#ffcc88"))
		var fogc = Color.html(b.get("fog", "#1a2420"))
		var pc = PanelContainer.new(); pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var psb = UiTheme.card_box(tint.darkened(0.3), false); psb.set_content_margin_all(0)
		pc.add_theme_stylebox_override("panel", psb)
		var vb = VBoxContainer.new(); vb.add_theme_constant_override("separation", 10); pc.add_child(vb)
		# painted banner: fog gradient, tree line silhouettes, moon glow, tier pips
		var ban = Control.new(); ban.custom_minimum_size = Vector2(0, 190); ban.clip_contents = true
		var seed_i = hash(r.name)
		ban.draw.connect(func():
			var sz = ban.size
			var steps = 12
			for i in steps:
				var y0 = sz.y * i / steps
				ban.draw_rect(Rect2(0, y0, sz.x, sz.y / steps + 1), fogc.lightened(0.25 - 0.2 * i / steps).lerp(tint, 0.12 * (1.0 - float(i) / steps)))
			ban.draw_circle(Vector2(sz.x * 0.72, sz.y * 0.34), 46, Color(tint, 0.18), true, -1.0, true)
			ban.draw_circle(Vector2(sz.x * 0.72, sz.y * 0.34), 24, Color(tint.lerp(Color.WHITE, 0.4), 0.55), true, -1.0, true)
			var rng = RandomNumberGenerator.new(); rng.seed = seed_i
			for layer in 2:
				var base = sz.y * (0.78 + 0.12 * layer)
				var col = fogc.darkened(0.45 + 0.35 * layer)
				var x = -20.0
				while x < sz.x + 20:
					var h = rng.randf_range(50, 120) * (0.7 + 0.4 * layer)
					var w = rng.randf_range(26, 46)
					ban.draw_colored_polygon(PackedVector2Array([Vector2(x, base), Vector2(x + w * 0.5, base - h), Vector2(x + w, base)]), col)
					x += w * rng.randf_range(0.55, 0.9)
				ban.draw_rect(Rect2(0, base, sz.x, sz.y - base + 1), col)
			for t in 5:
				var pcn = Vector2(28 + t * 30, sz.y - 26)
				var on = t < r.tier
				ban.draw_colored_polygon(PackedVector2Array([pcn + Vector2(0, -10), pcn + Vector2(10, 0), pcn + Vector2(0, 10), pcn + Vector2(-10, 0)]), UiTheme.GOLD if on else Color(0, 0, 0, 0.5))
			Widgets.text(ban, Vector2(sz.x - 220, sz.y - 16), "Area level %d" % Data.area_level(r.tier, Game.profile.cycle), 24, UiTheme.BONE, HORIZONTAL_ALIGNMENT_RIGHT, 200, null, 4))
		vb.add_child(ban)
		var inner = VBoxContainer.new(); inner.add_theme_constant_override("separation", 10); inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var mc = MarginContainer.new(); mc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		for side in ["left", "right", "bottom"]: mc.add_theme_constant_override("margin_" + side, 24)
		mc.add_child(inner); vb.add_child(mc)
		inner.add_child(UiTheme.title_label(r.name, 44, UiTheme.GOLD))
		inner.add_child(UiTheme.label(b.name, UiTheme.FS_BODY, tint.lerp(UiTheme.BONE, 0.5)))
		var d = UiTheme.label(b.desc, 26, UiTheme.BONE_DIM); d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; d.custom_minimum_size = Vector2(lw, 0); inner.add_child(d)
		var mods = VBoxContainer.new(); inner.add_child(mods)
		if Game.btier("tower") >= 2 or r.mods.is_empty():
			for m in r.mods:
				var ml = UiTheme.label("◆ %s — %s" % [Data.mods.road[m].name, Data.mods.road[m].desc], 24, Color(1, 0.7, 0.5)); ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; ml.custom_minimum_size = Vector2(lw, 0); mods.add_child(ml)
		else: mods.add_child(UiTheme.label("◆ %d unknown modifier(s) — Watchtower II reveals" % r.mods.size(), 24, Color(1, 0.7, 0.5)))
		if r.rumor != "" and Game.btier("tower") >= 2: mods.add_child(UiTheme.label("A voice is calling from this road…", 24, Color(0.5, 1, 0.7)))
		if r.biome == "parish": mods.add_child(UiTheme.title_label("THE PARISH — the last road.", 32, Color(1, 0.4, 0.3)))
		var sp = Control.new(); sp.size_flags_vertical = Control.SIZE_EXPAND_FILL; inner.add_child(sp)
		var go = _btn("Take this road", func(): go_run(r))
		go.add_theme_font_override("font", UiTheme.serif()); go.add_theme_font_size_override("font_size", 36)
		go.custom_minimum_size = Vector2(0, 96)
		inner.add_child(go)
		row.add_child(pc)
	CollectionUi.weekly_card(self, row)   # v0.95: the Tallied Road, from tier 3
	KindredUi.picker(self, v)   # v0.9: who walks the next road with you
	var h = HBoxContainer.new(); v.add_child(h)
	if not Endless.curses().is_empty():   # v0.95: the curses you carry (tap for what they do)
		h.add_child(UiTheme.label("Cycle %d" % Endless.cycle(), 26, Color(1, 0.6, 0.5)))
		CollectionUi.curse_strip(self, h, 28.0)
	if Game.has_survivor("scout"): h.add_child(_btn("Wren: reroll roads (%d silver)" % _sv(40), func(): if Game.spend({"silver": 40}): Game.reroll_roads(); open_roads()))
	var note = UiTheme.label("Death costs unsecured loot gathered on the road. Extract at the stone where you began, or after the boss.", 24, UiTheme.BONE_DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; note.size_flags_horizontal = Control.SIZE_EXPAND_FILL; note.custom_minimum_size = Vector2(900 if not Endless.curses().is_empty() else 1300, 0)
	h.add_child(note)

# ------------------------------------------------------------------ stations
func open_station(sid: String) -> void:
	if story and story.on_talk(sid, open_station.bind(sid)): return
	var s = Data.survivors[sid]
	if Siege.is_shaken(sid):
		show_text("%s is shaken" % s.name, "%s sits with their back to the wall and does not look up.\n\n[color=#c9a45a]Shaken by the night.[/color] Their service is closed until you come back from the next road." % str(s.name).split(" ")[0])
		return
	match Kindred.station_closed(sid):   # v0.9: away on the road, or shaken after being left behind on one
		"away":
			show_text("%s is away" % s.name, "A note on the door, in %s's hand:\n\n[i]Out on the road. Back when we're back.[/i]" % Kindred.short_name(sid))
			return
		"shaken":
			show_text("%s is shaken" % s.name, "%s was left on the road last time and found the way home alone. They are not ready to talk.\n\n[color=#c9a45a]Shaken by the road.[/color] Their service is closed until you come back from the next road." % Kindred.short_name(sid))
			return
	var v = _open_panel("%s — %s" % [s.name, s.role], Vector2(980, 640))
	var lines = s.lines + s.get("clues", [])
	var qc = PanelContainer.new()
	var qsb = UiTheme.card_box(UiTheme.GOLD_DIM, false); qsb.border_width_left = 6; qsb.border_color = UiTheme.GOLD
	qc.add_theme_stylebox_override("panel", qsb); v.add_child(qc)
	var q = UiTheme.label("\"%s\"" % lines[Game.profile.runs % lines.size()], 28, Color(0.9, 0.82, 0.62)); q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; q.custom_minimum_size = Vector2(1550, 0); qc.add_child(q)
	KindredUi.station_strip(self, sid, v)   # v0.9 bond rank, kit, personal quest, take on the next road
	var body = VBoxContainer.new(); body.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(body)
	match s.service:
		"stash": _qm_tabs(body, "stash")
		"forge": ForgeUi.open(self, body)   # v1.0.2 depth: craft / rework a line / sockets & shards
		"infirmary": _infirmary_ui(body)
		"workshop": _ws_tabs(body, "build")
		"ritual": _ritual_ui(body)
		"lab": _lab_ui(body)
		"kitchen": _kitchen_ui(body)
		"roads":
			body.add_child(_lbl("Wren reads the roads. Reroll roads at the milepost for %d silver." % _sv(40) + " Upgrade the Watchtower (via Hob) to see modifiers and rumors.", 15, Color.WHITE))
			body.add_child(_btn("Reroll roads now (%d silver)" % _sv(40), func(): if Game.spend({"silver": 40}): Game.reroll_roads(); Game.msg("The roads shift.")))

func _scroll() -> ScrollContainer:
	var sc = ScrollContainer.new(); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	return sc

func _clear(n: Control) -> void:
	for ch in n.get_children():
		n.remove_child(ch); ch.queue_free()   # v0.6: detach now so a tab switch never sums old + new sizes

## v0.6: the Quartermaster keeps the stash and sells for Siege Marks; tabs above the body.
var _tab_row: Control
func _tabs(body: VBoxContainer, names: Array, cur: String, cb: Callable) -> void:
	if _tab_row and is_instance_valid(_tab_row): _tab_row.queue_free()
	var row = HBoxContainer.new(); row.add_theme_constant_override("separation", 14)
	for n in names:
		var b = Button.new(); b.text = n[1]; b.custom_minimum_size = Vector2(320, 76)
		var on: bool = n[0] == cur
		var sb = UiTheme.pill_box(Color(UiTheme.GOLD, 0.22) if on else Color(0.1, 0.09, 0.09, 0.8), UiTheme.GOLD if on else UiTheme.GOLD_DIM, 30, 24, 8)
		b.add_theme_stylebox_override("normal", sb); b.add_theme_stylebox_override("hover", sb); b.add_theme_stylebox_override("pressed", sb); b.add_theme_stylebox_override("focus", sb)
		b.add_theme_color_override("font_color", UiTheme.GOLD if on else UiTheme.BONE_DIM)
		var id: String = n[0]
		b.pressed.connect(func(): Sfx.play("click"); cb.call(id))
		row.add_child(b)
	var par = body.get_parent()
	par.add_child(row)
	par.move_child(row, body.get_index())
	_tab_row = row

func _qm_tabs(body: VBoxContainer, which: String) -> void:
	_tabs(body, [["stash", "Stash"], ["shop", "Siege Mark shop"]], which, func(id): _qm_tabs(body, id))
	if which == "shop": MasteryUi.shop_ui(self, body)
	else: _stash_ui(body)
	_shrink_panel()

func _ws_tabs(body: VBoxContainer, which: String) -> void:
	_tabs(body, [["build", "Buildings"], ["looks", "Appearance"]], which, func(id): _ws_tabs(body, id))
	if which == "looks": MasteryUi.looks_ui(self, body)
	else: _workshop_ui(body)
	_shrink_panel()

## Panels only ever grow with their content; after swapping a tab, fit the panel to the new content again.
func _shrink_panel() -> void:
	if panel == null or not is_instance_valid(panel) or panel.get_child_count() == 0: return
	var pc: Control = panel.get_child(0)
	pc.set_deferred("size", Vector2.ZERO)

func _stash_ui(body: VBoxContainer) -> void:
	_clear(body)
	var c = Game.ch(); var st: Array = Game.profile.stash
	body.add_child(_lbl("Stash %d/%d — click an item to move it" % [st.size(), Game.stash_cap()], 15, Color(0.8, 0.8, 0.6)))
	var row = HBoxContainer.new(); row.size_flags_vertical = Control.SIZE_EXPAND_FILL; body.add_child(row)
	var cols = [["Bag", c.bag, st], ["Stash", st, c.bag]]
	for col in cols:
		var vb = VBoxContainer.new(); vb.custom_minimum_size = _v(460, 0)
		vb.add_child(_lbl(col[0], 14, Color.WHITE))
		var sc = _scroll(); sc.custom_minimum_size = _v(450, 420); vb.add_child(sc)
		var gv = VBoxContainer.new(); gv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(gv)
		for it in col[1].duplicate():
			var b = Button.new(); b.text = it.name; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; b.clip_text = true
			b.add_theme_color_override("font_color", Items.rarity_color(it.rarity) if it.get("kind", "gear") == "gear" else Color(0.6, 0.8, 1))
			b.tooltip_text = _tip(it).replace("[b]", "").replace("[/b]", "")
			b.pressed.connect(func():
				var dest: Array = col[2]
				var cap = Game.stash_cap() if dest == st else Game.BAG_SIZE
				if dest.size() >= cap: Game.msg("No room.", Color.ORANGE); return
				col[1].erase(it); it.erase("run"); dest.append(it); _stash_ui(body))
			gv.add_child(b)
		row.add_child(vb)

func _forge_ui(body: VBoxContainer) -> void:
	_clear(body)
	var t = Game.btier("forge")
	body.add_child(_lbl("Choose an item (bag or equipped), then a craft. Forge tier %d." % t, 14, Color(0.8, 0.8, 0.6)))
	var row = HBoxContainer.new(); row.size_flags_vertical = Control.SIZE_EXPAND_FILL; body.add_child(row)
	var c = Game.ch()
	var lv = VBoxContainer.new(); lv.custom_minimum_size = _v(300, 0)
	var sc = _scroll(); sc.custom_minimum_size = _v(300, 440); lv.add_child(sc)
	var gv = VBoxContainer.new(); gv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(gv)
	var list = []
	for s in c.equip: list.append(c.equip[s])
	for it in c.bag: if it.get("kind", "gear") == "gear": list.append(it)
	for it in list:
		var b = Button.new(); b.text = it.name; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; b.clip_text = true
		b.add_theme_color_override("font_color", Items.rarity_color(it.rarity))
		b.pressed.connect(func(): cur_sel = it; _forge_ui(body))
		gv.add_child(b)
	row.add_child(lv)
	var rv = VBoxContainer.new(); rv.custom_minimum_size = _v(600, 0); row.add_child(rv)
	var tt = RichTextLabel.new(); tt.bbcode_enabled = true; tt.custom_minimum_size = _v(600, 260); rv.add_child(tt)
	if cur_sel == null or not (cur_sel in list):
		tt.text = "[color=#888]Select an item.[/color]"; return
	var it = cur_sel
	tt.text = _tip(it)
	var disc = 1.0 if t < 3 else 0.7
	var ops = [
		["Reforge (reroll all affixes)", {"iron": int(6 * disc), "silver": 30}, func(): Items.craft_reforge(it, Game.rng, false), it.rarity in ["normal", "magic", "rare"], true],
		["Augment (add an affix)", {"iron": int(3 * disc), "silver": 15}, func(): Items.craft_augment(it, Game.rng), it.rarity in ["normal", "magic", "rare"], true],
		["Divine (reroll values) [II]", {"iron": int(4 * disc), "salt": 2}, func(): Items.craft_divine(it, Game.rng), t >= 2, true],
		["Temper (+5% quality, max 20) [II]", {"iron": int(5 * disc), "timber": 3}, func(): Items.craft_temper(it), t >= 2, true],
	]
	for op in ops:
		var b = _btn("%s — %s" % [op[0], Game.cost_text(op[1])], func():
			if Game.spend(op[1]):
				op[2].call(); Game.player.recalc(); Sfx.play("slam", -8); _forge_ui(body)
			else: Game.msg("Cannot afford.", Color.ORANGE))
		b.disabled = not op[3]
		rv.add_child(b)
	if t >= 3 and it.rarity in ["magic", "rare"]:
		rv.add_child(_lbl("Imprint: lock an affix so reforging keeps it (tier III)", 13, Color(0.7, 0.8, 1)))
		for a in it.mods:
			rv.add_child(_btn("%s %s" % ["Unlock" if a.get("lock", false) else "Lock", Items.mod_text(a.mods[0])], func(): a["lock"] = not a.get("lock", false); _forge_ui(body)))
		rv.add_child(_btn("Reforge keeping locked (iron 12, ichor 2)", func(): if Game.spend({"iron": 12, "ichor": 2}): Items.craft_reforge(it, Game.rng, true); Game.player.recalc(); _forge_ui(body)))

func _infirmary_ui(body: VBoxContainer) -> void:
	_clear(body)
	var t = Game.btier("infirmary")
	body.add_child(_lbl("Tonics hold %d charges (+%d%% potency). %s" % [3 + max(t - 1, 0), 25 * max(t - 1, 0), "Spirit Draught unlocked." if t >= 3 else ""], 15, Color.WHITE))
	body.add_child(_btn("Rest — restore life, spirit and flasks", func(): var p = Game.player; p.hp = p.max_hp; p.spirit = p.max_spirit; p.flask_charges = p.flask_max; p.spirit_charges = p.spirit_max; Game.msg("You feel whole.")))
	body.add_child(_lbl("\nIlse can also sell tonics for the road: buy a bandage poultice (heals a short while).", 13, Color(0.7, 0.7, 0.7)))
	body.add_child(_btn("Buy extra tonic charge (cloth 2, silver %d)" % _sv(20), func(): if Game.spend({"cloth": 2, "silver": 20}): Game.player.flask_charges = mini(Game.player.flask_charges + 1, Game.player.flask_max + 2)))

func _workshop_ui(body: VBoxContainer) -> void:
	_clear(body)
	body.add_child(_lbl("Hob raises the refuge. Upgrades unlock services and bonuses for everyone.", 14, Color(0.8, 0.8, 0.6)))
	var sc = _scroll(); sc.custom_minimum_size = _v(940, 480); body.add_child(sc)
	var vb = VBoxContainer.new(); vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(vb)
	for bid in Data.buildings:
		var b = Data.buildings[bid]
		var t = Game.btier(bid)
		if bid != "wall" and bid != "lodge":
			var owner_ok = false
			for sid in Game.profile.survivors:
				if Data.survivors[sid].building == bid: owner_ok = true
			if not owner_ok: continue
		var row = HBoxContainer.new(); vb.add_child(row)
		var l = _lbl("%s  (tier %d/3): %s" % [b.name, t, b.tiers[clampi(t - 1, 0, 2)].effect if t > 0 else "not built"], 14, Color.WHITE); l.custom_minimum_size = _v(560, 0); row.add_child(l)
		if t < 3:
			var nxt = b.tiers[t]
			var cost = nxt.cost
			var bt = _btn("Upgrade: %s" % Game.cost_text(cost), func():
				if Game.spend(cost):
					Game.profile.buildings[bid] = t + 1; Game.msg("%s upgraded. %s" % [b.name, nxt.effect], Color(0.6, 1, 0.7)); _workshop_ui(body)
				else: Game.msg("Not enough materials.", Color.ORANGE))
			row.add_child(bt)
			var nl = _lbl("→ " + nxt.effect, 12, Color(0.6, 0.8, 0.6)); vb.add_child(nl)

func _ritual_ui(body: VBoxContainer) -> void:
	_clear(body)
	var t = Game.btier("circle")
	body.add_child(_lbl("Boons last one road. Sister Evander also unwinds the tree.", 14, Color(0.8, 0.8, 0.6)))
	var boons = [["Boon of Vigor (+20% life)", {"salt": 2}, [["life", "inc", 20.0]]], ["Boon of Wrath (+15% damage)", {"salt": 3}, [["dmg", "more", 15.0]]], ["Boon of Warding (+20 all res)", {"salt": 3}, [["res.fire", "add", 20.0], ["res.light", "add", 20.0], ["res.holy", "add", 20.0], ["res.void", "add", 20.0]]], ["Boon of Fortune (+30% loot)", {"salt": 2, "ichor": 1}, [["mf", "inc", 30.0]]]]
	for b in boons:
		body.add_child(_btn("%s — %s" % [b[0], Game.cost_text(b[1])], func():
			if Game.spend(b[1]):
				Game.profile.meals.append({"name": b[0], "mods": b[2], "roads": 1}); Game.player.recalc(); Game.msg("Bound: " + b[0], Color(0.8, 0.6, 1))
			else: Game.msg("Cannot afford.", Color.ORANGE)))
	body.add_child(_btn("Unbind the tree (respec) — %d silver" % _sv(Game.respec_cost() * max(Game.ch().alloc.size() - 1, 0) / 3), func(): _respec()))
	MasteryUi.respec_ui(self, body, func(): _ritual_ui(body))
	if t >= 2:
		body.add_child(_lbl("\nCursed Bargain: gamble the selected item for an extra affix (30% it shatters).", 13, Color(1, 0.6, 0.6)))
		var c = Game.ch()
		for s in ["weapon", "chest", "head"]:
			var it = c.equip.get(s)
			if it and it.rarity in ["magic", "rare"]:
				body.add_child(_btn("Bargain: %s (salt 4, ichor 2)" % it.name, func():
					if not Game.spend({"salt": 4, "ichor": 2}): Game.msg("Cannot afford.", Color.ORANGE); return
					if Game.rng.randf() < 0.3: c.equip.erase(s); Game.msg("The bargain devours it.", Color.RED)
					else: Items.add_random_affix(it, Game.rng); Items.finalize(it); Game.msg("It accepts.", Color(0.6, 1, 0.6))
					Game.player.recalc(); _ritual_ui(body)))

func _continue() -> void:
	if Game.load_game() and not Game.profile.char.is_empty(): go_refuge()
	else: show_class_select(true)

func _respec() -> void:
	if Game.respec_all(): Game.msg("The tree is unwritten. Points returned.", Color(0.8, 0.6, 1))
	else: Game.msg("Not enough silver.", Color.ORANGE)

func _lab_ui(body: VBoxContainer) -> void:
	_clear(body)
	var t = Game.btier("lab")
	body.add_child(_lbl("Residue: %d. Anselm trades anomalies for gifts. [Experiments need Lab II]" % Game.profile.mats.residue, 14, Color(0.7, 0.9, 0.9)))
	var ex = [["Minor experiment (3 residue): a random Verse", {"residue": 3}, 0], ["Experiment (5 residue): a Tome of an unknown skill", {"residue": 5}, 1], ["Greater experiment (12 residue): a unique item [III]", {"residue": 12}, 2]]
	for e in ex:
		var b = _btn("%s" % e[0], func():
			if Game.spend(e[1]):
				var it: Dictionary
				match e[2]:
					0: it = Items.random_verse(Game.rng)
					1: it = Items.random_tome(Game.rng, Game.ch().known)
					2: it = Items.random_unique(Game.ch().level + 4, Game.rng)
				if it.is_empty() or not Game.add_item(it, false): Game.msg("Nothing emerges (or the bag is full).", Color.ORANGE)
				else: Game.msg("The experiment yields: " + it.name, Color(0.6, 1, 0.9))
			else: Game.msg("Not enough residue.", Color.ORANGE))
		b.disabled = (e[2] == 1 and t < 2) or (e[2] == 2 and t < 3)
		body.add_child(b)
	body.add_child(_lbl("\nContracts: choose 'Anomalous' roads at the milepost for extra residue.", 13, Color(0.6, 0.7, 0.7)))

func _kitchen_ui(body: VBoxContainer) -> void:
	_clear(body)
	var cap = Game.btier("kitchen")
	body.add_child(_lbl("Meals last one road. Max active: %d. Active: %d" % [cap, Game.profile.meals.size()], 14, Color(0.8, 0.8, 0.6)))
	var meals = [["Hunter's Stew (+25 life regen... +30 max life)", {"timber": 1, "cloth": 1}, [["life", "add", 30.0 * cap], ["regen.life", "add", 2.0]]], ["Salted Bread (+10% move)", {"cloth": 2}, [["move", "inc", 10.0]]], ["Bitter Tea (+20 spirit, +2 spirit regen)", {"salt": 1}, [["spirit", "add", 20.0 * cap], ["regen.spirit", "add", 2.0]]], ["Blood Pudding (+10% damage, +2% leech)", {"ichor": 1, "salt": 1}, [["dmg", "more", 10.0], ["leech", "add", 2.0]]]]
	for m in meals:
		body.add_child(_btn("%s — %s" % [m[0], Game.cost_text(m[1])], func():
			if Game.profile.meals.size() >= cap + 0: Game.msg("You can't eat any more.", Color.ORANGE); return
			if Game.spend(m[1]): Game.profile.meals.append({"name": m[0], "mods": m[2], "roads": 1}); Game.player.recalc(); Game.msg("Fed: " + m[0], Color(0.8, 1, 0.6))
			else: Game.msg("Cannot afford.", Color.ORANGE)))
