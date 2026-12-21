class_name QuestLog
extends RefCounted
## v0.7 quest UI, built into main's standard panel (main._open_panel) so pause, close and Esc behave like
## every other panel: Quest Log (Active / Finished / Bounties), the quest offer card after a townsfolk scene
## (Accept / Not now), the turn-in reward card, and the refuge notice board (bounties + claims).
## Phone first: 2340x1080, thumb-sized buttons (>= 88 px tall), text >= 26 px.

const CARD_W := 1880.0

static func _col(npc: String) -> Color:
	return Color.html(str(Quests.folk().get(npc, Data.survivors.get(npc, {})).get("color", "#c9a45a"))).lerp(UiTheme.GOLD, 0.35).lightened(0.1)

static func _wrap(l: Label, w: float) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(w, 0)
	return l

static func _button(t: String, cb: Callable, primary: bool = false, w: float = 360.0) -> Button:
	var b = Button.new(); b.text = t
	b.custom_minimum_size = Vector2(w, 96)
	b.add_theme_font_override("font", UiTheme.serif())
	b.add_theme_font_size_override("font_size", 38)
	if primary:
		var n = UiTheme.pill_box(Color(0.32, 0.2, 0.07, 0.95), UiTheme.GOLD, 26, 30, 10)
		var h = n.duplicate(); h.bg_color = Color(0.46, 0.28, 0.09, 1.0)
		for s in ["normal", "focus"]: b.add_theme_stylebox_override(s, n)
		b.add_theme_stylebox_override("hover", h); b.add_theme_stylebox_override("pressed", h)
		b.add_theme_color_override("font_color", Color(1, 0.9, 0.64))
	b.pressed.connect(func(): Sfx.play("click"); cb.call())
	return b

static func reward_text(rw: Dictionary) -> String:
	var parts: Array = []
	if rw.has("silver"):
		var sv = int(rw.silver) + int(rw.silver) * (int(Game.profile.get("tier_max", 1)) - 1) / 4
		parts.append("%d silver" % sv)
	for k in rw.get("mats", {}):
		parts.append("%d %s" % [int(rw.mats[k]), str(Data.items.materials.get(k, {}).get("name", k)).to_lower()])
	if int(rw.get("tomes", 0)) > 0: parts.append("%d mastery tome%s" % [int(rw.tomes), "s" if int(rw.tomes) > 1 else ""])
	if str(rw.get("unique", "")) != "" and Data.items.uniques.has(rw.unique): parts.append("Unique: " + str(Data.items.uniques[rw.unique].name))
	if str(rw.get("lore", "")) != "": parts.append("a lore page")
	return "  ·  ".join(parts)

## A thin gold progress bar.
static func _bar(have: int, need: int, col: Color, w: float = 520.0) -> Control:
	var c = Control.new(); c.custom_minimum_size = Vector2(w, 16)
	c.draw.connect(func():
		var s = c.size
		c.draw_style_box(UiTheme.pill_box(Color(0, 0, 0, 0.55), Color(col, 0.35), 8, 0, 0), Rect2(Vector2.ZERO, s))
		var f = clampf(float(have) / maxf(float(need), 1.0), 0.0, 1.0)
		if f > 0.0: c.draw_style_box(UiTheme.pill_box(Color(col, 0.9), Color(0, 0, 0, 0), 8, 0, 0), Rect2(Vector2(2, 2), Vector2((s.x - 4) * f, s.y - 4))))
	return c

# ------------------------------------------------------------------ Quest Log
static func open(main, tab: String = "active") -> void:
	Quests.ensure()
	var v = main._open_panel("Quest Log", Vector2(1120, 740))
	var body = VBoxContainer.new(); body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	v.add_child(body)
	_log_tab(main, body, tab)

static func _log_tab(main, body: VBoxContainer, tab: String) -> void:
	var na = Quests.st().active.size()
	var nd = Quests.st().done.size()
	var nb = Quests.claimable()
	main._tabs(body, [["active", "Active (%d)" % na], ["done", "Finished (%d)" % nd], ["bounties", "Bounties" + (" (%d!)" % nb if nb > 0 else "")]], tab, func(id): _log_tab(main, body, id))
	main._clear(body)
	var sc = main._scroll(); sc.custom_minimum_size = Vector2(CARD_W + 40, 640); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(sc)
	var list = VBoxContainer.new(); list.add_theme_constant_override("separation", 16); list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	match tab:
		"done": _done_list(list)
		"bounties": _bounty_list(main, list, false)
		_: _active_list(main, body, list)
	main._shrink_panel()

static func _empty(list: VBoxContainer, t: String) -> void:
	var el = UiTheme.label(t, UiTheme.FS_H2, UiTheme.BONE_DIM)
	el.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; el.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_wrap(el, CARD_W); el.custom_minimum_size.y = 300
	list.add_child(el)

