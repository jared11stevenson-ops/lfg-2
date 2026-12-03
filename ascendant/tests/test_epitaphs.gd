extends "res://tests/test_case.gd"
func test_every_kind_has_a_distinct_epitaph() -> void:
	var seen := {}
	for a in Archetypes.LIST:
		var l := Epitaphs.line(a["id"])
		check(l.length() > 40 and l.length() < 130, "%s has an epitaph (%d chars)" % [a["id"], l.length()])
		check(not seen.has(l), "no repeated epitaph"); seen[l] = true
	check(Epitaphs.line("nobody") == "", "unknown kinds are silent")
func test_death_sentences_read_as_sentences() -> void:
	for g in range(1, 9):
		check(FlavorText.death_sentence(true, "", g).ends_with(".") and FlavorText.death_sentence(true, "", g).begins_with("You") or FlavorText.death_sentence(true, "", g).begins_with("Age"), "old-age sentence %d" % g)
		check(FlavorText.death_sentence(false, "Sun Kestrel", g).contains("Sun Kestrel") and FlavorText.death_sentence(false, "Sun Kestrel", g).ends_with("."), "killed sentence %d" % g)
	check(FlavorText.death_sentence(true, "", 1) == "You died of old age.", "generation 1 keeps the original sentence")
