extends "res://tests/test_case.gd"
## The Nemesis rules (core/nemesis.gd, core/nemesis_prose.gd): promotion, rank, memory, titles, choices, inheritance across heirs, save shape.

func _info(id: int, civ: int = -1) -> Dictionary:
	return {"critter_id": id, "sp": 3, "sp_name": "stoat", "arch": "stoat", "civ_id": civ, "civ_name": "Ket clans" if civ >= 0 else "", "seed": id * 31}

func test_promotion_and_names() -> void:
	var m := Nemesis.new()
	check(m.can_promote(10, "killed"), "a killer can always be promoted")
	var n := m.promote(_info(10), "killed", 5, 0)
	check(str(n["name"]) != "" and str(n["title"]) != "", "it has a name and a title (%s)" % Nemesis.full_name(n))
	check(int(n["rank"]) == 1 and str(n["kind"]) == "apex", "a new rival is rank 1 apex")
	check(not m.can_promote(10, "wounded"), "the same animal is never promoted twice")
	check(m.by_critter(10) == n, "found by its body's id")
	check(m.lines.size() >= 1 and str(m.lines[0]["text"]).contains(str(n["name"])), "the chronicle tells its birth: " + str(m.lines[0]["text"]))
	var ch := m.promote(_info(11, 2), "provoked", 6, 0)
	check(str(ch["kind"]) == "champion" and str(ch["title"]).contains("Ket clans"), "a people's member becomes a champion: " + Nemesis.full_name(ch))
	check((n["rivals"] as Array).has(int(ch["nid"])) and (ch["rivals"] as Array).has(int(n["nid"])), "rivals of the same line know each other")
	check(Nemesis.make_name(7) == Nemesis.make_name(7), "names are deterministic")

func test_cap_on_active_rivals() -> void:
	var m := Nemesis.new()
	for i in Nemesis.MAX_ACTIVE: m.promote(_info(100 + i), "wounded", 1, 0)
	check(m.active().size() == Nemesis.MAX_ACTIVE, "filled to the cap")
	check(not m.can_promote(200, "wounded"), "no more maulers once full")
	check(m.can_promote(200, "killed"), "but a killer is always remembered")
	m.promote(_info(200), "killed", 2, 0)
	check(m.active().size() == Nemesis.MAX_ACTIVE, "the weakest is forgotten to make room (%d active)" % m.active().size())

func test_beating_the_player_ranks_up_titles_and_learns() -> void:
	var m := Nemesis.new()
	var n := m.promote(_info(1), "killed", 1, 0)
	m.on_beat_player(n, "Vira", "hare", 1, 10, 0)
	check(int(n["rank"]) == 2 and int(n["wins"]) == 1, "rank 2 after the first kill")
	check(str(n["title"]) == "the Hare-Breaker", "title from the victim's kind: " + str(n["title"]))
	check((n["behaviours"] as Array).size() == 2, "it learned a new behaviour: %s" % str(n["behaviours"]))
	check(float(n["grudge"]) > 0.35, "the grudge grows")
	m.on_beat_player(n, "Tomo", "hare", 2, 20, 1)
	check(str(n["title"]).begins_with("Bane of the Line of Vira"), "two kills: bane of the line (%s)" % n["title"])
	m.on_beat_player(n, "Sel", "hare", 3, 30, 2)
	check(str(n["title"]) == "Who Took 3 Generations", "three generations: " + str(n["title"]))
	for i in 5: m.on_beat_player(n, "X", "hare", 4 + i, 40, i)
	check(int(n["rank"]) == Nemesis.MAX_RANK, "rank is capped")
	check((n["behaviours"] as Array).size() == Nemesis.BEHAVIOURS.size(), "all behaviours learned, none twice")
	check((n["victims"] as Array).size() == 8, "it remembers every victim")

func test_choices() -> void:
	var m := Nemesis.new()
	var a := m.promote(_info(1), "killed", 1, 0)
	m.on_player_beats(a, "slay", 1, 5)
	check(str(a["state"]) == "dead" and m.active().is_empty(), "slain rivals leave the feud")
	var b := m.promote(_info(2), "killed", 1, 0)
	m.on_player_beats(b, "maim", 1, 5, 0)
	check(str(b["state"]) == "maimed" and (b["scars"] as Array).size() == 1 and str(b["title"]) == "the Scarred", "maimed: a scar and a title (%s)" % b["title"])
	check(m.active().has(b), "a maimed rival is still in the feud")
	var c := m.promote(_info(3), "killed", 1, 0)
	m.on_player_beats(c, "fled", 1, 5, 1); m.on_player_beats(c, "fled", 1, 6, 2)
	check(int(c["escapes"]) == 2 and str(c["title"]) == "the Unkillable" and int(c["rank"]) == 3, "fled twice: returns stronger (%s rank %d)" % [c["title"], c["rank"]])
	var d := m.promote(_info(4, 1), "provoked", 1, 0)
	check(Nemesis.recruitable(d) == false or float(d["grudge"]) <= 0.6, "champion recruitable only when the grudge is low")
	m.on_player_beats(d, "spare", 1, 5)
	check(float(d["grudge"]) < 0.35, "sparing cools the grudge")
	check(Nemesis.recruitable(d), "a spared champion can be recruited")
	m.on_player_beats(d, "recruit", 1, 6)
	check(str(d["state"]) == "recruited" and not m.active().has(d), "recruited: no longer hostile")
	check(not Nemesis.recruitable(a), "an apex beast is never recruited")

