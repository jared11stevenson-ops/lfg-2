extends "res://tests/test_case.gd"
## Phone screens: the New World screen fits and scrolls on every width from 16:9 (1024) to a tall phone, and the touch buttons never overlap.

const VIEWS := [Vector2(1024, 576), Vector2(1152, 576), Vector2(1248, 576), Vector2(1280, 576), Vector2(1400, 576), Vector2(1280, 720)]

func _title(w: float, h: float) -> TitleScreen:
	var t := TitleScreen.new()
	t.size = Vector2(w, h)
	tree_root.add_child(t)
	t._build_new()
	return t

func test_new_world_screen_fits_every_phone_width() -> void:
	for v in VIEWS:
		var t := _title(v.x, v.y)
		var cols := t._cols()
		check(60.0 + (cols - 1) * 232.0 + 220.0 <= v.x - 20.0, "%dpx wide: %d animal columns fit" % [int(v.x), cols])
		for i in 3: check(t._mode_rect(i).end.x <= v.x - 20.0 and t._mode_rect(i).size.x >= 118.0, "%dpx wide: mode card %d fits" % [int(v.x), i])
		var all_in := true
		for b in t.btns: if b.rect.position.x < 0.0 or b.rect.position.y < 0.0 or b.rect.end.x > v.x or b.rect.end.y > v.y: all_in = false
		check(all_in, "%dpx wide: every button is on screen" % int(v.x))
		var clash := ""
		for i in t.btns.size():
			for j in range(i + 1, t.btns.size()):
				if t.btns[i].rect.intersects(t.btns[j].rect): clash = "%s/%s" % [t.btns[i].id, t.btns[j].id]
		check(clash == "", "%dpx wide: no two buttons overlap (%s)" % [int(v.x), clash])
		for b in t.btns: check(b.rect.size.y >= 48.0, "%dpx wide: %s is at least 48 px tall" % [int(v.x), b.id])
		# every animal can be reached by scrolling
		var rows_total := (Archetypes.LIST.size() + cols - 1) / cols
		var rows_vis := t._rows_visible()
		var seen := {}
		for sr in range(0, maxi(rows_total - rows_vis, 0) + 1):
			for r in range(sr, mini(sr + rows_vis, rows_total)):
				for c in cols:
					var idx := r * cols + c
					if idx < Archetypes.LIST.size(): seen[idx] = true
		check(seen.size() == Archetypes.LIST.size(), "%dpx wide: scrolling reaches all %d animals (%d)" % [int(v.x), Archetypes.LIST.size(), seen.size()])
		t.queue_free()

func test_prev_next_buttons_scroll_the_animal_grid() -> void:
	var t := _title(1280, 576)
	check(t.scroll_row == 0, "starts on the first row")
	t._press("rows_next"); t._press("rows_next")
	check(t.scroll_row == 2, "Next moves down a row")
	t._press("rows_prev"); t._press("rows_prev"); t._press("rows_prev")
	check(t.scroll_row == 0, "Prev stops at the first row")
	check(t.btns.any(func(b): return b.id == "rows_prev") and t.btns.any(func(b): return b.id == "rows_next"), "both buttons exist")
	t.queue_free()

func _mouse(t: TitleScreen, pressed: bool, pos: Vector2) -> void:
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = pressed; e.position = pos
	t._input(e)

func _motion(t: TitleScreen, pos: Vector2, rel: Vector2) -> void:
	var e := InputEventMouseMotion.new(); e.position = pos; e.relative = rel; e.button_mask = MOUSE_BUTTON_MASK_LEFT
	t._input(e)

