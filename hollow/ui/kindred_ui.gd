class_name KindredUi
extends RefCounted
## v0.9 Kindred menus: the milepost companion picker strip, the bond strip in a survivor's station, the bond and kit
## panel (ranks, kit, perks, personal quest), and the bond line on the road summary. Touch sized (2340x1080).

const ROLE_ICON := {"bruiser": "shield", "healer": "buff", "builder": "trap", "curser": "banish", "anomaly": "eye", "support": "zone", "ranged": "projectile", "logistics": "bag"}
const KIND_ICON := {"cleave": "slam", "slam": "slam", "taunt": "shield", "temper": "buff", "heal_hot": "buff", "cleanse": "nova", "heal_zone": "zone",
	"big_heal": "buff", "wall": "shield", "trap": "trap", "post": "eye", "hex": "mark", "salt": "zone", "fear": "banish", "unname": "banish",
	"stun_ring": "nova", "reveal": "codex", "capture": "summon", "observe": "eye", "smack": "slam", "pie": "projectile", "broth": "zone",
	"feast": "buff", "volley": "projectile", "snare": "trap", "mark": "mark", "rain": "projectile", "ring": "shield", "shotgun": "cone", "passive": "bag"}
const ROMAN := ["0", "I", "II", "III", "IV", "V"]

static func _pill(t: String, col: Color, primary: bool, h: float = 76.0) -> Button:
	var b = Button.new(); b.text = t
	b.custom_minimum_size = Vector2(0, h)
	b.add_theme_font_size_override("font_size", 28)
	var sb = UiTheme.pill_box(Color(col, 0.24 if primary else 0.1), Color(col, 0.95), 34, 26, 8)
	b.add_theme_stylebox_override("normal", sb)
	var sh = sb.duplicate(); sh.bg_color = Color(col, 0.4)
	b.add_theme_stylebox_override("hover", sh); b.add_theme_stylebox_override("pressed", sh); b.add_theme_stylebox_override("focus", sb)
	b.add_theme_color_override("font_color", col.lightened(0.35) if primary else UiTheme.BONE)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b

static func _wrap(l: Label, w: float) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(w, 0)
	return l

## A survivor portrait medallion: their colour, initials, role icon and bond rank pips.
static func draw_medal(ci: CanvasItem, c: Vector2, r: float, sid: String, on: bool, dim: bool) -> void:
	var col = Kindred.color(sid)
	var a = 0.4 if dim else 1.0
	Widgets.disc(ci, c, r, Color(col.darkened(0.72), 0.95 * a), Color(UiTheme.GOLD if on else col.lerp(UiTheme.GOLD_DIM, 0.5), a), 5.0 if on else 3.0)
	ci.draw_circle(c + Vector2(0, -r * 0.12), r * 0.62, Color(col.darkened(0.35), 0.9 * a), true, -1.0, true)
	var nm: String = str(Data.survivors[sid].name).replace("Dr. ", "").replace("Sister ", "").replace("Brother ", "")
	var ws = nm.split(" ")
	var ini = nm.substr(0, 1) + (ws[1].substr(0, 1) if ws.size() == 2 else "")
	Widgets.text_c(ci, c + Vector2(0, -r * 0.12), ini, int(r * 0.55), Color(UiTheme.BONE, a), UiTheme.serif(), 5)
	Icons.draw(ci, ROLE_ICON.get(str(Kindred.comp(sid).get("role", "")), "rune"), c + Vector2(r * 0.68, r * 0.62), r * 0.2, Color(col.lightened(0.45), a))
	var rk = Kindred.rank(sid)
	for i in 5:
		var pc = c + Vector2((i - 2) * r * 0.26, r * 0.78)
		var d = r * 0.08
		ci.draw_colored_polygon(PackedVector2Array([pc + Vector2(0, -d), pc + Vector2(d, 0), pc + Vector2(0, d), pc + Vector2(-d, 0)]), Color(UiTheme.GOLD, a) if i < rk else Color(0, 0, 0, 0.7 * a))
	if on:
		ci.draw_arc(c, r + 9, 0, TAU, 48, Color(UiTheme.GOLD, 0.35 + 0.25 * sin(Time.get_ticks_msec() * 0.004)), 3.0, true)

