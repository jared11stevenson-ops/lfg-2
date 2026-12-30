extends SceneTree
# headless: save safety, economy and a whole career. godot --headless -s tests/rules.gd
var fails := 0
func ok(c: bool, m: String) -> void: print("  %s %s" % ["PASS" if c else "FAIL", m]); fails += int(not c)
func _init() -> void: _go.call_deferred()   # autoloads exist only after init
func _pair(sd := 3, molt := [], swarm := false) -> FightSim: var s := FightSim.new(); s.setup(Data.stats({"species": "goliarch", "level": 9, "gear": {}, "molts": molt}), Data.stats({"species": "lunath", "level": 9, "gear": {}}), sd, swarm); return s
func _sim_rules() -> void:
	var s := _pair(3, ["second_heart"]); s._hurt(0, 9999); ok(not s.over and s.f[0].hp > 0, "second heart survives a killing blow"); s = _pair(3, ["second_heart"]); s.yield_bout(0); ok(s.over and s.winner == 1, "but yielding still ends the bout")
	s = _pair(); s.f[0].mire = 50; var t := _pair(); t.apply(s.snapshot()); ok(t.f[0].mire == 50, "a Wi-Fi guest sees the slow")
	var ends := []
	for k in 2:
		seed(k * 991 + 5); var z := _pair(8, [], true); var x := AiBrain.new(0, .6, 4); var y := AiBrain.new(1, .6, 5)
		while not z.over and z.tick < 2400: z.step([x.think(z), y.think(z)]); z.events.clear()
		ends.append([z.tick, z.f[0].hp, z.f[1].hp])
	ok(ends[0] == ends[1], "same seed, same bout %s" % str(ends[0]))
	for id in Data.SECOND_WIND:
		s = _pair(); s.f[1].champ = id; s._hurt(1, s.f[1].hpmax * .55); ok(s.f[1].phase == 1 and s.f[1].roar > 0 and s.f[0].st == FightSim.St.RECOIL, "%s: second wind at half" % id); var h := s.f[1].hp; s._hurt(1, 30); ok(s.f[1].hp == h, "untouchable while roaring")
		for k in 60: s.step([FightSim.Cmd.new(), FightSim.Cmd.new()])
		s._hurt(1, 9999); ok(s.over, "and then beatable")
	for r in Data.RIVALS: if not Data.HABITS.has(r.habit): ok(false, r.id + " has no habit")
func _duel(a: String, b: String) -> FightSim:
	var s := FightSim.new(); s.setup(Data.stats({"species": a, "level": 9, "gear": {}}), Data.stats({"species": b, "level": 9, "gear": {}}), 3, false); s.f[0].pos = Vector2(0, 1.2); s.f[1].pos = Vector2(0, -1.2); return s
func _run(s: FightSim, n: int, a := FightSim.Cmd.new(), b := FightSim.Cmd.new()) -> Array:
	var ev := []; for k in n: s.step([a if k == 0 else FightSim.Cmd.new(a.move), b if k == 0 else FightSim.Cmd.new(b.move)]); ev.append_array(s.events.map(func(e): return e.e)); s.events.clear()
	return ev
