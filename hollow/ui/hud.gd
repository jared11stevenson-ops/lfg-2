class_name Hud
extends Control
## In-run HUD: orbs, skill bar, flasks, boss bar, dread, prompt, toasts, minimap.

var toasts: VBoxContainer
var prompt: Label
var boss_bar: ProgressBar
var boss_name: Label
var dread_bar: ProgressBar
var life_bar: ProgressBar
var spirit_bar: ProgressBar
var life_lbl: Label
var skill_btns: Array = []
var flask_lbl: Label
var mini: TextureRect
var info: Label
var buffs_lbl: Label
var extract: ProgressBar
var level_lbl: Label
var xp_bar: ProgressBar
var stone_lbl: Label
var vignette: ColorRect
var _mini_t = 0.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Game.toast.connect(_on_toast)
	toasts = VBoxContainer.new()
	toasts.position = Vector2(20, 120); toasts.size = Vector2(500, 300)
	toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toasts)
	vignette = ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.color = Color(0.6, 0, 0, 0)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vignette)
	# crosshair
	var ch = Label.new(); ch.text = "+"; ch.add_theme_font_size_override("font_size", 22)
	ch.set_anchors_preset(Control.PRESET_CENTER); ch.position = Vector2(-6, -16); ch.modulate = Color(1, 1, 1, 0.6)
	add_child(ch)
	prompt = _label("", 22, Color(1, 0.9, 0.6)); prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); prompt.position = Vector2(-300, -210); prompt.size = Vector2(600, 30); prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# bottom bars
	life_bar = _bar(Color(0.7, 0.1, 0.12)); life_bar.position = Vector2(20, 640); life_bar.size = Vector2(300, 26)
	spirit_bar = _bar(Color(0.2, 0.35, 0.85)); spirit_bar.position = Vector2(20, 672); spirit_bar.size = Vector2(300, 16)
	life_lbl = _label("", 14, Color.WHITE); life_lbl.position = Vector2(26, 641)
	xp_bar = _bar(Color(0.8, 0.7, 0.3)); xp_bar.position = Vector2(20, 694); xp_bar.size = Vector2(300, 6)
	level_lbl = _label("", 14, Color(1, 0.9, 0.5)); level_lbl.position = Vector2(20, 612)
	for i in 5:
		var b = Panel.new(); b.size = Vector2(56, 56); b.position = Vector2(400 + i * 64, 640)
		var l = _label("", 22, Color.WHITE); l.size = Vector2(56, 56); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; l.reparent(b, false)
		var k = _label(["LMB", "RMB", "Q", "E", "R"][i], 11, Color(0.8, 0.8, 0.8)); k.position = Vector2(3, 0); k.reparent(b, false)
		var cd = ColorRect.new(); cd.color = Color(0, 0, 0, 0.65); cd.size = Vector2(56, 0); cd.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(cd)
		add_child(b); skill_btns.append({"p": b, "l": l, "cd": cd})
	flask_lbl = _label("", 15, Color(0.9, 0.9, 0.9)); flask_lbl.position = Vector2(740, 650)
	buffs_lbl = _label("", 14, Color(0.8, 1, 0.8)); buffs_lbl.position = Vector2(20, 580)
	info = _label("", 14, Color(0.8, 0.8, 0.8)); info.position = Vector2(1000, 8); info.size = Vector2(260, 40); info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	dread_bar = _bar(Color(0.55, 0.1, 0.5)); dread_bar.position = Vector2(540, 10); dread_bar.size = Vector2(200, 10)
	var dl = _label("DREAD", 11, Color(0.8, 0.5, 0.8)); dl.position = Vector2(480, 5)
	boss_bar = _bar(Color(0.75, 0.1, 0.1)); boss_bar.position = Vector2(340, 40); boss_bar.size = Vector2(600, 18); boss_bar.visible = false
	boss_name = _label("", 18, Color(1, 0.8, 0.7)); boss_name.position = Vector2(340, 58); boss_name.size = Vector2(600, 24); boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; boss_name.visible = false
	extract = _bar(Color(1, 0.8, 0.4)); extract.position = Vector2(540, 400); extract.size = Vector2(200, 12); extract.visible = false
	stone_lbl = _label("", 18, Color(0.7, 0.8, 0.7)); stone_lbl.position = Vector2(560, 440)
	mini = TextureRect.new(); mini.position = Vector2(1070, 60); mini.size = Vector2(190, 190); mini.stretch_mode = TextureRect.STRETCH_SCALE
	mini.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mini)
	var hint = _label("WASD move · Space dodge · LMB/RMB/Q/E/R skills · 1/2 flasks · F interact · I bag · K skills · P tree · J codex · Esc menu", 12, Color(0.6, 0.6, 0.6))
	hint.position = Vector2(20, 702)

