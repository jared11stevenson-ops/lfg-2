class_name CollectionUi
extends RefCounted
## v0.95 The Endless Count menus: the collection book (J key / book button: fragments, creatures, masters, uniques,
## relics, keepsakes, verses, feats), the curse picker at a new cycle, the Tallied Road card on the milepost and its
## board, curse chips (milepost + HUD) and feat medals (book + HUD toast). Touch sized for 2340x1080.

const PAGES := [["codex", "Fragments"], ["creatures", "Creatures"], ["bosses", "Masters"], ["uniques", "Uniques"],
	["relics", "Relics"], ["keepsakes", "Keepsakes"], ["verses", "Verses"], ["feats", "Feats"]]
const RED := Color(0.78, 0.2, 0.17)

static var page := "codex"

# ------------------------------------------------------------------ shared drawing
static func draw_curse_chip(ci: CanvasItem, c: Vector2, r: float, id: String, a: float = 1.0) -> void:
	var cd = Endless.curse(id)
	var col = Endless.curse_color(id)
	var pts = PackedVector2Array()
	for i in 8:   # an eight-pointed seal
		var ang = TAU * i / 8.0 - PI / 2
		var rr = r if i % 2 == 0 else r * 0.78
		pts.append(c + Vector2(cos(ang), sin(ang)) * rr)
	ci.draw_colored_polygon(pts, Color(0.08, 0.03, 0.035, 0.95 * a))
	pts.append(pts[0])
	ci.draw_polyline(pts, Color(col, 0.95 * a), maxf(2.0, r * 0.09), true)
	ci.draw_circle(c, r * 0.56, Color(col.darkened(0.55), 0.9 * a), true, -1.0, true)
	Widgets.text_c(ci, c + Vector2(0, r * 0.04), str(cd.get("glyph", "?")), int(r * 0.78), Color(col.lerp(UiTheme.BONE, 0.45), a), UiTheme.serif(), maxi(2, int(r * 0.1)))

static func draw_feat_medal(ci: CanvasItem, c: Vector2, r: float, id: String, earned: bool, a: float = 1.0) -> void:
	var fd = Endless.feat(id)
	var rim = UiTheme.GOLD if earned else Color(UiTheme.ASH, 0.6)
	Widgets.disc(ci, c, r, Color(0.07, 0.05, 0.04, 0.95 * a) if earned else Color(0.04, 0.035, 0.04, 0.9 * a), Color(rim, a), maxf(2.0, r * 0.08))
	if earned:
		ci.draw_arc(c, r * 0.82, 0, TAU, 40, Color(UiTheme.GOLD_DIM, 0.8 * a), maxf(1.5, r * 0.04), true)
		for i in 12:
			var ang = TAU * i / 12.0
			ci.draw_line(c + Vector2(cos(ang), sin(ang)) * r * 1.04, c + Vector2(cos(ang), sin(ang)) * r * 1.2, Color(UiTheme.GOLD, 0.6 * a), maxf(1.5, r * 0.05), true)
	Icons.draw(ci, str(fd.get("icon", "rune")), c, r * 0.5, Color(UiTheme.GOLD.lightened(0.2), a) if earned else Color(0.25, 0.23, 0.22, a))

