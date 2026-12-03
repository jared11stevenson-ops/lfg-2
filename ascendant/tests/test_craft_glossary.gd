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
