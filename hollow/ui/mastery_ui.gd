class_name MasteryUi
extends RefCounted
## v0.6 menus: mastery strip on the skills panel, the two-card path choice, the Quartermaster's
## Siege Mark shop, Workshop appearance and the Ritual Circle path respec. Touch sized (2340x1080).

const ROMAN := ["0", "I", "II", "III", "IV", "V"]
const KEY_NAMES := {"radius": "Radius", "arc": "Arc", "range": "Reach", "cd": "Cooldown", "cost": "Spirit cost", "count": "Projectiles",
	"pierce": "Pierce", "chain": "Chains", "dur": "Duration", "dist": "Dash distance", "leap": "Leap", "speed": "Projectile speed",
	"stun": "Stun", "leech": "Leech", "cast": "Cast time", "knock": "Knockback", "wmult": "Weapon damage", "trail_dur": "Trail duration",
	"execute": "Execute below", "spread": "Spread", "lingers": "Lingers", "invuln": "Invulnerable", "ward": "Ward", "crit_dmg": "Crit damage"}

# ------------------------------------------------------------------ skills panel strip
## Rank pips, XP bar, chosen paths and the buttons (choose a path / read a tome).
static func strip(main, sid: String, refresh: Callable, compact: bool = false) -> Control:
	var c: Dictionary = Game.ch()
	var e: Dictionary = Mastery.entry(c, sid)
	var col = Color.html(Data.skills[sid].get("color", "#c9a45a"))
	var row = HBoxContainer.new(); row.add_theme_constant_override("separation", 18)
	var bar = Control.new(); bar.custom_minimum_size = Vector2(560 if not compact else 480, 66)
	bar.draw.connect(func(): _draw_bar(bar, e, col))
	row.add_child(bar)
	var names: Array = []
	for t in [3, 5]:
		var o = Mastery.option(sid, t, e.get("branch%d" % t, ""))
		if not o.is_empty(): names.append(o.name)
	if not names.is_empty():
		var pl = UiTheme.label("  ·  ".join(names), 26, UiTheme.GOLD)
		pl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(pl)
	var pend = Mastery.pending(c, sid)
	if pend > 0:
		var b = _pill_btn("Choose rank %s form" % ROMAN[pend], UiTheme.GOLD, true)
		b.pressed.connect(func(): Sfx.play("click"); open_branch(main, sid, pend))
		row.add_child(b)
	if int(c.get("mtomes", 0)) > 0 and int(e.rank) < Mastery.max_rank():
		var tb = _pill_btn("Read tome (%d)" % int(c.mtomes), UiTheme.SPIRIT, false)
		tb.pressed.connect(func():
			if Mastery.add_rank(c, sid):
				c.mtomes = int(c.mtomes) - 1
				Sfx.play("mastery_rank", -2)
				Game.msg("%s — Mastery %s" % [Data.skills[sid].name, ROMAN[int(e.rank)]], Color(1, 0.86, 0.45))
				if Game.player: Game.player.recalc()
			refresh.call())
		row.add_child(tb)
	return row

static func _draw_bar(ci: Control, e: Dictionary, col: Color) -> void:
	var s = ci.size
	var r: int = int(e.get("rank", 0))
	var font = UiTheme.serif()
	# five diamonds
	for i in 5:
		var c = Vector2(22 + i * 40, s.y * 0.5)
		var d = 15.0
		var pts = PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0)])
		var filled = i < r
		var big = i == 2 or i == 4
		if big: pts = PackedVector2Array([c + Vector2(0, -d * 1.25), c + Vector2(d * 1.25, 0), c + Vector2(0, d * 1.25), c + Vector2(-d * 1.25, 0)])
		ci.draw_colored_polygon(pts, Color(col.lerp(UiTheme.GOLD, 0.4), 1.0) if filled else Color(0.12, 0.1, 0.1, 0.9))
		var pl = pts.duplicate(); pl.append(pts[0])
		ci.draw_polyline(pl, UiTheme.GOLD if (filled or big) else Color(UiTheme.ASH, 0.8), 2.0, true)
	# xp bar
	var x0 = 222.0
	var w = s.x - x0 - 8
	var by = s.y * 0.56
	ci.draw_rect(Rect2(x0, by, w, 14), Color(0.08, 0.07, 0.07, 0.95))
	ci.draw_rect(Rect2(x0, by, w * Mastery.progress(e), 14), col.lerp(UiTheme.GOLD, 0.3))
	ci.draw_rect(Rect2(x0, by, w, 14), Color(UiTheme.GOLD_DIM, 0.8), false, 2.0)
	var th = Mastery.thresholds()
	var txt = "Mastery %s" % ROMAN[r]
	if r < Mastery.max_rank(): txt += "   %d / %d" % [int(e.get("xp", 0.0)), int(th[r])]
	else: txt += "   mastered"
	Widgets.text(ci, Vector2(x0, by - 10), txt, 24, UiTheme.BONE, HORIZONTAL_ALIGNMENT_LEFT, -1, font, 4)

