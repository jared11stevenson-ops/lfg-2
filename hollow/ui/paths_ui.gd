class_name PathsUi
extends RefCounted
## v1.0.3 Paths menus: the two-card Path choice (phone sized, 2340x1080), the Path card on the Skills panel (with the
## refuge's change for silver), the line on the character sheet and a watcher that opens the choice card when a
## character reaches level 12 (or loads an old save above it) at a calm moment.

const CARD_W := 1010.0

# ------------------------------------------------------------------ watcher (main._ready hook)
static func attach(main) -> void:
	if main == null or main.has_node("PathsWatch"): return
	var w := Watch.new()
	w.name = "PathsWatch"
	w.main = main
	main.add_child(w)

class Watch extends Node:
	var main
	var _acc := 0.0
	var _calm := 0.0
	var _later_world := 0   # "Later" on the card: not again until the next area

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _process(dt: float) -> void:
		_acc += dt
		if _acc < 0.5: return
		var step := _acc
		_acc = 0.0
		if main == null or not is_instance_valid(main) or Game.autotest or Game.profile.is_empty(): return
		if not Paths.pending(): _calm = 0.0; return
		var p = Game.player
		if p == null or not is_instance_valid(p) or not p.alive or p.bot: _calm = 0.0; return
		if main.world == null or not is_instance_valid(main.world): return
		if _later_world == main.world.get_instance_id(): return
		var busy: bool = main.panel != null or Game.paused_ui or (main.story and main.story.dialogue.active())
		if busy or p.cast_slot >= 0: _calm = 0.0; return
		var fighting: bool = not Game.run.is_empty() and p.in_combat_t < 5.0
		if not fighting and not Game.run.is_empty():
			for e in get_tree().get_nodes_in_group("enemies"):
				if e is Enemy and e.alive and e.aware and e.global_position.distance_to(p.global_position) < 22.0: fighting = true; break
		if fighting: _calm = 0.0; return
		_calm += step
		if _calm >= 1.5:
			_calm = 0.0
			PathsUi.open(main)

	func later() -> void:
		if main and is_instance_valid(main) and main.world and is_instance_valid(main.world): _later_world = main.world.get_instance_id()

# ------------------------------------------------------------------ the choice card
static func open(main, refresh: Callable = Callable()) -> void:
	var c: Dictionary = Game.ch()
	var cls: String = str(c.get("class", ""))
	var ids: Array = Paths.for_calling(cls)
	if ids.size() < 2: return
	var cl: Dictionary = Data.classes.get(cls, {})
	var v: VBoxContainer = main._open_panel("Choose your Path", Vector2(1260, 740))
	v.add_theme_constant_override("separation", 10)
	var sub = UiTheme.label("Level %d. %s stands where the road forks. Each Path reworks two of your skills and, at level %d, grants a last gift. Change it later at the refuge for %d silver." % [maxi(int(c.get("level", 1)), Paths.unlock_level()), cl.get("name", "The calling"), Paths.capstone_level(), Paths.change_cost(c)], 26, UiTheme.BONE_DIM)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; sub.custom_minimum_size = Vector2(CARD_W * 2.0 + 40.0, 0)
	v.add_child(sub)
	var row = HBoxContainer.new(); row.add_theme_constant_override("separation", 36); row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(row)
	for pid in ids: row.add_child(_card(main, pid, refresh))
	# "Later" sits in the title bar, beside the close button (no footer: the two cards get the height)
	var later = MasteryUi._pill_btn("Later", UiTheme.ASH, false)
	later.custom_minimum_size = Vector2(240, 88)
	later.pressed.connect(func():
		Sfx.play("click")
		var w = main.get_node_or_null("PathsWatch")
		if w: w.later()
		main._close_panel()
		if refresh.is_valid(): main.open_skills())
	var top: HBoxContainer = v.get_child(0)
	top.add_child(later)
	top.move_child(later, top.get_child_count() - 2)

