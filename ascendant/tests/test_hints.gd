extends "res://tests/test_case.gd"
## People-layer teaching hints.

func _civ(sim: EcoSim) -> Dictionary:
	var best: Dictionary = {}; var br := -1; var bn := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["n"] > bn: bn = d["n"]; best = d; br = r
	return Civ.found(sim, best, br)

func test_people_hints_come_in_priority_order_and_only_once() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var civ := _civ(sim)
	var sp: int = civ["sp"]
	var done := {}; var acted := {}
	var h := Hints.people(sim, sp, acted, done)
	check(h.size() == 2 and h[0] == "people", "first: learn the P panel")
	done["people"] = 1
	check(Hints.people(sim, sp, acted, done).is_empty(), "then nothing until something happens")
	civ["wonder_goal"] = "great_granary"
	done["diplomacy"] = 1
	h = Hints.people(sim, sp, acted, done)
	check(h.size() == 2 and h[0] == "wonder_goal" and "Granary" in h[1], "a wonder goal is explained")
	done["wonder_goal"] = 1
	civ["offer"] = ["scholar_courts", "war_levy", "iron_creed"]; civ["offer_t"] = 40
	h = Hints.people(sim, sp, acted, done)
	check(h[0] == "doctrine_40" and "press 1, 2 or 3" in h[1] and "Scholar Courts" in h[1] and "\n" in h[1], "a doctrine offer outranks everything and names the choices")
	done["doctrine_40"] = 1
	check(Hints.people(sim, sp, acted, done).is_empty(), "not repeated")
	civ["offer_t"] = 400
	check(Hints.people(sim, sp, acted, done)[0] == "doctrine_400", "but a NEW offer is announced again")
	civ["offer"] = []; civ["era"] = 5
	check(Hints.people(sim, sp, acted, done)[0] == "orbit_goal", "at the orbital age the sky goal is explained")
	check(Hints.people(sim, 9999, acted, done).is_empty(), "a species with no people gets no people hints")

func test_speed_hint_appears_late_and_once() -> void:
	check(Hints.speed({}, {}, 30.0).is_empty(), "not at the start")
	check(Hints.speed({}, {}, 120.0)[0] == "speed", "after a while the speed keys are offered")
	check(Hints.speed({"speed": true}, {}, 120.0).is_empty(), "never to a player who already used them")
	check(Hints.speed({}, {"speed": 1}, 400.0).is_empty(), "and only once")

func test_speed_levels_scale_the_season_and_the_simulation_budget() -> void:
	var ps := PlayScene.new()
	ps.speed_idx = 0
	check(ps.sim_slice_usec() == PlayScene.SIM_SLICE_USEC, "1x uses the base budget")
	ps.speed_idx = 3
	check(ps.sim_slice_usec() == PlayScene.SIM_SLICE_USEC * 8, "8x gets eight times the budget")
	ps.speed_idx = 5
	check(ps.sim_slice_usec() == PlayScene.SIM_SLICE_USEC * 14, "32x gets fourteen times the budget")
	ps.speed_idx = 6
	check(ps.sim_slice_usec() == PlayScene.SIM_SLICE_USEC * 20 and PlayScene.SIM_SLICE_USEC * 20 <= 50000, "64x takes most of each frame but stays bounded (50 ms)")
	ps.free()

func test_a_doctrine_offer_slows_fast_time_once() -> void:
	var ps := PlayScene.new()
	ps.speed_idx = 6
	var mine := {"offer": ["scholar_courts", "war_levy", "iron_creed"], "offer_t": 50}
	check(ps.auto_slow_for_offer(mine) and ps.speed_idx == 2, "64x drops to 4x for the choice")
	ps.speed_idx = 5
	check(not ps.auto_slow_for_offer(mine) and ps.speed_idx == 5, "the same offer never slows time again")
	mine["offer_t"] = 400
	check(ps.auto_slow_for_offer(mine) and ps.speed_idx == 2, "but a new offer does")
	ps.speed_idx = 1
	mine["offer_t"] = 900
	check(not ps.auto_slow_for_offer(mine) and ps.speed_idx == 1, "slow time is left alone")
	check(not ps.auto_slow_for_offer({}), "no offer, no change")
	ps.free()

func test_speed_returns_after_the_choice() -> void:
	var ps := PlayScene.new()
	ps.speed_idx = 6
	var mine := {"offer": ["scholar_courts"], "offer_t": 10}
	ps.auto_slow_for_offer(mine)
	check(not ps.restore_speed_after_offer(mine) and ps.speed_idx == 2, "stays slow while the choice is pending")
	mine["offer"] = []
	check(ps.restore_speed_after_offer(mine) and ps.speed_idx == 6, "back to 64x once chosen")
	check(not ps.restore_speed_after_offer(mine), "only once")
	ps.free()

func test_every_sound_cue_has_a_caption_and_the_palettes_differ() -> void:
	for k in ["era", "offer", "wonder", "orbit", "deal", "refused", "defeat", "danger"]:
		check(Hints.caption(k).length() > 8 and Hints.caption(k).begins_with("["), "%s has a bracketed caption" % k)
	check(Hints.caption("nonsense") == "", "unknown cues have none")
	Settings.colorblind = false
	var g0 := Settings.good(); var b0 := Settings.bad()
	Settings.colorblind = true
	var g1 := Settings.good(); var b1 := Settings.bad()
	Settings.colorblind = false
	check(g0 != g1 and b0 != b1, "the colour-blind palette is different")
	check(g1.b > g1.r and b1.r > b1.b, "colour-blind good is blue-ish and bad is orange-ish (separable by hue and brightness)")
