class_name Hud
extends Control
## Illuminated-manuscript HUD: parchment panels, ink outlines, gem bars.
var play: PlayScene
const ERA_BAR := Color(0.55, 0.4, 0.15)
const PARCH := Color(0.93, 0.87, 0.72, 0.92)
const INK := Color(0.16, 0.12, 0.2)
const GOLD := Color(0.78, 0.6, 0.22)

var _fit_safe: Callable
var _fit_touch := false
func _ready() -> void:
	_fit_safe = UiKit.fit_safe(self)
	_fit_touch = Touch.active
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(dt: float) -> void:
	if Touch.active != _fit_touch and _fit_safe.is_valid():       # the touch layer switched on after this node was built: take the notch insets now
		_fit_touch = Touch.active; _fit_safe.call()
	_since_draw += dt
	var busy := play != null and is_instance_valid(play) and (play.open_panel_id() != "" or not play.death_card.is_empty() or (is_inside_tree() and get_tree().paused))
	if redraw_due(Touch.active, busy, _since_draw): _since_draw = 0.0; queue_redraw()

var _since_draw := 0.0
const PHONE_REDRAW_S := 0.05
## The HUD records a lot of text every redraw (about a third of the script time of a play frame on the test machine). On a phone it redraws about 20 times a second while the game
## is being played, and every frame while a panel, the heir card or the pause menu is up (scrolling and taps must feel immediate). A desktop redraws every frame as before.
static func redraw_due(touch: bool, busy: bool, since: float) -> bool:
	return (not touch) or busy or since >= PHONE_REDRAW_S

## The "Your people" status box: under the clock on a desktop; on a phone in the free space under the minimap, or, left-handed (button cluster and minimap swap sides), at the right under the minimap.
const CIV_BOX_PHONE_W := 244.0          # ends at x 258 at the left: the teaching hint box starts at x 262
static func civ_box_rect(view_w: float, n_lines: int) -> Rect2:
	var h := 14.0 + float(n_lines) * 17.0
	if not Touch.active: return Rect2(view_w - 250.0, 92.0, 236.0, h)
	if Settings.lefty: return Rect2(view_w - 14.0 - CIV_BOX_PHONE_W, 460.0, CIV_BOX_PHONE_W, h)          # a little wider than on a desktop (236): its text is drawn two sizes larger on a phone (UiKit.fs)
	return Rect2(14.0, 408.0, CIV_BOX_PHONE_W, h)

## Left-handed play on a phone: the hold buttons fill the bottom left (ACT, the right-most, ends at about x 448 on the 1024 view) and the people box sits at the bottom right (from view width - 258), so
## the event log and the teaching hint box live between the two. `h` is the box height; the box bottom is where the right-handed log's is (28 above the view's bottom edge). Run 28: before this the
## buttons were drawn over the log and the hint box.
static func lefty_log_rect(view: Vector2, h: float) -> Rect2:
	var x := 400.0 + 47.6 * Settings.touch_scale + 14.0
	var right := view.x - 14.0 - CIV_BOX_PHONE_W - 8.0
	return Rect2(x, view.y - 28.0 - h, clampf(right - x, 200.0, 400.0), h)

## Left-handed phones: the numbered doctrine / heir buttons (centres at x = view width / 2 + 10 + 90 i, y = view height - 70, radius 34) lie exactly on the left-handed log rectangle (run 31), so the log is not drawn while they are up;
## the people box already says "Choose a doctrine: tap 1, 2 or 3". Right-handed play narrows the log instead (see the chronicle code in `_draw`).
static func log_hidden_by_picks(touch: bool, lefty: bool, picks_up: bool) -> bool:
	return touch and lefty and picks_up

## The darkening behind a full-screen panel covers the whole screen, including the strips this node leaves free for a notch.
func _dim(a: float) -> void:
	draw_rect(Rect2(-position, get_viewport_rect().size), Color(0.04, 0.03, 0.1, a))

func _panel(r: Rect2, a: float = 1.0) -> void:
	var sh := r; sh.position += Vector2(3, 4)
	draw_rect(sh, Color(0, 0, 0, 0.25 * a))
	draw_rect(r, Color(PARCH.r, PARCH.g, PARCH.b, PARCH.a * a))
	draw_rect(r, INK, false, 2.0)
	draw_rect(r.grow(-4), Color(GOLD.r, GOLD.g, GOLD.b, 0.6), false, 1.0)

func _bar(p: Vector2, w: float, v: float, col: Color, label: String) -> void:
	var f := ThemeDB.fallback_font
	draw_rect(Rect2(p, Vector2(w, 12)), Color(0.2, 0.15, 0.2, 0.5))
	draw_rect(Rect2(p, Vector2(w * clampf(v, 0, 1), 12)), col)
	draw_rect(Rect2(p + Vector2(0, 1), Vector2(w * clampf(v, 0, 1), 4)), Color(1, 1, 1, 0.25))
	draw_rect(Rect2(p, Vector2(w, 12)), INK, false, 1.5)
	draw_string(f, p + Vector2(w + 8, 11), label, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.fs(12), INK)

var _tips: Array = []                 # [[Rect2, tooltip id]] registered while drawing, read after
var tip_mouse := Vector2(-1, -1)      # tests and screenshots set this; otherwise the real mouse is used
func _tip(r: Rect2, id: String) -> void:
	_tips.append([r, id])

func _draw_tooltip(f: Font) -> void:
	if not Settings.tooltips or Touch.active: return          # no hover on a phone: a tip would stick where the last tap was
	if play.show_help or not play.death_card.is_empty(): return
	var m: Vector2 = tip_mouse if tip_mouse.x >= 0.0 else get_local_mouse_position()
	var txt := Tooltips.at(_tips, m)
	if txt == "": return
	var w := 300.0
	var lines := int(ceil(f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x / (w - 20.0))) + 1
	var r := Rect2(m + Vector2(16, 18), Vector2(w, 14 + lines * 15))
	r.position.x = minf(r.position.x, size.x - w - 8.0); r.position.y = minf(r.position.y, size.y - r.size.y - 8.0)
	draw_rect(r, Color(0.08, 0.06, 0.12, 0.94)); draw_rect(r, GOLD, false, 1.5)
	draw_multiline_string(f, r.position + Vector2(10, 20), txt, HORIZONTAL_ALIGNMENT_LEFT, w - 20.0, 12, -1, Color(0.97, 0.93, 0.82))

## The potential-mate panel: centred on a desktop; on a phone it starts after the stats panel and ends before the clock panel (a 16:9 phone view is only 1024 wide).
static func mate_panel_rect(view_w: float) -> Rect2:
	var mx := maxf(view_w * 0.5 - 260, 410.0 if Touch.active else 0.0)
	if Touch.active and view_w < 1200.0: mx = 326.0
	return Rect2(mx, 14, minf(520.0, view_w - 260.0 - mx) if Touch.active else 520.0, 92)

## Phones: where the potential-mate panel is this frame (Rect2() when it is not shown or there is only one candidate); a tap on it shows the next candidate.
var mate_rect := Rect2()
## Phones: tappable rows of the open panel this frame, each {rect, kind, idx} (the diplomacy panel's contact and action rows).
var panel_taps: Array = []
## Run 43: the open full-screen panel's rectangle this frame, in this node's coordinates (Rect2() when none is drawn): a touch inside it belongs to the panel, never to the walking stick.
var panel_area := Rect2()