static func _active_list(main, body: VBoxContainer, list: VBoxContainer) -> void:
	var defs = Quests.active_defs()
	if defs.is_empty():
		_empty(list, "No errands. The townsfolk of Ashwick are waiting past the east gate of the refuge.")
		return
	var tracked: String = Quests.st().tracked
	for d in defs:
		var col = _col(d.npc)
		var card = PanelContainer.new()
		var sb = UiTheme.card_box(col.darkened(0.3), d.id == tracked)
		sb.border_width_left = 8; sb.border_color = col
		sb.content_margin_left = 36; sb.content_margin_right = 28; sb.content_margin_top = 20; sb.content_margin_bottom = 20
		card.add_theme_stylebox_override("panel", sb)
		var row = HBoxContainer.new(); row.add_theme_constant_override("separation", 28); card.add_child(row)
		var cv = VBoxContainer.new(); cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cv.add_theme_constant_override("separation", 6)
		row.add_child(cv)
		var top = HBoxContainer.new(); cv.add_child(top)
		var tl = UiTheme.title_label(d.title, 42, Color(0.95, 0.82, 0.56)); top.add_child(tl)
		var who = UiTheme.label("   %s · %s" % [Quests.folk_name(d.npc), str(Quests.folk().get(d.npc, Data.survivors.get(d.npc, {})).get("role", ""))], 26, col.lerp(UiTheme.BONE_DIM, 0.5))
		who.size_flags_vertical = Control.SIZE_SHRINK_CENTER; top.add_child(who)
		cv.add_child(_wrap(UiTheme.label(str(d.brief), UiTheme.FS_BODY, UiTheme.BONE), 1350))
		if str(d.get("sub", "")) != "": cv.add_child(UiTheme.label(str(d.sub), 26, UiTheme.BONE_DIM))
		var pr = HBoxContainer.new(); pr.add_theme_constant_override("separation", 20); cv.add_child(pr)
		var pg = Quests.progress(d)
		var ready = Quests.is_ready(d.id)
		var bar = _bar(pg[0], pg[1], UiTheme.GOLD if not ready else UiTheme.TEAL); bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pr.add_child(bar)
		pr.add_child(UiTheme.label(Quests.progress_text(d), 28, UiTheme.TEAL if ready else UiTheme.GOLD))
		cv.add_child(UiTheme.label("Reward: " + reward_text(d.get("reward", {})), 24, UiTheme.BONE_DIM))
		var side = VBoxContainer.new(); side.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_child(side)
		if d.id == tracked:
			var tk = UiTheme.label("◆ TRACKED", 28, UiTheme.GOLD); tk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; tk.custom_minimum_size = Vector2(300, 0)
			side.add_child(tk)
		else:
			var qid: String = d.id
			side.add_child(_button("Track", func(): Quests.track(qid); _log_tab(main, body, "active"), false, 300))
		list.add_child(card)

static func _done_list(list: VBoxContainer) -> void:
	var defs = Quests.done_defs()
	if defs.is_empty():
		_empty(list, "Nothing finished yet.")
		return
	defs.reverse()
	for d in defs:
		var col = _col(d.npc)
		var card = PanelContainer.new()
		var sb = UiTheme.card_box(Color(col, 0.4), false); sb.border_width_left = 6; sb.border_color = Color(col, 0.6)
		sb.content_margin_left = 32
		card.add_theme_stylebox_override("panel", sb)
		var row = HBoxContainer.new(); row.add_theme_constant_override("separation", 24); card.add_child(row)
		var chk = Control.new(); chk.custom_minimum_size = Vector2(48, 48); chk.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chk.draw.connect(func():
			chk.draw_circle(Vector2(24, 24), 20, Color(UiTheme.GOLD, 0.85), true, -1.0, true)
			chk.draw_polyline(PackedVector2Array([Vector2(14, 25), Vector2(21, 32), Vector2(34, 17)]), Color(0.1, 0.06, 0.02), 4.0, true))
		row.add_child(chk)
		var cv = VBoxContainer.new(); cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(cv)
		cv.add_child(UiTheme.title_label(d.title, 36, Color(UiTheme.BONE, 0.85)))
		var lore: String = str(d.get("reward", {}).get("lore", ""))
		var lt = ""
		if lore != "" and Data.codex.has(lore): lt = "   ·   Codex: " + str(Data.codex[lore].title)
		cv.add_child(UiTheme.label(Quests.folk_name(d.npc) + lt, 26, UiTheme.BONE_DIM))
		list.add_child(card)

