class_name Events extends RefCounted
## Optional trouble in the loot phase. The loot timer waits while one is running.
var run: Run; var k := ""; var p := Vector3.ZERO; var t := 0.0; var left := 0; var acc := 0.0; var need := 0; var k0 := 0; var age := 0.0; var lamps: Array = []; var chief: Foe = null; var done: Array = []; var vows := 0
func busy() -> bool: return k != ""
func start(n: Dictionary) -> void:
	if n.k == "ev_quest": k = n.k; p = n.p; age = 0; acc = 0; run.qu.start(); return
	k = n.k; p = n.p; age = 0; acc = 0; k0 = run.kills; var h := run.hero; Sfx.play("horn", -4)
	match k:
		"ev_shrine":
			h.hp = maxf(1, h.hp - h.st.max_hp * 0.35); run.omens.due += 1; vows += 1; run.fx.beam(p, 1.2, 12, Color(1, 0.15, 0.15), 1); run.fx.burst(p + Vector3.UP, Color(0.8, 0.05, 0.05), 24, 8); run.say("It drinks. Something grows stronger"); finish(true)
		"ev_caravan": t = 28; left = 90; run.say("They are not alone out here. Hold for 28 seconds"); run.crowd.flee = false
		"ev_hunt": left = 20; run.crowd.flee = false; chief = run._foe("captain", p + Vector3(5, 0, 3)); chief.max_hp *= 0.5; chief.hp = chief.max_hp; run.foes.append(chief); var R: Array = Game.s.town.rivals; run.say("Hunters from %s want your haul" % R[0].name if R.size() > 0 else "Other people walk this road"); if R.size() > 0: R[0].grudge = minf(100, R[0].grudge + 4)
		"ev_chest": left = 60; need = 45; run.crowd.flee = false; run.say("Of course it was"); for i in 1 if run.lvl < 6 else 2: run.foes.append(run._foe(run.biome.elites.pick_random(), p + Vector3(8 - 16 * i, 0, 4)))
		"ev_lamps":
			t = 24; run.say("Light the other three before the first goes out"); lamps.clear()
			for i in 3: var a := h.yaw + (i - 1) * 1.5; var q := p + Vector3(sin(a), 0, cos(a)) * randf_range(13, 18); var c := run.forest.push(q.x, q.z, 1.2); q = Vector3(c.x, 0, c.y); lamps.append({"p": q, "lit": false, "n": run.forest.prop("lamp", q, 0, 0)}); run.fx.beam(q, 0.5, 9, Color(1, 0.7, 0.3), 1.2)
func goal() -> Vector3: ## where to go, for the arrow and for bots
	if k == "ev_quest": return run.qu.goal()
	if k == "ev_lamps": var b := Vector3.INF; for l in lamps: if not l.lit and l.p.distance_to(run.hero.pos) < b.distance_to(run.hero.pos): b = l.p
	if k == "ev_lamps": for l in lamps: if not l.lit: return l.p
	return p if k == "ev_caravan" and run.hero.pos.distance_to(p) > 9 else Vector3.INF
func status() -> String:
	match k:
		"ev_quest": return run.qu.status()
		"ev_caravan": return "Hold the caravan  %d" % ceili(t)
		"ev_hunt": return "Hunters left  %d" % (left + run.crowd.alive + (1 if chief and not chief.dead else 0))
		"ev_chest": return "Survive  %d more" % maxi(0, need - (run.kills - k0))
		"ev_lamps": return "Lamps  %d of 3   %d" % [lamps.filter(func(l): return l.lit).size(), ceili(t)]
	return ""
func spawn(pool: Array, rate: float, d: float, cap: int) -> void:
	acc += d * rate
	while acc > 1:
		acc -= 1; if left > 0 and run.crowd.alive < cap: left -= 1; var a := randf() * TAU; run.crowd.spawn(pool.pick_random(), p.x + cos(a) * 17, p.z + sin(a) * 17)
func tick(d: float) -> void:
	if k == "" or run.hero.dead: return
	if k == "ev_quest": run.qu.tick(d); return
	t -= d; age += d
	if age > 75: finish(k != "ev_hunt" or chief.dead); return # whoever is left has slunk away
	match k:
		"ev_caravan": spawn(run.biome.fodder, 9, d, 60); if t <= 0: finish(true)
		"ev_hunt": spawn(["rogue", "rogue", "rogue_archer"], 12, d, 26); if left <= 0 and chief.dead and run.crowd.alive <= 4: finish(true)
		"ev_chest": spawn(run.biome.fodder, 16, d, 60); if run.kills - k0 >= need or left <= 0 and run.crowd.alive == 0: finish(true)
		"ev_lamps":
			for l in lamps: if not l.lit and l.p.distance_to(run.hero.pos) < 2.4: l.lit = true; var o := OmniLight3D.new(); o.light_color = Color(1, 0.75, 0.4); o.light_energy = 2.5; o.omni_range = 8; o.position.y = 2.5; l.n.add_child(o); run.fx.ring(l.p, 4, Color(1, 0.75, 0.35)); Sfx.play("holy", -4)
			if lamps.all(func(l): return l.lit): finish(true)
			elif t <= 0: finish(false)
func finish(win: bool) -> void:
	var was := k; k = ""; run.crowd.flee = true; if win: done.append(was); Sfx.play("level", -4)
	match was:
		"ev_caravan": run._gear(p, Game.roll_rarity(0.6, 2)); run._gear(p, Game.roll_rarity(0.4, 1)); for r in ["food", "cloth", "salt"]: run.got(r, 8); var v := TownSim.make(); run.loot.surv.append(v); run.say("%s joins you from the caravan" % v.name)
		"ev_hunt":
			if win: for i in 3: run._gear(p, Game.roll_rarity(0.6, 2 if i == 0 else 1))
			if win: run.got("gold", 40 + run.lvl * 4)
			run.say("Their haul is yours" if win else "They melt back into the trees"); if not win and chief and not chief.dead: chief.queue_free(); chief.dead = true
		"ev_chest": for i in 3: run._gear(p, Game.roll_rarity(0.5, 3 if i == 0 else 2)); run.say("Worth it")
		"ev_lamps":
			if win: run.omens.due += 1; run.got("gold", 25); var l := Game.unlock_lore("lamp"); if l != "": run.loot.lore.append(l); run.hud.toast("Codex: " + Db.t.lore[l].name, Color("ffd8a0"))
			run.say("For a moment there is a road" if win else "The lamps gutter out")
