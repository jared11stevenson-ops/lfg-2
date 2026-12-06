extends SceneTree
## Soak the real game scene: godot --headless --path . -s res://tools/soak.gd -- seed=5 species=rook mode=seven frames=4000
func _initialize():
	var a := {"seed": "5", "species": "rook", "mode": "seven", "frames": "4000", "ticks": "320"}
	for u in OS.get_cmdline_user_args():
		var kv := u.split("=")
		if kv.size() == 2: a[kv[0]] = kv[1]
	var s := EcoSim.new()
	var aw := []
	if a.get("ckpt", "") != "":
		s.load_checkpoint(a["ckpt"])        # start from a saved (late-game) world: nothing else is applied
	else:
		s.generate(int(a["seed"]))
		for i in int(a["ticks"]): s.step()
		aw = Scenario.apply(s, a["mode"], a["species"])
	var ps := PlayScene.new(); ps.autoplay_input = false
	root.add_child(ps)
	ps.start_from_sim(s, a["species"])
	var events := []
	ps.run_event.connect(func(res, sc):
		events.append(res["id"])
		print("RUN EVENT tick %d: %s (%s) score %d parts %s" % [ps.sim.tick, res["title"], res["id"], sc["total"], str(sc["parts"])])
		print("END CARD ORACLE LINE: %s" % str(sc.get("oracle", "")))
		print("ORACLE LOG [tick, odds]: %s" % str(ps.oracle_log))
		if a.get("stop_on_event", "0") == "1": ps.set_meta("stop_now", true))
	if a.has("tier"): Quality.set_tier(int(a["tier"])); ps.perf.locked = true; print("quality tier forced to ", Quality.tier)
	print("awakened: ", aw)
	ps.speed_idx = int(a.get("speed", "0"))
	for what in str(a.get("off", "")).split(","):
		match what:
			"hud": ps.hud.process_mode = Node.PROCESS_MODE_DISABLED; ps.hud.visible = false
			"critters": for c in ps.critters: c.process_mode = Node.PROCESS_MODE_DISABLED; c.visible = false
			"props": ps.props.process_mode = Node.PROCESS_MODE_DISABLED; ps.props.visible = false
			"structs": ps.structs.process_mode = Node.PROCESS_MODE_DISABLED; ps.structs.visible = false
	var t0 := Time.get_ticks_msec()
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var deaths0 := 0
	var seen_ev := {}
	for f in int(a["frames"]):
		await process_frame
		if ps.has_meta("stop_now"): break
		if is_instance_valid(ps.player) and f % 30 == 0:
			ps.player.move_dir = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized() * 0.7
		if a.get("panels", "0") == "1" and f % 150 == 0:      # exercise the panel drawing code with live data, one panel at a time
			var which := (f / 150) % 5
			ps.show_oracle = which == 1; ps.show_people = which == 2; ps.show_diplo = which == 3; ps.show_blood = which == 4; ps.show_journal = false
		if f % 30 == 0 and not Doctrine.players_civ(ps.sim, ps.player_sp).is_empty() and not (Doctrine.players_civ(ps.sim, ps.player_sp).get("offer", []) as Array).is_empty(): ps._choose_doctrine(0)
		for e in ps.sim.events:
			if e["type"] == "collapse" and e["sp"] == ps.player_sp and not seen_ev.has(e["tick"]):
				seen_ev[e["tick"]] = true; print("COLLAPSE t%d %s" % [e["tick"], e["text"]])
		if f % 300 == 0:
			var mine := Doctrine.players_civ(ps.sim, ps.player_sp)
			if Doctrine.players_civ(ps.sim, ps.player_sp).is_empty():
				var rooks := []
				for c in ps.sim.civs: if ps.sim.species[c["sp"]]["arch"] == a["species"] and c["collapsed"] < 0: rooks.append("%s sp%d era%d" % [c["name"], c["sp"], c["era"]])
				print("  player_sp %d (%s) player.sp %d; living civs of that kind: %s" % [ps.player_sp, ps.sim.species[ps.player_sp]["arch"], ps.player.sp if is_instance_valid(ps.player) else -1, str(rooks)])
				for c in ps.sim.civs:
					if c["sp"] == ps.player_sp: print("  rook civ %s era %d collapsed t%d why %s origin %s pop %.0f" % [c["name"], c["era"], c["collapsed"], str(c.get("collapse_why", "-")), str(c.get("origin", "dawn")), float(c.get("pop", 0))])
			print("structlayer draws %d avg %.1f ms drawn structs/draw %.0f" % [StructureLayer.draws, float(StructureLayer.draw_us) / maxf(StructureLayer.draws, 1) / 1000.0, float(StructureLayer.drawn_structs) / maxf(StructureLayer.draws, 1)])
			print("proc %.0fms wall %ds frame %d tick %d critters %d player %s gen %d civs %d mine_era %s doctrines %s" % [Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, (Time.get_ticks_msec() - t0) / 1000, f, ps.sim.tick, ps.critters.size(), str(is_instance_valid(ps.player)), ps.generation, ps.sim.civs.size(), str(mine.get("era", "-")), str(mine.get("doctrines", []))])
	var jl := 0; var breed := 0
	for e in ps.journal: jl += 1; if str(e.get("text", "")).contains("breeding toward"): breed += 1
	print("journal entries %d, 'breeding toward' lines %d" % [jl, breed])
	print("done tick=%d events=%s chronicle_tail=%s" % [ps.sim.tick, str(events), str(ps.chronicle.slice(-3))])
	quit()