static func _pill_btn(t: String, col: Color, primary: bool) -> Button:
	var b = Button.new(); b.text = t
	b.custom_minimum_size = Vector2(0, 70)
	b.add_theme_font_size_override("font_size", 26)
	var sb = UiTheme.pill_box(Color(col, 0.22 if primary else 0.12), Color(col, 0.95), 34, 26, 8)
	b.add_theme_stylebox_override("normal", sb)
	var sh = sb.duplicate(); sh.bg_color = Color(col, 0.38)
	b.add_theme_stylebox_override("hover", sh); b.add_theme_stylebox_override("pressed", sh); b.add_theme_stylebox_override("focus", sb)
	b.add_theme_color_override("font_color", UiTheme.BONE if not primary else col.lightened(0.35))
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b

# ------------------------------------------------------------------ the path choice
static func open_branch(main, sid: String, tier: int) -> void:
	var sk: Dictionary = Data.skills[sid]
	var col = Color.html(sk.get("color", "#c9a45a"))
	var v: VBoxContainer = main._open_panel("%s — Mastery %s" % [sk.name, ROMAN[tier]], Vector2(1180, 700))
	var sub = UiTheme.label("Two paths open. Each changes how the skill plays; the choice can be unlearned at the Ritual Circle for silver.", 28, UiTheme.BONE_DIM)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; sub.custom_minimum_size = Vector2(1780, 0)
	v.add_child(sub)
	var row = HBoxContainer.new(); row.add_theme_constant_override("separation", 40); row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(row)
	for o in Mastery.options(sid, tier):
		row.add_child(_branch_card(main, sid, tier, o, col))
	var back = Button.new(); back.text = "Later"; back.custom_minimum_size = Vector2(300, 86)
	back.size_flags_horizontal = Control.SIZE_SHRINK_END
	back.pressed.connect(func(): Sfx.play("click"); main.open_skills())
	v.add_child(back)

static func _branch_card(main, sid: String, tier: int, o: Dictionary, col: Color) -> Control:
	var pc = PanelContainer.new()
	pc.custom_minimum_size = Vector2(900, 560)
	pc.add_theme_stylebox_override("panel", UiTheme.card_box(col, true))
	var v = VBoxContainer.new(); v.add_theme_constant_override("separation", 12); pc.add_child(v)
	var top = HBoxContainer.new(); top.add_theme_constant_override("separation", 22); v.add_child(top)
	var ic = Control.new(); ic.custom_minimum_size = Vector2(130, 130)
	ic.draw.connect(func():
		Widgets.disc(ic, Vector2(65, 65), 58, Color(col, 0.18), col.lerp(UiTheme.GOLD, 0.4), 4.0)
		Icons.draw(ic, o.get("icon", "rune"), Vector2(65, 65), 36, col.lightened(0.35)))
	top.add_child(ic)
	var tv = VBoxContainer.new(); top.add_child(tv)
	tv.add_child(UiTheme.title_label(o.name, 46, UiTheme.GOLD))
	tv.add_child(UiTheme.label("RANK %s PATH" % ROMAN[tier], 24, col.lightened(0.2)))
	var d = UiTheme.label(o.desc, 32, UiTheme.BONE)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; d.custom_minimum_size = Vector2(840, 0)
	v.add_child(d)
	var lines = change_lines(sid, o)
	if not lines.is_empty():
		var cl = UiTheme.label("\n".join(lines.map(func(s): return "•  " + s)), 26, UiTheme.BONE_DIM)
		cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; cl.custom_minimum_size = Vector2(840, 0)
		v.add_child(cl)
	var sp = Control.new(); sp.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(sp)
	var b = _pill_btn("Take this form", UiTheme.GOLD, true)
	b.custom_minimum_size = Vector2(420, 92)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func():
		if Mastery.choose(Game.ch(), sid, tier, o.id):
			Sfx.play("branch_pick", -2)
			Game.msg("%s: %s" % [Data.skills[sid].name, o.name], Color(1, 0.86, 0.45))
			if Game.player:
				Game.player.recalc()
				if not Mastery.fx("rank_up", [Game.player.global_position, col]): Fx.ring(Game.player.global_position, 2.6, col, 0.6)
		main.open_skills())
	v.add_child(b)
	return pc

