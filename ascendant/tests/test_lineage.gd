extends "res://tests/test_case.gd"

func _g(vals: Dictionary) -> PackedFloat32Array:
	var g := Genome.blank(); g.fill(0.5)
	for k in vals: Genome.set_g(g, k, vals[k])
	return g

func test_report_and_movers() -> void:
	var base := _g({"speed": 0.4, "strength": 0.6, "c_plan": 0.3})
	var cur := _g({"speed": 0.55, "strength": 0.5, "c_plan": 0.3})
	var rep := Lineage.report(base, cur)
	check(rep.size() == Lineage.FOCUS_TRAITS.size(), "a row per trait")
	var m := Lineage.movers(rep)
	check(m["up"].size() >= 1 and m["up"][0]["trait"] == "speed", "speed rose the most")
	check(m["down"].size() >= 1 and m["down"][0]["trait"] == "strength", "strength fell")
	check(Lineage.movers(Lineage.report(base, base))["up"].is_empty(), "no change, no movers")

func test_focus_pulls_toward_the_better_parent_and_never_mutates_input() -> void:
	var pa := _g({"speed": 0.8}); var pb := _g({"speed": 0.4}); var child := _g({"speed": 0.5})
	var g := Lineage.apply_focus(child, pa, pb, "speed")
	check(Genome.get_g(g, "speed") > 0.5 + 0.1, "the favoured trait is pulled toward the better parent (%.2f)" % Genome.get_g(g, "speed"))
	check(Genome.get_g(child, "speed") == 0.5, "the original child genome is untouched")
	check(Genome.get_g(Lineage.apply_focus(child, pa, pb, ""), "speed") == 0.5, "no focus, no change")
	var top := _g({"speed": 1.0})
	check(Genome.get_g(Lineage.apply_focus(top, top, top, "speed"), "speed") <= 1.0, "never past the genome's range")
	for t in Lineage.FOCUS_TRAITS: check(Genome.IDX.has(t) and Lineage.FOCUS_NAMES.has(t), "%s is a real gene with a name" % t)
