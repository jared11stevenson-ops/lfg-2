extends Node
## Rules tests. godot --headless res://tests/logic.tscn
var bad := 0; var n := 0
func ok(c: bool, m: String) -> void: n += 1; if not c: bad += 1; print("FAIL ", m)
func _ready() -> void:
	Game.save_path = "user://logic.save"; Game.new_game(); var T := Db.t
	# content counts from the spec
	ok(T.classes.size() == 10, "10 classes"); ok(T.traits.size() >= 30, "30 traits"); ok(T.survivor_skills.size() >= 40, "40 skills"); ok(T.flaws.size() >= 25, "25 flaws"); ok(T.secrets.size() >= 25, "25 secrets"); ok(T.buildings.size() == 16, "16 buildings"); ok(T.bosses.size() == 6 and T.biomes.size() == 3 and T.town_events.size() >= 28 and T.omens.size() >= 36, "content counts"); ok(T.trees.mastery.size() == 30, "mastery 30")
	kits()
	for c in T.classes: ok(T.trees[c].size() == 77, c + " tree"); ok(T.classes[c].weapons.size() == 3 and T.classes[c].skills.size() == 3 and T.classes[c].paths.size() == 2, c + " kit"); for s in T.classes[c].skills + [T.classes[c].ult]: ok(T.skills.has(s), s)
	for e in T.enemies: ok(ResourceLoader.exists(Models.path(T.enemies[e].model)), "model " + e); ok(T.enemies[e].tier != "fodder" or Models.mesh(T.enemies[e].model).get_faces().size() / 3 < 1000, "fodder tris " + e)
	for b in T.biomes: for x in T.biomes[b].fodder + T.biomes[b].elites: ok(T.enemies.has(x), b + " " + x)
	for b in T.bosses: ok(T.bosses[b].phases.size() == 3 and T.resources.has(T.bosses[b].unique), "boss " + b)
	for b in T.biomes: ok(T.biomes[b].minis.size() == 2 and T.biomes[b].minis.all(func(k): return T.enemies[k].has("mini") and T.enemies[k].attacks2.size() > 1), "minis " + b)
	for u in T.items: for k in T.items[u].traits: ok(T.traits.has(k), "item trait %s %s" % [u, k])
	pacing(); looks()
	for b in T.nodes: if not T.nodes[b].has("event"): ok(ResourceLoader.exists(Models.path(b)), "node " + b)
	# example pack
	var o7 := Game.migrate({"v": 7, "cls": "judge", "town": TownSim.fresh(), "heroes": {"judge": {"level": 14, "path": 1, "nodes": {"m_0": 2, "s1_0": 1}}}}); ok(o7.heroes.judge.nodes.is_empty() and o7.heroes.judge.path == 1 and o7.heroes.judge.stance == -1 and o7.get("refund", false), "a 2.2 save gets its points back and keeps its Path")
	for e: String in T.enemies: # a horde creature must face outward: the engine wants triangles wound against their normals
		var cr := Models.crowd(e)
		if cr.is_empty(): continue
		var a: Array = cr.mesh.surface_get_arrays(0); var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var good := 0
		for i in range(0, ix.size(), 3): var p: Vector3 = a[Mesh.ARRAY_VERTEX][ix[i]]; good += int((a[Mesh.ARRAY_VERTEX][ix[i + 2]] - p).cross(a[Mesh.ARRAY_VERTEX][ix[i + 1]] - p).dot(a[Mesh.ARRAY_NORMAL][ix[i]]) >= 0)
		ok(good > ix.size() / 3 * 0.8, "%s is drawn inside out" % e)
	ok(T.enemies.has("husk") and "husk" in T.biomes.pines.fodder and T.lore.has("ex01") and T.items.has("wickkeeper"), "example pack merged"); ok(Db.version() == "2.7.1", "version"); ok(Game.make_unique("wickkeeper", 5).traits.has("burn"), "unique item")
	# heroes
	for c in T.classes:
		Game.pick_class(c); var h := Game.hero(); var p0: float = Game.stats().power; h.level = 30; ok(Game.points() >= 58, "points"); var k := 0
		for i in 60: for nd in T.trees[c]: if Game.learn(c, nd): k += 1
		ok(k == Game.spent() and Game.points() == 0, "learn " + c); ok(Game.stats().power > p0, "power grows"); Game.s.res.gold = 9999; Game.s.res.herbs = 99; ok(Game.respec() and h.nodes.is_empty(), "respec")
		for i in 40: var it := Game.make_item(20, i % 6, c); ok(it.traits.size() == int(T.rarity[str(i % 6)].traits), "traits"); Game.give(it); if it.slot != "weapon" or it.base in Game.cls().weapons: Game.equip(it)
		var st := Game.stats(); ok(is_finite(st.power) and st.max_hp > 100, "stats " + c)
	ok(Game.s.inv.size() <= 121, "pack cap"); h_xp()
	# save round trip and old versions
	TownSim.start(); Game.save(); var before := JSON.stringify(Game.s.town); ok(Game.load_game() and JSON.parse_string(before) == JSON.parse_string(JSON.stringify(Game.s.town)), "save round trip"); ok(Game.equip_ok(), "equip after load")
	var old := {"v": 1, "cls": "judge", "heroes": {"judge": {"level": 3, "xp": 0, "nodes": ["gone_node"], "path": -1, "equip": {}}}, "inv": [], "res": {"food": 5}, "future_key": 7}; var m := Game.migrate(old); ok(m.v == Game.V and m.has("town") and m.has("codex") and m.heroes.judge.nodes.is_empty() and m.get("refund", false) and m.future_key == 7, "migrate v1")
	var f := FileAccess.open(Game.save_path, FileAccess.WRITE); f.store_string("{broken"); f.close(); ok(Game.load_game(), "falls back to backup")
	quality(); Game.pick_class("judge"); for i in 20: Game.give(Game.make_item(10, i % 5, "judge"))
	Game.wear_best(); ok(Game.wear_best() == 0 and Game.equip_ok(), "wear best settles")
	town(); _leaders(); print("LOGIC %d checks, %d failed" % [n, bad]); get_tree().quit(bad)
