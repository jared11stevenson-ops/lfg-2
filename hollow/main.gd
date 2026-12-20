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

func _ready() -> void:
	add_to_group("main")
	process_mode = Node.PROCESS_MODE_ALWAYS
	ui = CanvasLayer.new(); ui.layer = 5
	add_child(ui)
	if TouchControls.wanted():
		Game.touch = true
		var tc = TouchControls.new(); tc.main = self; add_child(tc)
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
	show_title()

# ------------------------------------------------------------------ flow
func _clear_world() -> void:
	Sfx.stop_drone()
	if world: world.queue_free(); world = null
	if hud: hud.queue_free(); hud = null
	Game.player = null; Game.world = null
	get_tree().paused = false
	Game.paused_ui = false

func show_title() -> void:
	_clear_world(); _close_panel()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	title_root = _full_panel()
	var v = VBoxContainer.new(); v.set_anchors_preset(Control.PRESET_CENTER); v.position = Vector2(-220, -200); v.custom_minimum_size = Vector2(440, 0)
	title_root.add_child(v)
	v.add_child(_lbl("ASHWICK", 72, Color(0.9, 0.75, 0.45), true))
	v.add_child(_lbl("Roads That Return", 26, Color(0.7, 0.65, 0.6), true))
	v.add_child(_lbl("", 20, Color.WHITE))
	v.add_child(_lbl("\"Every road leads out. Every road leads back.\"", 15, Color(0.6, 0.6, 0.65), true))
	v.add_child(_lbl("", 20, Color.WHITE))
	if Game.has_save():
		v.add_child(_btn("Continue", _continue))
	v.add_child(_btn("New Game", func(): Game.new_profile(); show_class_select(false)))
	v.add_child(_btn("Quit", func(): get_tree().quit()))

func _full_panel() -> Control:
	var c = ColorRect.new(); c.color = Color(0.02, 0.02, 0.03, 0.97); c.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(c); return c

func show_class_select(keep_profile: bool) -> void:
	if not keep_profile and Game.profile.is_empty(): Game.new_profile()
	if title_root: title_root.queue_free()
	title_root = _full_panel()
	var root = VBoxContainer.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.offset_left = 20; root.offset_top = 14; root.offset_right = -20
	title_root.add_child(root)
	root.add_child(_lbl("Choose your calling — classes only decide where you begin on the tree", 24, Color(0.9, 0.8, 0.6)))
	var hc = CheckBox.new(); hc.text = "Hardcore (death erases the character; the refuge endures)"
	root.add_child(hc)
	var row = HBoxContainer.new(); row.add_theme_constant_override("separation", 8)
	root.add_child(row)
	for cid in Data.class_order:
		var c = Data.classes[cid]
		var pc = PanelContainer.new(); pc.custom_minimum_size = Vector2(160, 520)
		var v = VBoxContainer.new(); pc.add_child(v)
		v.add_child(_lbl(c.name, 19, Color.html(c.color)))
		v.add_child(_lbl(c.title, 14, Color(0.7, 0.7, 0.7)))
		var d = _lbl(c.desc, 13, Color(0.85, 0.85, 0.85)); d.autowrap_mode = TextServer.AUTOWRAP_WORD; d.custom_minimum_size = Vector2(150, 0); v.add_child(d)
		var vs = _lbl(c.verse, 12, Color(0.6, 0.6, 0.5)); vs.autowrap_mode = TextServer.AUTOWRAP_WORD; vs.custom_minimum_size = Vector2(150, 0); v.add_child(vs)
		var sk = _lbl("Skills: " + ", ".join(c.skills.map(func(s): return Data.skills[s].name)), 12, Color(0.6, 0.8, 0.9)); sk.autowrap_mode = TextServer.AUTOWRAP_WORD; sk.custom_minimum_size = Vector2(150, 0); v.add_child(sk)
		v.add_child(_btn("Begin", func():
			Game.new_character(cid, "%s of Ashwick" % c.title, hc.button_pressed)
			Game.save_game()
			go_refuge(true)))
		row.add_child(pc)

