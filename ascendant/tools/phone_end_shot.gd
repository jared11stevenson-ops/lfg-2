extends SceneTree
## The end-of-run card and the death/heir card on a phone-shaped window, for looking at (writes PREFIX_<name>.png). Usage (xvfb, window = the phone's size):
##   xvfb-run -a -s "-screen 0 2560x1200x24" godot --path . --rendering-driver opengl3 --resolution 1920x1080 -s tools/phone_end_shot.gd -- --touch PREFIX
func wait_s(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0: await process_frame
func snap(name: String) -> void:
	var pre := "/tmp/pe"
	for a in OS.get_cmdline_user_args(): if not a.begins_with("--"): pre = a
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [pre, name])
func _initialize() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait_s(5.0)
	main._on_start_new(7, "rook", 40, "origins")
	var t0 := Time.get_ticks_msec()
	while main.title != null and Time.get_ticks_msec() - t0 < 60000: await process_frame
	await wait_s(2.0)
	main.play._player_died(null); await wait_s(1.0); snap("death")
	main.play.resolve_death(0); await wait_s(1.0)
	# the same card with three heirs to choose from (real animals standing in for the young)
	main.play._player_died(null)
	var rows: Array = []
	for c in main.play.critters:
		if is_instance_valid(c) and c != main.play.player and rows.size() < 3: rows.append({"critter": c, "name": c.display_name(), "mature": c.maturity(), "note": "armor +12%"})
	main.play.death_card["heirs"] = rows
	await wait_s(1.0); snap("death_heirs")
	main.play.resolve_death(0); await wait_s(1.0)
	main._on_run_event({"victory": true, "id": "orbit", "title": "FIRST TO THE STARS", "text": "Your people are the first of all peoples to reach orbit."}, Legacy.score(main.play.sim, main.play.player_sp, main.play.generation))
	await wait_s(1.0); snap("end")
	quit()
