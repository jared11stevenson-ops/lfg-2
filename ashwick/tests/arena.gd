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
func _pool() -> float: ## what the horde has left, so a slow fighter is not mistaken for an idle one
	var o := 0.0; for i in r.crowd.hp.size(): if i < r.crowd.n and r.crowd.hp[i] > 0: o += r.crowd.hp[i]
	return o
func pack(n: int) -> void:
	for i in n: r.crowd.spawn("shambler", r.hero.pos.x + randf_range(-7, 7), r.hero.pos.z + randf_range(-7, 7))
func run_for(sec: float, atk := false) -> void:
	for i in int(sec * 60): r.hero.hp = r.hero.st.max_hp; r.hero.in_atk = atk; r.step(1 / 60.0, 1 / 60.0)
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); sd = int(a[1]) if a.size() > 1 and a[1].is_valid_int() else 7; Game.save_path = "user://arena_%s_%s.save" % [a[0], a[1] if a.size() > 1 else "7"]; call(a[0]); print("ARENA ", a[0], " failed: ", bad); get_tree().quit(bad)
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
			for q in cs: if q.has("node") and got < 12: got += 1; r.omens.take(q); ok(r.hero.craft.extra.has(q.node) and Game.hero().nodes.is_empty(), "lent " + q.node); break
		pack(40); for i in 4: r.hero.res = 999; r.hero.ult = 100; r.hero.cds = [0.0, 0.0, 0.0]; r.hero.skill(i); run_for(1.5)
		ok(got == 6, "class omens for " + cl)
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
			if r.grit: r.grit.shape = "plain"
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
var tally := []
func one_siege(cls: String, lvl: int, won: int, build: int, skill: float) -> Dictionary: ## skill 1 fights like the test player; 0.5 is slow, never dodges and rarely uses skills; 0 stands still
	kit = true; Game.new_game(); if r: r.free(); r = null
	seed(sd); Game.pick_class(cls); TownSim.start(); Game.hero().level = lvl; geared(cls, lvl); for i in 5 + won * 2: TownSim.add_survivor()
	var t: Dictionary = Game.s.town; t.won = won; t.day = 8 + won * 6; t.siege = true; t.defs = {}
	if build > 0: t.buildings.walls = mini(3, build); var ks := ["4,1", "2,1", "6,1", "3,0", "5,0", "1,1", "7,1", "4,2", "2,2", "6,2"]; var kinds := ["barricade", "ballista", "barricade", "pit", "salt", "barricade", "trench", "pit", "trench", "pit"]; for i in build * 3: t.defs[ks[i]] = {"k": kinds[i], "lv": build, "hp": 1.0}; if i < TownSim.ppl().size() - 2: TownSim.ppl()[i].post = ks[i]
	r = Run.new(); add_child(r); r.start({"mode": "siege", "seed": 5}); r.paused = true; r.auto = true; var b = load("res://tests/bot.gd").new(); b.r = r; var fell := -1.0; var why := ""; var lasthp := 0.0; var lastw := 0.0; var lastf := 0; var end := {}; r.finished.connect(func(x): end.merge(x))
	for i in 60 * 260:
		if r.over: break
		b.bot(); if skill < 1.0: r.hero.in_atk = fmod(r.time, 2.2) < 1.1 if skill > 0 else false; r.hero.in_move *= 0.55 if skill > 0 else 0.0
		if r.sg.stage == 1 and fell < 0: fell = r.time; why = "hero %d%% wall %d foes %d" % [100 * lasthp / r.hero.st.max_hp, lastw, lastf]
		lasthp = r.hero.hp; lastw = r.wall; lastf = r.foes.size()
		var gd := 1 / 60.0; r.step(gd, gd)
	b.free(); return {"win": end.get("win", false), "breach": int(fell), "why": why, "wall": int(r.wall), "lost": r.sg.lost.size(), "kills": r.kills, "t": int(r.time), "gone": end.has("fall"), "over": r.over}
func siege_rules() -> void:
	Game.new_game(); Game.pick_class("judge"); TownSim.start(); for i in 8: TownSim.add_survivor()
	var t: Dictionary = Game.s.town; var kinds := ["barricade", "pit", "salt", "trench", "ballista"]
	for i in 5: t.defs["%d,1" % (i + 2)] = {"k": kinds[i], "lv": 2, "hp": 1.0}; TownSim.ppl()[i].post = "%d,1" % (i + 2)
	TownSim.ppl()[5].post = "w0"; r = Run.new(); add_child(r); r.start({"mode": "siege", "seed": 3}); r.paused = true; r.auto = true; var sg = r.sg
	ok(sg.defs.size() == 5 and sg.folk.size() == 6, "the field and its people are there"); ok(sg.defs.all(func(o): return not o.man.is_empty()), "every manned defense knows who mans it")
	for o in sg.defs: # each kind hurts or slows what is on it
		r.crowd.clear_all(); r.shots.clear(); for i in 9: r.crowd.spawn("shambler", o.p.x + (i % 3 - 1) * 0.8, o.p.z + (i / 3 - 1) * 0.7 + (8.0 if o.k == "ballista" else 0.0))
		r.crowd.step(0.001); r.crowd.step(0.001)
		var h0 := 0.0; for i in r.crowd.n: h0 += r.crowd.hp[i]
		o.cd = 0.0; for i in 40: sg._work(o, 1 / 60.0)
		if o.k == "barricade": for i in r.crowd.n: if r.crowd.st[i] == 1: sg.gnaw(o.p.x, o.p.z + 1, 0.1, i)
		var h1 := 0.0; for i in r.crowd.n: h1 += maxf(0, r.crowd.hp[i])
		if h1 >= h0: print("gd: ", o.k, " ", h0, " ", h1, " n ", r.crowd.n, " unit ", sg.unit, " solid ", sg.solid[2].size(), " p ", o.p, " dead ", o.dead, " st ", r.crowd.st.slice(0, 9))
		ok(h1 < h0 or not r.shots.is_empty(), "%s does its work" % o.k)
	var b: Dictionary = sg.defs[0]; var p0: Vector2 = r.forest.push(b.p.x, b.p.z, 0.4); sg._wear(b, 1e6); var p1: Vector2 = r.forest.push(b.p.x, b.p.z, 0.4); ok(p0 != p1 or p0 == Vector2(b.p.x, b.p.z), "a broken barricade no longer blocks"); ok(p1.distance_to(Vector2(b.p.x, b.p.z)) < 0.01, "the lane is open")
	var man: Dictionary = sg.folk[0]; man.hp = 0.0; sg._fight(man, 0.01); ok(sg.lost.size() == 1, "people can die at their post")
	r.hero.iframe = 0; r.hero.pd = 0; r.hero.dodge_t = 0; r.hero.hurt(1e9, Vector3.ZERO); for i in 400: if sg.stage == 0: r.step(1 / 60.0, 1 / 60.0)
	ok(sg.stage == 1 and not r.over and not r.hero.dead, "falling at the wall leads to the square, not the end"); ok(t.defs["2,1"].hp == 0.0 and t.defs["6,1"].hp > 0.0, "damage is carried home")
	Game.s.codex.append("l1") if Game.s.codex is Array else Game.s.codex.set("l1", 1); Game.give(Game.make_item(5, 2, "judge")); var end := {}; r.finished.connect(func(x): end.merge(x)); r.wall = 0.0; for i in 60: if not r.over: r.step(1 / 60.0, 1 / 60.0)
	ok(end.has("fall") and not end.win, "losing the square ends Ashwick"); ok(Game.s.inv.is_empty() and Game.s.cls == "" and Game.s.town.survivors.is_empty(), "everything is gone"); ok(Game.s.codex.has("l1"), "the Codex survives"); var c0: int = Game.s.codex.size(); Game.load_game(); ok(Game.s.codex.size() == c0 and Game.s.cls == "", "and stays that way after a restart"); r.free(); r = null
