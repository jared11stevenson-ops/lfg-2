extends Node
## Isolated combat checks. godot --headless res://tests/arena.tscn -- omens|weapons|bosses|events
var bad := 0; var r: Run
func ok(c: bool, m: String) -> void:
	if not c: bad += 1; print("FAIL ", m)
var sd := 7
var kit := false
func fresh(cls: String, cfg := {}, lvl := 12) -> void:
	if r: r.free()
	seed(sd); Game.new_game(); Game.pick_class(cls); TownSim.start(); Game.hero().level = lvl; if kit: geared(cls, lvl)
	r = Run.new(); add_child(r); r.start({"biome": "pines", "seed": 5}.merged(cfg, true)); r.paused = true; r.auto = true
func geared(cls: String, lvl: int) -> void: # what somebody of that level would have on
	Game.hero().equip.weapon = Game.make_weapon(Game.cls().weapons[0], 2, lvl); for q in Game.SLOTS: if q != "weapon": Game.hero().equip[q] = Game.make_armor(q, 2, lvl)
	for i in 5: for k in Db.t.trees[cls]: Game.learn(cls, k)
func pack(n: int) -> void:
	for i in n: r.crowd.spawn("shambler", r.hero.pos.x + randf_range(-7, 7), r.hero.pos.z + randf_range(-7, 7))
func run_for(sec: float, atk := false) -> void:
	for i in int(sec * 60): r.hero.hp = r.hero.st.max_hp; r.hero.in_atk = atk; r.step(1 / 60.0, 1 / 60.0)
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); sd = int(a[1]) if a.size() > 1 else 7; Game.save_path = "user://arena_%s_%d.save" % [a[0], sd]; call(a[0]); print("ARENA ", a[0], " failed: ", bad); get_tree().quit(bad)
func omens() -> void:
	for id in Db.t.omens: # every omen, every rank, then ten seconds in a crowd without swinging
		fresh("judge"); var c: Dictionary = r.omens.card(id); for i in int(c.max): r.omens.take(r.omens.card(id))
		if Db.t.omens[id].has("need"): for q in Db.t.omens[id].need: r.omens.take(r.omens.card(q))
		pack(60); var k0 := r.kills; r.hero.in_move = Vector2(0.4, 0); run_for(10); ok(r.omens.rank(id) == int(c.max), "rank " + id)
		if Db.t.omens[id].has("act"): print("%-8s kills in 10s: %d" % [id, r.kills - k0])
	for cl in Db.t.classes:
		fresh(cl); var got := 0
		for i in 60:
			var cs: Array = r.omens.roll(); ok(cs.size() == 3, "three cards"); ok(cs[0].name != cs[1].name and cs[1].name != cs[2].name and cs[0].name != cs[2].name, "cards differ")
			for q in cs: if q.flag != "" and got < 12: got += 1; r.omens.take(q); ok(r.hero.flag(q.flag), "class flag " + q.flag); break
		pack(40); for i in 4: r.hero.res = 999; r.hero.ult = 100; r.hero.cds = [0.0, 0.0, 0.0]; r.hero.skill(i); run_for(1.5)
		ok(got > 4, "class omens for " + cl)
func weapons() -> void:
	var out := {}
	for w in Db.t.weapons:
		var cl: String = Db.t.classes.keys().filter(func(c): return w in Db.t.classes[c].weapons)[0]; fresh(cl); Game.hero().equip.weapon = Game.make_weapon(w, 0, 12); Game.hero().equip.weapon.traits = {}
		r.hero.weapon = Db.t.weapons[w]; r.hero.st = Game.stats()
		for n in 5: r.hero.chain = n; r.hero._charge(); run_for(0.9) # all charge attacks
		var t := 0.0; var dps := 0.0; for s in r.hero.weapon.combo: t += s.t; dps += s.mult * (s.shot.n if s.has("shot") else 1)
		pack(80); var k0 := r.kills; run_for(8, true); out[w] = [snappedf(dps / t * Db.t.weapons[w].dmg, 0.1), r.kills - k0]
	print("weapon: [single target rate, crowd kills in 8s]"); for w in out: print("  %-11s %s" % [w, out[w]])