## Plain-words list of the numbers a path changes.
static func change_lines(sid: String, o: Dictionary) -> Array:
	var out: Array = []
	var base: Dictionary = Data.skills[sid]
	var mo = float(o.get("more", 0.0))
	if mo != 0.0: out.append("%s%d%% damage" % ["+" if mo > 0 else "", int(mo)])
	for k in o.get("mul", {}):
		if not base.has(k): continue
		var m = float(o.mul[k])
		out.append("%s ×%s" % [KEY_NAMES.get(k, k.capitalize()), str(snappedf(m, 0.01))])
	for k in o.get("add", {}):
		var a = float(o.add[k])
		var unit = "s" if k in ["cd", "dur"] else ("%" if k in ["leech", "crit_dmg"] else "")
		out.append("%s %s%s%s" % [KEY_NAMES.get(k, k.capitalize()), "+" if a > 0 else "", str(snappedf(a, 0.1)).trim_suffix(".0"), unit])
	var st: Dictionary = o.get("set", {})
	for f in o.get("flags", []):
		var line := ""
		match f:
			"fissure": line = "New: a %dm fissure erupts 0.5s later for %d%%" % [int(st.get("fis_len", 6)), int(float(st.get("fis_mult", 0.6)) * 100)]
			"nth": line = "New: every %d%s use is a heavy blow (×%s damage)" % [int(st.get("nth", 3)), "th" if int(st.get("nth", 3)) > 3 else "rd", str(st.get("nth_mult", 1.5))]
			"burst_kill", "mark_burst": line = "New: slain foes burst for %d%% of their life in %dm" % [int(float(st.get("burst_pct", 0.2)) * 100), int(st.get("burst_r", 3.5))]
			"echo": line = "New: the skill repeats %s for %d%%" % ["twice" if int(st.get("echo_n", 1)) > 1 else "once", int(float(st.get("echo", 0.5)) * 100)]
			"zone": line = "New: leaves ground (%dm, %ss) that hurts foes inside" % [int(st.get("zone_r", 3)), str(st.get("zone_dur", 4))]
			"orbit": line = "New: %d orbs circle you at %sm" % [int(st.get("orbit_n", 3)), str(st.get("orbit_r", 2.4))]
			"pull", "zone_pull": line = "New: drags foes toward the centre"
			"charges": line = "New: %d charges" % int(st.get("charges", 2))
			"multi": line = "New: %d at once" % int(st.get("multi", 3))
			"split": line = "New: projectiles split on hit"
			"bounce": line = "New: projectiles bounce to %d more foes" % int(st.get("bounces", 1))
			"seek": line = "New: projectiles seek foes"
			"giant": line = "New: more damage the bigger the foe"
			"far": line = "New: up to 40% more damage at range"
			"pulse": line = "New: strikes foes within %sm every second while active" % str(st.get("pulse_r", 4))
			"pulse_once": line = "New: a %sm blast when used" % str(st.get("pulse_r", 4))
			"shield": line = "New: a shield of %d%% life for 8s" % int(float(st.get("shield_pct", 0.1)) * 100)
			"heal_cast": line = "New: heals %d%% life when used" % int(float(st.get("heal_pct", 0.05)) * 100)
			"heal_hit": line = "New: each hit heals %d%% life" % int(float(st.get("heal_hit", 0.03)) * 100)
			"nova_end": line = "New: a %sm shockwave where you land" % str(st.get("nova_r", 3.5))
			"wave": line = "New: a cutting wave runs %dm forward" % int(st.get("wave_range", 10))
			"chain_hit": line = "New: arcs to %d more foes for %d%%" % [int(st.get("chain_n", 1)), int(float(st.get("chain_mult", 0.5)) * 100)]
			"impact_burst": line = "New: bursts on impact for %d%% in %dm" % [int(float(st.get("impact_mult", 0.5)) * 100), int(st.get("burst_r", 3))]
			"follow": line = "New: follows you"
			"minions": line = "New: %d summoned at once" % int(st.get("minions", 2))
			"recoil": line = "New: the kick throws you 4m back"
			"rearm": line = "New: re-arms once after springing"
			"trail_slow": line = "New: the trail slows foes"
			"mark_status": line = "New: marked foes bleed and slow"
		if line != "": out.append(line)
	for k in st:
		if KEY_NAMES.has(k) and typeof(o.set[k]) in [TYPE_FLOAT, TYPE_INT]:
			var val = float(o.set[k])
			if k == "execute": out.append("Execute below %d%% life" % int(val * 100))
			elif k in ["arc", "spread"]: out.append("%s %d°" % [KEY_NAMES[k], int(val)])
			else: out.append("%s %s" % [KEY_NAMES[k], str(snappedf(val, 0.1)).trim_suffix(".0")])
	return out

