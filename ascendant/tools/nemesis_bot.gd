extends SceneTree
## Nemesis prototype bot (game/nemesis_layer.gd). Two modes:
##  story (default): the real game scene; a predator mauls and kills the player -> it becomes a named nemesis, ranks up, the death card names it, the heir is
##    chosen, the nemesis comes for the heir and hunts it; the heir beats it, the choice appears, "maim"; the journal tells the feud. Asserts each step (prints PASS/FAIL).
##    With a display it writes PREFIX_1_death.png, _2_hunted.png, _3_choice.png, _4_journal.png.
##    xvfb-run -a -s "-screen 0 2560x1200x24" $GODOT --path . --rendering-driver opengl3 --resolution 2160x1080 -s tools/nemesis_bot.gd -- --touch /tmp/nemesis/shot
##    $GODOT --headless --path . -s tools/nemesis_bot.gd -- story
##  rate: headless playtest-style bot lives (no scripting of the nemesis), counts how many nemeses arise per 10 minutes, of which species and why.
##    $GODOT --headless --path . -s tools/nemesis_bot.gd -- rate seeds=1,2,3,4,5 secs=600 species=vole
var fails := 0
var pre := "/tmp/nemesis/shot"

func ok(c: bool, msg: String) -> void:
	print(("PASS " if c else "FAIL ") + msg)
	if not c: fails += 1