## A creature or master as a painted silhouette by rig: shown in its own colour once seen, a black shape before.
static func draw_silhouette(ci: CanvasItem, c: Vector2, h: float, model: Dictionary, seen: bool, eyes_on: bool = true) -> void:
	var rig := str(model.get("rig", "humanoid"))
	var sc := clampf(float(model.get("scale", 1.0)), 0.5, 2.0)
	var col: Color = Color.html(str(model.get("skin", "#5a5a5a"))) if seen else Color(0.085, 0.075, 0.08)
	if seen: col = col.darkened(0.1)
	var eye: Color = Color.html(str(model.get("eyes", "#ffd040"))) if seen else Color(0.35, 0.05, 0.04)
	var k := h * 0.5
	var g := c + Vector2(0, h * 0.42)   # ground point
	var wide := 0.85 + 0.25 * (sc - 1.0)
	if seen:
		ci.draw_circle(c, h * 0.42, Color(col.lightened(0.2), 0.07), true, -1.0, true)
	ci.draw_set_transform(g, 0.0, Vector2(1.0, 0.22))
	ci.draw_circle(Vector2.ZERO, k * 0.75, Color(0, 0, 0, 0.45), true, -1.0, true)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	match rig:
		"quad":
			var body = PackedVector2Array([g + Vector2(-0.8, -0.45) * k, g + Vector2(-0.5, -0.72) * k, g + Vector2(0.35, -0.7) * k, g + Vector2(0.62, -0.95) * k,
				g + Vector2(0.95, -0.9) * k, g + Vector2(1.02, -0.72) * k, g + Vector2(0.7, -0.5) * k, g + Vector2(0.6, -0.35) * k, g + Vector2(-0.7, -0.32) * k])
			ci.draw_colored_polygon(body, col)
			for lx in [-0.7, -0.45, 0.35, 0.55]:
				ci.draw_line(g + Vector2(lx, -0.38) * k, g + Vector2(lx + 0.05, 0.0) * k, col, k * 0.1, true)
			if model.has("antlers") or sc > 2.5:
				for s in [-1.0, 1.0]:
					ci.draw_line(g + Vector2(0.75, -0.95) * k, g + Vector2(0.65 + 0.25 * s, -1.45) * k, col, k * 0.05, true)
					ci.draw_line(g + Vector2(0.7 + 0.12 * s, -1.2) * k, g + Vector2(0.55 + 0.35 * s, -1.3) * k, col, k * 0.04, true)
			if eyes_on: ci.draw_circle(g + Vector2(0.86, -0.82) * k, k * 0.05, eye, true, -1.0, true)
		"floater":
			var sh = PackedVector2Array([g + Vector2(0, -1.55) * k, g + Vector2(0.32, -1.35) * k, g + Vector2(0.45, -0.9) * k, g + Vector2(0.6, -0.3) * k,
				g + Vector2(0.35, -0.45) * k, g + Vector2(0.15, -0.15) * k, g + Vector2(-0.05, -0.4) * k, g + Vector2(-0.3, -0.1) * k, g + Vector2(-0.45, -0.45) * k,
				g + Vector2(-0.6, -0.25) * k, g + Vector2(-0.45, -0.9) * k, g + Vector2(-0.32, -1.35) * k])
			ci.draw_colored_polygon(sh, Color(col, 0.92))
			if eyes_on:
				for s in [-1.0, 1.0]: ci.draw_circle(g + Vector2(0.11 * s, -1.25) * k, k * 0.045, eye, true, -1.0, true)
		"blob":
			var pts = PackedVector2Array()
			for i in 18:
				var ang = PI + PI * i / 17.0
				var rr = (0.9 + 0.12 * sin(i * 2.7)) * k * minf(1.2, wide)
				pts.append(g + Vector2(cos(ang) * rr, sin(ang) * rr * 0.95))
			ci.draw_colored_polygon(pts, col)
			if eyes_on:
				for i in 3: ci.draw_circle(g + Vector2(-0.3 + 0.3 * i, -0.55 - 0.1 * (i % 2)) * k, k * 0.05, eye, true, -1.0, true)
		"swarm":
			for i in 14:
				var p = g + Vector2(sin(i * 2.1) * 0.7, -0.9 + cos(i * 1.7) * 0.45) * k
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-0.14, 0) * k, p + Vector2(0, -0.06) * k, p + Vector2(0.14, 0) * k, p + Vector2(0, 0.04) * k]), col)
				if eyes_on and i % 3 == 0: ci.draw_circle(p, k * 0.02, eye, true, -1.0, true)
		"mimic":
			ci.draw_rect(Rect2(g + Vector2(-0.6, -0.7) * k, Vector2(1.2, 0.7) * k), col)
			ci.draw_colored_polygon(PackedVector2Array([g + Vector2(-0.6, -0.75) * k, g + Vector2(0.6, -0.75) * k, g + Vector2(0.5, -1.15) * k, g + Vector2(-0.5, -1.15) * k]), col)
			for i in 6:
				var x = -0.5 + i * 0.2
				ci.draw_colored_polygon(PackedVector2Array([g + Vector2(x, -0.74) * k, g + Vector2(x + 0.1, -0.74) * k, g + Vector2(x + 0.05, -0.6) * k]), Color(0.85, 0.82, 0.7) if seen else col)
			if eyes_on: ci.draw_circle(g + Vector2(0, -0.95) * k, k * 0.05, eye, true, -1.0, true)
		_:
			# a hunched figure in the Ashen proportions: broad shoulders, big hands, thick forearms, short legs
			var w = 0.42 * wide
			var lean = 0.12
			for sx in [-1.0, 1.0]:   # legs, boots
				ci.draw_line(g + Vector2(sx * w * 0.5, -0.72) * k, g + Vector2(sx * w * 0.62, -0.08) * k, col, k * 0.2, true)
				ci.draw_rect(Rect2(g + Vector2(sx * w * 0.62 - 0.14, -0.12) * k, Vector2(0.28, 0.12) * k), col)
			var torso = PackedVector2Array([g + Vector2(-w * 0.75, -0.66) * k, g + Vector2(-w * 1.45 + lean, -1.2) * k, g + Vector2(-w * 0.9 + lean, -1.42) * k,
				g + Vector2(w * 0.9 + lean, -1.44) * k, g + Vector2(w * 1.5 + lean, -1.22) * k, g + Vector2(w * 0.8, -0.66) * k])
			ci.draw_colored_polygon(torso, col)
			var hc = g + Vector2(lean * 1.6, -1.5) * k
			ci.draw_circle(hc, k * 0.24, col, true, -1.0, true)
			for sx in [-1.0, 1.0]:   # long arms ending in big hands
				var sh = g + Vector2(sx * w * 1.3 + lean, -1.25) * k
				var el = g + Vector2(sx * w * 1.75 + lean * 0.5, -0.85) * k
				var hd = g + Vector2(sx * w * 1.7 + lean * 0.8, -0.48) * k
				ci.draw_line(sh, el, col, k * 0.17, true)
				ci.draw_line(el, hd, col, k * 0.22, true)
				ci.draw_circle(hd, k * 0.14, col, true, -1.0, true)
			if seen:   # a cool rim along the top edge
				ci.draw_arc(hc, k * 0.24, PI * 1.1, PI * 1.9, 12, Color(0.7, 0.85, 0.9, 0.35), maxf(1.5, k * 0.03), true)
			if eyes_on:
				for sx in [-1.0, 1.0]: ci.draw_circle(hc + Vector2(sx * 0.08, -0.01) * k, k * 0.04, eye, true, -1.0, true)