func _species_rules() -> void:
	var raw := []; for d in ["res://assets/bugs", "res://assets/env"]: for f in DirAccess.get_files_at(d): if f.ends_with(".png.import") and FileAccess.get_file_as_string(d + "/" + f).contains("compress/mode=0"): raw.append(f)
	ok(raw.is_empty(), "every model texture is compressed for phones %s" % [raw])
	var St := FightSim.St; var C := FightSim.Cmd; ok(Data.SPECIES.size() == 16 and Data.RIVALS.map(func(r): return r.species).filter(func(x): return Data.SPECIES.has(x)).size() == 16, "sixteen species"); var by := {}; for r in Data.RIVALS: by[r.species] = 1
	ok(by.size() == 16, "every species has a keeper of its own"); for k in Data.SPECIES: if not Data.REGIONS.any(func(r): return r.wild.has(k)): ok(false, k + " cannot be found in the wild")
	for k in Data.SPECIES: for f in ["res://assets/bugs/%s.glb", "res://assets/icons/%s.png", "res://assets/audio/voice_%s.wav"]: if not ResourceLoader.exists(f % k): ok(false, f % k + " is missing")
	var s := _duel("akridon", "goliarch"); s.f[0].pos = Vector2(0, 2.6); s.f[1].pos = Vector2(0, -2.6); s.f[1].want_lock = false; s.f[0].locked = true; s.f[0].want_lock = true; var d0 := s.dist(); s._attack(0, 1); _run(s, 60); var leap := d0 - s.dist(); s = _duel("goliarch", "goliarch"); s.f[0].pos = Vector2(0, 2.6); s.f[1].pos = Vector2(0, -2.6); s.f[0].locked = true; s._attack(0, 1); _run(s, 60); ok(leap > (d0 - s.dist()) + .5, "Spring Heel leaps %.1f m further" % (leap - d0 + s.dist()))
	s = _duel("scarabast", "goliarch"); s.f[0].charge = 60; s.f[1].stance = 1; s.f[1].locked = false; s.f[1].want_lock = false; s._attack(0, 1); var ev := _run(s, 60); ok("ready_hit" in ev and s.f[0].charge < 60, "Momentum spends itself on a heavy")
	s = _duel("scarabast", "goliarch"); s.f[0].pos = Vector2(0, 8); s.f[1].pos = Vector2(0, -8); _run(s, 80, C.new(Vector2(1, 0))); ok(s.f[0].charge >= 55, "and gathers while moving (%d)" % s.f[0].charge); _run(s, 110); ok(s.f[0].charge < 20, "and drains while standing (%d)" % s.f[0].charge)
	s = _duel("phasmora", "goliarch"); s.f[0].pos = Vector2(0, 9); s.f[1].pos = Vector2(0, -9); _run(s, 70); ok(s.charged(s.f[0]), "Deadwood fills while standing still"); _run(s, 40, C.new(Vector2(1, 0))); ok(not s.charged(s.f[0]), "and empties on the move")
	s = _duel("phasmora", "goliarch"); s.f[0].pos = Vector2(0, 11); s.f[1].pos = Vector2(0, -11); s._frenzy(0); var hp := s.f[1].hp; s.hitstop = 0; _run(s, 150); ok(s.f[1].hp < hp and s.dist() > 14, "Burial Grove reaches across the pit")
	s = _duel("scolopex", "goliarch"); s.f[0].locked = true; s._attack(0, 0, 0); var w0 := s.f[0].wind; s._attack(0, 0, 3); ok(s.f[0].wind < w0 - 6, "Hundred Legs quickens a chain (%d to %d ticks)" % [w0, s.f[0].wind])
	s = _duel("scolopex", "goliarch"); s._frenzy(0); s.hitstop = 0; hp = s.f[1].hp; _run(s, 60); ok(s.f[1].st == St.HELD, "The Long Embrace holds"); _run(s, 90); ok(s.f[1].lift == 0 and s.f[1].hp < hp, "and lets go")
	s = _duel("scolopex", "goliarch"); s.f[0].pos = Vector2(0, 11); s.f[1].pos = Vector2(0, -11); s._frenzy(0); s.hitstop = 0; hp = s.f[1].hp; ev = _run(s, 150); ok(s.f[1].hp == hp and "whiff" in ev, "or misses and stops")
	s = _duel("goliarch", "lampyra"); s.f[0].locked = true; s.f[1].locked = true; s.f[0].yaw = FightSim._yaw(s.f[1].pos - s.f[0].pos); s.f[1].yaw = FightSim._yaw(s.f[0].pos - s.f[1].pos); s.f[0].stance = 0; s.f[1].stance = 0; s._attack(0, 0); _run(s, 50); ok(s.f[0].dazzle > 0, "Afterglow dazzles whoever it blocks"); var dz := s._dmg(s.f[0], s.f[1], 10); s.f[0].dazzle = 0; ok(dz < s._dmg(s.f[0], s.f[1], 10) * .8, "and a dazzled blow lands softer")
	s = _duel("odonax", "goliarch"); s.f[0].charge = 40; s.f[0].locked = true; s._attack(0, 1); ok(s.f[0].wind < 26 and s.f[0].charge == 0, "Slipstream counters at once")
	for k in Data.SPECIES:   # every Frenzy ends, harms, and leaves nobody outside the ring or stuck
		s = _duel(k, "goliarch"); s._frenzy(0); hp = s.f[1].hp; _run(s, 260); ok(s.f[1].hp < hp and s.f[0].st != St.FRENZY and s.f[1].st in [St.FREE, St.FALLEN, St.RECOIL] and s.f[1].lift == 0 and maxf(s.f[0].pos.length(), s.f[1].pos.length()) <= FightSim.RADIUS, "%s: Frenzy lands for %d and ends" % [k, hp - s.f[1].hp])
	s = _duel("lampyra", "odonax"); s.f[0].dazzle = 9; s.f[1].charge = 12; var t := _duel("lampyra", "odonax"); t.apply(s.snapshot()); ok(t.f[0].dazzle == 9 and t.f[1].charge == 12, "a Wi-Fi guest sees both")