func test_swipe_scrolls_and_a_tap_picks_an_animal() -> void:
	var t := _title(1280, 576)
	t.card_rects.clear()
	for i in 5: t.card_rects.append(Rect2(60 + i * 232, 200, 220, 118))
	t.arch_idx = 0
	_mouse(t, true, Vector2(700, 260)); _motion(t, Vector2(660, 260), Vector2(-40, 0)); _motion(t, Vector2(620, 262), Vector2(-40, 2)); _mouse(t, false, Vector2(620, 262))
	check(t.scroll_row == 1, "a swipe left on the animals scrolls one row down (row %d)" % t.scroll_row)
	check(t.arch_idx == 0, "the swipe did not pick the animal under the finger")
	_mouse(t, true, Vector2(300, 260)); _motion(t, Vector2(300, 320), Vector2(0, 40)); _motion(t, Vector2(300, 360), Vector2(0, 40)); _mouse(t, false, Vector2(300, 360))
	check(t.scroll_row == 0, "a swipe down scrolls back up")
	_mouse(t, true, Vector2(60 + 232 * 3 + 50, 260)); _mouse(t, false, Vector2(60 + 232 * 3 + 50, 260))
	check(t.arch_idx == 3, "a tap picks the animal (%d)" % t.arch_idx)
	_mouse(t, true, Vector2(900, 100)); _motion(t, Vector2(900, 40), Vector2(0, -60)); _mouse(t, false, Vector2(900, 40))
	check(t.scroll_row == 0, "a drag that starts outside the grid does not scroll it")
	t.queue_free()

func test_touch_buttons_never_overlap_and_stay_on_screen() -> void:
	for lefty in [false, true]:
		for v in VIEWS:
			Settings.lefty = lefty
			var tc := TouchControls.new()
			tc.test_view = v
			tc._layout()
			var base: Array = tc.btns.filter(func(b): return not str(b["id"]).begins_with("pk_") and not str(b["id"]).begins_with("pick"))
			var out := ""
			for b in base:
				var c: Vector2 = b["c"]; var r: float = b["r"]
				if c.x - r < 0.0 or c.y - r < 0.0 or c.x + r > v.x or c.y + r > v.y: out = str(b["id"])
				check(r >= 24.0, "%s is at least 48 px wide" % b["id"]) if r < 24.0 else null
			check(out == "", "%dx%d lefty=%s: every button is on screen (%s)" % [int(v.x), int(v.y), str(lefty), out])
			var clash := ""
			for i in base.size():
				for j in range(i + 1, base.size()):
					var d: float = (base[i]["c"] as Vector2).distance_to(base[j]["c"])
					if d < float(base[i]["r"]) + float(base[j]["r"]) - 1.0: clash += " %s/%s" % [base[i]["id"], base[j]["id"]]
			check(clash == "", "%dx%d lefty=%s: no two buttons overlap (%s)" % [int(v.x), int(v.y), str(lefty), clash])
			tc.free()
	Settings.lefty = false

func test_craft_problem_list_is_a_scrollable_window_on_a_phone() -> void:
	Touch.active = true
	var c := CraftUI.new()
	c.size = Vector2(1024, 576)
	var rows := c._list_rows()
	check(rows >= 6 and rows < c.func_ids.size(), "the phone list shows a window of rows (%d of %d)" % [rows, c.func_ids.size()])
	var seen := {}
	var bad := ""
	var scroll := 0
	for step in 12:
		c.list_scroll = scroll
		var shown := 0
		for i in c.func_ids.size():
			var r := c._func_rect(i)
			if r.size == Vector2.ZERO: continue
			shown += 1; seen[i] = true
			if r.size.y < 36.0 or r.end.y > 576.0 - 60.0 or r.position.y < 120.0: bad = "row %d at %s" % [i, str(r)]
		check(shown == rows, "scroll %d: %d rows are hittable (%d)" % [scroll, rows, shown])
		scroll = mini(scroll + maxi(rows - 1, 1), c.func_ids.size() - rows)
	check(bad == "", "every shown row is at least 36 px tall and clear of the buttons (%s)" % bad)
	check(seen.size() == c.func_ids.size(), "stepping the window reaches all %d problems (%d)" % [c.func_ids.size(), seen.size()])
	# the Earlier / More buttons move the window and clamp at both ends
	c.list_scroll = 0; c.sel_func = 0
	c._rebuild()
	check(c.btns.any(func(b): return b.id == "list_next" and b.rect.size.y >= 48.0), "More > exists and is at least 48 px tall")
	check(c.btns.any(func(b): return b.id == "list_prev" and not b.enabled), "< Earlier is disabled on the first page")
	for k in 10: c._press("list_next", 1)
	check(c.list_scroll == c.func_ids.size() - rows, "More > stops at the last page (%d)" % c.list_scroll)
	check(c.btns.any(func(b): return b.id == "list_next" and not b.enabled), "More > is disabled on the last page")
	for k in 10: c._press("list_prev", 1)
	check(c.list_scroll == 0, "< Earlier stops at the first page")
	# a selected row that is scrolled out is brought back into the window
	c.sel_func = c.func_ids.size() - 1; c._show_selected(); c._rebuild()
	check(c._func_rect(c.sel_func).size != Vector2.ZERO, "the selected problem is always visible")
	# off a phone every row is shown at once
	Touch.active = false
	check(c._list_rows() == c.func_ids.size(), "with a mouse all %d rows are shown" % c.func_ids.size())
	c.free()