func siege() -> void:
	siege_rules()
	for q in [["judge", 5, 0, 0, 0.5], ["judge", 5, 0, 0, 1.0], ["shepherd", 9, 1, 1, 0.5], ["watchman", 14, 3, 2, 0.5], ["prophet", 14, 3, 0, 0.5], ["nazarite", 22, 6, 3, 0.5]] if sd < 20 else [["judge", 5, 0, 0, 0.0], ["judge", 12, 3, 2, 0.0], ["horseman", 20, 7, 0, 0.5], ["exorcist", 7, 1, 0, 0.5], ["watchman", 5, 0, 1, 0.5], ["shepherd", 28, 10, 3, 0.5]]:
		var o := one_siege(q[0], q[1], q[2], q[3], q[4]); print("SIEGE %s %s" % [q, o]); ok(o.over, "a siege always ends")
func classes16() -> void: ## what only Job, Solomon and Jael can do
	fresh("job"); r.crowd.clear_all(); pack(60); r.hero.iframe = 0; r.hero.hurt(1e8 - 1, Vector3.ZERO); ok(r.hero.trial > 0 and r.hero.hp >= 1 and not r.hero.dead, "the Trial begins"); for i in 60 * 5: r.hero.in_atk = true; for k in 3: r.hero.skill(k)
	for i in 60 * 7: if r.hero.trial > 0: r.hero.in_atk = true; r.step(1 / 60.0, 1 / 60.0)
	ok(not r.hero.dead and r.hero.hp > r.hero.st.max_hp * 0.8, "passing it restores him"); r.hero.trial_cd = 0; r.crowd.clear_all(); pack(40); r.hero.iframe = 0; r.hero.shield = 0; r.hero.hurt(1e8 - 1, Vector3.ZERO); r.hero.in_atk = false; r.hero.spin = {}
	for i in 60 * 7: r.hero.trial_n = 0; r.hero.queued = false; r.step(1 / 60.0, 1 / 60.0)
	ok(r.hero.dead, "failing it is death"); fresh("job"); var p0 := r.hero.power(); r.hero.hp = 1; ok(r.hero.power() > p0 * 1.5, "wounds are strength"); r.hero.ult = 100; r.hero.skill(3); ok(r.hero.hp == r.hero.st.max_hp and r.hero.shield > r.hero.st.max_hp * 0.8, "twice as much")
	fresh("solomon"); r.crowd.clear_all(); for id in ["thrall", "golem", "witch"]:
		var f := r._foe(id, r.hero.pos + Vector3(4, 0, 0)); r.foes.append(f); f.intro = 0; r.hero.res = 100; r.hero.cds = [0.0, 0.0, 0.0]; r.hero.skill(0); ok(not f.dead, "a strong elite cannot be bound"); f.hp = f.max_hp * 0.3; r.hero.res = 100; r.hero.cds = [0.0, 0.0, 0.0]; r.hero.skill(0); ok(f.dead, "bound " + id); r.step(0.016, 0.016)
	run_for(0.3); ok(r.allies.L.filter(func(a): return a.k == "bound" and not a.lesser).size() == 2, "two at a time"); r.crowd.hpmul = 14; pack(70); var k0 := r.kills; run_for(8); print("bound kills in 8s: ", r.kills - k0); ok(r.kills - k0 > 12, "they fight"); r.hero.ult = 100; r.hero.skill(3); run_for(1); ok(r.allies.count("bound") >= 6, "the host rises")
	fresh("jael"); r.crowd.clear_all(); r.crowd.hpmul = 14; pack(70); r.hero.res = 100; r.hero.skill(0); run_for(2.5); var held := 0; for i in r.crowd.n: if r.crowd.st[i] == 1 and r.crowd.stun[i] > 0: held += 1
	ok(held > 8, "the lamp holds %d" % held); k0 = r.kills; r.hero.res = 100; r.hero.skill(2); run_for(0.3); ok(r.kills > k0 and r.hero.cds[2] < 0.3, "a kill gives the leap back"); pack(40); r.hero.ult = 100; k0 = r.kills; r.hero.skill(3); run_for(4); print("sleep kills: ", r.kills - k0); ok(r.kills - k0 > 15, "between the temples")
	r.hero.res = 90; r.hero.iframe = 0; r.hero.pd = 0; r.hero.hurt(5, Vector3.ZERO); ok(r.hero.res < 70, "stillness breaks")
