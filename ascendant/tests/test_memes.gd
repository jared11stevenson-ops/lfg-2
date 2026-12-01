extends "res://tests/test_case.gd"
## EXPERIMENTAL memetics: invariants of cultural replicators.

func _civ(sim: EcoSim) -> Dictionary:
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["n"] > bn: bn = d["n"]; best = d; br = r
	return Civ.found(sim, best, br)

func test_meme_feeds_bonus_and_rivals_exclude() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var c := _civ(sim)
	c["memes"] = []
	var base := Society.bonus(c, "research")
	c["memes"] = ["inquiry"]
	check(Society.bonus(c, "research") > base, "Open Inquiry raises research")
	c["memes"] = ["ancestor"]
	for i in 300: Memes._add(sim, c, "inquiry", "test")
	var m: Array = c["memes"]
	check(not (m.has("ancestor") and m.has("inquiry")), "rival norms never coexist")
	check(m.size() <= Memes.MAX_HELD, "cap held")

func test_spread_and_cap_over_a_run() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var a := _civ(sim)
	var b: Dictionary = a.duplicate(true); b["id"] = 999; b["name"] = "Others"
	a["memes"] = ["guest_right", "calendar"]; b["memes"] = []
	for i in 600: Memes.exchange(sim, a, b, 0.9)
	check(b["memes"].size() > 0, "a norm spreads between friendly neighbours")
	for i in 600: Memes._add(sim, a, Memes.POOL[i % Memes.POOL.size()]["id"], "t")
	check(a["memes"].size() <= Memes.MAX_HELD, "never above the cap")
	b["memes"] = []
	for i in 600: Memes.exchange(sim, a, b, -1.0)
	check(b["memes"].is_empty(), "hostile peoples do not copy each other")

func test_conquest_schism_exchange_and_save() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var a := _civ(sim)
	var b: Dictionary = a.duplicate(true); b["id"] = 998; b["name"] = "Rivals"
	a["memes"] = ["calendar"]; b["memes"] = ["guest_right", "apprentice", "scout_cult"]
	for i in 200: Memes.absorb(sim, a, b)
	check(a["memes"].has("guest_right") or a["memes"].has("apprentice") or a["memes"].has("scout_cult"), "victor adopts a conquered norm")
	var sp: Dictionary = a.duplicate(true); sp["memes"] = ["calendar", "tithe"]
	Memes.drift(sim, sp)
	check(sp["memes"].size() >= 1 and sp["memes"].size() <= Memes.MAX_HELD, "schism drift keeps a sane set")
	a["memes"] = ["calendar"]; b["memes"] = ["guest_right"]; b["bp"] = a["bp"]
	var ok := false
	for i in 60:
		a["memes"] = ["calendar"]
		if Memes.exchange_action(sim, a, b, 1.5)["ok"]: ok = true; break
	check(ok, "a friendly exchange eventually succeeds")
	check(a["memes"].has("guest_right"), "the exchange moved a norm")
	b["memes"] = []
	check(not Memes.exchange_action(sim, a, b, 1.5)["ok"], "nothing to take means failure")
	a["memes"] = ["ledger", "duel"]
	var path := "user://meme_test.ckpt"
	sim.civs[a["id"]] = a
	check(sim.save_checkpoint(path), "checkpoint saved")
	var s2 := EcoSim.new(); s2.generate(3)
	check(s2.load_checkpoint(path), "checkpoint loaded")
	check(s2.civs[a["id"]]["memes"] == ["ledger", "duel"], "memes survive a save round trip")

func test_provenance_is_recorded_and_gains_are_trimmed() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var c := _civ(sim)
	c["memes"] = []; c["meme_src"] = {}
	check(Memes._add(sim, c, "guest_right", "cultural exchange with Test"), "added")
	check(Memes.why(c, "guest_right").contains("cultural exchange with Test"), "the cause is kept")
	check(Memes.why(c, "duel") == "origin unknown", "unknown origin says so")
	c["memes"] = ["inquiry"]
	check(is_equal_approx(Memes.bonus(c, "research"), 0.16 * Memes.GAIN_SCALE), "gains trimmed")
	check(is_equal_approx(Memes.bonus(c, "def"), -0.05), "costs kept")