## Font size that fits `t` into `w` pixels (names on cards shrink instead of being cut).
static func fit(t: String, w: float, size: int) -> int:
	var f = UiTheme.serif()
	var sz := size
	while sz > 16 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > w: sz -= 1
	return sz

static func _wrap(l: Label, w: float) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(w, 0)
	return l

static func _pill(t: String, col: Color, primary: bool, w: float = 0.0, h: float = 84.0) -> Button:
	var b = Button.new(); b.text = t
	b.custom_minimum_size = Vector2(w, h)
	b.add_theme_font_override("font", UiTheme.serif())
	b.add_theme_font_size_override("font_size", 30)
	var sb = UiTheme.pill_box(Color(col, 0.26 if primary else 0.1), Color(col, 0.95), 34, 26, 8)
	b.add_theme_stylebox_override("normal", sb); b.add_theme_stylebox_override("focus", sb)
	var sh = sb.duplicate(); sh.bg_color = Color(col, 0.42)
	b.add_theme_stylebox_override("hover", sh); b.add_theme_stylebox_override("pressed", sh)
	b.add_theme_color_override("font_color", col.lightened(0.4) if primary else UiTheme.BONE)
	return b

# ------------------------------------------------------------------ the collection book
static func open(main, which: String = "") -> void:
	if which != "": page = which
	var e = Endless.st()
	var title = "The Book of the Count"
	var rt = Endless.rank_text()
	var v: VBoxContainer = main._open_panel(title, Vector2(1240, 760))
	if rt != "": main.panel_title.text = "%s  ·  %s" % [title, rt]
	var tabs = HBoxContainer.new(); tabs.add_theme_constant_override("separation", 10); v.add_child(tabs)
	var head = UiTheme.label("", 26, UiTheme.BONE_DIM); v.add_child(head)
	var sc = ScrollContainer.new(); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(2080, 560); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sc)
	var detail = RichTextLabel.new(); detail.bbcode_enabled = true; detail.fit_content = false
	detail.custom_minimum_size = Vector2(2080, 120); detail.add_theme_font_size_override("normal_font_size", 28)
	detail.add_theme_font_size_override("italics_font_size", 28)
	v.add_child(detail)
	var show_page := func(pid: String): pass
	show_page = func(pid: String):
		page = pid
		for b in tabs.get_children(): b.queue_free()
		for pg in PAGES:
			var on: bool = pg[0] == pid
			var b = Button.new(); b.text = pg[1]; b.custom_minimum_size = Vector2(250, 80); b.focus_mode = Control.FOCUS_NONE
			b.add_theme_font_size_override("font_size", 28)
			var sb = UiTheme.pill_box(Color(UiTheme.GOLD, 0.22) if on else Color(0.1, 0.09, 0.09, 0.8), UiTheme.GOLD if on else UiTheme.GOLD_DIM, 30, 16, 8)
			for s in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(s, sb)
			b.add_theme_color_override("font_color", UiTheme.GOLD if on else UiTheme.BONE_DIM)
			var id: String = pg[0]
			b.pressed.connect(func(): Sfx.play("click"); show_page.call(id))
			tabs.add_child(b)
		for ch in sc.get_children(): sc.remove_child(ch); ch.queue_free()
		detail.text = "[color=#8a8078]Tap an entry to read it.[/color]"
		var body = _page(pid, head, detail)
		sc.add_child(body)
		sc.scroll_vertical = 0
	show_page.call(page)

static func _grid(cols: int) -> GridContainer:
	var g = GridContainer.new(); g.columns = cols
	g.add_theme_constant_override("h_separation", 16); g.add_theme_constant_override("v_separation", 16)
	return g

## One tappable card drawn by `fn(card)`; tapping writes `text` into the detail strip.
static func _card(sz: Vector2, accent: Color, lit: bool, fn: Callable, detail: RichTextLabel, text: String) -> Button:
	var b = Button.new(); b.custom_minimum_size = sz; b.focus_mode = Control.FOCUS_NONE
	var sb = UiTheme.card_box(accent if lit else Color(UiTheme.ASH, 0.35), false)
	sb.set_content_margin_all(0)
	if not lit: sb.bg_color = Color(0.04, 0.035, 0.04, 0.9)
	for s in ["normal", "focus"]: b.add_theme_stylebox_override(s, sb)
	var sh = sb.duplicate(); sh.border_color = UiTheme.GOLD
	b.add_theme_stylebox_override("hover", sh); b.add_theme_stylebox_override("pressed", sh)
	b.draw.connect(func(): fn.call(b))
	b.pressed.connect(func(): Sfx.play("paper", -6); detail.text = text)
	return b