func _draw() -> void:
	mate_rect = Rect2()
	panel_taps.clear()
	panel_area = Rect2()
	if play == null or play.sim == null or play.backdrop or play.photo_hide: return
	_tips.clear()
	var f := ThemeDB.fallback_font
	var p := play.player
	if Touch.active and PhoneHud.on:          # WP3 phone strip (game/phone_hud.gd): vitals, one goal line, one-line toasts; the rest is behind the MENU drawer
		mate_rect = PhoneHud.draw(self, f)
		if not play.death_card.is_empty() or play.open_panel_id() != "": mate_rect = Rect2()
		if not is_instance_valid(p) and play.observer: draw_string(f, Vector2(size.x * 0.5 - 120, 60), "OBSERVING THE WORLD", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1))
		_draw_panels(f)
		return
	if is_instance_valid(p):
		_panel(Rect2(14, 14, 300, 128))
		draw_string(f, Vector2(26, 38), p.sp_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, INK)
		var stage := "juvenile" if not p.is_adult() else ("elder" if p.age_s > p.life_s * 0.75 else "adult")
		draw_string(f, Vector2(26, 56), "Generation %d  ·  %s  ·  %d kills" % [play.generation, stage, p.kills], HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.fs(12), INK.lightened(0.2))
		_tip(Rect2(20, 26, 290, 38), "name")
		for t in [[64, "hp"], [82, "fed"], [100, "stamina"], [118, "age"]]: _tip(Rect2(20, t[0], 290, 16), t[1])
		_bar(Vector2(26, 66), 170, p.hp / p.hp_max, Color(0.78, 0.24, 0.26), "HP %d" % int(p.hp))
		_bar(Vector2(26, 84), 170, p.energy, Color(0.88, 0.62, 0.2), "Fed")
		_bar(Vector2(26, 102), 170, p.stamina, Color(0.35, 0.65, 0.4), "Stamina")
		_bar(Vector2(26, 120), 170, p.age_s / p.life_s, Color(0.45, 0.4, 0.7), "Age")
		# ability bar
		var abil := [["LMB", "Strike", p.cooldown / 0.6], ["Shift", "Dodge", 1.0 - p.stamina if p.stamina < 0.25 else 0.0], ["Q", p.ability_name(), p.abil_cd / 3.5], ["R", "Mate", p.mate_cd / 25.0], ["E", "Graze/Eat", 0.0]]
		if Touch.active: abil = []                 # the on-screen buttons replace the key bar
		var x0 := size.x * 0.5 - abil.size() * 52.0 + 90.0
		for i in abil.size():
			var r := Rect2(x0 + i * 104, size.y - 78, 98, 62)
			_tip(r, ["ab_strike", "ab_dodge", "ab_ability", "ab_mate", "ab_graze"][mini(i, 4)])
			_panel(r, 0.95)
			draw_string(f, r.position + Vector2(8, 22), abil[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GOLD.darkened(0.3))
			draw_string(f, r.position + Vector2(8, 46), abil[i][1], HORIZONTAL_ALIGNMENT_LEFT, 86, 11, INK)
			var cd: float = clampf(abil[i][2], 0, 1)
			if cd > 0.0: draw_rect(Rect2(r.position + Vector2(0, 62 * (1.0 - cd)), Vector2(98, 62 * cd)), Color(0.1, 0.1, 0.2, 0.35))
	# mate chooser readout
	if is_instance_valid(p):
		var cands := play.mate_candidates(p)
		if not cands.is_empty():
			var o: Critter = cands[play.mate_pick % cands.size()]
			var mr := mate_panel_rect(size.x)
			_tip(mr, "mate_box")
			if Touch.active and cands.size() > 1 and play.death_card.is_empty(): mate_rect = mr
			_panel(mr, 0.92)
			draw_string(f, mr.position + Vector2(12, 24), "Potential mate %d/%d — %s" % [play.mate_pick % cands.size() + 1, cands.size(), o.display_name()], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
			var tr2 := play.mate_traits(p, o)
			var tx := 12.0
			for d in tr2:
				var col := Settings.good() if d[1] > 0 else Settings.bad()
				draw_string(f, mr.position + Vector2(tx, 48), "%s %s%d%%" % [d[0], "+" if d[1] > 0 else "−", int(absf(d[1]) * 100)], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)
				tx += 118
			draw_string(f, mr.position + Vector2(12, 66), Courtship.line(str(o.kind)), HORIZONTAL_ALIGNMENT_LEFT, 500, 11, INK.lightened(0.15))
			draw_string(f, mr.position + Vector2(12, 84), (("Tap here for the next mate · tap MATE to pair" if cands.size() > 1 else "Tap MATE to pair · your young inherit a blend (+ your practice)") if Touch.active else "Z cycle · R pair · your young inherit a blend (+ your practice)"), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, INK.lightened(0.3))
	# world clock + stats
	var alive := 0
	for s in play.sim.species: if s["extinct"] < 0: alive += 1
	var tr := Rect2(size.x - 250, 14, 236, 70)
	_tip(Rect2(tr.position.x, tr.position.y, tr.size.x, 30), "clock"); _tip(Rect2(tr.position.x, tr.position.y + 32, tr.size.x, 18), "species"); _tip(Rect2(tr.position.x, tr.position.y + 50, tr.size.x, 20), "dawns")
	_panel(tr)
	draw_string(f, tr.position + Vector2(12, 26), "Year %d · %s" % [play.year(), play.season_name()], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, INK)
	draw_string(f, tr.position + Vector2(12, 46), "%d species alive · %d lost" % [alive, play.sim.species.size() - alive], HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.fs(12), INK.lightened(0.2))
	draw_string(f, tr.position + Vector2(12, 62), "%d dawns of mind" % play.sim.sapient_events.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.fs(12), INK.lightened(0.2))
	# the civilisation panel: your own people (if any), the world ruler and the race to the sky
	var sim: EcoSim = play.sim
	var lines2: Array = []
	var lines2_ids: Array = []
	var mine: Dictionary = {}
	if is_instance_valid(p):
		for c in sim.civs:
			if c["collapsed"] < 0 and c["sp"] == p.sp and (mine.is_empty() or int(c.get("era",0)) > int(mine.get("era",0))): mine = c
	if not mine.is_empty():
		var mtxt := "Your people: %s" % Civ.ERA_NAMES[int(mine.get("era",0))]
		if int(mine.get("colonies", 0)) > 0: mtxt += " · %d colonies" % int(mine["colonies"])
		if mine.get("transcended_t", -1) >= 0: mtxt = "Your people: transcended"
		lines2.append(mtxt); lines2_ids.append("people_age")
		lines2.append("Seeks %s · %s route" % [mine.get("ambition", "?"), mine.get("path", "?")]); lines2_ids.append("people_seeks")
		lines2.append(Civ.orbit_blocker_text(sim, mine)); lines2_ids.append("people_orbit")
		var off: Array = mine.get("offer", [])
		if not off.is_empty():
			lines2.append("Choose a doctrine: tap 1, 2 or 3" if Touch.active else "Doctrine choice waiting: keys 1-3"); lines2_ids.append("people_doctrine_wait")
		var held: Array = mine.get("doctrines", [])
		if not held.is_empty(): lines2.append("Doctrines: " + ", ".join(held.map(func(i): return Doctrine.POOL[i]["name"]))); lines2_ids.append("people_doctrines")
	if sim.hegemon >= 0:
		var h: Dictionary = sim.civs[sim.hegemon]
		lines2.append("Ruler of the world: %s" % h["name"]); lines2_ids.append("ruler")
	if sim.space_first >= 0:
		var fz: Dictionary = sim.civs[sim.space_first]
		lines2.append("First to orbit: %s (year %d)" % [fz["name"], int(fz["orbit_t"]) / 4]); lines2_ids.append("first_orbit")
	if sim.transcended_first >= 0:
		lines2.append("First to transcend: %s" % sim.civs[sim.transcended_first]["name"]); lines2_ids.append("first_transcend")
	if Touch.active:
		# phones: the box under the clock sat beneath the TRADE / CRAFT / MATE / DIPLO / FOLK / LOG buttons and could not be read. Keep the two lines that matter and put them in the free space under the minimap.
		var keep_ids := ["people_age", "people_doctrine_wait", "ruler", "first_orbit", "first_transcend"]
		var l3: Array = []; var i3: Array = []
		for i in lines2.size():
			if lines2_ids[i] in keep_ids and l3.size() < 2: l3.append(lines2[i]); i3.append(lines2_ids[i])
		lines2 = l3; lines2_ids = i3
	if lines2.size() > 0:
		var cr2 := civ_box_rect(size.x, lines2.size())
		var civ_fs := UiKit.fs(11) if Touch.active else 12          # 13 on a phone (the box is 244 wide), 12 as it always was on a desktop
		_panel(cr2, 0.85)
		for i in lines2.size(): _tip(Rect2(cr2.position.x, cr2.position.y + 12 + i * 17, cr2.size.x, 17), lines2_ids[i])
		for i in lines2.size():
			draw_string(f, cr2.position + Vector2(12, 20 + i * 17), UiKit.ellipsize(f, str(lines2[i]), civ_fs, cr2.size.x - 26.0), HORIZONTAL_ALIGNMENT_LEFT, cr2.size.x - 22.0, civ_fs, INK.lightened(0.1))
	# the first steps (tutorial chain) come first; once they are all done (or hints are off) the objective tracker takes the same place
	if play.player_sp >= 0 and not play.backdrop:
		var steps: Array = Legacy.first_steps(play.acted)
		var left: Array = steps.filter(func(st): return not st["done"])
		if Settings.hints and not left.is_empty():
			var shown: Array = left.slice(0, 3)
			var sr := Rect2(14, 150, 300, 30 + shown.size() * 19)
			_tip(sr, "steps")
			_panel(sr, 0.86)
			draw_string(f, sr.position + Vector2(12, 21), "First steps  %d/%d" % [steps.size() - left.size(), steps.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.fs(13), UiKit.RUST)
			for i in shown.size():
				draw_string(f, sr.position + Vector2(12, 41 + i * 19), "• " + Touch.say(str(shown[i]["text"])), HORIZONTAL_ALIGNMENT_LEFT, 280, UiKit.fs(11), INK)
		else:
			var objs: Array = Legacy.objectives(sim, play.player_sp, play.generation)
			var todo: Array = []; var done := 0
			for ob in objs:
				if ob["done"]: done += 1
				elif todo.size() < 3: todo.append(ob["text"])
			var orr := Rect2(14, 150, 300, 30 + todo.size() * 19)
			_tip(orr, "objectives")
			_panel(orr, 0.82)
			draw_string(f, orr.position + Vector2(12, 21), "Objectives  %d/%d" % [done, objs.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.fs(13), UiKit.RUST)
			for i in todo.size():
				draw_string(f, orr.position + Vector2(12, 41 + i * 19), "• " + str(todo[i]), HORIZONTAL_ALIGNMENT_LEFT, 280, UiKit.fs(12), INK)
	# captions for sound cues (accessibility): a short line per cue, fading out
	if Settings.captions and not play.captions.is_empty():
		var cy := 98.0
		var shown := 0
		for cap in play.captions:
			if Touch.active and shown >= 2: break          # phones: two lines at most, in the gap between the stats panel and the top buttons
			shown += 1
			var a := clampf(float(cap["t"]) / 0.6, 0.0, 1.0)
			var cfs := 12 if Touch.active else 14
			var tw := f.get_string_size(str(cap["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, cfs).x + 28.0
			var cx0 := size.x * 0.5 - tw * 0.5
			if Touch.active:
				cy = maxf(cy, 110.0)                         # below the mate panel
				cx0 = maxf(322.0, minf(cx0, 556.0 - tw))     # right of the stats panel, left of the II / ? buttons
			var crr := Rect2(cx0, cy, tw, 26)
			draw_rect(crr, Color(0.05, 0.04, 0.12, 0.72 * a))
			draw_string(f, crr.position + Vector2(14, 18), str(cap["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, cfs, Color(1, 1, 1, a))
			cy += 30.0
	# teaching hint
	if play.current_hint != "" and is_instance_valid(p) and not get_tree().paused:
		var hl: PackedStringArray = Touch.say(play.current_hint).split("\n")
		if Touch.active:
			# phones: stay between the move stick and the action buttons, and wrap
			var room := size.x - 722.0
			var hw := clampf(room, 260.0, 660.0)
			var hx := 262.0 + maxf(room - hw, 0.0) * 0.5
			if Settings.lefty:          # the hold buttons are at the left (to x 448 on the 1024 view) and the people box at the right (from x 766): the box goes between them (run 28)
				var lr := lefty_log_rect(size, 74.0)
				hx = lr.position.x; hw = lr.size.x
			var hts: Array = []; var th := 0.0
			for k in hl.size():
				var hsz := f.get_multiline_string_size(hl[k], HORIZONTAL_ALIGNMENT_CENTER, hw - 32.0, 15 if k == 0 else 13)
				hts.append(hsz.y); th += hsz.y + 3.0
			var hr2 := Rect2(hx, size.y - 112 - th - 16.0, hw, th + 16.0)
			_panel(hr2, 0.9)
			var hy := hr2.position.y + 8.0
			for k in hl.size():
				var fsz := 15 if k == 0 else 13
				draw_multiline_string(f, Vector2(hr2.position.x + 16.0, hy + fsz), hl[k], HORIZONTAL_ALIGNMENT_CENTER, hw - 32.0, fsz, -1, INK)
				hy += float(hts[k]) + 3.0
		else:
			var hr := Rect2(size.x * 0.5 - 330, size.y - 148 - 20 * (hl.size() - 1), 660, 44 + 20 * (hl.size() - 1))
			_panel(hr, 0.9)
			for k in hl.size(): draw_string(f, hr.position + Vector2(16, 28 + 20 * k), hl[k], HORIZONTAL_ALIGNMENT_CENTER, 628, 15 if k == 0 else 13, INK)
	# chronicle
	var pad_up: bool = Touch.active and play.open_panel_id() != ""          # phones: a full-screen panel brings the pad (< > UP DOWN 1-5 TAB OK CLOSE) along the bottom edge, right over the log and the Senses line
	var lines: Array = play.chronicle.slice(-3 if Touch.active else -5)          # phones: a fifth line reached up into the teaching hint box (its bottom edge is fixed)
	var picks_up: bool = Touch.active and lines.size() > 0 and not pad_up and play.touch != null and is_instance_valid(play.touch) and play.touch.pick_buttons_up()          # asked only when it matters (phones, a log to draw)
	if lines.size() > 0 and not pad_up and not log_hidden_by_picks(Touch.active, Settings.lefty, picks_up):
		var cw := 470.0 if (Touch.active and not Settings.lefty) else 340.0          # phones: wider (left-handed has its own rect below), because the text is two sizes larger (UiKit.fs); a line that is still too long ends in an ellipsis
		if Touch.active and not Settings.lefty and picks_up: cw = 260.0          # the numbered doctrine / heir buttons start at x 288
		var cr := Rect2(14, size.y - 48 - lines.size() * 18, cw, 20 + lines.size() * 18)         # leaves the "Senses" line below it free
		if Touch.active and Settings.lefty:          # left-handed: the hold buttons fill the bottom left, so the log sits between them and the people box
			cr = lefty_log_rect(size, 20.0 + lines.size() * 18.0); cw = cr.size.x
		_tip(cr, "chronicle")
		_panel(cr, 0.8)
		for i in lines.size():
			draw_string(f, cr.position + Vector2(12, 22 + i * 18), UiKit.ellipsize(f, str(lines[i]), UiKit.fs(11), cw - 24.0), HORIZONTAL_ALIGNMENT_LEFT, cw - 20.0, UiKit.fs(11), INK)
	if play.show_oracle or play.show_people or play.show_diplo or play.show_journal or play.show_blood: _tips.clear()      # the panel covers the HUD: only its own tips count
	if _draw_panels(f): pass
	elif play.player_sp >= 0 and not play.backdrop and not Touch.active:
		draw_string(f, Vector2(size.x - 290, size.y - 18), "B bloodline  J journal  O oracle  F1 help", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.8))
		draw_string(f, Vector2(size.x - 250, size.y - 36), "P people   V diplomacy", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.8))
	if not play.backdrop:
		var tlabel := ("Time x%d" if Touch.active else "Time x%d   [ ] to change") % int(PlayScene.SPEEDS[play.speed_idx])
		if Touch.active and (play.open_panel_id() != "" or not play.death_card.is_empty()):
			pass          # a panel or the heir card covers the buttons: no label either
		elif Touch.active and play.touch != null and is_instance_valid(play.touch):
			var fc: Vector2 = play.touch.button_center("faster")          # phones: beside the + / - buttons, not on top of the action buttons
			if fc.x >= 0.0: draw_string(f, Vector2(fc.x - 40.0 - 90.0, fc.y + 5.0) - position, tlabel, HORIZONTAL_ALIGNMENT_RIGHT, 90.0, 13, Color(1, 1, 1, 0.9))
		else:
			draw_string(f, Vector2(size.x - 250, size.y - 54), tlabel, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.9))
	if not is_instance_valid(p) and play.observer:
		draw_string(f, Vector2(size.x * 0.5 - 120, 60), "OBSERVING THE WORLD", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1))
	if play.umwelt != null and not play.observer and not pad_up:
		var slabel: String = str(play.umwelt.label)
		if Touch.active: slabel = slabel.replace(", F9 for full effects", "")          # no keyboard on a phone
		draw_string(f, Vector2(16, size.y - 14), ("Senses: %s%s" if Touch.active else "Senses: %s%s  ·  N toggles") % [slabel, "" if play.umwelt.on else " (off)"], HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.fs(12), Color(1, 1, 1, 0.75))
	_draw_tooltip(f)


## On a phone the panel pad (< > UP DOWN 1-5 TAB OK CLOSE) sits along the bottom edge: keep panels clear of it.
## The death card or the open full-screen panel, if any (shared by the desktop HUD and the phone strip). True when one was drawn.
func _draw_panels(f: Font) -> bool:
	if not play.death_card.is_empty(): _draw_death_card(f)
	elif play.show_help: _draw_help(f)
	elif play.show_oracle: _draw_oracle(f)
	elif play.show_people: _draw_people_panel(f)
	elif play.show_diplo: _draw_diplo_panel(f)
	elif play.show_journal: _draw_journal(f)
	elif play.show_blood: _draw_blood_panel(f)
	else: return false
	return true

func _fit(r: Rect2) -> Rect2:
	panel_area = UiKit.phone_fit(r, size)
	return panel_area

## P: everything about your people on one page: age and progress, doctrines held and on offer, wonders held, and the race for each wonder.
## One line of the people panel's scrolling body: drawn only while it is inside the panel (below the fixed heading, above the footer), shifted up by the scroll.
func _pp(f: Font, pr: Rect2, x: float, y: float, text: String, align: int, w: float, fs: int, col: Color) -> void:
	var yy := y - float(play.people_scroll)
	if yy < 126.0 or yy > pr.size.y - 30.0: return
	draw_string(f, pr.position + Vector2(x, yy), text, align, w, fs, col)

func _draw_people_panel(f: Font) -> void:
	var sim: EcoSim = play.sim
	var mine := Doctrine.players_civ(sim, play.player_sp)
	var pr := _fit(Rect2(size.x * 0.5 - 380, 14, 760, size.y - 40))
	_dim(0.45)
	draw_rect(pr, Color(PARCH.r, PARCH.g, PARCH.b, 1.0))
	_panel(pr, 0.97)
	if mine.is_empty():
		draw_string(f, pr.position + Vector2(24, 50), "Your species has no people yet.", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, INK)
		draw_string(f, pr.position + Vector2(24, 80), "Cultures awaken when minds, tools and numbers come together. Keep your line alive.", HORIZONTAL_ALIGNMENT_LEFT, 700, 14, INK.lightened(0.2))
		var rows: Array = Innovations.status(sim, play.player_sp) if play.player_sp >= 0 else []
		var yy := 126.0
		if rows.is_empty():
			draw_string(f, pr.position + Vector2(24, yy), "Your body plan has no hard limits to evolve past: its minds are held back only by selection.", HORIZONTAL_ALIGNMENT_LEFT, 700, 13, INK.lightened(0.15)); yy += 34.0          # (the next heading used to be drawn on this line)
		else:
			draw_string(f, pr.position + Vector2(24, yy), "Evolutionary routes open to your kind (they take generations of the right way of life)", HORIZONTAL_ALIGNMENT_LEFT, 712, 17, UiKit.RUST); yy += 26
			for row in rows:
				draw_string(f, pr.position + Vector2(24, yy), str(row[0]), HORIZONTAL_ALIGNMENT_LEFT, 330, 14, INK)
				draw_rect(Rect2(pr.position + Vector2(360, yy - 11), Vector2(200, 10)), Color(0, 0, 0, 0.2))
				draw_rect(Rect2(pr.position + Vector2(360, yy - 11), Vector2(200.0 * float(row[1]), 10)), Settings.good() if row[2] else ERA_BAR)
				draw_string(f, pr.position + Vector2(570, yy), "evolved" if row[2] else "%d%%" % int(round(100.0 * float(row[1]))), HORIZONTAL_ALIGNMENT_LEFT, 140, 13, INK)
				yy += 17
				draw_string(f, pr.position + Vector2(40, yy), str(row[3]), HORIZONTAL_ALIGNMENT_LEFT, 690, 11, INK.lightened(0.35))
				yy += 15
				if not row[2]: draw_string(f, pr.position + Vector2(40, yy), str(row[4]) + " (average over your whole species)", HORIZONTAL_ALIGNMENT_LEFT, 690, 11, INK.lightened(0.15)); yy += 17
				yy += 8
			draw_string(f, pr.position + Vector2(24, yy + 6), "Steer your own line with B (breeding focus); your whole species follows its average over many generations.", HORIZONTAL_ALIGNMENT_LEFT, 712, 12, INK.lightened(0.2))
			yy += 40
		var gates: Array = Awakening.report(sim, play.player_sp) if play.player_sp >= 0 else []
		if not gates.is_empty():
			draw_string(f, pr.position + Vector2(24, yy), "What stands between your kind and a people", HORIZONTAL_ALIGNMENT_LEFT, 712, 17, UiKit.RUST); yy += 24
			for gt in gates:
				_tip(Rect2(pr.position + Vector2(20, yy - 14), Vector2(724, 20)), "awaken_gate")
				draw_string(f, pr.position + Vector2(24, yy), str(gt["name"]), HORIZONTAL_ALIGNMENT_LEFT, 200, 14, INK)
				draw_rect(Rect2(pr.position + Vector2(230, yy - 11), Vector2(160, 10)), Color(0, 0, 0, 0.2))
				draw_rect(Rect2(pr.position + Vector2(230, yy - 11), Vector2(160.0 * float(gt["frac"]), 10)), Settings.good() if gt["ok"] else ERA_BAR)
				draw_string(f, pr.position + Vector2(404, yy), ("met" if gt["ok"] else "not yet") + " · " + str(gt["text"]), HORIZONTAL_ALIGNMENT_LEFT, 340, 12, INK.lightened(0.1))
				yy += 22
		return
	var era: int = int(mine["era"])
	draw_string(f, pr.position + Vector2(24, 44), "%s: %s age" % [mine["name"], Civ.ERA_NAMES[era]], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, INK)
	draw_string(f, pr.position + Vector2(24, 66), "Seeks %s dominion by the %s road · power rank %s · wealth %d · unrest %.1f" % [mine["ambition"], " + ".join(mine.get("paths", [mine["path"]])), str(mine.get("power_rank", "-")), int(mine["wealth"]), float(mine["unrest"])], HORIZONTAL_ALIGNMENT_LEFT, 712, 13, INK.lightened(0.2))
	if era < Civ.ERA_NAMES.size() - 1:
		var lo: float = Civ.ERA_XP[era]; var hi: float = Civ.ERA_XP[era + 1]
		var frac := clampf((float(mine["xp"]) - lo) / maxf(hi - lo, 1.0), 0.0, 1.0)
		_tip(Rect2(pr.position + Vector2(24, 72), Vector2(712, 22)), "p_age")
		draw_rect(Rect2(pr.position + Vector2(24, 78), Vector2(712, 10)), Color(0, 0, 0, 0.2))
		draw_rect(Rect2(pr.position + Vector2(24, 78), Vector2(712 * frac, 10)), ERA_BAR)
	_tip(Rect2(pr.position + Vector2(20, 98), Vector2(720, 18)), "p_orbit")
	draw_string(f, pr.position + Vector2(24, 112), Civ.orbit_blocker_text(sim, mine), HORIZONTAL_ALIGNMENT_LEFT, 712, 14, UiKit.RUST)
	# doctrines
	var y := 140.0
	_pp(f, pr, 24, y, "Doctrines", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UiKit.RUST); y += 22
	var off: Array = mine.get("offer", [])
	if not off.is_empty():
		for i in off.size():
			var d: Dictionary = Doctrine.POOL[off[i]]
			_tip(Rect2(pr.position + Vector2(20, y - 15 - float(play.people_scroll)), Vector2(720, 19)), "p_doctrine_offer")
			_pp(f, pr, 24, y, "[%d] %s%s: %s" % [i + 1, "★ " if d.has("arch") else "", d["name"], d["text"]], HORIZONTAL_ALIGNMENT_LEFT, 712, 13, Settings.good()); y += 19
	for id in mine.get("doctrines", []):
		var d2: Dictionary = Doctrine.POOL[id]
		_tip(Rect2(pr.position + Vector2(20, y - 15 - float(play.people_scroll)), Vector2(720, 19)), "p_doctrine_held")
		_pp(f, pr, 24, y, "• %s%s: %s" % ["★ " if d2.has("arch") else "", d2["name"], d2["text"]], HORIZONTAL_ALIGNMENT_LEFT, 712, 13, INK); y += 19
	if off.is_empty() and (mine.get("doctrines", []) as Array).is_empty():
		_pp(f, pr, 24, y, "None yet: a choice of three is offered at every new age.", HORIZONTAL_ALIGNMENT_LEFT, 712, 13, INK.lightened(0.3)); y += 19
	# cultural norms (experimental memetics)
	y += 8
	_pp(f, pr, 24, y, "Cultural norms (experimental)", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UiKit.RUST); y += 22
	var mm: Array = mine.get("memes", [])
	if mm.is_empty(): _pp(f, pr, 24, y, "None yet: norms arise, mutate and spread from neighbours.", HORIZONTAL_ALIGNMENT_LEFT, 712, 13, INK.lightened(0.3)); y += 19
	else:
		for id in mm:
			var mi: Dictionary = Memes.POOL[Memes.index_of(id)]
			var fx := []
			for k in mi["fx"]: var xv: float = float(mi["fx"][k]); fx.append("%s %+d%%" % [k, int(round(xv * (Memes.GAIN_SCALE if xv > 0.0 else 1.0) * 100.0))])
			_tip(Rect2(pr.position + Vector2(20, y - 15 - float(play.people_scroll)), Vector2(720, 19)), "p_norm")
			_pp(f, pr, 24, y, "• %s: %s" % [mi["name"], ", ".join(fx)], HORIZONTAL_ALIGNMENT_LEFT, 380, 13, INK)
			_pp(f, pr, 410, y, Memes.why(mine, id), HORIZONTAL_ALIGNMENT_LEFT, 330, 12, INK.lightened(0.3)); y += 16
			if Memes.GENES.has(id): _pp(f, pr, 40, y, "breeds toward: " + Memes.pressure_text(id), HORIZONTAL_ALIGNMENT_LEFT, 600, 11, INK.lightened(0.4)); y += 15
	# wonder race
	y += 8
	_pp(f, pr, 24, y, "The race for wonders", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UiKit.RUST); y += 22
	var goal: String = mine.get("wonder_goal", "")
	for id in Wonders.CATALOG:
		var w: Dictionary = Wonders.CATALOG[id]
		var own := Wonders.owner(sim, id)
		var status := ""; var col := INK
		if own >= 0:
			status = "held by %s" % ("YOU" if own == mine["id"] else sim.civs[own]["name"])
			col = Settings.good() if own == mine["id"] else INK.lightened(0.25)
		elif id == goal: status = "your goal (%d/%d)" % [int(mine.get("wp", 0.0)), int(w["cost"] * (1.0 + 0.5 * (mine.get("wonders", []) as Array).size()))]; col = UiKit.RUST
		elif not mine["know"].has(w["fn"]): status = "needs the %s craft" % str(w["fn"]).replace("_", " ")
		elif era < int(w["era"]): status = "opens in the %s age" % Civ.ERA_NAMES[int(w["era"])]
		else: status = "available"
		_pp(f, pr, 24, y, "%s  (%s)" % [w["name"], ", ".join((w["bonus"] as Dictionary).keys().map(func(k): return "+%s %s" % [str(w["bonus"][k]), k]))], HORIZONTAL_ALIGNMENT_LEFT, 480, 12, col)
		_pp(f, pr, 520, y, status, HORIZONTAL_ALIGNMENT_LEFT, 220, 12, col)
		y += 17
	play.people_max = maxi(int(y - (pr.size.y - 34.0)), 0)
	play.people_scroll = clampi(play.people_scroll, 0, play.people_max)
	var foot := "P close"
	if Touch.active: foot = "Swipe or UP / DOWN to scroll  ·  CLOSE: back to the game" if play.people_max > 0 else "CLOSE: back to the game"
	elif play.people_max > 0: foot = "Up / Down scroll  ·  P close"
	draw_string(f, pr.position + Vector2(24, pr.size.y - 14), foot, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, INK.lightened(0.3))


## The phone diplomacy panel has two pages, because eight actions as thumb-sized targets do not fit under five contacts on a 576-high view (they ran off the panel, under the pad buttons: found in
## run 30). Page 0: the peoples met, 48 px rows, five at a time. Page 1: the chosen people (tongue, pidgin, personality) and the eight actions as a 2 x 4 grid of 48 px cells. All of these rectangles are
## relative to the panel; a tap on an action cell chooses it (and its line says what it does), a second tap on the same cell, or OK, does it.
const DIPLO_ROWS := 5
static func diplo_row_rect(i: int) -> Rect2:
	return Rect2(16.0, 84.0 + float(i) * 48.0, 728.0, 48.0)
static func diplo_cell_rect(i: int) -> Rect2:
	return Rect2(16.0 + float(i % 2) * 368.0, 160.0 + float(i / 2) * 48.0, 360.0, 48.0)
static func diplo_back_rect(view_w: float) -> Rect2:
	return Rect2(minf(view_w, 760.0) - 196.0, 10.0, 176.0, 48.0)

func _draw_diplo_phone(f: Font, pr: Rect2, sim: EcoSim, mine: Dictionary) -> void:
	draw_string(f, pr.position + Vector2(24, 44), "Diplomacy: %s" % mine["name"], HORIZONTAL_ALIGNMENT_LEFT, 400, 26, INK)
	var cs := Diplomacy.contacts(sim, mine)
	if cs.is_empty():
		draw_string(f, pr.position + Vector2(24, 100), "You have met no other people yet. Neighbours appear as borders meet.", HORIZONTAL_ALIGNMENT_LEFT, 712, 15, INK)
		return
	var sel := mini(play.diplo_sel, cs.size() - 1)
	var page: int = play.diplo_page if cs.size() > 1 else 1
	var rust := UiKit.RUST
	if page == 0:
		draw_string(f, pr.position + Vector2(24, 66), "Wealth %d · tap a people · CLOSE" % int(mine["wealth"]), HORIZONTAL_ALIGNMENT_LEFT, 712, 13, INK.lightened(0.2))
		var first := clampi(sel - DIPLO_ROWS / 2, 0, maxi(cs.size() - DIPLO_ROWS, 0))
		for k in mini(DIPLO_ROWS, cs.size() - first):
			var i := first + k
			var o: Dictionary = cs[i]
			var rr := diplo_row_rect(k); rr.position += pr.position
			if i == sel: draw_rect(rr.grow(-2.0), Color(UiKit.GOLD.r, UiKit.GOLD.g, UiKit.GOLD.b, 0.35))
			draw_rect(rr.grow(-2.0), INK.lightened(0.55), false, 1.0)
			panel_taps.append({"rect": rr, "kind": "diplo_sel", "idx": i})
			var rel := Diplomacy.relation(mine, o)
			var col := Settings.good() if rel > 0.25 else (Settings.bad() if rel < -0.25 else Color(0.5, 0.45, 0.3))
			var by := rr.position.y + 30.0
			draw_string(f, Vector2(rr.position.x + 10.0, by), "%s (%s)" % [o["name"], sim.species[o["sp"]]["name"]], HORIZONTAL_ALIGNMENT_LEFT, 340, 15, INK)
			draw_string(f, Vector2(rr.position.x + 360.0, by), "%s age" % Civ.ERA_NAMES[int(o["era"])], HORIZONTAL_ALIGNMENT_LEFT, 120, 13, INK.lightened(0.2))
			draw_rect(Rect2(rr.position.x + 490.0, by - 12.0, 100.0, 10.0), Color(0, 0, 0, 0.2))
			draw_rect(Rect2(rr.position.x + 490.0 + 50.0 + minf(rel, 0.0) * 25.0, by - 12.0, absf(rel) * 25.0, 10.0), col)
			draw_string(f, Vector2(rr.position.x + 600.0, by), "friendly" if rel > 0.25 else ("hostile" if rel < -0.25 else ""), HORIZONTAL_ALIGNMENT_LEFT, 110, 13, col)
		if cs.size() > DIPLO_ROWS:
			draw_string(f, pr.position + Vector2(24, pr.size.y - 20), "%d-%d of %d: UP / DOWN for more" % [first + 1, mini(first + DIPLO_ROWS, cs.size()), cs.size()], HORIZONTAL_ALIGNMENT_LEFT, 712, 13, INK.lightened(0.25))
		return
	var o: Dictionary = cs[sel]
	draw_string(f, pr.position + Vector2(24, 66), "Wealth %d · tap an action, then tap it again to do it" % int(mine["wealth"]), HORIZONTAL_ALIGNMENT_LEFT, 560, 13, INK.lightened(0.2))
	if cs.size() > 1:
		var br := diplo_back_rect(pr.size.x); br.position += pr.position
		draw_rect(br, Color(PARCH.r, PARCH.g, PARCH.b, 1.0)); draw_rect(br, INK, false, 2.0)
		draw_string(f, br.position + Vector2(0, 31), "< Peoples", HORIZONTAL_ALIGNMENT_CENTER, br.size.x, 16, INK)
		panel_taps.append({"rect": br, "kind": "diplo_page", "idx": 0})
	var rel := Diplomacy.relation(mine, o)
	var col := Settings.good() if rel > 0.25 else (Settings.bad() if rel < -0.25 else Color(0.5, 0.45, 0.3))
	draw_string(f, pr.position + Vector2(24, 94), "%s (%s) · %s age · %s" % [o["name"], sim.species[o["sp"]]["name"], Civ.ERA_NAMES[int(o["era"])], "friendly" if rel > 0.25 else ("hostile" if rel < -0.25 else "neutral")], HORIZONTAL_ALIGNMENT_LEFT, 712, 15, col)
	var y := 114.0
	draw_string(f, pr.position + Vector2(24, y), Tongue.explain(mine, o), HORIZONTAL_ALIGNMENT_LEFT, 712, 13, rust); y += 18.0
	if o["sp"] != mine["sp"]:
		var gl := []
		for w in Tongue.glossary(mine, o): gl.append("%s=%s" % [w[0], w[1]])
		draw_string(f, pr.position + Vector2(24, y), "Pidgin: " + "   ".join(gl), HORIZONTAL_ALIGNMENT_LEFT, 712, 13, INK.lightened(0.15)); y += 18.0
	draw_string(f, pr.position + Vector2(24, y), o["name"] + ": " + Personality.describe(o), HORIZONTAL_ALIGNMENT_LEFT, 712, 13, INK.lightened(0.15))
	for k in Diplomacy.ACTIONS.size():
		var a: Array = Diplomacy.ACTIONS[k]
		var afford := float(mine["wealth"]) >= float(a[2])
		var cr := diplo_cell_rect(k); cr.position += pr.position
		var armed: bool = k == play.diplo_arm
		draw_rect(cr.grow(-2.0), Color(UiKit.GOLD.r, UiKit.GOLD.g, UiKit.GOLD.b, 0.55) if armed else Color(INK.r, INK.g, INK.b, 0.08 if afford else 0.03))
		draw_rect(cr.grow(-2.0), INK if armed else INK.lightened(0.55), false, 2.0 if armed else 1.0)
		panel_taps.append({"rect": cr, "kind": "diplo_act", "idx": k})
		draw_string(f, cr.position + Vector2(12, 31), "%s  (%d)" % [a[1], int(a[2])], HORIZONTAL_ALIGNMENT_LEFT, 336, 16, INK if afford else INK.lightened(0.5))
	var arm: int = play.diplo_arm
	var line := "Tap an action to see what it does; tap it again to do it." if arm < 0 else "%s: %s  (tap again, or OK)" % [Diplomacy.ACTIONS[arm][1], Diplomacy.ACTIONS[arm][3]]
	draw_string(f, pr.position + Vector2(24, 160.0 + 4.0 * 48.0 + 20.0), line, HORIZONTAL_ALIGNMENT_LEFT, 712, 13, INK.lightened(0.1))
	if play.diplo_msg != "":
		draw_string(f, pr.position + Vector2(24, pr.size.y - 20), play.diplo_msg, HORIZONTAL_ALIGNMENT_LEFT, 712, 14, rust)

## V: the peoples you have met, how they feel about you, and five things you can do about it.
func _draw_diplo_panel(f: Font) -> void:
	var sim: EcoSim = play.sim
	var mine := Doctrine.players_civ(sim, play.player_sp)
	var pr := _fit(Rect2(size.x * 0.5 - 380, 60, 760, size.y - 160))
	_dim(0.45)
	draw_rect(pr, Color(PARCH.r, PARCH.g, PARCH.b, 1.0))
	_panel(pr, 0.97)
	if mine.is_empty():
		draw_string(f, pr.position + Vector2(24, 50), "Your species has no people yet, so there is nobody to speak for.", HORIZONTAL_ALIGNMENT_LEFT, 700, 18, INK)
		return
	if Touch.active:
		_draw_diplo_phone(f, pr, sim, mine)
		return
	draw_string(f, pr.position + Vector2(24, 44), "Diplomacy: %s" % mine["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, INK)
	draw_string(f, pr.position + Vector2(24, 66), ("Wealth %d · tap a people, then tap an action · CLOSE" if Touch.active else "Wealth %d · up/down choose a people · 1-8 act · V close") % int(mine["wealth"]), HORIZONTAL_ALIGNMENT_LEFT, 712, 13, INK.lightened(0.2))
	var cs := Diplomacy.contacts(sim, mine)
	if cs.is_empty():
		draw_string(f, pr.position + Vector2(24, 110), "You have met no other people yet. Neighbours appear as borders meet.", HORIZONTAL_ALIGNMENT_LEFT, 700, 15, INK)
	draw_string(f, pr.position + Vector2(480, 92), "hostile        friendly", HORIZONTAL_ALIGNMENT_LEFT, 120, 10, INK.lightened(0.3))
	var y := 108.0
	for i in cs.size():
		var o: Dictionary = cs[i]
		var sel := i == mini(play.diplo_sel, cs.size() - 1)
		var rel := Diplomacy.relation(mine, o)
		if sel: draw_rect(Rect2(pr.position + Vector2(16, y - 17), Vector2(728, 24)), Color(UiKit.GOLD.r, UiKit.GOLD.g, UiKit.GOLD.b, 0.35))
		if Touch.active: panel_taps.append({"rect": Rect2(pr.position + Vector2(16, y - 17), Vector2(728, 24)), "kind": "diplo_sel", "idx": i})
		draw_string(f, pr.position + Vector2(24, y), "%s (%s)" % [o["name"], sim.species[o["sp"]]["name"]], HORIZONTAL_ALIGNMENT_LEFT, 330, 14, INK)
		draw_string(f, pr.position + Vector2(360, y), "%s age" % Civ.ERA_NAMES[int(o["era"])], HORIZONTAL_ALIGNMENT_LEFT, 110, 12, INK.lightened(0.2))
		var col := Settings.good() if rel > 0.25 else (Settings.bad() if rel < -0.25 else Color(0.5, 0.45, 0.3))
		_tip(Rect2(pr.position + Vector2(476, y - 15), Vector2(108, 18)), "v_relation")
		draw_rect(Rect2(pr.position + Vector2(480, y - 11), Vector2(100, 10)), Color(0, 0, 0, 0.2))
		draw_rect(Rect2(pr.position + Vector2(480 + 50 + minf(rel, 0.0) * 25.0, y - 11), Vector2(absf(rel) * 25.0, 10)), col)
		var tags: Array = []
		if o["sp"] != mine["sp"]: tags.append("%d%% grasp" % int(100.0 * Tongue.understanding(mine, o)))
		if rel > 0.25: tags.append("friendly")
		elif rel < -0.25: tags.append("hostile")
		if (mine["allies"] as Array).has(o["id"]): tags.append("ally")
		if Diplomacy.has_pact(mine, o, sim.tick): tags.append("pact")
		if Diplomacy.embargoes_on(o, sim.tick) > 0: tags.append("embargoed")
		_tip(Rect2(pr.position + Vector2(586, y - 15), Vector2(156, 20)), "v_tags")
		draw_string(f, pr.position + Vector2(590, y), ", ".join(tags), HORIZONTAL_ALIGNMENT_LEFT, 150, 12, col)
		y += 26.0 if cs.size() <= 5 else 20.0      # long contact lists are packed tighter so the actions below still fit
	y = y + 12.0      # (was a fixed 300 minimum; the panel now carries tongue, pidgin and personality lines and needs the room)
	if not cs.is_empty():
		_tip(Rect2(pr.position + Vector2(20, y - 14), Vector2(724, 18)), "v_tongue")
		draw_string(f, pr.position + Vector2(24, y), Tongue.explain(mine, cs[mini(play.diplo_sel, cs.size() - 1)]), HORIZONTAL_ALIGNMENT_LEFT, 712, 13, UiKit.RUST); y += 20
		var sel_o: Dictionary = cs[mini(play.diplo_sel, cs.size() - 1)]
		if sel_o["sp"] != mine["sp"]:
			var gl := []
			for w in Tongue.glossary(mine, sel_o): gl.append("%s=%s" % [w[0], w[1]])
			_tip(Rect2(pr.position + Vector2(20, y - 14), Vector2(724, 18)), "v_pidgin")
			draw_string(f, pr.position + Vector2(24, y), "Pidgin: " + "   ".join(gl), HORIZONTAL_ALIGNMENT_LEFT, 712, 13, INK.lightened(0.15))
			y += 18
		_tip(Rect2(pr.position + Vector2(20, y - 14), Vector2(724, 18)), "v_personality")
		draw_string(f, pr.position + Vector2(24, y), sel_o["name"] + ": " + Personality.describe(sel_o), HORIZONTAL_ALIGNMENT_LEFT, 712, 13, INK.lightened(0.15))
		y += 24
	draw_string(f, pr.position + Vector2(24, y), "Actions on the chosen people", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UiKit.RUST); y += 24
	for k in Diplomacy.ACTIONS.size():
		var a: Array = Diplomacy.ACTIONS[k]
		var afford := float(mine["wealth"]) >= float(a[2])
		if Touch.active and not cs.is_empty():
			var rr := Rect2(pr.position + Vector2(16, y - 16), Vector2(728, 23))
			panel_taps.append({"rect": rr, "kind": "diplo_act", "idx": k})
			draw_rect(rr, Color(INK.r, INK.g, INK.b, 0.07 if afford else 0.03))
		draw_string(f, pr.position + Vector2(24, y), "%s%s  (%d)" % ["" if Touch.active else "[%d] " % (k + 1), a[1], int(a[2])], HORIZONTAL_ALIGNMENT_LEFT, 220, 14, INK if afford else INK.lightened(0.5))
		draw_string(f, pr.position + Vector2(250, y), a[3], HORIZONTAL_ALIGNMENT_LEFT, 480, 12, INK.lightened(0.2)); y += 24.0 if Touch.active else 20.0
	if play.diplo_msg != "":
		draw_string(f, pr.position + Vector2(24, pr.size.y - 20), play.diplo_msg, HORIZONTAL_ALIGNMENT_LEFT, 712, 14, UiKit.RUST)


## O: the oracle: calibrated odds of who reaches orbit first, and what holds your own people back.
func _draw_oracle(f: Font) -> void:
	var sim: EcoSim = play.sim
	var mine := Doctrine.players_civ(sim, play.player_sp)
	var pr := _fit(Rect2(size.x * 0.5 - 380, 60, 760, size.y - 160))
	_dim(0.45)
	draw_rect(pr, Color(PARCH.r, PARCH.g, PARCH.b, 1.0))
	_panel(pr, 0.97)
	draw_string(f, pr.position + Vector2(24, 44), "The Oracle (experimental)", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, INK)
	draw_string(f, pr.position + Vector2(24, 66), "Odds that each people is first to orbit, from its research pace, programme still to run and gates." + ("" if Touch.active else " O close"), HORIZONTAL_ALIGNMENT_LEFT, 712, 13, INK.lightened(0.2))
	var rows := Oracle.forecast(sim)
	if rows.is_empty():
		draw_string(f, pr.position + Vector2(24, 110), "The race is over: someone has reached orbit." if sim.space_first >= 0 else "No people is in the race yet (Settled age and up).", HORIZONTAL_ALIGNMENT_LEFT, 700, 16, INK)
		return
	var y := 104.0
	for i in mini(rows.size(), 8):
		var r: Dictionary = rows[i]
		var you: bool = not mine.is_empty() and int(r["id"]) == int(mine["id"])
		if you: draw_rect(Rect2(pr.position + Vector2(16, y - 17), Vector2(728, 24)), Color(UiKit.GOLD.r, UiKit.GOLD.g, UiKit.GOLD.b, 0.35))
		draw_string(f, pr.position + Vector2(24, y), "%s%s" % [r["name"], "  (YOU)" if you else ""], HORIZONTAL_ALIGNMENT_LEFT, 300, 14, INK)
		_tip(Rect2(pr.position + Vector2(20, y - 17), Vector2(728, 24)), "o_odds")
		draw_rect(Rect2(pr.position + Vector2(340, y - 11), Vector2(260, 10)), Color(0, 0, 0, 0.2))
		draw_rect(Rect2(pr.position + Vector2(340, y - 11), Vector2(260.0 * float(r["p"]), 10)), Settings.good() if you else ERA_BAR)
		draw_string(f, pr.position + Vector2(610, y), "%d%%   ~%d ticks" % [int(round(100.0 * float(r["p"]))), int(r["eta"])], HORIZONTAL_ALIGNMENT_LEFT, 140, 13, INK)
		y += 26
	y += 14
	if mine.is_empty():
		draw_string(f, pr.position + Vector2(24, y), "Your species has no people yet.", HORIZONTAL_ALIGNMENT_LEFT, 700, 14, INK)
	else:
		draw_string(f, pr.position + Vector2(24, y), "What holds your people back", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UiKit.RUST); y += 24
		for l in Oracle.levers(sim, mine):
			_tip(Rect2(pr.position + Vector2(20, y - 14), Vector2(728, 19)), "o_lever")
			draw_string(f, pr.position + Vector2(24, y), "• " + str(l), HORIZONTAL_ALIGNMENT_LEFT, 712, 13, INK); y += 20
	# the living world: biosphere meter, warming and who is causing it
	y += 10
	draw_string(f, pr.position + Vector2(24, y), "The living world (experimental)", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UiKit.RUST); y += 22
	var hl: float = sim.biosphere
	var hcol: Color = Settings.good() if hl >= 0.8 else (Color(0.75, 0.55, 0.2) if hl >= 0.65 else Settings.bad())
	_tip(Rect2(pr.position + Vector2(20, y - 14), Vector2(728, 18)), "o_biosphere")
	draw_string(f, pr.position + Vector2(24, y), "Biosphere", HORIZONTAL_ALIGNMENT_LEFT, 120, 13, INK)
	draw_rect(Rect2(pr.position + Vector2(130, y - 11), Vector2(260, 10)), Color(0, 0, 0, 0.2))
	draw_rect(Rect2(pr.position + Vector2(130, y - 11), Vector2(260.0 * hl, 10)), hcol)
	draw_string(f, pr.position + Vector2(400, y), "%d%%   warming +%.2f   %s" % [int(round(100.0 * hl)), sim.warming, ("failing: food and growth suffer" if hl < 0.65 else ("strained: food and growth dip" if hl < 0.8 else "healthy"))], HORIZONTAL_ALIGNMENT_LEFT, 340, 13, INK); y += 22
	var em := Planet.emitters(sim, 4)
	if not em.is_empty():
		var parts := []
		for r in em: parts.append("%s %d%%%s" % [r[0], int(round(100.0 * float(r[1]))), " (accord)" if r[2] else ""])
		_tip(Rect2(pr.position + Vector2(20, y - 14), Vector2(728, 18)), "o_emitters")
		draw_string(f, pr.position + Vector2(24, y), "Biggest emitters: " + ", ".join(parts), HORIZONTAL_ALIGNMENT_LEFT, 712, 13, INK); y += 20
	if not mine.is_empty():
		_tip(Rect2(pr.position + Vector2(20, y - 14), Vector2(728, 18)), "o_accord")
		draw_string(f, pr.position + Vector2(24, y), ("Your accord: %s. Sign one in DIPLO (Clean-works accord)." if Touch.active else "Your accord: %s. Sign one in V (Clean-works accord).") % ("in force" if Planet.accord_active(mine, sim.tick) else "none"), HORIZONTAL_ALIGNMENT_LEFT, 712, 13, INK.lightened(0.15))
	draw_string(f, pr.position + Vector2(24, pr.size.y - 20), "A forecast, not a promise: odds come from a fitted model and the world can still surprise it.", HORIZONTAL_ALIGNMENT_LEFT, 712, 12, INK.lightened(0.3))

## The Bloodline panel's trait cells on a phone (run 39), relative to the panel: two columns of 360 x 48, six rows, in Lineage.FOCUS_TRAITS order. The same rectangles are drawn and tapped
## (`Hud.panel_taps` kind "blood_cell"): a tap chooses a trait, a second tap on the same one favours it (or clears it), like OK.
static func blood_cell_rect(i: int) -> Rect2:
	return Rect2(16.0 + float(i % 2) * 368.0, 84.0 + float(i / 2) * 48.0, 360.0, 48.0)

## Draws the phone grid; returns the y (relative to the panel) just below it.
func _draw_blood_cells(f: Font, pr: Rect2, rep: Array) -> float:
	for i in rep.size():
		var e: Dictionary = rep[i]
		var cr := blood_cell_rect(i); cr.position += pr.position
		var sel: bool = i == play.blood_sel
		var armed: bool = sel and play.blood_arm == i
		if sel: draw_rect(cr.grow(-2.0), Color(UiKit.GOLD.r, UiKit.GOLD.g, UiKit.GOLD.b, 0.55 if armed else 0.35))
		draw_rect(cr.grow(-2.0), INK.lightened(0.55) if not armed else INK, false, 1.0 if not armed else 2.0)
		panel_taps.append({"rect": cr, "kind": "blood_cell", "idx": i})
		var star := "★ " if play.breed_focus == e["trait"] else ""
		draw_string(f, cr.position + Vector2(10, 22), star + str(e["name"]), HORIZONTAL_ALIGNMENT_LEFT, 220, UiKit.fs(14), UiKit.RUST if star != "" else INK)
		var d: float = e["delta"]
		var dtxt: String = ("%s%d%%" % ["+" if d >= 0.0 else "−", int(absf(d) * 100.0)]) if absf(d) >= 0.01 else "—"
		draw_string(f, cr.position + Vector2(cr.size.x - 78.0, 22), dtxt, HORIZONTAL_ALIGNMENT_RIGHT, 68, UiKit.fs(13), Settings.good() if d >= 0.0 else Settings.bad())
		var bx := cr.position.x + 10.0
		var by := cr.position.y + 30.0
		draw_rect(Rect2(bx, by, 340.0, 10), Color(0, 0, 0, 0.2))
		draw_rect(Rect2(bx, by, 340.0 * float(e["now"]), 10), Settings.good() if d >= 0.0 else Settings.bad())
		draw_rect(Rect2(bx + 340.0 * float(e["base"]) - 1.0, by - 3.0, 2, 16), INK)          # the founder's value
	return 84.0 + ceilf(float(rep.size()) / 2.0) * 48.0

## B: your bloodline's traits against the founder's, and a breeding focus you can steer.
func _draw_blood_panel(f: Font) -> void:
	var p: Critter = play.player
	var pr := _fit(Rect2(size.x * 0.5 - 380, 60, 760, size.y - 160))
	_dim(0.45)
	draw_rect(pr, Color(PARCH.r, PARCH.g, PARCH.b, 1.0))
	_panel(pr, 0.97)
	if not is_instance_valid(p) or play.lineage_base.is_empty():
		draw_string(f, pr.position + Vector2(24, 50), "No living member of your line to read.", HORIZONTAL_ALIGNMENT_LEFT, 700, 18, INK)
		return
	var rep := Lineage.report(play.lineage_base, p.genome)
	draw_string(f, pr.position + Vector2(24, 44), "Your bloodline: generation %d" % play.generation, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, INK)
	var focus_txt := "none" if play.breed_focus == "" else "%s (+%d%% pull per litter)" % [Lineage.FOCUS_NAMES[play.breed_focus], int(Lineage.FOCUS_STEP * 100)]
	if Touch.active: draw_string(f, pr.position + Vector2(24, 68), UiKit.ellipsize(f, "Breeding focus: %s  ·  tap a trait to read it, tap it again to favour it" % focus_txt, UiKit.fs(13), 712.0), HORIZONTAL_ALIGNMENT_LEFT, 712, UiKit.fs(13), INK.lightened(0.2))
	else: draw_string(f, pr.position + Vector2(24, 68), Touch.say("Breeding focus: %s   ·   up/down choose · Enter favour/clear · B close") % focus_txt, HORIZONTAL_ALIGNMENT_LEFT, 712, 13, INK.lightened(0.2))
	var y := 100.0
	var step := 22.0 if pr.size.y < 520.0 else 24.0          # a phone's panel is shorter: tighter rows so the notes below still fit
	if Touch.active:
		y = _draw_blood_cells(f, pr, rep)          # phones: a grid of 48 px cells that answer taps
	else:
		for i in rep.size():
			var e: Dictionary = rep[i]
			var sel := i == play.blood_sel
			if sel: draw_rect(Rect2(pr.position + Vector2(16, y - 17), Vector2(728, 22)), Color(UiKit.GOLD.r, UiKit.GOLD.g, UiKit.GOLD.b, 0.35))
			var star := "★ " if play.breed_focus == e["trait"] else ""
			draw_string(f, pr.position + Vector2(24, y), star + str(e["name"]), HORIZONTAL_ALIGNMENT_LEFT, 180, 14, UiKit.RUST if star != "" else INK)
			var bx := pr.position.x + 220.0
			draw_rect(Rect2(Vector2(bx, pr.position.y + y - 11), Vector2(300, 10)), Color(0, 0, 0, 0.2))
			var d: float = e["delta"]
			draw_rect(Rect2(Vector2(bx, pr.position.y + y - 11), Vector2(300.0 * float(e["now"]), 10)), Settings.good() if d >= 0.0 else Settings.bad())
			draw_rect(Rect2(Vector2(bx + 300.0 * float(e["base"]) - 1.0, pr.position.y + y - 14), Vector2(2, 16)), INK)        # the founder's value
			draw_string(f, Vector2(bx + 316.0, pr.position.y + y), ("%s%d%%" % ["+" if d >= 0.0 else "−", int(absf(d) * 100.0)]) if absf(d) >= 0.01 else "—", HORIZONTAL_ALIGNMENT_LEFT, 70, 13, Settings.good() if d > 0.01 else (Settings.bad() if d < -0.01 else INK.lightened(0.4)))
			y += step
	if play.blood_sel >= 0 and play.blood_sel < rep.size():      # what the selected trait does, in plain words
		draw_string(f, pr.position + Vector2(24, y + (16.0 if Touch.active else 6.0)), TraitGlossary.describe(str(rep[play.blood_sel]["trait"])), HORIZONTAL_ALIGNMENT_LEFT, 712, 13, INK.lightened(0.1))
		y += 24.0
	var mv := Lineage.movers(rep)
	y += 10.0
	var up_t := ", ".join((mv["up"] as Array).map(func(e): return str(e["name"])))
	var dn_t := ", ".join((mv["down"] as Array).map(func(e): return str(e["name"])))
	draw_string(f, pr.position + Vector2(24, y), "Rising since the founder: %s" % (up_t if up_t != "" else "nothing yet"), HORIZONTAL_ALIGNMENT_LEFT, 712, 14, Settings.good()); y += 20
	draw_string(f, pr.position + Vector2(24, y), "Falling: %s" % (dn_t if dn_t != "" else "nothing yet"), HORIZONTAL_ALIGNMENT_LEFT, 712, 14, Settings.bad()); y += 24
	draw_string(f, pr.position + Vector2(24, pr.size.y - 16), "The black tick on each bar is the founder's value. Mating pulls the favoured trait toward the better parent, so your line can be steered.", HORIZONTAL_ALIGNMENT_LEFT, 712, 11, INK.lightened(0.3))


## The death scene: how you died, and who takes up the line.
## The heir rows of the death card (the same rectangles are drawn and tapped, in this node's own coordinates): 612 x 54, 62 apart, inside the 660 x 380 card.
static func death_row_rect(view: Vector2, i: int) -> Rect2:
	var pr := Rect2(view.x * 0.5 - 330.0, view.y * 0.5 - 190.0, 660.0, 380.0)
	return Rect2(pr.position + Vector2(24.0, 150.0 + float(i) * 62.0), Vector2(612.0, 54.0))

func _draw_death_card(f: Font) -> void:
	var dc: Dictionary = play.death_card
	_dim(0.55)
	var rows: Array = dc["heirs"]
	var pr := Rect2(size.x * 0.5 - 330, size.y * 0.5 - 190, 660, 380)
	draw_rect(pr, Color(PARCH.r, PARCH.g, PARCH.b, 1.0))
	_panel(pr, 0.97)
	draw_string(f, pr.position + Vector2(0, 56), "Generation %d is gone" % int(dc["gen"]), HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 34, INK)
	var dline: String = str(dc.get("line", ""))
	if dline == "": dline = ("You died of %s." % str(dc["how"])) if str(dc["how"]) == "old age" else ("You were %s." % str(dc["how"]))
	draw_string(f, pr.position + Vector2(0, 86), dline, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 16, UiKit.RUST)
	if str(dc.get("epitaph", "")) != "": draw_string(f, pr.position + Vector2(40, 108), str(dc["epitaph"]), HORIZONTAL_ALIGNMENT_CENTER, pr.size.x - 80, 12, INK.lightened(0.25))
	if rows.is_empty():
		draw_string(f, pr.position + Vector2(0, 170), "No young of your line survive.", HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 20, INK)
		draw_string(f, pr.position + Vector2(0, 200), "A new bloodline will begin among your kind in %d s." % int(ceil(float(dc["timer"]))), HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 14, INK.lightened(0.2))
	else:
		draw_string(f, pr.position + Vector2(30, 128), Touch.say("Choose who takes up the line  (1-3 or A/B/X, Enter for the eldest; %d s)") % int(ceil(float(dc["timer"]))), HORIZONTAL_ALIGNMENT_LEFT, 600, 15, INK.lightened(0.15))
		for i in rows.size():
			var r: Dictionary = rows[i]
			var ry := 150.0 + i * 62.0
			var rr := death_row_rect(size, i)
			draw_rect(rr, Color(UiKit.GOLD.r, UiKit.GOLD.g, UiKit.GOLD.b, 0.18))
			draw_rect(rr, INK, false, 1.5)
			draw_string(f, pr.position + Vector2(36, ry + 24), "[%d] %s" % [i + 1, r["name"]], HORIZONTAL_ALIGNMENT_LEFT, 360, 17, INK)
			draw_string(f, pr.position + Vector2(36, ry + 44), "%s · %s" % ["grown" if float(r["mature"]) >= 0.99 else "still growing (%d%%)" % int(float(r["mature"]) * 100.0), r["note"]], HORIZONTAL_ALIGNMENT_LEFT, 560, 13, INK.lightened(0.25))
	var sm: Array = dc.get("summary", [])
	for i in sm.size(): draw_string(f, pr.position + Vector2(0, 348 + i * 16), str(sm[i]), HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 12, INK.lightened(0.15))


## F1: every key in the game.
func _draw_glossary(f: Font) -> void:
	_dim(0.6)
	var pr := _fit(Rect2(size.x * 0.5 - 400, 40, 800, size.y - 80))
	draw_rect(pr, Color(PARCH.r, PARCH.g, PARCH.b, 1.0))
	_panel(pr, 0.97)
	draw_string(f, pr.position + Vector2(0, 46), "Glossary", HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 32, INK)
	var ys := [80.0, 80.0]
	for cat in Codex.CATEGORIES:
		var rows := Codex.in_category(cat)
		var col := 0 if cat in ["Ages", "Ambitions", "Evolution"] else 1
		var y: float = ys[col]
		var cx := 36.0 + 388.0 * col
		draw_string(f, pr.position + Vector2(cx, y), cat, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiKit.RUST); y += 18
		for e in rows:
			draw_string(f, pr.position + Vector2(cx + 8, y), str(e[1]), HORIZONTAL_ALIGNMENT_LEFT, 360, 12, INK)
			draw_string(f, pr.position + Vector2(cx + 8, y + 12), str(e[2]), HORIZONTAL_ALIGNMENT_LEFT, 360, 10, INK.lightened(0.25)); y += 26
		ys[col] = y + 8.0
	draw_string(f, pr.position + Vector2(0, pr.size.y - 16), "Tab: back to the controls  ·  %s closes" % Keys.label("help"), HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 13, INK.lightened(0.3))

func _draw_help(f: Font) -> void:
	if play.help_page == 1: _draw_glossary(f); return
	_dim(0.6)
	var pr := _fit(Rect2(size.x * 0.5 - 400, 40, 800, size.y - 80))
	draw_rect(pr, Color(PARCH.r, PARCH.g, PARCH.b, 1.0))
	_panel(pr, 0.97)
	draw_string(f, pr.position + Vector2(0, 46), "Controls", HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 32, INK)
	if Touch.active: _draw_help_touch(f, pr); return
	var cols := [
		["Your animal", [["WASD / arrows", "move (mouse aims)"], ["Left mouse / %s" % Keys.label("strike"), "strike"], [Keys.label("dodge"), "dodge"], [Keys.label("ability"), "your body's special move"], [Keys.label("graze"), "graze, or eat a carcass"], [Keys.label("gather"), "gather materials"], ["%s / %s" % [Keys.label("craft"), Keys.label("items")], "invent and craft / items"], [Keys.label("secrete"), "secrete (if your body can)"], ["%s / %s" % [Keys.label("mate"), Keys.label("mate_next")], "mate / cycle mates"], ["%s / %s" % [Keys.label("trade"), Keys.label("search")], "trade with a people / search a ruin"]]],
		["Your people", [[Keys.label("people"), "people: age, doctrines, wonders"], [Keys.label("diplomacy"), "diplomacy: pacts, alliances, spies"], [Keys.label("bloodline"), "bloodline: traits, breeding focus"], [Keys.label("journal"), "journal: your story and the world's"], ["1 2 3", "choose a doctrine (or an heir)"], ["Up / Down, Enter", "inside panels: choose / confirm"]]],
		["The world", [["%s  %s" % [Keys.label("slower"), Keys.label("faster")], "slower / faster world time (1x-64x)"], [Keys.label("observer"), "observer camera"], [Keys.label("help"), "this help  ·  H Hall  ·  M map  ·  F2 photo"], ["Esc", "pause and save"]]],
	]
	var y := 80.0
	for group in cols:
		draw_string(f, pr.position + Vector2(40, y), str(group[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UiKit.RUST); y += 24
		for kv in group[1]:
			draw_string(f, pr.position + Vector2(50, y), str(kv[0]), HORIZONTAL_ALIGNMENT_LEFT, 220, 14, INK)
			draw_string(f, pr.position + Vector2(280, y), str(kv[1]), HORIZONTAL_ALIGNMENT_LEFT, 480, 14, INK.lightened(0.2)); y += 21
		y += 12
	draw_string(f, pr.position + Vector2(0, pr.size.y - 52), "Gamepad: left stick move · right stick aim · A strike · B dodge · X special · Y graze", HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 11, INK.lightened(0.25))
	draw_string(f, pr.position + Vector2(0, pr.size.y - 36), "LB gather · RB mate · D-pad panels/time · Back journal · Start pause · menus: D-pad + A, B back", HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 11, INK.lightened(0.25))
	draw_string(f, pr.position + Vector2(0, pr.size.y - 16), "%s to close  ·  Tab: glossary  ·  keys can be changed under Settings > Controls on the title screen" % Keys.label("help"), HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 12, INK.lightened(0.3))


## The help page on a phone: the on-screen buttons, not keyboard keys.
func _draw_help_touch(f: Font, pr: Rect2) -> void:
	var left := [[Touch.handed("Drag left half", Settings.lefty), "move (a ring follows your thumb)"], ["STRIKE (hold)", "attack; it aims for you"], ["DODGE", "dash: untouchable for a moment"], ["SPECIAL", "your body's special move"],
		["EAT (hold)", "graze, or eat a carcass"], ["GATHER (hold)", "collect materials from the land"], ["ACT", "appears when there is a use here"]]
	var right := [["MATE", "pair with a nearby mate"], ["CRAFT", "invent tools from what you carry"], ["TRADE  SEARCH", "trade with a people; search a ruin"], ["LOG  FOLK  DIPLO", "journal; your people; diplomacy"],
		["ORACLE  BLOOD", "race odds; bloodline traits"], ["+  -", "faster / slower world time"], ["HALL  MAP  SNAP", "hall of fame; minimap; photo"], ["II  ?", "pause; this help"]]
	var colw := (pr.size.x - 60.0) * 0.5
	for c in 2:
		var items: Array = left if c == 0 else right
		var x := pr.position.x + 30.0 + c * (colw + 0.0)
		var y := pr.position.y + 84.0
		draw_string(f, Vector2(x, y), "Your animal" if c == 0 else "Buttons at the top right", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UiKit.RUST); y += 26.0
		for kv in items:
			draw_string(f, Vector2(x, y), str(kv[0]), HORIZONTAL_ALIGNMENT_LEFT, 130.0, 13, INK)
			draw_string(f, Vector2(x + 138.0, y), str(kv[1]), HORIZONTAL_ALIGNMENT_LEFT, colw - 146.0, 13, INK.lightened(0.2)); y += 22.0
	var by := pr.end.y - 66.0
	draw_string(f, Vector2(pr.position.x, by), "Back button: closes a screen, or pauses.   Home button: the game saves and pauses.", HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 13, INK)
	draw_string(f, Vector2(pr.position.x, by + 22.0), "TAB: glossary   ·   CLOSE: back to the game", HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 12, INK.lightened(0.3))

## The Journal's two tabs and where each is (relative to the panel): drawn and tapped from the same rectangle. A phone's tab is 48 px tall.
const JOURNAL_TABS := [["me", "Your story"], ["world", "The world"]]
static func journal_tab_rect(i: int) -> Rect2:
	return Rect2(200.0 + float(i) * 140.0, 12.0 if Touch.active else 20.0, 130.0, 48.0 if Touch.active else 30.0)

## The baseline of the Journal's hint line (relative to the panel): lower on a phone so it clears the 48 px tabs, above the first entry (baseline 100).
static func journal_hint_y() -> float:
	return 82.0 if Touch.active else 70.0

## What an empty Journal tab says (the world's tab used to say it was waiting for your people's story).
static func journal_empty_text(scope: String) -> String:
	return "Nothing recorded yet. The world's big moments will gather here." if scope == "world" else "Nothing recorded yet. Your people's story will gather here."

## J: the story so far (your people's events and your own generations), or the wider world's big moments.
func _draw_journal(f: Font) -> void:
	var pr := _fit(Rect2(size.x * 0.5 - 400, 50, 800, size.y - 110))
	_dim(0.45)
	draw_rect(pr, Color(PARCH.r, PARCH.g, PARCH.b, 1.0))
	_panel(pr, 0.97)
	draw_string(f, pr.position + Vector2(24, 44), "Journal", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, INK)
	for i in JOURNAL_TABS.size():
		var on: bool = play.journal_scope == JOURNAL_TABS[i][0]
		var tr := journal_tab_rect(i); tr.position += pr.position
		draw_rect(tr, Color(UiKit.GOLD.r, UiKit.GOLD.g, UiKit.GOLD.b, 0.5 if on else 0.12))
		draw_rect(tr, INK, false, 1.5)
		draw_string(f, tr.position + Vector2(12, tr.size.y * 0.5 + 6.0), str(JOURNAL_TABS[i][1]), HORIZONTAL_ALIGNMENT_LEFT, 110, 15, INK if on else INK.lightened(0.3))
		if Touch.active: panel_taps.append({"rect": tr, "kind": "journal_tab", "idx": i})
	draw_string(f, pr.position + Vector2(24, journal_hint_y()), ("Tap a tab to switch · swipe or UP / DOWN to scroll · CLOSE" if Touch.active else "left/right switch · up/down/page scroll · %s close" % Keys.label("journal")), HORIZONTAL_ALIGNMENT_LEFT, 760, UiKit.fs(12), INK.lightened(0.3))
	var entries := Journal.visible(play.journal, play.journal_scope)
	var rows := int((pr.size.y - 110.0) / 22.0)
	var last := entries.size() - 1 - play.journal_scroll
	play.journal_scroll = clampi(play.journal_scroll, 0, maxi(entries.size() - rows, 0))
	last = entries.size() - 1 - play.journal_scroll
	if entries.is_empty():
		draw_string(f, pr.position + Vector2(24, 120), journal_empty_text(play.journal_scope), HORIZONTAL_ALIGNMENT_LEFT, 760, 15, INK.lightened(0.2))
	var top := 108.0 if Touch.active else 100.0       # a phone's hint line is lower (journal_hint_y), so the list starts a little lower too
	var y := top
	# long entries wrap onto further lines; fill the page from the newest entry upward by height
	var avail := pr.size.y - 30.0 - top
	var picked: Array = []; var used := 0.0
	var idx := last
	while idx >= 0:
		var e: Dictionary = entries[idx]
		var life: bool = e["scope"] == "life"
		var txt: String = ("♦ " if life else "") + str(e["text"])
		var nl := maxi(int(ceil(f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x / 690.0)), 1)
		var h := 22.0 + 16.0 * float(nl - 1)
		if used + h > avail and not picked.is_empty(): break
		picked.push_front([e, txt, h, life]); used += h; idx -= 1
	for row in picked:
		var e2: Dictionary = row[0]
		draw_string(f, pr.position + Vector2(24, y), "Y%d" % (int(e2["tick"]) / 4), HORIZONTAL_ALIGNMENT_LEFT, 60, 12, INK.lightened(0.3))
		draw_multiline_string(f, pr.position + Vector2(84, y), str(row[1]), HORIZONTAL_ALIGNMENT_LEFT, 690.0, 13, -1, UiKit.RUST if row[3] else INK)
		y += float(row[2])