static func _card(main, pid: String, refresh: Callable) -> Control:
	var d: Dictionary = Paths.get_def(pid)
	var col := Color.html(str(d.get("color", "#c9a45a")))
	var pc = PanelContainer.new()
	pc.custom_minimum_size = Vector2(CARD_W, 0)
	pc.add_theme_stylebox_override("panel", UiTheme.card_box(col, true))
	var v = VBoxContainer.new(); v.add_theme_constant_override("separation", 8); pc.add_child(v)
	var top = HBoxContainer.new(); top.add_theme_constant_override("separation", 20); v.add_child(top)
	var ic = Control.new(); ic.custom_minimum_size = Vector2(112, 112)
	ic.draw.connect(func():
		Widgets.disc(ic, Vector2(56, 56), 50, Color(col, 0.18), col.lerp(UiTheme.GOLD, 0.4), 4.0)
		Icons.draw(ic, str(d.get("icon", "rune")), Vector2(56, 56), 32, col.lightened(0.35)))
	top.add_child(ic)
	var tv = VBoxContainer.new(); tv.add_theme_constant_override("separation", 0); tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(tv)
	tv.add_child(UiTheme.title_label(str(d.name), 46, UiTheme.GOLD))
	var vl = UiTheme.label(str(d.get("verse", "")), 22, col.lerp(UiTheme.BONE_DIM, 0.45))
	vl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; vl.custom_minimum_size = Vector2(CARD_W - 190, 0); tv.add_child(vl)
	var ln = UiTheme.label(str(d.get("line", "")), 27, UiTheme.BONE)
	ln.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; ln.custom_minimum_size = Vector2(CARD_W - 50, 0)
	v.add_child(ln)
	for sid in d.get("skills", {}):
		var o: Dictionary = d.skills[sid]
		var sk: Dictionary = Data.skills.get(sid, {})
		var box = PanelContainer.new()
		var sb = UiTheme.card_box(Color(col, 0.6), false); sb.border_width_left = 6; sb.border_color = Color.html(sk.get("color", "#c9a45a"))
		box.add_theme_stylebox_override("panel", sb)
		v.add_child(box)
		var bv = VBoxContainer.new(); bv.add_theme_constant_override("separation", 2); box.add_child(bv)
		bv.add_child(UiTheme.label("%s  →  %s" % [sk.get("name", sid), o.get("name", "")], 28, UiTheme.GOLD))
		var dl = UiTheme.label(str(o.get("desc", "")), 24, UiTheme.BONE_DIM)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; dl.custom_minimum_size = Vector2(CARD_W - 90, 0)
		bv.add_child(dl)
	var cap: Dictionary = d.get("capstone", {})
	var ch = UiTheme.label("At level %d — %s" % [Paths.capstone_level(), cap.get("name", "")], 26, col.lightened(0.3))
	v.add_child(ch)
	var cd = UiTheme.label(str(cap.get("desc", "")), 24, UiTheme.BONE_DIM)
	cd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; cd.custom_minimum_size = Vector2(CARD_W - 50, 0)
	v.add_child(cd)
	var sp = Control.new(); sp.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(sp)
	var b = MasteryUi._pill_btn("Walk the %s Path" % str(d.name).trim_prefix("The "), UiTheme.GOLD, true)
	b.custom_minimum_size = Vector2(520, 100)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func(): choose(main, pid, refresh))
	v.add_child(b)
	return pc

static func choose(main, pid: String, refresh: Callable = Callable()) -> void:
	var c: Dictionary = Game.ch()
	if not Paths.choose(c, pid): return
	var d: Dictionary = Paths.get_def(pid)
	var col := Color.html(str(d.get("color", "#f0d080")))
	Sfx.play("branch_pick", -2)
	Game.msg("You walk the %s Path." % str(d.name).trim_prefix("The "), Color(1, 0.86, 0.45))
	var p = Game.player
	if p and is_instance_valid(p):
		p.recalc()
		if not Mastery.fx("rank_up", [p.global_position, col]):
			Fx.ring(p.global_position, 2.6, col, 0.6)
			Fx.burst(p.global_position + Vector3(0, 1.2, 0), col, 18, 4, 0.7)
	if Game.run.is_empty(): Game.save_game()
	main._close_panel()
	if refresh.is_valid(): main.open_skills()

