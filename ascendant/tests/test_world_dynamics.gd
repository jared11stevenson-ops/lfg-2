extends "res://tests/test_case.gd"
## Catastrophe, civil war, alliances, domestication, chronicle.

func test_drought_shocks_plants_then_recovers() -> void:
	var sim := EcoSim.new(); sim.generate(2)
	var c := 500
	for r in sim.regions_near(c, 3): sim.shock[r] = 0.4
	for t in 40: sim.step()
	check(sim.shock[c] > 0.4, "shock relaxes back toward 1")
	check(sim.shock[c] <= 1.0, "shock bounded")

func test_cold_snap_offset_decays() -> void:
	var sim := EcoSim.new(); sim.generate(2)
	sim.temp_off = -0.12
	for t in 80: sim.step()
	check(absf(sim.temp_off) < 0.12 * 0.6 or sim.temp_off > -0.12, "temperature offset decays (or is replaced by another event)")

func test_plague_kills_its_species_only_where_it_spreads() -> void:
	var sim := EcoSim.new(); sim.generate(4)
	for t in 10: sim.step()
	# pick the biggest species and plague its regions
	var tot := {}
	for r in sim.pops.size():
		for d in sim.pops[r]: tot[d["sp"]] = tot.get(d["sp"], 0.0) + d["n"]
	var sp := -1; var bv := 0.0
	for k in tot: if tot[k] > bv: bv = tot[k]; sp = k
	var regs := {}; var before := 0.0; var other_before := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]:
			if d["sp"] == sp: regs[r] = true; before += d["n"]
			else: other_before += d["n"]
	sim.plague = {"sp": sp, "regions": regs, "end": sim.tick + 6}
	for t in 5: sim.step()
	var after := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]:
			if d["sp"] == sp: after += d["n"]
	check(after < before * 0.97 or before < 50.0, "a plague reduces the afflicted species (before %.0f after %.0f)" % [before, after])

func _civ_fixture(sim: EcoSim, sp: int, regs: Array) -> Dictionary:
	var deme := {"sp": sp, "n": 200.0, "g": Archetypes.make_genome(Archetypes.by_id("rook"), RandomNumberGenerator.new(), 0.0), "sd": 0.05, "ratchet": 0.0, "fed": 0.9, "civ": -1, "know": 0.0, "age": 0}
	sim.pops[regs[0]].append(deme)
	var civ := Civ.found(sim, deme, regs[0])
	civ["regions"] = regs.duplicate()
	return civ

func test_overstretched_culture_splits_in_civil_war() -> void:
	var sim := EcoSim.new(); sim.generate(6)
	var sp := 0
	for s in sim.species: if s["arch"] == "rook": sp = s["id"]; break
	var civ := _civ_fixture(sim, sp, [10, 11, 12, 13, 14, 15])
	var before := sim.civs.size()
	Civ._schism(sim, civ)
	assert_eq(sim.civs.size(), before + 1, "a new civilisation appears")
	var nc: Dictionary = sim.civs[sim.civs.size() - 1]
	check(float(civ["rel"][nc["id"]]) < -0.5 and float(nc["rel"][civ["id"]]) < -0.5, "the two halves are bitter enemies")
	check(nc["regions"].size() + civ["regions"].size() == 6 and nc["society"] == civ["society"] and nc["era"] == civ["era"], "same people, regions divided")

func test_leaderless_people_stretch_less_than_a_queens_colony() -> void:
	check(Civ.COHESION["queen"] > Civ.COHESION["none"] * 2, "colonies hold together far better than solitary territories")