func quality() -> void: # the resolution tuner must drop, recover and settle
	var M := preload("res://core/main.gd"); var q := [1.0, 0, 1.0]; for i in 10: q = M.tune(30, q[0], q[1], q[2])
	ok(is_equal_approx(q[0], 0.75), "tuner floor"); for i in 200: q = M.tune(60, q[0], q[1], q[2])
	ok(is_equal_approx(q[0], q[2]), "tuner recovers"); q = [1.0, 0, 1.0]; var flips := 0; for i in 400: var o: float = q[0]; q = M.tune(60.0 if q[0] <= 0.8 else 45.0, q[0], q[1], q[2]); if i > 200 and o != q[0]: flips += 1
	ok(flips == 0, "tuner settles, %d flips" % flips)
func pacing() -> void: # no skill may be finished early, and choices must exclude each other
	Game.pick_class("judge"); var h := Game.hero(); h.level = 4; for i in 9: for k in Db.t.trees.judge: Game.learn("judge", k)
	ok(Game.rank("s1_0") <= 2 and Game.rank("s1_4") == 0 and Game.points() == 0, "level 4 is only a start"); h.level = 30; h.nodes = {"s1_0": 4, "s1_1": 3}; ok(Game.learn("judge", "s1_4") and not Game.learn("judge", "s1_5"), "forks exclude"); ok(Game.stats().s1_dmg > 0.29, "ranks add up"); h.nodes = {}; h.level = 1; Game.s.heroes.erase("judge")
func looks() -> void: # every picture the menus ask for exists
	for r in Db.t.resources: ok(Kit.tex(Kit.RES_PIC.get(r, r)) != null, "picture " + r)
	for w in Db.t.weapons: ok(Kit.tex(w) != null, "picture " + w)
	for sl in Game.SLOTS: ok(sl == "weapon" or Kit.tex("i_" + sl) != null, "picture " + sl)
	for b in Db.t.buildings: ok(Kit.tex(Db.t.buildings[b].model) != null, "picture " + b)
	for c in Db.t.classes: ok(Kit.tex("h_" + Db.t.classes[c].model) != null, "face " + c)