func _habitat_rules() -> void:
	var g: Node = load("res://src/core/game.gd").new(); g.path = "user://test_hab.save"; g.p = g.fresh(); g.rng.seed = 3; g.p.erase("habitats")
	for k in 3: g.add_bug(g.new_bug(["goliarch", "manthrax", "lunath"][k], [9, 4, 6][k]))
	var a: Dictionary = g.p.roster[0]; var b: Dictionary = g.p.roster[1]; var c: Dictionary = g.p.roster[2]; ok(g.hab_open(0) and not g.hab_open(1), "only the first habitat is open at the start"); ok(not g.settle_in(b, 1), "a locked one takes nobody")
	ok(g.settle_in(b, 0) and g.p.roster.size() == 2 and g.residents().size() == 1 and g.bug(b.id).is_empty(), "a bug moves in and leaves the den"); ok(b.task == "might", "and starts on what the place teaches"); var pw := Data.power(b); var lv: int = b.level
	ok(is_equal_approx(g.train_rate(b, 0), .6), "home ground trains half as fast again"); for k in 2: g.pass_day()
	ok(int(b.get("trained", {}).get("might", 0)) == 1 and Data.power(b) > pw, "two days make a point"); ok(b.level > lv and b.level <= 9, "and it catches up, never past the strongest (level %d)" % b.level)
	for k in 200: g.pass_day()
	ok(g.points(b) == Data.TRAIN_ALL and b.trained.values().max() == Data.TRAIN_EACH and b.task == "", "training stops at %d points, %d in one thing" % [Data.TRAIN_ALL, Data.TRAIN_EACH]); ok(b.level <= 9, "levels stop too"); ok(g.feat_count("prime") == 1, "and it is a feat")
	ok(g.settle_in(c, 0) and not g.settle_in(a, 0), "the last bug stays in the den"); ok(c.task == "might" and g.session_ready(0), "a session is ready"); var o: Array = g.session(0, {c.id: 1.0}); ok(o.size() == 1 and o[0].up == 1 and not g.session_ready(0) and g.session(0, {c.id: 1.0}).is_empty(), "one a day"); g.pass_day(); ok(g.session_ready(0), "and again tomorrow")
	g.save(); g.load_game(); ok(g.residents().size() == 2 and typeof(g.residents()[0].id) == TYPE_INT and g.points(g.residents()[0]) == Data.TRAIN_ALL, "residents survive a save"); b = g.residents()[0]
	ok(g.call_home(b, 0) and not b.has("task") and g.bug(b.id).size() > 0, "a trained bug comes home"); g.begin_bout("moss"); g.p.pending.bug = b.id; ok(not g.settle_in(b, 0), "nobody slips out of a bout"); g.p.pending = {}
	g.p.amber = 5000; for k in 3: ok(g.hab_build(0), "level %d" % (k + 1))
	ok(not g.hab_build(0) and g.hab_room(0) == 6 and g.p.amber == 5000 - 2300, "three levels, six places"); ok(is_equal_approx(g.train_rate({"species": "vespyr", "task": "might"}, 0), .4 * 1.9), "the station pays off")
	while g.p.roster.size() < g.MAX_ROSTER: g.add_bug(g.new_bug("formaul", 1))
	var n: Dictionary = g.new_bug("goliarch", 2); ok(g.place(n) == Data.HABITATS[0].name and not g.full(), "a full den sends the next catch to a habitat"); while not g.full(): g.place(g.new_bug("formaul", 1))
	ok(g.place(g.new_bug("formaul", 1)) == "" and g.residents().size() == 6 and not g.call_home(n, 0), "until those are full too"); var am: int = g.p.amber; g.let_go(n, 0); ok(g.p.amber > am and g.residents().size() == 5, "a resident can be set free")
	g.p.circuit = 1; g.p.beaten = []; g.p.habitats["1"] = {"bugs": [], "level": 0, "last": -1}; ok(g.hab_open(1), "habitats stay open when a new circuit shuts the gates")
	var lan: GDScript = load("res://src/net/lan.gd"); var cl: Dictionary = lan.clean({"species": "goliarch", "level": 5, "trained": {"might": 99, "hp": 99, "guard": 99, "nope": 9, "swift": "x"}}); ok(cl.trained == {"hp": 5, "might": 5, "guard": 2}, "trained points are capped on the wire")
func _mate_sim(role: String, near := true) -> FightSim:
	var s := _pair(); s.set_mate(0, Data.mate({"species": {"strike": "goliarch", "snare": "threnody", "shield": "bastillid", "mend": "lunath"}[role], "level": 9, "gear": {}})); s.f[0].pos = Vector2(0, 1.5 if near else 5.0); s.f[1].pos = Vector2(0, -1.5 if near else -5.0); s.f[0].horn = 100; return s
func _mrun(s: FightSim, n: int, a := 0, b := 0, bm := Vector2.ZERO, at := 0) -> Array:   # n ticks; a pressed on the first, b on tick at
	var evs := []
	for k in n: s.hitstop = 0; s.step([FightSim.Cmd.new(Vector2.ZERO, -1, a if k == 0 else 0), FightSim.Cmd.new(bm if k == at else Vector2.ZERO, -1, b if k == at else 0)]); evs.append_array(s.events); s.events = []
	return evs
