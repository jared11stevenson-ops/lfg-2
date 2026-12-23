class_name Quest extends RefCounted
## The forest half of a promise (town/promises.gd): a place, a fight of its own kind and a choice. Runs as an event, so the loot timer waits.
var run: Run; var q := {}; var d := {}; var p := Vector3.ZERO; var kind := ""; var t := 0.0; var light := 100.0; var age := 0.0; var at_ := 0; var marks: Array = []; var foes: Array = []; var asker: Actor = null; var need := 0; var k0 := 0; var node := {}; var lines: Array = []; var candle: OmniLight3D; var live := false; var ending := false
func place() -> void: ## the oldest promise that belongs to this forest
	if run.mode != "forest": return
	var Q := Promises.on().filter(func(x): return x.biome == run.bid and not Promises.who(x).is_empty()); if Q.is_empty(): return
	Q.sort_custom(func(a, b): return a.due < b.due); q = Q[0]; d = Promises.d(q); kind = d.kind; p = run.forest._free(44); node = {"k": "ev_quest", "p": p, "done": false, "node": null}; run.forest.nodes.append(node)
	run.forest.prop(d.prop, p + Vector3(0, 0, -2.0), 0, 0.8); candle = Flicker.make(Color("ffd890"), 3.2, 9.0); candle.position = p + Vector3(0, 1.5, -0.6); run.add_child(candle); var v := Promises.who(q)
	if run.co.v.is_empty() or run.co.v.id != v.id: asker = Actor.new(); run.add_child(asker); asker.setup("villager%d" % (int(v.look) % 4), 1.0); asker.param("tint", Color.from_hsv(v.tint, 0.12, 1.0)); asker.position = p + Vector3(-1.8, 0, -0.6)
func txt(s: String) -> String: return Promises.fill(s, q)
func start() -> void:
	live = true; age = 0; k0 = run.kills; run.say(txt(d.here)); run.crowd.flee = kind == "find"; var ev := run.ev
	match kind:
		"bury": t = 30; ev.left = 95; if asker: asker.act("cast", 30.0)
		"vigil": t = 28; light = 100; ev.left = 110
		"find":
			at_ = 0; marks.clear(); var c := p; var a := randf() * TAU
			for i in 3:
				a += randf_range(-0.7, 0.7); var n := c + Vector3(sin(a), 0, cos(a)) * randf_range(15, 20); if absf(n.x) > 105 or absf(n.z) > 105: a += PI; n = c + Vector3(sin(a), 0, cos(a)) * 17
				var u := run.forest.push(n.x, n.z, 1.2); c = Vector3(u.x, 0, u.y); marks.append(c); run.forest.prop("cloth" if i < 2 else "cage", c, 0, 0.0); run.fx.beam(c, 0.4, 7, Color(1, 0.85, 0.5), 1.0)
		"revenge": ev.left = 26; var f := _foe("captain", 0.75); f.set_meta("yield", true)
		"keep": ev.left = 45; for i in 2: _foe(run.biome.elites.pick_random(), 0.8, Vector3(5 - 10 * i, 0, 3))
		"face": ev.left = 34; _foe(d.foe, 1.7)
func _foe(id: String, m: float, o := Vector3(0, 0, 5)) -> Foe: var f := run._foe(id, p + o); f.max_hp *= m; f.hp = f.max_hp; run.foes.append(f); foes.append(f); return f
func goal() -> Vector3:
	if kind == "find" and at_ < 3: return marks[at_]
	var r := 4.0 if kind == "vigil" else 8.0; return p if kind in ["bury", "vigil"] and run.hero.pos.distance_to(p) > r else Vector3.INF
func status() -> String:
	match kind:
		"bury": return txt("Guard {a}  %d" % ceili(t)) if run.hero.pos.distance_to(p) < 10 else txt("Go back to {a}  %d" % ceili(t))
		"vigil": return "Candle %d%%   %d" % [ceili(light), ceili(t)]
		"find": return "Follow the signs  %d of 3" % at_ if at_ < 3 else "Cut them free  %d" % maxi(0, need - (run.kills - k0))
		"revenge": return txt("Bring {o} to their knees")
		"keep": return "Clear the ruin  %d" % up()
		"face": return "End it"
	return ""
func up() -> int: return foes.filter(func(f): return is_instance_valid(f) and not f.dead).size()
func yielded(f: Foe) -> void: ## beaten, and still breathing
	if ending: return
	f.set_meta("calm", true); f.cur = {}; f.dash = 0; f.ac.moving = false; f.ac.busy = 0; f.ac.play("idle"); won()