func h_xp() -> void: Game.pick_class("nazarite"); var h := Game.hero(); h.level = 1; h.xp = 0; Game.gain_xp(1e7); ok(h.level == Game.CAP, "level cap")
func town() -> void:
	# managed town grows; neglected town collapses into cults, rogues, rivals
	var stat := {"rivals": 0, "cults": 0, "end_pop": 0, "min_san": 100.0}; var idle := []
	for run in 8:
		Game.new_game(); Game.pick_class("judge"); TownSim.start(); var t: Dictionary = Game.s.town
		for d in 60:
			if P_count() < 24:
				TownSim.add_survivor(); if d % 2 == 0: TownSim.add_survivor()
			for k in ["wood", "stone", "iron", "cloth", "herbs", "gold", "food", "water", "seeds"]: Game.add(k, 22)
			var jobs := ["farmer", "water", "preacher", "healer", "farmer", "brewer", "hunter", "gravedigger", "farmer", "guard", "water", "musician", "cook"]; var P := TownSim.ppl(); for i in P.size(): P[i].job = jobs[i % jobs.size()]
			for b in T_order(): TownSim.build(b)
			if t.cult.found:
				for v in TownSim.ppl().filter(func(v): return v.cult): TownSim.deal(v, "convert")
			if run < 6: for c in TownWork.open().slice(0, 3): TownWork.perform(c)
			TownSim.end_day(); inv(t)
		if run >= 6: idle.append(int(t.sanity)); ok(P_count() >= 2, "a town whose keeper skips every duty for 60 days suffers but is not wiped out: sanity %d pop %d" % [t.sanity, P_count()]); continue
		ok(t.sanity > 45 and P_count() > 14, "managed town thrives: sanity %d pop %d day %d" % [t.sanity, P_count(), t.day]); print("managed: sanity %d pop %d level %d rivals %d" % [t.sanity, P_count(), t.level, t.rivals.size()]); ok(t.level >= 4, "town level %d" % t.level)
		Game.new_game(); Game.pick_class("judge"); TownSim.start(); t = Game.s.town
		for i in 16: TownSim.add_survivor()
		for d in 30: TownSim.end_day(); inv(t); stat.min_san = minf(stat.min_san, t.sanity); if t.cult.on: stat.cults += 1
		stat.rivals += t.rivals.size(); stat.end_pop += P_count()
	ok(stat.rivals > 0, "rogues found towns"); ok(stat.cults > 0, "cults appear"); ok(stat.min_san < 15, "neglect breaks the town"); print("neglected x6: ", stat, " no duties done: ", idle)
	Game.new_game(); Game.pick_class("judge"); TownSim.start(); for i in 6: TownSim.add_survivor()
	var v: Dictionary = TownSim.ppl()[0]; v.cult = true; for h in ["convert", "execute", "exile"]: TownSim.deal(TownSim.ppl()[0], h)
	var R: Array = Game.s.town.rivals; ok(R.size() == 1, "exile founds a town"); Game.s.res.food = 50; Game.s.res.gold = 200; var g: float = R[0].grudge; TownSim.rival_act(R[0], "gift"); ok(R[0].grudge < g, "gift lowers grudge"); TownSim.rival_act(R[0], "trade"); var pc := P_count(); TownSim.rival_act(R[0], "rejoin"); ok(R.is_empty() and P_count() > pc, "rejoin")
	for s in Db.t.secrets: var o := TownSim.make(); o.secret = s; TownSim.ppl().append(o); TownSim.reveal(o); ok(o.known, "secret " + s)
	TownSim.siege_result(true); TownSim.siege_result(false); inv(Game.s.town)
	var seen := {} # every option of every town event, both ways a gamble can go
	for id in Db.t.town_events: for i in Db.t.town_events[id].opts.size(): for k in 4:
		Game.new_game(); Game.pick_class("judge"); TownSim.start(); for j in 5: TownSim.add_survivor()
		for q in Db.t.resources: Game.s.res[q] = 60
		Game.s.town.rivals = []; TownSim.go_rogue(TownSim.ppl()[4], 40, true); if Game.s.town.rivals.is_empty(): continue
		var P := TownSim.ppl(); var c := {"id": id, "a": P[0].id, "b": P[1].id, "r": Game.s.town.rivals[0].name}; ok(TownEvents.valid(c), "event valid " + id); var tx: String = TownEvents.fill(Db.t.town_events[id].text + Db.t.town_events[id].title + Db.t.town_events[id].opts[i].label, c); ok(not tx.contains("{"), "names filled " + id)
		var line := TownEvents.choose(c, i); ok(line != "" and not line.contains("{"), "event %s option %d says something" % [id, i]); ok(not Game.s.town.has("pending"), "event cleared"); inv(Game.s.town)
	Game.new_game(); Game.pick_class("judge"); TownSim.start(); for d in 60:
		for q in ["food", "water"]: Game.s.res[q] = 90
		for c in TownWork.open().slice(0, 3): TownWork.perform(c)
		if P_count() < 6: TownSim.add_survivor()
		TownSim.end_day(); var c: Dictionary = Game.s.town.get("pending", {}); if not c.is_empty(): ok(TownEvents.valid(c), "rolled event valid"); seen[c.id] = 1; TownEvents.choose(c, Game.rng.randi() % Db.t.town_events[c.id].opts.size())
		for q in TownSim.ppl(): ok(TownEvents.talk(q) != "", "talk")
	ok(seen.size() >= 9, "events vary (%d kinds in 60 days)" % seen.size()); print("events seen in 60 days: ", seen.keys())
	_promises(Db.t)
