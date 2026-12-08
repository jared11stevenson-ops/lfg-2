extends "res://tests/test_case.gd"
func test_every_craft_is_explained() -> void:
	for fid in Invention.FUNCS:
		var d := CraftGlossary.what(fid)
		check(d.length() > 25 and d.length() < 100 and d.ends_with("."), "%s has a plain sentence (%d chars)" % [fid, d.length()])
	for fid in CraftGlossary.LINES: check(Invention.FUNCS.has(fid), "%s is a real craft" % fid)
func test_needs_read_in_plain_words() -> void:
	var t := CraftGlossary.needs("pound")
	check(t.contains("dexterity 25%+") and t.contains("strength 30%+"), t)
	check(CraftGlossary.needs("nonsense") == "", "unknown crafts have no needs line")

func test_material_properties_are_worded_in_full() -> void:
	for p in Materials.PROPS:
		check(CraftGlossary.PROP_WORDS.has(p) and CraftGlossary.prop_word(p).length() > 4, "%s has a readable name" % p)
	check(CraftGlossary.wants({"sharp": 1.0, "hard": 0.5, "brit": -0.4}) == "wants: sharpness, hardness, low brittleness", "the cutter edge in words: " + CraftGlossary.wants({"sharp": 1.0, "hard": 0.5, "brit": -0.4}))
	check(CraftGlossary.wants({"zzz": 0.2}) == "wants: zzz", "an unknown key is shown as it is rather than hidden")

func test_every_crafts_wants_line_fits_its_space_on_the_craft_screen() -> void:
	var f := ThemeDB.fallback_font
	var worst_n := 0; var worst_w := 0; var wn := ""
	for fid in Invention.FUNCS:
		var roles: Dictionary = Invention.FUNCS[fid]["roles"]
		for role in roles:
			for pr in roles[role]: check(Materials.PROPS.has(pr), "%s/%s uses a known property (%s)" % [fid, role, pr])
			var s := CraftGlossary.wants(roles[role])
			var narrow_lines := f.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, 1024.0 - 74.0 - 780.0, 12).y / 15.0
			var wide_lines := f.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, 220.0, 13).y / 16.0
			if int(round(narrow_lines)) > worst_n: worst_n = int(round(narrow_lines)); wn = s
			worst_w = maxi(worst_w, int(round(wide_lines)))
	check(worst_n <= 3, "on the narrowest phone view every wants line wraps to at most 3 lines (worst %d: %s)" % [worst_n, wn])
	check(worst_w <= 3, "on a wide screen too (worst %d)" % worst_w)
