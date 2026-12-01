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