# ------------------------------------------------------------------ the Skills panel (path display)
## The Path card at the top of the Skills panel: choose / chosen (+ what it changes) / change at the refuge.
static func strip(main, refresh: Callable) -> Control:
	var c: Dictionary = Game.ch()
	var pid := Paths.path_of(c)
	var pc = PanelContainer.new()
	var col := UiTheme.GOLD
	if pid != "": col = Color.html(str(Paths.get_def(pid).get("color", "#c9a45a")))
	var sb = UiTheme.card_box(col.darkened(0.15), pid == "" and Paths.pending(c)); sb.border_width_left = 8; sb.border_color = col
	pc.add_theme_stylebox_override("panel", sb)
	var row = HBoxContainer.new(); row.add_theme_constant_override("separation", 22); pc.add_child(row)
	var tv = VBoxContainer.new(); tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tv.add_theme_constant_override("separation", 2); row.add_child(tv)
	if pid == "":
		if Paths.pending(c):
			tv.add_child(UiTheme.label("PATH  ·  a fork in the road", 24, UiTheme.GOLD))
			var names: Array = Paths.for_calling(str(c.get("class", ""))).map(func(x): return str(Paths.get_def(x).name))
			var l = UiTheme.label("Choose between %s." % " and ".join(names), 28, UiTheme.BONE); tv.add_child(l)
			var b = MasteryUi._pill_btn("Choose your Path", UiTheme.GOLD, true)
			b.custom_minimum_size = Vector2(400, 92)
			b.pressed.connect(func(): Sfx.play("click"); open(main, refresh))
			row.add_child(b)
		else:
			tv.add_child(UiTheme.label("PATH", 24, UiTheme.BONE_DIM))
			tv.add_child(UiTheme.label("At level %d your calling chooses a Path." % Paths.unlock_level(), 26, UiTheme.BONE_DIM))
		return pc
	var d: Dictionary = Paths.get_def(pid)
	tv.add_child(UiTheme.label("PATH  ·  %s" % str(d.name).to_upper(), 26, col.lightened(0.3)))
	var parts: Array = []
	for sid in d.get("skills", {}): parts.append("%s → %s" % [Data.skills.get(sid, {}).get("name", sid), d.skills[sid].get("name", "")])
	var l2 = UiTheme.label("   ·   ".join(parts), 26, UiTheme.BONE); l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l2.custom_minimum_size = Vector2(1150, 0)
	tv.add_child(l2)
	var cap: Dictionary = d.get("capstone", {})
	var got := Paths.has_capstone(c)
	var cl = UiTheme.label(("%s: %s" if got else "Level %d: %s") % ([cap.get("name", ""), cap.get("desc", "")] if got else [Paths.capstone_level(), cap.get("name", "")]), 24, UiTheme.GOLD if got else UiTheme.BONE_DIM)
	cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; cl.custom_minimum_size = Vector2(1150, 0)
	tv.add_child(cl)
	if Game.run.is_empty():
		var cost := Paths.change_cost(c)
		var cb = MasteryUi._pill_btn("Change Path  (%d silver)" % cost, UiTheme.ASH, false)
		cb.custom_minimum_size = Vector2(400, 92)
		cb.disabled = int(Game.profile.get("silver", 0)) < cost
		cb.pressed.connect(func():
			Sfx.play("click")
			main.confirm("Change your Path?", "Leave the %s Path for %d silver and choose again." % [str(d.name).trim_prefix("The "), cost], func():
				var why := Paths.unchoose(c)
				if why != "": Game.msg(why, Color.ORANGE); main.open_skills(); return
				if Game.player: Game.player.recalc()
				open(main, refresh)))
		row.add_child(cb)
	return pc

## One line under a skill's description: what the Path does to it ("" if nothing).
static func skill_note(sid: String) -> String:
	var o: Dictionary = Paths.skill_change(sid)
	if o.is_empty(): return ""
	return "%s:  %s" % [o.get("name", ""), o.get("desc", "")]

## The Path on the character sheet (inventory stats card), BBCode.
static func sheet_line() -> String:
	var c: Dictionary = Game.ch()
	var pid := Paths.path_of(c)
	if pid == "":
		return "\n[color=#999]Path[/color] %s" % ("[color=#e8b054]choose one (Skills)[/color]" if Paths.pending(c) else "at level %d" % Paths.unlock_level())
	var d: Dictionary = Paths.get_def(pid)
	var s := "\n[color=#999]Path[/color] [color=%s]%s[/color]" % [str(d.get("color", "#e8b054")), str(d.name)]
	if Paths.has_capstone(c): s += "  [color=#999]·[/color] %s" % str(d.capstone.name)
	return s