func go_refuge(first: bool = false) -> void:
	_clear_world(); _close_panel()
	if title_root: title_root.queue_free(); title_root = null
	var r = Refuge.new()
	add_child(r)
	world = r
	r.build()
	hud = Hud.new(); ui.add_child(hud)
	Game.save_game()
	if first and not Game.profile.intro_seen:
		Game.profile.intro_seen = true
		show_text("Ashwick", "You do not remember arriving.\n\nThe road out of town ends where it began. The woods are never the same woods twice, and whatever lives in them is not content to stay there.\n\nEleven candles burn in the lodge window. Walk to the milepost, pick a road, and come back alive. Bring back whoever you can.\n\n[Controls] WASD move · Space dodge · LMB/RMB/Q/E/R skills · 1/2 flasks · F interact · I bag · K skills · P passive tree · J codex")

func go_run(road: Dictionary) -> void:
	_close_panel(); _clear_world()
	var d = Dungeon.new()
	add_child(d)
	world = d
	d.done_cb = _on_run_done
	d.build(road)
	hud = Hud.new(); ui.add_child(hud)

func _on_run_done(summary: Dictionary) -> void:
	_clear_world()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var p = _full_panel(); title_root = p
	var v = VBoxContainer.new(); v.set_anchors_preset(Control.PRESET_CENTER); v.position = Vector2(-300, -200); v.custom_minimum_size = Vector2(600, 0)
	p.add_child(v)
	if summary.ok:
		v.add_child(_lbl("YOU RETURNED", 48, Color(0.8, 0.9, 0.6), true))
		v.add_child(_lbl("Kills %d   Silver +%d   Items %d" % [summary.kills, summary.silver, summary.items], 20, Color.WHITE, true))
		var ms = ", ".join(summary.mats.keys().map(func(k): return "%d %s" % [summary.mats[k], Data.items.materials[k].name]))
		v.add_child(_lbl("Materials: " + (ms if ms != "" else "none"), 16, Color(0.8, 0.8, 0.8), true))
		if Game.profile.ended and Game.profile.cycle > 0 and Game.profile.bosses.get("tally_keeper", 0) > 0:
			v.add_child(_lbl("\nThe Keeper is silenced. The road leads home. A candle that was not lit before burns in the lodge window.\nThe roads return again — harder now (Cycle %d)." % Game.profile.cycle, 16, Color(1, 0.85, 0.5), true))
	else:
		if summary.get("hardcore", false):
			v.add_child(_lbl("YOU ARE STRUCK FROM THE COUNT", 40, Color(0.9, 0.2, 0.2), true))
			v.add_child(_lbl("Your character is lost. The refuge remembers.", 18, Color.WHITE, true))
		else:
			v.add_child(_lbl("YOU DIED", 56, Color(0.9, 0.2, 0.2), true))
			v.add_child(_lbl("Something carried you back to the lodge. You lost %d unsecured items and %d silver." % [summary.lost_items, summary.lost_silver], 18, Color.WHITE, true))
	v.add_child(_lbl("", 20, Color.WHITE))
	v.add_child(_btn("Return to the Refuge" if not summary.get("hardcore", false) else "Choose a new calling", func():
		title_root.queue_free(); title_root = null
		if Game.profile.char.is_empty(): show_class_select(true)
		else: go_refuge()))

# ------------------------------------------------------------------ small UI helpers
func _lbl(t: String, size: int, c: Color, center: bool = false) -> Label:
	var l = Label.new(); l.text = t; l.add_theme_font_size_override("font_size", size); l.modulate = c
	if center: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func _btn(t: String, cb: Callable) -> Button:
	var b = Button.new(); b.text = t; b.pressed.connect(func(): Sfx.play("click"); cb.call())
	return b