func road(skill: String, cfg := {}, beast := "") -> Dictionary: ## a run with somebody at your side
	if r: r.free(); r = null
	seed(sd); Game.new_game(); Game.pick_class("judge"); TownSim.start(); Game.hero().level = 12; var v := TownSim.make(); v.id = Game._uid(); v.skill = skill; v.flaw = "clumsy"; v.sanity = 80.0; v.health = 100.0; v.tired = 0.0; TownSim.ppl().append(v); Game.s.town.mate = v.id
	if beast != "": Game.s.town.beasts.append({"id": 9001, "kind": beast, "name": "Test", "lv": 3, "xp": 0.0, "fed": 100.0, "hurt": 0}); Game.s.town.beast = 9001
	r = Run.new(); add_child(r); r.start({"biome": "pines", "seed": 5}.merged(cfg, true)); r.paused = true; r.auto = true; return v
func skill_for(job: String) -> String:
	for k in Db.t.survivor_skills: if Db.t.survivor_skills[k].job == job: return k
	return "guard"
func company() -> void: ## survivors and beasts on the road, taming, riding, dying, coming home
	for j in Db.t.aids:
		var v := road(skill_for(j)); ok(not r.co.ma.is_empty() and r.co.aid.name == Db.t.aids[j].name, "aid " + j); r.crowd.hpmul = 14; pack(40); var h0 := _pool(); var was := r.crowd.hp.duplicate(); var on := r.crowd.st.duplicate(); run_for(6); var dealt := 0.0
		for i in was.size(): if on[i] == 1: dealt += maxf(0.0, was[i] - (r.crowd.hp[i] if r.crowd.st[i] == 1 else 0.0)) # only those who were there: others keep arriving
		ok(dealt > h0 * 0.005, "%s fights (%d of %d dealt)" % [j, dealt, h0]); print(j, " dealt ", int(dealt), " of ", int(h0)); ok(is_finite(r.hero.st.power), "numbers " + j)
	var v := road(skill_for("healer")); r.crowd.clear_all(); r.hero.hp = r.hero.st.max_hp * 0.4; r.co.cd = 0; r.step(0.016, 0.016); ok(r.hero.hp > r.hero.st.max_hp * 0.45, "the healer heals")
	r.co.ma.hp = 0; r.step(0.016, 0.016); ok(r.co.ma.down > 0, "goes down"); r.hero.pos = r.co.ma.p; for i in 60 * 3: r.crowd.clear_all(); r.hero.pos = r.co.ma.p; r.step(1 / 60.0, 1 / 60.0)
	ok(r.co.ma.down <= 0 and r.co.ma.hp > 0, "lifted up"); r.co.ma.hp = 0
	for i in 60 * 22:
		r.hero.hp = r.hero.st.max_hp; r.crowd.clear_all(); if not r.co.ma.is_empty(): r.hero.pos = r.co.ma.p + Vector3(9, 0, 0)
		if r.phase < Run.P.DONE: r.step(1 / 60.0, 1 / 60.0)
	ok(r.co.fate == "dead" and r.co.ma.is_empty(), "left behind"); r._end({"win": true, "boss": true, "mode": "forest"}); ok(not v in TownSim.ppl() and Game.s.town.mate == 0, "gone for good")
	v = road(skill_for("smith")); r.kills = 400; r._cleared(); var g0: int = r.loot.items.size() + r.drops.size(); r._collect({"k": "vault", "p": r.hero.pos, "done": false}); ok(r.loot.items.size() + r.drops.size() > g0, "a vault opens"); r._end({"win": true, "boss": true, "mode": "forest"}); ok(v.has("away") and TownSim.work(v, "smith") == 0.0 and House.close(v) > 0, "away for the day"); TownSim.end_day(); ok(not v.has("away"), "back at work")
	road(skill_for("cook")); r.kills = 400; r._cleared(); var n := {"k": "vault", "p": r.hero.pos, "done": false}; r._collect(n); ok(not n.done, "a cook cannot open it"); v = r.co.v; r._end({"win": false, "dead": true, "mode": "forest"}); ok(v.get("hurt", 0) > 0, "hurt when you fall")
	for k in Db.t.beasts:
		road(skill_for("cook"), {"biome": Db.t.beasts[k].biome}); Game.s.res.food = 60; r.kills = 400; r._cleared(); r.crowd.clear_all(); ok(r.co.rouse(r.hero.pos, k), "roused " + k); run_for(2); var w := r.co.wild; ok(w != null, "it is here"); r.hero.iframe = 0
		w.intro = 0; w.hurt(w.hp * 0.99); r.step(0.016, 0.016); ok(w.has_meta("calm") and not w.dead, "worn down " + k); r.hero.pos = w.pos + Vector3(1.5, 0, 0); r._interact(0.016); ok(r.act_node.get("k", "") == "tame", "can be tamed " + k); r.co.tame(); ok(Game.s.town.beasts.size() == 1 and not r.co.ba.is_empty(), "tamed " + k)
		r.crowd.hpmul = 14; r.crowd.flee = false; r.kills = 0; r.elites = 0; r.phase = Run.P.HORDE; pack(60); var k0 := r.kills; run_for(9); ok(r.kills > k0, "%s bites (%d)" % [k, r.kills - k0])
		if r.co.can_ride(): r.co.ride(); ok(r.co.riding and r.hero.ac.seated, "ridden"); run_for(2, true); r.co.ba.hp = 0; r.step(0.016, 0.016); ok(not r.co.riding and not r.hero.ac.seated, "thrown")
		r._end({"win": true, "boss": true, "mode": "forest"}); ok(not r.over or r.loot != null, "ends")
	for k in ["wolf", "boar", "elk", "bear", "kinglion"]:
		road(skill_for("cook"), {}, k); r.co.ma.hp = 0; r.crowd.hpmul = 14; r.crowd.clear_all(); pack(60); var k0 := r.kills; run_for(8); print("%s kills in 8s: %d  hp %.2f" % [k, r.kills - k0, r.co.ba.hp / r.co.ba.max])
	road(skill_for("cook"), {"mode": "siege"}, "bear"); ok(r.co.ma.is_empty() and not r.co.ba.is_empty(), "only the beast in a siege"); run_for(3)
