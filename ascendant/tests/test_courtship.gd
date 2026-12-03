extends "res://tests/test_case.gd"
func test_every_kind_courts_in_its_own_way() -> void:
	var seen := {}
	for a in Archetypes.LIST:
		var l := Courtship.line(a["id"])
		check(l.length() > 35 and l.length() < 90 and l.ends_with("."), "%s courtship line reads well (%d)" % [a["id"], l.length()])
		check(not seen.has(l), "no repeated courtship line"); seen[l] = true
	check(Courtship.line("nobody") == "", "unknown kinds are silent")
	check(Courtship.LINES.size() == Archetypes.LIST.size(), "no stray entries")