func tick(d2: float) -> void:
	if not live or ending: return
	age += d2; var h := run.hero; var ev := run.ev; var pool: Array = run.biome.fodder; ev.p = p; candle.light_energy = candle.base
	match kind:
		"bury":
			ev.spawn(pool, 6.5, d2, 55); if h.pos.distance_to(p) < 10: t -= d2
			if t <= 14 and foes.is_empty(): _foe(run.biome.elites.pick_random(), 0.6, Vector3(12, 0, 4))
			if t <= 0: won()
		"vigil":
			ev.spawn(pool, 7.5, d2, 60); var near := h.pos.distance_to(p) < 5.5; light = clampf(light + d2 * (7.0 if near else -11.0), 0, 100); t -= d2 if near else 0.0; candle.base = 1.0 + light * 0.035; if int(run.time * 2) != int((run.time - d2) * 2): run.fx._q(p, 0, 5.5, 5.5, Color(1, 0.8, 0.4) * (0.2 + light * 0.004), 0.55, 1)
			if light <= 0: lost("The candle goes out")
			elif t <= 0: won()
		"find":
			if at_ < 3:
				if h.pos.distance_to(marks[at_]) < 3.0:
					run.hud.toast(d.clues[at_], Color("ffd8a0")); Sfx.play("pickup", 0); at_ += 1; age = 0
					if at_ == 3: p = marks[2]; ev.p = p; ev.left = 60; need = 42; k0 = run.kills; run.crowd.flee = false; run.say(d.ring); run.fx.ring(p, 14, Color(0.8, 0.2, 0.15), 0.8); Sfx.play("howl", 0); if asker: asker.position = p + Vector3(-1.5, 0, 1)
			else: ev.spawn(pool, 16, d2, 60); if run.kills - k0 >= need or ev.left <= 0 and run.crowd.alive == 0: won()
		"revenge": ev.spawn(["rogue", "rogue", "rogue_archer"], 9, d2, 26); if up() == 0: won()
		_: ev.spawn(pool, 5, d2, 40); if up() == 0: won()
	if live and not ending and age > (150 if kind == "find" and at_ < 3 else 100): lost("It took too long")
func won() -> void:
	ending = true; run.crowd.flee = true; run.hazards.clear(); run.eshots.clear(); run.slow = 0.5; Sfx.play("holy", 0); run.fx.ring(p, 9, Color(1, 0.85, 0.5), 0.9); run.ev.done.append("ev_quest:" + q.id)
	run.later(0.5, func(): run.ask(d.name, txt(d.won), d.ends.map(func(e): return [txt(e.label), txt(e.gift.name), txt(e.gift.desc)]), _end))
func _end(i: int) -> void:
	var e: Dictionary = d.ends[i]; run.say(txt(e.text)); lines.append("You kept your promise to %s." % Promises.who(q).name); var asks := Promises.who(q)
	for f in foes: if is_instance_valid(f) and not f.dead: f.dead = true; run.fx.burst(f.pos + Vector3.UP, Color(0.7, 0.1, 0.08) if i == 0 else Color(0.6, 0.6, 0.6), 18, 7); f.queue_free()
	if d.has("kin"): var k := TownSim.make(); k.name = "%s %s" % [q.o, asks.name.split(" ")[1]]; k.bond[str(int(asks.id))] = 6; asks.bond[str(int(k.id))] = 6; run.loot.surv.append(k)
	Promises.keep(q, i); run.co.reaid(); run.co.refresh(); run.got("gold", 30 + run.lvl * 3); run._gear(run.hero.pos, Game.roll_rarity(0.8, 2), Game.s.cls); var l := Game.unlock_lore("quest"); if l != "": run.loot.lore.append(l); run.hud.toast("Codex: " + Db.t.lore[l].name, Color("9fc8ff"))
	if asker: run.fx.ring(asker.position, 3, Color(1, 0.85, 0.5), 0.6)
	_close()
func lost(why: String) -> void:
	run.say(why); lines.append(Promises.fail(q, "lost")); for f in foes: if is_instance_valid(f) and not f.dead: f.dead = true; f.queue_free()
	_close()
func _close() -> void: live = false; ending = false; candle.base = 0.8; run.ev.k = ""; run.crowd.flee = true
func finish(dead: bool) -> void: if live and dead: live = false; lines.append(Promises.fail(q, "lost")) # fell in the middle of it
