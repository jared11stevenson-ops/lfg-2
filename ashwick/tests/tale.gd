extends Node
## The people, what hunts them, and the way out: arrivals, every scene both ways, every death, the whole of the hidden chain, and sixty days with nobody looking after anybody.
var bad := 0; var n := 0
func ok(c: bool, m: String) -> void: n += 1; if not c: bad += 1; print("FAIL ", m)
func fresh() -> Dictionary: Game.new_game(); Game.pick_class("judge"); TownSim.start(); return Game.s.town
func _ready() -> void:
	Game.save_path = "user://tale.json"; data(); story(); way(); night(); await screens(); print("TALE %d checks, %d failed" % [n, bad]); get_tree().quit()
func data() -> void:
	for id in Db.t.souls:
		var d := Souls.d(id); ok(Db.t.survivor_skills.has(d.skill) and Db.t.flaws.has(d.flaw), id + " trade and flaw"); ok(d.hi.size() == 3 and d.sit.size() == 3 and d.held.size() == 3 and d.bark.size() == 4, id + " lines"); ok(Db.t.lore.has("s_" + id), id + " letter"); ok(d.thing == "" or Db.t.things.has(d.thing), id + " thing"); ok(d.bury.size() == 3 or id == "osie", id + " burial")
		ok(ResourceLoader.exists("res://assets/story/f_%s.webp" % id) or OS.has_environment("NOART"), id + " painted")
	for k in Db.t.scenes: for i in Db.t.scenes[k].size(): var q: Dictionary = Db.t.scenes[k][i]; ok(ResourceLoader.exists("res://assets/vo/%s_%d.ogg" % [k, i]), "voice %s %d" % [k, i]); ok(ResourceLoader.exists("res://assets/story/%s.webp" % q.pic) or OS.has_environment("NOART"), "picture " + q.pic); ok(not "|" in q.text, "marks left in " + k)
	for i in range(1, 16): ok(Db.t.lore.has("w%02d" % i), "page w%02d" % i)
	var all := ""; for k in Db.t.things: all += Db.t.things[k].letters
	for c in Way.TEXT.to_lower(): ok(c == " " or c in all, "letter %s can be learned" % c)
	ok(not Db.t.lore.values().any(func(l): return l.src in ["relic", "secret"] and "Tally" in l.text), "the word is kept back")
func story() -> void:
	for pickn in 2: # every scene, first answers then second
		var T := fresh(); for d in 45:
			T.sanity = 80.0; T.thing = {}; T.thing_day = 999; T.night_day = 999; Souls.day()
			for q in T.queue.duplicate():
				if q.k == "scene": var o := Souls.options(q); var r := Souls.choose(q, mini(pickn, o.size() - 1)); ok(r != "", "scene %s %d" % [q.id, q.i])
				T.queue.erase(q)
			T.day += 1
		for id in Db.t.souls: if id != "tam": ok(not Souls.who(id).is_empty(), id + " arrived"); ok(int(Souls.who(id).get("scene", 0)) == Souls.d(id).scenes.size(), "%s told all of it: %s" % [id, Souls.who(id).get("scene")])
		ok(Way.on() and Souls.flag("wed"), "the notebook and the wedding came on their own"); ok(T.met.size() == 8, "nobody arrives twice")
	var T := fresh(); for id in Db.t.souls: Souls.join(id)
	for id in Db.t.souls: # every death, every burial
		var v := Souls.who(id); TownSim.kill(v, "is dead."); if id == "osie": ok(not Souls.who(id).is_empty() and v.has("mute"), "the child lives, and is silent"); continue
		ok(Souls.who(id).is_empty() and Souls.dead(id) and Game.s.codex.has("s_" + id), id + " is gone and is remembered"); for i in 3: ok(Souls.bury(id, i) != "", "burial words")
		ok(T.queue.any(func(q): return q.k == "gone" and q.id == id), id + " waits to be buried")
	ok(T.toll > 80, "it costs you: %s" % T.toll); ok(Souls.bonus().size() == 1, "hands shake"); ok(Souls.state() != "", "and it is said"); Game.save(); ok(Game.load_game(), "saves and loads"); ok(Game.s.town.graves.size() == 8, "the dead are kept")
	var old := Game.s.duplicate(true); for k in ["met", "graves", "queue", "thing", "toll", "night_day", "flags", "way"]: old.town.erase(k)
	Game.s = Game.migrate(old); TownSim.end_day(); ok(Game.s.town.has("graves"), "an older save is brought up to date")
