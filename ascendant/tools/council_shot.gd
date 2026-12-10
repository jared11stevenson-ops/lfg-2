extends SceneTree
## The council card on a phone-shaped window, for looking at. Starts a Seven Peoples world as the given kind, stages the state a card needs (a hostile neighbour,
## a drought, a wonder race...), deals that card through Council.build and snaps PREFIX_<arch>_<card>.png; then taps the ride choice and snaps the chronicle strip.
##   xvfb-run -a -s "-screen 0 2560x1200x24" godot --path . --rendering-driver opengl3 --resolution 2160x1080 -s tools/council_shot.gd -- --touch arch=rook card=ultimatum PREFIX
func wait_s(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0: await process_frame
func _initialize() -> void:
	var pre := "/tmp/council"; var arch := "rook"; var card := "ultimatum"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("arch="): arch = a.substr(5)
		elif a.begins_with("card="): card = a.substr(5)
		elif not a.begins_with("--"): pre = a
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait_s(4.0)
	main._on_start_new(11, arch, 40, "seven")
	var t0 := Time.get_ticks_msec()
	while main.title != null and Time.get_ticks_msec() - t0 < 90000: await process_frame
	await wait_s(3.0)
	var play: Node = main.play
	var sim: EcoSim = play.sim
	sim.player_sp = play.player_sp
	var civ := Council.people(sim)
	print("people: ", civ.get("name", "<none>"), " sp ", sim.player_sp)
	if civ.is_empty(): quit(); return
	# stage the state the card is about (a rival that dislikes us, an empty granary, a rival wonder...)
	var rival: Dictionary = {}
	for o in sim.civs:
		if o["collapsed"] < 0 and o["id"] != civ["id"] and o["sp"] != civ["sp"]: rival = o; break
	if not rival.is_empty():
		civ["rel"][rival["id"]] = -0.6; rival["rel"][civ["id"]] = -0.6; rival["pop"] = maxf(float(rival["pop"]), float(civ["pop"]))
	civ["wealth"] = maxf(float(civ["wealth"]), 46.0); civ["famine_t"] = 3; civ["unrest"] = 0.55
	if card == "wonder_race" and not rival.is_empty():
		civ["era"] = maxi(int(civ["era"]), 2); civ["wonder_goal"] = "great_granary"; rival["wonder_goal"] = "great_granary"; civ["wp"] = 41.0; rival["wp"] = 52.0
	var c := Council.build(sim, civ, card)
	print("card: ", c.get("title", "<none>"))
	if c.is_empty(): quit(); return
	Council.state(civ)["cur"] = c
	await wait_s(0.6)
	play.council_ui.ride_t = 3.4
	await wait_s(0.4)
	root.get_viewport().get_texture().get_image().save_png("%s_%s_%s.png" % [pre, arch, card])
	play.council_ui.pick(int(c["ride"]))
	await wait_s(0.8)
	root.get_viewport().get_texture().get_image().save_png("%s_%s_%s_after.png" % [pre, arch, card])
	print("chronicle: ", Council.chronicle(civ, 2))
	quit()