func _open_panel(title: String, sz: Vector2) -> VBoxContainer:
	_close_panel()
	Game.paused_ui = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var pc = PanelContainer.new()
	pc.set_anchors_preset(Control.PRESET_CENTER)
	pc.custom_minimum_size = sz
	pc.position = -sz / 2.0
	var sb = StyleBoxFlat.new(); sb.bg_color = Color(0.06, 0.05, 0.07, 0.96); sb.border_color = Color(0.5, 0.4, 0.25); sb.set_border_width_all(2); sb.set_content_margin_all(10)
	pc.add_theme_stylebox_override("panel", sb)
	if Game.touch: pc.theme = _touch_theme()
	var v = VBoxContainer.new(); pc.add_child(v)
	var top = HBoxContainer.new(); v.add_child(top)
	var tl = _lbl(title, 24, Color(0.95, 0.8, 0.5)); tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(tl)
	top.add_child(_btn("Close (Esc)", _close_panel))
	ui.add_child(pc)
	panel = pc
	return v

func _touch_theme() -> Theme:
	var t = Theme.new()
	t.default_font_size = 20
	for st in ["normal", "hover", "pressed", "disabled"]:
		var b = StyleBoxFlat.new(); b.bg_color = Color(0.16, 0.13, 0.1) if st != "pressed" else Color(0.35, 0.25, 0.12)
		b.set_corner_radius_all(6); b.content_margin_top = 12; b.content_margin_bottom = 12; b.content_margin_left = 12; b.content_margin_right = 12
		t.set_stylebox(st, "Button", b)
	t.set_constant("h_separation", "HFlowContainer", 10); t.set_constant("v_separation", "HFlowContainer", 10)
	return t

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
	var v = _open_panel(t, Vector2(620, 380))
	var r = RichTextLabel.new(); r.bbcode_enabled = true; r.text = body; r.fit_content = false; r.custom_minimum_size = Vector2(580, 280); r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(r)

func confirm(t: String, body: String, yes: Callable) -> void:
	var v = _open_panel(t, Vector2(520, 240))
	var l = _lbl(body, 17, Color.WHITE); l.autowrap_mode = TextServer.AUTOWRAP_WORD; l.custom_minimum_size = Vector2(480, 100); v.add_child(l)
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
	if panel and not e.is_action_pressed("inventory") and not e.is_action_pressed("skills") and not e.is_action_pressed("tree") and not e.is_action_pressed("codex"): return
	for pr in [["inventory", open_inventory], ["skills", open_skills], ["tree", open_tree], ["codex", open_codex]]:
		if e.is_action_pressed(pr[0]):
			if panel: _close_panel()
			else: pr[1].call()
			return

func _pause_menu() -> void:
	var v = _open_panel("Paused", Vector2(360, 260))
	v.add_child(_btn("Resume", _close_panel))
	v.add_child(_btn("Save", func(): Game.save_game(); Game.msg("Saved.")))
	if Game.world is Dungeon:
		v.add_child(_btn("Abandon the road (lose run loot)", func(): _close_panel(); Game.player.hp = 0; Game.player._die(null)))
	v.add_child(_btn("Save and quit to title", func(): Game.save_game(); show_title()))

# ------------------------------------------------------------------ inventory
func open_inventory() -> void:
	var v = _open_panel("Inventory & Equipment", Vector2(1180, 660))
	var row = HBoxContainer.new(); row.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(row)
	inv_refs = {}
	var left = VBoxContainer.new(); left.custom_minimum_size = Vector2(300, 0); row.add_child(left)
	var mid = VBoxContainer.new(); mid.custom_minimum_size = Vector2(450, 0); row.add_child(mid)
	var right = VBoxContainer.new(); right.custom_minimum_size = Vector2(390, 0); right.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(right)
	inv_refs.left = left; inv_refs.mid = mid; inv_refs.right = right
	_inv_refresh()

