class_name ForgeUi
extends RefCounted
## v1.0.2 depth: Osric's forge station, three tabs. "Craft" is the old panel (main._forge_ui); "Rework a line"
## rerolls one affix into a choice of three; "Sockets & shards" knocks sockets and sets relic shards (core/forge.gd).
## Phone first: item list on the left, the work on the right, buttons >= 96 px, text >= 28 px.

const LIST_W := 640.0
const WORK_W := 1240.0

static func open(main, body: VBoxContainer, tab: String = "craft") -> void:
	var nsh := Game.bag().filter(func(x): return Forge.is_shard(x)).size()
	main._tabs(body, [["craft", "Craft"], ["rework", "Rework a line"], ["sockets", "Sockets & shards" + (" (%d)" % nsh if nsh > 0 else "")]], tab, func(id): open(main, body, id))
	match tab:
		"rework": _rework(main, body)
		"sockets": _sockets(main, body)
		_: main._forge_ui(body)
	main._shrink_panel()

static func _gear_list() -> Array:
	var c = Game.ch()
	var list: Array = []
	for s in Data.SLOTS:
		if c.equip.has(s): list.append(c.equip[s])
	for it in c.bag:
		if Items.is_gear(it): list.append(it)
	return list

static func _btn(t: String, cb: Callable, w: float = WORK_W, h: float = 96.0, col: Color = UiTheme.BONE) -> Button:
	var b = Button.new(); b.text = t; b.custom_minimum_size = Vector2(w, h)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.clip_text = true; b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_theme_font_size_override("font_size", 30)
	b.add_theme_color_override("font_color", col)
	b.pressed.connect(func(): Sfx.play("click"); cb.call())
	return b

static func _note(t: String, col: Color = UiTheme.BONE_DIM, w: float = WORK_W) -> Label:
	var l = UiTheme.label(t, 28, col); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size = Vector2(w, 0)
	return l

## Left column (the items), right column (returned) inside `body`.
static func _columns(main, body: VBoxContainer, items: Array, refresh: Callable, mark: Callable) -> VBoxContainer:
	main._clear(body)
	var row = HBoxContainer.new(); row.add_theme_constant_override("separation", 26); row.size_flags_vertical = Control.SIZE_EXPAND_FILL; body.add_child(row)
	var sc = main._scroll(); sc.custom_minimum_size = Vector2(LIST_W, 600); row.add_child(sc)
	var gv = VBoxContainer.new(); gv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; gv.add_theme_constant_override("separation", 8); sc.add_child(gv)
	if items.is_empty(): gv.add_child(_note("Nothing here Osric can work.", UiTheme.BONE_DIM, LIST_W - 30))
	for it in items:
		var t: String = str(mark.call(it)) + str(it.name)
		var b = _btn(t, func(): main.cur_sel = it; refresh.call(), LIST_W - 30, 84, Items.rarity_color(str(it.rarity)))
		if it == main.cur_sel:
			b.add_theme_stylebox_override("normal", UiTheme.card_box(Items.rarity_color(str(it.rarity)), true))
		gv.add_child(b)
	# the work column scrolls on its own, so the panel never runs off a 1080 px phone screen
	var rs = main._scroll(); rs.custom_minimum_size = Vector2(WORK_W + 30, 600); row.add_child(rs)
	var rv = VBoxContainer.new(); rv.custom_minimum_size = Vector2(WORK_W, 0); rv.add_theme_constant_override("separation", 12); rs.add_child(rv)
	return rv

static func _tip(rv: VBoxContainer, it: Dictionary, h: float = 300.0) -> void:
	var tt = RichTextLabel.new(); tt.bbcode_enabled = true; tt.custom_minimum_size = Vector2(WORK_W, h)
	tt.add_theme_font_size_override("normal_font_size", 27); tt.add_theme_font_size_override("bold_font_size", 31)
	tt.text = Items.tooltip(it)
	rv.add_child(tt)

