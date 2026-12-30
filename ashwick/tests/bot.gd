extends Node
## Headless play-through. godot --headless res://tests/bot.tscn -- class biome [mode] [level]
var r: Run
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); Game.save_path = "user://bot_%s_%s.save" % [a[0], a[1]]; Game.new_game(); Game.pick_class(a[0]); TownSim.start(); var mode: String = a[2] if a.size() > 2 else "forest"; Game.hero().level = int(a[3]) if a.size() > 3 else 1
	if Game.hero().level >= 12: Game.hero().path = randi() % 2
	var L: int = Game.hero().level
	if OS.has_environment("KIT"): Game.hero().kit = Array(OS.get_environment("KIT").split(",")).map(func(x): return int(x)); print("KIT ", Game.kit())
	var skip := "4" if OS.get_environment("FORM") == "b" else "5" # which side of every fork to take
	var sty := int(OS.get_environment("STYLE")) if OS.get_environment("STYLE") != "" else L % 3; for i in 5: Game.learn(a[0], "t%d_%d" % [sty, i]) # one way of fighting first, then the skills
	for i in 5: for k: String in Db.t.trees[a[0]]: if not (Db.t.trees[a[0]][k].get("what", "") == "form" and k.ends_with(skip)) and not (k[0] == "s" and k[2] == "_" and not int(k[1]) in Game.kit()): Game.learn(a[0], k)
	if L > 3: Game.hero().equip.weapon = Game.make_weapon(Game.cls().weapons[0], mini(3, 1 + L / 8), L)
	for q in Game.SLOTS: if q != "weapon" and L > 3: Game.hero().equip[q] = Game.make_armor(q, mini(3, L / 6), L)
	var cfg := {"biome": a[1], "mode": mode, "seed": 5 if a.size() < 6 else int(a[5])}; if a.size() > 4: cfg.boss = a[4]
	if mode == "raid": TownSim.go_rogue(TownSim.add_survivor()); cfg.rival = Game.s.town.rivals[0]
	if OS.has_environment("MATE"):
		var j := OS.get_environment("MATE"); Game.s.res.food = 40; for k in Db.t.survivor_skills: if Db.t.survivor_skills[k].job == j: TownSim.ppl()[0].skill = k
		TownSim.ppl()[0].tired = 0.0; TownSim.ppl()[0].health = 100.0; Game.s.town.mate = TownSim.ppl()[0].id
	r = Run.new(); add_child(r); r.start(cfg); r.paused = true; r.auto = true; r.finished.connect(func(x): print("LOW %d%% TOOK %d%% L %d %d %d " % ([r.grit.low * 100, r.grit.took * 100, r.grit.made, r.grit.landed, r.grit.near_] if r.grit else [0, 0, 0, 0, 0]), "END ", a[0], " ", a[1], " ", mode, " win=", x.win, " dead=", x.get("dead", false), " kills=", x.kills, " elites=", x.elites, " t=%.0f" % x.time, " lvl=", Game.hero().level, " items=", x.loot.items.size(), " res=", x.loot.res, " surv=", x.loot.surv.size(), " ev=", r.ev.done, " minis=", r.dv.won, " t_in=%.0f" % r.dv.t, " omens=", x.omens.size(), " lore=", x.loot.lore.size(), " | ", x.get("company", [])))
	var rt := 0.0; var worst := 0.0; var tot := 0.0; var c := 0; var pt := 0.0; var pc := 0; var ph := 0; var peak := 0; var hurt := r.hero.hp; var log := []
	var T0 := Time.get_ticks_msec(); print("started")
	for i in 60 * 600:
		if r.over or Time.get_ticks_msec() - T0 > 45000: break
		bot(); var t0 := Time.get_ticks_usec(); var gd := 1 / 60.0; if r.hs > 0: r.hs -= gd; gd *= 0.06
		elif r.slow > 0: r.slow -= gd; gd *= 0.35
		rt += 1 / 60.0; r.step(gd, 1 / 60.0); var dt := (Time.get_ticks_usec() - t0) / 1000.0; tot += dt; c += 1; worst = maxf(worst, dt); peak = maxi(peak, r.crowd.alive); if r.crowd.alive >= 200: pt += dt; pc += 1
		if ph != r.phase: log.append("%s@%.0fs hp%d%%" % [Run.P.keys()[r.phase], rt, 100 * r.hero.hp / r.hero.st.max_hp]); ph = r.phase
	print("PERF ", a[0], " avg %.2fms" % (tot / maxi(1, c)), " at200+ %.2fms (%d frames)" % [pt / maxi(1, pc), pc], " worst %.1fms" % worst, " peak ", peak, "  ", log, " over=", r.over, " end t=%.0f wall=%d act=%s alive=%d foes=%d %s" % [rt, Time.get_ticks_msec() - T0, r.act_node.get("k", ""), r.crowd.alive, r.foes.size(), str(r.foes.map(func(f): return [f.id, f.hp, f.dead, f.intro, f.get_meta_list(), f.pos.distance_to(r.hero.pos), f.d.has("ward")])) + str([r.co.ma, r.co.ba].map(func(q): return q.get("down", -1)))]); get_tree().quit()