# ------------------------------------------------------------------ Quartermaster: Siege Mark shop
static func shop_ui(main, body: VBoxContainer) -> void:
	main._clear(body)
	var c: Dictionary = Game.ch()
	var head = HBoxContainer.new(); head.add_theme_constant_override("separation", 20); body.add_child(head)
	var mk = Control.new(); mk.custom_minimum_size = Vector2(70, 70)
	mk.draw.connect(func():
		Widgets.disc(mk, Vector2(35, 35), 30, Color(0.55, 0.5, 0.95, 0.25), Color(0.8, 0.78, 1.0), 3.0)
		Icons.draw(mk, "shield", Vector2(35, 35), 17, Color(0.85, 0.83, 1.0)))
	head.add_child(mk)
	head.add_child(UiTheme.title_label("%d Siege Marks" % Mastery.marks(), 42, Color(0.82, 0.8, 1.0)))
	var hint = UiTheme.label("   Earned by holding the refuge through the night.", 26, UiTheme.BONE_DIM)
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(hint)
	var sc = main._scroll(); sc.custom_minimum_size = Vector2(1580, 470); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(sc)
	var grid = HFlowContainer.new(); grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 22); grid.add_theme_constant_override("v_separation", 22)
	sc.add_child(grid)
	for it in Mastery.shop_items(c):
		var afford = Mastery.marks() >= int(it.marks)
		var accent = Items.rarity_color("set") if it.kind == "set" else (UiTheme.SPIRIT if it.kind == "tome" else UiTheme.GOLD_DIM)
		var pc = PanelContainer.new(); pc.custom_minimum_size = Vector2(505, 250)
		pc.add_theme_stylebox_override("panel", UiTheme.card_box(accent, false))
		var h = HBoxContainer.new(); h.add_theme_constant_override("separation", 18); pc.add_child(h)
		var ic = Control.new(); ic.custom_minimum_size = Vector2(110, 110)
		var icon_name: String = it.icon
		ic.draw.connect(func():
			Widgets.disc(ic, Vector2(55, 60), 48, Color(accent, 0.15), Color(accent, 0.9), 3.0)
			Icons.draw(ic, icon_name, Vector2(55, 60), 26, accent.lightened(0.3)))
		h.add_child(ic)
		var v = VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(v)
		v.add_child(UiTheme.label(it.name, 32, accent.lightened(0.25)))
		var d = UiTheme.label(it.desc, 24, UiTheme.BONE_DIM); d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; d.custom_minimum_size = Vector2(330, 0)
		v.add_child(d)
		var b = _pill_btn("Buy — %d marks" % int(it.marks), Color(0.8, 0.78, 1.0), afford)
		b.disabled = not afford
		var iid: String = it.id
		b.pressed.connect(func():
			var why = Mastery.buy(c, iid, Game.rng)
			if why == "":
				Sfx.play("relic_equip" if iid.begins_with("set:") else "pickup", -2)
				Game.msg("Bought: %s" % it.name, Color(0.82, 0.8, 1.0))
				Game.save_game()
			else:
				Game.msg(why, Color.ORANGE)
			shop_ui(main, body))
		v.add_child(b)
		grid.add_child(pc)