# ------------------------------------------------------------------ rework one line
static func _rework(main, body: VBoxContainer) -> void:
	var items := _gear_list().filter(func(x): return str(x.rarity) in ["magic", "rare"] and not x.get("mods", []).is_empty())
	var refresh := func(): open(main, body, "rework")
	var rv := _columns(main, body, items, refresh, func(x): return "◈ " if x.has("forge_offer") else "")
	if Game.btier("forge") < Forge.MIN_TIER:
		rv.add_child(_note("Osric needs a better forge for this. Upgrade the Forge to tier II (Hob, at the workshop).", UiTheme.GOLD)); return
	if main.cur_sel == null or not (main.cur_sel in items):
		rv.add_child(_note("Pick a magic or rare item. Osric will rework one of its lines and show you three ways it could come out. You keep the one you like, or the line you had.\nEach rework of the same piece costs half again as much.")); return
	var it: Dictionary = main.cur_sel
	_tip(rv, it, 210)
	var off = it.get("forge_offer")
	if typeof(off) == TYPE_DICTIONARY:
		var idx := int(off.get("idx", 0))
		var old_t := Items.mod_text(it.mods[idx].mods[0]) if idx < it.mods.size() else "?"
		rv.add_child(_note("Osric holds the piece up to the fire. \"It could go any of these ways.\"", Color(0.9, 0.82, 0.62)))
		var opts: Array = off.get("opts", [])
		for k in opts.size():
			var o: Dictionary = opts[k]
			var lines: Array = []
			for m in o.mods: lines.append(Items.mod_text(m))
			var kk = k
			rv.add_child(_btn("Take:  %s  (T%d)" % [", ".join(lines), int(o.get("tier", 1))], func(): Forge.take_offer(it, kk); Sfx.play("slam", -8); refresh.call(), WORK_W, 96, Color(0.6, 0.78, 1)))
		rv.add_child(_btn("Keep the old line:  " + old_t, func(): Forge.take_offer(it, -1); refresh.call(), WORK_W, 90, UiTheme.BONE_DIM))
		return
	var cost := Forge.reforge_cost(it)
	rv.add_child(_note("Rework one line  ·  " + Game.cost_text(cost), UiTheme.GOLD))
	for i in it.mods.size():
		var a: Dictionary = it.mods[i]
		var ii = i
		var b = _btn("Rework:  " + ", ".join(a.mods.map(func(m): return Items.mod_text(m))), func():
			var why := Forge.reforge_affix(it, ii, Game.rng)
			if why != "": Game.msg(why, Color.ORANGE)
			else: Sfx.play("slam", -8)
			refresh.call(), WORK_W, 90, Color(0.6, 0.72, 0.95))
		b.disabled = not Game.can_afford(cost)
		rv.add_child(b)

# ------------------------------------------------------------------ sockets and shards
static func _sockets(main, body: VBoxContainer) -> void:
	var items := _gear_list().filter(func(x): return Forge.max_sockets(x) > 0)
	var refresh := func(): open(main, body, "sockets")
	var rv := _columns(main, body, items, refresh, func(x): return "◆ " if Forge.sockets(x) > 0 else "")
	var shards: Array = Game.bag().filter(func(x): return Forge.is_shard(x))
	if Game.btier("forge") < Forge.MIN_TIER:
		rv.add_child(_note("Osric needs a better forge to cut sockets. Upgrade the Forge to tier II (Hob, at the workshop).", UiTheme.GOLD))
	if main.cur_sel == null or not (main.cur_sel in items):
		rv.add_child(_note("Pick a weapon or a piece of armour. Osric can cut a socket into it (two for two-handed weapons and chests) and set a relic shard in each.\nShards drop from elites and bosses and turn up by the wayside. You carry %d." % shards.size()))
		for s in shards: rv.add_child(_note("◆ " + str(s.name) + ": " + str(Forge.shard_def(str(s.id)).get("desc", "")), Forge.shard_color(str(s.id)).lerp(UiTheme.BONE, 0.3)))
		return
	var it: Dictionary = main.cur_sel
	_tip(rv, it, 210)
	var arr: Array = it.get("shards", [])
	for i in Forge.sockets(it):
		var sid := str(arr[i]) if i < arr.size() else ""
		if sid != "":
			var ii = i
			rv.add_child(_btn("Pry out %s  ·  %s" % [Forge.shard_def(sid).get("name", sid), Game.cost_text(Forge.pry_cost(it))], func():
				var why := Forge.pry_shard(it, ii)
				if why != "": Game.msg(why, Color.ORANGE)
				refresh.call(), WORK_W, 90, Forge.shard_color(sid)))
	if Forge.sockets(it) < Forge.max_sockets(it):
		var cost := Forge.socket_cost(it)
		var b = _btn("Cut a socket (%d of %d)  ·  %s" % [Forge.sockets(it) + 1, Forge.max_sockets(it), Game.cost_text(cost)], func():
			var why := Forge.add_socket(it)
			if why != "": Game.msg(why, Color.ORANGE)
			else: Sfx.play("slam", -6); Game.msg("Osric cuts a socket into %s." % it.name, UiTheme.GOLD)
			refresh.call(), WORK_W, 96, UiTheme.GOLD)
		b.disabled = Forge.can_socket(it) != "" or not Game.can_afford(cost)
		rv.add_child(b)
	if Forge.free_socket(it) >= 0:
		if shards.is_empty(): rv.add_child(_note("An empty socket. You carry no shards."))
		for s in shards:
			var sh: Dictionary = s
			rv.add_child(_btn("Set %s:  %s" % [sh.name, Forge.shard_def(str(sh.id)).get("desc", "")], func():
				var why := Forge.set_shard(it, sh)
				if why != "": Game.msg(why, Color.ORANGE)
				else: Sfx.play("slam", -10, 1.3)
				refresh.call(), WORK_W, 96, Forge.shard_color(str(sh.id)).lerp(UiTheme.BONE, 0.2)))
