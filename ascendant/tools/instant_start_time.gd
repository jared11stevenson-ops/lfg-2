extends SceneTree
## Time from tapping Begin on the New World screen (the title's start_new signal, as the button emits it) to the first controllable frame
## (play scene up, title gone, player animal alive), the longest frame on the way and in the 3 s after, and peak memory.
## (sd=, not seed=: main.gd reads seed= as a direct start.) baked=0 forces the old path (generation on the loading screen) for a before / after comparison on the same seed.
##   xvfb-run -a -s "-screen 0 2560x1200x24" $GODOT --path . --rendering-driver opengl3 --resolution 2160x1080 -s tools/instant_start_time.gd -- --touch baked=1 sd=7 species=vole [shot=/tmp/x.png]
var main: Node
func _initialize() -> void:
	var a := {"baked": "1", "sd": "7", "species": "vole", "shot": ""}
	for u in OS.get_cmdline_user_args():
		var kv := u.split("=")
		if kv.size() == 2: a[kv[0]] = kv[1]
	StoryStart.enabled = a["baked"] == "1"
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 4000 or (main.title == null and Time.get_ticks_msec() - t < 30000): await process_frame          # the phone boot builds the title a few frames late
	if main.title == null: print("instant-start FAIL: no title"); quit(); return
	var mem0 := OS.get_static_memory_usage()
	var t0 := Time.get_ticks_usec()
	main.title.start_new.emit(int(a["sd"]), a["species"], 120, "origins")
	var worst := 0.0; var frames := 0; var last := Time.get_ticks_usec()
	while not (main.title == null and main.play != null and is_instance_valid(main.play.player)) and Time.get_ticks_usec() - t0 < 300000000:
		await process_frame
		var now := Time.get_ticks_usec(); worst = maxf(worst, (now - last) / 1000.0); last = now; frames += 1
	var t_play := (Time.get_ticks_usec() - t0) / 1e6
	var worst_after := 0.0
	var t1 := Time.get_ticks_msec(); last = Time.get_ticks_usec()
	while Time.get_ticks_msec() - t1 < 3000:
		await process_frame
		var now2 := Time.get_ticks_usec(); worst_after = maxf(worst_after, (now2 - last) / 1000.0); last = now2
	print("instant-start baked=%s sd=%s species=%s: begin->controllable %.2f s over %d frames, worst frame on the way %.0f ms, worst frame in the next 3 s %.0f ms, world tick %d, mem %.0f MB (before Begin %.0f MB), peak %.0f MB" % [
		a["baked"], a["sd"], a["species"], t_play, frames, worst, worst_after, main.play.sim.tick, OS.get_static_memory_usage() / 1048576.0, mem0 / 1048576.0, OS.get_static_memory_peak_usage() / 1048576.0])
	if a["shot"] != "": root.get_viewport().get_texture().get_image().save_png(a["shot"])
	quit()