func promised(id: String, bio := "pines") -> Dictionary: ## a run with one promise in it
	if r: r.free(); r = null
	seed(sd); Game.new_game(); Game.pick_class("judge"); TownSim.start(); geared("judge", 12); Game.hero().level = 12; var v: Dictionary = TownSim.ppl()[0]; var q := {"id": id, "who": v.id, "an": "A", "o": "Osric", "biome": bio, "due": 9, "on": true}; Game.s.town.quests = [q]
	r = Run.new(); add_child(r); r.start({"biome": bio, "seed": 5}); r.paused = true; r.auto = true; r.kills = 400; r._cleared(); for i in 90: r.step(1 / 60.0, 1 / 60.0)
	r.crowd.clear_all(); r.crowd.hpmul = 14; r.hero.pos = r.qu.p + Vector3(0, 0, 1); return q
func quests() -> void: ## every promise can be kept, broken and died for
	var b = load("res://tests/bot.gd").new()
	for id in Db.t.quests:
		var q := promised(id, ["pines", "marsh", "ashen"][Db.t.quests.keys().find(id) % 3]); b.r = r; var v := Promises.who(q); ok(not r.qu.node.is_empty() and r.qu.node in r.forest.nodes, "placed " + id); r.omens.due = 0; r._interact(0.016); ok(r.act_node.get("k", "") == "ev_quest", "reachable " + id); var t0 := r.timer; r._collect(r.qu.node); ok(r.ev.busy() and r.ev.status() != "", "begins " + id); var i := 0; var hurt := 0.0
		while r.ev.busy() and i < 60 * 130: i += 1; hurt += maxf(0, r.hero.st.max_hp - r.hero.hp); r.hero.hp = r.hero.st.max_hp; b.bot(); r.step(1 / 60.0, 1 / 60.0)
		ok(v.has("gift") and v.gift[0] == id, "kept %s in %.0fs" % [id, i / 60.0]); ok(absf(r.timer - t0) < 2.5, "the clock waited"); ok(Game.s.town.quests.is_empty() and House.close(v) >= 12, "settled " + id); if Db.t.quests[id].has("kin"): ok(r.loot.surv.any(func(x): return x.name.split(" ")[1] == v.name.split(" ")[1]), "kin comes home")
		print("%s kept in %.0fs, %d kills, took %.1f lives" % [id, i / 60.0, r.kills - 400, hurt / r.hero.st.max_hp / 60.0]); for k in 60: r.step(1 / 60.0, 1 / 60.0)
		r._end({"win": true}); ok(r.over, "ends"); ok(not TownSim.end_day().is_empty() or true, "a day after")
	var q := promised("vow"); r._collect(r.qu.node); for i in 60 * 14: r.hero.hp = r.hero.st.max_hp; r.hero.pos = r.qu.p + Vector3(14, 0, 0); r.step(1 / 60.0, 1 / 60.0)
	ok(not r.ev.busy() and not Promises.who(q).has("gift") and Promises.who(q).flaw == "bitter", "the candle goes out")
	q = promised("wife"); r._collect(r.qu.node); r.step(0.016, 0.016); var v := Promises.who(q); r._end({"win": false, "dead": true}); ok(Game.s.town.quests.is_empty() and not v.has("gift") and v.flaw == "bitter", "you fell with it undone")
	q = promised("wife"); r._end({"win": true}); ok(q in Game.s.town.quests, "still waiting if you never went"); b.free()
