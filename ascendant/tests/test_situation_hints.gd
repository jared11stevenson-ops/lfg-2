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
		var shown := {}          # run 45: remember what was shown, or only the first tip of each kind is ever scanned (the second and third were not)
		for k in 8:
			var h := Hints.species(str(a["id"]), shown, 1000.0 * float(k + 1))
			if not h.is_empty(): all.append(["species:" + str(a["id"]), str(h[1])]); shown[h[0]] = 1
	var re := RegEx.new()
	re.compile("(\\b[Pp]ress [A-Z\\[\\]]|\\([A-Z]\\)|\\b[A-Z] (opens|shows|lists|swaps|signs|studies|then|to)\\b|\\bEnter\\b|\\bEsc\\b|\\bF[0-9]+\\b|[Cc]lick|\\bkey\\b|\\bWASD\\b|\\bmouse\\b|\\[ \\]| \\] |\\b[B-HJ-Z] panel\\b)")
	check(re.search("J opens your journal") != null and re.search("press ] to speed up") != null and re.search("find a mate (R)") != null, "the scan does catch keyboard wording")
	var bad := 0
	for e in all:
		var t := Touch.say(str(e[1]))
		if re.search(t) != null:
			bad += 1; check(false, "%s still says a key on a phone: %s" % [e[0], t.replace("\n", " / ")])
	check(bad == 0 and all.size() > 90, "%d hint texts scanned, none asks a phone for a keyboard key" % all.size())
	check(Touch.say("press ] to speed up time\n[ slows it again").contains("tap +"), "the speed hint names the + button")
	Touch.active = false

## Run 45: found by looking at the first-minutes render of a phone: "Starving: hold E on plants or beside a carcass." (the button is EAT). The list scan above only covers the situation, speed and species hints and has no
## pattern for "hold E" or "Shift". This one reads every text literal in core/hints.gd and core/species_tips.gd (the people hints as well: "Press V for diplomacy", "P shows the race") and checks it after Touch.say. Lines for a gamepad are skipped.
func test_every_hint_text_in_the_source_says_buttons_not_keys_on_a_phone() -> void:
	Touch.active = true
	Settings.lefty = false
	var re := RegEx.new()
	re.compile("(\\b[Pp]ress [A-Z0-9\\[\\]]|\\([A-Z]\\)|\\b[A-Z] (opens|shows|lists|swaps|signs|studies|then|to|picks|toggles|closes|dodges)\\b|\\bEnter\\b|\\bEsc\\b|\\bF[0-9]+\\b|[Cc]lick|\\bkeys?\\b|\\bWASD\\b|\\bmouse\\b|\\[ \\]| \\] |\\b[Hh]old [A-Z]\\b|\\bShift\\b|\\bTab\\b|\\b[B-HJ-Z] panel\\b)")
	check(re.search("Starving: hold E on plants") != null and re.search("Shift dodges") != null and re.search("Press V for diplomacy") != null and re.search("P shows the race") != null, "the scan does catch the four wordings that slipped through")
	var lit := RegEx.new()
	lit.compile("\"((?:[^\"\\\\\\n]|\\\\.)*)\"")
	var n := 0
	var bad := 0
	for path in ["res://core/hints.gd", "res://core/species_tips.gd"]:
		var src := FileAccess.get_file_as_string(path)
		for line in src.split("\n"):
			if line.contains("Pad.connected()") or line.strip_edges().begins_with("#"): continue
			for m in lit.search_all(line):
				var text: String = m.get_string(1).replace("\\n", "\n")
				if text.length() < 12 or not text.contains(" "): continue
				n += 1
				var t := Touch.say(text)
				if re.search(t) != null:
					bad += 1; check(false, "%s still says a key on a phone: %s" % [path, t.replace("\n", " / ")])
	check(bad == 0 and n > 100, "%d texts in core/hints.gd and core/species_tips.gd scanned, none asks a phone for a keyboard key" % n)
	check(Touch.say("Starving: hold E on plants or beside a carcass.").contains("hold EAT on plants"), "the starving hint names the EAT button")
	check(Touch.say("A hunter is near: Shift dodges, but cover and distance save you.").contains("DODGE"), "the danger hint names the DODGE button")
	check(Touch.say("Another people lives nearby. Press V for diplomacy").contains("DIPLO"), "the neighbour hint names the DIPLO button")
	check(Touch.say("Rivals can claim it first: P shows the race").contains("FOLK"), "the wonder hint names the FOLK button")
	Touch.active = false
	check(Touch.say("Starving: hold E on plants or beside a carcass.").contains("hold E on plants"), "a computer keeps the keyboard wording")

