extends "res://tests/test_case.gd"
## The council (overhaul prototype): card selection, the preview telling the truth, consequences landing, the doctrine flow kept.

var _sim: EcoSim

func _world() -> EcoSim:
	if _sim == null:
		_sim = EcoSim.new(); _sim.generate(18)
	return _sim

## A rich, troubled people with a neighbour, an ally and a fallen people nearby: every card type can be dealt.
func _setup(sim: EcoSim) -> Array:
	var demes: Array = []
	for r in sim.pops.size():
		for d in sim.pops[r]: if d["n"] > 5.0: demes.append([d, r])
	demes.sort_custom(func(a, b): return a[0]["n"] > b[0]["n"])
	var a: Dictionary = Civ.found(sim, demes[0][0], demes[0][1])
	var b: Dictionary = {}
	for e in demes:
		if int(e[0]["sp"]) != int(a["sp"]):
			b = Civ.found(sim, e[0], e[1]); break
	sim.player_sp = int(a["sp"]); sim.planet_flags["council"] = true
	a["wealth"] = 120.0; a["unrest"] = 0.6; a["famine_t"] = 3; a["era"] = 4; a["xp"] = Civ.ERA_XP[4] + 10.0
	a["rel"][b["id"]] = -0.5; b["rel"][a["id"]] = -0.5; b["pop"] = a["pop"] * 2.0 + 10.0
	a["wonder_goal"] = "great_granary"; b["wonder_goal"] = "great_granary"; b["wp"] = 30.0; a["wp"] = 10.0
	a["allies"] = [b["id"]]; a["leader_born"] = sim.tick
	while (a["regions"] as Array).size() < 6: (a["regions"] as Array).append((a["regions"][0] + (a["regions"] as Array).size()) % (EcoSim.RW * EcoSim.RH))
	sim.plague = {"sp": a["sp"], "regions": {}, "end": sim.tick + 50}
	return [a, b]

func _pop(sim: EcoSim, civ: Dictionary) -> float:
	var t := 0.0
	for r in civ["regions"]:
		for d in sim.pops[r]: if int(d["sp"]) == int(civ["sp"]): t += float(d["n"])
	return t

func test_at_least_15_card_types_build_from_live_state_with_2_or_3_choices() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var ab := _setup(sim); var a: Dictionary = ab[0]
	var built := 0
	for tp in Council.TYPES:
		if tp == "reckoning": Council.state(a)["arg_reckoning"] = ab[1]["id"]
		if tp == "age_turn": a["offer"] = Doctrine.offers(sim, a, 4)
		var c := Council.build(sim, a, tp)
		if c.is_empty(): continue
		built += 1
		var n: int = (c["choices"] as Array).size()
		check(n >= 2 and n <= 3, "%s has 2-3 choices (%d)" % [tp, n])
		check(int(c["ride"]) >= 0 and int(c["ride"]) < n, "%s rides to a real choice" % tp)
		check(str(c["text"]).length() > 30, "%s has a situation written out" % tp)
	check(built >= 15, "at least 15 card types build (%d)" % built)

func test_body_and_senses_change_the_cards() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var a: Dictionary = _setup(sim)[0]
	var seen := {}
	for body in [["flier", Genome.BP.AVIAN, 0.0, 0.0], ["burrower", Genome.BP.QUAD, 1.0, 0.0], ["swimmer", Genome.BP.FISH, 0.0, 1.0]]:
		a["bp"] = body[1]; a["g"][Genome.I_BURROW] = body[2]; a["g"][Genome.I_AQUA] = body[3]
		check(Council.lens(sim, a)["body"] == body[0], "lens reads the body as %s" % body[0])
		var c := Council.build(sim, a, "drought")
		seen[str(c["choices"][1]["label"]) + str(c["text"]).substr(0, 30)] = true
	check(seen.size() == 3, "a flier, a digger and a swimmer hear three different drought councils")
	a["bp"] = Genome.BP.QUAD; a["g"][Genome.I_BURROW] = 0.0
	var labels := {}
	for ch in [[Genome.I_HEARING, Genome.BP.BAT], [Genome.I_SMELL, Genome.BP.INSECT]]:
		for gi in [Genome.I_HEARING, Genome.I_SMELL, Genome.I_VIBE, Genome.I_GLOW, Genome.I_VISION]: a["g"][gi] = 0.05
		a["g"][ch[0]] = 1.0; a["bp"] = ch[1]
		var u := Council.build(sim, a, "ultimatum")
		labels[str(u["choices"][2]["label"])] = Council.lens(sim, a)["sense"]
	check(labels.size() == 2, "an echo-speaking and a scent-speaking people get different third choices against an ultimatum: %s" % str(labels))

