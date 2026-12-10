extends SceneTree
## Probe: how far the player's species is from a dawn of mind in a fresh New World (cognition index, ratchet, the gates in EcoSim._cognition_step),
## and how many between-lives blocks (BetweenLives.feed + ticks_for) it takes to get there. Usage: gslot.sh godot --headless -s tools/dawn_probe.gd -- stoat [lives=8]
func _initialize() -> void:
	var arch := "stoat"; var lives := 8
	for a in OS.get_cmdline_user_args():
		if a.begins_with("lives="): lives = int(a.substr(6))
		elif not a.begins_with("--"): arch = a
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://running.flag"))
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 60: await process_frame
	main._on_start_new(7, arch, 40, "origins")
	var t0 := Time.get_ticks_msec()
	while main.title != null and Time.get_ticks_msec() - t0 < 120000: await process_frame
	for i in 10: await process_frame
	var play: Node = main.play
	var sim: EcoSim = play.sim
	var psp: int = int(play.player_sp)
	for life in lives:
		var info := {"gen": life + 1, "life_s": 200.0, "level": 6, "kills": 25, "food_brought": 2, "score": 800}
		var n := BetweenLives.ticks_for(info)
		var eff := BetweenLives.feed(sim, psp, info)
		for k in n: sim.step()
		var best := {}
		for r in sim.pops.size():
			for d in sim.pops[r]:
				if int(d["sp"]) == psp and (best.is_empty() or float(d["ratchet"]) > float(best["ratchet"])): best = d
		var civ := Doctrine.players_civ(sim, psp)
		if best.is_empty(): print("DAWN %s life %d: no demes" % [arch, life + 1]); break
		print("DAWN %s life %d tick %d (+%d) ci=%.3f n=%.0f fed=%.2f social=%.2f ratchet=%.1f culture+%s people=%s" % [arch, life + 1, sim.tick, n, sim.cog_index(best["g"]), float(best["n"]), float(best["fed"]),
			float((best["g"] as PackedFloat32Array)[Genome.I_SOCIAL]), float(best["ratchet"]), str(eff.get("culture", 0)), str(civ.get("name", "-"))])
		if not civ.is_empty(): break
	quit()