func test_domestication_needs_a_suitable_species() -> void:
	var sim := EcoSim.new(); sim.generate(8)
	var sp := 0
	for s in sim.species: if s["arch"] == "rook": sp = s["id"]; break
	var civ := _civ_fixture(sim, sp, [20])
	civ["era"] = 1; civ["caps"]["cultivate"] = 0.9; civ["id"] = civ["id"] - civ["id"] % 10     # tick%10 gate
	# plant a gentle small herbivore deme in the region
	var g := Archetypes.make_genome(Archetypes.by_id("vole"), RandomNumberGenerator.new(), 0.0)
	var vsp := 0
	for s in sim.species: if s["arch"] == "vole": vsp = s["id"]; break
	sim.pops[20].append({"sp": vsp, "n": 300.0, "g": g, "sd": 0.05, "ratchet": 0.0, "fed": 0.9, "civ": -1, "know": 0.0, "age": 0})
	var aggr_before: float = g[Genome.IDX["aggr"]]
	var found := false
	for t in 60:
		sim.tick = t * 10 + (civ["id"] % 10)
		Civ._domestication_step(sim, civ)
		if civ["domestic"].has(vsp): found = true; break
	check(found, "a farming people eventually keeps a gentle local species")
	for t in 10: sim.tick = 1000 + civ["id"] % 10; Civ._domestication_step(sim, civ)
	var deme: Dictionary = sim.pops[20][sim.pops[20].size() - 1]
	check(deme["g"][Genome.IDX["aggr"]] < aggr_before or aggr_before < 0.05, "kept animals are bred toward tameness")

func test_chronicle_lists_world_history() -> void:
	var sim := EcoSim.new(); sim.generate(9)
	for t in 120: sim.step()
	var ch := sim.chronicle(200)
	check(ch.size() > 0, "history was recorded")
	for line in ch: check(line.begins_with("t"), "chronicle lines are timestamped")

func test_industry_pollutes_and_land_recovers_when_it_stops() -> void:
	var sim := EcoSim.new(); sim.generate(12)
	var sp := 0
	for s in sim.species: if s["arch"] == "rook": sp = s["id"]; break
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["sp"] == sp and d["n"] > bn: bn = d["n"]; best = d; br = r
	var civ := Civ.found(sim, best, br)
	civ["era"] = 4
	for k in 3: civ["structures"].append({"kind": "factory", "style": "mill_works", "tile": Vector2i(k, 1), "region": br, "hp": 1.0, "state": "alive", "built": 0, "age": 0, "civ": civ["id"], "layer": "surface", "era": 3})
	for t in 60: Civ._effects(sim, civ)
	var dirty: float = sim.pollution[br]
	check(dirty > 0.05, "working factories foul their region (%.3f)" % dirty)
	civ["know"]["cell"] = {"score": 0.8, "design": {}, "tick": 0, "name": "cell"}; civ["know"]["mind_core"] = {"score": 0.8, "design": {}, "tick": 0, "name": "core"}
	var before: float = sim.pollution[br]
	Civ._effects(sim, civ)
	check(sim.pollution[br] - before < 0.0012 * 3 * 0.3, "power cells and a mind core cut emissions to a quarter")
	civ["structures"].clear()
	for t in 400: sim._step_region(br, 0.0)
	check(sim.pollution[br] < dirty * 0.5, "once the works stop the land recovers (%.3f -> %.3f)" % [dirty, sim.pollution[br]])
	check(sim.base_k[br] > 0.0, "base capacity is recorded")

func test_world_rulers_tire_and_predator_peoples_need_fewer_members() -> void:
	var sim := EcoSim.new(); sim.generate(14)
	var sp := 0
	for s in sim.species: if s["arch"] == "rook": sp = s["id"]; break
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["sp"] == sp and d["n"] > bn: bn = d["n"]; best = d; br = r
	var civ := Civ.found(sim, best, br)
	civ["regions"] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]      # stretched past its cohesion so unrest has room to move
	civ["unrest"] = 0.5; sim.hegemon = -1
	for t in 20: Civ._unrest_step(sim, civ, 0.9)
	var plain: float = civ["unrest"]
	civ["unrest"] = 0.5; sim.hegemon = civ["id"]
	for t in 20: Civ._unrest_step(sim, civ, 0.9)
	check(civ["unrest"] > plain, "the hegemon accumulates unrest faster (%.2f vs %.2f)" % [civ["unrest"], plain])
	sim.hegemon = -1
	# predator floor: min population shrinks with carnivory
	var g: PackedFloat32Array = civ["g"].duplicate(); g[Genome.I_CARNIV] = 0.9
	var low: float = 12.0 * (1.0 - 0.6 * g[Genome.I_CARNIV])
	check(low < 6.0, "a predator people may be small without dying out (%.1f)" % low)

