extends "res://tests/test_case.gd"
func test_every_kind_has_its_own_plague_line() -> void:
	var seen := {}
	for a in Archetypes.LIST:
		var l := PlagueLines.line(a["id"])
		check(l.length() > 30 and l.length() < 90 and l.ends_with("."), "%s plague line reads well (%d)" % [a["id"], l.length()])
		check(not seen.has(l), "no repeated plague line"); seen[l] = true
	check(PlagueLines.LINES.size() == Archetypes.LIST.size(), "no stray entries")
func test_event_text_joins_wording_and_kind_line() -> void:
	var t := PlagueLines.text("ant", 7, "Red Ant")
	check(t.contains("Red Ant") and t.contains(PlagueLines.line("ant")) and not t.contains("{") and not t.contains(".."), "event text: " + t)
	check(PlagueLines.text("nobody", 7, "X").ends_with("."), "unknown kind still reads as a sentence")
