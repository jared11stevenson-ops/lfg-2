extends "res://tests/test_case.gd"
## Ascent mode: mutation cards (core/mutations.gd), XP curve, wave / event clock (core/ascent_rules.gd).

func _ph(over: Dictionary = {}) -> Dictionary:
	var ph := {"carniv": 0.5, "armor": 0.1, "speed": 120.0, "toxin": 0.0, "quills": 0.0, "hear": 0.3, "secrete": 0.0, "digs": false, "wing": 0.0, "smell": 100.0}
	for k in over: ph[k] = over[k]
	return ph

func test_offer_three_distinct_cards() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 3
	var tr := Mutations.traits_of(_ph())
	for i in 50:
		var cards := Mutations.offer(tr, {}, {}, rng)
		assert_eq(cards.size(), 3, "three cards")
		var ids := {}
		for c in cards: ids[c["id"]] = true
		assert_eq(ids.size(), 3, "no repeated card in one offer")

func test_body_weights_cards() -> void:
	# a spider-like body (silk, venom) is offered silk far more often than a body without glands
	var spider := Mutations.traits_of(_ph({"secrete": 1.0, "toxin": 0.6}))
	var hare := Mutations.traits_of(_ph({"secrete": 0.0, "toxin": 0.0}))
	var rng := RandomNumberGenerator.new(); rng.seed = 11
	var ns := 0; var nh := 0
	for i in 400:
		for c in Mutations.offer(spider, {}, {}, rng): if c["id"] == "silk": ns += 1
		for c in Mutations.offer(hare, {}, {}, rng): if c["id"] == "silk": nh += 1
	check(ns > nh * 3, "silk offered to the spider %d vs the hare %d" % [ns, nh])
	check(Mutations.weight("burrow", Mutations.traits_of(_ph({"digs": true}))) > Mutations.weight("burrow", hare) * 3.0, "diggers are offered Burrow Burst")

func test_maxed_never_offered_and_stacking() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var owned := {"fangs": Mutations.MAX_STACK}
	for i in 200:
		for c in Mutations.offer(Mutations.traits_of(_ph({"carniv": 1.0})), owned, {}, rng): check(c["id"] != "fangs", "a maxed mutation is not offered")
	var o2 := {}; var ev := {}
	Mutations.take({"id": "venom", "kind": "mut"}, o2, ev)
	Mutations.take({"id": "venom", "kind": "mut"}, o2, ev)
	assert_eq(int(o2["venom"]), 2, "cards stack")

func test_evolution_unlocks_and_is_offered_first() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 2
	assert_eq(Mutations.ready_evolutions({"venom": 1, "thorns": 1}, {}).size(), 0, "two single stacks are not enough")
	var r := Mutations.ready_evolutions({"venom": 2, "thorns": 1}, {})
	check(r.has("bramble"), "venom + thorns with 3 stacks -> Toxic Bramble")
	var cards := Mutations.offer(Mutations.traits_of(_ph()), {"venom": 2, "thorns": 1}, {}, rng)
	assert_eq(str(cards[0]["kind"]), "evo", "the evolution is the first card")
	assert_eq(cards.size(), 3, "still three cards")
	var ev := {}
	Mutations.take(cards[0], {}, ev)
	check(ev.has("bramble"), "taking it records the evolution")
	assert_eq(Mutations.ready_evolutions({"venom": 2, "thorns": 1}, ev).size(), 0, "never offered twice")
	for e in Mutations.EVOLUTIONS:
		check(Mutations.CATALOG.has(Mutations.EVOLUTIONS[e]["a"]) and Mutations.CATALOG.has(Mutations.EVOLUTIONS[e]["b"]), "evolution parents exist: " + e)

