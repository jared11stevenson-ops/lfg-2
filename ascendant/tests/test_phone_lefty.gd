extends "res://tests/test_case.gd"
## Left-handed play and banners on a phone (run 28). The hold buttons mirror to the bottom left; the event log and the teaching hint box used to stay where they were and were drawn under the
## buttons, the move hint said "left", and the season banner ran across the First steps box and the BLOOD button. Geometry here uses the real button layout.

const VIEWS := [Vector2(1024, 576), Vector2(1152, 576), Vector2(1248, 576), Vector2(1280, 576), Vector2(1400, 576)]

func _w(s: String, size: int) -> float:
	return ThemeDB.fallback_font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

## Does the circle (centre c, radius r) touch the rectangle?
func _hits(rc: Rect2, c: Vector2, r: float) -> bool:
	var nearest := Vector2(clampf(c.x, rc.position.x, rc.end.x), clampf(c.y, rc.position.y, rc.end.y))
	return nearest.distance_to(c) < r

func test_the_move_hint_names_the_side_the_stick_is_on() -> void:
	var was_a := Touch.active; var was_l := Settings.lefty
	Touch.active = true
	Settings.lefty = false
	check(Touch.say("WASD to move · mouse to aim") == "Drag on the left to move · hold STRIKE to attack", "right-handed: the hint says left")
	check(Touch.say("Move with WASD, aim with the mouse") == "Drag the left side of the screen to move", "right-handed: the first step says left")
	Settings.lefty = true
	check(Touch.say("WASD to move · mouse to aim") == "Drag on the right to move · hold STRIKE to attack", "left-handed: the hint says right")
	check(Touch.say("Move with WASD, aim with the mouse") == "Drag the right side of the screen to move", "left-handed: the first step says right")
	check(Touch.handed("Drag left half", true) == "Drag right half" and Touch.handed("Drag left half", false) == "Drag left half", "the help page's stick line follows the layout")
	check(Touch.handed("Hold STRIKE to attack", true) == "Hold STRIKE to attack", "text that names no side is untouched")
	Touch.active = was_a; Settings.lefty = was_l

func test_left_handed_log_and_hint_box_sit_between_the_buttons_and_the_people_box() -> void:
	var was_a := Touch.active; var was_l := Settings.lefty; var was_s := Settings.touch_scale
	Touch.active = true
	Settings.lefty = true
	var ctl := TouchControls.new(); ctl.test_view = Vector2(1024, 576); ctl._layout()
	var hit_old := false
	for b in ctl.btns: if str(b["id"]) in ["strike", "dodge"] and _hits(Rect2(14, 474, 340, 74), b["c"], float(b["r"])): hit_old = true
	check(hit_old, "control: the old log rectangle (x 14, 340 wide) does lie under STRIKE / DODGE when left-handed, so the checks below can fail")
	ctl.free()
	for sc in [1.0, 1.5]:
		Settings.touch_scale = sc
		for v in VIEWS:
			var tc := TouchControls.new()
			tc.test_view = v
			tc._layout()
			var civ := Hud.civ_box_rect(v.x, 4)
			var tag := "%dx%d, button scale %.1f" % [int(v.x), int(v.y), sc]
			var log_r := Hud.lefty_log_rect(v, 20.0 + 3.0 * 18.0)
			var hint_r := Hud.lefty_log_rect(v, 74.0)
			hint_r.position.y = v.y - 112.0 - 74.0 - 16.0; hint_r.size.y = 74.0 + 16.0          # the hint box's real top and height for a three-line hint
			var clash := ""
			for b in tc.btns:
				var id := str(b["id"])
				if id.begins_with("pk_") or id.begins_with("pick"): continue
				if _hits(log_r, b["c"], float(b["r"])) or _hits(hint_r, b["c"], float(b["r"])): clash += " " + id
			check(clash == "", "%s: no touch button sits on the log or the hint box (%s)" % [tag, clash])
			check(log_r.end.x <= civ.position.x and hint_r.end.x <= civ.position.x, "%s: the log and the hint box end before the people box" % tag)
			check(log_r.size.x >= 260.0, "%s: the log is at least 260 wide (%d)" % [tag, int(log_r.size.x)])
			check(log_r.end.y <= v.y and log_r.position.y >= 0.0, "%s: the log is on screen" % tag)
			tc.free()
	Touch.active = was_a; Settings.lefty = was_l; Settings.touch_scale = was_s