func test_phone_fit_keeps_panels_between_the_top_and_the_pause_button_row() -> void:
	var r := Rect2(100, 100, 500, 500)
	check(UiKit.phone_fit(r, Vector2(1024, 576)) == r, "off a phone the panel is untouched")
	Touch.active = true
	var f := UiKit.phone_fit(r, Vector2(1024, 576))
	check(f.position.y <= 40.0 and f.end.y <= 576.0 - 70.0 and f.position.x == 100.0 and f.size.x == 500.0, "on a phone it spans from the top to the bottom margin (%s)" % str(f))
	check(UiKit.phone_fit(Rect2(100, 20, 400, 100), Vector2(1280, 720)).position.y <= 20.0, "a panel that starts higher is not pushed down")
	Touch.active = false

func test_title_settings_panel_fits_every_phone_width() -> void:
	for v in VIEWS:
		var t := TitleScreen.new()
		t.size = v
		tree_root.add_child(t)
		var lay: Dictionary = t._settings_layout()
		var pr: Rect2 = lay["panel"]
		check(Rect2(Vector2.ZERO, v).encloses(pr), "%dx%d: the settings panel is on screen" % [int(v.x), int(v.y)])
		var inside := true
		for r in lay["sliders"]: if not pr.encloses(r): inside = false
		for p in lay["checks"]: if not pr.encloses(Rect2(p, Vector2(lay["check_w"], 20))): inside = false
		check(inside, "%dx%d: every slider and tick box is inside the panel" % [int(v.x), int(v.y)])
		var pitch_ok := true
		for i in range(1, (lay["checks"] as Array).size()): if (lay["checks"][i] as Vector2).y - (lay["checks"][i - 1] as Vector2).y < 34.0: pitch_ok = false
		check(pitch_ok, "%dx%d: tick boxes are at least 34 px apart" % [int(v.x), int(v.y)])
		t.queue_free()

func test_full_effects_tick_box_switches_safe_mode_from_both_settings_screens() -> void:
	var was := Settings.safe_mode
	Settings.safe_mode = true
	var t := TitleScreen.new()
	t.size = Vector2(1024, 576)
	tree_root.add_child(t)
	var ck: Vector2 = (t._settings_layout()["checks"] as Array)[7]
	t._settings_click(ck + Vector2(40, 12))
	check(not Settings.safe_mode, "title settings: the Full effects tick box turns safe mode off")
	t._settings_click(ck + Vector2(40, 12))
	check(Settings.safe_mode, "title settings: and back on")
	t.queue_free()
	var pm := PauseMenu.new()
	tree_root.add_child(pm)
	pm.size = Vector2(1024, 576)
	pm.settings_open = true; pm._relayout()
	var pk: Vector2 = pm._check_pos()[5]
	pm._settings_click(pk + Vector2(20, 10))
	check(not Settings.safe_mode, "pause settings: the Full effects tick box turns safe mode off")
	pm._settings_click(pk + Vector2(20, 10))
	check(Settings.safe_mode, "pause settings: and back on")
	pm.queue_free()
	Settings.safe_mode = was; Settings.save_all()