func _mate_rules() -> void:
	ok(Data.MATES.size() == Data.SPECIES.size(), "every species knows what to do as a partner")
	var s := _pair(); ok(not s.can_call(0), "nobody to call"); s.f[0].horn = 100; _mrun(s, 60, FightSim.CALL); ok(s.f[0].mt == -1, "and calling does nothing")
	s = _mate_sim("strike"); s.f[0].horn = 40; _mrun(s, 5, FightSim.CALL); ok(s.f[0].mt == -1 and s.f[0].horn > 40, "an unfilled horn does not sound, but it fills")
	s = _mate_sim("strike"); var hp := s.f[1].hp; var ev := _mrun(s, 60, FightSim.CALL); ok(s.f[1].hp < hp - 5 and ev.any(func(e): return e.e == "call") and ev.any(func(e): return e.e == "hit" and e.has("mate")), "a striker lands through a standing guard (%.1f)" % (hp - s.f[1].hp)); ok(s.f[0].horn < 10, "the horn is spent"); _mrun(s, 60); ok(s.f[0].mt == -1, "and the striker leaves")
	s = _mate_sim("strike"); hp = s.f[1].hp; ev = _mrun(s, 60, FightSim.CALL, FightSim.DODGE, Vector2(1, 0), 31); ok(s.f[1].hp == hp and ev.any(func(e): return e.e == "mate_miss"), "a dodge beats it")
	s = _mate_sim("snare"); _mrun(s, 60, FightSim.CALL); ok(s.f[1].mire > 100 and s.f[1].stam < s.f[1].s.stam - 10, "a snarer slows and tires")
	s = _mate_sim("shield"); s.f[0].set_st(FightSim.St.STUN, 60); _mrun(s, 45, FightSim.CALL); ok(s.f[0].ward > 100 and s.f[0].st != FightSim.St.STUN and s.dist() > 3.2, "a shield breaks up a beating")
	s = _mate_sim("strike"); s.f[0].set_st(FightSim.St.STUN, 60); ok(not s.can_call(0), "a striker cannot")
	s = _mate_sim("mend", false); s.f[0].hp = 30; s.f[0].bleed = 400; s.f[0].stam = 5; _mrun(s, 45, FightSim.CALL); ok(s.f[0].hp > 33 and s.f[0].bleed == 0 and s.f[0].stam > 50, "a mender mends")
	s = _mate_sim("strike"); s.f[1].hp = 1; _mrun(s, 60, FightSim.CALL); ok(s.over and s.winner == 0, "a partner may take the finish"); var snap := s.snapshot(); var t := _pair(); t.apply(snap); ok(t.f[0].mt == s.f[0].mt and var_to_bytes(snap).size() < 1200, "partners fit in a Wi-Fi frame (%d bytes)" % var_to_bytes(snap).size())
	var g: Node = load("res://src/core/game.gd").new(); g.path = "user://test_mate.save"; g.p = g.fresh(); g.rng.seed = 4; g.add_bug(g.new_bug("goliarch", 5)); g.p.active = g.p.roster[0].id; ok(g.partner().is_empty() and g.rival_mate("khepra").is_empty(), "one bug: no partner on either side")
	g.add_bug(g.new_bug("lunath", 2)); g.add_bug(g.new_bug("vespyr", 9)); ok(g.partner().species == "vespyr", "the strongest spare goes to the rail"); g.p.partner = g.p.roster[1].id; ok(g.partner().species == "lunath", "or the one you picked"); g.save(); g.load_game(); ok(g.partner().species == "lunath", "the pick survives a save")
	for r in Data.RIVALS: var m: Dictionary = g.rival_mate(r.id); ok(m.is_empty() if r.region == 0 else (Data.SPECIES.has(m.species) and m.species != r.species), "%s's partner" % r.id)
	var xp := [g.p.roster[1].xp, g.p.roster[1].level]; g.begin_bout("moss"); g.win_bout("moss", "spare", 0, false); ok(g.p.roster[1].level > xp[1] or g.p.roster[1].xp > xp[0], "a partner learns"); g.p.partner = -1; ok(g.partner().is_empty() and g.rival_mate("khepra").is_empty(), "alone by choice, and so is the rival")
	g.p.partner = 0; g.begin_bout("moss"); var pal: int = g.p.pending.mate; g.lose_bout("moss"); ok(g.bug(pal).size() > 0, "losing never costs the partner")