func bosses() -> void: ## each arena mechanic must fire, hurt those who ignore it and spare those who answer it
	for id in Db.t.bosses:
		var bi: String = Db.t.biomes.keys().filter(func(k): return id in Db.t.biomes[k].bosses)[0]; var took := []
		for obey in [false, true]:
			fresh("judge", {"biome": bi, "boss": id}); r.crowd.clear_all(); r.phase = Run.P.LOOT; r.ring_bell(); ok(r.boss.id == id, "boss " + id); r.boss.intro = 0; r.boss.max_hp = 1e9; r.boss.hp = 1e9; r.boss.cds = []; var hurt := 0.0; var a := r.arn; var stun := false
			for i in 60 * 32:
				r.boss.cds.fill(9.0); r.crowd.clear_all(); r.hero.hp = r.hero.st.max_hp; r.hero.st.regen = 0
				if a.kind == "pillars" and i == 60: r.hero.pos = Vector3(12, 0, 12) if obey else Vector3(0, 0, 15); r.boss.pos = Vector3.ZERO; r.boss.yaw = 0
				if a.kind == "pillars" and i == 62: r.boss.cur = {"kind": "charge", "dist": 18.0, "w": 3.0, "dmg": 1.0}; r.boss.aim = (r.hero.pos - r.boss.pos).normalized(); r.boss.tele = 0.01
				if obey and a.kind != "pillars": var p := a.hint(); if p != Vector3.INF: r.hero.pos = r.hero.pos.move_toward(p, 6.0 / 60)
				if a.kind == "flock" and obey: for w in a.wards: if not w.dead and w.pos.distance_to(r.hero.pos) < 3: w.hurt(1e6)
				r.step(1 / 60.0, 1 / 60.0); hurt += r.hero.st.max_hp - r.hero.hp; stun = stun or r.boss.stun > 0
			took.append(roundi(hurt / r.hero.st.max_hp * 100)); ok(a.used > 0 or (a.kind == "pillars" and not obey), "%s mechanic fired" % a.kind)
			if a.kind == "pillars": ok(stun == obey, "stag stunned by stone: %s" % obey)
			if a.kind == "flock": ok(r.boss.warded != obey, "count broken: %s" % obey)
			r.boss.vuln = 1; r.boss.warded = false; r.boss.hurt(1e10); ok(r.phase == Run.P.DONE, "dies " + id)
		print("%-8s %-8s damage taken ignoring %d%%, answering %d%%" % [id, r.boss.d.arena, took[0], took[1]])
		if not r.boss.d.arena in ["flock", "pillars"]: ok(took[0] > 15 and took[1] < took[0] * 0.35, "mechanic is fair")
func events() -> void:
	for e in ["ev_shrine", "ev_caravan", "ev_hunt", "ev_chest", "ev_lamps"]:
		for win in [true, false] if e == "ev_lamps" else [true]:
			fresh("nazarite", {}, 14); r.crowd.clear_all(); r.phase = Run.P.LOOT; var tm := r.timer; var om := r.omens.picked.size(); r.ev.start({"k": e, "p": r.hero.pos}); var i := 0; var hurt := 0.0
			var tail := 90
			while tail > 0 and i < 60 * 90:
				i += 1; tail -= 0 if r.ev.busy() else 1; r.hero.hp = r.hero.st.max_hp if i > 1 else r.hero.hp; r.hero.in_atk = true; r.hero.queued = true; var g := r.ev.goal(); var d := g - r.hero.pos if g != Vector3.INF else r.hero.target_dir(); r.hero.in_move = Vector2(d.x, d.z).normalized() if win or e != "ev_lamps" else Vector2.ZERO; r.step(1 / 60.0, 1 / 60.0); hurt += r.hero.st.max_hp - r.hero.hp
			print("%-10s %s in %.0fs, drops %d, omens %d, hurt %d%%" % [e, "won" if e in r.ev.done else "lost", i / 60.0, r.drops.size() + r.loot.items.size(), r.omens.picked.size() - om, hurt / r.hero.st.max_hp * 100]); ok((e in r.ev.done) == win, "%s outcome" % e); ok(not r.ev.busy(), e + " ends"); if e in ["ev_shrine"] or e == "ev_lamps" and win: ok(r.omens.picked.size() == om + 1, e + " omen")
	for n in r.forest.nodes: ok(Db.t.nodes.has(n.k), "node " + n.k)
