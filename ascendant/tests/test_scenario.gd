extends "res://tests/test_case.gd"
## Game modes: origins, head start, seven peoples.

func _world(seed_: int) -> EcoSim:
	var s := EcoSim.new(); s.generate(seed_)
	for i in 150: s.step()
	return s

func test_origins_changes_nothing() -> void:
	var s := _world(31)
	var n := s.civs.size()
	check(Scenario.apply(s, "origins", "rook").is_empty() and s.civs.size() == n and not s.no_dawns, "origins is the plain world")

func test_head_start_wakes_the_players_species_only() -> void:
	var s := _world(31)
	var n := s.civs.size()
	var r := Scenario.apply(s, "head_start", "rook")
	check(r == ["rook"] and s.civs.size() == n + 1, "one people founded")
	var c: Dictionary = s.civs[s.civs.size() - 1]
	check(s.species[c["sp"]]["arch"] == "rook" and int(c["era"]) == 0, "it is the player's species, at the beginning")
	check(not s.no_dawns, "everyone else may still wake later")

func test_seven_peoples_are_seven_distinct_species_including_the_players() -> void:
	var s := _world(31)
	var n := s.civs.size()
	var r := Scenario.apply(s, "seven", "hare")
	check(r.size() == 7 and r[0] == "hare", "seven chosen, the player's first (%d)" % r.size())
	var seen := {}
	for a in r: seen[a] = true
	check(seen.size() == 7, "all different")
	check(s.civs.size() >= n + 5, "they are founded (%d new)" % (s.civs.size() - n))
	check(s.no_dawns and s.dawn_only.size() >= 5, "nobody else will ever wake")
	var civs_eq := true
	for i in range(n, s.civs.size()):
		if int(s.civs[i]["era"]) != 0 or float(s.civs[i]["xp"]) != 0.0: civs_eq = false
	check(civs_eq, "equal start: everyone begins in the primitive age with no progress")

func test_the_players_people_is_the_players_own_lineage() -> void:
	for arch in ["rook", "hare", "ant"]:
		for mode in ["head_start", "seven"]:
			var s := _world(31)
			var n := s.civs.size()
			Scenario.apply(s, mode, arch)
			var pd := Scenario.player_deme(s, arch)
			var found_sp := -1
			for i in range(n, s.civs.size()):
				if s.civs[i]["sp"] == pd["sp"]: found_sp = i
			check(found_sp >= 0, "%s/%s: a people exists for the exact species the player spawns as" % [arch, mode])