# ------------------------------------------------------------------ milepost picker
## The companion strip under the road cards: Alone + every rescued survivor; tap to pick; the pick walks the next road.
static func picker(main, v: VBoxContainer) -> Control:
	var box = PanelContainer.new()
	var psb = UiTheme.card_box(UiTheme.GOLD_DIM, false); psb.set_content_margin_all(8); psb.content_margin_left = 28
	box.add_theme_stylebox_override("panel", psb)
	var row = HBoxContainer.new(); row.add_theme_constant_override("separation", 8); box.add_child(row)
	var head = VBoxContainer.new(); head.custom_minimum_size = Vector2(250, 0); head.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_child(head)
	head.add_child(UiTheme.title_label("Companion", 34, UiTheme.GOLD))
	var info = UiTheme.label("", 24, UiTheme.BONE_DIM)
	_wrap(info, 250)
	head.add_child(info)
	var medals: Array = []
	var desc = UiTheme.label("", 26, UiTheme.BONE)
	var refresh := func(): pass
	var opts: Array = [""] + Kindred.candidates()
	for sid in opts:
		var b = Button.new(); b.custom_minimum_size = Vector2(128, 138); b.flat = true; b.focus_mode = Control.FOCUS_NONE
		var s: String = sid
		b.draw.connect(func():
			var cur = Kindred.pick()
			var c = b.size * 0.5 + Vector2(0, -12)
			if s == "":
				Widgets.disc(b, c, 52, Color(0.06, 0.05, 0.05, 0.95), UiTheme.GOLD if cur == "" else UiTheme.GOLD_DIM, 5.0 if cur == "" else 3.0)
				Widgets.text_c(b, c, "—", 40, UiTheme.BONE_DIM, UiTheme.serif(), 4)
				Widgets.text_c(b, Vector2(b.size.x * 0.5, b.size.y - 6), "Alone", 22, UiTheme.BONE_DIM, null, 4)
			else:
				var why = Kindred.unavailable(s)
				draw_medal(b, c, 52, s, cur == s, why != "")
				Widgets.text_c(b, Vector2(b.size.x * 0.5, b.size.y - 6), Kindred.short_name(s).replace("Dr. ", "").replace("Sister ", "").replace("Brother ", ""), 22, UiTheme.BONE if why == "" else UiTheme.ASH, null, 4))
		b.pressed.connect(func():
			Sfx.play("click")
			if s != "" and Kindred.unavailable(s) != "":
				Game.msg("%s: %s." % [Kindred.short_name(s), Kindred.unavailable_text(s)], Color(1, 0.7, 0.5))
				return
			Kindred.choose(s)
			refresh.call())
		row.add_child(b)
		medals.append(b)
	var dv = VBoxContainer.new(); dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; dv.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_child(dv)
	_wrap(desc, 470)
	desc.add_theme_font_size_override("font_size", 24)
	dv.add_child(desc)
	refresh = func():
		var cur = Kindred.pick()
		for m in medals: if is_instance_valid(m): m.queue_redraw()
		if cur == "":
			info.text = "Tap a survivor"
			desc.text = "You walk the road alone."
			desc.add_theme_color_override("font_color", UiTheme.BONE_DIM)
		else:
			var cd = Kindred.comp(cur)
			info.text = "%s · bond %s" % [str(cd.get("role_name", "")), ROMAN[Kindred.rank(cur)]]
			desc.text = "%s — %s Their station is closed while they're away." % [Kindred.short_name(cur), str(cd.get("blurb", ""))]
			desc.add_theme_color_override("font_color", UiTheme.BONE)
	refresh.call()
	v.add_child(box)
	return box

# ------------------------------------------------------------------ station strip + bond panel
## One line in a survivor's station: rank pips, bond bar, and the button to their bond & kit panel.
static func station_strip(main, sid: String, v: VBoxContainer) -> void:
	if Kindred.comp(sid).is_empty(): return
	var row = HBoxContainer.new(); row.add_theme_constant_override("separation", 20); v.add_child(row)
	var bar = Control.new(); bar.custom_minimum_size = Vector2(620, 70)
	bar.draw.connect(func(): _draw_bond_bar(bar, sid))
	row.add_child(bar)
	var note = ""
	var q = quest_state(sid)
	if q == "offer": note = "  !"
	elif q == "ready": note = "  ?"
	var b = _pill("Bond and road kit" + note, Kindred.color(sid).lerp(UiTheme.GOLD, 0.5), q != "")
	b.pressed.connect(func(): Sfx.play("click"); open_bond(main, sid))
	row.add_child(b)
	if Kindred.unavailable(sid) == "":
		var on = Kindred.pick() == sid
		var wb = _pill("Walks with you next" if on else "Take on the next road", UiTheme.TEAL, on)
		wb.pressed.connect(func():
			Sfx.play("click")
			Kindred.choose("" if Kindred.pick() == sid else sid)
			wb.text = "Walks with you next" if Kindred.pick() == sid else "Take on the next road")
		row.add_child(wb)