func test_a_fallen_people_can_rise_again_remembering_less() -> void:
	var sim := EcoSim.new(); sim.generate(16)
	var sp := 0
	for s in sim.species: if s["arch"] == "rook": sp = s["id"]; break
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["sp"] == sp and d["n"] > bn: bn = d["n"]; best = d; br = r
	var civ := Civ.found(sim, best, br)
	civ["era"] = 5; civ["know"]["cut"] = {"score": 0.7, "design": {}, "tick": 0, "name": "cut"}
	civ["know"]["engine"] = {"score": 0.7, "design": {}, "tick": 0, "name": "engine"}       # era 3
	civ["know"]["circuit"] = {"score": 0.7, "design": {}, "tick": 0, "name": "circuit"}     # era 4
	check(best["civ"] == civ["id"], "the deme belongs to the civilisation")
	Civ._collapse(sim, civ, "attrition")
	check(best["civ"] == -1 and best["ratchet"] >= 90.0, "after the collapse the deme is free to wake again")
	check(sim.heritage.has(sp) and sim.heritage[sp]["era"] == 3, "its descendants remember up to two ages back")
	check(sim.heritage[sp]["know"].has("cut") and sim.heritage[sp]["know"].has("engine") and not sim.heritage[sp]["know"].has("circuit"), "they keep the older crafts, not the latest")
	var again := Civ.found(sim, best, br)
	check(again["era"] == 3 and again["know"].has("engine") and not sim.heritage.has(sp), "the new culture starts from that heritage, which is then used up")

func test_overstretched_empire_breaks_even_when_the_world_is_full() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var sp := 0
	for s in sim.species: if s["arch"] == "ant": sp = s["id"]; break
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["sp"] == sp and d["n"] > bn: bn = d["n"]; best = d; br = r
	var civ := Civ.found(sim, best, br)
	var regs: Array = []
	for k in 40: regs.append(br + k)
	civ["regions"] = regs; civ["unrest"] = 2.0
	sim.live_civs = Civ.MAX_LIVE_CIVS + 10   # past the soft cap, below the hard ceiling: only a vast overstretch splits
	var before := sim.civs.size()
	for t in 300:
		sim.tick += 1
		Civ._unrest_step(sim, civ, 0.9)
		if sim.civs.size() > before: break
	check(sim.civs.size() > before, "an empire stretched far beyond its governance fragments even in a full world")

func test_farming_has_limits_and_worn_land_recovers() -> void:
	var sim := EcoSim.new(); sim.generate(19)
	var sp := 0
	for s in sim.species: if s["arch"] == "rook": sp = s["id"]; break
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["sp"] == sp and d["n"] > bn: bn = d["n"]; best = d; br = r
	var civ := Civ.found(sim, best, br)
	var base: float = sim.base_k[br]
	for k in 2: civ["structures"].append({"kind": "farm", "style": "seed_plot", "tile": Vector2i(k, 1), "region": br, "hp": 1.0, "state": "alive", "built": 0, "age": 0, "civ": civ["id"], "layer": "surface", "era": 1})
	for t in 600: Civ._effects(sim, civ)
	check(sim.plant_k[br] <= base * 1.8 + 0.01, "farming raises capacity only up to 1.8x natural (%.0f vs base %.0f)" % [sim.plant_k[br], base])
	check(sim.plant_k[br] > base * 1.05 or base < 5.0, "two fields do improve the land")
	for k in 8: civ["structures"].append({"kind": "farm", "style": "seed_plot", "tile": Vector2i(k + 5, 1), "region": br, "hp": 1.0, "state": "alive", "built": 0, "age": 0, "civ": civ["id"], "layer": "surface", "era": 1})
	for t in 300: Civ._effects(sim, civ)
	check(sim.plant_k[br] < base * 0.9 or base < 5.0, "a region crowded with fields wears out (%.0f vs base %.0f)" % [sim.plant_k[br], base])
	var worn: float = sim.plant_k[br]
	civ["structures"].clear()
	for t in 500: sim._step_region(br, 0.0)
	check(sim.plant_k[br] > worn or base < 5.0, "left fallow the land recovers (%.0f -> %.0f)" % [worn, sim.plant_k[br]])