func _leaders() -> void: var n0 := n; _seats(); print("leader checks %d" % (n - n0))
func _seats() -> void: ## every way of running every seat, every argument both ways, and a town that outlives its leaders
	Game.new_game(); Game.pick_class("nazarite"); TownSim.start(); var T: Dictionary = Game.s.town; for i in 11: TownSim.ppl().append(TownSim.make())
	for b in T_order(): T.buildings[b] = 1
	ok(Leaders.open_seats().size() == 5, "five seats open at %d" % P_count()); T.rivals = [{"name": "Gall", "leader": TownSim.make(), "grudge": 30.0, "pop": 4, "strength": 1, "ang": 0.0, "last": "", "ask": ""}]
	for f in Db.t.flaws: ok(Db.t.tempers.has(f), "no temper for " + f)
	for k in Db.t.seats:
		ok(Kit.glyph(Db.t.seats[k].icon) != null, "no mark for " + k); ok(Db.t.buildings.has(Db.t.seats[k].at), "seat stands nowhere: " + k)
		for f in Db.t.flaws:
			for r in ["mood", "food"]: Game.add("food", 200)
			T.sanity = 70.0; T.cult = {"on": false, "power": 0.0, "found": false}; var v := TownSim.make(); v.flaw = f; TownSim.ppl().append(v); ok(Leaders.appoint(k, v) != "" and Leaders.seat_of(v) == k, "could not appoint %s %s" % [f, k]); ok(v.job in Db.t.seats[k].jobs, "wrong job %s %s" % [k, v.job])
			for i in 3: if Leaders.all().has(k): T.day += 13; T.acts = []; ok(Leaders.act(k) and T.acts[0].log != "" and not "{" in T.acts[0].log, "act %s %s" % [k, f])
			if Leaders.all().has(k): ok(Leaders.all()[k].known and Leaders.all()[k].last != "", "their way is seen: %s %s" % [k, f])
			if Leaders.all().has(k): Leaders.all()[k].trust = 90.0; ok(Leaders.bonus().size() > 0 and Game.stats().max_hp > 0, "perk " + k); ok(Leaders.praise(k) != "" and Leaders.warn(k) == "", "one word a day"); ok(Leaders.dismiss(k) != "", "dismiss " + k)
			for q in TownSim.ppl(): q.health = 100.0; q.sanity = 70.0
			TownSim.ppl().erase(v); while P_count() < 14: TownSim.ppl().append(TownSim.make())
			while P_count() > 18: TownSim.ppl().pop_back()
	for s in Db.t.twists: ok(Db.t.secrets.has(s), "twist for nobody: " + s)
	for x in Db.t.council:
		var d: Dictionary = Db.t.council[x]
		for i in 2:
			for k in Game.s.res: Game.s.res[k] = 200
			T.bodies = 2; var a := TownSim.make(); var b := TownSim.make(); TownSim.ppl().append(a); TownSim.ppl().append(b); Leaders.all().clear(); Leaders.appoint(d.a, a); Leaders.appoint(d.b, b); ok(Leaders.fits(x), "cannot argue about " + x)
			var q := {"id": x, "a": a.id, "b": b.id}; if d.when.has("rival"): q.r = "Gall"
			T.later = []; T.quarrel = q; ok(Leaders.can_back(q, i), "cannot afford " + x); var l := Leaders.settle(q, i); ok(l != "" and not "{" in l and not T.has("quarrel"), "argument %s %d" % [x, i]); ok(Leaders.all()[[d.a, d.b][i]].trust > Leaders.all()[[d.a, d.b][1 - i]].trust, "the loser remembers")
			ok(T.later.size() == 1, "no aftermath " + x); T.day += 5; T.acts = []; Leaders._after(); ok(T.later.is_empty() and T.acts.size() == 1 and not "{" in T.acts[0].log, "aftermath " + x)
			for w in [a, b]: TownSim.ppl().erase(w)
	Leaders.all().clear(); var z: Dictionary = TownSim.ppl()[0]; z.sore = 0; Leaders.appoint("sheriff", z); TownSim.kill(z, "died."); ok(Leaders.n("safe") == 0 and Leaders.who("sheriff").is_empty(), "the dead do not keep order"); TownSim.end_day(); ok(not Leaders.all().has("sheriff"), "empty chair cleared")
	z = TownSim.ppl()[0]; z.sore = 0; Leaders.appoint("steward", z); Game.save(); Game.load_game(); ok(int(Leaders.who("steward").get("id", -1)) == int(z.id), "leaders survive a save"); Game.s.town.erase("leaders"); Game.s.town.erase("later"); ok(Leaders.all().is_empty() and Leaders.quarrel().is_empty(), "old saves have none")
