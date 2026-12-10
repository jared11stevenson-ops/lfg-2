extends SceneTree
## BLOODLINE between lives, in a real play scene: starts a world (young = "origins" or mature = "seven"), fabricates a death's info dict and runs
## BetweenLives.begin with a timeout. Reports ms per frame during the block (max / p95), the sim work per frame, ticks advanced, lines shown, the effect applied,
## the card dealt and the choice; optional screenshots of the montage, the awakening beat and the card.
##   tools/gslot.sh xvfb-run -a -s "-screen 0 2560x1200x24" $GODOT --path . --rendering-driver opengl3 --resolution 2160x1080 -s tools/between_lives_bot.gd -- --touch world=mature arch=mole awaken=1 /tmp/me/bl
## Args: world=young|mature  seed=N  arch=ID  ticks=N (override the block)  awaken=1 (show the awakening beat even if the people predates the block)  skip=1 (tap SKIP at once)
##       crisis=1 (stage unrest + hunger in the player's people so a council card is due; say so when you cite it)  shots=0 (no PNGs)  PREFIX (path prefix of the PNGs)
func wait_s(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0: await process_frame

func snap(path: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(path)
	print("shot: ", path)

func _initialize() -> void:
	var pre := "/tmp/bl/bl"; var world := "mature"; var arch := "mole"; var seed_ := 11; var awaken := false; var skip := false; var shots := true; var ticks := -1; var crisis := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("world="): world = a.substr(6)
		elif a.begins_with("arch="): arch = a.substr(5)
		elif a.begins_with("seed="): seed_ = int(a.substr(5))
		elif a.begins_with("ticks="): ticks = int(a.substr(6))
		elif a == "awaken=1": awaken = true
		elif a == "skip=1": skip = true
		elif a == "shots=0": shots = false
		elif a == "crisis=1": crisis = true
		elif not a.begins_with("--"): pre = a
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait_s(4.0)
	main._on_start_new(seed_, arch, 40, "seven" if world == "mature" else "origins")
	var t0 := Time.get_ticks_msec()
	while main.title != null and Time.get_ticks_msec() - t0 < 120000: await process_frame
	await wait_s(3.0)
	var play: Node = main.play
	if play == null or play.sim == null: print("BL-FAIL no play scene"); quit(1); return
	var sim: EcoSim = play.sim
	var civ0 := Doctrine.players_civ(sim, int(play.player_sp))
	print("world=%s arch=%s seed=%d tick=%d people=%s" % [world, arch, seed_, sim.tick, civ0.get("name", "<none>")])
	if crisis and not civ0.is_empty(): civ0["unrest"] = 0.6; civ0["famine_t"] = 3; civ0["wealth"] = maxf(float(civ0["wealth"]), 46.0); print("staged: unrest 0.6, famine")
	var info := {"gen": 3, "cause": "taken by a hawk", "killer_name": "Old Grey Talon", "score": 1840, "xp_total": 620, "level": 6, "picks": ["thick_hide", "keen_nose"],
		"heir_picks": ["keen_nose"], "food_brought": 7, "kills": 3, "life_s": 250.0}
	if ticks > 0: info["ticks"] = ticks
	if awaken: info["force_awakening"] = true
	var res := [{}]
	var bl := BetweenLives.begin(play, info, func(r): res[0] = r)
	print("block: %d ticks, effect: %s" % [bl.ticks_total, bl.effect.get("line", "")])
	if skip: await wait_s(0.3); bl.tap_button()
	var shot_m := false; var shot_s := false; var shot_a := false; var shot_c := false; var shot_after := false
	t0 = Time.get_ticks_msec()
	var t_block := -1.0
	while res[0].is_empty() and Time.get_ticks_msec() - t0 < 240000:
		await process_frame
		if not is_instance_valid(bl): break
		if t_block < 0.0 and bl.stage != "block": t_block = (Time.get_ticks_msec() - t0) / 1000.0
		if shots:
			if not shot_m and bl.stage == "block" and bl.ticks_done * 2 >= bl.ticks_total and bl.lines.size() >= 2: await wait_s(0.7); snap(pre + "_montage.png"); shot_m = true
			elif not shot_s and bl.stage == "summary" and bl._stage_t > 0.8: snap(pre + "_summary.png"); shot_s = true
			elif not shot_a and bl.stage == "awaken" and bl._stage_t > 6.0: snap(pre + "_awaken.png"); shot_a = true
			elif not shot_c and bl.stage == "card" and bl._stage_t > 1.2: snap(pre + "_card.png"); shot_c = true
			elif not shot_after and bl.stage == "after_card" and bl._stage_t > 0.8: snap(pre + "_after.png"); shot_after = true
	var r: Dictionary = res[0]
	if r.is_empty(): print("BL-FAIL timeout (stage %s)" % (bl.stage if is_instance_valid(bl) else "?")); quit(1); return
	print("BL-RESULT ticks=%d/%d block_s=%.1f frames=%d frame_ms max=%.1f p95=%.1f  sim_ms_per_frame max=%.1f p95=%.1f" % [r["ticks"], r["ticks_total"], t_block, r["frames"], r["frame_ms_max"], r["frame_ms_p95"], r["pump_ms_max"], r["pump_ms_p95"]])
	print("BL-LINES %d" % (r["lines"] as Array).size())
	for l in r["lines"]: print("  ", l)
	print("BL-EFFECT applied=%s kin=%d %d->%d lore=%d | %s" % [r["effect"]["applied"], r["effect"]["kin"], r["effect"]["before"], r["effect"]["after"], int(r["effect"]["lore"]), r["effect"]["line"]])
	print("BL-AWAKENED %s  BL-CARD %s  choice: %s" % [r["awakened"], r["card"] if str(r["card"]) != "" else "<none due>", r["choice"]])
	print("BL-PAUSED-AFTER %s" % paused)
	quit()
