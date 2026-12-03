extends "res://tests/test_case.gd"
func test_every_kind_has_its_own_personal_names() -> void:
	var firsts := {}
	for id in Society.PROFILES:
		check(Naming.PERSONAL.has(id), "%s has personal names" % id)
		var s: Array = Naming.PERSONAL[id]
		check((s[0] as Array).size() >= 6 and (s[1] as Array).size() >= 4, "%s has at least 24 combinations" % id)
		var names := {}
		for i in 30: names[Naming.personal(id, i)] = true
		check(names.size() >= 12, "%s names are varied (%d of 30)" % [id, names.size()])
		check(Naming.personal(id, 5) == Naming.personal(id, 5), "deterministic")
		check(str(Naming.personal(id, 3)).substr(0, 1) == str(Naming.personal(id, 3)).substr(0, 1).to_upper(), "names start with a capital")
		firsts[str((s[0] as Array)[0])] = true
	check(firsts.size() >= 24, "kinds do not share their first word")
	check(Naming.personal("unknown", 3) == "", "unknown kinds fall back to the generic names")

func test_a_critter_uses_its_kinds_names() -> void:
	var c := Critter.new()
	c.kind = "nightbat"; c.id = 7
	var nm := c.display_name()
	var ok := false
	for st in Naming.PERSONAL["nightbat"][0]: if nm.begins_with(st): ok = true
	check(ok, "'%s' sounds like a bat" % nm)
	var d := Critter.new(); d.id = 7
	check(d.display_name() != "", "kindless critters keep the generic names")
	c.free(); d.free()