func test_pause_menu_side_panels_fit_every_phone_width() -> void:
	for v in VIEWS:
		var pm := PauseMenu.new()
		tree_root.add_child(pm)
		pm.size = v
		var tag := "%dx%d" % [int(v.x), int(v.y)]
		pm.settings_open = true; pm._relayout()
		var pr: Rect2 = pm._settings_panel()
		check(Rect2(Vector2.ZERO, v).encloses(pr), "%s: the pause settings panel is on screen (%s)" % [tag, str(pr)])
		var inside := true
		for r in pm._slider_rects(): if not pr.encloses(r): inside = false
		for p in pm._check_pos(): if not pr.encloses(Rect2(p, Vector2(300, 20))): inside = false
		check(inside, "%s: every slider and tick box is inside the panel" % tag)
		var clear := true
		for b in pm.btns: if b.rect.end.x > pr.position.x - 2.0 or b.rect.position.x < 0.0 or b.rect.end.y > v.y: clear = false
		check(clear, "%s: the menu buttons do not sit under the settings panel" % tag)
		pm.settings_open = false; pm.saves_open = true; pm._build_slots(); pm._relayout()
		var slots_ok := not pm.slot_btns.is_empty()
		for sb in pm.slot_btns: if sb.rect.end.x > v.x or sb.rect.end.y > v.y or sb.rect.size.y < 48.0: slots_ok = false
		var sp := Rect2(pm._px(), 195, 420, 250)
		check(slots_ok and sp.end.x <= v.x, "%s: the save slots fit on screen" % tag)
		var clear2 := true
		for b in pm.btns: if b.rect.end.x > sp.position.x - 2.0: clear2 = false
		check(clear2, "%s: the menu buttons do not sit under the slot panel" % tag)
		pm.queue_free()

func test_choice_buttons_clear_the_action_cluster_on_every_phone_size() -> void:
	for lefty in [false, true]:
		for v in VIEWS:
			Settings.lefty = lefty
			var tc := TouchControls.new()
			tc.test_view = v
			tc._layout()
			var picks: Array = tc.btns.filter(func(b): return str(b["id"]).begins_with("pick"))
			var others: Array = tc.btns.filter(func(b): return not str(b["id"]).begins_with("pk_") and not str(b["id"]).begins_with("pick"))
			var bad := ""
			for pk in picks:
				var c: Vector2 = pk["c"]
				if c.x - 34.0 < 0.0 or c.x + 34.0 > v.x or c.y + 34.0 > v.y: bad += " %s off screen" % pk["id"]
				for o in others:
					if c.distance_to(o["c"]) < 34.0 + float(o["r"]) - 1.0: bad += " %s/%s" % [pk["id"], o["id"]]
			check(picks.size() == 3 and bad == "", "%dx%d lefty=%s: heir / doctrine buttons 1-3 are on screen and clear of every action button (%s)" % [int(v.x), int(v.y), str(lefty), bad])
			for i in range(1, picks.size()): check(picks[i]["c"].x > picks[i - 1]["c"].x, "%dx%d lefty=%s: choice %d is right of choice %d" % [int(v.x), int(v.y), str(lefty), i + 1, i])
			tc.free()
	Settings.lefty = false

func test_the_continue_screen_buttons_are_thumb_sized_and_on_screen() -> void:
	for v in VIEWS:
		var t := TitleScreen.new()
		t.size = v
		tree_root.add_child(t)
		t._build_load()
		var small := ""; var off := ""
		for b in t.btns:
			if b.rect.size.y < 48.0 or b.rect.size.x < 96.0: small += " " + str(b.id)
			if b.rect.position.x < 0.0 or b.rect.end.x > v.x or b.rect.end.y > v.y: off += " " + str(b.id)
		check(t.btns.size() >= 9, "%dpx wide: the Continue screen has its slot, Delete and Back buttons (%d)" % [int(v.x), t.btns.size()])
		check(small == "", "%dpx wide: every Continue button is at least 48 tall and 96 wide (%s)" % [int(v.x), small])
		check(off == "", "%dpx wide: every Continue button is on screen (%s)" % [int(v.x), off])
		t.queue_free()

