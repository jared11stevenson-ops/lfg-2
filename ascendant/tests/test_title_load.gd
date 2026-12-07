extends "res://tests/test_case.gd"
## New World / loading screen: the quick history depth is preselected on a phone, and the loading bar follows the real (quadratic) cost.

func test_phones_preselect_the_quick_world_and_desktops_keep_mature() -> void:
	check(TitleScreen.default_depth(true) == 0 and TitleScreen.DEPTHS[0][0] == "Young world", "a phone starts on the Young world")
	check(TitleScreen.default_depth(false) == 1 and TitleScreen.DEPTHS[1][0] == "Mature world", "a desktop keeps the Mature world")
	for d in TitleScreen.DEPTHS: check(str(d[3]) != "" and int(d[1]) > 0, "%s names how long it takes (%s)" % [d[0], d[3]])

func test_loading_bar_is_monotonic_from_zero_to_full_and_honest_about_the_end() -> void:
	check(TitleScreen.gen_bar(0, 320) == 0.0 and TitleScreen.gen_bar(320, 320) == 1.0, "empty at the start, full at the end")
	check(TitleScreen.gen_bar(400, 320) == 1.0 and TitleScreen.gen_bar(5, 0) <= 1.0, "never past full, even for a bad target")
	var last := -1.0
	var mono := true
	for t in range(0, 321, 8):
		var v := TitleScreen.gen_bar(t, 320)
		if v < last: mono = false
		last = v
	check(mono, "the bar never goes backwards")
	# the work per tick grows with the world: when half the ticks are done, well over half of the time is still ahead
	check(TitleScreen.gen_bar(160, 320) < 0.4, "half the ticks done shows well under half (%.2f)" % TitleScreen.gen_bar(160, 320))