func test_inheritance_across_heirs_and_lines() -> void:
	var m := Nemesis.new()
	var n := m.promote(_info(1), "killed", 1, 7)
	m.on_beat_player(n, "Vira", "hare", 1, 10)
	var hunters := m.on_heir(7, 2, 11)
	check(hunters.has(n) and str(n["state"]) == "hunting", "the killer hunts the heir")
	check(float(n["hunt_t"]) > 0.0 and float(n["hunt_t"]) < 45.0, "it arrives sooner the higher its rank (%.0f s)" % float(n["hunt_t"]))
	var other := m.promote(_info(2), "wounded", 12, 99)
	check(not m.on_heir(7, 3, 13).has(other), "a feud with another line does not follow this heir")
	var g0 := float(n["grudge"])
	m.on_heir(8, 1, 20, true)
	check(int(n["feud_line"]) == 8 and absf(float(n["grudge"]) - g0 * 0.5) < 0.001, "a new line inherits the blood feud at half grudge")
	var said := ""
	for l in m.lines: said += str(l["text"]) + "\n"
	check(said.contains("generation 2") or said.contains("Generation 2"), "the chronicle tells the inherited feud")

func test_rival_kills_rival_and_tension() -> void:
	var m := Nemesis.new()
	var a := m.promote(_info(1), "killed", 1, 0); var b := m.promote(_info(2), "killed", 1, 0)
	m.on_beat_player(b, "Vira", "hare", 1, 2)
	m.on_rival_kills_rival(a, b, 3)
	check(str(b["state"]) == "dead" and int(a["rank"]) == 2 and (a["victims"] as Array).size() == 1, "the winner takes the loser's fame and victims")
	check(Nemesis.tension(a, 50.0) > Nemesis.tension(a, 2000.0), "closer is tenser")
	a["state"] = "hunting"
	check(Nemesis.tension(a, 2000.0) > 0.25, "a hunting rival keeps the meter up even far away")

func test_save_round_trip() -> void:
	var m := Nemesis.new()
	var n := m.promote(_info(1), "killed", 1, 0); m.on_beat_player(n, "Vira", "hare", 1, 2)
	var back := Nemesis.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
	check(back.rivals.size() == 1 and str(back.rivals[0]["title"]) == str(n["title"]) and back.next_nid == m.next_nid, "rivals survive a save")

func test_prose_never_leaves_placeholders() -> void:
	var m := Nemesis.new()
	for cause in ["killed", "wounded", "provoked", "war"]:
		for i in 3:
			var n := m.promote(_info(500 + i * 10 + cause.length(), 1 if cause in ["provoked", "war"] else -1), cause, 1, 0)
			m.on_beat_player(n, "Vira", "hare", 1, 2, i)
			for ch in ["maim", "spare", "fled", "slay"]: m.on_player_beats(n, ch, 2, 3, i)
			m.on_heir(0, 2, 4)
	var bad := 0
	for l in m.lines: if "{" in str(l["text"]): bad += 1; print("  placeholder: ", l["text"])
	check(bad == 0 and m.lines.size() > 40, "%d lines, none with a placeholder left" % m.lines.size())

## The name plate shrinks a long name to fit its box instead of letting draw_string cut it off (QA run: "SONAR BANE OF THE LINE OF FA").
func test_name_plate_text_fits() -> void:
	var f := ThemeDB.fallback_font
	var name_ := "SONAR BANE OF THE LINE OF FALLING ASH AND LONG WINTERS"
	var sz := NemesisHud.fit_size(f, name_, 270.0, 17, 10)
	check(sz < 17, "a long name shrinks (%d)" % sz)
	check(sz >= 10, "but never below the minimum (%d)" % sz)
	check(f.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x <= 270.0 or sz == 10, "and fits the box, or sits at the minimum")
	check(NemesisHud.fit_size(f, "ASH", 270.0, 17, 10) == 17, "a short name keeps the full size")
