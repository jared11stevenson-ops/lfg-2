extends "res://tests/test_case.gd"
## EXPERIMENTAL oracle: structure of the forecast, not its accuracy (accuracy is measured by tools/oracle_calib.gd).

func _sim_with_peoples() -> EcoSim:
	var sim := EcoSim.new(); sim.generate(18)
	var made := 0
	for r in sim.pops.size():
		for d in sim.pops[r]:
			if d["civ"] < 0 and d["n"] > 30 and made < 3:
				var c := Civ.found(sim, d, r); c["era"] = 2 + made; c["xp"] = Civ.ERA_XP[2 + made]; c["unrest"] = 0.1; c["wealth"] = 50.0; made += 1
	return sim

func test_odds_sum_to_one_and_rank_by_pace() -> void:
	var sim := _sim_with_peoples()
	var live := sim.civs.filter(func(c): return c["collapsed"] < 0 and int(c["era"]) >= 2)
	check(live.size() >= 2, "staged peoples exist")
	for c in live: c["orc"] = {"t": 0, "x": c["xp"], "rate": 0.2}
	live[0]["orc"]["rate"] = 2.0
	var rows := Oracle.forecast(sim)
	var tot := 0.0
	for r in rows: tot += float(r["p"])
	check(absf(tot - 1.0) < 1e-6, "odds sum to 1")
	check(rows[0]["id"] == live[0]["id"], "the fastest people leads")
	check(float(rows[0]["p"]) >= float(rows[rows.size() - 1]["p"]), "sorted best first")

func test_gates_cut_odds_and_levers_say_why() -> void:
	var sim := _sim_with_peoples()
	var live := sim.civs.filter(func(c): return c["collapsed"] < 0 and int(c["era"]) >= 2)
	for c in live: c["orc"] = {"t": 0, "x": c["xp"], "rate": 1.0}; c["power_rank"] = 1
	var before := 0.0
	for r in Oracle.forecast(sim): if r["id"] == live[0]["id"]: before = r["p"]
	live[0]["unrest"] = 2.0; live[0]["wealth"] = 0.0
	var after := 0.0
	for r in Oracle.forecast(sim): if r["id"] == live[0]["id"]: after = r["p"]
	check(after < before, "unrest and an empty treasury lower the odds")
	var ls := Oracle.levers(sim, live[0])
	check(ls.any(func(l): return str(l).contains("Unrest")) and ls.any(func(l): return str(l).contains("treasury")), "levers name unrest and treasury")
	sim.space_first = live[1]["id"]
	check(Oracle.forecast(sim).is_empty(), "no forecast once someone has reached orbit")

func test_sampling_tracks_rate() -> void:
	var sim := _sim_with_peoples()
	var c: Dictionary = sim.civs.filter(func(x): return x["collapsed"] < 0)[0]
	Oracle.sample(sim)
	sim.tick += 60; c["xp"] = float(c["xp"]) + 30.0
	Oracle.sample(sim)
	check(float(c["orc"]["rate"]) > 0.4, "rate follows xp gain")

func test_summary_line_for_the_end_card() -> void:
	check(Oracle.summary([]) == "", "no log, no line")
	var line := Oracle.summary([[500, 0.1], [600, 0.45], [700, 0.3]])
	check(line.contains("30%") and line.contains("tick 700") and line.contains("peak 45%") and line.contains("tick 600"), "last and peak are reported: " + line)

func test_tiny_odds_read_as_under_one_percent() -> void:
	var line := Oracle.summary([[647, 0.00007], [748, 0.00000002]])
	check(line.contains("under 1%") and not line.contains("0%"), "a hopeless race is not shown as a flat 0%: " + line)