func _promises(T: Dictionary) -> void:
	for id in T.quests: # both ends of every promise, and every way to let somebody down
		var Q: Dictionary = T.quests[id]; ok(Q.ends.size() == 2 and Q.kind in ["bury", "find", "revenge", "keep", "face", "vigil"], "quest " + id); ok(Q.kind != "face" or T.enemies.has(Q.foe), "its foe"); ok(ResourceLoader.exists("res://assets/models/%s.glb" % Q.prop), "its place")
		for e in 2:
			Game.new_game(); Game.pick_class("judge"); TownSim.start(); Game.s.town.day = 9; var q := Promises.roll(true); ok(not q.is_empty() and not q.on, "somebody asks"); if q.is_empty(): continue
			q.id = id; var v := Promises.who(q); for s in [Q.ask, Q.here, Q.won, Q.ends[e].label, Q.ends[e].text, Q.ends[e].gift.name, Q.ends[e].gift.desc]: ok(not Promises.fill(s, q).contains("{"), "text " + id)
			Promises.accept(q); ok(Promises.on().size() == 1, "promised"); var g: Dictionary = Q.ends[e].gift; for k in g.get("hero", {}): ok(k in ["dmg", "regen", "armor", "res_gain", "crit", "loot", "cdr", "speed", "xp"], "stat " + k)
			var s0: Dictionary = Game.stats(); var sf := TownSim.safety(); var cl := House.close(v); Promises.keep(q, e); ok(v.gift[0] == id and House.close(v) > cl, "kept"); var s1: Dictionary = Game.stats()
			if g.has("hero"): ok(s1.hash() != s0.hash(), "%s changes the hero" % id)
			if g.has("safety"): ok(TownSim.safety() > sf, "safer")
			if g.has("road"): ok(Company.aid_of(v).hash() != T.aids[T.survivor_skills[v.skill].job].hash(), "a better companion")
			if g.has("day"): for k in g.day: var r0 := Game.res(k); Promises.day(); ok(Game.res(k) >= mini(r0 + 1, Game.res(k)) and T.resources.has(k), "brings " + k)
			TownSim.end_day(); inv(Game.s.town)
	for i in 80:
		Game.new_game(); Game.pick_class("judge"); TownSim.start(); for j in 4: TownSim.add_survivor()
		Game.s.town.day = 9; var q := Promises.roll(true); var v := Promises.who(q)
		if i % 3 == 0: ok(Promises.refuse(q) != "", "refused")
		elif i % 3 == 1: Promises.accept(q); q.due = 3; Promises.day(); ok(not q in Promises.L(), "too late")
		else: Promises.accept(q); TownSim.kill(v, "died."); Promises.day(); ok(not q in Promises.L(), "nobody left to keep it to")
		inv(Game.s.town)
	Game.new_game(); Game.pick_class("judge"); TownSim.start(); ok(not Wagon.open() and not Wagon.build(), "the long road waits"); for k in ["choir", "ferry", "stag"]: Game.s.stats.get_or_add("slain", {})[k] = 1
	for k in T.resources: Game.s.res[k] = 900
	for i in 3: ok(Wagon.build(), "wagon %d" % i)
	ok(not Wagon.build() and Wagon.lv() == 3, "that is the ark")
