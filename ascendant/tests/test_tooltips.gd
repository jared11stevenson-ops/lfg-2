extends "res://tests/test_case.gd"
func test_texts_are_complete_and_readable() -> void:
	check(Tooltips.TEXT.size() >= 40, "there are tooltips for the whole HUD (%d)" % Tooltips.TEXT.size())
	var seen := {}
	for id in Tooltips.TEXT:
		var t: String = Tooltips.TEXT[id]
		check(t.length() > 35 and t.length() < 230, "%s has a readable length (%d)" % [id, t.length()])
		check(t.ends_with("."), "%s is a full sentence" % id)
		check(not seen.has(t), "%s is not a duplicate" % id); seen[t] = true

func test_lookup_finds_the_topmost_region() -> void:
	var tips := [[Rect2(0, 0, 100, 100), "name"], [Rect2(10, 10, 20, 20), "hp"]]
	check(Tooltips.at(tips, Vector2(15, 15)) == Tooltips.TEXT["hp"], "the later (top) region wins")
	check(Tooltips.at(tips, Vector2(80, 80)) == Tooltips.TEXT["name"], "else the larger region")
	check(Tooltips.at(tips, Vector2(300, 300)) == "", "nothing outside")
	check(Tooltips.at([[Rect2(0, 0, 5, 5), "no-such-id"]], Vector2(1, 1)) == "", "unknown ids give no text")

func test_tooltips_have_their_own_saved_setting() -> void:
	var was := Settings.tooltips
	Settings.tooltips = false; Settings.save_all()
	Settings.tooltips = true; Settings.load_all()
	check(not Settings.tooltips, "the choice survives a save and load")
	Settings.tooltips = was; Settings.save_all()