func _inv_refresh() -> void:
	if not panel or not inv_refs.has("left"): return
	var c = Game.ch()
	for k in ["left", "mid", "right"]:
		for ch in inv_refs[k].get_children(): ch.queue_free()
	var left: VBoxContainer = inv_refs.left
	left.add_child(_lbl("Equipped", 16, Color(0.8, 0.8, 0.6)))
	for s in Data.SLOTS:
		var it = c.equip.get(s)
		var b = Button.new(); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size = Vector2(290, 30)
		b.text = "%s: %s" % [Data.SLOT_NAMES[s], it.name if it else "—"]
		if it: b.add_theme_color_override("font_color", Items.rarity_color(it.rarity))
		b.pressed.connect(func(): cur_sel = it; sel_loc = "equip:" + s; _inv_refresh())
		left.add_child(b)
	var p: Player = Game.player
	var st = "[b]Stats[/b]\nLife %d   Spirit %d   Armor %d\nRes  Fire %d  Lightning %d  Holy %d  Void %d\nMove %.1f   Crit %.0f%%/%d%%\nWeapon DPS %.1f   Level %d   Points %d" % [p.max_hp, p.max_spirit, p.armor, p.res.fire, p.res.light, p.res.holy, p.res.void, p.move_speed, 5 + p.stats.a("crit.chance"), 150 + p.stats.a("crit.mult"), Items.dps(c.equip.get("weapon", {})) if c.equip.has("weapon") else 0.0, c.level, c.points]
	var sl = RichTextLabel.new(); sl.bbcode_enabled = true; sl.text = st; sl.fit_content = true; sl.custom_minimum_size = Vector2(290, 120); left.add_child(sl)
	var fl = []
	for fx in p.stats.flags: fl.append(str(fx).replace("_", " "))
	if not fl.is_empty():
		var fx_l = _lbl("Active effects: " + ", ".join(fl), 12, Color(1, 0.7, 0.4)); fx_l.autowrap_mode = TextServer.AUTOWRAP_WORD; fx_l.custom_minimum_size = Vector2(290, 0); left.add_child(fx_l)
	var mid: VBoxContainer = inv_refs.mid
	mid.add_child(_lbl("Bag (%d/%d)   ★ = secured (survives death)" % [c.bag.size(), Game.BAG_SIZE], 16, Color(0.8, 0.8, 0.6)))
	var gr = GridContainer.new(); gr.columns = 6; mid.add_child(gr)
	for it in c.bag:
		var b2 = Button.new(); b2.custom_minimum_size = Vector2(70, 56); b2.clip_text = true
		var nm: String = it.name
		b2.text = ("★" if it.uid in c.secured else "") + nm.substr(0, 12)
		b2.tooltip_text = nm
		b2.add_theme_color_override("font_color", Items.rarity_color(it.rarity) if it.get("kind", "gear") == "gear" else (Color(0.5, 0.7, 1) if it.kind == "verse" else Color(1, 0.85, 0.3)))
		if it.get("run", false): b2.add_theme_font_size_override("font_size", 11)
		b2.pressed.connect(func(): cur_sel = it; sel_loc = "bag"; _inv_refresh())
		gr.add_child(b2)
	var right: VBoxContainer = inv_refs.right
	var tt = RichTextLabel.new(); tt.bbcode_enabled = true; tt.fit_content = false; tt.custom_minimum_size = Vector2(380, 330); tt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(tt)
	if cur_sel == null:
		tt.text = "[color=#888]Select an item.[/color]"
		return
	var it = cur_sel
	tt.text = Items.tooltip(it) if it.get("kind", "gear") == "gear" else Items.describe_other(it)
	if it.get("kind", "gear") == "gear" and sel_loc == "bag":
		var cmp = c.equip.get(it.slot if it.slot != "ring" else "ring1")
		if cmp: tt.text += "\n\n[color=#666]— equipped —[/color]\n" + Items.tooltip(cmp)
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
		h.add_child(_btn("Destroy", func(): Game.remove_item(it); cur_sel = null; _inv_refresh()))
	elif sel_loc.begins_with("equip:"):
		h.add_child(_btn("Unequip", func(): Game.unequip(sel_loc.substr(6)); cur_sel = null; _inv_refresh()))

# ------------------------------------------------------------------ skills
func open_skills() -> void:
	var v = _open_panel("Skills & Verses", Vector2(900, 620))
	_skills_refresh(v)