func T_order() -> Array: return ["bunkhouse", "well", "farm", "storehouse", "chapel", "tavern", "graveyard", "infirmary", "walls", "stage", "kitchen"]
func P_count() -> int: return TownSim.ppl().size()
func inv(t: Dictionary) -> void:
	ok(t.sanity >= 0 and t.sanity <= 100 and t.bodies >= 0, "town bounds"); for k in Game.s.res: ok(Game.s.res[k] >= 0, "res " + k)
	for v in TownSim.ppl(): ok(v.sanity >= 0 and v.sanity <= 100 and v.health <= 100, "person bounds %s %s" % [v.sanity, v.health])
func kits() -> void: # six skills and two Ultimates to choose from; nothing carried twice, early, or in the wrong place
	var was: String = Game.s.cls; var kinds := {}
	for c in Db.t.classes:
		Game.pick_class(c); var h := Game.hero(); var lv = h.level; h.erase("kit"); h.level = 1; var P := Game.pool(); ok(P.size() == 8 and P.all(func(x): return Db.t.skills.has(x)), c + " has eight skills")
		for x in P: ok(ResourceLoader.exists("res://assets/glyph/sk_%s.png" % x), "picture for " + x)
		for x in P.slice(4): var k: String = Db.t.skills[x].kind; kinds[k] = kinds.get(k, 0) + 1
		ok(Game.kit() == [1, 2, 3, 4], "starts with the first four"); ok(not Game.carry(0, 5), "too early"); h.level = 14; ok(Game.carry(0, 5) and Game.kit() == [5, 2, 3, 4], "carries a new one"); ok(Game.carry(1, 5) and Game.kit() == [2, 5, 3, 4], "changes places")
		ok(not Game.carry(0, 8) and not Game.carry(3, 1), "Ultimates keep to their own button"); ok(Game.carry(3, 8) and Game.kit()[3] == 8, "second Ultimate"); h.level = 5; ok(Game.kit() == [1, 2, 3, 4], "locked skills fall back"); h.level = 14
		var sets := {}; for a in [1, 2, 3, 5, 6, 7]: for b in [1, 2, 3, 5, 6, 7]: for d in [1, 2, 3, 5, 6, 7]: for u in [4, 8]: for q in 3: if a < b and b < d: h.kit = [a, b, d, u]; h.stance = q; if Game.kit() == h.kit: sets["%d%d%d%d%d" % [a, b, d, u, q]] = 1
		ok(sets.size() >= 100, "%s can be played %d ways" % [c, sets.size()]); h.kit = [5.0, 2.0, 3.0, 8.0]; ok(Game.kit() == [5, 2, 3, 8], "kit survives a save"); h.erase("kit"); h.erase("stance"); h.level = lv
	print("kinds of new skill: ", kinds.size()); if was != "": Game.pick_class(was)