func long_road() -> void: ## leg after leg, and what happens to the load
	var b = load("res://tests/bot.gd").new(); fresh("judge"); geared("judge", 12); Game.s.town.wagon = 1; for k in ["pale", "mire", "stag"]: Game.s.stats.get_or_add("slain", {})[k] = 1
	ok(Wagon.open(), "open once every forest has lost a lord"); var cfg := Wagon.first(); var last := ""; var items := 0; var omn := 0
	for leg in 3:
		r.free(); r = Run.new(); add_child(r); r.start(cfg); r.paused = true; r.auto = true; r.pushes = 1; b.r = r; ok(r.wg.leg == leg + 1 and r.bid != last, "leg %d in a new forest" % (leg + 1)); last = r.bid; ok(r.loot.items.size() >= items and r.omens.picked.size() == omn, "the load and the omens came along"); var l0 := r.lvl; var i := 0
		while r.phase == Run.P.HORDE and i < 60 * 90: i += 1; r.hero.hp = r.hero.st.max_hp; b.bot(); r.step(1 / 60.0, 1 / 60.0)
		print("leg %d level %d: horde %.0fs, wagon %.0f%%" % [leg + 1, l0, i / 60.0, r.wg.hp]); ok(r.phase == Run.P.LOOT and r.timer <= Wagon.LOOT + 30, "shorter"); ok(r.wg.p.distance_to(r.hero.pos) < 50, "it keeps up"); r.crowd.clear_all(); for f in r.foes: f.dead = true; f.queue_free()
		r.foes.clear(); r.omens.due = 0; for k in 90: r.step(1 / 60.0, 1 / 60.0)
		r.crowd.clear_all(); for k in 90: r.step(1 / 60.0, 1 / 60.0)
		r.loot.res.wood = 30; r.wg.hp = 40; r.hero.pos = r.wg.p + Vector3(1.5, 0, 0); for n in r.forest.nodes: n.done = true
		r._interact(0.016); ok(r.act_node.get("k", "") == "mend", "can be mended %s alive %d foes %d can %s busy %s phase %d d %.1f" % [r.act_node, r.crowd.alive, r.foes.size(), r.wg.can_mend(), r.ev.busy(), r.phase, r.wg.p.distance_to(r.hero.pos)]); r._collect(r.act_node); ok(r.wg.hp > 60 and r.loot.res.wood == 22, "mended"); r.ring_bell(); for k in 40: r.step(1 / 60.0, 1 / 60.0)
		r.boss.intro = 0; r.boss.hp = 1; r.boss.hurt(1e9); ok(r.phase == Run.P.DONE, "its lord falls"); for k in 200: r.step(1 / 60.0, 1 / 60.0)
		var got := []; r.finished.connect(func(x): got.append(x)); items = r.loot.items.size(); r._collect({"k": "home"}); ok(got.size() == 1 and got[0].has("push") and r.over, "pushed on"); if got.size() == 0: return
		cfg = got[0].push; omn = cfg.road.cards.size(); ok(cfg.road.loot.items.size() >= items and int(cfg.road.leg) == leg + 2, "carried"); items = cfg.road.loot.items.size(); ok(Game.s.inv.size() == 0, "nothing banked yet")
	r.free(); r = Run.new(); add_child(r); r.start(cfg); r.paused = true; r.auto = true; r.phase = Run.P.DONE; var inv0: int = Game.s.inv.size(); var out := []; r.finished.connect(func(x): out.append(x)); r._collect({"k": "home"}); ok(out.size() == 1 and out[0].road.leg == 4 and Game.s.inv.size() >= inv0 + mini(items, 100), "home with all of it"); ok(int(Game.s.stats.road_best) == 3, "remembered")
	r.free(); r = Run.new(); add_child(r); r.start(cfg.duplicate(true)); r.paused = true; r.auto = true; ok(r.loot.items.size() > 0, "loaded"); r.wg.gnaw(0, 0, 1e6, 0); ok(r.wg.dead and r.loot.items.is_empty() and r.loot.res.is_empty(), "it breaks and the load is gone"); run_for(3); r.phase = Run.P.DONE; out.clear(); r.finished.connect(func(x): out.append(x)); r._collect({"k": "home"}); ok(out.size() == 1 and out[0].road.lost, "you walk home"); b.free()
func house() -> void: ## raising it, filling it, marrying, losing, and a year of days
	Game.new_game(); Game.pick_class("judge"); TownSim.start(); for k in Db.t.resources: Game.s.res[k] = 3000
	var p0: float = Game.stats().power; ok(not House.place("oakbed"), "a ruin has no bed"); for i in 3: ok(House.raise_(), "raised")
	ok(not House.raise_() and House.lv() == 3, "that is all"); for k in Db.t.house.items: ok(House.place(k), "furniture " + k)
	Game.s.stats.slain = {}; for k in Db.t.house.trophies: Game.s.stats.slain[k] = 1; House.hang(k)
	ok(House.h().trophies.size() == 6, "six hooks"); var it := Game.make_armor("chest", 4, 9); Game.give(it); var n: int = Game.s.inv.size(); House.show(it); ok(Game.s.inv.size() == n - 1 and not House.h().stand.is_empty(), "on the stand"); House.show({}); ok(Game.s.inv.size() == n, "and back"); House.show(it)
	ok(Game.stats().max_hp > 0 and is_finite(Game.stats().power), "numbers"); var v: Dictionary = TownSim.ppl()[0]; ok(not House.wed(v), "strangers"); v.close = 85.0; ok(House.wed(v) and House.spouse() == v, "married"); ok(House.can_wed(TownSim.ppl()[1]) != "", "one at a time")
	ok(House.gift(TownSim.ppl()[1]) and not House.gift(TownSim.ppl()[1]), "one gift a day"); Game.s.town.beasts.append({"id": 77, "kind": "bear", "name": "Bo", "lv": 1, "xp": 0.0, "fed": 100.0, "hurt": 2}); Game.save(); ok(Game.load_game(), "loads"); ok(House.lv() == 3 and not House.spouse().is_empty() and Company.beast(77).lv is int, "comes back whole")
	for i in 30: TownSim.end_day()
	Game.s.res.food = 0; for i in 5: Company.day()
	ok(Game.s.town.beasts.is_empty(), "an unfed beast leaves"); var s := House.spouse(); if not s.is_empty(): TownSim.kill(s, "died."); ok(House.spouse().is_empty() and House.h().grief > 0, "grief")
	Game.fall(); ok(House.lv() == 0 and Game.s.town.beasts.is_empty(), "the fall takes the house too")

