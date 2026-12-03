extends "res://tests/test_case.gd"
func test_glossary_is_complete_and_readable() -> void:
	var terms := {}
	for e in Codex.ENTRIES:
		check(e.size() == 3 and e[0] in Codex.CATEGORIES, "%s is in a known category" % e[1])
		check(str(e[2]).length() > 25 and str(e[2]).length() < 110 and str(e[2]).ends_with("."), "%s explanation reads well (%d)" % [e[1], str(e[2]).length()])
		check(not terms.has(e[1]), "%s is listed once" % e[1]); terms[e[1]] = true
	for c in Codex.CATEGORIES: check(Codex.in_category(c).size() >= 2, "%s has entries" % c)
	check(Codex.in_category("Ages").size() == Civ.ERA_NAMES.size(), "every age is explained")
	for i in Civ.ERA_NAMES.size(): check(str(Codex.in_category("Ages")[i][1]) == Civ.ERA_NAMES[i], "age %d is in order" % i)
	for ch in Tongue.NAMES.values(): check(Codex.in_category("Speech").any(func(e): return str(e[1]).to_lower() == str(ch).to_lower()), "speech channel %s is explained" % ch)
