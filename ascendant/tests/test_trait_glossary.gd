extends "res://tests/test_case.gd"
func test_every_trait_is_explained() -> void:
	for t in Genome.NAMES:
		var d := TraitGlossary.describe(t)
		check(d.length() > 25 and d.length() < 150, "%s has a plain explanation (%d chars)" % [t, d.length()])
	for t in TraitGlossary.LINES: check(Genome.IDX.has(t), "%s is a real trait" % t)
	for t in Lineage.FOCUS_NAMES: check(TraitGlossary.describe(t) != "", "bloodline trait %s is covered" % t)