func _brood_rules() -> void:
	var g: Node = load("res://src/core/game.gd").new(); g.path = "user://test_brood.save"; g.p = g.fresh(); g.rng.seed = 9; g.p.amber = 5000; for sp in ["goliarch", "vespyr", "formaul", "goliarch"]: g.add_bug(g.new_bug(sp, 8))
	var r: Array = g.p.roster.duplicate(); r[0].trained = {"might": 5, "hp": 4}; r[1].trained = {"might": 3, "swift": 4}; r[3].grade = 1
	ok(g.can_brood(0) != "", "an empty habitat broods nothing"); g.settle_in(r[0], 0); r[1].level = 3; g.settle_in(r[1], 0); ok(g.can_brood(0) != "" and not g.brood(0, r[0].id, r[1].id), "too young"); r[1].level = 8; ok(not g.brood(0, r[0].id, r[0].id), "it takes two")
	var am: int = g.p.amber; ok(g.brood(0, r[0].id, r[1].id) and g.p.amber == am - Data.EGG_COST and g.hab_used(0) == 3, "an egg is laid and takes a nest"); ok(not g.settle_in(r[2], 0) and g.can_brood(0) != "" and g.vacancy("") != 0, "the nest is taken")
	var k: Dictionary = g.hab(0).egg.kid.duplicate(true); ok(k.species in ["goliarch", "vespyr"] and k.blood in ["goliarch", "vespyr"] and k.blood != k.species and k.level == 6, "one parent's kind, the other's blood"); ok(k.trained == {"might": 2, "hp": 1, "swift": 1}, "part of what both learned")
	ok(g.hatch(0).is_empty(), "not before time"); g.save(); g.load_game(); for d in Data.EGG_DAYS: g.pass_day()
	ok(g.egg_ready(0) and g.p.news.any(func(n): return "egg" in n), "ready after %d days" % Data.EGG_DAYS); var h: Dictionary = g.hatch(0); ok(h.id == k.id and h.name == k.name and typeof(h.level) == TYPE_INT and g.hab(0).bugs.size() == 3 and not g.hab(0).has("egg"), "what was laid is what hatches, across a save"); ok(g.feat_count("hatch") == 1, "and it counts")
	var plain: Dictionary = h.duplicate(true); plain.erase("blood"); var gs: String = Data.GIFT[h.blood]; ok(absf(Data.stats(h)[gs] / Data.stats(plain)[gs] - Data.GIFT_BY[gs]) < .001, "blood is worth what it says"); ok(Data.GIFT.size() == Data.SPECIES.size(), "every species has a gift")
	g.call_home(h, 0); g.p.active = h.id; ok(g.partner().get("id", -1) != h.id, "a hatchling can fight")
	var pure: Dictionary = {}; for z in 6: g.hab(0).bugs = [g.new_bug("lunath", 6), g.new_bug("lunath", 6)]; g.hab(0).erase("egg"); g.brood(0, g.hab(0).bugs[0].id, g.hab(0).bugs[1].id); pure = g.hab(0).egg.kid; ok(pure.species == "lunath" and pure.grade == 1 and not pure.has("blood"), "a pure line is stronger")
	var lan: GDScript = load("res://src/net/lan.gd"); ok(lan.clean(h).blood == h.blood and not lan.clean({"species": "vespyr", "blood": "vespyr"}).has("blood") and not lan.clean({"species": "vespyr", "blood": "dragon"}).has("blood"), "blood is checked on the wire"); g.free()
func _tsim(i := 0, n := 3) -> TitanSim:
	var t := []; for k in n: t.append({"stats": Data.stats({"species": ["goliarch", "lunath", "manthrax"][k], "level": 8, "gear": {}}), "gauge": 0.0})
	var s := TitanSim.new(); s.setup_titan(Titans.at(i), Titans.stats(i), t, 3); s.cd = 99999; s.sig_cd = 99999; return s