static func _page(pid: String, head: Label, detail: RichTextLabel) -> Control:
	var e = Endless.st()
	match pid:
		"codex": return _page_codex(head)
		"creatures":
			var ids: Array = []
			for cid in Data.creatures:
				if str(Data.creatures[cid].get("family", "")) != "ally": ids.append(cid)
			var seen = ids.filter(func(x): return int(e.seen.get(x, 0)) > 0).size()
			head.text = "Creatures of the woods — %d of %d seen. Slain counts are kept for every road." % [seen, ids.size()]
			var g = _grid(5)
			for cid in ids:
				var d: Dictionary = Data.creatures[cid]
				var ns := int(e.seen.get(cid, 0)); var nk := int(e.slain.get(cid, 0))
				var known := ns > 0 or nk > 0
				var txt = ("[b][color=#e8b054]%s[/color][/b]   [color=#8a8078]%s · seen %d · slain %d[/color]\n%s" % [d.name, str(d.family).capitalize(), ns, nk, d.get("desc", "")]) if known else "[color=#8a8078]Something walks the woods that you have not yet seen.[/color]"
				g.add_child(_card(Vector2(400, 210), Color.html(str(d.get("model", {}).get("skin", "#888888"))).lerp(UiTheme.GOLD_DIM, 0.5), known, func(c):
					draw_silhouette(c, Vector2(c.size.x * 0.5, 80), 140, d.get("model", {}), known)
					Widgets.text(c, Vector2(12, c.size.y - 44), str(d.name) if known else "? ? ?", fit(str(d.name), c.size.x - 30, 26), UiTheme.BONE if known else UiTheme.ASH, HORIZONTAL_ALIGNMENT_CENTER, c.size.x - 24, UiTheme.serif(), 4)
					if known: Widgets.text(c, Vector2(12, c.size.y - 12), "seen %d  ·  slain %d" % [ns, nk], 22, UiTheme.BONE_DIM, HORIZONTAL_ALIGNMENT_CENTER, c.size.x - 24, null, 3), detail, txt))
			return g
		"bosses":
			var g = _grid(5)
			var n := 0
			for bid in Data.bosses:
				var d: Dictionary = Data.bosses[bid]
				var nk := int(e.slain.get(bid, 0)) if e.slain.has(bid) else int(Game.profile.bosses.get(bid, 0))
				if bid == "knocker": nk = maxi(nk, int(Game.profile.get("siege", {}).get("knocker", 0)))
				var ns := maxi(int(e.seen.get(bid, 0)), nk)
				var known := ns > 0
				if nk > 0: n += 1
				var where = Data.biomes[d.biome].name if Data.biomes.has(str(d.get("biome", ""))) else ("The refuge gate" if bid == "knocker" else "")
				var txt = ("[b][color=#e8b054]%s[/color][/b], %s   [color=#8a8078]%s · slain %d[/color]\n%s" % [d.name, d.get("title", ""), where, nk, d.get("desc", "")]) if known else "[color=#8a8078]A master of some road you have not walked to its end.[/color]"
				g.add_child(_card(Vector2(400, 300), RED, known, func(c):
					draw_silhouette(c, Vector2(c.size.x * 0.5, 118), 200, d.get("model", {}), known)
					if nk > 0:
						Widgets.text(c, Vector2(c.size.x - 110, 44), "×%d" % nk, 28, UiTheme.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 92, UiTheme.serif(), 4)
					Widgets.text(c, Vector2(12, c.size.y - 54), str(d.name) if known else "? ? ?", fit(str(d.name), c.size.x - 30, 26), UiTheme.BONE if known else UiTheme.ASH, HORIZONTAL_ALIGNMENT_CENTER, c.size.x - 24, UiTheme.serif(), 4)
					Widgets.text(c, Vector2(12, c.size.y - 18), str(d.get("title", "")) if known else "", 22, Color(1, 0.55, 0.45), HORIZONTAL_ALIGNMENT_CENTER, c.size.x - 24, null, 3), detail, txt))
			head.text = "The masters of the roads — %d of %d slain." % [n, Data.bosses.size()]
			return g
		"uniques", "relics":
			var relic: bool = pid == "relics"
			var ids: Array = []
			for uid in Data.items.uniques:
				if Endless.is_relic(uid) == relic and not Data.items.uniques[uid].get("hide", false): ids.append(uid)
			var have = ids.filter(func(x): return x in e.found.uniques).size()
			head.text = ("Relics of the callings — %d of %d found. Each one changes how its bearer looks." if relic else "Uniques — %d of %d found.") % [have, ids.size()]
			var g = _grid(5)
			for uid in ids:
				var u: Dictionary = Data.items.uniques[uid]
				var got: bool = uid in e.found.uniques
				var slot = str(Data.items.bases.get(str(u.get("base", "")), {}).get("slot", "amulet"))
				var icon = Icons.for_item({"slot": slot})
				var txt = ("[b][color=#e8a040]%s[/color][/b]   [color=#8a8078]level %d %s[/color]\n%s  [i]%s[/i]" % [u.name, int(u.get("lvl", 1)), slot, u.get("desc", ""), u.get("flavor", "")]) if got else "[color=#8a8078]Not yet found. The woods give these up rarely, and the masters more often.[/color]"
				g.add_child(_card(Vector2(400, 190), UiTheme.EMBER, got, func(c):
					var cc = Vector2(c.size.x * 0.5, 72)
					Widgets.disc(c, cc, 50, Color(0.07, 0.05, 0.04, 0.95) if got else Color(0.03, 0.03, 0.03, 0.95), Color(UiTheme.EMBER, 0.9) if got else Color(UiTheme.ASH, 0.4), 3.0)
					Icons.draw(c, icon, cc, 28, UiTheme.EMBER.lightened(0.2) if got else Color(0.16, 0.15, 0.15))
					Widgets.text(c, Vector2(12, c.size.y - 30), str(u.name) if got else "? ? ?", fit(str(u.name), c.size.x - 30, 25), Color(1, 0.72, 0.4) if got else UiTheme.ASH, HORIZONTAL_ALIGNMENT_CENTER, c.size.x - 24, UiTheme.serif(), 4), detail, txt))
			return g
		"verses":
			var ids: Array = Data.verses.keys()
			var have = ids.filter(func(x): return x in e.found.verses).size()
			head.text = "Verses — %d of %d found. Socket them into a skill to bend it." % [have, ids.size()]
			var g = _grid(5)
			for vid in ids:
				var vd: Dictionary = Data.verses[vid]
				var got: bool = vid in e.found.verses
				var col = Color.html(str(vd.get("color", "#a8c890")))
				var txt = ("[b][color=#%s]%s[/color][/b]\n%s" % [col.to_html(false), vd.name, vd.get("desc", "")]) if got else "[color=#8a8078]A verse not yet read. They are found on the dead.[/color]"
				g.add_child(_card(Vector2(400, 170), col, got, func(c):
					var cc = Vector2(c.size.x * 0.5, 64)
					Widgets.disc(c, cc, 44, Color(0.05, 0.05, 0.04, 0.95), Color(col, 0.9) if got else Color(UiTheme.ASH, 0.35), 3.0)
					Icons.draw(c, "rune", cc, 24, col if got else Color(0.16, 0.15, 0.15))
					Widgets.text(c, Vector2(12, c.size.y - 26), str(vd.name).replace("Verse of ", "") if got else "? ? ?", 25, col.lerp(UiTheme.BONE, 0.4) if got else UiTheme.ASH, HORIZONTAL_ALIGNMENT_CENTER, c.size.x - 24, UiTheme.serif(), 4), detail, txt))
			return g
		"keepsakes":
			var g = _grid(4)
			var have := 0
			for sid in Data.survivors:
				var ks = Endless.keepsake(sid)
				if ks.is_empty(): continue
				var home: bool = Game.has_survivor(sid)
				var rk: int = Kindred.rank(sid) if home else 0
				var got: bool = rk >= 5
				if got: have += 1
				var nm = str(Data.survivors[sid].name)
				var qn := 0; var qt := 0
				for q in Kindred.personal_quests(sid):
					qt += 1
					if Quests.is_done(str(q.get("id", ""))): qn += 1
				var txt = ("[b][color=#e8b054]%s[/color][/b]   [color=#8a8078]%s[/color]\n[i]%s[/i]" % [ks.name, nm, ks.text]) if got else ("[color=#8a8078]%s will leave something of theirs in the refuge once your bond reaches rank V (now %s).%s[/color]" % [nm, KindredUi.ROMAN[rk], (" Their own road: %d of %d." % [qn, qt]) if qt > 0 else ""] if home else "[color=#8a8078]Someone is still out in the woods. Bring them home first.[/color]")
				g.add_child(_card(Vector2(500, 250), Kindred.color(sid), got, func(c):
					var cc = Vector2(c.size.x * 0.5, 88)
					if home: KindredUi.draw_medal(c, cc, 62, sid, got, not got)
					else:
						Widgets.disc(c, cc, 62, Color(0.03, 0.03, 0.03, 0.95), Color(UiTheme.ASH, 0.35), 3.0)
						Widgets.text_c(c, cc, "?", 50, UiTheme.ASH, UiTheme.serif(), 4)
					Widgets.text(c, Vector2(12, c.size.y - 54), str(ks.name) if got else ("Bond V with " + Kindred.short_name(sid) if home else "? ? ?"), fit(str(ks.name), c.size.x - 30, 26), UiTheme.BONE if got else UiTheme.ASH, HORIZONTAL_ALIGNMENT_CENTER, c.size.x - 24, UiTheme.serif(), 4)
					if home: Widgets.text(c, Vector2(12, c.size.y - 18), ("%s  ·  their road %d of %d" % [nm, qn, qt]) if qt > 0 else nm, 22, UiTheme.BONE_DIM, HORIZONTAL_ALIGNMENT_CENTER, c.size.x - 24, null, 3), detail, txt))
			head.text = "Survivors' keepsakes — %d of %d. What they leave behind when they trust you." % [have, g.get_child_count()]
			return g
		"feats":
			var ids: Array = Endless.feat_ids()
			head.text = "Feats — %d of %d earned." % [Endless.feat_count(), ids.size()]
			var g = _grid(5)
			for fid in ids:
				var fd = Endless.feat(fid)
				var got = Endless.has_feat(fid)
				var when = ""
				if got:
					var dt = Time.get_datetime_dict_from_unix_time(int(e.feats[fid]))
					when = "  ·  earned %d-%02d-%02d" % [dt.year, dt.month, dt.day]
				var txt = "[b][color=#%s]%s[/color][/b][color=#8a8078]%s[/color]\n%s" % ["e8b054" if got else "8a8078", fd.name, when, fd.desc]
				g.add_child(_card(Vector2(400, 200), UiTheme.GOLD_DIM, got, func(c):
					draw_feat_medal(c, Vector2(c.size.x * 0.5, 70), 48, fid, got)
					Widgets.text(c, Vector2(10, c.size.y - 54), str(fd.name), fit(str(fd.name), c.size.x - 26, 24), UiTheme.BONE if got else UiTheme.ASH, HORIZONTAL_ALIGNMENT_CENTER, c.size.x - 20, UiTheme.serif(), 4)
					Widgets.text(c, Vector2(10, c.size.y - 20), str(fd.desc), fit(str(fd.desc), c.size.x - 24, 22), UiTheme.BONE_DIM if got else Color(UiTheme.ASH, 0.8), HORIZONTAL_ALIGNMENT_CENTER, c.size.x - 20, null, 2), detail, txt))
			return g
	return Control.new()

