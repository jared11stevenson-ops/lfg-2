extends "res://tests/test_case.gd"
## Phone text size (UiKit.fs): the always-visible HUD text grows on a touch device, and the boxes it sits in were re-fitted for it. The fixed texts (first steps, objectives, the people box) are
## measured here with the real font, because a line longer than its box is cut off, not wrapped.

func _w(s: String, size: int) -> float:
	return ThemeDB.fallback_font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

func test_sizes_grow_on_a_phone_and_not_on_a_desktop() -> void:
	var was := Touch.active
	Touch.active = false
	var same := true
	for n in range(10, 31): if UiKit.fs(n) != n: same = false
	check(same, "off a touch device every size is returned unchanged")
	Touch.active = true
	check(UiKit.fs(11) == 13 and UiKit.fs(12) == 14 and UiKit.fs(13) == 14 and UiKit.fs(14) == 15, "11-12 grow by two, 13-14 by one")
	check(UiKit.fs(15) == 15 and UiKit.fs(17) == 17 and UiKit.fs(30) == 30, "sizes above 14 stay")
	var mono := true
	for n in range(10, 30): if UiKit.fs(n + 1) < UiKit.fs(n): mono = false
	check(mono, "a bigger request never becomes a smaller size than a smaller request")
	var floor_ok := true
	for n in range(11, 30): if UiKit.fs(n) < 13: floor_ok = false
	check(floor_ok, "nothing the HUD draws is under 13 on a phone")
	Touch.active = was

func test_the_measuring_font_gives_real_widths_in_the_test_run() -> void:
	check(_w("Hold EAT to graze, or to eat a carcass", 13) > 100.0, "the font measures text (so the fit tests below are not vacuous)")

func test_every_first_step_line_fits_its_box_on_a_phone() -> void:
	var was := Touch.active; var was_l := Settings.lefty
	Touch.active = true
	for lefty in [false, true]:          # left-handed wording says "right" (run 28), which is a few pixels wider
		Settings.lefty = lefty
		var worst := 0.0; var worst_s := ""
		for st in Legacy.FIRST_STEPS:
			var s := "• " + Touch.say(str(st[1]))
			var w := _w(s, UiKit.fs(11))
			if w > worst: worst = w; worst_s = s
		check(worst <= 280.0, "lefty=%s: the longest first-step line (%s, %.0f px) fits the 280 px it is drawn in" % [str(lefty), worst_s, worst])
	check(_w("First steps  8/8", UiKit.fs(13)) < 280.0, "the first-steps title fits")
	Touch.active = was; Settings.lefty = was_l

func test_every_objective_line_fits_its_box_on_a_phone() -> void:
	var was := Touch.active
	Touch.active = true
	var sim := EcoSim.new()
	var worst := 0.0; var worst_s := ""
	for ob in Legacy.objectives(sim, 0, 1):
		var s := "• " + str(ob["text"])
		var w := _w(s, UiKit.fs(12))
		if w > worst: worst = w; worst_s = s
	check(worst <= 280.0, "the longest objective (%s, %.0f px) fits the 280 px it is drawn in" % [worst_s, worst])
	Touch.active = was

func test_the_clock_and_stats_lines_fit_on_a_phone() -> void:
	var was := Touch.active
	Touch.active = true
	check(_w("999 species alive · 999 lost", UiKit.fs(12)) <= 236.0 - 24.0, "the species line fits the clock box")
	check(_w("Generation 99  ·  elder  ·  9999 kills", UiKit.fs(12)) <= 300.0 - 24.0, "the stage line fits the stats box")
	check(_w("Stamina", UiKit.fs(12)) + 26.0 + 170.0 + 8.0 <= 300.0, "a bar label fits beside its bar")
	Touch.active = was

func test_the_people_box_keeps_clear_of_the_hint_box_and_its_main_lines_fit() -> void:
	var was := Touch.active; var was_l := Settings.lefty
	Touch.active = false
	check(Hud.civ_box_rect(1024.0, 2).size.x == 236.0, "desktop width unchanged")
	Touch.active = true
	Settings.lefty = false
	var b := Hud.civ_box_rect(1024.0, 2)
	check(b.end.x <= 262.0, "right-handed: the phone box ends (x %.0f) before the teaching hint box starts (x 262)" % b.end.x)
	Settings.lefty = true
	var bl := Hud.civ_box_rect(1024.0, 2)
	check(Rect2(Vector2.ZERO, Vector2(1024, 576)).encloses(bl), "left-handed: the phone box is on screen")
	Settings.lefty = false
	var f := ThemeDB.fallback_font
	var avail := b.size.x - 26.0
	check(_w("Choose a doctrine: tap 1, 2 or 3", UiKit.fs(11)) <= avail, "the doctrine line fits whole (%.0f of %.0f px)" % [_w("Choose a doctrine: tap 1, 2 or 3", UiKit.fs(11)), avail])
	check(_w("Your people: " + str(Civ.ERA_NAMES[Civ.ERA_NAMES.size() - 1]), UiKit.fs(11)) <= avail, "the longest 'Your people: <age>' line fits whole")
	var cut := UiKit.ellipsize(f, "Ruler of the world: Thornwatch Hold of the Deep", UiKit.fs(11), avail)
	check(cut.ends_with("…") and _w(cut, UiKit.fs(11)) <= avail, "a long ruler name is shortened with an ellipsis, not cut mid-letter")
	Touch.active = was; Settings.lefty = was_l

func test_a_line_too_long_for_its_box_ends_in_an_ellipsis_instead_of_a_cut_letter() -> void:
	var f := ThemeDB.fallback_font
	var short := "Y30: Brown water covers the valleys"
	check(UiKit.ellipsize(f, short, 13, 440.0) == short, "a line that fits is returned as it is")
	var long := "Y30: Venom Hearth Cockroach diverges from Hearth Cockroach"
	var cut := UiKit.ellipsize(f, long, 13, 300.0)
	check(cut.ends_with("…") and cut.length() < long.length() and _w(cut, 13) <= 300.0, "a long one is shortened to fit and says so (%s)" % cut)
	check(UiKit.ellipsize(f, long, 13, 300.0) == cut, "the second ask (cached) gives the same answer")
	var tiny := UiKit.ellipsize(f, long, 13, 4.0)
	check(tiny == "…" or tiny.length() <= 2, "a box too small for even one letter does not crash and shows at most the ellipsis")
	check(UiKit.ellipsize(f, "", 13, 100.0) == "", "an empty line stays empty")