func _titan_rules() -> void:
	var idle := FightSim.Cmd.new()
	for i in 4:   # each signature happens, warns first, and ends
		var s := _tsim(i); s.sig_cd = 0; s.cd = 0; var saw := {}; var warned := false; var ended := false
		for k in 1500:
			for q in s.squad: q.hp = q.hpmax
			s.step([idle, idle]); warned = warned or s.warning(0).size() > 0 or s.zones.any(func(z): return z.k == "pool" and z.age < z.warn); for e in s.events: if e.e == "sig": saw[e.k] = true
			s.events = []; if saw.size() and s.act == "": ended = true; break
		ok(saw.has(Titans.at(i).sig) and warned and ended, "%s: %s warns, lands and ends" % [Titans.at(i).name, Titans.at(i).sig])
	var s := _tsim(); s.legs[2] = 1; s.legs[0] = 0; s.part = 2; s._wound(2, 5); ok(s.downed() and s.falls == 1, "the second broken leg topples it"); var h: float = s.f[1].hp; s._hurt(1, 10); var heart: float = h - s.f[1].hp
	var t := _tsim(); h = t.f[1].hp; t._hurt(1, 10); ok(heart > (h - t.f[1].hp) * 5, "the heart hurts far more than a leg (%.1f to %.1f)" % [heart, h - t.f[1].hp])
	for k in TitanSim.WINDOW + 5: s.step([idle, idle])
	ok(not s.downed() and s.f[1].st == FightSim.St.FREE, "it gets up again"); for k in 6: s.legs[k] = 0
	s._topple(); for k in TitanSim.WINDOW + 60: s.step([idle, idle])
	ok(s.downed(), "with six gone it never rises"); s.f[1].hp = 1; s._hurt(1, 5); ok(s.over and s.winner == 0, "and the heart ends it")
	s = _tsim(); ok(s.can_call(0) == false, "no swap before the horn fills"); s.f[0].horn = 100; var hp0: float = s.f[0].hp; s.f[0].hp = hp0 * .5; var c := FightSim.Cmd.new(); c.press = FightSim.CALL; s.step([c, idle]); ok(s.on == 1 and s.standing() == 3 and absf(s.squad[0].hp - hp0 * .5) < 3, "the next one swaps in and the first keeps its wounds")
	s._fall(0); for k in 100: s.step([idle, idle])
	ok(s.on != 1 and s.standing() == 2 and not s.over, "when one falls the next steps in"); var st: Dictionary = JSON.parse_string(JSON.stringify(s.state())); var u := _tsim(); u.restore(st); ok(u.on == s.on and u.standing() == 2 and absf(u.f[1].hp - s.f[1].hp) < .1 and u.down.size() == 1 and int(u.down[0]) == 1, "a saved bout comes back as it was")
	s._fall(0); for k in 100: s.step([idle, idle])
	s._fall(0); ok(s.over and s.winner == 1 and s.down == [1, 0, 2] or s.down == [1, 2, 0], "three down is the end, in the order they fell")
	var g: Node = load("res://src/core/game.gd").new(); g.path = "user://test_titan.save"; g.p = g.fresh(); g.rng.seed = 9; for sp in ["goliarch", "vespyr", "formaul", "lunath"]: g.add_bug(g.new_bug(sp, 8))
	ok(not g.titan_awake(0), "asleep until the champion falls"); g.p.beaten = ["moss", "pell", "brakka", "root"]; ok(g.titan_awake(0) and not g.titan_awake(1), "then awake"); var ids: Array = g.trio().map(func(b): return b.id); ok(ids.size() == 3, "three go down"); g.begin_titan(0); ok(not g.settle_in(g.bug(ids[1]), 0), "nobody slips out of the lair")
	st = {"hp": [0, .5, 1], "legs": [0, 0, 0, 1, 1, 1], "tick": 900, "on": 1, "down": [0]}; g.titan_check(st); g.titan_seal(true, st); g.titan_seal(false, st); g.load_game(); ok(g.p.pending.sealed == 1, "a sealed win survives a restart and cannot be resealed"); var am: int = g.p.amber; var o: Dictionary = g.end_titan()
	ok(o.won and o.first and o.relic.key == "stump_ram" and g.has_gear("stump_ram") and g.p.amber > am and g.p.roster.size() == 4 and g.p.pending.is_empty(), "first kill: relic, amber, nobody lost"); ok(g.feat_count("titans") == 1 and g.count("leg") == 3, "it is written down"); ok(g.titan_rest(0) == Titans.REST, "and it rests")
	for k in Titans.REST: g.pass_day()
	ok(g.titan_rest(0) == 0, "then stirs again"); g.begin_titan(0); g.titan_seal(true, st); o = g.end_titan(); ok(not o.first and o.spoils.size() == 3 and not o.has("relic"), "later kills pay in gear")
	g.p.trio = [ids[0], ids[1], ids[2]]; g.begin_titan(0); st.down = [2, 0]; g.titan_seal(false, st); var worn: int = g.bug(ids[2]).gear.size(); o = g.end_titan(); ok(not o.won and o.bug.id == ids[2] and g.bug(ids[2]).is_empty() and g.bug(ids[0]).size() > 0 and g.p.graves[-1].by == "Grumhold", "a loss costs the first that fell, and only that one")
	g.begin_titan(0); g.titan_seal(false, {}); o = g.end_titan(); ok(o.bug.size() > 0, "a bout sealed with nothing recorded still settles"); g.p.beaten = []; g.p.circuit = 1; ok(not g.titan_awake(0), "a new circuit puts it back to sleep"); g.p.beaten = ["root"]; ok(g.titan_rest(0) == 0, "and wakes it rested")
	for x in 200: for it in g.spoils(3): if Data.GEAR[it.key].has("relic"): ok(false, "a relic turned up at random")