func way() -> void:
	for told in [true, false]:
		var T := fresh(); for id in ["maud", "ansel", "osie", "thorne", "jonah", "dov"]: Souls.join(id)
		ok(not Way.on(), "nothing until the notebook"); Way.start(); ok(Way.on(), "started"); ok(not Way.knock([1, 1, 1]), "no answer before the stakes")
		for b in Way.ROAD: ok(Way.wants_stake(b), "stake in " + b); Way.stake(b); ok(not Way.wants_stake(b), "only once")
		var g: Array = Way.ROAD.map(func(k): return Way.w().n[k]); ok(not Way.knock([g[1], g[0], g[2]]), "order matters"); ok(Way.knock(g), "it knocks back"); Game.save(); Game.load_game(); T = Game.s.town
		ok(not Way.ring([0, 0, 0, 0, 0]) or Way.w().tune == [0, 0, 0, 0, 0], "a wrong tune"); ok(Way.ring(Way.w().tune.duplicate()), "the right tune survives a save"); ok(not Way.readable(), "not readable yet")
		for k in ["caller", "grey", "counter"]: Way.hear(k)
		ok(Way.readable() and Way.read() == Way.TEXT, "read: " + Way.read()); Way.dig(0); ok(not Way.has("dug"), "the wrong grave"); Way.dig(3); ok(Way.has("dug"), "the right one"); ok(Way.ferry() != "" and Way.ferry() == "", "the ferryman says it once"); ok(Way.gate() and not Way.gate(), "the gate"); ok(Way.mile(), "the milestone"); ok(Way.ready(), "ready to be mourned")
		Souls.tell(told); T.thing_day = 999; T.night_day = 999; for d in 13: T.day += 1; Souls.day(); T.queue.clear()
		ok(Souls.who("tam").is_empty() != told, "Tam comes back only if she is told"); ok(Souls.who("maud").is_empty() != told, "and if she isn't, she never knows")
		var v := Souls.who("dov"); v.close = 90.0; ok(Way.mourners().has(v), "somebody it would break"); Way.die(v); ok(Way.road_open() and not Way.ready(), "the road is straight"); Way.walk(); ok(Way.has("done") and not Way.road_open() and v.close < 90, "and it isn't, and they can't look at you"); ok(Way.margin().size() > 3, "margins"); ok(Souls.bonus().any(func(b): return b.has("hp")), "you keep something")
		Game.fall(); ok(Game.s.codex.has("w12") and not Way.on(), "only the Codex outlives Ashwick")
func night() -> void:
	var T := fresh(); for i in 6: TownSim.add_survivor()
	var r := Night.stay_in(); ok(r[0].size() + r[1].size() == 3, "three were outside")
	for id in ["maud", "osie", "bess", "dov"]: Souls.join(id)
	for k in ["caller", "grey", "counter"]: # listening, sitting up, and doing nothing
		var v: Dictionary = Souls.who({"caller": "maud", "grey": "bess", "counter": "dov"}[k]); T.thing = {"k": k, "who": v.soul, "since": 1}; v.hold = 50.0; T.hours = 3; ok(Souls.listen(v) != "" and Way.w().heard.has(k) and v.hold > 60, "listening costs"); ok(Souls.sit_up(v) != "" and v.hold < 40, "sitting up helps"); v.hold = 99.0; v.close = 0.0; T.thing = {"k": k, "who": v.soul, "since": 1}
		T.day = 30; Souls._thing(); ok(not v in TownSim.ppl(), "%s was lost to %s" % [v.soul, k])
func press(m, want := "") -> bool: ## the first button on whatever is open, or the one that says this
	var p = top(m); if p == null: return false
	for b: Button in p.find_children("*", "Button", true, false): if not b.disabled and b.is_visible_in_tree() and (want == "" or b.text == want or want.length() > 1 and want in b.text): b.pressed.emit(); return true
	return false
func top(m): ## whatever is in front
	var C: Array = m.ui.get_children(); C.reverse(); for c in C: if c is ColorRect and not c.is_queued_for_deletion() and c.get_child_count() > 0: return c
	return m.panel if m.panel and not m.panel.is_queued_for_deletion() else null
func shut(m) -> void:
	while top(m) != null and top(m) != m.panel: top(m).free()
	if m.panel: m.close_panel()