func _skills_refresh(v: VBoxContainer) -> void:
	var c = Game.ch(); var p: Player = Game.player
	while v.get_child_count() > 1: v.get_child(1).queue_free()
	v.add_child(_lbl("Equipped skills (sockets: %d). Pick a known skill for each slot; verses modify the skill they're socketed in." % p.socket_count(), 14, Color(0.8, 0.8, 0.8)))
	var keys = ["LMB", "RMB", "Q", "E", "R"]
	for i in 5:
		var row = HBoxContainer.new(); v.add_child(row)
		row.add_child(_lbl(keys[i] + ":", 16, Color(0.9, 0.8, 0.5)))
		var ob = OptionButton.new(); ob.custom_minimum_size = Vector2(240, 0)
		ob.add_item("— empty —", 0)
		var sel_idx = 0
		for j in c.known.size():
			ob.add_item(Data.skills[c.known[j]].name, j + 1)
			if c.known[j] == c.slots[i]: sel_idx = j + 1
		ob.select(sel_idx)
		ob.item_selected.connect(func(idx): c.slots[i] = "" if idx == 0 else c.known[idx - 1]; _skills_refresh(v))
		row.add_child(ob)
		var sid = c.slots[i]
		if sid != "":
			var sup = Skills.supports_of(p, sid)
			var d = _lbl("%s  [%s]" % [Data.skills[sid].desc, ", ".join(Data.skills[sid].tags)], 12, Color(0.7, 0.7, 0.7)); d.autowrap_mode = TextServer.AUTOWRAP_WORD; d.custom_minimum_size = Vector2(500, 0); row.add_child(d)
			var srow = HBoxContainer.new(); v.add_child(srow)
			srow.add_child(_lbl("      sockets:", 12, Color(0.6, 0.6, 0.6)))
			for vi in c.sup.get(sid, []).size():
				var vv = c.sup[sid][vi]
				srow.add_child(_btn("✕ " + vv.name, func():
					if c.bag.size() >= Game.BAG_SIZE: Game.msg("Bag full.", Color.ORANGE); return
					c.sup[sid].remove_at(vi); c.bag.append(vv); _skills_refresh(v)))
			if sup.names.size() < c.sup.get(sid, []).size(): srow.add_child(_lbl("(some verses don't fit this skill)", 11, Color(1, 0.6, 0.4)))
	v.add_child(_lbl("\nKnown skills: " + ", ".join(c.known.map(func(s): return Data.skills[s].name)), 13, Color(0.7, 0.8, 0.9)))

# ------------------------------------------------------------------ tree
func open_tree() -> void:
	var v = _open_panel("The Tree — Points: %d" % Game.ch().points, Vector2(1200, 680))
	var tv = TreeView.new(); tv.custom_minimum_size = Vector2(1170, 500); tv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(tv)
	var info = RichTextLabel.new(); info.bbcode_enabled = true; info.custom_minimum_size = Vector2(1170, 70); info.fit_content = false
	v.add_child(info)
	tv.info = info
	tv._update_info()
	tv.changed.connect(func(): (panel.get_child(0).get_child(0).get_child(0) as Label).text = "The Tree — Points: %d" % Game.ch().points; tv._update_info())
	var h = HBoxContainer.new(); v.add_child(h)
	h.add_child(_btn("Unbind all (silver %d)" % (Game.respec_cost() * (Game.ch().alloc.size() - 1) / 3), func(): _respec(); tv.queue_redraw()))

# ------------------------------------------------------------------ codex
func open_codex() -> void:
	var v = _open_panel("Codex — %d of %d fragments" % [Game.profile.codex.size(), Data.codex.size()], Vector2(900, 600))
	var sc = ScrollContainer.new(); sc.custom_minimum_size = Vector2(860, 520); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(sc)
	var vb = VBoxContainer.new(); sc.add_child(vb)
	for id in Data.codex_order:
		if id in Game.profile.codex:
			var e = Data.codex[id]
			var r = RichTextLabel.new(); r.bbcode_enabled = true; r.fit_content = true; r.custom_minimum_size = Vector2(840, 0)
			r.text = "[b][color=#e8c88a]%s[/color][/b]  [color=#666](%s)[/color]\n%s\n" % [e.title, e.biome, e.text]
			vb.add_child(r)
	if Game.profile.codex.is_empty(): vb.add_child(_lbl("Nothing found yet. The woods keep their notes.", 15, Color(0.6, 0.6, 0.6)))