func test_xp_curve() -> void:
	assert_eq(Mutations.xp_to_next(1), 18, "first card at ~0:40 (bot: ~0.5 kills/s early, plus forage and survival XP)")
	var prev := 0
	var total := 0
	for l in range(1, 30):
		var n := Mutations.xp_to_next(l)
		check(n > prev, "the curve rises at level %d" % l)
		prev = n; total += n
	check(total < 5000, "level 30 within 5000 xp (%d xp)" % total)

func test_wave_clock_escalates() -> void:
	check(AscentRules.spawn_every(0.0) > AscentRules.spawn_every(300.0), "spawns speed up")
	check(AscentRules.spawn_every(600.0) >= 0.45, "spawn floor")
	check(AscentRules.max_alive(0.0) < AscentRules.max_alive(400.0), "more foes later")
	check(AscentRules.max_alive(10000.0) <= 24, "foe cap holds (frame cost)")
	check(AscentRules.foe_hp(0.0) < 1.0, "an opening foe dies to one bite")
	check(AscentRules.foe_hp(540.0) > 5.0, "late foes need mutations")
	check(AscentRules.foe_bite(600.0) <= 0.1, "foe bite capped")

func test_events_and_shocks() -> void:
	var kinds := {}
	for e in AscentRules.EVENTS: kinds[e["kind"]] = int(kinds.get(e["kind"], 0)) + 1
	assert_eq(int(kinds.get("boss", 0)), 2, "two apex bosses")
	check(int(kinds.get("shock", 0)) >= 3, "weather shocks")
	assert_eq(AscentRules.shock_at(10.0), "", "no shock at the start")
	assert_eq(AscentRules.shock_at(160.0), "frost", "frost at 160 s")
	assert_eq(AscentRules.shock_at(150.0 + AscentRules.SHOCK_LEN + 1.0), "", "shocks end")
	var ev := AscentRules.events_between(290.0, 301.0)
	assert_eq(ev.size(), 1, "one event in that window"); assert_eq(str(ev[0]["kind"]), "boss", "the first apex at 300 s")
	var seen := 0
	var t := 0.0
	while t < AscentRules.RUN_LEN:
		seen += AscentRules.events_between(t, t + 1.0 / 30.0).size(); t += 1.0 / 30.0
	assert_eq(seen, AscentRules.EVENTS.size(), "frame-by-frame stepping fires every event exactly once")
	for s in AscentRules.SHOCKS: check(AscentRules.SHOCKS[s].has("tint") and AscentRules.SHOCKS[s].has("forage"), "shock fields: " + s)

func test_score_and_marks() -> void:
	var lose := AscentRules.score(200.0, 40, 8, 0, 0, false)
	var win := AscentRules.score(600.0, 300, 22, 2, 2, true)
	check(win > lose * 3, "a triumph is worth far more")
	check(AscentRules.marks_for(lose) >= 1 and AscentRules.marks_for(win) > AscentRules.marks_for(lose), "marks grow with score")

func test_life_mode_clock() -> void:
	var a := Ascent.new()
	assert_eq(a.run_len(), AscentRules.RUN_LEN, "stand-alone run: 10 minutes")
	a.life_mode = true
	check(a.run_len() <= 300.0, "a life in the normal game ends by 5 minutes")
	check(a.story_next >= 20.0 and a.story_next <= 45.0, "first storyteller threat within the first minute")
	a.free()

## Every mutation card has its own drawn icon (AscentHud.draw_icon), not the fallback disc; the evolution star too. Checked against the source because drawing needs a live canvas
## (tools/icon_sheet.gd renders the sheet to look at).
func test_every_mutation_has_an_icon() -> void:
	var src := FileAccess.get_file_as_string("res://ui/ascent_hud.gd")
	var a := src.find("static func draw_icon"); var b := src.find("func _draw_cards")
	check(a >= 0 and b > a, "the icon function is in the HUD")
	var body := src.substr(a, b - a)
	for id in Mutations.CATALOG:
		check(body.contains("\"%s\":" % id), "mutation '%s' has an icon arm" % id)
	check(body.contains("\"evo\":"), "the evolution card has an icon arm")