func screens() -> void:
	var T := fresh(); T.buildings.well = 1; T.buildings.stage = 1; T.buildings.graveyard = 1; T.buildings.bunkhouse = 2; T.hours = 3
	var m = load("res://core/main.tscn").instantiate(); add_child(m); await get_tree().process_frame; m.town(); await get_tree().process_frame
	for id in ["maud", "osie", "ansel", "thorne", "jonah", "bess", "dov", "vey"]: T.queue.append({"k": "come", "id": id})
	T.thing = {"k": "caller", "who": "maud", "since": 1}
	var guard := 0; var kinds := {}; T.duties = []; T.pending = {}; Leaders.t().told_seats = Db.t.seats.keys()
	for id in ["maud", "osie", "ansel", "thorne", "jonah", "bess", "dov", "vey"]: Souls.join(id)
	T.queue = T.queue.filter(func(q): return q.k != "come") + [{"k": "come", "id": "maud"}, {"k": "scene", "id": "thorne", "i": 0}, {"k": "visit"}, {"k": "cut", "id": "note"}, {"k": "tell"}, {"k": "mute", "id": "osie"}]; TownSim.kill(Souls.who("jonah"), "is dead.")
	shut(m)
	m.town_next()
	while guard < 80 and (top(m) or not T.queue.is_empty()):
		guard += 1; if not T.queue.is_empty(): kinds[T.queue[0].k] = 1
		await get_tree().process_frame; if not press(m): m.town_next()
	ok(guard < 80, "every page can be closed"); ok(kinds.size() == 7, "seven kinds of page: %s" % [kinds.keys()]); ok(T.graves.size() >= 1 and T.graves[0].said != "", "words were said for Jonah")
	for v in TownSim.ppl(): m.talk(v); await get_tree().process_frame; shut(m)
	T.hours = 3; m.talk(Souls.who("thorne")); await get_tree().process_frame; ok(press(m, "Sit with"), "can sit with somebody"); ok(T.hours == 2, "and it takes an hour"); shut(m)
	m.tale.chair(T.graves[0]); await get_tree().process_frame; ok(top(m) != null, "their place"); shut(m)
	Way.start(); T.queue.clear(); for b in Way.ROAD: Way.stake(b)
	m.enter("well"); await get_tree().process_frame; ok(press(m, "Knock"), "the lid"); shut(m); Way.knock(Way.ROAD.map(func(k): return Way.w().n[k])); m.enter("stage"); await get_tree().process_frame
	for i in Way.w().tune.duplicate(): press(m, str(int(i) + 1))
	await get_tree().create_timer(1.3).timeout; ok(Way.has("rung"), "played on the bells"); shut(m); m.enter("graveyard"); await get_tree().process_frame; ok(press(m, "Tam Pell"), "his stone"); await get_tree().process_frame; ok(press(m, "Dig"), "dig"); ok(Way.has("dug"), "dug"); shut(m); T.queue.clear()
	for k in ["caller", "grey", "counter"]: Way.hear(k)
	Way.ferry(); Way.gate(); Way.mile(); Souls.who("dov").close = 90.0; m.enter("graveyard"); await get_tree().process_frame; ok(press(m, "own name"), "your own"); await get_tree().process_frame; ok(press(m, "Dov"), "who would find you"); await get_tree().process_frame; ok(Way.road_open(), "buried"); shut(m)
	m.enter("you"); m.town_panel("codex"); m.sel = "note"; m.again(); await get_tree().process_frame; ok(top(m) != null, "notebook opens"); shut(m); T.queue.clear()
	for brave in [true, false]: # a good night, and one where you stand still
		for i in 5: TownSim.add_survivor()
		m.hub.people(); m.start_night(); var n: Night = m.hub.nw; ok(n != null and n.out.size() >= 3, "people are outside"); var had := TownSim.ppl().size(); var st := 0
		while not n.over and st < 1700:
			st += 1; if brave:
				var to := Vector3.INF; var led := n.out.filter(func(o): return o.st == 1); var w := n.out.filter(func(o): return o.st == 0)
				if not led.is_empty(): to = n.near_door(m.hub.pos).p
				elif not w.is_empty(): to = w[0].p
				if to != Vector3.INF and to.distance_to(m.hub.pos) > 0.4: var q: Vector3 = m.hub.pos + (to - m.hub.pos).normalized() * 6.4 * 0.05; var c = m.hub.forest.push(q.x, q.z, 0.5); m.hub.pos = Vector3(c.x, 0, c.y)
			n.tick(0.05)
		print("night, %s: %.0f s, %d in, %d not, oil %.0f, town %d to %d" % ["looking" if brave else "standing still", n.t, n.safe.size(), n.gone.size(), n.oil, had, TownSim.ppl().size()]); ok(n.over, "morning comes"); ok(n.safe.size() + n.gone.size() == n.out.size(), "everyone is accounted for")
		await get_tree().create_timer(1.9).timeout; ok(m.hub != null and m.hub.nw == null and top(m) != null, "back in the town"); shut(m)
		T.queue.clear()
	m.queue_free()