static func _draw_bond_bar(ci: Control, sid: String) -> void:
	var s = ci.size
	var col = Kindred.color(sid).lerp(UiTheme.GOLD, 0.5)
	var rk = Kindred.rank(sid)
	Widgets.text(ci, Vector2(0, s.y * 0.5 + 10), "BOND %s" % ROMAN[rk], 28, UiTheme.GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.serif(), 4)
	var x0 = 182.0
	for i in 5:
		var c = Vector2(x0 + i * 34, s.y * 0.5)
		var d = 12.0 if i != 2 and i != 4 else 15.0
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0)]), col if i < rk else Color(0.12, 0.1, 0.1, 0.9))
	var pr = Kindred.rank_progress(sid)
	var br = Rect2(x0 + 180, s.y * 0.5 - 7, s.x - x0 - 190, 14)
	ci.draw_rect(br, Color(0, 0, 0, 0.7))
	var f = 1.0 if int(pr[1]) <= 0 else clampf(float(pr[0]) / float(pr[1]), 0, 1)
	ci.draw_rect(Rect2(br.position, Vector2(br.size.x * f, br.size.y)), col)
	ci.draw_rect(br, Color(UiTheme.GOLD_DIM, 0.8), false, 1.5)
	Widgets.text(ci, Vector2(br.position.x, br.position.y - 8), "MAX" if int(pr[1]) <= 0 else "%d / %d" % [int(pr[0]), int(pr[1])], 20, UiTheme.BONE_DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, null, 3)

## "offer" / "ready" / "active" / "done" / "locked" for this survivor's personal quest line.
static func quest_state(sid: String) -> String:
	var line = Kindred.personal_quests(sid)
	if line.is_empty(): return ""
	if not Quests.ready_for(sid).is_empty(): return "ready"
	var nx = Quests.next_for(sid)
	if nx.is_empty(): return "done"
	if Quests.is_active(nx.id): return "active"
	if Quests.blocked(nx) == "": return "offer"
	return "locked"

