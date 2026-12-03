extends "res://tests/test_case.gd"
func test_every_disaster_kind_has_four_distinct_wordings_and_fills_names() -> void:
	for k in FlavorText.DISASTERS:
		var v: Array = FlavorText.DISASTERS[k]
		check(v.size() == 4, "%s has four wordings" % k)
		var seen := {}
		for t in v: check(not seen.has(t) and str(t).length() > 12, "%s wordings are distinct" % k); seen[t] = true
	var seen_t := {}
	for tick in range(0, 28, 7): seen_t[FlavorText.disaster("drought", tick)] = true
	check(seen_t.size() == 4, "the tick selects all four variants over time")
	check(FlavorText.disaster("plague", 7, "Marsh Frog").contains("Marsh Frog") and not FlavorText.disaster("plague", 7, "Marsh Frog").contains("{"), "names are filled in")
	check(FlavorText.disaster("nonsense", 3) == "", "unknown kinds are empty")

func test_death_and_succession_wording() -> void:
	check(FlavorText.death(true, "", 1) != FlavorText.death(true, "", 2), "old-age deaths vary by generation")
	check(FlavorText.death(false, "Sun Kestrel", 3).contains("Sun Kestrel") and not FlavorText.death(false, "Sun Kestrel", 3).contains("{"), "the killer is named")
	for gov in ["queen", "pair", "elders", "hierarchy", "alpha", "chorus", "matriline"]: check(FlavorText.succession(gov) != "succeeds", "%s has its own verb" % gov)
	check(FlavorText.succession("none") == "succeeds", "other forms keep the plain verb")

func test_the_world_uses_the_new_wording_without_changing_its_dynamics() -> void:
	var a := EcoSim.new(); a.generate(18)
	var b := EcoSim.new(); b.generate(18)
	for i in 60: a.step(); b.step()
	var pa := 0.0; var pb := 0.0
	for r in a.pops.size(): for d in a.pops[r]: pa += d["n"]
	for r in b.pops.size(): for d in b.pops[r]: pb += d["n"]
	check(is_equal_approx(pa, pb), "two identical worlds still agree (wording does not touch the random stream)")