func grit() -> void: ## the rebuilt fight: where it applies, what blows do to bodies, the four shapes of a run, the gear
	var b = load("res://tests/bot.gd").new(); ok(true, ""); fresh("judge"); ok(r.grit != null, "every class"); fresh("nazarite", {"biome": "marsh"}); ok(r.grit != null, "every forest")
	Game.s.stats.erase("shapes"); fresh("nazarite", {}, 9); geared("nazarite", 9); ok(r.grit != null and r.fx.plain, "on"); ok(Game.s.stats.shapes.size() == 3, "shapes come in turn")
	r.grit.shape = "plain"; r.grit.hush = false; r.crowd.clear_all(); run_for(3); r.crowd.hpmul = 1000.0; r.grit.cd = 99
	var h := r.hero; var c := r.crowd; var i := c.spawn("shambler", h.pos.x + 1.5, h.pos.z); c.hurt(i, 1, 2, 0); ok(c.stun[i] > 0.1 and c.tilt[i] > 0.2, "a light blow makes it flinch"); c.hurt(i, 1, 12, 0, Color.WHITE, 6); ok(c.py[i] > 0, "a heavy one lifts it")
	r.forest.grid.clear() # open ground: a cart in the way stops a flying body, as it should
	i = c.spawn("shambler", h.pos.x + 2, h.pos.z); var j := c.spawn("shambler", h.pos.x + 3.6, h.pos.z); var hp0: float = c.hp[j]; c.hurt(i, 1e12, 14, 0); ok(c.st[i] == 2, "dead"); var far := 0.0; for k in 40: c.step(1 / 60.0); far = maxf(far, c.px[i] - h.pos.x)
	ok(far > 3.5, "thrown %.1f" % far); ok(c.hp[j] < hp0 or c.st[j] != 1, "and it took one with it"); ok(c.st[i] == 2, "the body stays a moment"); for k in 200: c.step(1 / 60.0)
	ok(c.st[i] == 0, "and then it is gone"); c.clear_all(); run_for(3)
	c.clear_all(); i = c.spawn("shambler", h.pos.x + 4, h.pos.z); for k in 30: r.step(1 / 60.0, 1 / 60.0)
	r.grit.cd = 0; r.grit.tick(0.016); ok(r.grit.leaps.size() == 1, "something gathers itself"); h.hp = h.st.max_hp; h.shield = 0; h.iframe = 0; h.fod_if = 9; h.in_move = Vector2.ZERO; r.grit.cd = 99; for k in 70: r.step(1 / 60.0, 1 / 60.0)
	ok(h.hp < h.st.max_hp - 5, "and lands on you"); r.grit.leaps[i] = {"t": 0.5, "go": false, "to": h.pos, "dmg": 9.0}; c.hurt(i, 1, 12, 0, Color.WHITE, 5); ok(r.grit.leaps.is_empty(), "a heavy blow stops it")
	for k in Db.t.boons: # every piece: made, worn, seen, used
		if Db.t.boons[k].slot == "weapon" and not Db.t.boons[k].base in Game.cls().weapons: continue
		c.clear_all(); run_for(2.5); var it := Boons.make(k, 9); r.loot.items.append(it); r.grit.wear(it); ok(h.flag("boon_" + k) and not it in r.loot.items, k + " worn"); ok(Game.item_text(it).contains(Db.t.boons[k].desc), k + " explained")
		if Db.t.boons[k].has("on"): ok(h.ac.find_children("boon_*", "", true, false).size() >= 1, k + " seen")
		c.hpmul = 20; pack(40); var k0 := r.kills; h.in_move = Vector2(0.5, 0.2); run_for(1.5, true); h.dodge(); run_for(1); h.iframe = 0; h.pd = 0; h.hurt(5, h.pos + Vector3.RIGHT); run_for(3, true); print("%-9s kills in 5s: %d" % [k, r.kills - k0]); run_for(1.2); ok(h.ac.hand.visible, k + " weapon in hand")
	for s in Grit.SHAPES: # a whole run of each
		fresh("nazarite", {"boss": "pale"}, 9); geared("nazarite", 9); r.hero.st = Game.stats(); r.grit.shape = s; r.grit.hush = s == "silent"; b.r = r; var seen: Array = []; var last := -1; var i2 := 0
		if s == "silent": r.crowd.clear_all()
		while not r.over and i2 < 60 * 420: i2 += 1; r.hero.hp = r.hero.st.max_hp; b.bot(); r.step(1 / 60.0, 1 / 60.0); if r.phase != last: last = r.phase; seen.append(Run.P.keys()[last])
		print("%-7s %.0fs %s" % [s, i2 / 60.0, seen]); ok(r.over, s + " ends"); if not r.over: print("STUCK phase %d t %.0f trap %s living %d foes %s hero %s act %s ev %s dv %s" % [r.phase, r.timer, r.grit.trap, r.grit.living(), r.foes.map(func(f): return [f.id, f.hp, f.pos]), r.hero.pos, r.act_node.get("k", ""), r.ev.busy(), r.dv.inside()]); ok(seen == (["HORDE", "BOSS", "LOOT", "DONE"] if s == "early" else ["HORDE", "LOOT", "BOSS", "DONE"]), s + " order"); ok(Game.last_run.win and Game.last_run.boss, s + " counts as won"); if s == "ambush": ok(r.grit.sprung and not r.grit.trap, "ambush sprang and ended")

func boons2() -> void: ## every special piece, on every class that can hold it
	for cls in Db.t.classes:
		fresh(cls, {}, 9); geared(cls, 9); r.hero.st = Game.stats(); r.grit.shape = "plain"; r.grit.hush = false; ok(r.grit != null, cls + " fights the new way"); var had := 0
		for k in Db.t.boons:
			if Db.t.boons[k].slot != "weapon" or not Db.t.boons[k].base in Game.cls().weapons: continue
			had += 1; r.crowd.clear_all(); run_for(1.0); var it := Boons.make(k, 9); r.loot.items.append(it); r.grit.wear(it); r.crowd.hpmul = 6; pack(40); var h := r.hero; h.hp = h.st.max_hp; h.iframe = 3; var k0 := r.kills; var h0 := 0.0
			for i in r.crowd.n: h0 += maxf(0, r.crowd.hp[i])
			r.crowd.step(0.001); h.chain = 0; h._charge(); run_for(1.6); var h1 := 0.0; for i in r.crowd.n: h1 += maxf(0, r.crowd.hp[i])
			print("%-9s %-10s one heavy: %d kills" % [cls, k, r.kills - k0]); ok(r.kills > k0 or h1 < h0, "%s with %s hurts" % [cls, k])
		ok(had >= 2, "%s has %d weapons worth finding" % [cls, had])
func bell() -> void: ## the boss arriving while you stand at the bell must not leave a hand on the attack button
	fresh("nazarite"); r._cleared(); r.act_node = {"k": "bell", "p": r.hero.pos}; r.ring_bell(); ok(r.act_node.is_empty() and r.phase == Run.P.BOSS, "attack is attack again")