static func _page_codex(head: Label) -> Control:
	head.text = "Fragments — %d of %d found on the roads." % [Game.profile.codex.size(), Data.codex.size()]
	var vb = VBoxContainer.new(); vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 12)
	for id in Data.codex_order:
		if not (id in Game.profile.codex): continue
		var e = Data.codex[id]
		var card = PanelContainer.new(); card.add_theme_stylebox_override("panel", UiTheme.card_box(UiTheme.GOLD_DIM, false))
		var cv = VBoxContainer.new(); cv.add_theme_constant_override("separation", 6); card.add_child(cv)
		var hh = HBoxContainer.new(); cv.add_child(hh)
		var tl = UiTheme.title_label(e.title, 38, Color(0.92, 0.78, 0.54)); tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hh.add_child(tl)
		var bn = str(e.biome)
		if Data.biomes.has(bn): bn = Data.biomes[bn].name
		if bn != "any": hh.add_child(UiTheme.label(bn, 24, UiTheme.BONE_DIM))
		var r = RichTextLabel.new(); r.bbcode_enabled = true; r.fit_content = true; r.custom_minimum_size = Vector2(1980, 0)
		r.add_theme_font_size_override("normal_font_size", 29)
		r.text = e.text
		cv.add_child(r)
		vb.add_child(card)
	if Game.profile.codex.is_empty():
		var el = UiTheme.label("Nothing found yet. The woods keep their notes.", UiTheme.FS_H2, UiTheme.BONE_DIM)
		el.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; el.custom_minimum_size = Vector2(2000, 300); el.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		vb.add_child(el)
	return vb