# ------------------------------------------------------------------ bounties (log tab + board)
static func _bounty_list(main, list: VBoxContainer, at_board: bool) -> void:
	var b = Quests.st().bounties
	var head = UiTheme.label("This week's bounties. New notices in %d road%s." % [int(b.refresh_in), "" if int(b.refresh_in) == 1 else "s"], 28, UiTheme.BONE_DIM)
	list.add_child(head)
	var row = HBoxContainer.new(); row.add_theme_constant_override("separation", 22); list.add_child(row)
	for e in Quests.bounties():
		row.add_child(_bounty_card(main, e, at_board, list))

static func _bounty_card(main, e: Dictionary, at_board: bool, list: VBoxContainer) -> Control:
	var pc = PanelContainer.new(); pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; pc.custom_minimum_size = Vector2(590, 560)
	var paper = Color(0.86, 0.8, 0.66) if not e.claimed else Color(0.5, 0.47, 0.42)
	var sb = UiTheme.panel_box(Color(0.16, 0.13, 0.1, 0.97), Color(paper, 0.5), 10, 2, 26, 12)
	pc.add_theme_stylebox_override("panel", sb)
	var v = VBoxContainer.new(); v.add_theme_constant_override("separation", 10); pc.add_child(v)
	# a nail and a torn top edge, drawn
	var deco = Control.new(); deco.custom_minimum_size = Vector2(0, 34)
	deco.draw.connect(func():
		var w = deco.size.x
		deco.draw_circle(Vector2(w * 0.5, 14), 9, Color(0.35, 0.33, 0.3), true, -1.0, true)
		deco.draw_circle(Vector2(w * 0.5 - 2, 12), 3, Color(0.7, 0.68, 0.62), true, -1.0, true)
		var kind_t = {"elite": "WANTED", "clear": "ROAD CLEARING", "dread": "LINGER"}.get(str(e.kind), "NOTICE")
		Widgets.text(deco, Vector2(0, 28), kind_t, 22, Color(UiTheme.BLOOD.lightened(0.3), 0.9), HORIZONTAL_ALIGNMENT_LEFT, -1, null, 0)
		Widgets.text(deco, Vector2(0, 28), "TIER %d" % int(e.get("tier", 1)), 22, Color(UiTheme.BONE_DIM, 0.8), HORIZONTAL_ALIGNMENT_RIGHT, w, null, 0))
	v.add_child(deco)
	var tl = UiTheme.title_label(str(e.title), 40, Color(0.98, 0.86, 0.6) if not e.claimed else UiTheme.ASH)
	_wrap(tl, 520); v.add_child(tl)
	v.add_child(_wrap(UiTheme.label(str(e.desc), 28, UiTheme.BONE if not e.claimed else UiTheme.ASH), 520))
	var nt = UiTheme.label("\"%s\"" % str(e.get("notice", "")), 24, Color(UiTheme.BONE_DIM, 0.8))
	_wrap(nt, 520); v.add_child(nt)
	var sp = Control.new(); sp.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(sp)
	v.add_child(_wrap(UiTheme.label(reward_text(e.reward), 26, UiTheme.GOLD), 520))
	if e.claimed:
		v.add_child(UiTheme.title_label("CLAIMED", 36, UiTheme.ASH))
	elif e.done:
		if at_board:
			var bid: String = e.id
			v.add_child(_button("Claim", func():
				var got = Quests.claim_bounty(bid)
				if not got.is_empty(): reward(main, got, func(): open_board(main)), true, 520))
		else:
			v.add_child(UiTheme.label("Done · claim it at the refuge board", 28, UiTheme.TEAL))
	else:
		v.add_child(UiTheme.label("Open", 28, UiTheme.BONE_DIM))
	return pc

## The refuge notice board: bounties to claim, plus the way into the codex and the log.
static func open_board(main) -> void:
	Quests.ensure()
	var v = main._open_panel("The Notice Board", Vector2(1120, 740))
	var list = VBoxContainer.new(); list.add_theme_constant_override("separation", 16); list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(list)
	_bounty_list(main, list, true)
	var h = HBoxContainer.new(); h.add_theme_constant_override("separation", 20); h.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(h)
	h.add_child(_button("Quest Log", func(): open(main), false, 380))
	h.add_child(_button("Codex", func(): main.open_codex(), false, 380))