func test_selection_cooldown_and_no_stale_repeat() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var a: Dictionary = _setup(sim)[0]
	var el: Array = Council.eligible(sim, a).map(func(e): return e[0])
	for tp in ["drought", "plague", "ultimatum", "heretics", "wonder_race", "space_race", "succession", "ally_call"]: check(el.has(tp), "%s is eligible from the state" % tp)
	a["offer"] = Doctrine.offers(sim, a, 4)
	var c := Council.deal(sim, a)
	check(c["type"] == "age_turn", "an age turning outranks every other card")
	a["offer"] = []
	var types := []
	var at := {}
	for i in 12:
		sim.tick += Council.GAP
		var d := Council.deal(sim, a)
		if d.is_empty(): continue
		check(types.is_empty() or types[types.size() - 1] != d["type"], "never the same card twice running")
		check(not at.has(d["type"]) or sim.tick - int(at[d["type"]]) >= int(Council.COOLDOWN[d["type"]]), "%s is not dealt again within its cooldown" % d["type"])
		types.append(d["type"]); at[d["type"]] = sim.tick
	check(types.size() >= 5, "the deck deals variety (%s)" % str(types))
	var st := Council.state(a)
	var t0 := sim.tick
	st["next_ok"] = sim.tick + 5
	check(Council.deal(sim, a).is_empty() or sim.tick >= t0 + 5, "no card inside the gap")

func test_preview_equals_applied_effect() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var ab := _setup(sim); var a: Dictionary = ab[0]; var b: Dictionary = ab[1]
	var n := 0
	for tp in Council.TYPES:
		if tp == "age_turn": continue
		Council.state(a)["arg_reckoning"] = b["id"]
		for i in 3:
			a["wealth"] = 120.0 if i != 1 else 3.0          # one pass with an empty purse: costs are clamped in the preview too
			a["unrest"] = 0.6; b["collapsed"] = -1
			var c := Council.build(sim, a, tp)
			if c.is_empty() or i >= (c["choices"] as Array).size(): continue
			var ch: Dictionary = c["choices"][i]
			var pv := Council.preview(sim, a, ch)
			var w0: float = a["wealth"]; var u0: float = a["unrest"]; var x0: float = a["xp"]; var p0 := _pop(sim, a); var r0 := Diplomacy.relation(a, b); var wp0: float = float(a.get("wp", 0.0)); var bw0: float = float(b.get("wp", 0.0)); var s0: float = float(a.get("space_prog", 0.0))
			Council.state(a)["cur"] = c
			var ap := Council.choose(sim, a, i)
			check(str(pv) == str(ap), "%s/%d: preview %s == applied %s" % [tp, i, str(pv), str(ap)])
			assert_near(float(a["wealth"]) - w0, float(pv.get("wealth", 0.0)), 0.001, "%s/%d wealth" % [tp, i])
			assert_near(float(a["unrest"]) - u0, float(pv.get("unrest", 0.0)), 0.001, "%s/%d unrest" % [tp, i])
			assert_near(float(a["xp"]) - x0, float(pv.get("xp", 0.0)), 0.001, "%s/%d xp" % [tp, i])
			assert_near(_pop(sim, a) - p0, float(pv.get("pop", 0.0)), 0.01, "%s/%d folk" % [tp, i])
			assert_near(Diplomacy.relation(a, b) - r0, float((pv.get("rel", {}) as Dictionary).get(int(b["id"]), 0.0)), 0.001, "%s/%d relation" % [tp, i])
			assert_near(float(a.get("wp", 0.0)) - wp0, float(pv.get("wp", 0.0)), 0.001, "%s/%d wonder" % [tp, i])
			assert_near(float(b.get("wp", 0.0)) - bw0, float((pv.get("rival_wp", {}) as Dictionary).get(int(b["id"]), 0.0)), 0.001, "%s/%d rival wonder" % [tp, i])
			assert_near(float(a.get("space_prog", 0.0)) - s0, float(pv.get("space", 0.0)), 0.001, "%s/%d sky" % [tp, i])
			check(float(a["wealth"]) >= -0.001, "%s/%d never drives the treasury below zero" % [tp, i])
			n += 1
	check(n >= 35, "checked many choices (%d)" % n)

func test_consequences_land_later_and_follow_up_cards_come() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var ab := _setup(sim); var a: Dictionary = ab[0]
	var c := Council.build(sim, a, "bounty")
	Council.state(a)["cur"] = c
	var w0: float = a["wealth"]
	Council.choose(sim, a, 1)          # store it: +18 wealth in 30 ticks
	check(absf(float(a["wealth"]) - w0) < 0.001, "storing costs nothing now")
	check((Council.state(a)["pending"] as Array).size() == 1, "one consequence waits")
	sim.tick += 29; Council._run_pending(sim, a, Council.state(a))
	check(absf(float(a["wealth"]) - w0) < 0.001, "not before its time")
	sim.tick += 1; Council._run_pending(sim, a, Council.state(a))
	assert_near(float(a["wealth"]) - w0, 18.0, 0.001, "the stored plenty arrives")
	check(str(Council.chronicle(a, 1)[0]["text"]).begins_with("Consequence"), "the chronicle records the consequence")
	# defying an ultimatum deals the reckoning later
	Council.state(a)["cur"] = Council.build(sim, a, "ultimatum")
	Council.choose(sim, a, 1)
	a["offer"] = []
	sim.tick += 24
	check(not Council.eligible(sim, a).map(func(e): return e[0]).has("reckoning"), "the reckoning is not due yet")
	sim.tick += 1
	var d := Council.deal(sim, a)
	check(d.get("type", "") == "reckoning", "the defied rival comes back as a follow-up card (got %s)" % str(d.get("type", "")))
	check(str(d.get("text", "")).contains(str(ab[1]["name"])), "the reckoning names the rival")