func wait_s(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0: await process_frame

func snap(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	var img := root.get_viewport().get_texture().get_image()
	if img: img.save_png("%s_%s.png" % [pre, name]); print("wrote %s_%s.png" % [pre, name])

func _initialize() -> void:
	var args := {"mode": "story", "seeds": "1,2,3,4,5", "secs": "600", "species": "vole", "seed": "7"}
	for a in OS.get_cmdline_user_args():
		if a in ["story", "rate"]: args["mode"] = a
		elif "=" in a: var kv := a.split("="); args[kv[0]] = kv[1]
		elif not a.begins_with("--"): pre = a
	if args["mode"] == "rate": _rate(args); quit(); return
	await _story(int(args["seed"]), str(args["species"]))
	print("nemesis_bot story: %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(1 if fails > 0 else 0)

func _predator_for(ps: PlayScene, p: Critter) -> Critter:
	var best: Critter = null
	for c in ps.critters:
		if is_instance_valid(c) and c != p and c.sp != p.sp and c.carniv >= 0.5 and c.civ_id < 0 and not Genome.aquatic_bp(c.bp):
			if best == null or c.mass > best.mass: best = c
	if best: return best
	# none near: bring one of the world's hunters here (any carnivorous land deme)
	for r in EcoSim.RW * EcoSim.RH:
		for d in ps.sim.pops[r]:
			var bp: int = ps.sim.species[d["sp"]]["bp"]
			if Genome.aquatic_bp(bp) or int(d["sp"]) == p.sp: continue
			var c := ps._make_critter((d["g"] as PackedFloat32Array).duplicate(), bp, int(d["sp"]), p.position, 0.5)
			if c.carniv >= 0.5: return c
			c.died.disconnect(ps._on_died); ps.critters.erase(c); c.queue_free()
	return null

func _story(seed_: int, arch: String) -> void:
	DirAccess.make_dir_recursive_absolute(pre.get_base_dir())
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait_s(4.0)
	main._on_start_new(seed_, arch, 40, "origins")
	var t0 := Time.get_ticks_msec()
	while main.title != null and Time.get_ticks_msec() - t0 < 60000: await process_frame
	await wait_s(1.5)
	var ps: PlayScene = main.play
	ok(ps != null and ps.nemesis != null, "the play scene has a nemesis layer")
	var p := ps.player
	print("player: %s (%s) touch=%s" % [p.display_name(), p.sp_name, str(Touch.active)])
	# an heir in the den
	var heir := ps._make_critter(p.genome.duplicate(), p.bp, p.sp, p.position + Vector2(-40, 30), 0.3)
	heir.bloodline = ps.bloodline_id; heir.position = p.position + Vector2(-40, 30)
	var pred := _predator_for(ps, p)
	ok(pred != null, "found a predator (%s)" % (pred.sp_name if pred else "none"))
	if pred == null: return
	pred.position = p.position + Vector2(70, 0)
	# 1) it mauls the player, the player gets away: it is remembered
	p.take_hit(p.hp_max * 0.5 / maxf(1.0 - 0.6 * float(p.ph["armor"]), 0.1) / Difficulty.damage_taken(), pred, Vector2.ZERO)
	pred.position = p.position + Vector2(800, 0); pred.think_t = 99.0; pred.state = "wander"
	await wait_s(0.5)
	var reg := ps.nemesis.reg
	ok(reg.created == 1 and not reg.by_critter(pred.id).is_empty(), "a predator that mauled you and lost you is promoted (%d rivals)" % reg.created)
	var n := reg.by_critter(pred.id)
	if n.is_empty(): return
	print("nemesis: ", Nemesis.full_name(n), " rank ", n["rank"])
	# 2) it comes back and kills the player
	pred.position = p.position + Vector2(60, 0)
	var name_before := Nemesis.full_name(n)
	p.die(pred)          # a killing blow (take_hit can be saved by the second-wind perk, which made the first bot run fail)
	await wait_s(0.6)
	ok(int(n["wins"]) == 1 and int(n["rank"]) == 2, "it beat the player: rank %d, wins %d" % [n["rank"], n["wins"]])
	ok(Nemesis.full_name(n) != name_before, "it earned a title: %s -> %s" % [name_before, Nemesis.full_name(n)])
	ok((n["behaviours"] as Array).size() == 2, "it learned a behaviour: %s" % str(n["behaviours"]))
	ok(str(ps.death_card.get("epitaph", "")).contains(str(n["name"])), "the death card's prose names it: " + str(ps.death_card.get("epitaph", "")))
	ok(str(ps.death_card.get("line", "")).contains(Nemesis.full_name(n)), "the death card's line names killer and title: " + str(ps.death_card.get("line", "")))
	await wait_s(1.0)
	snap("1_death")
	# 3) the heir takes up the line; the nemesis comes for it
	var gen0 := ps.generation
	ps.resolve_death(0)
	await wait_s(0.3)
	ok(ps.player == heir and ps.generation == gen0 + 1, "the heir is chosen (gen %d)" % ps.generation)
	ok(str(n["state"]) == "hunting" and float(n["hunt_t"]) > 0.0 and float(n["hunt_t"]) <= 60.0, "the nemesis sets out to hunt the heir (arrives in %.0f s)" % float(n["hunt_t"]))
	print("  (bot shortens the %.0f s wait to 1 s)" % float(n["hunt_t"]))
	n["hunt_t"] = 1.0
	await wait_s(2.0)
	var body := ps.nemesis.body(int(n["nid"]))
	ok(body != null, "a body of %s appears near the heir" % n["name"])
	if body == null: return
	ok(body.target == heir and body.state == "hunt", "it hunts the heir (state %s, target is heir: %s)" % [body.state, str(body.target == heir)])
	ok(ps.nemesis.is_hunting_player(), "the HUD says it is hunting you")
	var d0 := body.position.distance_to(heir.position)
	ps.player.move_dir = Vector2.ZERO
	# keep the heir alive and still while the camera frames the approach
	var t1 := Time.get_ticks_msec()
	while body.position.distance_to(heir.position) > 260.0 and Time.get_ticks_msec() - t1 < 8000:
		heir.hp = heir.hp_max; await process_frame
	var d1 := body.position.distance_to(heir.position)
	ok(d1 < d0 or d1 <= 260.0, "it closes in on the heir (%.0f -> %.0f px)" % [d0, d1])
	snap("2_hunted")
	# 4) the heir beats it: the choice appears
	heir.hp = heir.hp_max
	body.take_hit(body.hp + 999.0, heir, Vector2.ZERO)
	await wait_s(0.8)
	ok(ps.nemesis.pending == int(n["nid"]) and is_instance_valid(body), "a lethal blow leaves it beaten at your feet, the choice is offered")
	snap("3_choice")
	# tap Maim through the HUD's own button rectangle (synthetic touch)
	var tapped := false
	for b in ps.nemesis.hud._btns:
		if str(b["choice"]) == "maim":
			var ev := InputEventScreenTouch.new(); ev.index = 3; ev.pressed = true; ev.position = (b["rect"] as Rect2).get_center()
			ps.nemesis.hud._input(ev); tapped = true
	if not tapped: ps.nemesis.choose("maim")
	ok(tapped, "the Maim button was on screen and tapped")
	ok(str(n["state"]) == "maimed" and (n["scars"] as Array).size() == 1, "maimed: %s carries %s and is now %s" % [n["name"], str(n["scars"]), n["title"]])
	await wait_s(1.5)
	var story := 0
	for e in ps.journal: if str(e["text"]).contains(str(n["name"])): story += 1
	ok(story >= 4, "the journal tells the feud (%d lines name it)" % story)
	for e in ps.journal: if str(e["text"]).contains(str(n["name"])): print("  journal: ", e["text"])
	ps.do_action("journal")
	await wait_s(1.0)
	snap("4_journal")

# ------------------------------------------------------------------ rate
func _rate(args: Dictionary) -> void:
	var secs := float(args["secs"])
	var all_sp := {}
	for sp_arch in str(args["species"]).split(","):
		for s in str(args["seeds"]).split(","):
			var ps := PlayScene.new(); ps.autoplay_input = false
			root.add_child(ps)
			ps.start_new(int(s), sp_arch, 60)
			var rng := RandomNumberGenerator.new(); rng.seed = int(s)
			var t := 0.0; var dt := 0.05; var dir := Vector2.RIGHT; var dir_t := 0.0
			var t0 := Time.get_ticks_msec()
			while t < secs:
				t += dt
				var p := ps.player
				if is_instance_valid(p) and not p.is_queued_for_deletion():
					dir_t -= dt
					if dir_t <= 0.0: dir_t = rng.randf_range(2.0, 5.0); dir = Vector2.RIGHT.rotated(rng.randf() * TAU)
					_bot(ps, p, dt, dir)
				if ps.nemesis and ps.nemesis.pending >= 0: ps.nemesis.choose(["slay", "maim", "spare"][rng.randi() % 3])
				ps._process(dt)
				for c in ps.critters:
					if is_instance_valid(c): c.tick(dt)
				if ps.observer and not is_instance_valid(ps.player): break
			var reg := ps.nemesis.reg
			var kinds := {}; var causes := {}; var sps := {}
			for n in reg.rivals:
				kinds[n["kind"]] = int(kinds.get(n["kind"], 0)) + 1; causes[n["cause"]] = int(causes.get(n["cause"], 0)) + 1; sps[n["sp_name"]] = int(sps.get(n["sp_name"], 0)) + 1
				all_sp[n["sp_name"]] = int(all_sp.get(n["sp_name"], 0)) + 1
			var wins := 0
			for n in reg.rivals: wins += int(n["wins"])
			print("   heir_hunts=%d nemesis_kills_of_player=%d" % [ps.nemesis.heir_hunts, wins])
			var top := ""
			for n in reg.rivals: top += "%s(r%d %s) " % [Nemesis.full_name(n), n["rank"], n["state"]]
			print("RATE species=%s seed=%s game_s=%.0f deaths=%d gens=%d nemeses=%d per10min=%.1f kinds=%s causes=%s species=%s wall=%.0fs" % [sp_arch, s, t, ps.chronicle.filter(func(l): return str(l).contains(" died (")).size(), ps.generation, reg.created, reg.created * 600.0 / maxf(t, 1.0), str(kinds), str(causes), str(sps), (Time.get_ticks_msec() - t0) / 1000.0])
			print("   rivals: ", top)
			ps.queue_free()
	print("RATE all species: ", all_sp)

func _bot(ps: PlayScene, p: Critter, dt: float, dir: Vector2) -> void:
	p.use_aim = false
	var threat: Critter = null; var prey: Critter = null; var td := 400.0; var pd := 500.0
	for c in ps.critters:
		var o: Critter = c
		if o == p or not is_instance_valid(o) or o.sp == p.sp: continue
		var d := p.position.distance_to(o.position)
		if o.carniv > 0.55 and o.mass > p.mass * 0.6 and d < td: threat = o; td = d
		if o.carniv < 0.8 and o.mass < p.mass * 2.0 and o.mass > p.mass * 0.02 and d < pd and o.civ_id < 0: prey = o; pd = d
	p.move_dir = dir * 0.6
	if threat and (p.hp < p.hp_max * 0.6 or threat.mass > p.mass * 1.5):
		p.move_dir = (p.position - threat.position).normalized()
		if td < 120.0: p.dodge()
		return
	var fight: Critter = threat if threat else (prey if (p.energy < 0.6 and p.carniv > 0.4) else null)
	if fight:
		var d2 := fight.position - p.position
		p.move_dir = d2.normalized(); p.aim = d2.angle(); p.use_aim = true; p.heading = d2.angle()
		if d2.length() < p.ph["L"] * 0.6 + fight.radius(): p.start_attack()
		return
	if p.energy < 0.55: p.move_dir = Vector2.ZERO; p._graze(dt)
	if p.is_adult() and randf() < 0.004: ps.try_mate(p)