func test_the_settings_buttons_are_thumb_sized_and_on_screen() -> void:
	for v in VIEWS:
		var t := TitleScreen.new()
		t.size = v
		tree_root.add_child(t)
		t._build_settings()
		var bad := ""
		for b in t.btns:
			if b.rect.size.y < 48.0 or b.rect.position.x < 0.0 or b.rect.end.x > v.x or b.rect.end.y > v.y: bad += " " + str(b.id)
		check(t.btns.size() >= 1 and bad == "", "%dpx wide: the Settings buttons are at least 48 tall and on screen (%s)" % [int(v.x), bad])
		t.queue_free()


func test_every_title_screen_button_is_at_least_48_tall() -> void:
	for v in [Vector2(1024, 576), Vector2(1280, 576)]:
		var t := TitleScreen.new()
		t.size = v
		tree_root.add_child(t)
		for mode in ["title", "new", "settings", "load"]:
			match mode:
				"title": t._build_title()
				"new": t._build_new()
				"settings": t._build_settings()
				"load": t._build_load()
			var thin := ""
			for b in t.btns: if b.rect.size.y < 48.0: thin += " %s(%d)" % [str(b.id), int(b.rect.size.y)]
			check(t.btns.size() > 0 and thin == "", "%dpx wide, %s screen: every button is at least 48 tall (%s)" % [int(v.x), mode, thin])
		t.queue_free()

func test_the_craft_screen_buttons_are_thumb_sized_and_do_not_overlap() -> void:
	var was := Touch.active
	Touch.active = true
	var root: Node = tree_root
	var p := PlayScene.new(); p.autoplay_input = false
	root.add_child(p)
	p.start_new(21, "hare", 24)
	for v in [Vector2(1024, 576), Vector2(1280, 576)]:
		var cu := CraftUI.new()
		cu.play = p
		cu.size = v
		root.add_child(cu)
		cu._rebuild()
		var thin := ""; var clash := ""
		for b in cu.btns:
			if b.rect.size.y < 48.0 and str(b.id) != "": thin += " %s(%d)" % [str(b.id), int(b.rect.size.y)]
		for i in cu.btns.size():
			for j in range(i + 1, cu.btns.size()):
				if cu.btns[i].rect.intersects(cu.btns[j].rect): clash += " %s/%s" % [cu.btns[i].id, cu.btns[j].id]
		check(cu.btns.size() >= 5, "%dpx wide: the craft screen has its tabs, Close, part and Craft buttons (%d)" % [int(v.x), cu.btns.size()])
		check(thin == "", "%dpx wide: every craft button is at least 48 tall (%s)" % [int(v.x), thin])
		check(clash == "", "%dpx wide: no two craft buttons overlap (%s)" % [int(v.x), clash])
		cu.queue_free()
	p.queue_free()
	Touch.active = was

func test_the_craft_problem_rows_are_thumb_sized_and_the_paging_buttons_fit_below_them() -> void:
	var was := Touch.active
	Touch.active = true
	for v in [Vector2(1024, 576), Vector2(1280, 576), Vector2(1280, 720)]:
		var c := CraftUI.new()
		c.size = v
		var rows := c._list_rows()
		var thin := ""; var gap := ""
		var last := Rect2()
		for i in c.func_ids.size():
			var r := c._func_rect(i)
			if r.size == Vector2.ZERO: continue
			if r.size.y < 48.0: thin += " %d" % i
			if last.size != Vector2.ZERO and absf(r.position.y - last.end.y) > 0.5: gap += " %d" % i
			last = r
		check(rows >= 5 and rows < c.func_ids.size(), "%dx%d: the list shows a window of rows (%d)" % [int(v.x), int(v.y), rows])
		check(thin == "", "%dx%d: every visible problem row is at least 48 tall (%s)" % [int(v.x), int(v.y), thin])
		check(gap == "", "%dx%d: the visible rows touch, with no dead gap between them (%s)" % [int(v.x), int(v.y), gap])
		check(last.end.y + 6.0 + 48.0 <= v.y - 20.0, "%dx%d: the Earlier / More buttons fit under the last row (%d of %d)" % [int(v.x), int(v.y), int(last.end.y + 54.0), int(v.y)])
		c.free()
	Touch.active = was