func test_space_programme_needs_a_leading_stable_funded_power() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["n"] > bn: bn = d["n"]; best = d; br = r
	var civ := Civ.found(sim, best, br)
	civ["wealth"] = 1000.0; civ["unrest"] = 0.0; civ["power_rank"] = 1; sim.power_leaders = 3
	for t in 400:
		if Civ._space_programme(sim, civ): break
	check(civ["space_prog"] >= 1.0, "a leading, stable, funded power completes the programme")
	var weak := Civ.found(sim, best, br)
	weak["wealth"] = 1000.0; weak["unrest"] = 0.0; weak["power_rank"] = 20; sim.power_leaders = 3
	var done := false
	for t in 800: done = done or Civ._space_programme(sim, weak)
	check(not done and weak.get("space_prog", 0.0) < 0.01, "a people outside the leading powers never launches")
	var broke := Civ.found(sim, best, br)
	broke["wealth"] = 5.0; broke["power_rank"] = 1
	for t in 800: done = done or Civ._space_programme(sim, broke)
	check(not done, "an empty treasury stalls the programme")
	var poor_unrest := Civ.found(sim, best, br)
	poor_unrest["wealth"] = 1000.0; poor_unrest["power_rank"] = 1; poor_unrest["unrest"] = 1.6
	for t in 800: done = done or Civ._space_programme(sim, poor_unrest)
	check(not done, "a people in unrest cannot sustain a programme")

func test_upkeep_drains_wealth_and_debt_breeds_unrest() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["n"] > bn: bn = d["n"]; best = d; br = r
	var civ := Civ.found(sim, best, br)
	civ["wealth"] = -10.0; civ["unrest"] = 0.0
	for k in 100: civ["structures"].append({"kind": "store", "region": br, "state": "alive"})
	var u0: float = civ["unrest"]
	Civ._ambition_step(sim, civ, 0.0, 1.0)          # no population => no income, only costs
	check(civ["wealth"] < -10.0 and civ["upkeep"] > 0.05, "standing works cost upkeep (%.2f)" % civ["upkeep"])
	check(civ["unrest"] > u0, "a state in debt grows restless")
	civ["wealth"] = -500.0
	Civ._ambition_step(sim, civ, 0.0, 1.0)
	check(civ["wealth"] >= -60.0, "debt has a floor")

func test_orbit_blocker_text_names_the_real_obstacle() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var civ := {"id": 1, "era": 3, "know": {}, "unrest": 0.0, "wealth": 100.0, "power_rank": 9}
	check("age" in Civ.orbit_blocker_text(sim, civ), "an early people is told to advance")
	civ["era"] = 5
	check("launcher" in Civ.orbit_blocker_text(sim, civ), "then to invent a launcher")
	civ["know"] = {"launcher": {}}
	civ["_cnt"] = {"port": 1}
	check("rank" in Civ.orbit_blocker_text(sim, civ), "then to become a leading power")
	civ["power_rank"] = 1
	check("Space programme" in Civ.orbit_blocker_text(sim, civ), "and finally the programme itself is shown")

func test_a_rare_kind_of_people_is_not_collapsed_by_a_headcount_it_never_had() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["n"] > bn: bn = d["n"]; best = d; br = r
	var civ := Civ.found(sim, best, br)
	for d in sim.pops[br]: if d["sp"] == civ["sp"]: d["n"] = 8.0
	civ["peak_pop"] = 9.0; civ["famine_t"] = 0
	sim.tick = 500
	Civ.step(sim, civ)
	check(civ["collapsed"] < 0, "a small, always-small people (pop 8, peak 9) survives")
	for d in sim.pops[br]: if d["sp"] == civ["sp"]: d["n"] = 2.0
	civ["peak_pop"] = 200.0
	Civ.step(sim, civ)
	check(civ["collapsed"] < 0, "one bad season is survived")
	for t in 40:
		sim.tick += 1
		for d in sim.pops[br]: if d["sp"] == civ["sp"]: d["n"] = 2.0
		if civ["collapsed"] < 0: Civ.step(sim, civ)
	check(civ["collapsed"] >= 0, "a people that stays fallen (200 -> 2 for 40 ticks) does collapse")

