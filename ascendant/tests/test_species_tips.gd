extends "res://tests/test_case.gd"
## Per-kind tips.
func test_every_kind_has_three_distinct_tips() -> void:
	var seen := {}
	for a in Archetypes.LIST:
		check(SpeciesTips.TIPS.has(a["id"]), "%s has tips" % a["id"])
		var t: Array = SpeciesTips.TIPS.get(a["id"], [])
		check(t.size() == 3, "%s has exactly three" % a["id"])
		for line in t:
			check(str(line).length() > 40 and str(line).length() < 200, "%s tip length ok" % a["id"])
			check(not seen.has(line), "tips are not repeated")
			seen[line] = true
	for id in SpeciesTips.TIPS: check(Archetypes.by_id(id) != {}, "%s is a real kind" % id)

func test_hints_appear_in_order_and_once() -> void:
	var done := {}
	check(Hints.species("rook", done, 5.0).is_empty(), "nothing in the first seconds")
	var a := Hints.species("rook", done, 30.0)
	check(a[0] == "tip_play", "the how-to-play tip comes first")
	done[a[0]] = 1
	check(Hints.species("rook", done, 30.0).is_empty(), "then waits")
	var b := Hints.species("rook", done, 150.0)
	check(b[0] == "tip_peril", "the danger tip comes next")
	done[b[0]] = 1
	var c := Hints.species("rook", done, 300.0)
	check(c[0] == "tip_path", "the path tip last")
	done[c[0]] = 1
	check(Hints.species("rook", done, 999.0).is_empty(), "and then nothing more")
	check(Hints.species("unknown", {}, 999.0).is_empty(), "unknown kinds are silent")