# ------------------------------------------------------------------ the curse picker
## At a new cycle the milepost will not open until a curse is chosen from three.
static func curse_picker(main, then: Callable = Callable()) -> void:
	var offer: Array = Endless.offer()
	if offer.is_empty():
		if then.is_valid(): then.call()
		return
	var v: VBoxContainer = main._open_panel("The Count Demands a Curse", Vector2(1240, 740))
	var sub = UiTheme.label("Cycle %d. The roads return, and they will not return the same. Choose what the next cycle will cost you; every curse you carry adds 10%% silver and loot rarity." % Endless.cycle(), 28, UiTheme.BONE_DIM)
	v.add_child(_wrap(sub, 2000))
	var row = HBoxContainer.new(); row.add_theme_constant_override("separation", 28); row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(row)
	for id in offer:
		var cd = Endless.curse(id)
		var col = Endless.curse_color(id)
		var pc = PanelContainer.new(); pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; pc.custom_minimum_size = Vector2(620, 600)
		var sb = UiTheme.card_box(col.darkened(0.2), false); sb.bg_color = Color(0.07, 0.04, 0.045, 0.95)
		pc.add_theme_stylebox_override("panel", sb)
		var vb = VBoxContainer.new(); vb.add_theme_constant_override("separation", 14); pc.add_child(vb)
		var seal = Control.new(); seal.custom_minimum_size = Vector2(0, 190)
		var cid: String = id
		seal.draw.connect(func():
			var c = Vector2(seal.size.x * 0.5, 96)
			var t = Time.get_ticks_msec() * 0.001
			seal.draw_circle(c, 92, Color(col, 0.08 + 0.04 * sin(t * 2.0)), true, -1.0, true)
			draw_curse_chip(seal, c, 78, cid)
			seal.queue_redraw())
		vb.add_child(seal)
		var nl = UiTheme.title_label(str(cd.name), 44, col.lerp(UiTheme.BONE, 0.35)); nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vb.add_child(nl)
		var dl = _wrap(UiTheme.label(str(cd.desc), 30, UiTheme.BONE), 560); dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vb.add_child(dl)
		var vl = _wrap(UiTheme.label("\"%s\"" % str(cd.get("verse", "")), 26, Color(UiTheme.BONE_DIM, 0.85)), 560); vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vb.add_child(vl)
		var sp = Control.new(); sp.size_flags_vertical = Control.SIZE_EXPAND_FILL; vb.add_child(sp)
		var pay = UiTheme.label("It pays:  +10% silver  ·  +10% loot rarity", 26, Color(UiTheme.GOLD, 0.9)); pay.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vb.add_child(pay)
		var forever = UiTheme.label("Carried for every cycle after this one.", 24, Color(UiTheme.BONE_DIM, 0.7)); forever.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vb.add_child(forever)
		var bt = _pill("Take this curse", col, true, 0, 96)
		bt.pressed.connect(func():
			Sfx.play("bell", -6)
			Endless.choose(cid)
			Game.msg("Cursed: %s." % str(cd.name), col.lerp(UiTheme.BONE, 0.3))
			Game.save_game()
			main._close_panel()
			if Endless.pending_picks() > 0: curse_picker(main, then)
			elif then.is_valid(): then.call())
		vb.add_child(bt)
		row.add_child(pc)
	if not Endless.curses().is_empty():
		var h = HBoxContainer.new(); h.add_theme_constant_override("separation", 12); v.add_child(h)
		h.add_child(UiTheme.label("Already carried:", 26, UiTheme.BONE_DIM))
		curse_strip(main, h, 30.0)