# ------------------------------------------------------------------ roads
func open_roads() -> void:
	var v = _open_panel("The Milepost — Choose a Road", Vector2(1100, 520))
	var roads = Game.gen_roads()
	var row = HBoxContainer.new(); v.add_child(row)
	for r in roads:
		var b = Data.biomes[r.biome]
		var pc = PanelContainer.new(); pc.custom_minimum_size = Vector2(350, 380)
		var vb = VBoxContainer.new(); pc.add_child(vb)
		vb.add_child(_lbl(r.name, 22, Color(0.95, 0.8, 0.5)))
		vb.add_child(_lbl("%s  ·  Tier %d  ·  Area level %d" % [b.name, r.tier, Data.area_level(r.tier, Game.profile.cycle)], 15, Color(0.8, 0.8, 0.9)))
		var d = _lbl(b.desc, 14, Color(0.7, 0.7, 0.7)); d.autowrap_mode = TextServer.AUTOWRAP_WORD; d.custom_minimum_size = Vector2(330, 0); vb.add_child(d)
		if Game.btier("tower") >= 2 or r.mods.is_empty():
			for m in r.mods: vb.add_child(_lbl("• %s: %s" % [Data.mods.road[m].name, Data.mods.road[m].desc], 13, Color(1, 0.7, 0.5)))
		else: vb.add_child(_lbl("• %d unknown modifier(s) (Watchtower II reveals)" % r.mods.size(), 13, Color(1, 0.7, 0.5)))
		if r.rumor != "" and Game.btier("tower") >= 2: vb.add_child(_lbl("Rumor: a voice calling from this road...", 13, Color(0.5, 1, 0.7)))
		if r.biome == "parish": vb.add_child(_lbl("THE PARISH — the last road.", 15, Color(1, 0.4, 0.3)))
		vb.add_child(_btn("Take this road", func(): go_run(r)))
		row.add_child(pc)
	var h = HBoxContainer.new(); v.add_child(h)
	if Game.has_survivor("scout"): h.add_child(_btn("Wren: reroll roads (40 silver)", func(): if Game.spend({"silver": 40}): Game.reroll_roads(); open_roads()))
	h.add_child(_lbl("Death costs you unsecured loot gathered on the road. Extract at the stone where you began, or after the boss.", 13, Color(0.6, 0.6, 0.6)))

# ------------------------------------------------------------------ stations
func open_station(sid: String) -> void:
	var s = Data.survivors[sid]
	var v = _open_panel("%s — %s" % [s.name, s.role], Vector2(980, 640))
	var lines = s.lines + s.get("clues", [])
	var q = _lbl("\"%s\"" % lines[Game.profile.runs % lines.size()], 15, Color(0.75, 0.75, 0.6)); q.autowrap_mode = TextServer.AUTOWRAP_WORD; q.custom_minimum_size = Vector2(940, 0); v.add_child(q)
	var body = VBoxContainer.new(); body.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(body)
	match s.service:
		"stash": _stash_ui(body)
		"forge": _forge_ui(body)
		"infirmary": _infirmary_ui(body)
		"workshop": _workshop_ui(body)
		"ritual": _ritual_ui(body)
		"lab": _lab_ui(body)
		"kitchen": _kitchen_ui(body)
		"roads":
			body.add_child(_lbl("Wren reads the roads. Reroll roads at the milepost for 40 silver. Upgrade the Watchtower (via Hob) to see modifiers and rumors.", 15, Color.WHITE))
			body.add_child(_btn("Reroll roads now (40 silver)", func(): if Game.spend({"silver": 40}): Game.reroll_roads(); Game.msg("The roads shift.")))

func _clear(n: Control) -> void:
	for ch in n.get_children(): ch.queue_free()