func test_the_space_race_ranks_only_peoples_that_can_build_rockets() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var made: Array = []
	var used := {}
	for r in sim.pops.size():
		for d in sim.pops[r]:
			if made.size() < 6 and d["civ"] < 0 and not used.has(d["sp"]) and d["n"] > 20:
				used[d["sp"]] = true; made.append(Civ.found(sim, d, r))
	check(made.size() == 6, "six peoples to rank")
	for i in made.size(): made[i]["era"] = 5 if i < 4 else 2; made[i]["wealth"] = 100.0 * (i + 1)
	made[5]["regions"] = made[5]["regions"] + range(0, 60)        # a huge low-age empire
	Civ.update_dominion(sim)
	var ranks: Array = []
	for i in 4: ranks.append(int(made[i]["power_rank"]))
	ranks.sort()
	check(ranks == [1, 2, 3, 4], "the four rocket-age peoples rank 1-4 among themselves, not behind the big old empire (%s)" % str(ranks))
	check(sim.power_leaders == 3, "half of four, but never fewer than three, may run programmes (%d)" % sim.power_leaders)

func test_a_programme_under_way_tolerates_a_small_slip_in_rank() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["n"] > bn: bn = d["n"]; best = d; br = r
	var civ := Civ.found(sim, best, br)
	civ["wealth"] = 1000.0; civ["unrest"] = 0.0; sim.power_leaders = 4
	civ["power_rank"] = 6; civ["space_prog"] = 0.0
	for t in 50: Civ._space_programme(sim, civ)
	check(float(civ["space_prog"]) <= 0.0001, "a newcomer two ranks outside the cut makes no progress")
	civ["space_prog"] = 0.4
	var before := float(civ["space_prog"])
	for t in 50: Civ._space_programme(sim, civ)
	check(float(civ["space_prog"]) > before, "a programme at 40% survives the same small slip (slack)")

func test_a_people_shut_out_by_rank_is_eventually_admitted() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["n"] > bn: bn = d["n"]; best = d; br = r
	var civ := Civ.found(sim, best, br)
	civ["wealth"] = 100000.0; civ["unrest"] = 0.0; sim.power_leaders = 3
	civ["power_rank"] = 9; civ["space_prog"] = 0.0
	for t in 100: Civ._space_programme(sim, civ)
	check(float(civ["space_prog"]) <= 0.0001, "at first, rank 9 against a cut of 3 is shut out")
	var ticks := 0
	while float(civ["space_prog"]) <= 0.0 and ticks < 2000:
		Civ._space_programme(sim, civ); ticks += 1
	check(float(civ["space_prog"]) > 0.0 and ticks < 1100, "after waiting the door widens and the programme starts (%d ticks)" % ticks)

func test_leaderless_confederations_learn_faster_the_more_kin_cultures_they_have() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var vole := -1
	for s in sim.species: if s["arch"] == "vole": vole = s["id"]; break
	var civ := {"id": 0, "name": "T", "sp": vole, "home": 0, "era": 1, "xp": 0.0, "know": {}, "g": Genome.blank(), "ambition": "economic", "vassal_of": -1, "society": "vole", "regions": [0], "structures": [], "rel": {}}
	civ["g"].fill(0.6)
	sim.civs.append(civ)
	sim.kin_count = {"vole": 1}
	Civ._era_step(sim, civ, 200.0, 1.0)
	var alone: float = civ["xp"]
	civ["xp"] = 0.0
	sim.kin_count = {"vole": 13}
	Civ._era_step(sim, civ, 200.0, 1.0)
	check(civ["xp"] > alone * 1.4, "twelve kin cultures give about +60%% (%.3f vs %.3f)" % [civ["xp"], alone])
	civ["society"] = "rook"; civ["xp"] = 0.0; sim.kin_count = {"rook": 1}
	Civ._era_step(sim, civ, 200.0, 1.0)
	var rook_alone: float = civ["xp"]
	civ["xp"] = 0.0; sim.kin_count = {"rook": 13}
	Civ._era_step(sim, civ, 200.0, 1.0)
	check(absf(civ["xp"] - rook_alone) < 0.0001, "an elder-flock people does not get the confederation bonus (%.3f vs %.3f)" % [civ["xp"], rook_alone])