func bot() -> void:
	var h := r.hero; h.in_atk = r.act_new or not r.act_node.get("k", "") in ["hollow", "hollow_out", "bell", "home"] or r.crowd.alive + r.foes.size() > 0; var d := h.target_dir() if r.crowd.alive + r.foes.size() > 0 else Vector3.ZERO; var keep: bool = h.weapon.combo[0].has("shot")
	if r.ev.busy(): var g := r.ev.goal(); if g != Vector3.INF: d = g - h.pos; h.in_move = Vector2(d.x, d.z).normalized(); for i in 4: h.skill(i)
	if r.ev.busy() and r.ev.goal() != Vector3.INF: return
	if r.dv.inside() and r.crowd.alive + r.foes.size() == 0: # deeper in, or out
		var g := r.dv.goal(); if g == Vector3.INF: g = h.pos
		d = g - h.pos; h.in_move = Vector2(d.x, d.z).normalized() if d.length() > 1.2 else Vector2.ZERO; return
	if r.co.wild and r.co.wild.has_meta("calm"): d = r.co.wild.pos - h.pos; h.in_atk = true; h.in_move = Vector2(d.x, d.z).normalized() if d.length() > 2.5 else Vector2.ZERO; return
	for a in [r.co.ma, r.co.ba]: if not a.is_empty() and a.down > 0 and a.p.distance_to(h.pos) > 1.5 and r.phase != Run.P.BOSS: d = a.p - h.pos; h.in_move = Vector2(d.x, d.z).normalized(); for i in 4: h.skill(i)
	if [r.co.ma, r.co.ba].any(func(a): return not a.is_empty() and a.down > 0) and r.phase != Run.P.BOSS: return
	if r.phase == Run.P.LOOT and not r.ev.busy() and not r.dv.inside() and r.co.wild == null:
		var best := Vector3.INF
		for n in r.forest.nodes: if not n.done and (n.k != "vault" or r.co.has("vault")) and n.p.distance_to(h.pos) < best.distance_to(h.pos): best = n.p
		for n in r.forest.nodes: if not n.done and n.k in ["cage", "cabin"] and r.mode == "forest": best = n.p
		for n in r.forest.nodes: if not n.done and n.k.begins_with("ev_") and n.p.distance_to(h.pos) < 60: best = n.p
		for n in r.forest.nodes: if not n.done and n.k == "hollow" and r.timer > 110: best = n.p
		for n in r.forest.nodes: if not n.done and n.k == "den" and r.timer > 100: best = n.p
		if r.timer < 90 or best == Vector3.INF: best = r.forest.bell
		d = best - h.pos; h.in_move = Vector2(d.x, d.z).normalized() if d.length() > 1.6 else Vector2.ZERO
		if r.mode == "raid" and best == r.forest.bell: h.in_move = Vector2.ZERO
		return
	if r.sg and r.sg.hot != Vector3.INF and r.sg.hot.distance_to(h.pos) > 5.0: d = (r.sg.hot - h.pos).normalized(); h.in_move = Vector2(d.x, d.z); for i in 4: h.skill(i)
	if r.sg and r.sg.hot != Vector3.INF and r.sg.hot.distance_to(h.pos) > 5.0: return
	if keep and h.mech != "vigil": d = d.rotated(Vector3.UP, 1.4)
	h.in_move = Vector2(d.x, d.z) * (0.9 if h.mech != "vigil" else 0.0) if sin(r.time * 0.9) > -0.5 else Vector2(-d.x, -d.z)
	if r.phase == Run.P.BOSS and r.arn: var g := r.arn.hint(); if g != Vector3.INF and g.distance_to(h.pos) > (2.4 if r.arn.kind == "flock" else 1.2): h.in_move = Vector2(g.x - h.pos.x, g.z - h.pos.z).normalized()
	if r.grit: for l in r.grit.leaps.values(): if l.go and not l.has("seen") and l.to.distance_to(h.pos) < 1.6: l.seen = true; if randf() < float(OS.get_environment("DODGE") if OS.has_environment("DODGE") else "0.5"): h.dodge()
	if r.foes.any(func(f): return not f.cur.is_empty() and f.pos.distance_to(h.pos) < 9 and f.tele < 0.3): h.dodge()
	for i in 4: h.skill(i)