static func open_bond(main, sid: String) -> void:
	var c = Kindred.comp(sid)
	var sv = Data.survivors[sid]
	var col = Kindred.color(sid)
	var v = main._open_panel("%s — on the road" % sv.name, Vector2(1180, 700))
	var top = HBoxContainer.new(); top.add_theme_constant_override("separation", 30); v.add_child(top)
	var med = Control.new(); med.custom_minimum_size = Vector2(190, 190)
	med.draw.connect(func(): draw_medal(med, med.size * 0.5, 82, sid, false, false))
	top.add_child(med)
	var tv = VBoxContainer.new(); tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(tv)
	tv.add_child(UiTheme.title_label("%s  ·  %s" % [str(c.get("role_name", "")), str(c.get("title", ""))], 40, col.lerp(UiTheme.GOLD, 0.45)))
	tv.add_child(_wrap(UiTheme.label(str(c.get("blurb", "")), 28, UiTheme.BONE), 1500))
	var bar = Control.new(); bar.custom_minimum_size = Vector2(900, 64)
	bar.draw.connect(func(): _draw_bond_bar(bar, sid))
	tv.add_child(bar)
	var b = Kindred.bond(sid)
	tv.add_child(UiTheme.label("Roads together %d  ·  Kills %d%s" % [int(b.roads), int(b.kills), "" if Kindred.unavailable_text(sid) == "" else "  ·  " + Kindred.unavailable_text(sid)], 24, UiTheme.BONE_DIM))
	var sc = main._scroll(); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; sc.custom_minimum_size = Vector2(0, 470); v.add_child(sc)
	var body = VBoxContainer.new(); body.add_theme_constant_override("separation", 12); body.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(body)
	# kit
	var grid = GridContainer.new(); grid.columns = 2; grid.add_theme_constant_override("h_separation", 18); grid.add_theme_constant_override("v_separation", 12)
	body.add_child(grid)
	var rk = Kindred.rank(sid)
	var entries: Array = []
	for a in c.get("abilities", []): entries.append([a, true, ""])
	entries.append([c.get("passive", {}), true, "PASSIVE"])
	if c.has("ultimate"): entries.append([c.ultimate, rk >= 5, "RANK V"])
	for e in entries:
		var a: Dictionary = e[0]
		var pc = PanelContainer.new(); pc.custom_minimum_size = Vector2(1000, 0); pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sb = UiTheme.card_box(col.darkened(0.3) if e[1] else Color(0.2, 0.2, 0.2), false); sb.border_width_left = 6; sb.border_color = col if e[1] else UiTheme.ASH
		pc.add_theme_stylebox_override("panel", sb)
		var h = HBoxContainer.new(); h.add_theme_constant_override("separation", 16); pc.add_child(h)
		var ic = main._icon_ctl(KIND_ICON.get(str(a.get("kind", "passive")), "rune"), col.lerp(UiTheme.GOLD, 0.3) if e[1] else UiTheme.ASH, 84)
		h.add_child(ic)
		var av = VBoxContainer.new(); av.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(av)
		var tag = e[2] if e[2] != "" else ("%ds cooldown" % int(round(float(a.get("cd", 0)) * Kindred.cd_mult(sid))) if a.has("cd") and float(a.cd) < 999 else "")
		av.add_child(UiTheme.title_label(str(a.get("name", "")) + ("   " + tag if tag != "" else ""), 32, UiTheme.BONE if e[1] else UiTheme.ASH))
		av.add_child(_wrap(UiTheme.label(str(a.get("desc", "")), 24, UiTheme.BONE_DIM if e[1] else UiTheme.ASH), 820))
		grid.add_child(pc)
	# ranks
	body.add_child(UiTheme.title_label("Bond ranks", 36, UiTheme.GOLD))
	var perks: Dictionary = c.get("perks", {})
	for i in range(2, 6):
		var got = rk >= i
		var l = UiTheme.label("%s  %s   %s" % ["◆" if got else "◇", ROMAN[i], str(perks.get(str(i), ""))], 28, UiTheme.BONE if got else UiTheme.ASH)
		body.add_child(_wrap(l, 1900))
	body.add_child(UiTheme.label("Each rank also sharpens the kit (+10% power, shorter cooldowns) and unlocks new things to say on the road.", 24, UiTheme.BONE_DIM))
	if c.has("cosmetic"):
		body.add_child(_wrap(UiTheme.label("At rank V: " + str(c.cosmetic), 24, UiTheme.BONE_DIM if rk < 5 else UiTheme.GOLD), 1900))
	# personal quest
	var qs = quest_state(sid)
	if qs != "":
		body.add_child(UiTheme.title_label("Personal quest", 36, UiTheme.GOLD))
		var h2 = HBoxContainer.new(); h2.add_theme_constant_override("separation", 20); body.add_child(h2)
		var line = Kindred.personal_quests(sid)
		var nx = Quests.next_for(sid)
		var txt := ""
		match qs:
			"locked": txt = "Reach bond rank III and %s will ask something of you." % Kindred.short_name(sid)
			"offer": txt = "%s has something to ask you." % Kindred.short_name(sid)
			"active": txt = "%s  ·  %s  ·  %s" % [nx.title, nx.brief, Quests.progress_text(nx)]
			"ready": txt = "%s is waiting to hear how it went." % Kindred.short_name(sid)
			"done": txt = "%s — complete. All %d steps walked together." % [line[0].title, line.size()]
		var ql = _wrap(UiTheme.label(txt, 28, UiTheme.BONE), 1300); ql.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h2.add_child(ql)
		if qs == "offer":
			var ob = _pill("Listen", UiTheme.GOLD, true, 90)
			ob.pressed.connect(func():
				Sfx.play("click")
				var off = Quests.offer_for(sid)
				main._close_panel()
				main._say(off.get("offer", []), func(): QuestLog.offer(main, off)))
			h2.add_child(ob)
		elif qs == "ready":
			var tb = _pill("Tell them", UiTheme.GOLD, true, 90)
			tb.pressed.connect(func():
				Sfx.play("click")
				var rd = Quests.ready_for(sid)
				main._close_panel()
				main._say(rd.get("done", []), func():
					var g = Quests.turn_in(rd.id)
					if not g.is_empty(): QuestLog.reward(main, g)))
			h2.add_child(tb)

## One line for the road summary: bond XP gained, rank, and anything that went wrong.
static func summary_line(info: Dictionary) -> String:
	var sid: String = str(info.get("sid", ""))
	if sid == "": return ""
	var parts: Array = ["%s walked with you · bond +%d (rank %s)" % [Kindred.short_name(sid), int(info.get("xp", 0)), ROMAN[Kindred.rank(sid)]]]
	if int(info.get("silver_bonus", 0)) > 0: parts.append("ledger +%d silver" % int(info.silver_bonus))
	if int(info.get("revives", 0)) > 0: parts.append("helped up %d×" % int(info.revives))
	if info.get("downed_end", false):
		if sid in Kindred.st().get("lost", []) and not Game.has_survivor(sid): parts.append("lost on the road")
		else: parts.append("left on the road: shaken for a road")
	return "  ·  ".join(parts)