func _works_rules() -> void:
	var g: Node = load("res://src/core/game.gd").new(); g.path = "user://test_works.save"; g.p = g.fresh(); g.rng.seed = 2; g.add_bug(g.new_bug("goliarch", 9)); g.p.amber = 100000; var it: Dictionary = g.item("bronze_helm", 1); var c0: int = g.temper_cost(it); g.begin_bout("moss"); var p0: int = g.win_bout("moss", "claim", 0, false).purse; g.p.beaten = []
	for k in Data.WORKS: for i in 3: ok(g.build(k), "%s %d built" % [k, i + 1])
	ok(g.p.amber < 100000 - 16000 and not g.build("forge"), "works cost %d in all and stop at three" % (100000 + p0 - g.p.amber)); ok(g.temper_cost(it) == int(c0 * .7), "forge takes 30% off"); ok(g.arrival(3) == 6 and g.arrival(8) == 9, "nursery never lifts a catch past your strongest")
	g.begin_bout("moss"); ok(g.p.pending.gauge[0] == 15, "drums start the bout"); ok(absf(g.win_bout("moss", "claim", 0, false).purse - p0 * 1.24) <= 2, "trophies raise the purse"); ok(g.feat_count("works3") == 1, "and it is a feat"); g.save(); g.load_game(); ok(g.work("larder") == 3, "works survive a save")
func _hunt_rules() -> void:
	var team := [{"species": "goliarch", "level": 8, "gear": {}}]; var morphs := 0; var covers := 0; var n := 0
	for sd in 400:
		var h := HuntSim.new(); h.setup(Data.REGIONS[0], team, sd, false, .0625); covers += Array(h.cover).count(1)
		for u in h.units: if u.side == 1: n += 1; morphs += int(u.bug.has("morph"))
	ok(absf(float(morphs) / n - .0625) < .022, "morphs come about one in sixteen (%d of %d)" % [morphs, n]); ok(covers > 400 * 5, "every field has tall grass (%.1f tiles)" % (covers / 400.0))
	var h := HuntSim.new(); h.setup(Data.REGIONS[0], team, 7); h.cover.fill(0); var me: Dictionary = h.units[0]; var w: Dictionary = h.units[1]; h.units = [me, w]; h.block.fill(0); h.height.fill(0)
	me.pos = Vector2i(3, 3); w.pos = Vector2i(5, 3); w.mood = "bold"; var hp: float = me.hp; var p0 := h.link_power(me, w); h.cover[3 * HuntSim.W + 3] = 1; ok(is_equal_approx(h.link_power(me, w), p0 * 1.2), "a link from tall grass adds a fifth"); h.wild_turn(); ok(me.hp == hp, "a bold bug cannot find what the grass hides"); h.cover.fill(0); h.wild_turn(); ok(me.hp < hp, "and finds it in the open")
	w.pos = Vector2i(8, 3); w.mood = "skittish"; me.pos = Vector2i(5, 3); ok(h.throw_bait(me, Vector2i(6, 3)) and not h.throw_bait(me, Vector2i(6, 4)), "one bait at a time"); h.wild_turn(); ok(w.mood == "calm" and h.dist(w.pos, Vector2i(6, 3)) <= 1 and h.bait.x < 0 and h.baits == 1, "bait calls a skittish bug in and calms it")
	ok(Data.stats({"species": "goliarch", "level": 8, "gear": {}, "morph": "void"}).hp > Data.stats(team[0]).hp, "a morph is a little stronger")