## Small curse seals in a row; tapping lists what they do.
static func curse_strip(main, parent: Control, r: float = 30.0, ids: Array = []) -> Control:
	if ids.is_empty(): ids = Endless.curses()
	var b = Button.new(); b.flat = true; b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(maxf(r * 2.4, ids.size() * r * 2.3 + 10), r * 2.4)
	b.draw.connect(func():
		for i in ids.size(): draw_curse_chip(b, Vector2(r * 1.2 + i * r * 2.3, b.size.y * 0.5), r, ids[i]))
	b.pressed.connect(func(): Sfx.play("click"); main.show_text("Curses carried", curses_text(ids)))
	parent.add_child(b)
	return b

static func curses_text(ids: Array = []) -> String:
	if ids.is_empty(): ids = Endless.curses()
	if ids.is_empty(): return "You carry no curse. Not yet."
	var lines: Array = []
	for id in ids:
		var cd = Endless.curse(id)
		lines.append("[color=#%s][b]%s[/b][/color] — %s" % [Endless.curse_color(id).lerp(UiTheme.BONE, 0.3).to_html(false), cd.name, cd.desc])
	lines.append("\n[color=#c9a45a]Each curse adds 10%% silver and 10%% loot rarity: +%d%% now.[/color]" % int(round((Endless.silver_mult({"wcurse": ""}) - 1.0) * 100.0)) if ids == Endless.curses() else "")
	return "\n".join(lines)