# ------------------------------------------------------------------ offer + reward cards
## After a townsfolk asks: the quest card with Accept / Not now.
static func offer(main, d: Dictionary, on_accept: Callable = Callable()) -> void:
	var col = _col(d.npc)
	var v = main._open_panel("%s asks" % Quests.folk_name(d.npc), Vector2(900, 380))
	var card = PanelContainer.new()
	var sb = UiTheme.card_box(col.darkened(0.25), false); sb.border_width_left = 10; sb.border_color = col
	sb.content_margin_left = 44; sb.content_margin_top = 26; sb.content_margin_bottom = 26; sb.content_margin_right = 36
	card.add_theme_stylebox_override("panel", sb); v.add_child(card)
	var cv = VBoxContainer.new(); cv.add_theme_constant_override("separation", 12); card.add_child(cv)
	var kind_t = {"kill": "HUNT", "fetch": "FIND", "reach": "SEEK", "talk": "ERRAND", "siege": "HOLD", "read": "READ", "give": "BRING"}.get(str(d.kind), "TASK")
	cv.add_child(UiTheme.label("%s  ·  %d OF 3" % [kind_t, int(d.step)], 24, col))
	cv.add_child(UiTheme.title_label(d.title, 56, Color(0.96, 0.84, 0.58)))
	cv.add_child(_wrap(UiTheme.label(str(d.brief), UiTheme.FS_H2, UiTheme.BONE), 1400))
	if str(d.get("sub", "")) != "": cv.add_child(UiTheme.label(str(d.sub), 28, UiTheme.BONE_DIM))
	var rl = UiTheme.label("Reward: " + reward_text(d.get("reward", {})), 28, UiTheme.GOLD)
	cv.add_child(_wrap(rl, 1400))
	var h = HBoxContainer.new(); h.add_theme_constant_override("separation", 24); h.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(h)
	var qid: String = d.id
	h.add_child(_button("Not now", func(): main._close_panel(), false, 340))
	h.add_child(_button("Accept", func():
		main._close_panel()
		Quests.accept(qid)
		if on_accept.is_valid(): on_accept.call(), true, 420))

## The reward card after a turn-in or bounty claim. `got` is Quests.grant()'s summary.
static func reward(main, got: Dictionary, then: Callable = Callable()) -> void:
	var v = main._open_panel(str(got.get("title", "Reward")), Vector2(900, 560))
	var head = UiTheme.label("COMPLETE", 28, UiTheme.GOLD); v.add_child(head)
	var row = HBoxContainer.new(); row.add_theme_constant_override("separation", 22); v.add_child(row)
	var chips: Array = []
	if int(got.get("silver", 0)) > 0: chips.append(["coin", "+%d" % int(got.silver), "Silver"])
	for k in got.get("mats", {}): chips.append(["bag", "+%d" % int(got.mats[k]), str(Data.items.materials.get(k, {}).get("name", k))])
	if int(got.get("tomes", 0)) > 0: chips.append(["codex", "+%d" % int(got.tomes), "Mastery tome"])
	if int(got.get("xp", 0)) > 0: chips.append(["skills", "+%d" % int(got.xp), "Experience"])
	for c in chips:
		var pc = PanelContainer.new(); pc.custom_minimum_size = Vector2(250, 190)
		pc.add_theme_stylebox_override("panel", UiTheme.card_box(UiTheme.GOLD_DIM, false))
		var cv = VBoxContainer.new(); cv.alignment = BoxContainer.ALIGNMENT_CENTER; pc.add_child(cv)
		var ic = main._icon_ctl(c[0], UiTheme.GOLD, 70); ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; cv.add_child(ic)
		var vl = UiTheme.title_label(c[1], 44, UiTheme.BONE); vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; cv.add_child(vl)
		var nl = UiTheme.label(c[2], 24, UiTheme.BONE_DIM); nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; cv.add_child(nl)
		row.add_child(pc)
	for it in got.get("items", []):
		var ir = HBoxContainer.new(); ir.add_theme_constant_override("separation", 24); v.add_child(ir)
		var tile = main._item_tile(it, Vector2(210, 210), false)
		tile.tooltip_text = main._tip(it) if main.has_method("_tip") else ""
		ir.add_child(tile)
		var iv = VBoxContainer.new(); iv.alignment = BoxContainer.ALIGNMENT_CENTER; ir.add_child(iv)
		iv.add_child(UiTheme.title_label(str(it.name), 46, main._item_color(it)))
		iv.add_child(_wrap(UiTheme.label(str(it.get("flavor", "")), 26, UiTheme.BONE_DIM), 1200))
		iv.add_child(UiTheme.label("Added to your bag.", 26, UiTheme.TEAL))
	var lore: String = str(got.get("lore", ""))
	if lore != "" and Data.codex.has(lore):
		var lc = PanelContainer.new()
		var lsb = UiTheme.card_box(UiTheme.GOLD_DIM, false); lsb.border_width_left = 6; lsb.border_color = UiTheme.GOLD
		lc.add_theme_stylebox_override("panel", lsb); v.add_child(lc)
		var lv = VBoxContainer.new(); lc.add_child(lv)
		lv.add_child(UiTheme.title_label("Codex · " + str(Data.codex[lore].title), 34, Color(0.92, 0.78, 0.54)))
		lv.add_child(_wrap(UiTheme.label(str(Data.codex[lore].text), 28, UiTheme.BONE), 1650))
	var ok = _button("Continue", func():
		main._close_panel()
		if then.is_valid(): then.call(), true, 420)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_END
	v.add_child(ok)