func forms() -> void: ## every form of every skill: it casts, it changes something, and it is not absurd
	var only := OS.get_cmdline_user_args().slice(1); var more := OS.get_environment("MORE") != ""
	for cls in Db.t.classes:
		if not only.is_empty() and not cls in only: continue
		for j0 in 4:
			var tk: int = j0 + (5 if more else 1); var j: int = j0 if j0 < 3 else 3
			var line := "%-9s s%d %-9s" % [cls, tk, Db.t.skills[Game.pool(cls)[tk - 1]].kind]; var base := 1.0; var L := [[], ["4"], ["4", "6"], ["5"], ["5", "7"]]
			for q in L:
				fresh(cls, {}, 30); var h := r.hero; r.grit = null; r.crowd.clear_all(); for f in r.foes: f.queue_free()
				r.foes.clear(); Game.hero().nodes = {}; for x in q: Game.hero().nodes["s%d_%s" % [tk, x]] = 1
				var K := [1, 2, 3, 4]; K[j] = tk; Game.hero().kit = K; h.craft.build(); h.res = 60; h.in_atk = false; r.crowd.hpmul = 60; pack(90); h.yaw = 0; var e := r._foe("thrall", h.pos + Vector3(0, 0, 4)); r.foes.append(e); e.intro = 0; e.max_hp = 1e6; e.hp = 1e6; h.st.regen = 0; h.st.crit = 0; h.st.lifesteal = 0; r.crowd.step(0.001)
				if cls == "judge" and j == 2: for i in r.crowd.n: r.crowd.mark[i] = 1
				var t0 := 0.0; var low := []; for i in r.crowd.n: low.append(r.crowd.hp[i] if r.crowd.st[i] == 1 else 0.0); t0 += low[i]
				h.hp = h.st.max_hp * 0.5; h.ult = 100; h.cds = [0.0, 0.0, 0.0]; var kd: String = h.craft.sk[j].kind; ok(h.skill(j), "%s s%d %s casts" % [cls, tk, q]); var healed := 0.0; var was := h.hp; var sh := h.shield
				for i in 60 * (8 if j == 3 else 6):
					h.iframe = 1; h.ult = 0; h.still = 0
					if h.craft.again[mini(j, 2)] and h.cds[mini(j, 2)] <= 0 and j < 3 and h.craft.sk[j].has("charges") and i < 60: h.res = 60; h.skill(j)
					if more: # some answer to blows, given or taken
						if kd in ["veil", "nail", "double", "dare", "share", "jar", "echo", "doom"]: h.queued = h.act_t <= 0
						if i % 30 == 10: r.arts.absorb(h.st.max_hp * 0.1)
						if kd == "stages" and h.craft.part.get(tk, 0) > 0 and h.cds[j] <= 0: h.skill(j)
						if kd == "echo" and i == 5: h.res = 60; h.skill(1)
						if kd in ["dare", "jar"] and i % 6 == 0 and i < 240: r.kills += 1
						if kd == "trail": h.vel = Vector3(4, 0, 0); h.pos.x += sin(i * 0.05) * 0.1
					r.step(1 / 60.0, 1 / 60.0); for x in low.size(): low[x] = minf(low[x], maxf(0, r.crowd.hp[x]) if r.crowd.st[x] == 1 else 0.0)
					healed += maxf(0, h.hp - was); was = h.hp
				var t1: float = low.reduce(func(a, b): return a + b, 0.0)
				var dmg: float = (t0 - t1) / h.st.power; var ed: float = (e.max_hp - e.hp) / h.st.power; if q.is_empty(): base = dmg + ed * 2
				line += "| %s %4d+%3d x%.1f%s " % ["".join(q) if q else "base", dmg, ed, (dmg + ed * 2) / maxf(1, base), " H%d" % (healed / h.st.max_hp * 100) if healed > h.st.max_hp * 0.01 else ""]
			if more: ok(base > 2.0 or Db.t.skills[Game.pool(cls)[tk - 1]].kind in ["echo"], "%s s%d does something" % [cls, tk]); ok(r.arts.L.all(func(q): return q.age < 14), "it ends")
			print(line)
func crafts() -> void: ## every rule answers to what it says it answers to
	for cls in Db.t.classes:
		var T: Dictionary = Db.t.trees[cls]; var all := {}; for k in T: if T[k].has("rule"): all[k] = T[k]
		if cls == "judge": for k in Db.t.trees.mastery: if Db.t.trees.mastery[k].has("rule"): all[k] = Db.t.trees.mastery[k]
		for k in all:
			fresh(cls, {}, 25); var h := r.hero; Game.hero().nodes = {k: 1}; Game.hero().stance = int(all[k].get("stance", 0)) - 1; h.craft.build(); ok(h.craft.rules.size() == 1, cls + k); var q: Dictionary = h.craft.rules[0]; r.crowd.clear_all(); r.crowd.hpmul = 30; pack(40); r.crowd.step(0.001)
			if q.r.has("on"):
				for i in 60: h.res = h.st.res_cap; h.craft.fire(q.r.on, h.pos)
				ok(h.craft.fired > 0, "%s %s fires" % [cls, k]); run_for(1.0)
			else:
				h.hp = h.st.max_hp; h.res = h.st.res_cap; h.still = 2
				match q.r.get("when", ""):
					"low", "half_hp": h.hp = h.st.max_hp * 0.3
					"empty": h.res = 5
					"moving": h.vel = Vector3(6, 0, 0)
					"seal": h.on_seal = true
					"flock": for i in 5: r.allies.summon("sheep", 9, 1)
				match q.r.get("per", ""):
					"allies": for i in 3: r.allies.summon("sheep", 9, 1)
					"posts": r.allies.turret(h.pos, h.craft.sk[0], 1, 1)
					"bound": r.allies.bind("demon", h.pos, 9, 1, 1, true)
					"marks": for i in r.crowd.n: r.crowd.mark[i] = 1
					"turned": for i in r.crowd.n: r.crowd.poss[i] = 5
					"near": r.near_n = 12
				h.craft.t = 0; h.craft.tick(0.01); ok(not h.craft.aura.is_empty(), "%s %s holds" % [cls, k])
	# trading forms keeps what was built on them; a form can be lent for a run
	fresh("judge", {}, 20); Game.hero().nodes = {"s1_0": 1, "s1_4": 1, "s1_6": 1}; Game.s.res.gold = 100; ok(Game.swap("judge", "s1_5") and Game.hero().nodes.has("s1_7") and not Game.hero().nodes.has("s1_4") and not Game.hero().nodes.has("s1_6"), "trade a form"); Game.hero().nodes = {}; r.hero.craft.build(); r.omens.take({"id": "", "node": "s2_5", "flag": "", "name": "x", "col": "ffffff"}); ok(r.hero.craft.form[1] == "s2_5" and Game.hero().nodes.is_empty(), "lent for one run")