# ------------------------------------------------------------------ the Tallied Road
## The milepost's fourth card (from tier 3): this week's seeded road, your best score this week, the board.
static func weekly_card(main, row: Control) -> Control:
	if not Endless.weekly_unlocked(): return null
	var wk = Endless.iso_week()
	var r: Dictionary = Endless.weekly_road(wk.key)
	var b: Dictionary = Data.biomes[r.biome]
	var pc = PanelContainer.new(); pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; pc.custom_minimum_size = Vector2(470, 0)
	var psb = UiTheme.card_box(RED.darkened(0.2), false); psb.set_content_margin_all(0); psb.bg_color = Color(0.08, 0.035, 0.035, 0.94)
	pc.add_theme_stylebox_override("panel", psb)
	var vb = VBoxContainer.new(); vb.add_theme_constant_override("separation", 8); pc.add_child(vb)
	var ban = Control.new(); ban.custom_minimum_size = Vector2(0, 190); ban.clip_contents = true
	ban.draw.connect(func():
		var sz = ban.size
		for i in 12:
			ban.draw_rect(Rect2(0, sz.y * i / 12.0, sz.x, sz.y / 12.0 + 1), Color(0.32, 0.06, 0.05).lerp(Color(0.05, 0.02, 0.025), float(i) / 11.0))
		ban.draw_colored_polygon(PackedVector2Array([Vector2(sz.x * 0.46, sz.y * 0.55), Vector2(sz.x * 0.54, sz.y * 0.55), Vector2(sz.x * 0.85, sz.y), Vector2(sz.x * 0.15, sz.y)]), Color(0.16, 0.1, 0.08))
		# the tally, cut into the sky: four strokes and the fifth across
		var x0 = sz.x * 0.5 - 90
		for i in 4:
			ban.draw_line(Vector2(x0 + i * 40, 34), Vector2(x0 + i * 40 + 6, 120), Color(UiTheme.BONE, 0.85), 8.0, true)
		ban.draw_line(Vector2(x0 - 20, 104), Vector2(x0 + 150, 46), Color(1, 0.45, 0.35, 0.9), 8.0, true)
		Widgets.text(ban, Vector2(16, sz.y - 16), wk.key, 24, UiTheme.BONE, HORIZONTAL_ALIGNMENT_LEFT, -1, null, 4)
		Widgets.text(ban, Vector2(sz.x - 236, sz.y - 16), "Area level %d" % Data.area_level(r.tier, Game.profile.cycle), 24, UiTheme.BONE, HORIZONTAL_ALIGNMENT_RIGHT, 220, null, 4))
	vb.add_child(ban)
	var inner = VBoxContainer.new(); inner.add_theme_constant_override("separation", 4); inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var mc = MarginContainer.new(); mc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "bottom"]: mc.add_theme_constant_override("margin_" + side, 22)
	mc.add_child(inner); vb.add_child(mc)
	inner.add_child(UiTheme.title_label("The Tallied Road", 42, Color(1, 0.62, 0.5)))
	inner.add_child(UiTheme.label("%s · tier %d · this week" % [b.name, r.tier], 26, Color(1, 0.72, 0.6).lerp(UiTheme.BONE, 0.4)))
	var mn: Array = r.mods.map(func(m): return str(Data.mods.road[m].name))
	inner.add_child(_wrap(UiTheme.label("◆ " + "  ◆ ".join(mn), 24, Color(1, 0.7, 0.5)), 420))
	var wc = str(r.get("wcurse", ""))
	if wc != "":
		var ch = HBoxContainer.new(); inner.add_child(ch)
		curse_strip(main, ch, 22.0, [wc])
		ch.add_child(_wrap(UiTheme.label(Endless.curse(wc).name, 24, Endless.curse_color(wc).lerp(UiTheme.BONE, 0.4)), 340))
	var best := Endless.weekly_best(wk.key)
	inner.add_child(UiTheme.label("Best this week: %s" % (str(best) if best >= 0 else "not walked"), 26, UiTheme.GOLD if best >= 0 else UiTheme.BONE_DIM))
	var sp = Control.new(); sp.size_flags_vertical = Control.SIZE_EXPAND_FILL; inner.add_child(sp)
	var hb = HBoxContainer.new(); hb.add_theme_constant_override("separation", 10); inner.add_child(hb)
	var go = _pill("Walk it", RED.lightened(0.2), true, 0, 96); go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.pressed.connect(func(): Sfx.play("click"); main.go_run(Endless.weekly_road(wk.key)))
	hb.add_child(go)
	var bd = _pill("Board", UiTheme.GOLD_DIM, false, 150, 96)
	bd.pressed.connect(func(): Sfx.play("click"); board(main))
	hb.add_child(bd)
	row.add_child(pc)
	return pc

static func board(main) -> void:
	var v: VBoxContainer = main._open_panel("The Tallied Road — your last eight weeks", Vector2(900, 640))
	var rules = _wrap(UiTheme.label("Every player on this build walks the same road each week: the same woods, the same three modifiers, the same curse. Score: 10 a kill; come home alive for a point for every second under fifteen minutes, your silver, 40 an item and 300 for the master.", 26, UiTheme.BONE_DIM), 1500)
	v.add_child(rules)
	var rows: Array = Endless.st().weekly.board
	var cur = Endless.iso_week().key
	if rows.is_empty():
		v.add_child(UiTheme.label("No Tallied Road walked yet.", 32, UiTheme.BONE_DIM))
	var top := 0
	for r in rows: top = maxi(top, int(r.score))
	for r in rows:
		var h = HBoxContainer.new(); h.add_theme_constant_override("separation", 26); v.add_child(h)
		var wl = UiTheme.label(str(r.week) + ("  (this week)" if str(r.week) == cur else ""), 30, UiTheme.GOLD if str(r.week) == cur else UiTheme.BONE)
		wl.custom_minimum_size = Vector2(420, 0); h.add_child(wl)
		var bar = Control.new(); bar.custom_minimum_size = Vector2(560, 46)
		var f = float(r.score) / maxf(1.0, top)
		var okc: bool = r.get("ok", false)
		bar.draw.connect(func():
			bar.draw_rect(Rect2(0, 10, bar.size.x, 26), Color(0.1, 0.08, 0.08))
			bar.draw_rect(Rect2(0, 10, bar.size.x * f, 26), Color(1, 0.6, 0.4) if okc else Color(0.6, 0.25, 0.2)))
		h.add_child(bar)
		var sl = UiTheme.title_label(str(r.score), 34, UiTheme.BONE); sl.custom_minimum_size = Vector2(160, 0); h.add_child(sl)
		var cls = str(r.get("cls", ""))
		h.add_child(UiTheme.label("%d kills · %d:%02d · %s%s" % [int(r.kills), int(r.secs) / 60, int(r.secs) % 60, "home" if okc else "fell", (" · " + str(Data.classes[cls].name)) if Data.classes.has(cls) else ""], 26, UiTheme.BONE_DIM))