func _stash_ui(body: VBoxContainer) -> void:
	_clear(body)
	var c = Game.ch(); var st: Array = Game.profile.stash
	body.add_child(_lbl("Stash %d/%d — click an item to move it" % [st.size(), Game.stash_cap()], 15, Color(0.8, 0.8, 0.6)))
	var row = HBoxContainer.new(); row.size_flags_vertical = Control.SIZE_EXPAND_FILL; body.add_child(row)
	var cols = [["Bag", c.bag, st], ["Stash", st, c.bag]]
	for col in cols:
		var vb = VBoxContainer.new(); vb.custom_minimum_size = Vector2(460, 0)
		vb.add_child(_lbl(col[0], 14, Color.WHITE))
		var sc = ScrollContainer.new(); sc.custom_minimum_size = Vector2(450, 420); vb.add_child(sc)
		var gv = VBoxContainer.new(); sc.add_child(gv)
		for it in col[1].duplicate():
			var b = Button.new(); b.text = it.name; b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_color_override("font_color", Items.rarity_color(it.rarity) if it.get("kind", "gear") == "gear" else Color(0.6, 0.8, 1))
			b.tooltip_text = (Items.tooltip(it) if it.get("kind", "gear") == "gear" else Items.describe_other(it)).replace("[b]", "").replace("[/b]", "")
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
	var lv = VBoxContainer.new(); lv.custom_minimum_size = Vector2(300, 0)
	var sc = ScrollContainer.new(); sc.custom_minimum_size = Vector2(300, 440); lv.add_child(sc)
	var gv = VBoxContainer.new(); sc.add_child(gv)
	var list = []
	for s in c.equip: list.append(c.equip[s])
	for it in c.bag: if it.get("kind", "gear") == "gear": list.append(it)
	for it in list:
		var b = Button.new(); b.text = it.name; b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_color_override("font_color", Items.rarity_color(it.rarity))
		b.pressed.connect(func(): cur_sel = it; _forge_ui(body))
		gv.add_child(b)
	row.add_child(lv)
	var rv = VBoxContainer.new(); rv.custom_minimum_size = Vector2(600, 0); row.add_child(rv)
	var tt = RichTextLabel.new(); tt.bbcode_enabled = true; tt.custom_minimum_size = Vector2(600, 260); rv.add_child(tt)
	if cur_sel == null or not (cur_sel in list):
		tt.text = "[color=#888]Select an item.[/color]"; return
	var it = cur_sel
	tt.text = Items.tooltip(it)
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
	body.add_child(_btn("Buy extra tonic charge (cloth 2, silver 20)", func(): if Game.spend({"cloth": 2, "silver": 20}): Game.player.flask_charges = mini(Game.player.flask_charges + 1, Game.player.flask_max + 2)))

func _workshop_ui(body: VBoxContainer) -> void:
	_clear(body)
	body.add_child(_lbl("Hob raises the refuge. Upgrades unlock services and bonuses for everyone.", 14, Color(0.8, 0.8, 0.6)))
	var sc = ScrollContainer.new(); sc.custom_minimum_size = Vector2(940, 480); body.add_child(sc)
	var vb = VBoxContainer.new(); sc.add_child(vb)
	for bid in Data.buildings:
		var b = Data.buildings[bid]
		var t = Game.btier(bid)
		if bid != "wall" and bid != "lodge":
			var owner_ok = false
			for sid in Game.profile.survivors:
				if Data.survivors[sid].building == bid: owner_ok = true
			if not owner_ok: continue
		var row = HBoxContainer.new(); vb.add_child(row)
		var l = _lbl("%s  (tier %d/3): %s" % [b.name, t, b.tiers[clampi(t - 1, 0, 2)].effect if t > 0 else "not built"], 14, Color.WHITE); l.custom_minimum_size = Vector2(560, 0); row.add_child(l)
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
	body.add_child(_btn("Unbind the tree (respec) — %d silver" % (Game.respec_cost() * max(Game.ch().alloc.size() - 1, 0) / 3), func(): _respec()))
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