# ------------------------------------------------------------------ Workshop: appearance
static func looks_ui(main, body: VBoxContainer) -> void:
	main._clear(body)
	var c: Dictionary = Game.ch()
	var cost = Mastery.look_cost()
	var hint = UiTheme.label("Keep the look of anything you have found on a slot. Each change costs %s. Stats never change." % Game.cost_text(cost), 26, UiTheme.BONE_DIM)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; hint.custom_minimum_size = Vector2(1560, 0)
	body.add_child(hint)
	var sc = main._scroll(); sc.custom_minimum_size = Vector2(1580, 470); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(sc)
	var list = VBoxContainer.new(); list.size_flags_horizontal = Control.SIZE_EXPAND_FILL; list.add_theme_constant_override("separation", 14)
	sc.add_child(list)
	for slot in ["weapon", "offhand", "head", "chest", "hands", "feet"]:
		var eq = c.equip.get(slot)
		var cur = c.get("looks", {}).get(slot)
		var pc = PanelContainer.new(); pc.add_theme_stylebox_override("panel", UiTheme.card_box(UiTheme.GOLD_DIM, cur != null))
		list.add_child(pc)
		var v = VBoxContainer.new(); pc.add_child(v)
		var top = HBoxContainer.new(); top.add_theme_constant_override("separation", 16); v.add_child(top)
		var ic = Control.new(); ic.custom_minimum_size = Vector2(70, 70)
		var sl: String = slot
		ic.draw.connect(func(): Icons.draw(ic, Icons.for_item({"slot": sl}), Vector2(35, 35), 22, UiTheme.BONE_DIM))
		top.add_child(ic)
		var nm = UiTheme.label(Data.SLOT_NAMES.get(slot, slot), 32, UiTheme.GOLD); nm.custom_minimum_size = Vector2(200, 0); nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(nm)
		var now_t = "empty slot" if eq == null else ("looks like: %s" % cur.get("name", "a kept look") if cur != null else "its own look (%s)" % eq.name)
		var nl = UiTheme.label(now_t, 26, UiTheme.BONE if cur != null else UiTheme.BONE_DIM); nl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(nl)
		if cur != null:
			var rb = _pill_btn("Own look", UiTheme.ASH, false)
			rb.pressed.connect(func():
				c.looks.erase(sl)
				Sfx.play("click")
				if Game.player: Game.player.recalc()
				looks_ui(main, body))
			top.add_child(rb)
		var flow = HFlowContainer.new(); flow.add_theme_constant_override("h_separation", 12); flow.add_theme_constant_override("v_separation", 10)
		v.add_child(flow)
		var choices = Mastery.look_choices(c, slot)
		if eq == null:
			flow.add_child(UiTheme.label("Equip something here first.", 24, UiTheme.ASH))
		elif choices.size() <= 1:
			flow.add_child(UiTheme.label("Find more %s gear to keep its look." % Data.SLOT_NAMES.get(slot, slot).to_lower(), 24, UiTheme.ASH))
		for ch_ in choices:
			var col = Items.rarity_color(ch_.rarity)
			var b = _pill_btn(ch_.name, col, false)
			b.add_theme_color_override("font_color", col.lerp(UiTheme.BONE, 0.2))
			b.disabled = eq == null
			var look: Dictionary = ch_.look
			b.pressed.connect(func():
				if not Game.spend(cost): Game.msg("Not enough: %s" % Game.cost_text(cost), Color.ORANGE); return
				if typeof(c.get("looks")) != TYPE_DICTIONARY: c["looks"] = {}
				c.looks[sl] = look.duplicate()
				Sfx.play("relic_equip", -2)
				Game.msg("%s now looks like %s" % [Data.SLOT_NAMES.get(sl, sl), look.get("name", "")], Color(0.85, 0.8, 0.6))
				Mastery.mark("look_set")
				if Game.player: Game.player.recalc()
				looks_ui(main, body))
			flow.add_child(b)

# ------------------------------------------------------------------ Ritual Circle: unlearn paths
static func respec_ui(main, body: VBoxContainer, refresh: Callable) -> void:
	var c: Dictionary = Game.ch()
	var any := false
	for sid in c.get("known", []):
		var e = Mastery.entry(c, sid)
		if e.branch3 == "" and e.branch5 == "": continue
		if not any:
			body.add_child(UiTheme.label("Unlearn a mastery form (the ranks stay; choose again on the Skills panel):", 26, Color(0.8, 0.6, 1)))
			any = true
		var names: Array = []
		for t in [3, 5]:
			var o = Mastery.option(sid, t, e.get("branch%d" % t, ""))
			if not o.is_empty(): names.append(o.name)
		var cost = Mastery.respec_cost(c, sid)
		var s: String = sid
		var shown = int(Endless.price({"silver": cost}).silver)   # v1.0: the label shows what Game.spend charges (Ledger of Debts)
		body.add_child(main._btn("Unlearn %s: %s — %d silver" % [Data.skills[sid].name, " / ".join(names), shown], func():
			if Game.spend({"silver": cost}):
				Mastery.respec(c, s)
				if Game.player: Game.player.recalc()
				Game.msg("%s: the paths close. Choose again." % Data.skills[s].name, Color(0.8, 0.6, 1))
				refresh.call()
			else: Game.msg("Not enough silver.", Color.ORANGE)))
