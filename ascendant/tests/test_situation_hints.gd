extends "res://tests/test_case.gd"
func test_every_rule_is_reachable_and_well_formed() -> void:
	var keys := {}
	for r in Hints.SITUATIONS:
		check(not keys.has(r[0]), "%s is unique" % r[0]); keys[r[0]] = true
		check(str(r[1]).length() > 30 and str(r[1]).length() < 130, "%s text length" % r[0])
		check(Hints.rule_holds("nonsense", {}) == false, "unknown rules never fire")
	var cases := {
		"danger": {"danger": 0.9}, "lowhp": {"hp_frac": 0.1}, "hungry": {"fed": 0.05}, "tired": {"stamina": 0.0}, "young": {"adult": false, "seconds": 90.0},
		"old": {"adult": true, "age_frac": 0.9}, "pack_full": {"pack_full": true}, "materials": {"materials": true, "crafted": false}, "heir": {"generation": 2},
		"steer": {"seconds": 300.0, "mated": true}, "journal": {"seconds": 500.0}, "pause": {"seconds": 600.0},
		"oracle": {"has_civ": true, "era": 2}, "norms": {"has_civ": true, "norms": 3}, "tongue": {"has_civ": true, "foreign_contact": true},
		"planet": {"has_civ": true, "planet_stress": 0.5}, "unrest": {"has_civ": true, "unrest": 1.4}, "poor": {"has_civ": true, "era": 3, "wealth": 2.0}, "fx": {"fx_tip": true, "seconds": 200.0}}
	for r in Hints.SITUATIONS: check(cases.has(r[2]) and Hints.rule_holds(r[2], cases[r[2]]), "%s fires in its situation" % r[2])
	check(not Hints.rule_holds("oracle", {"has_civ": false, "era": 5}), "people hints need a people")
	check(not Hints.rule_holds("planet", {"has_civ": true, "planet_stress": 0.5, "accord": true}), "no accord advice once signed")
	check(not Hints.rule_holds("fx", {"fx_tip": true, "seconds": 60.0}), "the Full effects tip waits two and a half minutes")
	check(not Hints.rule_holds("fx", {"fx_tip": false, "seconds": 300.0}), "no tip once full effects are on (or on a desktop, or after two showings)")
	check(Hints.situation({"fx_tip": true, "seconds": 300.0}, {})[0] == "sit_fx", "with nothing more urgent, the tip is the one shown")
	check(Hints.situation({"fx_tip": true, "seconds": 300.0, "danger": 0.9}, {})[0] == "sit_danger", "danger still comes first")

func test_priority_and_once_only() -> void:
	var s := {"danger": 0.9, "hp_frac": 0.1, "fed": 0.05}
	var done := {}
	var a := Hints.situation(s, done)
	check(a[0] == "sit_danger", "danger comes first")
	done[a[0]] = 1
	var b := Hints.situation(s, done)
	check(b[0] == "sit_lowhp", "then low health")
	done[b[0]] = 1
	check(Hints.situation(s, done)[0] == "sit_hungry", "then hunger")
	check(Hints.situation({}, {}).is_empty(), "a calm, ordinary moment gives no hint")

func test_no_teaching_hint_tells_a_phone_to_press_a_key() -> void:
	Touch.active = true
	var all: Array = []
	for r in Hints.SITUATIONS: all.append([r[0], str(r[1])])
	var sp := Hints.speed({}, {}, 9999.0)
	check(not sp.is_empty(), "the speed hint exists")
	if not sp.is_empty(): all.append(["speed", str(sp[1])])
	for a in Archetypes.LIST:
		for k in 8:
			var h := Hints.species(str(a["id"]), {}, 1000.0 * float(k + 1))
			if not h.is_empty(): all.append(["species:" + str(a["id"]), str(h[1])])
	var re := RegEx.new()
	re.compile("(\\b[Pp]ress [A-Z\\[\\]]|\\([A-Z]\\)|\\b[A-Z] (opens|shows|lists|swaps|signs|studies|then|to)\\b|\\bEnter\\b|\\bEsc\\b|\\bF[0-9]+\\b|[Cc]lick|\\bkey\\b|\\bWASD\\b|\\bmouse\\b|\\[ \\]| \\] )")
	check(re.search("J opens your journal") != null and re.search("press ] to speed up") != null and re.search("find a mate (R)") != null, "the scan does catch keyboard wording")
	var bad := 0
	for e in all:
		var t := Touch.say(str(e[1]))
		if re.search(t) != null:
			bad += 1; check(false, "%s still says a key on a phone: %s" % [e[0], t.replace("\n", " / ")])
	check(bad == 0 and all.size() > 100, "%d hint texts scanned, none asks a phone for a keyboard key" % all.size())
	check(Touch.say("press ] to speed up time\n[ slows it again").contains("tap +"), "the speed hint names the + button")
	Touch.active = false

