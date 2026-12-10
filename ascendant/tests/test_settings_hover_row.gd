extends "res://tests/test_case.gd"
## Run 46: the Settings row that was "Hover tooltips" did nothing on a phone (tooltips are never drawn without a hover). On a phone it is "Vibrate on hits" now (run 47 renamed it: the buzz fires when the player hits or is hit, Critter.hurt -> Touch.buzz, not on every touch), on both Settings screens
## (title and pause); a computer keeps "Hover tooltips". The same row, the same place: nothing else moves.

func test_the_row_is_vibration_on_a_phone_and_tooltips_on_a_computer() -> void:
	var h := Settings.haptics; var t := Settings.tooltips
	check(Settings.hover_row_label(true) == "Vibrate on hits" and Settings.hover_row_label(false) == "Hover tooltips", "labels: phone %s / computer %s" % [Settings.hover_row_label(true), Settings.hover_row_label(false)])
	Settings.haptics = 2; Settings.tooltips = true
	check(Settings.hover_row_on(true) and Settings.hover_row_on(false), "both are on to begin with")
	Settings.hover_row_toggle(true)
	check(Settings.haptics == 0 and not Settings.hover_row_on(true) and Settings.tooltips, "a phone toggle turns vibration off and leaves the tooltips setting alone")
	Settings.hover_row_toggle(true)
	check(Settings.haptics == 2 and Settings.hover_row_on(true), "and back on at full strength")
	Settings.haptics = 1
	check(Settings.hover_row_on(true), "light vibration counts as on")
	Settings.hover_row_toggle(true)
	check(Settings.haptics == 0, "from light it turns off")
	Settings.haptics = 2
	Settings.hover_row_toggle(false)
	check(not Settings.tooltips and Settings.haptics == 2 and not Settings.hover_row_on(false), "a computer toggle turns tooltips off and leaves vibration alone")
	Settings.hover_row_toggle(false)
	check(Settings.tooltips and Settings.hover_row_on(false), "and back on")
	Settings.haptics = h; Settings.tooltips = t

func test_both_settings_screens_toggle_that_row_by_tapping_its_tick_box() -> void:
	var h := Settings.haptics; var tt := Settings.tooltips; var was_touch := Touch.active
	Settings.haptics = 2; Settings.tooltips = true
	var t := TitleScreen.new()
	t.size = Vector2(1024, 576)
	tree_root.add_child(t)
	var ck: Vector2 = (t._settings_layout()["checks"] as Array)[6]
	t.force_phone = true
	t._settings_click(ck + Vector2(40, 12))
	check(Settings.haptics == 0 and Settings.tooltips, "title settings on a phone: the seventh tick box switches vibration off (haptics %d), tooltips untouched" % Settings.haptics)
	t._settings_click(ck + Vector2(40, 12))
	check(Settings.haptics == 2, "and on again (haptics %d)" % Settings.haptics)
	t.force_phone = false
	t._settings_click(ck + Vector2(40, 12))
	check(not Settings.tooltips and Settings.haptics == 2, "title settings on a computer: the same tick box switches tooltips")
	t._settings_click(ck + Vector2(40, 12))
	check(Settings.tooltips, "and back")
	t.queue_free()
	var pm := PauseMenu.new()
	tree_root.add_child(pm)
	pm.size = Vector2(1024, 576)
	pm.settings_open = true; pm._relayout()
	var pk: Vector2 = pm._check_pos()[4]
	Touch.active = true
	pm._settings_click(pk + Vector2(20, 10))
	check(Settings.haptics == 0 and Settings.tooltips, "pause settings on a phone: the fifth tick box switches vibration off (haptics %d)" % Settings.haptics)
	pm._settings_click(pk + Vector2(20, 10))
	check(Settings.haptics == 2, "and on again")
	Touch.active = false
	pm._settings_click(pk + Vector2(20, 10))
	check(not Settings.tooltips and Settings.haptics == 2, "pause settings on a computer: it switches tooltips")
	pm._settings_click(pk + Vector2(20, 10))
	check(Settings.tooltips, "and back")
	pm.queue_free()
	Settings.haptics = h; Settings.tooltips = tt; Touch.active = was_touch; Settings.save_all()
