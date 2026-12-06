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