func hollow() -> void: ## every kind of hollow tree, every mini boss, and every way out
	var b = load("res://tests/bot.gd").new(); kit = true
	for bi in Db.t.biomes: for m in Db.t.biomes[bi].minis:
		fresh("judge", {"biome": bi}, 14); b.r = r; r.biome.minis = [m]; r._cleared(); var res0: Dictionary = r.loot.res.duplicate(); var home := r.forest; r.dv.enter({"in": "lair", "p": Vector3(30, 0, 0), "done": false}); ok(r.dv.inside() and r.forest != home, "inside " + m); var far := 0.0; var fight := 0.0
		for i in 60 * 150:
			if not r.dv.inside(): break
			b.bot(); r.hero.hp = r.hero.st.max_hp; r.timer = 100; r.step(1 / 60.0, 1 / 60.0); far = maxf(far, r.dv.h.gap(r.hero.pos.x, r.hero.pos.z, true) if r.dv.inside() else 0.0); if r.dv.chief and not r.dv.chief.dead: fight += 1 / 60.0
		if r.dv.inside(): print("stuck: room %d state %d left %d alive %d foes %d at %s goal %s act %s due %s" % [r.dv.room, r.dv.state, r.dv.left, r.crowd.alive, r.foes.size(), r.hero.pos, r.dv.goal(), r.act_node.get("k", "-"), r.omens.due])
		ok(m in r.dv.won, "beat " + m); ok(far < 0.2, "stayed inside the walls, %.1f" % far); ok(r.forest == home and home.is_inside_tree() and not r.dv.inside(), "came home from " + m); ok(r.loot.items.size() >= 4 and r.loot.items.any(func(i): return i.rar >= 3), "spoils of " + m); ok(r.loot.res.get("gold", 0) > res0.get("gold", 0), "gold"); print("%-10s dead in %.0fs, %.0fs inside" % [m, fight, r.dv.t])
	for k in ["place", "portal"]:
		fresh("prophet"); r._cleared(); r.dv.enter({"in": k, "p": Vector3(30, 0, 0), "done": false}); run_for(1.0); var n0: int = r.dv.h.nodes.size(); ok(n0 >= 4, k + " has things in it")
		for n in r.dv.h.nodes: if n.k != "hollow_out" and not n.done: r._collect(n)
		ok(r.loot.items.size() + r.drops.size() > 0, k + " pays"); r.dv.leave(); ok(r.drops.is_empty() and r.loot.items.size() > 0, k + " drops come home")
	fresh("nazarite"); r._cleared(); r.dv.enter({"in": "lair", "p": Vector3(30, 0, 0), "done": false}); run_for(2.0); r.timer = 0.01; r.hero.hp = r.hero.st.max_hp; r.step(1 / 60.0, 1 / 60.0); ok(r.phase == Run.P.BOSS and not r.dv.inside() and r.foes.size() == 1 and r.hero.pos.length() < 21, "the clock drags you out to the boss"); run_for(3.0)
	fresh("nazarite"); r._cleared(); r.got("wood", 10); r.dv.enter({"in": "lair", "p": Vector3(30, 0, 0), "done": false}); run_for(1.0); r.hero.hp = 1; r.hero.iframe = 0; r.hero.pd = 0; r.hero.dodge_t = 0; r.hero.hurt(1e9, Vector3.ZERO); for i in 400: if not r.over: r.step(0.016, 0.016)
	ok(r.over and Game.last_run.dead, "dying inside ends the run")
	for i in 40: fresh("judge", {"seed": i}) if i < 6 else null; if i < 6: var hs := r.forest.nodes.filter(func(n): return n.k == "hollow"); ok(hs.size() == 3 and hs[0]["in"] == "lair", "three trees, one lair"); for n in hs: ok(r.forest.push(n.p.x, n.p.z, 0.45).distance_to(Vector2(n.p.x, n.p.z)) < 1.6, "tree can be reached")