func test_banners_ride_in_the_toast_stack_newest_first_and_capped() -> void:
	check(AaaLayer.stack_order(0, 0, 2) == [], "nothing up: an empty stack")
	check(AaaLayer.stack_order(1, 3, 2) == [[0, 0], [1, 2]], "a banner takes the bottom slot, then the newest toast")
	check(AaaLayer.stack_order(2, 2, 2) == [[0, 1], [0, 0]], "two banners fill both slots, newest first")
	check(AaaLayer.stack_order(0, 5, 2) == [[1, 4], [1, 3]], "without banners it is the two newest toasts, as before")
	check(AaaLayer.stack_order(0, 1, 4).size() == 1 and AaaLayer.stack_order(3, 3, 4).size() == 4, "never more than the cap, never more than there is")

func test_every_banner_text_fits_the_free_column_of_the_toast_stack() -> void:
	# the stack is centred; on the 1024 view the nearest button (EAT) starts at x 715 and the minimap ends at about x 150
	var texts: Array = ["Thaw: the ground softens", "Bloom: the land is rich", "Harvest: gather what you can", "Frost: the lean months"]
	for e in Civ.ERA_NAMES: texts.append("The Age of %s begins" % e)
	for ev in WorldEvents.DEFS: texts.append(str(WorldEvents.DEFS[ev]["name"]))
	check(texts.size() >= 12, "the list holds the season, era and world-event banners (%d)" % texts.size())
	var widest := 0.0; var which := ""
	for t in texts:
		var ts: String = t
		var w := _w(ts, 18) + 28.0
		if w > widest: widest = w; which = ts
	check(widest <= 400.0, "the widest banner pill fits the free column: %d px ('%s')" % [int(widest), which])

func test_left_handed_numbered_buttons_do_not_sit_on_the_log() -> void:
	# run 31: the doctrine / heir buttons 1-3 sit at the bottom centre. Right-handed the log narrows to end before them; left-handed they lay on the log, which is now not drawn while they are up.
	var was_a := Touch.active; var was_l := Settings.lefty; var was_s := Settings.touch_scale
	Touch.active = true
	for lefty in [true, false]:
		Settings.lefty = lefty
		for sc in [1.0, 1.5]:
			Settings.touch_scale = sc
			for v in VIEWS:
				var tc := TouchControls.new(); tc.test_view = v; tc._layout()
				var tag := "%s %dx%d scale %.1f" % ["left-handed" if lefty else "right-handed", int(v.x), int(v.y), sc]
				var picks: Array = []
				for b in tc.btns: if str(b["id"]).begins_with("pick"): picks.append(b)
				check(picks.size() == 3, "%s: three numbered buttons" % tag)
				for lines in [1, 2, 3]:
					var h: float = 20.0 + float(lines) * 18.0
					var log_r: Rect2
					if lefty: log_r = Hud.lefty_log_rect(v, h)
					else: log_r = Rect2(14, v.y - 48.0 - float(lines) * 18.0, 260.0, h)          # the narrowed right-handed log (Hud chronicle code)
					var clash := false
					for b in picks: if _hits(log_r, b["c"], float(b["r"])): clash = true
					if lefty: check(clash, "%s, %d lines: control: the log rectangle does lie under a numbered button, so it must not be drawn" % [tag, lines])
					else: check(not clash, "%s, %d lines: the narrowed log ends before the numbered buttons" % [tag, lines])
				tc.free()
	check(Hud.log_hidden_by_picks(true, true, true), "left-handed phone, buttons up: no log")
	check(not Hud.log_hidden_by_picks(true, true, false), "left-handed phone, no buttons: the log shows")
	check(not Hud.log_hidden_by_picks(true, false, true), "right-handed phone: the narrowed log shows")
	check(not Hud.log_hidden_by_picks(false, true, true), "desktop: never hidden")
	Touch.active = was_a; Settings.lefty = was_l; Settings.touch_scale = was_s