func _go() -> void:
	var g: Node = load("res://src/core/game.gd").new(); g.path = "user://test_rules.save"
	for x in ["", ".bak", ".tmp"]: DirAccess.remove_absolute(g.path + x)
	g.rng.seed = 4; g.load_game(); ok(g.p.roster.is_empty(), "fresh profile")
	g.capture(g.new_bug("goliarch", 3)); g.capture(g.new_bug("lunath", 2)); g.save()
	var f := FileAccess.open(g.path, FileAccess.WRITE); f.store_string("{\"roster\": [{\"spec"); f.close(); g.load_game(); ok(g.p.roster.size() == 2, "torn save falls back to the backup"); ok(typeof(g.p.roster[0].level) == TYPE_INT, "levels stay ints")
	for x in ["", ".bak"]: DirAccess.remove_absolute(g.path + x)
	g.load_game(); ok(g.p.roster.is_empty() and g.p.amber == 60, "missing save starts fresh")
	# career: beat every keeper in order, taking, killing and sparing
	g.capture(g.new_bug("goliarch", 3)); var i := 0; var levels := []
	for r in Data.RIVALS:
		if g._champ(r.region) == r.id: ok(not g.rival_open(r.id), "%s waits for links" % r.id); g.linked(r.region, 0); g.linked(r.region, 2)
		ok(g.rival_open(r.id), "%s is open" % r.id); var later: Array = Data.RIVALS.slice(i + 1).filter(func(x): return g.rival_open(x.id)); if later.size(): ok(false, "%s opened early" % later[0].id)
		g.begin_bout(r.id); var out: Dictionary = g.win_bout(r.id, ["claim", "kill", "spare"][i % 3], 20, false); ok(out.spoils.size() == 3 and g.p.pending.is_empty(), "%s: three spoils, bout closed" % r.id); g.take_spoil(out.spoils[0]); i += 1; levels.append(g.active().level)
	ok(g.p.beaten.size() == Data.RIVALS.size(), "whole circuit beaten; level by bout %s, amber %d, roster %d" % [levels, g.p.amber, g.p.roster.size()])
	ok(g.circuit_open(), "second circuit on offer"); var ros: int = g.p.roster.size(); var emp0 := Data.power(g.rival_bug("emperor")); g.next_circuit(); ok(g.p.beaten.is_empty() and g.p.roster.size() == ros and g.rival_open("moss") and not g.rival_open("pell"), "gates shut, den kept"); ok(Data.power(g.rival_bug("emperor")) > emp0 * 1.2, "the Emperor is back stronger (%d to %d)" % [emp0, Data.power(g.rival_bug("emperor"))]); ok(g.keeper_level("emperor") <= Data.MAX_LEVEL and g.region(3).levels[1] < Data.MAX_LEVEL, "levels stay in range")
	for r in Data.RIVALS: g.p.beaten.append(r.id)
	g.next_circuit(); ok(g.p.circuit == 2 and not g.circuit_open(), "third is the last"); g.p.circuit = 0; for r in Data.RIVALS: if r.id not in g.p.beaten: g.p.beaten.append(r.id)
	# stolen and won back, gear intact
	var b: Dictionary = g.active(); g.equip(b, g.item("bronze_helm", 1)); g.begin_bout("pell"); g.p.pending.fate = "claim"; g.lose_bout("pell"); ok(g.bug(b.id).is_empty(), "taken"); g.load_game(); g.begin_bout("pell"); var o: Dictionary = g.win_bout("pell", "claim", 0, false); ok(o.has("home") and g.p.taken.is_empty() and g.p.stash.any(func(x): return x.key == "bronze_helm"), "won back; armour was salvaged"); ok(g.wear("pell") == 0, "winning resets wear")
	while not g.full(): g.capture(g.new_bug("formaul", 1))
	ok(not g.capture(g.new_bug("formaul", 1)), "den is capped"); g.begin_bout("moss"); var am: int = g.p.amber; g.win_bout("moss", "claim", 0, false); ok(g.p.roster.size() == g.MAX_ROSTER and g.p.amber > am + 100, "full den pays amber instead")
	# hostile LAN payloads
	var lan: GDScript = load("res://src/net/lan.gd"); ok(lan.clean({"species": "goliarch", "level": 999, "gear": {"weapon": {"key": "bronze_helm", "rarity": 9}, "helm": {"key": "bronze_helm", "rarity": 9}}}).hash() != 0 and lan.clean({"species": "goliarch", "level": 999, "gear": {}}).level <= Data.MAX_LEVEL, "level clamped"); var q: Dictionary = lan.clean({"species": "goliarch", "gear": {"weapon": {"key": "bronze_helm", "rarity": 9}, "helm": {"key": "bronze_helm", "rarity": 9}}}); ok(not q.gear.has("weapon") and q.gear.helm.rarity == 3, "wrong-slot gear dropped, rarity clamped")
	for bad in [null, 5, "x", [], {"species": 7}, {"species": "nope"}, {"species": "goliarch", "level": "z", "gear": []}, {"species": "goliarch", "gear": {"helm": {"key": 4}}}]: lan.clean(bad)
	ok(lan.clean({"species": "goliarch", "level": 5, "molts": ["drinker", "drinker", "nope", 4, "iron_gut"]}).molts == ["drinker"], "molts capped by level")
	var sb := {"species": "goliarch", "level": 5, "gear": {}}; for z in [["helm", "bark_helm"], ["plate", "bark_plate"]]: sb.gear[z[0]] = {"key": z[1], "rarity": 0}
	ok(Data.set_of(sb.gear) == "", "two pieces are no set"); sb.gear.greaves = {"key": "bark_greave", "rarity": 0}; ok(Data.set_of(sb.gear) == "bark", "three pieces are")
	ok(not lan.clean({"species": "goliarch", "gear": {"helm": {"key": "bark_helm", "rarity": 2, "etch": "keen"}}}).gear.helm.has("etch"), "weapon etching refused on a helm")
	ok(true, "malformed payloads survive"); _works_rules(); _mate_rules(); _brood_rules(); _titan_rules(); _species_rules(); _habitat_rules(); _sim_rules(); _hunt_rules()
	var gv: Node = load("res://src/view/gov.gd").new(); gv.level = 0
	for z in 9: gv.level = gv.judge(28.0 - gv.level * 3.5, 20.0)
	ok(gv.level == 3, "slow phone settles at step 3 (%d)" % gv.level)
	for z in 2: gv.level = gv.judge(16.7, 6.0)
	ok(gv.level == 2, "headroom steps back up"); gv.level = gv.judge(24.0, 20.0)
	for z in 40: gv.level = gv.judge(16.7, 6.0)
	ok(gv.level == 3, "a failed step up is not retried"); print("rules: %d failures" % fails); quit(mini(fails, 1))