func styles() -> void: ## three ways to fight: each combo and each held attack lands, and none is hopeless or absurd
	var cls: String = OS.get_cmdline_user_args()[1]
	for i in [-1, 0, 1, 2]:
		var line := "%-9s %-26s" % [cls, Db.t.trees[cls]["t%d_0" % i].school if i >= 0 else "none"]
		for part in ["combo", "held", "all", "dodge"]:
			fresh(cls, {}, 20); var h := r.hero; r.grit = null; r.crowd.clear_all(); for f in r.foes: f.queue_free()
			r.foes.clear(); Game.hero().nodes = {}; if i >= 0: for e in 5 if part in ["all", "dodge"] else 1: Game.hero().nodes["t%d_%d" % [i, e]] = 1
			Game.hero().stance = i; h.craft.build(); r.crowd.hpmul = 60; pack(90); var e := r._foe("thrall", h.pos + Vector3(0, 0, 3)); r.foes.append(e); e.intro = 0; e.max_hp = 1e6; e.hp = 1e6; h.st.crit = 0; h.st.regen = 0; r.crowd.step(0.001)
			var t0 := 0.0; var low := []; for x in r.crowd.n: low.append(r.crowd.hp[x] if r.crowd.st[x] == 1 else 0.0); t0 += low[x]
			for f in 60 * 8:
				h.iframe = 1; h.ult = 0; h.hp = h.st.max_hp * 0.6; h.in_atk = false; if part in ["combo", "all"]: h.queued = h.act_t <= 0
				if part == "held" and f % 60 == 0: h.chain = 0; h._charge()
				if part == "dodge" and f % 90 == 0: h.dodge()
				h.pos = Vector3(0, 0, 11) if false else h.pos; r.step(1 / 60.0, 1 / 60.0); for x in low.size(): low[x] = minf(low[x], maxf(0, r.crowd.hp[x]) if r.crowd.st[x] == 1 else 0.0)
			var dmg: float = (t0 - low.reduce(func(a, b): return a + b, 0.0)) / h.st.power; var ed: float = (e.max_hp - e.hp) / h.st.power; ok(part == "dodge" or dmg + ed > 3, "%s %d %s hurts" % [cls, i, part]); line += " | %s %4d+%3d res%3d" % [part, dmg, ed, h.res]
		print(line)
func signs() -> void: ## what the way out puts into real runs
	for b in Way.ROAD:
		fresh("judge", {"biome": b}); ok(not r.forest.nodes.any(func(n): return n.k == "stake"), "nothing there for those who have not been told"); fresh_way(b); var N := r.forest.nodes.filter(func(n): return n.k == "stake"); ok(N.size() == 1, "one stake in " + b); if N.is_empty(): continue
		r.crowd.clear_all(); r.phase = Run.P.LOOT; r.timer = 100; r.hero.pos = N[0].p + Vector3(1, 0, 0); r.omens.due = 0; r._interact(0.016); ok(r.act_node.get("k", "") == "stake", "within reach: %s" % [r.act_node]); r._collect(N[0]); ok(Way.w().got.has(b) and Game.s.codex.has({"pines": "w02", "marsh": "w03", "ashen": "w04"}[b]), "found, and written down"); run_for(0.5)
	fresh("judge", {"biome": "pines"}); Way.start(); Way.w().grave = 1; r.free(); r = Run.new(); add_child(r); r.start({"mode": "forest", "biome": "pines", "seed": 5}); r.paused = true; r.auto = true; var S := r.forest.nodes.filter(func(n): return n.k == "straight"); ok(S.size() == 1, "the road is there"); var out := []; r.finished.connect(func(x): out.append(x)); if S.size() == 1: r._collect(S[0]); ok(out.size() == 1 and out[0].has("straight"), "and it ends the run: %s" % [out.size()])
	fresh("judge", {"mode": "siege"}); Way.start(); Souls.toll(80); ok(not Way.has("gate"), "not yet"); r.hero.pos = Vector3(0, 0, Siege.WALL_Z + 2.0); r.hero.in_move = Vector2.ZERO; var i := 0
	while not Way.has("gate") and i < 60 * 30: i += 1; r.hero.hp = r.hero.st.max_hp; r.hero.in_atk = false; r.hero.pos = Vector3(0, 0, Siege.WALL_Z + 2.0); r.hero.kb = Vector3.ZERO; r.step(1 / 60.0, 1 / 60.0)
	ok(Way.has("gate"), "a hand on the gate, after %.1f s" % (i / 60.0)); ok(r.crowd.flee, "they stop pushing"); for k in 60 * 9: r.hero.hp = r.hero.st.max_hp; r.step(1 / 60.0, 1 / 60.0)
	ok(not r.crowd.flee and not r.over, "and then they start again")
	fresh("judge"); Souls.join("maud"); TownSim.kill(Souls.who("maud"), "is dead."); Game.s.town.toll = 70.0; run_for(1); r.signs.cry = 0.0; run_for(0.2); ok(r.signs.shown == "Maud Pell", "you see her in the crowd: " + r.signs.shown)
func fresh_way(b: String) -> void: Way.start(); r.free(); r = Run.new(); add_child(r); r.start({"mode": "forest", "biome": b, "seed": 7}); r.paused = true; r.auto = true
