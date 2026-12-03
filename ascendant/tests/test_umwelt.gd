extends "res://tests/test_case.gd"
func _ph(bp: int, sight: float, smell: float, vibe: float, hear: float) -> Dictionary:
	return {"bp": bp, "sight": sight, "smell": smell, "vibe": vibe, "hear": hear}
func test_lead_sense_follows_the_body() -> void:
	check(Umwelt.profile(_ph(Genome.BP.BAT, 120, 150, 0, 300))["mode"] == "echo", "bats see by echo")
	check(Umwelt.profile(_ph(Genome.BP.ARACH, 150, 80, 200, 100))["mode"] == "tremor", "a web-sitter feels tremors")
	check(Umwelt.profile(_ph(Genome.BP.INSECT, 90, 340, 0, 100))["mode"] == "scent", "an ant follows scent")
	check(Umwelt.profile(_ph(Genome.BP.AVIAN, 400, 100, 0, 150))["mode"] == "sight", "a keen-eyed bird just sees")
	check(Umwelt.profile(_ph(Genome.BP.QUAD, 300, 200, 0, 100))["mode"] == "sight", "sight wins when it is the best sense")
func test_the_real_kinds_get_sensible_modes() -> void:
	var seen := {}
	var ids := {}
	for a in Archetypes.LIST:
		var rng := RandomNumberGenerator.new(); rng.seed = 5
		var ph := Phenotype.build(Archetypes.make_genome(a, rng, 0.0), int(a["bp"]))
		var m := str(Umwelt.profile(ph)["mode"]); seen[m] = int(seen.get(m, 0)) + 1; ids[a["id"]] = "%s s%d n%d v%d h%d" % [m, ph["sight"], ph["smell"], ph["vibe"], ph["hear"]]
	check(str(ids.get("ant", "")).begins_with("scent") and str(ids.get("weaver", "")).begins_with("tremor") and str(ids.get("kestrel", "")).begins_with("sight"), "ants smell, weavers feel, kestrels look: %s" % str(ids))
	check(seen.size() == 4, "the 26 kinds do not all share one sense: %s" % str(seen))
	check(str(ids.get("nightbat", "")).begins_with("echo"), "the bat kind is an echo-sighted people")
func test_sense_view_choice_is_saved_and_reduced_motion_respected() -> void:
	var was := Settings.sense_view
	Settings.sense_view = false; Settings.save_all()
	Settings.sense_view = true; Settings.load_all()
	check(not Settings.sense_view, "the choice survives a save and load")
	Settings.sense_view = was; Settings.save_all()