func _label(t: String, size: int, c: Color) -> Label:
	var l = Label.new(); l.text = t; l.add_theme_font_size_override("font_size", size); l.modulate = c
	l.add_theme_color_override("font_outline_color", Color.BLACK); l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l); return l

func _bar(c: Color) -> ProgressBar:
	var b = ProgressBar.new(); b.show_percentage = false; b.max_value = 1.0; b.value = 1.0
	var sb = StyleBoxFlat.new(); sb.bg_color = c
	b.add_theme_stylebox_override("fill", sb)
	var bg = StyleBoxFlat.new(); bg.bg_color = Color(0.05, 0.05, 0.06, 0.85); bg.border_color = Color(0.3, 0.3, 0.3); bg.set_border_width_all(1)
	b.add_theme_stylebox_override("background", bg)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(b); return b

func _on_toast(text: String, color: Color) -> void:
	var l = Label.new(); l.text = text; l.modulate = color
	l.add_theme_font_size_override("font_size", 16); l.autowrap_mode = TextServer.AUTOWRAP_WORD; l.custom_minimum_size = Vector2(480, 0)
	l.add_theme_color_override("font_outline_color", Color.BLACK); l.add_theme_constant_override("outline_size", 5)
	toasts.add_child(l)
	while toasts.get_child_count() > 7: toasts.get_child(0).queue_free(); toasts.remove_child(toasts.get_child(0))
	var tw = l.create_tween()
	tw.tween_interval(5.0); tw.tween_property(l, "modulate:a", 0.0, 1.0); tw.tween_callback(l.queue_free)

func _process(dt: float) -> void:
	var p: Player = Game.player
	if p == null or not is_instance_valid(p): return
	var c = Game.ch()
	life_bar.value = p.hp / p.max_hp; spirit_bar.value = p.spirit / p.max_spirit
	life_lbl.text = "%d / %d     Spirit %d / %d" % [p.hp, p.max_hp, p.spirit, p.max_spirit]
	level_lbl.text = "%s  Lv %d  %s%s" % [c.name, c.level, Data.classes[c["class"]].name, "  ☠HC" if c.hardcore else ""]
	xp_bar.value = float(c.xp) / maxf(1.0, Data.xp_for_level(c.level + 1))
	vignette.color.a = lerpf(vignette.color.a, clampf(0.5 - p.hp / p.max_hp, 0.0, 0.5) * 0.9, dt * 4.0)
	for i in 5:
		var sid = c.slots[i]
		var s = skill_btns[i]
		s.l.text = Data.skills[sid].glyph if sid != "" else ""
		s.l.modulate = Color.html(Data.skills[sid].color) if sid != "" else Color.WHITE
		var total = maxf(0.1, Data.skills[sid].get("cd", 0.1)) if sid != "" else 1.0
		s.cd.size.y = 56.0 * clampf(p.cd[i] / total, 0, 1) if p.cd[i] > 0.0 else 0.0
		s.cd.position = Vector2(0, 56 - s.cd.size.y) if false else Vector2.ZERO
	flask_lbl.text = "[1] Tonic x%d   [2] Draught x%d   Fury %d" % [p.flask_charges, p.spirit_charges, p.fury]
	var bt = []
	for b in p.buffs: bt.append("%s %.0fs" % [b.id.replace("_", " "), b.t] if b.t < 500 else b.id.replace("_", " "))
	for st in p.statuses: bt.append("<%s>" % Actor.STATUS[st].name)
	buffs_lbl.text = "  ".join(bt)
	var w = Game.world
	prompt.text = ""
	if w and w.has_method("nearest_interactable") and p.alive and not Game.paused_ui:
		var it = w.nearest_interactable()
		if it: prompt.text = "[F] " + it.prompt
	if w is Dungeon:
		var run = Game.run
		if run.is_empty(): return
		dread_bar.visible = true; dread_bar.value = run.dread / 100.0
		info.text = "%s  ·  Tier %d  ·  Kills %d\nSilver %d" % [w.road.name, w.tier, run.kills, run.silver]
		boss_bar.visible = w.boss != null and w.boss.active and w.boss.alive
		boss_name.visible = boss_bar.visible
		if boss_bar.visible:
			boss_bar.value = w.boss.hp / w.boss.max_hp; boss_name.text = w.boss.name_str + (" — INVULNERABLE" if w.boss.dmg_taken_mult < 0.2 else "")
		extract.visible = w.extract_t >= 0.0
		if extract.visible: extract.value = w.extract_t / 3.5
		_mini_t -= dt
		if _mini_t <= 0.0:
			_mini_t = 0.3
			mini.texture = ImageTexture.create_from_image(w.minimap_image())
		mini.visible = true
	else:
		dread_bar.visible = false; boss_bar.visible = false; boss_name.visible = false; extract.visible = false; mini.visible = false
		info.text = "Silver %d\nTimber %d  Iron %d  Salt %d" % [Game.profile.silver, Game.profile.mats.timber, Game.profile.mats.iron, Game.profile.mats.salt]