func test_doctrine_flow_kept_and_ride() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var a: Dictionary = _setup(sim)[0]
	a["offer"] = Doctrine.offers(sim, a, 4); a["offer_t"] = sim.tick
	var off: Array = a["offer"].duplicate()
	Council.step(sim)
	var c: Dictionary = Council.state(a)["cur"]
	check(c.get("type", "") == "age_turn", "a new age deals the age card")
	Council.choose(sim, a, 1)
	check((a["doctrines"] as Array).has(off[1]) and (a["offer"] as Array).is_empty(), "choosing on the card adopts the doctrine through Doctrine.adopt")
	# chosen elsewhere (keys 1-3 / people panel): the card is dropped, not double-applied
	a["offer"] = Doctrine.offers(sim, a, 4); a["offer_t"] = sim.tick
	Council.state(a)["cur"] = {}
	Council.step(sim)
	var held_n: int = (a["doctrines"] as Array).size()
	Doctrine.adopt(sim, a, a["offer"][0])
	Council.step(sim)
	check(Council.state(a)["cur"].get("type", "") != "age_turn", "the age card goes when the doctrine was chosen another way")
	check((a["doctrines"] as Array).size() == mini(held_n + 1, Doctrine.MAX_HELD), "exactly one doctrine adopted")
	# let it ride
	Council.state(a)["cur"] = Council.build(sim, a, "heretics")
	var u0: float = a["unrest"]
	sim.tick += Council.RIDE_TICKS
	Council.step(sim)
	check(Council.state(a)["cur"].is_empty() or int(Council.state(a)["cur"]["tick"]) == sim.tick, "the unanswered card resolved itself")
	check(float(a["unrest"]) < u0, "riding the heresy took the gentle road (unrest fell)")
	check(str(Council.chronicle(a, 3)).contains("let it ride"), "the chronicle says the council let it ride")

func test_off_by_default() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var a: Dictionary = _setup(sim)[0]
	sim.planet_flags.erase("council")
	Council.step(sim)
	check(not a.has("council") or Council.state(a)["cur"].is_empty(), "no council runs unless the play scene turns it on")

func test_between_lives_entry_points_and_next_life_modifiers() -> void:
	var sim := EcoSim.new(); sim.generate(18)
	var ab := _setup(sim); var a: Dictionary = ab[0]
	var c := Council.deal_between_lives(sim)
	check(not c.is_empty(), "a death deals a card between lives")
	var pv := Council.preview(sim, a, c["choices"][0])
	var ap := Council.apply(sim, c, 0)
	check(str(pv) == str(ap), "Council.apply applies exactly the preview")
	check(Council.state(a)["cur"].is_empty(), "the card is gone after apply")
	var with_life := {}
	Council.state(a)["arg_reckoning"] = ab[1]["id"]
	for tp in Council.TYPES:
		var b := Council.build(sim, a, tp)
		for ch in b.get("choices", []):
			if (ch["fx"] as Dictionary).has("life"): with_life[tp] = true
	check(with_life.size() >= 6, "at least 6 card types change the next life (%s)" % str(with_life.keys()))
	Council.consume_life_modifiers(sim)
	var u := Council.build(sim, a, "ultimatum")
	var r := Council.apply(sim, u, 1)          # defy
	check(float(Council.life_modifiers(sim).get("raiders", 0.0)) == 2.0, "defying the ultimatum sends 2 raiders at the next life")
	check(str(Council.chips(sim, r)).contains("raiders"), "the chips say so")
	var b2 := Council.build(sim, a, "bounty")
	Council.apply(sim, b2, 0)          # feast
	var lm := Council.consume_life_modifiers(sim)
	assert_near(float(lm.get("food", 0.0)), 0.25, 0.001, "the feast makes the next life's food richer")
	check(Council.life_modifiers(sim).is_empty(), "consumed: felt by exactly one life")
	var ride := Council.apply(sim, Council.build(sim, a, "heretics"), -1)
	check(not ride.is_empty() and str(Council.chronicle(a, 1)).contains("let it ride"), "i = -1 lets it ride")
